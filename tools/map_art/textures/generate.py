"""Original seamless material tiles for the Affinity map. Run with Python, numpy, scipy and Pillow.

No image inputs. All distances in export pixels. Floating point fields wrap on both axes,
including the stamps crossing tile boundaries. Mid gray is neutral in the map's blend modes.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

HERE = Path(__file__).resolve().parent
rng = np.random.default_rng(72819)
pi = np.pi


def grid(size):
    global x, y, n
    n = size
    y, x = np.indices((n, n), dtype=float)


def unit(a):
    return (a - a.mean()) / a.std()


def blur(a, width):
    return gaussian_filter(a, width, mode="wrap")


def noise(width):
    return unit(blur(rng.normal(size=x.shape), width))


def light(height, softness=1):
    """Raised upper left lip, shaded lower right edge and a soft contact shadow."""
    h = blur(height, softness)
    return (np.roll(h, -1, 0) + np.roll(h, -1, 1) - np.roll(h, 1, 0) - np.roll(h, 1, 1)
            + .56 * h - .63 * np.roll(blur(h, 1.6), (2, 2), (0, 1)))


def warp(a, dx, dy):
    return map_coordinates(a, [y + dy, x + dx], order=1, mode="grid-wrap")


def tile(name, a):
    # Control the strength in the design, with a consistent RMS here.
    image = 127.5 + np.clip(37 * unit(blur(a, .48)), -123, 123)
    Image.fromarray(image.round().astype(np.uint8)).save(HERE / (name + ".png"), optimize=True)


def stamps(count, size, kind="oval", aspect=.8, direction=None):
    field = np.zeros_like(x)
    # Local coordinates for each stamp. Max-composition keeps overlaps soft.
    pad = int(size * 1.65 + 3)
    v, u = np.mgrid[-pad:pad + 1, -pad:pad + 1]
    for _ in range(count):
        cx, cy = rng.integers(n, size=2)
        angle = rng.uniform(0, 2*pi) if direction is None else direction + rng.normal(0, .22)
        r = rng.uniform(.48, 1) * size
        a = (u*np.cos(angle) + v*np.sin(angle)) / r
        b = (v*np.cos(angle) - u*np.sin(angle)) / (r * aspect)
        if kind == "blade":
            b += 2.1 * (a*a - .5)
            value = 1 - a*a - b*b * (.9 + .62*a.clip(-1, 1))
        elif kind == "leaf":
            value = 1 - a*a - abs(b) + .18*b
        else:
            value = 1 - a*a - b*b
        sel = (cy + v) % n, (cx + u) % n
        field[sel] = np.maximum(field[sel], np.sqrt(value.clip(0)) * rng.uniform(.4, 1))
    return field


def chips(count, size):
    return light(stamps(count, size), .68)


def grit():
    return .58*noise(.55) + .36*noise(1.3) + .26*noise(3) + .26*noise(8)


grid(576)
grass = stamps(2380, 8.2, "blade", .235)
tile("turf", .52*grit() + .25*noise(24) + 2.35*light(grass, .84) + .20*grass)
grid(448)
tile("track", grit() + 1.4*chips(1900, 2.25) + .35*noise(12) + .13*noise(26))
tile("loam", .73*grit() + .55*noise(6) + 1.65*chips(1150, 4) + .30*noise(18))
tile("sand", grit() + .34*noise((3, 17)) + 1.9*chips(1340, 2))
wind = warp(noise((3, 29)), 0, noise(24)*3 + np.sin(x*6*pi/n)*6)
tile("dunes", .75*grit() + .43*wind + .45*noise((11, 33)) + 1.25*chips(720, 2.6))
snow = warp(noise((7, 24)), 0, 4*noise(25))
tile("powder", .73*grit() + .52*snow + .3*noise(23) + 2*chips(1000, 2.5))
swell = noise((6, 24)) + .55*noise((2, 13))
glints = np.exp(-2.6*(swell + .7)**2) * np.maximum(0, noise((4, 10)))
tile("water", warp(.57*swell + .26*noise((.85, 6)) + 2.2*glints, noise(23)*4,
                   noise(17)*2) + .4*noise(29) + .17*grit())

grid(288)
tile("foliage", .31*grit() + light(stamps(1580, 5.8, "leaf", .61), .8) + .3*noise(7))
tile("moss", .63*grit() + .44*noise(6) + 1.35*chips(1680, 3.7))
tile("straw", .32*grit() + light(stamps(1150, 8, "blade", .16, .16), .72))
tile("aggregate", .87*grit() + .33*noise(12) - 2*chips(1350, 2.5) - .55*stamps(360, 2.7))
tile("plaster", grit() + .45*noise(9) + .41*noise(18) + 1.45*chips(520, 2))
tile("clay", .75*grit() + .42*noise((2, 6)) - 1.4*chips(900, 2.6))
strata = warp(noise((2.5, 18)), 0, noise(14)*2.4 + x)
tile("granite", .59*grit() + .36*noise(9) + .48*strata + .28*np.floor(strata*1.5))
tile("marble", .55*grit() + .35*noise(17) + .36*strata - 1.3*np.exp(-6*(strata-.9)**2))
tile("crumb", grit() + .5*noise(5) - 1.65*chips(470, 2.6) - .98*stamps(390, 2.4))
pores = stamps(125, 4.2)
tile("cheese", .48*grit() + .42*noise(10) - 2.35*light(pores, .83) - 2*pores)
tile("brushed", .32*grit() + .61*noise((.79, 14)) + .24*noise((4, 35)) + .55*noise((29, 9)))
tile("enamel", .55*grit() + .41*noise(11) + .65*noise((5, 26)))
tile("linen", .4*grit() + .26*noise((1, 22)) + .42*noise((20, 1))
     + .42*np.sin(x*pi/2.25)*np.cos(y*pi/2.25) + .37*noise((31, 5)))

grid(384)
# Annual rings bend round knots. The grain runs along X, rotated for upright timber in Affinity.
knots = stamps(35, 14, aspect=.39, direction=0)
bend = noise((10, 38))*2.4 + .55*noise((3, 20)) + 6*blur(knots, 3)
lines = noise((.83, 17)) + .58*noise((2, 38))
tile("timber", .46*grit() + .69*warp(lines, 0, bend) - 1.45*knots
     + .51*np.sin((y+bend)*2*pi/6) + .36*noise((5, 43)))
# Scalloped courses. Neighbouring rows overlap by one lip and break joints.
grid(240)
roof = np.zeros_like(x)
for row in range(-1, 21):
    u = (x + (row % 2)*10) % 20 - 10
    v = y - row*12
    edge = 15 - 4*(u/10)**2
    tint = np.random.default_rng(row % 20).uniform(-.29, .29, 12)
    face = tint[((x + (row % 2)*10)//20).astype(int) % 12] + .24*np.cos((u+3)*pi/10)
    roof += np.where((v >= edge-12) & (v < edge), face - 1.5*np.exp(-((abs(u)-10)**2)), 0)
    roof += .86*np.exp(-((v-edge+1.7)**2)/1.6) - 1.58*np.exp(-((v-edge-.5)**2)/2.1)
tile("shingles", roof + .26*grit())
