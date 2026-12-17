'use strict';
const $ = id => document.getElementById(id);
const REGIONS = { harlan: 'Harlan County', sundown: 'Sundown Basin', minato: 'Minato Bay', alpenfeld: 'Alpenfeld', puerto: 'Puerto Sol', karsk: 'Karsk', finals: 'Grand Finals' };
const MODES = { normal: '', hardcore: 'Hardcore', legend: 'New Game+' };
let players = [];

const el = (tag, text, more = {}) => Object.assign(document.createElement(tag), text === null ? {} : { textContent: text }, more);
const when = t => t ? new Date(t).toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'short' }) : '';
const money = n => (n < 0 ? '-$' : '$') + Math.abs(n).toLocaleString('en-US');
const say = (text, bad = false) => { $('msg').textContent = text; $('msg').className = bad ? 'bad' : ''; };
const career = c => !c ? ['No career yet', ''] : ['Day ' + c.day + ', ' + money(c.money), [c.won ? 'Number 1' : c.over ? 'Career over' : REGIONS[c.region] ?? c.region, c.beaten + ' beaten', MODES[c.mode] ?? ''].filter(Boolean).join(', ')];

async function call(what, body) {
  const r = await fetch('api/players' + what, body ? { method: 'POST', headers: { 'content-type': 'application/json', 'x-admin': '1' }, body: JSON.stringify(body) } : {});
  const d = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(d.error || 'That did not work. Reload the page.');
  return d;
}

async function load() {
  players = (await call('')).players.sort((a, b) => b.seen - a.seen);
  draw();
}

function draw() {
  const q = $('q').value.trim().toLowerCase(), list = players.filter(p => p.name.toLowerCase().includes(q));
  $('count').textContent = players.length === 1 ? '1 player' : players.length + ' players';
  $('rows').replaceChildren(...list.map(row));
  document.querySelector('table').hidden = !list.length;
  $('none').hidden = !!list.length;
  $('none').textContent = players.length ? 'Nobody has that name.' : 'Nobody has played yet. Share the link: ' + location.origin + '/redline/';
}

function row(p) {
  const cell = (is, ...kids) => { const c = el('td', null); if (is) c.dataset.is = is; c.append(...kids); return c; };
  const button = (text, act) => { const b = el('button', text, { type: 'button' }); b.setAttribute('aria-label', text + ': ' + p.name); b.onclick = () => act(p).catch(e => say(e.message, true)); return b; };
  const name = [el('b', p.name)];
  if (p.online) name.push(el('small', 'Racing friends now', { className: 'on' }));
  const [big, small] = career(p.career);
  const tools = el('div', null, { className: 'tools' });
  if (p.code) tools.append(button('Copy code', copy));
  tools.append(button('New code', newCode));
  if (p.rev > 1) tools.append(button('Earlier career', earlier));
  tools.append(button('Remove', remove));
  const r = el('tr', null);
  r.append(cell('', ...name), cell('Code', p.code ? el('code', p.code) : el('span', 'Shows after a new code', { className: 'dim' })), cell('Career', big, el('small', small)),
    cell('Last here', when(p.seen)), cell('Since', when(p.created).replace(/,? \d\d?:.*$/, '')), cell('', tools));
  return r;
}

/** Asks before doing. more: what stands between the question and the buttons; act gets called on yes. */
function ask(title, text, yes, more, act) {
  $('askTitle').textContent = title;
  $('askText').textContent = text;
  $('askMore').replaceChildren(...more);
  $('yes').textContent = yes;
  $('yes').disabled = false;
  return new Promise((done, failed) => {
    $('yes').onclick = async () => { $('yes').disabled = true; try { await act(); done(); } catch (e) { failed(e); } $('ask').close(); };
    $('no').onclick = () => $('ask').close();
    $('ask').onclose = () => done();
    $('ask').showModal();
  });
}

async function copy(p) {
  try { await navigator.clipboard.writeText(p.code); say('Code of ' + p.name + ' copied.'); }
  catch { say('This page can\'t copy here. Click the code to select it, then press Ctrl+C.', true); }
}

function newCode(p) {
  const out = el('input', null, { type: 'checkbox' }), label = el('label', null);
  label.append(out, 'Also sign out every browser they use (if somebody else has their code)');
  return ask('New code for ' + p.name, 'The old code stops working. Browsers they already play in stay signed in.', 'Make a new code', [label], async () => {
    const { code } = await call('/' + p.id + '/code', { signOut: out.checked });
    await load();
    say('New code for ' + p.name + ': ' + code);
  });
}

async function earlier(p) {
  const { older } = await call('/' + p.id + '/older');
  if (!older.length) return say('No earlier career of ' + p.name + ' is kept yet.');
  const [now] = career(p.career);
  const picks = older.map((o, i) => {
    const r = el('input', null, { type: 'radio', name: 'old', value: o.n, checked: i === 0 }), l = el('label', null), [big, small] = career(o.career);
    l.append(r, big + '. ' + small + '. Saved ' + when(o.at) + '.');
    return l;
  });
  return ask('An earlier career of ' + p.name, 'Now: ' + now + '. It is kept, so you can go back to it here.', 'Bring it back', picks, async () => {
    await call('/' + p.id + '/restore', { n: Number(document.querySelector('[name=old]:checked').value) });
    await load();
    say(p.name + ' gets that career the next time they open or reload the game.');
  });
}

function remove(p) {
  const l = el('label', 'Type their name to confirm', { htmlFor: 'sure' }), i = el('input', null, { type: 'text', id: 'sure', autocomplete: 'off' });
  i.oninput = () => { $('yes').disabled = i.value.trim() !== p.name; };
  const asked = ask('Remove ' + p.name + '?', 'Their career and code are deleted. This can\'t be undone.', 'Remove', [l, i], async () => {
    await call('/' + p.id + '/remove', { name: p.name });
    await load();
    say(p.name + ' is gone.');
  });
  $('yes').disabled = true;
  return asked;
}

$('q').oninput = draw;
load().catch(e => say(e.message, true));
