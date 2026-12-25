// The small map: what's been seen round about you, from above. You're in the middle and the way you're facing is up, so
// "20 left" on the readout is to the left on here too. run/map.luau says what's in it.
const INK = {
  ground: '#0f1417', house: '#161c1f', edge: '#2c3539', road: '#1d2326', room: '#1c2427', here: '#28323a', wall: '#8c9590',
  door: '#e0a04a', window: '#6fa9c4', gone: '#3f5661', board: '#b98a4e', bars: '#9aa39e',
  item: '#f0d077', search: '#86a08f', big: '#a9b1ab', knot: '#c4544a', foe: '#ff5f45', wary: '#d98a4a', goat: '#9aa39e', you: '#ffffff', words: '#d5d9d6', dim: '#7d8782', back: 'rgba(10,13,15,.6)',
};
const FONT = 'system-ui,-apple-system,"Helvetica Neue",Arial,sans-serif';

export function drawMap(canvas, map) {
  const g = canvas.getContext('2d');
  if (!g || !map) return;
  // drawn at the screen's own sharpness, measured in the page's pixels
  const dpr = canvas.clientWidth ? Math.min(3, globalThis.devicePixelRatio || 1) : 1;
  const W = canvas.clientWidth || canvas.width, H = canvas.clientHeight || canvas.height;
  if (canvas.clientWidth && (canvas.width !== Math.round(W * dpr) || canvas.height !== Math.round(H * dpr))) { canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr); }
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  const list = x => Array.isArray(x) ? x : [];
  const size = Math.min(W, H), u = Math.max(1, size / 300), k = size / 2 / map.r;
  const cx = W / 2, cy = H / 2, a = map.yaw * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
  // from the world to the map: facing up
  const at = (x, z) => { const dx = x - map.x, dz = z - map.z; return [cx + (dx * c - dz * s) * k, cy + (dx * s + dz * c) * k]; };
  const line = (color, wide, ...pts) => { g.strokeStyle = color; g.lineWidth = wide; g.beginPath(); for (let i = 0; i < pts.length; i += 2) { const p = at(pts[i], pts[i + 1]); i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]); } g.stroke(); };
  const box = (x0, z0, x1, z1) => { g.beginPath(); [[x0, z0], [x1, z0], [x1, z1], [x0, z1]].forEach((q, i) => { const p = at(q[0], q[1]); i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]); }); g.closePath(); };
  const dot = (x, y, r, color) => { g.fillStyle = color; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };

  g.fillStyle = INK.ground; g.fillRect(0, 0, W, H);
  g.lineCap = 'round'; g.lineJoin = 'round';
  for (const r of list(map.road)) line(INK.road, 16 * k, ...r);
  for (const [, x0, z0, x1, z1] of list(map.houses)) { box(x0, z0, x1, z1); g.fillStyle = INK.house; g.fill(); g.strokeStyle = INK.edge; g.lineWidth = u; g.stroke(); }
  for (const [, x0, z0, x1, z1, here] of list(map.rooms)) { box(x0, z0, x1, z1); g.fillStyle = here ? INK.here : INK.room; g.fill(); }
  const w = list(map.walls);
  for (let i = 0; i < w.length; i += 4) line(INK.wall, 1.6 * u, w[i], w[i + 1], w[i + 2], w[i + 3]);

  const names = []; // [x, y, words, colour, how far off its spot, what matters most first]
  g.lineCap = 'butt';
  for (const [kind, x0, z0, x1, z1, boards, broken, name] of list(map.ways)) {
    const p = at((x0 + x1) / 2, (z0 + z1) / 2);
    if (kind === 'd' && !broken) line(INK.door, 3 * u, x0, z0, x1, z1);
    else if (kind === 'w') line(broken ? INK.gone : INK.window, 2.4 * u, x0, z0, x1, z1);
    else if (kind === 'b') { if (g.setLineDash) g.setLineDash([2 * u, 2 * u]); line(INK.bars, 2.4 * u, x0, z0, x1, z1); if (g.setLineDash) g.setLineDash([]); }
    // a stroke across it for each board
    for (let i = 0; i < (boards || 0); i++) {
      const t = (i + 1) / (boards + 1), m = at(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t), e = at(x1, z1), d = Math.hypot(e[0] - p[0], e[1] - p[1]) || 1;
      const nx = -(e[1] - p[1]) / d * 4 * u, ny = (e[0] - p[0]) / d * 4 * u;
      g.strokeStyle = INK.board; g.lineWidth = 2.2 * u; g.beginPath(); g.moveTo(m[0] - nx, m[1] - ny); g.lineTo(m[0] + nx, m[1] + ny); g.stroke();
    }
    if (name) names.push([p[0], p[1], name, kind === 'w' ? INK.window : INK.door, 4 * u, kind === 'd' ? 3 : 6]);
  }
  for (const [kind, x, z, name] of list(map.things)) {
    const p = at(x, z);
    if (kind === 'item') { g.fillStyle = INK.item; g.beginPath(); g.moveTo(p[0], p[1] - 3.4 * u); g.lineTo(p[0] + 3.4 * u, p[1]); g.lineTo(p[0], p[1] + 3.4 * u); g.lineTo(p[0] - 3.4 * u, p[1]); g.closePath(); g.fill(); }
    else if (kind === 'knot') { dot(p[0], p[1], 6.5 * u, INK.knot); dot(p[0], p[1], 2.6 * u, INK.ground); }
    else if (kind !== 'place') { g.fillStyle = kind === 'search' ? INK.search : INK.big; g.fillRect(p[0] - 2.6 * u, p[1] - 2.6 * u, 5.2 * u, 5.2 * u); }
    names.push([p[0], p[1], name, kind === 'item' ? INK.item : kind === 'knot' ? INK.knot : kind === 'search' ? INK.search : INK.big, (kind === 'knot' ? 8 : 5) * u, kind === 'knot' ? 1 : kind === 'item' ? 2 : 5]);
  }
  for (const [name, x0, z0, x1, z1] of list(map.rooms)) { const p = at((x0 + x1) / 2, (z0 + z1) / 2); names.push([p[0], p[1], name.toUpperCase(), INK.dim, 0, 4]); }
  if (!list(map.rooms).length) for (const [name, x0, z0, x1, z1] of list(map.houses)) { const p = at((x0 + x1) / 2, (z0 + z1) / 2); names.push([p[0], p[1], name.toUpperCase(), INK.dim, 0, 3]); }

  // whoever's about: a dot with a short tail the way it's facing. Off the edge, an arrow on the edge and how far
  for (const [name, x, z, face, knows, down, goat] of list(map.foes)) {
    let p = at(x, z);
    const color = goat ? INK.goat : knows ? INK.foe : INK.wary, r = (goat ? 3 : 4.6) * u, m = 9 * u;
    const out = Math.max(Math.abs(p[0] - cx) / (W / 2 - m), Math.abs(p[1] - cy) / (H / 2 - m));
    if (out > 1) {
      if (goat) continue;
      const t = Math.atan2(p[1] - cy, p[0] - cx), dx = Math.cos(t), dy = Math.sin(t);
      p = [cx + (p[0] - cx) / out, cy + (p[1] - cy) / out];
      g.fillStyle = color; g.beginPath(); g.moveTo(p[0] + dx * 6 * u, p[1] + dy * 6 * u); g.lineTo(p[0] - dx * 4 * u - dy * 5 * u, p[1] - dy * 4 * u + dx * 5 * u); g.lineTo(p[0] - dx * 4 * u + dy * 5 * u, p[1] - dy * 4 * u - dx * 5 * u); g.closePath(); g.fill();
      names.push([p[0], p[1], name + ' ' + Math.round(Math.hypot(x - map.x, z - map.z)), color, 8 * u, 0]);
      continue;
    }
    if (!down) { const t = (face - map.yaw) * Math.PI / 180; g.strokeStyle = color; g.lineWidth = 2 * u; g.beginPath(); g.moveTo(p[0], p[1]); g.lineTo(p[0] - Math.sin(t) * 11 * u, p[1] - Math.cos(t) * 11 * u); g.stroke(); }
    dot(p[0], p[1], r, color);
    if (down) dot(p[0], p[1], r - 1.6 * u, INK.ground);
    names.push([p[0], p[1], name, color, 7 * u, goat ? 5 : 0]);
  }

  // you
  g.fillStyle = INK.you; g.beginPath(); g.moveTo(cx, cy - 7.5 * u); g.lineTo(cx + 5 * u, cy + 5 * u); g.lineTo(cx, cy + 2.6 * u); g.lineTo(cx - 5 * u, cy + 5 * u); g.closePath(); g.fill();

  // names, the ones that matter most first, and none on top of another: one there's no room for goes without
  const px = Math.max(9, Math.round(10 * u)), taken = [[cx - 8 * u, cy - 9 * u, cx + 8 * u, cy + 8 * u]];
  // which way's north
  const nx = cx + s * (size / 2 - 8 * u), ny = cy - c * (size / 2 - 8 * u);
  taken.push([nx - 5 * u, ny - 6 * u, nx + 5 * u, ny + 6 * u]);
  g.font = px + 'px ' + FONT; g.textAlign = 'left'; g.textBaseline = 'middle';
  names.sort((m, n) => m[5] - n[5]);
  for (const [x, y, words, color, off, first] of names) {
    const wide = (g.measureText(words) || {}).width || words.length * px * 0.55, h = px * 1.05;
    if (x < -4 || y < -4 || x > W + 4 || y > H + 4) continue;
    const spots = off ? [[x + off, y], [x - off - wide, y], [x - wide / 2, y - off - h / 2], [x - wide / 2, y + off + h / 2], [x + off, y - h], [x + off, y + h]] : [[x - wide / 2, y], [x - wide / 2, y + h * 1.3], [x - wide / 2, y - h * 1.3]];
    for (let i = 0; i < spots.length; i++) {
      let [l, m] = spots[i];
      if (first < 1) { l = Math.min(Math.max(l, 2), W - wide - 2); m = Math.min(Math.max(m, h / 2 + 1), H - h / 2 - 1); }
      const b = [l - 1, m - h / 2, l + wide + 1, m + h / 2];
      if (b[0] < 0 || b[1] < 0 || b[2] > W || b[3] > H || taken.some(t => b[0] < t[2] && b[2] > t[0] && b[1] < t[3] && b[3] > t[1])) continue;
      taken.push(b);
      g.fillStyle = INK.back; g.fillRect(b[0], b[1], b[2] - b[0], b[3] - b[1]);
      g.fillStyle = color; g.fillText(words, l, m);
      break;
    }
  }
  g.fillStyle = INK.words; g.textAlign = 'center'; g.fillText('N', nx, ny); g.textAlign = 'left';
}
