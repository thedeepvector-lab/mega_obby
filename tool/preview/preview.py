#!/usr/bin/env python3
"""Offline preview of a level using a Python port of lib/game/render/scene_renderer.dart.

Renders the camera view from the spawn (or any checkpoint) to a PNG so level
designers can eyeball layouts without a device:

    python3 tool/preview/preview.py 1 --cp 0 --out /tmp/level1.png
"""
import argparse
import json
import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))

THEMES = {
    'sky': dict(top=(0x3D, 0x9B, 0xFF), bottom=(0xBF, 0xE6, 0xFF), fog=(0xCD, 0xEB, 0xFF), floor=(0xF4, 0xFA, 0xFF), amb=0.58),
    'lava': dict(top=(0x2A, 0x0E, 0x14), bottom=(0xE2, 0x54, 0x2A), fog=(0x8A, 0x2E, 0x1E), floor=(0xFF, 0x5A, 0x1F), amb=0.5),
    'neon': dict(top=(0x07, 0x06, 0x1C), bottom=(0x3A, 0x13, 0x66), fog=(0x1A, 0x0F, 0x3D), floor=(0x0B, 0x0A, 0x24), amb=0.55),
}
L = (0.42, 0.84, -0.34)


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def shade(c, k):
    return tuple(min(255, int(v * k)) for v in c)


class Cam:
    def __init__(self, target, yaw, pitch=0.42, dist=7.5, W=1280, H=720, fov=0.95):
        self.W, self.H = W, H
        cp, sp = math.cos(pitch), math.sin(pitch)
        cy, sy = math.cos(yaw), math.sin(yaw)
        self.f = (sy * cp, -sp, cy * cp)
        self.r = (cy, 0, -sy)
        fx, fy, fz = self.f
        rx, ry, rz = self.r
        self.u = (fy * rz - fz * ry, fz * rx - fx * rz, fx * ry - fy * rx)
        self.eye = tuple(target[i] - self.f[i] * dist for i in range(3))
        ref = min(H, W * 0.75)
        self.focal = (ref / 2) / math.tan(fov / 2)
        self.near = 0.15

    def cam(self, p):
        d = [p[i] - self.eye[i] for i in range(3)]
        return (sum(d[i] * self.r[i] for i in range(3)), sum(d[i] * self.u[i] for i in range(3)), sum(d[i] * self.f[i] for i in range(3)))

    def proj(self, c):
        return (self.W / 2 + self.focal * c[0] / c[2], self.H / 2 - self.focal * c[1] / c[2])


FACES = [([2, 3, 7, 6], (0, 1, 0)), ([0, 4, 5, 1], (0, -1, 0)), ([1, 5, 7, 3], (1, 0, 0)), ([0, 2, 6, 4], (-1, 0, 0)),
         ([4, 6, 7, 5], (0, 0, 1)), ([0, 1, 3, 2], (0, 0, -1))]


def clip(cams, near):
    out = []
    n = len(cams)
    for i in range(n):
        a, b = cams[i], cams[(i + 1) % n]
        if a[2] >= near:
            out.append(a)
        if (a[2] >= near) != (b[2] >= near):
            t = (near - a[2]) / (b[2] - a[2])
            out.append(tuple(a[k] + (b[k] - a[k]) * t for k in range(3)))
    return out


class R:
    def __init__(self, cam, theme, draw):
        self.c, self.t, self.d = cam, THEMES[theme], draw

    def fog(self, dist):
        s, e = 115 * 0.35, 115
        if dist <= s:
            return 0
        t = min(1, (dist - s) / (e - s))
        return t * t * (3 - 2 * t) * 0.92

    def box(self, c, h, color, top=None, edge=None):
        dist = math.dist(c, self.c.eye)
        fg = self.fog(dist)
        corners = []
        for i in range(8):
            corners.append((c[0] + (h[0] if i & 1 else -h[0]), c[1] + (h[1] if i & 2 else -h[1]), c[2] + (h[2] if i & 4 else -h[2])))
        cams = [self.c.cam(p) for p in corners]
        for fi, (idx, n) in enumerate(FACES):
            fc = [(corners[idx[0]][k] + corners[idx[2]][k]) / 2 for k in range(3)]
            if sum(n[k] * (self.c.eye[k] - fc[k]) for k in range(3)) <= 0:
                continue
            poly = clip([cams[i] for i in idx], self.c.near)
            if len(poly) < 3:
                continue
            d = sum(n[k] * L[k] for k in range(3))
            k = self.t['amb'] + (1 - self.t['amb']) * max(0, d) + (0.05 if fi == 0 else 0)
            base = top if (fi == 0 and top) else color
            col = mix(shade(base, k), self.t['fog'], fg)
            self.d.polygon([self.c.proj(p) for p in poly], fill=col, outline=edge and mix(edge, self.t['fog'], fg * 0.7))


def avatar_parts(feet, facing, t=0.3):
    # Simplified static pose of the in-game avatar.
    parts = []
    cyw, syw = math.cos(facing), math.sin(facing)

    def w(x, y, z):
        return (feet[0] + cyw * x + syw * z, feet[1] + y, feet[2] - syw * x + cyw * z)

    skin, body, legs = (255, 207, 158), (46, 139, 255), (47, 58, 86)
    for s in (-1, 1):
        parts.append((w(s * 0.17, 0.39, 0), (0.16, 0.39, 0.18), legs))
        parts.append((w(s * 0.5, 1.12, 0), (0.14, 0.3, 0.16), skin))
    parts.append((w(0, 1.1, 0), (0.36, 0.32, 0.2), body))
    parts.append((w(0, 1.67, 0), (0.25, 0.25, 0.25), skin))
    return parts


def render(level_no, cp_index, out, yaw_off=0.0, W=1280, H=720):
    lv = json.load(open(os.path.join(ROOT, 'assets', 'levels', f'level_{level_no:02d}.json')))
    ents = lv['entities']
    cps = [e for e in ents if e['t'] == 'cp']
    if cp_index and cp_index <= len(cps):
        cp = cps[cp_index - 1]
        feet, yaw = cp['p'], cp['yaw']
    else:
        feet, yaw = lv['spawn']['p'], lv['spawn']['yaw']
    th = THEMES[lv['theme']]
    cam = Cam((feet[0], feet[1] + 1.4, feet[2]), yaw + yaw_off, W=W, H=H)
    img = Image.new('RGB', (W, H), th['fog'])
    dr = ImageDraw.Draw(img)
    # sky gradient down to horizon
    hx, hz = math.sin(yaw + yaw_off), math.cos(yaw + yaw_off)
    zc = hx * cam.f[0] + hz * cam.f[2]
    yc = hx * cam.u[0] + hz * cam.u[2]
    hy = H / 2 - cam.focal * yc / zc
    for y in range(int(max(0, min(H, hy)))):
        dr.line([(0, y), (W, y)], fill=mix(th['top'], th['bottom'], y / max(1, hy)))
    r = R(cam, lv['theme'], dr)
    nodes = []
    for e in ents:
        if e['t'] in ('box', 'mover', 'decor', 'faller'):
            c, s = e['p'], e['s']
            if e['t'] == 'faller':
                c = [c[0], c[1] + s[1] / 2 + 6, c[2]]
            h = [v / 2 for v in s]
            a = (c[0] - h[0], c[1] - h[1], c[2] - h[2], c[0] + h[0], c[1] + h[1], c[2] + h[2])
            col = hexc(e.get('c', '#cccccc'))
            topc = None
            if e.get('k') == 'lava':
                topc = (255, 140, 40)
            if e['t'] == 'decor' and e.get('k') == 'island':
                col, topc = (139, 94, 52), col
            nodes.append(dict(a=a, draw=('box', c, h, col, topc, hexc(e['e']) if e.get('e') else None), overlay=e.get('k') == 'lava' or s[1] < 0.25))
        elif e['t'] == 'coin':
            p = e['p']
            nodes.append(dict(a=(p[0] - .35, p[1] - .35, p[2] - .35, p[0] + .35, p[1] + .35, p[2] + .35), draw=('coin', p), overlay=False))
        elif e['t'] == 'cp':
            p = e['p']
            nodes.append(dict(a=(p[0] - 1, p[1] - 0.02, p[2] - 1, p[0] + 1, p[1] + 0.04, p[2] + 1),
                              draw=('box', (p[0], p[1] + 0.005, p[2]), (1, 0.02, 1), (138, 148, 166), None, None), overlay=True))
            rx, rz = math.cos(e['yaw']), -math.sin(e['yaw'])
            fx, fz = p[0] - rx * 0.9, p[2] - rz * 0.9
            nodes.append(dict(a=(fx - .1, p[1] + 0.04, fz - .1, fx + .1, p[1] + 2.6, fz + .1),
                              draw=('box', (fx, p[1] + 1.3, fz), (0.07, 1.3, 0.07), (232, 236, 242), None, None), overlay=False))
        elif e['t'] == 'finish':
            p = e['p']
            rx, rz = math.cos(e['yaw']), -math.sin(e['yaw'])
            half = e['w'] / 2 - 0.5
            for sgn in (-1, 1):
                px, pz = p[0] + rx * half * sgn, p[2] + rz * half * sgn
                nodes.append(dict(a=(px - .3, p[1], pz - .3, px + .3, p[1] + 4.2, pz + .3),
                                  draw=('box', (px, p[1] + 2.1, pz), (0.3, 2.1, 0.3), (255, 255, 255), (255, 210, 63), None), overlay=False))
    parts = avatar_parts(feet, yaw)
    nodes.append(dict(a=(feet[0] - .75, feet[1] + 0.002, feet[2] - .75, feet[0] + .75, feet[1] + 2.5, feet[2] + .75),
                      draw=('avatar', parts), overlay=False, avatar=True))
    order = sort_nodes(nodes, cam, W, H)
    for n in order:
        d = n['draw']
        if d[0] == 'box':
            r.box(d[1], d[2], d[3], d[4], d[5])
        elif d[0] == 'coin':
            c = cam.cam(d[1])
            if c[2] > 0.5:
                x, y = cam.proj(c)
                rad = cam.focal * 0.34 / c[2]
                dr.ellipse([x - rad * 0.6, y - rad, x + rad * 0.6, y + rad], fill=(255, 210, 63), outline=(184, 134, 11))
        elif d[0] == 'avatar':
            ps = sorted(d[1], key=lambda p: -math.dist(p[0], cam.eye))
            for (c, h, col) in ps:
                r.box(c, h, col)
    img.save(out)
    return out


def compare(a, b, eye):
    A, B = a['a'], b['a']
    eps = 0.01
    for k in range(3):
        if A[k + 3] <= B[k] + eps:
            if eye[k] >= B[k]:
                return -1
            if eye[k] <= A[k + 3]:
                return 1
            return 0
        if B[k + 3] <= A[k] + eps:
            if eye[k] >= A[k]:
                return 1
            if eye[k] <= B[k + 3]:
                return -1
            return 0
    if a.get('avatar') != b.get('avatar'):
        return 1 if a.get('avatar') else -1
    if a['overlay'] != b['overlay']:
        return 1 if a['overlay'] else -1
    return 0


def sort_nodes(nodes, cam, W, H):
    vis = []
    for n in nodes:
        A = n['a']
        pts = []
        behind = False
        for i in range(8):
            p = (A[3] if i & 1 else A[0], A[4] if i & 2 else A[1], A[5] if i & 4 else A[2])
            c = cam.cam(p)
            if c[2] < cam.near:
                behind = True
                continue
            pts.append(cam.proj(c))
        if not pts:
            continue
        if math.dist(((A[0] + A[3]) / 2, (A[1] + A[4]) / 2, (A[2] + A[5]) / 2), cam.eye) > 140:
            continue
        if behind:
            bb = (-1e5, -1e5, 1e5, 1e5)
        else:
            bb = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
        if bb[2] < 0 or bb[0] > W or bb[3] < 0 or bb[1] > H:
            continue
        n['bb'] = bb
        n['dist'] = math.dist(((A[0] + A[3]) / 2, (A[1] + A[4]) / 2, (A[2] + A[5]) / 2), cam.eye)
        n['after'] = []
        n['indeg'] = 0
        n['done'] = False
        vis.append(n)
    for i, a in enumerate(vis):
        for j in range(i + 1, len(vis)):
            b = vis[j]
            if a['bb'][2] < b['bb'][0] or b['bb'][2] < a['bb'][0] or a['bb'][3] < b['bb'][1] or b['bb'][3] < a['bb'][1]:
                continue
            r = compare(a, b, cam.eye)
            if r > 0:
                b['after'].append(i)
                a['indeg'] += 1
            elif r < 0:
                a['after'].append(j)
                b['indeg'] += 1
    ready = [i for i, n in enumerate(vis) if n['indeg'] == 0]
    out = []
    remaining = len(vis)
    while remaining:
        if not ready:
            pick = max((i for i, n in enumerate(vis) if not n['done']), key=lambda i: vis[i]['dist'])
        else:
            bi = max(range(len(ready)), key=lambda k: vis[ready[k]]['dist'])
            pick = ready.pop(bi)
        n = vis[pick]
        if n['done']:
            continue
        n['done'] = True
        remaining -= 1
        out.append(n)
        for m in n['after']:
            t = vis[m]
            if t['done']:
                continue
            t['indeg'] -= 1
            if t['indeg'] == 0:
                ready.append(m)
    return out


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('level', type=int)
    ap.add_argument('--cp', type=int, default=0)
    ap.add_argument('--yaw', type=float, default=0.0)
    ap.add_argument('--out', default='/tmp/preview.png')
    a = ap.parse_args()
    print(render(a.level, a.cp, a.out, a.yaw))
