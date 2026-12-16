// Input: lichess-org/chess-openings, CC0, 48a8c0e733facfdc9a3723fe882e51ec28014074.
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { Chess } from 'chess.js';
const hash = (x) =>
  createHash('sha256')
    .update('gato4-open-v1/' + x)
    .digest('hex');
const candidates = new Map();
for (const letter of 'abcde') {
  const lines = readFileSync(process.argv[2] + '/' + letter + '.tsv', 'utf8')
    .trim()
    .split('\n')
    .slice(1);
  for (const line of lines) {
    const [eco, , pgn] = line.trim().split('\t');
    const moves = pgn.replace(/\d+\. /g, '').split(/\s+/);
    if (moves.length < 8) continue;
    const prefix = moves.slice(0, Math.min(14, moves.length - (moves.length % 2))).join(' ');
    if (!candidates.has(prefix)) candidates.set(prefix, { eco, prefix, key: hash(prefix) });
  }
}
const seen = new Set(),
  openings = [];
for (const { eco, prefix } of [...candidates.values()].sort((a, b) => a.key.localeCompare(b.key))) {
  const g = new Chess();
  const moves = prefix.split(' ').map((s) => g.move(s).lan);
  const position = g.fen().split(' ').slice(0, 4).join(' ');
  if (seen.has(position) || g.isGameOver() || g.isCheck()) continue;
  seen.add(position);
  openings.push({ eco, moves });
  if (openings.length === 500) break;
}
if (openings.length !== 500) throw Error('Incomplete opening sample');
writeFileSync('docs/gato4-calibration/openings.json', JSON.stringify(openings) + '\n');
