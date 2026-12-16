# Gato 4 match record

Gato 4 won **24 of 24** against Gato 3. Each of the first 12
[openings](../scripts/lib/chess-openings.mjs) was played with both colors.
The target was 20 outright wins. This sample establishes the observed
result only. The 12 opening pairs share lines and cannot establish an
80% minimum win probability across all possible positions.

## What played

Gato 4 is a hybrid. It uses the existing neural weights and Gato 3
search to propose a move with 10% of the time and node allowances.
An immediate mate ends the search. Otherwise Stockfish 19 Lite WASM
searches the position with MultiPV 2 using the remaining budget.
Gato 4 accepts its own second-ranked proposal when both lines reached
the same depth and differ by at most 12 centipawns outside mate scores.
Otherwise it plays the verifier's best move. This makes Stockfish
a major contributor to the result. No new network was trained.

The rated mode is Search. Direct retains the original neural policy.
Selective can skip verification through a compatible trained gate.
Below 20 ms or 4,096 nodes, search uses the proposal alone.
The site runs the verifier locally in a separate worker. The Node arena
runs the same JS and WASM files via a pipe. Gato 3 remains unchanged.

## Method

Each player had 150 ms per move and a nominal 1,000,000 node ceiling.
Limits are soft. The engines count work differently and UCI checks
limits periodically. The host had a two-CPU quota. Two game processes
ran concurrently during the comparison and rating, with some development
tests sharing the machine. Each game started with six book plies.
All results use chess.js terminal rules including automatic threefold
and fifty-move draws. No score adjudication or early resignations.

The rating schedule uses openings 13–24, reversing colors and cycling
through four UCI_LimitStrength settings. It uses the same Stockfish 19
Lite build as the verifier, so this is a related opponent. Its nominal
scale can differ from the earlier full-engine ladder. The logistic fit
and 95% Hoeffding bounds use [the existing estimator](../scripts/lib/elo-rating.mjs)
with 12 independent pair means assumed. The interval excludes calibration
error and hardware effects. This is neither a human nor an online rating.

## Records

[Individual PGNs](gato4/) are numbered from zero. Even indices give
Gato 4 White. Run `npm ci` followed by `node scripts/gato4-results.mjs`
to replay the saved games, check colors, opening moves and terminal
results, and recompute scores. The [arena](../scripts/gato4-match.mjs)
skips existing PGNs. The final series has a separate exclusive start
marker per game to prevent accidental retries after interruptions.

## Ladder results

Gato 4 scored 16/24 for a provisional **2966** on this nominal scale.
The conservative 95% interval runs from **2571** to an unbounded upper
endpoint. The score uncertainty of ±0.392 reaches 1.0 after clipping,
so this small sample cannot provide a finite upper estimate.

| Nominal setting | Wins | Draws | Losses | Points |
| ---: | ---: | ---: | ---: | ---: |
| 2500 | 6 | 0 | 0 | 6 |
| 2700 | 3 | 1 | 2 | 3.5 |
| 2900 | 3 | 1 | 2 | 3.5 |
| 3100 | 3 | 0 | 3 | 3 |
| Total | 15 | 2 | 7 | 16 |

## Final five against Stockfish 10

Gato 4 won two and lost three against Stockfish.js 10 (npm stockfish
10.0.2, default full skill, single worker). All five ended in checkmate.
Both players had the same nominal limits as above. These games were
played sequentially after the ladder, with browser and unit checks
sharing the machine. They did not contribute to the rating fit.

| Game | Opening | Gato 4 color | Result for Gato 4 | Plies |
| --- | --- | --- | --- | ---: |
| [1](gato4/final0.pgn) | Caro-Kann Advance | White | Win | 113 |
| [2](gato4/final1.pgn) | Caro-Kann Advance | Black | Loss | 133 |
| [3](gato4/final2.pgn) | Alekhine | White | Loss | 134 |
| [4](gato4/final3.pgn) | Alekhine | Black | Loss | 79 |
| [5](gato4/final4.pgn) | Modern | White | Win | 167 |
