// Makes the sounds of a breakdown (audio/fx: burst, blow, screech, grind, snap, starter, bark) out of the recordings that are
// there already, pitched, cut and mixed, and a little noise made here:   node tools/gen_mishap_sounds.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { wav } from './gen_engines.mjs';

const FX = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'audio', 'fx'), R = 22050;

// A mono 16-bit recording as numbers from -1 to 1.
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
// The same recording slower and lower (pitch < 1), starting `from` seconds in, `len` seconds long.
function cut(id, pitch, len, from = 0) {
  const { rate, x } = read(id), step = (rate / R) * pitch;
  return Float64Array.from({ length: Math.round(len * R) }, (_, i) => {
    const p = from * rate + i * step, k = Math.floor(p);
    return k + 1 < x.length ? x[k] + (x[k + 1] - x[k]) * (p - k) : 0;
  });
}
let seed = 11;
const rnd = () => { seed = (Math.imul(seed, 1103515245) + 12345) >>> 0; return (seed >>> 8) / 8388608 - 1; };
const make = (len, f) => Float64Array.from({ length: Math.round(len * R) }, (_, i) => f(i / R, i));
const low = (x, hz) => { const a = 1 - Math.exp((-2 * Math.PI * hz) / R); let s = 0; return x.map((v) => (s += a * (v - s))); };
function mix(len, ...layers) {  // [sound, loudness, starts at]
  const y = new Float64Array(Math.round(len * R));
  for (const [x, k, at = 0] of layers) for (let i = 0, j = Math.round(at * R); i < x.length && j < y.length; i++, j++) y[j] += x[i] * k;
  return y;
}
function save(id, x, peak, looped = false) {
  const top = x.reduce((a, v) => Math.max(a, Math.abs(v)), 1e-6), fade = looped ? 0 : Math.round(0.06 * R);
  const y = Float32Array.from(x, (v, i) => Math.tanh((v / top) * 1.3) / Math.tanh(1.3) * peak * (looped ? 1 : Math.min(1, i / 30, (x.length - i) / fade)));
  wav(y, path.join(FX, id + '.wav'), R, looped);
  console.log(id, (y.length / R).toFixed(2) + 's');
}
const hiss = (len, dies) => make(len, (t) => rnd() * Math.exp(-t / dies));
const thump = (hz, dies, len = 0.5) => make(len, (t) => Math.sin(2 * Math.PI * hz * t * (1 - 0.35 * Math.min(1, t / 0.2))) * Math.exp(-t / dies));

// A tyre: the bang, the air, then rubber slapping the wheel arch.
{
  const slap = low(make(0.05, (t) => rnd() * Math.exp(-t / 0.012)), 1400);
  const slaps = Array.from({ length: 11 }, (_, i) => [slap, 0.9 * Math.exp(-i / 8), 0.16 + i * 0.085]);
  save('burst', mix(1.2, [hiss(0.3, 0.03), 1.1], [thump(85, 0.09), 1.2], [low(hiss(0.8, 0.25), 2500), 0.4, 0.02], ...slaps), 0.9);
}
// An engine: metal through metal, pieces on the road, steam.
save('blow', mix(2.0, [hiss(0.4, 0.05), 0.9], [thump(60, 0.16, 0.8), 1.3], [cut('hammer_1', 0.55, 1.2), 1.2, 0.01], [cut('drop', 0.7, 1.4), 0.9, 0.12], [cut('clink', 0.8, 0.9), 0.6, 0.45],
  [low(make(1.7, (t) => rnd() * Math.min(1, t / 0.2) * Math.exp(-t / 0.7)), 5000), 0.35, 0.2]), 0.9);
// A turbo: the whistle tears, scrapes and runs down.
{
  let a = 0, b = 0;
  const x = make(1.5, (t) => {
    const hz = 3400 * Math.exp(-t * 1.5) + 260;
    a += (2 * Math.PI * hz) / R; b += (2 * Math.PI * hz * 1.07) / R;
    const rasp = 0.6 + 0.4 * Math.sign(Math.sin(2 * Math.PI * (70 - 34 * t) * t));
    return (Math.tanh(2.5 * Math.sin(a)) * 0.5 + Math.sin(b) * 0.3 + rnd() * 0.35) * rasp * Math.min(1, t / 0.02) * Math.exp(-t / 0.8);
  });
  save('screech', x, 0.6);
}
// Gears that don't mesh.
{
  const bites = Array.from({ length: 16 }, (_, i) => [cut('gear', 1.5 - (i % 3) * 0.12, 0.07), 0.8 - i * 0.025, i * 0.042]);
  save('grind', mix(0.95, ...bites, [low(make(0.75, (t) => rnd() * (0.5 + 0.5 * Math.sign(Math.sin(2 * Math.PI * 95 * t))) * Math.exp(-t / 0.4)), 3200), 0.6], [cut('hammer_3', 0.8, 0.5), 0.9, 0.6]), 0.8);
}
// An axle: one hard knock, and the rest of it falls.
save('snap', mix(1.1, [cut('hammer_2', 0.6, 0.8), 1.3], [thump(70, 0.1), 1.0], [hiss(0.1, 0.012), 0.7], [cut('drop', 0.85, 0.9), 0.7, 0.2]), 0.9);
// A starter motor that turns an engine over: its whine sags on every compression. Nine of them in a second, so it loops.
save('starter', make(1, (t) => {
  const beat = 2 * Math.PI * 9 * t, sag = Math.sin(beat);
  const whine = Math.tanh(1.8 * Math.sin(2 * Math.PI * 396 * t + 2.2 * sag)) * 0.4 + Math.sin(2 * Math.PI * 792 * t + 4 * sag) * 0.15;
  return whine * (0.75 - 0.25 * sag) + Math.sin(2 * Math.PI * 54 * t) * 0.35 * Math.max(0, sag) + rnd() * 0.12 * (0.6 + 0.4 * sag);
}), 0.6, true);
// Two barks.
{
  let a = 0;
  const bark = make(0.17, (t) => {
    const hz = 330 + 260 * Math.sin(Math.PI * Math.min(1, t / 0.13));
    a += (2 * Math.PI * hz) / R;
    return (Math.tanh(3 * Math.sin(a)) * 0.6 + rnd() * 0.45) * Math.sin(Math.PI * Math.min(1, t / 0.17)) ** 0.7;
  });
  save('bark', low(mix(0.75, [bark, 1], [bark, 0.85, 0.34]), 2600), 0.6);
}
