# Marrow County test player

A page that runs Marrow County's own Luau code in the browser, on a pretend engine, and draws it with simple shapes on a
plain 2D canvas. It's for testing. It opens waiting for a person, with the clock at 0:00 until the first move, key or
press; after that it never stops. Play with the keys, the mouse, the buttons, or whole lines of moves in the "Moves" box.
"Watch the test player" hands the controls to a script. Whatever breaks is listed under the picture.

It isn't the real Roblox game. There's no sound, no Roblox physics, no real models and no other players, and nothing
here connects to Roblox.

- `run/` the game: Luau in WebAssembly, stand-ins for Roblox's own types, the pretend engine, the test player
- `view/` the drawing
- `data/` the built place, its scripts and the ground, from version 56 (commit c28cbd2)
- `FORMAT.md` how the halves talk to each other

Link options, for example `?scene=road&me=1&think=0.5`:

- `scene=road` (the start of the game, dusk) or `house` (night, a rifle and a hammer)
- `me=1` straight into live play, whatever `mode` says
- `think=0.5` how fast time goes between lines of moves, 0.1 to 1. While a line runs or a key is held it's full speed
- `mode=play`, or `watch` to point at the test player's button (it never starts by itself)
- `q=low`, `medium` or `high` for the drawing

Lines of moves: `go crate, take crowbar, turn left 30, fight nearest`. Enter sends one, a new one takes over at once, `clear`
stops it, and `help` lists every word. How things stand, and how the last line ended, is in words beside the box (`#now`).

Luau is compiled by [luau-web](https://www.npmjs.com/package/luau-web), MIT licence, in `run/vendor/LICENSE`.
