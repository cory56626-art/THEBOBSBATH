// What the simple shapes are made of, and which simple shapes stand in for each of the game's models.
// Every shape is convex and lives in a cube from -1 to 1; a "prim" is one of them, moved, turned and stretched.

export const BOX = 0, WEDGE = 1, CORNER = 2, BALL = 3, CYLX = 4, CYLY = 5, TAPER = 6, CONE = 7, BALLO = 8, CYLXO = 9, CONEO = 10, TAPERO = 11, SLAB = 12, FINGER = 13;
export const SMOOTH = new Uint8Array(16); // 0 flat, 1 round every way, 2 round about X, 3 round about Y
SMOOTH[BALL] = SMOOTH[BALLO] = 1; SMOOTH[CYLX] = SMOOTH[CYLXO] = 2; SMOOTH[CYLY] = SMOOTH[TAPER] = SMOOTH[TAPERO] = SMOOTH[FINGER] = 3;
export const LESS = new Uint8Array(16).map((_, i) => i); // what to draw instead when it's small
LESS[BALL] = BALLO; LESS[CYLX] = CYLXO; LESS[TAPER] = TAPERO; LESS[CONE] = CONEO; LESS[FINGER] = TAPERO;

function hull(verts, faces, round) {
  // faces are lists of corners; which way they face is worked out here (away from the middle)
  const nv = verts.length, nf = faces.length, V = new Float32Array(nv * 3), N = new Float32Array(nf * 4), at = new Int32Array(nf + 1), idx = [], flat = new Uint8Array(nf);
  verts.forEach((v, i) => V.set(v, i * 3));
  let mid = [0, 0, 0]; for (const v of verts) for (let k = 0; k < 3; k++) mid[k] += v[k] / nv;
  faces.forEach((f, i) => {
    let nx = 0, ny = 0, nz = 0;
    for (let k = 0; k < f.length; k++) { const a = verts[f[k]], b = verts[f[(k + 1) % f.length]]; nx += (a[1] - b[1]) * (a[2] + b[2]); ny += (a[2] - b[2]) * (a[0] + b[0]); nz += (a[0] - b[0]) * (a[1] + b[1]); }
    const l = Math.hypot(nx, ny, nz); nx /= l; ny /= l; nz /= l;
    const p = verts[f[0]]; let d = nx * p[0] + ny * p[1] + nz * p[2];
    if (nx * (p[0] - mid[0]) + ny * (p[1] - mid[1]) + nz * (p[2] - mid[2]) < 0) { nx = -nx; ny = -ny; nz = -nz; d = -d; }
    N.set([nx, ny, nz, d], i * 4); at[i] = idx.length; idx.push(...f); flat[i] = round && round(i) ? 0 : 1;
  });
  at[nf] = idx.length;
  return { nv, nf, V, N, at, idx: new Int32Array(idx), flat };
}
const cube = [[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]];
function drum(sides, top, along) { // along 0: X, 1: Y. top: how wide the far end is
  const v = [], f = [], put = (a, r, t) => { const c = Math.cos(t) * r, s = Math.sin(t) * r; v.push(along ? [c, a, s] : [a, c, s]); };
  for (let i = 0; i < sides; i++) { const t = (i + 0.5) / sides * Math.PI * 2; put(-1, 1, t); }
  if (top > 0) for (let i = 0; i < sides; i++) put(1, top, (i + 0.5) / sides * Math.PI * 2); else put(1, 0, 0);
  for (let i = 0; i < sides; i++) { const j = (i + 1) % sides; f.push(top > 0 ? [i, j, sides + j, sides + i] : [i, j, sides]); }
  f.push([...Array(sides).keys()]); if (top > 0) f.push([...Array(sides).keys()].map(i => sides + i));
  return hull(v, f, i => i < sides);
}
function globe(around, rows) {
  const v = [[0, 1, 0]], f = [];
  for (let r = 1; r < rows; r++) for (let i = 0; i < around; i++) { const a = r / rows * Math.PI, t = i / around * Math.PI * 2; v.push([Math.sin(a) * Math.cos(t), Math.cos(a), Math.sin(a) * Math.sin(t)]); }
  v.push([0, -1, 0]); const k = (r, i) => 1 + (r - 1) * around + i % around;
  for (let i = 0; i < around; i++) { f.push([0, k(1, i), k(1, i + 1)]); for (let r = 1; r < rows - 1; r++) f.push([k(r, i), k(r, i + 1), k(r + 1, i + 1), k(r + 1, i)]); f.push([k(rows - 1, i), k(rows - 1, i + 1), v.length - 1]); }
  return hull(v, f, () => true);
}
export const SHAPES = [];
SHAPES[BOX] = hull(cube, [[1, 2, 6, 5], [0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4], [4, 5, 6, 7], [0, 3, 2, 1]]);
// (a wedge slopes up from its front edge, -Z, to the top of its back)
SHAPES[WEDGE] = hull([[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1], [-1, 1, 1], [1, 1, 1]], [[0, 1, 2, 3], [3, 2, 5, 4], [0, 4, 5, 1], [0, 3, 4], [1, 5, 2]]);
SHAPES[CORNER] = hull([[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1], [1, 1, -1]], [[0, 1, 2, 3], [0, 4, 1], [1, 4, 2], [0, 3, 4], [3, 2, 4]]);
SHAPES[BALL] = globe(9, 6); SHAPES[BALLO] = globe(5, 3);
SHAPES[CYLX] = drum(12, 1, 0); SHAPES[CYLXO] = drum(6, 1, 0); SHAPES[CYLY] = drum(9, 1, 1);
SHAPES[TAPER] = drum(9, 0.62, 1); SHAPES[TAPERO] = drum(4, 0.62, 1); SHAPES[FINGER] = drum(7, 0.86, 1); SHAPES[CONE] = drum(8, 0, 1); SHAPES[CONEO] = drum(5, 0, 1);
SHAPES[SLAB] = hull(cube.map(([x, y, z]) => y > 0 ? [x * 0.72, y, z * 0.8] : [x, y, z]), [[1, 2, 6, 5], [0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4], [4, 5, 6, 7], [0, 3, 2, 1]]); // a box that's narrower on top

// Materials: which pattern goes on them ------------------------------------------------------------------------------------
export const PATTERN = { none: 0, planks: 1, wood: 2, brick: 3, speck: 4, shingle: 5, tile: 6, leaf: 7, metal: 8, stone: 9, cloth: 10, bark: 11 };
export function patternOf(m) {
  switch (m) {
    case 'WoodPlanks': return 1; case 'Wood': return 2; case 'Brick': return 3; case 'RoofShingles': case 'ClayRoofTiles': return 5;
    case 'CeramicTiles': return 6; case 'Metal': case 'CorrodedMetal': case 'DiamondPlate': return 8; case 'Slate': case 'Cobblestone': case 'Rock': return 9; case 'Fabric': case 'Carpet': return 10;
    case 'SmoothPlastic': case 'Plastic': case 'Neon': case 'Glass': case 'ForceField': return 0; default: return 4;
  }
}
// 64 x 64 of brightness, 255 = 1.25 times, 204 = as it is; then the same at half the size, and half again
export function patterns() {
  const out = []; let seed = 7; const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647;
  const W = 64;
  const wrapNoise = (cells, amp, a) => { const g = Array.from({ length: cells * cells }, rnd); for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const fx = x / W * cells, fy = y / W * cells, i = fx | 0, j = fy | 0, s = t => t * t * (3 - 2 * t), u = s(fx - i), v = s(fy - j), q = (a, b) => g[(b % cells) * cells + a % cells]; a[y * W + x] += ((q(i, j) * (1 - u) + q(i + 1, j) * u) * (1 - v) + (q(i, j + 1) * (1 - u) + q(i + 1, j + 1) * u) * v - 0.5) * amp; } };
  const streak = (a, n, amp) => { for (let k = 0; k < n; k++) { let x = rnd() * W | 0, y = rnd() * W | 0, l = 8 + rnd() * 34 | 0, d = (rnd() - 0.55) * amp; for (let i = 0; i < l; i++) a[y * W + (x + i) % W] += d; } };
  for (let k = 0; k < 12; k++) {
    const a = new Float32Array(W * W).fill(1);
    if (k === 1) { for (let b = 0; b < 4; b++) { const s = 0.86 + rnd() * 0.24, cut = rnd() * W | 0; for (let y = b * 16; y < b * 16 + 16; y++) for (let x = 0; x < W; x++) a[y * W + x] = y % 16 === 0 ? 0.42 : s * (x === cut ? 0.6 : 1); } streak(a, 130, 0.2); }
    else if (k === 2) { streak(a, 220, 0.2); wrapNoise(6, 0.16, a); }
    else if (k === 3) { for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const r = y >> 3, bx = (x + (r & 1) * 8) & 63; a[y * W + x] = y % 8 === 0 || bx % 16 === 0 ? 1.22 : 0.82 + ((r * 7 + (bx >> 4) * 13) % 5) * 0.055; } wrapNoise(32, 0.12, a); }
    else if (k === 4) { wrapNoise(32, 0.2, a); wrapNoise(7, 0.16, a); }
    else if (k === 5) { for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const r = y >> 3, bx = (x + r * 5) & 63; a[y * W + x] = (y % 8 === 0 ? 0.5 : bx % 8 === 0 ? 0.66 : 0.82 + ((r * 5 + (bx >> 3) * 11) % 7) * 0.05); } }
    else if (k === 6) { for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) a[y * W + x] = y % 16 === 0 || x % 16 === 0 ? 0.62 : 0.97 + (((x >> 4) + (y >> 4)) & 1) * 0.06; }
    else if (k === 7) { wrapNoise(32, 0.9, a); wrapNoise(11, 0.5, a); }
    else if (k === 8) { wrapNoise(9, 0.14, a); streak(a, 60, 0.08); }
    else if (k === 9) { wrapNoise(10, 0.5, a); wrapNoise(32, 0.2, a); }
    else if (k === 10) { wrapNoise(32, 0.16, a); wrapNoise(5, 0.2, a); }
    else if (k === 11) { for (let x = 0; x < W; x += 1) { const d = (rnd() - 0.5) * 0.5; for (let y = 0; y < W; y++) a[x * W + y] += d; } wrapNoise(9, 0.3, a); }
    const mip = [a]; for (let s = 32; s >= 8; s >>= 1) { const p = mip[mip.length - 1], q = new Float32Array(s * s); for (let y = 0; y < s; y++) for (let x = 0; x < s; x++) q[y * s + x] = (p[y * 2 * s * 2 + x * 2] + p[y * 2 * s * 2 + x * 2 + 1] + p[(y * 2 + 1) * s * 2 + x * 2] + p[(y * 2 + 1) * s * 2 + x * 2 + 1]) / 4; mip.push(q); }
    out.push(mip);
  }
  return out;
}

// Stand-ins for the game's models ------------------------------------------------------------------------------------------
// [shape, middle x y z, size x y z, colour, pattern, near/far] in shares of the model's own size (middle 0 = centre).
// near/far: 1 only up close, 2 only from a long way off
const bark = 0x4a4038, needle = 0x2b3a25, needle2 = 0x35452b, needle3 = 0x22301f, dead = 0x6b6156, wood = 0x7a5b3c, dark = 0x4a3524, paint = 0xb9b09a, iron = 0x55585c, black = 0x26272a, steel = 0x8b9094, rust = 0x7c4a2c, white = 0xd8d5cb, cloth = 0x6f6a5a, red = 0x8f2f24, green = 0x4c5a3a, blue = 0x3f566d, stone = 0x6e6d68, moss = 0x5a5f45, straw = 0x7d7648, brass = 0xa08040;
const L = 7, W = 2, M = 8, B = 11, S = 9, C = 10, P = 1;
const legs4 = (col, h, w = 0.09) => [-1, 1].flatMap(x => [-1, 1].map(z => [BOX, x * (0.5 - w / 2) * 0.94, -0.5 + h / 2, z * (0.5 - w / 2) * 0.94, w, h, w, col, W]));
const pine = (n, base, spread, a, b) => {
  const out = [[TAPER, 0, -0.06, 0, 0.055, 0.88, 0.055, bark, B, 1], [TAPERO, 0, -0.06, 0, 0.055, 0.88, 0.055, bark, 0, 2]];
  for (let i = 0; i < n; i++) { const u = i / (n - 1), h = (0.5 - base) / n * 2.0, y = base + (0.5 - base) * (i + 0.5) / n * 0.97; const w = spread * (1 - 0.72 * u) * (i % 2 ? 0.88 : 1); out.push([CONE, (i % 3 - 1) * 0.035, y, ((i * 2) % 3 - 1) * 0.035, w, h * 0.8, w, i % 2 ? a : b, L, 1]); }
  out.push([CONEO, 0, base + (0.5 - base) * 0.32, 0, spread * 0.92, (0.5 - base) * 0.8, spread * 0.92, a, 0, 2], [CONEO, 0, base + (0.5 - base) * 0.68, 0, spread * 0.58, (0.5 - base) * 0.66, spread * 0.58, b, 0, 2]);
  // a few bare branches under it
  for (let i = 0; i < 4; i++) { const t = i * 2.4, r = 0.13; out.push([CYLXO, Math.cos(t) * r, base - 0.05 - i * 0.05, Math.sin(t) * r, 0.24, 0.007, 0.014, bark, 0, 1, t]); }
  return out;
};
const snag = (lean, n) => { const out = [[TAPER, 0, 0, 0, 0.13, 1, 0.13, dead, B, 0]]; for (let i = 0; i < n; i++) { const t = i * 2.1 + lean, y = -0.05 + i * 0.5 / n; out.push([CYLXO, Math.cos(t) * 0.22, y, Math.sin(t) * 0.22, 0.42, 0.018, 0.035, dead, 0, 1, t]); } return out; };
const tufts = (n, col, h, r) => { const out = []; for (let i = 0; i < n; i++) { const t = i * 2.4, q = Math.sqrt((i + 0.4) / n) * 0.34; out.push([CONEO, Math.cos(t) * q, -0.5 + h * (0.42 + 0.08 * (i % 3)), Math.sin(t) * q, r, h * (0.84 + 0.16 * (i % 3)), r, i % 2 ? col : col + 0x080804, 0, i > 5 ? 1 : 0]); } return out; };
const chair = (c, back = 1) => [...legs4(c, 0.5, 0.1), [BOX, 0, 0.0, 0, 0.94, 0.05, 0.9, c, W], ...(back ? [[BOX, 0, 0.36, 0.43, 0.9, 0.24, 0.05, c, W], [BOX, -0.42, 0.2, 0.43, 0.08, 0.6, 0.06, c, W], [BOX, 0.42, 0.2, 0.43, 0.08, 0.6, 0.06, c, W]] : [])];
const table = (c, h = 0.93) => [...legs4(c, h, 0.07), [BOX, 0, 0.46, 0, 1, 0.07, 1, c, P]];
const chest = (c, rows, knob = brass) => { const out = [[BOX, 0, 0, 0, 1, 1, 0.94, c, W]]; for (let i = 0; i < rows; i++) { const y = -0.5 + (i + 0.5) / rows; out.push([BOX, 0, y, -0.485, 0.9, 0.84 / rows, 0.03, c + 0x0c0a08, W, 1], [BALLO, 0, y, -0.51, 0.05, 0.05 * 1, 0.05, knob, 0, 1]); } return out; };
const shelf = (c, n) => { const out = [[BOX, -0.48, 0, 0, 0.04, 1, 0.96, c, W], [BOX, 0.48, 0, 0, 0.04, 1, 0.96, c, W]]; for (let i = 0; i < n; i++) out.push([BOX, 0, -0.47 + 0.94 * i / (n - 1), 0, 0.96, 0.035, 0.94, c, W]); return out; };
const wheels = (r, w, z, y = -0.5) => [-1, 1].flatMap(x => [-1, 1].map(k => [CYLX, x * (0.5 - w / 2), y + r / 2, k * z, w, r, r * 0.42, black, 0]));
const car = (col, glass = 0x2b343c) => [[BOX, 0, -0.1, 0, 0.94, 0.36, 0.98, col, M], [SLAB, 0, 0.27, 0.06, 0.84, 0.42, 0.5, glass, 0], [BOX, 0, 0.47, 0.06, 0.62, 0.05, 0.4, col, M], ...wheels(0.42, 0.14, 0.31), [BOX, -0.33, -0.03, -0.491, 0.14, 0.09, 0.01, white, 0, 1], [BOX, 0.33, -0.03, -0.491, 0.14, 0.09, 0.01, white, 0, 1], [BOX, 0, -0.22, -0.493, 0.9, 0.08, 0.015, steel, M, 1]];
const boulder = c => [[BALL, 0, -0.08, 0, 1, 0.9, 0.9, c, S], [BALL, 0.18, -0.14, 0.1, 0.7, 0.72, 0.8, c - 0x080808, S, 1]];
const haft = (col, head) => [[CYLY, 0, 0, 0, 0.55, 1, 0.3, col, W], ...head];
const barrel = c => [[CYLY, 0, 0, 0, 1, 1, 1, c, M], [CYLY, 0, 0.18, 0, 1.03, 0.03, 1.03, c - 0x101010, M, 1], [CYLY, 0, -0.18, 0, 1.03, 0.03, 1.03, c - 0x101010, M, 1]];
const bed = c => [[BOX, 0, -0.22, 0, 0.9, 0.22, 0.94, white, C], [BOX, 0, -0.17, -0.12, 0.93, 0.2, 0.7, c, C], [BOX, 0, 0, 0.485, 1, 1, 0.03, dark, W], [BOX, 0, -0.12, -0.485, 1, 0.76, 0.03, dark, W], [BOX, 0, -0.08, 0.36, 0.62, 0.1, 0.16, 0xc9c4b4, C]];
// the guns are measured out in studs from where they're gripped, as the game's own Guns.luau has them (the muzzle down -Z),
// because you look along the top of one with an eye right behind it: nothing may stand higher than its sights but the sights
const studs = (size, mid, list) => list.map(([k, x, y, z, w, h, d, ...rest]) => rest[3] ? [k, (x - mid[0]) / size[0], (y - mid[1]) / size[1], (z - mid[2]) / size[2], d / size[0], h / size[1], w / size[2], ...rest] : [k, (x - mid[0]) / size[0], (y - mid[1]) / size[1], (z - mid[2]) / size[2], w / size[0], h / size[1], d / size[2], ...rest]);
const tube = (y, from, to, r, col) => [CYLX, 0, y, (from + to) / 2, r, r, to - from, col, M, 0, Math.PI / 2], bit = (x, y, from, to, w, h, col, pat) => [BOX, x, y, (from + to) / 2, w, h, to - from, col, pat];
const gunmetal = 0x34373a, walnut = 0x5f3f26, sights = 0x6f7376;
const riflebits = [tube(0.215, -2.765, -0.75, 0.055, gunmetal), bit(0, 0.17, -0.78, -0.12, 0.075, 0.11, gunmetal, M), bit(0, 0.1, -2.05, -0.2, 0.1, 0.12, walnut, W), bit(0, 0.03, -0.2, 0.32, 0.09, 0.15, walnut, W), bit(0, -0.09, 0.3, 0.99, 0.12, 0.34, walnut, W), bit(0, -0.04, -0.42, -0.1, 0.03, 0.07, gunmetal, M),
  bit(-0.028, 0.268, -1.0, -0.97, 0.026, 0.066, sights, 0), bit(0.028, 0.268, -1.0, -0.97, 0.026, 0.066, sights, 0), bit(0, 0.275, -2.73, -2.66, 0.018, 0.068, sights, 0)];
const pumpbits = [tube(0.176, -2.592, -0.75, 0.07, gunmetal), tube(0.08, -2.3, -0.75, 0.06, gunmetal), bit(0, 0.12, -0.9, -0.1, 0.09, 0.17, gunmetal, M), bit(0, 0.02, -0.12, 0.35, 0.085, 0.14, dark, W), bit(0, -0.11, 0.33, 1.1, 0.12, 0.34, dark, W), bit(0, -0.03, -0.42, -0.1, 0.03, 0.08, gunmetal, M), bit(0, 0.226, -2.56, -2.52, 0.022, 0.034, brass, 0)];
const wheelbits = [tube(0.2273, -0.6655, -0.42, 0.06, gunmetal), bit(0, 0.262, -0.64, -0.12, 0.03, 0.028, gunmetal, M), bit(0, 0.13, -0.44, -0.1, 0.05, 0.1, gunmetal, M), bit(0, 0.18, -0.13, 0.02, 0.06, 0.16, gunmetal, M), bit(0, -0.03, -0.09, 0.08, 0.085, 0.36, walnut, W), bit(0, 0.03, -0.3, -0.1, 0.025, 0.06, gunmetal, M), bit(0, 0.277, -0.65, -0.62, 0.016, 0.022, sights, 0)];
const whole = { rifle: studs([0.23, 0.67, 3.78], [0.0343, -0.0202, -0.8815], [...riflebits, bit(0.055, 0.19, -0.5, -0.46, 0.13, 0.04, steel, M)]), gun12: studs([0.17, 0.58, 3.7], [0, -0.0435, -0.7407], [...pumpbits, bit(0, 0.0825, -1.6, -0.85, 0.13, 0.13, dark, W)]), gun38: studs([0.14, 0.51, 0.78], [0, 0.0434, -0.2755], [...wheelbits, tube(0.1833, -0.42, -0.18, 0.13, gunmetal)]) };

export const MODELS = {
  pine1: pine(6, -0.16, 1, needle, needle2), pine2: pine(6, -0.06, 0.95, needle2, needle), pine3: pine(5, -0.2, 0.95, needle3, needle), spruce1: pine(5, -0.4, 1, needle3, needle), spruce2: pine(5, -0.44, 1, needle, needle3),
  snag1: snag(0, 6), snag2: snag(1, 6), snag3: snag(2, 4), snag4: snag(0.6, 4), snag5: snag(1.7, 3),
  tuft: tufts(14, straw, 1, 0.055), fern: tufts(8, 0x3d4d2a, 0.95, 0.3), thicket: [[BALL, -0.12, -0.2, 0.05, 0.66, 0.62, 0.7, 0x47422f, L], [BALL, 0.18, -0.12, -0.12, 0.56, 0.7, 0.56, 0x3f3d2b, L], ...tufts(9, 0x4f4937, 0.9, 0.05)], kelp1: [[BALLO, 0, -0.2, 0, 1, 0.5, 1, 0x3a3a1e, L]], kelp2: [[BALLO, 0, -0.2, 0, 1, 0.5, 1, 0x3a3a1e, L]],
  log: [[CYLX, 0, -0.1, 0, 1, 0.62, 0.42, bark, B], [CYLX, 0.2, 0.2, 0.2, 0.3, 0.1, 0.08, bark, B, 1]], stump: [[TAPER, 0, 0, 0, 0.7, 1, 0.7, bark, B], [CYLY, 0, 0.47, 0, 0.46, 0.06, 0.46, 0x9a8260, W]], knot: [[BALL, 0, -0.1, 0, 0.8, 0.8, 0.8, 0x4c4037, B], ...snag(1, 5).slice(1)],
  rock1: boulder(stone), rock2: boulder(stone), boulder1: boulder(stone), boulder2: boulder(0x65635c), boulder3: boulder(0x5d6064), rubble: [[BALL, -0.15, -0.2, 0, 0.7, 0.6, 0.7, stone, S], [BOX, 0.2, -0.3, 0.1, 0.4, 0.3, 0.5, 0x7a5148, 3], [BALLO, 0.1, -0.25, -0.25, 0.5, 0.5, 0.4, 0x77746c, S]], ice: boulder(0xa8bcc4),
  car: [[BOX, 0, -0.16, 0, 0.98, 0.6, 0.98, 0x8b887c, C], [SLAB, 0, 0.27, 0.04, 0.9, 0.46, 0.58, 0x8b887c, C], ...wheels(0.36, 0.12, 0.32)], sedan1: car(0x6a2f28), sedan2: car(0x39536a), wreck: [[BOX, 0, -0.1, 0, 0.7, 0.4, 0.9, rust, M], [SLAB, 0, 0.2, 0, 0.6, 0.4, 0.45, 0x5b3a28, M]],
  pickup: [[BOX, 0, -0.08, 0, 0.94, 0.34, 0.98, 0x5b6b58, M], [SLAB, 0, 0.27, -0.06, 0.84, 0.42, 0.26, 0x2b343c, 0], [BOX, 0, 0.47, -0.06, 0.62, 0.05, 0.2, 0x5b6b58, M], ...wheels(0.42, 0.14, 0.32), [BOX, -0.33, -0.03, -0.491, 0.14, 0.09, 0.01, white, 0, 1], [BOX, 0.33, -0.03, -0.491, 0.14, 0.09, 0.01, white, 0, 1]],
  bus: [[BOX, 0, 0.06, 0, 0.92, 0.84, 1, 0xb58a2e, M], [BOX, 0, 0.2, 0, 0.94, 0.24, 0.9, 0x2b343c, 0], ...wheels(0.26, 0.12, 0.33)],
  trawler: [[SLAB, 0, -0.32, 0, 0.8, 0.36, 0.98, 0x3d4f58, M], [BOX, 0, -0.02, 0.14, 0.55, 0.26, 0.28, 0xb8b4a6, P], [CYLY, 0, 0.2, -0.1, 0.035, 0.6, 0.012, dark, W], [CYLY, 0, 0.2, 0.3, 0.03, 0.5, 0.01, dark, W]], skiff: [[BOX, 0, -0.3, 0, 0.9, 0.4, 0.9, 0x5c6d6a, P], [BOX, 0, 0.0, 0.1, 0.8, 0.1, 0.06, wood, W], [BOX, 0, 0.0, -0.2, 0.7, 0.1, 0.06, wood, W]],
  streetlamp: [[CYLY, 0, -0.02, 0, 0.12, 0.96, 0.22, iron, M], [BOX, 0, 0.46, 0, 0.9, 0.05, 0.5, iron, M], [TAPER, 0, -0.45, 0, 0.3, 0.1, 0.55, iron, M]], streetlamp2: [[CYLY, 0, 0, 0.3, 0.2, 1, 0.1, iron, M], [BOX, 0, 0.44, -0.1, 0.7, 0.08, 0.8, iron, M]], pole: [[CYLY, 0, 0, 0, 1, 1, 1, wood, W]], stoplight: [[BOX, 0, 0, 0, 0.45, 0.9, 0.45, 0xa88a2a, M], [BALLO, 0, 0.3, -0.22, 0.3, 0.16, 0.2, red, 0], [BALLO, 0, 0, -0.22, 0.3, 0.16, 0.2, 0x9a7a20, 0], [BALLO, 0, -0.3, -0.22, 0.3, 0.16, 0.2, 0x2f5a38, 0]],
  mailbox: [[BOX, 0, -0.15, 0, 0.14, 0.7, 0.05, wood, W], [BOX, 0, 0.33, 0, 0.95, 0.24, 0.8, 0x59656b, M], [CYLX, 0, 0.42, 0, 0.9, 0.16, 0.7, 0x59656b, M]], hydrant: [[CYLY, 0, -0.05, 0, 0.6, 0.85, 0.5, red, M], [BALL, 0, 0.35, 0, 0.62, 0.3, 0.52, red, M], [CYLX, 0, 0.08, 0, 1, 0.18, 0.2, red, M]], payphone: [[BOX, 0, 0, 0, 1, 1, 1, 0x2f4a6a, M], [BOX, 0, 0.1, -0.5, 0.7, 0.6, 0.05, black, M]],
  fence1: [[BOX, 0, 0, 0, 1, 1, 0.3, 0x6d665a, P]], fence2: [[BOX, 0, 0, 0, 1, 1, 0.3, 0x6d665a, P]], barrier: [[SLAB, 0, 0, 0, 1, 1, 1, 0x9a978e, 4]], bollard: [[CYLY, 0, 0, 0, 0.5, 1, 0.5, iron, M]], grave1: [[BOX, 0, 0, 0, 0.8, 1, 0.4, 0x7b7b76, S]], grave2: [[BOX, 0, 0, 0, 0.3, 1, 0.3, 0x7b7b76, S], [BOX, 0, 0.2, 0, 1, 0.16, 0.3, 0x7b7b76, S]],
  steeple: [[BOX, 0, -0.3, 0, 0.8, 0.4, 0.8, 0xc9c5b8, P], [CONE, 0, 0.2, 0, 1, 0.6, 1, 0x44474b, 5]], lighthouse: [[TAPER, 0, -0.05, 0, 0.75, 0.86, 0.7, 0xc9c5b8, 4], [CYLY, 0, 0.42, 0, 0.5, 0.1, 0.45, 0x30363a, 0], [CONE, 0, 0.48, 0, 0.6, 0.06, 0.55, red, M]], crane: [[BOX, 0, -0.3, 0.2, 0.7, 0.4, 0.3, rust, M], [BOX, 0, 0.1, 0, 0.12, 0.8, 0.06, rust, M], [BOX, 0, 0.44, -0.1, 0.12, 0.05, 0.8, rust, M]],
  chair: chair(paint), chair2: chair(wood), chair3: chair(wood), stool: chair(paint, 0), barstool: [[CYLY, 0, 0, 0, 0.12, 0.95, 0.12, steel, M], [CYLY, 0, 0.44, 0, 0.9, 0.12, 0.9, red, C], [CYLY, 0, -0.47, 0, 0.8, 0.05, 0.8, steel, M]], rocker: chair(dark), wheelchair: [[BOX, 0, -0.05, 0, 0.7, 0.06, 0.5, blue, C], [BOX, 0, 0.25, 0.25, 0.7, 0.45, 0.06, blue, C], [CYLX, -0.45, -0.18, 0.1, 0.06, 0.64, 0.62, black, 0], [CYLX, 0.45, -0.18, 0.1, 0.06, 0.64, 0.62, black, 0]],
  table: table(0xa39a83), table2: table(wood), roundtable: [[CYLY, 0, 0.46, 0, 1, 0.07, 1, wood, W], [CYLY, 0, 0, 0, 0.16, 0.94, 0.16, dark, W], [CYLY, 0, -0.47, 0, 0.55, 0.05, 0.55, dark, W]], desk: [[BOX, 0, 0.45, 0, 1, 0.09, 1, 0x6d746f, M], [BOX, -0.36, -0.05, 0, 0.26, 0.9, 0.9, 0x5f6661, M], [BOX, 0.36, -0.05, 0, 0.26, 0.9, 0.9, 0x5f6661, M]], desk2: table(wood), bench: [[BOX, 0, -0.02, -0.1, 1, 0.06, 0.8, paint, P], [BOX, 0, 0.3, 0.42, 1, 0.3, 0.05, paint, P], ...legs4(paint, 0.48, 0.08)], pew: [[BOX, 0, -0.1, -0.05, 1, 0.07, 0.8, dark, W], [BOX, 0, 0.2, 0.42, 1, 0.6, 0.06, dark, W], [BOX, -0.48, 0, 0, 0.03, 0.9, 0.95, dark, W], [BOX, 0.48, 0, 0, 0.03, 0.9, 0.95, dark, W]],
  sofa: [[BOX, 0, -0.22, -0.05, 1, 0.42, 0.88, 0x6e5a48, C], [BOX, 0, 0.12, 0.36, 1, 0.74, 0.28, 0x6e5a48, C], [BOX, -0.44, -0.05, -0.05, 0.12, 0.6, 0.9, 0x634f3f, C], [BOX, 0.44, -0.05, -0.05, 0.12, 0.6, 0.9, 0x634f3f, C]], armchair: [[BOX, 0, -0.22, -0.05, 1, 0.42, 0.88, 0x5b5f49, C], [BOX, 0, 0.12, 0.36, 1, 0.74, 0.28, 0x5b5f49, C], [BOX, -0.4, -0.05, -0.05, 0.2, 0.6, 0.9, 0x50543f, C], [BOX, 0.4, -0.05, -0.05, 0.2, 0.6, 0.9, 0x50543f, C]], booth: [[BOX, 0, -0.2, -0.1, 1, 0.3, 0.8, red, C], [BOX, 0, 0.15, 0.4, 1, 0.7, 0.18, red, C]], seats: [[BOX, 0, -0.12, 0, 1, 0.12, 0.8, red, C], [BOX, 0, 0.22, 0.36, 1, 0.55, 0.12, red, C]],
  bed: bed(blue), daybed: [[BOX, 0, -0.1, 0, 0.94, 0.22, 0.9, white, C], [BOX, 0, 0.15, 0.46, 1, 0.7, 0.05, iron, M], ...legs4(iron, 0.4, 0.05)], cot: [[BOX, 0, 0.1, 0, 0.9, 0.12, 0.96, green, C], ...legs4(iron, 0.55, 0.05)], bunks: [[BOX, 0, -0.3, 0, 0.92, 0.09, 0.96, 0x8a866f, C], [BOX, 0, 0.18, 0, 0.92, 0.09, 0.96, 0x8a866f, C], ...legs4(dark, 1, 0.06)], blanket: [[BOX, 0, -0.2, 0, 1, 0.5, 1, 0x7b4a3c, C]], exam: [[BOX, 0, 0.0, 0, 0.9, 0.14, 1, 0x6b8a86, C], ...legs4(steel, 0.5, 0.06)],
  cabinet: chest(paint, 2), dresser: [[BOX, 0, 0, 0, 1, 1, 0.94, 0x8c8a78, W], [BOX, -0.24, 0.1, -0.48, 0.44, 0.7, 0.03, 0x9b9986, W, 1], [BOX, 0.24, 0.1, -0.48, 0.44, 0.7, 0.03, 0x9b9986, W, 1]], drawers: chest(wood, 5), nightstand: chest(paint, 2), counter: chest(0x8d8a80, 2), counter2: chest(0x8d8a80, 2), toolchest: chest(red, 5, steel), medcabinet: chest(0x7c5a3a, 3), clock: [[BOX, 0, 0, 0, 0.7, 0.98, 0.8, dark, W], [CYLY, 0, 0.36, -0.42, 0.5, 0.01, 0.1, white, 0], [BOX, 0, 0.36, -0.42, 0.45, 0.13, 0.03, white, 0]],
  shelves: shelf(paint, 4), bookshelf: [...shelf(wood, 5), [BOX, 0, 0.12, 0.05, 0.86, 0.17, 0.6, red, P, 1], [BOX, -0.1, -0.12, 0.05, 0.66, 0.17, 0.6, blue, P, 1], [BOX, 0.1, -0.35, 0.05, 0.6, 0.17, 0.6, green, P, 1]], metalshelf: shelf(iron, 4), rack: shelf(iron, 4), display: shelf(wood, 4), gondola1: shelf(0x9a978e, 4), gondola2: shelf(0x9a978e, 4), tins: shelf(iron, 3), nailbins: shelf(wood, 4), creels: [[BOX, 0, 0, 0, 1, 1, 1, 0x7b6a48, 6]], creel: [[CYLX, 0, 0, 0, 1, 1, 1, 0x7b6a48, 6]],
  stove: [[BOX, 0, -0.12, 0, 1, 0.76, 1, white, M], [BOX, 0, 0.36, 0.42, 1, 0.26, 0.12, white, M], [BOX, 0, -0.18, -0.5, 0.8, 0.4, 0.03, black, M]], fridge: [[BOX, 0, 0, 0.03, 1, 1, 0.92, 0xcfcab9, M], [BOX, 0, 0.18, -0.47, 0.98, 0.012, 0.06, black, 0], [BOX, -0.4, 0, -0.49, 0.05, 0.3, 0.05, steel, M]], freezer: [[BOX, 0, 0, 0, 1, 1, 1, white, M], [BOX, 0, 0.36, 0, 1.01, 0.02, 1.01, iron, 0]], microwave: [[BOX, 0, 0, 0, 1, 1, 0.94, 0x9a8f7a, M], [BOX, -0.12, 0, -0.48, 0.66, 0.7, 0.03, black, 0]], tv: [[BOX, 0, 0, 0, 1, 1, 0.9, 0x5a4030, W], [BOX, -0.1, 0.02, -0.46, 0.68, 0.72, 0.05, 0x20262a, 0]], woodstove: [[CYLX, 0, 0, 0, 0.95, 0.6, 0.85, 0x2e2c2a, M], [CYLY, 0.2, 0.36, 0, 0.18, 0.3, 0.18, 0x2e2c2a, M], ...legs4(0x2e2c2a, 0.35, 0.08)], toilet: [[TAPER, 0, -0.2, -0.1, 0.6, 0.6, 0.6, white, 0], [BOX, 0, 0.2, 0.36, 0.9, 0.5, 0.26, white, 0], [CYLY, 0, 0.06, -0.1, 0.8, 0.07, 0.7, white, 0]], bath: [[BOX, 0, -0.1, 0, 1, 0.7, 1, white, 0], [BOX, 0, 0.2, 0, 0.86, 0.12, 0.8, 0x8b8f8d, 0]],
  crate: [[BOX, 0, 0, 0, 1, 1, 1, wood, P]], crate2: [[BOX, 0, 0, 0, 1, 1, 1, 0x6c6a4e, P]], box: [[BOX, 0, 0, 0, 1, 1, 1, 0x9c7a4e, 0], [BOX, 0, 0.5, 0, 1, 0.01, 0.14, 0xb8a878, 0]], pallet: [[BOX, 0, 0.35, 0, 1, 0.24, 1, wood, P], [BOX, -0.4, -0.15, 0, 0.12, 0.7, 1, wood, W], [BOX, 0.4, -0.15, 0, 0.12, 0.7, 1, wood, W], [BOX, 0, -0.15, 0, 0.12, 0.7, 1, wood, W]], barrel: barrel(0x4d5e6e), barrel2: barrel(rust), rainbarrel: barrel(wood), propane: [[CYLY, 0, -0.08, 0, 1, 0.8, 1, 0xc3c2ba, M], [CYLY, 0, 0.4, 0, 0.4, 0.2, 0.4, iron, M]], gastank: [[CYLY, 0, -0.08, 0, 1, 0.8, 1, 0x9a4a30, M], [CYLY, 0, 0.4, 0, 0.4, 0.2, 0.4, iron, M]], bucket: [[TAPER, 0, 0, 0, 1, 1, 1, wood, W]], tyre: [[CYLX, 0, 0, 0, 1, 1, 1, black, 0]], trashbag: [[BALL, 0, -0.1, 0, 1, 0.85, 1, 0x1e2023, C], [CONE, 0, 0.4, 0, 0.3, 0.2, 0.3, 0x1e2023, 0]], bin: [[BOX, 0, 0, 0, 1, 1, 1, 0x4c5a4e, M]], dumpster: [[BOX, 0, -0.1, 0, 1, 0.8, 1, 0x3f5546, M], [BOX, 0, 0.33, 0, 1, 0.05, 1, black, M]],
  generator: [[BOX, 0, 0, 0, 0.7, 0.8, 0.8, red, M], [BOX, 0, 0.38, 0, 0.8, 0.2, 0.8, black, M], [BOX, 0, 0, 0.46, 1, 1, 0.05, iron, M], [BOX, 0, 0, -0.46, 1, 1, 0.05, iron, M]], ladder: [[BOX, -0.45, 0, 0, 0.05, 1, 0.2, wood, W], [BOX, 0.45, 0, 0, 0.05, 1, 0.2, wood, W], ...[-0.36, -0.18, 0, 0.18, 0.36].map(y => [BOX, 0, y, 0, 0.86, 0.04, 0.12, wood, W])], vise: [[BOX, 0, 0, 0, 0.6, 0.6, 0.8, 0x3e5a6a, M], [CYLX, 0, -0.1, -0.45, 1, 0.08, 0.05, steel, M]], benchkit: [[BOX, 0, -0.3, 0, 0.8, 0.3, 0.7, iron, M]], jerrycan: [[BOX, 0, -0.06, 0, 0.9, 0.86, 0.9, green, M], [BOX, 0.1, 0.42, 0, 0.6, 0.14, 0.4, green, M]], toolbox: [[BOX, 0, -0.1, 0, 1, 0.7, 1, red, M], [BOX, 0, 0.35, 0, 0.6, 0.1, 0.15, black, M]], stovepipe: [[CYLY, 0, 0, 0, 1, 1, 1, iron, M]],
  oillamp: [[TAPER, 0, -0.32, 0, 0.9, 0.3, 0.9, brass, M], [CYLY, 0, 0.15, 0, 0.5, 0.6, 0.5, 0xf0c878, 0]], lantern: [[CYLY, 0, -0.35, 0, 0.8, 0.28, 0.9, 0x40464a, M], [CYLY, 0, 0.05, 0, 0.62, 0.5, 0.7, 0xe8c070, 0], [CYLY, 0, 0.38, 0, 0.7, 0.16, 0.8, 0x40464a, M]], candles: [[CYLY, 0, 0, 0, 0.4, 1, 0.4, brass, M]], walllamp: [[TAPER, 0, 0, 0, 0.8, 1, 0.8, iron, M]], frame: [[BOX, 0, 0, 0, 1, 1, 0.6, dark, W], [BOX, 0, 0, -0.32, 0.8, 0.85, 0.4, 0xa89a7c, 0]], frame2: [[BOX, 0, 0, 0, 1, 1, 0.6, dark, W], [BOX, 0, 0, -0.32, 0.85, 0.8, 0.4, 0x7d8a7c, 0]], curtain1: [[BOX, 0, 0, 0, 1, 1, 0.5, 0x7a6f5c, 11]], curtain2: [[BOX, 0, 0, 0, 1, 1, 0.5, 0x7a6f5c, 11]], radio: [[BOX, 0, 0, 0, 1, 1, 0.9, 0x4a4438, M], [CYLX, 0.3, 0, -0.46, 0.2, 0.3, 0.1, brass, M]], boombox: [[BOX, 0, 0, 0, 1, 0.8, 0.9, 0x33363a, 0], [BALLO, -0.3, -0.05, -0.45, 0.3, 0.46, 0.1, black, 0], [BALLO, 0.3, -0.05, -0.45, 0.3, 0.46, 0.1, black, 0]], jukebox: [[BOX, 0, 0, 0, 1, 1, 0.9, red, W], [BOX, 0, 0.15, -0.46, 0.8, 0.5, 0.05, 0xe0a850, 0]], register: [[BOX, 0, -0.1, 0, 1, 0.8, 1, 0x7b6a4a, M]], chalkboard: [[BOX, 0, 0.05, 0, 1, 0.8, 0.1, 0x263029, 0], ...legs4(wood, 0.6, 0.06)],
  firepit: [[CYLY, 0, 0, 0, 1, 1, 1, stone, S], [CYLY, 0, 0.45, 0, 0.7, 0.14, 0.7, black, 0]], well: [[CYLY, 0, 0, 0, 1, 1, 1, stone, S]], shutter: [[BOX, 0, 0, 0, 1, 1, 0.4, 0x7d8286, 5]], lockers: [[BOX, 0, 0, 0, 1, 1, 1, 0x5f7472, M], [BOX, -0.17, 0, -0.5, 0.01, 0.96, 0.02, black, 0], [BOX, 0.17, 0, -0.5, 0.01, 0.96, 0.02, black, 0]], buoy: [[BALL, 0, -0.3, 0, 1, 0.4, 1, red, M], [CONE, 0, 0.1, 0, 0.6, 0.8, 0.6, red, M]], bell: [[TAPER, 0, 0, 0, 1, 1, 1, brass, M]], lifebuoy: [[CYLX, 0, 0, 0, 0.6, 1, 1, 0xb05030, 0]], net1: [[BALL, 0, -0.2, 0, 1, 0.8, 1, 0x4a5a52, 6]], net2: [[BALL, 0, -0.2, 0, 1, 0.8, 1, 0x4a5a52, 6]], gull: [[BALL, 0, 0, 0.1, 0.8, 0.6, 0.6, white, 0], [BALLO, 0, 0.3, -0.36, 0.4, 0.3, 0.2, white, 0], [CONEO, 0, 0.26, -0.48, 0.12, 0.1, 0.1, 0xc09030, 0]], gullup: [[BALLO, 0, 0, 0, 0.14, 0.6, 0.9, white, 0], [SLAB, 0, 0.1, 0, 1, 0.12, 0.3, 0xa8adb0, 0]],
  // in your hand
  hammer: haft(wood, [[BOX, 0, 0.42, 0, 1, 0.13, 0.9, iron, M]]), sledge: haft(wood, [[BOX, 0, 0.42, 0, 1, 0.12, 1, iron, M]]), hatchet: haft(wood, [[BOX, 0, 0.36, -0.2, 0.7, 0.26, 0.8, steel, M]]), axe: haft(wood, [[BOX, 0, 0.4, -0.2, 0.7, 0.2, 0.8, steel, M]]), bat: [[TAPER, 0, 0, 0, 1, -1, 1, wood, W]], pipe: [[CYLY, 0, 0, 0, 1, 1, 1, iron, M]], leg: [[TAPER, 0, 0, 0, 1, 1, 1, paint, W]], crowbar: [[CYLY, 0, -0.04, 0.1, 0.8, 0.9, 0.25, 0x9c3a26, M], [BOX, 0, 0.45, -0.2, 0.8, 0.08, 0.6, 0x9c3a26, M]], wrench: [[BOX, 0, -0.1, 0, 0.35, 0.8, 0.6, red, M], [BOX, 0, 0.38, 0, 1, 0.24, 0.8, steel, M]], machete: [[BOX, 0, 0.12, 0, 0.4, 0.76, 0.9, steel, M], [BOX, 0, -0.38, 0, 1, 0.24, 0.7, dark, W]], knife: [[BOX, 0, 0.14, 0, 0.4, 0.72, 0.8, steel, M], [BOX, 0, -0.35, 0, 1, 0.3, 1, dark, W]], spade: [[CYLY, 0, 0.14, 0, 0.22, 0.72, 0.8, wood, W], [BOX, 0, -0.36, 0, 1, 0.28, 0.4, iron, M]],
  torch: [[CYLY, 0, -0.1, 0, 0.7, 0.8, 0.7, 0x35393c, M], [TAPER, 0, 0.38, 0, 1, -0.24, 1, 0x35393c, M]], ...whole, rifle_frame: studs([0.16, 0.67, 3.78], [0, -0.0202, -0.8815], riflebits), gun12_frame: studs([0.17, 0.58, 3.7], [0, -0.0435, -0.7407], pumpbits), gun38_frame: studs([0.14, 0.5, 0.78], [0, 0.0372, -0.2755], wheelbits),
  rifle_bolt: [[BOX, -0.1, 0.1, 0.05, 0.4, 0.5, 0.85, steel, M], [BOX, 0.3, -0.2, 0.32, 0.4, 0.22, 0.12, steel, M]], rifle_cock: [[CYLX, 0, 0, 0, 6.1, 0.55, 0.09, steel, M, 0, Math.PI / 2]], gun12_pump: [[BOX, 0, 0, 0.05, 0.85, 0.85, 0.62, dark, W]], gun12_bolt: [[BOX, 0, 0, 0, 1, 1, 1, steel, M]], gun38_cyl: [[CYLX, 0, 0, 0, 1.8, 1, 0.39, gunmetal, M, 0, Math.PI / 2]], gun38_ham: [[BOX, 0, 0, 0, 1, 0.8, 0.5, gunmetal, M]], gun38_arm: [[BOX, 0, 0, 0, 1, 1, 1, gunmetal, M]],
 watch: [[BOX, 0, 0, 0, 0.9, 0.9, 0.3, black, C], [BOX, 0, 0, 0.2, 0.7, 0.7, 0.4, 0x8a9a7c, 0]], boathook: haft(wood, [[BOX, 0, 0.47, 0, 1, 0.05, 0.9, iron, M]]), flare: [[CYLY, 0, 0, 0, 1, 1, 1, red, 0]], jug: [[CYLY, 0, -0.1, 0, 1, 0.8, 1, 0xc6cdd0, 0], [CYLY, 0, 0.4, 0, 0.35, 0.2, 0.4, blue, 0]], can_old: [[CYLY, 0, 0, 0, 1, 1, 1, rust, M]],
};
const PLAIN = { round762: [brass, M], round38: [brass, M], case762: [brass, M], case38: [brass, M], haft: [wood, W], boltcutters: [red, M], oilcan: [iron, M], saw: [steel, M], line: [0x8a7f66, C], floats: [0xb0632c, 0], fishbox: [0x5f6f78, P], wetfloor: [0xb09030, 0], lash_rags: [0x9a9484, C], lash_tape: [white, 0], lash_wire: [rust, M], plank1: [0x8a6d48, P], plank2: [0x7d6342, P], half1: [0x8a6d48, P], half2: [0x7d6342, P], curtain: [cloth, C], rags: [0x9a9484, C], tape: [white, 0], nails: [iron, M], wire: [rust, M], cassette: [0x3a3d40, 0], can_food: [0xa09a80, M], medbox: [0xc8c4b8, 0], rations: [0x7c7a58, 0], suitcase: [0x6a4630, C], cement: [0x9a9a92, C], utility: [0x5b6a5c, M], headR: [0x9a8f72, S], headL: [0x9a8f72, S], backR: [0x9a8f72, S], backL: [0x9a8f72, S], oilskins: [0xa08a30, C], shell12: [red, 0], box12: [red, 0], box38: [0x7a6a40, 0], box762: [0x5c6a40, 0], weight: [iron, M] };
const LUMPS = /^(breast|shin[LR]|club[LR]|scab[A-E]|head[LR]|back[LR])$/;
export function modelOf(name) {
  if (name && MODELS[name]) return MODELS[name];
  if (LUMPS.test(name || '')) { const c = /^(head|back)/.test(name) ? 0x85775a : 0x74513a; return [[BALL, 0, -0.05, 0, 0.66, 0.8, 0.66, c, S], [BALLO, 0.14, 0.22, 0.1, 0.42, 0.44, 0.46, c + 0x0a0a08, S], [BALLO, -0.12, -0.2, -0.1, 0.5, 0.42, 0.5, c - 0x0a0a08, S]]; }
  const q = PLAIN[name] || [0x77705f, 4];
  return [[BOX, 0, 0, 0, 1, 1, 1, q[0], q[1]]];
}
