import { readFileSync, existsSync } from 'node:fs';
import assert from 'node:assert/strict';
import { Chess } from 'chess.js';
import { estimateRating, aiScore } from './lib/elo-rating.mjs';
import { getOpenings } from './lib/chess-openings.mjs';

for (const stage of ['match', 'ladder', 'final']) {
  const games = [];
  const plannedGames = stage === 'final' ? 5 : 24;
  for (let i = 0; i < plannedGames; i++) {
    const file = 'docs/gato4/' + stage + i + '.pgn';
    if (!existsSync(file)) continue;
    const game = new Chess();
    game.loadPgn(readFileSync(file, 'utf8'));
    const { White, Black, Result } = game.getHeaders();
    const pair = Math.floor(i / 2),
      elo = 2500 + 200 * (pair % 4);
    const opponent = stage === 'match' ? 'Gato 3' : stage === 'ladder' ? 'SF19 Lite ' + elo : 'Stockfish 10';
    assert.deepEqual([White, Black], i % 2 ? [opponent, 'Gato 4'] : ['Gato 4', opponent]);
    const opening = getOpenings('gato3x120')[pair + { match: 0, ladder: 12, final: 24 }[stage]];
    assert.deepEqual(game.history().slice(0, opening.moves.length), opening.moves);
    assert(game.isGameOver());
    assert.equal(Result, game.isCheckmate() ? (game.turn() === 'w' ? '0-1' : '1-0') : '1/2-1/2');
    games.push({
      pair,
      round: 1,
      elo,
      result: Result,
      winner: Result === '1-0' ? 'w' : 'b',
      whiteEngine: i % 2 ? opponent : 'intuition',
      blackEngine: i % 2 ? 'intuition' : opponent,
    });
  }
  const scores = games.map((g) => aiScore(g));
  console.log(stage, 'W/D/L', ...[1, 0.5, 0].map((s) => scores.filter((x) => x === s).length));
  if (stage === 'ladder' && games.length === plannedGames) {
    const { pointEstimate, interval } = estimateRating(games, { plannedGames });
    console.log(pointEstimate, interval);
    for (const elo of [2500, 2700, 2900, 3100])
      console.log(
        elo,
        games.filter((g) => g.elo === elo).map((g) => aiScore(g)),
      );
  }
}
