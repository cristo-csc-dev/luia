// Uses the existing Firebase CLI session without printing credentials.
const fs = require('node:fs');
const path = require('node:path');
const cli = path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib');

async function main() {
  const { configstore } = require(path.join(cli, 'configstore.js'));
  const { getAccessToken } = require(path.join(cli, 'auth.js'));
  const tokens = configstore.get('tokens');
  if (!tokens?.refresh_token) throw new Error('Firebase CLI login required');
  const token = await getAccessToken(tokens.refresh_token, tokens.scopes || []);
  async function request(url, method = 'GET', body) {
    const response = await fetch(url, {
      method,
      headers: { Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json' },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    if (!response.ok) throw new Error(`${method} ${new URL(url).pathname}: HTTP ${response.status}`);
    return response.json();
  }
  const authUrl = 'https://identitytoolkit.googleapis.com/admin/v2/projects/luia-48689/config';
  const bucketUrl = 'https://storage.googleapis.com/storage/v1/b/luia-48689.firebasestorage.app';
  if (process.argv.includes('--hosting-images')) {
    const origin = 'https://luia-app.web.app';
    const bucket = await request(bucketUrl);
    const allowsImages = rule => rule.origin.includes(origin) &&
      ['GET', 'HEAD'].every(method => rule.method.includes(method));
    const cors = bucket.cors || [];
    if (!cors.some(allowsImages)) {
      cors.push({ origin: [origin], method: ['GET', 'HEAD'],
        responseHeader: ['Content-Type', 'Accept', 'Origin', 'Range'], maxAgeSeconds: 3600 });
      await request(`${bucketUrl}?ifMetagenerationMatch=${bucket.metageneration}`, 'PATCH', { cors });
      console.log('Added image read origin.');
    }
    if (!(await request(bucketUrl)).cors.some(allowsImages)) throw new Error('CORS verification failed');
    console.log('Verified GET and HEAD for', origin);
    return;
  }
  // Read both configurations before making changes.
  const auth = await request(authUrl);
  const bucket = await request(bucketUrl);
  const authorizedDomains = [...new Set([...(auth.authorizedDomains || []), 'app.luia.app'])];
  const desired = JSON.parse(fs.readFileSync(path.join(__dirname, '../storage-cors.json'), 'utf8'));
  const cors = [...(bucket.cors || [])];
  for (const rule of desired) {
    if (!cors.some(existing => JSON.stringify(existing) === JSON.stringify(rule))) cors.push(rule);
  }
  await request(`${authUrl}?updateMask=authorizedDomains`, 'PATCH', { authorizedDomains });
  await request(bucketUrl, 'PATCH', { cors });
  const verifiedAuth = await request(authUrl);
  const verifiedBucket = await request(bucketUrl);
  if (!verifiedAuth.authorizedDomains.includes('app.luia.app') ||
      !verifiedBucket.cors.some(rule => rule.origin.includes('https://app.luia.app'))) {
    throw new Error('Remote configuration verification failed');
  }
  console.log('Verified: app.luia.app authorized in Authentication and Storage CORS.');
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
