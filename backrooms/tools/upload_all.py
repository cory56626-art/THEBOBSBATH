# uploads everything in a folder once and remembers the ids in assets/ids.json.  python upload_all.py DIR
import sys, os, json; from concurrent.futures import ThreadPoolExecutor; import cloud
d = sys.argv[1]; F = os.path.join(cloud.HERE, 'assets/ids.json'); ids = json.load(open(F)) if os.path.exists(F) else {}
WANT = dict(body=('remainder3.fbx', 'Model', 'Remainder body'), wall=('wall.png', 'Image', 'Yellow wallpaper'), carpet=('carpet.png', 'Image', 'Old carpet'), ceiling=('ceiling.png', 'Image', 'Ceiling panels'), grime=('grime.png', 'Image', 'Wall grime'), stains=('stains.png', 'Image', 'Carpet stains'),
            run=('run.ogg', 'Audio', 'Remainder run'), prowl=('prowl.ogg', 'Audio', 'Remainder prowl'), walk=('walk.ogg', 'Audio', 'Remainder walk'), scream=('scream.ogg', 'Audio', 'Remainder voice'), drop=('drop.ogg', 'Audio', 'Camera drop'), hum=('hum.ogg', 'Audio', 'Lamp hum'), steps=('steps.ogg', 'Audio', 'Carpet steps'), rough=('rough.png', 'Image', 'Matte'), slam=('slam.ogg', 'Audio', 'Remainder run, test video'), tread=('tread.ogg', 'Audio', 'Remainder walk, test video'), kill=('kill.ogg', 'Audio', 'The end'), drag=('drag.ogg', 'Audio', 'Dragged'), stomp=('stomp.ogg', 'Audio', 'Camera stomp'),
            tile=('tile.png', 'Image', 'White tiles'), mosaic=('mosaic.png', 'Image', 'Pool mosaic'), shimmer=('shimmer.png', 'Image', 'Light off water'), skyside=('skyside.png', 'Image', 'Ceiling in the water, side'), skytop=('skytop.png', 'Image', 'Ceiling in the water, above'), pool=('pool.glb', 'Model', 'Pool arches and columns'),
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
            damp=('damp.png', 'Image', 'Ceiling, damp'), shade=('shade.png', 'Image', 'Shade under a wall'), halo=('halo.png', 'Image', 'Light round a lamp'), lens=('lens.png', 'Image', 'Lamp'))
def one(k):
    f, kind, name = WANT[k]
    try: return k, cloud.upload(os.path.join(d, f), kind, name)
    except Exception as e: return k, str(e)[:300]
with ThreadPoolExecutor(4) as ex:
    for k, r in ex.map(one, [k for k in WANT if k not in ids]):
        print(k, r)
        if isinstance(r, tuple): ids[k] = r[0]
json.dump(ids, open(F, 'w'), indent=1); print(len(ids), 'of', len(WANT))
