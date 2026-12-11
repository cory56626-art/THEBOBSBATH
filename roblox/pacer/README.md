# THE PACER

A Backrooms game set on Level 0, "The Lobby". One entity, the Pacer, hunts the wanderers. It thinks for itself: it
knows only what it sees and hears, and it remembers how each player plays. You can go in alone or with up to four
helper bots.

> "If you hear a click and the footsteps stop, it's already looking for you."

## The Pacer

- **Body.** A sculpted 3D model (`tools/pacer_model.py`, uploaded as a Model asset): a gaunt figure 7'9" tall
  (about 7.4 studs) of yellow, carpet-like skin with a baked carpet texture, skinned to a skeleton. Its head is a
  normal household lightbulb in a brass lamp socket; the two coiled filaments are its eyes. It has no arms: each
  arm is a bunch of five pull-chain strings of different lengths that hang from a brass fitting at its shoulder and
  end in pull knobs.
- **Animation** (`PacerRig`). Each client animates its body every frame:
  - its legs run a gait cycle whose feet stay planted while they're down, with two-bone IK for the knees; at
    full speed it bounds;
  - it hunches, leans further forward the faster it runs, and crouches low when it stalks;
  - its head snaps and twitches, and it turns its head right round when it stops;
  - the strings are simulated chains with muscle, each with its own length, phase and plane: they writhe and curl
    like tentacles, the long ones hook forward and fan out when it stalks, they stream back and lash in a chase,
    whip out to a closet handle, and all coil round you at different heights when it catches you.
- **Footsteps.** Each step is very loud: a sub-bass hit and a hard slap. The ceiling panels rattle
  and the halls echo. You can hear them across half the level. They shake your view when it's close. When it
  stalks, the bulb clicks dark and the footsteps stop.
- **Speed.** A chase builds from 10 to 20, 30 and then 34 mph. It brakes for corners and can slam into walls.

## How it thinks (`src/ServerScriptService/Brain.luau`)

- **Senses.** It sees in a cone and hears footsteps, landings and closet doors. It never knows where you are just
  because the game knows.
- **Evidence.** It keeps a probability map of where each player could be. Each noise sharpens the map. Every cell
  it can see and finds empty rules that cell out. Once it has lost sight of you, the map spreads out along the
  routes you'd likely take.
- **Cutting you off.** It predicts the route you'll take. If it can reach a point on that route first by another way,
  it goes there and waits in silence.
- **Habits.** It learns how you play: which way you turn, which closets you hide in, which areas you hang
  around, and whether you run or hide first. Your habits are saved to a DataStore, so it remembers you next time.
  Everyone's habits together form a shared record.
- **Death screen.** When it catches you, the death screen tells you how it caught you and what it knew about you.

The place's owner gets a **MIND** button. It shows the probability map, where the Pacer is going and the route it
expects you to take, drawn on the floor.

## Level 0 (`src/ReplicatedStorage/Level.luau`, `src/ServerScriptService/WorldBuild.luau`)

Built from the Backrooms wiki's Level 0: an endless maze of empty office rooms.

- **The look.** Mono-yellow wallpaper, stained and damp near the floor, over a yellowed baseboard; old moist carpet
  with darker damp patches; a drop ceiling of stained tiles with fluorescent troffers set into it; doorways with no
  doors; the odd wall socket. The textures are painted by `tools/level0_textures.py` and uploaded as decals.
- **The maze.** Rooms of every size split by thin walls, partial walls and wide openings; areas of pillars; tight
  runs of hallway; a few very long hallways. Some lights are dead and some flicker; three patches are almost dark,
  and now and then every light blacks out. The Pacer sees in any light, and during a blackout its warm bulb is the
  only light left.
- **Closets.** Louvered closet doors in dead ends and nooks are the hiding places. The Pacer can't see in, but it
  can pull one open.

The layout comes from a fixed seed, so what it learns about the level stays true. `luau tests/map.luau` prints it.

## You

- **Title screen.** Play alone, or with one to four helper bots.
- **Flashlight.** F (or the LIGHT button, or Y on a gamepad) turns it on. Everyone sees your beam. The battery
  drains while it's on and recharges while it's off; it flickers when the battery is low or when the Pacer is close.
- **Helper bots** (`src/ServerScriptService/Bots.luau`). Each is a real Roblox avatar dressed from the catalog, with a
  handle, a personality (brave, chill, scared or smart) and a way of typing (typos, lowercase, pauses). They only
  know what they see and hear. They follow you, point out closets, hide when you hide, warn you when they hear it, shout which
  way it is when they see it, switch on their flashlights in the dark, and run or hide on their own. A brave one may
  make noise to draw it off you; a smart one shares what it has worked out about the Pacer. When it catches one, it's
  gone for a while, then it finds its way back to you. Talk to them in chat: "follow", "wait" / "stay", "hide",
  "explore", "where is it", "hi".

## Layout

- `src/ReplicatedStorage`: config, level generator, grid, navigation, the Pacer's body (`PacerRig`) and sounds.
- `src/ServerScriptService`: the brain, belief map, habits, movement, the world builder, memory and the bots.
  `Main.server.luau` connects these parts.
- `src/StarterPlayerScripts`:
  - `PacerView`: the Pacer's body and sounds;
  - `Controls`: sprint and stamina;
  - `Hud`: stamina bar, fear, the death screen and MIND;
  - `Menu`: the title screen (alone or with bots);
  - `Flashlight`: the flashlight and its battery;
  - `Bots`: the bots' chat messages and footsteps;
  - `Atmos`: the lights, dark patches and blackouts;
  - `Diagnostics`: errors and a status line, sent to the server's play-session log.
- `tests/`: local Luau tests (level, line of sight, paths, belief, habits, scenarios, full sims).
- `tools/`:
  - `build_place.py`: builds the place file;
  - `pacer_model.py` and `upload_model.py`: sculpt the Pacer and upload it as a Model asset;
  - `pacer_sounds.py`: synthesises every sound;
  - `level0_textures.py` and `upload_textures.py`: paint Level 0's textures and upload them as decals;
  - `upload_sounds.py`;
  - `publish.sh`;
  - `run_luau.py` with `test_game.luau`: tests inside Roblox; with `read_diag.luau`: reads the play-session log.

## Build, test, publish

```sh
LUAU=/path/to/luau tests/run.sh                   # local tests
python3 tools/pacer_sounds.py && python3 tools/upload_sounds.py
python3 tools/pacer_model.py && python3 tools/upload_model.py
python3 tools/level0_textures.py && python3 tools/upload_textures.py
python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
python3 tools/run_luau.py tools/test_game.luau <version>   # inside Roblox
python3 tools/build_place.py && ./tools/publish.sh            # live
python3 tools/run_luau.py tools/read_diag.luau                # play-session log (errors, fps, the Pacer's state)
```

The Open Cloud API key is added by the session's network proxy. Nothing secret is stored here.
