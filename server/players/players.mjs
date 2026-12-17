// For the owner, on the server:
//   node players.mjs               everyone, and when they last played
//   node players.mjs code NAME     a new recovery code for someone who lost theirs
//   node players.mjs remove NAME   the player and their career, gone
// The last two need the service stopped meanwhile: systemctl --user stop redline-players
import net from 'node:net';
import { openStore } from './store.mjs';
const s = openStore(process.env.DATA_DIR || './data');
const [what, ...rest] = process.argv.slice(2), name = rest.join(' ');
const running = await new Promise(ok => { const c = net.connect(Number(process.env.PORT || 8425), '127.0.0.1', () => { c.destroy(); ok(true); }); c.on('error', () => ok(false)); });
if (what === 'code' || what === 'remove') {
  const p = s.byName(name);
  if (running) console.log('Stop the service first: systemctl --user stop redline-players');
  else if (!p) console.log('Nobody has that name');
  else if (what === 'code') console.log(`${p.name}: ${s.recode(p)}`);
  else { s.remove(p); console.log(`${p.name} is gone`); }
} else {
  for (const p of s.list()) console.log(p.name.padEnd(18), 'since', new Date(p.created).toISOString().slice(0, 10), ' last', new Date(p.seen).toISOString().slice(0, 16).replace('T', ' '), ` saves ${p.rev}`);
}
