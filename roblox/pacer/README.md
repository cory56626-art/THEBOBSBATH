# THE PACER

A Backrooms game set on Level 1, the "Habitable Zone". One entity, the Pacer, hunts the wanderers. It thinks for
itself: it knows only what it sees and hears, and it remembers how each player plays.

> "If you hear a click and the footsteps stop, it's already looking for you."

## The Pacer

- **Body.** A sculpted 3D model (`tools/pacer_model.py`, uploaded as a Model asset): a gaunt figure 7'9" tall
  (about 7.4 studs) of yellow, carpet-like skin with a baked carpet texture, skinned to a skeleton. Its head is a
  normal household lightbulb in a brass lamp socket; the two coiled filaments are its eyes. It has no arms: its
  arms are pull-chain strings that hang from brass fittings at its shoulders and end in pull knobs.
- **Animation** (`PacerRig`). Each client animates its body every frame:
  - its legs run a gait cycle whose feet stay planted while they're down, with two-bone IK for the knees; at
    full speed it bounds;
  - it hunches, leans further forward the faster it runs, and crouches low when it stalks;
  - its head snaps and twitches, and it turns its head right round when it stops;
  - the strings are simulated chains with muscle: they curl like tentacles, rise and reach forward when it
    stalks, stream back and lash in a chase, whip out to a locker handle, and coil round you when it catches you.
- **Footsteps.** Each step is very loud: a sub-bass hit and a hard slap on the concrete. The ceiling panels rattle
  and the halls echo. You can hear them across half the level. They shake your view when it's close. When it
  stalks, the bulb clicks dark and the footsteps stop.
- **Speed.** A chase builds from 10 to 20, 30 and then 34 mph. It brakes for corners and can slam into walls.

## How it thinks (`src/ServerScriptService/Brain.luau`)

- **Senses.** It sees in a cone and hears footsteps, landings and locker doors. It never knows where you are just
  because the game knows.
- **Evidence.** It keeps a probability map of where each player could be. Each noise sharpens the map. Every cell
  it can see and finds empty rules that cell out. Once it has lost sight of you, the map spreads out along the
  routes you'd likely take.
- **Cutting you off.** It predicts the route you'll take. If it can reach a point on that route first by another way,
  it goes there and waits in silence.
- **Habits.** It learns how you play: which way you turn, which lockers you hide in, which areas you hang
  around, and whether you run or hide first. Your habits are saved to a DataStore, so it remembers you next time.
  Everyone's habits together form a shared record.
- **Death screen.** When it catches you, the death screen tells you how it caught you and what it knew about you.

The place's owner gets a **MIND** button. It shows the probability map, where the Pacer is going and the route it
expects you to take, drawn on the floor.

## Level 1 (`src/ReplicatedStorage/Level.luau`, `src/ServerScriptService/WorldBuild.luau`)

Built from the Backrooms wiki's Level 1: a chimera of an underground parking garage and an abandoned warehouse.

- **Garage.** Bare grey concrete, a lattice of huge pillars with hazard-striped feet and painted bay codes, some
  of them joined by stretches of wall. Faded parking-bay paint, and a waffle of beams under the slab.
- **Warehouse.** Rows of metal racking with boxes and crates, aisles between, and stacks of wooden crates.
- **The Corridors.** Walled-off sectors of narrow white concrete passages and small rooms full of lockers. You
  reach them through metal double doors under EXIT signs.
- **Hallways.** Long, randomly segmented hallways run through the open zones.
- **Atmosphere.** Pipes under the ceiling leak into puddles. Fluorescent tubes hang on drop rods; some flicker,
  some are dead, and now and then they all black out. The Pacer sees in any light, and during a blackout its
  warm bulb is the only light left. Low fog drifts along the floor.

Lockers are the hiding places. The Pacer can't see in, but it can pull one open. The layout comes from a fixed
seed, so what it learns about the level stays true. `luau tests/map.luau` prints it.

## Layout

- `src/ReplicatedStorage`: config, level generator, grid, navigation, the Pacer's body (`PacerRig`) and sounds.
- `src/ServerScriptService`: the brain, belief map, habits, movement, the world builder and memory.
  `Main.server.luau` connects these parts.
- `src/StarterPlayerScripts`:
  - `PacerView`: the Pacer's body and sounds;
  - `Controls`: sprint and stamina;
  - `Hud`: stamina bar, fear, the death screen and MIND;
  - `Atmos`: the lights, blackouts and floor fog;
  - `Diagnostics`: errors and a status line, sent to the server's play-session log.
- `tests/`: local Luau tests (level, line of sight, paths, belief, habits, scenarios, full sims).
- `tools/`:
  - `build_place.py`: builds the place file;
  - `pacer_model.py` and `upload_model.py`: sculpt the Pacer and upload it as a Model asset;
  - `pacer_sounds.py`: synthesises every sound;
  - `upload_sounds.py`;
  - `publish.sh`;
  - `run_luau.py` with `test_game.luau`: tests inside Roblox; with `read_diag.luau`: reads the play-session log.

## Build, test, publish

```sh
LUAU=/path/to/luau tests/run.sh                   # local tests
python3 tools/pacer_sounds.py && python3 tools/upload_sounds.py
python3 tools/pacer_model.py && python3 tools/upload_model.py
python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
python3 tools/run_luau.py tools/test_game.luau <version>   # inside Roblox
python3 tools/build_place.py && ./tools/publish.sh            # live
python3 tools/run_luau.py tools/read_diag.luau                # play-session log (errors, fps, the Pacer's state)
```

The Open Cloud API key is added by the session's network proxy. Nothing secret is stored here.
