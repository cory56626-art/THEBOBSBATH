import test from 'node:test';
import assert from 'node:assert/strict';
import { Chess } from 'chess.js';
import { selectMove, uci } from '../src/gato4.js';

test('Gato 4 resolves close calls with its proposal only at equal depth', () => {
  const lines = new Map([
    [1, { depth: 9, cp: 30, pv: ['e2e4'] }],
    [2, { depth: 9, cp: 18, pv: ['d2d4'] }],
  ]);
  const pick = () => selectMove('d2d4', 'e2e4', lines);
  assert.equal(pick(), 'd2d4');
  lines.get(2).cp--;
  assert.equal(pick(), 'e2e4');
  lines.get(2).cp = 25;
  lines.get(2).depth--;
  assert.equal(pick(), 'e2e4');
  lines.get(2).depth++;
  lines.get(1).cp = lines.get(2).cp = 30000;
  assert.equal(pick(), 'e2e4');
  assert.equal(selectMove('d2d4', 'c2c4', new Map()), 'c2c4');
});

test('UCI transport keeps game history and both lines', async () => {
  const commands = [];
  const port = {
    postMessage(command) {
      commands.push(command);
      if (command.startsWith('go ')) {
        for (const data of [
          'info depth 9 seldepth 12 multipv 1 score cp 30 nodes 900 nps 10000 time 90 pv e2e4 e7e5',
          'info depth 9 seldepth 12 multipv 2 score cp 19 nodes 900 nps 10000 time 90 pv d2d4 d7d5',
          'bestmove e2e4 ponder e7e5',
        ])
          port.onmessage({ data });
      }
    },
  };
  const game = new Chess();
  for (const move of ['Nf3', 'Nf6', 'Ng1', 'Ng8']) game.move(move);
  const { best, variations, work } = await uci(port).search(game, 100, 5000);
  assert.equal(commands[0], 'position fen ' + new Chess().fen() + ' moves g1f3 g8f6 f3g1 f6g8');
  assert.equal(commands[1], 'go movetime 100 nodes 5000');
  assert.equal(work, 900);
  assert.equal(best, 'e2e4');
  assert.equal(selectMove('d2d4', best, variations), 'd2d4');
});
