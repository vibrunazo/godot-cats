"""A simple 3D model of the level map, rendered as a guide picture for an image model.

    blender -b --factory-startup -P tools/map_art/blockout.py -- <picture.png> [stand|corner]

Writes the picture and, beside it, a .json with the place of every stop on it.

It settles the things an image model gets wrong on its own: one camera for everything, where each place stands, and a
road that no building touches. Looks do not matter here, the image model paints over it. The camera is the one of the
cat stands in the game (assets/scratchtower.png): about 35 degrees above the horizon, so round tops look half as tall
as wide. `corner` turns every building to show one of its sides and looks down more steeply through a longer lens,
like an isometric village. Units are meters, x to the right and y away from the camera.
"""
import json
import math
import random
import sys

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
WIDTH, HEIGHT = 1680, 945
# Camera height in degrees, lens, and how far the buildings are turned.
ELEVATION, LENS, TURN = (42, 110, math.radians(32)) if "corner" in ARGS else (35, 60, 0.0)

# The road runs along the front row by day, around the right edge, and back along the far row by night.
STOPS = [(-10.2, -6.0), (-5.3, -6.6), (0.3, -6.0), (5.5, -6.6), (10.2, -6.0), (10.9, 2.6), (5.7, 2.1), (0.2, 2.6), (-5.4, 2.1), (-11.0, 2.6)]
ROAD = [(-10.2, -6.0), (-7.8, -6.1), (-5.3, -6.6), (-2.6, -6.2), (0.3, -6.0), (2.9, -6.3), (5.5, -6.6), (7.9, -6.3), (10.2, -6.0), (12.3, -4.9), (13.3, -2.6),
        (13.0, 0.4), (10.9, 2.6), (8.3, 2.5), (5.7, 2.1), (2.9, 2.4), (0.2, 2.6), (-2.6, 2.3), (-5.4, 2.1), (-8.2, 2.4), (-11.0, 2.6)]
# The river runs out of the lake and passes under both roads.
RIVER = [(-3.3, 7.4), (-2.6, 5.6), (-2.5, 4.0), (-2.7, 2.3), (-2.0, 0.4), (-2.3, -1.4), (-2.9, -3.0), (-2.5, -4.6), (-2.6, -6.2), (-3.0, -7.8), (-2.6, -9.6), (-3.0, -13.0)]
BRIDGES = [(-2.6, -6.2, -0.1), (-2.7, 2.3, 0.0)]  # middle, and how much the road falls along it
BEHIND = 3.2 if "corner" in ARGS else 2.5  # how far a building's middle is behind its stop
LAKE = (-5.6, 9.6, 4.0, 3.4)


def rgb(text):
    return tuple((int(text[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)) + (1.0,)


def spline(points, steps=24):
    p, out = [points[0], *points, points[-1]], []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(steps):
            t = i / steps
            out.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t ** 2 + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return [*out, points[-1]]


road, river = spline(ROAD), spline(RIVER)
near = lambda x, y, line: min(math.hypot(x - a, y - b) for a, b in line)
ease = lambda v, low, high: (lambda t: t * t * (3 - 2 * t))(max(0.0, min(1.0, (v - low) / (high - low))))


def height(x, y):
    """The far row lies on higher ground, and hills roll between the flat yards."""
    base = 1.5 * ease(y, -2.2, 1.2) + 1.6 * ease(y, 7.5, 13)
    bumps = 0.55 * math.sin(x * 0.55 + 1.3) * math.sin(y * 0.75 + x * 0.12) + 0.25 * math.sin(x * 1.1 - y * 0.6)
    flat = min(min(math.hypot(x - a, y - b - BEHIND) - 2.4 for a, b in STOPS), near(x, y, road[::4]) - 0.7)
    z = base + bumps * ease(flat, 0, 2.2)
    z -= 0.45 * (1 - ease(near(x, y, river[::4]), 0.35, 1.0))
    lake = math.hypot((x - LAKE[0]) / LAKE[2], (y - LAKE[1]) / LAKE[3])
    return z + (1.35 - z) * (1 - ease(lake, 0.9, 1.1))


REGIONS = [  # middle, size, color
    ((10.6, -4.2), (4.6, 4.4), "#d98246"), ((0.2, 7.2), (3.1, 6.2), "#eef4fb"), ((-11.6, 5.6), (4.0, 5.0), "#6c7190"),
    ((11.4, 6.4), (4.4, 4.6), "#3d6a60"), ((5.7, 4.6), (2.6, 2.4), "#6f8a4a"), ((0.3, -3.6), (2.7, 2.2), "#dccb94"), ((5.5, -4.1), (2.9, 2.3), "#9a7752"),
]


def ground_color(x, y):
    night = ease(y, -1.6, 1.4)
    color = [a + (b - a) * night for a, b in zip(rgb("#62ab3c"), rgb("#3c8656"))]
    for (mx, my), (w, h), tint in REGIONS:
        far = math.hypot((x - mx) / w, (y - my) / h) + 0.06 * math.sin(3 * math.atan2(y - my, x - mx) + mx)
        k = 1 - ease(far, 0.88, 1.04)
        color = [a + (b - a) * k for a, b in zip(color, rgb(tint))]
    for mx, my, w, h, tint, dark in ((-6.6, -2.2, 2.6, 1.7, "#e8bf4a", "#bd8d2c"), (-6.8, -10.0, 2.3, 1.3, "#8a6038", "#5f3f24")):
        far = math.hypot((x - mx) / w, (y - my) / h)
        if far < 1:  # rows that bend with the hill
            color = rgb(tint) if math.sin((y + 0.16 * (x - mx) ** 2) * 15) > 0 else rgb(dark)
    return (*color[:3], 1.0)


materials = {}


def paint(color):
    if color not in materials:
        m = materials[color] = bpy.data.materials.new(color)
        m.use_nodes = True
        shader = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = 0.75
        if color == "ground":
            source = m.node_tree.nodes.new("ShaderNodeVertexColor")
            source.layer_name = "tint"
            m.node_tree.links.new(source.outputs["Color"], shader.inputs["Base Color"])
        else:
            shader.inputs["Base Color"].default_value = rgb(color)
    return materials[color]


site = (0.0, 0.0, 0.0)
turn = 0.0


def mesh(verts, faces, color, bevel=0.05, smooth=False, place=True):
    data = bpy.data.meshes.new("part")
    if place:
        c, s = math.cos(turn), math.sin(turn)
        verts = [(site[0] + v[0] * c - v[1] * s, site[1] + v[0] * s + v[1] * c, site[2] + v[2]) for v in verts]
    data.from_pydata(verts, [], faces)
    data.update()
    thing = bpy.data.objects.new("part", data)
    bpy.context.collection.objects.link(thing)
    data.materials.append(paint(color))
    if smooth:
        data.polygons.foreach_set("use_smooth", [True] * len(data.polygons))
    if bevel:
        soft = thing.modifiers.new("soft", "BEVEL")
        soft.width, soft.segments = bevel, 3
    return thing


def loft(x, y, z, low, top, h, color, bevel=0.06):
    """A block standing on x, y, z whose footprint `low` (width, depth) becomes `top` at height h."""
    ring = lambda size, at: [(x + sx * size[0] / 2, y + sy * size[1] / 2, at) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return mesh(ring(low, z) + ring(top, z + h), [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], color, bevel)


box = lambda x, y, z, w, d, h, color, bevel=0.05: loft(x, y, z, (w, d), (w, d), h, color, bevel)


def gable(x, y, z, w, d, h, color, bevel=0.06):
    """A roof whose triangle faces the camera."""
    v = [(x + a * w / 2, y + b * d / 2, z) for b in (-1, 1) for a in (-1, 1)] + [(x, y - d / 2, z + h), (x, y + d / 2, z + h)]
    return mesh(v, [(0, 1, 4), (3, 2, 5), (1, 3, 5, 4), (2, 0, 4, 5), (1, 0, 2, 3)], color, bevel)


def turned(x, y, z, profile, color, n=28, smooth=True):
    """A round shape: profile lists (radius, height)."""
    v = [(x + r * math.cos(math.tau * i / n), y + r * math.sin(math.tau * i / n), z + h) for r, h in profile for i in range(n)]
    f = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(len(profile) - 1) for i in range(n)]
    return mesh(v, [*f, tuple(range((len(profile) - 1) * n, len(profile) * n))], color, 0, smooth)


tube = lambda x, y, z, r, h, color: turned(x, y, z, [(r, 0), (r, h)], color)
spike = lambda x, y, z, r, h, color: turned(x, y, z, [(r, 0), (0.01, h)], color)
ball = lambda x, y, z, r, color, flat=1.0: turned(x, y, z, [(max(0.01, r * math.sin(math.pi * i / 10)), r * flat * (1 - math.cos(math.pi * i / 10))) for i in range(11)], color)


def cheese_shop():
    box(0, 0, 0, 2.7, 2.2, 1.35, "#f3e6c4")
    loft(0, 0, 1.35, (3.3, 2.8), (2.0, 1.2), 1.15, "#f4cf2c", 0.12)
    for x, y, z, r in ((-0.8, -1.05, 1.62, 0.2), (0.1, -0.95, 1.85, 0.26), (0.9, -1.1, 1.6, 0.16), (0.55, -0.72, 2.15, 0.15), (-0.45, -0.7, 2.2, 0.13)):
        ball(x, y, z - r / 2, r, "#c99312", 0.6)
    box(0.8, 0.35, 2.1, 0.4, 0.4, 0.95, "#a94f38")
    for i in range(8):
        loft(-1.05 + i * 0.3, -1.35, 0.98, (0.3, 0.7), (0.3, 0.3), 0.3, "#d63b34" if i % 2 == 0 else "#fff6e6", 0.02)
    box(-0.45, -1.12, 0.35, 1.2, 0.1, 0.55, "#ffe39a")
    box(0.85, -1.12, 0, 0.55, 0.1, 0.95, "#2f8d86")
    for side in (-1, 1):
        for i in range(5):
            box(side * (1.65 + i * 0.27), -0.4, 0, 0.16, 0.08, 0.55, "#ffffff", 0.02)


def barn():
    box(-0.35, 0, 0, 2.6, 2.6, 1.35, "#c23a2e")
    loft(-0.35, 0, 1.35, (3.0, 2.9), (1.9, 2.9), 0.75, "#6a4430")
    gable(-0.35, 0, 2.1, 1.9, 2.9, 0.55, "#6a4430")
    loft(-0.35, -1.32, 1.35, (2.5, 0.3), (1.6, 0.3), 0.7, "#c23a2e", 0.02)
    box(-0.35, -1.34, 0, 1.3, 0.1, 1.1, "#f6ead2")
    box(-0.35, -1.38, 0.08, 1.1, 0.1, 0.94, "#a52b23")
    box(-0.35, -1.5, 1.5, 0.6, 0.1, 0.42, "#f0c04a")
    tube(1.65, 0.3, 0, 0.55, 2.5, "#cfd5dd")
    ball(1.65, 0.3, 1.95, 0.56, "#c23a2e")
    for x in (-2.35, -1.95):
        box(x, -1.2, 0, 0.55, 0.4, 0.4, "#e8bd45")
    for x in (1.1, 1.5, 1.95):
        ball(x, -1.3, 0, 0.2, "#ee7d22", 0.8)


def temple():
    box(0, 0, 0, 3.5, 2.7, 0.3, "#b9b7ac")
    box(0, 0, 0.3, 2.5, 1.8, 0.95, "#f1e6cc")
    for x in (-1.2, -0.45, 0.45, 1.2):
        tube(x, -0.98, 0.3, 0.09, 0.95, "#c83c2c")
    box(0, -0.93, 0.3, 0.7, 0.1, 0.8, "#6b3a22")
    loft(0, 0, 1.25, (3.6, 2.9), (1.8, 1.3), 0.6, "#23807f", 0.1)
    box(0, 0, 1.85, 1.6, 1.15, 0.6, "#f1e6cc")
    loft(0, 0, 2.45, (2.6, 2.1), (0.9, 0.4), 0.65, "#23807f", 0.1)
    ball(0, 0, 3.1, 0.15, "#f0bd38")
    for x in (2.2, 2.95):
        tube(x, -1.0, 0, 0.08, 1.15, "#d8452f")
    box(2.58, -1.0, 1.1, 1.3, 0.2, 0.14, "#d8452f")
    box(2.58, -1.0, 0.82, 0.95, 0.12, 0.1, "#d8452f")


def building_site():
    box(-0.1, 0, 0, 3.0, 2.3, 0.18, "#a9adb2")
    for x in (-1.4, -0.45, 0.5, 1.2):
        for y in (-0.95, 0.95):
            box(x, y, 0.18, 0.2, 0.2, 1.9, "#c2c6ca")
    box(-0.1, 0, 1.05, 2.9, 2.2, 0.16, "#d2d5d8")
    box(-0.1, 0, 2.0, 2.9, 2.2, 0.16, "#d2d5d8")
    box(-0.9, -0.9, 0.18, 0.8, 0.15, 0.8, "#b5553a")
    box(0.0, 0.6, 1.2, 1.0, 0.2, 0.55, "#b5553a")
    box(1.95, 0.5, 0, 0.34, 0.34, 4.0, "#f2b526")
    box(0.7, 0.5, 4.0, 4.4, 0.26, 0.26, "#f2b526")
    box(2.75, 0.5, 3.75, 0.5, 0.45, 0.55, "#7d8288")
    box(1.95, 0.3, 3.4, 0.5, 0.5, 0.5, "#f2b526")
    box(-0.9, 0.5, 2.75, 0.03, 0.03, 1.3, "#30343a", 0)
    box(-0.9, 0.5, 2.55, 0.7, 0.35, 0.2, "#b5743c")
    ball(-2.2, -0.8, -0.1, 0.55, "#d9be82", 0.7)
    for x, y in ((-1.95, -1.55), (1.7, -1.45)):
        spike(x, y, 0, 0.17, 0.42, "#f2682a")


def diner():
    box(0, 0, 0, 3.3, 1.8, 1.25, "#d5dce4", 0.25)
    box(0, 0, 0.3, 3.36, 1.86, 0.16, "#d8483f", 0.06)
    box(0, 0, 1.2, 3.6, 2.1, 0.22, "#35b3ab", 0.1)
    turned(-0.2, 0, 1.42, [(0.75, 0), (1.05, 0.35), (1.1, 0.42), (0.85, 0.68), (0.4, 0.82), (0.01, 0.86)], "#dc9a45")
    box(0, -0.93, 0, 0.6, 0.1, 1.0, "#35b3ab")
    for x in (-1.2, -0.65, 0.65, 1.2):
        box(x, -0.92, 0.55, 0.42, 0.08, 0.48, "#ffe9a0")
    tube(2.15, 0.4, 0, 0.07, 2.5, "#7d8794")
    box(2.05, 0.35, 2.3, 1.3, 0.2, 0.7, "#d63b46", 0.1)


def manor():
    box(0, 0.1, 0, 2.6, 1.8, 1.5, "#6d6488")
    loft(0, 0.1, 1.5, (2.9, 2.1), (2.1, 0.5), 0.75, "#3d3760")
    for x in (-1.45, 1.45):
        tube(x, -0.4, 0, 0.5, 2.2, "#7a7097")
        spike(x, -0.4, 2.2, 0.68, 1.35, "#3d3760")
    box(0, -0.75, 0, 1.1, 0.9, 2.0, "#7d749b")
    gable(0, -0.75, 2.0, 1.35, 1.1, 0.75, "#3d3760")
    box(0, -1.22, 0, 0.42, 0.08, 0.75, "#4b2a2a")
    for x, z in ((-0.3, 1.2), (0.3, 1.2), (-0.85, 0.7), (0.85, 0.7), (-1.45, 1.35), (1.45, 1.35)):
        box(x, -1.22 if abs(x) < 0.5 else (-0.82 if abs(x) < 1 else -0.88), z, 0.24, 0.08, 0.42, "#ffd766")
    for i in range(6):
        for side in (-1, 1):
            box(side * (0.8 + i * 0.3), -1.5, 0, 0.06, 0.06, 0.5, "#5b5f8a", 0)


def theater():
    box(0, 0.2, 0, 3.1, 2.0, 1.9, "#ecd19a")
    gable(0, 0.2, 1.95, 3.4, 2.3, 0.85, "#f3dfb2")
    box(0, 0.2, 1.8, 3.4, 2.3, 0.18, "#cf2c3c")
    box(0, -0.83, 0.25, 1.9, 0.1, 1.35, "#3a1a2c")
    for side in (-1, 1):
        box(side * 0.72, -0.9, 0.25, 0.45, 0.16, 1.35, "#cf2c3c")
        for x in (1.15, 1.42):
            tube(side * x, -0.95, 0, 0.1, 1.8, "#fbeed0")
    box(0, -0.95, 1.4, 1.9, 0.16, 0.28, "#cf2c3c")
    box(0, -1.1, 0, 1.9, 0.7, 0.25, "#a5713c")
    box(0, -1.6, 0, 0.7, 0.5, 0.1, "#cf2c3c")


def lodge():
    gable(0, 0.1, 0, 3.0, 2.2, 2.6, "#a96b38")
    for side in (-1, 1):
        v = [(side * a, y, z) for y in (-1.25, 1.45) for a, z in ((1.95, -0.05), (0.0, 3.25), (0.0, 2.75), (1.55, -0.05))]
        f = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        mesh(v, f if side < 0 else [tuple(reversed(q)) for q in f], "#f4f8ff", 0.08)
    box(0.75, 0.6, 1.4, 0.4, 0.4, 1.7, "#8d8f98")
    box(0, -1.04, 0, 0.5, 0.1, 0.85, "#6a3b22")
    for x in (-0.75, 0.75):
        box(x, -1.04, 0.35, 0.4, 0.1, 0.38, "#ffd766")
    box(0, -1.15, 1.1, 1.4, 0.35, 0.1, "#7a4a24")
    box(0, -1.04, 1.25, 0.6, 0.1, 0.6, "#ffd766")
    ball(2.3, -1.0, 0, 0.27, "#ffffff")
    ball(2.3, -1.0, 0.42, 0.2, "#ffffff")


def harbor():
    box(0.1, 0.9, -0.05, 5.0, 2.0, 0.16, "#8b6b4b")
    box(0.9, 4.2, -0.05, 0.9, 5.4, 0.16, "#8b6b4b")
    for i in range(5):
        r = [0.62, 0.56, 0.5, 0.45, 0.4, 0.36]
        turned(-1.7, 0.2, i * 0.6, [(r[i], 0), (r[i + 1], 0.6)], "#d63b34" if i % 2 else "#f8f2e6")
    tube(-1.7, 0.2, 3.0, 0.52, 0.1, "#3a4456")
    tube(-1.7, 0.2, 3.1, 0.27, 0.42, "#ffe58a")
    spike(-1.7, 0.2, 3.5, 0.45, 0.4, "#d23a36")
    box(0.6, 0, 0, 2.1, 1.8, 1.2, "#3f86a3")
    gable(0.6, 0, 1.2, 2.5, 2.1, 0.85, "#5b473c")
    gable(0.6, -0.12, 1.2, 1.9, 1.75, 0.65, "#3f86a3", 0.02)
    box(0.6, -0.92, 0, 1.0, 0.1, 0.95, "#22303c")
    for x, y in ((2.1, -0.7), (1.75, -1.15), (0.45, -1.1)):
        box(x, y, 0, 0.5, 0.4, 0.38, "#c08a4c")


def agency():
    for side, wall, roof in ((-1, "#8a5a4c", "#4d5a8c"), (1, "#b99a55", "#6b4a78")):
        box(side * 1.75, 0.25, 0, 1.4, 1.7, 1.45, wall)
        loft(side * 1.75, 0.25, 1.45, (1.65, 2.0), (1.0, 0.9), 0.6, roof)
        for dx in (-0.32, 0.32):
            box(side * 1.75 + dx, -0.62, 0.8, 0.3, 0.08, 0.36, "#ffd766")
    box(0, 0, 0, 2.0, 2.0, 1.85, "#cb633d")
    loft(0, 0, 1.85, (2.4, 2.4), (1.5, 1.1), 0.75, "#ee9730", 0.1)
    for side in (-1, 1):
        loft(side * 0.72, 0.1, 2.35, (0.75, 0.45), (0.05, 0.05), 1.05, "#ee9730", 0.05)
        loft(side * 0.72, -0.1, 2.42, (0.42, 0.2), (0.03, 0.03), 0.75, "#f9cfa4", 0.02)
    ring = [(0.36 * math.cos(math.tau * i / 28), 0.36 * math.sin(math.tau * i / 28)) for i in range(28)]
    mesh([(x, y, 1.4 + z) for y in (-1.0, -1.12) for x, z in ring], [tuple(range(28, 56)), *((i, (i + 1) % 28, 28 + (i + 1) % 28, 28 + i) for i in range(28))], "#f5c83c", 0)
    box(0, -1.03, 0, 0.5, 0.1, 0.9, "#2f7a6b")
    for x in (-0.66, 0.66):
        box(x, -1.03, 0.4, 0.45, 0.08, 0.5, "#ffd766")


def round_tree(s):
    tube(0, 0, 0, 0.1 * s, 0.5 * s, "#6b4a2b")
    ball(0, 0, 0.35 * s, 0.52 * s, "#4f9a35", 0.9)


def fir(s, snowy=False):
    tube(0, 0, 0, 0.08 * s, 0.4 * s, "#5a3f28")
    for r, z, h in ((0.5, 0.25, 0.7), (0.4, 0.65, 0.6), (0.28, 1.0, 0.6)):
        spike(0, 0, z * s, r * s, h * s, "#dfeaf6" if snowy else "#2f7050")


def mountain(s):
    turned(0, 0, -0.2, [(1.4 * s, 0), (0.95 * s, 0.7 * s), (0.55 * s, 1.35 * s)], "#7d828e", 9, False)
    turned(0, 0, -0.2, [(0.6 * s, 1.27 * s), (0.3 * s, 1.75 * s), (0.02, 2.1 * s)], "#ffffff", 9, False)


def ribbon(line, width, color, lift):
    v = []
    for i, (x, y) in enumerate(line):
        (ax, ay), (bx, by) = line[max(0, i - 1)], line[min(len(line) - 1, i + 1)]
        n = math.hypot(bx - ax, by - ay) or 1
        for side in (-1, -0.5, 0, 0.5, 1):
            px, py = x - (by - ay) / n * side * width / 2, y + (bx - ax) / n * side * width / 2
            v.append((px, py, (height(px, py) if lift > 0 else height(x, y)) + abs(lift)))
    mesh(v, [(i * 5 + k, i * 5 + k + 1, i * 5 + k + 6, i * 5 + k + 5) for i in range(len(line) - 1) for k in range(4)], color, 0, True, False)


def build():
    global site, turn
    # Land
    step, x0, x1, y0, y1 = 0.075, -21, 21, -13, 21
    nx, ny = int((x1 - x0) / step), int((y1 - y0) / step * 0.9)
    xs, ys = [x0 + (x1 - x0) * i / nx for i in range(nx + 1)], [y0 + (y1 - y0) * j / ny for j in range(ny + 1)]
    coarse = {}  # heights are smooth, so every fourth point is enough
    hx, hy = xs[::4], ys[::4]
    grid = [[height(x, y) for x in hx] for y in hy]

    def quick(i, j):
        a, b = min(i // 4, len(hx) - 2), min(j // 4, len(hy) - 2)
        u, v = i / 4 - a, j / 4 - b
        return (grid[b][a] * (1 - u) + grid[b][a + 1] * u) * (1 - v) + (grid[b + 1][a] * (1 - u) + grid[b + 1][a + 1] * u) * v

    land = mesh([(x, y, quick(i, j)) for j, y in enumerate(ys) for i, x in enumerate(xs)],
                [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)], "ground", 0, True, False)
    tint = land.data.color_attributes.new("tint", "FLOAT_COLOR", "POINT")
    tint.data.foreach_set("color", [c for y in ys for x in xs for c in ground_color(x, y)])

    ribbon(road, 1.05, "#c9a26a", 0.05)
    for x, y in STOPS:
        site = (x, y, height(x, y))
        turned(0, 0, 0, [(0.85, 0.07), (0.8, 0.09)], "#d8b67e")
    ribbon(river, 0.95, "#3d9ccb", -0.2)
    site = (LAKE[0], LAKE[1], 1.42)
    v = [(LAKE[2] * 1.02 * math.cos(math.tau * i / 48), LAKE[3] * 1.02 * math.sin(math.tau * i / 48), 0) for i in range(48)]
    mesh(v, [tuple(range(48))], "#2f86b8", 0)
    # Bridges: planks on an arch
    for bx, by, fall, i in ((*bridge, i) for bridge in BRIDGES for i in range(11)):
        t = i / 10 - 0.5
        site = (bx + t * 1.9, by + t * fall, 0.12 + 0.34 * math.cos(t * math.pi) + height(bx + 1.2, by + 0.1))
        box(0, 0, 0, 0.17, 1.35, 0.1, "#a8733f", 0.02)
        for y in (-0.62, 0.62):
            box(0, y, 0.1, 0.19, 0.1, 0.24, "#7d5329", 0.02)

    for (x, y), place in zip(STOPS, (cheese_shop, barn, temple, building_site, diner, manor, theater, lodge, harbor, agency)):
        site, turn = (x, y + BEHIND, height(x, y + BEHIND)), TURN
        place()
    turn = 0.0

    roll = random.Random(7)
    for x, y, s in ((2.6, -0.3, 0.62), (-2.0, 8.6, 1.3), (2.2, 9.4, 1.6), (0.2, 11.5, 1.8)):
        site = (x, y, height(x, y))
        mountain(s)
    taken = []
    for _ in range(900):
        x, y = roll.uniform(-17, 17), roll.uniform(-11, 14)
        # A tree also hides what lies behind it on the picture.
        if min(near(x, y + back, road[::3]) for back in (0, 1.1, 2.0)) < 1.3 or near(x, y, river[::3]) < 0.95 or math.hypot((x - LAKE[0]) / LAKE[2], (y - LAKE[1]) / LAKE[3]) < 1.2:
            continue
        if any(abs(x - a) < 2.9 and -0.2 < y - b < 4.4 for a, b in STOPS) or any(math.hypot(x - a, y - b) < 1.15 for a, b in taken):
            continue
        if x < -8.4 and y > 1.5 or math.hypot((x + 6.6) / 2.9, (y + 2.2) / 2.0) < 1 or math.hypot((x + 6.8) / 2.6, (y + 10) / 1.6) < 1 or x > 7 and -7.5 < y < -1.5:
            continue
        if len(taken) >= 95:
            break
        taken.append((x, y))
        site = (x, y, height(x, y))
        s = roll.uniform(0.8, 1.25)
        round_tree(s) if y < -1.8 else fir(s, abs(x) < 3 and y > 3)
    for x, y in ((8.0, -4.7), (12.4, -7.4), (8.2, -8.4), (11.0, -9.0), (12.2, -2.2)):
        site = (x, y, height(x, y))
        tube(0, 0, 0, 0.16, 1.0, "#4c9a45")
        tube(0.32, 0, 0.45, 0.1, 0.45, "#4c9a45")

    # Light from the top left, as in the sprites
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.4, 0.25
    sun.rotation_euler = Vector((0.75, -0.55, -1.1)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(sun)
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    sky = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    sky.inputs[0].default_value, sky.inputs[1].default_value = (0.62, 0.72, 0.9, 1), 0.75
    scene = bpy.context.scene
    scene.world = world

    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.lens, camera.data.clip_end = LENS, 300
    tilt, target = math.radians(ELEVATION), Vector((0.8, 0.5, 0.9))
    distance = 30.5 * LENS / 36
    camera.location = target + distance * Vector((0, -math.cos(tilt), math.sin(tilt)))
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = WIDTH, HEIGHT, 100
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = ARGS[0]
    bpy.ops.render.render(write_still=True)
    # Where the stops and the middle of the road are on the picture, from 0 to 1, for the medallions and the van.
    def deck(x, y):
        """Height a wheel stands on: the ground, or the arch of a bridge."""
        for bx, by, _ in BRIDGES:
            if abs(x - bx) < 1.05 and abs(y - by) < 1:
                return 0.2 + 0.3 * math.cos((x - bx) / 1.9 * math.pi) + height(bx + 1.2, by + 0.1)
        return height(x, y) + 0.09

    def land(x, y):
        """Height of the road as if the bridges were flat."""
        for bx, by, _ in BRIDGES:
            if abs(x - bx) < 1.6 and abs(y - by) < 1:
                return height(bx + 1.6, by + 0.1) * (0.5 + (x - bx) / 3.2) + height(bx - 1.6, by + 0.1) * (0.5 - (x - bx) / 3.2)
        return height(x, y)

    def seen(points):
        spots = [world_to_camera_view(scene, camera, Vector((x, y, deck(x, y)))) for x, y in points]
        return [[round(s.x, 4), round(1 - s.y, 4)] for s in spots]

    with open(ARGS[0].rsplit(".", 1)[0] + ".json", "w") as file:
        # `headings` tells which picture of the van runs along the road at each of its points: 0 to the right, 90 away
        # from us. The van is painted without perspective, so this is measured on the picture. Bridges count as flat,
        # since a road that climbs one would look like one that turns away.
        points = road[::8] + road[-1:]
        places = [*range(0, len(road), 8), len(road) - 1]
        headings = []
        for i in places:
            a, b = (world_to_camera_view(scene, camera, Vector((*road[j], land(*road[j])))) for j in (max(i - 7, 0), min(i + 7, len(road) - 1)))
            headings.append(round(math.degrees(math.atan2((b.y - a.y) * HEIGHT / math.sin(tilt), (b.x - a.x) * WIDTH)) % 360, 1))
        json.dump({"stops": seen(STOPS), "road": seen(points), "headings": [h - 360 if h > 270 else h for h in headings]}, file)


bpy.ops.wm.read_factory_settings(use_empty=True)
build()
