import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, appendFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { Chess } from 'chess.js';
import { UciEngine } from './lib/uci-engine.mjs';
import { prepare } from '../src/gato4-core.js';
import * as gato from '../src/gato4.js';

const root = 'docs/gato4-calibration';
const openings = JSON.parse(readFileSync(root + '/openings.json'));
const opponents = JSON.parse(readFileSync(root + '/references.json'));
const [bin, side, folder = root + '/raw'] = process.argv.slice(2);
const shard = Number(side);
if (![0, 1].includes(shard) || !bin) throw Error('Pass the directory of UCI opponents, then 0 or 1');
const hash = (f) => createHash('sha256').update(readFileSync(f)).digest('hex');
mkdirSync(folder, { recursive: true });
const hashes = Object.fromEntries(opponents.map((o) => [o.file, hash(resolve(bin, o.file))]));
const metadata = {
  node: process.version,
  engine: hash('src/gato4.wasm'),
  hashes,
  book: hash(root + '/openings.json'),
};
const manifest = folder + '/manifest-' + shard + '.json';
if (existsSync(manifest)) {
  if (readFileSync(manifest, 'utf8').trim() !== JSON.stringify(metadata)) throw Error('Changed inputs');
} else writeFileSync(manifest, JSON.stringify(metadata) + '\n', { flag: 'wx' });
await prepare();
const path = folder + '/games-' + shard + '.jsonl';
const done = new Set(
  existsSync(path)
    ? readFileSync(path, 'utf8')
        .trim()
        .split('\n')
        .filter(Boolean)
        .map((x) => JSON.parse(x).id)
    : [],
);
for (let pair = shard; pair < openings.length; pair += 2) {
  for (const color of pair % 4 < 2 ? ['w', 'b'] : ['b', 'w']) {
    const id = 2 * pair + Number(color === 'b');
    if (done.has(id)) continue;
    const ref = opponents[pair % opponents.length];
    const engine = new UciEngine(resolve(bin, ref.file), { timeoutMs: 10000 });
    const game = new Chess(),
      moves = [...openings[pair].moves],
      times = [];
    for (const m of moves) game.move(m);
    const row = { id, pair, color, opponent: ref.file, moves, times };
    try {
      gato.newGame();
      await engine.init();
      if (engine.name !== ref.id) throw Error('Unexpected identity ' + engine.name);
      await engine.configure({ Hash: 16, ...ref.options });
      engine.send('ucinewgame');
      await engine.ready();
      while (!game.isGameOver()) {
        const us = game.turn() === color;
        const start = performance.now();
        const r = us
          ? await gato.chooseMove(game, null, { mode: 'search', budgetMs: 150, maxNodes: 1000000 })
          : await engine.chooseMove(moves, { movetime: 150 });
        times.push(Math.round(performance.now() - start));
        game.move(r.move);
        moves.push(r.move);
      }
      row.result = game.isCheckmate() ? (game.turn() === 'w' ? '0-1' : '1-0') : '1/2-1/2';
      appendFileSync(path, JSON.stringify(row) + '\n');
      console.log(new Date().toISOString(), id, color, ref.file, row.result, moves.length);
    } catch (err) {
      appendFileSync(
        folder + '/failures-' + shard + '.jsonl',
        JSON.stringify({ ...row, error: String(err), stderr: engine.stderr }) + '\n',
      );
      throw err;
    } finally {
      await engine.close();
    }
  }
}
