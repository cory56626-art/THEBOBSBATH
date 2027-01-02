# uploads everything in a folder once and remembers the ids in assets/ids.json.  python upload_all.py DIR
import sys, os, json; from concurrent.futures import ThreadPoolExecutor; import cloud
d = sys.argv[1]; F = os.path.join(cloud.HERE, 'assets/ids.json'); ids = json.load(open(F)) if os.path.exists(F) else {}
WANT = dict(body=('remainder3.fbx', 'Model', 'Remainder body'), wall=('wall.png', 'Image', 'Yellow wallpaper'), carpet=('carpet.png', 'Image', 'Old carpet'), ceiling=('ceiling.png', 'Image', 'Ceiling panels'), grime=('grime.png', 'Image', 'Wall grime'), stains=('stains.png', 'Image', 'Carpet stains'),
            run=('run.ogg', 'Audio', 'Remainder run'), prowl=('prowl.ogg', 'Audio', 'Remainder prowl'), walk=('walk.ogg', 'Audio', 'Remainder walk'), scream=('scream.ogg', 'Audio', 'Remainder voice'), drop=('drop.ogg', 'Audio', 'Camera drop'), hum=('hum.ogg', 'Audio', 'Lamp hum'), steps=('steps.ogg', 'Audio', 'Carpet steps'), rough=('rough.png', 'Image', 'Matte'), slam=('slam.ogg', 'Audio', 'Remainder run, test video'), tread=('tread.ogg', 'Audio', 'Remainder walk, test video'), kill=('kill.ogg', 'Audio', 'The end'),
            tile=('tile.png', 'Image', 'White tiles'), mosaic=('mosaic.png', 'Image', 'Pool mosaic'), shimmer=('shimmer.png', 'Image', 'Light off water'), shaft=('shaft.png', 'Image', 'Light falling through the air'), skyside=('skyside.png', 'Image', 'Ceiling in the water, side'), skytop=('skytop.png', 'Image', 'Ceiling in the water, above'), pool=('pool.glb', 'Model', 'Pool arches and columns'),
            wall_n=('wall_n.png', 'Image', 'Yellow wallpaper, bumps'),
            wall_r=('wall_r.png', 'Image', 'Yellow wallpaper, matt'),
            carpet_n=('carpet_n.png', 'Image', 'Old carpet, bumps'),
            carpet_r=('carpet_r.png', 'Image', 'Old carpet, matt'),
            ceiling_n=('ceiling_n.png', 'Image', 'Ceiling panels, bumps'),
            ceiling_r=('ceiling_r.png', 'Image', 'Ceiling panels, matt'),
            tile_n=('tile_n.png', 'Image', 'White tiles, bumps'),
            tile_r=('tile_r.png', 'Image', 'White tiles, matt'),
            mosaic_n=('mosaic_n.png', 'Image', 'Pool mosaic, bumps'),
            mosaic_r=('mosaic_r.png', 'Image', 'Pool mosaic, matt'),
            damp=('damp.png', 'Image', 'Ceiling, damp'), shade=('shade.png', 'Image', 'Shade under a wall'), halo=('halo.png', 'Image', 'Light round a lamp'), lens=('lens.png', 'Image', 'Lamp'),
            asphalt=('asphalt.png', 'Image', 'Asphalt'), asphalt_n=('asphalt_n.png', 'Image', 'Asphalt, bumps'), asphalt_r=('asphalt_r.png', 'Image', 'Asphalt, matt'),
            concrete=('concrete.png', 'Image', 'Concrete'), concrete_n=('concrete_n.png', 'Image', 'Concrete, bumps'), concrete_r=('concrete_r.png', 'Image', 'Concrete, matt'),
            turf=('turf.png', 'Image', 'Turf'), turf_n=('turf_n.png', 'Image', 'Turf, bumps'), turf_r=('turf_r.png', 'Image', 'Turf, matt'),
            boards=('boards.png', 'Image', 'House boards'), boards_n=('boards_n.png', 'Image', 'House boards, bumps'), boards_r=('boards_r.png', 'Image', 'House boards, matt'),
            enamel=('enamel.png', 'Image', 'Fridge enamel'), enamel_n=('enamel_n.png', 'Image', 'Fridge enamel, bumps'), enamel_r=('enamel_r.png', 'Image', 'Fridge enamel, matt'),
            mustard=('mustard.png', 'Image', 'Yellow carpet'), wire=('wire.png', 'Image', 'Wire fence'), gloom=('gloom.png', 'Image', 'Dark at the top of a tall wall'), window=('window.png', 'Image', 'Black window'),
            street=('street.glb', 'Model', 'Street and house'),
            plaster=('plaster.png', 'Image', 'Old plaster'), plaster_n=('plaster_n.png', 'Image', 'Old plaster, bumps'), plaster_r=('plaster_r.png', 'Image', 'Old plaster, matt'),
            wood=('wood.png', 'Image', 'Pale wood'), wood_n=('wood_n.png', 'Image', 'Pale wood, bumps'), wood_r=('wood_r.png', 'Image', 'Pale wood, matt'),
            cloth=('cloth.png', 'Image', 'Upholstery'), cloth_n=('cloth_n.png', 'Image', 'Upholstery, bumps'), cloth_r=('cloth_r.png', 'Image', 'Upholstery, matt'),
            felt=('felt.png', 'Image', 'Fabric of a thin wall'), felt_n=('felt_n.png', 'Image', 'Fabric of a thin wall, bumps'), felt_r=('felt_r.png', 'Image', 'Fabric of a thin wall, matt'),
            beige=('beige.png', 'Image', 'Beige carpet'), olive=('olive.png', 'Image', 'Olive wallpaper'), finds=('finds.glb', 'Model', 'Courtyard, arches and furniture'), things=('things.glb', 'Model', 'Flashlight'), doors=('doors.glb', 'Model', 'Door'),
            disc=('disc.png', 'Image', 'Button, its middle'), ring=('ring.png', 'Image', 'Button, its edge'), sign_run=('sign_run.png', 'Image', 'Sign, Run'), sign_crouch=('sign_crouch.png', 'Image', 'Sign, Crouch'), sign_light=('sign_light.png', 'Image', 'Sign, Flashlight'), sign_zoom=('sign_zoom.png', 'Image', 'Sign, Zoom'), sign_lean=('sign_lean.png', 'Image', 'Sign, Lean'), sign_menu=('sign_menu.png', 'Image', 'Sign, Menu'),
            cassette=('cassette.png', 'Image', 'Video tape'), shot_him=('shot_him.png', 'Image', 'Tape one, a still'), shot_still=('shot_still.png', 'Image', 'Tape two, a still'), shot_friend=('shot_friend.png', 'Image', 'Tape three, a still'),
            telly=('telly.glb', 'Model', 'Television on a cart'),
            office=('office.png', 'Image', 'Office materials'), bureau=('office.glb', 'Model', 'Office furniture'), sheets=('sheets.glb', 'Model', 'Ceiling sheet'),
            still=('still.fbx', 'Model', 'Still Life body'), still_face=('still_face.png', 'Image', 'Still Life, head'), still_face_n=('still_face_n.png', 'Image', 'Still Life, head, bumps'), still_face_r=('still_face_r.png', 'Image', 'Still Life, head, matt'),
            still_dress=('still_dress.png', 'Image', 'Still Life, clothes'), still_dress_n=('still_dress_n.png', 'Image', 'Still Life, clothes, bumps'), still_dress_r=('still_dress_r.png', 'Image', 'Still Life, clothes, matt'),
            still_flesh=('still_flesh.png', 'Image', 'Still Life, skin'), still_flesh_n=('still_flesh_n.png', 'Image', 'Still Life, skin, bumps'), still_flesh_r=('still_flesh_r.png', 'Image', 'Still Life, skin, matt'),
            grain=('grain.png', 'Image', 'Tape grain'), scan=('scan.png', 'Image', 'Tape lines'), roll=('roll.png', 'Image', 'Tape, lost track'), corner=('corner.png', 'Image', 'Dark corners'), dot=('dot.png', 'Image', 'Pointer'), faint=('faint.png', 'Image', 'Pointer, faint'), reach=('reach.png', 'Image', 'Pointer, something to use'))
def one(k):
    f, kind, name = WANT[k]
    try: return k, cloud.upload(os.path.join(d, f), kind, name)
    except Exception as e: return k, str(e)[:300]
with ThreadPoolExecutor(4) as ex:
    for k, r in ex.map(one, [k for k in WANT if k not in ids]):
        print(k, r)
        if isinstance(r, tuple): ids[k] = r[0]
json.dump(ids, open(F, 'w'), indent=1); print(len(ids), 'of', len(WANT))
