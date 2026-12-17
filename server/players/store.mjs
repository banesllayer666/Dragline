// Players of the browser version: a name, a recovery code and the career they last saved. No passwords.
// Only hashes of codes and device tokens are kept (players.json); careers are files of their own (saves/<id>.json).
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

export function openStore(dir, { maxPlayers = 2000 } = {}) {
  fs.mkdirSync(path.join(dir, 'saves'), { recursive: true });
  const file = path.join(dir, 'players.json');
  let db = { players: {}, tokens: {}, codes: {} };
  try { db = JSON.parse(fs.readFileSync(file, 'utf8')); } catch (e) { if (e.code !== 'ENOENT') throw e; }

  const write = (f, text) => { // whole or not at all
    fs.writeFileSync(f + '.tmp', text, { mode: 0o600 });
    fs.renameSync(f + '.tmp', f);
  };
  const flush = () => write(file, JSON.stringify(db));
  const saveFile = (id, old = 0) => path.join(dir, 'saves', id + (old ? '.' + old : '') + '.json');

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
    db.codes[p.code] = p.id;
    return code;
  }

  return {
    count: () => Object.keys(db.players).length,
    list: () => Object.values(db.players).map(({ id, name, created, seen, rev }) => ({ id, name, created, seen, rev })),
    byToken: t => (typeof t === 'string' && t && db.players[db.tokens[hash(t)]]) || null,
    byCode: c => (bare(c).length === 12 && db.players[db.codes[hash(bare(c))]]) || null,
    byName: n => Object.values(db.players).find(p => p.name.toLowerCase() === String(n).toLowerCase()) ?? null,
    /** {player, token, code}, or {error}. */
    create(name) {
      const n = cleanName(name);
      if (!n) return { error: 'name' };
      if (this.byName(n)) return { error: 'taken' };
      if (this.count() >= maxPlayers) return { error: 'full' };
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
      const token = newToken(p);
      flush();
      return { player: p, token };
    },
    /** For the owner: a new code for someone who lost theirs. Their devices stay in. */
    recode(p) { const code = giveCode(p); flush(); return code; },
    remove(p) {
      for (const t of p.tokens) delete db.tokens[t];
      delete db.codes[p.code];
      delete db.players[p.id];
      for (let i = 0; i <= KEEP; i++) fs.rmSync(saveFile(p.id, i), { force: true });
      flush();
    },
    load(p) {
      if (!p.rev) return null;
      try { return fs.readFileSync(saveFile(p.id), 'utf8'); } catch { return null; }
    },
    /** Keeps a career if it follows the one we have: the new number, or null when another device saved meanwhile. */
    save(p, rev, text) {
      if (rev !== p.rev) return null;
      // The older ones stay an hour apart, so a bad evening can be undone and not just the last click.
      if (Date.now() - (p.kept ?? 0) > 3.6e6) {
        for (let i = KEEP; i > 0; i--) if (fs.existsSync(saveFile(p.id, i - 1))) fs.copyFileSync(saveFile(p.id, i - 1), saveFile(p.id, i));
        p.kept = Date.now();
      }
      write(saveFile(p.id), text);
      p.rev++;
      p.seen = Date.now();
      flush();
      return p.rev;
    },
  };
}
