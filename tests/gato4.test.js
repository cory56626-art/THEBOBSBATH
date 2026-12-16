import test from 'node:test';
import assert from 'node:assert/strict';
import { Chess } from 'chess.js';
import { makeCore, prepare } from '../src/gato4-core.js';
import { chooseMove, newGame } from '../src/gato4.js';

test('the independent Gato 4 binary imports only its clock check', async () => {
  const module = await prepare();
  assert.deepEqual(WebAssembly.Module.imports(module), [{ module: 'env', name: 'expired', kind: 'function' }]);
});
test('Gato 4 generates legal move trees including castling, promotion, en passant and pins', async () => {
  const engine = makeCore(await prepare());
  for (const [fen, depth, expected] of [
    ['rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1', 4, 197281],
    ['r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1', 3, 97862],
    ['8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', 4, 43238],
    ['r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1', 3, 9467],
    ['rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8', 3, 62379],
  ])
    assert.equal(engine.perft(fen, depth), expected);
});
test('Search requires no neural model, respects its node cap and leaves history intact', async () => {
  const game = new Chess();
  for (const m of ['e4', 'c5', 'Nf3', 'd6', 'd4', 'cxd4', 'Nxd4', 'Nf6']) game.move(m);
  const before = game.pgn();
  newGame();
  const result = await chooseMove(game, null, { mode: 'search', maxNodes: 25000, budgetMs: 10000 });
  assert.equal(result.nodes, 25000);
  assert.equal(result.inferenceCalls, 0);
  assert(result.depth >= 3);
  assert(result.qNodes > 0);
  assert.equal(game.pgn(), before);
  assert.equal(result.move, result.pv[0]);
  for (const m of result.pv) assert(game.move(m));
});
test('Gato 4 handles rule draws, promotion, forced mate and aborts', async () => {
  const game = new Chess(),
    opts = { mode: 'search', maxNodes: 15000, budgetMs: 5000 };
  for (const m of ['Nf3', 'Nf6', 'Ng1', 'Ng8', 'Nf3', 'Nf6', 'Ng1', 'Ng8']) game.move(m);
  assert.equal((await chooseMove(game, null, opts)).move, null);
  const mate = await chooseMove(new Chess('k7/8/1QK5/8/8/8/8/8 w - - 0 1'), null, opts);
  assert.equal(mate.move, 'b6b7');
  assert.equal(mate.proven, true);
  const promo = await chooseMove(new Chess('8/P7/8/8/8/3K4/8/7k w - - 0 1'), null, opts);
  assert.equal(promo.move, 'a7a8q');
  await assert.rejects(chooseMove(game, null, { ...opts, signal: AbortSignal.abort() }), { name: 'AbortError' });
});
