import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { Chess } from 'chess.js';
import { createModelFromBytes } from '../model/index.js';
import { getOpenings } from './lib/chess-openings.mjs';
import * as g3 from '../src/engine.js';
import * as g4 from '../src/gato4.js';

const model = createModelFromBytes(
  JSON.parse(readFileSync('model/capsule.json')),
  readFileSync('model/weights.bin'),
);
function engine(old = false) {
  const proc = spawn(
    process.execPath,
    [old ? 'node_modules/sf10/src/stockfish.js' : 'node_modules/stockfish/bin/stockfish-19-lite-single.js'],
    { stdio: ['pipe', 'pipe', 'inherit'] },
  );
  const port = { postMessage: (line) => proc.stdin.write(line + '\n') };
  createInterface({ input: proc.stdout }).on('line', (data) => port.onmessage?.({ data }));
  proc.on('exit', () => process.exit(1));
  return g4.uci(port);
}
const [stage, shard] = process.argv.slice(2);
const final = stage === 'final';
if (!['match', 'ladder', 'final'].includes(stage)) throw Error('unknown stage');
if (!final && !['0', '1'].includes(shard)) throw Error('Pass 0 for White or 1 for Black');
if (final) {
  for (const phase of ['match', 'ladder']) {
    for (let i = 0; i < 24; i++) {
      const game = new Chess();
      game.loadPgn(readFileSync('docs/gato4/' + phase + i + '.pgn', 'utf8'));
      if (!game.isGameOver()) throw Error('Incomplete qualification');
    }
  }
}
const openings = getOpenings('gato3x120');
const verifier = engine(),
  opponent = stage === 'match' ? null : engine(final);
for (let i = 0; i < (final ? 5 : 24); i++) {
  if (!final && i % 2 !== Number(shard)) continue;
  const file = 'docs/gato4/' + stage + i + '.pgn';
  if (existsSync(file)) continue;
  const elo = [2500, 2700, 2900, 3100][Math.floor(i / 2) % 4];
  const name = final ? 'Stockfish 10' : opponent ? 'SF19 Lite ' + elo : 'Gato 3';
  const opening = openings[(final ? 24 : opponent ? 12 : 0) + Math.floor(i / 2)];
  const chess = new Chess();
  const white = i % 2 === 0;
  chess.header(
    'White',
    white ? 'Gato 4' : name,
    'Black',
    white ? name : 'Gato 4',
    'Opening',
    opening.name,
    'Round',
    String(i + 1),
  );
  for (const m of opening.moves) chess.move(m);
  await verifier.init({ MultiPV: 2 });
  if (opponent) {
    const identity = await opponent.init(final ? {} : { UCI_LimitStrength: true, UCI_Elo: elo });
    console.log(identity);
    if (final && !identity?.startsWith('id name Stockfish.js 10 ')) throw Error('Unexpected final opponent');
  }
  const options = { mode: 'search', budgetMs: 150, maxNodes: 1000000, verifier };
  if (final) writeFileSync(file + '.started', '', { flag: 'wx' });
  while (!chess.isGameOver()) {
    const ours = (chess.turn() === 'w') === white;
    const move = ours
      ? (await g4.chooseMove(chess, model, options)).move
      : opponent
        ? (await opponent.search(chess, 150, 1000000)).best
        : (await g3.chooseMove(chess, model, options)).move;
    chess.move(move);
  }
  const result = chess.isCheckmate() ? (chess.turn() === 'w' ? '0-1' : '1-0') : '1/2-1/2';
  chess.header('Result', result);
  writeFileSync(file, chess.pgn() + '\n', { flag: 'wx' });
  console.log(file, result, chess.history().length);
}
process.exit(0);
