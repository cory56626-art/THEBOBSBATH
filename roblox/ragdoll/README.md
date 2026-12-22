# Ragdoll Crash Site 7

![Ragdoll Crash Site 7](listing/thumbnail.jpg)

A mobile-first Roblox physics sandbox at a desert crash-test facility. This is the existing BONEBREAK experience.
The place, universe and player save keys stay the same.

## Living crew, driving, disasters and sound

- **Crew**. Hold F near a worker or use the prompt to invite them along. Meet the crew at the plaza, the west cafe and the east repair garage. Characters take shifts, stop to chat and look for shelter during weather warnings. Memories last for the current NPC's lifetime.
- **Driving**. Use E to drive, R to ride and Space or Exit to leave. On touch screens, use the seat prompts and the movement stick. Look for the pickup on the right at spawn, the roadster to the west, or Lou's gold delivery van. The van follows a loop with two stops. Hard impacts bend the bumper, shatter glass, reduce speed and can knock a wheel off. Drive through the east garage to repair your vehicle.
- **Disasters**. In a new server the first warning appears eight seconds after the first player arrives. The tornado follows nine seconds later. Flash floods, meteor showers and earthquakes follow with a 76-second break between events. Every player can participate. Head north up the stairs when the flood starts and avoid the orange meteor circles.
- **Sound**. Engine pitch tracks speed. Spatial crash, skid, rattle, glass and garage sounds share a 13-cue audio asset with wind, water, rain, thunder and tremors. See [recordings and credits](ROAD_CREDITS.md). The live experience already has permission to use asset 130647284400285.

## Sandbox

[Sandbox](https://www.roblox.com/game-pass/2123966668/Sandbox) costs 30 Robux once. Open the yellow button under Gifts to view the pass or use it. A purchase prompt appears only when the player explicitly selects Unlock. Roblox verifies the entitlement on the server. The user who owns the experience has access automatically. The eight historical passes remain unchanged.

The owner can place one personal pickup, one extra worker when the server has capacity, and 18 prop pieces on clear ground. The crate stack uses six pieces. The server chooses the position and checks for obstacles. Personal gravity pauses in a seat and in the low-gravity lab. Rain and time apply to the owner's view. The reset clears personal settings and creations, leaving vehicles and dummies in use alone. The free fleet and shared disasters remain available to everyone.

## Original facility

- **Glass run** — Run north from spawn over the blue chevrons to smash three gates in a row. The glass also reacts
  to fast-moving objects. The server waits until an opening is clear before putting a pane back.
- **Hangar 07** — Use the orange console to drop a test weight. Two failed supports will also bring down the deck.
  The server simulates the falling planks. Each client draws up to 60 short-lived fragments nearby.
- **Research division** — Ride Lift A in the hangar or Lift B inside Test Control. The lower level links the motion
  and optics labs. Connect all three violet relays to open a low-gravity jump room for everyone on the server.
  Look for a loose orange tile in the gallery to find the records room and its shortcut back to the plaza.
- **Dummies** — Curious, loyal, cautious and friendly traits affect how a dummy reacts to a crash, helps a friend
  or remembers a player who healed it. Memories last for that dummy's lifetime and expire over time.
  The focus card shows its current thought and friend number.

## Open and publish

Build with `python3 tools/build_place.py` or open the supplied `.rbxl` in Roblox Studio. The map appears when
you press **Play**. Test both elevator stops with two players and check window resets on a phone-sized screen.
Use **File → Publish to Roblox As…** and select the existing start place **11697807657** in universe **4143610457**.
Using the same experience preserves access to player saves and private audio.

The experience is named **Ragdoll Crash Site 7**. In [Creator Dashboard](https://create.roblox.com/dashboard/creations/experiences/4143610457/overview), you can upload [the 16∶9 thumbnail](listing/thumbnail.jpg) and
[the square icon](listing/icon.png), then select the new thumbnail once approved.

The optional Open Cloud commands below support a managed proxy or a `ROBLOX_OPEN_CLOUD_API_KEY` environment
secret scoped to this experience. Keep the value out of source control. A Git push alone does not deploy to Roblox.
The place file, title change and thumbnail submission are separate operations. The thumbnail command leaves existing
active thumbnails intact.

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
  - Look (`Characters.luau`): 21 characters, each a real 3D body with its own clothes, face and stuff: the crash
    dummy, ten site workers (scout, courier, barista, clerk, mechanic, engineer, porter, driver, inspector, spotter)
    and ten odd ones (skeleton, zombie, robot, astronaut, wooden, gingerbread, snowman, Santa, scarecrow, gummy).
    A body is 15 skinned mesh parts that bend smoothly at the joints. `Characters.STUFF` says what each one is made
    of: how heavy, bouncy, slippery and tough it is, and what comes off when it's hit.
  - Faces (`DummyFace.client.luau`): eyes that look at you, blink and dart around, brows and a jaw that move with
    how the dummy feels (calm, wary, scared, angry, in pain, out cold), and with what it says.
  - Marks (`Bits.luau`, `Wounds.luau`, `Skin.luau`): holes, cuts, soot and bruises sit on the real surface of the
    body, and what flies off suits the character: sparks, wood chips, crumbs, snow, straw, jelly, or a little blood.
  - Reactions: hurt dummies clutch the spot that was hit (`DummyAnim.client.luau`). They grunt on hits, scream when
    a bone goes, wheeze when they fall and groan as they get up or lie there. Footsteps play from each foot.
- **Weapons** (`Weapons.luau`, `WeaponModels.luau`, `Combat.luau`): Fists, Grabber, Bat, Pistol, Medkit, Sledgehammer,
  Grenade, Katana, Shotgun, Gust Gun, Rocket Launcher. The server decides every hit.
- **Anatomy** (`Anatomy.luau`, `Bones.luau`): every dummy has a hidden human anatomy, laid out in each body part's
  own space and stretched to its size. Inside are the brain and brainstem, the spinal cord (neck, back and lower back)
  inside its vertebrae, and the heart, lungs and windpipe. There are also the aorta and the carotid, subclavian, iliac,
  femoral, brachial, popliteal and radial arteries, the liver, spleen, kidneys, stomach and intestines, and the
  shapes of the bones (skull, ribs, pelvis, femur, tibia, humerus...).
  - A bullet is followed through the body: through the flesh only (`Anatomy.flesh`: a box per body part that leaves
    out hats, skirts and loose cloth, so a shot that only clips a brim carries on), part to part, losing power to
    flesh and bone (`power` per weapon: a pistol round goes through a chest, a pellet stays in).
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
LUAU=/path/to/luau bash tests/run.sh                       # offline rules and social memory
python3 tools/build_place.py && lune run tests/site.luau   # Lune 0.11, simulated input and collisions
python3 tools/build_place.py --test && PUBLISHED=false ./tools/publish.sh build/place-test.rbxl
python3 tools/run_luau.py tools/test_game.luau <version>   # cloud checks: compile, modules, rig, server start
python3 tools/build_place.py && ./tools/publish.sh          # publish live
python3 tools/listing.py rename                            # update the root place title
python3 tools/listing.py thumbnail                         # submit homepage image for moderation
python3 tools/diag_report.py [hours]                       # live logs as a readable report (build/diag.json)
python3 tools/preview.py <version>                          # render the map from a place version (build/preview)
python3 tools/lint.py                                       # flags Studio-only property writes (runs in build_place)
python3 tools/typecheck.py                                  # checks every script against Roblox's own classes (~2 s)
python3 tools/live.py script.luau --version N               # runs a script on a private server, with real physics
python3 tools/motion.py script.luau --version N -o out.mp4  # films ragdolls on such a server, drawn with the real models
python3 tools/real_sounds.py && python3 tools/upload_sounds.py
python3 tools/make_textures.py && python3 tools/upload_assets.py
```

The publishing commands need Roblox permissions for the specific operation. The root place name uses
`universe.place:write` and thumbnail submission uses `universe.thumbnail:write`. Running the cloud tests also
requires Luau execution access. The scripts use the configured universe and place in `tools/place.json`.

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
