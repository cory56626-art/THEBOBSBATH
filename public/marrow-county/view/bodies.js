// Bodies: a handful of balls and tapered limbs hung on whatever bones a rig has.
import { BOX, BALL, BALLO, TAPER, TAPERO, CYLY, CONE, CONEO, SLAB, FINGER } from './shapes.js';

// These are stand-ins. The game's own bodies are uploads that aren't in here, so what's drawn is worked out from what its
// source says of them: where the bones sit, how thick each part is, what they were given to wear (assets/people/looks.py).
// what each kind has on. shirt, trousers, skin, hair, eyes (glow: they catch the light), and how far gone it is.
//   grow: which side of it has gone to stone. blood: where on its chest (across, up, how much)
const STONE = 0x9c927c, BONE = 0xb9ac8e, RAW = 0x5a211b, GORE = 0x35110e, WEED = 0x4c4426;
const S = (shirt, legs, skin, hair, more) => ({ shirt, legs, skin, hair, eye: 0xc4c0b0, glow: 0.22, sick: 1, blood: [[0.12, 0.42, 1]], ...more });
const LOOKS = {
  fresh_denim: S(0x515c69, 0x3a424d, 0x8b8876, 0x2e251e, { blood: [[0.16, 0.36, 1.1], [0.02, 0.9, 0.5]] }), fresh_nurse: S(0x748f8b, 0x2b3542, 0x5f564c, 0x17130f, { bob: 1, blood: [[-0.2, 0.42, 1.1]] }), fresh_fisher: S(0x59646b, 0x5c5647, 0x8f8b7c, 0x9c988e, { blood: [[0, 0.72, 0.9], [-0.28, -0.05, 0.7]] }), fresh_waitress: S(0x2f5f5c, 0x2b292e, 0x989180, 0x64492f, { tail: 1, apron: 0x9f9782, blood: [[0.2, 0.55, 0.8]] }),
  resident_farmer: S(0x64443a, 0x46505d, 0x8e8976, 0x8b8a84, { grow: 'R', bib: 0x46505d }), resident_logger: S(0x5c3a30, 0x3f3b32, 0x88836f, 0x3a2f26, { grow: 'L' }), resident_teacher: S(0x70675a, 0x45444d, 0x8f8976, 0x8a867c, { grow: 'L', bob: 1 }),
  crusted_miller: S(0x8f8770, 0x54493a, 0x938c78, RAW, { raw: 1, eye: 0x9a978a, bulk: 1.1 }), crusted_pumps: S(0x7d4437, 0x454a53, 0x625a4f, RAW, { raw: 1, eye: 0x9a978a, bulk: 1.1 }),
  doorman: S(0x3b393c, 0x302f33, 0x9a9384, 0x5f594d, { slabs: 1, eye: 0x8f8d80, glow: 0.12 }), dowser_usher: S(0x5a2529, 0x40191d, 0x9d9686, 0x8d8a82, { rods: 1, hat: 0x6b2529, glow: 0 }), dowser_piano: S(0x716c68, 0x5a5653, 0xa29b8b, 0xc0bcb2, { rods: 1, bob: 1, glow: 0 }),
  stander_hunter: S(0x54493a, 0x4a4033, 0x7b7768, 0x4a4033, { bark: 1, eye: 0xaaa794 }), lodger_paper: S(0xa99c80, 0x9b8e72, 0xaea184, 0xa09376, { paper: 1, eye: 0xc8c4b0, thin: 0.72 }),
  wrack_oilskin: S(0x8c7133, 0x79632f, 0x66735f, WEED, { weed: 1, eye: 0xc9ccba, glow: 0.4 }), wrack_deckhand: S(0x3a4650, 0x45443a, 0x66735f, WEED, { weed: 1, eye: 0xc9ccba, glow: 0.4 }),
};
const WELL = { eye: 0x2a221c, glow: 0, sick: 0, blood: [] };
// (green, orange, yellow and blue wool, so that you'd know them across a field)
const FRIENDS = [S(0x4b6e4d, 0x5a5955, 0xb98f72, 0x3a2d23, WELL), S(0xa04c2c, 0x565143, 0x775240, 0x1d1815, { ...WELL, afro: 1 }), S(0xac8138, 0x5a5955, 0xb8957b, 0x8f8d88, { ...WELL, cap: 0x5a5249 }), S(0x3b538e, 0x3e4149, 0xc9a288, 0x6b4a30, { ...WELL, tail: 1 })];
const KINDS = [[/goat/i, 'goat'], [/wendigo/i, 'wendigo'], [/crust/i, 'crusted_miller'], [/doorman/i, 'doorman'], [/dowser/i, 'dowser_usher'], [/stander/i, 'stander_hunter'], [/lodger/i, 'lodger_paper'], [/wrack/i, 'wrack_oilskin'], [/resident|risen/i, 'resident_farmer'], [/fresh|infected|walker/i, 'fresh_denim']];
const letter = k => Math.max(0, 'abcd'.indexOf((/_([a-d])$/.exec(k) || [, 'a'])[1]));
const shade = (c, k) => (Math.min(255, (c >> 16) * k) << 16) | (Math.min(255, (c >> 8 & 255) * k) << 8) | Math.min(255, (c & 255) * k);

// a turn: about X, then Y, then Z (radians), as three rows for `tilt`: where its own X, Y and Z point
const turn = (x, y, z) => { const a = Math.cos(x), b = Math.sin(x), c = Math.cos(y), d = Math.sin(y), e = Math.cos(z), f = Math.sin(z); return [c * e, a * f + b * d * e, b * f - a * d * e, -c * f, a * e - b * d * f, b * e + a * d * f, d, -b * c, a * c]; };
// broken slates: middle, turn, half sizes, how light. In a bone's own frame
const slate = (x, y, z, tx, ty, tz, hx, hy, hz, light = 1, kind) => [x, y, z, turn(tx, ty, tz), hx, hy, hz, light, kind];
// what's grown through a Wendigo: all up the front of it, over its shoulders, down its arms. (Chest, belly, arm)
const FRONT = [
  slate(-0.36, 2.35, -0.5, 0.5, 0.5, 0.2, 0.42, 0.46, 0.1, 1.08), slate(0.34, 2.28, -0.52, 0.45, -0.5, -0.3, 0.44, 0.42, 0.1, 0.94), slate(0.02, 1.72, -0.74, 0.2, 0.05, 0.12, 0.34, 0.5, 0.11, 1.12),
  slate(-0.56, 1.55, -0.52, 0.12, 0.85, -0.12, 0.36, 0.5, 0.09, 0.9), slate(0.58, 1.6, -0.5, 0.12, -0.85, 0.2, 0.36, 0.48, 0.09, 1.02), slate(-0.22, 0.95, -0.68, -0.12, 0.3, -0.16, 0.32, 0.42, 0.1, 1), slate(0.32, 0.88, -0.64, -0.1, -0.45, 0.22, 0.34, 0.4, 0.09, 0.88), slate(0.0, 0.32, -0.54, -0.25, 0, 0.1, 0.3, 0.36, 0.09, 1.05),
];
const BELLY = [slate(0.1, 0.62, -0.42, 0.12, -0.2, 0.2, 0.27, 0.34, 0.08, 0.92), slate(-0.08, 0.12, -0.42, 0.05, 0.2, -0.25, 0.25, 0.3, 0.08, 1.04)];
// horns, from its head: out sideways, back, and up to fourteen feet; and what's sprung from them
const HORN = [[0.2, 0.18, -0.3], [1, 0.2, 0.14], [1.75, 0.42, 0.74], [2.24, 0.86, 1.42], [2.2, 1.28, 1.88], [1.84, 1.7, 2.1]], HORNR = [0.25, 0.2, 0.165, 0.125, 0.095];
const TINES = [[[0.95, 0.2, 0.1], [1.08, 1.12, 0.36], 0.12], [[1.62, 0.38, 0.62], [1.42, 1.5, 1.05], 0.115], [[2.12, 0.74, 1.25], [2.48, 1.72, 1.3], 0.09], [[0.42, 0.2, -0.24], [0.62, 0.84, -0.1], 0.085]];
const SPINES = [[0, 2.95, 0.55, 0.12, 3.5, 1.75, 0.2], [0, 2.55, 0.8, -0.1, 2.72, 2.42, 0.24], [0, 1.95, 0.8, 0.08, 1.85, 2.2, 0.2], [0, 1.3, 0.75, -0.05, 1.05, 1.75, 0.17], [0.5, 2.7, 0.5, 0.95, 3.15, 1.5, 0.16], [-0.5, 2.6, 0.55, -1.02, 2.9, 1.65, 0.17], [0.45, 2, 0.7, 0.75, 2.05, 1.7, 0.13], [-0.42, 1.7, 0.7, -0.72, 1.6, 1.6, 0.13]];
// its face, along a long skull that hangs down from the brow: across, along, out in front
const FACE = turn(-2.3818, 0, 0), skull = (x, s, t) => [x, -0.15 - 0.69 * s + 0.724 * t, -0.4 - 0.724 * s - 0.69 * t];
// the hair and hide that hangs off it: how far down each goes (they're only bones, and bones don't say)
const RAGS = { Rag1: [2.1, 0.05, 0.3], Rag2: [2.1, 0.14, 0.13], Rag3: [1.45, 0.09, 2.12], Rag4: [2.1, 0.22, 0.2], Rag5: [3.1, 0.24, 0.42], Rag6: [2, 0.2, 0.2], Rag7: [1.1, 0.11, 0], Rag8: [1.3, 0.12, 0], Rag9: [1.65, 0.13, 0], Rag10: [1, 0.1, 0], Rag11: [1.65, 0.13, 0], Rag12: [1.9, 0.19, 0], Rag13: [1.1, 0.14, 0], Rag14: [2, 0.19, 0], Rag15: [1.6, 0.17, 0], Rag16: [1.45, 0.13, 0], Rag17: [0.95, 0.12, 0], Rag18: [0.9, 0.12, 0], Rag19: [1.5, 0.13, 0], Rag20: [1, 0.12, 0] };
// one side of a Resident, and both of a Doorman: a shoulder grown over, with splinters standing up out of it (its right)
const SHOULDER = [slate(0.62, 0.92, 0.02, 0.1, -0.2, -0.7, 0.3, 0.34, 0.1, 1.06), slate(0.42, 0.98, 0.24, -0.5, 0.2, -0.4, 0.3, 0.26, 0.09, 0.92), slate(0.44, 0.92, -0.2, 0.5, -0.2, -0.45, 0.28, 0.28, 0.08, 1), slate(0.72, 0.66, 0, 0, 0, -1.35, 0.27, 0.26, 0.1, 0.9)];
const MASK = [slate(-0.13, 0.12, -0.3, 0.1, 0.45, 0.2, 0.17, 0.12, 0.05, 1.08), slate(0.14, 0.1, -0.3, 0.05, -0.45, -0.25, 0.18, 0.13, 0.05, 0.96), slate(0.02, 0.25, -0.32, 0.45, 0, 0.12, 0.2, 0.11, 0.05, 1.04)];
const FLATLY = turn(0.06, 0, 0), HATTED = turn(0.1, 0, -0.2);
const flip = l => l.map(p => { const r = p[3]; return [-p[0], p[1], p[2], [r[0], -r[1], -r[2], -r[3], r[4], r[5], -r[6], r[7], r[8]], p[4], p[5], p[6], p[7], p[8]]; });
const SHOULDERL = flip(SHOULDER);
// how much stone's in a goat, piece by piece. (Till it's come up, each of them's inside it)
const SPROUT = [0, 0.23, 0.17, 0.1, 0.53, 0.19, 0.24, 0.13, 0.12, 0.61, 0.13, 0.14, 0.39, 0.14, 0.15, 0.13, 0.51, 0.16, 0.36];

// `put(shape, x,y,z, axes[9]: X then Y then Z, half x, half y, half z, colour, pattern, glow)`
export function makeBodies(put) {
  const ax = new Float64Array(9), one = [0, 0, 0], two = [0, 0, 0], q = [0, 0, 0];
  const at = (b, x, y, z, out) => { out[0] = b[0] + b[3] * x + b[4] * y + b[5] * z; out[1] = b[1] + b[6] * x + b[7] * y + b[8] * z; out[2] = b[2] + b[9] * x + b[10] * y + b[11] * z; return out; };
  const axes = b => { ax[0] = b[3]; ax[1] = b[6]; ax[2] = b[9]; ax[3] = b[4]; ax[4] = b[7]; ax[5] = b[10]; ax[6] = b[5]; ax[7] = b[8]; ax[8] = b[11]; return ax; };
  // something solid, set in a bone's own frame
  const lump = (kind, b, x, y, z, hx, hy, hz, col, pat = 0, glow = 0) => { at(b, x, y, z, q); put(kind, q[0], q[1], q[2], axes(b), hx, hy, hz, col, pat, glow); };
  // from one place to another, narrowing
  const limb = (a, b, r, col, pat = 0, kind = TAPER, more = 0) => {
    let dx = b[0] - a[0], dy = b[1] - a[1], dz = b[2] - a[2]; const l = Math.hypot(dx, dy, dz) || 1e-3; dx /= l; dy /= l; dz /= l;
    let ux = dz, uy = 0, uz = -dx; let k = Math.hypot(ux, uz); if (k < 0.05) { ux = 1; uy = 0; uz = 0; const d = dx; ux -= d * dx; uy -= d * dy; uz -= d * dz; k = Math.hypot(ux, uy, uz); } ux /= k; uy /= k; uz /= k;
    ax[0] = ux; ax[1] = uy; ax[2] = uz; ax[3] = dx; ax[4] = dy; ax[5] = dz; ax[6] = uy * dz - uz * dy; ax[7] = uz * dx - ux * dz; ax[8] = ux * dy - uy * dx;
    put(kind, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, ax, r, l / 2 + more, r, col, pat, 0);
  };
  const joint = (b, r, col, pat = 0) => put(BALLO, b[0], b[1], b[2], axes(b), r, r, r, col, pat, 0);
  const between = (a, b, w) => { one[0] = a[0] + (b[0] - a[0]) * w; one[1] = a[1] + (b[1] - a[1]) * w; one[2] = a[2] + (b[2] - a[2]) * w; return one; };

  // something set at a slant in a bone's frame. `r` is a turn made by `turn`, once and for all
  const turned = new Float64Array(9);
  const tilt = (kind, b, x, y, z, r, hx, hy, hz, col, pat = 0, glow = 0) => {
    for (let k = 0; k < 9; k += 3) { turned[k] = b[3] * r[k] + b[4] * r[k + 1] + b[5] * r[k + 2]; turned[k + 1] = b[6] * r[k] + b[7] * r[k + 1] + b[8] * r[k + 2]; turned[k + 2] = b[9] * r[k] + b[10] * r[k + 1] + b[11] * r[k + 2]; }
    at(b, x, y, z, q); put(kind, q[0], q[1], q[2], turned, hx, hy, hz, col, pat, glow);
  };
  const slates = (b, list, col, k = 1) => { for (const p of list) tilt(p[8] || SLAB, b, p[0] * k, p[1] * k, p[2] * k, p[3], p[4] * k, p[5] * k, p[6] * k, shade(col, p[7]), 9); };
  const pa = [0, 0, 0], pb = [0, 0, 0];
  const rod = (b, x0, y0, z0, x1, y1, z1, r, col, pat = 0, kind = TAPER, more = 0) => limb(at(b, x0, y0, z0, pa), at(b, x1, y1, z1, pb), r, col, pat, kind, more);
  const strand = (b, long, x, z, wide, col) => lump(CONEO, b, x, long / 2, z, wide, long / 2, wide * 0.45, col);

  function arm(B, s, k, sleeve, skin, fine, look) {
    const up = B['UpArm' + s], lo = B['LoArm' + s], hand = B['Hand' + s];
    if (!up || !lo) return;
    const th = k * (look && look.thin || 1), stone = look && (look.slabs || look.grow === s);
    joint(up, 0.2 * th, sleeve, 10); limb(up, lo, 0.18 * th, sleeve, 10, TAPER, 0.03);
    if (!hand) return;
    joint(lo, 0.125 * th, sleeve, 10);
    if (stone) { // gone to stone from the elbow down. A Doorman's are more of a door than an arm
      const w = look.slabs ? 0.3 : 0.18; limb(lo, hand, 0.17 * k, STONE, 9, TAPER, 0.06);
      lump(SLAB, lo, 0, 0.42 * k, 0, w * k, 0.46 * k, w * 0.85 * k, STONE, 9); if (look.slabs) { lump(SLAB, lo, 0.05, 0.98 * k, 0.04, 0.4 * k, 0.4 * k, 0.3 * k, shade(STONE, 0.9), 9); lump(SLAB, hand, 0, 0.1 * k, 0, 0.36 * k, 0.42 * k, 0.24 * k, shade(STONE, 1.06), 9); }
      else strandUp(lo, 0.1 * k, 0.15 * k);
    } else { limb(lo, hand, 0.13 * th, sleeve, 10, TAPER, 0.0); if (fine) rod(hand, 0, -0.1, 0, 0, 0.0, 0, 0.115 * k, shade(sleeve, 0.82), 10, CYLY); }
    let fingers = 0;
    for (const f of ['Index', 'Middle', 'Ring', 'Pinky', 'Thumb', 'Fing']) {
      let from = B[f + s + '1']; if (!from) continue;
      const r = f === 'Fing' ? 0.12 * k : (f === 'Thumb' ? 0.052 : f === 'Pinky' ? 0.038 : 0.045) * k; if (f !== 'Thumb') fingers++;
      if (f === 'Fing' && look && look.rods) { // a blind man's cane, on every finger
        const t = B['Thumb' + s + '1'], tip = B['Fing' + s + '2'] || from; let d = 1; if (t && (t[0] - hand[0]) * hand[3] + (t[1] - hand[1]) * hand[6] + (t[2] - hand[2]) * hand[9] < 0) d = -1;
        for (let n = 0; n < 4; n++) { const x = d * (0.13 - 0.085 * n) * k, long = [2.75, 2.55, 1.9, 1.15][n]; at(tip, x * 1.9, long * 0.42, 0.03 * n, pb); limb(at(from, x, -0.05, 0, pa), pb, 0.06, STONE, 0, TAPERO, 0); limb(pb, at(tip, x * 2.6, long * 0.95, -0.12, pa), 0.045, shade(STONE, 0.9), 0, CONEO, 0.04); }
        continue;
      }
      for (let n = 2; n <= 3; n++) { const to = B[f + s + n]; if (to) { if (f === 'Fing') lump(BOX, from, 0, 0.06, 0, 0.13 * k, 0.1 * k, 0.045 * k, skin); else limb(from, to, r, skin, 0, fine ? FINGER : TAPERO, 0.015); from = to; } }
      if (f === 'Fing') lump(BOX, from, 0, 0.1, 0, 0.12 * k, 0.11 * k, 0.04 * k, skin);
      else { at(from, 0, 0.13 * k, 0, two); limb(from, two, r, skin, 0, fine ? FINGER : TAPERO, 0.01); if (fine) lump(BOX, from, 0, 0.115 * k, -r * 0.72, r * 0.62, 0.032 * k, r * 0.3, shade(skin, 1.16)); }
    }
    lump(SLAB, hand, 0, 0.17 * k, 0, 0.125 * k, 0.19 * k, 0.055 * k, skin); if (fine) lump(BALL, hand, 0, 0.14 * k, 0.012, 0.105 * k, 0.17 * k, 0.07 * k, shade(skin, 0.96));
    if (!fingers) lump(BOX, hand, 0, 0.42 * k, 0, 0.11 * k, 0.12 * k, 0.045 * k, skin);
  }
  // splinters, standing out of whatever's grown there
  const strandUp = (b, y, r) => { rod(b, 0, y, r * 0.6, 0.05, y - 0.22, r * 2.4, 0.07, shade(STONE, 1.1), 0, CONEO); rod(b, 0.05, y + 0.32, r * 0.6, -0.04, y + 0.2, r * 2.1, 0.055, STONE, 0, CONEO); };
  function legs(B, k, col, shoe, look) {
    const th = k * (look.thin || 1);
    for (const s of ['L', 'R']) {
      const a = B['Thigh' + s], b = B['Calf' + s], c = B['Foot' + s]; if (!a || !b || !c) continue;
      if (look.bark) { limb(a, b, 0.4, col, 11, TAPER, 0.1); limb(b, c, 0.31, shade(col, 0.9), 11, TAPER, 0.08); for (let n = 0; n < 4; n++) { const t = n * 1.7 + 0.4, u = Math.cos(t), w = Math.sin(t); at(c, u * 0.12, 0.05, w * 0.05, pa); pb[0] = c[0] + u * 0.85; pb[1] = c[1] - 0.24; pb[2] = c[2] + w * 0.85; limb(pa, pb, 0.13, shade(col, 0.85), 0, TAPERO, 0.03); } continue; }
      limb(a, b, 0.27 * th, col, 10, TAPER, 0.04); joint(b, 0.175 * th, col, 10); limb(b, c, 0.19 * th, col, 10, TAPER, 0.04);
      lump(SLAB, c, 0, 0.22 * k, 0.04 * k, 0.15 * k, 0.42 * k, 0.13 * k, shoe);
    }
  }
  function person(B, look, headless) {
    const P = B.Pelvis, C = B.Chest, N = B.Neck, H = B.Head; if (!P || !C) return;
    const ua = B.UpArmL, ub = B.UpArmR, wide = ua && ub ? Math.hypot(ua[0] - ub[0], ua[1] - ub[1], ua[2] - ub[2]) / 2 : 0.6, k = Math.min(1.5, wide / 0.6), th = k * (look.thin || 1) * (look.bulk || 1);
    const shirt = look.shirt, skin = look.skin, cloth = look.bark ? 11 : 10;
    legs(B, k, look.legs, look.paper ? look.legs : 0x2a241f, look);
    lump(BALL, P, 0, 0.02, 0, 0.42 * th, 0.34 * k, 0.29 * th, look.apron ? shirt : look.legs, cloth);
    const cl = Math.hypot(C[0] - P[0], C[1] - P[1], C[2] - P[2]);
    between(P, C, 0.6); put(BALL, one[0], one[1], one[2], axes(C), 0.45 * th, cl * 0.75 + 0.16, 0.31 * th, shirt, cloth, 0);
    lump(BALL, C, 0, 0.36 * k, 0, 0.55 * th, 0.72 * k, 0.34 * th, shirt, cloth);
    if (headless) { arm(B, 'L', k, shirt, skin, false, look); arm(B, 'R', k, shirt, skin, false, look); return; }
    lump(BALLO, C, 0, 0.8 * k, 0, 0.62 * wide / 0.6, 0.19 * k, 0.25 * th, shirt, cloth);
    arm(B, 'L', k, shirt, skin, false, look); arm(B, 'R', k, shirt, skin, false, look);
    if (look.apron) { tilt(SLAB, C, 0, 0.18, -0.31 * k, FLATLY, 0.26, 0.42, 0.05, look.apron, 10); tilt(SLAB, P, 0, -0.18, -0.27, FLATLY, 0.33, 0.36, 0.05, look.apron, 10); }
    if (look.bib) { tilt(SLAB, C, 0, 0.16 * k, -0.31 * k, FLATLY, 0.3 * k, 0.42 * k, 0.05, look.bib, 10); for (const x of [-0.27, 0.27]) tilt(BOX, C, x * k, 0.72 * k, -0.24 * k, FLATLY, 0.045 * k, 0.24 * k, 0.05, look.bib); }
    if (look.bark) trunk(B, P, C, look);
    if (!N || !H) return;
    limb(N, at(H, 0, 0.0, 0, two), 0.165 * th, look.weed || look.bark ? shade(skin, 0.8) : skin, 0, TAPERO, 0.1);
    // its head: the brow's a third of a stud over the bone, and its mouth's under it
    lump(BALL, H, 0, 0.17, -0.02, 0.265, 0.36, 0.33, look.raw ? RAW : skin, look.raw ? 9 : 0); lump(BALLO, H, 0, -0.1, -0.14, 0.2, 0.2, 0.2, skin);
    if (look.raw) lump(BALLO, H, 0, 0.02, -0.12, 0.25, 0.26, 0.25, skin);
    else if (!look.bark && !look.paper) { lump(BALL, H, 0, 0.27, 0.045, 0.285, 0.31, 0.32, look.hair); if (look.bob) lump(BALLO, H, 0, 0.02, 0.1, 0.33, 0.36, 0.28, look.hair); if (look.tail) lump(BALLO, H, 0, 0.0, 0.42, 0.09, 0.32, 0.1, look.hair); if (look.afro) lump(BALL, H, 0, 0.3, 0.06, 0.42, 0.42, 0.42, look.hair, 7); }
    if (look.cap) { lump(BALL, H, 0, 0.4, 0, 0.33, 0.16, 0.36, look.cap, 10); lump(BOX, H, 0, 0.33, -0.36, 0.2, 0.025, 0.12, shade(look.cap, 0.8)); }
    if (look.hat) { tilt(CYLY, H, 0.03, 0.56, 0, HATTED, 0.28, 0.11, 0.3, look.hat, 10); }
    // a face, so you can see which way it's looking
    if (look.rods) slates(H, MASK, STONE); else {
      for (const x of [-0.115, 0.115]) { if (look.paper && x < 0) continue; if (look.sick) lump(BALLO, H, x, 0.1, -0.285, 0.09, 0.075, 0.06, 0x17100f); lump(BALLO, H, x, 0.095, look.sick ? -0.325 : -0.31, 0.037, 0.034, 0.03, look.eye, 0, look.glow); }
      lump(BALLO, H, 0, 0.0, -0.345, 0.038, 0.09, 0.05, shade(skin, 0.86));
    }
    if (look.sick) { lump(BALLO, H, 0, -0.155, -0.26, 0.095, 0.115, 0.075, 0x120706); if (!look.paper && !look.bark) lump(BALLO, H, 0.02, -0.27, -0.24, 0.085, 0.07, 0.07, GORE); } else lump(BALLO, H, 0, -0.14, -0.29, 0.085, 0.022, 0.05, 0x7a4a40);
    if (!look.paper && !look.bark) for (const [x, y, r] of look.blood) lump(BALL, C, x * k, (y + 0.1) * k, -0.21 * th, 0.25 * r * k, 0.27 * r * k, 0.15 * th, GORE, 9);
    if (look.grow || look.slabs) { // what's grown over it: one shoulder and that side of its head; or the pair of them, and right round
      if (look.slabs || look.grow === 'R') { slates(C, SHOULDER, STONE, k); rod(C, 0.55 * k, 0.95 * k, 0.1, 0.78 * k, 1.38 * k, 0.24, 0.11 * k, shade(STONE, 1.1), 0, CONEO); lump(SLAB, H, 0.2, 0.2, 0.02, 0.13, 0.26, 0.24, STONE, 9); }
      if (look.slabs || look.grow === 'L') { slates(C, SHOULDERL, STONE, k); rod(C, -0.55 * k, 0.95 * k, 0.1, -0.8 * k, 1.34 * k, 0.26, 0.11 * k, shade(STONE, 1.1), 0, CONEO); lump(SLAB, H, -0.2, 0.2, 0.02, 0.13, 0.26, 0.24, STONE, 9); }
      const t = look.slabs ? null : B['Thigh' + look.grow], c = B['Calf' + look.grow]; if (t && c) lump(SLAB, c, 0, 0.12, 0, 0.2 * k, 0.4 * k, 0.21 * k, STONE, 9);
      if (look.slabs) { lump(SLAB, C, 0, 0.72 * k, -0.24 * k, 0.34 * k, 0.3 * k, 0.12 * k, STONE, 9); rod(C, -0.2 * k, 0.95 * k, 0.25, -0.35 * k, 1.42 * k, 0.5, 0.12 * k, STONE, 0, CONEO); rod(C, 0.25 * k, 0.95 * k, 0.25, 0.3 * k, 1.5 * k, 0.45, 0.13 * k, STONE, 0, CONEO); }
    }
    if (look.weed) { // ribbons of it, by the root: off its shoulders, and down over its face where the hair was
      for (let i = 0; i < 9; i++) { const a = i / 9 * 6.28 + 0.5, x = Math.cos(a), z = Math.sin(a); rod(C, x * 0.42, 0.85, z * 0.2 - 0.02, x * 0.52, -0.15 - 0.45 * ((i * 5) % 4) / 3, z * 0.36, 0.09, i & 1 ? WEED : shade(WEED, 0.72), 0, CONEO); }
      for (let i = 0; i < 7; i++) { const a = i / 6 * 4.4 - 3.77, x = Math.cos(a), z = Math.sin(a); rod(H, x * 0.16, 0.5, z * 0.18, x * 0.3, -0.25 - 0.3 * (i % 3), z * 0.36, 0.075, i & 1 ? WEED : shade(WEED, 0.72), 0, CONEO); }
      for (const [x, y, z] of [[0.52, 0.9, 0.05], [-0.5, 0.88, -0.1], [0.3, 0.95, -0.14], [-0.24, 0.92, 0.18]]) lump(CONEO, C, x, y, z, 0.1, 0.1, 0.1, 0x9a947e);
    }
    if (look.paper) { // lengths of it hanging off, laths in its back, and one eye worn through
      for (const [x, y, z, t] of [[-0.3, 0.3, -0.26, 0.5], [0.24, -0.1, -0.24, -0.4], [0.34, 0.4, 0.2, 2.6]]) rod(C, x, y + 0.3, z, x * 1.5, y - 0.45, z * 1.9, 0.13, shade(shirt, 1.12), 10, TAPERO);
      for (const x of [-0.24, 0, 0.22]) tilt(BOX, C, x, 0.5 + x * 0.4, 0.3, FLATLY, 0.05, 0.85, 0.02, 0x6b5638, 2);
      rod(H, -0.14, 0.4, -0.26, -0.28, -0.35, -0.42, 0.1, shade(shirt, 1.12), 10, TAPERO);
    }
  }
  // a Stander: a torn-off hollow stump with somebody's head in the top of it, and twigs where its fingers were
  function trunk(B, P, C, look) {
    const bark = look.shirt, up = B.Neck; if (!up) return;
    at(P, 0, -0.75, 0, pa); limb([pa[0], pa[1], pa[2]], at(C, 0, 0.95, 0.02, two), 0.74, bark, 11, TAPER, 0.1); lump(TAPER, C, 0, 0.75, 0, 0.72, 0.75, 0.62, bark, 11);
    tilt(SLAB, C, 0, 0.1, -0.6, FLATLY, 0.17, 0.72, 0.06, 0x5a2620, 10);
    for (let i = 0; i < 9; i++) { const a = -0.55 + i * 0.53, x = Math.cos(a), z = Math.sin(a), h = 0.55 + 1.35 * Math.max(0, z) * (i & 1 ? 1 : 0.68) + 0.2 * (i % 3); rod(C, x * 0.56, 1.25, z * 0.5, x * 0.66, 1.45 + h, z * 0.6, 0.27, i & 1 ? bark : shade(bark, 0.8), 11, CONEO, 0.06); }
    for (const s of ['L', 'R']) {
      const a = B['UpArm' + s], b = B['LoArm' + s], h = B['Hand' + s]; if (!a || !b || !h) continue; const d = s === 'L' ? -1 : 1;
      limb(a, b, 0.27, bark, 11, TAPER, 0.08); limb(b, h, 0.2, bark, 11, TAPER, 0.08);
      for (let n = 0; n < 4; n++) { const x = (n - 1.5) * 0.09; at(h, x * 3.2, 0.95, (n & 1) * 0.3 - 0.1, pb); limb(at(h, x, 0.25, 0, pa), pb, 0.06, shade(bark, 0.85), 0, TAPERO, 0.02); limb(pb, at(h, x * 5, 1.75 - 0.15 * n, 0.3 - 0.25 * (n & 1), pa), 0.04, shade(bark, 0.85), 0, CONEO, 0.03); }
      rod(C, d * 0.5, 0.9, 0.15, d * 1.15, 1.75, 0.55, 0.12, bark, 0, TAPERO); rod(C, d * 1.12, 1.72, 0.53, d * 1.3, 2.55, 0.3, 0.08, bark, 0, CONEO); rod(C, d * 1.0, 1.55, 0.45, d * 1.75, 1.95, 0.9, 0.07, bark, 0, CONEO);
    }
  }
  function firstPerson(B, look) { for (const s of ['L', 'R']) arm(B, s, 0.92, look.shirt, look.skin, true, look); }

  // Fourteen foot of it, and most of that's leg. A goat's legs, with only skin on them; a waist there's nothing of; and stone
  // up the front of the rest, where something's grown through it. Hide, mane, slate, horn
  const hide = 0x453b31, mane = 0x211c18, slaty = 0xa0967f, horn = 0x968a70;
  function wendigo(B) {
    const P = B.Pelvis, C = B.Chest, N = B.Neck, H = B.Head, S = B.Spine;
    for (const s of ['L', 'R']) {
      const a = B['Thigh' + s], b = B['Calf' + s], c = B['Foot' + s], d = B['Hoof' + s], m = s === 'L' ? -1 : 1;
      if (a && b && c) { limb(a, b, 0.44, hide, 7, TAPER, 0.1); joint(b, 0.27, hide, 7); limb(b, c, 0.27, hide, 7, TAPER, 0.05); joint(c, 0.18, hide, 7); }
      if (c && d) { limb(c, d, 0.165, shade(hide, 0.85), 7, TAPER, 0.05); rod(d, 0, -0.05, 0, 0, 0.42, 0, 0.17, mane, 7, TAPERO); rod(d, 0.1, 0.95, 0.02, 0.07, 0.35, 0, 0.15, 0x15120f, 0, TAPERO); rod(d, -0.1, 0.95, 0.02, -0.07, 0.35, 0, 0.15, 0x15120f, 0, TAPERO); }
      const u = B['UpArm' + s], l = B['LoArm' + s], h = B['Hand' + s];
      if (u && l) { joint(u, 0.37, slaty, 9); limb(u, l, 0.23, hide, 7, TAPER, 0.08); lump(SLAB, u, m * 0.08, 0.85, 0, 0.21, 0.62, 0.23, shade(slaty, 0.92), 9); lump(SLAB, u, m * 0.05, 2.0, 0.02, 0.18, 0.5, 0.2, slaty, 9); joint(l, 0.21, slaty, 9); rod(l, m * 0.05, 0.05, -0.1, m * 0.16, -0.55, -0.42, 0.12, slaty, 0, CONEO); }
      if (l && h) {
        limb(l, h, 0.19, hide, 7, TAPER, 0.05); lump(SLAB, l, m * 0.05, 0.75, 0.02, 0.2, 0.6, 0.2, slaty, 9); lump(SLAB, l, m * 0.03, 2.05, 0.02, 0.18, 0.62, 0.17, shade(slaty, 0.88), 9); lump(BALLO, h, 0, 0.36, 0, 0.25, 0.5, 0.11, hide, 7);
        for (const f of ['Index', 'Middle', 'Ring', 'Pinky']) { let p = B[f + s + '1']; for (let n = 2; n <= 3 && p; n++) { const t = B[f + s + n]; if (t) limb(p, t, 0.082, shade(hide, 1.15), 0, TAPERO, 0.04); p = t; } if (p) { at(p, 0, 0.8, -0.05, two); limb(p, two, 0.075, 0x15120f, 0, CONEO, 0.05); } }
      }
      const v = B['Clav' + s]; if (v && u) limb(v, u, 0.27, hide, 7, TAPER, 0.05);
    }
    if (P && S) { lump(BALL, P, 0, 0.05, 0.02, 0.56, 0.5, 0.5, hide, 7); if (C) limb(at(P, 0, 0.1, 0, pa), at(C, 0, 0.35, 0.05, pb), 0.4, shade(hide, 0.85), 7, CYLY, 0.1); slates(S, BELLY, slaty); }
    if (C) {
      lump(BALL, C, 0, 1.4, 0.1, 0.82, 1.6, 0.76, hide, 7); lump(BALL, C, 0, 2.45, 0.34, 1.05, 0.78, 0.76, mane, 7);
      for (const m of [-1, 1]) for (let i = 0; i < 3; i++) rod(C, m * 0.5, 0.45 + i * 0.48, -0.52, m * 0.86, 0.72 + i * 0.5, 0.2, 0.085, shade(BONE, 0.72), 0, TAPERO, 0.04);
      slates(C, FRONT, slaty); for (const p of SPINES) rod(C, p[0], p[1], p[2], p[3], p[4], p[5], p[6], shade(slaty, 0.92), 0, CONEO);
    }
    if (N && H) { limb(N, H, 0.4, mane, 7, TAPER, 0.12); lump(BALLO, N, 0, 0.55, 0.2, 0.42, 0.95, 0.4, mane, 7); }
    if (H) {
      const f = (kind, x, s, t, hx, hy, hz, col, pat, glow) => { const p = skull(x, s, t); tilt(kind, H, p[0], p[1], p[2], FACE, hx, hy, hz, col, pat, glow); };
      f(BALL, 0, 0, 0, 0.41, 0.52, 0.42, BONE, 9); f(TAPER, 0, 0.92, 0.02, 0.31, 0.88, 0.25, BONE, 9); f(BALLO, 0, 1.7, 0.02, 0.19, 0.16, 0.16, shade(BONE, 0.9)); f(BALLO, 0, -0.2, -0.28, 0.42, 0.45, 0.35, mane, 7);
      f(BALLO, 0, 1.5, 0.17, 0.1, 0.24, 0.1, 0x0d0a09); f(BOX, 0, 0.95, -0.24, 0.16, 0.55, 0.09, 0x0d0a09);
      const J = B.Jaw; if (J) { lump(TAPER, J, 0, 0.62, 0, 0.2, 0.7, 0.1, shade(BONE, 0.85), 9); for (const x of [-0.1, 0.1]) for (let i = 0; i < 3; i++) rod(J, x, 0.72 + i * 0.22, 0.06, x * 1.1, 0.74 + i * 0.22, 0.27, 0.04, BONE, 0, CONEO); }
      for (const x of [-1, 1]) {
        f(BALLO, x * 0.25, 0.36, 0.2, 0.15, 0.2, 0.17, 0x0a0807); f(BALLO, x * 0.26, 0.36, 0.365, 0.045, 0.045, 0.03, 0xe6dcb4, 0, 0.7); // (next to nothing behind them)
        f(BALLO, x * 0.22, 0.1, 0.3, 0.19, 0.1, 0.13, BONE);
        for (let i = 0; i < 4; i++) { const p = skull(x * (0.23 - 0.02 * i), 1 + 0.2 * i, -0.14), q = skull(x * (0.23 - 0.02 * i), 1.03 + 0.2 * i, -0.36); rod(H, p[0], p[1], p[2], q[0], q[1], q[2], 0.045, BONE, 0, CONEO); }
        for (let i = 0; i < 5; i++) { const a = HORN[i], b = HORN[i + 1]; rod(H, x * a[0], a[1], a[2], x * b[0], b[1], b[2], HORNR[i], shade(horn, 0.86 + 0.06 * i), 0, i === 4 ? CONE : TAPER, HORNR[i] * 0.45); }
        for (const [a, b, r] of TINES) rod(H, x * a[0], a[1], a[2], x * b[0], b[1], b[2], r, horn, 0, CONEO);
      }
    }
    for (const n in RAGS) { const r = B[n]; if (!r) continue; const [long, w, off] = RAGS[n], c = n.length & 1 ? mane : 0x3a3129; if (off) { strand(r, long, off, 0, w, c); strand(r, long * 0.8, -off, 0.03, w, c); if (n === 'Rag5' || n === 'Rag2') strand(r, long * 0.9, 0, 0.08, w, c); } else strand(r, long, 0, 0, w, c); }
  }
  function goat(B, kind) {
    const c = /rust/.test(kind) ? 0x7b4c30 : /ash/.test(kind) ? 0x85827a : 0x8f7f68, c2 = shade(c, 0.75), P = B.Pelvis, C = B.Chest, N = B.Neck, N2 = B.Neck2, H = B.Head;
    for (const s of ['L', 'R']) for (const [names, r] of [[['Thigh', 'Calf', 'Foot', 'Hoof'], 0.2], [['UpArm', 'LoArm', 'Hand', 'Toe'], 0.16]]) {
      const b = names.map(n => B[n + s]); for (let i = 0; i < 3; i++) if (b[i] && b[i + 1]) limb(b[i], b[i + 1], [r, r * 0.6, r * 0.42][i], i ? c2 : c, 7, i ? TAPERO : TAPER, 0.05);
      if (b[3]) lump(BOX, b[3], 0, 0.03, 0, 0.075, 0.09, 0.1, 0x1e1a17);
    }
    if (P && C) { const F = N || C, l = Math.hypot(F[0] - P[0], F[1] - P[1], F[2] - P[2]); between(P, F, 0.5); put(BALL, one[0], one[1], one[2], axes(B.Spine || C), 0.44, l * 0.5 + 0.34, 0.5, c, 7, 0); lump(BALL, P, 0, 0, 0, 0.38, 0.42, 0.4, c2, 7); }
    if (N) { limb(N, N2 || H, 0.27, c, 7, TAPER, 0.15); if (N2 && H) limb(N2, H, 0.19, c, 7, TAPER, 0.1); }
    if (H) {
      at(H, 0, -0.05, 0.02, one); limb([one[0], one[1], one[2]], at(H, 0, 0.72, -0.05, two), 0.19, c, 7, TAPER, 0.04);
      for (const x of [-1, 1]) {
        lump(BALLO, H, x * 0.14, 0.2, 0.09, 0.045, 0.06, 0.05, 0xe8c860, 0, 0.6); lump(BALLO, H, x * 0.3, -0.03, 0.1, 0.17, 0.07, 0.05, c2);
        const a = at(H, x * 0.07, 0.02, 0.16, [0, 0, 0]), b = at(H, x * 0.13, -0.18, 0.55, [0, 0, 0]); limb(a, b, 0.06, 0x4a4338, 0, TAPERO, 0.02); limb(b, at(H, x * 0.24, -0.55, 0.62, two), 0.045, 0x4a4338, 0, TAPERO, 0.02);
      }
    }
    if (B.Tail) lump(BALLO, B.Tail, 0, 0.15, 0, 0.07, 0.22, 0.07, c2, 7);
  }

  return function body(rig) {
    const B = rig.bones || {}, name = String(rig.kind || rig.mesh || '');
    const thigh = B.ThighL && B.CalfL ? Math.hypot(B.ThighL[0] - B.CalfL[0], B.ThighL[1] - B.CalfL[1], B.ThighL[2] - B.CalfL[2]) : 0;
    if (/wendigo/i.test(name) || (B.HoofL && thigh > 1.8)) return wendigo(B);
    if (/goat/i.test(name) || B.HoofL) return goat(B, name);
    let look = LOOKS[name];
    if (!look && /^(you|arms|survivor|mate|friend|player|self)/i.test(name)) look = FRIENDS[letter(name)];
    if (!look) for (const [re, k] of KINDS) if (re.test(name)) { look = LOOKS[k]; break; }
    if (!look) look = LOOKS.fresh_denim;
    if (!B.Pelvis) return firstPerson(B, name === 'arms_lodger' ? LOOKS.lodger_paper : look);
    return person(B, look, !B.Head);
  };
}
