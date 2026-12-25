// Marrow County, running. See ../FORMAT.md for what a frame is.
//   const game = await createGame({ scene: 'house', onFrame, onStatus, onLine, view: [w, h] })
//   game.play(1); game.key('W', true); ...
// It comes back once the game's ready and its first frame has been handed over. Nothing moves till play() or step().
export const scenes = [
  { id: 'house', title: 'The farmhouse, at night, and a Wendigo outside' },
  { id: 'road', title: 'The start of the game: the road, at dusk' },
];

export async function createGame({ scene = 'house', onFrame = () => {}, onStatus = () => {}, onLine = () => {}, view, touch = false, auto = true, worker = true } = {}) {
  let tell, stop = () => {}, closed = false;
  const steps = new Map();
  let nextStep = 0, ready, broke;
  const open = new Promise((a, b) => { ready = a; broke = b; });
  function hear(m) {
    if (closed) return;
    if (m.kind === 'frame') {
      try { onFrame(m.frame); } finally { tell({ kind: 'got', seq: m.seq }); }
    } else if (m.kind === 'status') {
      onStatus(m.status);
      if (m.status.error) broke(new Error(m.status.text));
    } else if (m.kind === 'line') onLine(m.line);
    else if (m.kind === 'ready') ready(m.words);
    else if (m.kind === 'heard') { steps.get(m.id)?.(m.wrong); steps.delete(m.id); }
    else if (m.kind === 'stepped') { steps.get(m.id)?.(); steps.delete(m.id); }
  }
  // in the page itself, where a worker can't be had
  async function here() {
    const { createLoop } = await import('./loop.js');
    const take = createLoop(m => queueMicrotask(() => hear(m)), import.meta.url);
    tell = take;
    stop = () => take({ kind: 'close' });
  }
  async function there() {
    const w = new Worker(new URL('./worker.js', import.meta.url), { type: 'module' });
    await new Promise((good, bad) => {
      const late = setTimeout(() => bad(new Error('the worker never answered')), 15000);
      w.onerror = e => { clearTimeout(late); bad(new Error(e.message || 'no worker')); };
      w.onmessage = e => { if (e.data.kind === 'here') { clearTimeout(late); good(); } };
    }).catch(e => { w.terminate(); throw e; });
    w.onmessage = e => hear(e.data);
    w.onerror = e => hear({ kind: 'status', status: { text: e.message || 'the worker stopped', done: 1, error: true } });
    tell = m => w.postMessage(m);
    stop = () => w.terminate();
  }
  if (worker && typeof Worker === 'function') { try { await there(); } catch (e) { onLine('no worker here (' + e.message + '): running in the page'); await here(); } } else await here();

  const options = { uis: touch ? { TouchEnabled: true, KeyboardEnabled: false, MouseEnabled: false } : { TouchEnabled: false, KeyboardEnabled: true, MouseEnabled: true } };
  if (view) { options.w = Math.round(view[0]); options.h = Math.round(view[1]); }
  tell({ kind: 'open', scene, options, auto });
  const words = await open;
  return {
    scenes,
    words, // every word a line of moves can start with, "back, breath, climb, ..."
    step: (n = 1) => new Promise(done => { const id = ++nextStep; steps.set(id, done); tell({ kind: 'step', n, id }); }),
    // how fast time goes with no line of moves running; one that's running goes at its own rate
    play: (speed = 1) => tell({ kind: 'play', speed }),
    pause: () => tell({ kind: 'play', speed: 0 }),
    key: (code, down) => tell({ kind: 'key', code, down: !!down }),
    mouse: (dx, dy) => tell({ kind: 'mouse', dx, dy }),
    button: (n, down) => tell({ kind: 'button', n, down: !!down }),
    touch: (what, id, x, y) => tell({ kind: 'touch', what, id, x, y }),
    tap: label => tell({ kind: 'tap', label }),
    // a line of moves in words. Comes back at once with '' or what's wrong with it; info.pilot.ended says when it's over
    say: (text, rate = 1) => new Promise(done => { const id = ++nextStep; steps.set(id, done); tell({ kind: 'say', text, rate, id }); }),
    auto: on => tell({ kind: 'auto', on: !!on }),
    close: () => { closed = true; stop(); for (const f of steps.values()) f('it was closed'); steps.clear(); },
  };
}
