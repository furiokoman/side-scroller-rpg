#!/usr/bin/env python3
"""Paints assets/map/aurem.webp (the island behind the world map screen) and
assets/map/cloud.webp (one puff of the clouds over unknown regions).

The land comes from a height field with light, shadows and coast lines; the
houses, trees and ships are drawn on top. The outlines and marker positions
are the ones of scripts/ui/map_art.gd (box of 1000 x 640).

Needs `pip install numpy scipy pillow`. Takes about a minute.

  tools/map/make_world_map.py          both
  tools/map/make_world_map.py cloud    only the cloud
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

W, H = 1000, 640
S = 2.4                      # painted this much larger than the box
OUT = (1600, 1024)
SPOTS = [(205, 455), (180, 215), (545, 480), (480, 235), (805, 215)]
LANDS = [
    [(75, 390), (180, 335), (330, 350), (372, 430), (355, 540), (262, 590), (140, 566), (66, 490)],
    [(96, 150), (170, 92), (290, 100), (335, 180), (330, 350), (180, 335), (75, 390), (48, 290), (110, 240)],
    [(372, 430), (330, 350), (520, 362), (690, 356), (748, 440), (716, 540), (590, 594), (430, 582), (355, 540)],
    [(335, 180), (290, 100), (420, 62), (565, 72), (650, 150), (690, 356), (520, 362), (330, 350)],
    [(650, 150), (735, 74), (880, 84), (950, 190), (925, 320), (830, 392), (748, 440), (690, 356)],
]
w, h = int(W * S), int(H * S)
rng = np.random.default_rng(7)
rnd = random.Random(7)
X, Y = np.meshgrid(np.arange(w, dtype=np.float32) / S, np.arange(h, dtype=np.float32) / S)


# -- helpers -------------------------------------------------------------------

def noise(cell, octaves=4, gain=0.5):
    """Soft random field, about -1..1, with bumps of `cell` map units."""
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        gw, gh = int(W / cell) + 4, int(H / cell) + 4
        grid = rng.uniform(-1, 1, (gh, gw)).astype(np.float32)
        out += amp * nd.map_coordinates(grid, [Y / cell + 1, X / cell + 1], order=3, mode="nearest").astype(np.float32)
        total += amp
        amp *= gain
        cell /= 2.0
    return out / total * 1.7


def blur(a, units):
    return nd.gaussian_filter(a, units * S, mode="nearest")


def smooth(lo, hi, v):
    t = np.clip((v - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def rgb(r, g, b):
    return np.array([r, g, b], np.float32)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def polyline_distance(pts):
    """Distance of every pixel to a line, and how far along it (0..1) it is."""
    best = np.full((h, w), 1e9, np.float32)
    along = np.zeros((h, w), np.float32)
    n = len(pts) - 1
    for i, ((ax, ay), (bx, by)) in enumerate(zip(pts, pts[1:])):
        dx, dy = bx - ax, by - ay
        t = np.clip(((X - ax) * dx + (Y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        d = np.hypot(X - ax - t * dx, Y - ay - t * dy)
        near = d < best
        best = np.where(near, d, best)
        along = np.where(near, (i + t) / n, along)
    return best, along


def curve(pts, n=14):
    """Catmull-Rom curve through the points."""
    p = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * p[i][c] + (p[i + 1][c] - p[i - 1][c]) * t
                + (2 * p[i - 1][c] - 5 * p[i][c] + 4 * p[i + 1][c] - p[i + 2][c]) * t * t
                + (3 * p[i][c] - p[i - 1][c] - 3 * p[i + 1][c] + p[i + 2][c]) * t ** 3) for c in (0, 1)))
    return out + [pts[-1]]


# -- one puff of cloud -------------------------------------------------------------

os.makedirs("assets/map", exist_ok=True)
cw, ch = 320, 200
yy, xx = np.mgrid[0:ch, 0:cw].astype(np.float32)
dens = np.zeros((ch, cw), np.float32)
lit = np.full((ch, cw), .5, np.float32)
for _ in range(30):
    a, q = rnd.uniform(0, math.tau), rnd.random() ** .6
    x, y, r = cw / 2 + math.cos(a) * q * 92, ch * .54 + math.sin(a) * q * 36, rnd.uniform(34, 58) * (1.15 - q * .5)
    ball = np.clip(1 - ((xx - x) ** 2 + (yy - y) ** 2) / r ** 2, 0, 1)
    lit += (np.clip(.60 + (y - yy) / r * .42 + (x - xx) / r * .2, 0, 1) - lit) * smooth(0, .6, ball) * .8
    dens = 1 - (1 - dens) * (1 - smooth(0, 1, ball) * .72)
lit = nd.gaussian_filter(lit, 5) * .75 + smooth(ch * .85, ch * .2, yy) * .25
dens = nd.gaussian_filter(dens, 5)
puff = mix(np.broadcast_to(rgb(.55, .62, .78), (ch, cw, 3)), rgb(1.0, .99, .97), smooth(.25, .85, lit))
puff = np.concatenate([puff, np.clip(dens, 0, 1)[..., None]], -1)
Image.fromarray((np.clip(puff, 0, 1) * 255).astype(np.uint8)).save("assets/map/cloud.webp", quality=88, method=6)
if "cloud" in sys.argv:
    sys.exit()
rnd.seed(7)


# -- where is land -------------------------------------------------------------

wx, wy = noise(90, 5) * 20, noise(90, 5) * 20
weights = []
for land in LANDS:
    im = Image.new("L", (w, h))
    ImageDraw.Draw(im).polygon([(x * S, y * S) for x, y in land], fill=255)
    m = np.asarray(im, np.float32) / 255
    weights.append(nd.map_coordinates(m, [(Y + wy) * S, (X + wx) * S], order=1))
union = np.clip(sum(weights), 0, 1)
inside = blur(union, 9) - 0.5 + noise(46, 5) * 0.17 + noise(15, 3) * 0.07
n0 = noise(13, 3) * 0.7
# Bays in the harbor, loose islands around the rift.
for x, y, r in [(92, 262, 30), (118, 252, 22), (262, 96, 20), (735, 446, 20), (366, 566, 24), (605, 92, 24), (330, 96, 16)]:
    inside -= 0.75 * np.exp(-((X - x) ** 2 + (Y - y) ** 2) / r ** 2)
for x, y, r in [(40, 205, 13), (58, 172, 9), (34, 240, 8), (238, 70, 11), (905, 392, 15), (948, 352, 10), (862, 428, 9),
        (962, 118, 12), (930, 76, 9), (640, 622, 10), (668, 610, 7), (60, 560, 11), (90, 596, 8), (478, 36, 9)]:
    inside += (1.0 + n0) * np.exp(-((X - x) ** 2 * .8 + (Y - y) ** 2 * 1.5) / r ** 2)
land = inside > 0
dist = nd.distance_transform_edt(land).astype(np.float32) / S
sea = nd.distance_transform_edt(~land).astype(np.float32) / S

soft = [blur(m, 9) + 1e-4 for m in weights]
# Islands off the coast belong to the nearest region.
near = np.argmin(np.stack([np.hypot(X - x, (Y - y) * 1.2) for x, y in SPOTS]), 0)
soft = [np.where(union > 0.5, s, s + 0.01 * (near == i)) for i, s in enumerate(soft)]
total = sum(soft)
ash, bay, sand, wood, rift = [s / total for s in soft]

# -- height --------------------------------------------------------------------

n1, n2, n3 = noise(70, 5), noise(24, 4), noise(8, 3)
ridge = 1 - np.abs(noise(38, 5))
z = smooth(0, 26, dist) * 7 + n1 * 4 + n2 * 1.6 + n3 * 0.5
VOLCANO = (133, 402)
vd = np.hypot(X - VOLCANO[0], (Y - VOLCANO[1]) * 1.1) * (1 + 0.10 * n2)
cone = 62 * np.clip(1 - vd / 66, 0, 1) ** 1.7
cone = np.where(cone > 40, 40 - (cone - 40) * 0.9, cone)
ang = np.arctan2(Y - VOLCANO[1], X - VOLCANO[0])
z += cone * (1 + 0.10 * np.sin(ang * 13 + n2 * 3) * smooth(6, 30, vd))
z += ash * (np.clip(ridge - 0.72, 0, 1) * 16)
z += bay * (np.clip(n1, 0, 1) * 9)
dune = (X * 0.55 + Y * 0.9 + n1 * 40 + n2 * 5) / 24.0
saw = dune - np.floor(dune)
t0 = smooth(-0.5, 0.4, noise(60, 2))
z += sand * smooth(4, 24, dist) * np.where(saw < 0.72, saw / 0.72, (1 - saw) / 0.28) * 3.4 * (0.45 + 0.55 * t0)
mesa = smooth(0.42, 0.52, noise(40, 3)) * smooth(10, 26, dist)
z += sand * mesa * 13
z += wood * np.clip(n1 + 0.2, 0, 1) * 8
# Mountains keep the regions apart.
for line, size, wide in [([(640, 128), (664, 200), (672, 275), (690, 345)], 44, 27), ([(345, 345), (420, 368), (500, 352), (585, 368), (680, 352)], 27, 18),
        ([(318, 130), (338, 190), (324, 250), (336, 320)], 27, 18), ([(215, 350), (270, 338), (330, 352)], 20, 14), ([(362, 400), (380, 450), (362, 520)], 16, 12)]:
    d, _ = polyline_distance(curve(line))
    z += size * np.exp(-(d / wide) ** 2) * np.clip(ridge * 1.25 - 0.28, 0.1, 1.2) * smooth(0, 20, dist)
terr = np.floor((n1 * 2.2 + 3) * 2) / 2
z += rift * smooth(2, 20, dist) * (terr * 4 + np.clip(ridge - 0.8, 0, 1) * 34)
RIFT = curve([(758, 92), (738, 132), (752, 172), (726, 214), (742, 262), (716, 306), (738, 352), (764, 392), (756, 425)])
rd, ra = polyline_distance(RIFT)
rw = 8.5 * np.sin(np.clip(ra, 0.02, 0.98) * math.pi) ** 0.6 * (1 + 0.35 * n2) + 0.6
veins, _ = polyline_distance([(738, 280), (790, 300), (826, 292), (872, 322)])
veins2, _ = polyline_distance([(748, 160), (790, 142), (816, 112), (850, 104)])
veins = np.minimum(veins, veins2) + np.abs(n3) * 2
z -= rift * 34 * np.exp(-(rd / (rw + 1.5)) ** 2)
RIVER = curve([(640, 235), (600, 262), (560, 246), (528, 282), (470, 296), (420, 288), (392, 250), (386, 190), (398, 130), (384, 78), (380, 50)])
STREAM = curve([(300, 285), (262, 292), (236, 268), (205, 285), (160, 300), (118, 282), (92, 262)])
river, along = polyline_distance(RIVER)
stream, along2 = polyline_distance(STREAM)
river = np.where(river - 1.5 - along * 3.2 < stream - 1.2 - along2 * 2.6, river - 1.5 - along * 3.2, stream - 1.2 - along2 * 2.6) + n3 * 0.8
lake = np.hypot((X - 420) / 24, (Y - 287) / 12) + n2 * 0.12
oasis = np.hypot((X - 455) / 15, (Y - 520) / 8) + n2 * 0.12
water = (river < 0) | (lake < 1) | (oasis < 1)
z -= 5 * np.exp(-np.clip(river, 0, 99) ** 2 / 30)
z = np.where(land, np.maximum(z, 0.6), 0)
z = np.where(water & land, nd.minimum_filter(z, int(6 * S)), z)

# -- light ---------------------------------------------------------------------

gy, gx = np.gradient(nd.gaussian_filter(z, 1.0) * S)
n = np.stack([-gx * 0.9, -gy * 0.9, np.ones_like(gx)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
sun = np.array([-0.58, -0.56, 0.6])
sun /= np.linalg.norm(sun)
shade = np.clip((n * sun).sum(-1), 0, 1) / sun[2]
shadow = np.zeros((h, w), np.float32)
for k in range(1, 46):
    up = nd.shift(z, (k * 0.71 * S, k * 0.71 * S), order=0, mode="nearest") if k % 3 == 0 else None
    if up is not None:
        shadow = np.maximum(shadow, smooth(0, 4, up - z - k * 0.62))
shadow = blur(shadow, 0.8)
hollow = np.clip((blur(z, 7) - z) / 12, -0.6, 1)

# -- colors --------------------------------------------------------------------

hi = np.clip(z / 34, 0, 1)
slope = np.hypot(gx, gy)
t1, t2 = smooth(-0.6, 0.7, n1), smooth(-0.6, 0.7, n2)
c_ash = mix(mix(np.broadcast_to(rgb(.36, .22, .19), (h, w, 3)), rgb(.52, .33, .24), t1), rgb(.27, .18, .19), t2 * 0.6)
c_ash = mix(c_ash, rgb(.46, .42, .24), smooth(0.15, 0.6, noise(52, 4)) * 0.6 * smooth(50, 90, vd))
c_bay = mix(mix(np.broadcast_to(rgb(.36, .52, .38), (h, w, 3)), rgb(.52, .63, .44), t1), rgb(.30, .48, .46), t2 * 0.55)
c_sand = mix(mix(np.broadcast_to(rgb(.88, .68, .40), (h, w, 3)), rgb(.95, .79, .51), t1), rgb(.80, .55, .32), t2 * 0.5)
c_sand = mix(c_sand, rgb(.66, .38, .25), mesa * 0.75)
c_sand = mix(c_sand, rgb(.42, .56, .26), smooth(2.1, 1.0, oasis) * 0.9)
c_wood = mix(mix(np.broadcast_to(rgb(.24, .46, .22), (h, w, 3)), rgb(.43, .60, .28), t1), rgb(.16, .37, .22), t2 * 0.6)
c_rift = mix(mix(np.broadcast_to(rgb(.36, .27, .55), (h, w, 3)), rgb(.52, .40, .70), t1), rgb(.25, .19, .43), t2 * 0.6)
col = sum(c * m[..., None] for c, m in ((c_ash, ash), (c_bay, bay), (c_sand, sand), (c_wood, wood), (c_rift, rift)))
stone = sum(np.asarray(c, np.float32) * m[..., None] for c, m in (((.30, .21, .22), ash), ((.50, .52, .50), bay), ((.70, .48, .34), sand), ((.47, .46, .42), wood), ((.36, .29, .52), rift)))
col = mix(col, stone, smooth(0.9, 1.9, slope + hi * 0.9))
col = mix(col, rgb(.95, .96, 1.0), smooth(20, 27, z + n3 * 4) * (wood + rift * 0.12 + bay * .8) * (vd > 75))
col = mix(col, rgb(.93, .84, .62), smooth(5.5, 1.5, dist + n3 * 1.5) * (1 - rift * 0.75) * (1 - ash * 0.5))
light = 0.50 + 0.62 * shade
light = light * (1 - 0.42 * shadow) * (1 - 0.38 * np.clip(hollow, 0, 1)) * (1 + 0.16 * np.clip(-hollow, 0, 1))
tint = mix(np.broadcast_to(rgb(.80, .84, 1.10), (h, w, 3)), rgb(1.05, 1.0, .92), smooth(0.55, 1.15, light))
col = col * light[..., None] * tint
fresh = mix(np.broadcast_to(rgb(.20, .50, .62), (h, w, 3)), rgb(.42, .74, .78), smooth(0.2, 0.8, n3))
col = np.where((water & land)[..., None], fresh, col)

# Lava, and the rift.
lava, la = polyline_distance(curve([(133, 402), (140, 424), (128, 442), (138, 464), (122, 492), (128, 520), (112, 546)]))
lava2, lb = polyline_distance(curve([(133, 402), (112, 412), (98, 432), (76, 440)]))
lava = np.minimum(lava - 3.4 + la * 1.6, lava2 - 2.6 + lb * 1.4) + n3 * 0.9
lava = np.where(vd < 11, -3, lava)
hot = smooth(1.2, -1.6, lava) * land
col = mix(col, rgb(.12, .06, .07), smooth(5, 0.5, lava) * land * 0.7)
col = mix(col, rgb(1.0, .42, .10), hot)
col = mix(col, rgb(1.0, .88, .42), smooth(-0.8, -3, lava) * land)
gap = smooth(rw + 1.5, rw - 1.5, rd) * rift
col = mix(col, rgb(.10, .04, .22), smooth(rw + 5, rw, rd) * rift * 0.75)
col = mix(col, rgb(.62, .25, 1.0), gap)
col = mix(col, rgb(1.0, .86, 1.0), smooth(rw * 0.75, 0, rd) * gap)
col = mix(col, rgb(.80, .50, 1.0), smooth(2.6, 0.4, veins) * rift * land * 0.85)
glow = blur(hot, 9)[..., None] * rgb(1.0, .36, .10) * 0.9 + blur(gap, 11)[..., None] * rgb(.62, .28, 1.0) * 0.9
col = col + glow * land[..., None]

# -- the sea -------------------------------------------------------------------

deep = mix(np.broadcast_to(rgb(.055, .19, .31), (h, w, 3)), rgb(.075, .255, .37), smooth(-0.8, 0.8, n1 + n2 * 0.4))
deep = mix(deep, rgb(.13, .42, .50), smooth(52, 6, sea + n2 * 7) * 0.9)
deep = mix(deep, rgb(.36, .70, .68), smooth(17, 0, sea + n2 * 3) * 0.85)
swell = np.sin((Y + n1 * 9 + np.sin(X / 19) * 2.2) / 3.1) * noise(30, 2)
deep = deep * (1 + 0.07 * swell[..., None])
for k, (at, a) in enumerate([(3.0, .75), (9.5, .42), (17.5, .26), (27.0, .15)]):
    line = np.exp(-((sea + n2 * (1 + k) - at) / (0.9 + k * 0.12)) ** 2) * smooth(-0.55, 0.15, noise(20, 3) + 0.25 - k * 0.12)
    deep = mix(deep, rgb(.88, .97, .95), line * a)
drop = blur(nd.shift(land.astype(np.float32), (4 * S, 3 * S), order=0), 2.5)
deep = deep * (1 - 0.32 * drop[..., None])
deep = deep + blur(gap + smooth(2.6, 0.4, veins) * rift * land, 24)[..., None] * rgb(.35, .16, .6)
edge = blur(land.astype(np.float32), 0.45)
col = mix(deep, np.clip(col, 0, 1.2), edge)
col = mix(col, rgb(.10, .08, .10), np.exp(-((dist + sea - 0.4) / 0.7) ** 2) * 0.55)

ground = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).convert("RGBA")


# -- what stands on it -----------------------------------------------------------

class Layer:
    """Draws in map units; soft shadows go to a layer of their own."""

    def __init__(self):
        self.im = Image.new("RGBA", (w, h))
        self.d = ImageDraw.Draw(self.im)
        self.sh = Image.new("L", (w, h))
        self.sd = ImageDraw.Draw(self.sh)

    def poly(self, pts, c, a=255):
        self.d.polygon([(x * S, y * S) for x, y in pts], fill=tuple(int(max(0, min(1, v)) * 255) for v in c) + (a,))

    def line(self, pts, c, width, a=255):
        self.d.line([(x * S, y * S) for x, y in pts], fill=tuple(int(max(0, min(1, v)) * 255) for v in c) + (a,), width=max(1, round(width * S)), joint="curve")

    def oval(self, x, y, rx, ry, c, a=255):
        self.d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=tuple(int(max(0, min(1, v)) * 255) for v in c) + (a,))

    def shadow(self, x, y, wide, tall):
        """Falls to the lower right, like the shadows of the mountains."""
        pts = [(x - wide, y), (x + wide, y), (x + wide + tall * .75, y + tall * .42), (x - wide * .2 + tall * .75, y + tall * .42)]
        self.sd.polygon([(a * S, b * S) for a, b in pts], fill=150)


L = Layer()


def dim(c, k):
    return tuple(v * k for v in c)


def tree(x, y, s, c):
    L.shadow(x, y, 3 * s, 9 * s)
    L.line([(x, y + 1.5 * s), (x, y - 3 * s)], (.24, .16, .11), 1.4 * s)
    for k in range(3):
        base, half = y - 1 - k * 3.6 * s, (5.2 - k * 1.25) * s
        L.poly([(x - half, base), (x + half, base), (x, base - 6.4 * s)], dim(c, .62 + k * .07))
        L.poly([(x - half, base), (x + half * .1, base), (x, base - 6.4 * s)], dim(c, 1.0 + k * .1))


def round_tree(x, y, s, c):
    L.shadow(x, y, 3 * s, 7 * s)
    L.line([(x, y + 1), (x, y - 4 * s)], (.26, .18, .12), 1.5 * s)
    L.oval(x, y - 6 * s, 5 * s, 4.6 * s, dim(c, .66))
    L.oval(x - 1 * s, y - 7 * s, 3.8 * s, 3.4 * s, c)
    L.oval(x - 1.8 * s, y - 8 * s, 1.8 * s, 1.5 * s, dim(c, 1.25))


def palm(x, y, s):
    L.shadow(x, y, 1.2 * s, 8 * s)
    L.line([(x, y), (x + 1 * s, y - 5 * s), (x + 2.4 * s, y - 9 * s)], (.45, .30, .18), 1.2 * s)
    for a in range(7):
        an = -0.3 + a * math.pi / 3.2
        tip = (x + 2.4 * s + math.cos(an) * 6 * s, y - 9 * s + math.sin(an) * 3.6 * s + 1.4 * s)
        L.line([(x + 2.4 * s, y - 9 * s), ((x + 2.4 * s + tip[0]) / 2, (y - 9 * s + tip[1]) / 2 - 1.4 * s), tip], (.26 + .05 * (a % 3), .52, .22), 1.3 * s)


def dead_tree(x, y, s):
    L.shadow(x, y, .8 * s, 7 * s)
    c = (.13, .09, .09)
    L.line([(x, y), (x, y - 7 * s)], c, 1.1 * s)
    L.line([(x, y - 3.5 * s), (x + 3 * s, y - 7 * s)], c, .7 * s)
    L.line([(x, y - 4.6 * s), (x - 2.6 * s, y - 8 * s)], c, .7 * s)


def house(x, y, s, roof, wall=(.80, .70, .55), lit=True):
    L.shadow(x + 1, y, 7 * s, 8 * s)
    L.poly([(x - 7 * s, y), (x + 1 * s, y + 1 * s), (x + 1 * s, y - 6 * s), (x - 7 * s, y - 6 * s)], wall)
    L.poly([(x + 1 * s, y + 1 * s), (x + 8 * s, y - 1 * s), (x + 8 * s, y - 7 * s), (x + 1 * s, y - 6 * s)], dim(wall, .62))
    L.poly([(x - 8.4 * s, y - 5.4 * s), (x + 1.4 * s, y - 5 * s), (x + 4 * s, y - 13 * s), (x - 5 * s, y - 13 * s)], roof)
    L.poly([(x + 1 * s, y - 5 * s), (x + 9 * s, y - 6.6 * s), (x + 4 * s, y - 13 * s)], dim(roof, .6))
    L.line([(x - 5 * s, y - 13 * s), (x + 4 * s, y - 13 * s)], dim(roof, 1.35), .8 * s)
    if lit:
        for dx in (-5.4, -2.2):
            L.poly([(x + dx * s, y - 1.8 * s), (x + (dx + 1.8) * s, y - 1.8 * s), (x + (dx + 1.8) * s, y - 4.2 * s), (x + dx * s, y - 4.2 * s)], (1.0, .84, .42))


def tower(x, y, wide, tall, wall, roof, cone=True):
    L.shadow(x, y, wide, tall)
    L.poly([(x - wide, y), (x, y + 1.6), (x, y - tall), (x - wide, y - tall)], wall)
    L.poly([(x, y + 1.6), (x + wide, y), (x + wide, y - tall), (x, y - tall)], dim(wall, .66))
    if cone:
        L.poly([(x - wide * 1.4, y - tall), (x, y - tall + 1.5), (x, y - tall - wide * 2.5)], roof)
        L.poly([(x, y - tall + 1.5), (x + wide * 1.4, y - tall), (x, y - tall - wide * 2.5)], dim(roof, .62))
    else:
        for k in range(4):
            dx = -wide + k * wide * .56
            L.poly([(x + dx, y - tall), (x + dx + wide * .34, y - tall), (x + dx + wide * .34, y - tall - 3), (x + dx, y - tall - 3)], dim(wall, 1.0 if k < 2 else .7))


def ship(x, y, s, sail, flip=1):
    L.oval(x + 3 * s, y + 3 * s, 17 * s, 3.6 * s, (.03, .12, .2), 110)
    for k in range(3):
        L.line([(x - flip * (15 + k * 6) * s, y + (1 + k) * s), (x - flip * (20 + k * 7) * s, y + (2.4 + k) * s)], (.85, .95, .95), .8 * s, 150 - k * 40)
    hull = (.40, .25, .16)
    L.poly([(x - 14 * s * flip, y - 5 * s), (x + 17 * s * flip, y - 5.5 * s), (x + 10 * s * flip, y + 2.5 * s), (x - 11 * s * flip, y + 2.5 * s)], hull)
    L.poly([(x - 14 * s * flip, y - 5 * s), (x + 17 * s * flip, y - 5.5 * s), (x + 15 * s * flip, y - 3.4 * s), (x - 13 * s * flip, y - 3 * s)], dim(hull, 1.5))
    L.poly([(x - 14.6 * s * flip, y - 9 * s), (x - 7 * s * flip, y - 9 * s), (x - 7 * s * flip, y - 5 * s), (x - 14 * s * flip, y - 5 * s)], dim(hull, 1.25))
    for mx, tall in ((-4, 23), (6, 19)):
        L.line([(x + mx * s * flip, y - 5 * s), (x + mx * s * flip, y - (tall + 5) * s)], (.25, .16, .1), 1.1 * s)
        for k in range(2):
            top, low = y - (tall + 3 - k * 9.6) * s, y - (tall - 5.4 - k * 9.6) * s
            a, half = x + mx * s * flip, (4.6 + k * 1.2) * s
            pts = [(a - half, top), (a + half, top), (a + half * 1.1 + 2 * s * flip, (top + low) / 2), (a + half * 1.12, low), (a - half * 1.12, low), (a - half * .9 + 2 * s * flip, (top + low) / 2)]
            L.poly(pts, dim(sail, 1.0 - k * .08))
            L.line([(a - half, low - .5 * s), (a + half, low - .5 * s)], dim(sail, .68), .8 * s)
    L.poly([(x - 4 * s * flip, y - 28 * s), (x + 3 * s * flip, y - 26.4 * s), (x - 4 * s * flip, y - 25 * s)], (.80, .24, .20))


def crystal(x, y, s, c):
    L.shadow(x, y, 2 * s, 9 * s)
    for dx, tall, wide, k in ((-3, 8, 2, .8), (3.2, 7, 1.8, .7), (0, 14, 2.6, 1)):
        a = x + dx * s
        lean = dx * .5 * s
        L.poly([(a - wide * s, y), (a, y + 1 * s), (a + lean, y - tall * s), (a + lean - wide * s * .8, y - (tall - 3.4) * s)], dim(c, 1.25 * k))
        L.poly([(a, y + 1 * s), (a + wide * s, y), (a + lean + wide * s * .8, y - (tall - 3) * s), (a + lean, y - tall * s)], dim(c, .75 * k))


def islet(x, y, s):
    """A piece of land that floats above the ground."""
    L.oval(x + 9 * s, y + 21 * s, 14 * s, 4.6 * s, (.06, .03, .14), 105)
    L.poly([(x - 15 * s, y), (x + 15 * s, y), (x + 8 * s, y + 7 * s), (x + 2 * s, y + 15 * s), (x - 4 * s, y + 9 * s), (x - 10 * s, y + 6 * s)], (.27, .20, .40))
    L.poly([(x - 15 * s, y), (x - 1 * s, y + 2 * s), (x - 1 * s, y + 11 * s), (x - 4 * s, y + 9 * s), (x - 10 * s, y + 6 * s)], (.40, .31, .56))
    L.oval(x, y, 15 * s, 4.4 * s, (.58, .47, .80))
    L.oval(x - 2 * s, y - .8 * s, 11 * s, 2.8 * s, (.70, .60, .90))


def free(x, y, keep=33):
    """Markers and names need room: 5 flat units around, 60 below."""
    return all(not (abs(x - sx) < keep + 14 and -30 < y - sy < 56) for sx, sy in SPOTS)


def cell(x, y):
    return min(h - 1, max(0, int(y * S))), min(w - 1, max(0, int(x * S)))


items = []


def put(y, f, *args):
    items.append((y, f, args))


def scatter(count, box, mask, gap, f):
    done = []
    for _ in range(count * 30):
        if len(done) >= count:
            break
        x, y = rnd.uniform(box[0], box[2]), rnd.uniform(box[1], box[3])
        i = cell(x, y)
        if not land[i] or dist[i] < 7 or water[i] or river[i] < 3 or mask[i] < 0.55 or slope[i] > 1.3 or z[i] > 22 or not free(x, y):
            continue
        if any((x - a) ** 2 + (y - b) ** 2 * 2 < gap * gap for a, b in done):
            continue
        if any(abs(x - a) < c and -d < y - b < e for a, b, c, d, e in KEEP):
            continue
        done.append((x, y))
        f(x, y)


# Room for the buildings: x, y, half width, above, below.
KEEP = [(585, 170, 34, 44, 14), (640, 482, 52, 58, 20), (253, 228, 18, 60, 14), (455, 520, 20, 14, 12), (282, 440, 50, 34, 50), (240, 545, 50, 20, 26), (215, 135, 44, 26, 22), (240, 300, 40, 20, 30)]


def forest(x, y):
    c = tuple(a + (b - a) * rnd.random() for a, b in zip((.13, .36, .19), (.36, .58, .24)))
    if rnd.random() < .10:
        c = (.72, .50, .18)
    put(y, tree if rnd.random() < .72 else round_tree, x, y, rnd.uniform(.85, 1.25), c)


scatter(330, (300, 60, 690, 365), wood, 9.5, forest)
scatter(26, (60, 90, 330, 350), bay, 13, lambda x, y: put(y, round_tree, x, y, rnd.uniform(.7, 1.0), (.36, .55, .30)))
scatter(34, (70, 340, 370, 585), ash * (vd > 58), 13, lambda x, y: put(y, dead_tree, x, y, rnd.uniform(.8, 1.2)))
scatter(26, (700, 80, 950, 420), rift * (rd > 14), 17, lambda x, y: put(y, crystal, x, y, rnd.uniform(.7, 1.25), rnd.choice([(.66, .42, 1.0), (.45, .60, 1.0), (.85, .50, .95)])))
scatter(16, (370, 370, 740, 585), sand * (mesa < .2), 22, lambda x, y: put(y, round_tree, x, y, .45, (.52, .56, .26)))
for x, y in [(437, 520), (443, 512), (470, 513), (474, 522), (449, 531), (463, 532)]:
    put(y, palm, x, y, 1.15)

RED, BLUE, OCHRE = (.70, .27, .20), (.25, .43, .58), (.76, .46, .24)
for x, y, s in [(262, 425, 1.05), (290, 418, .9), (312, 436, 1.0), (272, 452, 1.1), (300, 462, 1.0), (258, 478, .95), (324, 462, .85), (222, 556, .9), (250, 562, 1.0), (276, 548, .9)]:
    put(y, house, x, y, s, rnd.choice([RED, (.58, .24, .22), (.66, .36, .20)]), (.72, .60, .50))
for x, y, s in [(196, 130, .95), (222, 124, 1.0), (246, 138, .9), (206, 152, .95), (234, 156, 1.0), (224, 306, .95), (250, 312, 1.0), (268, 298, .85)]:
    put(y, house, x, y, s, rnd.choice([BLUE, (.22, .36, .52), (.34, .50, .56)]), (.86, .84, .78))
for x, y, s in [(585, 548, .8), (606, 556, .8), (560, 556, .75), (694, 452, .75)]:
    put(y, house, x, y, s, (.80, .58, .36), (.90, .76, .52), False)


def lighthouse(x, y):
    tower(x, y, 5.5, 44, (.93, .92, .88), RED, False)
    for k in (10, 26):
        L.poly([(x - 5.5, y - k), (x, y - k + 1.6), (x, y - k - 7), (x - 5.5, y - k - 8)], (.78, .26, .22))
        L.poly([(x, y - k + 1.6), (x + 5.5, y - k), (x + 5.5, y - k - 8), (x, y - k - 7)], (.52, .16, .16))
    L.poly([(x - 7.5, y - 44), (x + 7.5, y - 44), (x + 7.5, y - 46.5), (x - 7.5, y - 46.5)], (.22, .24, .28))
    L.poly([(x - 4.4, y - 46), (x + 4.4, y - 46), (x + 4.4, y - 54), (x - 4.4, y - 54)], (1.0, .90, .50))
    L.poly([(x - 6.4, y - 54), (x + 6.4, y - 54), (x, y - 62)], (.62, .20, .18))


def fortress(x, y):
    wall, roof = (.93, .75, .47), (.78, .30, .18)
    tower(x - 22, y - 13, 6, 26, wall, roof)
    tower(x + 24, y - 15, 6, 25, wall, roof)
    tower(x + 2, y - 15, 9, 40, dim(wall, 1.04), (.95, .72, .25))
    L.shadow(x, y + 4, 40, 18)
    L.poly([(x - 38, y - 3), (x, y + 6), (x, y - 12), (x - 38, y - 19)], wall)
    L.poly([(x, y + 6), (x + 38, y - 5), (x + 38, y - 21), (x, y - 12)], dim(wall, .64))
    for k in range(7):
        L.poly([(x - 38 + k * 5.6, y - 19 + k), (x - 35 + k * 5.6, y - 18.5 + k), (x - 35 + k * 5.6, y - 22 + k), (x - 38 + k * 5.6, y - 22.5 + k)], wall)
        L.poly([(x + 1 + k * 5.5, y - 12 - k * 1.35), (x + 4 + k * 5.5, y - 12.7 - k * 1.35), (x + 4 + k * 5.5, y - 16 - k * 1.35), (x + 1 + k * 5.5, y - 15.3 - k * 1.35)], dim(wall, .64))
    L.poly([(x - 23, y + .6), (x - 13, y + 3), (x - 13, y - 7), (x - 18, y - 11), (x - 23, y - 9)], (.24, .13, .10))
    tower(x - 38, y - 2, 6.5, 26, wall, roof)
    tower(x + 38, y - 4, 6.5, 26, dim(wall, .95), roof)
    tower(x, y + 7, 7, 30, wall, roof)
    for a, b in ((x - 38, y - 44), (x + 38, y - 46), (x, y - 40)):
        L.line([(a, b), (a, b - 8)], (.3, .2, .15), .8)
        L.poly([(a, b - 8), (a + 8, b - 6), (a, b - 4)], (.98, .80, .25))


def temple(x, y):
    L.shadow(x, y, 26, 30)
    L.poly([(x - 30, y + 3), (x + 30, y + 3), (x + 26, y - 3), (x - 26, y - 3)], (.62, .60, .55))
    for k, (half, top) in enumerate([(20, 0), (14.5, 15), (9.5, 28)]):
        L.poly([(x - half, y - top - 2), (x + half, y - top - 2), (x + half, y - top - 12), (x - half, y - top - 12)], (.88, .80, .64))
        for c in range(4):
            cx = x - half + 2 + c * (half * 2 - 4) / 3
            L.line([(cx, y - top - 2), (cx, y - top - 12)], (.62, .20, .16), 1.7)
        e = half + 8
        L.poly([(x - e, y - top - 13), (x - half * .6, y - top - 20), (x + half * .6, y - top - 20), (x + e, y - top - 13), (x + half, y - top - 10.8), (x - half, y - top - 10.8)], (.18, .42, .36))
        L.line([(x - e, y - top - 13), (x - half, y - top - 11), (x + half, y - top - 11), (x + e, y - top - 13)], (.90, .74, .36), 1.1)
    L.poly([(x - 4, y - 2), (x + 4, y - 2), (x + 4, y - 10), (x - 4, y - 10)], (.20, .13, .10))
    L.line([(x, y - 48), (x, y - 56)], (.95, .80, .38), 1.8)


def pier(x, y, dx, dy):
    L.line([(x + 1.5, y + 2), (x + dx + 1.5, y + dy + 2)], (.04, .14, .2), 4.4, 130)
    L.line([(x, y), (x + dx, y + dy)], (.55, .39, .25), 3.8)
    for k in range(1, 6):
        t = k / 6
        L.line([(x + dx * t - dy * .05, y + dy * t - 1.8), (x + dx * t + dy * .05, y + dy * t + 1.8)], (.33, .22, .15), .8)


put(228, lighthouse, 253, 228)
put(482, fortress, 640, 482)
put(170, temple, 585, 170)
put(0, pier, 126, 262, -24, 6)
put(0, pier, 128, 246, -20, -10)
for x, y, s in [(868, 172, 1.15), (902, 238, .95), (852, 306, 1.1), (786, 122, .85), (893, 292, .7), (836, 128, .7), (700, 250, .7)]:
    put(y + 15, islet, x, y, s)
    if s > .8:
        put(y + 15.1, crystal, x - 3 * s, y - 1, s * .75, (.62, .55, 1.0))
        put(y + 15.2, round_tree, x + 6 * s, y, s * .62, (.42, .72, .74))
for x, y, s, c, f in [(78, 262, .95, (.95, .93, .86), -1), (66, 84, 1.15, (.95, .93, .86), 1), (300, 40, 1.0, (.90, .84, .74), 1), (480, 622, .9, (.92, .60, .40), 1), (812, 500, 1.05, (.95, .93, .86), -1)]:
    put(y, ship, x, y, s, c, f)

# The old road from marker to marker, worn into the ground.
road = Image.new("L", (w, h))
rdw = ImageDraw.Draw(road)
for i in range(4):
    (ax, ay), (bx, by) = SPOTS[i], SPOTS[i + 1]
    ln = math.hypot(bx - ax, by - ay)
    k = 26 if i % 2 == 0 else -26
    sx, sy = (by - ay) / ln * k, -(bx - ax) / ln * k
    pts = [((ax + (bx - ax) * u + sx * math.sin(u * math.pi)) * S, (ay + (by - ay) * u + sy * math.sin(u * math.pi)) * S) for u in np.linspace(0, 1, 60)]
    rdw.line(pts, fill=255, width=round(6 * S), joint="curve")
rm = np.asarray(road.filter(ImageFilter.GaussianBlur(1.2 * S)), np.float32) / 255 * land
base = np.asarray(ground, np.float32)[..., :3] / 255
base = mix(base, base * .4 + rgb(.90, .78, .56) * .7 * np.clip(light, .5, 1.15)[..., None], np.clip(rm * (0.75 + n3 * .3), 0, 1) * .95)

for _, f, args in sorted(items, key=lambda i: i[0]):
    f(*args)
base *= 1 - 0.45 * (np.asarray(L.sh.filter(ImageFilter.GaussianBlur(1.0 * S)), np.float32) / 255)[..., None]
top = np.asarray(L.im, np.float32) / 255
# A thin dark rim holds the drawings together.
rim = nd.maximum_filter(top[..., 3], 3)
base *= 1 - 0.55 * np.clip(rim - top[..., 3], 0, 1)[..., None]
base = base * (1 - top[..., 3:]) + top[..., :3] * top[..., 3:]

# -- compass, paper, frame --------------------------------------------------------

P = Layer()
cx, cy, R = 888, 535, 54
gold, dark = (.93, .80, .50), (.05, .13, .20)
for r, width, a in ((R, 1.6, 230), (R - 5, .8, 200), (R * .42, .8, 170)):
    P.line([(cx + math.cos(t) * r, cy + math.sin(t) * r) for t in np.linspace(0, math.tau, 90)], gold, width, a)
for k in range(48):
    t = k * math.tau / 48
    P.line([(cx + math.cos(t) * (R - 5), cy + math.sin(t) * (R - 5)), (cx + math.cos(t) * R, cy + math.sin(t) * R)], gold, .8, 200)
for size, off in ((R * .62, math.pi / 4), (R * 1.16, 0)):
    for k in range(4):
        t = k * math.pi / 2 + off - math.pi / 2
        tip = (cx + math.cos(t) * size, cy + math.sin(t) * size)
        for sgn, c in ((1, gold), (-1, (.52, .36, .20))):
            u = t + sgn * math.pi / 4
            P.poly([(cx, cy), (cx + math.cos(u) * size * .2, cy + math.sin(u) * size * .2), tip], (.80, .26, .20) if k == 0 and off == 0 and sgn == 1 else c)
P.oval(cx, cy, 4.5, 4.5, gold)
P.oval(cx, cy, 2.4, 2.4, dark)
# Rays of the compass across the sea, as on old charts.
rays = Layer()
for k in range(16):
    t = k * math.tau / 16
    rays.line([(cx + math.cos(t) * R * 1.2, cy + math.sin(t) * R * 1.2), (cx + math.cos(t) * 1200, cy + math.sin(t) * 1200)], (.85, .92, .85), .7, 46)
ry = np.asarray(rays.im, np.float32) / 255
base = mix(base, ry[..., :3], ry[..., 3] * (1 - edge))
pt = np.asarray(P.im, np.float32) / 255
base = base * (1 - pt[..., 3:]) + pt[..., :3] * pt[..., 3:]

paper = 1 + 0.035 * noise(3, 2) + 0.05 * noise(120, 4)
base = base * paper[..., None]
rimd = np.minimum(np.minimum(X, W - X), np.minimum(Y, H - Y))
base *= (0.52 + 0.48 * smooth(0, 90, rimd + n1 * 14))[..., None]
base = base * rgb(1.03, 1.0, .95)

F = Layer()
bar = (.30, .19, .12)
for inset, width, c in ((4.5, 9, bar), (1.2, 1.6, (.78, .60, .32)), (8.8, 1.6, (.88, .70, .38)), (13, .8, (.80, .66, .40))):
    F.line([(inset, inset), (W - inset, inset), (W - inset, H - inset), (inset, H - inset), (inset, inset - .1)], c, width)
for x, y, fx, fy in ((0, 0, 1, 1), (W, 0, -1, 1), (0, H, 1, -1), (W, H, -1, -1)):
    F.poly([(x, y), (x + 38 * fx, y), (x + 30 * fx, y + 10 * fy), (x + 14 * fx, y + 14 * fy), (x + 10 * fx, y + 30 * fy), (x, y + 38 * fy)], (.66, .48, .24))
    F.poly([(x + 3 * fx, y + 3 * fy), (x + 31 * fx, y + 3 * fy), (x + 26 * fx, y + 7.6 * fy), (x + 11 * fx, y + 11 * fy), (x + 7.6 * fx, y + 26 * fy), (x + 3 * fx, y + 31 * fy)], (.90, .72, .38))
    F.oval(x + 8.6 * fx, y + 8.6 * fy, 4.6, 4.6, (.34, .18, .12))
    F.oval(x + 8.0 * fx, y + 8.0 * fy, 3.2, 3.2, (.75, .22, .18))
fr = np.asarray(F.im, np.float32) / 255
base = base * (1 - fr[..., 3:]) + fr[..., :3] * fr[..., 3:]

Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8)).resize(OUT, Image.LANCZOS).save("assets/map/aurem.webp", quality=88, method=6)
