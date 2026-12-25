// The page: the game's picture, what it's telling you, and the buttons. run/ is the game, view/ draws it.
import { createGame, scenes } from './run/game.js';
import { createView } from './view/view.js';
import { createHud } from './hud.js';

const $ = id => document.getElementById(id);
const list = x => Array.isArray(x) ? x : Object.values(x || {});
const params = new URLSearchParams(location.search);
const COUNT = 0.0026 * 180 / Math.PI; // degrees the view turns for one count of the mouse
const BIG = [1280, 720];
const canvas = $('view'), screen = $('screen'), hud = createHud($('hud'));

let view, game, info = null, cam = null, t = 0, dirty = false, turnNo = 0;
let scene = scenes.some(s => s.id === params.get('scene')) ? params.get('scene') : 'house';
let mode = ['watch', 'play', 'step'].includes(params.get('mode')) ? params.get('mode') : 'watch';
let speed = 1, crawl = true, aiming = false, busy = 0, helping = false, now = '';
let born = 0, best = 0, wasAlive = true, broke = new Map();
const down = new Map(); // keys and buttons held, and since when
let waiting = [];

// Time -------------------------------------------------------------------------------------------------------------------
function pace() {
  if (!game) return;
  const going = mode !== 'step' || busy > 0 || down.size > 0;
  game.play(going ? speed : crawl ? 0.04 : 0);
  badge();
}
function badge() {
  const b = $('badge');
  let words = '';
  if (now) words = now;
  else if (mode === 'watch') words = info && info.auto && info.doing ? 'Test player: ' + info.doing : '';
  else if (mode === 'step' && !busy && !down.size) words = crawl ? 'Waiting for a move. Time is crawling' : 'Waiting for a move. Time is stopped';
  b.hidden = !words;
  if (b.textContent !== words) b.textContent = words;
}
const until = at => new Promise(done => waiting.push([at, done]));
const pass = secs => until(t + secs);

// Hands ------------------------------------------------------------------------------------------------------------------
function press(k, on) {
  if (!game) return;
  if (on) { if (down.has(k)) return; down.set(k, t); } else if (!down.delete(k)) return;
  if (k === 'M1' || k === 'M2') game.button(k === 'M1' ? 1 : 2, on); else game.key(k, on);
  pace();
}
// never so short that the game doesn't notice
async function release(k, least = 0.12) {
  const since = down.get(k);
  if (since === undefined) return;
  if (t < since + least) await until(since + least);
  press(k, false);
}
const wrap = d => ((d + 180) % 360 + 360) % 360 - 180;
async function turn(left, up) {
  if (!info) return;
  const yaw = info.yaw + left, pitch = Math.max(-78, Math.min(76, info.pitch + up));
  for (let i = 0; i < 24; i++) {
    const a = wrap(yaw - info.yaw), b = pitch - info.pitch;
    if (Math.hypot(a, b) < 0.15) break;
    const k = i < 2 ? 0.45 : 0.75;
    game.mouse(-a * k / COUNT, -b * k / COUNT);
    await pass(0.13);
  }
}
async function hold(keys, secs) {
  for (const k of keys) press(k, true);
  await pass(secs);
  for (const k of keys) press(k, false);
}
async function aim(on) {
  aiming = on === undefined ? !aiming : on;
  press('M2', aiming);
  $('aim')?.classList.toggle('on', aiming);
  await pass(aiming ? 0.5 : 0.2);
}

// One move after another, each by its name --------------------------------------------------------------------------------
let line = Promise.resolve();
function act(name, f, settle = 0.3) {
  const mine = turnNo;
  line = line.then(async () => {
    if (mine !== turnNo || !game) return;
    busy++; now = name; pace();
    try { await f(); if (mode === 'step' && settle) await pass(settle); } finally { busy--; now = ''; if (mine === turnNo) pace(); }
  }).catch(e => event('That move went wrong: ' + e.message));
  return line;
}
const KEYS = { use: 'E', open: 'E', take: 'E', torch: 'F', light: 'F', shove: 'V', drop: 'G', breath: 'Q', mend: 'R', heal: 'R', watch: 'T', crouch: 'C', climb: 'Space', jump: 'Space', creep: 'X' };
const SLOT = ['One', 'Two', 'Three', 'Four'];
function one(text) {
  const w = text.trim().toLowerCase().replace(/°|degrees?|seconds?|secs?/g, ' ').split(/\s+/).filter(Boolean);
  if (!w.length) return true;
  const n = w.map(Number).find(x => !Number.isNaN(x)), has = x => w.includes(x), say = w.join(' ');
  const by = n ?? 15, secs = Math.min(20, n ?? 1);
  if (has('turn') || (has('look') && (has('left') || has('right')))) act('Turning ' + (has('right') ? 'right ' : 'left ') + by, () => turn(has('right') ? -by : by, 0));
  else if (has('up') || has('down')) act('Looking ' + (has('up') ? 'up ' : 'down ') + by, () => turn(0, has('up') ? by : -by));
  else if (has('forward') || has('walk') || w[0] === 'w') act('Walking', () => hold(['W'], secs));
  else if (has('run')) act('Running', () => hold(['LeftShift', 'W'], secs));
  else if (has('back')) act('Backing away', () => hold(['S'], secs));
  else if (w[0] === 'left') act('Stepping left', () => hold(['A'], secs));
  else if (w[0] === 'right') act('Stepping right', () => hold(['D'], secs));
  else if (has('aim')) act(has('off') ? 'Lowering the gun' : 'Aiming', () => aim(!has('off')), 0.1);
  else if (has('fire') || has('shoot') || has('swing') || has('load') || has('click') || has('hit')) act(has('load') ? 'Loading' : 'Using what\'s in hand', () => hold(['M1'], n ?? 0.12), has('load') ? 1 : 0.5);
  else if (has('wait')) act('Waiting', () => pass(secs), 0);
  else if (has('hand') || has('slot')) act('Hand ' + (n || 1), () => hold([SLOT[(n || 1) - 1] || 'One'], 0.12), 0.7);
  else if (has('player') || has('auto')) act('Test player has the controls', () => help(Math.min(60, n ?? 10)), 0);
  else {
    const k = w.find(x => KEYS[x]);
    if (!k) { event(`I don't know the move "${say}"`); return false; }
    act(k[0].toUpperCase() + k.slice(1), () => hold([KEYS[k]], n ?? 0.12), 0.5);
  }
  return true;
}
async function help(secs) {
  if (mode === 'watch') return;
  helping = true;
  game.auto(true);
  await pass(secs);
  if (mode !== 'watch') game.auto(false);
  helping = false;
}

// Buttons ----------------------------------------------------------------------------------------------------------------
function button(row, label, f, more = {}) {
  const b = document.createElement('button');
  b.type = 'button'; b.textContent = label;
  if (more.id) b.id = more.id;
  if (more.title) b.title = more.title;
  // held down for as long as it's held, and never for less than a moment
  if (more.keys) {
    let on = false;
    b.addEventListener('pointerdown', e => { if (!game || e.button) return; on = true; b.setPointerCapture(e.pointerId); for (const k of more.keys) press(k, true); });
    const off = () => { if (!on) return; on = false; for (const k of more.keys) release(k, more.least).then(() => mode === 'step' && act('', () => pass(0.2), 0)); };
    b.addEventListener('pointerup', off); b.addEventListener('pointercancel', off);
    b.addEventListener('contextmenu', e => e.preventDefault());
    b.addEventListener('click', e => { if (e.detail === 0) act(label, () => hold(more.keys, more.least)); }); // from the keyboard
  } else b.addEventListener('click', f);
  $(row).appendChild(b);
  return b;
}
function head(row, words) { const s = document.createElement('span'); s.textContent = words; $(row).appendChild(s); }
const gap = row => { const s = document.createElement('i'); s.className = 'gap'; $(row).appendChild(s); };
const MODES = [['watch', 'Watch the test player'], ['play', 'Play it myself'], ['step', 'One move at a time']];
function setMode(m) {
  mode = m;
  for (const [id] of MODES) $('mode-' + id).classList.toggle('on', id === m);
  if (game && !helping) game.auto(m === 'watch');
  pace();
}
head('modes', 'Mode');
for (const [id, label] of MODES) button('modes', label, () => setMode(id), { id: 'mode-' + id });
gap('modes');
const rates = [[1, 'Full speed'], [0.5, 'Half speed'], [0.25, 'Slow']].map(([v, label]) => [v, button('modes', label, () => { speed = v; for (const [x, b] of rates) b.classList.toggle('on', x === v); pace(); })]);
rates[0][1].classList.add('on');
const crawler = button('modes', 'Crawl between moves', () => { crawl = !crawl; crawler.classList.toggle('on', crawl); pace(); });
crawler.classList.add('on');
gap('modes');
button('modes', 'Start again', () => start());

head('walk', 'Move');
button('walk', 'Forward', 0, { keys: ['W'], least: 1 });
button('walk', 'Run', 0, { keys: ['LeftShift', 'W'], least: 1.5 });
button('walk', 'Back', 0, { keys: ['S'], least: 1 });
button('walk', 'Step left', 0, { keys: ['A'], least: 0.6 });
button('walk', 'Step right', 0, { keys: ['D'], least: 0.6 });
button('walk', 'Crouch', () => one('crouch'));
button('walk', 'Climb', () => one('climb'));
button('walk', 'Wait 1 second', () => one('wait 1'));
button('walk', 'Test player for 10 seconds', () => one('player 10'));
head('look', 'Look');
for (const n of [90, 30, 10, 3, 1]) button('look', 'Left ' + n, () => one('turn left ' + n));
gap('look');
for (const n of [1, 3, 10, 30, 90]) button('look', 'Right ' + n, () => one('turn right ' + n));
gap('look');
for (const n of [10, 3, 1]) button('look', 'Up ' + n, () => one('look up ' + n));
for (const n of [1, 3, 10]) button('look', 'Down ' + n, () => one('look down ' + n));
head('hands', 'Hands');
button('hands', 'Fire or swing', 0, { keys: ['M1'], least: 0.12 });
button('hands', 'Aim', () => act(aiming ? 'Lowering the gun' : 'Aiming', () => aim(), 0.1), { id: 'aim' });
button('hands', 'Use (E)', 0, { keys: ['E'], least: 0.12 });
button('hands', 'Shove', () => one('shove'));
for (let i = 1; i <= 4; i++) button('hands', 'Hand ' + i, () => one('hand ' + i));
button('hands', 'Torch', () => one('torch'));
button('hands', 'Bandage', () => one('mend'));
button('hands', 'Hold breath', () => one('breath 3'));
button('hands', 'Drop', () => one('drop'));
$('say').addEventListener('submit', e => {
  e.preventDefault();
  const box = $('moves');
  for (const x of box.value.split(/[,;\n]|\bthen\b/)) if (!one(x)) break;
  box.value = '';
});

// Keyboard, mouse, fingers ----------------------------------------------------------------------------------------------
const CODES = { ShiftLeft: 'LeftShift', ShiftRight: 'LeftShift', ControlLeft: 'LeftControl', Space: 'Space', Tab: 'Tab', Digit1: 'One', Digit2: 'Two', Digit3: 'Three', Digit4: 'Four' };
const ARROWS = { ArrowLeft: 'turn left 5', ArrowRight: 'turn right 5', ArrowUp: 'look up 5', ArrowDown: 'look down 5' };
const code = e => CODES[e.code] || (/^Key[WASDEQFCXTRGVP]$/.test(e.code) ? e.code.slice(3) : null);
const typing = e => e.target instanceof HTMLInputElement || (e.target instanceof HTMLButtonElement && ['Tab', 'Space', 'Enter'].includes(e.code));
addEventListener('keydown', e => {
  if (typing(e) || e.metaKey || e.altKey || (e.code === 'Tab' && document.activeElement !== screen)) return;
  if (ARROWS[e.code]) { e.preventDefault(); if (!e.repeat || !busy) one(ARROWS[e.code]); return; }
  const k = code(e);
  if (!k) return;
  e.preventDefault();
  if (!e.repeat) press(k, true);
});
addEventListener('keyup', e => { const k = code(e); if (k) release(k); });
addEventListener('blur', () => { for (const k of [...down.keys()]) if (k !== 'M2' || !aiming) release(k); });
let finger = null;
screen.addEventListener('pointerdown', e => {
  screen.focus({ preventScroll: true });
  if (document.pointerLockElement === screen) { press(e.button === 2 ? 'M2' : 'M1', true); return; }
  if (e.pointerType === 'mouse' && mode === 'play') { try { screen.requestPointerLock()?.catch?.(() => {}); } catch { /* drags instead */ } }
  finger = { id: e.pointerId, x: e.clientX, y: e.clientY };
  screen.setPointerCapture(e.pointerId);
});
screen.addEventListener('pointermove', e => {
  if (!game) return;
  if (document.pointerLockElement === screen) { game.mouse(e.movementX, e.movementY); return; }
  if (!finger || finger.id !== e.pointerId) return;
  const k = 2.2 * 960 / screen.clientWidth;
  game.mouse((finger.x - e.clientX) * -k, (finger.y - e.clientY) * -k);
  finger.x = e.clientX; finger.y = e.clientY;
});
const lift = e => { if (document.pointerLockElement === screen) release(e.button === 2 ? 'M2' : 'M1'); finger = null; };
screen.addEventListener('pointerup', lift); screen.addEventListener('pointercancel', lift);
screen.addEventListener('contextmenu', e => e.preventDefault());

// What it says -----------------------------------------------------------------------------------------------------------
const clock = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
function event(words, at = t) {
  const li = document.createElement('li');
  li.textContent = clock(at) + '  ' + words;
  $('events').prepend(li);
  while ($('events').children.length > 60) $('events').lastChild.remove();
}
const fix = (el, words) => { if (el.textContent !== words) el.textContent = words; };
function fault(text) {
  const m = /^([\d.]+) \[(\w+)\] (.*?)(?: \(x(\d+)\))?$/s.exec(text) || [0, t, 'game', text], where = { client: 'player side', server: 'server side', check: 'check', auto: 'test player' }[m[2]] || m[2];
  const key = m[2] + m[3];
  let li = broke.get(key);
  if (!li) {
    if (!broke.size) $('faults').textContent = '';
    li = document.createElement('li'); li.className = 'bad'; broke.set(key, li); $('faults').prepend(li);
    event('Something broke: ' + m[3].slice(0, 90), +m[1]);
  }
  li.textContent = `${clock(+m[1])}  ${where}: ${m[3]}${m[4] ? ', ' + m[4] + ' times' : ''}`;
  fix($('broken'), String(broke.size)); $('broken').className = broke.size ? 'some' : '';
}
const NAMES = { wendigo: 'Wendigo', fresh: 'Infected', resident: 'Infected (old)', goat: 'Goat' };
const DOING = { rise: 'coming up out of the ground', root: 'standing still', wander: 'wandering', curious: 'heard something', hunt: 'hunting you', attack: 'attacking', stagger: 'staggered', down: 'knocked down', dead: 'dead', search: 'looking for you' };
function bearing(p) {
  const x = p[0] - cam[0], y = p[1] - cam[1], z = p[2] - cam[2], flat = Math.hypot(x, z), d = 180 / Math.PI;
  const side = wrap(Math.atan2(-x, -z) * d - info.yaw), tall = Math.atan2(y, flat) * d - info.pitch;
  return `${Math.abs(side).toFixed(0)} ${side > 0 ? 'left' : 'right'}, ${Math.abs(tall).toFixed(0)} ${tall > 0 ? 'up' : 'down'}`;
}
let toldAt = 0, rigs = [];
function tell() {
  toldAt = performance.now();
  $('hp').textContent = 'Health ' + Math.max(0, info.hp) + (info.down ? ', down' : info.alive ? '' : ', dead');
  $('hpbar').style.width = Math.max(0, info.hp) + '%';
  $('hpbar').style.background = info.hp > 50 ? '#6f9e56' : info.hp > 25 ? '#c98b3c' : '#b8412f';
  const facts = {
    Time: clock(t - born) + ' alive' + (best ? `, best ${clock(best)}` : ''), Place: info.place, Hand: info.hand + (info.gun ? ` (${info.gun})` : ''),
    Rifle: `${info.live} in it, ${info.spare} spare${info.jam > 0 ? ', jammed' : ''}`, Bag: list(info.bag).join(', '), Reach: (info.sees || 'nothing').toLowerCase(), Goal: info.goal || '', Night: `day ${info.day}, ${clock(info.hour * 60)}`,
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
  badge();
}
const NOISE = /^[\d.]+ (frame|cost|memory|mem|sizes?)\b/;
function onFrame(f) {
  t = f.t; cam = f.cam; rigs = list(f.rigs);
  view.apply(f); dirty = true;
  if (f.hud) hud.show(f.hud);
  if (f.info) {
    info = f.info;
    const alive = info.alive;
    if (wasAlive && !alive) { best = Math.max(best, t - born); event(`Died after ${Math.round(t - born)} seconds`); }
    if (!wasAlive && alive) { born = t; event('Up again'); if (aiming) { aiming = false; press('M2', false); $('aim').classList.remove('on'); } }
    wasAlive = alive;
    if (performance.now() - toldAt > 140) tell();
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
  if (dirty && view) { dirty = false; view.draw(); shown++; }
  if (at - since > 1000) {
    if (view) fix($('speed'), `${Math.round(shown * 1000 / (at - since))} pictures a second, ${view.stats.w} by ${view.stats.h}`);
    shown = 0; since = at;
    if (info) tell();
  }
  requestAnimationFrame(paint);
}
requestAnimationFrame(paint);

function cover(words, k) { $('cover').style.display = words ? 'flex' : 'none'; if (words) { fix($('covertext'), words); $('bar').style.width = Math.round((k || 0) * 100) + '%'; } }

// If the live game can't run here, the last night that was recorded -------------------------------------------------------
async function recording(why) {
  event('The live game would not start here (' + why + '). This is a recording');
  cover('Fetching a recording', 0.5);
  const got = await fetch(new URL('data/replay-house.json.gz', import.meta.url));
  const bytes = new Uint8Array(await got.arrayBuffer());
  const text = bytes[0] === 0x1f ? await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).text() : new TextDecoder().decode(bytes);
  const { frames, step = 2 } = JSON.parse(text);
  cover('');
  const mine = turnNo;
  let i = 0, next = performance.now();
  (function go() {
    if (mine !== turnNo) return;
    const f = i ? frames[i] : { ...frames[0], gone: [...view.parts.keys()] };
    onFrame(f);
    now = 'A recording, not live'; badge();
    i = (i + 1) % frames.length;
    if (!i) { born = 0; wasAlive = true; }
    next = Math.max(next + step * 1000 / 30 / speed, performance.now());
    setTimeout(go, next - performance.now());
  })();
}

async function start() {
  const mine = ++turnNo;
  game?.close(); game = null; info = null; busy = 0; now = ''; aiming = false; helping = false; down.clear(); line = Promise.resolve();
  for (const w of waiting.splice(0)) w[1]();
  $('aim')?.classList.remove('on');
  t = born = 0; wasAlive = true;
  broke = new Map(); $('faults').innerHTML = '<li>Nothing so far</li>'; fix($('broken'), '0'); $('broken').className = '';
  cover('Starting…', 0);
  try {
    if (!view) { view = await createView(canvas, { ground: new URL('data/', import.meta.url).href }); view.quality(params.get('q') || 'medium'); fit(); }
    else view.apply({ t: 0, gone: [...view.parts.keys()], rigs: [], lights: [] });
    const g = await createGame({ scene, view: BIG, auto: mode === 'watch', worker: params.get('worker') !== 'no', onFrame: f => { if (mine === turnNo) onFrame(f); }, onStatus: s => { if (mine === turnNo && !(s.error && game)) cover(s.text, s.done); else if (s.error) event('It stopped: ' + s.text); }, onLine: x => { console.log(x); } });
    if (mine !== turnNo) { g.close(); return; }
    game = g;
    cover('');
    event(scenes.find(s => s.id === scene).title, 0);
    pace();
  } catch (e) {
    console.error(e);
    if (mine !== turnNo) return;
    try { await recording(e.message); } catch (x) { cover('It would not start: ' + e.message, 1); }
  }
}
setMode(mode);
start();
