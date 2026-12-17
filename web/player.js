// Who is playing in this browser, and where their career is. The page (shell.html) shows the forms; the game reads
// window.redline (src/core/web.gd) and gives every save to window.redline.saved(text).
// The service behind /redline/api is server/players.
(function (root) {
  'use strict';
  const API = '/redline/api/';

  /** What the game starts with: "cloud" (the server's career), "keep" (the one in this browser) or "fresh" (none).
   *  have: whose career is in this browser (a player's id, "guest" or null); known: the last number both agreed on. */
  function choose({ id, have, known, server }) {
    if (!id) return have === 'guest' ? 'keep' : 'fresh';
    if (server === null) return have === id || have === 'guest' ? 'keep' : 'fresh'; // the server doesn't answer
    if (have === id) return server > known ? 'cloud' : 'keep';
    if (server > 0) return 'cloud';
    return have === 'guest' ? 'keep' : 'fresh'; // a career begun without a name comes along
  }
  /** The preview of the next version lives under .../preview/. It starts from a copy of your career and never touches the real one. */
  const isPreview = (path, ...signs) => { // in the address, however it is written, or in what the build says about itself
    let plain = path;
    try { plain = decodeURIComponent(path); } catch { /* as it is */ }
    return /\/preview(\/|$)/i.test(plain) || signs.some(s => /preview/i.test(s ?? ''));
  };
  if (typeof module !== 'undefined') { module.exports = { choose, isPreview }; return; }

  // tools/build.ps1 -Preview writes <meta name="redline-build" content="preview"> into the page and names its files "...-preview".
  const BUILD = document.querySelector('meta[name="redline-build"]')?.content || (document.currentScript?.src ?? '').split('/').pop().replace(/\.player\.js.*$/, '');
  const PREVIEW = isPreview(location.pathname, BUILD);
  if (PREVIEW && root.indexedDB) { // the game keeps its files in here: give the preview a place of its own
    const open = IDBFactory.prototype.open;
    IDBFactory.prototype.open = function (name, ...version) { return open.call(this, 'preview' + name, ...version); };
  }
  const key = k => 'redline_' + (PREVIEW && k !== 'player' ? 'preview_' : '') + k;
  const mem = {
    get(k) { try { return localStorage.getItem(key(k)); } catch { return null; } },
    set(k, v) { try { v === null ? localStorage.removeItem(key(k)) : localStorage.setItem(key(k), v); } catch { /* private window */ } },
  };
  const me = () => { try { return JSON.parse(mem.get('player')); } catch { return null; } };

  async function call(method, what, body, token, keepalive = false) {
    const stop = new AbortController(), t = setTimeout(() => stop.abort(), 15000);
    try {
      const r = await fetch(API + what, { method, keepalive, signal: stop.signal,
        headers: { ...(body ? { 'content-type': 'application/json' } : {}), ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body && JSON.stringify(body) });
      const d = await r.json().catch(() => ({}));
      return { ...d, status: r.status };
    } catch { return { status: 0 }; } finally { clearTimeout(t); }
  }

  const WHY = { taken: 'Somebody already has that name. If it is you, use your code.', name: 'Use 1 to 16 letters, numbers and simple signs.', code: 'No player has that code. Check it once more.',
    busy: 'Too many people at once. Try again in a minute.', full: 'There is no room for new players.', saveFull: 'There is no room on the server. Your career is saved in this browser only.', notCopied: 'Your career could not be fetched, so this preview starts without it. Reload the page to try again.' };
  const why = r => WHY[r.error] ?? (r.status === 0 || r.status >= 500 ? 'The player service does not answer. You can still play without a name.' : 'That did not work.');

  const Player = {
    me,
    async create(name) { const r = await call('POST', 'new', { name }); if (r.status !== 200) return { error: why(r) }; mem.set('player', JSON.stringify({ id: r.id, name: r.name, token: r.token, code: r.code })); return { player: me() }; },
    async enter(code) {
      const r = await call('POST', 'enter', { code });
      if (r.status !== 200) return { error: why(r) };
      const neat = code.toUpperCase().replace(/[^A-Z0-9]/g, '').replace(/(.{4})(?=.)/g, '$1-');
      mem.set('player', JSON.stringify({ id: r.id, name: r.name, token: r.token, code: neat }));
      return { player: me() };
    },
    forget() { mem.set('player', null); },

    /** The preview: a copy of the career on the server the first time, after that the one tried out here. Nothing goes back. */
    async tryOut(p, have, toast) {
      let who = p?.id ?? 'guest';
      let take = have === who ? 'keep' : 'fresh', save = null;
      if (p && have !== who) {
        const r = await call('GET', 'save', null, p.token);
        if (r.status === 401) { Player.forget(); return { gone: true }; }
        if (r.status === 200) { save = r.save; take = 'cloud'; }
        else if (r.status !== 404) { who = null; toast(WHY.notCopied); } // (404: there is none yet)
      }
      mem.set('have', who);
      root.redline = { player: p ? { name: p.name, code: p.code, token: p.token } : null, take, save, push: false, saved() {},
        change() { mem.set('have', null); location.reload(); } };
      return { take };
    },

    /** Gets everything ready for the game; toast(text) tells what goes wrong later. */
    async ready(toast) {
      const p = me(), have = mem.get('have');
      if (PREVIEW) return Player.tryOut(p, have, toast);
      let server = null, save = null;
      if (p) {
        const r = await call('GET', 'me', null, p.token);
        if (r.status === 401) { Player.forget(); return { gone: true }; }
        if (r.status === 200) server = r.rev;
      }
      let take = choose({ id: p?.id ?? null, have, known: Number(mem.get('known') ?? 0), server });
      if (take === 'cloud') {
        const r = await call('GET', 'save', null, p.token);
        if (r.status === 200) { save = r.save; server = r.rev; mem.set('known', String(r.rev)); mem.set('unsent', null); }
        else take = have === p.id ? 'keep' : 'fresh';
      } else if (have !== (p?.id ?? 'guest')) mem.set('known', String(server ?? 0));
      mem.set('have', p?.id ?? 'guest');

      let waiting = null, timer = 0, busy = false, off = !p;
      const send = async (last = false) => {
        clearTimeout(timer); timer = 0;
        if (off || busy || waiting === null) return;
        const text = waiting;
        busy = true;
        const r = await call('PUT', 'save', { rev: Number(mem.get('known') ?? 0), save: text, build: BUILD }, p.token, last && text.length < 60000);
        busy = false;
        if (r.status === 200) {
          mem.set('known', String(r.rev));
          if (waiting === text) { waiting = null; mem.set('unsent', null); } else timer = setTimeout(send, 1500);
        } else if (r.status === 409) { off = true; toast('This career went on somewhere else. Reload the page to continue from there.'); }
        else if (r.status === 507) { off = true; toast(WHY.saveFull); }
        else if (r.status === 400 || r.status === 401 || r.status === 403 || r.status === 413) { off = true; toast('Your career is no longer saved on the server, only in this browser.'); }
        else timer = setTimeout(send, 20000); // later, when the server is back
      };
      addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') send(true); });
      addEventListener('pagehide', () => send(true));
      root.redline = {
        player: p ? { name: p.name, code: p.code, token: p.token } : null, take, save,
        push: !!p && take === 'keep' && (mem.get('unsent') === '1' || server === 0),
        saved(text) { waiting = text; mem.set('unsent', '1'); if (!timer && !off) timer = setTimeout(send, 1500); },
        change() { Promise.resolve(send(true)).then(() => { Player.forget(); location.reload(); }); },
      };
      return { take };
    },
  };
  root.Player = Player;
})(typeof window === 'undefined' ? globalThis : window);
