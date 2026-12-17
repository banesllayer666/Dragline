import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { WebSocketServer, WebSocket } from 'ws';
import { start, visitor } from './server.mjs';
import { openStore, cleanName } from './store.mjs';

const SAVE = JSON.stringify({ version: 4, career: { day: 3 } });

async function up(t, limits = {}, maxBytes) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rgp-'));
  const far = new WebSocketServer({ port: 0, host: '127.0.0.1' });
  await new Promise(ok => far.once('listening', ok));
  const heard = [];
  far.on('connection', ws => ws.on('message', m => { heard.push(JSON.parse(m)); ws.send(JSON.stringify({ t: 'echo', of: JSON.parse(m) })); }));
  const s = await start({ key: 'secret', port: 0, adminPort: 0, dir, friends: `127.0.0.1:${far.address().port}`, limits, maxBytes, log: () => {} });
  const at = `127.0.0.1:${s.server.address().port}`;
  t.after(() => { s.stop(); for (const c of far.clients) c.terminate(); far.close(); fs.rmSync(dir, { recursive: true, force: true }); });
  const call = async (method, what, body, token, from) => {
    const r = await fetch(`http://${at}/redline/api/${what}`, { method, headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(token ? { authorization: 'Bearer ' + token } : {}), ...(from ? { 'x-forwarded-for': from } : {}) }, body: body && JSON.stringify(body) });
    return { status: r.status, ...(await r.json()) };
  };
  const race = hello => new Promise(done => {
    const ws = new WebSocket(`ws://${at}/redline/net`), got = [];
    ws.on('open', () => ws.send(typeof hello === 'string' ? hello : JSON.stringify(hello)));
    ws.on('message', m => { got.push(JSON.parse(m)); done({ ws, got }); });
    ws.on('close', () => done({ ws, got }));
  });
  const admin = async (what, body, headers = { 'x-admin': '1', 'content-type': 'application/json' }) => {
    const r = await fetch(`http://127.0.0.1:${s.admin.address().port}${what}`, body ? { method: 'POST', headers, body: JSON.stringify(body) } : {});
    return { status: r.status, headers: r.headers, ...(String(r.headers.get('content-type')).includes('json') ? await r.json() : { text: await r.text() }) };
  };
  return { dir, call, race, heard, at, store: s.store, admin };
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

test('it is all there after a restart', async t => {
  const { call, dir, store } = await up(t);
  const a = await call('POST', 'new', { name: 'Bia' });
  await call('PUT', 'save', { rev: 0, save: SAVE }, a.token);
  const again = openStore(dir);
  assert.equal(again.byToken(a.token).name, 'Bia');
  assert.equal(again.load(again.byCode(a.code)), SAVE);
  const raw = fs.readFileSync(path.join(dir, 'players.json'), 'utf8');
  assert.ok(!raw.includes(a.token), 'a stolen file signs nobody in as a device');
  const fresh = again.recode(again.byName('bia'));
  assert.equal(again.byCode(a.code), null);
  assert.equal(again.byCode(fresh).name, 'Bia');
  for (let i = 0; i < 12; i++) store.enter(a.code);
  assert.equal(store.byToken(a.token), null, 'the oldest device makes room');
  again.remove(again.byName('Bia'));
  assert.equal(openStore(dir).count(), 0);
  assert.deepEqual(fs.readdirSync(path.join(dir, 'saves')), []);
});

test('the owner sees everyone, and can help', async t => {
  const { call, admin, at, store } = await up(t);
  const a = await call('POST', 'new', { name: 'Leo <b>' });
  const save = day => JSON.stringify({ version: 4, career: { day, money: 1200, difficulty: 'normal', world: { region: 'sundown', beaten: { harlan: ['a', 'b'] }, won: false } } });
  for (let d = 1; d <= 2; d++) { await call('PUT', 'save', { rev: d - 1, save: save(d) }, a.token); store.get(a.id).kept = 0; }
  const { players: [p] } = await admin('/api/players');
  assert.equal(p.code, a.code);
  assert.deepEqual(p.career, { day: 2, money: 1200, mode: 'normal', region: 'sundown', beaten: 2, won: false, over: false });
  assert.ok(!JSON.stringify(p).includes(a.token));

  const { older } = await admin('/api/players/' + a.id + '/older');
  assert.equal(older[0].career.day, 1);
  assert.equal((await admin('/api/players/' + a.id + '/restore', { n: 1 })).status, 200);
  const now = await call('GET', 'save', null, a.token);
  assert.equal(JSON.parse(now.save).career.day, 1);
  assert.equal(now.rev, 3, 'their browser sees there is something newer');
  assert.equal((await admin('/api/players/' + a.id + '/older')).older[0].career.day, 2, 'and the other is kept');
  assert.equal((await admin('/api/players/' + a.id + '/restore', { n: '../x' })).status, 404);

  const { code } = await admin('/api/players/' + a.id + '/code', {});
  assert.equal((await call('POST', 'enter', { code: a.code })).status, 404);
  assert.equal((await call('GET', 'me', null, a.token)).status, 200, 'the browser they play in stays');
  await admin('/api/players/' + a.id + '/code', { signOut: true });
  assert.equal((await call('GET', 'me', null, a.token)).status, 401);
  assert.equal((await call('POST', 'enter', { code })).status, 404);

  assert.equal((await admin('/api/players/' + a.id + '/remove', { name: 'leo' })).status, 400);
  assert.equal((await admin('/api/players/' + a.id + '/remove', { name: 'Leo <b>' })).status, 200);
  assert.equal((await admin('/api/players')).players.length, 0);
  assert.equal((await fetch('http://' + at + '/redline/api/players')).status, 401, 'not through the public door');
});

test('no other page can press its buttons', async t => {
  const { call, admin } = await up(t);
  const a = await call('POST', 'new', { name: 'Ivo' });
  for (const h of [{}, { 'content-type': 'application/json' }, { 'x-admin': '1', 'content-type': 'text/plain' }]) assert.equal((await admin('/api/players/' + a.id + '/remove', { name: 'Ivo' }, h)).status, 403);
  const page = await admin('/');
  assert.equal(page.headers.get('x-frame-options'), 'DENY');
  assert.match(page.text, /page\.js/);
  assert.equal((await admin('/../store.mjs')).status, 404);
});

test('where a visitor comes from', () => {
  assert.equal(visitor('127.0.0.1', '203.0.113.9'), '203.0.113.9');
  assert.equal(visitor('::ffff:127.0.0.1', '203.0.113.9'), '203.0.113.9');
  assert.equal(visitor('127.0.0.1', '198.51.100.1, 203.0.113.9'), '203.0.113.9', 'what the visitor wrote there himself is further left');
  assert.equal(visitor('127.0.0.1', '203.0.113.9, 127.0.0.1'), '203.0.113.9', 'through a tunnel on this machine');
  for (const shared of [undefined, '', '127.0.0.1', '192.168.1.7', '100.100.1.2', '::1', 'rubbish', '203.0.113.9, rubbish']) assert.equal(visitor('127.0.0.1', shared), '', String(shared));
  assert.equal(visitor('203.0.113.5', '198.51.100.1'), '203.0.113.5', 'only the web server on this machine is believed');
  assert.equal(visitor('192.168.1.7', '198.51.100.1'), '');
  assert.equal(visitor(undefined, '198.51.100.1'), '');
  assert.equal(visitor('127.0.0.1', '2001:db8:1:2:3:4:5:6'), visitor('127.0.0.1', '2001:db8:1:2::9'), 'one home');
  assert.notEqual(visitor('127.0.0.1', '2001:db8:1:2::9'), visitor('127.0.0.1', '2001:db8:1:3::9'));
});

test('one visitor cannot use up the names and codes of the others', async t => {
  const { call } = await up(t, { names: 8, namesPerMinute: 0, namesEach: 3, codes: 8, codesEach: 3 });
  const tries = from => Promise.all(Array.from({ length: 6 }, (_, i) => call('POST', 'new', { name: from.slice(0, 3) + from.slice(-2) + i }, null, from)));
  assert.equal((await tries('203.0.113.1')).filter(r => r.status === 200).length, 3);
  assert.equal((await tries('203.0.113.2')).filter(r => r.status === 200).length, 3, 'who is refused takes nothing from the rest');
  assert.equal((await tries('127.0.0.1')).filter(r => r.status === 200).length, 2, 'all together have their limit too, and only that when nobody can tell them apart');
  const guesses = [];
  for (let i = 0; i < 5; i++) guesses.push((await call('POST', 'enter', { code: 'AAAA-AAAA-AAAA' }, null, '203.0.113.1')).status);
  assert.deepEqual(guesses, [404, 404, 404, 429, 429]);
  assert.equal((await call('POST', 'enter', { code: 'AAAA-AAAA-AAAA' }, null, '203.0.113.2')).status, 404);
});

test('silent sockets keep nobody out', async t => {
  const { call, race, at } = await up(t, { waiting: 4, sockets: 2, fromOne: 3 });
  const a = await call('POST', 'new', { name: 'Ana' });
  const open = from => new Promise(ok => { const ws = new WebSocket(`ws://${at}/redline/net`, { headers: from ? { 'x-forwarded-for': from } : {} }); ws.on('open', () => ok(ws)); ws.on('error', () => ok(null)); });
  const silent = [];
  for (let i = 0; i < 9; i++) silent.push(await open());
  assert.ok(silent.every(Boolean));
  const r = await race({ t: 'hello', name: 'x', key: a.token, version: 'rg' });
  assert.equal(r.got[0].t, 'echo', 'who says their name gets in');
  await new Promise(ok => setTimeout(ok, 50));
  assert.ok(silent.filter(w => w.readyState === 1).length <= 4, 'the longest silent made room');
  const same = [];
  for (let i = 0; i < 4; i++) same.push(await open('203.0.113.1'));
  assert.equal(same.filter(Boolean).length, 3, 'so many from one address');
  assert.ok(await open('203.0.113.2'));
  r.ws.close();
  for (const w of [...silent, ...same]) w?.terminate();
});

test('too much from one player is cut off before it reaches the races', async t => {
  const { call, race, heard } = await up(t);
  const a = await call('POST', 'new', { name: 'Ana' });
  for (const [n, text] of [[400, '{}'], [12, JSON.stringify({ x: 'y'.repeat(40000) })]]) {
    const r = await race({ t: 'hello', name: 'x', key: a.token, version: 'rg' });
    heard.length = 0;
    const gone = new Promise(ok => r.ws.on('close', ok));
    for (let i = 0; i < n; i++) r.ws.send(text);
    await gone;
    assert.ok(heard.length < n && heard.length > 0, `${heard.length} of ${n}`);
  }
  const big = await race({ t: 'hello', name: 'x'.repeat(5000), key: a.token, version: 'rg' });
  assert.deepEqual(big.got, []);
});

test('a full disk: older careers go first, and what does not grow is always saved', async t => {
  const text = n => JSON.stringify({ career: { day: 1, pad: 'x'.repeat(n) } });
  const { call, store, dir } = await up(t, {}, 10000);
  const a = await call('POST', 'new', { name: 'Ana' }), b = await call('POST', 'new', { name: 'Bo' });
  let rev = 0;
  for (let i = 0; i < 3; i++) { rev = (await call('PUT', 'save', { rev, save: text(2000) }, a.token)).rev; store.get(a.id).kept = 0; }
  const onDisk = () => fs.readdirSync(path.join(dir, 'saves')).reduce((n, f) => n + fs.statSync(path.join(dir, 'saves', f)).size, 0);
  assert.equal(store.older(store.get(a.id)).length, 2);
  assert.equal(store.used(), onDisk());
  assert.equal((await call('PUT', 'save', { rev: 0, save: text(7000) }, b.token)).status, 200);
  assert.equal(store.older(store.get(a.id)).length, 0);
  assert.equal(store.used(), onDisk());
  const full = await call('PUT', 'save', { rev, save: text(5000) }, a.token);
  assert.deepEqual([full.status, full.error], [507, 'full']);
  assert.equal((await call('PUT', 'save', { rev, save: text(1990) }, a.token)).status, 200);
  assert.ok(store.used() <= 10000);
  assert.equal(store.used(), onDisk());
  assert.equal(openStore(dir).used(), onDisk(), 'counted again after a restart');
  store.remove(store.get(b.id));
  assert.equal(store.used(), onDisk());
});

test('when the place is full, only names that never saved and are long unused go', t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rgp-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const s = openStore(dir, { maxPlayers: 3 }), month = 31 * 86400e3;
  const [saved, idle, fresh] = ['Saved', 'Idle', 'Fresh'].map(n => s.create(n).player);
  s.save(saved, 0, SAVE);
  saved.seen = saved.created = idle.created = Date.now() - 2 * month;
  idle.seen = Date.now() - 1000;
  assert.equal(s.create('New').error, 'full', 'somebody who still comes by keeps the name');
  idle.seen = Date.now() - month;
  assert.equal(s.create('New').player.name, 'New');
  assert.deepEqual(s.list().map(p => p.name).sort(), ['Fresh', 'New', 'Saved']);
  assert.equal(s.create('Newer').error, 'full');
  assert.ok(fresh);
});

test('a power cut while the list is written loses nobody', t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rgp-')), file = path.join(dir, 'players.json');
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const s = openStore(dir), a = s.create('Ana');
  s.create('Bo');
  s.save(a.player, 0, SAVE);
  s.save(a.player, 1, SAVE);
  fs.writeFileSync(file, ''); // emptied by the power cut
  const again = openStore(dir), ana = again.byName('Ana');
  assert.equal(again.count(), 2);
  assert.equal(again.byCode(a.code).name, 'Ana');
  assert.equal(ana.rev, 2, 'never behind what her browser knows');
  assert.ok(fs.existsSync(file + '.bad'));
  again.create('Cy');
  fs.rmSync(file); // between the two renames
  assert.equal(openStore(dir).count(), 2);
  fs.writeFileSync(file, '{');
  fs.writeFileSync(file + '.bak', '{');
  assert.throws(() => openStore(dir), 'never starts empty over a list it can\'t read');
});

test('a missing file doesn\'t end the service', async t => {
  const { call, admin, dir, store } = await up(t);
  const a = await call('POST', 'new', { name: 'Ana' });
  for (let i = 0; i < 2; i++) { await call('PUT', 'save', { rev: i, save: SAVE }, a.token); store.get(a.id).kept = 0; }
  fs.rmSync(path.join(dir, 'saves', a.id + '.json'));
  assert.equal((await admin('/api/players/' + a.id + '/restore', { n: 1 })).status, 200);
  assert.equal((await call('GET', 'save', null, a.token)).save, SAVE);
  store.full = () => { throw new Error('disk'); };
  assert.equal((await admin('/api/players')).status, 500);
  assert.equal((await call('GET', 'me', null, a.token)).status, 200);
});

test('a preview never saves, the game that is online now does', async t => {
  const { call } = await up(t);
  const a = await call('POST', 'new', { name: 'Ana' });
  assert.equal((await call('PUT', 'save', { rev: 0, save: SAVE, build: 'redline-0160-preview' }, a.token)).status, 403);
  assert.equal((await call('PUT', 'save', { rev: 0, save: SAVE }, a.token)).status, 200);
  assert.equal((await call('PUT', 'save', { rev: 1, save: SAVE, build: 'redline-0160' }, a.token)).status, 200);
});
