"""Course builder DSL used by build_levels.py.

A level is described as a walk: a cursor moves along a heading, and every call
places the next piece of the course relative to the previous one. The builder
records every jump the player must make ("steps") so the validator can check
each one against the real jump physics (see physics.py).

World axes: Y is up, the course starts heading +Z. "Right" of heading h=(hx,hz)
is (hz, -hx), matching the in-game camera.
"""
import math
import random

R3 = lambda v: round(v, 3)


class Step:
    """One required traversal between two surfaces."""

    def __init__(self, gap, dy, mode='normal', note=''):
        self.gap = gap  # horizontal edge-to-edge distance (m)
        self.dy = dy  # landing top minus take-off top (m)
        self.mode = mode  # normal | boost | bounce | lowg | dj
        self.note = note


THEMES = {
    'sky': {
        'plats': ['#58D26B', '#4FA3FF', '#FFD23F', '#FF7AB6', '#FF9F43', '#B07CFF'],
        'beam': '#FFFFFF',
        'start': '#E8F1FF',
        'finish': '#FFD23F',
    },
    'lava': {
        'plats': ['#7C6F86', '#8E7A6B', '#9AA5B1', '#6C7A89', '#A0816C'],
        'beam': '#C9CED6',
        'start': '#5A5262',
        'finish': '#FFB020',
    },
    'neon': {
        'plats': ['#25295A', '#2D2156', '#1E3A5F', '#33204A'],
        'edges': ['#22F0FF', '#FF2BD6', '#A6FF3B', '#FFE53B', '#7A5CFF'],
        'beam': '#3A3F7A',
        'start': '#1B1D3D',
        'finish': '#22F0FF',
    },
}


class Builder:
    def __init__(self, world, index, name, theme, seed=0, double_jump=False, difficulty=1):
        self.world = world
        self.index = index
        self.name = name
        self.theme = theme
        self.rng = random.Random(seed or (world * 100 + index))
        self.double_jump = double_jump
        self.difficulty = difficulty
        self.ents = []
        self.steps = []
        self.x = 0.0
        self.z = 0.0
        self.y = 0.0
        self.hx, self.hz = 0.0, 1.0
        self.last_o = 0.0
        self.last_w = 6.0
        self.last = None  # last walkable platform dict
        self.cp_count = 0
        self.path_len = 0.0
        self.wait = 0.0  # seconds of expected waiting (timed obstacles)
        self.spawn = None
        self.min_y = 0.0
        self.max_y = 0.0
        self.gem_placed = False
        self.extra = {}
        self.color_i = self.rng.randrange(10)
        self.walkables = []  # (cx, cz, w, d, top) for decor avoidance
        self.last_hazard = False  # last platform carries a hazard
        self.cp_on_last = False  # last platform holds a checkpoint

    # ------------------------------------------------------------------ helpers
    @property
    def yaw(self):
        return math.atan2(self.hx, self.hz)

    def right(self):
        return (self.hz, -self.hx)

    def at(self, along, o=0.0, base=None):
        bx, bz = base if base else (self.x, self.z)
        rx, rz = self.right()
        return (bx + self.hx * along + rx * o, bz + self.hz * along + rz * o)

    def size_xz(self, length, width):
        """Axis-aligned size for a piece `length` along heading, `width` across."""
        if abs(self.hx) > 0.5:
            return (length, width)
        return (width, length)

    def next_color(self):
        pal = THEMES[self.theme]['plats']
        self.color_i += 1
        return pal[self.color_i % len(pal)]

    def edge_color(self):
        pal = THEMES[self.theme].get('edges')
        if not pal:
            return None
        return pal[(self.color_i * 3 + 1) % len(pal)]

    def add(self, e):
        self.ents.append(e)
        return e

    def _box(self, kind, cx, top, cz, sx, sz, thick, color, **kw):
        e = {'t': 'box', 'k': kind, 'p': [R3(cx), R3(top - thick / 2), R3(cz)], 's': [R3(sx), R3(thick), R3(sz)], 'c': color}
        ec = kw.pop('edge', None)
        if ec:
            e['e'] = ec
        e.update(kw)
        self.min_y = min(self.min_y, top - thick)
        self.max_y = max(self.max_y, top)
        return self.add(e)

    def _record(self, gap, dy, o, w, mode='normal', note=''):
        lat = max(0.0, abs(o - self.last_o) - (w + self.last_w) / 2)
        dist = math.hypot(gap, lat)
        if dist > 0.05 or dy > 0.45:
            self.steps.append(Step(dist, dy, mode, note or f'{self.name} step {len(self.steps) + 1}'))

    def coin(self, x, y, z):
        self.add({'t': 'coin', 'p': [R3(x), R3(y), R3(z)]})

    def gap_coin(self, gap, y0, y1, o0, o1):
        if gap < 1.4:
            return
        mx, mz = self.at(gap / 2, (o0 + o1) / 2)
        self.coin(mx, max(y0, y1) + 1.35, mz)

    # ------------------------------------------------------------- primitives
    def start(self, length=8, width=7, hint=None):
        cx, cz = self.at(length / 2)
        self._box('solid', cx, 0.0, cz, *self._sz(length, width), 1.2, THEMES[self.theme]['start'], edge=self.edge_color())
        sx, sz = self.at(1.5)
        self.spawn = {'p': [R3(sx), 0.0, R3(sz)], 'yaw': R3(self.yaw)}
        self.last = {'cx': cx, 'cz': cz, 'top': 0.0, 'len': length, 'w': width, 'yaw': self.yaw}
        self.walkables.append((cx, cz, *self._sz(length, width), 0.0))
        if hint:
            self.hint(hint, length)
        self.x, self.z = self.at(length)
        self.last_o, self.last_w = 0.0, width
        self.path_len += length
        return self

    def _sz(self, length, width):
        sx, sz = self.size_xz(length, width)
        return sx, sz

    def plat(self, length=4, width=3, gap=2.0, dy=0.0, o=0.0, kind='solid', color=None, coins=True, thick=0.8, mode='normal', **kw):
        top = self.y + dy
        cx, cz = self.at(gap + length / 2, o)
        sx, sz = self._sz(length, width)
        col = color or self.next_color()
        extra = dict(kw)
        e = self._box(kind, cx, top, cz, sx, sz, thick, col, edge=self.edge_color(), **extra)
        self._record(gap, dy, o, width, mode)
        if coins and kind not in ('lava',):
            self.gap_coin(gap, self.y, top, self.last_o, o)
        if coins and length >= 7 and kind != 'lava':
            for i in (0.3, 0.5, 0.7):
                px, pz = self.at(gap + length * i, o)
                self.coin(px, top + 0.9, pz)
        self.path_len += gap + length
        self.x, self.z = self.at(gap + length)
        self.y = top
        self.last_o, self.last_w = o, width
        if kind not in ('lava',):
            self.last = {'cx': cx, 'cz': cz, 'top': top, 'len': length, 'w': width, 'yaw': self.yaw, 'o': o}
            self.walkables.append((cx, cz, sx, sz, top))
        self.last_hazard = False
        self.cp_on_last = False
        return e

    def corner(self, turn='L', size=4.0, gap=2.0, dy=0.0, kind='solid', color=None):
        e = self.plat(size, size, gap, dy, 0.0, kind, color, coins=True)
        cx, cz = self.at(-size / 2)
        if turn == 'L':
            self.hx, self.hz = -self.hz, self.hx
        else:
            self.hx, self.hz = self.hz, -self.hx
        self.x, self.z = cx + self.hx * size / 2, cz + self.hz * size / 2
        self.last_o, self.last_w = 0.0, size
        self.last['yaw'] = self.yaw
        return e

    def checkpoint(self, timer=None, lava_reset=None):
        """Checkpoint pad on the centre of the last walkable platform."""
        if self.last_hazard:
            # Never respawn players on top of a hazard: add a calm landing pad.
            self.plat(5, 5, 2.2)
        L = self.last
        self.cp_count += 1
        self.cp_on_last = True
        e = {'t': 'cp', 'p': [R3(L['cx']), R3(L['top']), R3(L['cz'])], 'yaw': R3(self.yaw), 'i': self.cp_count}
        if timer:
            e['timer'] = timer
        if lava_reset is not None:
            e['lava'] = R3(lava_reset)
        return self.add(e)

    def hint(self, text, depth=6.0, width=8.0):
        cx, cz = self.at(depth / 2 - 0.5)
        sx, sz = self._sz(depth, width)
        self.add({'t': 'hint', 'p': [R3(cx), R3(self.y + 1.5), R3(cz)], 's': [R3(sx), 4.0, R3(sz)], 'text': text})

    def finish(self, length=7, width=7, gap=2.0, dy=0.0):
        col = THEMES[self.theme]['finish']
        e = self.plat(length, width, gap, dy, 0.0, 'solid', col, coins=True)
        cx, cz = self.at(-length / 2 + 1.0)
        self.add({'t': 'finish', 'p': [R3(cx), R3(self.y), R3(cz)], 'yaw': R3(self.yaw), 'w': width})
        return e

    # --------------------------------------------------------------- segments
    def stones(self, n=4, size=2.2, gap=2.0, zig=0.0, dy=0.0, kind='solid'):
        for i in range(n):
            o = (zig if i % 2 == 0 else -zig) if zig else 0.0
            self.plat(size, size, gap, dy, o, kind)

    def stairs(self, n=4, rise=0.9, run=2.2, gap=0.8, width=3.0):
        for _ in range(n):
            self.plat(run, width, gap, rise)

    def beam(self, length=8, width=0.8, gap=1.5, dy=0.0):
        e = self.plat(length, width, gap, dy, 0.0, 'solid', THEMES[self.theme]['beam'], coins=False)
        for i in (0.25, 0.5, 0.75):
            px, pz = self.at(-length * (1 - i))
            self.coin(px, self.y + 0.9, pz)
        return e

    def zigzag_beams(self, n=3, length=4.0, width=0.9, shift=1.6, gap=1.0):
        for i in range(n):
            self.plat(length, width, gap, 0.0, shift if i % 2 == 0 else -shift, 'solid', THEMES[self.theme]['beam'])
        self.last_o = self.last_o  # landing must step back to the line
        self.plat(3, 3, 1.0)

    def mover(self, length=3.0, width=3.0, gap_near=2.0, travel=4.0, gap_far=2.0, period=4.0, dy=0.0, phase=0.0, next_len=4.0):
        """Platform shuttling along the heading across a big gap."""
        top = self.y + dy
        p0 = self.at(gap_near + length / 2)
        p1 = self.at(gap_near + travel + length / 2)
        sx, sz = self._sz(length, width)
        self.add({'t': 'mover', 'p': [R3(p0[0]), R3(top - 0.3), R3(p0[1])], 'p2': [R3(p1[0]), R3(top - 0.3), R3(p1[1])],
                  's': [R3(sx), 0.6, R3(sz)], 'c': self.next_color(), 'e': self.edge_color(), 'T': period, 'ph': phase})
        self._record(gap_near, dy, 0, width, note='mover near')
        self.last_o, self.last_w = 0.0, width
        self.path_len += gap_near + travel + length
        self.wait += period * 0.5
        self.x, self.z = self.at(gap_near + travel + length)
        self.y = top
        self.max_y = max(self.max_y, top)
        mid = self.at(-(travel + length) / 2)
        self.coin(mid[0], top + 1.0, mid[1])
        self.plat(next_len, 3.5, gap_far, 0.0)

    def lateral_mover(self, length=3.0, width=3.0, gap=2.2, amp=3.5, period=3.5, phase=0.0):
        top = self.y
        c = self.at(gap + length / 2)
        rx, rz = self.right()
        sx, sz = self._sz(length, width)
        self.add({'t': 'mover', 'p': [R3(c[0] - rx * amp), R3(top - 0.3), R3(c[1] - rz * amp)],
                  'p2': [R3(c[0] + rx * amp), R3(top - 0.3), R3(c[1] + rz * amp)],
                  's': [R3(sx), 0.6, R3(sz)], 'c': self.next_color(), 'e': self.edge_color(), 'T': period, 'ph': phase})
        self._record(gap, 0, 0, width, note='lateral mover')
        self.coin(c[0], top + 1.0, c[1])
        self.last_o, self.last_w = 0.0, width
        self.path_len += gap + length
        self.wait += period * 0.4
        self.x, self.z = self.at(gap + length)

    def elevator(self, rise=5.0, size=3.0, gap=1.8, period=5.0, next_len=4.0):
        top0 = self.y
        c = self.at(gap + size / 2)
        sx, sz = self._sz(size, size)
        self.add({'t': 'mover', 'p': [R3(c[0]), R3(top0 - 0.3), R3(c[1])], 'p2': [R3(c[0]), R3(top0 + rise - 0.3), R3(c[1])],
                  's': [R3(sx), 0.6, R3(sz)], 'c': self.next_color(), 'e': self.edge_color(), 'T': period, 'ph': 0.0})
        self._record(gap, 0, 0, size, note='elevator board')
        self.last_o, self.last_w = 0.0, size
        self.x, self.z = self.at(gap + size)
        self.y = top0 + rise
        self.max_y = max(self.max_y, self.y)
        self.path_len += gap + size + rise
        self.wait += period * 0.6
        self.coin(c[0], top0 + rise + 1.0, c[1])
        self.plat(next_len, 3.5, 1.8, 0.0)

    def spinner_pad(self, size=7.0, gap=2.0, speed=1.6, lethal=False, double=False, height=0.55):
        e = self.plat(size, size, gap, 0.0, coins=False)
        c = (self.last['cx'], self.last['cz'])
        self.add({'t': 'spinner', 'p': [R3(c[0]), R3(self.y + height), R3(c[1])], 'len': R3(size * 0.98), 'w': 0.45, 'h': 0.45,
                  'spd': speed, 'ph': R3(self.rng.uniform(0, 3.14)), 'lethal': lethal, 'arms': 2 if double else 1})
        self.add({'t': 'box', 'k': 'solid', 'p': [R3(c[0]), R3(self.y + 0.5), R3(c[1])], 's': [0.9, 1.0, 0.9], 'c': '#2B2F3A'})
        self.wait += 1.0
        self.last_hazard = True
        return e

    def hammer_bridge(self, length=12.0, width=1.6, gap=1.5, n=2, period=2.6, lethal=False):
        self.plat(length, width, gap, 0.0, 0.0, 'solid', THEMES[self.theme]['beam'], coins=False)
        for i in range(n):
            f = (i + 1) / (n + 1)
            px, pz = self.at(-length * (1 - f))
            ax = 'z' if abs(self.hx) > 0.5 else 'x'
            self.add({'t': 'pendulum', 'p': [R3(px), R3(self.y + 6.2), R3(pz)], 'len': 5.2, 'amp': 1.05, 'T': period,
                      'ph': R3(i * 0.45 * period), 'ax': ax, 'head': [1.5, 1.5, 1.5], 'lethal': lethal})
            self.add({'t': 'decor', 'k': 'block', 'p': [R3(px), R3(self.y + 6.4), R3(pz)], 's': [6.0 if ax == 'x' else 0.5, 0.4, 0.5 if ax == 'x' else 6.0], 'c': '#3C4150'})
            self.coin(px, self.y + 0.9, pz)
        self.wait += 1.2 * n
        self.last_hazard = True

    def lasers(self, length=10.0, width=4.0, gap=2.0, n=3, period=2.4, on=0.5, low=False, stagger=0.33):
        self.plat(length, width, gap, 0.0, coins=False)
        for i in range(n):
            f = (i + 1) / (n + 1)
            px, pz = self.at(-length * (1 - f))
            sx, sz = self._sz(0.18, width)
            if low:
                self.add({'t': 'laser', 'p': [R3(px), R3(self.y + 0.35), R3(pz)], 's': [R3(sx), 0.18, R3(sz)], 'T': 1.0, 'on': 1.0, 'ph': 0.0})
            else:
                self.add({'t': 'laser', 'p': [R3(px), R3(self.y + 1.4), R3(pz)], 's': [R3(sx), 2.8, R3(sz)], 'T': period, 'on': on,
                          'ph': R3(i * stagger * period)})
            self.coin(px, self.y + (1.6 if low else 0.9), pz)
        self.wait += 0.0 if low else period * 0.5 * n * 0.6
        self.last_hazard = True

    def lava_strips(self, length=12.0, width=4.0, gap=2.0, strips=3, strip_w=1.6):
        """Solid floor crossed by lava strips the player must jump over."""
        top = self.y
        self.plat(length, width, gap, 0.0)
        for i in range(strips):
            f = (i + 1) / (strips + 1)
            px, pz = self.at(-length * (1 - f))
            sx, sz = self._sz(strip_w, width + 0.02)
            self.add({'t': 'box', 'k': 'lava', 'p': [R3(px), R3(top - 0.35), R3(pz)], 's': [R3(sx), 0.72, R3(sz)], 'c': '#FF5A1F'})
            self.steps.append(Step(strip_w, 0.0, 'normal', 'lava strip'))
            self.coin(px, top + 1.4, pz)
        self.last_hazard = True

    def collapse_row(self, n=4, size=2.6, gap=1.6, dy=0.0):
        for _ in range(n):
            self.plat(size, size, gap, dy, 0.0, 'collapse', '#E0A458' if self.theme != 'neon' else '#5A3A7A')

    def ice_run(self, length=12.0, width=3.0, gap=2.0):
        e = self.plat(length, width, gap, 0.0, 0.0, 'ice', '#BFEFFF')
        return e

    def bounce(self, rise=4.0, gap=2.0, next_len=4.0):
        """Pad at the end of the current platform launches the player up to a high ledge."""
        if self.cp_on_last:
            self.plat(5, 4, 1.8)  # keep launch pads away from respawn points
        L = self.last
        px, pz = self.at(-1.0)
        self.add({'t': 'box', 'k': 'bounce', 'p': [R3(px), R3(self.y + 0.1), R3(pz)], 's': [1.6, 0.2, 1.6], 'c': '#3CF06E', 'v': 17.0})
        self.plat(next_len, 4.0, gap, rise, mode='bounce')

    def boost_gap(self, gap=8.0, next_len=6.0, dy=0.0):
        if self.cp_on_last:
            self.plat(6, 4, 1.8)  # keep launch pads away from respawn points
        px, pz = self.at(-1.6)
        sx, sz = self._sz(2.4, 2.2)
        self.add({'t': 'box', 'k': 'boost', 'p': [R3(px), R3(self.y + 0.06), R3(pz)], 's': [R3(sx), 0.12, R3(sz)], 'c': '#FFB020',
                  'd': [R3(self.hx), R3(self.hz)]})
        self.plat(next_len, 4.0, gap, dy, mode='boost')

    def lowg_section(self, n=3, gap=7.0, size=3.0, dy=1.0):
        start = self.at(0)
        y0 = self.y
        for i in range(n):
            self.plat(size, size, gap, dy if i % 2 == 0 else -dy * 0.5, mode='lowg')
        end = self.at(0)
        cx, cz = (start[0] + end[0]) / 2, (start[1] + end[1]) / 2
        L = math.hypot(end[0] - start[0], end[1] - start[1])
        sx, sz = self._sz(L + 1.0, 8.0)
        self.add({'t': 'zone', 'k': 'lowg', 'p': [R3(cx), R3(y0 + 3.0), R3(cz)], 's': [R3(sx), 10.0, R3(sz)]})

    def fallers(self, length=12.0, width=3.5, gap=2.0, n=3, period=2.6):
        self.plat(length, width, gap, 0.0, coins=False)
        for i in range(n):
            f = (i + 1) / (n + 1)
            px, pz = self.at(-length * (1 - f))
            self.add({'t': 'faller', 'p': [R3(px), R3(self.y), R3(pz)], 's': [R3(width * 0.9), 1.2, R3(width * 0.9)] if True else None,
                      'T': period, 'ph': R3(i * 0.33 * period), 'hgt': 6.0})
            self.coin(px, self.y + 0.9, pz)
        self.wait += period * 0.4 * n
        self.last_hazard = True

    def gem_detour(self, side='R', gap=2.4, dy=1.2, size=2.4, coins=4):
        """Optional side route: two pads off the path with coins and the level's hidden gem."""
        L = self.last
        o_sign = 1 if side == 'R' else -1
        rx, rz = self.right()
        base_x, base_z = L['cx'], L['cz']
        half = L['w'] / 2 if abs(self.hx) < 0.5 or True else L['w'] / 2
        half = L['w'] / 2
        d1 = half + gap + size / 2
        d2 = d1 + size + gap * 0.9
        y1 = L['top'] + dy
        y2 = y1 + dy * 0.6
        for (d, y) in ((d1, y1), (d2, y2)):
            cx, cz = base_x + rx * d * o_sign, base_z + rz * d * o_sign
            self._box('solid', cx, y, cz, size, size, 0.6, self.next_color(), edge=self.edge_color())
            self.walkables.append((cx, cz, size, size, y))
        self.steps.append(Step(gap, dy, 'normal', 'gem detour 1'))
        self.steps.append(Step(gap * 0.9, dy * 0.6, 'normal', 'gem detour 2'))
        self.steps.append(Step(gap, -dy, 'normal', 'gem detour back'))
        for k in range(coins):
            d = half + (d2 - half) * (k + 0.5) / coins
            cx, cz = base_x + rx * d * o_sign, base_z + rz * d * o_sign
            self.coin(cx, (y1 if d < d1 + size / 2 else y2) + 1.0, cz)
        gx, gz = base_x + rx * d2 * o_sign, base_z + rz * d2 * o_sign
        if not self.gem_placed:
            self.add({'t': 'gem', 'p': [R3(gx), R3(y2 + 1.1), R3(gz)]})
            self.gem_placed = True
        self.path_len += 2 * (d2 - half)

    def tower(self, floors=8, rise=1.1, size=3.2, gap=1.6, turn='L'):
        """Spiral climb: a corner pad on each floor, turning the same way each time."""
        for i in range(floors):
            self.corner(turn, size, gap, rise)

    def rising_lava(self, start, speed, delay=3.0):
        self.extra['risingLava'] = {'start': R3(start), 'speed': speed, 'delay': delay}

    # ------------------------------------------------------------ scenery
    def scenery(self, count=40):
        """Non-colliding decoration placed away from the course."""
        xs = [w[0] for w in self.walkables]
        zs = [w[1] for w in self.walkables]
        minx, maxx, minz, maxz = min(xs) - 40, max(xs) + 40, min(zs) - 40, max(zs) + 40
        placed = 0
        tries = 0
        while placed < count and tries < count * 40:
            tries += 1
            x = self.rng.uniform(minx, maxx)
            z = self.rng.uniform(minz, maxz)
            near = min(math.hypot(x - w[0], z - w[1]) - max(w[2], w[3]) / 2 for w in self.walkables)
            if near < (16 if self.theme == 'sky' else 24):
                continue
            placed += 1
            if self.theme == 'sky':
                k = self.rng.choice(['cloud', 'cloud', 'island', 'tower'])
                if k == 'cloud':
                    s = [self.rng.uniform(6, 14), self.rng.uniform(1.6, 3), self.rng.uniform(4, 9)]
                    y = self.rng.uniform(-14, 10)
                    self.add({'t': 'decor', 'k': 'cloud', 'p': [R3(x), R3(y), R3(z)], 's': [R3(v) for v in s], 'c': '#FFFFFF'})
                elif k == 'island':
                    s = [self.rng.uniform(5, 9), self.rng.uniform(2, 3), self.rng.uniform(5, 9)]
                    y = self.rng.uniform(-10, 4)
                    self.add({'t': 'decor', 'k': 'island', 'p': [R3(x), R3(y), R3(z)], 's': [R3(v) for v in s], 'c': '#58D26B'})
                else:
                    h = self.rng.uniform(14, 30)
                    w = self.rng.uniform(3, 6)
                    self.add({'t': 'decor', 'k': 'tower', 'p': [R3(x), R3(-24 + h / 2), R3(z)], 's': [R3(w), R3(h), R3(w)],
                              'c': self.rng.choice(['#9FD3FF', '#C9B8FF', '#FFE08A'])})
            elif self.theme == 'lava':
                h = self.rng.uniform(8, 26)
                w = self.rng.uniform(3, 8)
                k = self.rng.choice(['rock', 'rock', 'vent'])
                self.add({'t': 'decor', 'k': k, 'p': [R3(x), R3(-12 + h / 2), R3(z)], 's': [R3(w), R3(h), R3(w * self.rng.uniform(0.7, 1.3))],
                          'c': self.rng.choice(['#3A2F38', '#4A3A3F', '#2E2630'])})
            else:
                h = self.rng.uniform(10, 40)
                w = self.rng.uniform(3, 7)
                self.add({'t': 'decor', 'k': 'neon', 'p': [R3(x), R3(-20 + h / 2), R3(z)], 's': [R3(w), R3(h), R3(w)],
                          'c': self.rng.choice(['#141634', '#1A1240', '#0F2238']), 'e': self.rng.choice(THEMES['neon']['edges'])})

    # -------------------------------------------------------------- export
    def build(self, name_extra=None, boss=False):
        import physics
        steps_ok = True
        est = self.path_len / 5.6 + self.wait + 2.0
        gold = max(15, int(round(est * 1.15 / 5.0) * 5))
        silver = max(gold + 10, int(round(est * 1.7 / 5.0) * 5))
        expected = int(round(est * 2.0 / 5.0) * 5)
        kill_y = self.min_y - 10.0
        lvl = {
            'id': f'{self.world}-{self.index}',
            'world': self.world,
            'index': self.index,
            'number': (self.world - 1) * 10 + self.index,
            'name': self.name,
            'theme': self.theme,
            'difficulty': self.difficulty,
            'boss': boss,
            'doubleJump': self.double_jump,
            'expected': expected,
            'gold': gold,
            'silver': silver,
            'killY': R3(kill_y),
            'spawn': self.spawn,
            'coins': sum(1 for e in self.ents if e['t'] == 'coin'),
            'checkpoints': self.cp_count,
            'entities': self.ents,
        }
        lvl.update(self.extra)
        return lvl
