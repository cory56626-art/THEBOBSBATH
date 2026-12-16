import { ratingForScore } from './elo-rating.mjs';

// A row is an engine with one score in [0,2] per reversed opening pair.
// Require a balanced schedule so every opponent gets the same weight.
export function ratePairs(rows, { samples = 20000, seed = 271828 } = {}) {
  const n = rows[0]?.scores.length;
  if (
    !n ||
    rows.length < 2 ||
    !Number.isInteger(samples) ||
    samples < 1000 ||
    rows.some(
      (r) =>
        !Number.isFinite(r.elo) ||
        r.scores.length !== n ||
        !r.scores.every((x) => Number.isInteger(2 * x) && x >= 0 && x <= 2),
    )
  )
    throw Error('Invalid paired schedule');
  const sum = (xs) => xs.reduce((s, x) => s + x, 0);
  const fit = (rs) =>
    ratingForScore(
      sum(rs.map((r) => sum(r.scores))) / (2 * n * rs.length),
      rs.map((r) => r.elo),
    );
  const endpoint = (x) => (Number.isFinite(x) ? Math.round(x) : null);
  const estimate = fit(rows);
  const opponents = rows.map((r) => r.elo);
  let state = seed >>> 0;
  function index() {
    state ^= state << 13;
    state ^= state >>> 17;
    state ^= state << 5;
    return Math.floor(((state >>> 0) * n) / 4294967296);
  }
  // On this balanced schedule each fit is determined by total points.
  const cache = new Map();
  const distribution = [];
  for (let i = 0; i < samples; i++) {
    let score = 0;
    for (const row of rows) for (let j = 0; j < n; j++) score += row.scores[index()];
    if (!cache.has(score)) cache.set(score, ratingForScore(score / (2 * n * rows.length), opponents));
    distribution.push(cache.get(score));
  }
  distribution.sort((a, b) => a - b);
  const byOpponent = rows.map((row) => ({
    name: row.name,
    elo: row.elo,
    points: sum(row.scores),
    games: 2 * n,
    performance: endpoint(fit([row])),
    without: endpoint(fit(rows.filter((r) => r !== row))),
  }));
  return {
    games: 2 * n * rows.length,
    points: sum(byOpponent.map((r) => r.points)),
    estimate: endpoint(estimate),
    lower: endpoint(distribution[Math.floor(0.025 * samples)]),
    upper: endpoint(distribution[Math.ceil(0.975 * samples) - 1]),
    samples,
    seed,
    byOpponent,
  };
}
