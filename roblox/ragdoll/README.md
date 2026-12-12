# BONEBREAK (working title)

A realistic ragdoll sandbox for Roblox, built for phones first. Crash-test dummies wander Test Site 7. They have
real joints, a bone in every body part, blood, and a small mind. You break them with weapons and traps, earn XP and
cash, unlock better tools, and come back for daily rewards and quests.

## What's in it

- **Dummies** (`Dummies.luau`, `Ragdoll.luau`, `Bones.luau`)
  - Each dummy is an R15 body. Roblox's AnimationConstraint joints are swapped for Motor6Ds, plus this game's own
    ragdoll joints: ball sockets, hinged elbows and knees, and muscles (AlignOrientation).
  - Each of the 15 body parts has a named bone (Skull, Ribs, Spine, Humerus, Femur...) that breaks.
  - The dummy also tracks health, blood loss, bleeding and consciousness.
  - Anything that stops a body fast hurts the part that hit.
  - Awake dummies brace when they fall, curl up when hurt, get up when they can, limp on a broken leg, and crawl by
    their arms with two.
  - Personalities: calm, scared (runs from you) and angry (chases and shoves you).
- **Weapons** (`Weapons.luau`, `WeaponModels.luau`, `Combat.luau`): Fists, Grabber, Bat, Pistol, Medkit, Sledgehammer,
  Grenade, Katana, Shotgun, Gust Gun, Rocket Launcher. The server decides every hit.
- **Map** (`MapBuild.luau`, `Traps.luau`): Test Site 7 has a dummy dispenser, a sweeper arm, a wrecking ball, a
  cannon and target wall, a drop tower, a long staircase, a trampoline and a launch pad.
- **Progress** (`Progress.luau`, `Data.luau`)
  - Levels and XP; cash; a shop with level gates.
  - A 7-day daily streak, playtime gifts, and 3 daily quests.
  - Saved in the DataStore `BonebreakData_v1`.
- **Client** (`StarterPlayerScripts`)
  - HUD, menus and a hotbar.
  - Tap-to-hit, plus a USE button on phones.
  - Blood droplets, splats and pools; wounds on the skin.
  - Bone-crack pop-ups, explosions and camera shake.
  - Procedural dummy animation: walk, limp, broken arms, stagger, and getting up from the exact pose they lay in.
- **Assets**: every sound is synthesized (`tools/ragdoll_sounds.py`). The blood splats and the marker disc are drawn
  in code (`tools/make_textures.py`). All of them are uploaded through Open Cloud.

## Tools

```sh
LUAU=/path/to/luau tests/run.sh                  # body + progress rules, offline
python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
python3 tools/run_luau.py tools/test_game.luau <version>   # cloud checks: compile, modules, rig, server start
python3 tools/build_place.py && ./tools/publish.sh          # publish live
python3 tools/run_luau.py tools/read_diag.luau              # live logs, including the physics self-test
python3 tools/ragdoll_sounds.py && python3 tools/upload_sounds.py
python3 tools/make_textures.py && python3 tools/upload_assets.py
```

The cloud runner has no physics. Once per published version, the first live server with a player in it runs
`SelfTest.luau` far from the map, and logs what it measures to the diagnostics store.
