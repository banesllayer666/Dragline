import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import { createRequire } from 'node:module';
const { choose, isPreview } = createRequire(import.meta.url)('./player.js');

test('which career a browser starts with', () => {
  const is = (a, want, why) => assert.equal(choose({ id: 'me', have: 'me', known: 4, server: 4, ...a }), want, why);
  is({}, 'keep', 'nothing new on the server');
  is({ server: 6 }, 'cloud', 'played on another device since');
  is({ server: null }, 'keep', 'the server is down: go on here');
  is({ have: null, server: 9, known: 0 }, 'cloud', 'a new browser');
  is({ have: null, server: 0, known: 0 }, 'fresh', 'a new player');
  is({ have: 'guest', server: 0, known: 0 }, 'keep', 'a career begun without a name comes along');
  is({ have: 'guest', server: 3, known: 0 }, 'cloud', 'but never over a saved one');
  is({ have: 'other', server: 0, known: 7 }, 'fresh', "never somebody else's");
  is({ have: 'other', server: 2, known: 7 }, 'cloud');
  is({ have: 'other', server: null, known: 7 }, 'fresh');
  is({ id: null, have: 'guest' }, 'keep');
  is({ id: null, have: 'me' }, 'fresh', 'a guest does not get the last player\'s career');
});

test("the preview keeps to itself", () => {
  assert.ok(isPreview("/redline/preview/"));
  assert.ok(isPreview("/redline/preview/index.html"));
  assert.ok(!isPreview("/redline/play/"));
  assert.ok(isPreview("/redline/%70review/"), "however the address is written");
  assert.ok(isPreview("/redline/Preview"));
  assert.ok(isPreview("/redline/play/", "preview"), "or by what the build says");
  assert.ok(isPreview("/redline/play/", "redline-0160-preview"));
  assert.ok(!isPreview("/redline/play/%", "redline-0160", undefined));
});

/** The page around player.js: what it asks the server, and what it keeps. */
function page({ path = '/redline/play/', meta = null, src = 'https://x/redline/play/redline-0160.player.js', kept = {}, answer }) {
  const asked = [], opened = [], said = [];
  class IDBFactory { open(name) { opened.push(name); } }
  const window = { indexedDB: new IDBFactory() };
  const c = { window, IDBFactory, AbortController, URL, setTimeout, clearTimeout, addEventListener() {},
    location: { pathname: path, reload() {} },
    document: { currentScript: { src }, querySelector: () => meta && { content: meta } },
    localStorage: { getItem: k => kept[k] ?? null, setItem(k, v) { kept[k] = String(v); }, removeItem(k) { delete kept[k]; } },
    fetch: async (url, o) => { const a = { on: o.method + ' ' + url.split('/').pop(), body: o.body && JSON.parse(o.body) }; asked.push(a); const r = answer(a); if (!r) throw new Error('offline'); return { status: r.status, json: async () => r }; } };
  vm.runInNewContext(fs.readFileSync(new URL('./player.js', import.meta.url), 'utf8'), c);
  return { window, kept, asked, opened, said, ready: () => window.Player.ready(t => said.push(t)) };
}
const ANA = JSON.stringify({ id: 'a1', name: 'Ana', token: 't', code: 'c' });
const wait = ms => new Promise(ok => setTimeout(ok, ms));

test('a preview never writes to the real career, whichever way it is known', async () => {
  for (const how of [{ path: '/redline/preview/' }, { path: '/redline/%70review/' }, { meta: 'preview' }, { src: 'https://x/redline/play/redline-0160-preview.player.js' }]) {
    const p = page({ ...how, kept: { redline_player: ANA, redline_have: 'a1', redline_known: '4' }, answer: () => ({ status: 200, rev: 7, save: 'S' }) });
    const r = await p.ready();
    assert.equal(r.take, 'cloud');
    assert.equal(p.window.redline.save, 'S');
    p.window.redline.saved('NEW');
    await wait(1700);
    assert.deepEqual(p.asked.map(a => a.on), ['GET save'], JSON.stringify(how));
    p.window.indexedDB.open('/userfs');
    assert.deepEqual(p.opened, ['preview/userfs']);
    assert.deepEqual([p.kept.redline_have, p.kept.redline_known, p.kept.redline_preview_have], ['a1', '4', 'a1']);
  }
});

test('the real page saves, and says which build it is', async () => {
  const p = page({ kept: { redline_player: ANA, redline_have: 'a1', redline_known: '7' }, answer: () => ({ status: 200, rev: 7 }) });
  assert.equal((await p.ready()).take, 'keep');
  p.window.redline.saved('NEW');
  await wait(1700);
  assert.deepEqual(p.asked.at(-1), { on: 'PUT save', body: { rev: 7, save: 'NEW', build: 'redline-0160' } });
  p.window.indexedDB.open('/userfs');
  assert.deepEqual(p.opened, ['/userfs']);
});

test('a preview that could not fetch the career tries again the next time', async () => {
  const kept = { redline_player: ANA };
  let p = page({ path: '/redline/preview/', kept, answer: () => null });
  assert.equal((await p.ready()).take, 'fresh');
  assert.equal(p.said.length, 1);
  p = page({ path: '/redline/preview/', kept, answer: () => ({ status: 200, rev: 1, save: 'S' }) });
  assert.equal((await p.ready()).take, 'cloud');
  p = page({ path: '/redline/preview/', kept, answer: () => ({ status: 200, rev: 1, save: 'S' }) });
  assert.equal((await p.ready()).take, 'keep', 'from then on the one tried out here');
  p = page({ path: '/redline/preview/', kept: { redline_player: ANA }, answer: () => ({ status: 404 }) });
  assert.equal((await p.ready()).take, 'fresh');
  assert.equal(p.kept.redline_preview_have, 'a1', 'there is none: begin here');
  p = page({ path: '/redline/preview/', kept: { redline_player: ANA }, answer: () => ({ status: 401 }) });
  assert.equal((await p.ready()).gone, true);
});
