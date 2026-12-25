// Keeps the game's time against the clock on the wall, a thirtieth of a second at a time, and answers what the page asks.
// The same thing whether it's in a worker or, where there can't be one, in the page itself. `send(message)` goes to the page.
import { openGame } from './core.js';

const STEP = 1000 / 30;
const now = () => performance.now();
// how things stand before anything's moved, and every word a line can start with
const FIRST = `local P = (...).session.pilot
  for _, w in P.watchers do pcall(w, P) end
  P.ticks = 29 P:after()
  local all = {}
  for w in P.verbs do table.insert(all, w) end
  table.sort(all)
  return table.concat(all, ", ")`;

export function createLoop(send, home) {
  const read = async path => {
    const r = await fetch(new URL('../' + path, home));
    if (!r.ok) throw new Error('could not fetch ' + path + ' (' + r.status + ')');
    return new Uint8Array(await r.arrayBuffer());
  };
  // a breath between bits of work, so messages (and the page, if it's the page this is in) get a turn
  const channel = new MessageChannel();
  let waiting = [];
  channel.port1.onmessage = () => { const w = waiting; waiting = []; for (const f of w) f(); };
  const rest = () => new Promise(f => { waiting.push(f); channel.port2.postMessage(0); });

  let game = null, speed = 0, // how fast time's going now
    base = 0, rate = 1, // how fast it goes with no line of moves running, and while one is
    due = 0, last = 0, timer = null, away = 0, counted = 0, closed = false;
  let sinceHud = 99, spent = 0, spentOn = 0, clock = 0;
  const queue = [];

  function frame() {
    // what's on the screen is dear to write down, and nobody reads faster than this
    const f = game.take(++sinceHud >= 3);
    if (f.hud) sinceHud = 0;
    f.ms = spentOn ? spent / spentOn : 0;
    away++;
    send({ kind: 'frame', frame: f, seq: ++counted });
  }
  function steps(n) {
    const a = now();
    const over = game.tick(n);
    spent = spent * 0.95 + (now() - a);
    spentOn = spentOn * 0.95 + n;
    return over;
  }
  function turn() {
    timer = null;
    if (closed || !game || !speed) return;
    const t = now();
    due += (t - last) * speed / STEP;
    last = t;
    if (due > 4) due = 4; // it can't keep up: go slow, don't jump
    const n = Math.floor(due);
    if (n > 0) {
      due -= n;
      try {
        // a line of moves ended: whatever time does between them, it does from this very tick
        if (steps(n)) { speed = base; due = 0; sinceHud = 99; frame(); if (!speed) return; }
        else if (away < 3) frame(); // (a page that's still busy with the last few gets this one with the next)
      } catch (e) { fail(e); return; }
    }
    timer = setTimeout(turn, Math.max(0, (1 - due) * STEP / speed - 1));
  }
  // from now on time goes this fast. What was owed at the old speed still is; `soon`: the next tick's now
  function pace(to, soon) {
    const t = now();
    due = speed ? due + (t - last) * speed / STEP : 0;
    if (soon && due < 1) due = 1;
    last = t; speed = to;
    clearTimeout(timer); timer = null;
    if (speed) turn();
  }
  function fail(e) { speed = 0; send({ kind: 'status', status: { text: String(e && e.message || e), done: 1, error: true } }); }

  async function open(m) {
    try {
      const g = await openGame({ scene: m.scene, read, rest, options: m.options, onStatus: status => send({ kind: 'status', status }), onLine: line => send({ kind: 'line', line }) });
      if (closed) return;
      game = g;
      game.auto(m.auto !== false);
      let words = '';
      try { words = g.m.call(g.m.run(FIRST, '=first'), g.boot)[0]; } catch (e) { send({ kind: 'line', line: 'FAULT ' + (e && e.message || e) }); }
      frame();
      send({ kind: 'ready', words });
      for (const q of queue.splice(0)) take(q);
    } catch (e) { fail(e); }
  }
  function take(m) {
    if (m.kind === 'open') { open(m); return; }
    if (m.kind === 'close') { closed = true; speed = 0; clearTimeout(timer); return; }
    if (m.kind === 'got') { away = Math.max(0, away - 1); return; }
    if (!game) { queue.push(m); return; }
    try {
      switch (m.kind) {
        // how fast time goes with no line running (a line that is running keeps its own); 0 stops everything
        case 'play': base = Math.min(8, Math.max(0, +m.speed || 0)); pace(base && game.busy() ? rate : base); break;
        // a line of moves, in words: time goes at `rate` till the line's over, then as play() said again
        case 'say': {
          let wrong;
          try { wrong = game.say(m.text); } catch (e) { wrong = 'that went wrong: ' + (e && e.message || e); }
          send({ kind: 'heard', id: m.id, wrong });
          if (wrong) break;
          rate = Math.min(8, +m.rate || 1);
          if (game.busy()) pace(rate, true); else pace(base); // ("clear" leaves nothing running)
          break;
        }
        case 'step': { speed = 0; const n = Math.max(1, m.n | 0); steps(n); sinceHud = 99; frame(); send({ kind: 'stepped', id: m.id }); break; }
        case 'key': game.key(m.code, m.down); sinceHud = 99; break;
        case 'mouse': game.mouse(m.dx, m.dy); break;
        case 'button': game.button(m.n, m.down); break;
        case 'touch': game.touch(m.what, m.id, m.x, m.y); break;
        case 'tap': game.tap(m.label); break;
        case 'auto': game.auto(m.on); break;
      }
    } catch (e) { send({ kind: 'line', line: 'FAULT ' + (e && e.message || e) }); }
  }
  return take;
}
