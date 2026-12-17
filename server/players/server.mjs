// The browser version's own little server, behind the web server that serves the page:
//   /redline/api/...  names, recovery codes and saved careers (store.mjs)
//   (admin.mjs, on a port of its own: the owner's page)
//   /redline/net      races: whoever has a profile gets through to the friends server without knowing its key
// Environment: RG_KEY (the friends server's key), PORT, ADMIN_PORT, DATA_DIR, FRIENDS (host:port). It listens on this machine only.
import http from 'node:http';
import { WebSocketServer, WebSocket } from 'ws';
import { openStore } from './store.mjs';
import { startAdmin } from './admin.mjs';

const MAX_SAVE = 1.5e6;
const MAX_MESSAGE = 1 << 16;
const HELLO_MS = 8000;

/** So many of something in a while, for everybody together: behind the tunnel all visitors have one address. */
function bucket(size, perMinute) {
  let left = size, at = Date.now();
  return () => {
    const now = Date.now();
    left = Math.min(size, left + (now - at) / 60000 * perMinute);
    at = now;
    return left >= 1 ? (left--, true) : false;
  };
}

export async function start({ key, port = 8425, adminPort = null, dir = './data', friends = '127.0.0.1:7777', limits = {}, log = console.log }) {
  const store = openStore(dir);
  const L = { names: bucket(limits.names ?? 30, limits.namesPerMinute ?? 1), codes: bucket(limits.codes ?? 60, 20), sockets: limits.sockets ?? 48, each: limits.each ?? 3 };
  const savesLeft = new Map(); // player -> bucket

  const send = (res, code, body) => {
    const text = JSON.stringify(body);
    res.writeHead(code, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'content-length': Buffer.byteLength(text) });
    res.end(text);
  };
  const body = (req, max) => new Promise((ok, no) => {
    if (!String(req.headers['content-type'] ?? '').startsWith('application/json')) return no(415);
    if (Number(req.headers['content-length'] ?? 0) > max) return no(413);
    const parts = []; let n = 0;
    req.on('data', d => { n += d.length; if (n > max) { no(413); req.destroy(); } else parts.push(d); });
    req.on('end', () => { try { ok(JSON.parse(Buffer.concat(parts).toString('utf8'))); } catch { no(400); } });
    req.on('error', () => no(400));
  });
  const me = req => store.byToken(String(req.headers.authorization ?? '').replace(/^Bearer /, ''));
  const about = p => ({ id: p.id, name: p.name, rev: p.rev });

  async function api(req, res, what) {
    const on = `${req.method} ${what}`;
    if (on === 'POST new') {
      const b = await body(req, 1000);
      if (!L.names()) return send(res, 429, { error: 'busy' });
      const r = store.create(b?.name);
      return r.error ? send(res, { name: 400, taken: 409, full: 507 }[r.error], { error: r.error }) : send(res, 200, { ...about(r.player), token: r.token, code: r.code });
    }
    if (on === 'POST enter') {
      const b = await body(req, 1000);
      if (!L.codes()) return send(res, 429, { error: 'busy' });
      const r = store.enter(b?.code);
      return r ? send(res, 200, { ...about(r.player), token: r.token }) : send(res, 404, { error: 'code' });
    }
    const p = me(req);
    if (!p) return send(res, 401, { error: 'who' });
    if (on === 'GET me') { store.here(p); return send(res, 200, about(p)); }
    if (on === 'GET save') {
      const text = store.load(p);
      return text === null ? send(res, 404, { error: 'none' }) : send(res, 200, { rev: p.rev, save: text });
    }
    if (on === 'PUT save') {
      if (!savesLeft.has(p.id)) savesLeft.set(p.id, bucket(20, 30));
      if (!savesLeft.get(p.id)()) return send(res, 429, { error: 'busy' });
      const b = await body(req, MAX_SAVE);
      let d = null;
      try { d = JSON.parse(b.save); } catch { /* not a career */ }
      if (!Number.isInteger(b.rev) || typeof d !== 'object' || d === null || typeof d.career !== 'object' || !d.career) return send(res, 400, { error: 'save' });
      const rev = store.save(p, b.rev, b.save);
      return rev === null ? send(res, 409, { error: 'newer', rev: p.rev }) : send(res, 200, { rev });
    }
    send(res, 404, { error: 'nothing here' });
  }

  const server = http.createServer((req, res) => {
    const m = /^\/redline\/api\/([a-z]+)$/.exec(req.url.split('?')[0]);
    if (!m) return send(res, 404, { error: 'nothing here' });
    api(req, res, m[1]).catch(e => { if (!res.headersSent) send(res, typeof e === 'number' ? e : 500, { error: 'bad request' }); if (typeof e !== 'number') log('error:', e?.message); });
  });
  server.requestTimeout = 30000;

  // Races. The first message says who it is; with the key put in, everything after it passes as it is.
  const wss = new WebSocketServer({ noServer: true, maxPayload: MAX_MESSAGE });
  const inside = new Map(); // player -> sockets
  server.on('upgrade', (req, sock, head) => {
    sock.on('error', () => {});
    if (req.url.split('?')[0] !== '/redline/net' || wss.clients.size >= L.sockets) return sock.end('HTTP/1.1 503 Service Unavailable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n');
    wss.handleUpgrade(req, sock, head, race);
  });
  function race(ws) {
    let up = null, who = null;
    const late = setTimeout(() => ws.close(), HELLO_MS);
    const refuse = msg => { ws.send(JSON.stringify({ t: 'error', msg })); setTimeout(() => ws.close(), 250); };
    ws.on('error', () => {});
    ws.on('pong', () => { ws.gone = false; });
    ws.on('close', () => {
      clearTimeout(late);
      up?.close();
      if (who) { const n = inside.get(who) - 1; n > 0 ? inside.set(who, n) : inside.delete(who); }
    });
    ws.once('message', data => {
      clearTimeout(late);
      let hello = null;
      try { hello = JSON.parse(data); } catch { /* refused below */ }
      if (hello?.t !== 'hello' || typeof hello.key !== 'string') return ws.close();
      if (hello.key !== key) {
        const p = store.byToken(hello.key) ?? (L.codes() ? store.byCode(hello.key) : null);
        if (!p) return refuse('That code is not known here');
        if ((inside.get(p.id) ?? 0) >= L.each) return refuse('You are already racing in other windows');
        who = p.id;
        inside.set(who, (inside.get(who) ?? 0) + 1);
        hello.name = p.name;
        hello.key = key;
      }
      const waiting = [JSON.stringify(hello)];
      let bytes = 0;
      up = new WebSocket(`ws://${friends}`, { maxPayload: 1 << 20, perMessageDeflate: false });
      up.on('open', () => { for (const m of waiting.splice(0)) up.send(m); });
      up.on('message', (m, binary) => { if (ws.readyState === 1 && !binary) ws.send(m.toString()); });
      up.on('close', () => ws.close());
      up.on('error', () => refuse('The race server is not running'));
      ws.on('message', (m, binary) => {
        if (binary) return ws.close();
        if (up.readyState === 1) up.send(m.toString());
        else if ((bytes += m.length) < MAX_MESSAGE) waiting.push(m.toString());
        else ws.close();
      });
    });
  }
  const beat = setInterval(() => { for (const c of wss.clients) { if (c.gone) { c.terminate(); continue; } c.gone = true; c.ping(); } }, 20000);
  server.on('close', () => clearInterval(beat));
  const admin = adminPort === null ? null : await startAdmin({ store, port: adminPort, online: () => inside, log });
  return new Promise(done => server.listen(port, '127.0.0.1', () => { log(`players of Redline Garage: port ${server.address().port}, ${store.count()} so far`); done({ server, store, admin, stop: () => { admin?.closeAllConnections(); admin?.close(); for (const c of wss.clients) c.terminate(); server.closeAllConnections(); server.close(); } }); }));
}

if (process.argv[1]?.endsWith('server.mjs')) {
  if (!process.env.RG_KEY) { console.error('set RG_KEY (the friends server\'s group key)'); process.exit(2); }
  await start({ key: process.env.RG_KEY, port: Number(process.env.PORT || 8425), adminPort: Number(process.env.ADMIN_PORT || 8426), dir: process.env.DATA_DIR || './data', friends: process.env.FRIENDS || '127.0.0.1:7777' });
}
