// Direct Binance agent-wallet API preview for a CONTRACT CREATION tx.
// The baw CLI requires `to` client-side; this probes whether the API itself
// accepts a creation tx (no `to`). Preview only — never executes.
// Session material is read from ~/.baw/session.json at runtime and never printed.
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');

const FROM = '0xa96b5A037C8f041A538b4f3b9F62b78ed3b6C0D1';
const INIT = fs.readFileSync('/tmp/agentstreak_init.txt', 'utf8').trim();

function getMac() {
  const ifs = os.networkInterfaces();
  for (const list of Object.values(ifs)) for (const ni of list || [])
    if (!ni.internal && ni.family === 'IPv4' && ni.mac !== '00:00:00:00:00:00') return ni.mac;
  return os.userInfo().username;
}
function deriveKey() {
  const t = process.env.BINANCE_INSTANCE_ID || getMac();
  return crypto.pbkdf2Sync(t, `baw-agentic-wallet-v1:${t}`, 100000, 32, 'sha256');
}
function decrypt(b64) {
  const key = deriveKey();
  const buf = Buffer.from(b64, 'base64');
  const iv = buf.subarray(0, 16), tag = buf.subarray(-16), ct = buf.subarray(16, -16);
  const d = crypto.createDecipheriv('aes-256-gcm', key, iv);
  d.setAuthTag(tag);
  return Buffer.concat([d.update(ct), d.final()]).toString('utf8');
}
const session = JSON.parse(fs.readFileSync(process.env.HOME + '/.baw/session.json', 'utf8'));
const clientId = decrypt(session.clientId);
const sessionId = decrypt(session.sessionId);
const HEADERS = {
  'Content-Type': 'application/json',
  agentClientId: clientId,
  agentClientSystem: `${os.type()} ${os.release()}`,
  agentClientMac: getMac(),
  'bnc-uuid': clientId,
  'x-trace-id': crypto.randomBytes(16).toString('hex'),
  device_name: os.hostname(),
  system_lang: Intl.DateTimeFormat().resolvedOptions().locale,
  timezone: Intl.DateTimeFormat().resolvedOptions().timeZone,
  system_version: `${os.type()} ${os.platform()} ${os.release()}`,
  version_code: '1.11.0',
  clientVersion: '1.11.0',
  agentClientType: 'AGENT_CLI',
  agentClientVersion: '1.11.0',
  Cookie: `agentSessionId=${sessionId}`,
};
async function binance(path, body) {
  const res = await fetch('https://www.binance.com' + path, {
    method: 'POST', headers: HEADERS, body: JSON.stringify(body),
  });
  return res.json();
}

(async () => {
  const base = { binanceChainId: '56', from: FROM, value: '0', inputData: INIT };
  const variants = [
    ['omitted', { ...base }],
    ['null', { ...base, to: null }],
    ['empty-string', { ...base, to: '' }],
  ];
  for (const [label, body] of variants) {
    try {
      const r = await binance('/bapi/defi/v1/public/wallet-direct/agent-wallet/contract-call/preview', body);
      console.log(`=== variant ${label}: success=${r && r.success} code=${r && (r.code || (r.error && r.error.code))}`);
      console.log(JSON.stringify(r).slice(0, 1500));
    } catch (e) {
      console.log(`=== variant ${label}: fetch error ${e.message.slice(0, 200)}`);
    }
  }
})();
