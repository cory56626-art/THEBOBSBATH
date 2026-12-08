"""Draw the generated level from above (build/map.png): walls, dark wing, wet carpet, places, spawns, pillars.

    python3 tools/map_image.py [seed]
"""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), "skinwalker", "tools"))
sys.path.insert(0, HERE)

import level as LV  # noqa: E402

S = 12  # pixels per cell


def draw(L, path):
    g = L.g
    img = Image.new("RGB", (LV.W * S + 1, LV.H * S + 1), (40, 36, 24))
    d = ImageDraw.Draw(img)

    def px(x, z):  # cell corner -> pixel (north is up)
        return x * S, (LV.H - z) * S

    for x in range(LV.W):
        for z in range(LV.H):
            f = g.f[x][z]
            col = (205, 186, 112)
            if f & LV.F_SEALED:
                col = (60, 54, 36)
            elif f & LV.F_DARK:
                col = (70, 66, 52)
            if f & LV.F_WET and not f & LV.F_SEALED:
                col = (120, 140, 150)
            a, b = px(x, z + 1)
            d.rectangle([a, b, a + S, b + S], fill=col)
            if (x, z) not in L.reachable and not f & LV.F_SEALED:
                d.rectangle([a + 3, b + 3, a + S - 3, b + S - 3], fill=(255, 0, 0))
    for x in range(LV.W):
        for z in range(LV.H):
            if g.blocked(x, z, 1, 0):
                a, b = px(x + 1, z + 1)
                d.line([a, b, a, b + S], fill=(20, 16, 8), width=2)
            if g.blocked(x, z, 0, 1):
                a, b = px(x, z + 1)
                d.line([a, b, a + S, b], fill=(20, 16, 8), width=2)
            if x == 0:
                a, b = px(0, z + 1)
                d.line([a, b, a, b + S], fill=(20, 16, 8), width=2)
            if z == 0:
                a, b = px(x, 0)
                d.line([a, b, a + S, b], fill=(20, 16, 8), width=2)

    def world(xw, zw):
        return (xw - LV.X0) / LV.CELL * S, (LV.H - (zw - LV.Z0) / LV.CELL) * S

    for x, z, r in L.pillars:
        a, b = world(x, z)
        d.rectangle([a - 2, b - 2, a + 2, b + 2], fill=(90, 70, 30))
    for p in L.places:
        a, b = world(p["x"], p["z"])
        d.ellipse([a - 6, b - 6, a + 6, b + 6], fill=(230, 40, 120), outline=(0, 0, 0))
        d.text((a + 7, b - 6), p["id"], fill=(255, 255, 255))
    for s in L.spawns:
        a, b = world(s[0], s[1])
        d.ellipse([a - 5, b - 5, a + 5, b + 5], fill=(40, 200, 90), outline=(0, 0, 0))
    img.save(path)


if __name__ == "__main__":
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 4417
    L = LV.build_level(seed)
    out = os.path.join(os.path.dirname(HERE), "build", "map.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    draw(L, out)
    walk = sum(1 for x in range(LV.W) for z in range(LV.H) if L.g.walkable(x, z))
    print(f"seed {seed}: {len(L.places)} places, {len(L.spawns)} spawns, {len(L.pillars)} pillars, "
          f"walkable {walk}, reachable {len(L.reachable)} -> {out}")
