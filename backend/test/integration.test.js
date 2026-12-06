const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const TEST_DB_URL = process.env.TEST_DATABASE_URL;

if (!TEST_DB_URL) {
  test('PostgreSQL integration suite skipped (set TEST_DATABASE_URL to run against PostgreSQL)', { skip: true }, () => {});
} else {
  process.env.DATABASE_URL = TEST_DB_URL;
  process.env.JWT_ACCESS_SECRET = 'integration_test_access_secret_32_chars';
  process.env.JWT_REFRESH_SECRET = 'integration_test_refresh_secret_32_chars';

  const { migrate } = require('../src/database/migrate');
  const { pool, withTransaction } = require('../src/database/pool');
  const app = require('../src/server');

  function apiCall(server, method, path, body = null, token = null) {
    return new Promise((resolve, reject) => {
      const addr = server.address();
      const payload = body ? JSON.stringify(body) : null;
      const headers = { 'Content-Type': 'application/json' };
      if (token) headers.Authorization = `Bearer ${token}`;
      if (payload) headers['Content-Length'] = Buffer.byteLength(payload);

      const req = http.request(
        { hostname: '127.0.0.1', port: addr.port, path: `/api/v1${path}`, method, headers },
        (res) => {
          let raw = '';
          res.on('data', (c) => { raw += c; });
          res.on('end', () => {
            try {
              resolve({ status: res.statusCode, body: JSON.parse(raw) });
            } catch {
              resolve({ status: res.statusCode, body: raw });
            }
          });
        }
      );
      req.on('error', reject);
      if (payload) req.write(payload);
      req.end();
    });
  }

  test('Full PostgreSQL integration suite', async (t) => {
    await migrate();
    const server = app.listen(0);

    try {
      const email = `test_${Date.now()}@clearnet.local`;
      const password = 'StrongPassword123!';

      await t.test('1. User registration and login', async () => {
        const reg = await apiCall(server, 'POST', '/auth/register', { email, password, displayName: 'Tester' });
        assert.equal(reg.status, 201);
        assert.ok(reg.body.accessToken);
        assert.ok(reg.body.refreshToken);

        const login = await apiCall(server, 'POST', '/auth/login', { email, password });
        assert.equal(login.status, 200);
        assert.ok(login.body.accessToken);
      });

      await t.test('2. Refresh-token rotation and reuse rejection', async () => {
        const login = await apiCall(server, 'POST', '/auth/login', { email, password });
        const firstRefresh = login.body.refreshToken;

        const rotated = await apiCall(server, 'POST', '/auth/refresh', { refreshToken: firstRefresh });
        assert.equal(rotated.status, 200);
        assert.ok(rotated.body.refreshToken);

        const reuse = await apiCall(server, 'POST', '/auth/refresh', { refreshToken: firstRefresh });
        assert.equal(reuse.status, 401);
      });

      await t.test('3. Daily usage accounting, concurrent requests & free allowance enforcement', async () => {
        const login = await apiCall(server, 'POST', '/auth/login', { email, password });
        const token = login.body.accessToken;

        const results = await Promise.all([
          apiCall(server, 'POST', '/usage/record', { operationsDelta: 60 }, token),
          apiCall(server, 'POST', '/usage/record', { operationsDelta: 60 }, token)
        ]);
        const finalUsage = await apiCall(server, 'GET', '/usage/today', null, token);
        assert.equal(finalUsage.status, 200);
        assert.equal(finalUsage.body.used, 100);
        assert.equal(finalUsage.body.remaining, 0);
        assert.equal(finalUsage.body.basicProtectionActive, true);
        assert.ok(results.every((r) => r.status === 200));
      });

      await t.test('4. Database transaction rollback behavior', async () => {
        await assert.rejects(
          withTransaction(async (client) => {
            await client.query("INSERT INTO users (email, password_hash) VALUES ('rollback@test.local', 'hash')");
            throw new Error('Simulated failure');
          })
        );
        const check = await pool.query("SELECT id FROM users WHERE email = 'rollback@test.local'");
        assert.equal(check.rows.length, 0);
      });

      await t.test('5. Account deletion and cascade cleanup', async () => {
        const login = await apiCall(server, 'POST', '/auth/login', { email, password });
        const del = await apiCall(server, 'DELETE', '/auth/account', null, login.body.accessToken);
        assert.equal(del.status, 200);
        assert.equal(del.body.deleted, true);

        const check = await pool.query('SELECT id FROM users WHERE email = $1', [email]);
        assert.equal(check.rows.length, 0);
      });
    } finally {
      server.close();
      await pool.end();
    }
  });
}
