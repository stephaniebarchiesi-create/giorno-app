import test from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import {PGlite} from '@electric-sql/pglite';
import {normalize} from './imports.js';
import {spawnSync} from 'node:child_process';

test('production fails closed before connecting', () => {
  const run = spawnSync(process.execPath,['server.js'],{env:{NODE_ENV:'production'},encoding:'utf8'});
  assert.match(run.stderr,/SESSION_SECRET/);
});

test('calendar dates, offsets, named zones and partial values', () => {
  const timestamp='2024-02-29T23:35:00.123456-08:00';
  assert.equal(normalize({timestamp,hr:60}).date,'2024-02-29');
  assert.equal(normalize({timestamp,timeZone:'Europe/Rome',hr:60}).date,'2024-03-01');
  assert.deepEqual(normalize({hr:false,hrv:' 12.5 ',sleep:0}).values,{hrv:12.5,sleep:0});
  for (const invalid of [{date:'2025-02-29'},{timestamp:'2025-01-01T12:00:00'},{timeZone:'bad'}])
    assert.equal(normalize({...invalid,hr:60}),null);
});

test('synthetic accounts and wearable imports in ephemeral PostgreSQL', async t => {
  process.env.NODE_ENV='test';
  process.env.DATABASE_URL='postgres://localhost:1/disabled';
  const {app,pool,initDb}=await import('./server.js');
  const db=new PGlite();
  t.after(()=>db.close());
  pool.query=async (sql,args) => {
    if (typeof sql==='object') return db.query(sql.text,sql.values);
    return args?.length ? db.query(sql,args) : (await db.exec(sql)).at(-1);
  };
  await db.exec(`CREATE TABLE shortcut_readings(user_id varchar,date date,hr float,hrv float,sleep float,
    PRIMARY KEY(user_id,date));
    INSERT INTO shortcut_readings VALUES ('legacy','2020-01-01',52,NULL,NULL)`);
  await initDb();
  assert.equal((await db.query('SELECT hr FROM shortcut_readings')).rows[0].hr,52);
  await db.exec("INSERT INTO users(id) VALUES ('legacy'); INSERT INTO user_data(user_id,key,value) VALUES ('legacy','shortcut_token','1')");
  await initDb();
  assert.equal((await db.query('SELECT * FROM user_data')).rows.length,0);
  await db.exec("DELETE FROM users WHERE id='legacy'");
  const a=request.agent(app), b=request.agent(app), client=request(app);
  const account={email:'alpha@example.invalid',password:'test-password'};
  const signup=await a.post('/api/signup').send(account).expect(200);
  const other=await b.post('/api/signup').send({...account,email:'beta@example.invalid'}).expect(200);
  const user_id=other.body.user.id;
  await a.delete('/api/account').set('X-Giorno-Account',user_id).expect(403);
  await a.post('/api/shortcut-token').set('Sec-Fetch-Site','cross-site').expect(403);
  await a.post('/api/data').set('X-Giorno-Account',user_id).send({key:1}).expect(403);
  await client.post('/shortcut').send({user_id,hr:60}).expect(401);
  await client.post('/api/shortcut-token').expect(401);
  await a.post('/api/data/shortcut_token').send({value:'fake'}).expect(400);
  await a.post('/api/data').send({giorno_shortcut_token:'fake'}).expect(400);
  const issue=async()=> (await a.post('/api/shortcut-token').expect(200)).body.token;
  const old=await issue(), token=await issue();
  const post=body=>client.post('/shortcut').send(body);
  await post({token:old,hr:60}).expect(401);
  await client.post('/shortcut').query({token}).send({hr:60}).expect(401);
  await post({token,hr:null}).expect(400);
  const timestamp='2024-05-01T23:30:00-07:00';
  const payload={token,user_id,timestamp,timeZone:'America/Los_Angeles',hr:63,hrv:'bad'};
  await post(payload).expect(200);
  await post(payload).expect(200);
  await post({token,timestamp,sleep:6}).expect(200);
  await client.post('/shortcut').set('Authorization','Bearer '+token)
    .send({timestamp:'2024-05-01T23:40:00-07:00',hrv:35}).expect(200);
  await post({token,date:'2023-02-01',hr:88}).expect(200);
  const latest=(await a.get('/shortcut-data').expect(200)).body;
  assert.deepEqual([latest.date,latest.hr,latest.hrv,latest.sleep],['2024-05-01',63,35,6]);
  const rows=(await a.get('/shortcut-history').expect(200)).body;
  assert.equal(rows.length,3);
  assert.equal(rows[1].original_timestamp,timestamp);
  assert.equal(rows[1].time_zone,payload.timeZone);
  assert.deepEqual((await b.get('/shortcut-history')).body,[]);
  await a.post('/api/data').send({note:'</script><script>synthetic'}).expect(200);
  const html=(await a.get('/').expect(200)).text;
  assert.ok(!html.includes(token) && !html.includes('</script><script>synthetic'));
  const daily={token,date:'2021-10-22',sleep:0};
  await post(daily).expect(200);
  await post(daily).expect(200);
  assert.equal((await a.get('/shortcut-history')).body.length,4);
  await a.delete('/api/shortcut-token').expect(200);
  await post(payload).expect(401);
  const last=await issue();
  const second=request.agent(app);
  await second.post('/api/login/password').send(account).expect(200);
  await a.delete('/api/account').expect(200);
  await second.get('/history').expect(401);
  await post({token:last,hr:70}).expect(401);
  await b.get('/history').expect(200);
  for (const table of ['shortcut_readings','user_data','users'])
    assert.equal((await db.query('SELECT * FROM '+table)).rows.length,table==='users'?1:0);
});

import vm from 'node:vm';
import {readFileSync} from 'node:fs';

test('browser scripts parse and historical data stays on its own day', () => {
  const html=readFileSync('giorno.html','utf8');
  for (const [,code] of html.matchAll(/<script[^>]*>([\s\S]*?)<\/script>/gi)) new vm.Script(code);
  const context={
    logs:[],todayLog:{},wearableReadings:[{date:'2020-01-01',hr:75}],
    todayKey:()=> '2024-01-01', saveData(){},renderWearableHistory(){},
    updateWearableDisplay(){},document:{getElementById:()=>null}
  };
  vm.runInNewContext(html.slice(html.indexOf('function applyShortcutReading'),html.indexOf('async function fetchShortcutData')),context);
  context.applyShortcutReading({date:'2020-01-01',hr:null,sleep:7});
  assert.equal(context.wearableReadings[0].hr,75);
  assert.equal(context.logs.length,0);
  context.applyShortcutReading({date:'2024-01-01',hr:60});
  context.applyShortcutReading({date:'2024-01-01',sleep:0});
  assert.equal(context.logs[0].restingHR,60);
  assert.equal(context.logs[0].sleepHours,0);
});
