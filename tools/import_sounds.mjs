// Cuts the free recordings (docs/sound-credits.md says whose) to what the game uses and makes the few that have to follow
// the car (turbo, blower, tyres, wind, nitrous): audio/fx and audio/ambience.
//   node tools/import_sounds.mjs <folder with the recordings> <folder with playwright>
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { wav } from './gen_engines.mjs';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..'), [src, pw] = process.argv.slice(2);
const FS = 22050, W = 'x/workshop/workshop/workshop - ', K = 'x/kenney_interfaceSounds/Audio/';
// name: [file, from s (or "hit": just before the loudest knock), length s, peak]
const CUTS = {
  start: ['src/generic_car_startengine.wav', 0, 2.0, 0.8], stop: ['src/car_engine_turning_off_0.ogg', 0, 2.2, 0.6], horn: ['src/car_horn_0.ogg', 0, 1.4, 0.6],
  gear: ['x/all-in-one_0/gear07.wav', 'hit', 0.4, 0.8], door_open: ['src/car_door_open_0.ogg', 0, 1.2, 0.7], door_close: ['src/car_door_close_0.ogg', 0, 1.3, 0.8],
  hood_open: ['src/car_hood_open_0.ogg', 0, 1.4, 0.7], hood_close: ['src/car_hood_close_0.ogg', 0, 1.4, 0.8],
  ratchet_1: [W + 'ratchet1.wav', 'hit', 1.1, 0.7], ratchet_2: [W + 'ratchet2.wav', 'hit', 1.1, 0.7], ratchet_3: [W + 'clink2.wav', 'hit', 0.8, 0.7],
  hammer_1: [W + 'metal hammering.wav', 'hit', 1.0, 0.7], hammer_2: [W + 'metal hammering 3.wav', 'hit', 1.0, 0.7], hammer_3: [W + 'dull hammering.wav', 'hit', 1.0, 0.7],
  drill: [W + 'drill short 1.wav', 0, 2.0, 0.6], drop: [W + 'metal drop.wav', 'hit', 1.0, 0.7], clink: [W + 'clink.wav', 'hit', 0.8, 0.6],
  step_1: ['src/01-footstep.ogg', 0, 0.6, 0.6], step_2: ['src/02-footstep.ogg', 0, 0.6, 0.6], step_3: ['src/03-footstep.ogg', 0, 0.6, 0.6],
  cash: ['src/snd_purchase_0.mp3', 0, 1.4, 0.6], coin: ['src/coin_drop.ogg', 0, 1.2, 0.6],
  click_1: [K + 'click_002.ogg', 0, 0.2, 0.7], click_2: [K + 'click_004.ogg', 0, 0.2, 0.7], open: [K + 'open_001.ogg', 0, 0.5, 0.6], close: [K + 'close_001.ogg', 0, 0.5, 0.6],
  error: [K + 'error_004.ogg', 0, 0.5, 0.6], good: [K + 'confirmation_001.ogg', 0, 0.7, 0.6], lamp: [K + 'tick_001.ogg', 0, 0.2, 0.7], go: [K + 'bong_001.ogg', 0, 0.6, 0.8],
  cheer: ['src/crowd_shouting.ogg', 2, 4.0, 0.7], applause: ['src/applause-clapping-church-crowd-immersive-preview.ogg', 3, 4.5, 0.6],
};
// name: [file, from s, length s, loudness]; the end is faded into the start.
const LOOPS = {
  crickets: ['src/crickets-oneloop.mp3', 1, 14, 0.06], rain: ['src/amb_rain_loop_1.ogg', 1, 12, 0.1], city: ['src/gatve_Varniu_2.ogg', 2, 22, 0.09], sea: ['src/jasinski-wave-prev.ogg', 0, 16, 0.09],
  birds: ['src/birds-isaiah658.ogg', 2, 20, 0.06], wind: ['src/wind_background_noise_2_01.mp3', 3, 16, 0.08], cave: ['src/atmo.mp3', 1, 12, 0.08], crowd: ['src/crowd_shouting.ogg', 0.5, 14, 0.09],
  workshop: [W + 'tool rummaging.wav', 0, 18, 0.05],
};

const { firefox } = createRequire(import.meta.url)(path.join(pw, 'playwright'));
const browser = await firefox.launch({ headless: true });
const page = await browser.newPage();
async function decode(file) {
  const b64 = await page.evaluate(async ([data, rate]) => {
    const bytes = Uint8Array.from(atob(data), (c) => c.charCodeAt(0));
    const buf = await new OfflineAudioContext(1, 1, rate).decodeAudioData(bytes.buffer);
    const mono = new Float32Array(buf.length);
    for (let c = 0; c < buf.numberOfChannels; c++) buf.getChannelData(c).forEach((v, i) => (mono[i] += v / buf.numberOfChannels));
    const u8 = new Uint8Array(mono.buffer);
    let s = '';
    for (let i = 0; i < u8.length; i += 32768) s += String.fromCharCode(...u8.subarray(i, i + 32768));
    return btoa(s);
  }, [fs.readFileSync(path.join(src, file)).toString('base64'), FS]);
  const b = Buffer.from(b64, 'base64');
  return new Float32Array(b.buffer, b.byteOffset, b.length / 4);
}
const rms = (x) => Math.sqrt(x.reduce((a, v) => a + v * v, 0) / x.length) || 1;
const out = (dir, id, pcm, rate, looped) => wav(pcm, path.join(ROOT, 'audio', dir, id + '.wav'), rate, looped);

for (const [id, [file, from, len, peak]] of Object.entries(CUTS)) {
  const x = await decode(file);
  let at = 0;
  if (from === 'hit') {
    let best = 0;
    for (let i = 0; i < x.length - 200; i += 100) {
      const e = rms(x.subarray(i, i + 200)) * (i < x.length - len * FS * 0.6 ? 1 : 0.3);
      if (e > best) { best = e; at = i; }
    }
    at = Math.max(0, at - Math.round(0.02 * FS));
  } else {
    at = Math.round(from * FS);
    while (from === 0 && at < x.length - 1 && Math.abs(x[at]) < 0.012) at++;  // no wait before it
  }
  const y = Float32Array.from(x.subarray(at, at + Math.round(len * FS))), top = y.reduce((a, v) => Math.max(a, Math.abs(v)), 0.001), fade = Math.min(y.length, Math.round(Math.min(0.25, len * 0.35) * FS));
  for (let i = 0; i < y.length; i++) y[i] *= (peak / top) * Math.min(1, i / 40) * Math.min(1, (y.length - i) / fade);
  out('fx', id, y, FS, false);
  console.log(id, (y.length / FS).toFixed(2) + 's', 'of', (x.length / FS).toFixed(1));
}
for (const [id, [file, from, len, loud]] of Object.entries(LOOPS)) {
  const x = await decode(file), a = Math.round(from * FS), f = Math.round(1.5 * FS), n = Math.min(Math.round(len * FS), x.length - a - f);
  const y = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / f;
    y[i] = i < f ? x[a + i] * Math.sin((t * Math.PI) / 2) + x[a + n + i] * Math.cos((t * Math.PI) / 2) : x[a + i];
  }
  const k = loud / rms(y);
  out('ambience', id, y.map((v) => Math.tanh(v * k * 1.2) / 1.2), FS, true);
  console.log('loop', id, (n / FS).toFixed(1) + 's');
}
await browser.close();

// --- what follows the car --------------------------------------------------------------------------------------
let seed = 7;
const rnd = () => { seed = (Math.imul(seed, 1103515245) + 12345) >>> 0; return (seed >>> 8) / 8388608 - 1; };
const band = (x, hz, q, rate) => {
  const w = (2 * Math.PI * hz) / rate, al = Math.sin(w) / (2 * q), a0 = 1 + al, y = new Float64Array(x.length);
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let k = 0; k < 2; k++) for (let i = 0; i < x.length; i++) { const v = x[i], r = (al * (v - x2) + 2 * Math.cos(w) * y1 - (1 - al) * y2) / a0; x2 = x1; x1 = v; y2 = y1; y1 = r; y[i] = r; }
  return y;
};
const noise = (n) => Float64Array.from({ length: n }, rnd);
const level = (x, k) => { const r = rms(x); return x.map((v) => (v / r) * k); };
const add = (...l) => l[0].map((_, i) => l.reduce((a, x) => a + x[i], 0));
const R = 32000, one = R;  // loops of one second: every whole number of Hz fits
const tone = (hz, k, n = one) => Float64Array.from({ length: n }, (_, i) => k * Math.sin((2 * Math.PI * hz * i) / R));
// A compressor wheel: a thin whistle with air in it.
out('fx', 'turbo', level(add(tone(5200, 0.5), tone(5230, 0.3), tone(10400, 0.12), level(band(noise(one), 5200, 6, R), 0.35)), 0.12), R, true);
// Two meshing rotors, made at 4,000 revs: 16 and 32 pulses a turn.
out('fx', 'blower', level(add(tone(1067, 0.7), tone(2133, 0.5), tone(533, 0.25), tone(3200, 0.2), level(band(noise(one), 1067, 5, R), 0.2)), 0.13), R, true);
// Rubber that slips and grabs: a wavering cry of a few close notes.
{
  const y = new Float64Array(one * 2);
  let a = 0, b = 0;
  for (let i = 0; i < y.length; i++) {
    const t = i / y.length, wob = 1 + 0.02 * Math.sin(2 * Math.PI * 5 * t) + 0.012 * Math.sin(2 * Math.PI * 17 * t);
    a += (2 * Math.PI * 880 * wob) / R; b += (2 * Math.PI * 1190 * wob) / R;
    y[i] = Math.tanh(2 * Math.sin(a)) * 0.5 + Math.tanh(1.6 * Math.sin(b)) * 0.3;
  }
  const f = 3000;
  const z = add(y, level(band(noise(y.length), 1500, 1.2, R), 0.3));
  for (let i = 0; i < f; i++) z[i] = z[i] * Math.sin((i / f) * Math.PI / 2) + z[z.length - f + i] * Math.cos((i / f) * Math.PI / 2);
  out('fx', 'squeal', level(z.slice(0, z.length - f), 0.16), R, true);
}
const seamless = (x) => { const f = 4000, y = x.slice(0, x.length - f); for (let i = 0; i < f; i++) y[i] = x[i] * Math.sin((i / f) * Math.PI / 2) + x[y.length + i] * Math.cos((i / f) * Math.PI / 2); return y; };
out('fx', 'nos', seamless(level(add(band(noise(one * 2), 4200, 0.8, R), level(band(noise(one * 2), 900, 1.5, R), 0.2)), 0.14)), R, true);
out('fx', 'wind', seamless(level(add(band(noise(one * 3), 320, 0.6, R), level(band(noise(one * 3), 1100, 0.8, R), 0.25)), 0.16)), R, true);
// The valve that lets the boost out when you lift: a sneeze with a flutter.
{
  const n = Math.round(R * 0.5), x = add(level(band(noise(n), 2600, 1.1, R), 0.5), level(band(noise(n), 900, 2, R), 0.3));
  out('fx', 'blowoff', level(x.map((v, i) => v * Math.exp(-i / (R * 0.1)) * (0.6 + 0.4 * Math.sign(Math.sin((2 * Math.PI * 27 * i) / R)) * Math.exp(-i / (R * 0.2))) * Math.min(1, i / 200)), 0.16), R, false);
}
console.log('made the rest');
