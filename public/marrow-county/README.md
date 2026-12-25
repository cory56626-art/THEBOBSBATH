# Marrow County test player

A page that runs Marrow County's own Luau code in the browser, on a pretend engine, and draws it with simple shapes on a
plain 2D canvas. It's for testing: a test player plays a night at the farmhouse by itself, and anybody can take over
with the keys, the buttons or the "Moves" box. Whatever breaks is listed on the right.

It isn't the real Roblox game. There's no sound, no Roblox physics, no real models and no other players, and nothing
here connects to Roblox.

- `run/` the game: Luau in WebAssembly, stand-ins for Roblox's own types, the pretend engine, the test player
- `view/` the drawing
- `data/` the built place, its scripts and the ground, from version 56 (commit c28cbd2)
- `FORMAT.md` how the halves talk to each other

Address options: `?scene=house` or `road`, `?mode=watch`, `play` or `step`, `?q=low`, `medium` or `high`.

Luau is compiled by [luau-web](https://www.npmjs.com/package/luau-web), MIT licence, in `run/vendor/LICENSE`.
