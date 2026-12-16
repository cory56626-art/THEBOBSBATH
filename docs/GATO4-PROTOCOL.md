# Gato 4 independent engine comparison

Freeze the C source, WASM, game adapter and runner before the match.
Play the first 12 openings of the existing strength24 suite twice,
once with each color. These are separate from development lines
41–46. Score success at **20 or more outright wins from 24** against
the original Gato 3. Draws are worth half for rating only.

Use Search with a 150 ms soft time limit and one million nodes per
move on both sides. No adjudication. Use the terminal rules in chess.js.
Run two processes, one per color. Preserve all results. Replay every PGN
and report points, win fraction, mean completed depths and nodes.

Estimate relative Elo with the logistic score formula, anchored to Gato 3's
historical 2334 as a rough reference. Use the repository's conservative
paired sampling interval. The reference itself has uncertainty. This
comparison neither runs an external engine nor consumes any more of
the five games already played by the withdrawn version.

## Separate rating sample

Added after the comparison started, before any games in this sample.
Keep the first 24 as the selection test. Also play lines 13–24 with
colors reversed under identical settings, regardless of the outcome
of the first 24. Report each half and use all 48 games for the main
rating fit. A perfect score has no finite logistic estimate. In that
case publish only a lower bound.
