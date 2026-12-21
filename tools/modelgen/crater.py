"""Meteoriten-Krater (15.12.2026) fuer das Meteoriten-Event.

blender --background --factory-startup --python tools/modelgen/crater.py -- <ausgabe-ordner>

Baut einen Krater (Mulde, aufgeworfener Rand, Auswurf-Strahlen, Felsbrocken auf dem Rand) als ein Mesh mit
eigener Textur (Farbe mit Alpha am Rand, damit er in jeden Boden uebergeht) und Normal-Map. Alles aus einer
Hoehen-Funktion (numpy), damit Mesh und Textur zusammenpassen. Ausgabe: crater.glb, crater_color.png,
crater_normal.png, crater_preview.png (Render).

Masse: Aussenradius 1.35 m (Mesh), in Roblox wird die Groesse gesetzt (MeshPart.Size).
"""

import math
import os
import sys

import bpy
import numpy as np

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.getcwd()
os.makedirs(OUT, exist_ok=True)

R_OUT = 1.35  # Aussenradius
TEX = 1024
rng = np.random.default_rng(1503)


# ---------------------------------------------------------------- Rauschen (Wert-Rauschen, fbm)
def _value_noise(shape_cells, seed):
    g = np.random.default_rng(seed).random((shape_cells + 3, shape_cells + 3))
    return g


def _sample(grid, x, y):
    """Bikubisch-glatt (smoothstep) interpoliertes Gitter an x, y (Gitter-Einheiten)."""
    n = grid.shape[0] - 3
    x = np.mod(x, n)
    y = np.mod(y, n)
    x0 = np.floor(x).astype(int)
    y0 = np.floor(y).astype(int)
    fx = x - x0
    fy = y - y0
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    a = grid[x0, y0]
    b = grid[x0 + 1, y0]
    c = grid[x0, y0 + 1]
    d = grid[x0 + 1, y0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


GRIDS = [_value_noise(64, 100 + i) for i in range(8)]


def fbm(x, y, freq, octaves=5, seed=0):
    total = 0.0
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        g = GRIDS[(seed + o) % len(GRIDS)]
        total = total + amp * (_sample(g, x * freq * (2 ** o) + 13.1 * o, y * freq * (2 ** o) + 7.7 * o) * 2 - 1)
        norm += amp
        amp *= 0.5
    return total / norm


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- Hoehe
def height(x, y, detail=True):
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    # Strahlen: Rand und Auswurf je Richtung unterschiedlich hoch
    rays = fbm(np.cos(ang) * 2.2 + 5, np.sin(ang) * 2.2 + 5, 1.0, 3, 3)
    # Flache Mulde: Der Boden (Lobby-Platz, Terrain) liegt im Spiel unter dem Krater und wuerde eine tiefe Mulde
    # verdecken. Darum liegt der Kraterboden etwa auf Bodenhoehe, und der Rand steht auf (Ringwall).
    bowl = 0.055 - 0.015 * (1 - smoothstep(0.0, 0.6, r))
    rim_h = 0.2 * (1 + 0.35 * rays)
    inner = np.exp(-(((r - 0.86) / 0.1) ** 2))
    outer = np.exp(-(((r - 0.86) / 0.24) ** 2))
    rim = rim_h * np.where(r < 0.86, inner, outer)
    ejecta = (0.03 + 0.03 * rays) * smoothstep(0.95, 1.05, r) * (1 - smoothstep(1.05, R_OUT, r))
    h = bowl + rim + ejecta
    if detail:
        rimmask = np.exp(-(((r - 0.88) / 0.2) ** 2))
        h = h + 0.025 * fbm(x, y, 3.0, 5, 1) + 0.07 * rimmask * fbm(x, y, 7.0, 4, 2)
        h = h + 0.012 * (1 - smoothstep(0.0, 0.5, r)) * fbm(x, y, 9.0, 3, 5)
    # am Aussenrand leicht unter den Boden
    edge = smoothstep(1.15, R_OUT, r)
    return h * (1 - edge) - 0.02 * edge


# ---------------------------------------------------------------- Textur (Farbe + Alpha, Normal)
lin = np.linspace(-R_OUT, R_OUT, TEX)
X, Y = np.meshgrid(lin, -lin)  # Bildzeile 0 = oben = +Y
R = np.sqrt(X * X + Y * Y)
ANG = np.arctan2(Y, X)


def mix(a, b, t):
    t = t[..., None]
    return a * (1 - t) + b * t


c_char = np.array([24, 19, 17], float)
c_basalt = np.array([46, 36, 31], float)
c_wall = np.array([70, 55, 46], float)
c_rim = np.array([112, 94, 80], float)
c_dust = np.array([140, 122, 104], float)
c_soot = np.array([34, 28, 25], float)
c_lava = np.array([255, 120, 30], float)
c_hot = np.array([255, 205, 90], float)

n1 = fbm(X, Y, 4.0, 5, 4) * 0.5 + 0.5
n2 = fbm(X, Y, 11.0, 4, 6) * 0.5 + 0.5
rays = fbm(np.cos(ANG) * 3.0 + 9, np.sin(ANG) * 3.0 + 9, 1.0, 4, 7) * 0.5 + 0.5

col = mix(c_char, c_basalt, smoothstep(0.15, 0.55, R) * (0.6 + 0.4 * n1))
col = mix(col, c_wall, smoothstep(0.5, 0.8, R))
col = mix(col, c_rim, smoothstep(0.76, 0.9, R) * (0.5 + 0.5 * n2))
col = mix(col, c_dust, smoothstep(0.84, 0.92, R) * (1 - smoothstep(0.92, 1.05, R)) * n1 * 0.7)
# Auswurf: verbrannt, mit Strahlen
ej = smoothstep(0.95, 1.05, R)
col = mix(col, mix(c_soot, c_basalt, rays * n2), ej)
# Russ-Streifen auf der Innenwand
soot = smoothstep(0.55, 0.7, rays) * smoothstep(0.3, 0.6, R) * (1 - smoothstep(0.8, 0.9, R))
col = mix(col, c_soot, soot * 0.6)
# Lava-Risse im Boden (Kanten im Rauschen)
cr = np.abs(fbm(X, Y, 5.0, 4, 8)) + 0.35 * np.abs(fbm(X, Y, 13.0, 3, 9))
cracks = (1 - smoothstep(0.03, 0.12, cr)) * (1 - smoothstep(0.42, 0.7, R))
hot = (1 - smoothstep(0.0, 0.06, cr)) * (1 - smoothstep(0.2, 0.5, R))
col = mix(col, c_lava, cracks)
col = mix(col, c_hot, hot)
# leichtes Glimmen um die Mitte
col = mix(col, np.array([170, 70, 25], float), (1 - smoothstep(0.0, 0.28, R)) * 0.35 * (1 - cracks))

alpha = 1 - smoothstep(1.08, 1.32, R + 0.06 * (rays - 0.5))
rgba = np.dstack([np.clip(col, 0, 255), alpha * 255]).astype(np.uint8)

# Normal-Map nur aus dem Fein-Rauschen (die grosse Form hat das Mesh)
fine = 0.6 * fbm(X, Y, 18.0, 4, 10) + 0.4 * fbm(X, Y, 40.0, 3, 11)
fine = fine * (0.4 + 0.6 * smoothstep(0.3, 0.9, R)) + 0.5 * cracks * -1
px = (2 * R_OUT) / TEX
dx = np.gradient(fine, axis=1) / px * 0.012
dy = -np.gradient(fine, axis=0) / px * 0.012
nz = np.ones_like(dx)
nl = np.sqrt(dx * dx + dy * dy + nz * nz)
nrm = np.dstack([(-dx / nl) * 0.5 + 0.5, (-dy / nl) * 0.5 + 0.5, (nz / nl) * 0.5 + 0.5])
nrm = (np.clip(nrm, 0, 1) * 255).astype(np.uint8)


def save_png(arr, name, channels):
    img = bpy.data.images.new(name, TEX, TEX, alpha=(channels == 4))
    data = np.zeros((TEX, TEX, 4), np.float32)
    data[..., :channels] = arr[::-1, :, :channels] / 255.0  # Blender-Bilder: Zeile 0 = unten
    if channels == 3:
        data[..., 3] = 1
    img.pixels.foreach_set(data.ravel())
    path = os.path.join(OUT, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


bpy.ops.wm.read_factory_settings(use_empty=True)
img_col = save_png(rgba, "crater_color", 4)
img_nrm = save_png(nrm, "crater_normal", 3)
img_nrm.colorspace_settings.name = "Non-Color"

# ---------------------------------------------------------------- Mesh
RINGS, SEGS = 48, 112
verts = [(0.0, 0.0, 0.0)]
uvs = [(0.5, 0.5)]
radii = [R_OUT * ((i / RINGS) ** 1.15) for i in range(1, RINGS + 1)]
for r in radii:
    for s in range(SEGS):
        a = 2 * math.pi * s / SEGS
        verts.append((r * math.cos(a), r * math.sin(a), 0.0))
V = np.array(verts)
Hs = height(V[:, 0], V[:, 1])
V[:, 2] = Hs
faces = []
for s in range(SEGS):
    faces.append((0, 1 + s, 1 + (s + 1) % SEGS))
for i in range(RINGS - 1):
    a0 = 1 + i * SEGS
    a1 = 1 + (i + 1) * SEGS
    for s in range(SEGS):
        s1 = (s + 1) % SEGS
        faces.append((a0 + s, a1 + s, a1 + s1, a0 + s1))

mesh = bpy.data.meshes.new("Crater")
mesh.from_pydata([tuple(v) for v in V], [], faces)
uv_layer = mesh.uv_layers.new(name="UVMap")
for poly in mesh.polygons:
    for li in poly.loop_indices:
        vi = mesh.loops[li].vertex_index
        x, y, _ = V[vi]
        uv_layer.data[li].uv = (x / (2 * R_OUT) + 0.5, y / (2 * R_OUT) + 0.5)
for poly in mesh.polygons:
    poly.use_smooth = True
crater = bpy.data.objects.new("Crater", mesh)
bpy.context.scene.collection.objects.link(crater)

# Felsbrocken auf dem Rand (gleiches Material, UV an ihrer Stelle -> Randfarbe)
import bmesh

rocks = []
for i in range(16):
    a = 2 * math.pi * i / 16 + rng.uniform(-0.2, 0.2)
    rr = rng.uniform(0.82, 1.08)
    x, y = rr * math.cos(a), rr * math.sin(a)
    z = float(height(np.array([x]), np.array([y]))[0])
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    s = rng.uniform(0.045, 0.1)
    for v in bm.verts:
        n = v.co.normalized()
        d = 1 + 0.35 * float(fbm(np.array([n.x * 2 + i]), np.array([n.y * 2 + n.z]), 1.5, 3, i)[0])
        v.co = n * d
        v.co.z *= rng.uniform(0.55, 0.8)
    m = bpy.data.meshes.new(f"Rock{i}")
    bm.to_mesh(m)
    bm.free()
    ruv = m.uv_layers.new(name="UVMap")
    u0, v0 = x / (2 * R_OUT) + 0.5, y / (2 * R_OUT) + 0.5
    for li, loop in enumerate(m.loops):
        co = m.vertices[loop.vertex_index].co
        ruv.data[li].uv = (u0 + co.x * 0.01, v0 + co.y * 0.01)
    for p in m.polygons:
        p.use_smooth = False
    o = bpy.data.objects.new(f"Rock{i}", m)
    o.location = (x, y, z + s * 0.15)
    o.scale = (s * rng.uniform(0.9, 1.4), s, s)
    o.rotation_euler = (rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), rng.uniform(0, 6.28))
    bpy.context.scene.collection.objects.link(o)
    rocks.append(o)

# zu einem Objekt verbinden
bpy.ops.object.select_all(action="DESELECT")
for o in rocks:
    o.select_set(True)
crater.select_set(True)
bpy.context.view_layer.objects.active = crater
bpy.ops.object.join()
crater = bpy.context.view_layer.objects.active
crater.name = "MeteorCrater"
crater.data.name = "MeteorCrater"

# ---------------------------------------------------------------- Material
mat = bpy.data.materials.new("MeteorCraterMat")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
tc = nt.nodes.new("ShaderNodeTexImage")
tc.image = img_col
tn = nt.nodes.new("ShaderNodeTexImage")
tn.image = img_nrm
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(tc.outputs["Alpha"], bsdf.inputs["Alpha"])
nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
bsdf.inputs["Roughness"].default_value = 0.9
try:
    mat.surface_render_method = "BLENDED"
except Exception:
    pass
crater.data.materials.clear()
crater.data.materials.append(mat)

tris = sum(len(p.vertices) - 2 for p in crater.data.polygons)
co = np.array([v.co for v in crater.data.vertices])
print("CRATER tris", tris, "extent", co.min(axis=0).tolist(), co.max(axis=0).tolist())

# ---------------------------------------------------------------- Export
bpy.ops.export_scene.gltf(
    filepath=os.path.join(OUT, "crater.glb"),
    export_format="GLB",
    use_selection=False,
    export_apply=True,
    export_yup=True,
    export_image_format="AUTO",
)

# ---------------------------------------------------------------- Vorschau-Render
scene = bpy.context.scene
ground = bpy.data.objects.new("Ground", bpy.data.meshes.new("Ground"))
gm = ground.data
gm.from_pydata([(-4, -4, 0), (4, -4, 0), (4, 4, 0), (-4, 4, 0)], [], [(0, 1, 2, 3)])
gmat = bpy.data.materials.new("Grass")
gmat.use_nodes = True
gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.13, 0.3, 0.08, 1)
gm.materials.append(gmat)
scene.collection.objects.link(ground)
ground.location.z = -0.005
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.location = (2.2, -2.2, 2.4)
direction = -cam.location.normalized()
cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
scene.collection.objects.link(sun)
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.6, 0.75, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
scene.world = world
scene.render.engine = "CYCLES"
scene.cycles.samples = 32
scene.cycles.device = "CPU"
scene.render.resolution_x = 900
scene.render.resolution_y = 600
scene.render.filepath = os.path.join(OUT, "crater_preview.png")
bpy.ops.render.render(write_still=True)
print("CRATER done", OUT)
