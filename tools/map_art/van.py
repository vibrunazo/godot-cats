"""The agency's van as a 3D model, seen by the camera of the level map.

    blender -b --factory-startup -P tools/map_art/van.py -- <folder> guide|parts|shadow [heading ...]

`guide` renders pictures for an image model to paint over: full_<heading>.png is the whole van, bare_<heading>.png the body
without tail, ears and wheels. `parts` renders what cuts the painting apart: every part alone, a map of which part is seen
where, and the shadow, which `shadow` renders on its own. `van_sheet.py` puts all of it together. Headings are in degrees: 0 drives right, 90 away from the
camera, 180 left, 270 toward it. Units are meters, the van drives along x and stands on z = 0. The light is the one of blockout.py, so the
van matches the painted map.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
# Blender would take a relative folder as one on its own drive.
OUT, MODE, HEADINGS = os.path.abspath(ARGS[0]), ARGS[1], [int(a) for a in ARGS[2:]] or list(range(-15, 331, 15))
ELEVATION, SIZE, FRAME = 35, 520, 5.2  # degrees above the horizon, pixels, meters across the picture
# What van_sheet.py cuts out, and the color of each part in the map of parts
PARTS = {"body": (1, 0, 0), "inside": (0, 0, 0), "wheels": (0, 1, 0), "tail": (0, 0, 1), "ear_left": (1, 1, 0), "ear_right": (0, 1, 1)}

ORANGE, CREAM, STRIPE, GLASS, TIRE, CHROME, PINK, DARK = "#ee7a10", "#f6e3bd", "#a84a08", "#23384a", "#26262b", "#d9dde2", "#f29a9a", "#3a2618"
WHEEL, AXLES, SIDE = 0.4, (-0.98, 1.02), 0.92  # radius, places along the van, half the width of the body
PROFILE = [(-1.68, 0.36), (-1.74, 1.0), (-1.62, 2.02), (-1.3, 2.2), (0.55, 2.2), (0.82, 2.06), (1.22, 1.34), (1.62, 1.2), (1.8, 0.95), (1.8, 0.36)]


def rgb(text):
    return tuple((int(text[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)) + (1.0,)


materials = {}


def paint(color, rough=0.32, coat=0.6, metal=0.0, glow=0.0):
    key = (color, rough, coat, metal, glow)
    if key not in materials:
        m = materials[key] = bpy.data.materials.new(color)
        shader = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        for name, value in (("Base Color", rgb(color)), ("Roughness", rough), ("Coat Weight", coat), ("Metallic", metal), ("Emission Color", rgb(color)), ("Emission Strength", glow)):
            shader.inputs[name].default_value = value
    return materials[key]


van, part = None, "body"  # the empty that turns everything, and the part that new things belong to


def link(data, name, look, smooth=True):
    thing = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(thing)
    thing.parent = van
    thing["part"] = part
    if look:
        data.materials.append(look)
    if smooth:
        data.polygons.foreach_set("use_smooth", [True] * len(data.polygons))
    return thing


def solid(points, axis, low, high):
    """A prism: the outline `points` pulled along an axis. Outlines are (x, z) along y, (y, z) along x and (x, y) along z."""
    at = {"y": lambda a, b, c: (a, c, b), "x": lambda a, b, c: (c, a, b), "z": lambda a, b, c: (a, b, c)}[axis]
    n, data = len(points), bpy.data.meshes.new("solid")
    data.from_pydata([at(a, b, c) for c in (low, high) for a, b in points], [], [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)])
    b = bmesh.new()
    b.from_mesh(data)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(data)
    b.free()
    return data


def rounded(points, radius, steps=8):
    """The outline with its corners cut round."""
    out = []
    for i, p in enumerate(points):
        p, a, b = Vector(p), Vector(points[i - 1]), Vector(points[(i + 1) % len(points)])
        r = min(radius, (a - p).length * 0.48, (b - p).length * 0.48)
        s, e = p + (a - p).normalized() * r, p + (b - p).normalized() * r
        out += [tuple((1 - t) ** 2 * s + 2 * t * (1 - t) * p + t * t * e) for t in (k / steps for k in range(steps + 1))]
    return out


def oval(x, y, rx, ry, steps=36, turn=0.0):
    c, s = math.cos(turn), math.sin(turn)
    return [(x + rx * math.cos(a) * c - ry * math.sin(a) * s, y + rx * math.cos(a) * s + ry * math.sin(a) * c) for a in (2 * math.pi * k / steps for k in range(steps))]


def frozen(thing):
    """The mesh of a thing with its modifiers applied."""
    data = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(thing)
    return data


def modifier(thing, kind, **values):
    m = thing.modifiers.new(kind, kind)
    for key, value in values.items():
        setattr(m, key, value)
    return m


def shell(grow=0.0):
    """The body without openings, a little larger for things that lie on it. Its sides lean in towards the roof."""
    thing = link(solid(rounded(PROFILE, 0.3), "y", -SIDE, SIDE), "shell", None)
    for v in thing.data.vertices:
        v.co.y *= 1 - 0.1 * max(0.0, v.co.z - 0.9)
    modifier(thing, "BEVEL", width=0.24, segments=8, limit_method="ANGLE", angle_limit=math.radians(50))
    if grow:
        data = frozen(thing)
        thing = link(data, "shell", None)
        for v, normal in [(v, v.normal.copy()) for v in data.vertices]:
            v.co += normal * grow
    return thing


def decal(outline, axis, low, high, grow, look, name="decal"):
    """Lies on the body like paint or glass, wherever the outline pulled along the axis meets it."""
    thing = shell(grow)
    knife = link(solid(outline, axis, low, high), "knife", None)
    modifier(thing, "BOOLEAN", object=knife, operation="INTERSECT", solver="EXACT")
    data = frozen(thing)
    bpy.data.objects.remove(knife)
    data.materials.clear()
    return link(data, name, look)


def tube(points, radii, look, name, steps=14):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution, curve.use_fill_caps = "3D", 1.0, 5, True
    line = curve.splines.new("NURBS")
    line.points.add(len(points) - 1)
    line.use_endpoint_u, line.order_u, line.resolution_u = True, 3, steps
    for p, at, r in zip(line.points, points, radii):
        p.co, p.radius = (*at, 1), r
    thing = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(thing)
    thing.parent = van
    thing["part"] = part
    curve.materials.append(look)
    return thing


def ball(at, size, look, name):
    b = bmesh.new()
    bmesh.ops.create_uvsphere(b, u_segments=32, v_segments=20, radius=1)
    data = bpy.data.meshes.new(name)
    b.to_mesh(data)
    b.free()
    thing = link(data, name, look)
    thing.location, thing.scale = at, size
    return thing


def soft(data, name, look, width, segments=4):
    thing = link(data, name, look)
    modifier(thing, "BEVEL", width=width, segments=segments, limit_method="ANGLE", angle_limit=math.radians(40))
    return thing


def body():
    thing = shell()
    for x in AXLES:
        knife = link(solid(oval(x, WHEEL, WHEEL + 0.1, WHEEL + 0.1, 48), "y", -2, 2), "arch", None)
        modifier(thing, "BOOLEAN", object=knife, solver="EXACT")
        knife.hide_render = True
    data = frozen(thing)
    b = bmesh.new()
    b.from_mesh(data)
    bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, 0, 1.12), plane_no=(0, 0, 1))
    data.materials.clear()
    for look in (paint(ORANGE), paint(CREAM), paint("#1b1613", 0.9, 0)):
        data.materials.append(look)
    for face in b.faces:
        middle = face.calc_center_median()
        in_arch = min(abs(math.hypot(middle.x - x, middle.z - WHEEL) - WHEEL - 0.1) for x in AXLES) < 0.015 and abs(face.normal.y) < 0.1
        face.material_index = 2 if in_arch else 1 if middle.z < 1.12 else 0
    b.to_mesh(data)
    b.free()
    link(data, "body", None)
    glass, trim, stripe = paint(GLASS, 0.08, 1.0), paint(CHROME, 0.25, 0.4, 0.7), paint(STRIPE)
    decal([(-3, 1.08), (3, 1.08), (3, 1.17), (-3, 1.17)], "y", -2, 2, 0.02, trim, "waistline")
    # Cab window on both sides, windshield and back windows, each in a frame.
    for grow, wider, look in ((0.012, 0.06, paint(DARK, 0.6, 0.0)), (0.022, 0.0, glass)):
        w = wider
        decal(rounded([(-0.02 - w, 1.3 - w), (-0.02 - w, 1.92 + w), (0.52 + w * 0.6, 1.92 + w), (0.94 + w * 1.5, 1.3 - w)], 0.12), "y", -2, 2, grow, look, "side_window")
        decal(rounded([(-0.68 - w, 1.4 - w), (-0.6 - w, 1.98 + w), (0.6 + w, 1.98 + w), (0.68 + w, 1.4 - w)], 0.14), "x", 0.4, 2.5, grow, look, "windshield")
        for y in (-0.36, 0.36):
            decal(rounded([(y - 0.27 - w, 1.34 - w), (y - 0.27 - w, 1.84 + w), (y + 0.27 + w, 1.84 + w), (y + 0.27 + w, 1.34 - w)], 0.1), "x", -2.5, -1.2, grow, look, "back_window")
    # A tabby's stripes over the roof
    for x, reach in ((-1.18, 0.62), (-0.8, 0.74), (-0.42, 0.62)):
        for side in (-1, 1):
            decal([(x - 0.085, side * 1.5), (x + 0.085, side * 1.5), (x + 0.07, side * 0.45), (x, side * (0.8 - reach)), (x - 0.07, side * 0.45)], "z", 1.72, 3, 0.012, stripe, "stripe")
    # The agency's paw on both sides
    badge, paw = paint(CREAM, 0.4, 0.4), paint(DARK, 0.4, 0.4)
    decal(oval(-0.86, 1.36, 0.42, 0.42), "y", -2, 2, 0.03, badge, "badge")
    decal(oval(-0.86, 1.25, 0.19, 0.155), "y", -2, 2, 0.045, paw, "paw")
    for x, z, turn in ((-0.265, 0.13, 0.5), (-0.1, 0.25, 0.15), (0.1, 0.25, -0.15), (0.265, 0.13, -0.5)):
        decal(oval(-0.86 + x, 1.27 + z, 0.068, 0.098, 24, turn), "y", -2, 2, 0.045, paw, "paw")
    # Door gap and handles
    decal([(-0.2, 0.5), (-0.17, 0.5), (-0.17, 2.0), (-0.2, 2.0)], "y", -2, 2, 0.008, paint(STRIPE, 0.6, 0), "gap")
    decal([(-0.012, 0.5), (0.012, 0.5), (0.012, 2.05), (-0.012, 2.05)], "x", -2.5, -1.2, 0.008, paint(STRIPE, 0.6, 0), "gap")
    for side in (-1, 1):
        soft(solid(rounded([(0.02, 0.96), (0.24, 0.96), (0.24, 1.02), (0.02, 1.02)], 0.03), "y", side * SIDE - 0.03, side * SIDE + 0.03), "handle", trim, 0.02)
    # Bumpers, and the face of the van: eyes, nose and whiskers
    for x, out in ((1.78, 1), (-1.7, -1)):
        soft(solid(rounded([(x, -0.93), (x + out * 0.16, -0.8), (x + out * 0.16, 0.8), (x, 0.93), (x - out * 0.1, 0.93), (x - out * 0.1, -0.93)], 0.1), "z", 0.36, 0.56), "bumper", trim, 0.05)
    for side in (-1, 1):
        ball((1.74, side * 0.55, 0.9), (0.09, 0.24, 0.24), trim, "lamp_ring")
        ball((1.79, side * 0.55, 0.9), (0.09, 0.19, 0.19), paint("#fff3b8", 0.1, 1.0, 0.0, 0.9), "lamp")
        ball((-1.72, side * 0.7, 0.86), (0.06, 0.1, 0.17), paint("#d92f24", 0.15, 1.0, 0.0, 0.25), "back_light")
        for up, reach in ((0.1, 0.42), (0.0, 0.48), (-0.1, 0.42)):
            tube([(1.8, side * 0.26, 0.72 + up * 0.4), (1.98, side * (0.26 + reach * 0.6), 0.72 + up * 1.1), (1.94, side * (0.3 + reach * 1.5), 0.7 + up * 2.2)], [0.022, 0.02, 0.01], paint(DARK, 0.5, 0), "whisker")
    ball((1.82, 0, 0.84), (0.07, 0.12, 0.085), paint(PINK, 0.25, 0.8), "nose")
    # Floor, so nobody looks through the wheel arches
    global part
    part = "inside"
    soft(solid([(-1.55, 0.3), (1.62, 0.3), (1.62, 0.95), (-1.55, 0.95)], "y", -0.62, 0.62), "floor", paint("#1b1613", 0.9, 0), 0.03)


def ears():
    """Round cones with a pink front, so they look like ears from every side."""
    global part
    for side in (-1, 1):
        part = "ear_left" if side > 0 else "ear_right"
        for grow, look, ahead in ((1.0, paint(ORANGE), 0.0), (0.72, paint(PINK, 0.5, 0.1), 0.1)):
            b = bmesh.new()
            bmesh.ops.create_cone(b, cap_ends=True, segments=40, radius1=0.3 * grow, radius2=0.035, depth=0.62 * grow)
            data = bpy.data.meshes.new("ear")
            b.to_mesh(data)
            b.free()
            ear = soft(data, "ear", look, 0.05 * grow)
            ear.scale = (0.62, 1.0, 1.0)
            ear.location = (0.22 + ahead, side * (0.52 + ahead * 0.18), 2.12 + 0.31 * grow)
            ear.rotation_euler = (-side * 0.16, -0.1, side * 0.45)


def tail():
    global part
    part = "tail"
    path = [(-1.66, 0, 0.98), (-2.0, 0, 0.92), (-2.32, 0, 1.12), (-2.36, 0, 1.6), (-2.2, 0, 2.0), (-2.36, 0, 2.34)]
    tube(path, [0.1, 0.12, 0.13, 0.135, 0.14, 0.11], paint(ORANGE), "tail")
    ball((-2.36, 0, 2.34), (0.135, 0.135, 0.16), paint(CREAM), "tail_tip")


def wheels():
    """Five big holes in the hubcaps, so the game can show them spinning."""
    global part
    part = "wheels"
    for x in AXLES:
        for side in (-1, 1):
            y = side * (SIDE - 0.16)
            tire = soft(solid(oval(0, 0, WHEEL, WHEEL, 48), "y", -0.15, 0.15), "wheel", paint(TIRE, 0.75, 0), 0.06)
            cap = soft(solid(oval(0, 0, 0.25, 0.25, 40), "y", -0.17, 0.17), "wheel", paint(CREAM), 0.03)
            hub = ball((0, 0, 0), (0.07, 0.19, 0.07), paint(CHROME, 0.2, 0.4, 0.8), "wheel")
            for piece in (tire, cap, hub):
                piece.location = (x, y, WHEEL)
            for k in range(5):
                a = 2 * math.pi * k / 5
                hole = soft(solid(oval(0.155 * math.cos(a), 0.155 * math.sin(a), 0.052, 0.052, 20), "y", -0.176, 0.176), "wheel", paint(DARK, 0.6, 0), 0.005)
                hole.location = (x, y, WHEEL)


def light():
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 2.9, 0.25
    sun.rotation_euler = Vector((0.75, -0.55, -1.1)).to_track_quat("-Z", "Y").to_euler()
    # The map's sun stands behind the van, so a soft light keeps the side the player sees from going dark.
    front = bpy.data.objects.new("front", bpy.data.lights.new("front", "SUN"))
    front.data.energy, front.data.angle = 1.25, 1.2
    front.rotation_euler = Vector((0.45, 0.9, -0.75)).to_track_quat("-Z", "Y").to_euler()
    for lamp in (sun, front):
        bpy.context.collection.objects.link(lamp)
    world = bpy.data.worlds.new("sky")
    sky = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    sky.inputs[0].default_value, sky.inputs[1].default_value = (0.66, 0.75, 0.9, 1), 0.7
    bpy.context.scene.world = world


def ground():
    """Catches the shadow. Its sun stands higher than the map's, so the shadow stays close to the van."""
    data = bpy.data.meshes.new("ground")
    data.from_pydata([(-9, -9, 0), (9, -9, 0), (9, 9, 0), (-9, 9, 0)], [], [(0, 1, 2, 3)])
    thing = bpy.data.objects.new("ground", data)
    thing.is_shadow_catcher = True
    bpy.context.collection.objects.link(thing)
    bpy.data.objects["front"].hide_render = True
    bpy.data.objects["sun"].rotation_euler = Vector((0.42, -0.3, -1.1)).to_track_quat("-Z", "Y").to_euler()
    return thing


def flat(color):
    """Shines in one color, whatever the light."""
    m = bpy.data.materials.new("flat")
    nodes = m.node_tree.nodes
    glow = nodes.new("ShaderNodeEmission")
    glow.inputs["Color"].default_value = (*color, 1)
    m.node_tree.links.new(glow.outputs[0], next(n for n in nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
    return m


def camera():
    scene = bpy.context.scene
    eye = scene.camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    eye.data.type, eye.data.ortho_scale = "ORTHO", FRAME
    tilt, target = math.radians(ELEVATION), Vector((0, 0, 0.95))
    eye.location = target + 20 * Vector((0, -math.cos(tilt), math.sin(tilt)))
    eye.rotation_euler = (target - eye.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(eye)
    scene.render.engine = "CYCLES"
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.view_settings.view_transform = "Standard"


def shoot(name, shown, samples, denoise=True):
    """Renders only the parts in `shown`, once for each heading."""
    scene = bpy.context.scene
    scene.cycles.samples, scene.cycles.use_denoising = samples, denoise
    for thing in van.children:
        thing.hide_render = thing["part"] not in shown
    for heading in HEADINGS:
        van.rotation_euler = (0, 0, math.radians(heading))
        scene.render.filepath = f"{OUT}/{name}_{heading:03d}.png"
        bpy.ops.render.render(write_still=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
van = bpy.data.objects.new("van", None)
bpy.context.collection.objects.link(van)
body()
ears()
tail()
wheels()
for leftover in [thing for thing in van.children if thing.name.startswith(("arch", "knife"))]:
    bpy.data.objects.remove(leftover)
light()
camera()
if MODE == "guide":
    shoot("full", PARTS, 32)
    shoot("bare", ("body", "inside"), 32)
else:
    floor = ground()
    for thing in van.children:
        thing.visible_camera = False
    shoot("shadow", [name for name in PARTS if name != "tail"], 32)  # the tail wags, and the shadow stays as it is
    if MODE == "shadow":
        sys.exit()
    floor.hide_render = True
    looks = {name: flat(color) for name, color in PARTS.items()}
    for thing in van.children:
        thing.visible_camera = True
        slots = thing.data.materials
        for i in range(len(slots)):
            slots[i] = looks["inside" if thing.name == "body" and i == 2 else thing["part"]]
    shoot("map", PARTS, 12, False)
    shoot("body", ("body", "inside"), 12, False)
    for name in ("wheels", "tail", "ear_left", "ear_right"):
        shoot(name, (name,), 12, False)
