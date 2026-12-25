// The page: the game's picture, how things stand in words, and the box for moves. run/ is the game, view/ draws it.
import { createGame, scenes } from './run/game.js';
import { createView } from './view/view.js';
import { createHud } from './hud.js';

const $ = id => document.getElementById(id);
const list = x => Array.isArray(x) ? x : Object.values(x || {});
const fix = (el, words) => { if (el.textContent !== words) el.textContent = words; };
const clock = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
const params = new URLSearchParams(location.search);
const COUNT = 0.0026 * 180 / Math.PI; // degrees the view turns for one count of the mouse
const BIG = [1280, 720];
const canvas = $('view'), screen = $('screen'), box = $('moves'), hud = createHud($('over'));

// ?scene=road&me=1&think=0.5&mode=watch&q=low. Whatever the link says, the test player waits for its button
const scene = scenes.some(s => s.id === params.get('scene')) ? params.get('scene') : 'house';
let think = Math.min(1, Math.max(0.1, parseFloat(params.get('think')) || 0.5)); // how fast time goes between lines of moves
let mode = 'play'; // or 'watch': the test player has the controls
const nudge = params.get('mode') === 'watch' && params.get('me') !== '1';

let view, game, turnNo = 0, info = null, cam = null, rigs = [], t = 0, dirty = false;
let going = false, pacing = 0; // has anybody made a move yet, and how fast time was last told to go
let loading = '', failed = '', next = ''; // `next`: a line typed before the game was ready
let pilot, ended, stands, note = ''; // the line that's running, how the last one ended, the game's own words, and a word from the page
let born = 0, died = 0, best = 0, wasAlive = true, broke = new Map();
const down = new Map(); // keys and buttons held, and since when
let waiting = [];

// Time -------------------------------------------------------------------------------------------------------------------
// It stands at nought till somebody does something, and from then on it never stops: full speed while a line of moves runs
// (loop.js sees to that), a key's held or the test player's at it, `think` the rest of the time. Aiming doesn't count as a key.
function pace() {
  if (!game || !going) return;
  const to = mode === 'watch' || [...down.keys()].some(k => k !== 'M2') ? 1 : think;
  if (to !== pacing) game.play(pacing = to);
}
function begin() { if (game && !going) { going = true; pace(); readout(); } }
const until = at => new Promise(done => waiting.push([at, done]));

// How things stand: all there is to read, in one place --------------------------------------------------------------------
function top() {
  if (failed) return failed;
  if (!game) return 'Loading: ' + (loading || 'the page') + (next ? '. Your line runs as soon as it is ready' : '');
  if (mode === 'watch') return 'The test player has the controls' + (info && info.doing ? ': ' + info.doing : '');
  if (pilot.busy) return `Line ${pilot.n} running: ${pilot.doing}` + (pilot.left ? ` (${pilot.left} left)` : '');
  if (!going) return nudge ? 'Waiting. Press "Watch the test player" to start it, or make a move' : 'Waiting for the first move. The clock is at 0:00';
  if (ended) return `Line ${ended.n} ` + (ended.why ? `stopped after ${ended.took} s: ${ended.why}` : `done in ${ended.took} s`);
  return 'Nothing running';
}
// (what reads a page as text runs the lines together, so each ends like a sentence)
const stop = x => /[\p{L}\p{N})"'%]$/u.test(x) ? x + '.' : x;
function readout() {
  const first = top();
  fix($('now'), [note, first, ...String(stands || '').split('\n')].map(x => x.trimEnd()).filter(Boolean).map(stop).join('\n'));
  hud.words(!game || note ? note : !going || pilot.busy || mode === 'watch' ? first : '');
}

// A line of moves, in words. '' if it's under way, or what's wrong with it, and then nothing's happened
async function send(text) {
  const said = text.trim(), word = said.toLowerCase();
  if (!said) return '';
  note = '';
  if (word === 'help' || word === '?') { note = words(); readout(); return ''; }
  if (failed) { note = 'Not done: there is no game running'; readout(); return note; }
  if (!game) { next = said; readout(); return ''; }
  const mine = turnNo, was = pilot.n, wrong = await game.say(said, 1);
  if (mine !== turnNo) return '';
  if (wrong) {
    note = 'Not done: ' + wrong;
    if (mode === 'watch') game.auto(true); // it let go to listen
  } else if (word !== 'clear' && word !== 'stop') {
    if (mode === 'watch') setMode('play', true);
    if (pilot.n === was) { pilot = { n: was + 1, busy: true, doing: said, left: 0 }; ended = null; }
    begin();
  }
  readout();
  return wrong;
}
const words = () => (game && game.words ? 'Words: ' + game.words + '.' : 'Words: go, take, fight, turn, look, forward, back, left, right, wait, use, hand, torch, bandage, aim, fire, shove.')
  + ' A line can hold many: go crate, take crowbar, turn left 30, forward 2, fight nearest. The number is seconds, degrees or a hand, x3 does it 3 times, and "clear" stops the line.';

// Hands ------------------------------------------------------------------------------------------------------------------
function press(k, on) {
  if (!game) return;
  if (on) { if (down.has(k)) return; if (mode === 'watch') setMode('play'); down.set(k, t); } else if (!down.delete(k)) return;
  if (k === 'M1' || k === 'M2') game.button(k === 'M1' ? 1 : 2, on); else game.key(k, on);
  if (on) begin();
  pace();
}
// never so short that the game doesn't notice
async function release(k, least = 0.12) {
  const since = down.get(k), mine = turnNo;
  if (since === undefined) return;
  if (t < since + least) await until(since + least);
  if (mine === turnNo) press(k, false);
}
function look(dx, dy) {
  if (!game) return;
  if (mode === 'watch') setMode('play');
  begin();
  game.mouse(dx, dy);
}

// Buttons ----------------------------------------------------------------------------------------------------------------
function button(row, label, f) {
  const b = document.createElement('button');
  b.type = 'button'; b.textContent = label;
  if (f) b.addEventListener('click', f);
  $(row).appendChild(b);
  return b;
}
const says = (row, label, line) => button(row, label, () => send(line));
// down for as long as it's held, and never for less than a moment. `line`: the same in words, for when it's worked from the keyboard
function holds(row, label, keys, least, line) {
  const b = button(row, label);
  let on = false;
  b.addEventListener('pointerdown', e => { if (!game || e.button) return; on = true; b.setPointerCapture(e.pointerId); for (const k of keys) press(k, true); });
  const off = () => { if (!on) return; on = false; for (const k of keys) release(k, least); };
  b.addEventListener('pointerup', off); b.addEventListener('pointercancel', off);
  b.addEventListener('contextmenu', e => e.preventDefault());
  b.addEventListener('click', e => { if (e.detail === 0) send(line); });
}
function head(row, words) { const s = document.createElement('span'); s.textContent = words; $(row).appendChild(s); }
const gap = row => { const s = document.createElement('i'); s.className = 'gap'; $(row).appendChild(s); };

const modes = { play: button('modes', 'Play it myself', () => setMode('play')), watch: button('modes', 'Watch the test player', () => { if (failed) recording(); else setMode('watch'); }) };
button('modes', 'Start again', () => start());
// `kept`: the game's hands are already where they should be
function setMode(m, kept) {
  mode = m;
  for (const k in modes) { modes[k].classList.toggle('on', k === m); modes[k].setAttribute('aria-pressed', String(k === m)); }
  if (!game) return;
  if (!kept) game.auto(m === 'watch');
  if (m === 'watch') { note = ''; begin(); }
  pace(); readout();
}
const speeds = [[1, 'Full speed between moves'], [0.5, 'Half speed between moves'], [0.25, 'Quarter speed between moves']];
if (!speeds.some(x => x[0] === think)) speeds.push([think, think + ' of full speed between moves']);
for (const [v, label] of speeds) { const o = document.createElement('option'); o.value = v; o.textContent = label; $('think').appendChild(o); }
$('think').value = String(think);
$('think').addEventListener('change', () => { think = +$('think').value; pace(); });

head('walk', 'Move');
holds('walk', 'Forward', ['W'], 1, 'forward 1');
holds('walk', 'Run', ['LeftShift', 'W'], 1.5, 'sprint 1.5');
holds('walk', 'Back', ['S'], 1, 'back 1');
holds('walk', 'Step left', ['A'], 0.6, 'left 0.6');
holds('walk', 'Step right', ['D'], 0.6, 'right 0.6');
says('walk', 'Crouch', 'crouch');
says('walk', 'Climb', 'climb');
says('walk', 'Wait 1 second', 'wait 1');
says('walk', 'Stop the line', 'clear');
head('look', 'Look');
for (const n of [90, 30, 10, 3]) says('look', 'Left ' + n, 'turn left ' + n);
gap('look');
for (const n of [3, 10, 30, 90]) says('look', 'Right ' + n, 'turn right ' + n);
gap('look');
for (const n of [10, 3]) says('look', 'Up ' + n, 'look up ' + n);
for (const n of [3, 10]) says('look', 'Down ' + n, 'look down ' + n);
head('hands', 'Hands');
holds('hands', 'Fire or swing', ['M1'], 0.12, 'fire');
says('hands', 'Aim', 'aim');
says('hands', 'Stop aiming', 'aim off');
holds('hands', 'Use (E)', ['E'], 0.12, 'use');
says('hands', 'Shove', 'shove');
for (let i = 1; i <= 4; i++) says('hands', 'Hand ' + i, 'hand ' + i);
says('hands', 'Torch', 'torch');
says('hands', 'Bandage', 'bandage');
says('hands', 'Hold breath', 'breath 3');
says('hands', 'Drop', 'drop');
$('say').addEventListener('submit', async e => {
  e.preventDefault();
  const text = box.value, wrong = await send(text);
  box.classList.toggle('wrong', !!wrong);
  if (!wrong && box.value === text) box.value = '';
});

// Keyboard, mouse, fingers ----------------------------------------------------------------------------------------------
const CODES = { ShiftLeft: 'LeftShift', ShiftRight: 'LeftShift', ControlLeft: 'LeftControl', Space: 'Space', Tab: 'Tab', Digit1: 'One', Digit2: 'Two', Digit3: 'Three', Digit4: 'Four' };
const ARROWS = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };
const code = e => CODES[e.code] || (/^Key[WASDEQFCXTRGVP]$/.test(e.code) ? e.code.slice(3) : null);
let onPicture = false; // the last thing touched was the picture: Tab and Space are the game's then
addEventListener('focusin', () => { onPicture = false; });
const typing = e => /^(INPUT|SELECT)$/.test(e.target.tagName) || (!onPicture && (e.code === 'Tab' || (/^(BUTTON|SUMMARY)$/.test(e.target.tagName) && /^(Space|Enter)$/.test(e.code))));
addEventListener('keydown', e => {
  if (typing(e) || e.metaKey || e.altKey) return;
  const a = ARROWS[e.code], k = code(e);
  if (!a && !k) return;
  e.preventDefault();
  if (a) look(a[0] * 4 / COUNT, a[1] * 4 / COUNT);
  else if (!e.repeat) press(k, true);
});
addEventListener('keyup', e => { const k = code(e); if (k) release(k); });
addEventListener('blur', () => { for (const k of [...down.keys()]) release(k); });
let finger = null;
screen.addEventListener('pointerdown', e => {
  document.activeElement?.blur?.();
  onPicture = true;
  if (document.pointerLockElement === screen) { press(e.button === 2 ? 'M2' : 'M1', true); return; }
  if (e.pointerType === 'mouse' && mode === 'play') { try { screen.requestPointerLock()?.catch?.(() => {}); } catch { /* drags instead */ } }
  begin();
  finger = { id: e.pointerId, x: e.clientX, y: e.clientY };
  screen.setPointerCapture(e.pointerId);
});
screen.addEventListener('pointermove', e => {
  if (document.pointerLockElement === screen) { look(e.movementX, e.movementY); return; }
  if (!finger || finger.id !== e.pointerId || (finger.x === e.clientX && finger.y === e.clientY)) return;
  const k = 2.2 * 960 / screen.clientWidth;
  look((e.clientX - finger.x) * k, (e.clientY - finger.y) * k);
  finger.x = e.clientX; finger.y = e.clientY;
});
const lift = e => { if (document.pointerLockElement === screen) release(e.button === 2 ? 'M2' : 'M1'); finger = null; };
screen.addEventListener('pointerup', lift); screen.addEventListener('pointercancel', lift);
screen.addEventListener('contextmenu', e => e.preventDefault());

// What it says -----------------------------------------------------------------------------------------------------------
function event(words, at = t) {
  const li = document.createElement('li');
  li.textContent = clock(at) + '  ' + words;
  $('events').prepend(li);
  while ($('events').children.length > 60) $('events').lastChild.remove();
}
function fault(text) {
  const m = /^([\d.]+) \[(\w+)\] (.*?)(?: \(x(\d+)\))?$/s.exec(text) || [0, t, 'game', text], where = { client: 'player side', server: 'server side', check: 'check', auto: 'test player' }[m[2]] || m[2];
  const key = m[2] + m[3];
  let li = broke.get(key);
  if (!li) {
    li = document.createElement('li'); broke.set(key, li); $('faults').prepend(li);
    event('Something broke: ' + m[3].slice(0, 90), +m[1]);
  }
  li.textContent = `${clock(+m[1])}  ${where}: ${m[3]}${m[4] ? ', ' + m[4] + ' times' : ''}`;
  count();
}
function count() { fix($('broken'), 'What broke: ' + broke.size); $('broken').className = broke.size ? 'some' : ''; }
const NAMES = { wendigo: 'Wendigo', fresh: 'Infected', resident: 'Infected (old)', goat: 'Goat' };
const DOING = { rise: 'coming up out of the ground', root: 'standing still', wander: 'wandering', curious: 'heard something', hunt: 'hunting you', attack: 'attacking', stagger: 'staggered', down: 'knocked down', dead: 'dead', search: 'looking for you' };
const wrap = d => ((d + 180) % 360 + 360) % 360 - 180;
function bearing(p) {
  const x = p[0] - cam[0], y = p[1] - cam[1], z = p[2] - cam[2], flat = Math.hypot(x, z), d = 180 / Math.PI;
  const side = wrap(Math.atan2(-x, -z) * d - info.yaw), tall = Math.atan2(y, flat) * d - info.pitch;
  return `${Math.abs(side).toFixed(0)} ${side > 0 ? 'left' : 'right'}, ${Math.abs(tall).toFixed(0)} ${tall > 0 ? 'up' : 'down'}`;
}
const alive = () => clock((wasAlive ? t : died) - born) + (wasAlive ? '' : ', dead') + (best ? `, best ${clock(best)}` : '');
let toldAt = 0;
// the numbers, for whoever has them open
function tell() {
  toldAt = performance.now();
  hud.clock(alive());
  if (!info || !$('numbers').open) return;
  const facts = {
    Health: Math.max(0, info.hp) + (info.down ? ', down' : info.alive ? '' : ', dead'), Alive: alive(), Place: info.place, Hand: info.hand + (info.gun ? ` (${info.gun})` : ''),
    'Gun in hand': /rifle|gun|revolver/i.test(info.hand || '') ? `${info.live} loaded, ${info.spare} spare${info.jam > 0 ? ', jammed' : ''}` : 'none', Bag: list(info.bag).join(', '), Reach: (info.sees || 'nothing').toLowerCase(), Goal: info.goal || '', Night: `day ${info.day}, ${clock(info.hour * 60)}`,
  };
  const dl = $('facts');
  if (!dl.children.length) for (const k of Object.keys(facts)) { const a = document.createElement('dt'), b = document.createElement('dd'); a.textContent = k; b.id = 'f-' + k; dl.append(a, b); }
  for (const [k, v] of Object.entries(facts)) fix($('f-' + k), v);
  const near = list(info.herd).slice(0, 6).map(w => {
    let r = null, close = 14;
    for (const x of rigs) { const p = x.bones.Pelvis || x.bones.Chest; if (!p || x.kind.startsWith('arms') || x.kind.startsWith('you')) continue; const d = Math.hypot(p[0] - w.x, p[2] - w.z); if (d < close) { close = d; r = x; } }
    const top = r && (r.bones.Head || r.bones.Chest), leg = r && r.bones.CalfL;
    return `${NAMES[w.kind] || w.kind}: ${w.far} studs, ${DOING[w.state] || w.state}, health ${w.hp}.` + (top && w.state !== 'dead' ? ` Head ${bearing(top)}.` + (leg ? ` Legs ${bearing(leg)}.` : '') : ` ${bearing([w.x, w.y + 3, w.z])}.`);
  });
  const ul = $('near'), want = near.length ? near : ['Nothing'];
  while (ul.children.length > want.length) ul.lastChild.remove();
  while (ul.children.length < want.length) ul.appendChild(document.createElement('li'));
  want.forEach((x, i) => fix(ul.children[i], x));
}
$('numbers').addEventListener('toggle', tell);

// the map from above: map.js draws it, if it's there
let drawMap = null, map = null;
function chart() {
  if (!drawMap || !map) return;
  $('map').hidden = false;
  try { drawMap($('map'), map); } catch (e) { drawMap = null; $('map').hidden = true; event('The map would not draw: ' + e.message); }
}
import('./map.js').then(m => { drawMap = m.drawMap; chart(); }).catch(() => {});

const NOISE = /^[\d.]+ (frame|cost|memory|mem|sizes?)\b/;
function onFrame(f) {
  t = f.t; cam = f.cam; rigs = list(f.rigs);
  view.apply(f); dirty = true;
  if (f.hud) hud.show(f.hud);
  if (f.info) {
    info = f.info;
    if (wasAlive && !info.alive) { died = t; best = Math.max(best, t - born); event(`Died after ${Math.round(t - born)} seconds`); wasAlive = false; tell(); }
    if (!wasAlive && info.alive) { born = t; event('Up again'); wasAlive = true; tell(); }
    const p = info.pilot;
    if (p) {
      pilot = p;
      if (p.text !== undefined) stands = p.text;
      if (p.map) { map = p.map; chart(); }
      if (p.ended) { ended = p.ended; event(`Line ${ended.n}, "${ended.line}": ` + (ended.why ? `stopped after ${ended.took} s, ${ended.why}` : `done in ${ended.took} s`)); }
      readout();
    }
    if (performance.now() - toldAt > 200) tell();
  }
  for (const x of list(f.faults)) fault(x);
  for (const x of list(f.said)) if (!NOISE.test(x) && !/ up again$/.test(x)) { const m = /^([\d.]+) (.*)$/s.exec(x); event(m ? m[2] : x, m ? +m[1] : t); }
  if (waiting.length) { const due = waiting.filter(w => w[0] <= t + 1e-6); if (due.length) { waiting = waiting.filter(w => w[0] > t + 1e-6); for (const w of due) w[1](); } }
}

// Drawing ----------------------------------------------------------------------------------------------------------------
let shown = 0, since = performance.now();
function fit() {
  const r = screen.getBoundingClientRect(), k = Math.min(1.5, devicePixelRatio || 1), h = Math.min(720, Math.round(r.height * k));
  view?.resize(Math.round(h * 16 / 9), h);
  hud.fit(r.width, r.height);
  dirty = true;
}
new ResizeObserver(fit).observe(screen);
function paint(at) {
  if (view?.animate()) shown++;
  if (at - since > 1000) {
    if (view && $('numbers').open) fix($('speed'), `${Math.round(shown * 1000 / (at - since))} pictures a second, ${view.stats.w} by ${view.stats.h}`);
    shown = 0; since = at;
  }
  requestAnimationFrame(paint);
}
requestAnimationFrame(paint);

// If the live game can't run here, the button for the test player shows the last night that was recorded ------------------
async function recording() {
  const mine = ++turnNo;
  failed = 'A recording of the test player, not live'; readout();
  hud.cover('Fetching a recording', 0.5);
  try {
    const got = await fetch(new URL('data/replay-house.json.gz', import.meta.url));
    const bytes = new Uint8Array(await got.arrayBuffer());
    const text = bytes[0] === 0x1f ? await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).text() : new TextDecoder().decode(bytes);
    const { frames, step = 2 } = JSON.parse(text);
    if (mine !== turnNo) return;
    hud.cover('');
    hud.words(failed);
    let i = 0, at = performance.now();
    (function go() {
      if (mine !== turnNo) return;
      onFrame(i ? frames[i] : { ...frames[0], gone: [...view.parts.keys()] });
      i = (i + 1) % frames.length;
      if (!i) { born = 0; wasAlive = true; }
      at = Math.max(at + step * 1000 / 30, performance.now());
      setTimeout(go, at - performance.now());
    })();
  } catch (e) { hud.cover('There is no recording either: ' + e.message, 1); }
}

// A new round: nothing of the last one is left but the best time, and the clock waits again -------------------------------
async function start() {
  const mine = ++turnNo;
  game?.close(); game = null; info = null; going = false; pacing = 0;
  down.clear(); waiting = [];
  t = born = died = 0; wasAlive = true;
  pilot = { n: 0, busy: false, doing: '', left: 0 }; ended = null; stands = note = failed = loading = next = ''; map = null; $('map').hidden = true;
  broke = new Map(); $('faults').textContent = $('events').textContent = $('facts').textContent = $('near').textContent = ''; count();
  setMode('play');
  hud.clock(''); hud.cover('Starting…'); readout();
  try {
    if (!view) { view = await createView(canvas, { ground: new URL('data/', import.meta.url).href }); view.quality(params.get('q') || 'medium'); fit(); }
    else view.apply({ t: 0, gone: [...view.parts.keys()], rigs: [], lights: [] });
    const g = await createGame({
      scene, view: BIG, auto: false, worker: params.get('worker') !== 'no', onLine: x => { console.log(x); },
      onFrame: f => { if (mine === turnNo) onFrame(f); },
      onStatus: s => {
        if (mine !== turnNo) return;
        if (!s.error) { hud.cover(loading = s.text, s.done); readout(); } else if (game) { failed = 'It stopped: ' + s.text; event(failed); readout(); }
      },
    });
    if (mine !== turnNo) { g.close(); return; }
    game = g;
    hud.cover('');
    event(scenes.find(s => s.id === scene).title, 0);
    tell();
    if (mode === 'watch') setMode('watch'); // (its button was pressed while this loaded)
    readout();
    if (next) { const line = next, wrong = await send(line); if (wrong && !box.value) { box.value = line; box.classList.add('wrong'); } }
  } catch (e) {
    console.error(e);
    if (mine !== turnNo) return;
    failed = 'The live game would not start here (' + e.message + '). "Watch the test player" shows a recording';
    hud.cover(failed, 1); readout();
  }
}
start();
