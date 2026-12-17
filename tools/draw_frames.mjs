// Draws the five chassis parts (art/parts) as shaded tubes in pixels:  node tools/draw_frames.mjs
import fs from 'fs'; import zlib from 'zlib';
const W = 64, H = 56;
const crcT = [...Array(256)].map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0 });
const crc = b => { let c = ~0; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return (~c) >>> 0 };
const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(8); o.writeUInt32BE(d.length, 0); b.copy; const e = Buffer.alloc(4); e.writeUInt32BE(crc(b)); return Buffer.concat([o.subarray(0, 4), b, e]) };
function png(px, w, h) { const raw = Buffer.alloc(h * (w * 4 + 1)); for (let y = 0; y < h; y++) px.copy(raw, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4);
	const i = Buffer.alloc(13); i.writeUInt32BE(w, 0); i.writeUInt32BE(h, 4); i[8] = 8; i[9] = 6; return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', i), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]) }
// x along the car, y up, z across; seen from the front left and above
const P = ([x, y, z]) => { const a = 0.62, t = 0.42, X = x * Math.cos(a) + z * Math.sin(a), Z = -x * Math.sin(a) + z * Math.cos(a); return [X, -y * Math.cos(t) + Z * Math.sin(t) * -1, Z * Math.cos(t) + y * Math.sin(t)] };
function draw(name, tubes, marks = []) {
	const segs = tubes.map(([a, b, r, c]) => ({ a: P(a), b: P(b), r, c })), all = segs.flatMap(s => [s.a, s.b]);
	const x0 = Math.min(...all.map(p => p[0])), x1 = Math.max(...all.map(p => p[0])), y0 = Math.min(...all.map(p => p[1])), y1 = Math.max(...all.map(p => p[1]));
	const k = Math.min((W - 10) / (x1 - x0), (H - 10) / (y1 - y0)), ox = (W - (x1 - x0) * k) / 2 - x0 * k, oy = (H - (y1 - y0) * k) / 2 - y0 * k;
	const px = Buffer.alloc(W * H * 4), zb = new Float32Array(W * H).fill(-1e9), id = new Int16Array(W * H).fill(-1);
	const put = (x, y, c, f) => { const i = (y * W + x) * 4; for (let j = 0; j < 3; j++) px[i + j] = Math.max(0, Math.min(255, Math.round(c[j] * f + (f > 1.15 ? (f - 1.15) * 90 : 0)))); px[i + 3] = 255 };
	segs.forEach((s, n) => { const ax = s.a[0] * k + ox, ay = s.a[1] * k + oy, bx = s.b[0] * k + ox, by = s.b[1] * k + oy, dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy || 1;
		for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const t = Math.max(0, Math.min(1, ((x + .5 - ax) * dx + (y + .5 - ay) * dy) / l)), ex = x + .5 - ax - t * dx, ey = y + .5 - ay - t * dy, d = Math.hypot(ex, ey);
			if (d > s.r) continue; const z = s.a[2] + (s.b[2] - s.a[2]) * t + Math.sqrt(Math.max(0, s.r * s.r - d * d)) / k * .5, i = y * W + x; if (z < zb[i]) continue; zb[i] = z; id[i] = n;
			const lit = (-ex * .45 - ey * .9) / s.r; put(x, y, s.c, lit > .45 ? 1.45 : lit > -.1 ? 1 : lit > -.6 ? .68 : .48) } });
	for (const [p, c] of marks) { const q = P(p), x = Math.round(q[0] * k + ox), y = Math.round(q[1] * k + oy); for (const [i, j, f] of [[0, 0, 1.3], [1, 0, .9], [0, 1, .8]]) if (x + i >= 0 && x + i < W && y + j >= 0 && y + j < H) put(x + i, y + j, c, f) }
	const out = Buffer.from(px), dark = [12, 12, 20]; for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { if (px[(y * W + x) * 4 + 3]) continue; if ([[1, 0], [-1, 0], [0, 1], [0, -1]].some(([i, j]) => x + i >= 0 && x + i < W && y + j >= 0 && y + j < H && px[((y + j) * W + x + i) * 4 + 3])) { const i = (y * W + x) * 4; out[i] = dark[0]; out[i + 1] = dark[1]; out[i + 2] = dark[2]; out[i + 3] = 255 } }
	fs.writeFileSync(new URL(`../art/parts/${name}.png`, import.meta.url), png(out, W, H)) }
const steel = [128, 136, 152], red = [196, 44, 40], blue = [58, 104, 190], dim = [86, 92, 106], gold = [214, 160, 60], weld = [255, 176, 64];
const both = f => [1, -1].flatMap(z => f(z));
draw('frame_connectors', [...both(z => [[[-2.2, 0, z * .8], [2.2, 0, z * .8], 2.9, red], [[-2.5, 0, z * .8], [-2.1, 0, z * .8], 4, dim], [[2.1, 0, z * .8], [2.5, 0, z * .8], 4, dim]]), [[-.5, 0, -.8], [.5, 0, .8], 1.8, red]]);
const hoop = (x, w, h, c, r) => [[[x, 0, w], [x, h * .78, w * .95], r, c], [[x, h * .78, w * .95], [x, h, w * .72], r, c], [[x, h, w * .72], [x, h, -w * .72], r, c], [[x, h, -w * .72], [x, h * .78, -w * .95], r, c], [[x, h * .78, -w * .95], [x, 0, -w], r, c]];
const feet = (x, w) => both(z => [[[x - .12, 0, z * w], [x + .12, 0, z * w], 3.1, dim]]);
draw('roll_bar', [...hoop(0, 1, 1.75, red, 2.1), ...both(z => [[[0, 1.6, z * .75], [-1.7, .35, z * .7], 1.8, red], [[-1.75, .35, z * .7], [-1.6, .35, z * .7], 2.9, dim]]), [[0, 1.5, .85], [0, .1, -.9], 1.7, red], [[0, .75, .97], [0, .75, -.97], 1.7, red], ...feet(0, 1)]);
const cage = c => [...hoop(0, 1, 1.75, c, 1.8), ...both(z => [[[0, 1.72, z * .75], [1.5, 1.6, z * .7], 1.7, c], [[1.5, 1.6, z * .7], [2.35, .85, z * .9], 1.7, c], [[2.35, .85, z * .9], [2.4, 0, z * .95], 1.7, c], [[0, .95, z], [2.35, .3, z * .95], 1.5, c], [[0, .3, z], [2.3, .75, z * .93], 1.5, c], [[0, 1.6, z * .75], [-1.6, .35, z * .7], 1.6, c]]), [[1.5, 1.6, .7], [1.5, 1.6, -.7], 1.7, c], [[0, 1.5, .85], [0, .1, -.9], 1.5, c], [[2.35, .85, .9], [2.35, .85, -.9], 1.5, c]];
draw('roll_cage', [...cage(blue), ...feet(0, 1), ...feet(2.4, .95)]);
draw('tube_chassis', [...cage(gold).map(([a, b, r, c]) => [a, b, 1.35, c]), ...both(z => [[[-3, .1, z * .6], [4.3, .1, z * .55], 1.5, gold], [[-3, .75, z * .55], [0, .95, z * .9], 1.3, gold], [[-3, .1, z * .6], [-3, .75, z * .55], 1.3, gold], [[2.35, .85, z * .9], [4.3, .55, z * .5], 1.3, gold], [[4.3, .55, z * .5], [4.3, .1, z * .55], 1.3, gold], [[-3, .75, z * .55], [-1.4, .1, z * .6], 1.1, gold], [[2.4, .1, z * .55], [4.3, .55, z * .5], 1.1, gold]]), ...[-3, -1.4, .1, 2.4, 4.3].map(x => [[x, .1, .58], [x, .1, -.58], 1.2, gold]), [[-3, .75, .55], [-3, .75, -.55], 1.2, gold], [[4.3, .55, .5], [4.3, .55, -.5], 1.2, gold]]);
const body = [...both(z => [[[-2.4, 0, z], [2.6, 0, z], 2.6, steel], [[-.9, 0, z], [-.7, 1.5, z * .8], 2, steel], [[.5, 0, z], [.45, 1.6, z * .8], 1.8, steel], [[1.5, 0, z], [1.6, .75, z * .95], 2, steel], [[1.6, .75, z * .95], [.95, 1.6, z * .8], 1.7, steel], [[.95, 1.6, z * .8], [-.75, 1.55, z * .8], 2, steel], [[-.75, 1.55, z * .8], [-1.7, .8, z * .9], 1.9, steel], [[-2.4, .7, z * .9], [-1.7, .8, z * .9], 1.9, steel], [[-2.4, .7, z * .9], [-2.4, 0, z], 2, steel], [[1.6, .75, z * .95], [2.6, .6, z * .9], 1.9, steel], [[2.6, .6, z * .9], [2.6, 0, z], 2, steel]]), ...[-2.4, 2.6].map(x => [[x, 0, 1], [x, 0, -1], 2, steel]), [[.95, 1.6, .8], [.95, 1.6, -.8], 1.8, steel], [[-.75, 1.55, .8], [-.75, 1.55, -.8], 1.8, steel]];
const beads = []; for (let i = 0; i <= 12; i++) beads.push([[-2.4 + i * .41, .04, 1.02], weld]); for (let i = 0; i <= 5; i++) beads.push([[-.9 + i * .04, i * .3, 1 - i * .04], weld], [[1.5 + i * .02, i * .15, .99], weld], [[.5, i * .32, 1 - i * .04], weld]);
draw('welded_shell', body, beads);
