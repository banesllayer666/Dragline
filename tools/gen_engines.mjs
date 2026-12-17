// Makes the engine sounds (audio/engines/*.wav and data/engine_sounds.json): node tools/gen_engines.mjs [layout ...]
//
// Every layout is built from what makes it sound the way it does: how many cylinders fire in two turns of the crank, at
// which angles, and through which of its exhaust pipes. Each loop holds a whole number of those two-turn cycles at a known
// engine speed, so the game can play it at (revs now / revs of the loop) and the sound turns exactly as fast as the engine.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const FS = 32000;
const even = (n) => Array.from({ length: n }, (_, i) => (720 / n) * i);

// fire: crank angles. bank: which pipe each goes out of. pipe: metres of the two pipes. peaks: what the silencer lets
// ring [Hz, sharpness, how much]. sharp: how short a bang is. noise: hiss of the gas. mech: tick of the valve gear.
export const LAYOUTS = {
  i2: { name: 'Twin', fire: even(2), bank: [0, 0], pipe: [1.5, 1.5], peaks: [[130, 3, 1.1], [420, 3, 0.7]], sharp: 1.0, noise: 0.25, mech: 0.5, rough: 0.14 },
  i3: { name: 'Inline three', fire: even(3), bank: [0, 0, 0], pipe: [1.35, 1.35], peaks: [[170, 3, 0.9], [520, 3, 0.8]], sharp: 1.0, noise: 0.25, mech: 0.3, rough: 0.1 },
  i4: { name: 'Inline four', fire: even(4), bank: [0, 0, 0, 0], pipe: [1.2, 1.2], peaks: [[220, 3, 0.8], [640, 4, 0.9], [1500, 4, 0.35]], sharp: 1.1, noise: 0.3, mech: 0.3, rough: 0.07 },
  i5: { name: 'Inline five', fire: even(5), bank: [0, 0, 0, 0, 0], pipe: [1.15, 1.15], peaks: [[190, 3, 0.9], [560, 4, 1.1], [1250, 4, 0.4]], sharp: 1.1, noise: 0.28, mech: 0.22, rough: 0.12 },
  i6: { name: 'Inline six', fire: even(6), bank: [0, 0, 0, 0, 0, 0], pipe: [1.0, 1.0], peaks: [[260, 3, 0.7], [780, 5, 1.2], [1900, 5, 0.5]], sharp: 1.2, noise: 0.22, mech: 0.18, rough: 0.035 },
  v6: { name: 'V6', fire: even(6), bank: [0, 1, 0, 1, 0, 1], pipe: [1.05, 1.5], peaks: [[170, 3, 1.0], [430, 3, 1.0], [980, 4, 0.5]], sharp: 1.0, noise: 0.34, mech: 0.2, rough: 0.12 },
  flat4: { name: 'Flat four', fire: even(4), bank: [0, 0, 1, 1], pipe: [0.9, 1.75], peaks: [[95, 3, 1.3], [260, 3, 0.9], [700, 3, 0.4]], sharp: 0.9, noise: 0.28, mech: 0.35, rough: 0.12 },
  flat6: { name: 'Flat six', fire: even(6), bank: [0, 1, 0, 1, 0, 1], pipe: [0.85, 0.95], peaks: [[310, 3, 0.8], [900, 4, 1.1], [2300, 5, 0.6]], sharp: 1.3, noise: 0.32, mech: 0.4, rough: 0.05 },
  v8: { name: 'V8', fire: even(8), bank: [0, 1, 1, 0, 1, 0, 0, 1], pipe: [1.25, 1.6], peaks: [[85, 3, 1.5], [190, 3, 1.1], [480, 3, 0.5]], sharp: 0.8, noise: 0.3, mech: 0.2, rough: 0.12 },
  v8_flat: { name: 'Flat-plane V8', fire: even(8), bank: [0, 1, 0, 1, 0, 1, 0, 1], pipe: [0.95, 1.1], peaks: [[300, 3, 0.8], [850, 4, 1.1], [1800, 4, 0.6]], sharp: 1.3, noise: 0.3, mech: 0.2, rough: 0.05 },
  v10: { name: 'V10', fire: even(10), bank: [0, 1, 0, 1, 0, 1, 0, 1, 0, 1], pipe: [0.8, 1.0], peaks: [[380, 3, 0.8], [1150, 4, 1.2], [2600, 5, 0.6]], sharp: 1.4, noise: 0.26, mech: 0.16, rough: 0.05 },
  v12: { name: 'V12', fire: even(12), bank: [0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1], pipe: [0.7, 0.78], peaks: [[520, 3, 0.7], [1500, 5, 1.2], [3200, 5, 0.8]], sharp: 1.5, noise: 0.18, mech: 0.12, rough: 0.02 },
  rotary: { name: 'Twin-rotor rotary', fire: even(4), bank: [0, 0, 0, 0], pipe: [1.7, 1.7], peaks: [[240, 2, 0.6], [1050, 3, 1.0], [2700, 3, 1.0]], sharp: 2.2, noise: 0.5, mech: 0.05, rough: 0.1 },
};
// The speeds the loops are made at, under power and with the throttle shut.
const ON = [900, 1600, 2600, 4000, 6000, 8600];
const OFF = [1100, 2600, 5200];

function dice(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// A filter over a loop: run round twice to settle, kept the third time, so the end meets the start.
function round(x, step) {
  const y = new Float64Array(x.length);
  for (let k = 0; k < 3; k++) for (let i = 0; i < x.length; i++) y[i] = step(x[i]);
  return y;
}
function lowpass(x, hz) {
  const a = 1 - Math.exp((-2 * Math.PI * hz) / FS);
  let s = 0;
  return round(x, (v) => (s += a * (v - s)));
}
const highpass = (x, hz) => {
  const l = lowpass(x, hz);
  return x.map((v, i) => v - l[i]);
};
function bandpass(x, hz, q) {
  const w = (2 * Math.PI * Math.min(hz, FS * 0.45)) / FS, al = Math.sin(w) / (2 * q), a0 = 1 + al;
  const b0 = al / a0, a1 = (-2 * Math.cos(w)) / a0, a2 = (1 - al) / a0;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  return round(x, (v) => {
    const y = b0 * (v - x2) - a1 * y1 - a2 * y2;
    x2 = x1; x1 = v; y2 = y1; y1 = y;
    return y;
  });
}
// A pipe open at the far end: what goes out comes back upside down, duller every time.
function pipe(x, metres, back) {
  const n = Math.max(2, Math.round(((2 * metres) / 480) * FS)), line = new Float64Array(n);
  let at = 0, dull = 0;
  return round(x, (v) => {
    dull += 0.42 * (line[at] - dull);
    const y = v - back * dull;
    line[at] = y;
    at = (at + 1) % n;
    return y;
  });
}
const rms = (x) => Math.sqrt(x.reduce((a, v) => a + v * v, 0) / x.length);

export function loop(id, rpm, load) {
  const L = LAYOUTS[id], rnd = dice([...id].reduce((a, c) => a * 31 + c.charCodeAt(0), 7) + rpm);
  const cycles = Math.max(8, Math.round((rpm / 120) * 0.42));
  const n = Math.round((cycles * 120 * FS) / rpm);
  const perDeg = n / (cycles * 720);
  const banks = [new Float64Array(n), new Float64Array(n)], gas = new Float64Array(n), tick = new Float64Array(n);
  const own = L.fire.map(() => 1 + (rnd() - 0.5) * 2 * L.rough);
  const rise = 0.00022 * FS / L.sharp, fall = (26 * perDeg + 0.0009 * FS) / L.sharp;
  for (let c = 0; c < cycles; c++)
    L.fire.forEach((deg, k) => {
      const amp = own[k] * (1 + (rnd() - 0.5) * (load > 0.5 ? 0.06 : 0.3));
      const at = (c * 720 + deg) * perDeg;
      const i0 = Math.ceil(at), len = Math.ceil(fall * 7);
      for (let j = 0; j < len; j++) {
        const t = i0 + j - at, i = (i0 + j) % n;
        const p = (1 - Math.exp(-t / rise)) * Math.exp(-t / fall);
        banks[L.bank[k]][i] += amp * p;
        gas[i] += amp * p * p;
      }
      // Valves closing: two little knocks a firing.
      for (const d of [70, 250]) {
        const v = Math.round((c * 720 + deg + d) * perDeg) % n;
        for (let j = 0; j < 40; j++) tick[(v + j) % n] += (rnd() - 0.5) * Math.exp(-j / 9);
      }
    });
  const mix = new Float64Array(n);
  banks.forEach((b, k) => {
    if (!L.bank.includes(k)) return;
    const mean = b.reduce((a, v) => a + v, 0) / n;
    const y = pipe(b.map((v) => v - mean), L.pipe[k], 0.62);
    for (let i = 0; i < n; i++) mix[i] += y[i] * (k ? 0.85 : 1);
  });
  const unit = (x, k) => { const r = rms(x) || 1; return x.map((v) => (v / r) * k); };
  let out = unit(lowpass(mix, load > 0.5 ? 2600 : 700), 0.75);
  for (const [hz, q, k] of L.peaks) {
    const b = unit(bandpass(mix, hz, q), k * (load > 0.5 ? 0.75 : hz < 400 ? 0.5 : 0.12));
    out = out.map((v, i) => v + b[i]);
  }
  const white = Float64Array.from({ length: n }, () => rnd() * 2 - 1);
  const hiss = unit(bandpass(white.map((v, i) => v * gas[i]), 1900 + rpm * 0.14, 0.7), L.noise * 0.62 * (0.35 + rpm / 9000) * (load > 0.5 ? 1 : 0.35));
  const roar = unit(bandpass(white.map((v, i) => v * (0.4 + gas[i])), 420, 0.9), load > 0.5 ? 0.22 : 0.05);
  const ticks = unit(highpass(tick, 2500), L.mech * 0.16 * (rpm < 2000 ? 1.4 : 1));
  out = out.map((v, i) => v + hiss[i] + roar[i] + ticks[i]);
  const drive = load > 0.5 ? 0.95 : 0.6;  // loud pipes flatten the tops
  out = lowpass(highpass(out.map((v) => Math.tanh(v * drive * 0.62)), 38), 5200);
  const mids = highpass(out, 260);  // small speakers have to hear it too
  out = out.map((v, i) => v + mids[i] * 0.9);
  return { pcm: unit(out, load > 0.5 ? 0.24 : 0.17), rpm: (cycles * 120 * FS) / n, cycles };
}

// An electric motor: the pole pairs' hum and the inverter over it, locked to its speed as well.
function electric(rpm, load) {
  const turns = Math.max(16, Math.round((rpm / 60) * 0.42)), n = Math.round((turns * 60 * FS) / rpm), out = new Float64Array(n);
  for (const [order, k] of [[4, 0.3], [8, 1], [16, 0.45], [24, 0.5], [48, 0.22], [72, 0.1]]) {
    const f = (order * turns) / n;
    if (f > 0.42) continue;
    for (let i = 0; i < n; i++) out[i] += k * Math.sin(2 * Math.PI * f * i + order * 1.7) * (1 + 0.12 * Math.sin((2 * Math.PI * turns * i) / n));
  }
  const r = rms(out);
  return { pcm: out.map((v) => (v / r) * (load > 0.5 ? 0.16 : 0.09)), rpm: (turns * 60 * FS) / n, cycles: turns / 2 };
}

export function wav(pcm, file, rate = FS, looped = true) {
  const n = pcm.length, smpl = looped ? 68 : 0, b = Buffer.alloc(44 + n * 2 + smpl);
  b.write('RIFF', 0); b.writeUInt32LE(b.length - 8, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(rate, 24); b.writeUInt32LE(rate * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(pcm[i] * 32767))), 44 + i * 2);
  if (looped) {  // says where the loop is, for the importer
    const o = 44 + n * 2;
    b.write('smpl', o); b.writeUInt32LE(60, o + 4); b.writeUInt32LE(Math.round(1e9 / rate), o + 16); b.writeUInt32LE(60, o + 20); b.writeUInt32LE(1, o + 36);
    b.writeUInt32LE(0, o + 52); b.writeUInt32LE(n - 1, o + 56);
  }
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, b);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const only = process.argv.slice(2), meta = {};
  for (const id of [...Object.keys(LAYOUTS), 'electric']) {
    meta[id] = { name: id === 'electric' ? 'Electric motor' : LAYOUTS[id].name, cylinders: id === 'electric' ? 0 : LAYOUTS[id].fire.length, on: [], off: [] };
    for (const [set, speeds, load] of [['on', ON, 1], ['off', OFF, 0]])
      for (const rpm of speeds) {
        const l = id === 'electric' ? electric(rpm * 1.4, load) : loop(id, rpm, load), file = `${id}_${set}_${rpm}.wav`;
        if (!only.length || only.includes(id)) wav(l.pcm, path.join(ROOT, 'audio/engines', file));
        meta[id][set].push({ file, rpm: Math.round(l.rpm * 10000) / 10000, cycles: l.cycles, frames: l.pcm.length });
      }
  }
  fs.writeFileSync(path.join(ROOT, 'data/engine_sounds.json'), JSON.stringify({ rate: FS, layouts: meta }, null, '\t') + '\n');
  console.log('engines:', Object.keys(meta).length, 'layouts');
}
