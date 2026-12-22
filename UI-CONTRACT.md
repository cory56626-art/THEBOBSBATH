# UI contract

The shell imports `src/app.js` and styles `src/style.css`. `src/board.js` exports `renderBoard(container, fen, options)`.

## Tabs

Buttons `[data-tab]` values `play`, `battle`, `position`, `benchmark`, `controller`; matching `#panel-play`, `#panel-battle`, `#panel-position`, `#panel-benchmark`, `#panel-controller`. Set `hidden` on inactive panels, `.active` and `aria-selected` on tabs. Default Play is active.

## Play controls

- `#board`: renderer container.
- `#opponent`: released bot ids, newest first (rendered from `BOTS` in `src/bot-profile.js`). Changing it switches the profile card (`#bot-name`, `#bot-generation`, `#bot-rating`, `#bot-rating-interval`, `#bot-rating-note`, `#bot-report-link`, `#play-heading`) and resets `#budget`/`#node-limit` to that bot's rated limits.
- `#mode`: `direct`, `search`, `selective`; default direct.
- `#side`: `w`, `b`, `watch`; default w.
- `#budget`: milliseconds 100, 250, 500 (default), 1000, 2000.
- `#node-limit`: 32, 64, 128 (default), 256.
- `#move-form` with `#move-input` and `#play-move`: plays a typed move such as `e2e4` or `e7e8q`. Leaving the letter off a promotion opens the promotion dialog. The box clears and keeps focus after a move, shows illegal moves in `#toast`, and does nothing when it is not the player's turn.
- Buttons `#new-game`, `#undo`, `#flip`, `#play-engine`, `#copy-fen`.
- Live labels `#game-status`, `#turn-label`, `#move-list`, `#current-fen`, `#mode-description`.
- Player labels `#top-player`, `#bottom-player` contain `#top-player-detail`, `#bottom-player-detail`; preserve/rebuild nested labels if updating parent text.
- `#model-status`, `#model-detail` for loading, ready, errors.
- Metrics `#metric-time`, `#metric-nodes`, `#metric-confidence`, `#metric-gate`, `#decision-label`.

## Battle

- `#battle-white`, `#battle-black`: released bot ids; the same bot may play itself.
- `#battle-games`: 1 / 2 / 4 / 10; games after the first alternate colors.
- `#battle-budget`: milliseconds per move; each bot keeps its own rated position cap.
- `#start-battle`, `#stop-battle`, `#export-battle` (PGN of completed games).
- Live `#battle-status`, scoreboard `#battle-score` (hidden until a battle starts), results `#battle-results`.
- A battle drives the shared board; human moves and Play controls are disabled until it ends or is stopped. New game stops it.

## Position lab

- `#fen-input`, `#load-fen`, `#compare-modes`, `#comparison-results`.
- `#pgn-input`, `#load-pgn`, `#export-pgn` (last is in Play panel).

## Benchmark

- `#suite-select`: placeholder quick / standard; app may replace options to match actual suites.
- `#run-suite`, `#cancel-run` (default disabled); shared cancellation can stop suites/matches/training.
- `#suite-progress`, `#benchmark-results`.
- `#pair-rounds`: 2 / 4 / 8; default 2.
- `#max-plies`: 40 / 80 / 160 / 240; default 80.
- `#run-matches`, `#match-progress`, `#match-results`.
- `#export-csv`, `#export-json`, global `#download-logs`.

## Controller

- `#controller-threshold`: range .1–.9 step .05, default .5; label output `#threshold-value`.
- `#train-controller`, `#reset-controller`, `#controller-progress`, `#controller-results`.

## Feedback and styling

- `#toast` hidden by default. Set text and hidden=false for transient feedback.
- Status classes `.error`, `.warning`, `.success`, `.muted`, `.small`.
- Result containers style tables, code, `.result-card` / `.comparison-card`, `.empty-card`.
- Native progress styles included. Long result tables scroll within their container.
- Board classes `.square.light/.dark`, `.selected`, `.last-move`, `.legal-target`, `.capture-target`; SVG pieces automatically sized. `.square-coordinate.rank-coordinate/.file-coordinate` for coordinates.
