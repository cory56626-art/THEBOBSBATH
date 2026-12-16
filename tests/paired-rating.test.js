import test from 'node:test';
import assert from 'node:assert/strict';
import { ratePairs } from '../scripts/lib/paired-rating.mjs';
const reference = (elo, scores) => ({ name: String(elo), elo, scores });
test('a symmetric, balanced ladder fits the midpoint', () => {
  const ratings = ratePairs([reference(2400, [1, 2, 1, 2]), reference(2800, [0, 1, 0, 1])]);
  assert.equal(ratings.estimate, 2600);
  assert.equal(ratings.games, 16);
  assert.equal(ratings.points, 8);
  assert(ratings.lower < 2600 && ratings.upper > 2600);
});
test('resampling preserves paired outcomes, including fixed pair means', () => {
  const ratings = ratePairs([reference(2400, [1, 1, 1]), reference(2600, [1, 1, 1])]);
  assert.deepEqual([ratings.lower, ratings.upper], [2500, 2500]);
  const sweep = ratePairs([reference(2400, [2, 2]), reference(2800, [2, 2])]);
  assert.equal(sweep.estimate, null);
  assert.equal(sweep.upper, null);
});
test('malformed scores and unbalanced allocations fail closed', () => {
  for (const scores of [[1], [2.1, 1], [0.25, 1], [3, 0]]) {
    assert.throws(() => ratePairs([reference(2400, scores), reference(2600, [1, 1])]));
  }
});
