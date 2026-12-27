# Backrooms (test room for Remainder)

Everything in here is new: nothing comes from any older game. All rights reserved.

You wake up in the yellow rooms holding a camera. Remainder is in there. He walks, stops, twists round to look at you, and runs. Touch = caught.

- `src/shared` rooms, his movement (baked from the approved run and walk in `../remainder`), the one clock his feet, sound and position share
- `src/server` puts the rooms up, runs his brain, wakes people up, writes play notes to the DataStore `BackroomsTapes` (no names)
- `src/client` his body, the sound (muffled only behind a wall), the camera in your hands, the lamps, the screen
- `tools/build.sh OUT.rbxl` builds it. `tools/cloud.py publish OUT.rbxl` puts it live, `--save` keeps it as a version nobody plays
- `assets/ids.json` everything uploaded to Roblox

## Speed and loudness
- You: `src/shared/Pace.luau` (walk 12, run 23 studs a second). Him: `tools/pace.py` (run 25.2, walk 3), then `tools/bake.py` and `tools/sounds.py`
- He is quicker than in the test videos because his strides are longer and come sooner, not because a recording is sped up. Every footstep is the approved recording at its own pitch
- `tools/ready.py 100` before publishing: a sound Roblox is still reviewing plays as silence

## Rules
- Approved, don't change: his run, walk, chest twist, footsteps, scream, and the hand closing over the camera
- Sound is loud. Muffled only when there's a wall between you
- He is all black, no face
- No entities in places that have none

## Checks (Lune 0.10.5 or newer; run from this folder)
- `tests/play/lives.luau run|stand MINUTES SEED` plays whole lives with both halves of the game in a pretend Roblox (`PLACE=file.rbxl`)
- `tests/play/two.luau` a second person joins, gets caught, leaves. `tests/play/lamps.luau` how many lamps burn. `tests/play/film.luau SEED OUT.json` what the camera saw
- `tests/chase.luau`, `place.luau`, `clips.luau` his brain, finding the way, his movement against the approved videos
- `cloud.py run tests/real.luau VERSION` every piece on Roblox's machines. `cloud.py live tests/watch.luau VERSION` a real private server
- `tools/bake.py` needs `../remainder/source/web/lampsC.json` and `lampsD.json`, which `../remainder/source` makes
