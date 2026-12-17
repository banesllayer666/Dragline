import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { WebSocketServer, WebSocket } from 'ws';
import { start } from './server.mjs';
import { openStore, cleanName } from './store.mjs';

const SAVE = JSON.stringify({ version: 4, career: { day: 3 } });

async function up(t, limits = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rgp-'));
  const far = new WebSocketServer({ port: 0, host: '127.0.0.1' });
  await new Promise(ok => far.once('listening', ok));
  const heard = [];
  far.on('connection', ws => ws.on('message', m => { heard.push(JSON.parse(m)); ws.send(JSON.stringify({ t: 'echo', of: JSON.parse(m) })); }));
  const s = await start({ key: 'secret', port: 0, dir, friends: `127.0.0.1:${far.address().port}`, limits, log: () => {} });
  const at = `127.0.0.1:${s.server.address().port}`;
  t.after(() => { s.stop(); for (const c of far.clients) c.terminate(); far.close(); fs.rmSync(dir, { recursive: true, force: true }); });
  const call = async (method, what, body, token) => {
    const r = await fetch(`http://${at}/redline/api/${what}`, { method, headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body && JSON.stringify(body) });
    return { status: r.status, ...(await r.json()) };
  };
  const race = hello => new Promise(done => {
    const ws = new WebSocket(`ws://${at}/redline/net`), got = [];
    ws.on('open', () => ws.send(typeof hello === 'string' ? hello : JSON.stringify(hello)));
    ws.on('message', m => { got.push(JSON.parse(m)); done({ ws, got }); });
    ws.on('close', () => done({ ws, got }));
  });
  return { dir, call, race, heard, at, store: s.store };
}

test('names are what the friends server takes', () => {
  assert.equal(cleanName('  Zé   Carlos '), 'Zé Carlos');
  for (const bad of ['', '   ', 'a'.repeat(17), 'a\u0007b', 'a­b', '赛车', null, 7]) assert.equal(cleanName(bad), '');
});

test('a name gives a code, and the code opens the same career elsewhere', async t => {
  const { call } = await up(t);
  const a = await call('POST', 'new', { name: 'Marta' });
  assert.match(a.code, /^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$/);
  assert.equal((await call('POST', 'new', { name: 'marta' })).status, 409);
  assert.equal((await call('POST', 'new', { name: '' })).status, 400);
  assert.equal((await call('GET', 'save', null, a.token)).status, 404);
  assert.equal((await call('PUT', 'save', { rev: 0, save: SAVE }, a.token)).rev, 1);
  const b = await call('POST', 'enter', { code: a.code.toLowerCase().replaceAll('-', ' ') });
  assert.equal(b.name, 'Marta');
  assert.notEqual(b.token, a.token);
  assert.deepEqual(await call('GET', 'save', null, b.token), { status: 200, rev: 1, save: SAVE });
  assert.equal((await call('POST', 'enter', { code: 'AAAA-AAAA-AAAA' })).status, 404);
});

test('two devices never overwrite each other unseen', async t => {
  const { call } = await up(t);
  const a = await call('POST', 'new', { name: 'Rui' });
  const b = await call('POST', 'enter', { code: a.code });
  assert.equal((await call('PUT', 'save', { rev: 0, save: SAVE }, a.token)).rev, 1);
  const late = await call('PUT', 'save', { rev: 0, save: SAVE }, b.token);
  assert.equal(late.status, 409);
  assert.equal(late.rev, 1);
});

test('only careers, only your own, and not too much', async t => {
  const { call, at } = await up(t);
  const a = await call('POST', 'new', { name: 'Ana' });
  for (const save of ['no json', '[]', '{}', 'null', '{"career":5}']) assert.equal((await call('PUT', 'save', { rev: 0, save }, a.token)).status, 400, save);
  assert.equal((await call('PUT', 'save', { rev: 0, save: SAVE }, 'made-up')).status, 401);
  assert.equal((await call('GET', 'save')).status, 401);
  const big = await call('PUT', 'save', { rev: 0, save: 'x'.repeat(1.6e6) }, a.token).catch(() => ({ status: 413 }));
  assert.equal(big.status, 413);
  assert.equal((await fetch(`http://${at}/redline/api/new`, { method: 'POST', body: '{"name":"Eve"}', headers: { 'content-type': 'text/plain' } })).status, 415);
  assert.equal((await fetch(`http://${at}/redline/api/../../etc/passwd`)).status, 404);
});

test('new names are limited', async t => {
  const { call } = await up(t, { names: 2, namesPerMinute: 0 });
  assert.equal((await call('POST', 'new', { name: 'A1' })).status, 200);
  assert.equal((await call('POST', 'new', { name: 'A2' })).status, 200);
  assert.equal((await call('POST', 'new', { name: 'A3' })).status, 429);
});

test('races: a profile gets in under its own name, nobody else does, and the key stays here', async t => {
  const { call, race, heard } = await up(t, { each: 1 });
  const a = await call('POST', 'new', { name: 'Nuno' });
  const r = await race({ t: 'hello', name: 'Somebody else', key: a.token, version: 'rg' });
  assert.deepEqual(heard[0], { t: 'hello', name: 'Nuno', key: 'secret', version: 'rg' });
  const again = await race({ t: 'hello', name: 'x', key: a.code, version: 'rg' });
  assert.match(again.got[0].msg, /other windows/);
  r.ws.close();
  await new Promise(ok => setTimeout(ok, 50));
  const byCode = await race({ t: 'hello', name: 'x', key: a.code, version: 'rg' });
  assert.equal(heard.at(-1).name, 'Nuno');
  byCode.ws.close();
  const no = await race({ t: 'hello', name: 'x', key: 'guess', version: 'rg' });
  assert.equal(no.got[0].t, 'error');
  assert.ok(!JSON.stringify(no.got).includes('secret'));
  assert.deepEqual((await race('rubbish')).got, []);
  assert.equal((await race({ t: 'hello', name: 'Owner', key: 'secret', version: 'rg' })).got[0].t, 'echo');
});

test('it is all there after a restart, and nothing secret is in the file', async t => {
  const { call, dir, store } = await up(t);
  const a = await call('POST', 'new', { name: 'Bia' });
  await call('PUT', 'save', { rev: 0, save: SAVE }, a.token);
  const again = openStore(dir);
  assert.equal(again.byToken(a.token).name, 'Bia');
  assert.equal(again.load(again.byCode(a.code)), SAVE);
  const raw = fs.readFileSync(path.join(dir, 'players.json'), 'utf8');
  assert.ok(!raw.includes(a.token) && !raw.includes(a.code));
  const fresh = again.recode(again.byName('bia'));
  assert.equal(again.byCode(a.code), null);
  assert.equal(again.byCode(fresh).name, 'Bia');
  for (let i = 0; i < 12; i++) store.enter(a.code);
  assert.equal(store.byToken(a.token), null, 'the oldest device makes room');
  again.remove(again.byName('Bia'));
  assert.equal(openStore(dir).count(), 0);
  assert.deepEqual(fs.readdirSync(path.join(dir, 'saves')), []);
});
