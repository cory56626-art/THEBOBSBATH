"""The Yellow Rooms: a seeded maze of damp carpet, mono-yellow wallpaper and buzzing light panels.

    lvl = build_level(seed)
    lvl.root      Inst tree for Workspace ("Level" folder)
    lvl.data      dict exported to ReplicatedStorage.LevelData (grid, places, spawns) for bots, entities and photos

Grid: cells of CELL studs, W x H cells. Every cell edge is either wall or open. Blocks are 2x2 cells; a maze is
carved over blocks, then loops, open rooms, a pillar hall, a dark wing and a long hallway are cut into it, and a
repair pass makes every walkable cell reachable. Places (photo subjects) are dressed last.
"""
from __future__ import annotations

import math
import random

from rbx import CF, Inst, light, part

CELL = 8.0
W = H = 52
BW, BH = W // 2, H // 2
X0 = -W * CELL / 2
Z0 = -H * CELL / 2
CEIL = 11.0
WALL_T = 0.6

# per-cell flags (exported)
F_E, F_N, F_DARK, F_WET, F_SEALED, F_DEAD = 1, 2, 4, 8, 16, 32

COL_WALL = (199, 181, 103)
COL_BASE = (128, 110, 62)
COL_CARPET = (146, 124, 74)
COL_WET = (101, 87, 52)
COL_CEIL = (214, 206, 162)
COL_GRID = (176, 166, 124)
COL_PANEL = (255, 247, 218)
COL_PANEL_DEAD = (128, 125, 108)
COL_DARKWALL = (150, 136, 80)


def cx(x):
    return X0 + (x + 0.5) * CELL


def cz(z):
    return Z0 + (z + 0.5) * CELL


class Grid:
    def __init__(self):
        self.e = [[True] * H for _ in range(W)]  # wall on the east edge of (x, z)
        self.n = [[True] * H for _ in range(W)]  # wall on the north (+z) edge of (x, z)
        self.f = [[0] * H for _ in range(W)]

    def inside(self, x, z):
        return 0 <= x < W and 0 <= z < H

    def blocked(self, x, z, dx, dz):
        if dx == 1:
            return x >= W - 1 or self.e[x][z]
        if dx == -1:
            return x <= 0 or self.e[x - 1][z]
        if dz == 1:
            return z >= H - 1 or self.n[x][z]
        return z <= 0 or self.n[x][z - 1]

    def set(self, x, z, dx, dz, wall):
        if dx == 1 and x < W - 1:
            self.e[x][z] = wall
        elif dx == -1 and x > 0:
            self.e[x - 1][z] = wall
        elif dz == 1 and z < H - 1:
            self.n[x][z] = wall
        elif dz == -1 and z > 0:
            self.n[x][z - 1] = wall

    def walkable(self, x, z):
        return self.inside(x, z) and not (self.f[x][z] & F_SEALED)


DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


class Level:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.g = Grid()
        self.taken = set()  # blocks used by zones/places
        self.places = []
        self.spawns = []
        self.pillars = []  # (x, z, radius)
        self.props = Inst("Folder", "Props")
        self.place_folder = Inst("Folder", "Places")
        self.window_edges = {}  # (x, z, 'e'|'n') -> builder
        self.static_lights = []
        self.long_hall = None

    # ------------------------------------------------------------------ carving
    def open_block_edge(self, bx, bz, dx, dz, mode="full"):
        g = self.g
        if dx == 1:
            cells = [(2 * bx + 1, 2 * bz), (2 * bx + 1, 2 * bz + 1)]
        elif dx == -1:
            cells = [(2 * bx, 2 * bz), (2 * bx, 2 * bz + 1)]
        elif dz == 1:
            cells = [(2 * bx, 2 * bz + 1), (2 * bx + 1, 2 * bz + 1)]
        else:
            cells = [(2 * bx, 2 * bz), (2 * bx + 1, 2 * bz)]
        if mode == "door":
            cells = [self.rng.choice(cells)]
        for x, z in cells:
            g.set(x, z, dx, dz, False)

    def carve(self):
        g, rng = self.g, self.rng
        for bx in range(BW):
            for bz in range(BH):
                x, z = 2 * bx, 2 * bz
                g.e[x][z] = g.e[x][z + 1] = False
                g.n[x][z] = g.n[x + 1][z] = False
        seen = {(BW // 2, BH // 2)}
        stack = [(BW // 2, BH // 2)]
        while stack:
            b = stack[-1]
            nxt = [(b[0] + dx, b[1] + dz, dx, dz) for dx, dz in DIRS
                   if 0 <= b[0] + dx < BW and 0 <= b[1] + dz < BH and (b[0] + dx, b[1] + dz) not in seen]
            if not nxt:
                stack.pop()
                continue
            nx, nz, dx, dz = rng.choice(nxt)
            self.open_block_edge(b[0], b[1], dx, dz, "door" if rng.random() < 0.4 else "full")
            seen.add((nx, nz))
            stack.append((nx, nz))
        # loops: the backrooms are never a clean maze
        for bx in range(BW):
            for bz in range(BH):
                for dx, dz in ((1, 0), (0, 1)):
                    if bx + dx < BW and bz + dz < BH and rng.random() < 0.34:
                        self.open_block_edge(bx, bz, dx, dz, "door" if rng.random() < 0.45 else "full")
        # nooks: an internal partition in some blocks
        for bx in range(BW):
            for bz in range(BH):
                if rng.random() < 0.14:
                    x, z = 2 * bx, 2 * bz
                    if rng.random() < 0.5:
                        g.e[x][z + rng.randint(0, 1)] = True
                    else:
                        g.n[x + rng.randint(0, 1)][z] = True

    def clear_rect(self, bx0, bz0, bw, bh):
        """Open every edge inside a block rectangle (an open-plan room)."""
        g = self.g
        for x in range(2 * bx0, 2 * (bx0 + bw)):
            for z in range(2 * bz0, 2 * (bz0 + bh)):
                if x < 2 * (bx0 + bw) - 1:
                    g.e[x][z] = False
                if z < 2 * (bz0 + bh) - 1:
                    g.n[x][z] = False

    def free_rect(self, bw, bh, margin=1, avoid_center=True, tries=400):
        rng = self.rng
        for _ in range(tries):
            bx = rng.randint(margin, BW - bw - margin)
            bz = rng.randint(margin, BH - bh - margin)
            rect = {(x, z) for x in range(bx - 1, bx + bw + 1) for z in range(bz - 1, bz + bh + 1)}
            if rect & self.taken:
                continue
            if avoid_center and abs(bx + bw / 2 - BW / 2) < 4 and abs(bz + bh / 2 - BH / 2) < 4:
                continue
            for x in range(bx, bx + bw):
                for z in range(bz, bz + bh):
                    self.taken.add((x, z))
            return bx, bz
        raise RuntimeError("no room for a zone")

    def zones(self):
        g, rng = self.g, self.rng
        # the pillar hall: a huge open room held up by square pillars
        bx, bz = self.free_rect(7, 6)
        self.clear_rect(bx, bz, 7, 6)
        self.pillar_hall = (bx, bz, 7, 6)
        for px in range(bx + 1, bx + 7):
            for pz in range(bz + 1, bz + 6):
                self.pillars.append((X0 + 2 * px * CELL, Z0 + 2 * pz * CELL, 1.3))
        # a few open-plan rooms
        self.rooms = []
        for w_, h_ in ((3, 2), (2, 3), (3, 3), (2, 2), (4, 2), (2, 2)):
            try:
                r = self.free_rect(w_, h_)
            except RuntimeError:
                continue
            self.clear_rect(r[0], r[1], w_, h_)
            self.rooms.append((r[0], r[1], w_, h_))
        # the lone chair's room (3x3, empty)
        self.chair_room = self.free_rect(3, 3)
        self.clear_rect(*self.chair_room, 3, 3)
        # the dark wing: no working lights at all
        bx, bz = self.free_rect(6, 6, avoid_center=True)
        self.dark = (bx, bz, 6, 6)
        for x in range(2 * bx, 2 * (bx + 6)):
            for z in range(2 * bz, 2 * (bz + 6)):
                g.f[x][z] |= F_DARK
        # the long hallway: one cell wide, 13 blocks long, sealed rooms on its south side
        L = 13
        for _ in range(300):
            hb = rng.randint(1, BW - L - 1)
            hz = rng.randint(2, BH - 3)
            rect = {(x, z) for x in range(hb - 1, hb + L + 1) for z in range(hz - 1, hz + 2)}
            if not rect & self.taken:
                break
        else:
            raise RuntimeError("no room for the long hallway")
        for x in range(hb, hb + L):
            self.taken.add((x, hz))
        z = 2 * hz + 1
        x0, x1 = 2 * hb, 2 * (hb + L) - 1
        for x in range(x0, x1 + 1):
            g.set(x, z, 0, 1, True)
            g.set(x, z, 0, -1, True)
            if x < x1:
                g.set(x, z, 1, 0, False)
            g.f[x][z - 1] |= F_SEALED
            for dx, dz in DIRS:
                g.set(x, z - 1, dx, dz, True)
        g.set(x0, z, -1, 0, False)
        g.set(x1, z, 1, 0, False)
        self.long_hall = (x0, x1, z)
        # a sealed room you can only look into through a window
        for _ in range(400):
            wx, wz = rng.randint(2, W - 3), rng.randint(2, H - 3)
            if (wx // 2, wz // 2) in self.taken or g.f[wx][wz]:
                continue
            # the viewer stands south of it
            if g.f[wx][wz - 1] & F_SEALED:
                continue
            break
        self.taken.add((wx // 2, wz // 2))
        g.f[wx][wz] |= F_SEALED
        for dx, dz in DIRS:
            g.set(wx, wz, dx, dz, True)
        self.window_cell = (wx, wz)

    def repair(self):
        """Make every walkable cell reachable from the middle, opening the fewest walls."""
        g, rng = self.g, self.rng
        start = (W // 2, H // 2)
        while True:
            seen = {start}
            stack = [start]
            while stack:
                x, z = stack.pop()
                for dx, dz in DIRS:
                    nx, nz = x + dx, z + dz
                    if g.walkable(nx, nz) and (nx, nz) not in seen and not g.blocked(x, z, dx, dz):
                        seen.add((nx, nz))
                        stack.append((nx, nz))
            frontier = []
            for x, z in seen:
                for dx, dz in DIRS:
                    nx, nz = x + dx, z + dz
                    if g.walkable(nx, nz) and (nx, nz) not in seen:
                        frontier.append((x, z, dx, dz))
            if not frontier:
                break
            x, z, dx, dz = rng.choice(frontier)
            g.set(x, z, dx, dz, False)
        self.reachable = seen

    def flags(self):
        g, rng = self.g, self.rng
        # wet carpet patches (squelchy and loud)
        for _ in range(26):
            bx, bz = rng.randrange(BW), rng.randrange(BH)
            for _ in range(rng.randint(1, 4)):
                x, z = 2 * bx + rng.randint(0, 1), 2 * bz + rng.randint(0, 1)
                if not g.f[x][z] & F_SEALED:
                    g.f[x][z] |= F_WET
        # dead panels
        for x in range(W):
            for z in range(H):
                if rng.random() < 0.05:
                    g.f[x][z] |= F_DEAD

    # ------------------------------------------------------------------ places and spawns
    def pick_block(self, ok, spread=5, avoid_center=True):
        rng = self.rng
        cands = [(bx, bz) for bx in range(1, BW - 1) for bz in range(1, BH - 1) if (bx, bz) not in self.taken]
        rng.shuffle(cands)
        for bx, bz in cands:
            if avoid_center and abs(bx - BW / 2) < 3 and abs(bz - BH / 2) < 3:
                continue
            if any(abs(bx - p["bx"]) + abs(bz - p["bz"]) < spread for p in self.places):
                continue
            if any((2 * bx + i, 2 * bz + j) not in self.reachable for i in (0, 1) for j in (0, 1)):
                continue
            if any(self.g.f[2 * bx + i][2 * bz + j] & F_DARK for i in (0, 1) for j in (0, 1)):
                continue
            r = ok(bx, bz)
            if r:
                self.taken.add((bx, bz))
                return bx, bz, r
        raise RuntimeError("no block for a place")

    def block_wall(self, bx, bz):
        """A full-length wall on one side of a block, seen from inside: (dx, dz) pointing at the wall, or None."""
        g = self.g
        sides = []
        for dx, dz in DIRS:
            if dx == 1:
                cells = [(2 * bx + 1, 2 * bz), (2 * bx + 1, 2 * bz + 1)]
            elif dx == -1:
                cells = [(2 * bx, 2 * bz), (2 * bx, 2 * bz + 1)]
            elif dz == 1:
                cells = [(2 * bx, 2 * bz + 1), (2 * bx + 1, 2 * bz + 1)]
            else:
                cells = [(2 * bx, 2 * bz), (2 * bx + 1, 2 * bz)]
            if all(g.blocked(x, z, dx, dz) for x, z in cells):
                sides.append((dx, dz))
        return self.rng.choice(sides) if sides else None

    def add_place(self, pid, name, hint, target, bx, bz, min_d=5, max_d=34, need_light=True):
        self.places.append({"id": pid, "name": name, "hint": hint, "x": round(target[0], 2), "y": round(target[1], 2),
                            "z": round(target[2], 2), "minD": min_d, "maxD": max_d, "needLight": need_light,
                            "bx": bx, "bz": bz})

    def spawn_points(self):
        rng = self.rng
        cands = [(bx, bz) for bx in range(1, BW - 1) for bz in range(1, BH - 1) if (bx, bz) not in self.taken]
        rng.shuffle(cands)
        cands.sort(key=lambda b: abs(b[0] - BW / 2) + abs(b[1] - BH / 2) > 9)  # prefer the middle first
        for bx, bz in cands:
            cells = [(2 * bx + i, 2 * bz + j) for i in (0, 1) for j in (0, 1)]
            if any(c not in self.reachable or self.g.f[c[0]][c[1]] & (F_DARK | F_WET) for c in cells):
                continue
            if any(abs(bx - s[2]) + abs(bz - s[3]) < 5 for s in self.spawns):
                continue
            self.spawns.append((X0 + (2 * bx + 1) * CELL, Z0 + (2 * bz + 1) * CELL, bx, bz))
            if len(self.spawns) >= 14:
                break


# ---------------------------------------------------------------------- small prop builders

def P(folder, name, pos, size, color, mat="SmoothPlastic", rot=(0, 0, 0), collide=False, **kw):
    p = part(name, CF.angles(*rot, p=pos), size, color, mat, anchored=True, collide=collide, **kw)
    folder.add(p)
    return p


def facing_cf(pos, yaw):
    return CF.angles(0, yaw, 0, p=pos)


def chair(folder, pos, yaw, tipped=False, collide=True):
    """An office chair; pos is the seat centre on the floor (y ignored)."""
    m = Inst("Model", "Chair")
    base = CF.angles(0, yaw, 0, p=(pos[0], 0, pos[2]))
    if tipped:
        base = base * CF.angles(0, 0, math.pi / 2, p=(0, 1.2, 0))

    def add(name, off, size, color, mat="SmoothPlastic", shape="Block", rot=(0, 0, 0)):
        cf = base * CF.angles(*rot, p=off)
        m.add(part(name, cf, size, color, mat, anchored=True, collide=collide, shape=shape))

    add("Seat", (0, 2.0, 0), (2.2, 0.45, 2.2), (60, 62, 70), "Fabric")
    add("Back", (0, 3.4, 1.0), (2.2, 2.4, 0.35), (60, 62, 70), "Fabric")
    add("Post", (0, 1.1, 0), (1.6, 0.3, 0.3), (40, 40, 44), "Metal", "Cylinder", (0, 0, math.pi / 2))
    for i in range(5):
        a = i * 2 * math.pi / 5
        add("Leg", (math.cos(a) * 0.8, 0.25, math.sin(a) * 0.8), (1.6, 0.2, 0.25), (35, 35, 38), "Metal",
            rot=(0, -a, 0))
    folder.add(m)
    return m


def wet_sign(folder, pos, yaw):
    m = Inst("Model", "WetFloorSign")
    base = facing_cf((pos[0], 0, pos[2]), yaw)
    for s in (-1, 1):
        cf = base * CF.angles(s * 0.22, 0, 0, p=(0, 1.35, s * 0.32))
        m.add(part("Board", cf, (1.5, 2.7, 0.12), (236, 196, 30), "SmoothPlastic", anchored=True))
    folder.add(m)


def box(folder, pos, yaw, size=(2.2, 1.6, 1.8), color=(160, 128, 84)):
    p = part("Box", facing_cf((pos[0], size[1] / 2, pos[2]), yaw), size, color, "SmoothPlastic", anchored=True,
             collide=True)
    p.tag("MatCardboard")
    folder.add(p)
    return p


def wall_frame(dx, dz, bx, bz):
    """Origin and axes for dressing the inside face of a block's wall: returns (origin_at_floor, along, inward, yaw)."""
    mid_x = X0 + (2 * bx + 1) * CELL
    mid_z = Z0 + (2 * bz + 1) * CELL
    half = CELL
    if dx == 1:
        o = (mid_x + half - WALL_T / 2, 0, mid_z)
        along, inward = (0, 0, 1), (-1, 0, 0)
    elif dx == -1:
        o = (mid_x - half + WALL_T / 2, 0, mid_z)
        along, inward = (0, 0, -1), (1, 0, 0)
    elif dz == 1:
        o = (mid_x, 0, mid_z + half - WALL_T / 2)
        along, inward = (-1, 0, 0), (0, 0, -1)
    else:
        o = (mid_x, 0, mid_z - half + WALL_T / 2)
        along, inward = (1, 0, 0), (0, 0, 1)
    yaw = math.atan2(-inward[0], -inward[2])  # LookVector = inward
    return o, along, inward, yaw


def at(o, along, inward, a, up, i):
    return (o[0] + along[0] * a + inward[0] * i, o[1] + up, o[2] + along[2] * a + inward[2] * i)


# ---------------------------------------------------------------------- places

def dress_places(L: Level):
    g, rng, F = L.g, L.rng, L.place_folder

    def wall_place(pid, name, hint, builder, **kw):
        bx, bz, side = L.pick_block(lambda bx, bz: L.block_wall(bx, bz))
        folder = Inst("Model", pid)
        F.add(folder)
        o, along, inward, yaw = wall_frame(side[0], side[1], bx, bz)
        target = builder(folder, o, along, inward, yaw)
        L.add_place(pid, name, hint, target, bx, bz, **kw)

    def floor_place(pid, name, hint, builder, **kw):
        bx, bz, _ = L.pick_block(lambda bx, bz: True)
        folder = Inst("Model", pid)
        F.add(folder)
        centre = (X0 + (2 * bx + 1) * CELL, 0, Z0 + (2 * bz + 1) * CELL)
        target = builder(folder, centre, bx, bz)
        L.add_place(pid, name, hint, target, bx, bz, **kw)

    # 1. the lone chair, dead centre of an empty room
    bx, bz = L.chair_room
    c = (X0 + (2 * bx + 3) * CELL, 0, Z0 + (2 * bz + 3) * CELL)
    m = Inst("Model", "lone_chair")
    F.add(m)
    chair(m, c, rng.random() * 6.28)
    L.add_place("lone_chair", "The Lone Chair", "Someone left a seat in the middle of nothing.", (c[0], 2.4, c[2]),
                bx + 1, bz + 1, 8, 40)

    # 2. the long hallway (photograph it from inside, looking down its length)
    x0, x1, z = L.long_hall
    far = (cx(x1) - 2, 5.5, cz(z))
    m = Inst("Model", "long_hall")
    F.add(m)
    P(m, "Doorstop", (far[0], 0.35, far[2]), (1.2, 0.7, 0.8), (150, 40, 34), "SmoothPlastic")
    L.add_place("long_hall", "The Long Hallway", "A hallway that goes on longer than the building should.", far,
                x1 // 2, z // 2, 40, 140)

    # 3. the socket wall
    def sockets(f, o, along, inward, yaw):
        for i in range(-5, 6):
            for j in range(4):
                a = i * 1.25 + rng.uniform(-0.15, 0.15)
                up = 1.2 + j * 1.6 + rng.uniform(-0.2, 0.2)
                P(f, "Socket", at(o, along, inward, a, up, 0.06), (0.55, 0.8, 0.1), (236, 230, 210),
                  rot=(0, yaw, 0))
                P(f, "Holes", at(o, along, inward, a, up, 0.12), (0.25, 0.45, 0.04), (40, 36, 30), rot=(0, yaw, 0))
        return at(o, along, inward, 0, 3.6, 0.2)
    wall_place("socket_wall", "The Socket Wall", "Sixty outlets and nothing plugged in.", sockets)

    # 4. the leak
    def leak(f, c, bx, bz):
        for i in (0, 1):
            for j in (0, 1):
                g.f[2 * bx + i][2 * bz + j] |= F_WET
        P(f, "Hole", (c[0], CEIL - 0.04, c[2]), (4, 0.12, 4), (24, 22, 16))
        P(f, "Puddle", (c[0], 0.06, c[2]), (7, 0.05, 6), (70, 80, 84), "Glass", transparency=0.25,
          reflectance=0.25)
        b = part("Bucket", CF.angles(0, 0, 0, p=(c[0] + 0.6, 0.9, c[2] - 0.4)), (1.8, 1.8, 1.8), (180, 60, 40),
                 "SmoothPlastic", shape="Cylinder", anchored=True, collide=True)
        b.set("CFrame", "CoordinateFrame", CF.angles(0, 0, math.pi / 2, p=(c[0] + 0.6, 0.9, c[2] - 0.4)))
        f.add(b)
        for k in range(4):
            P(f, "Drip", (c[0] + 0.6, CEIL - 1.5 - k * 2.4, c[2] - 0.4), (0.12, 0.45, 0.12), (150, 180, 200),
              "Glass", transparency=0.3)
        return (c[0] + 0.6, 2.0, c[2] - 0.4)
    floor_place("leak", "The Leak", "Water drips from a ceiling with no floor above it.", leak)

    # 5. stairs to nowhere (you can climb them; they end in the ceiling)
    def stairs(f, o, along, inward, yaw):
        for k in range(9):
            h = (k + 1) * 1.15
            P(f, "Step", at(o, along, inward, -4.8 + k * 1.2, h / 2, 2.2), (1.2, h, 4.0), (172, 156, 98), "Concrete",
              rot=(0, yaw, 0), collide=True)
        return at(o, along, inward, 0.0, 6.0, 2.2)
    wall_place("stairs", "Stairs to Nowhere", "Nine steps up and straight into the ceiling.", stairs, min_d=6)

    # 6. the exit that isn't
    def exit_sign(f, o, along, inward, yaw):
        for a in (-2.0, 2.0):
            P(f, "Frame", at(o, along, inward, a, 3.8, 0.12), (0.4, 7.6, 0.25), (90, 74, 50), "Wood", rot=(0, yaw, 0))
        P(f, "Lintel", at(o, along, inward, 0, 7.7, 0.12), (4.4, 0.4, 0.25), (90, 74, 50), "Wood", rot=(0, yaw, 0))
        sign = P(f, "ExitSign", at(o, along, inward, 0, 8.9, 0.35), (2.6, 0.9, 0.3), (40, 200, 90), "Neon",
                 rot=(0, yaw, 0))
        sign.add(light("PointLight", "Glow", brightness=0.8, range_=10, color=(80, 255, 140)))
        return at(o, along, inward, 0, 6.0, 0.4)
    wall_place("exit_sign", "The Exit That Isn't", "A glowing EXIT sign over a door that was never there.", exit_sign)

    # 7. the vending machine
    def vending(f, o, along, inward, yaw):
        P(f, "Body", at(o, along, inward, 0, 3.6, 1.6), (4.0, 7.2, 3.0), (140, 30, 34), "Metal", rot=(0, yaw, 0),
          collide=True)
        front = P(f, "Glass", at(o, along, inward, -0.5, 4.2, 3.12), (2.6, 5.0, 0.1), (200, 220, 230), "Neon",
                  rot=(0, yaw, 0), transparency=0.55)
        front.add(light("SurfaceLight", "Glow", brightness=0.9, range_=9, color=(210, 230, 255), face="Front"))
        for r in range(4):
            for c2 in range(3):
                P(f, "Can", at(o, along, inward, -1.4 + c2 * 0.9, 2.4 + r * 1.2, 3.0), (0.5, 0.8, 0.5),
                  rng.choice([(200, 40, 40), (40, 120, 200), (230, 200, 40), (60, 170, 80)]), rot=(0, yaw, 0))
        P(f, "Slot", at(o, along, inward, 1.4, 4.0, 3.12), (0.5, 1.6, 0.1), (30, 30, 30), rot=(0, yaw, 0))
        P(f, "Plug", at(o, along, inward, 2.6, 0.4, 0.3), (0.5, 0.3, 0.3), (20, 20, 20), rot=(0, yaw, 0))
        return at(o, along, inward, 0, 4.2, 3.2)
    wall_place("vending", "The Vending Machine", "Unplugged, but the light inside is still on.", vending)

    # 8. the pillar field (tally marks scratched into the middle pillar)
    bx, bz, bw, bh = L.pillar_hall
    px, pz, _ = min(L.pillars, key=lambda p: (p[0] - (X0 + (2 * bx + bw) * CELL)) ** 2
                    + (p[1] - (Z0 + (2 * bz + bh) * CELL)) ** 2)
    m = Inst("Model", "pillar_field")
    F.add(m)
    for k in range(13):
        P(m, "Tally", (px - 1.0 + (k % 5) * 0.4 + (k // 5) * 2.4 - 1.6, 4.5, pz - 1.32), (0.1, 1.4, 0.06),
          (60, 46, 30), rot=(0, 0, 0.5 if k % 5 == 4 else 0))
    L.add_place("pillar_field", "The Pillar Field", "A hall of pillars holding up nothing. One has been counted on.",
                (px, 4.5, pz - 1.3), (px - X0) // 16, (pz - Z0) // 16, 6, 45)

    # 9. the last light, in the middle of the dark wing
    dbx, dbz, dw, dh = L.dark
    lx, lz = 2 * dbx + dw, 2 * dbz + dh
    c = (cx(lx), 0, cz(lz))
    m = Inst("Model", "last_light")
    F.add(m)
    pan = P(m, "Panel", (c[0], CEIL - 0.1, c[2]), (4, 0.15, 2), COL_PANEL, "Neon")
    pan.add(light("SurfaceLight", "Light", brightness=1.6, range_=16, color=(255, 236, 190), face="Bottom",
                  shadows=True, angle=120))
    P(m, "Desk", (c[0], 2.4, c[2]), (5, 0.3, 2.6), (120, 96, 66), "Wood", collide=True)
    for sx in (-2.2, 2.2):
        for sz in (-1.0, 1.0):
            P(m, "DeskLeg", (c[0] + sx, 1.2, c[2] + sz), (0.3, 2.4, 0.3), (60, 50, 40), "Metal")
    P(m, "Paper", (c[0] - 0.8, 2.6, c[2]), (1.2, 0.05, 1.6), (240, 236, 220), rot=(0, 0.3, 0))
    P(m, "Mug", (c[0] + 1.2, 2.9, c[2] + 0.2), (0.6, 0.8, 0.6), (220, 220, 225), shape="Cylinder",
      rot=(0, 0, math.pi / 2))
    chair(m, (c[0], 0, c[2] + 2.6), 0)
    L.add_place("last_light", "The Last Light", "Deep in the dark wing, one panel still works.", (c[0], 2.8, c[2]),
                lx // 2, lz // 2, 5, 40)

    # 10. the little door
    def little_door(f, o, along, inward, yaw):
        a = rng.uniform(-3, 3)
        P(f, "Door", at(o, along, inward, a, 1.5, 0.08), (2.0, 3.0, 0.15), (150, 120, 80), "Wood", rot=(0, yaw, 0))
        P(f, "Frame", at(o, along, inward, a, 1.55, 0.04), (2.4, 3.2, 0.08), (90, 74, 50), "Wood", rot=(0, yaw, 0))
        P(f, "Knob", at(o, along, inward, a + 0.6, 1.4, 0.25), (0.25, 0.25, 0.25), (220, 190, 80), "Metal",
          shape="Ball")
        return at(o, along, inward, a, 1.5, 0.3)
    wall_place("little_door", "The Little Door", "A door built for something much smaller than you.", little_door,
               min_d=3, max_d=24)

    # 11. the wall phone
    def phone(f, o, along, inward, yaw):
        P(f, "Box", at(o, along, inward, 0, 5.0, 0.25), (1.2, 2.0, 0.4), (200, 196, 180), rot=(0, yaw, 0))
        P(f, "Receiver", at(o, along, inward, 0.2, 2.2, 0.5), (0.45, 1.6, 0.45), (30, 30, 32), rot=(0.3, yaw, 0.2))
        for k in range(6):
            P(f, "Cord", at(o, along, inward, 0.1 + 0.03 * k, 4.0 - k * 0.27, 0.4), (0.08, 0.3, 0.08), (30, 30, 32))
        return at(o, along, inward, 0, 4.0, 0.5)
    wall_place("phone", "The Phone", "The receiver is off the hook. Something is breathing on the line.", phone,
               min_d=3, max_d=26)

    # 12. lost and found
    def lost_found(f, c, bx, bz):
        q = (c[0] + rng.uniform(-3, 3), 0, c[2] + rng.uniform(-3, 3))
        box(f, q, rng.random(), (3, 1.8, 2.2))
        for k in range(7):
            ang = rng.random() * 6.28
            r = rng.uniform(1.6, 3.0)
            P(f, "Shoe", (q[0] + math.cos(ang) * r, 0.3, q[2] + math.sin(ang) * r), (0.7, 0.55, 1.4),
              rng.choice([(40, 40, 44), (200, 200, 205), (120, 60, 40), (60, 80, 160)]), rot=(0, ang, 0))
        P(f, "Label", (q[0], 1.85, q[2]), (1.4, 0.05, 0.6), (240, 236, 220))
        return (q[0], 1.2, q[2])
    floor_place("lost_found", "Lost and Found", "A box of shoes. All left feet.", lost_found)

    # 13. the window into the sealed room
    wx, wz = L.window_cell
    m = Inst("Model", "window")
    F.add(m)
    L.window_edges[(wx, wz - 1, "n")] = m
    inner = (cx(wx), 0, cz(wz))
    chair(m, (inner[0], 0, inner[2] + 1.5), math.pi)
    bulb = P(m, "Bulb", (inner[0], CEIL - 1.5, inner[2]), (0.6, 0.6, 0.6), (255, 120, 90), "Neon", shape="Ball")
    bulb.add(light("PointLight", "Light", brightness=0.9, range_=11, color=(255, 110, 80)))
    L.add_place("window", "The Window", "A window into a room with no door.", (inner[0], 3.0, inner[2]),
                wx // 2, wz // 2, 4, 30)

    # 14. the water cooler
    def cooler(f, o, along, inward, yaw):
        P(f, "Base", at(o, along, inward, 1.5, 1.8, 1.2), (1.6, 3.6, 1.6), (225, 225, 222), rot=(0, yaw, 0),
          collide=True)
        jug = P(f, "Jug", at(o, along, inward, 1.5, 4.5, 1.2), (1.8, 1.3, 1.3), (120, 200, 255), "Glass",
                shape="Cylinder", rot=(0, 0, math.pi / 2), transparency=0.35)
        jug.add(light("PointLight", "Glow", brightness=0.7, range_=8, color=(120, 210, 255)))
        P(f, "Cup", at(o, along, inward, 0.2, 0.15, 1.8), (0.3, 0.4, 0.3), (245, 245, 245), rot=(0, 0, 1.4))
        return at(o, along, inward, 1.5, 4.0, 1.4)
    wall_place("cooler", "The Water Cooler", "Full, cold and glowing faintly blue.", cooler, min_d=3, max_d=28)

    # 15. handprints climbing the wall
    def handprints(f, o, along, inward, yaw):
        for k in range(9):
            a = math.sin(k * 1.7) * 1.6
            up = 1.8 + k * 1.0
            P(f, "Palm", at(o, along, inward, a, up, 0.03), (0.55, 0.65, 0.04), (70, 56, 34), rot=(0, yaw, 0),
              transparency=0.15)
            for fi in range(4):
                P(f, "Finger", at(o, along, inward, a - 0.24 + fi * 0.16, up + 0.55, 0.03), (0.09, 0.38, 0.04),
                  (70, 56, 34), rot=(0, yaw, 0), transparency=0.15)
        return at(o, along, inward, 0, 5.0, 0.1)
    wall_place("handprints", "The Handprints", "They go all the way up to the ceiling.", handprints, min_d=3)

    # 16. the hole
    def hole(f, c, bx, bz):
        P(f, "Pit", (c[0], 0.04, c[2]), (6, 0.06, 6), (6, 5, 4))
        for sx in (-1, 1):
            for sz in (-1, 1):
                P(f, "Pole", (c[0] + sx * 3.6, 1.6, c[2] + sz * 3.6), (0.3, 3.2, 0.3), (230, 200, 40), collide=True)
        for k, (ax, az, ln, rx) in enumerate(((0, 3.6, 7.2, 0), (0, -3.6, 7.2, 0), (3.6, 0, 7.2, 1), (-3.6, 0, 7.2, 1))):
            P(f, "Tape", (c[0] + ax, 2.6, c[2] + az), (ln, 0.3, 0.06) if not rx else (0.06, 0.3, ln), (240, 210, 30))
        barrier = P(f, "Barrier", (c[0], 3, c[2]), (7.2, 6, 7.2), (0, 0, 0), collide=True, transparency=1)
        barrier.tag("NoCamera")
        return (c[0], 0.5, c[2])
    floor_place("hole", "The Hole", "Taped off. You can't see the bottom.", hole, min_d=4, max_d=30)


# ---------------------------------------------------------------------- geometry

def build_geometry(L: Level) -> Inst:
    g, rng = L.g, L.rng
    root = Inst("Folder", "Level")
    walls = Inst("Folder", "Walls")
    floor = Inst("Folder", "Floor")
    ceil = Inst("Folder", "Ceiling")
    panels = Inst("Folder", "Panels")
    root.add(walls, floor, ceil, panels, L.props, L.place_folder)

    def wall_part(cf, size, dark=False):
        p = part("Wall", cf, size, COL_DARKWALL if dark else COL_WALL, "SmoothPlastic", anchored=True, collide=True)
        p.tag("MatPlaster")
        walls.add(p)
        base = part("Baseboard", cf.translated((0, -CEIL / 2 + 0.3, 0)), (size[0] + 0.14, 0.6, size[2] + 0.14),
                    COL_BASE, "Wood", anchored=True, collide=False, shadow=False)
        walls.add(base)

    def is_dark(x, z):
        return g.inside(x, z) and bool(g.f[x][z] & F_DARK)

    def visible_edge(x, z, dx, dz):
        a = g.walkable(x, z)
        b = g.walkable(x + dx, z + dz)
        return a or b

    # east edges (x = X0 + (x+1)*CELL) and the west boundary
    for x in range(-1, W):
        z = 0
        while z < H:
            def wall_here(zz):
                if x == -1:
                    return g.walkable(0, zz)
                if (x, zz, "e") in L.window_edges:
                    return False
                return g.e[x][zz] and visible_edge(x, zz, 1, 0)
            if not wall_here(z):
                z += 1
                continue
            z0 = z
            while z < H and wall_here(z):
                z += 1
            xw = X0 + (x + 1) * CELL
            zc = Z0 + (z0 + z) / 2 * CELL
            ln = (z - z0) * CELL + WALL_T
            dark = is_dark(x, z0) and is_dark(x + 1, z0)
            wall_part(CF(p=(xw, CEIL / 2, zc)), (WALL_T, CEIL, ln), dark)
    # north edges and the south boundary
    for z in range(-1, H):
        x = 0
        while x < W:
            def wall_here(xx):
                if z == -1:
                    return g.walkable(xx, 0)
                if (xx, z, "n") in L.window_edges:
                    return False
                return g.n[xx][z] and visible_edge(xx, z, 0, 1)
            if not wall_here(x):
                x += 1
                continue
            x0 = x
            while x < W and wall_here(x):
                x += 1
            zw = Z0 + (z + 1) * CELL
            xc = X0 + (x0 + x) / 2 * CELL
            ln = (x - x0) * CELL + WALL_T
            dark = is_dark(x0, z) and is_dark(x0, z + 1)
            wall_part(CF(p=(xc, CEIL / 2, zw)), (ln, CEIL, WALL_T), dark)

    # the window wall
    for (x, z, kind), _m in L.window_edges.items():
        zw = Z0 + (z + 1) * CELL
        xc = cx(x)
        for part_def in (((xc - 2.9, 5.5, zw), (2.2 + WALL_T, 11, WALL_T)),
                         ((xc + 2.9, 5.5, zw), (2.2 + WALL_T, 11, WALL_T)),
                         ((xc, 1.6, zw), (3.6, 3.2, WALL_T)),
                         ((xc, 8.6, zw), (3.6, 4.8, WALL_T))):
            p = part("Wall", CF(p=part_def[0]), part_def[1], COL_WALL, "SmoothPlastic", anchored=True, collide=True)
            p.tag("MatPlaster")
            walls.add(p)
        walls.add(part("WindowGlass", CF(p=(xc, 4.7, zw)), (3.6, 3.0, 0.12), (150, 160, 150), "Glass", anchored=True,
                       collide=True, transparency=0.55, reflectance=0.15))
        walls.add(part("Sill", CF(p=(xc, 3.15, zw - 0.3)), (4.0, 0.2, 0.9), (180, 160, 110), "Wood", anchored=True))

    # floor and ceiling slabs, 4 x 4
    span = W * CELL / 4
    for i in range(4):
        for j in range(4):
            x = X0 + (i + 0.5) * span
            z = Z0 + (j + 0.5) * span
            f = part("Carpet", CF(p=(x, -0.5, z)), (span, 1, span), COL_CARPET, "Fabric", anchored=True, collide=True)
            f.tag("MatCarpet")
            floor.add(f)
            c = part("Ceiling", CF(p=(x, CEIL + 0.5, z)), (span, 1, span), COL_CEIL, "SmoothPlastic", anchored=True,
                     collide=True, shadow=True)
            c.tag("MatPlaster")
            ceil.add(c)
    # drop-ceiling grid (one long bar per line)
    total = W * CELL
    for k in range(1, int(total / 4)):
        o = X0 + k * 4
        ceil.add(part("GridX", CF(p=(o, CEIL - 0.05, 0)), (0.22, 0.1, total), COL_GRID, "SmoothPlastic",
                      anchored=True, shadow=False, query=False))
        o = Z0 + k * 4
        ceil.add(part("GridZ", CF(p=(0, CEIL - 0.05, o)), (total, 0.1, 0.22), COL_GRID, "SmoothPlastic",
                      anchored=True, shadow=False, query=False))
    # wet carpet
    for x in range(W):
        for z in range(H):
            if g.f[x][z] & F_WET and g.walkable(x, z):
                p = part("Wet", CF(p=(cx(x), 0.02, cz(z))), (CELL, 0.04, CELL), COL_WET, "Fabric", anchored=True,
                         shadow=False, query=False, reflectance=0.06)
                p.tag("MatCarpet")
                floor.add(p)
    # light panels on a checkerboard; the long hallway gets one in every cell
    hx0, hx1, hz = L.long_hall
    for x in range(W):
        for z in range(H):
            if not g.walkable(x, z):
                continue
            in_hall = z == hz and hx0 <= x <= hx1
            if (x + z) % 2 and not in_hall:
                continue
            dead = bool(g.f[x][z] & (F_DARK | F_DEAD)) or (in_hall and x > hx1 - 5)
            if in_hall and x > hx1 - 5:
                g.f[x][z] |= F_DEAD
            p = part(f"P{z * W + x}", CF(p=(cx(x), CEIL - 0.1, cz(z))), (4, 0.15, 2),
                     COL_PANEL_DEAD if dead else COL_PANEL, "SmoothPlastic" if dead else "Neon", anchored=True,
                     shadow=False, query=False)
            panels.add(p)
    # pillars
    for x, z, r in L.pillars:
        p = part("Pillar", CF(p=(x, CEIL / 2, z)), (2 * r, CEIL, 2 * r), COL_WALL, "SmoothPlastic", anchored=True,
                 collide=True)
        p.tag("MatPlaster")
        walls.add(p)
        walls.add(part("Baseboard", CF(p=(x, 0.3, z)), (2 * r + 0.14, 0.6, 2 * r + 0.14), COL_BASE, "Wood",
                       anchored=True, shadow=False))
    # missing ceiling tiles
    for _ in range(40):
        x, z = rng.randrange(W), rng.randrange(H)
        if g.walkable(x, z) and (x + z) % 2:
            ceil.add(part("MissingTile", CF(p=(cx(x) + rng.choice((-2, 2)), CEIL - 0.03, cz(z))), (3.8, 0.06, 3.8),
                          (18, 16, 12), "SmoothPlastic", anchored=True, shadow=False, query=False))
    return root


def scatter_props(L: Level):
    g, rng, F = L.g, L.rng, L.props
    place_blocks = {(p["bx"], p["bz"]) for p in L.places}
    cells = [(x, z) for x in range(W) for z in range(H) if g.walkable(x, z) and (x // 2, z // 2) not in place_blocks
             and (x // 2, z // 2) not in L.taken]
    rng.shuffle(cells)
    for x, z in cells[:22]:
        chair(F, (cx(x) + rng.uniform(-2, 2), 0, cz(z) + rng.uniform(-2, 2)), rng.random() * 6.28,
              tipped=rng.random() < 0.5)
    for x, z in cells[22:40]:
        if g.f[x][z] & F_WET:
            wet_sign(F, (cx(x), 0, cz(z)), rng.random() * 6.28)
        else:
            box(F, (cx(x) + rng.uniform(-2.5, 2.5), 0, cz(z) + rng.uniform(-2.5, 2.5)), rng.random() * 6.28)
    # wall outlets and vents (cheap detail)
    for x, z in cells[40:200]:
        for dx, dz in DIRS:
            if g.blocked(x, z, dx, dz):
                ox = cx(x) + dx * (CELL / 2 - WALL_T / 2 - 0.05)
                oz = cz(z) + dz * (CELL / 2 - WALL_T / 2 - 0.05)
                yaw = math.atan2(dx, dz)
                if rng.random() < 0.6:
                    P(F, "Outlet", (ox, 1.3, oz), (0.5, 0.75, 0.12), (232, 226, 206), rot=(0, yaw, 0))
                else:
                    P(F, "Vent", (ox, 9.2, oz), (2.4, 1.2, 0.12), (150, 146, 130), "Metal", rot=(0, yaw, 0))
                break
    # a few wet floor signs where the carpet is soaked
    wet = [(x, z) for x, z in cells[200:] if g.f[x][z] & F_WET]
    for x, z in wet[:6]:
        wet_sign(F, (cx(x), 0, cz(z)), rng.random() * 6.28)


def export(L: Level) -> dict:
    g = L.g
    chars = []
    for z in range(H):
        for x in range(W):
            v = g.f[x][z] & (F_DARK | F_WET | F_SEALED | F_DEAD)
            if g.blocked(x, z, 1, 0):
                v |= F_E
            if g.blocked(x, z, 0, 1):
                v |= F_N
            chars.append(chr(48 + v))
    return {
        "W": W, "H": H, "CELL": CELL, "X0": X0, "Z0": Z0, "CEIL": CEIL,
        "cells": "".join(chars),
        "places": [{k: v for k, v in p.items() if k not in ("bx", "bz")} for p in L.places],
        "spawns": [[round(s[0], 2), round(s[1], 2)] for s in L.spawns],
        "pillars": [[round(p[0], 2), round(p[1], 2), p[2]] for p in L.pillars],
        "dark": list(L.dark), "pillarHall": list(L.pillar_hall), "longHall": list(L.long_hall),
    }


def build_level(seed=4417):
    L = Level(seed)
    L.carve()
    L.zones()
    L.repair()
    L.flags()
    dress_places(L)
    L.spawn_points()
    scatter_props(L)
    root = build_geometry(L)
    L.root = root
    L.data = export(L)
    return L


def to_luau(data: dict) -> str:
    """LevelData ModuleScript source."""
    def val(v, ind=""):
        if isinstance(v, bool):
            return "true" if v else "false"
        if isinstance(v, (int, float)):
            return repr(v)
        if isinstance(v, str):
            return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
        if isinstance(v, list):
            return "{ " + ", ".join(val(x, ind) for x in v) + " }"
        if isinstance(v, dict):
            inner = ind + "\t"
            return "{\n" + "".join(f"{inner}{k} = {val(x, inner)},\n" for k, x in v.items()) + ind + "}"
        raise TypeError(type(v))
    return "-- Generated by tools/level.py: the Yellow Rooms' grid, places and spawns. Do not edit.\nreturn " + val(data) + "\n"
