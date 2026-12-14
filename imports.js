import crypto from 'node:crypto';

export const digest = value => crypto.createHash('sha256').update(value).digest('hex');

export function normalize(body, now = new Date()) {
  const timestamp = body.timestamp;
  const zone = body.timeZone ?? body.timezone;
  if (timestamp !== undefined && (typeof timestamp !== 'string' ||
      !/^\d{4}-\d\d-\d\dT(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,6})?(?:Z|[+-](?:[01]\d|2[0-3]):[0-5]\d)$/.test(timestamp) ||
      !Number.isFinite(Date.parse(timestamp)))) return null;
  let date = timestamp?.slice(0,10) ?? body.date ?? now.toISOString().slice(0,10);
  if (typeof date !== 'string' || !/^[1-9]\d{3}-\d\d-\d\d$/.test(date) ||
      !Number.isFinite(Date.parse(date)) || new Date(date).toISOString().slice(0,10) !== date) return null;
  if (zone !== undefined) {
    if (typeof zone !== 'string' || zone.length > 80) return null;
    try {
      const format = new Intl.DateTimeFormat('sv-SE', { timeZone: zone });
      if (timestamp || !body.date) date = format.format(timestamp ? new Date(timestamp) : now);
    } catch { return null; }
  }
  if (body.date !== undefined && date !== body.date) return null;
  const values = {};
  const ignored = [];
  for (const metric of ['hr','hrv','sleep']) {
    if (!(metric in body)) continue;
    let n = body[metric];
    if (typeof n === 'string' && /^(?:\d+\.?\d*|\.\d+)$/.test(n.trim())) n = Number(n);
    if (Number.isFinite(n) && n >= 0 && (metric !== 'hr' || n > 0)) values[metric] = n;
    else ignored.push(metric);
  }
  if (!Object.keys(values).length) return null;
  return {date, timestamp, zone, values, ignored};
}

export function registerImports(app, pool, authenticated) {
  app.route('/api/shortcut-token').all(authenticated)
    .post(changeToken).delete(changeToken);

  async function changeToken(req, res, next) {
    try {
      const token = req.method === 'POST' ? 'giorno_' + crypto.randomBytes(32).toString('hex') : undefined;
      const result = await pool.query('UPDATE users SET import_hash=$1 WHERE id=$2 RETURNING id',
        [token ? digest(token) : null, req.user.id]);
      if (!result.rows.length) return res.sendStatus(401);
      res.json({ok:true, token});
    } catch (error) { next(error); }
  }

  app.post('/shortcut', async (req, res, next) => {
    try {
      const header = req.get('Authorization');
      const token = header ? /^Bearer (\S+)$/i.exec(header)?.[1] : req.body?.token;
      if (typeof token !== 'string' || !/^giorno_[a-f0-9]{64}$/.test(token) ||
          req.query.token !== undefined) return res.sendStatus(401);
      const hash = digest(token);
      if (!(await pool.query('SELECT 1 FROM users WHERE import_hash=$1',[hash])).rows.length)
        return res.sendStatus(401);
      const reading = normalize(req.body);
      if (!reading) return res.status(400).json({message:'Check measurement date, time zone and values'});
      const {date,timestamp,zone,values,ignored} = reading;
      // Recheck and lock the owner in the write statement to serialize with revocation.
      const result = await pool.query(`
        WITH owner AS (SELECT id FROM users WHERE import_hash=$1 FOR UPDATE)
        INSERT INTO shortcut_readings AS r
          (user_id,date,entry_time,original_timestamp,time_zone,import_key,hr,hrv,sleep)
        SELECT id,$2::date,COALESCE($3::text::timestamptz AT TIME ZONE 'UTC',
          CASE WHEN $9::boolean THEN $2::date::timestamp ELSE NOW() AT TIME ZONE 'UTC' END),
          $3::text,$4,COALESCE(extract(epoch FROM $3::text::timestamptz)::text,$5),$6,$7,$8 FROM owner
        ON CONFLICT (user_id,import_key) DO UPDATE SET
          hr=COALESCE(excluded.hr,r.hr), hrv=COALESCE(excluded.hrv,r.hrv),
          sleep=COALESCE(excluded.sleep,r.sleep), time_zone=COALESCE(r.time_zone,excluded.time_zone)
        RETURNING id`, [hash,date,timestamp ?? null,zone ?? null,digest(JSON.stringify([date,values])),
          values.hr ?? null,values.hrv ?? null,values.sleep ?? null,!!req.body.date]);
      if (!result.rows.length) return res.sendStatus(401);
      res.json({ok:true,saved:{date,...values},ignored});
    } catch (error) { next(error); }
  });
}
