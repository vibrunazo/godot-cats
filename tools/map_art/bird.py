"""A seagull as a 3D model, seen by the camera of the level map: every wing position in every direction, in one picture.

    python tools/map_art/bird.py            # assets/map/bird.png and bird_shadow.png
    python tools/map_art/bird.py --keep     # leaves the big renders in captures/birds/
    python tools/map_art/bird.py --guide    # the gull with its wings spread, from above and below, to be painted over
    python tools/map_art/bird.py --feathers <picture>   # tries another painting than FEATHERS

It runs itself in Blender, and wraps feathers that Nano Banana painted around the model. The body keeps still while the
wings beat: the user found it shaky when it rose and fell with them. The pictures have a row for each of 24 headings, 15 degrees apart: 0 flies right, 90 away
from the camera, 180 left, 270 toward it. Columns are ten moments of a wing beat, from wings up to wings up, then the
pose for gliding. Camera and light are those of van.py. The shadow is the bird pressed flat onto the ground by the sun,
in the same cells, so the game can draw it at the place on the ground where the sun throws it.
"""
import argparse
import math
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "captures/birds"
HEADINGS, BEATS = 24, 10
POSES = BEATS + 1
CELL, SHADOW_CELL, FINER = 96, 48, 3  # pixels of a cell in the game's pictures, and how much bigger it is rendered
FRAME = 2.75  # width of a cell in lengths of a bird
ELEVATION, SUN = 35, (0.75, -0.55, -1.1)
FEATHERS = ROOT / "tools/map_art/paint/takes/gull_feathers.jpg"
GUIDE, GUIDE_SCALE = (1376, 768), 262  # size of the picture to paint over, and its pixels for the length of a bird


def model(job: str, feathers: str = "") -> None:
    import bpy
    from mathutils import Matrix, Vector

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    def paint(color, rough=0.6):
        m = bpy.data.materials.new(color)
        shader = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = tuple((int(color[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)) + (1.0,)
        shader.inputs["Roughness"].default_value = rough
        if feathers:
            # The painting has the light of its own shading already, so it goes on as it is.
            nodes = m.node_tree.nodes
            picture = nodes.new("ShaderNodeTexImage")
            picture.image = bpy.data.images.load(feathers, check_existing=True)
            m.node_tree.links.new(picture.outputs["Color"], shader.inputs["Base Color"])
        return m

    def flat():
        m = bpy.data.materials.new("flat")
        nodes = m.node_tree.nodes
        glow = nodes.new("ShaderNodeEmission")
        glow.inputs["Color"].default_value = (0, 0, 0, 1)
        m.node_tree.links.new(glow.outputs[0], next(n for n in nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
        return m

    WHITE, GRAY, BLACK, BEAK, EYE = range(5)
    looks = [paint("#fbf8f0"), paint("#a9b6c6"), paint("#2c2f3a"), paint("#f39a1e", 0.4), paint("#1c1a20", 0.2)]

    def tube(sections, look, points, faces, steps=14):
        """A body of ovals along x: (x, middle z, half width, half height)."""
        first = len(points)
        for x, z, wide, high in sections:
            points += [(x, wide * math.cos(a), z + high * math.sin(a)) for a in (2 * math.pi * k / steps for k in range(steps))]
        for ring in range(len(sections) - 1):
            for k in range(steps):
                a, b = first + ring * steps + k, first + ring * steps + (k + 1) % steps
                faces.append(((a, b, b + steps, a + steps), look, k < steps // 2))

    def sheet(rows, looks_of, points, faces, thick):
        """A wing or a tail: rows of points from front to back, with a little thickness."""
        first, wide = len(points), len(rows[0])
        for up in (0.5, -0.5):
            for row in rows:
                for k, p in enumerate(row):
                    share = k / (wide - 1)
                    points.append(tuple(Vector(p) + Vector((0, 0, up * thick * (0.25 + 1.5 * math.sin(math.pi * min(share * 1.4, 1.0)))))))
        under = len(rows) * wide
        for i in range(len(rows) - 1):
            for k in range(wide - 1):
                a = first + i * wide + k
                quad = (a, a + 1, a + wide + 1, a + wide)
                faces.append((quad, looks_of(i, k, True), True))
                faces.append((tuple(q + under for q in reversed(quad)), looks_of(i, k, False), False))
        edge = [first + k for k in range(wide)] + [first + i * wide + wide - 1 for i in range(1, len(rows))]
        edge += [first + (len(rows) - 1) * wide + k for k in range(wide - 2, -1, -1)] + [first + i * wide for i in range(len(rows) - 2, 0, -1)]
        for a, b in zip(edge, edge[1:] + edge[:1]):
            faces.append(((a, b, b + under, a + under), looks_of(min((a - first) // wide, len(rows) - 2), 0, True), True))

    def bird(pose):
        points, faces = [], []
        # Wings: how steep the arm and the hand stand. The hand follows late, which makes the beat look soft.
        if pose == "spread":
            arm = hand = fold = 0.0
        elif pose < BEATS:
            beat = 2 * math.pi * pose / BEATS
            arm, hand = 8 + 36 * math.cos(beat), 34 * math.cos(beat - 1.15) - 6
            fold = max(0.0, -math.sin(beat - 0.35))  # the wing is drawn in on its way up
        else:
            arm, hand, fold = 13, -15, 0.0
        tube([(-0.5, 0.03, 0.02, 0.02), (-0.4, 0.02, 0.07, 0.05), (-0.2, 0.0, 0.125, 0.11), (0.0, -0.01, 0.15, 0.135), (0.18, 0.0, 0.135, 0.125),
              (0.3, 0.035, 0.1, 0.1), (0.38, 0.06, 0.098, 0.1), (0.47, 0.065, 0.085, 0.085), (0.54, 0.055, 0.045, 0.045), (0.555, 0.052, 0.01, 0.01)], WHITE, points, faces)
        tube([(0.52, 0.045, 0.034, 0.034), (0.6, 0.035, 0.026, 0.028), (0.68, 0.015, 0.012, 0.018), (0.7, 0.005, 0.003, 0.003)], BEAK, points, faces, 8)
        for side in (-1, 1):
            tube([(0.455, 0.09, 0.0, 0.0), (0.463, 0.09, 0.016, 0.016), (0.487, 0.09, 0.016, 0.016), (0.495, 0.09, 0.0, 0.0)], EYE, points, faces, 8)
            points[-32:] = [(x, y + side * 0.078, z) for x, y, z in points[-32:]]
        sheet([[(-0.34 - 0.3 * s, w * (0.055 + 0.14 * s), 0.03) for w in (-1, -0.5, 0, 0.5, 1)] for s in (0, 0.35, 0.7, 1)], lambda i, k, top: WHITE, points, faces, 0.02)
        stations = 16
        for side in (-1, 1):
            rows, y, z = [], 0.06, 0.05
            for i in range(stations + 1):
                s = i / stations
                if i:
                    bent = min(max((s - 0.3) / 0.3, 0.0), 1.0)
                    steep = math.radians(arm + hand * bent * bent * (3 - 2 * bent))
                    step = 1.12 / stations * (1.0 - 0.22 * fold)
                    y, z = y + step * math.cos(steep), z + step * math.sin(steep)
                front = 0.2 + 0.16 * math.sin(math.pi * min(s / 0.62, 1.0) * 0.85) - max(0.0, s - 0.42) ** 1.35 * (0.95 + 0.7 * fold)
                chord = 0.36 * (1 - s ** 2.6) ** 0.72 * (1 - 0.18 * s) + 0.012
                rows.append([(front - chord * c, side * y, z + 0.035 * math.sin(math.pi * c)) for c in (0, 0.12, 0.3, 0.55, 0.8, 1.0)])
            if side > 0:
                rows = [list(row) for row in rows]
            sheet(rows, lambda i, k, top: BLACK if i >= stations - 3 else GRAY if top and k < 4 else WHITE, points, faces, 0.022)
        return [Vector(p) + Vector((-0.02, 0, 0)) for p in points], faces

    def add(name, points, faces, materials):
        data = bpy.data.meshes.new(name)
        data.from_pydata(points, [], [face[0] for face in faces])
        for look in materials:
            data.materials.append(look)
        if len(materials) > 1:
            data.polygons.foreach_set("material_index", [face[1] for face in faces])
            data.polygons.foreach_set("use_smooth", [True] * len(faces))
        thing = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(thing)
        return thing

    # Where each corner of the model lies on the painting: seen from above on its left half, from below on its right.
    spread, faces = bird("spread")
    where = []
    for corners, _, above in faces:
        for k in corners:
            x, y = spread[k].x * GUIDE_SCALE, spread[k].y * GUIDE_SCALE
            where += [((GUIDE[0] * 0.25 - y if above else GUIDE[0] * 0.75 + y) / GUIDE[0]), 0.5 + x / GUIDE[1]]

    # Every bird stands in its own cell of one big picture. The rows also stand one behind the other along the light, so
    # no bird throws its shadow on another.
    tilt = math.radians(ELEVATION)
    right, up, away = Vector((1, 0, 0)), Vector((0, math.sin(tilt), math.cos(tilt))), Vector((0, math.cos(tilt), -math.sin(tilt)))
    sun = Vector(SUN).normalized()
    along = Vector((sun.dot(right), sun.dot(up)))
    meshes = [bird(pose) for pose in range(POSES)]
    layers = {"bird": [], "shadow": []}
    dark = flat()
    for row in range(HEADINGS if job == "beats" else 0):
        turn = Matrix.Rotation(math.radians(row * 360 / HEADINGS), 3, "Z")
        for column in range(POSES):
            place = Vector(((column + 0.5 - POSES / 2) * FRAME, (HEADINGS / 2 - row - 0.5) * FRAME))
            middle = right * place.x + up * place.y - away * 3 * place.dot(along)
            points, faces = meshes[column]
            turned = [turn @ p for p in points]
            for name, shape in (("bird", turned), ("shadow", [p + sun * (-p.z / sun.z) for p in turned])):
                thing = add(name, [middle + p for p in shape], faces, looks if name == "bird" else [dark])
                if feathers and name == "bird":
                    thing.data.uv_layers.new().data.foreach_set("uv", where)
                layers[name].append(thing)

    for energy, angle, direction in ((3.1, 0.25, sun), (1.35, 1.2, Vector((0.45, 0.9, -0.75)))):
        lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        lamp.data.energy, lamp.data.angle = energy, angle
        lamp.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(lamp)
    scene.world = bpy.data.worlds.new("sky")
    sky = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    sky.inputs[0].default_value, sky.inputs[1].default_value = (0.66, 0.75, 0.9, 1), 0.7
    eye = scene.camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    eye.data.type, eye.data.ortho_scale, eye.data.clip_end = "ORTHO", HEADINGS * FRAME, 2000
    eye.location = away * -800
    eye.rotation_euler = away.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(eye)
    scene.render.engine = "CYCLES"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.cycles.samples, scene.cycles.use_denoising = 48, False
    if job == "guide":
        for side, sign in ((-1, -1), (1, 1)):
            add("spread", [Vector((side * GUIDE[0] / 4 / GUIDE_SCALE + sign * p.y, p.x, -sign * p.z)) for p in spread], faces, looks)
        eye.data.ortho_scale, eye.location, eye.rotation_euler = GUIDE[0] / GUIDE_SCALE, (0, 0, 10), (0, 0, 0)
        scene.render.resolution_x, scene.render.resolution_y = GUIDE
        scene.render.filepath = str(OUT / "guide.png")
        bpy.ops.render.render(write_still=True)
        return
    for name, cell in (("bird", CELL * FINER), ("shadow", SHADOW_CELL * FINER)):
        for layer, things in layers.items():
            for thing in things:
                thing.hide_render = layer != name
        scene.render.resolution_x, scene.render.resolution_y = POSES * cell, HEADINGS * cell
        scene.render.filepath = str(OUT / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def run_blender(*job: str) -> None:
    blender = max(Path("C:/Program Files/Blender Foundation").glob("Blender */blender.exe"))
    result = subprocess.run([str(blender), "-b", "--factory-startup", "-P", __file__, "--", *job], capture_output=True, text=True, timeout=110)
    for line in (result.stdout + result.stderr).splitlines():
        if "Error" in line or "Traceback" in line or "line " in line:
            print(line)


def fit_feathers(painting: Path) -> Path:
    """The painting at the size of the guide, with its colors carried outwards, so no background shows at the edges."""
    import numpy as np
    from PIL import Image
    from scipy import ndimage

    run_blender("guide")
    inside = ndimage.binary_erosion(np.asarray(Image.open(OUT / "guide.png"))[..., 3] > 200, iterations=3)
    picture = np.asarray(Image.open(painting).convert("RGB").resize(GUIDE, Image.LANCZOS)).astype(float) / 255
    # The sun of the map washes fine feathers out, so they are drawn stronger here, and everything a little darker. Only
    # the brightness changes, and the grays lose half of their blue, which the sky adds again.
    light = picture.mean(axis=2, keepdims=True)
    strong = np.clip(light + 1.2 * (light - ndimage.gaussian_filter(light, (9, 9, 0))), 0.02, 1.0) ** 1.35
    blue = picture[..., 2:] > picture[..., :1]
    picture = np.where(blue, light + (picture - light) * 0.4, picture)
    picture = (np.clip(picture / np.maximum(light, 0.02) * strong, 0, 1) * 255).astype(np.uint8)
    down, right = ndimage.distance_transform_edt(~inside, return_distances=False, return_indices=True)
    Image.fromarray(picture[down, right]).save(OUT / "feathers.png")
    return OUT / "feathers.png"


def main() -> None:
    from PIL import Image, ImageFilter

    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--keep", action="store_true")
    parser.add_argument("--guide", action="store_true")
    parser.add_argument("--feathers", type=Path, default=FEATHERS)
    parser.add_argument("--out", type=Path, default=ROOT / "assets/map")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if args.guide:
        run_blender("guide")
        print(OUT / "guide.png")
        return
    run_blender("beats", str(fit_feathers(args.feathers)))
    for name, cell in (("bird", CELL), ("shadow", SHADOW_CELL)):
        picture = Image.open(OUT / f"{name}.png").convert("RGBa").resize((POSES * cell, HEADINGS * cell), Image.LANCZOS).convert("RGBA")
        if name == "shadow":
            picture = picture.filter(ImageFilter.GaussianBlur(0.8))
        target = args.out / ("bird.png" if name == "bird" else "bird_shadow.png")
        picture.save(target, optimize=True)
        touching = [side for side in range(0, cell * HEADINGS, cell) if picture.crop((0, side, POSES * cell, side + 1)).getbbox()]
        print(target, picture.size, "rows cut off:", len(touching))
        if name == "bird":
            # In the first row the gull flies right, so nothing but the beak is that far to the right.
            beaks = [picture.crop((column * cell + round(cell * 0.72), 0, (column + 1) * cell, cell)).getbbox() for column in range(POSES)]
            print("the beak moves by", max(b[1] for b in beaks) - min(b[1] for b in beaks), "pixels while the wings beat")
        if not args.keep:
            (OUT / f"{name}.png").unlink()


if __name__ == "__main__":
    if "--" in sys.argv:
        model(*sys.argv[sys.argv.index("--") + 1:])
    else:
        main()
