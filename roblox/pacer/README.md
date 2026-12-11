# THE PACER

A Backrooms game set on Level 1. One entity, the Pacer, hunts the wanderers. It thinks for itself: it knows
only what it sees and hears, and it remembers how each player plays.

> "If you hear a click and the footsteps stop, it's already looking for you."

## The Pacer

- **Body.** It is 7'9" tall. Its skin is yellow and carpet-like, the same as the walls. Its head is a lightbulb,
  and the glowing filament is its eyes. Its hands end in pull-chain strings that coil round you and lift you.
- **Animation.** Each client animates its body every frame:
  - its head snaps and twitches, and it turns its head right round when it stops;
  - it crouches when it stalks, and leans further forward the faster it runs;
  - when it checks a cabinet, its strings whip out to the handle;
  - when it catches you, the strings coil round you and its bulb flares.
- **Footsteps.** Each step is very loud: a sub-bass hit and a hard slap on the concrete. The ceiling panels rattle
  and the halls echo. You can hear them across half the level. They shake your view when it's close. When it
  stalks, the bulb clicks dark and the footsteps stop.
- **Speed.** A chase builds from 10 to 20, 30 and then 34 mph. It brakes for corners and can slam into walls.

## How it thinks (`src/ServerScriptService/Brain.luau`)

- **Senses.** It sees in a cone and hears footsteps, landings and cabinet doors. It never knows where you are just
  because the game knows.
- **Evidence.** It keeps a probability map of where each player could be. Each noise sharpens the map. Every cell
  it can see and finds empty rules that cell out. Once it has lost sight of you, the map spreads out along the
  routes you'd likely take.
- **Cutting you off.** It predicts the route you'll take. If it can reach a point on that route first by another way,
  it goes there and waits in silence.
- **Habits.** It learns how you play: which way you turn, which cabinets you hide in, which rooms you hang
  around, and whether you run or hide first. Your habits are saved to a DataStore, so it remembers you next time.
  Everyone's habits together form a shared record.
- **Death screen.** When it catches you, the death screen tells you how it caught you and what it knew about you.

The place's owner gets a **MIND** button. It shows the probability map, where the Pacer is going and the route it
expects you to take, drawn on the floor.

## Layout

- `src/ReplicatedStorage`: config, level generator, grid, navigation, the Pacer's body (`PacerRig`) and sounds.
- `src/ServerScriptService`: the brain, belief map, habits, movement, the world builder and memory.
  `Main.server.luau` connects these parts.
- `src/StarterPlayerScripts`:
  - `PacerView`: the Pacer's body and sounds;
  - `Controls`: sprint and stamina;
  - `Hud`: stamina bar, fear, the death screen and MIND;
  - `Atmos`: the lights.
- `tests/`: local Luau tests (level, line of sight, paths, belief, habits, scenarios, full sims).
- `tools/`:
  - `build_place.py`: builds the place file;
  - `pacer_sounds.py`: synthesises every sound;
  - `upload_sounds.py`;
  - `publish.sh`;
  - `run_luau.py` with `test_game.luau`: tests inside Roblox.

## Build, test, publish

```sh
LUAU=/path/to/luau tests/run.sh                   # local tests
python3 tools/pacer_sounds.py && python3 tools/upload_sounds.py
python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
python3 tools/run_luau.py tools/test_game.luau <version>   # inside Roblox
python3 tools/build_place.py && ./tools/publish.sh            # live
```

The Open Cloud API key is added by the session's network proxy. Nothing secret is stored here.
