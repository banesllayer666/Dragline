// The owner's page: every player with their code, where they are in their career, and what to do when something went wrong.
// It listens on this machine only, on a port of its own, and must sit behind a login (on baneserver: the NAS login at
// /redline-admin/). It is never reached through the game's public link.
import http from 'node:http';
import fs from 'node:fs';

const FILES = { '/': ['page.html', 'text/html'], '/page.js': ['page.js', 'text/javascript'], '/page.css': ['page.css', 'text/css'] };

export function startAdmin({ store, port, online = () => new Map(), log = console.log }) {
  const files = Object.fromEntries(Object.entries(FILES).map(([u, [f, type]]) => [u, [fs.readFileSync(new URL('./admin/' + f, import.meta.url)), type]]));
  const head = type => ({ 'content-type': type + '; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'x-frame-options': 'DENY', 'referrer-policy': 'no-referrer',
    'content-security-policy': "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'" });
  const send = (res, code, d) => { res.writeHead(code, head('application/json')); res.end(JSON.stringify(d)); };
  const srv = http.createServer((req, res) => answer(req, res).catch(e => { // a missing file mustn't end the service for everybody
    log('error on the owner\'s page:', e?.message);
    if (!res.headersSent) send(res, 500, { error: 'That did not work. Reload the page.' }); else res.end();
  }));
  async function answer(req, res) {
    const url = req.url.split('?')[0];
    if (req.method === 'GET' && files[url]) { res.writeHead(200, head(files[url][1])); return res.end(files[url][0]); }
    if (req.method === 'GET' && url === '/api/players') {
      const on = online();
      return send(res, 200, { players: store.full().map(p => ({ ...p, online: on.has(p.id) })) });
    }
    const m = /^\/api\/players\/([0-9a-f]{16})\/(older|code|signout|restore|remove)$/.exec(url);
    if (!m) return send(res, 404, { error: 'Not found' });
    const p = store.get(m[1]);
    if (!p) return send(res, 404, { error: 'That player is gone. Reload the page.' });
    if (m[2] === 'older' && req.method === 'GET') return send(res, 200, { older: store.older(p) });
    // Another web page can make a logged-in browser send things here, but not with a header of its own.
    if (req.method !== 'POST' || req.headers['x-admin'] !== '1' || !String(req.headers['content-type'] ?? '').startsWith('application/json')) return send(res, 403, { error: 'Refused' });
    let text = '';
    for await (const part of req) if ((text += part).length > 1000) return req.destroy();
    let b = {};
    try { b = JSON.parse(text || '{}') ?? {}; } catch { return send(res, 400, { error: 'Refused' }); }
    switch (m[2]) {
      case 'code': { const code = store.recode(p); if (b.signOut === true) store.signOut(p); return send(res, 200, { code }); }
      case 'signout': store.signOut(p); return send(res, 200, {});
      case 'restore': return store.restore(p, b.n) ? send(res, 200, {}) : send(res, 404, { error: 'That career is no longer kept' });
      case 'remove': if (b.name !== p.name) return send(res, 400, { error: 'The name does not match' }); store.remove(p); return send(res, 200, {});
    }
    send(res, 404, { error: 'Not found' });
  }
  return new Promise(done => srv.listen(port, '127.0.0.1', () => { log('the owner\'s page: port ' + srv.address().port); done(srv); }));
}
