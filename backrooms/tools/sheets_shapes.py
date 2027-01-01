# big flat things that carry their picture themselves: so far the ceiling of one piece (server Build).  python sheets_shapes.py OUT.glb OUT.json   Studs
# A picture stuck on a plain part (Texture) lies exactly as high as the part does, and far from the middle of the map an iPad can't tell which is in front: white squares all over the
# office.  Here there's only one thing to draw
from shapes import *
S = {}; PIECE, PICTURE, N = 144., 14.4, 6
s = S['Panels'] = Shape(); h = PIECE / 2
for i in range(N):                                                # what you see, from below.  The picture lies as it did: across it is x, down it is -z
    for j in range(N):
        a, b = i * PIECE / N - h, j * PIECE / N - h; q = [(a, b), (a + PIECE / N, b), (a + PIECE / N, b + PIECE / N), (a, b + PIECE / N)]
        s.add([[x, 0, z] for x, z in q], [[0, -1, 0]] * 4, [[(x + h) / PICTURE, (h - z) / PICTURE] for x, z in q], [0, 1, 2, 0, 2, 3])
s.add([[x, .05, z] for x, z in ((-h, -h), (h, -h), (h, h), (-h, h))], [[0, 1, 0]] * 4, [[0, 0]] * 4, [0, 1, 2, 0, 2, 3]) # and a back, so that it has a thickness
if __name__ == '__main__': write(S, sys.argv[1], sys.argv[2])
