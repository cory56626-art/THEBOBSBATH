# Backrooms (test room for Remainder)

Everything in here is new: nothing comes from any older game. All rights reserved.

You wake up in the yellow rooms holding a camera. Remainder is in there. He can't hear you and he can't smell you. He can only see, with eyes nobody can see. The instant he sees you he runs, screaming. Touch = caught.

- `src/shared` rooms, his movement (baked from the approved run and walk in `../remainder`), the one clock his feet, sound and position share
- `src/server` puts the rooms up, runs his brain, wakes people up, writes play notes to the DataStore `BackroomsTapes` (no names)
- `src/client` his body (`Him.luau`) and the weight in it (`Loose.luau`), the sound (far quieter behind a wall), the camera in your hands, the lamps, the screen
- `tools/build.sh OUT.rbxl` builds it. `tools/cloud.py publish OUT.rbxl` puts it live, `--save` keeps it as a version nobody plays
- `assets/ids.json` everything uploaded to Roblox

## How he thinks (`src/server`)
He has eyes and nothing else. He never knows anything he hasn't seen, never sees through walls, and running or walking near him makes no difference.
- `Brain.luau` what he does. Sees you: runs that instant. He comes straight, or round the other side when playing it out in his head says that gets you sooner. You go round a corner: he works out which way you must have gone and keeps running there, looks, tries the next likeliest. After 5.6 s of that he stops dead, looks round, then hunts at a lope (`prowl`)
- `src/shared/Look.luau` which way his head points while he looks for you. The server sees where it says (96 degrees to each side of his face) and every screen turns his head and shoulders the same way, so what you see is what he sees. Behind his back you are safe until you touch him
- `Mind.luau` where he thinks you are: 160 guesses that run the way scared people run. Seeing an empty place strikes guesses out, seeing you pulls them together, and places people went before count more
- `Ways.luau` the map in his head: what lies within 100 studs of each square, worked out when he needs it. `warm` gets it ready ahead of him, `study` learns how the whole place hangs together during a server's first minute
- `Roam.luau` the place is huge and there is only one of him. When nobody is near him and nobody can see him, he turns up somewhere else, out of sight, 60 to 86 studs from whoever has had peace the longest, with a rough feeling for where they are. He still has to see them himself
- Wet feet (`src/shared/Wet.luau`): come out of the pool rooms and you leave prints on the carpet for a good 40 seconds, and he can see those. He takes the freshest one he sees as the place you were and the way you went, and goes from one to the next (`Brain:tracks`). Stand on the dry tiles for 13 seconds first and there is nothing to see. `tests/prints.luau` plays it out
- What beats him: breaking his line of sight more than once in a row, staying behind him, and corners (he turns wide at speed)

## The map
- One big building with real edges, the same every time: 1440 by 1440 studs, 14,400 squares of 12. The user asked for big, **not endless**
- `src/shared/Rooms.luau` works it out from `SEED`, in 100 pieces of 12 by 12 squares, each made the first time somebody needs it. Every square can be reached and there are two ways out of everywhere. Another seed is another building
- `src/server/Build.luau` puts up only the carpet, the ceiling and the water. `src/client/Halls.luau` puts up the walls and lamps near you and wherever you can see, and takes down what is behind you, so about 200 walls are up at a time out of 15,000 (in the pool rooms 300 to 900 pieces)
- `lune run tools/map.luau OUT.json` checks the building and writes it down for drawing

## The pool rooms
Four areas inside the big building: white tiles, still water, archways, wells that go down and down. **Nothing lives in there and he can't go in.** You find them by walking, and hear the water first.
- `tools/pools.py` draws the floor plans, one letter a square, into `src/shared/PoolMaps.luau`. `src/shared/Pools.luau` turns them into walls, steps, archways, wells and water; `Rooms.wet(x, z)` says whether a spot is one of them
- `tools/arches.py` makes the archways and columns as single shapes, `tools/fetch_shapes.py [lune] pool|street|finds` fetches uploaded shapes back from Roblox into `assets/Pool.rbxm`, `assets/Street.rbxm` and `assets/Finds.rbxm`. `tools/pool_textures.py` draws the tiles
- The water is Roblox's own (`Build.luau`), 0.6 studs under the dry floor: ankle deep (you go at 0.9) or waist deep (0.72). People wade, they don't swim
- **Every room has its own light** (`light` in `tools/pools.py`, `Glow.kinds`): *day* is sun through a hole in the ceiling with bars across it, and no sky above; *glow* has no lamps, only the water, lit from the bottom; *amber* is the one room where that is the wrong colour; *dim* is a few warm lamps and the rest dead; *dark* only has what comes up out of the well. `Mood` turns one into the next as you walk through a doorway. The sun shines from 14 studs above the ceiling, so the edge of the hole and the bars throw real shadows (`sunLamp` in `src/client/Halls.luau`).
- What it costs: a lamp that shines all round counts as three when shadows are handed out (`Lamps`), and the light of the water only moves on walls and ceilings you can see (`Halls.step`). `tests/play/glow.luau PART OF` stands in every room once and counts.
- How much light each lamp gives is in `src/shared/Glow.luau`. `tests/light.luau` works out how bright that comes out on a screen, with numbers measured from a recording on an iPad (30 December): a lamp hardly fades inside its range and they add up through walls, so tall rooms need lamps that reach further, never stronger ones. The bloom is off near the pool rooms
- `src/client/Mood.luau` the pale light, the light off the water, what the water mirrors (it can only mirror a sky, so the sky is a picture of a tiled ceiling with lamps), the water you hear through the doorway from 70 studs. `Ears.walk` your feet on tiles, ankle deep, waist deep. The recordings of water are real ones from the library Roblox gives every game (Pro Sound Effects), played by their numbers
- Run in there while he is after you and he comes as far as the doorway: stops dead, walks the last bit, stands and looks in after you for 5 to 9 seconds, and goes away again (`prey.wet` and `door` in `Brain.luau`). He doesn't see people who are in there, he never turns up near them, and no camera ever lands in there

## The street and the house
Two of the user's photos, as one big place in the middle of the map: a road with kerbs and street lamps through a giant yellow room, a heap of white fridges on it, and at its end a room with a lawn and the whole front of a house indoors, porch light on, windows black. It is flat, and he chases you there like anywhere else. There are 14 ways in, and the front door of the house goes through to the yellow rooms.
- `src/shared/Street.luau` says where everything in it stands: walls, lamps, floors, what is solid, what is only low. `Rooms.luau` puts it into the map as pieces (4,5), (4,6) and the yard (4,7), and `Halls.luau` draws it
- Low things (kerb stones, the white chair, fridges lying down) block feet and not eyes: `low` in `Place.luau`. He has to go round them too, but he can reach over them. `tests/street.luau` (`PART=1` to `3`) looks for spots where he can't get you, for pockets he could get stuck in, and runs rings round the fridges
- `src/client/Glass.luau` the ceiling lamps in the black window: they move when you do, like a mirror
- `tools/street_shapes.py` makes the shapes, `tools/street_textures.py` draws the road, the lawn, the concrete, the boards and the enamel. All made from scratch, nothing from outside

## The places to find
Four pictures from the user, built into the map (`src/shared/Finds.luau`): each is a big room of its own inside one piece, with its own walls, lamps, floors, colours of light and loose things. `Rooms.luau` cuts it out of the yellow rooms and keeps its ways in open.
- **The pits** (piece 8,4): Room 14D from Kane Pixels' "Pitfalls" ([wiki](https://kane-pixels-backrooms.fandom.com/wiki/Room_14D)). 5 x 7 square pits, thin bridges, a wooden door at the far end with green light in it. Nothing lives there, so he can't go in (`Rooms.wet` counts it with the pool rooms).
- **Under the pits** (6,8): Room 14D-22A ([wiki](https://kane-pixels-backrooms.fandom.com/wiki/Room_14D-22A)): greener, dimmer, columns at random, the dark square hole you came out of high in the wall. You fall into a pit (`Finds.fell`), it goes black, you land, and you lie there. He can come here.
- **The green light** (`Finds.through`): walk into it and you are somewhere else (`Spots.beyond`: big hall, column forest, street, arches, pile, courtyard), never the same place twice in a row. The server moves you, for everybody, not only the owner.
- **The arches** (3,2): the long room from the building in the first Backrooms photo ([ghosting.tv](https://ghosting.tv/en/footage/backrooms-original-photo/)), on the Level 0 page as the arch variation. Two dark lines on the wall, a bin and a bucket.
- **The pile** (2,5): the Furniture Pile Room, first thing inside the Kelowna Branch in the film ([wiki](https://kane-pixels-backrooms.fandom.com/wiki/Kelowna_Branch)). The person in the picture is left out.
- **The courtyard** (7,1): no page is exactly this; the nearest is Level 188 ([wiki](https://backrooms-wiki.wikidot.com/level-188)). Five storeys of black windows round a hole with a white fence. The hum of the lamps is gone there. No figures in the windows.
- `tools/finds_shapes.py` makes the shapes (and `src/shared/Middles.luau`, `assets/finds.json`), `tools/finds_textures.py` the plaster, wood, cloth and the two recoloured papers. All from scratch, nothing from outside.
- Checks: `tests/finds.luau`, `tests/play/finds.luau`, `cloud.py run tests/nooks.luau VERSION`.

## The look
- Light: Roblox's `Realistic` with `Future` shadows, set in `default.project.json`, because a game's own scripts may not write it. `Mood.luau` does the rest, and the test menu has Darker, Normal and Brighter for the lamps
- The bumps and the shine of wallpaper, carpet, ceiling and tiles are made by `tools/materials.py` and sit ready-made in `assets/Papers.rbxm` (`tools/papers.py`), because game scripts may not write those either. `src/shared/Paper.luau` hangs copies of them up
- `tests/rights.py` goes through everything our scripts set and call and says what a game script isn't allowed to: two of those got as far as a real server before

## Your own body
R6 only, at the user's wish, whatever body somebody has on Roblox: the server builds it from their clothes and colours (`Main.server.luau`). In first person you see your arms and hands while you walk and run, and your chest and legs at an ordinary look down, not only straight down (`src/client/Body.luau`). It is a copy only on your own screen, because Roblox hides the real one in first person. Head, hats and anything that would get in front of the camera are left off. It makes way for `Limp.luau` when he has you. `tests/play/body.luau` checks it

Every copy of a body is in the collision group Ghost, which the server sets up and which goes through everything. `CanCollide = false` is not enough: the Humanoid in the copy makes its chest solid again. It then stood in your back when you looked all the way down and shoved you along, 40 studs a second instead of 23. `python tests/shove.py VERSION` runs the real thing on Roblox and checks that it never pushes.

## Walking and running
`src/client/Legs.luau` decides: Shift while it is held, the Run button or a gamepad's left stick until you stand still. Roblox also tells a button about a finger that only slides over it while you look around, so a finger counts only if it came down on the button. Opening the chat or leaving the game lets go of everything. Every 15 seconds the notes get a line with how much you ran, the fastest you really moved and how often a finger slid over the button: anything over about 24 means something is wrong.

Every piece of the building has its own electricity (`src/shared/Power.luau`). `src/server/Switch.luau` decides when it fails, `src/server/Boxes.luau` hangs up the breaker boxes. Where it is dark Remainder only sees you from 15 studs, unless your flashlight is on. Six times out of ten he brings a blackout with him, and it follows you. People who are near each other share one clock (`Switch:had`), so it gets dark about ten times in 43 minutes no matter how many of you there are; it used to be 28 for two. `tests/power.luau` and `tests/play/dark.luau` check all this, `tests/light.luau` how bright things come out.

C or the Crouch button puts you on your knees: slower, quieter, and small enough for the crawl holes (`CRAWL` in `src/shared/Rooms.luau`), which are walls to Remainder. Behind a low wall he can't see you then until he is right at it (`Place.over`). Q and E or the two Lean buttons (left and right) look round a corner (`src/client/Lean.luau`) while your body stays hidden. `tests/play/low.luau`, `tests/stance.luau` and `tests/crawl.luau` check it.

One clock drives your legs, arms, head and steps (`Gait.luau`), and everybody else sees the same walk on you (`Others.luau`, which takes over from Roblox's own animations). Your hands only come into the picture at the front of each swing.

The buttons of breakers, doors and bottles only show when nothing is between them and your eyes (`src/client/Ask.luau`), and the server checks that again. `tests/play/reach.luau` goes round every single one.

The flashlight (F, Y on a gamepad, or the button) has no battery. While it is on your own body throws no shadow (`Torch.shade`): your arm swings through the light, and its shadow jumped about on the far wall. `tests/play/shade.luau`. `Torch.luau` holds it in your right hand and tells the server, so others see yours. `tests/play/body.luau` checks how much of the picture your arms and the flashlight fill.

Your steps are put together live from a few recordings out of Roblox's own sound library (`Feet.luau`), a different mix for each floor. `Ground.luau` knows which floor is where (`tests/ground.luau`). Your heart is made from the same recordings. Every recording that isn't ours is listed in `assets/outside.json`, and `tools/safe.py` refuses any other.

Running takes breath (`Pace.breathe`): 12 seconds flat out, 8 to get it back, and the first 3.5 seconds of a chase cost nothing. `tests/play/tape.luau` checks this, the adrenaline, the footprints and the tape's length.

## The tape
Under NO SIGNAL it says how long this tape was and your longest one. `src/server/Best.luau` keeps the longest in the DataStore `BackroomsBest`.

## Which way round things are
Roblox turns every model it is given half round. `tools/shapes.py` therefore hands them over turned half round already. `tests/way.py VERSION` shoots rays at every one of them on Roblox's servers and compares: run it after any new model. For a while all of them were the wrong way round in the game (doors hung on their knobs, the flashlight pointed backwards) while the page in `web/` looked right.

## Doors
Rarely more than one or two in a piece, most of them between a hallway and a room (`LEAF` in `src/shared/Rooms.luau`; the user found the 1,900 there used to be far too many), and so do the house and the green light. `src/shared/Doors.luau` is the list everybody shares, `src/server/Keeper.luau` decides who may open or shut one, `src/client/Hinges.luau` swings them, `src/client/Ask.luau` is the button and `src/client/Creaks.luau` the sound (made of recordings the game already had). A shut door stops every look. Walking, Remainder opens it; when he is after somebody he goes straight through it in one go, and it stays broken until nobody has been near for a while. The shapes are made by `tools/doors_shapes.py`, which also sends a ray through every spot of the leaf to see that there is no hole. `tests/play/doors.luau` and `tests/doorway.luau` (on a real server) check it all.

## How he finds you
- **Your flashlight** (`Brain:glows`): in the dark he sees its light move on a wall, even when he can't see you, and comes to look. Turned off, he knows nothing. `tests/glow.luau`.
- **A feeling** (`Brain:feel`, `FEELS` in `src/server/Roam.luau`): while a visit goes on without a trace of anybody, he gets a rough idea of where somebody is, a better one each time. Before this, he came twice to two people who played for six minutes and never found either of them.
- **He waits for you** (`AMBUSH`): half the time he turns up ahead of you, in the dark where you are walking to, and only stands there.
- **The way out** (`flight` in `src/server/Brain.luau`): in a chase he works out where you will be in one, two and three seconds, and goes there if that is quicker. About 4 in 10 chases are still got away from (`tests/chase.luau`).

## Rooms with something in them
- `src/shared/Scenes.luau`: sixteen corners with furniture, and in each of them one thing that is wrong. Nearly every ordinary piece of the building has one; `Rooms` picks a corner where two walls meet, outside the hallways, with a way past. To add one: another `scene(...)`, drawn for the north west corner of a 12 stud square. Whatever is in the way needs a `p.low(...)`, or he walks through it.
- **Almond Water** (`src/server/Bottles.luau`): a bottle next to two in five of them. Drinking one gives you all your breath back. The server decides who gets it, and it is back after four minutes when nobody is near.
- `tests/play/scenes.luau` checks both. "Next odd room" in the test menu goes through all sixteen.

And there is a little blood in ten places (`src/shared/Stains.luau`), dry, all of it flat squares, mostly where the lamps never work. Three of them have a trail that goes up to a wall and ends there. Test: `tests/stains.luau`.

## The Familiar
Somebody you know joins, and isn't who they look like.  The idea is as old as doppelgangers; what it does, how it moves and how it ends are our own.
- `src/server/Familiar.luau` is its head. It plays like somebody on a phone: one thumb turns the picture in swipes (`eyes`), the other has the stick all the way over or not at all (`go`). It has errands (`next`): along with you for a while, standing about, off on its own where you can't see it, over to some wall to look at it, once round you. Then it comes running after you. Its light is on most of the time.
- It ducks up and down and flicks its light to say hello, answers when you do it, sneaks when you sneak, and makes room when you stand in it. Coming close never sets it off. When Remainder comes it runs with you, and it doesn't turn until 14 seconds after he has gone. He never takes any notice of it: that is how you can tell.
- After 40 to 90 seconds it waits for a bad moment (`chance`: out of breath, alone, dark, a dead end) and asks for less every second. It gets ahead of you and walks towards you, its light goes out, and it only looks at you (`stare`). Stand still and it goes on looking, 11 to 19 seconds. Walk or run away and it turns at once: far too tall (`src/shared/Tall.luau`), the colours gone out of it, and as fast as you, for 25 seconds at most.
- `src/client/Familiar.luau` shows it. While it pretends it goes through `Others` like every real player. Its end is filmed there too: your camera falls, and what walks off looks like you.
- It looks like a friend of yours who isn't here (`friendOf` in server Main), or like somebody who is if you have none. Only the one whose friend it is gets a banner at the top, the same as Roblox's own (`Screen.joined`; measured on the pictures in [their announcement](https://devforum.roblox.com/t/updates-to-invites-joining-friends-just-got-easier/2729692)). For real people Roblox does that itself. It never writes in the chat.
- First one after 5 minutes. Never in the pool rooms, the pits or the courtyard.
- `tests/familiar.luau` plays out a few dozen visits (about 3 in 10 get away; a third argument prints one visit, twice a second), `tests/play/familiar.luau` with PART=1 to 4 goes through all of it on a screen.

## The Still Life

There is one, and he lives in the Abandoned Office. He never leaves it, and the other two never go in there (`Place.wet` is true for the whole office).

- **He stands.** At the far end of a long hallway, smiling, looking at you. Nothing happens as long as you leave him alone.
- **You look closer.** Zoom in on him (`Still.stared`, `src/client/Still.luau`) and he starts to walk. One walk for every speed there is (`src/shared/Still`), from 4.35 to 24 studs a second in 3.0 seconds. You run 23.
- **He screams** from 9.5 studs a second on, without a gap, with his mouth wide open. His steps and his scream are put together live from recordings in Roblox's own library (`src/client/Howl.luau`, `Howls.luau`): one sound per step, so they always land with his feet.
- **How he thinks** (`src/server/Still.luau`): he runs to where you will be, not to where you are, and takes the other way round when that gets him in front of you. Doors break at once. When he loses sight of you he runs on to where you were last, looks round the corners you could have taken, and goes back to standing when he can't find you.
- **The end** (`src/shared/Grip.luau`, made by `still/source/kill.py`): his hand closes over your head, he lifts you up to his face, swings you round and down. The lens follows a track of its own, so you never see your own body.

`tools/still.py` turns the movements into numbers, `tools/body.py still` fetches his body from Roblox. Tests: `tests/still.luau` (his brain, many chases), `tests/play/figure.luau` (a whole round in the real game), `tests/play/onlooker.luau` (the same, seen by somebody else), `tests/figure.luau` (on Roblox's own servers).

## The owner's test menu
A small "Test" button at the top (or the T key, then a number) that takes the owner straight to a place: `src/server/Spots.luau` has the list, `src/client/Menu.luau` draws it. **Only whoever owns the game and the people they have let in get it**: that list is kept by the game itself (`tools/testers.py add ID`), never in these files, and the server asks it again every time: nobody else is sent the list, so nobody else has a button, and the server asks who you are at every tap. `tests/play/menu.luau` (`PART=1` to `4`) presses everything, and has somebody else try. The list scrolls, and it fits any screen (`Menu.sizes`: two next to each other on a small phone, three everywhere else); your other buttons are out of the way while it is open. Its first entries are the people who are here: one press and you stand next to them (`Spots.beside`: solid floor, no wall in between, in front of a crawl space if they are in one). `tests/play/beside.luau` tries that all over the building

What the owner and the testers write in the chat goes into the notes of their session (`src/client/Said.luau`, `src/server/Tapes.luau`), so the owner can read it later. Nobody else's chat is ever kept. Testers are told when they come in, and `/nolog` turns it off for good.

## When he comes
Most of the time he isn't there at all, so you can walk about and look at things (`Roam.luau`). The user: "You can't ever explore anything because the Remainder comes in, 50 seconds into the dang game and u die." Their own play log of version 148 showed him 78 studs away after 20 seconds and on them 11 seconds later.
- **First time**: 150 to 240 seconds after you join (`QUIETEST`, `QUIET`; it was 12 to 18 for a day, a misunderstanding). He turns up 92 to 150 studs off, out of sight, with only a rough idea where you are (`VAGUE`), and half the time he is simply standing there
- **He leaves again**: 17 seconds after he lost you (`HUNTS`), after he has had you, or after 70 to 110 seconds without finding anybody (`STAYS`), and only when nobody can see him go. While he is away he stands in the corner of the building farthest from everybody, without a sound
- **Peace afterwards**: 130 to 210 seconds after a chase or a death, 70 to 120 when he was only somewhere near, 40 after you come out of a pool room. Everybody has their own; join while he is after somebody else and he still doesn't come for you before your time is up
- Your next tape starts 50 to 150 studs from where the last one ended, so you can go on with what you were looking at
- Measured (`tests/pace.luau`, 13 games of 15 minutes): first chase after about 4 minutes, two chases in ten minutes (it was two a minute), nothing near for 93% of the time (44%), and a so-so runner gets away about every second time

## How he moves
- `remainder/source/gait9.py` the run and the creep. The user found the one before (`gait8.py`) too fluid and asked for the Headhunter's stiffness, so his chase was gone through frame by frame: the trunk is one block that hardly bends, the head drops 9% of his height on a landing (it was 16), legs come through nearly straight like posts, and the free arm swings from the shoulder in one piece like a hook, gets there early and waits. No limp. The right hand is always out in front, reaching for you: it was gone once, and missed. The steps land when they always did, so the sound still fits. `gait7.py` is the walk
- `src/client/Loose.luau` adds what no clip can know: arms, hands and fingers trail when he turns and swing on when he stops, he leans into corners, planted feet stay where they are, hands brush the carpet and never go under it. Off while he has somebody in his hands, except the arm that hangs free
- `tests/play/moves.luau` + `moves.py` measure it: sliding feet, hands in the floor, jerks

## Free animations looked at (31 December), none of them in the game
The user asked for free ones to judge. Eight were filmed on his own body with `tools/onhim.py` (puts a clip on his skeleton, finds a loop in it) and `web/onhim.cjs` (films it in the web copy). Nothing goes in before the user has said yes to it.
- [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) 1 and [2](https://quaternius.com/packs/universalanimationlibrary2.html) by Quaternius, CC0 (no credit needed): `Zombie_Walk_Fwd_Loop`, `Zombie_Scratch`, `Sprint_Loop`
- [100STYLE](https://www.ianxmason.com/100style/) by Ian Mason, CC BY 4.0: free for games **with credit** ("The 100STYLE Dataset - Ian Mason"): `HandsBetweenLegs_FR`, `Drunk_FR`, `Roadrunner_FR`, `WildArms_FR`, `InTheDark_FW`. Single clips came from a [copy on Hugging Face](https://huggingface.co/datasets/codepawl/100style-glb)
- Not usable: Bandai Namco's motion dataset (not for commercial use)

## Loudness
- On 2026-12-30 the user asked for a raw scream, everything of his way louder, and way quieter behind walls. Same room, as a tablet plays it: the chase 5 dB louder than it was, his walk 5 dB (4 m) to 14 dB (20 m) louder. Behind a wall he is 18 to 25 dB quieter than in the same room; it used to be 3 to 7. Measured on what `Ears.luau` really plays, recorded from the web page
- The chase is at the top of what a game can play. Turning `LOUD` or `VOICE` up only squashes the steps flat. The way it got louder: `louder()` in `tools/deep.py` takes room from the lowest two octaves, which a tablet can't play, and gives it to the same boom an octave or two up
- A wall works before the lid (`WALL` in `Ears.luau`). After it the lid would turn him straight back up, which is what used to happen
- The scream is the approved one, `remainder_scream_v2_loop`, with nothing over it. The muffled one (v3, `remainder/source/sealed.py`) was 72448219616574
- The steps before `louder()`: run 71544236823883, walk 100128985303093, prowl 100856155211224, slam 81644974704391, tread 87217509599235; their volumes were 3.6, .6, .6 with 5 dB of mids on top
- The footsteps are bass boosted (`BASS` in `tools/sounds.py`), approved by the user, so keep it. The walk keeps more of its bass than the run: with less it sounded like gunshots, which the user hates. The kill has the same boom (`tools/ending.py`)

## Speed and loudness
- You: `src/shared/Pace.luau` (walk 12, run 23 studs a second). The moment he comes for you, adrenaline: 28 for 3.5 seconds, gone after 6.5, and not again for 25. Before that a so-so runner got away 10 times out of 73, and a chase usually lasted 6 seconds (`RUSH=0` with `tests/chase.luau 23 hide` shows it); now 34 out of 100 and about 9 seconds. Him: `tools/pace.py` (run 25.2, and the game plays all of it at 24.5: `Beat.FAST`, the user's number; hunting 14.1, walk 3), then `tools/bake.py` and `tools/sounds.py`
- He is quicker than in the test videos because his strides are longer and come sooner, not because a recording is sped up. Every footstep is the approved recording at its own pitch
- `tools/ready.py 100` before publishing: a sound Roblox is still reviewing plays as silence

## Rules
- Approved, don't change: his footsteps and when they land, the voice under the scream, the instant chase
- He can't hear or smell. He has no mouth. The scream is raw all the same: the user wants it that way. His eyes can't be seen
- The kill (`src/shared/Kill.luau`): off the floor and up to his face, silence, the floor, dragged off by one leg, an empty hall, and then he comes back for the camera. It is worked out from where he touched you, the same on the server and on every screen. `src/client/Limp.luau` moves the body, `tools/ending.py` makes its sounds, `remainder/source/kill6.py` is his movement
- Everything of his is as loud as it goes in the same room, and far quieter with a wall between you
- He is all black, no face
- The closer he gets while he runs, the more his long right hand comes for your face (`Him.luau`, from 26 studs). The user missed it when it was gone: keep it
- No entities in places that have none
- Nothing from outside (Roblox's marketplace or anywhere else) goes in before the user has said yes to it; then it is written down in `assets/outside.json`. `tools/safe.py` checks every file before `cloud.py publish` lets it go to Roblox: every script is ours word for word and where it belongs, nothing in there is of a kind we don't use, our own code doesn't fetch, sell or send anything, and everything it uses is approved by Roblox and either ours or said yes to. What it can't check counts as wrong. `python tools/safe.py live` checks what is live right now. After changing it: `python tests/safe.py` (80 ways to sneak something in, all have to be caught)
- When the game gets scarier, bloodier or anything else the content ratings ask about, tell the user to answer them again (Creator Dashboard, Content ratings). Only they can

## Checks (Lune 0.10.5 or newer; run from this folder)
- `tests/play/lives.luau run|stand MINUTES SEED` plays whole lives with both halves of the game in a pretend Roblox (`PLACE=file.rbxl`)
- `tests/pace.luau GAMES RUNS` (`PART=1` to `4`) how long until something happens, how much of the time nothing does. `tests/play/late.luau SEED` somebody joins: is it really quiet until he is here, and does he never turn up in plain sight? `tests/play/two.luau` a second person joins, gets caught, leaves. `tests/play/lamps.luau` how many lamps burn and walls are up. `tests/play/holes.luau` (`PART=1` to `3`) sprints about and looks for walls that aren't up yet. `tests/play/film.luau SEED OUT.json` what the camera saw
- `tests/play/stage.luau OUT.json` five shots for a video (walk, creep, sprint, corner, stop) with his real movement and sound, frame by frame
- `tests/play/legs.luau` (`PART=1` to `4`) fingers, keys and a gamepad: do you run when you ask for it, only then, and never too fast?
- `tests/kill.luau` kills people all over the place and checks every one of them. `tests/corners.luau SEED` catches people pressed against a wall or among the fridges: before 31 December his last steps back to the camera cut through a wall in 4 of 100 of those, now in 1 of 1000. `tests/play/film.luau SEED OUT.json 10 [other]` writes down what the camera sees of one, ten times a second
- `tests/chase.luau 23 hide|runner|loop` an hour of games against a so-so runner or a good one (`PART=1` to `4`: a quarter each, to run four at once). `tests/circle.luau` nobody he sees beats him by running in circles. `tests/find.luau` how long he takes to find somebody. `tests/ways.luau`, `place.luau`, `clips.luau` the map in his head, finding the way, his movement against the approved videos
- `tests/far.luau` he wants to go somewhere he knows no way to: until 31 December he searched the whole map for one 60 times a second (35 ms and 3 MB each time), now once, and then he thinks of something nearer (`Brain:blocked`). `tests/mem.luau` how much memory he needs over many games (240 MB at most, it was 3.7 GB in the tests). `tests/ends.luau SEED` where he stands after a kill
- `tests/pools.luau` (`PART=1` to `4`) chases to the pool rooms: he never sets foot in one. `tests/play/pools.luau` (`PART=1` to `4`) somebody walks through each of them: floors, walls, sounds, light. `cloud.py run tests/water.luau VERSION` the same on Roblox, `cloud.py live tests/wade.luau VERSION` a real avatar in real water
- `cloud.py run tests/real.luau VERSION` every piece on Roblox's machines. `cloud.py run tests/yard.luau VERSION` the same for the street and the house, and whether his map and the real shapes agree. `cloud.py live tests/watch.luau VERSION` a real private server
- `web/` the game as a page in a browser, for trying it without Roblox: `python3 web/build.py OUTDIR` translates our own Luau files to JavaScript (`tojs.py`), `rt.js` stands in for the bits of Roblox they use, and `draw.js`, `baker.js` and `snd.js` draw, light and play it. Pictures, sounds, `three.min.js` and `body.bin` (`web/body.py`) go next to it and are not in here. `web/tests/same.luau` and `same.cjs` ask both the same questions: same map, same kills, same poses, to four digits. The light, the water and the plain grey body are stand-ins; what it looks like on Roblox has to be looked at on Roblox
- `tools/bake.py` needs `../remainder/source/web/lampsC.json` and `lampsD.json`, which `../remainder/source` makes

## Settings, the VHS filter and the camcorder

- `src/shared/Wishes.luau` says what there is to set (switches, sliders, keys) and turns anything a player sends into something that works. `src/client/Options.luau` is the panel (button next to the clock, or Tab), `src/client/Keys.luau` is the only place that knows which key does what, `src/server/Kept.luau` keeps it for next time.
- `src/client/Vhs.luau` is the picture filter (pictures made by `tools/vhs_textures.py`), `src/client/Motor.luau` the camcorder's buzz. Every sound in the game hangs under one of the groups in `src/client/Mix.luau`, and each group has a slider: everything, the buzz (40% at first, all the way down is off), monsters, footsteps. The filter can be switched off; the blur goes by itself when the frame rate drops.
- Some doors are locked (`LOCK` in `Rooms.luau`). Everywhere still has two ways out without them: `tests/locked.luau`.
- Lamps with `far = 3` are lit however far away you are (`Lamps.luau`), so a hallway isn't dark at its far end: `tests/play/across.luau`.
