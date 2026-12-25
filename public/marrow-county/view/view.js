// Draws the Frames of FORMAT.md with nothing but arithmetic: no WebGL, no libraries.
//   Pass one writes, for every pixel, how near the nearest thing is and which face of what it is. Pass two works out the
// light on just those faces (every other row; the rows between go halfway). Pass three lays glass, water and rain over the
// top, and pass four smooths the steps out of every edge.
//   draw(k) shows how things stood k of the way from the frame before the last to the last: 1, or nothing, is the last.
import { SHAPES, SMOOTH, LESS, BOX, patterns, patternOf, modelOf } from './shapes.js';
import { makeBodies } from './bodies.js';

const NEAR = 0.07, RIGS = 4096, SEEN_MAX = 40000;
const { min, max, abs, sqrt, floor, ceil, hypot } = Math;
const lin = c => c <= 0 ? 0 : Math.pow(c, 2.2);
const NEG = -1e9;
const rows = x => Array.isArray(x) ? x : x && typeof x === 'object' ? Object.values(x) : []; // (an empty Lua table comes out as {})
const SKINNED = /^(you|arms|survivor|fresh|resident|crusted|dowser|stander|lodger|wrack|goat)_|^(doorman|wendigo)$/;

export async function loadGround(base) {
  const read = async name => {
    const url = new URL(name, base);
    if (url.protocol === 'file:') { const fs = await import('node:' + 'fs/promises'); const b = await fs.readFile(url); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); }
    const r = await fetch(url); if (!r.ok) throw new Error(name + ' ' + r.status); return r.arrayBuffer();
  };
  const [j, bin] = await Promise.all([read('ground.json'), read('ground.bin')]);
  return { ...JSON.parse(new TextDecoder().decode(j)), bin };
}

// `ground`: what loadGround gives, the address of the folder it's in, or nothing (then it's looked for in ../data/)
export async function createView(canvas, { ground } = {}) {
  if (ground === undefined) ground = new URL('../data/', import.meta.url).href;
  if (typeof ground === 'string') ground = await loadGround(/^[a-z]+:/.test(ground) ? ground : new URL(ground.replace(/\/?$/, '/'), globalThis.document ? document.baseURI : import.meta.url).href);
  return new View(canvas, ground);
}

class View {
  constructor(canvas, ground) {
    this.canvas = canvas; this.stats = { ms: 0, tris: 0, w: 0, h: 0, prims: 0 };
    this.level = 0.6; this.tall = 0; this.auto = true; this.ema = 0; this.held = 0;
    this.cam = [0, 20, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]; this.fov = 70; this.lights = []; this.sea = null; this.t = 0;
    this.camA = this.camB = this.cam; this.fovA = this.fovB = 70; this.tA = this.tB = 0; this.lightsA = this.lightsB = this.lights; this.rigs = new Map(); this.live = []; this.moving = []; this.blent = -1; this.came = 0; this.apart = 1000 / 30; this.shown = true; this.mixed = new Float64Array(12);
    this.lift = 1; this.gain = 1.2;
    this.room(24000); this.top = RIGS; this.free = []; this.parts = new Map(); this.rigTop = 0;
    this.sight(null);
    // patterns, one after another
    const pat = patterns(); let n = 0; for (const p of pat) for (const m of p) n += m.length;
    this.pat = new Float32Array(n); this.patAt = new Int32Array(pat.length * 4); n = 0; pat.forEach((p, k) => p.forEach((m, l) => { this.pat.set(m, n); this.patAt[k * 4 + l] = n; n += m.length; }));
    // bright enough for a screen: a soft shoulder, then gamma
    this.tone = new Uint8Array(4097); for (let i = 0; i <= 4096; i++) { const v = i / 1024 * 1.25; this.tone[i] = min(255, Math.round(255 * Math.pow(v * (1 + v / 12) / (1 + v), 1 / 2.2))); }
    // (the same, ready to go in a pixel, and with room at the top so nothing has to be checked on the way)
    this.toR = new Int32Array(16384); this.toG = new Int32Array(16384); this.toB = new Int32Array(16384); for (let i = 0; i < 16384; i++) { const v = this.tone[min(4096, i)]; this.toR[i] = v; this.toG[i] = v << 8; this.toB[i] = 0xff000000 | v << 16; }
    this.haze = new Float32Array(257);
    this.QX = new Float64Array(64); this.QY = new Float64Array(64); this.CV = new Float64Array(64 * 3); this.KX = new Float64Array(64); this.KY = new Float64Array(64); this.KZ = new Float64Array(64);
    this.TX = new Float64Array(64); this.TY = new Float64Array(64); this.TZ = new Float64Array(64);
    this.seen = new Int32Array(SEEN_MAX); this.keys = new Float32Array(SEEN_MAX); this.order = new Int32Array(SEEN_MAX); this.bins = new Int32Array(513); this.cd = new Float32Array(2048); this.ci = new Int32Array(2048); this.wet = new Float32Array(4 * 4096); this.gaps = new Float64Array(512); this.lit = new Float64Array(3);
    this.body = makeBodies((kind, x, y, z, a, hx, hy, hz, col, pat, glow) => { if (this.rigTop < RIGS - 1) this.set(this.rigTop++, kind, x, y, z, a, hx, hy, hz, lin((col >> 16) / 255), lin((col >> 8 & 255) / 255), lin((col & 255) / 255), pat, 0, glow, 0); });
    this.land(ground);
    if (canvas) { this.ctx = canvas.getContext('2d', { alpha: false }); this.small = globalThis.document ? document.createElement('canvas') : new OffscreenCanvas(8, 8); this.sctx = this.small.getContext('2d', { alpha: false }); this.resize(canvas.width, canvas.height); }
    else this.size(426, 240);
  }

  // room for so many prims
  room(n) {
    const grow = (k, T, by = 1) => { const a = new T(n * by); if (this[k]) a.set(this[k]); this[k] = a; };
    grow('C', Float32Array, 3); grow('A', Float32Array, 9); grow('H', Float32Array, 3); grow('COL', Float32Array, 3); grow('RAD', Float32Array); grow('KIND', Uint8Array); grow('PAT', Uint8Array); grow('TR', Float32Array); grow('GLOW', Float32Array); grow('LOD', Uint8Array);
    this.cap = n;
  }
  set(i, kind, x, y, z, a, hx, hy, hz, r, g, b, pat, t, glow, lod) {
    const { C, A, H, COL } = this, i3 = i * 3, i9 = i * 9;
    C[i3] = x; C[i3 + 1] = y; C[i3 + 2] = z; for (let k = 0; k < 9; k++) A[i9 + k] = a[k];
    H[i3] = max(1e-3, abs(hx)); H[i3 + 1] = max(1e-3, abs(hy)); H[i3 + 2] = max(1e-3, abs(hz));
    if (hy < 0) for (let k = 0; k < 6; k++) A[i9 + k] = -A[i9 + k]; // (upside down)
    COL[i3] = r; COL[i3 + 1] = g; COL[i3 + 2] = b; this.KIND[i] = kind; this.PAT[i] = pat; this.TR[i] = t; this.GLOW[i] = glow; this.LOD[i] = lod;
    this.RAD[i] = kind === BOX || kind > 3 && SMOOTH[kind] !== 1 ? hypot(hx, hy, hz) : max(abs(hx), abs(hy), abs(hz));
    if (kind === 1 || kind === 2) this.RAD[i] = hypot(hx, hy, hz);
  }

  // Taking a Frame in ---------------------------------------------------------------------------------------------------
  apply(f) {
    this.camA = this.camB; this.fovA = this.fovB; this.tA = this.tB; this.lightsA = this.lightsB;
    if (f.t !== undefined) this.tB = this.t = f.t;
    if (f.cam) this.camB = this.cam = f.cam; if (f.fov) this.fovB = this.fov = f.fov;
    if (f.sky) this.sight(f.sky);
    if (f.sea !== undefined && f.sea !== null) this.sea = f.sea;
    for (const p of this.moving) if (p.k !== 1) { p.k = 1; this.place(p, p.to, 0); } // (wherever they'd got to, that's where they were going)
    this.moving.length = 0;
    if (f.gone) for (const id of rows(f.gone)) this.drop(id);
    if (f.add) for (const p of rows(f.add)) this.add(p);
    if (f.move) { const m = f.move; for (let i = 0; i < (m.length || 0); i += 13) {
      const p = this.parts.get(m[i]); if (!p || !p.at.length) continue;
      const was = p.to; if (!p.from) p.from = new Float64Array(12); for (let j = 0; j < 12; j++) { p.from[j] = was[j]; was[j] = m[i + 1 + j]; }
      p.k = 0; if (abs(was[0] - p.from[0]) + abs(was[1] - p.from[1]) + abs(was[2] - p.from[2]) > 9) p.from.set(was); this.moving.push(p);
    } }
    if (f.lights) this.lights = this.lightsB = rows(f.lights);
    if (f.rigs) {
      const live = this.live; live.length = 0;
      for (const r of rows(f.rigs)) {
        const names = Object.keys(r.bones || {}); let q = this.rigs.get(r.id);
        if (!q || q.names.length !== names.length || q.names[0] !== names[0]) {
          q = { id: r.id, names, from: new Float64Array(names.length * 12), to: new Float64Array(names.length * 12), now: new Float64Array(names.length * 12), body: { id: r.id, bones: {} }, seen: 0 };
          names.forEach((n, i) => { q.body.bones[n] = q.now.subarray(i * 12, i * 12 + 12); q.to.set(r.bones[n], i * 12); });
        }
        const t = q.from; q.from = q.to; q.to = t; for (let i = 0; i < names.length; i++) { const b = r.bones[names[i]], o = i * 12; for (let j = 0; j < 12; j++) t[o + j] = b[j]; }
        if (names.length && abs(t[0] - q.from[0]) + abs(t[1] - q.from[1]) + abs(t[2] - q.from[2]) > 9) q.from.set(t);
        q.body.kind = r.kind; q.body.mesh = r.mesh; q.body.look = r.look; q.body.col = r.col; q.body.s = r.s; live.push(q);
      }
      this.rigs.clear(); for (const q of live) this.rigs.set(q.id, q);
    }
    const at = now(), gap = at - this.came; this.came = at; if (gap < 400) this.apart += (gap - this.apart) * (gap < this.apart ? 0.4 : 0.2); else this.apart = 1000 / 30;
    this.blent = -1; this.shown = false;
  }
  // everything that moves, k of the way from where it was to where it is
  blend(k) {
    if (this.blent === k) return; this.blent = k;
    const a = this.camA, b = this.camB, far = abs(b[0] - a[0]) + abs(b[1] - a[1]) + abs(b[2] - a[2]) > 12, u = far ? 1 : k;
    this.cam = u === 1 ? b : between(a, b, u, new Float64Array(12)); this.fov = this.fovA + (this.fovB - this.fovA) * u; this.t = this.tA + (this.tB - this.tA) * k;
    for (const p of this.moving) if (p.k !== k) { p.k = k; this.place(p, k === 1 ? p.to : between(p.from, p.to, k, this.mixed), 0); }
    this.rigTop = 0;
    for (const q of this.live) { const { from, to, now: at } = q; if (u === 1) at.set(to); else for (let i = 0; i < to.length; i++) at[i] = from[i] + (to[i] - from[i]) * u; this.body(q.body); }
    const la = this.lightsA, lb = this.lightsB;
    this.lights = u === 1 || la === lb ? lb : lb.map((l, i) => { const o = la[i]; if (!o || o.range !== l.range || !o.spot !== !l.spot || abs(o.p[0] - l.p[0]) + abs(o.p[1] - l.p[1]) + abs(o.p[2] - l.p[2]) > 5) return l; const m = (x, y) => [x[0] + (y[0] - x[0]) * u, x[1] + (y[1] - x[1]) * u, x[2] + (y[2] - x[2]) * u]; return { p: m(o.p, l.p), col: l.col, range: l.range, bright: o.bright + (l.bright - o.bright) * u, spot: l.spot && { d: m(o.spot.d, l.spot.d), angle: l.spot.angle } }; });
  }
  drop(id) { const p = this.parts.get(id); if (!p) return; for (const i of p.at) { this.RAD[i] = 0; this.free.push(i); } this.parts.delete(id); }
  add(q) {
    this.drop(q.id);
    const p = { id: q.id, at: [], bits: null, s: q.s, to: Float64Array.from(q.cf), from: null, k: 1 };
    const t = q.t || 0, model = q.shape === 'Mesh' || (q.mesh && q.shape !== 'Block' && q.shape !== 'Ball' && q.shape !== 'Cylinder');
    if (t > 0.97 || (q.mesh && SKINNED.test(q.mesh))) return void this.parts.set(q.id, { ...p, bits: [] }); // (bodies come in `rigs`)
    const col = q.col || [0.6, 0.6, 0.6], glow = q.m === 'Neon' ? 1.6 : 0;
    if (model) {
      // a model's own colours are in its picture, which isn't here. If it's been tinted, so is this
      const white = col[0] > 0.97 && col[1] > 0.97 && col[2] > 0.97;
      p.bits = modelOf(q.mesh).map(m => { const k = m[7], c = [lin((k >> 16 & 255) / 255), lin((k >> 8 & 255) / 255), lin((k & 255) / 255)]; if (!white) for (let j = 0; j < 3; j++) c[j] *= lin(col[j]) * 0.9 + 0.1; return [m[0], m[1], m[2], m[3], m[4], m[5], m[6], c, m[8] || 0, glow, m[9] || 0, m[10] || 0]; });
    } else {
      const kind = q.shape === 'Ball' ? 3 : q.shape === 'Cylinder' ? 4 : q.shape === 'Wedge' || q.c === 'WedgePart' ? 1 : q.shape === 'CornerWedge' || q.c === 'CornerWedgePart' ? 2 : 0;
      const s = q.s, r = kind === 3 ? min(s[0], s[1], s[2]) : kind === 4 ? min(s[1], s[2]) : 0;
      p.bits = [[kind, 0, 0, 0, kind === 3 ? r / s[0] : 1, r ? r / s[1] : 1, r ? r / s[2] : 1, [lin(col[0]), lin(col[1]), lin(col[2])], patternOf(q.m), glow, 0, 0]];
    }
    p.t = t; p.solid = !model && t < 0.5;
    for (let k = 0; k < p.bits.length; k++) { let i = this.free.pop(); if (i === undefined) { i = this.top++; if (i >= this.cap) this.room(this.cap * 2); } p.at.push(i); }
    this.parts.set(q.id, p); this.place(p, p.to, 0);
    if (p.solid) this.roof(q.s, q.cf);
  }
  place(p, m, o) {
    const s = p.s, a = this.axes || (this.axes = new Float64Array(9)), b = this.axes2 || (this.axes2 = new Float64Array(9));
    a[0] = m[o + 3]; a[1] = m[o + 6]; a[2] = m[o + 9]; a[3] = m[o + 4]; a[4] = m[o + 7]; a[5] = m[o + 10]; a[6] = m[o + 5]; a[7] = m[o + 8]; a[8] = m[o + 11];
    for (let k = 0; k < p.at.length; k++) {
      const q = p.bits[k], x = q[1] * s[0], y = q[2] * s[1], z = q[3] * s[2]; let use = a;
      if (q[11]) { const c = Math.cos(q[11]), n = Math.sin(q[11]); for (let j = 0; j < 3; j++) { b[j] = a[j] * c + a[j + 6] * n; b[j + 3] = a[j + 3]; b[j + 6] = a[j + 6] * c - a[j] * n; } use = b; }
      this.set(p.at[k], q[0], m[o] + a[0] * x + a[3] * y + a[6] * z, m[o + 1] + a[1] * x + a[4] * y + a[7] * z, m[o + 2] + a[2] * x + a[5] * y + a[8] * z, use, q[4] * s[0] / 2, q[5] * s[1] / 2, q[6] * s[2] / 2, q[7][0], q[7][1], q[7][2], q[8], p.t, q[9], q[10]);
    }
  }
  // what's got a roof over it: the highest thing overhead, stud by stud, so the sky's light stops at the door
  roof(s, m) {
    const up = [abs(m[6]) , abs(m[7]), abs(m[8])]; const k = up[0] > up[1] && up[0] > up[2] ? 0 : up[1] > up[2] ? 1 : 2; if (up[k] < 0.5) return;
    const i = (k + 1) % 3, j = (k + 2) % 3; if (s[i] < 2.4 || s[j] < 2.4 || s[i] * s[j] < 22) return;
    const ni = ceil(s[i] / 0.7), nj = ceil(s[j] / 0.7), { cover, cx0, cz0, cnx, cnz } = this;
    for (let u = 0; u <= ni; u++) for (let v = 0; v <= nj; v++) {
      const a = (u / ni - 0.5) * s[i], b = (v / nj - 0.5) * s[j], x = m[0] + m[3 + i] * a + m[3 + j] * b, y = m[1] + m[6 + i] * a + m[6 + j] * b, z = m[2] + m[9 + i] * a + m[9 + j] * b;
      const gx = floor(x - cx0), gz = floor(z - cz0); if (gx < 0 || gz < 0 || gx >= cnx || gz >= cnz) continue;
      const q = gz * cnx + gx; if (y > cover[q]) cover[q] = y;
    }
  }
  sight(s) {
    const o = this.sky = { clock: 22, ambient: [0.02, 0.024, 0.032], outdoor: [0.085, 0.1, 0.135], fogCol: [0.14, 0.17, 0.21], fogNear: 8, fogFar: 230, bright: 0.35, ...(this.sky || {}), ...(s || {}) };
    const h = ((o.clock % 24) + 24) % 24, day = max(0, min(1, (h - 5.2) / 1.4)) * max(0, min(1, (19 - h) / 1.4));
    this.day = day;
    // never so dark that there's nothing to look at
    const lifted = (c, k, least) => c.map((v, i) => max(v * k, least * [0.86, 0.96, 1.2][i]));
    this.outL = lifted(o.outdoor, 1.5, 0.17 * this.lift); this.inL = lifted(o.ambient, 2.2, 0.085 * this.lift);
    const b = min(2.4, max(0.2, o.bright || 0.35)); this.sunL = day > 0.02 ? [b * 0.42, b * 0.39, b * 0.34] : [0.075 * this.lift, 0.095 * this.lift, 0.13 * this.lift];
    const a = day > 0.02 ? (h - 12) / 7 * 1.25 : 0.55; const v = [Math.sin(-a) * 0.9, 0.35 + 0.75 * Math.cos(a), 0.42], l = hypot(...v); this.sunD = v.map(x => x / l);
    this.fogL = o.fogCol.map(c => this.untone(max(c, 0.075))); this.fogN = o.fogNear ?? 0; this.fogF = max(this.fogN + 10, o.fogFar || 230);
  }
  untone(c) { const w = Math.pow(c, 2.2); let v = w; for (let i = 0; i < 12; i++) v = w * (1 + v) / (1 + v / 12); return v / 1.25; }

  // The ground ----------------------------------------------------------------------------------------------------------
  land(g) {
    this.g = null; const x0 = g ? g.x0 : -300, z0 = g ? g.z0 : -300, w = g ? (g.nx - 1) * g.step : 600, d = g ? (g.nz - 1) * g.step : 600;
    this.cx0 = x0; this.cz0 = z0; this.cnx = ceil(w) + 1; this.cnz = ceil(d) + 1; this.cover = new Float32Array(this.cnx * this.cnz).fill(NEG);
    if (!g) return;
    const n = g.nx * g.nz, bin = g.bin, hs = new Float32Array(bin, 0, n), mat = new Uint8Array(bin, n * 4, n), wat = bin.byteLength >= n * 6 ? new Uint8Array(bin, n * 5, n) : null;
    const pal = new Float32Array(g.palette.length * 3); g.palette.forEach((c, i) => c.forEach((v, k) => pal[i * 3 + k] = lin(v * 1.12)));
    const N = new Float32Array(n * 3); for (let j = 0; j < g.nz; j++) for (let i = 0; i < g.nx; i++) { const k = j * g.nx + i, dx = (hs[j * g.nx + min(g.nx - 1, i + 1)] - hs[j * g.nx + max(0, i - 1)]) / (2 * g.step), dz = (hs[min(g.nz - 1, j + 1) * g.nx + i] - hs[max(0, j - 1) * g.nx + i]) / (2 * g.step), l = 1 / hypot(dx, 1, dz); N[k * 3] = -dx * l; N[k * 3 + 1] = l; N[k * 3 + 2] = -dz * l; }
    // its colours, blended and a stud at a time, with the edges between them broken up
    const cw = this.cnx, cd = this.cnz, tint = new Uint16Array(cw * cd * 3), pt = this.pat, sp = this.patAt[4 * 4 + 1];
    for (let j = 0, q = 0; j < cd; j++) for (let i = 0; i < cw; i++, q += 3) {
      const s1 = pt[sp + (i * 3 & 31 | (j * 5 & 31) << 5)] - 1, s2 = pt[sp + (j * 3 & 31 | (i * 7 & 31) << 5)] - 1, fx = max(0, min(g.nx - 1.001, i / g.step + s1 * 4)), fz = max(0, min(g.nz - 1.001, j / g.step + s2 * 4)), a = fx | 0, b = fz | 0, u = fx - a, v = fz - b, k = b * g.nx + a;
      const m0 = mat[k] * 3, m1 = mat[k + 1] * 3, m2 = mat[k + g.nx] * 3, m3 = mat[k + g.nx + 1] * 3, w0 = (1 - u) * (1 - v), w1 = u * (1 - v), w2 = (1 - u) * v, w3 = u * v;
      for (let c = 0; c < 3; c++) tint[q + c] = 65535 * (pal[m0 + c] * w0 + pal[m1 + c] * w1 + pal[m2 + c] * w2 + pal[m3 + c] * w3);
    }
    this.g = { tint, x0, z0, step: g.step, nx: g.nx, nz: g.nz, h: hs, mat, wat, pal, N, lo: g.water ? g.water.lo : 0, wstep: g.water ? g.water.step : 0.05 };
    this.R = 20; const e = this.R * 2 + 1; this.gx = new Float64Array(e * e); this.gy = new Float64Array(e * e); this.gz = new Float64Array(e * e); this.gw = new Float64Array(e * e); this.gh = new Float64Array(e * e);
    this.level_ = -1;
  }
  height(x, z) { const g = this.g; if (!g) return 0; const i = max(0, min(g.nx - 1, Math.round((x - g.x0) / g.step))), j = max(0, min(g.nz - 1, Math.round((z - g.z0) / g.step))); return g.h[j * g.nx + i]; }
  water(i, j) { const g = this.g; if (!g.wat) return this.sea === null ? NEG : this.sea; const w = g.wat[j * g.nx + i]; return w === 0 ? NEG : w === 255 ? (this.sea === null ? NEG : this.sea) : g.lo + (w - 1) * g.wstep; }
  drawGround() {
    const g = this.g; if (!g) return;
    const { R, gx, gy, gz, gw, gh, ex, ey, ez, M } = this, e = 2 * R + 1, far = this.fogF * 1.02;
    let hx0 = 0, hx1 = 0, hz0 = 0, hz1 = 0, first = true;
    for (let L = 0; L < 6; L++) {
      const st = 1 << L, s = st * g.step; if (!first && (R / 2) * s > far) break;
      const snap = st * 2, ci = Math.round((ex - g.x0) / g.step / snap) * snap, cj = Math.round((ez - g.z0) / g.step / snap) * snap, i0 = ci - R * st, j0 = cj - R * st;
      let wet = false;
      for (let b = 0; b < e; b++) for (let a = 0; a < e; a++) {
        const i = i0 + a * st, j = j0 + b * st, ci_ = i < 0 ? 0 : i >= g.nx ? g.nx - 1 : i, cj_ = j < 0 ? 0 : j >= g.nz ? g.nz - 1 : j, k = b * e + a;
        let y = g.h[cj_ * g.nx + ci_];
        if ((a === 0 || a === e - 1) && b & 1) { const p = max(0, min(g.nz - 1, j - st)), q = max(0, min(g.nz - 1, j + st)); y = (g.h[p * g.nx + ci_] + g.h[q * g.nx + ci_]) / 2; }
        else if ((b === 0 || b === e - 1) && a & 1) { const p = max(0, min(g.nx - 1, i - st)), q = max(0, min(g.nx - 1, i + st)); y = (g.h[cj_ * g.nx + p] + g.h[cj_ * g.nx + q]) / 2; }
        const w = this.water(ci_, cj_); gw[k] = w; gh[k] = y; if (w > y) wet = true;
        const x = g.x0 + i * g.step - ex, z = g.z0 + j * g.step - ez, v = y - ey;
        gx[k] = x * M[0] + v * M[1] + z * M[2]; gy[k] = x * M[3] + v * M[4] + z * M[5]; gz[k] = x * M[6] + v * M[7] + z * M[8];
      }
      const lx = this.sideX, ly = this.sideY;
      for (let b = 0; b < e - 1; b++) for (let a = 0; a < e - 1; a++) {
        const i = i0 + a * st, j = j0 + b * st; if (!first && i >= hx0 && i < hx1 && j >= hz0 && j < hz1) continue;
        const k = b * e + a, k1 = k + 1, k2 = k + e, k3 = k2 + 1, z0 = gz[k], z1 = gz[k1], z2 = gz[k2], z3 = gz[k3];
        if (z0 < NEAR && z1 < NEAR && z2 < NEAR && z3 < NEAR) continue; if (min(z0, z1, z2, z3) > far) continue;
        const wetHere = wet && (gw[k] > gh[k] || gw[k1] > gh[k1] || gw[k2] > gh[k2] || gw[k3] > gh[k3]);
        const hidden = (gx[k] > z0 * lx && gx[k1] > z1 * lx && gx[k2] > z2 * lx && gx[k3] > z3 * lx) || (-gx[k] > z0 * lx && -gx[k1] > z1 * lx && -gx[k2] > z2 * lx && -gx[k3] > z3 * lx) || (gy[k] > z0 * ly && gy[k1] > z1 * ly && gy[k2] > z2 * ly && gy[k3] > z3 * ly) || (-gy[k] > z0 * ly && -gy[k1] > z1 * ly && -gy[k2] > z2 * ly && -gy[k3] > z3 * ly);
        if (!hidden) { this.tri(gx[k], gy[k], z0, gx[k2], gy[k2], z2, gx[k1], gy[k1], z1, -1); this.tri(gx[k1], gy[k1], z1, gx[k2], gy[k2], z2, gx[k3], gy[k3], z3, -1); }
        if (wetHere && this.wn < 4096) { const o = this.wn++ * 4, W = this.wet; W[o] = max(gw[k], gw[k1], gw[k2], gw[k3]); W[o + 1] = g.x0 + i * g.step; W[o + 2] = g.z0 + j * g.step; W[o + 3] = s; }
      }
      hx0 = i0; hz0 = j0; hx1 = i0 + 2 * R * st; hz1 = j0 + 2 * R * st; first = false;
    }
  }
  tri(ax, ay, az, bx, by, bz, cx, cy, cz, id) {
    // (seen from above it goes round one way; from underneath there's nothing there)
    const ux = bx - ax, uy = by - ay, uz = bz - az, vx = cx - ax, vy = cy - ay, vz = cz - az;
    const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, d = nx * ax + ny * ay + nz * az;
    if (d <= 1e-9) return;
    const { QX, QY, F, hw, hh } = this;
    if (az > NEAR && bz > NEAR && cz > NEAR) { QX[0] = hw + F * ax / az; QY[0] = hh - F * ay / az; QX[1] = hw + F * bx / bz; QY[1] = hh - F * by / bz; QX[2] = hw + F * cx / cz; QY[2] = hh - F * cy / cz; this.fill(3, nx / (F * d), -ny / (F * d), (nz - nx * hw / F + ny * hh / F) / d, id); }
    else { const { TX, TY, TZ } = this; TX[0] = ax; TY[0] = ay; TZ[0] = az; TX[1] = bx; TY[1] = by; TZ[1] = bz; TX[2] = cx; TY[2] = cy; TZ[2] = cz; const n = this.clip(3); if (n > 2) this.fill(n, nx / (F * d), -ny / (F * d), (nz - nx * hw / F + ny * hh / F) / d, id); }
  }
  // cuts off what's behind the eye; corners in TX.. go to the screen in QX..
  clip(n) {
    const { TX, TY, TZ, QX, QY, F, hw, hh } = this; let m = 0;
    for (let i = 0; i < n; i++) {
      const j = i + 1 === n ? 0 : i + 1, a = TZ[i], b = TZ[j];
      if (a >= NEAR) { QX[m] = hw + F * TX[i] / a; QY[m++] = hh - F * TY[i] / a; }
      if ((a >= NEAR) !== (b >= NEAR)) { const u = (NEAR - a) / (b - a); QX[m] = hw + F * (TX[i] + (TX[j] - TX[i]) * u) / NEAR; QY[m++] = hh - F * (TY[i] + (TY[j] - TY[i]) * u) / NEAR; }
    }
    return m;
  }
  // the left and right of a flat shape, row by row
  edges(n) {
    const { QX, QY, L, Rt, H: _h, h, w } = this; let y0 = 1e9, y1 = -1e9;
    for (let i = 0; i < n; i++) { const y = QY[i]; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    let a = ceil(y0 - 0.5), b = ceil(y1 - 0.5); if (a < 0) a = 0; if (b > h) b = h; if (a >= b) return false;
    for (let y = a; y < b; y++) { L[y] = 1e9; Rt[y] = -1e9; }
    for (let i = 0; i < n; i++) {
      const j = i + 1 === n ? 0 : i + 1; let xa = QX[i], ya = QY[i], xb = QX[j], yb = QY[j]; if (ya > yb) { let t = xa; xa = xb; xb = t; t = ya; ya = yb; yb = t; }
      let r = ceil(ya - 0.5), s = ceil(yb - 0.5); if (r < a) r = a; if (s > b) s = b; if (r >= s) continue;
      const k = (xb - xa) / (yb - ya); let x = xa + (r + 0.5 - ya) * k;
      for (; r < s; r++) { if (x < L[r]) L[r] = x; if (x > Rt[r]) Rt[r] = x; x += k; }
    }
    this.ya = a; this.yb = b; return true;
  }
  fill(n, a, b, c, id) {
    this.tris += n - 2; if (!this.edges(n)) return;
    const { L, Rt, w, Z, ID, HZ, tw, ya, yb } = this;
    for (let y = ya; y < yb; y++) {
      let x = ceil(L[y] - 0.5), e = ceil(Rt[y] - 0.5); if (x < 0) x = 0; if (e > w) e = w; if (x >= e) continue;
      const o = y * w; let i = o + x, z = a * (x + 0.5) + b * (y + 0.5) + c;
      if (e - x < 12) { e += o; for (; i < e; i++) { if (z > Z[i]) { Z[i] = z; ID[i] = id; } z += a; } continue; }
      // sixteen at a time: nothing to do where everything there already is nearer than this
      e += o;
      let t = (y >> 4) * tw + (x >> 4), stop = o + (x | 15) + 1;
      for (; i < e; t++, stop += 16) {
        if (stop > e) stop = e; const m = stop - i, zl = z + a * (m - 1), h = HZ[t];
        if (z <= h && zl <= h) { z += a * m; i = stop; } else for (; i < stop; i++) { if (z > Z[i]) { Z[i] = z; ID[i] = id; } z += a; }
      }
    }
  }
  // how far off the farthest thing is in each square of sixteen
  farthest() {
    const { w, h, tw, th, Z, HZ } = this;
    for (let ty = 0; ty < th; ty++) { const y1 = min(h, ty * 16 + 16); for (let tx = 0; tx < tw; tx++) {
      const x0 = tx * 16, n = min(16, w - x0); let least = 1e9;
      for (let y = ty * 16; y < y1 && least > 0; y++) for (let i = y * w + x0, e = i + n; i < e; i++) { const z = Z[i]; if (z < least) least = z; }
      HZ[ty * tw + tx] = least;
    } }
  }
  // is all of a ball behind what's there?
  behind(x, y, z, r) {
    const d = z - r; if (d < 0.3) return false;
    const { F, hw, hh, tw, th, HZ } = this, q = F / d, near = 1 / d, X = F * x / z, Y = F * y / z, R = r * q * 1.25 + (abs(X) + abs(Y)) * r / d;
    let x0 = (hw + X - R) / 16 | 0, x1 = (hw + X + R) / 16 | 0, y0 = (hh - Y - R) / 16 | 0, y1 = (hh - Y + R) / 16 | 0; if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0; if (x1 >= tw) x1 = tw - 1; if (y1 >= th) y1 = th - 1;
    if ((x1 - x0) * (y1 - y0) > 400) return false;
    for (let j = y0; j <= y1; j++) for (let i = x0, k = j * tw + x0; i <= x1; i++, k++) if (HZ[k] < near) return false;
    return true;
  }

  // Drawing -------------------------------------------------------------------------------------------------------------
  size(w, h) {
    w = max(16, w | 0); h = max(16, h | 0); if (this.w === w && this.h === h) return; this.w = w; this.h = h;
    this.Z = new Float32Array(w * h); this.ID = new Int32Array(w * h); this.VR = new Int32Array(w); this.L = new Float64Array(h); this.Rt = new Float64Array(h);
    this.tw = (w + 15) >> 4; this.th = (h + 15) >> 4; this.HZ = new Float32Array(this.tw * this.th); this.kI = new Int32Array(this.tw * 4); this.kX = new Int32Array(this.tw * 4); this.kY = new Int32Array(this.tw * 4); this.kL = new Float32Array(this.tw * 12); this.tn = new Uint8Array(this.tw * this.th); this.tl = new Uint8Array(this.tw * this.th * 12);
    if (this.small) { this.small.width = w; this.small.height = h; this.image = this.sctx.createImageData(w, h); this.out8 = this.image.data; } else this.out8 = new Uint8ClampedArray(w * h * 4);
    this.out = new Int32Array(this.out8.buffer, this.out8.byteOffset, w * h);
  }
  resize(w, h) { if (this.canvas) { if (this.canvas.width !== w) this.canvas.width = w; if (this.canvas.height !== h) this.canvas.height = h; } this.vw = max(16, w); this.vh = max(16, h); this.tall = 0; this.shown = false; this.pick(); }
  // q: 0 (quick) to 1 (sharp), or 'low', 'medium', 'high'. It still drops by itself when a picture takes too long; quality(q, false) stops that
  quality(q, auto = true) { this.level = typeof q === 'string' ? { low: 0.15, medium: 0.6, high: 1 }[q] ?? 0.6 : max(0, min(1, q)); this.auto = auto; this.tall = 0; this.ema = 0; this.shown = false; this.pick(); }
  pick() {
    const tall = min(900, this.vh || 480), most = Math.round(tall * (0.35 + 0.65 * this.level)), start = min(most, 400);
    if (!this.tall) this.tall = start; this.most = most; const h = min(this.tall, most); this.size(Math.round(h * this.vw / this.vh), h);
  }
  draw(k = 1) {
    const t0 = now(); this.blend(max(0, min(1, k))); this.paint(); const { ctx, canvas } = this;
    if (ctx) { this.sctx.putImageData(this.image, 0, 0); ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'medium'; ctx.drawImage(this.small, 0, 0, canvas.width, canvas.height); }
    const ms = now() - t0; this.stats.ms = ms; this.ema = this.ema ? this.ema * 0.85 + ms * 0.15 : ms;
    if (ctx && this.auto && ++this.held > 14) {
      // sixty pictures a second if it can: as sharp as leaves time for that
      if (this.ema > 19 && this.tall > 180) { this.tall = max(180, Math.round(this.tall * max(0.7, sqrt(14 / this.ema)))); this.held = 0; this.ema = 0; this.pick(); }
      else if (this.ema < 9.5 && this.tall < this.most && this.held > 60) { this.tall = min(this.most, Math.round(this.tall * 1.12)); this.held = 0; this.ema = 0; this.pick(); }
    }
  }
  // for a page to call every time it's about to show a picture: draws, if there's anything new to see since the last one, and
  // says whether it did. What moves goes smoothly from each frame to the next, however far apart they come
  animate() {
    if (!this.came || this.shown) return false;
    const k = min(1, (now() - this.came) / max(8, this.apart)); this.draw(k > 0.97 ? 1 : k); this.shown = k > 0.97; return true;
  }
  // where a place in the world comes out on the canvas, for writing over it: { x, y, far } or null when it's behind you
  project(p) {
    const c = this.cam, x = p[0] - c[0], y = p[1] - c[1], z = p[2] - c[2], d = -(x * c[5] + y * c[8] + z * c[11]); if (d < NEAR) return null;
    const vh = this.canvas ? this.canvas.height : this.h, vw = this.canvas ? this.canvas.width : this.w, F = vh / 2 / Math.tan(this.fov * Math.PI / 360);
    return { x: vw / 2 + F * (x * c[3] + y * c[6] + z * c[9]) / d, y: vh / 2 - F * (x * c[4] + y * c[7] + z * c[10]) / d, far: d };
  }
  renderToBuffer(w, h, k = 1) { this.size(w, h); const t0 = now(); this.blend(k); this.paint(); this.stats.ms = now() - t0; return this.out8; }

  paint() {
    const { w, h, Z, ID } = this, c = this.cam;
    this.tris = 0; Z.fill(0); ID.fill(0); this.HZ.fill(0); this.cn = 0; this.wn = 0;
    this.ex = c[0]; this.ey = c[1]; this.ez = c[2];
    // rows: right, up, ahead
    const M = this.M = this.M || new Float64Array(9); M[0] = c[3]; M[1] = c[6]; M[2] = c[9]; M[3] = c[4]; M[4] = c[7]; M[5] = c[10]; M[6] = -c[5]; M[7] = -c[8]; M[8] = -c[11];
    this.hw = w / 2; this.hh = h / 2; const F = this.F = h / 2 / Math.tan(this.fov * Math.PI / 360); this.sideX = w / 2 / F; this.sideY = h / 2 / F;
    const far = this.fogF * 1.02;
    for (let i = 0; i <= 256; i++) { const d = i / 256 * far, x = max(0, min(1, (d - this.fogN) / (this.fogF - this.fogN))); this.haze[i] = 1 - (1 - x) * (1 - x); }
    this.lamps(); this.prims(far); this.drawGround(); this.shade(); this.over(); this.rain(); this.smooth(); this.eyes();
    this.stats.tris = this.tris; this.stats.w = w; this.stats.h = h;
  }

  prims(far) {
    const { C, A, H, RAD, LOD, TR, M, ex, ey, ez, F, seen, keys, order, bins } = this, sx = this.sideX, sy = this.sideY, kx = sqrt(1 + sx * sx), ky = sqrt(1 + sy * sy);
    const m0 = M[0], m1 = M[1], m2 = M[2], m3 = M[3], m4 = M[4], m5 = M[5], m6 = M[6], m7 = M[7], m8 = M[8];
    let n = 0; bins.fill(0); const near2 = max(40, F * 0.22);
    for (let pass = 0; pass < 2; pass++) for (let i = pass ? RIGS : 0, e = pass ? this.top : this.rigTop; i < e; i++) {
      const r = RAD[i]; if (r === 0) continue; const i3 = i * 3, x = C[i3] - ex, y = C[i3 + 1] - ey, z = C[i3 + 2] - ez;
      const d = x * m6 + y * m7 + z * m8; if (d < -r || d - r > far) continue;
      const lod = LOD[i]; if (lod !== 0 && (lod === 1) !== (d < (r > 6 ? near2 * 1.6 : near2))) { if (lod === 2 || r < 6 || d > near2 * 1.6) continue; }
      const u = x * m0 + y * m1 + z * m2; if (abs(u) > d * sx + r * kx) continue; const v = x * m3 + y * m4 + z * m5; if (abs(v) > d * sy + r * ky) continue;
      if (r * F < 0.7 * d) continue;
      if (TR[i] > 0.03) { if (this.cn < 2048) { this.cd[this.cn] = d; this.ci[this.cn++] = i; } continue; }
      if (n >= SEEN_MAX) break; let q = d - r;
      if (r > 2.5) { // (a ball round a long wall says very little about where the wall is)
        const i9 = i * 9, a = abs(x * A[i9] + y * A[i9 + 1] + z * A[i9 + 2]) - H[i3], b = abs(x * A[i9 + 3] + y * A[i9 + 4] + z * A[i9 + 5]) - H[i3 + 1], c = abs(x * A[i9 + 6] + y * A[i9 + 7] + z * A[i9 + 8]) - H[i3 + 2];
        q = sqrt((a > 0 ? a * a : 0) + (b > 0 ? b * b : 0) + (c > 0 ? c * c : 0));
      }
      const b = q <= 0 ? 0 : min(511, (sqrt(q) * 32) | 0); keys[n] = b; seen[n++] = i; bins[b + 1]++;
    }
    for (let i = 1; i < 513; i++) bins[i] += bins[i - 1]; for (let i = 0; i < n; i++) order[bins[keys[i]]++] = seen[i];
    this.stats.prims = n;
    let look = 8;
    for (let i = 0; i < n; i++) {
      const p = order[i];
      if (i === look) { this.farthest(); look = look * 1.8 | 0; }
      if (i > 8) { const p3 = p * 3, x = C[p3] - ex, y = C[p3 + 1] - ey, z = C[p3 + 2] - ez; if (this.behind(x * m0 + y * m1 + z * m2, x * m3 + y * m4 + z * m5, x * m6 + y * m7 + z * m8, RAD[p])) continue; }
      this.prim(p, false);
    }
    this.farthest();
  }
  // one shape: turn it to face the eye, then each of its sides that's this way round
  prim(i, clear) {
    const { C, A, H, KIND, M, ex, ey, ez, F, hw, hh, CV, QX, QY, KX, KY, KZ, TX, TY, TZ } = this, i3 = i * 3, i9 = i * 9;
    const x = C[i3] - ex, y = C[i3 + 1] - ey, z = C[i3 + 2] - ez, px = x * M[0] + y * M[1] + z * M[2], py = x * M[3] + y * M[4] + z * M[5], pz = x * M[6] + y * M[7] + z * M[8];
    const hx = H[i3], hy = H[i3 + 1], hz = H[i3 + 2]; let kind = KIND[i]; if (this.RAD[i] * F < 13 * pz) kind = LESS[kind]; const S = SHAPES[kind];
    const a0 = A[i9], a1 = A[i9 + 1], a2 = A[i9 + 2], b0 = A[i9 + 3], b1 = A[i9 + 4], b2 = A[i9 + 5], c0 = A[i9 + 6], c1 = A[i9 + 7], c2 = A[i9 + 8];
    const Xx = a0 * M[0] + a1 * M[1] + a2 * M[2], Xy = a0 * M[3] + a1 * M[4] + a2 * M[5], Xz = a0 * M[6] + a1 * M[7] + a2 * M[8];
    const Yx = b0 * M[0] + b1 * M[1] + b2 * M[2], Yy = b0 * M[3] + b1 * M[4] + b2 * M[5], Yz = b0 * M[6] + b1 * M[7] + b2 * M[8];
    const Zx = c0 * M[0] + c1 * M[1] + c2 * M[2], Zy = c0 * M[3] + c1 * M[4] + c2 * M[5], Zz = c0 * M[6] + c1 * M[7] + c2 * M[8];
    const ux = -(px * Xx + py * Xy + pz * Xz) / hx, uy = -(px * Yx + py * Yy + pz * Yz) / hy, uz = -(px * Zx + py * Zy + pz * Zz) / hz; // where the eye is, from the shape's side
    const V = S.V, N = S.N, at = S.at, idx = S.idx, nv = S.nv; let cut = false;
    for (let k = 0; k < nv; k++) {
      const vx = V[k * 3] * hx, vy = V[k * 3 + 1] * hy, vz = V[k * 3 + 2] * hz, X = px + vx * Xx + vy * Yx + vz * Zx, Y = py + vx * Xy + vy * Yy + vz * Zy, D = pz + vx * Xz + vy * Yz + vz * Zz;
      CV[k * 3] = X; CV[k * 3 + 1] = Y; CV[k * 3 + 2] = D; if (D < NEAR) cut = true; else { KX[k] = hw + F * X / D; KY[k] = hh - F * Y / D; }
    }
    const nf = S.nf;
    for (let f = 0; f < nf; f++) {
      const n0 = N[f * 4], n1 = N[f * 4 + 1], n2 = N[f * 4 + 2], K = N[f * 4 + 3] - (n0 * ux + n1 * uy + n2 * uz); if (K > -1e-6) continue;
      const q0 = n0 / hx, q1 = n1 / hy, q2 = n2 / hz, nx = q0 * Xx + q1 * Yx + q2 * Zx, ny = q0 * Xy + q1 * Yy + q2 * Zy, nz = q0 * Xz + q1 * Yz + q2 * Zz;
      let m = 0; const s = at[f], e = at[f + 1];
      if (cut) { for (let k = s; k < e; k++) { const v = idx[k] * 3; TX[m] = CV[v]; TY[m] = CV[v + 1]; TZ[m++] = CV[v + 2]; } m = this.clip(m); if (m < 3) continue; }
      else for (let k = s; k < e; k++) { QX[m] = KX[idx[k]]; QY[m++] = KY[idx[k]]; }
      const g = 1 / (F * K); if (clear) this.pane(m, nx * g, -ny * g, (nz - nx * hw / F + ny * hh / F) / K, i, n0, n1, n2); else this.fill(m, nx * g, -ny * g, (nz - nx * hw / F + ny * hh / F) / K, ((i + 1) << 6) | f );
    }
  }

  // Light ---------------------------------------------------------------------------------------------------------------
  under(x, y, z) { const i = floor(x - this.cx0), j = floor(z - this.cz0); return i >= 0 && j >= 0 && i < this.cnx && j < this.cnz && this.cover[j * this.cnx + i] > y + 0.6; }
  lamps() {
    const { tw, th, tn, tl, ex, ey, ez, M, F, hw, hh } = this; tn.fill(0);
    const LP = this.LP = this.LP || new Float32Array(24 * 13); let n = 0;
    const all = this.lights, na = min(512, all.length), gaps = this.gaps; for (let i = 0; i < na; i++) gaps[i] = all[i].bright > 0.02 ? this.gap(all[i]) : 1e9;
    for (let turn = 0; turn < 24; turn++) {
      let best = -1, least = this.fogF; for (let i = 0; i < na; i++) if (gaps[i] < least) { least = gaps[i]; best = i; } if (best < 0) break; gaps[best] = 1e9;
      const l = all[best], o = n * 13, p = l.p;
      const k = l.bright * 1.15; LP[o] = p[0]; LP[o + 1] = p[1]; LP[o + 2] = p[2]; LP[o + 3] = l.range; LP[o + 4] = lin(l.col[0]) * k; LP[o + 5] = lin(l.col[1]) * k; LP[o + 6] = lin(l.col[2]) * k;
      LP[o + 7] = 0; if (l.spot) { const d = l.spot.d; LP[o + 7] = 1; LP[o + 8] = d[0]; LP[o + 9] = d[1]; LP[o + 10] = d[2]; const c = Math.cos(l.spot.angle / 2 * Math.PI / 180), q = Math.cos(l.spot.angle / 2 * 0.45 * Math.PI / 180); LP[o + 11] = c; LP[o + 12] = 1 / max(0.01, q - c); }
      else LP[o + 12] = this.under(p[0], p[1] - 0.5, p[2]) ? 1 : 0;
      // the bit of the screen it can reach
      const x = p[0] - ex, y = p[1] - ey, z = p[2] - ez, r = l.range, X = x * M[0] + y * M[1] + z * M[2], Y = x * M[3] + y * M[4] + z * M[5], D = x * M[6] + y * M[7] + z * M[8]; if (D < -r) { continue; }
      let x0 = 0, x1 = tw - 1, y0 = 0, y1 = th - 1;
      if (D - r > 0.5) { const q = F / (D - r), q2 = F / (D + r); const lo = (v) => min(v * q, v * q2), hi = v => max(v * q, v * q2); x0 = max(0, floor((hw + lo(X - r)) / 16)); x1 = min(tw - 1, floor((hw + hi(X + r)) / 16)); y0 = max(0, floor((hh - hi(Y + r)) / 16)); y1 = min(th - 1, floor((hh - lo(Y - r)) / 16)); }
      for (let j = y0; j <= y1; j++) for (let i = x0; i <= x1; i++) { const t = j * tw + i; if (tn[t] < 12) tl[t * 12 + tn[t]++] = n; }
      n++;
    }
    this.nl = n;
  }
  gap(l) { return hypot(l.p[0] - this.ex, l.p[1] - this.ey, l.p[2] - this.ez) - l.range; }
  // how much light falls on a place that faces a way. soft: leaves, which let some through
  glow(px, py, pz, nx, ny, nz, tile, soft) {
    const { LP, tl, lit, cover, cx0, cz0, cnx, cnz } = this; let r, g, b;
    const cx = floor(px + nx * 0.7 - cx0), cz = floor(pz + nz * 0.7 - cz0), roof = cx >= 0 && cz >= 0 && cx < cnx && cz < cnz && cover[cz * cnx + cx] > py + 0.6;
    const k = 0.72 + 0.28 * ny;
    if (roof) { const a = this.inL; r = a[0] * k; g = a[1] * k; b = a[2] * k; }
    else { const a = this.outL, s = this.sunL, d = this.sunD; let q = nx * d[0] + ny * d[1] + nz * d[2]; q = soft ? q * 0.5 + 0.4 : q; if (q < 0) q = 0; r = a[0] * k + s[0] * q; g = a[1] * k + s[1] * q; b = a[2] * k + s[2] * q; }
    const e = this.tn[tile], t12 = tile * 12;
    for (let j = 0; j < e; j++) {
      const o = tl[t12 + j] * 13, x = LP[o] - px, y = LP[o + 1] - py, z = LP[o + 2] - pz, R = LP[o + 3], d2 = x * x + y * y + z * z; if (d2 > R * R) continue;
      let q = x * nx + y * ny + z * nz; if (soft) q = abs(q) * 0.6 + 0.35 * sqrt(d2); else if (q <= 0) continue;
      const d = sqrt(d2) + 1e-4; q = (q / d) * 0.86 + 0.14; const f = 1 - d / R; q *= f * f * 1.9 * (d < 6 ? 0.45 + 0.0917 * d : 1);
      if (LP[o + 7] > 0) { const c = (-(x * LP[o + 8] + y * LP[o + 9] + z * LP[o + 10]) / d - LP[o + 11]) * LP[o + 12]; if (c <= 0) { q *= 0.02; } else { const s = c > 1 ? 1 : c * c * (3 - 2 * c); q *= 0.02 + s * 1.35; } }
      else if ((LP[o + 12] > 0) !== roof && d > 3) q *= 0.22; // (walls: what's lit inside mostly stays inside)
      r += LP[o + 4] * q; g += LP[o + 5] * q; b += LP[o + 6] * q;
    }
    const m = r > g ? (r > b ? r : b) : g > b ? g : b; if (m > 0.55) { const s = (0.55 + (m - 0.55) / (1 + (m - 0.55) * 0.62)) / m; r *= s; g *= s; b *= s; }
    lit[0] = r; lit[1] = g; lit[2] = b;
  }
  shade() {
    const { w, h, ID, out } = this;
    this.kI.fill(0);
    for (let y = 0; y < h; y += 2) this.row(y, 0, w);
    // the rows between: halfway from the one above to the one below, wherever that's all the one thing
    for (let y = 1; y < h; y += 2) {
      const last = y + 1 >= h; let i = y * w, from = -1;
      for (let x = 0; x < w; x++, i++) {
        const id = ID[i], up = ID[i - w] === id, down = !last && ID[i + w] === id;
        if (up || down) {
          if (from >= 0) { this.row(y, from, x); from = -1; }
          if (up && down) { const a = out[i - w], b = out[i + w]; out[i] = (a & b) + (((a ^ b) & 0xfefefe) >> 1); } else out[i] = out[up ? i - w : i + w];
        } else if (from < 0) from = x;
      }
      if (from >= 0) this.row(y, from, w);
    }
  }
  // the light on one spot, into `lit`. The one worked out two rows up will do, if there is one: it changes slowly
  lamp(x, y, id, px, py, pz, nx, ny, nz, soft) {
    const { kI, kX, kY, kL, lit, tw } = this, s = (x >> 3) + ((x & 7) === 0 ? 0 : tw * 2), o = s * 3, was = x - kX[s];
    if (kI[s] === id && was < 3 && was > -3 && y - kY[s] < 3) { lit[0] = kL[o]; lit[1] = kL[o + 1]; lit[2] = kL[o + 2]; return; }
    this.glow(px, py, pz, nx, ny, nz, (y >> 4) * tw + (x >> 4), soft);
    kI[s] = id; kX[s] = x; kY[s] = y; kL[o] = lit[0]; kL[o + 1] = lit[1]; kL[o + 2] = lit[2];
  }
  // one row, from x0 up to x1
  row(y, x0, x1) {
    const { w, Z, ID, out, M, F, hw, hh, ex, ey, ez, C, A, H, COL, KIND, PAT, GLOW, pat, patAt, toR, toG, toB, haze, lit, fogL, g } = this;
    const fr = fogL[0], fg = fogL[1], fb = fogL[2], hk = 256 / (this.fogF * 1.02), dxx = M[0] / F, dxy = M[1] / F, dxz = M[2] / F, sp = patAt[4 * 4], sp1 = patAt[4 * 4 + 1], K = 1024 * this.gain, yw = y * w;
    const ry = (hh - y - 0.5) / F, bx = M[6] + M[3] * ry + M[0] * (0.5 - hw) / F, by = M[7] + M[4] * ry + M[1] * (0.5 - hw) / F, bz = M[8] + M[5] * ry + M[2] * (0.5 - hw) / F; // the way each pixel looks
    let x = x0;
    while (x < x1) {
      const id = ID[yw + x]; let e = x + 1; while (e < x1 && ID[yw + e] === id) e++;
      if (id === 0) {
        // the sky: thicker toward the bottom
        const el = by / hypot(1, ry), top = this.day * 0.25 + 0.55, k = (el <= 0 ? 1 : 1 - (1 - top) * min(1, el * 1.6)) * K;
        out.fill(toR[fr * k | 0] | toG[fg * k | 0] | toB[fb * k | 0], yw + x, yw + e); x = e; continue;
      }
      const ground = id === -1, end = e - 1;
      // what it's made of
      let cr = 1, cg = 1, cb = 1, gl = 0, round = false, soft = false, r = 0, p3 = 0, hx = 1, hy = 1, hzz = 1, a0 = 0, a1 = 0, a2 = 0, b0 = 0, b1 = 0, b2 = 0, c0 = 0, c1 = 0, c2 = 0, nx = 0, ny = 1, nz = 0;
      let mode = 0, us = 0, vs = 0, u0 = 0, u1 = 0, u2 = 0, v0 = 0, v1 = 0, v2 = 0, sc = 1, mk = 0, sh = 0, base = 0;
      let t = 1 / Z[yw + x];
      if (ground) mode = t < F * 0.16 ? 4 : t < F * 0.6 ? 3 : 2;
      else {
        const p = (id >> 6) - 1, face = id & 63, p9 = p * 9; p3 = p * 3; let kind = KIND[p];
        if (this.RAD[p] * F < 13 * ((C[p3] - ex) * M[6] + (C[p3 + 1] - ey) * M[7] + (C[p3 + 2] - ez) * M[8])) kind = LESS[kind];
        const S = SHAPES[kind], N = S.N; hx = H[p3]; hy = H[p3 + 1]; hzz = H[p3 + 2]; gl = GLOW[p]; cr = COL[p3]; cg = COL[p3 + 1]; cb = COL[p3 + 2]; const pt = PAT[p];
        a0 = A[p9]; a1 = A[p9 + 1]; a2 = A[p9 + 2]; b0 = A[p9 + 3]; b1 = A[p9 + 4]; b2 = A[p9 + 5]; c0 = A[p9 + 6]; c1 = A[p9 + 7]; c2 = A[p9 + 8];
        let n0 = N[face * 4] / hx, n1 = N[face * 4 + 1] / hy, n2 = N[face * 4 + 2] / hzz; r = SMOOTH[kind]; round = r !== 0 && S.flat[face] === 0; soft = pt === 7;
        if (!round) { nx = n0 * a0 + n1 * b0 + n2 * c0; ny = n0 * a1 + n1 * b1 + n2 * c1; nz = n0 * a2 + n1 * b2 + n2 * c2; const l = 1 / (sqrt(nx * nx + ny * ny + nz * nz) + 1e-9); nx *= l; ny *= l; nz *= l; }
        // the pattern on it, unless it's too far off to make one out
        let fine = 20 * t / F; if (!round && pt !== 0) { const dx = bx + dxx * x, dy = by + dxy * x, dz = bz + dxz * x, c = abs(dx * nx + dy * ny + dz * nz) / sqrt(dx * dx + dy * dy + dz * dz); fine /= sqrt(max(0.06, c)); }
        const lv = fine < 1.4 ? 0 : fine < 2.8 ? 1 : fine < 5.6 ? 2 : fine < 10 ? 3 : 4;
        if (pt !== 0 && lv !== 4) {
          mode = 1; n0 = abs(n0); n1 = abs(n1); n2 = abs(n2);
          // which two ways it runs: the longer of them is along the grain
          let su, sv; const w0 = n0 >= n1 && n0 >= n2, w1 = !w0 && n1 >= n2;
          if (w0) { u0 = b0; u1 = b1; u2 = b2; su = hy; v0 = c0; v1 = c1; v2 = c2; sv = hzz; } else if (w1) { u0 = a0; u1 = a1; u2 = a2; su = hx; v0 = c0; v1 = c1; v2 = c2; sv = hzz; } else { u0 = a0; u1 = a1; u2 = a2; su = hx; v0 = b0; v1 = b1; v2 = b2; sv = hy; }
          if (pt === 3 || pt === 5 || pt === 6 ? w0 : sv > su) { let q = u0; u0 = v0; v0 = q; q = u1; u1 = v1; v1 = q; q = u2; u2 = v2; v2 = q; q = su; su = sv; sv = q; }
          sc = 16 >> lv; mk = 63 >> lv; sh = 6 - lv; base = patAt[pt * 4 + lv]; const ox = ex - C[p3], oy = ey - C[p3 + 1], oz = ez - C[p3 + 2];
          us = (ox * u0 + oy * u1 + oz * u2 + su) * sc + 8192 + (p & 7) * 9; vs = (ox * v0 + oy * v1 + oz * v2 + sv) * sc + 8192 + (p & 3) * (pt < 3 ? 16 : 0) * (sc / 16) + 0.01;
        }
      }
      // how it is at one spot after another, no more than eight apart, and straight from each to the next
      let q0 = x, R0 = 0, G0 = 0, B0 = 0, r0 = 0, g0 = 0, b0_ = 0, U0 = 0, V0 = 0, q1 = x;
      for (;;) {
        t = 1 / Z[yw + q1]; const dx = bx + dxx * q1, dy = by + dxy * q1, dz = bz + dxz * q1, px = ex + dx * t, py = ey + dy * t, pz = ez + dz * t;
        const hz = haze[min(256, t * sqrt(dx * dx + dy * dy + dz * dz) * hk) | 0], q = hz * K, k = K - q; let lr, lg, lb;
        if (gl > 0.9) lr = lg = lb = gl;
        else {
          if (ground) { const N = g.N, gi = 1 / g.step; let i = (px - g.x0) * gi + 0.5 | 0, j = (pz - g.z0) * gi + 0.5 | 0; i = i < 0 ? 0 : i >= g.nx ? g.nx - 1 : i; j = j < 0 ? 0 : j >= g.nz ? g.nz - 1 : j; const o = (j * g.nx + i) * 3; nx = N[o]; ny = N[o + 1]; nz = N[o + 2]; }
          else if (round) {
            const vx = px - C[p3], vy = py - C[p3 + 1], vz = pz - C[p3 + 2], n0 = r === 2 ? 0 : (vx * a0 + vy * a1 + vz * a2) / (hx * hx), n1 = r === 3 ? 0 : (vx * b0 + vy * b1 + vz * b2) / (hy * hy), n2 = (vx * c0 + vy * c1 + vz * c2) / (hzz * hzz);
            nx = n0 * a0 + n1 * b0 + n2 * c0; ny = n0 * a1 + n1 * b1 + n2 * c1; nz = n0 * a2 + n1 * b2 + n2 * c2; const l = 1 / (sqrt(nx * nx + ny * ny + nz * nz) + 1e-9); nx *= l; ny *= l; nz *= l;
          }
          this.lamp(q1, y, id, px, py, pz, nx, ny, nz, soft); lr = min(5, lit[0] + gl); lg = min(5, lit[1] + gl); lb = min(5, lit[2] + gl);
        }
        const R1 = cr * lr * k, G1 = cg * lg * k, B1 = cb * lb * k, r1 = fr * q, g1 = fg * q, b1_ = fb * q; let U1 = 0, V1 = 0;
        if (mode === 1) { U1 = us + (dx * u0 + dy * u1 + dz * u2) * t * sc; V1 = vs + (dx * v0 + dy * v1 + dz * v2) * t * sc; } else if (mode > 1) { U1 = px; V1 = pz; }
        if (q1 > q0 || q1 === end) {
          let i = yw + q0; const n = q1 > q0 ? 1 / (q1 - q0) : 0, stop = q1 === end ? yw + e : yw + q1; if (n === 0) { R0 = R1; G0 = G1; B0 = B1; r0 = r1; g0 = g1; b0_ = b1_; U0 = U1; V0 = V1; }
          const dR = (R1 - R0) * n, dG = (G1 - G0) * n, dB = (B1 - B0) * n, dr = (r1 - r0) * n, dg = (g1 - g0) * n, db = (b1_ - b0_) * n;
          if (mode === 0) { let R = R0 + r0, G = G0 + g0, B = B0 + b0_; const eR = dR + dr, eG = dG + dg, eB = dB + db; for (; i < stop; i++) { out[i] = toR[R | 0] | toG[G | 0] | toB[B | 0]; R += eR; G += eG; B += eB; } }
          else if (mode === 1) {
            let U = U0 * 4096 | 0, V = V0 * 4096 | 0; const dU = (U1 - U0) * n * 4096 | 0, dV = (V1 - V0) * n * 4096 | 0, s2 = 12 - sh, mv = mk << sh;
            for (; i < stop; i++) { const v = pat[base + (U >> 12 & mk | V >> s2 & mv)]; out[i] = toR[R0 * v + r0 | 0] | toG[G0 * v + g0 | 0] | toB[B0 * v + b0_ | 0]; U += dU; V += dV; R0 += dR; G0 += dG; B0 += dB; r0 += dr; g0 += dg; b0_ += db; }
          } else {
            // the ground: its colour from what it's made of there
            const tint = g.tint, gx0 = g.x0, gz0 = g.z0, cw = this.cnx, cd = this.cnz, dU = (U1 - U0) * n, dV = (V1 - V0) * n;
            for (; i < stop; i++) {
              let v = 1 / 65535; if (mode > 2) { v *= (0.35 + 0.65 * pat[sp1 + (U0 * 2.3 & 31 | (V0 * 2.3 & 31) << 5)]) * (0.4 + 0.6 * pat[sp1 + (V0 * 1.1 & 31 | (U0 * 1.1 & 31) << 5)]); if (mode === 4) v *= 0.1 + 0.9 * pat[sp + (U0 * 9 & 63 | (V0 * 9 & 63) << 6)]; }
              let a = U0 - gx0 | 0, b = V0 - gz0 | 0; a = a < 0 ? 0 : a >= cw ? cw - 1 : a; b = b < 0 ? 0 : b >= cd ? cd - 1 : b; const m = (b * cw + a) * 3;
              out[i] = toR[tint[m] * v * R0 + r0 | 0] | toG[tint[m + 1] * v * G0 + g0 | 0] | toB[tint[m + 2] * v * B0 + b0_ | 0]; U0 += dU; V0 += dV; R0 += dR; G0 += dG; B0 += dB; r0 += dr; g0 += dg; b0_ += db;
            }
          }
        }
        if (q1 === end) break;
        q0 = q1; R0 = R1; G0 = G1; B0 = B1; r0 = r1; g0 = g1; b0_ = b1_; U0 = U1; V0 = V1; q1 = min(end, (q1 | 7) + 1);
      }
      x = e;
    }
  }

  // Edges ---------------------------------------------------------------------------------------------------------------
  // Wherever one thing stops and another starts there's a line of steps. How long each step is, and which way it goes at
  // its two ends, says where the edge really ran, and so how much of each pixel along it was the other thing
  smooth() {
    const { w, h, ID, VR } = this;
    for (let y = 0; y < h - 1; y++) {
      const o = y * w, p = o + w; let from = -1;
      for (let x = 0; x < w; x++) { if (ID[o + x] !== ID[p + x]) { if (from < 0) from = x; } else if (from >= 0) { this.step(o + from, x - from, 1, w, from > 0, true); from = -1; } }
      if (from >= 0) this.step(o + from, w - from, 1, w, from > 0, false);
    }
    VR.fill(-1);
    for (let y = 0; y < h; y++) {
      const o = y * w;
      for (let x = 0; x < w - 1; x++) { if (ID[o + x] !== ID[o + x + 1]) { if (VR[x] < 0) VR[x] = y; } else if (VR[x] >= 0) { const f = VR[x]; VR[x] = -1; this.step(f * w + x, y - f, w, 1, f > 0, true); } }
    }
    for (let x = 0; x < w - 1; x++) if (VR[x] >= 0) this.step(VR[x] * w + x, h - VR[x], w, 1, VR[x] > 0, false);
  }
  // i: the first pixel on this side of it. n: how many there are, `on` apart, with what's over the line `over` away
  step(i, n, on, over, a, b) {
    const { ID, out } = this; let s = 0, e = 0;
    if (a) { const q = ID[i - on]; s = q === ID[i] ? -0.5 : q === ID[i + over] ? 0.5 : 0; }
    if (b) { const j = i + n * on, q = ID[j]; e = q === ID[j - on] ? -0.5 : q === ID[j - on + over] ? 0.5 : 0; }
    if (s === 0 && e === 0) return;
    const half = n / 2;
    for (let k = 0; k < n; k++, i += on) {
      // how far over the line it was, at each side of this pixel
      let u, v; if (s * e < 0) { u = s + (e - s) * k / n; v = s + (e - s) * (k + 1) / n; } else { u = k < half ? s * (1 - k / half) : e * (k / half - 1); v = k + 1 < half ? s * (1 - (k + 1) / half) : e * ((k + 1) / half - 1); }
      let more = 0, less = 0; if (u >= 0 && v >= 0) more = (u + v) / 2; else if (u <= 0 && v <= 0) less = -(u + v) / 2; else { const c = u / (u - v); if (u > 0) { more = u * c / 2; less = -v * (1 - c) / 2; } else { less = -u * c / 2; more = v * (1 - c) / 2; } }
      const j = i + over, x = out[i], y = out[j];
      if (more > 0.02) out[i] = mix(x, y, more * 256 | 0); if (less > 0.02) out[j] = mix(y, x, less * 256 | 0);
    }
  }

  // Rain: a few hundred drops round about you, wherever there's no roof ----------------------------------------------------
  rain() {
    const much = this.sky.rain || 0; if (much < 0.02) return;
    const { M, F, hw, hh, w, h, Z, out, ex, ey, ez, fogL, t } = this, wind = this.sky.wind || [0, 0], n = min(1, 0.25 + much) * 520 | 0, wx = wind[0] * 0.16, wz = wind[1] * 0.16, fall = 62, B = 34, T = 22;
    const K = 1024 * this.gain, light = i => this.tone[min(4096, (fogL[i] * 2.1 + 0.05) * K) | 0], c = 0xff000000 | light(2) << 16 | light(1) << 8 | light(0), wrap = (v, m) => v - floor(v / m) * m, thick = h > 520 ? 2 : 1;
    for (let i = 0; i < n; i++) {
      const a = i * 0.754877666, b = i * 0.569840291, down = (t * fall * (0.9 + 0.2 * (b - floor(b)))) + i * 7.31;
      const y = wrap(-down - ey, T) - T * 0.42 + ey, x = wrap(a * B * 7.3 - ex, B) - B / 2 + ex, z = wrap(b * B * 5.7 - ez, B) - B / 2 + ez; if (this.under(x, y, z)) continue;
      const X = x - ex, Y = y - ey, V = z - ez, d = X * M[6] + Y * M[7] + V * M[8]; if (d < 1.2) continue;
      const long = 1.5, X2 = X + wx * long, Y2 = Y - long, V2 = V + wz * long, d2 = X2 * M[6] + Y2 * M[7] + V2 * M[8]; if (d2 < 1) continue;
      let sx = hw + F * (X * M[0] + Y * M[1] + V * M[2]) / d, sy = hh - F * (X * M[3] + Y * M[4] + V * M[5]) / d, tx = hw + F * (X2 * M[0] + Y2 * M[1] + V2 * M[2]) / d2, ty = hh - F * (X2 * M[3] + Y2 * M[4] + V2 * M[5]) / d2;
      if (ty < sy) { let q = sx; sx = tx; tx = q; q = sy; sy = ty; ty = q; } const y0 = max(0, sy | 0), y1 = min(h - 1, ty | 0), k = (tx - sx) / max(1, ty - sy), near = 1 / d, al = 26 + 60 / (1 + d * 0.12) | 0, wide = d < 7 ? thick : 1;
      for (let yy = y0; yy <= y1; yy++) { const xx = sx + (yy - sy) * k | 0; if (xx < 0 || xx + wide > w) continue; for (let j = yy * w + xx, e = j + wide; j < e; j++) if (near > Z[j]) out[j] = mix(out[j], c, al); }
    }
  }

  // it gets used to the dark, a little: how bright the picture came out settles how bright the next one is
  eyes() {
    const { out } = this; let s = 0, n = 0; for (let i = 37; i < out.length; i += 101) { const o = out[i]; s += (o & 255) * 0.3 + (o >> 8 & 255) * 0.59 + (o >> 16 & 255) * 0.11; n++; }
    const want = max(0.95, min(2.1, this.gain * Math.pow(74 / max(8, s / n), 1.1))); this.gain += (want - this.gain) * 0.05;
  }

  // Glass and water, from the back forwards -----------------------------------------------------------------------------
  over() {
    const { M, ex, ey, ez, TX, TY, TZ, F, hw, hh, wet, cd, ci } = this;
    // water first, a square at a time: whatever glass there is will be nearer
    for (let j = 0; j < this.wn; j++) {
      const y = wet[j * 4], x0 = wet[j * 4 + 1], z0 = wet[j * 4 + 2], s = wet[j * 4 + 3], v = y - ey; if (v > -0.02) continue;
      for (let k = 0; k < 4; k++) { const x = x0 + (k === 1 || k === 2 ? s : 0) - ex, z = z0 + (k > 1 ? s : 0) - ez; TX[k] = x * M[0] + v * M[1] + z * M[2]; TY[k] = x * M[3] + v * M[4] + z * M[5]; TZ[k] = x * M[6] + v * M[7] + z * M[8]; }
      const n = this.clip(4); if (n < 3) continue; const w = Math.sin(x0 * 0.9 + this.t * 0.9) * Math.sin(z0 * 0.7 - this.t * 0.7) * 0.07 + 1;
      // how flat you're looking along it decides how much sky's in it
      const d = hypot(x0 - ex, v, z0 - ez), flat = 1 - min(1, -v / (d + 0.01)), k = 0.35 + 0.65 * flat * flat * flat;
      this.wash(n, M[1] / (F * v), -M[4] / (F * v), (M[7] - M[1] * hw / F + M[4] * hh / F) / v, (0.018 + this.fogL[0] * 0.8 * k) * w, (0.026 + this.fogL[1] * 0.85 * k) * w, (0.034 + this.fogL[2] * 0.95 * k) * w, 0.72 + 0.2 * k);
    }
    for (let i = 1; i < this.cn; i++) { const d = cd[i], q = ci[i]; let j = i - 1; while (j >= 0 && cd[j] < d) { cd[j + 1] = cd[j]; ci[j + 1] = ci[j]; j--; } cd[j + 1] = d; ci[j + 1] = q; }
    for (let i = 0; i < this.cn; i++) this.prim(ci[i], true);
  }
  pane(m, a, b, c, i, n0, n1, n2) {
    const { C, A, H, COL, lit } = this, i3 = i * 3, i9 = i * 9, x = C[i3], y = C[i3 + 1], z = C[i3 + 2]; let q0 = n0 / H[i3], q1 = n1 / H[i3 + 1], q2 = n2 / H[i3 + 2];
    let nx = q0 * A[i9] + q1 * A[i9 + 3] + q2 * A[i9 + 6], ny = q0 * A[i9 + 1] + q1 * A[i9 + 4] + q2 * A[i9 + 7], nz = q0 * A[i9 + 2] + q1 * A[i9 + 5] + q2 * A[i9 + 8]; const l = 1 / hypot(nx, ny, nz); nx *= l; ny *= l; nz *= l;
    let sx = 0, sy = 0; for (let k = 0; k < m; k++) { sx += this.QX[k]; sy += this.QY[k]; } const tx = max(0, min(this.tw - 1, (sx / m) >> 4)), ty = max(0, min(this.th - 1, (sy / m) >> 4)), g = this.GLOW[i];
    if (g > 0) lit[0] = lit[1] = lit[2] = g; else this.glow(x, y, z, nx, ny, nz, ty * this.tw + tx, true);
    this.wash(m, a, b, c, COL[i3] * lit[0], COL[i3 + 1] * lit[1], COL[i3 + 2] * lit[2], 1 - this.TR[i]);
  }
  wash(n, a, b, c, r, g, bl, alpha) {
    this.tris += n - 2; if (!this.edges(n)) return; const { L, Rt, w, Z, out, ya, yb, tone, haze, fogL, hw, hh, F } = this, hk = 256 / (this.fogF * 1.02), al = alpha * 256 | 0, ia = 256 - al;
    for (let y = ya; y < yb; y++) {
      let x = ceil(L[y] - 0.5), e = ceil(Rt[y] - 0.5); if (x < 0) x = 0; if (e > w) e = w; if (x >= e) continue;
      let i = y * w + x, z = a * (x + 0.5) + b * (y + 0.5) + c; e += y * w; const mx = (x + (e - y * w)) / 2, rx = (mx - hw) / F, ry = (hh - y) / F, len = sqrt(1 + rx * rx + ry * ry), zm = a * mx + b * (y + 0.5) + c, h = haze[min(256, max(0, len / max(1e-4, zm) * hk)) | 0], k = (1 - h) * 1024 * this.gain, q = h * 1024 * this.gain;
      const R = tone[min(4096, r * k + fogL[0] * q) | 0] * al, G = tone[min(4096, g * k + fogL[1] * q) | 0] * al, B = tone[min(4096, bl * k + fogL[2] * q) | 0] * al;
      for (; i < e; i++) { if (z > Z[i]) { const o = out[i]; out[i] = 0xff000000 | ((o >> 16 & 255) * ia + B >> 8) << 16 | ((o >> 8 & 255) * ia + G >> 8) << 8 | ((o & 255) * ia + R >> 8); } z += a; }
    }
  }
}
// k in 256ths of the way from one colour to another
const mix = (a, b, k) => { const rb = a & 0xff00ff, g = a & 0xff00; return 0xff000000 | rb + (((b & 0xff00ff) - rb) * k >> 8) & 0xff00ff | g + (((b & 0xff00) - g) * k >> 8) & 0xff00; };
// and from one place, turned one way, to another
function between(a, b, k, out) {
  for (let i = 0; i < 12; i++) out[i] = a[i] + (b[i] - a[i]) * k;
  if (a[5] * b[5] + a[8] * b[8] + a[11] * b[11] < 0 || a[3] * b[3] + a[6] * b[6] + a[9] * b[9] < 0) { for (let i = 3; i < 12; i++) out[i] = b[i]; return out; } // (it's spun right round)
  let zx = out[5], zy = out[8], zz = out[11], l = 1 / (sqrt(zx * zx + zy * zy + zz * zz) || 1); zx *= l; zy *= l; zz *= l;
  let xx = out[3], xy = out[6], xz = out[9]; const d = xx * zx + xy * zy + xz * zz; xx -= zx * d; xy -= zy * d; xz -= zz * d; l = 1 / (sqrt(xx * xx + xy * xy + xz * xz) || 1); xx *= l; xy *= l; xz *= l;
  out[3] = xx; out[6] = xy; out[9] = xz; out[5] = zx; out[8] = zy; out[11] = zz; out[4] = zy * xz - zz * xy; out[7] = zz * xx - zx * xz; out[10] = zx * xy - zy * xx; return out;
}
const now = () => (globalThis.performance ? performance.now() : Date.now());
