import { Chess } from 'chess.js';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { ratePairs } from './lib/paired-rating.mjs';

const root = 'docs/gato4-calibration';
const read = (file) => readFileSync(root + '/' + file, 'utf8');
const hash = (data) => createHash('sha256').update(data).digest('hex');
const refs = JSON.parse(read('references.json'));
const rows = refs.map((ref) => ({
  name: ref.file,
  elo: ref.elo,
  scores: [],
  times: [],
  outcomes: [0, 0, 0],
}));
const book = JSON.parse(read('openings.json'));
const games = new Map();
const manifest = JSON.parse(read('raw/manifest-0.json'));
assert.deepEqual(manifest, JSON.parse(read('raw/manifest-1.json')));
assert.equal(hash(readFileSync('src/gato4.wasm')), manifest.engine);
assert.equal(hash(read('openings.json')), manifest.book);
assert.equal(book.length, 500);
for (let lane = 0; lane < 2; lane++) {
  for (const line of read('raw/games-' + lane + '.jsonl')
    .trim()
    .split('\n')) {
    const entry = JSON.parse(line);
    assert(!games.has(entry.id), 'Duplicate game ID');
    assert.equal(entry.pair % 2, lane);
    games.set(entry.id, entry);
  }
}
assert.equal(games.size, 1000, 'Incomplete match');
const gatoTimes = [],
  pgn = [],
  seen = new Set();
for (let pair = 0; pair < book.length; pair++) {
  const opening = book[pair],
    row = rows[pair % rows.length];
  let points = 0;
  for (let side = 0; side < 2; side++) {
    const id = 2 * pair + side;
    const g = games.get(id),
      game = new Chess();
    assert.equal(g.pair, pair);
    assert.equal(g.color, side ? 'b' : 'w');
    assert.equal(g.opponent, row.name);
    assert.deepEqual(g.moves.slice(0, opening.moves.length), opening.moves);
    assert.equal(g.times.length, g.moves.length - opening.moves.length);
    for (const [i, m] of g.moves.entries()) {
      if (i === opening.moves.length && !side) {
        const key = game.fen().split(' ').slice(0, 4).join(' ');
        assert(!seen.has(key), 'Repeated opening position');
        seen.add(key);
      }
      if (i >= opening.moves.length) {
        const ms = g.times[i - opening.moves.length];
        assert(Number.isSafeInteger(ms) && ms >= 0);
        (game.turn() === g.color ? gatoTimes : row.times).push(ms);
      }
      assert(!game.isGameOver(), 'Play continued after game end');
      assert.equal(game.move(m).lan, m);
    }
    assert(game.isGameOver());
    const result = game.isCheckmate() ? (game.turn() === 'w' ? '0-1' : '1-0') : '1/2-1/2';
    assert.equal(result, g.result);
    const score = game.isDraw() ? 0.5 : Number(game.turn() !== g.color);
    points += score;
    row.outcomes[2 - 2 * score]++;
    if (process.argv[2]) {
      game.header(
        'Event',
        'Gato 4 calibration',
        'Round',
        String(id + 1),
        'White',
        side ? g.opponent : 'Gato 4',
        'Black',
        side ? 'Gato 4' : g.opponent,
        'ECO',
        opening.eco,
        'Result',
        result,
      );
      pgn.push(game.pgn());
    }
  }
  row.scores.push(points);
}
const report = ratePairs(rows);
function timing(ms) {
  ms.sort((a, b) => a - b);
  return {
    count: ms.length,
    meanMs: +(ms.reduce((x, y) => x + y, 0) / ms.length).toFixed(1),
    medianMs: ms[Math.floor(ms.length / 2)],
    p95Ms: ms[Math.floor(0.95 * ms.length)],
    maxMs: ms.at(-1),
  };
}
report.gatoTime = timing(gatoTimes);
report.byOpponent.forEach((r, i) => {
  [r.wins, r.draws, r.losses] = rows[i].outcomes;
  r.timing = timing(rows[i].times);
});
if (process.argv[2]) writeFileSync(process.argv[2], pgn.join('\n\n') + '\n');
console.log(JSON.stringify(report, null, 2));
