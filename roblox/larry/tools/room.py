"""Larry's apartment: a cozy room that is slightly... off.

build_room() -> (World model, [extras]); build_decor() -> Folder of buyable furniture (ServerStorage.Decor).
Room: 64 x 52 studs, walls 20 high. Furniture hugs the walls so Larry can walk in straight lines anywhere inside
the open area x in [-25, 25], z in [-19, 19]. World/Spots holds named markers Larry walks to.
"""
from __future__ import annotations

import math
import random

from rbx import CF, Inst, light, part, v

W, D, H = 64, 52, 20
HX, HZ = W / 2, D / 2

WOOD = (150, 104, 66)
WOOD_DARK = (96, 64, 42)
WALL = (214, 196, 168)
WALL_LOW = (150, 120, 96)
TRIM = (245, 238, 226)
FABRIC_TEAL = (60, 120, 120)
FABRIC_RED = (170, 60, 60)
METAL = (120, 124, 130)


def box(parent, name, cf, size, color, mat="SmoothPlastic", **kw):
    kw.setdefault("collide", True)
    p = part(name, cf, size, color, mat, anchored=True, **kw)
    parent.add(p)
    return p


def sign(parent, cf, size, text, color=(30, 30, 36), text_color=(255, 255, 255), font="Arcade"):
    s = box(parent, "SignBoard", cf, size, color, collide=False)
    s.add(Inst("StringValue", "Text", Value=("string", text)))
    s.add(Inst("Color3Value", "TextColor", Value=("Color3", text_color)))
    s.add(Inst("StringValue", "Font", Value=("string", font)))
    return s


def spot(parent, name, x, z, yaw=0.0):
    s = box(parent, name, CF.angles(0, yaw, 0, v(x, 0.5, z)), (1, 1, 1), (255, 255, 255), collide=False,
            transparency=1, query=False)
    s.meta["hidden"] = True
    return s


def build_shell(world):
    shell = Inst("Model", "Shell")
    # floor: planks with a darker border
    box(shell, "Floor", CF(v(0, -0.5, 0)), (W, 1, D), WOOD, "WoodPlanks")
    for k in range(-30, 31, 6):
        box(shell, "PlankLine", CF(v(k, 0.005, 0)), (0.12, 0.02, D - 0.5), WOOD_DARK, collide=False)
    # walls: two-tone with a chair rail, and baseboards
    for name, cf, size in (("WallN", CF(v(0, H / 2, -HZ - 0.5)), (W + 2, H, 1)), ("WallS", CF(v(0, H / 2, HZ + 0.5)), (W + 2, H, 1)),
                           ("WallW", CF(v(-HX - 0.5, H / 2, 0)), (1, H, D + 2)), ("WallE", CF(v(HX + 0.5, H / 2, 0)), (1, H, D + 2))):
        box(shell, name, cf, size, WALL, "SmoothPlastic")
    for z in (-HZ + 0.06, HZ - 0.06):
        box(shell, "Wainscot", CF(v(0, 3.5, z)), (W, 7, 0.1), WALL_LOW, "WoodPlanks", collide=False)
        box(shell, "Rail", CF(v(0, 7.1, z)), (W, 0.35, 0.3), TRIM, collide=False)
        box(shell, "Baseboard", CF(v(0, 0.5, z)), (W, 1, 0.3), TRIM, collide=False)
    for x in (-HX + 0.06, HX - 0.06):
        box(shell, "Wainscot", CF(v(x, 3.5, 0)), (0.1, 7, D), WALL_LOW, "WoodPlanks", collide=False)
        box(shell, "Rail", CF(v(x, 7.1, 0)), (0.3, 0.35, D), TRIM, collide=False)
        box(shell, "Baseboard", CF(v(x, 0.5, 0)), (0.3, 1, D), TRIM, collide=False)
    box(shell, "Ceiling", CF(v(0, H + 0.5, 0)), (W + 2, 1, D + 2), (236, 230, 220))
    world.add(shell)


def build_window(world):
    m = Inst("Model", "Window")
    wx, wz, ww, wh, wy = -10, -HZ, 16, 9, 11
    frame = (250, 248, 240)
    box(m, "Glass", CF(v(wx, wy, wz - 0.2)), (ww, wh, 0.15), (180, 210, 235), "Glass", transparency=0.85, collide=True)
    for dx in (-ww / 2, 0, ww / 2):
        box(m, "Mullion", CF(v(wx + dx, wy, wz + 0.1)), (0.5, wh + 0.5, 0.6), frame, collide=False)
    for dy in (-wh / 2, wh / 2):
        box(m, "Rail", CF(v(wx, wy + dy, wz + 0.1)), (ww + 0.5, 0.5, 0.6), frame, collide=False)
    box(m, "Sill", CF(v(wx, wy - wh / 2 - 0.35, wz + 1.0)), (ww + 2, 0.5, 2.2), frame)
    for side in (-1, 1):
        box(m, "Curtain", CF(v(wx + side * (ww / 2 + 1.6), wy + 0.5, wz + 0.8)), (3, wh + 3, 0.4), (150, 60, 70), "Fabric",
            collide=False)
    box(m, "CurtainRod", CF.along(v(wx - ww / 2 - 4, wy + wh / 2 + 2, wz + 0.9), v(wx + ww / 2 + 4, wy + wh / 2 + 2, wz + 0.9)),
        (ww + 8, 0.25, 0.25), (60, 50, 40), "Metal", shape="Cylinder", collide=False)
    world.add(m)
    return wx, wy, ww, wh


def build_outside(world):
    """What you see through the window: a street at night/day with a row of buildings and a lamp post."""
    m = Inst("Model", "Outside")
    rng = random.Random(4)
    box(m, "Street", CF(v(0, -6, -90)), (300, 1, 120), (70, 72, 76), "Asphalt", collide=False)
    box(m, "Sidewalk", CF(v(0, -5.4, -40)), (300, 0.6, 12), (170, 166, 160), "Concrete", collide=False)
    for k in range(10):
        x = -120 + k * 26 + rng.uniform(-4, 4)
        h = rng.uniform(30, 70)
        col = rng.choice([(110, 90, 80), (90, 96, 110), (130, 110, 90), (80, 84, 90)])
        b = box(m, "Building", CF(v(x, -6 + h / 2, -130)), (22, h, 20), col, "Brick", collide=False)
        _ = b
        for fy in range(int(h // 7)):
            for fx in (-6, 0, 6):
                if rng.random() < 0.7:
                    lit = rng.random() < 0.5
                    box(m, "LitWindow" if lit else "DarkWindow", CF(v(x + fx, -2 + fy * 7, -119.9)), (3, 3.4, 0.2),
                        (255, 214, 140) if lit else (40, 46, 60), "Neon" if lit else "Glass", collide=False)
    box(m, "LampPole", CF(v(14, 2, -46)), (0.6, 16, 0.6), (40, 40, 44), "Metal", collide=False)
    bulb = box(m, "StreetBulb", CF(v(14, 10.2, -46)), (1.4, 0.6, 1.4), (255, 226, 170), "Neon", collide=False)
    bulb.add(light("PointLight", "Glow", brightness=1.5, range_=30, color=(255, 214, 150)))
    # someone (something) stands under the lamp at night, sometimes. Hidden until the client shows it.
    fig = box(m, "Watcher", CF(v(14, -3, -50)), (2, 6, 1), (8, 8, 10), collide=False, transparency=1, query=False)
    fig.meta["hidden"] = True
    for k in range(6):
        x = -60 + k * 24
        box(m, "Tree", CF(v(x, 4, -60)), (8, 9, 8), (60, 100, 60), "Grass", ellipsoid=True, collide=False)
        box(m, "Trunk", CF(v(x, -2, -60)), (1, 7, 1), (90, 66, 48), "Wood", collide=False)
    world.add(m)


def build_room(seed=7):
    rng = random.Random(seed)
    world = Inst("Model", "World")
    build_shell(world)
    wx, wy, ww, wh = build_window(world)
    # rebuild the north wall around the window opening
    shell = next(c for c in world.children if c.props["Name"][1] == "Shell")
    shell.children = [c for c in shell.children if c.props["Name"][1] != "WallN"]
    z = -HZ - 0.5
    left_w = (wx - ww / 2) - (-HX - 1)
    right_w = (HX + 1) - (wx + ww / 2)
    box(shell, "WallN", CF(v(-HX - 1 + left_w / 2, H / 2, z)), (left_w, H, 1), WALL)
    box(shell, "WallN", CF(v(wx + ww / 2 + right_w / 2, H / 2, z)), (right_w, H, 1), WALL)
    box(shell, "WallN", CF(v(wx, (wy - wh / 2) / 2, z)), (ww, wy - wh / 2, 1), WALL)
    top = H - (wy + wh / 2)
    box(shell, "WallN", CF(v(wx, H - top / 2, z)), (ww, top, 1), WALL)
    build_outside(world)

    f = Inst("Model", "Furniture")
    # rug in the middle
    box(f, "Rug", CF.along(v(-2, 0, 2), v(-2, 0.08, 2)), (0.08, 30, 22), (200, 120, 110), "Fabric", shape="Cylinder",
        collide=False)
    box(f, "RugInner", CF.along(v(-2, 0, 2), v(-2, 0.1, 2)), (0.1, 24, 16), (230, 200, 170), "Fabric", shape="Cylinder",
        collide=False)
    # couch against the west wall, facing east
    cx, cz = -28.5, 2
    box(f, "CouchBase", CF(v(cx, 1.5, cz)), (5, 3, 14), FABRIC_TEAL, "Fabric")
    box(f, "CouchBack", CF(v(cx - 2, 4.2, cz)), (1.6, 5, 14), FABRIC_TEAL, "Fabric")
    for s in (-1, 1):
        box(f, "CouchArm", CF(v(cx, 3.4, cz + s * 7.4)), (5, 2.4, 1.4), FABRIC_TEAL, "Fabric")
    for k in (-1, 1):
        box(f, "Cushion", CF(v(cx + 0.3, 3.35, cz + k * 3.4)), (4.2, 0.7, 6.4), (80, 145, 145), "Fabric", collide=False)
    box(f, "Pillow", CF.angles(0, 0, 0.3, v(cx - 0.6, 4.6, cz - 5)), (1.2, 2.2, 2.2), (240, 200, 90), "Fabric", collide=False)
    # floor lamp and side table
    box(f, "LampPole", CF(v(-29.5, 4.5, -8)), (0.4, 9, 0.4), (60, 50, 40), "Metal")
    shade = box(f, "LampShade", CF(v(-29.5, 9.4, -8)), (2.6, 2, 2.6), (250, 236, 200), "Fabric", collide=False)
    shade.add(light("PointLight", "Glow", brightness=1.4, range_=24, color=(255, 210, 150), shadows=True))
    box(f, "SideTable", CF(v(-29, 1.6, 11.5)), (3, 3.2, 3), WOOD_DARK, "Wood")
    box(f, "Mug", CF.along(v(-29, 3.2, 11.5), v(-29, 4.0, 11.5)), (0.8, 0.7, 0.7), (230, 230, 235), shape="Cylinder",
        collide=False)
    # TV on a stand against the east wall (facing west)
    box(f, "TVStand", CF(v(29.5, 1.5, 15)), (4, 3, 10), WOOD_DARK, "Wood")
    box(f, "TV", CF(v(30.5, 6.2, 15)), (0.6, 5, 8.6), (20, 20, 24))
    screen = box(f, "TVScreen", CF(v(30.15, 6.2, 15)), (0.1, 4.4, 8), (30, 40, 60), "Neon", collide=False)
    _ = screen
    # kitchen along the north wall (east part)
    box(f, "Counter", CF(v(23, 2, -23.5)), (16, 4, 4.5), (220, 220, 214))
    box(f, "CounterTop", CF(v(23, 4.15, -23.5)), (16.4, 0.3, 4.9), (70, 70, 76), "Granite")
    box(f, "Sink", CF(v(20, 4.05, -23.5)), (4, 0.2, 3), (160, 166, 172), "Metal", collide=False)
    box(f, "Faucet", CF(v(20, 5.2, -25)), (0.4, 2, 0.4), (190, 194, 200), "Metal", collide=False)
    for k in range(4):
        box(f, "CabinetLine", CF(v(16.5 + k * 4, 2, -21.22)), (0.1, 3.4, 0.05), (180, 180, 174), collide=False)
    box(f, "UpperCabinets", CF(v(23, 13, -25)), (16, 5, 2), (220, 220, 214))
    box(f, "Fridge", CF(v(29, 5, -19)), (5, 10, 4.5), (235, 235, 240), "Metal")
    box(f, "FridgeHandle", CF(v(26.4, 6, -18)), (0.3, 3, 0.3), (160, 160, 166), "Metal", collide=False)
    box(f, "Magnet", CF(v(26.45, 8, -20)), (0.1, 0.8, 0.8), (240, 60, 60), collide=False)
    # Larry's corner: bowls by the kitchen, litter box in the south-east corner
    bowls = Inst("Model", "Bowls")
    box(bowls, "FoodBowl", CF.along(v(13, 0, -19), v(13, 0.7, -19)), (0.7, 3.2, 3.2), (220, 70, 70), shape="Cylinder")
    box(bowls, "FoodBowlInner", CF.along(v(13, 0.3, -19), v(13, 0.72, -19)), (0.42, 2.6, 2.6), (120, 40, 40),
        shape="Cylinder", collide=False)
    food = box(bowls, "Food", CF(v(13, 0.6, -19)), (2.3, 0.5, 2.3), (150, 96, 50), "Pebble", ellipsoid=True, collide=False)
    _ = food
    box(bowls, "WaterBowl", CF.along(v(17, 0, -19), v(17, 0.7, -19)), (0.7, 3, 3), (70, 130, 220), shape="Cylinder")
    box(bowls, "Water", CF.along(v(17, 0.3, -19), v(17, 0.66, -19)), (0.36, 2.4, 2.4), (140, 200, 240), "Glass",
        shape="Cylinder", collide=False, transparency=0.3)
    box(bowls, "Mat", CF(v(15, 0.03, -19)), (9, 0.06, 4.5), (240, 220, 120), "Fabric", collide=False)
    sign(bowls, CF.look(v(15, 0.08, -17.4), v(0, 0, 1)) * CF.angles(-1.2, 0, 0), (3.2, 0.9, 0.05), "LARRY", (240, 220, 120),
         (200, 60, 60))
    f.add(bowls)
    lit = Inst("Model", "LitterBox")
    lx, lz = 27.5, 21.5
    box(lit, "Box", CF(v(lx, 0.9, lz)), (6, 1.8, 5), (90, 150, 200))
    box(lit, "Sand", CF(v(lx, 1.6, lz)), (5.2, 0.3, 4.2), (226, 214, 184), "Sand", collide=False)
    f.add(lit)
    # plants (Larry likes to knock these over)
    for (px, pz) in ((-21, -23.5), (6, 23.5)):
        box(f, "PlantPot", CF.along(v(px, 0, pz), v(px, 2.6, pz)), (2.6, 2.6, 2.6), (190, 110, 80), "Brick", shape="Cylinder")
        for k in range(4):
            a = k * math.pi / 2 + 0.4
            box(f, "Leaf", CF.angles(0.5 * math.cos(a), 0, 0.5 * math.sin(a), v(px + math.cos(a) * 0.8, 4.2, pz + math.sin(a) * 0.8)),
                (1.2, 3.2, 0.5), (60, 140, 70), "Grass", ellipsoid=True, collide=False)
    # wall clock above the couch (hands animated by the client)
    clock = Inst("Model", "Clock")
    box(clock, "Face", CF.along(v(-HX + 0.05, 13, 2), v(-HX + 0.35, 13, 2)), (0.3, 3.6, 3.6), (250, 246, 236), shape="Cylinder",
        collide=False)
    box(clock, "Rim", CF.along(v(-HX + 0.02, 13, 2), v(-HX + 0.28, 13, 2)), (0.26, 4, 4), (60, 50, 40), shape="Cylinder",
        collide=False)
    box(clock, "HourHand", CF(v(-HX + 0.45, 13.5, 2)), (0.08, 1.1, 0.18), (20, 20, 24), collide=False)
    box(clock, "MinuteHand", CF(v(-HX + 0.5, 13.7, 2)), (0.08, 1.5, 0.12), (20, 20, 24), collide=False)
    f.add(clock)
    # picture frames
    for (fx, fz, col) in ((-HX + 0.1, 14, (70, 120, 90)),):
        box(f, "Frame", CF(v(fx, 11, fz)), (0.2, 4.2, 3.4), (60, 44, 30), "Wood", collide=False)
        box(f, "Picture", CF(v(fx + 0.12, 11, fz)), (0.05, 3.6, 2.8), col, collide=False)
    # the wall calendar (the client draws the month on it)
    cal = Inst("Model", "Calendar")
    box(cal, "CalendarBack", CF(v(-HX + 0.12, 11, -12)), (0.2, 6.4, 5.4), (60, 44, 30), "Wood", collide=False)
    board = box(cal, "CalendarBoard", CF.look(v(-HX + 0.25, 11, -12), v(1, 0, 0)), (5, 6, 0.06), (250, 248, 240), collide=False)
    _ = board
    box(cal, "Nail", CF(v(-HX + 0.3, 14.3, -12)), (0.15, 0.15, 0.15), (120, 120, 126), "Metal", shape="Ball", collide=False)
    f.add(cal)
    # the pantry: food you buy shows up here (the client draws the items on the shelves)
    pan = Inst("Model", "Pantry")
    px_, pz_ = 6.5, -24.4
    box(pan, "PantryBack", CF(v(px_, 5, pz_ - 1.0)), (7.4, 10, 0.3), (180, 140, 100), "Wood")
    for sx in (-1, 1):
        box(pan, "PantrySide", CF(v(px_ + sx * 3.6, 5, pz_)), (0.3, 10, 2.3), (150, 110, 76), "Wood")
    for k, y in enumerate((0.3, 2.8, 5.3, 7.8)):
        box(pan, "PantryShelf", CF(v(px_, y, pz_)), (7.2, 0.25, 2.2), (170, 128, 88), "Wood")
        for i in range(4):
            mark = box(pan, f"Slot{k * 4 + i + 1}", CF(v(px_ - 2.55 + i * 1.7, y + 0.15, pz_ + 0.1)), (0.5, 0.1, 0.5),
                       (0, 0, 0), collide=False, transparency=1, query=False)
            mark.meta["hidden"] = True
    box(pan, "PantryTop", CF(v(px_, 10.1, pz_)), (7.6, 0.3, 2.4), (150, 110, 76), "Wood")
    sign(pan, CF.look(v(px_, 9.3, pz_ + 1.12), v(0, 0, 1)), (4.6, 0.9, 0.05), "PANTRY", (150, 110, 76), (255, 240, 210), "FredokaOne")
    box(pan, "PantryUse", CF(v(px_, 4, pz_ + 1.4)), (7, 8, 0.6), (0, 0, 0), collide=False, transparency=1)
    f.add(pan)
    # the memorial shelf (urns appear here if Larry... explodes)
    box(f, "UrnShelf", CF(v(-HX + 0.6, 7.2, 19.5)), (1.0, 0.25, 7), (120, 86, 60), "Wood")
    for k in range(8):
        um = box(f, f"UrnSpot{k + 1}", CF(v(-HX + 0.6, 7.4, 16.6 + k * 0.85)), (0.4, 0.1, 0.4), (0, 0, 0), collide=False,
                 transparency=1, query=False)
        um.meta["hidden"] = True
    # a framed photo of a black cat... with a date that doesn't make sense (lore)
    box(f, "OldPhotoFrame", CF(v(31.9, 11, -6)), (0.2, 3.4, 2.8), (40, 30, 24), "Wood", collide=False)
    sign(f, CF.look(v(31.7, 11, -6), v(-1, 0, 0)), (2.4, 3.0, 0.05), "LARRY\n1894", (30, 30, 34), (200, 190, 160), "Antique")
    # the basement door (east wall): locked, scratched, a faint glow underneath
    door = Inst("Model", "BasementDoor")
    dx, dz = HX - 0.1, 2
    box(door, "Door", CF(v(dx, 5, dz)), (0.4, 10, 5.4), (70, 50, 40), "Wood")
    box(door, "DoorFrame", CF(v(dx + 0.05, 5.3, dz)), (0.3, 10.8, 6.4), (50, 36, 28), "Wood", collide=False)
    box(door, "Knob", CF(v(dx - 0.35, 5, dz - 2)), (0.35, 0.35, 0.35), (200, 170, 80), "Metal", shape="Ball", collide=False)
    box(door, "Padlock", CF(v(dx - 0.4, 6.2, dz - 2)), (0.3, 1.0, 0.8), (140, 140, 146), "Metal", collide=False)
    for k in range(5):
        box(door, "Scratch", CF.angles(0, 0, 0.15 * (k - 2), v(dx - 0.22, 1.6 + k * 0.12, dz + 0.6 + k * 0.35)),
            (0.05, 1.6, 0.1), (40, 26, 20), collide=False)
    glow = box(door, "UnderGlow", CF(v(dx - 0.25, 0.06, dz)), (0.3, 0.08, 5), (200, 30, 30), "Neon", collide=False,
               transparency=0.6)
    _ = glow
    sign(door, CF.look(v(dx - 0.25, 8.6, dz), v(-1, 0, 0)), (3.2, 0.9, 0.05), "basement", (230, 224, 210), (40, 30, 30),
         "IndieFlower")
    world.add(door)
    # the computer desk (LarryMart.exe lives here)
    desk = Inst("Model", "ComputerDesk")
    kx, kz = 17, 23.6
    box(desk, "DeskTop", CF(v(kx, 3.4, kz)), (7, 0.4, 3.4), WOOD_DARK, "Wood")
    for sx in (-3.2, 3.2):
        box(desk, "DeskLeg", CF(v(kx + sx, 1.6, kz)), (0.4, 3.2, 3.2), WOOD_DARK, "Wood")
    box(desk, "Monitor", CF(v(kx, 5.6, kz + 0.8)), (4.2, 2.8, 0.3), (24, 24, 28))
    screen = sign(desk, CF.look(v(kx, 5.6, kz + 0.62), v(0, 0, -1)), (3.8, 2.4, 0.05), "LarryMart.exe\n🐈‍⬛ $$$", (40, 90, 170),
                  (255, 255, 255), "Arcade")
    screen.set("Material", "token", 288)
    box(desk, "MonitorStand", CF(v(kx, 4.0, kz + 0.9)), (0.5, 0.9, 0.5), (24, 24, 28))
    box(desk, "Keyboard", CF(v(kx, 3.65, kz - 0.5)), (2.6, 0.12, 0.9), (40, 40, 44))
    box(desk, "Mouse", CF(v(kx + 2, 3.65, kz - 0.5)), (0.4, 0.15, 0.6), (40, 40, 44), collide=False)
    box(desk, "Chair", CF(v(kx, 1.6, kz - 3)), (2.6, 0.4, 2.6), (60, 60, 70), "Fabric")
    box(desk, "ChairBack", CF(v(kx, 3.4, kz - 4.2)), (2.6, 3.2, 0.4), (60, 60, 70), "Fabric", collide=False)
    box(desk, "Computer", CF(v(kx, 4.5, kz)), (7, 3, 3.4), (0, 0, 0), collide=False, transparency=1)
    world.add(desk)
    # the stove (on the kitchen counter)
    stove = Inst("Model", "Stove")
    box(stove, "Cooktop", CF(v(26, 4.35, -23.5)), (4.6, 0.2, 3.8), (30, 30, 34), "Metal")
    for bx_, bz_ in ((-1.1, -0.9), (1.1, -0.9), (-1.1, 0.9), (1.1, 0.9)):
        box(stove, "Burner", CF.along(v(26 + bx_, 4.45, -23.5 + bz_), v(26 + bx_, 4.5, -23.5 + bz_)), (0.05, 1.3, 1.3),
            (70, 70, 74), "Metal", shape="Cylinder", collide=False)
    box(stove, "OvenDoor", CF(v(26, 2, -21.2)), (4.4, 3.2, 0.1), (40, 40, 44), "Metal", collide=False)
    box(stove, "OvenWindow", CF(v(26, 2.2, -21.14)), (3, 1.4, 0.05), (90, 60, 40), "Glass", collide=False, transparency=0.2)
    box(stove, "Pot", CF.along(v(24.9, 4.45, -22.6), v(24.9, 5.9, -22.6)), (1.45, 2, 2), (170, 175, 182), "Metal",
        shape="Cylinder", collide=False)
    flame = box(stove, "Flame", CF.along(v(24.9, 4.45, -22.6), v(24.9, 4.6, -22.6)), (0.15, 1.6, 1.6), (90, 140, 255), "Neon",
                shape="Cylinder", collide=False, transparency=1)
    _ = flame
    world.add(stove)
    # the front door (visitors and deliveries)
    fd = Inst("Model", "FrontDoor")
    fx_, fz_ = -18, HZ - 0.1
    box(fd, "Door", CF(v(fx_, 5, fz_)), (5.4, 10, 0.4), (150, 60, 50), "Wood")
    box(fd, "DoorFrame", CF(v(fx_, 5.3, fz_ + 0.05)), (6.4, 10.8, 0.3), (240, 236, 226), "Wood", collide=False)
    box(fd, "Knob", CF(v(fx_ + 2, 5, fz_ - 0.35)), (0.35, 0.35, 0.35), (200, 170, 80), "Metal", shape="Ball", collide=False)
    box(fd, "Peephole", CF(v(fx_, 7.2, fz_ - 0.22)), (0.25, 0.25, 0.05), (20, 20, 20), collide=False)
    box(fd, "Doormat", CF(v(fx_, 0.04, fz_ - 2.4)), (5, 0.08, 3), (120, 90, 60), "Fabric", collide=False)
    sign(fd, CF.look(v(fx_, 0.1, fz_ - 2.4), v(0, 1, 0)), (4.4, 2.2, 0.02), "NO DOGS", (120, 90, 60), (60, 40, 30), "Arcade")
    world.add(fd)
    # a mouse hole in the west wall's baseboard
    box(f, "MouseHole", CF(v(-HX + 0.08, 0.7, 18)), (0.1, 1.4, 1.6), (12, 10, 10), collide=False)
    world.add(f)

    lamp = Inst("Model", "CeilingLamp")
    box(lamp, "Cord", CF(v(0, H - 1.5, 0)), (0.15, 3, 0.15), (30, 30, 30), collide=False)
    bulb = box(lamp, "Shade", CF(v(0, H - 3.4, 0)), (3, 1.6, 3), (250, 240, 210), "Neon", collide=False, ellipsoid=True)
    bulb.add(light("PointLight", "Light", brightness=1.6, range_=48, color=(255, 222, 180), shadows=True))
    world.add(lamp)

    spots = Inst("Folder", "Spots")
    spot(spots, "Bowl", 13, -16.2, 0)               # Larry stands here (facing the bowl, -Z) to eat
    spot(spots, "Litter", 24.5, 18.5, -2.4)
    spot(spots, "BedSpot", -26, -19.5, 0)
    spot(spots, "Window", -10, -19, 0)
    spot(spots, "Rug", -2, 2, 0)
    spot(spots, "Couch", -22, 2, -math.pi / 2)
    spot(spots, "Basement", 24.5, 2, -math.pi / 2)
    spot(spots, "Plant", -18.5, -20.5, 0.8)
    spot(spots, "Plant2", 6, 20, math.pi)
    spot(spots, "TV", 22, 15, -math.pi / 2)
    spot(spots, "PostSpot", -24, 19, math.pi)
    spot(spots, "TreeSpot", 0, -20, 0)
    spot(spots, "Computer", 17, 19.5, math.pi)       # where you stand to use the computer
    spot(spots, "DoorInside", -18, 21, 0)
    spot(spots, "WindowSill", -10, -22.5, math.pi)
    spot(spots, "MouseHole", -30, 18, -math.pi / 2)
    spot(spots, "Statue", 26, -10, math.pi / 2)
    spot(spots, "VacDock", -8, 23.5, 0)
    spot(spots, "PantryFront", 6.5, -19.5, 0)
    spot(spots, "GrandmaHome", -22, 15, -math.pi / 2)
    spot(spots, "ButlerHome", -12, 21.5, math.pi)
    world.add(spots)

    build_basement(world)

    spawn = part("Spawn", CF.look(v(0, 0.06, 16), v(0, 0, -1)), (8, 0.1, 8), (200, 200, 200), "SmoothPlastic",
                 cls="SpawnLocation", anchored=True, collide=False, transparency=1)
    spawn.set("Neutral", "bool", True)
    spawn.set("Duration", "int", 0)
    _ = rng
    return world, [spawn]


BY = -120  # the basement's floor


def build_basement(world):
    """Under the apartment, the basement: old bowls, portraits, the Larry Ledger, and something on a pedestal."""
    b = Inst("Model", "Basement")
    bw, bd, bh = 40, 30, 14
    stone = (70, 66, 64)
    box(b, "Floor", CF(v(0, BY - 0.5, 0)), (bw, 1, bd), (60, 56, 54), "Slate")
    box(b, "Ceiling", CF(v(0, BY + bh + 0.5, 0)), (bw, 1, bd), (40, 38, 36), "Slate")
    for name, cf, size in (("WallN", CF(v(0, BY + bh / 2, -bd / 2 - 0.5)), (bw + 2, bh, 1)),
                           ("WallS", CF(v(0, BY + bh / 2, bd / 2 + 0.5)), (bw + 2, bh, 1)),
                           ("WallW", CF(v(-bw / 2 - 0.5, BY + bh / 2, 0)), (1, bh, bd + 2)),
                           ("WallE", CF(v(bw / 2 + 0.5, BY + bh / 2, 0)), (1, bh, bd + 2))):
        box(b, name, cf, size, stone, "Brick")
    bulb = box(b, "Bulb", CF(v(0, BY + bh - 2, 0)), (0.8, 1.0, 0.8), (255, 200, 150), "Neon", collide=False, ellipsoid=True)
    bulb.add(light("PointLight", "Light", brightness=0.9, range_=30, color=(255, 170, 120), shadows=True))
    box(b, "Cord", CF(v(0, BY + bh - 0.7, 0)), (0.1, 1.6, 0.1), (20, 20, 20), collide=False)
    # stairs going up (back to the apartment)
    for k in range(8):
        box(b, "Stair", CF(v(-bw / 2 + 3, BY + 0.5 + k * 1.2, bd / 2 - 3 - k * 1.6)), (5, 1, 1.6), (90, 70, 50), "Wood")
    box(b, "StairsUp", CF(v(-bw / 2 + 3, BY + 3, bd / 2 - 3)), (5, 6, 3), (0, 0, 0), collide=False, transparency=1)
    # rows of old food bowls with names and years
    years = ["1894", "1921", "1952", "1977", "1999", "2011"]
    for i, yr in enumerate(years):
        x = -12 + i * 5
        box(b, "OldBowl", CF.along(v(x, BY, -bd / 2 + 2.5), v(x, BY + 0.7, -bd / 2 + 2.5)), (0.7, 2.6, 2.6),
            (120 - i * 8, 60, 50), "Metal", shape="Cylinder")
        sign(b, CF.look(v(x, BY + 2.2, -bd / 2 + 0.1), v(0, 0, 1)), (3.6, 1.4, 0.05), "LARRY\n" + yr, (200, 190, 160),
             (60, 40, 30), "Antique")
    # portraits of black cats with the same yellow eyes
    for i in range(5):
        x = -14 + i * 7
        box(b, "PortraitFrame", CF(v(x, BY + 8, bd / 2 - 0.1)), (4.2, 5, 0.3), (60, 44, 30), "Wood", collide=False)
        box(b, "Portrait", CF(v(x, BY + 8, bd / 2 - 0.3)), (3.6, 4.4, 0.1), (18, 18, 20), collide=False)
        for ex in (-0.6, 0.6):
            box(b, "PortraitEye", CF(v(x + ex, BY + 8.6, bd / 2 - 0.38)), (0.6, 0.6, 0.05), (255, 212, 36), "Neon",
                collide=False)
    # the ledger on a lectern, and the pedestal
    box(b, "Lectern", CF(v(-6, BY + 2, 3)), (2.4, 4, 1.8), (80, 56, 40), "Wood")
    box(b, "Ledger", CF.angles(-0.4, 0, 0, v(-6, BY + 4.2, 3)), (2.2, 0.3, 1.6), (110, 30, 30), "Fabric")
    box(b, "Pedestal", CF.along(v(8, BY, 2), v(8, BY + 3.5, 2)), (3.5, 2.4, 2.4), (160, 156, 150), "Marble", shape="Cylinder")
    collar = box(b, "AncientCollar", CF.along(v(8, BY + 3.8, 2), v(8, BY + 4.1, 2)), (0.3, 1.8, 1.8), (255, 200, 60), "Neon",
                 shape="Cylinder", collide=False)
    collar.add(light("PointLight", "Glow", brightness=2, range_=12, color=(255, 210, 120)))
    for k in range(10):
        box(b, "Scratch", CF.angles(0, 0, 0.2 * (k % 3 - 1), v(bw / 2 - 0.1, BY + 1.5 + (k % 4) * 0.5, -10 + k * 2)),
            (0.05, 2, 0.12), (30, 24, 20), collide=False)
    spawn = box(b, "BasementSpawn", CF.look(v(-bw / 2 + 3, BY + 1, bd / 2 - 8), v(0, 0, -1)), (4, 1, 4), (0, 0, 0),
                collide=False, transparency=1, query=False)
    spawn.meta["hidden"] = True
    world.add(b)


def build_decor():
    """Buyable furniture: the server clones an item into the room when it's owned."""
    folder = Inst("Folder", "Decor")

    def item(name):
        m = Inst("Model", name)
        folder.add(m)
        return m

    bed = item("Bed")
    bx, bz = -26, -21
    box(bed, "BedBase", CF.along(v(bx, 0, bz), v(bx, 1.0, bz)), (1.0, 6.4, 6.4), (150, 80, 120), "Fabric", shape="Cylinder")
    box(bed, "BedCushion", CF.along(v(bx, 0.6, bz), v(bx, 1.1, bz)), (0.5, 5.2, 5.2), (240, 200, 220), "Fabric",
        shape="Cylinder", collide=False)
    yarn = item("Yarn")
    box(yarn, "Ball", CF(v(4, 0.7, 8)), (1.4, 1.4, 1.4), (90, 150, 230), "Fabric", shape="Ball", collide=False)
    box(yarn, "Strand", CF.angles(0, 0.4, 0, v(5.6, 0.06, 8.6)), (3, 0.08, 0.1), (90, 150, 230), "Fabric", collide=False)
    post = item("ScratchPost")
    px, pz = -27, 21
    box(post, "PostBase", CF(v(px, 0.3, pz)), (4, 0.6, 4), (210, 200, 180), "Fabric")
    box(post, "Post", CF.along(v(px, 0.6, pz), v(px, 7, pz)), (6.4, 1.3, 1.3), (200, 170, 120), "Fabric", shape="Cylinder")
    box(post, "PostTop", CF(v(px, 7.2, pz)), (2.6, 0.5, 2.6), (210, 200, 180), "Fabric")
    cam = item("LarryCam")
    box(cam, "Tripod", CF(v(10, 3, 22)), (0.4, 6, 0.4), (40, 40, 44), "Metal")
    box(cam, "Camera", CF(v(10, 6.4, 22)), (1.4, 1, 1.8), (30, 30, 34), "Metal")
    box(cam, "RecLight", CF(v(10.3, 6.8, 21.1)), (0.25, 0.25, 0.1), (255, 40, 40), "Neon", collide=False)
    box(cam, "RingLight", CF.along(v(13, 6.2, 22), v(13, 6.2, 21.7)), (0.3, 3, 3), (255, 250, 240), "Neon", shape="Cylinder",
        collide=False)
    sign(cam, CF.look(v(10, 9, 22), v(0, 0, -1)), (5, 1.2, 0.1), "LIVE", (200, 30, 40), (255, 255, 255))
    tree = item("CatTree")
    tx, tz = 0, -22.5
    box(tree, "TreeBase", CF(v(tx, 0.4, tz)), (6, 0.8, 4), (200, 180, 150), "Fabric")
    for dx in (-1.6, 1.6):
        box(tree, "TreePost", CF.along(v(tx + dx, 0.8, tz), v(tx + dx, 9, tz)), (8.2, 1.1, 1.1), (200, 170, 120), "Fabric",
            shape="Cylinder")
    box(tree, "Platform1", CF(v(tx - 1.6, 5, tz)), (3.4, 0.5, 3.4), (200, 180, 150), "Fabric")
    box(tree, "Platform2", CF(v(tx + 1.6, 9.2, tz)), (3.6, 0.5, 3.6), (200, 180, 150), "Fabric")
    box(tree, "Hammock", CF(v(tx, 3, tz)), (2.6, 0.3, 2.6), (150, 80, 120), "Fabric", collide=False)
    autol = item("AutoLitter")
    box(autol, "Hood", CF(v(27.5, 3, 21.5)), (6.2, 2.4, 5.2), (230, 235, 240), "SmoothPlastic", collide=False,
        transparency=0.0)
    box(autol, "Led", CF(v(27.5, 3.5, 18.85)), (0.6, 0.3, 0.1), (60, 255, 120), "Neon", collide=False)
    chair = item("GrandmaChair")
    cx_, cz_ = -25, 15
    box(chair, "Seat", CF(v(cx_, 2, cz_)), (3, 0.5, 3), (130, 80, 60), "Wood")
    box(chair, "Back", CF.angles(0, 0, 0.15, v(cx_ - 1.4, 4.2, cz_)), (0.4, 4.2, 3), (130, 80, 60), "Wood")
    for sz in (-1.3, 1.3):
        box(chair, "Rocker", CF(v(cx_, 0.3, cz_ + sz)), (4, 0.3, 0.3), (110, 66, 50), "Wood")
        box(chair, "ChairLeg", CF(v(cx_, 1.1, cz_ + sz)), (0.3, 1.6, 0.3), (110, 66, 50), "Wood")
    box(chair, "Cushion", CF(v(cx_, 2.35, cz_)), (2.6, 0.3, 2.6), (170, 90, 160), "Fabric", collide=False)
    box(chair, "Knitting", CF(v(cx_ + 0.4, 2.7, cz_ + 0.6)), (0.8, 0.6, 0.8), (230, 120, 160), "Fabric", collide=False,
        ellipsoid=True)
    vac = item("MopBotDock")
    box(vac, "Dock", CF(v(-8, 0.6, 25)), (3, 1.2, 1), (60, 60, 66), "SmoothPlastic")
    box(vac, "DockLed", CF(v(-8, 1.0, 24.45)), (0.5, 0.3, 0.1), (60, 200, 255), "Neon", collide=False)
    plant = item("MoneyPlant")
    mx, mz = -29.3, -15
    box(plant, "PlantPot", CF.along(v(mx, 0, mz), v(mx, 2.6, mz)), (2.6, 3, 3), (200, 160, 60), "Brick", shape="Cylinder")
    box(plant, "Stem", CF(v(mx, 4.2, mz)), (0.3, 3.2, 0.3), (60, 110, 50), "Grass", collide=False)
    for k in range(6):
        a = k * math.pi / 3
        box(plant, "MoneyLeaf", CF.angles(0.5 * math.cos(a), a, 0.5 * math.sin(a), v(mx + math.cos(a) * 0.9, 4.2 + (k % 3) * 0.7,
            mz + math.sin(a) * 0.9)), (1.2, 0.06, 0.6), (90, 190, 100), "SmoothPlastic", collide=False)
    statue = item("LarryStatue")
    sx_, sz_ = 28.5, -10
    box(statue, "Plinth", CF(v(sx_, 1, sz_)), (4, 2, 4), (230, 226, 216), "Marble")
    box(statue, "GoldBody", CF(v(sx_, 3.6, sz_)), (2.4, 3.2, 3.0), (255, 200, 60), "Metal", ellipsoid=True)
    box(statue, "GoldHead", CF(v(sx_ - 0.4, 5.9, sz_)), (2.0, 1.8, 2.0), (255, 200, 60), "Metal", ellipsoid=True)
    for ez in (-0.55, 0.55):
        box(statue, "GoldEar", CF(v(sx_ - 0.4, 7.0, sz_ + ez)), (0.5, 0.9, 0.5), (255, 200, 60), "Metal", collide=False)
    gbowl = item("GoldenBowl")
    box(gbowl, "GoldRim", CF.along(v(13, 0.62, -19), v(13, 0.78, -19)), (0.16, 3.4, 3.4), (255, 200, 60), "Metal",
        shape="Cylinder", collide=False)
    return folder
