// The game, running: a Luau machine with Marrow County's own scripts in it and a pretend engine under them. No page, no
// worker: the same in Node as in a browser. `read(path)` gives back a file from this folder's parent, as bytes.
import { openLuau } from './luau.js';

const PARTS = ['types', 'json', 'engine', 'screen', 'capture', 'auto', 'around', 'moves', 'fight', 'guard', 'report', 'map', 'pilot', 'session', 'post', 'boot'];
const text = bytes => new TextDecoder().decode(bytes);
async function unzip(bytes) {
  if (!(bytes[0] === 0x1f && bytes[1] === 0x8b)) return bytes; // (a server may have unpacked it on the way)
  return new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
}

export async function openGame({ scene = 'house', read, onStatus = () => {}, onLine = () => {}, options = {}, rest = () => Promise.resolve() }) {
  const say = async (t, k) => { onStatus({ text: t, done: k }); await rest(); };
  await say('Fetching the game', 0.02);
  const files = {};
  const wanted = [['wasm', 'run/vendor/luau.wasm'], ['place', 'data/place.txt.gz'], ['scripts', 'data/scripts.txt.gz'], ...PARTS.map(n => [n, 'run/' + n + '.luau'])];
  await Promise.all(wanted.map(async ([n, p]) => { files[n] = await read(p); }));
  files.place = text(await unzip(files.place));
  files.scripts = text(await unzip(files.scripts));
  await say('Starting Luau', 0.1);
  const m = await openLuau(files.wasm);
  // `run` gives a chunk; each part of the running half is one that gives back what it makes
  const parts = m.call(m.run('return {}', 'parts'))[0];
  const put = m.call(m.run('return function(t, k, v) t[k] = v end', 'put'))[0];
  for (const n of PARTS) m.call(put, parts, n, m.run('--!optimize 2\n' + text(files[n]), '=run/' + n));
  const boot = m.call(m.run('--!optimize 2\n' + text(files.boot), '=run/boot'), parts)[0];
  const get = m.call(m.run('return function(t, k) return t[k] end', 'get'))[0];
  const M = {};
  for (const k of ['lines', 'give', 'engine', 'open', 'start', 'advance', 'tick', 'frame', 'key', 'mouse', 'click', 'touch', 'tap', 'auto', 'say', 'busy']) M[k] = m.call(get, boot, k)[0];
  // every vector answers to types.luau
  const vec = m.call(m.run('return vector.create(1, 2, 3)', 'v'))[0];
  m.setMeta(vec, m.call(get, boot, 'vectorMeta')[0]);
  const lines = () => { const t = m.call(M.lines)[0]; if (t) for (const l of t.split('\n')) onLine(l); };

  await say('Reading the place', 0.15);
  m.call(M.engine, files.place);
  // what the game's scripts expect to find lying about; the engine's own code was loaded before this and keeps the real ones
  m.call(M.open, JSON.stringify({ quiet: true, ...options }), m.run(`local g = ...
    game, workspace, task, Enum, wait, spawn, delay = g.game, g.workspace, g.task, g.Enum, g.wait, g.spawn, g.delay
    RaycastParams, OverlapParams, tick, time, elapsedTime, Random = g.RaycastParams, g.OverlapParams, g.tick, g.time, g.elapsedTime, g.Random
    FloatCurveKey, TweenInfo, DateTime, Instance, print, warn, UserSettings = g.FloatCurveKey, g.TweenInfo, g.DateTime, g.Instance, g.print, g.warn, g.UserSettings
    settings, shared, gcinfo, os, debug = g.settings, g.shared, g.gcinfo, g.os, g.debug
    Vector3, Vector2, CFrame, Color3, UDim, UDim2, Rect, NumberRange = g.Vector3, g.Vector2, g.CFrame, g.Color3, g.UDim, g.UDim2, g.Rect, g.NumberRange
    NumberSequence, NumberSequenceKeypoint, ColorSequence, ColorSequenceKeypoint = g.NumberSequence, g.NumberSequenceKeypoint, g.ColorSequence, g.ColorSequenceKeypoint
    Region3, PhysicalProperties, BrickColor, Font, Ray = g.Region3, g.PhysicalProperties, g.BrickColor, g.Font, g.Ray`, 'globals'));
  await say('Reading the scripts', 0.2);
  const all = files.scripts.split(/^@@@@ (\d+) (.*)\n/m);
  const failed = [];
  for (let i = 1; i < all.length; i += 3) {
    const src = all[i + 2].split('\n');
    // line for line the same, but for two comments at the top
    if (/^--(?!\[\[)/.test(src[0]) && src.length > 1) { src[0] = '--!optimize 2'; src[1] = 'local script, require, typeof = ...; ' + src[1]; }
    else src[0] = 'local script, require, typeof = ...; ' + src[0];
    try { m.call(M.give, +all[i], m.run(src.join('\n'), '=' + all[i + 1])); } catch (e) { failed.push(String(e)); }
    if (i % 90 === 1) await say('Reading the scripts', 0.2 + 0.2 * i / all.length);
  }
  for (const f of failed) onLine('FAULT ' + f);

  const [address, words] = m.call(M.start, scene);
  // where in memory the block for frames is: its first words say so
  const mark = new TextEncoder().encode('MARROW-COUNTY-FRAMES');
  let at = Number(address.match(/0x([0-9a-f]+)/i) ? parseInt(address.match(/0x([0-9a-f]+)/i)[1], 16) : 0);
  const same = a => { const h = m.heap(); for (let i = 0; i < mark.length; i++) if (h[a + i] !== mark[i]) return false; return true; };
  let found = -1;
  for (let a = at; a < at + 64; a++) if (same(a)) { found = a; break; }
  if (found < 0) throw new Error('lost the block that frames come through');
  at = found;

  const bodies = new Map();
  function take(hud = true) {
    const [length, moved, rigs] = m.call(M.frame, hud);
    const heap = m.heap();
    const frame = JSON.parse(text(heap.slice(at + words, at + words + length)));
    const f = new Float32Array(heap.buffer.slice(at, at + words)); // (the numbers)
    const move = new Array(moved * 13);
    for (let i = 0; i < move.length; i++) move[i] = f[i];
    let n = move.length;
    for (const b of frame.bodies) bodies.set(b.id, b);
    frame.rigs = [];
    for (let r = 0; r < rigs; r++) {
      const id = f[n], many = f[n + 1];
      n += 2;
      const b = bodies.get(id), bones = {};
      for (let k = 0; k < many; k++, n += 12) bones[b.names[k]] = Array.from(f.subarray(n, n + 12));
      frame.rigs.push({ id, kind: b.kind, look: b.look, col: b.col, s: b.s, bones });
    }
    frame.move = move;
    delete frame.bodies;
    frame.hud ??= null;
    return frame;
  }

  for (;;) {
    const [done, what, k] = m.call(M.advance);
    lines();
    await say(what, 0.4 + 0.6 * k);
    if (done) break;
  }
  return {
    m, M, boot, take, lines,
    tick: (n = 1) => { const over = m.call(M.tick, n)[0]; lines(); return over; }, // true if a line of moves ended, and then it stopped there
    say: text => { const [ok, wrong] = m.call(M.say, text); return ok ? '' : wrong; }, busy: () => m.call(M.busy)[0],
    key: (c, d) => m.call(M.key, c, d), mouse: (x, y) => m.call(M.mouse, x, y), button: (n, d) => m.call(M.click, n, d),
    touch: (k, id, x, y) => m.call(M.touch, k, id, x, y), tap: l => m.call(M.tap, l)[0], auto: on => m.call(M.auto, on),
  };
}
