// Makes the ring of a perfect shift (audio/fx: row) out of a recording that is there already and two tones made here; the race
// plays it a step higher for every one in the row:   node tools/gen_shift_sounds.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { wav } from './gen_engines.mjs';

const FX = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'audio', 'fx'), R = 22050, LEN = 0.32;

// A mono 16-bit recording as numbers from -1 to 1, with its rate.
function read(id) {
  const b = fs.readFileSync(path.join(FX, id + '.wav'));
  let at = 12, rate = R;
  while (at < b.length) {
    const name = b.toString('ascii', at, at + 4), n = b.readUInt32LE(at + 4);
    if (name === 'fmt ') rate = b.readUInt32LE(at + 12);
    if (name === 'data') return { rate, x: Float64Array.from({ length: n >> 1 }, (_, i) => b.readInt16LE(at + 8 + i * 2) / 32768) };
    at += 8 + n + (n % 2);
  }
  throw new Error(id);
}
const { rate, x } = read('clink');
const loud = x.reduce((a, v) => Math.max(a, Math.abs(v)), 1e-6);
const from = x.findIndex((v) => Math.abs(v) > loud * 0.2);  // where the metal touches
const tap = (i) => (x[Math.floor(from + (i * rate) / R)] ?? 0) / loud;

// Metal touching metal for the first moment, then a small bell: low enough to rise for two octaves and not hurt.
const n = Math.round(LEN * R);
const y = Float64Array.from({ length: n }, (_, i) => {
  const t = i / R, bell = Math.sin(2 * Math.PI * 587.33 * t) * Math.exp(-t / 0.09) + 0.35 * Math.sin(2 * Math.PI * 587.33 * 2.76 * t) * Math.exp(-t / 0.035);
  return tap(i) * 0.5 * Math.exp(-t / 0.03) + bell * 0.7 * Math.min(1, t / 0.002);
});
const top = y.reduce((a, v) => Math.max(a, Math.abs(v)), 1e-6), fade = Math.round(0.04 * R);
wav(Float32Array.from(y, (v, i) => (v / top) * 0.6 * Math.min(1, (n - i) / fade)), path.join(FX, 'row.wav'), R, false);
console.log('row', LEN.toFixed(2) + 's');
