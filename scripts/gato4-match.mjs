import { Chess } from 'chess.js';
import { readFileSync, writeFileSync, existsSync, mkdirSync } from 'node:fs';
import { getOpenings } from './lib/chess-openings.mjs';
import { createModelFromBytes } from '../model/index.js';
import * as g4 from '../src/gato4.js';
import * as g3 from '../src/engine.js';
import { prepare } from '../src/gato4-core.js';
const model = createModelFromBytes(
  JSON.parse(readFileSync('model/capsule.json')),
  readFileSync('model/weights.bin'),
);
await prepare();
const [out, first, last, seat] = process.argv.slice(2);
const openings = getOpenings('gato3x120');
mkdirSync(out, { recursive: true });
for (let i = +first; i < +last; i++) {
  const file = out + '/' + i + '-' + seat + '.pgn';
  if (existsSync(file)) continue;
  g4.newGame();
  const game = new Chess(),
    opening = openings[i];
  game.header(
    'White',
    seat === 'w' ? 'Gato 4' : 'Gato 3',
    'Black',
    seat === 'b' ? 'Gato 4' : 'Gato 3',
    'Opening',
    opening.name,
    'Round',
    String(i + 1),
  );
  for (const move of opening.moves) game.move(move);
  const stats = [
    { nodes: 0, depth: 0, ms: 0, n: 0 },
    { nodes: 0, depth: 0, ms: 0, n: 0 },
  ];
  while (!game.isGameOver()) {
    const id = Number(game.turn() !== seat),
      engine = id ? g3 : g4;
    const decision = await engine.chooseMove(game, model, { mode: 'search', budgetMs: 150, maxNodes: 1000000 });
    const s = stats[id];
    s.nodes += decision.nodes;
    s.depth += decision.depth;
    s.ms += decision.elapsedMs;
    s.n++;
    game.move(decision.move);
  }
  const result = game.isCheckmate() ? (game.turn() === 'w' ? '0-1' : '1-0') : '1/2-1/2';
  game.header('Result', result);
  writeFileSync(file, game.pgn() + '\n', { flag: 'wx' });
  writeFileSync(file + '.json', JSON.stringify(stats) + '\n');
  console.log(
    i,
    seat,
    result,
    game.history().length,
    stats.map((s) => Math.round((10 * s.depth) / s.n) / 10),
  );
}
