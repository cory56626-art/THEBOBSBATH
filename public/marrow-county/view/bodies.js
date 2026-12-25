// Bodies: a handful of balls and tapered limbs hung on whatever bones a rig has.
import { BOX, BALL, BALLO, TAPER, TAPERO, CYLXO, CONEO, SLAB, FINGER } from './shapes.js';

// what each kind has on. shirt, trousers, skin, hair, eyes (glow: they catch the light), and how far gone it is
const S = (shirt, legs, skin, hair, more) => ({ shirt, legs, skin, hair, eye: 0xd8d2b0, glow: 0.35, sick: 1, ...more });
const LOOKS = {
  fresh_denim: S(0x54687e, 0x3c4654, 0x8d8a72, 0x33281f), fresh_nurse: S(0x86aca8, 0x1f2f42, 0x5b4a3c, 0x1d1815), fresh_fisher: S(0x566a74, 0x6a6048, 0x8f8a76, 0xa39f92), fresh_waitress: S(0x2a6a66, 0x25242a, 0x9b937e, 0x6a4c30),
  resident_farmer: S(0x7a3a2c, 0x45546a, 0x86836c, 0x5d5348), resident_logger: S(0x5e2f26, 0x3e3a30, 0x85806a, 0x3a2a1c), resident_teacher: S(0x6d6a44, 0x4a3f38, 0x8c8670, 0x584a3e),
  crusted_miller: S(0x8f8468, 0x5b5342, 0x9a8e70, 0x8a7d5c, { crust: 0x8d7f5e }), crusted_pumps: S(0x7f755c, 0x47505a, 0x968a6e, 0x8a7d5c, { crust: 0x8d7f5e }),
  doorman: S(0x2d2a33, 0x232228, 0x9a9384, 0x15130f, { eye: 0xf0e8c0, glow: 0.8 }), dowser_usher: S(0x6b2430, 0x25232a, 0x97907f, 0x2a211a, { eye: 0x20201c, glow: 0 }), dowser_piano: S(0x24252b, 0x24252b, 0x99917f, 0x5c564c, { eye: 0x20201c, glow: 0 }),
  stander_hunter: S(0x5b4b37, 0x4c3f30, 0x6a5a44, 0x4a3c2c, { branch: 0x54462f }), lodger_paper: S(0xc6bca2, 0xb5ab92, 0xd0c7ae, 0xbdb297, { eye: 0x171512, glow: 0 }),
  wrack_oilskin: S(0xa58c2c, 0x6d6430, 0x788a80, 0x39443a, { eye: 0xb8e0d0 }), wrack_deckhand: S(0x33455a, 0x2f3640, 0x74867c, 0x2c332c, { eye: 0xb8e0d0 }),
};
const WELL = { eye: 0x2a221c, glow: 0, sick: 0 };
const FRIENDS = [S(0x486a8c, 0x3d4350, 0xc29a7c, 0x3b2a1e, WELL), S(0x9a5a34, 0x3f4a40, 0xb98c6c, 0x1f1813, WELL), S(0x5c7a4a, 0x4a4238, 0xc7a184, 0x6d4a2c, WELL), S(0x8a4a6a, 0x34384a, 0x8a6248, 0x17120f, WELL)];
const KINDS = [[/goat/i, 'goat'], [/wendigo/i, 'wendigo'], [/crust/i, 'crusted_miller'], [/doorman/i, 'doorman'], [/dowser/i, 'dowser_usher'], [/stander/i, 'stander_hunter'], [/lodger/i, 'lodger_paper'], [/wrack/i, 'wrack_oilskin'], [/resident|risen/i, 'resident_farmer'], [/fresh|infected|walker/i, 'fresh_denim']];
const letter = k => Math.max(0, 'abcd'.indexOf((/_([a-d])$/.exec(k) || [, 'a'])[1]));
const shade = (c, k) => (Math.min(255, (c >> 16) * k) << 16) | (Math.min(255, (c >> 8 & 255) * k) << 8) | Math.min(255, (c & 255) * k);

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

  function arm(B, s, k, sleeve, skin, fine) {
    const up = B['UpArm' + s], lo = B['LoArm' + s], hand = B['Hand' + s];
    if (!up || !lo) return;
    joint(up, 0.2 * k, sleeve, 10); limb(up, lo, 0.18 * k, sleeve, 10, TAPER, 0.03);
    if (!hand) return;
    joint(lo, 0.125 * k, sleeve, 10); limb(lo, hand, 0.13 * k, sleeve, 10, TAPER, 0.02);
    let fingers = 0;
    for (const f of ['Index', 'Middle', 'Ring', 'Pinky', 'Thumb', 'Fing']) {
      let from = B[f + s + '1']; if (!from) continue;
      const r = f === 'Fing' ? 0.12 * k : 0.045 * k; if (f !== 'Thumb') fingers++;
      for (let n = 2; n <= 3; n++) { const to = B[f + s + n]; if (to) { if (f === 'Fing') lump(BOX, from, 0, 0.06, 0, 0.13 * k, 0.1 * k, 0.045 * k, skin); else limb(from, to, r, skin, 0, fine ? FINGER : TAPERO, 0.015); from = to; } }
      if (f === 'Fing') lump(BOX, from, 0, 0.1, 0, 0.12 * k, 0.11 * k, 0.04 * k, skin); else { at(from, 0, 0.13 * k, 0, two); limb(from, two, r, skin, 0, fine ? FINGER : TAPERO, 0.01); }
    }
    lump(SLAB, hand, 0, 0.17 * k, 0, 0.125 * k, 0.19 * k, 0.055 * k, skin);
    if (!fingers) lump(BOX, hand, 0, 0.42 * k, 0, 0.11 * k, 0.12 * k, 0.045 * k, skin);
  }
  function legs(B, k, col, shoe) {
    for (const s of ['L', 'R']) {
      const a = B['Thigh' + s], b = B['Calf' + s], c = B['Foot' + s]; if (!a || !b || !c) continue;
      limb(a, b, 0.29 * k, col, 10, TAPER, 0.04); joint(b, 0.185 * k, col, 10); limb(b, c, 0.2 * k, col, 10, TAPER, 0.04);
      lump(SLAB, c, 0, 0.22 * k, 0.04 * k, 0.16 * k, 0.42 * k, 0.13 * k, shoe);
    }
  }
  function person(B, look, headless) {
    const P = B.Pelvis, C = B.Chest, N = B.Neck, H = B.Head; if (!P || !C) return;
    const ua = B.UpArmL, ub = B.UpArmR, wide = ua && ub ? Math.hypot(ua[0] - ub[0], ua[1] - ub[1], ua[2] - ub[2]) / 2 : 0.6, k = Math.min(1.5, wide / 0.6);
    const shirt = look.shirt, skin = look.skin;
    legs(B, k, look.legs, 0x2a241f);
    lump(BALL, P, 0, 0.02, 0, 0.43 * k, 0.34 * k, 0.29 * k, look.legs, 10);
    const cl = Math.hypot(C[0] - P[0], C[1] - P[1], C[2] - P[2]);
    between(P, C, 0.6); put(BALL, one[0], one[1], one[2], axes(C), 0.47 * k, cl * 0.75 + 0.16, 0.31 * k, shirt, 10, 0);
    lump(BALL, C, 0, 0.36 * k, 0, 0.56 * k, 0.72 * k, 0.33 * k, shirt, 10);
    if (headless) { arm(B, 'L', k, shirt, skin); arm(B, 'R', k, shirt, skin); return; }
    lump(BALLO, C, 0, 0.78 * k, 0, 0.62 * wide / 0.6, 0.2 * k, 0.24 * k, shirt, 10);
    arm(B, 'L', k, shirt, skin); arm(B, 'R', k, shirt, skin);
    if (!N || !H) return;
    limb(N, at(H, 0, 0.1, 0, two), 0.17 * k, skin, 0, TAPERO, 0.1);
    lump(BALL, H, 0, 0.3, -0.03, 0.27, 0.36, 0.32, skin);
    if (look.branch) { // more tree than man: what's coming out of his head
      for (let i = 0; i < 5; i++) { const t = i * 1.9, x = Math.cos(t), z = Math.sin(t); at(H, x * 0.15, 0.5, z * 0.15, one); at(H, x * (0.8 + 0.2 * (i % 3)), 1.3 + 0.25 * (i % 2), z * 0.8, two); const m = [two[0], two[1], two[2]]; limb([one[0], one[1], one[2]], m, 0.09, look.branch, 11, TAPERO); at(H, x * 0.9 + 0.5 * z, 1.9, z * 1.1 - 0.4 * x, two); limb(m, two, 0.05, look.branch, 0, TAPERO); }
    } else lump(BALL, H, 0, 0.4, 0.05, 0.295, 0.33, 0.31, look.hair);
    // a face, so you can see which way it's looking
    for (const x of [-0.11, 0.11]) { if (look.sick) lump(BALLO, H, x, 0.3, -0.3, 0.075, 0.06, 0.04, 0x1c1614); lump(BALLO, H, x, 0.3, -0.325, 0.036, 0.034, 0.03, look.eye, 0, look.glow); }
    lump(BALLO, H, 0, 0.2, -0.345, 0.04, 0.08, 0.05, shade(skin, 0.9));
    lump(BALLO, H, 0, 0.055, -0.27, 0.09, look.sick ? 0.085 : 0.025, 0.05, look.sick ? 0x1a0c0a : 0x7a4a40);
    if (look.sick) { lump(BALL, C, 0.1 * k, 0.55 * k, -0.2 * k, 0.26 * k, 0.24 * k, 0.135 * k, 0x2e1210, 9); lump(BALL, C, 0.02, 0.2 * k, -0.2 * k, 0.14 * k, 0.3 * k, 0.11 * k, 0x2e1210, 9); }
    if (look.crust) { const c = look.crust; lump(BALLO, H, 0.23, 0.22, 0.02, 0.1, 0.16, 0.18, c, 9); lump(BALLO, C, 0.3 * k, 0.2 * k, -0.14 * k, 0.17 * k, 0.24 * k, 0.16 * k, shade(c, 0.9), 9); } // (the big pieces come by themselves, as parts)
  }
  function firstPerson(B, look) { for (const s of ['L', 'R']) arm(B, s, 0.92, look.shirt, look.skin, true); }

  const hide = 0x433a31, hide2 = 0x574a3c, bone = 0xb9ac8e;
  function wendigo(B) {
    const P = B.Pelvis, C = B.Chest, N = B.Neck, H = B.Head;
    for (const s of ['L', 'R']) {
      const a = B['Thigh' + s], b = B['Calf' + s], c = B['Foot' + s], d = B['Hoof' + s];
      if (a && b && c) { limb(a, b, 0.42, hide, 7, TAPER, 0.1); joint(b, 0.24, hide2, 7); limb(b, c, 0.25, hide, 7, TAPER, 0.05); joint(c, 0.17, hide2, 7); }
      if (c && d) { limb(c, d, 0.17, hide2, 7, TAPER, 0.05); lump(BALLO, d, 0, 0.05, 0, 0.2, 0.22, 0.26, 0x1d1a17); }
      const u = B['UpArm' + s], l = B['LoArm' + s], h = B['Hand' + s];
      if (u && l) { joint(u, 0.34, hide2, 7); limb(u, l, 0.25, hide, 7, TAPER, 0.08); joint(l, 0.19, hide2, 7); }
      if (l && h) { limb(l, h, 0.18, hide2, 7, TAPER, 0.05); lump(BALLO, h, 0, 0.35, 0, 0.26, 0.5, 0.12, hide2, 7);
        for (const f of ['Index', 'Middle', 'Ring', 'Pinky']) { let p = B[f + s + '1']; for (let n = 2; n <= 3 && p; n++) { const t = B[f + s + n]; if (t) limb(p, t, 0.075, hide2, 0, TAPERO, 0.03); p = t; } if (p) { at(p, 0, 0.75, 0, two); limb(p, two, 0.06, 0x1d1a17, 0, CONEO); } } }
      const v = B['Clav' + s]; if (v && u) limb(v, u, 0.28, hide2, 7, TAPER, 0.05);
    }
    if (P && C) { lump(BALL, P, 0, 0.1, 0, 0.6, 0.6, 0.5, hide, 7); const l = Math.hypot(C[0] - P[0], C[1] - P[1], C[2] - P[2]); between(P, C, 0.5); put(BALL, one[0], one[1], one[2], axes(C), 0.4, l * 0.7, 0.36, hide, 7, 0); }
    if (C) { lump(BALL, C, 0, 1.6, 0.05, 0.74, 1.85, 0.72, hide, 7); for (let i = 0; i < 5; i++) { const y = 0.5 + i * 0.5, w = 0.62 + 0.13 * Math.sin((i + 1) * 0.55); lump(BALLO, C, 0, y, -0.12, w, 0.075, 0.68, shade(bone, 0.62)); } lump(BALLO, C, 0, 2.6, 0.45, 0.85, 0.7, 0.55, 0x2b2621, 7); }
    if (N && H) { limb(N, H, 0.4, hide, 7, TAPER, 0.15); lump(BALLO, N, 0, 0.6, 0.15, 0.4, 0.9, 0.42, 0x2b2621, 7); }
    if (H) {
      lump(BALL, H, 0, 0.12, -0.15, 0.36, 0.38, 0.52, bone, 9);
      at(H, 0, 0.05, -0.35, one); const from = [one[0], one[1], one[2]]; limb(from, at(H, 0, -0.32, -1.5, two), 0.29, bone, 9, TAPER, 0.05);
      const J = B.Jaw; if (J) { const c = at(J, 0, 0, 0, one); limb([c[0], c[1], c[2]], at(J, 0, 0.75, 0, two), 0.15, shade(bone, 0.8), 0, TAPERO, 0.1); }
      for (const x of [-1, 1]) {
        lump(BALLO, H, x * 0.24, 0.12, -0.5, 0.14, 0.13, 0.14, 0x120f0d); lump(BALLO, H, x * 0.27, 0.12, -0.58, 0.07, 0.07, 0.07, 0xffe9a8, 0, 1.5);
        const tine = (a, b, r) => { const p = at(H, x * a[0], a[1], a[2], [0, 0, 0]); at(H, x * b[0], b[1], b[2], two); limb(p, two, r, shade(bone, 0.85), 0, TAPER, r * 0.5); };
        tine([0.2, 0.35, 0.05], [0.95, 1.05, 0.6], 0.13); tine([0.95, 1.05, 0.6], [1.75, 1.95, 0.35], 0.1); tine([1.75, 1.95, 0.35], [1.95, 2.9, -0.15], 0.075);
        tine([0.6, 0.75, 0.35], [0.7, 1.7, -0.2], 0.07); tine([1.2, 1.35, 0.55], [1.15, 2.4, 0.3], 0.07); tine([1.65, 1.85, 0.4], [2.4, 2.3, 0.5], 0.06);
      }
    }
    for (let i = 4; i < 20; i++) { const r = B['Rag' + i]; if (r) lump(BOX, r, 0, 0.25, 0, 0.17, 0.42, 0.025, i % 2 ? 0x2a2520 : 0x4a3f33, 10); }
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
