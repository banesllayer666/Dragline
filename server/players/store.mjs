// Players of the browser version: a name, a recovery code and the career they last saved. No passwords.
// Device tokens are kept as hashes. The code is kept as it is too, so the owner can read it out to someone who lost it
// (admin.mjs); it never goes to other players. Careers are files of their own (saves/<id>.json).
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // nothing that looks like something else
const hash = s => crypto.createHash('sha256').update(s).digest('hex');
const newCode = () => Array.from({ length: 12 }, () => ALPHABET[crypto.randomInt(32)]).join('').replace(/(.{4})(?=.)/g, '$1-');
const bare = s => String(s ?? '').toUpperCase().replace(/[^A-Z0-9]/g, '');

export const MAX_NAME = 16; // as on the friends server
export const MAX_DEVICES = 10;
export const KEEP = 3; // older careers kept beside the last one
export const UNUSED_MS = 30 * 86400e3; // a name that never saved anything may go after this, when there is no room for new ones

/** The name as the friends server takes it, or ''. */
export function cleanName(v) {
  const n = typeof v === 'string' ? v.trim().replace(/\s+/g, ' ') : '';
  if (!n || [...n].length > MAX_NAME) return '';
  for (const ch of n) {
    const c = ch.codePointAt(0);
    if (c < 32 || (c >= 127 && c < 161) || c === 173 || c > 591) return '';
  }
  return n;
}

/** What a career is like, in a few words for the owner's list. */
export function summary(text) {
  try {
    const c = JSON.parse(text).career, n = v => Number.isFinite(v) ? Math.trunc(v) : 0;
    const beaten = Object.values(c.world?.beaten ?? {}).reduce((a, l) => a + (Array.isArray(l) ? l.length : 0), 0);
    return { day: n(c.day), money: n(c.money), mode: String(c.difficulty ?? '').slice(0, 12), region: String(c.world?.region ?? '').slice(0, 16), beaten, won: c.world?.won === true, over: c.over === true };
  } catch { return null; }
}

export function openStore(dir, { maxPlayers = 2000, maxBytes = 500e6, log = () => {} } = {}) {
  fs.mkdirSync(path.join(dir, 'saves'), { recursive: true });
  const file = path.join(dir, 'players.json');
  let db = null, broken = null;
  for (const f of [file, file + '.bak']) {
    try {
      const d = JSON.parse(fs.readFileSync(f, 'utf8'));
      if (!d?.players || !d.tokens || !d.codes) throw new Error('not the list of players');
      db = d;
    } catch (e) { if (e.code !== 'ENOENT') broken ??= e; continue; }
    if (f !== file) { // the list before the last change: whoever saved then is one behind, so everybody gets theirs from here once more
      log('players.json could not be read; using the one before it');
      if (fs.existsSync(file)) fs.renameSync(file, file + '.bad');
      for (const p of Object.values(db.players)) if (p.rev) p.rev++;
    }
    break;
  }
  if (!db && broken) throw broken;
  db ??= { players: {}, tokens: {}, codes: {} };

  const write = (f, text, old = '') => { // whole or not at all, also when the power goes; old: where the one it replaces goes
    try {
      const to = fs.openSync(f + '.tmp', 'w', 0o600);
      try { fs.writeFileSync(to, text); fs.fsyncSync(to); } finally { fs.closeSync(to); }
      if (old && fs.existsSync(f)) fs.renameSync(f, old);
      fs.renameSync(f + '.tmp', f);
    } catch (e) { fs.rmSync(f + '.tmp', { force: true }); throw e; }
  };
  const flush = () => write(file, JSON.stringify(db), file + '.bak');
  const saveFile = (id, old = 0) => path.join(dir, 'saves', id + (old ? '.' + old : '') + '.json');

  // What the careers take on the disk: player -> the size of the last one and of the older ones.
  const sizes = new Map();
  const sizesOf = p => { if (!sizes.has(p.id)) sizes.set(p.id, Array.from({ length: KEEP + 1 }, (_, n) => fs.statSync(saveFile(p.id, n), { throwIfNoEntry: false })?.size ?? 0)); return sizes.get(p.id); };
  let used = Object.values(db.players).reduce((a, p) => a + sizesOf(p).reduce((x, y) => x + y, 0), 0);
  const setSize = (p, n, to) => { const s = sizesOf(p); used += to - s[n]; s[n] = to; };
  /** Makes room by giving up one older career, of whoever was here longest ago. False: there are none left. */
  function reclaim() {
    const p = Object.values(db.players).filter(x => sizesOf(x).slice(1).some(Boolean)).sort((a, b) => a.seen - b.seen)[0];
    if (!p) return false;
    const n = sizesOf(p).findLastIndex(Boolean);
    fs.rmSync(saveFile(p.id, n), { force: true });
    setSize(p, n, 0);
    return true;
  }

  function newToken(p) {
    const token = crypto.randomBytes(24).toString('base64url');
    p.tokens.push(hash(token));
    db.tokens[hash(token)] = p.id;
    while (p.tokens.length > MAX_DEVICES) delete db.tokens[p.tokens.shift()];
    return token;
  }
  function giveCode(p) {
    if (p.code) delete db.codes[p.code];
    const code = newCode();
    p.code = hash(bare(code));
    p.codeText = code;
    db.codes[p.code] = p.id;
    return code;
  }

  return {
    count: () => Object.keys(db.players).length,
    list: () => Object.values(db.players).map(({ id, name, created, seen, rev }) => ({ id, name, created, seen, rev })),
    /** Everyone as the owner sees them. */
    full() {
      return Object.values(db.players).map(p => {
        if (p.rev && !p.sum) p.sum = summary(this.load(p));
        return { id: p.id, name: p.name, code: p.codeText ?? null, created: p.created, seen: p.seen, rev: p.rev, devices: p.tokens.length, career: p.sum ?? null };
      });
    },
    get: id => db.players[id] ?? null,
    /** They are here now; written down at most every five minutes. */
    here(p) { if (Date.now() - p.seen > 3e5) { p.seen = Date.now(); flush(); } },
    byToken: t => (typeof t === 'string' && t && db.players[db.tokens[hash(t)]]) || null,
    byCode: c => (bare(c).length === 12 && db.players[db.codes[hash(bare(c))]]) || null,
    byName: n => Object.values(db.players).find(p => p.name.toLowerCase() === String(n).toLowerCase()) ?? null,
    /** {player, token, code}, or {error}. */
    create(name) {
      const n = cleanName(name);
      if (!n) return { error: 'name' };
      if (this.byName(n)) return { error: 'taken' };
      if (this.count() >= maxPlayers) {
        const unused = Object.values(db.players).filter(p => !p.rev && Math.max(p.seen, p.created) < Date.now() - UNUSED_MS).sort((a, b) => a.seen - b.seen)[0];
        if (!unused) return { error: 'full' };
        this.remove(unused);
      }
      const p = { id: crypto.randomBytes(8).toString('hex'), name: n, created: Date.now(), seen: Date.now(), rev: 0, tokens: [], code: null };
      db.players[p.id] = p;
      const token = newToken(p), code = giveCode(p);
      flush();
      return { player: p, token, code };
    },
    enter(code) {
      const p = this.byCode(code);
      if (!p) return null;
      p.seen = Date.now();
      p.codeText ??= bare(code).replace(/(.{4})(?=.)/g, '$1-'); // from before codes were kept
      const token = newToken(p);
      flush();
      return { player: p, token };
    },
    /** For the owner: a new code for someone who lost theirs. Their devices stay in. */
    recode(p) { const code = giveCode(p); flush(); return code; },
    /** Every browser has to ask for the code again. */
    signOut(p) { for (const t of p.tokens.splice(0)) delete db.tokens[t]; flush(); },
    /** The careers kept beside the last one, newest first: [{n, at, career}]. */
    older(p) {
      const out = [];
      for (let n = 1; n <= KEEP; n++) {
        try { out.push({ n, at: fs.statSync(saveFile(p.id, n)).mtimeMs, career: summary(fs.readFileSync(saveFile(p.id, n), 'utf8')) }); } catch { /* not kept yet */ }
      }
      return out;
    },
    /** An older career becomes the last one; the one it replaces is kept in its place. */
    restore(p, n) {
      if (![1, 2, 3].includes(n) || !fs.existsSync(saveFile(p.id, n))) return false;
      const old = fs.readFileSync(saveFile(p.id, n), 'utf8'), now = this.load(p);
      if (now !== null) write(saveFile(p.id, n), now);
      write(saveFile(p.id), old);
      if (now !== null) setSize(p, n, Buffer.byteLength(now));
      setSize(p, 0, Buffer.byteLength(old));
      p.rev++;
      p.sum = summary(old);
      flush();
      return true;
    },
    remove(p) {
      for (const t of p.tokens) delete db.tokens[t];
      delete db.codes[p.code];
      delete db.players[p.id];
      for (let i = 0; i <= KEEP; i++) { fs.rmSync(saveFile(p.id, i), { force: true }); setSize(p, i, 0); }
      sizes.delete(p.id);
      flush();
    },
    load(p) {
      if (!p.rev) return null;
      try { return fs.readFileSync(saveFile(p.id), 'utf8'); } catch { return null; }
    },
    /** How much the careers take on the disk. */
    used: () => used,
    /** Keeps a career if it follows the one we have: the new number, null when another device saved meanwhile, or 'full'. */
    save(p, rev, text) {
      if (rev !== p.rev) return null;
      const size = Buffer.byteLength(text), s = sizesOf(p);
      // The older ones stay an hour apart, so a bad evening can be undone and not just the last click.
      let keep = Date.now() - (p.kept ?? 0) > 3.6e6;
      while (used + size - s[keep ? KEEP : 0] > maxBytes) if (!reclaim()) { if (!keep) break; keep = false; }
      if (used + size - s[0] > maxBytes && !keep && size > s[0]) return 'full'; // a career that doesn't grow can always be saved
      if (keep) {
        for (let i = KEEP; i > 0; i--) if (fs.existsSync(saveFile(p.id, i - 1))) { fs.copyFileSync(saveFile(p.id, i - 1), saveFile(p.id, i)); setSize(p, i, s[i - 1]); }
        p.kept = Date.now();
      }
      write(saveFile(p.id), text);
      setSize(p, 0, size);
      p.rev++;
      p.sum = summary(text);
      p.seen = Date.now();
      try { flush(); } catch (e) { p.rev--; throw e; } // not saved, so the page tries again with the same number
      return p.rev;
    },
  };
}
