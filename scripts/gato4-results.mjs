import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { Chess } from 'chess.js';
import { getOpenings } from './lib/chess-openings.mjs';
import { estimateRating, aiScore } from './lib/elo-rating.mjs';

const totals = [0, 1].map(() => ({ nodes: 0, depth: 0, ms: 0, n: 0 }));
const games = [];
const openings = getOpenings('gato3x120').slice(0, 24);
for (const [pair, opening] of openings.entries()) {
  for (const seat of ['w', 'b']) {
    const file = new URL('../docs/gato4/' + pair + '-' + seat + '.pgn', import.meta.url);
    const game = new Chess();
    game.loadPgn(readFileSync(file, 'utf8'));
    const { White, Black, Result } = game.getHeaders();
    assert.deepEqual([White, Black], seat === 'w' ? ['Gato 4', 'Gato 3'] : ['Gato 3', 'Gato 4']);
    assert.deepEqual(game.history().slice(0, opening.moves.length), opening.moves);
    assert(game.isGameOver());
    const winner = game.isCheckmate() ? (game.turn() === 'w' ? 'b' : 'w') : null;
    assert.equal(Result, winner === 'w' ? '1-0' : winner === 'b' ? '0-1' : '1/2-1/2');
    games.push({
      result: Result,
      winner,
      pair,
      round: 1,
      elo: 2334,
      whiteEngine: seat === 'w' ? 'intuition' : 'g3',
      blackEngine: seat === 'b' ? 'intuition' : 'g3',
    });
    const stats = JSON.parse(readFileSync(new URL(file.href + '.json'), 'utf8'));
    assert.equal(stats[0].n + stats[1].n, game.history().length - opening.moves.length);
    for (const [i, row] of stats.entries()) {
      for (const key of Object.keys(totals[i])) totals[i][key] += row[key];
    }
  }
}
const scores = games.map((game) => aiScore(game));
function outcomes(sample) {
  const [wins, draws, losses] = [1, 0.5, 0].map((x) => sample.filter((score) => score === x).length);
  return { wins, draws, losses, winRate: wins / sample.length };
}
const selection = outcomes(scores.slice(0, 24));
const { points, pointEstimate, interval } = estimateRating(games, { plannedGames: 48 });
const meanWork = totals.map(({ n, nodes, depth, ms }) => ({
  moves: n,
  nodes: Math.round(nodes / n),
  depth: +(depth / n).toFixed(2),
  ms: +(ms / n).toFixed(2),
}));
console.log(
  JSON.stringify(
    {
      games: games.length,
      selection,
      passed: selection.wins >= 20,
      additional: outcomes(scores.slice(24)),
      combined: outcomes(scores),
      points,
      reference: 2334,
      pointEstimate,
      interval,
      gato4: meanWork[0],
      gato3: meanWork[1],
    },
    null,
    2,
  ),
);
