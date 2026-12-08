# THE HUM

A first-person Backrooms-style exploration horror game for Roblox. You wander the Yellow Rooms (an endless,
humming office level), find strange places and photograph them for your Logbook. Any player can choose to become
an entity at any time. There are no entities unless someone (a player, or now and then a bot) becomes one.

Everything is generated from this folder: the level, the place file, the sounds and the scripts.

## Playing

| | Keyboard | Phone |
|---|---|---|
| Run (uses stamina) | Shift | RUN |
| Crouch (quiet) | C | CROUCH |
| Flashlight (battery) | F | LIGHT |
| Camera up / down | Q or hold right mouse | CAMERA |
| Take a photo | click or E | SNAP |
| Logbook, people, become an entity | buttons top right | same |

A photo is rated 1 to 3 stars: the place must be in frame and in sight (1 star), at a good distance and centred
(2 stars), and well centred and lit (3 stars). Some places only count with light on them. Getting an entity in
frame logs a sighting.

### Entities

- **The Pose** is a faceless mannequin that can only move while nobody is looking at it. It strikes a new pose
  every time it's seen. Q: blink forward. E: lights out around it.
- **The Listener** is nearly blind and hunts by sound. Its player sees noises as ripples. Q: sonar click. E: hush
  (slow and silent). R: lunge.
- **The Pacer** is a runner that never stopped. It is much faster than you in a sprint, then has to stop and
  wheeze. Hold Shift to sprint. E: second wind.

At most one entity per 4 explorers, and only one of each kind. An entity can turn back after 60 seconds. You
can't become one while you're being chased.

### Bots

Bots fill the server to 10 people. One leaves for each player who joins, and at least 3 always stay. They act
like players: they have moods, personalities, memory, hearing and sight, and they make mistakes. They chat, answer
"hi", follow you if asked, and take photos. A bot may become an entity on its own, but only when there has been
none for a while, and it gives the slot up to any player who wants it.

## Layout

```
tools/level.py         the Yellow Rooms generator (seed 4417): maze, zones, 16 places, props, light panels
tools/build_place.py   writes build/place.rbxl (+ build/LevelData.luau for local tests); --test adds compile checks
tools/map_image.py     top-down map of the level (build/map.png)
tools/hum_sounds.py    synthesises every sound into 4 sheets (build/sounds)
tools/upload_sounds.py uploads the sheets and writes src/ReplicatedStorage/SoundBank.luau
tools/publish.sh       publishes the place (Open Cloud Assets API)
tools/run_luau.py      runs a Luau file inside the place (Open Cloud Luau Execution)
tools/test_game.luau   the in-Roblox test: scripts compile, APIs exist, bodies build and animate, sim runs
tools/read_diag.luau   reads the play-session diagnostics
src/ReplicatedStorage  shared: Grid, Nav (A*), Mover, PhotoRules, BotNet, Poser, BotLook, EntityRig, Sfx, config
src/ServerScriptService  Sim (the world), BotBrain, EntityBrain, Main, Characters, Logbook, World, Diagnostics
src/StarterPlayerScripts Controls, Photo, Hud, Bots, Animator, Atmos, Diagnostics
tests/                 local tests without Roblox (grid, paths, movement, snapshots, a headless server sim)
```

The AI and the world rules (Grid, Nav, Mover, BotBrain, EntityBrain, Sim, PhotoRules, BotNet) are plain Luau with
no Roblox types, so `tests/` runs them on the real level outside Roblox.

## Build, test, publish

```
python3 tools/build_place.py
LUAU=/path/to/luau tests/run.sh                       # local tests
python3 tools/build_place.py --test
PUBLISHED=false ./tools/publish.sh build/place-test.rbxl   # saves a version, prints its number
python3 tools/run_luau.py tools/test_game.luau <version>   # in-Roblox test
python3 tools/hum_sounds.py && python3 tools/upload_sounds.py && python3 tools/build_place.py
./tools/publish.sh                                     # players get it
```

Publishing, uploading and the in-Roblox test need a Roblox Open Cloud API key. The session's network proxy adds
it as a network secret for `apis.roblox.com` (header `x-api-key`), so it is never stored in the repository. The
key needs access to Place publishing, Luau Execution, Assets (audio upload) and DataStores for this universe.
