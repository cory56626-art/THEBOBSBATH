# Remainder

An entity for a Roblox Backrooms game that is still being planned. This folder is his body, his movement and his sounds, kept safe until the game gets built.

**He is his own thing.** He isn't covered by the MIT license at the top of this repo. All rights reserved.

## Watch him
- `videos/remainder_run.mp4`: from the side, from the front, then he sprints at you, stops dead in your face and puts his hand over the camera
- `videos/remainder_walk.mp4`: past you, down the hall at you, then he crosses the hall and notices you

## What he is
- About 10 feet tall, all black, a normal-size head with no face: no mouth, and eyes nobody can see. Clothes and body are one piece.
- His right hand has seven long fingers. The neck bends sideways to fit under the ceiling.
- Lives in the yellow rooms. He is just there. No trick to make him appear.
- He can't hear and can't smell. He can only see.
- Runs at you screaming the whole time. One touch kills.

## Status
| Part | File | |
|---|---|---|
| Run | `source/gait5.py`, loosened in `source/gait7.py` | legs and steps approved, the rest of him now moves much more |
| Run footsteps | `sounds/remainder_sprint_v8.mp3` and `_loop.wav` | approved |
| Walk footsteps | `sounds/remainder_walk_v6.mp3` and `_loop.wav` | approved |
| Voice | `sounds/remainder_scream_v2_loop.wav` | in the approved run video |
| Scream | `sounds/remainder_scream_v3.mp3` and `_loop.wav`, made by `source/sealed.py` | the same voice, muffled: he has no mouth |
| Walk, and the twist to face you | `source/walk5.py`, loosened in `source/gait7.py` | legs and steps approved |
| Creep (looking for you) | `source/gait7.py`, `Lope7` | low, long, knuckles near the carpet |
| Body in parts for Roblox | `roblox/remainder.fbx` | in the game |

Don't change an approved part without asking first.

## Rules for the game
- Footsteps are EXTREMELY loud, and clear when he is in the same room, louder than his voice. Muffled only when there is a wall between you. The scream is always muffled, by his own skin.
- One voice that never stops for breath. It cuts off the moment he touches you.
- Every step lands exactly on its footstep sound. The landing times are `RUN_T` in `source/shots5.py` and `WT` in `source/wshots.py`.
- Both legs are good. No limp.

## Rebuild it
Needs Python 3 with numpy, scipy, scikit-image, soundfile and Pillow, plus Node with Playwright, and ffmpeg. Run from `source/`:

```
python rest5.py                        # sculpt the body into rest5.npz
cd web && python geo.py && cd ..       # rooms, light and textures
python shots5.py 60 1.7778 fx          # run video, every frame's pose
python wshots.py 60 wx                 # walk video, every frame's pose
python mix5.py; python mixw.py         # sound for each video
python feet.py; python wfeet.py        # check: feet on the floor, on the beat, not sliding
python chk5.py; python wchk.py         # check: no limb goes through another
cd web && node go.js fx_side.json C 1280 720 frames 0 1    # draw frames (side = room C, all others = room D)
```

He has 21 bones (`source/rig5.py`): 5 for the spine, neck and head, 5 for each arm and hand, and 3 for each leg.

## Putting him in Roblox
![His 11 parts, and put back together](roblox/parts.jpg)

`roblox/remainder.fbx` is the full-detail body, cut into 11 parts that share one skeleton. Roblox allows 20,000 triangles for one mesh, and the biggest part has 15,544. `python split.py` makes it again from `rest5.npz` (it also needs `pip install bpy`).

- Every cut overlaps its neighbour by one ring of triangles, and both sides move with the same bones, so no gap can open.
- Part names start with `Mesh_` so they never match a bone name. Matching names have crashed Studio for other people.
- Set `RenderFidelity` to `Precise` on every part. The automatic setting simplifies each part by itself, which could show the seams.
- Turn collision off on the parts and use one simple invisible box for touching.
- Sizes are in metres: he is 3.03 tall.

## Where it came from
- The legs start from recordings of real people in the CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), then get changed a lot. The database was created with funding from NSF EIA-0196217.
- Arms, back, head, body, rooms and sounds were made for this project. The way he moves was inspired by Bellhop from Unseen Liminality. None of that game's files are used here.
