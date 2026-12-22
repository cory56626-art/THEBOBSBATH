# Independent Gato 4 measurement

Freeze the deployed Gato 4 Search engine at aeb240f (same tree as
612e451). Play **1,000 games** on two CPU lanes, 100 opening pairs per
opponent. Each pair uses the same position and reversed colors. Alternate
the first color by lane. Draws count half. No resignation, score-based
adjudication, or ply limit. Use chess.js terminal rules. Record failures
separately, address the cause, and preserve completed games on resume.

Use 150 ms per move, a single thread each and 16 MiB of hash for UCI
opponents. Gato retains its production one-million-node safety cap.
Each game starts a new opponent process and a fresh Gato search instance.
Save actual decision times and all UCI moves. No external books, pondering
or tablebases during play.

Sample 500 distinct positions from the public domain
[lichess opening catalogue](https://github.com/lichess-org/chess-openings/tree/48a8c0e733facfdc9a3723fe882e51ec28014074)
in deterministic hash order, taking 8–14 plies and excluding checks
and terminal positions. Allocate opponents by index modulo five.

Use the single-CPU CCRL Blitz values as transcribed in the
[Engine Programming list](https://github.com/EngineProgramming/engine-list/blob/e48b281cb78d757d974e1eeb5e84024d4b1aef9e/README.md)
and [Blunder's published table](https://github.com/deanmchris/blunder/blob/7144218cc116396921e9dcdf2c13ce77cf43dd62/README.md).
The sources are historical secondary references. This is a local
performance estimate. Different clocks, architectures and versions of
the rating pool can shift it. No claim to an official list entry.

Fit the logistic Elo score equation across all five opponents. Resample
whole pairs within opponent at least 10,000 times for a 95% percentile
interval, treating the reference values as fixed. Show scores and
performance by opponent, and repeat the fit omitting each opponent
in turn. Report cross-opponent variation separately from sampling error.
