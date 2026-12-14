# Web security review and rollout notes

The only remote branch at inspection was main (dd084ee). Its reachable file history contains giorno.html, server.js and package.json. There is no Xcode project, Swift, entitlement, native bridge or HealthKit integration. The browser uses Apple Shortcuts. See [the separate native proposal](IOS-PROPOSAL.md). This patch supports existing web users while that decision is pending.

## Boundaries

Express serves a single HTML/CSS/JavaScript app. Passport uses local scrypt passwords or Google OpenID Connect with PKCE, state, nonce and verified email. PostgreSQL holds users, connect-pg-simple sessions, append-only user_data JSONB snapshots per key and shortcut_readings. Only the session identifies the account for browser APIs. The UI sends an expected account ID to catch stale tabs. Login refreshes identity from the database on subsequent requests. Local account caches are separated. Legacy unscoped storage remains on the device and can be visible while signed out. Password sign-in now asks before merging device data. Use a private device. Browser storage is not encrypted by this change.

Account deletion removes the user, associated readings and snapshots by cascade, and matching sessions in one SQL statement. It does not delete browser copies, backups, external Google identity or Apple Health. The former hard-coded destructive test-account GET endpoint was retired. Do not reintroduce it on a public server.

## Shortcut contract

- Signed-in POST /api/shortcut-token generates or replaces one import-only bearer secret per account. Copy once. DELETE on the same route revokes it. A random 256-bit value is returned once, only its SHA-256 digest is stored. No expiry yet. Rotate after suspected exposure.
- POST /shortcut over HTTPS with Authorization Bearer or a JSON token field for Shortcuts compatibility. Never use a URL credential. Body IDs cannot select an owner. Invalid credentials return 401. Valid metrics are saved together, ignored fields are listed, invalid timing or no usable metric returns 400.
- Example synthetic JSON body with bearer header supplied separately

```json
{"timestamp":"2025-03-05T23:15:00-08:00","timeZone":"America/Los_Angeles","hr":65,"hrv":42.5,"sleep":7.2}
```

Send one event per request, with separate requests for distinct sample times. HR in bpm must be positive. HRV in ms and sleep hours may be zero. Use an ISO timestamp with seconds and offset, up to six fractional digits. The exact text and optional named zone survive in history. entry_time uses UTC for new timed samples. The local date comes from the zone or written offset. An explicit YYYY-MM-DD alone is accepted for historical summaries, sorted at midnight. Otherwise use receipt day in the supplied zone or UTC. Legacy timestamps have unknown provenance.

A unique owner and instant merge repeated timed imports, retaining omitted fields. The last valid value for the same metric and instant wins. The first original timestamp is retained. Without an instant, identical normalized payloads on the same date collapse. Differing partial payloads can repeat individual values. There is no device sample identifier or bulk upload yet. Existing duplicate rows are preserved. /shortcut-data collects the latest non-null value per metric on the newest nonempty day. Do not silently carry yesterday's measurements forward. /shortcut-history shows 20 events and /history returns the account history. Historical imports older than the latest day remain in server history and do not automatically populate every browser chart.

## Before any deployment

1. Test with npm ci and npm test. Tests use loopback HTTP and disposable in-memory PostgreSQL via PGlite. No external database required. Verify the declared Node 20 runtime separately and plan a supported runtime upgrade. Rehearse Google login, real Shortcuts with synthetic values and the older schema on isolated staging.
2. Set production NODE_ENV, a unique cryptographically random SESSION_SECRET of at least 32 characters, HTTPS APP_BASE_URL, trusted proxy settings and DATABASE_URL. Development without a secret uses a random process key. Production requests verified database TLS. Supply DATABASE_CA_CERT if a private CA is required and remove URL SSL parameters that override driver settings. Check provider and proxy logging independently. The app omits payloads, tokens and exception details. Past logs and backups may still contain sensitive information. Restrict access and review retention.
3. Review startup SQL before release. Rehearse a backup and restore, plan table locks and avoid mixed versions. Startup adds nullable metadata and unique indexes, removes legacy plaintext credential keys and adds foreign keys without validating pre-existing rows. Inspect orphan counts in authorized staging before validating. No health row deduplication or production migration was performed. Notify users to generate a fresh token and update every Shortcut. Older tokens cannot be recovered. Roll back with a patched build that retains authentication, never the old ID fallback.
4. Follow up on login throttling, synchronous password hashing, full CSRF defenses, GET logout, sensitive HTML interpolation in legacy renderers, shared-device guest data, offline conflict handling, cache erasure, deletion retention and per-device credential expiry. Verify historical schemas and performance on representative synthetic volumes. Native development and production release are separate decisions.
