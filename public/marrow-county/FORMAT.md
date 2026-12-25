# Marrow County test view: the shared format

A web page that runs Marrow County's own code and draws it with simple shapes, so the test player can be watched
in a browser that has no WebGL. Two halves, joined only by the **Frame** object below.

    run/    the game itself: Luau in wasm, a stand-in for @lune/roblox, the pretend engine, input, the self-driving player
    view/   drawing: 2D canvas only, no WebGL
    data/  static data written ahead of time (ground heights, the place file as JSON)
    index.html, app.js, hud.js the page, on-screen text, buttons, joining the two

Plain ES modules, relative paths, no build step, no outside requests. Must work in Chrome and in Safari on an iPad.

## Conventions
Roblox space: right-handed, Y up, a camera looks along its own -Z. Studs. Colours are 0..1.
`cf12` is what CFrame:GetComponents() gives: `[x,y,z, R00,R01,R02, R10,R11,R12, R20,R21,R22]` (world = R * local + pos).

## Frame (plain JSON-able object, run/ makes it, view/ draws it)
    {
      t: 12.3,                       // seconds of game time
      cam: cf12, fov: 70,            // vertical field of view, degrees
      add:  [Part, ...],             // new parts, or ones whose looks changed: replaces the part with that id
      move: [id, ...cf12, id, ...],  // flat numbers, 13 per moved part
      gone: [id, ...],
      rigs: [ {id, kind, bones:{Name:cf12,...}, col:[r,g,b]} ],   // every skinned body near the camera, whole list each frame, world space
      lights: [ {p:[x,y,z], col:[r,g,b], range, bright, spot:{d:[x,y,z], angle}|null} ],      // whole list each frame
      sky: {clock, ambient:[r,g,b], outdoor:[r,g,b], fogCol:[r,g,b], fogNear, fogFar, bright}, // or null = unchanged
      sea: 0.4,                      // height of the water, or null
      hud: tree | null,              // what tests/screen.luau's Screen.take gives; null = unchanged
      info: { hp, place, day, herd:[{id,kind,state,x,y,z,hp}], ...,
        pilot: { n, busy, doing, left,             // the line of moves: which one, is it running, the move it's on, how many are left
                 text, map, ended:{n, line, why, took} } },    // these three only when they're new. No `why`: it did it all
      said: ["..."], faults: ["..."] // new lines since the last frame
    }
    Part = { id, c:ClassName, shape:"Block"|"Ball"|"Cylinder"|"Wedge"|"CornerWedge"|"Mesh", s:[x,y,z], col:[r,g,b], m:MaterialName, t:transparency, mesh:name|null, cf:cf12 }

The first frame's `add` holds everything within about 250 studs; parts come and go as the camera moves.

## data/ground.json + ground.bin (from src/shared/Land.luau run in Lune)
    { x0, z0, step, nx, nz, palette:[[r,g,b],...] }   bin: nx*nz Float32 heights, then nx*nz Uint8 palette numbers, row by row in z
    then nx*nz Uint8 water: 0 none, 255 the sea's (stands at the frame's `sea`), else the creek, at water.lo + (n - 1) * water.step (`water` is in the json too)

## The drawing:  view/view.js
    export async function createView(canvas, {ground}) -> { apply(frame), draw(), resize(w,h), stats:{ms,tris,w,h}, quality(q) }
    `ground`: the address of the folder with ground.json and ground.bin in it (or leave it out: ../data/). `project([x,y,z])` says where on the canvas a place is, for writing over it: {x,y,far} or null.
    `apply` takes in a Frame; `draw` paints the latest state. Must also run in Node without a canvas: `renderToBuffer(w,h) -> Uint8ClampedArray RGBA`.

## The game:  run/game.js
    export async function createGame({ scene, onFrame, onStatus, auto }) -> {
      step(n=1), play(speed), pause(),            // 1/30 s steps. play: how fast time goes with no line running; nothing moves before it
      say(text, rate=1),                          // a line of moves in words. Resolves to '' or what's wrong with it (then nothing's happened). Time goes at `rate` till it's over
      words,                                      // every word a line can use, "back, breath, climb, ..."
      key(code,down), mouse(dx,dy), button(n,down), touch(kind,id,x,y),   // what the engine's e:key, e:mouse, e:button, fingers take
      auto(on), scenes:[{id,title}], close() }
    runs in a Web Worker (run/worker.js), and the same core runs in Node for testing.

## The map:  map.js
    export function drawMap(canvas, map)          // `map` is info.pilot.map. The page works without this file
