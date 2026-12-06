const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

process.env.JWT_ACCESS_SECRET = process.env.JWT_ACCESS_SECRET || 'test_access_secret_at_least_32_chars_long';
process.env.JWT_REFRESH_SECRET = process.env.JWT_REFRESH_SECRET || 'test_refresh_secret_at_least_32_chars_long';

const app = require('../src/server');

function request(server, method, path, headers = {}) {
  return new Promise((resolve, reject) => {
    const addr = server.address();
    const req = http.request(
      { hostname: '127.0.0.1', port: addr.port, path, method, headers },
      (res) => {
        let body = '';
        res.on('data', (chunk) => { body += chunk; });
        res.on('end', () => {
          try {
            resolve({ status: res.statusCode, headers: res.headers, body: JSON.parse(body) });
          } catch {
            resolve({ status: res.statusCode, headers: res.headers, body });
          }
        });
      }
    );
    req.on('error', reject);
    req.end();
  });
}

test('Server starts, serves /api/v1/health, and includes rate-limit & security headers', async () => {
  const server = app.listen(0);
  try {
    const res = await request(server, 'GET', '/api/v1/health');
    assert.equal(res.status, 200);
    assert.deepEqual(res.body, { status: 'ok' });
    assert.ok(res.headers['ratelimit-limit']);
    assert.ok(res.headers['x-content-type-options']);
  } finally {
    server.close();
  }
});

test('Protected endpoints reject missing or invalid JWT tokens with 401', async () => {
  const server = app.listen(0);
  try {
    const noAuth = await request(server, 'GET', '/api/v1/auth/me');
    assert.equal(noAuth.status, 401);

    const badAuth = await request(server, 'GET', '/api/v1/usage/today', {
      Authorization: 'Bearer invalid.jwt.token'
    });
    assert.equal(badAuth.status, 401);
  } finally {
    server.close();
  }
});
