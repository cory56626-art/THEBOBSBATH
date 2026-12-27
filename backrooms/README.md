# Backrooms (test room for Remainder)

Everything in here is new: nothing comes from any older game. All rights reserved.

You wake up in the yellow rooms holding a camera. Remainder is in there. He creeps around, and you barely hear it. The instant he sees you he runs, screaming. Touch = caught.

- `src/shared` rooms, his movement (baked from the approved run and walk in `../remainder`), the one clock his feet, sound and position share
- `src/server` puts the rooms up, runs his brain, wakes people up, writes play notes to the DataStore `BackroomsTapes` (no names)
- `src/client` his body, the sound (muffled only behind a wall), the camera in your hands, the lamps, the screen
- `tools/build.sh OUT.rbxl` builds it. `tools/cloud.py publish OUT.rbxl` puts it live, `--save` keeps it as a version nobody plays
- `assets/ids.json` everything uploaded to Roblox

## How he thinks (`src/server`)
He never knows anything he hasn't seen or heard, and never sees through walls.
- `Brain.luau` what he does. Sees you: runs that instant. He comes straight, or round the other side when playing it out in his head says that gets you sooner. Loses you: runs to the corner, stops dead, listens, then hunts quietly at a lope (`prowl`). Hears you: comes by a way you can't see
- `Mind.luau` where he thinks you are: 160 guesses that run the way scared people run. Seeing an empty place strikes guesses out, a sound pulls them together, and places people went before count more
- `Ways.luau` + `WaysData.luau` the map in his head. **Rooms changed? Run `lune run tools/ways.luau`**
- What beats him: breaking his line of sight, corners (he turns wide at speed), and not running once he can't see you
- His loudness: chase about -6.5 LUFS at any distance in the room; creeping about -18 next to you, fading to nothing at 40 metres. Keep that gap, it is what makes the chase explode

## Speed and loudness
- You: `src/shared/Pace.luau` (walk 12, run 23 studs a second). Him: `tools/pace.py` (run 25.2, hunting 14.1, walk 3), then `tools/bake.py` and `tools/sounds.py`
- He is quicker than in the test videos because his strides are longer and come sooner, not because a recording is sped up. Every footstep is the approved recording at its own pitch
- `tools/ready.py 100` before publishing: a sound Roblox is still reviewing plays as silence

## Rules
- Approved, don't change: his run, walk, footsteps, scream, the quiet creep and the instant chase
- The kill (`src/shared/Kill.luau`): off the floor and up to his face, silence, the floor, dragged off by one leg, an empty hall, and then he comes back for the camera. It is worked out from where he touched you, the same on the server and on every screen. `src/client/Limp.luau` moves the body, `tools/ending.py` makes its sounds, `remainder/source/kill6.py` is his movement
- The chase is loud, the creeping is quiet. Muffled only when there's a wall between you
- He is all black, no face
- No entities in places that have none

## Checks (Lune 0.10.5 or newer; run from this folder)
- `tests/play/lives.luau run|stand MINUTES SEED` plays whole lives with both halves of the game in a pretend Roblox (`PLACE=file.rbxl`)
- `tests/play/two.luau` a second person joins, gets caught, leaves. `tests/play/lamps.luau` how many lamps burn. `tests/play/film.luau SEED OUT.json` what the camera saw
- `tests/kill.luau` kills people all over the place and checks every one of them. `tests/play/film.luau SEED OUT.json 10 [other]` writes down what the camera sees of one, ten times a second
- `tests/chase.luau 23 hide|runner|loop` an hour of games against a so-so runner or a good one (`PART=1` to `4`: a quarter each, to run four at once). `tests/circle.luau` nobody beats him by running in circles. `tests/ways.luau`, `place.luau`, `clips.luau` the map in his head, finding the way, his movement against the approved videos
- `cloud.py run tests/real.luau VERSION` every piece on Roblox's machines. `cloud.py live tests/watch.luau VERSION` a real private server
- `tools/bake.py` needs `../remainder/source/web/lampsC.json` and `lampsD.json`, which `../remainder/source` makes
