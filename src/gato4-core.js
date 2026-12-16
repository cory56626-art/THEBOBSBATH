import { GATO3_WEIGHTS } from './gato3-weights.js';

const file = new URL('./gato4.wasm', import.meta.url);
async function load() {
  if (file.protocol === 'file:') {
    const { readFile } = await import('node:fs/promises');
    return WebAssembly.compile(await readFile(file));
  }
  return WebAssembly.compileStreaming(fetch(file));
}
let ready;
export function prepare() {
  return (ready ??= load());
}
const letters = ' pnbrqk';
const square = (s) => s.charCodeAt(0) - 97 + 8 * (Number(s[1]) - 1);
const name = (s) => String.fromCharCode(97 + (s & 7)) + ((s >> 3) + 1);
const unpack = (m) => name(m & 63) + name((m >> 6) & 63) + (m >> 12 ? letters[m >> 12] : '');
const pack = (m) => square(m.from) + 64 * square(m.to) + 4096 * (m.promotion ? letters.indexOf(m.promotion) : 0);

export function makeCore(module) {
  let end = Infinity;
  const api = new WebAssembly.Instance(module, { env: { expired: () => Number(performance.now() >= end) } })
    .exports;
  const array = (ptr, size) => new Int32Array(api.memory.buffer, ptr, size);
  array(api.parameters(), 488).set(GATO3_WEIGHTS.mg.map((x, i) => x + 65536 * GATO3_WEIGHTS.eg[i]));
  const reductions = array(api.lmr(), 4096);
  for (let d = 1; d < 64; d++)
    for (let i = 1; i < 64; i++) reductions[d * 64 + i] = Math.floor(0.55 + (Math.log(d) * Math.log(i)) / 2.15);
  api.init();
  function position(fen) {
    const [pieces, side, rights, target, clock] = fen.split(' ');
    const castle = [...'KQkq'].reduce((bits, x, i) => bits + (rights.includes(x) ? 1 << i : 0), 0);
    api.start(+(side === 'b'), castle, target === '-' ? 64 : square(target), +clock);
    let index = 0;
    for (const ch of pieces.replaceAll('/', '')) {
      if (+ch) index += +ch;
      else api.put(letters.indexOf(ch.toLowerCase()) + (ch === ch.toLowerCase() ? 8 : 0), 56 ^ index++);
    }
  }
  return {
    perft(fen, depth) {
      position(fen);
      return api.perft(depth);
    },
    evaluate(fen) {
      position(fen);
      return api.staticEval();
    },
    search(game, deadline, limit) {
      const undone = [];
      try {
        for (let i = 0, n = Number(game.fen().split(' ')[4]); i < n; i++) {
          const move = game.undo();
          if (!move) break;
          undone.push(move);
        }
        position(game.fen());
      } finally {
        for (const m of undone.reverse()) {
          game.move(m);
          api.play(pack(m));
        }
      }
      end = deadline;
      const buf = array(api.think(limit), 110);
      const [depth, scoreCp, count, nodes, qNodes] = buf;
      const pv = Array.from(buf.slice(5, 5 + count), unpack);
      return { depth, scoreCp, nodes, qNodes, pv, move: pv[0] };
    },
  };
}
