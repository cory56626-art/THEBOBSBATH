# Gato 4 independent engine results

The first 24 games produced **23 wins, one draw and no losses** against
Gato 3. Gato 4 won all 12 games as White and 11 as Black. Its outright
win rate was **95.8%** in this match. The target was 80%. Fixed openings
and a small sample limit how broadly we can generalize.

## Rating

| Sample | Wins | Draws | Losses |
| --- | ---: | ---: | ---: |
| Selection | 23 | 1 | 0 |
| Additional openings | 24 | 0 | 0 |
| All games | 47 | 1 | 0 |

Gato 4 scored **47.5/48**. The logistic fit puts it about
**791 Elo above Gato 3**, or **3125** with the historical reference
held fixed. The conservative 95% sampling interval starts at **2492**.
Its upper endpoint is unbounded because the score interval reaches 100%.
A strong score against one weaker bot gives limited information about the
upper end of playing strength.

| Mean per move | Gato 4 | Gato 3 |
| --- | ---: | ---: |
| Completed depth | 11.34 | 7.53 |
| Nodes | 102,306 | 19,592 |
| Milliseconds | 136.31 | 148.42 |

## Engine and provenance

The rated Search path uses the project's [C engine](../native/gato4.c)
compiled to WebAssembly and the existing [Gato 3 evaluation weights](../src/gato3-weights.js)
trained on Gato 2 self-play. It requires no neural inference, opening book,
other chess engine or tablebase. It imports just a deadline check. The app
still uses chess.js for the game rules, and preserves the existing Direct
and Selective experiments and all three older opponents.

Each position stores 64-bit piece and color masks, an array of occupants,
a position key and an incremental score. The engine uses iterative deepening,
principal variation search, a transposition table, and history scores for
quiet moves, captures and replies. It varies depth for late moves and checks.
It estimates exchanges before pruning, searches captures at the horizon
and measures king pressure, loose pieces, pawn races and central control.

The development pilot on opening lines 41–46 scored 10 wins and 2 draws
before final evaluation changes. It is excluded from all results below.
The [comparison protocol](GATO4-PROTOCOL.md) and engine were frozen in
`828bfc5`. An extra rating sample was specified in `e9d438d` before its first game.

## Measurement

Both versions used Search at 150 ms per move and a maximum of 1,000,000
nodes. The arena ran one process per Gato 4 color on a two-CPU host.
Some development tests shared the machine, and the engines check time
at different intervals. Results are specific to this environment. Each
game began with six opening plies. No win, loss or draw was adjudicated by
an evaluation threshold. Chess.js determined terminal results, including
automatic repetition and fifty-move draws.

The first 12 openings were the selection test, with 20 wins required.
The next 12 form a separate rating sample. Both colors played every line.
Draws count for half a point in the rating and zero wins toward selection.
The [rating fit](../scripts/lib/elo-rating.mjs) inverts expected Elo score
across both samples. It treats Gato 3's previous estimate of 2334 as fixed.
The 95% Hoeffding interval assumes independent opening pairs. It omits
uncertainty in the reference bot's rating, opening selection, differences
between machines and the limits of predicting from one opponent.

## Verification

The [game files](gato4/) use zero-based opening numbers and the color
of Gato 4. Each PGN has a JSON file with Gato 4 then Gato 3 move totals.
After `npm ci`, run `node scripts/gato4-results.mjs` to replay every PGN,
check colors, opening lines, terminal outcomes and move totals, and
recalculate the statistics. Existing PGNs are never overwritten.

To reproduce the binary with the same compiler, use Python with
`ziglang==0.13.0` installed and run `sh native/build.sh`. SHA-256 of the
rated file is `095374f9ce7063654d61d969e580224fe8f42c57f920c71f25afc90e1933feb7`.
The normal site build uses the checked-in WASM file. Run `npm test` to
check the import list, perft totals, history preservation, promotions,
mates and exact node cap. To reproduce both colors in a new directory,
use the following commands from the repository root.

```sh
node scripts/gato4-match.mjs scratch/matches 0 24 w
node scripts/gato4-match.mjs scratch/matches 0 24 b
```
