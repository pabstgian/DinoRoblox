"""
Preis-Schild über den Bestenlisten (20.12.2026, Wunsch des Nutzers: "im Blender ein schönes Modell").

Baut den 3D-Rahmen um die Fläche "RewardSign" (36 x 11 Studs, die Holz-Tafel mit Preis und Countdown zeichnet der
Client darauf). 1 Blender-Einheit = 1 Stud. Blender: X rechts, Z oben, Vorderseite = -Y (Roblox: -Z).
Nullpunkt = Unterkante Mitte der Fläche, Fläche liegt bei y = 1.2 (wie Stations.rewardSign, z = 1.2).

Teile nach Farbe getrennt (je ein MeshPart in Roblox, Farbe + Material dort):
  KS_WoodDark   Rahmenbalken, Eck-Klötze, Pfosten, Konsolen
  KS_WoodLight  Rückwand-Planken, Kopfleiste, Giebel, Deckplatte, Dino-Sockel
  KS_Gold       Krone, Rosetten, Zierleisten, Knäufe, Sockel-Band
  KS_Iron       Eisenbänder und Nieten

Aufruf:  blender -b -P build_preisschild.py -- <ausgabe-ordner>
Schreibt: preisschild.blend, preview_front.png, preview_angle.png, KS_*.obj, parts.json (Mittelpunkte/Grössen).
"""

import bpy
import bmesh
import json
import math
import os
import sys
from mathutils import Vector, Matrix

argv = sys.argv
out_dir = argv[argv.index("--") + 1] if "--" in argv else os.path.dirname(os.path.abspath(__file__))
os.makedirs(out_dir, exist_ok=True)

# ---------------------------------------------------------------- Szene leeren
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

W, H = 36.0, 11.0          # Fläche
FACE_Y = 1.2
FW = 1.3                   # Rahmenbalken
FRAME_Y0, FRAME_Y1 = 0.35, 2.05   # Rahmen-Tiefe (vorne bis hinten)

GROUPS = {
    "KS_WoodDark": (0.36, 0.22, 0.12),
    "KS_WoodLight": (0.78, 0.55, 0.32),
    "KS_Gold": (1.0, 0.76, 0.22),
    "KS_Iron": (0.20, 0.20, 0.22),
}
pieces = {g: [] for g in GROUPS}


def material(name, rgb, metal=0.0, rough=0.7):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    lin = tuple(c ** 2.2 for c in rgb)  # sRGB -> linear, sonst wirkt alles blass
    bsdf.inputs["Base Color"].default_value = (*lin, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return m


MATS = {
    "KS_WoodDark": material("WoodDark", GROUPS["KS_WoodDark"]),
    "KS_WoodLight": material("WoodLight", GROUPS["KS_WoodLight"]),
    "KS_Gold": material("Gold", GROUPS["KS_Gold"], 0.9, 0.3),
    "KS_Iron": material("Iron", GROUPS["KS_Iron"], 0.8, 0.45),
}


def finish(obj, group, bevel=0.0, segments=1):
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(40)
    obj.data.materials.append(MATS[group])
    pieces[group].append(obj)
    return obj


def box(group, center, size, bevel=0.12, rot=None, segments=1):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.active_object
    obj.scale = size
    if rot:
        obj.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(obj, group, bevel, segments)


def cyl(group, center, radius, depth, axis="Y", verts=12, bevel=0.06):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=center)
    obj = bpy.context.active_object
    if axis == "Y":
        obj.rotation_euler = (math.radians(90), 0, 0)
    elif axis == "X":
        obj.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return finish(obj, group, bevel)


def ball(group, center, radius, subdiv=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=center)
    obj = bpy.context.active_object
    return finish(obj, group)


def prism(group, outline, y0, y1, bevel=0.1):
    """Fläche aus Punkten (x, z) in der XZ-Ebene, von y0 bis y1 extrudiert."""
    mesh = bpy.data.meshes.new("prism")
    bm = bmesh.new()
    front = [bm.verts.new((x, y0, z)) for x, z in outline]
    back = [bm.verts.new((x, y1, z)) for x, z in outline]
    n = len(outline)
    bm.faces.new(list(reversed(front)))
    bm.faces.new(back)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prism", mesh)
    scene.collection.objects.link(obj)
    return finish(obj, group, bevel)


# ---------------------------------------------------------------- Rückwand (Planken, von hinten sichtbar)
planks = 5
for i in range(planks):
    ph = H / planks
    z = (i + 0.5) * ph
    shade = "KS_WoodLight"
    box(shade, (0, 1.6, z), (W + 0.3, 0.55, ph - 0.08), bevel=0.06)

# ---------------------------------------------------------------- Rahmen
fy = (FRAME_Y0 + FRAME_Y1) / 2
fd = FRAME_Y1 - FRAME_Y0
outer_w = W + 2 * FW
box("KS_WoodDark", (0, fy, H + FW / 2), (outer_w, fd, FW), bevel=0.2, segments=2)
box("KS_WoodDark", (0, fy, -FW / 2), (outer_w, fd, FW), bevel=0.2, segments=2)
for sx in (-1, 1):
    box("KS_WoodDark", (sx * (W / 2 + FW / 2), fy, H / 2), (FW, fd, H), bevel=0.2, segments=2)

# Goldene Zierleiste innen um die Fläche (vorne)
gt = 0.22
for z in (H - gt / 2 + 0.02, gt / 2 - 0.02):
    box("KS_Gold", (0, FRAME_Y0 + 0.25, z), (W + 0.1, 0.32, gt), bevel=0.05)
for sx in (-1, 1):
    box("KS_Gold", (sx * (W / 2 - gt / 2 + 0.02), FRAME_Y0 + 0.25, H / 2), (gt, 0.32, H), bevel=0.05)

# Eck-Klötze mit goldener Rosette
for sx in (-1, 1):
    for cz in (-FW / 2, H + FW / 2):
        cx = sx * (W / 2 + FW / 2)
        box("KS_WoodDark", (cx, fy - 0.1, cz), (FW + 0.7, fd + 0.3, FW + 0.7), bevel=0.25, segments=2)
        cyl("KS_Gold", (cx, FRAME_Y0 - 0.32, cz), 0.62, 0.24, verts=8)
        ball("KS_Gold", (cx, FRAME_Y0 - 0.45, cz), 0.28)

# Eisenbänder an den Seitenbalken (je 2) mit Nieten
for sx in (-1, 1):
    cx = sx * (W / 2 + FW / 2)
    for bz in (H * 0.3, H * 0.7):
        box("KS_Iron", (cx, fy, bz), (FW + 0.12, fd + 0.12, 0.35), bevel=0.04)
        ball("KS_Iron", (cx, FRAME_Y0 - 0.08, bz), 0.13)

# Konsolen unter dem unteren Balken
for kx in (-13, -4.5, 4.5, 13):
    prism("KS_WoodDark", [(kx - 0.7, -FW), (kx + 0.7, -FW), (kx + 0.35, -FW - 1.0), (kx - 0.35, -FW - 1.0)], FRAME_Y0 + 0.2, FRAME_Y1 - 0.2, bevel=0.08)

# ---------------------------------------------------------------- Kopfleiste, Giebel, Deckplatte
cap_z0 = H + FW
cap_h = 0.9
box("KS_WoodLight", (0, fy, cap_z0 + cap_h / 2), (outer_w + 2.6, fd + 1.4, cap_h), bevel=0.15, segments=2)
box("KS_Gold", (0, FRAME_Y0 - 0.72, cap_z0 + 0.2), (outer_w + 2.2, 0.16, 0.22), bevel=0.04)

# Giebel: Trapez über der Kopfleiste, mit gestuftem Rand
gz0 = cap_z0 + cap_h
g_bottom, g_top, g_h = 32.0, 17.0, 2.8
prism("KS_WoodDark", [(-g_bottom / 2, gz0), (g_bottom / 2, gz0), (g_top / 2, gz0 + g_h), (-g_top / 2, gz0 + g_h)], FRAME_Y0 + 0.1, FRAME_Y1 - 0.1, bevel=0.15)
inset = 0.55
prism("KS_WoodLight", [(-g_bottom / 2 + 1.6, gz0 + 0.05), (g_bottom / 2 - 1.6, gz0 + 0.05),
                       (g_top / 2 - inset, gz0 + g_h - inset), (-g_top / 2 + inset, gz0 + g_h - inset)],
      FRAME_Y0 - 0.12, FRAME_Y0 + 0.4, bevel=0.06)

# Deckplatte (trägt den Dino-Sockel)
top_z = gz0 + g_h
DECK_Y0, DECK_Y1 = -4.6, 3.0   # Balkon nach vorne, damit der Sockel aufliegt
box("KS_WoodLight", (0, (DECK_Y0 + DECK_Y1) / 2, top_z + 0.35), (g_top + 1.6, DECK_Y1 - DECK_Y0, 0.7), bevel=0.15, segments=2)
box("KS_Gold", (0, DECK_Y0 - 0.08, top_z + 0.12), (g_top + 1.2, 0.14, 0.2), bevel=0.03)
# zwei Stuetzen (Dreiecke) unter dem Balkon
for sx in (-1, 1):
    x = sx * (g_top / 2 - 0.4)
    # Profil in Y/Z (Dreieck), 0.7 dick in X
    mesh = bpy.data.meshes.new("strut")
    bm = bmesh.new()
    prof = [(DECK_Y0 + 0.5, top_z), (FRAME_Y0 + 0.1, top_z), (FRAME_Y0 + 0.1, top_z - 2.4)]
    a = [bm.verts.new((x - 0.35, y, z)) for y, z in prof]
    b = [bm.verts.new((x + 0.35, y, z)) for y, z in prof]
    bm.faces.new(a); bm.faces.new(list(reversed(b)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh); bm.free()
    so = bpy.data.objects.new("strut", mesh)
    scene.collection.objects.link(so)
    finish(so, "KS_WoodDark", 0.06)

# Krone (Gold) vorne im Giebel
crown_z = gz0 + 0.25
CS = 1.35  # Kronen-Massstab
cy = FRAME_Y0 - 0.32
box("KS_Gold", (0, cy, crown_z + 0.3 * CS), (4.2 * CS, 0.36, 0.6 * CS), bevel=0.08)
for i, cx in enumerate((-1.75 * CS, -0.875 * CS, 0, 0.875 * CS, 1.75 * CS)):
    tall = (1.25 if i == 2 else (0.95 if i in (1, 3) else 1.1)) * CS
    prism("KS_Gold", [(cx - 0.42 * CS, crown_z + 0.6 * CS), (cx + 0.42 * CS, crown_z + 0.6 * CS), (cx, crown_z + 0.6 * CS + tall)], cy - 0.16, cy + 0.16, bevel=0.03)
    ball("KS_Gold", (cx, cy, crown_z + 0.62 * CS + tall), 0.2)
for gx in (-1.2 * CS, 0, 1.2 * CS):
    cyl("KS_Iron", (gx, cy - 0.2, crown_z + 0.3 * CS), 0.2, 0.12, verts=6, bevel=0.0)

# Knäufe auf den Kopfleisten-Enden
for sx in (-1, 1):
    x = sx * (outer_w / 2 + 0.7)
    cyl("KS_WoodDark", (x, fy, cap_z0 + cap_h + 0.35), 0.55, 0.7, axis="Z", verts=10)
    ball("KS_Gold", (x, fy, cap_z0 + cap_h + 1.05), 0.5)

# ---------------------------------------------------------------- Dino-Sockel (Neon-Ring bleibt ein Part in Roblox)
sock_z0 = top_z + 0.7
SOCK_Y, SOCK_R = (DECK_Y0 + DECK_Y1) / 2, 3.6
cyl("KS_WoodLight", (0, SOCK_Y, sock_z0 + 0.45), SOCK_R, 0.9, axis="Z", verts=20, bevel=0.12)
cyl("KS_Gold", (0, SOCK_Y, sock_z0 + 0.2), SOCK_R + 0.08, 0.22, axis="Z", verts=20, bevel=0.0)

# ---------------------------------------------------------------- Pfosten hinten mit Füssen
for sx in (-1, 1):
    px = sx * (W / 2 - 4)
    post_z0, post_z1 = -1.4, cap_z0
    box("KS_WoodDark", (px, 2.65, (post_z0 + post_z1) / 2), (1.5, 1.5, post_z1 - post_z0), bevel=0.18, segments=2)
    box("KS_WoodLight", (px, 2.1, post_z0 - 0.45), (2.0, 3.4, 0.9), bevel=0.15)
    for bz in (1.5, H - 1.0):
        box("KS_Iron", (px, 2.65, bz), (1.62, 1.62, 0.3), bevel=0.03)

# ---------------------------------------------------------------- Gruppen zusammenfügen
info = {}
for group, objs in pieces.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="Bevel") if o.modifiers else None
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = group
    joined.data.name = group
    # Normalen sauber, UV für Holz-Maserung
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.cube_project(cube_size=4.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.shade_flat()
    corners = [joined.matrix_world @ Vector(c) for c in joined.bound_box]
    mn = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
    mx = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
    tris = sum(len(p.vertices) - 2 for p in joined.data.polygons)
    info[group] = {
        "center_blender": [round(v, 4) for v in ((mn + mx) / 2)],
        "size_blender": [round(v, 4) for v in (mx - mn)],
        "tris": tris,
        "color": [round(c * 255) for c in GROUPS[group]],
    }

# ---------------------------------------------------------------- Export (OBJ je Gruppe)
for group in pieces:
    bpy.ops.object.select_all(action="DESELECT")
    obj = bpy.data.objects[group]
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.wm.obj_export(
        filepath=os.path.join(out_dir, group + ".obj"),
        export_selected_objects=True,
        export_materials=False,
        export_uv=True,
        export_normals=True,
        forward_axis="NEGATIVE_Z",
        up_axis="Y",
    )

# Ein GLB mit allen 4 Teilen (für den Roblox-Upload, Y oben)
bpy.ops.object.select_all(action="DESELECT")
for group in pieces:
    bpy.data.objects[group].select_set(True)
bpy.ops.export_scene.gltf(
    filepath=os.path.join(out_dir, "Preisschild.glb"),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_yup=True,
    export_cameras=False,
    export_lights=False,
)

with open(os.path.join(out_dir, "parts.json"), "w", encoding="utf-8") as f:
    json.dump(info, f, indent=2)

# ---------------------------------------------------------------- Vorschau: Platzhalter-Tafel (nur Bild, kein Export)
# (Die Rueckwand-Planken stehen im Bild fuer die Holz-Tafel, die der Client zeichnet.)
for txt, z, size, rgb in (("WEEKLY PRIZE", H - 3.2, 2.2, (1, 1, 1)), ("SECRET DIAMOND", H / 2 - 2.6, 2.6, (0.45, 0.95, 1.0)), ("Ends in 6T 12h 40m", 1.0, 1.2, (1, 0.85, 0.6))):
    bpy.ops.object.text_add(location=(0, FACE_Y - 0.05, z))
    t = bpy.context.active_object
    t.data.body = txt
    t.data.align_x = "CENTER"
    t.data.size = size
    t.data.extrude = 0.05
    t.rotation_euler = (math.radians(90), 0, 0)
    t.data.materials.append(material("Text" + txt[:4], rgb, rough=0.4))

# Licht und Kamera
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
bpy.ops.object.light_add(type="SUN", location=(10, -20, 30))
sun = bpy.context.active_object
sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-25))

for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "BLENDER_WORKBENCH"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        continue
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = 1600
scene.render.resolution_y = 1000
scene.render.film_transparent = False


def shoot(name, loc, target):
    bpy.ops.object.camera_add(location=loc)
    cam = bpy.context.active_object
    direction = Vector(target) - Vector(loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 35
    scene.camera = cam
    scene.render.filepath = os.path.join(out_dir, name)
    bpy.ops.render.render(write_still=True)


shoot("preview_front.png", (0, -46, 9), (0, 0, 8))
shoot("preview_angle.png", (-30, -36, 15), (0, 0, 8))

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, "preisschild.blend"))
print("FERTIG", json.dumps(info))
