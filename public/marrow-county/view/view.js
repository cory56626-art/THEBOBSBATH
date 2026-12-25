// Draws the Frames of FORMAT.md with nothing but arithmetic: no WebGL, no libraries.
//   Pass one writes, for every pixel, how near the nearest thing is and which face of what it is. Pass two works out the
// light on just those faces. Pass three lays glass and water over the top.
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
    this.cam = [0, 20, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]; this.fov = 70; this.lights = []; this.sea = null; this.t = 0; this.rigs = [];
    this.lift = 1; this.gain = 1.2;
    this.room(24000); this.top = RIGS; this.free = []; this.parts = new Map(); this.rigTop = 0;
    this.sight(null);
    // patterns, one after another
    const pat = patterns(); let n = 0; for (const p of pat) for (const m of p) n += m.length;
    this.pat = new Float32Array(n); this.patAt = new Int32Array(pat.length * 4); n = 0; pat.forEach((p, k) => p.forEach((m, l) => { this.pat.set(m, n); this.patAt[k * 4 + l] = n; n += m.length; }));
    // bright enough for a screen: a soft shoulder, then gamma
    this.tone = new Uint8Array(4097); for (let i = 0; i <= 4096; i++) { const v = i / 1024 * 1.25; this.tone[i] = min(255, Math.round(255 * Math.pow(v * (1 + v / 12) / (1 + v), 1 / 2.2))); }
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
    if (f.t !== undefined) this.t = f.t;
    if (f.cam) this.cam = f.cam; if (f.fov) this.fov = f.fov;
    if (f.sky) this.sight(f.sky);
    if (f.sea !== undefined && f.sea !== null) this.sea = f.sea;
    if (f.gone) for (const id of rows(f.gone)) this.drop(id);
    if (f.add) for (const p of rows(f.add)) this.add(p);
    if (f.move) { const m = f.move; for (let i = 0; i < (m.length || 0); i += 13) { const p = this.parts.get(m[i]); if (p) this.place(p, m, i + 1); } }
    if (f.lights) this.lights = rows(f.lights);
    if (f.rigs) { this.rigs = rows(f.rigs); this.rigTop = 0; for (const r of this.rigs) this.body(r); }
  }
  drop(id) { const p = this.parts.get(id); if (!p) return; for (const i of p.at) { this.RAD[i] = 0; this.free.push(i); } this.parts.delete(id); }
  add(q) {
    this.drop(q.id);
    const p = { id: q.id, at: [], bits: null, s: q.s, still: true };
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
    this.parts.set(q.id, p); this.place(p, q.cf, 0);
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
    const { L, Rt, w, Z, ID, ya, yb } = this;
    for (let y = ya; y < yb; y++) {
      let x = ceil(L[y] - 0.5), e = ceil(Rt[y] - 0.5); if (x < 0) x = 0; if (e > w) e = w; if (x >= e) continue;
      let i = y * w + x, z = a * (x + 0.5) + b * (y + 0.5) + c; e += y * w;
      for (; i < e; i++) { if (z > Z[i]) { Z[i] = z; ID[i] = id; } z += a; }
    }
  }

  // Drawing -------------------------------------------------------------------------------------------------------------
  size(w, h) {
    w = max(16, w | 0); h = max(16, h | 0); if (this.w === w && this.h === h) return; this.w = w; this.h = h;
    this.Z = new Float32Array(w * h); this.ID = new Int32Array(w * h); this.L = new Float64Array(h); this.Rt = new Float64Array(h);
    this.tw = (w + 15) >> 4; this.th = (h + 15) >> 4; this.tn = new Uint8Array(this.tw * this.th); this.tl = new Uint8Array(this.tw * this.th * 12);
    if (this.small) { this.small.width = w; this.small.height = h; this.image = this.sctx.createImageData(w, h); this.out8 = this.image.data; } else this.out8 = new Uint8ClampedArray(w * h * 4);
    this.out = new Uint32Array(this.out8.buffer, this.out8.byteOffset, w * h);
  }
  resize(w, h) { if (this.canvas) { if (this.canvas.width !== w) this.canvas.width = w; if (this.canvas.height !== h) this.canvas.height = h; } this.vw = max(16, w); this.vh = max(16, h); this.tall = 0; this.pick(); }
  // q: 0 (quick) to 1 (sharp), or 'low', 'medium', 'high'. It still drops by itself when a picture takes too long; quality(q, false) stops that
  quality(q, auto = true) { this.level = typeof q === 'string' ? { low: 0.15, medium: 0.6, high: 1 }[q] ?? 0.6 : max(0, min(1, q)); this.auto = auto; this.tall = 0; this.ema = 0; this.pick(); }
  pick() {
    const most = Math.round(132 + (min(480, this.vh || 480) - 132) * this.level * 0.9 + 0), start = min(most, 240);
    if (!this.tall) this.tall = start; this.most = most; const h = min(this.tall, most); this.size(Math.round(h * this.vw / this.vh), h);
  }
  draw() {
    const t0 = now(); this.paint(); const { ctx, canvas } = this;
    if (ctx) { this.sctx.putImageData(this.image, 0, 0); ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'medium'; ctx.drawImage(this.small, 0, 0, canvas.width, canvas.height); }
    const ms = now() - t0; this.stats.ms = ms; this.ema = this.ema ? this.ema * 0.85 + ms * 0.15 : ms;
    if (ctx && this.auto && ++this.held > 14) {
      if (this.ema > 62 && this.tall > 110) { this.tall = max(110, Math.round(this.tall * max(0.7, sqrt(50 / this.ema)))); this.held = 0; this.ema = 0; this.pick(); }
      else if (this.ema < 24 && this.tall < this.most && this.held > 45) { this.tall = min(this.most, Math.round(this.tall * 1.15)); this.held = 0; this.ema = 0; this.pick(); }
    }
  }
  // where a place in the world comes out on the canvas, for writing over it: { x, y, far } or null when it's behind you
  project(p) {
    const c = this.cam, x = p[0] - c[0], y = p[1] - c[1], z = p[2] - c[2], d = -(x * c[5] + y * c[8] + z * c[11]); if (d < NEAR) return null;
    const vh = this.canvas ? this.canvas.height : this.h, vw = this.canvas ? this.canvas.width : this.w, F = vh / 2 / Math.tan(this.fov * Math.PI / 360);
    return { x: vw / 2 + F * (x * c[3] + y * c[6] + z * c[9]) / d, y: vh / 2 - F * (x * c[4] + y * c[7] + z * c[10]) / d, far: d };
  }
  renderToBuffer(w, h) { this.size(w, h); const t0 = now(); this.paint(); this.stats.ms = now() - t0; return this.out8; }

  paint() {
    const { w, h, Z, ID } = this, c = this.cam;
    this.tris = 0; Z.fill(0); ID.fill(0); this.cn = 0; this.wn = 0;
    this.ex = c[0]; this.ey = c[1]; this.ez = c[2];
    // rows: right, up, ahead
    const M = this.M = this.M || new Float64Array(9); M[0] = c[3]; M[1] = c[6]; M[2] = c[9]; M[3] = c[4]; M[4] = c[7]; M[5] = c[10]; M[6] = -c[5]; M[7] = -c[8]; M[8] = -c[11];
    this.hw = w / 2; this.hh = h / 2; const F = this.F = h / 2 / Math.tan(this.fov * Math.PI / 360); this.sideX = w / 2 / F; this.sideY = h / 2 / F;
    const far = this.fogF * 1.02;
    for (let i = 0; i <= 256; i++) { const d = i / 256 * far, x = max(0, min(1, (d - this.fogN) / (this.fogF - this.fogN))); this.haze[i] = 1 - (1 - x) * (1 - x); }
    this.lamps(); this.prims(far); this.drawGround(); this.shade(); this.over(); this.eyes();
    this.stats.tris = this.tris; this.stats.w = w; this.stats.h = h;
  }

  prims(far) {
    const { C, RAD, LOD, TR, M, ex, ey, ez, F, seen, keys, order, bins } = this, sx = this.sideX, sy = this.sideY, kx = sqrt(1 + sx * sx), ky = sqrt(1 + sy * sy);
    const m0 = M[0], m1 = M[1], m2 = M[2], m3 = M[3], m4 = M[4], m5 = M[5], m6 = M[6], m7 = M[7], m8 = M[8];
    let n = 0; bins.fill(0); const near2 = max(40, F * 0.22);
    for (let pass = 0; pass < 2; pass++) for (let i = pass ? RIGS : 0, e = pass ? this.top : this.rigTop; i < e; i++) {
      const r = RAD[i]; if (r === 0) continue; const i3 = i * 3, x = C[i3] - ex, y = C[i3 + 1] - ey, z = C[i3 + 2] - ez;
      const d = x * m6 + y * m7 + z * m8; if (d < -r || d - r > far) continue;
      const lod = LOD[i]; if (lod !== 0 && (lod === 1) !== (d < (r > 6 ? near2 * 1.6 : near2))) { if (lod === 2 || r < 6 || d > near2 * 1.6) continue; }
      const u = x * m0 + y * m1 + z * m2; if (abs(u) > d * sx + r * kx) continue; const v = x * m3 + y * m4 + z * m5; if (abs(v) > d * sy + r * ky) continue;
      if (r * F < 0.7 * d) continue;
      if (TR[i] > 0.03) { if (this.cn < 2048) { this.cd[this.cn] = d; this.ci[this.cn++] = i; } continue; }
      if (n >= SEEN_MAX) break; const q = d - r; const b = q <= 0 ? 0 : min(511, (sqrt(q) * 32) | 0); keys[n] = b; seen[n++] = i; bins[b + 1]++;
    }
    for (let i = 1; i < 513; i++) bins[i] += bins[i - 1]; for (let i = 0; i < n; i++) order[bins[keys[i]]++] = seen[i];
    this.stats.prims = n; for (let i = 0; i < n; i++) this.prim(order[i], false);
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
    const { w, h, Z, ID, out, M, F, hw, hh, ex, ey, ez, C, A, H, COL, KIND, PAT, GLOW, pat, patAt, tone, haze, lit, fogL, g, tw } = this;
    const fr = fogL[0], fg = fogL[1], fb = fogL[2], hk = 256 / (this.fogF * 1.02), dxx = M[0] / F, dxy = M[1] / F, dxz = M[2] / F, sp = patAt[4 * 4], sp1 = patAt[4 * 4 + 1], top = this.day * 0.25 + 0.55, K = 1024 * this.gain, GK = K / 65535;
    const f32 = this.f32 = this.f32 || new Float32Array(8);
    for (let y = 0; y < h; y++) {
      const ry = (hh - y - 0.5) / F; let i = y * w, x = 0; const trow = (y >> 4) * tw;
      const bx = M[6] + M[3] * ry + M[0] * (0.5 - hw) / F, by = M[7] + M[4] * ry + M[1] * (0.5 - hw) / F, bz = M[8] + M[5] * ry + M[2] * (0.5 - hw) / F; // the way each pixel looks
      // the sky: thicker toward the bottom
      const el = (M[7] + M[4] * ry) / hypot(1, ry), sk = el <= 0 ? 1 : 1 - (1 - top) * min(1, el * 1.6);
      const sky = 0xff000000 | tone[min(4096, fb * sk * K) | 0] << 16 | tone[min(4096, fg * sk * K) | 0] << 8 | tone[min(4096, fr * sk * K) | 0];
      while (x < w) {
        const id = ID[i];
        if (id === 0) { do { out[i++] = sky; x++; } while (x < w && ID[i] === 0); continue; }
        const lim = min(w, (x | 7) + 1); let e = x + 1, j = i + 1; while (e < lim && ID[j] === id) { e++; j++; }
        const last = e - 1, n = last - x, tile = trow + (x >> 4);
        const ax = bx + dxx * x, ay = by + dxy * x, az = bz + dxz * x, cx = ax + dxx * n, cy = ay + dxy * n, cz = az + dxz * n;
        const ta = 1 / Z[i], tb = 1 / Z[j - 1], pax = ex + ax * ta, pay = ey + ay * ta, paz = ez + az * ta, pbx = ex + cx * tb, pby = ey + cy * tb, pbz = ez + cz * tb;
        const len = sqrt(ax * ax + ay * ay + az * az); const hz0 = haze[min(256, ta * len * hk) | 0]; let hz = hz0, dh = n ? (haze[min(256, tb * len * hk) | 0] - hz0) / n : 0;
        if (id === -1) {
          // the ground: its colour from what it's made of there
          const gi = 1 / g.step, nx = g.nx, nz = g.nz, N = g.N;
          let qx = (pax - g.x0) * gi + 0.5 | 0, qz = (paz - g.z0) * gi + 0.5 | 0; qx = qx < 0 ? 0 : qx >= nx ? nx - 1 : qx; qz = qz < 0 ? 0 : qz >= nz ? nz - 1 : qz; let k = (qz * nx + qx) * 3;
          this.glow(pax, pay, paz, N[k], N[k + 1], N[k + 2], tile, false); let lr = lit[0], lg = lit[1], lb = lit[2], dr = 0, dg = 0, db = 0;
          if (n) { qx = (pbx - g.x0) * gi + 0.5 | 0; qz = (pbz - g.z0) * gi + 0.5 | 0; qx = qx < 0 ? 0 : qx >= nx ? nx - 1 : qx; qz = qz < 0 ? 0 : qz >= nz ? nz - 1 : qz; k = (qz * nx + qx) * 3; this.glow(pbx, pby, pbz, N[k], N[k + 1], N[k + 2], tile, false); dr = (lit[0] - lr) / n; dg = (lit[1] - lg) / n; db = (lit[2] - lb) / n; }
          let rx = ax, rz = az; const tint = g.tint, gx0 = g.x0, gz0 = g.z0, cw = this.cnx, cd = this.cnz, close = ta < F * 0.16, mid = ta < F * 0.6;
          for (; i < j; i++) {
            const t = 1 / Z[i], wx = ex + rx * t, wz = ez + rz * t; let v = GK;
            if (mid) { const s1 = pat[sp1 + ((wx * 2.3 & 31) | (wz * 2.3 & 31) << 5)], s2 = pat[sp1 + ((wz * 1.1 & 31) | (wx * 1.1 & 31) << 5)]; v *= (0.35 + 0.65 * s1) * (0.4 + 0.6 * s2); if (close) v *= 0.1 + 0.9 * pat[sp + ((wx * 9 & 63) | (wz * 9 & 63) << 6)]; }
            let a = wx - gx0 | 0, b = wz - gz0 | 0; a = a < 0 ? 0 : a >= cw ? cw - 1 : a; b = b < 0 ? 0 : b >= cd ? cd - 1 : b;
            const m = (b * cw + a) * 3, u = (1 - hz) * v, q = hz * K;
            let R = tint[m] * lr * u + fr * q, G = tint[m + 1] * lg * u + fg * q, B = tint[m + 2] * lb * u + fb * q;
            out[i] = 0xff000000 | tone[B > 4096 ? 4096 : B | 0] << 16 | tone[G > 4096 ? 4096 : G | 0] << 8 | tone[R > 4096 ? 4096 : R | 0];
            rx += dxx; rz += dxz; hz += dh; lr += dr; lg += dg; lb += db;
          }
          x = e; continue;
        }
        const p = (id >> 6) - 1, face = id & 63, p3 = p * 3, p9 = p * 9; let kind = KIND[p];
        if (this.RAD[p] * F < 13 * ((C[p3] - ex) * M[6] + (C[p3 + 1] - ey) * M[7] + (C[p3 + 2] - ez) * M[8])) kind = LESS[kind];
        const S = SHAPES[kind], hx = H[p3], hy = H[p3 + 1], hzz = H[p3 + 2], gl = GLOW[p], cr = COL[p3], cg = COL[p3 + 1], cb = COL[p3 + 2], pt = PAT[p];
        const a0 = A[p9], a1 = A[p9 + 1], a2 = A[p9 + 2], b0 = A[p9 + 3], b1 = A[p9 + 4], b2 = A[p9 + 5], c0 = A[p9 + 6], c1 = A[p9 + 7], c2 = A[p9 + 8];
        let n0 = S.N[face * 4] / hx, n1 = S.N[face * 4 + 1] / hy, n2 = S.N[face * 4 + 2] / hzz, lr, lg, lb, dr = 0, dg = 0, db = 0; const r = SMOOTH[kind], round = r !== 0 && S.flat[face] === 0, soft = pt === 7;
        if (gl > 0.9) { lr = lg = lb = gl; }
        else {
          if (round) { const vx = pax - C[p3], vy = pay - C[p3 + 1], vz = paz - C[p3 + 2]; if (r !== 2) n0 = (vx * a0 + vy * a1 + vz * a2) / (hx * hx); else n0 = 0; if (r !== 3) n1 = (vx * b0 + vy * b1 + vz * b2) / (hy * hy); else n1 = 0; n2 = (vx * c0 + vy * c1 + vz * c2) / (hzz * hzz); }
          let nx = n0 * a0 + n1 * b0 + n2 * c0, ny = n0 * a1 + n1 * b1 + n2 * c1, nz = n0 * a2 + n1 * b2 + n2 * c2, l = 1 / (sqrt(nx * nx + ny * ny + nz * nz) + 1e-9); nx *= l; ny *= l; nz *= l;
          this.glow(pax, pay, paz, nx, ny, nz, tile, soft); lr = lit[0] + gl; lg = lit[1] + gl; lb = lit[2] + gl;
          if (n) {
            if (round) { const vx = pbx - C[p3], vy = pby - C[p3 + 1], vz = pbz - C[p3 + 2]; if (r !== 2) n0 = (vx * a0 + vy * a1 + vz * a2) / (hx * hx); if (r !== 3) n1 = (vx * b0 + vy * b1 + vz * b2) / (hy * hy); n2 = (vx * c0 + vy * c1 + vz * c2) / (hzz * hzz); nx = n0 * a0 + n1 * b0 + n2 * c0; ny = n0 * a1 + n1 * b1 + n2 * c1; nz = n0 * a2 + n1 * b2 + n2 * c2; l = 1 / (sqrt(nx * nx + ny * ny + nz * nz) + 1e-9); nx *= l; ny *= l; nz *= l; }
            this.glow(pbx, pby, pbz, nx, ny, nz, tile, soft); dr = (lit[0] + gl - lr) / n; dg = (lit[1] + gl - lg) / n; db = (lit[2] + gl - lb) / n;
          }
        }
        // the pattern on it, unless it's too far off to make one out
        const fine = 16 * ta / F, lv = fine < 1.3 ? 0 : fine < 2.6 ? 1 : fine < 5.2 ? 2 : fine < 9 ? 3 : 4;
        if (pt === 0 || lv === 4) {
          for (; i < j; i++) { const u = (1 - hz) * K, q = hz * K; let R = cr * lr * u + fr * q, G = cg * lg * u + fg * q, B = cb * lb * u + fb * q; out[i] = 0xff000000 | tone[B > 4096 ? 4096 : B | 0] << 16 | tone[G > 4096 ? 4096 : G | 0] << 8 | tone[R > 4096 ? 4096 : R | 0]; hz += dh; lr += dr; lg += dg; lb += db; }
        } else {
          n0 = abs(S.N[face * 4] / hx); n1 = abs(S.N[face * 4 + 1] / hy); n2 = abs(S.N[face * 4 + 2] / hzz);
          // which two ways it runs: the longer of them is along the grain
          let u0, u1, u2, v0, v1, v2, su, sv; const w0 = n0 >= n1 && n0 >= n2, w1 = !w0 && n1 >= n2;
          if (w0) { u0 = b0; u1 = b1; u2 = b2; su = hy; v0 = c0; v1 = c1; v2 = c2; sv = hzz; } else if (w1) { u0 = a0; u1 = a1; u2 = a2; su = hx; v0 = c0; v1 = c1; v2 = c2; sv = hzz; } else { u0 = a0; u1 = a1; u2 = a2; su = hx; v0 = b0; v1 = b1; v2 = b2; sv = hy; }
          if ((pt === 3 || pt === 5 || pt === 6) ? (w0 || w1 && false) : sv > su) { let t = u0; u0 = v0; v0 = t; t = u1; u1 = v1; v1 = t; t = u2; u2 = v2; v2 = t; t = su; su = sv; sv = t; }
          const sc = 16 >> lv, mk = 63 >> lv, sh = 6 - lv, base = patAt[pt * 4 + lv], ox = ex - C[p3], oy = ey - C[p3 + 1], oz = ez - C[p3 + 2], us = (ox * u0 + oy * u1 + oz * u2 + su) * sc + 65536 + (p & 7) * 9, vs = (ox * v0 + oy * v1 + oz * v2 + sv) * sc + 65536 + (p & 3) * (pt < 3 ? 16 : 0) * (sc / 16) + 0.01;
          let ru = (ax * u0 + ay * u1 + az * u2) * sc, rv = (ax * v0 + ay * v1 + az * v2) * sc; const du = (dxx * u0 + dxy * u1 + dxz * u2) * sc, dv = (dxx * v0 + dxy * v1 + dxz * v2) * sc;
          for (; i < j; i++) {
            const t = 1 / Z[i], u = (1 - hz) * K * pat[base + ((us + ru * t & mk) | (vs + rv * t & mk) << sh)], q = hz * K;
            let R = cr * lr * u + fr * q, G = cg * lg * u + fg * q, B = cb * lb * u + fb * q;
            out[i] = 0xff000000 | tone[B > 4096 ? 4096 : B | 0] << 16 | tone[G > 4096 ? 4096 : G | 0] << 8 | tone[R > 4096 ? 4096 : R | 0];
            ru += du; rv += dv; hz += dh; lr += dr; lg += dg; lb += db;
          }
        }
        x = e;
      }
    }
  }

  // it gets used to the dark, a little: how bright the picture came out settles how bright the next one is
  eyes() {
    const { out } = this; let s = 0, n = 0; for (let i = 37; i < out.length; i += 101) { const o = out[i]; s += (o & 255) * 0.3 + (o >> 8 & 255) * 0.59 + (o >> 16 & 255) * 0.11; n++; }
    const want = max(0.95, min(2.1, this.gain * Math.pow(74 / max(8, s / n), 1.1))); this.gain += (want - this.gain) * 0.06;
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
const now = () => (globalThis.performance ? performance.now() : Date.now());
