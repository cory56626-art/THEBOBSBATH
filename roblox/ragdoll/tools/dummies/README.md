# The ragdolls

Every ragdoll in Crash Site 7 is made by these scripts: a sculpted body, clothes, a face that moves, painted textures,
and one skinned mesh per R15 body part, so Roblox bends the joints smoothly and the physics parts fit the shape you see.

```sh
pip install numpy scipy scikit-image trimesh xatlas fast_simplification pillow
mkdir -p work/w work/glb && cp base.npz work/w && cd work     # everything is made in w/ and glb/ (not in git)
python ../body.py                       # the human base, resized to the game's skeleton (rig.py)
python ../chars.py crash                # the crash-test dummy
python ../crew.py scout courier barista clerk mechanic engineer porter driver inspector spotter
python ../specials.py skeleton zombie robot astronaut wooden gingerbread snowman santa scarecrow gummy
python ../export.py scout glb/scout.glb # one skinned .glb, ready for Roblox
python ../ship.py scout                 # uploads it (a new asset the first time, the same one afterwards)
```

| File | What it holds |
| --- | --- |
| `rig.py` | the skeleton, in studs |
| `body.py`, `head.py`, `kit.py` | the body and the head as distance fields, and the bone weights |
| `field.py`, `factory.py` | the modelling and painting tools: blend, carve, mesh, simplify, unwrap, bake |
| `wear.py` | clothes: shirts, jackets, trousers, straps, gloves, pockets, hems |
| `chars.py`, `crew.py`, `specials.py` | the characters themselves |
| `export.py`, `glb.py`, `ship.py` | out to Roblox; the ids live in `assets.json` |
| `pose.py`, `look.py`, `lineup.sh`, `view.sh` | posed pictures in Blender (`BLENDER_PY`, `PY` name the two Pythons) |
| `scene.py`, `rbxm.py`, `cloud.py` | posed pictures made by Roblox itself |

The face has nine bones inside `Head`: `Jaw`, `EyeR/L`, `LidR/L`, `LowR/L` (lower lids) and `BrowR/L`. The skeleton
has no lids. `R` is the ragdoll's own right.

Credits: the bare body starts from `base.npz`, taken from Blender Studio's *Human Base Meshes* v1.4.1 (CC0). The label
fonts are Black Ops One, Fredoka, Russo One (SIL Open Font License, `fonts/OFL.txt`) and Permanent Marker (Apache 2.0,
`fonts/APACHE-2.0.txt`).
