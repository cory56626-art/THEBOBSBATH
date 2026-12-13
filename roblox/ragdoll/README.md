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
  - Anything that stops a body fast hurts the part that hit. A landing counts once, not once per body part: within
    0.35 s the worst hit counts in full and the rest only a little (`Bones.landingShare`), so a dummy thrown 50
    studs usually survives and a 120-stud fall still kills.
  - Awake dummies brace when they fall, curl up when hurt, get up when they can (slower when hurt or limping), and
    limp on a broken leg.
  - Crawling (`Dummies.crawl`), when the legs don't work: it drags itself by both arms, or one if an arm is broken,
    in bursts with rests that get longer as it weakens. It steers away from you (an angry one comes at you), turns
    over first if it's on its back (or scoots on its back), strains and groans, and sometimes reaches out to a
    nearby player and pleads.
  - Walking and running (`Gait.luau`): joint angles from human gait curves, a stride sized to the speed so the
    planted foot doesn't slide, the pelvis sinking and swaying, arms swinging against the legs, breathing, and a
    real limp (short stance on the bad leg, a stiff knee, a dip and a lurch). Tests: `tests/gait.test.luau`.
  - Personalities: calm, scared (runs from you) and angry (chases and shoves you).
  - Look (`DummyBody.luau`): a crash-test dummy shell of welded, massless parts over the hidden R15 body: a moulded
    head, rubber neck, shoulder and hip balls, bolted elbows and knees, steel rods at the joints, mitts, boots and
    the yellow-black target markers. Each piece is scaled from the body part it sits on. Each body part also has a
    `SkinInset` attribute, so wounds are drawn on the shell's surface instead of on the hidden box.
  - Reactions: hurt dummies clutch the spot that was hit (`DummyAnim.client.luau`). They grunt on hits, scream when
    a bone goes, wheeze when they fall and groan as they get up or lie there. Footsteps play from each foot.
- **Weapons** (`Weapons.luau`, `WeaponModels.luau`, `Combat.luau`): Fists, Grabber, Bat, Pistol, Medkit, Sledgehammer,
  Grenade, Katana, Shotgun, Gust Gun, Rocket Launcher. The server decides every hit.
- **Anatomy** (`Anatomy.luau`, `Bones.luau`): every dummy has a hidden human anatomy, laid out in each body part's
  own space and stretched to its size. Inside are the brain and brainstem, the spinal cord (neck, back and lower back)
  inside its vertebrae, and the heart, lungs and windpipe. There are also the aorta and the carotid, subclavian, iliac,
  femoral, brachial, popliteal and radial arteries, the liver, spleen, kidneys, stomach and intestines, and the
  shapes of the bones (skull, ribs, pelvis, femur, tibia, humerus...).
  - A bullet is followed through the body: through the visible body only (each box is shrunk by its `SkinInset`,
    so a shot that only clips the hidden box misses and carries on), part to part, losing power to flesh and bone
    (`power` per weapon: a pistol round goes through a chest, a pellet stays in).
  - What it passes through decides what happens:
    - the brain kills at once;
    - the lower spinal cord paralyses the legs (it drags itself by the arms);
    - the neck cord paralyses everything and stops the breathing;
    - the heart stops (out in seconds, dead soon after);
    - an artery bleeds fast, and near the skin it spurts with each heartbeat;
    - lungs and windpipe cut the oxygen (they cough blood);
    - liver, spleen and kidneys bleed inside;
    - a bone only breaks if the round meets it.
  - Blades open only what's near the skin. Blows land where you tap: a punch to the jaw knocks out, a bat to the lower
    back can crack the spine, and a blow on a cracked skull reaches the brain. Explosions throw fragments that are
    followed in the same way.
  - Death has a cause (brain, blood loss, no oxygen from no heartbeat or no breath), shown on the card and in the
    logs. Tests: `tests/anatomy.test.luau` offline, and shots on a real rig in `tools/test_game.luau`.
- **Physics** (`Physics.luau`): gravity is 120. It was 75, which felt floaty (Roblox's default is 196.2). Bodies
  now drop and hit hard, and jump power, launches, knockback and impact thresholds scale by
  `K = sqrt(GRAVITY / 75)` so throws still land where they did.
- **Graphics** (`build_place.py`): Future lighting, 2022 materials, a painted desert sky (three skybox faces drawn in
  `make_textures.py`), a warm atmosphere, colour grading, light bloom and sun rays. The renderer settings live in the
  place file, because a live server can't set them.
- **Map** (`MapBuild.luau`, `Traps.luau`, `Ambience.client.luau`)
  - Test Site 7 is a crash-test proving ground in the desert at golden hour. Around it: dunes, a ring of layered
    mesas, a stone arch, salt flats, power lines and a road running south.
  - Inside the fence: a hangar, a control bunker with a spinning radar, a water tower, fuel tanks, containers,
    floodlights and wrecks.
  - Traps: a dummy dispenser, a sweeper arm, a wrecking ball, a cannon and target wall, a drop tower, a long
    staircase, a trampoline, a launch pad, and a rocket crash sled that slams into a concrete barrier.
  - Ambience: blinking lights, the radar, drifting dust and tumbleweeds.
  - Terrain note: smooth terrain draws its surface about 2 studs above a fill's top, so every fill is sunk
    (`SINK`) to put the ground at y = 0.
- **Progress** (`Progress.luau`, `Data.luau`)
  - Levels and XP; cash; a shop with level gates.
  - A 7-day daily streak, playtime gifts, and 3 daily quests.
  - Saved in the DataStore `BonebreakData_v1`.
- **Client** (`StarterPlayerScripts`)
  - The look (`Ui.luau`): navy glass panels with an ink outline, chunky buttons with a lip they press into, a glint
    on buttons worth pressing, Fredoka titles, sentence case. `tools/test_game.luau` builds every widget.
  - HUD: level badge, XP bar and cash (top left; gains float up off the cash), toasts, a level-up banner, and the
    dummy card (top right): status and alert chips, health and blood, the body map, injuries.
  - Menus: four buttons on the left (Shop, Quests, Daily, Gifts) with a "!" and a wiggle when something is waiting.
    The shop shows weapons by tier (Starter, Common, Rare, Epic, Legendary).
  - A hotbar with 3D weapon pictures; tap-to-hit, plus a USE button and an aiming ring on phones.
  - Blood droplets and splats; wounds on the skin. Splats stay small, never merge into pools, and fade after
    about 7 seconds. Roblox's content-rating guide counts "pools of blood" as "a lot", which is 18+ only, and this
    keeps the game at "a medium amount" (a Moderate rating).
  - Bone-crack pop-ups, explosions and camera shake.
  - Procedural dummy animation: walk, limp, broken arms, stagger, and getting up from the exact pose they lay in.
- **Assets**: the sounds are real recordings (`tools/real_sounds.py`): 71 CC0 recordings from Freesound, each cut to
  its event, cleaned, levelled, sometimes layered, and packed into 5 sheets. Credits are in `SOUND_CREDITS.md`.
  The old synthesizer (`tools/ragdoll_sounds.py`) is kept but unused. The blood splats, the marker disc and the sky
  are drawn in code (`tools/make_textures.py`). All of them are uploaded through Open Cloud.
  - Audio is private to its creator until a universe is granted use of it. `upload_sounds.py` does that grant
    after each upload (asset-permissions API). Without it every sound in the game is silent.
  - `upload_sounds.py <sheet>` uploads one sheet. The encoder isn't byte-for-byte stable, so don't re-upload sheets
    that haven't changed.

## Tools

```sh
LUAU=/path/to/luau tests/run.sh                  # body + progress rules, offline
python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
python3 tools/run_luau.py tools/test_game.luau <version>   # cloud checks: compile, modules, rig, server start
python3 tools/build_place.py && ./tools/publish.sh          # publish live
python3 tools/diag_report.py [hours]                       # live logs as a readable report (build/diag.json)
python3 tools/preview.py <version>                          # render the map from a place version (build/preview)
python3 tools/lint.py                                       # flags Studio-only property writes (runs in build_place)
python3 tools/real_sounds.py && python3 tools/upload_sounds.py
python3 tools/make_textures.py && python3 tools/upload_assets.py
```

The Open Cloud key (injected by the session proxy, never stored here) can: publish places, upload assets, grant
asset permissions, run Luau execution tasks, read and write game passes (`game-passes/v1/.../game-passes/{id}`,
multipart `isForSale`), write universe and place settings (name, description, `:restartServers`), and query
analytics (`analytics-query-api/v1/universes/{id}/metrics`). It has no data-store or messaging scopes: the logs
are read by running Luau inside the place instead. The 8 old 2022 game passes were taken off sale on 2026-12-12.

Live servers refuse some properties that Studio allows (CollisionFidelity once stopped every dummy from spawning),
so `build_place.py` refuses to build while `lint.py` finds one.

Logs (`Telemetry.luau`) go to the DataStore `BonebreakDiag` in hourly keys. They hold:
- server and client errors folded to one line with their call stack;
- per-minute counters (hits and misses per weapon, rejected requests, bones broken, damage, rewards);
- performance every 30 s (server Hz, memory, network, dummy states);
- each player's device and FPS/ping;
- sampled lines that explain each hit or miss.

The cloud runner has no physics. Once per published version, the first live server with a player in it runs
`SelfTest.luau` far from the map, and logs what it measures to the diagnostics store.

## Planned

- Phase 2: crash cars, and ragdolling yourself.
- Phase 3: slow-motion replays, challenges, records and leaderboards.
- Monetization, later (the owner said to wait): game passes for exclusive toys that cash can't buy, and Cash packs
  (developer products, which need the key's `developer-product` permission). Mid-range prices, about 100-399 Robux.
  Reuse the 8 old 2022 passes (renamed, new icons and prices) rather than making new ones, since passes can't be
  deleted. Everything else stays earnable for free.
