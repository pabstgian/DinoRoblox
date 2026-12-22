# Premium-Kartenrahmen als 3D-Modelle (21.12.2026, Wunsch des Nutzers: "krass", kein Symbol oben).
# Aufruf: blender --background --factory-startup --python kartenrahmen.py -- <Stil> <hoch|breit> <Ausgabe.png> [Prozent] [Samples]
# Einheit: 10 Karten-Pixel = 1 Blender-Einheit. Karte hoch 124 x 152, breit 240 x 110, Rand ringsum MARGIN Pixel.
import bpy, sys, math, random
import numpy as np
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
STYLE, FORMAT, OUT = args[0], args[1], args[2]
PERCENT = int(args[3]) if len(args) > 3 else 100
SAMPLES = int(args[4]) if len(args) > 4 else 128
W, H = (12.4, 15.2) if FORMAT == "hoch" else (24.0, 11.0)
SIMPLE = STYLE.endswith("Einfach")  # 21.12.2026: schlichter Rand ohne Schmuck (Wunsch des Nutzers)
MARGIN = 0.8 if SIMPLE else 2.4
R = 1.0
rnd = random.Random(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection


# ---------------------------------------------------------------- Material
def srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def metal(name, light, dark, rough=0.2, bump=0.05, metallic=1.0, bump_scale=6.0, ao=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    a = n.new("ShaderNodeAmbientOcclusion")
    a.inputs["Distance"].default_value = ao
    a.samples = 8
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (*srgb(dark), 1)
    ramp.color_ramp.elements[1].position = 0.85
    ramp.color_ramp.elements[1].color = (*srgb(light), 1)
    l.new(a.outputs["AO"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], p.inputs["Base Color"])
    if bump:
        t = n.new("ShaderNodeTexNoise")
        t.inputs["Scale"].default_value = bump_scale
        t.inputs["Detail"].default_value = 5
        co = n.new("ShaderNodeTexCoord")
        l.new(co.outputs["Object"], t.inputs["Vector"])
        b = n.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump
        b.inputs["Distance"].default_value = 0.3
        l.new(t.outputs["Fac"], b.inputs["Height"])
        l.new(b.outputs["Normal"], p.inputs["Normal"])
    return m


def gem_mat(name, glow=0.5):
    """Farbe je Facette aus dem Farbattribut 'facet'."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    at = n.new("ShaderNodeVertexColor")
    at.layer_name = "facet"
    l.new(at.outputs["Color"], p.inputs["Base Color"])
    l.new(at.outputs["Color"], p.inputs["Emission Color"])
    p.inputs["Emission Strength"].default_value = glow
    p.inputs["Roughness"].default_value = 0.06
    p.inputs["Metallic"].default_value = 0.35
    p.inputs["Coat Weight"].default_value = 1.0
    p.inputs["Coat Roughness"].default_value = 0.02
    return m


def glow_mat(name, color, strength):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*srgb(color), 1)
    p.inputs["Emission Color"].default_value = (*srgb(color), 1)
    p.inputs["Emission Strength"].default_value = strength
    return m


# ---------------------------------------------------------------- Geometrie
def obj(name, verts, faces, mat, smooth=35):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.materials.append(mat)
    me.validate()
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.set_sharp_from_angle(angle=math.radians(smooth))
    o = bpy.data.objects.new(name, me)
    col.objects.link(o)
    # Normalen nach aussen
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return o


def rect_path(off, step=0.12, r=None):
    """Punkte + Normalen auf dem abgerundeten Rechteck, off = Abstand nach aussen."""
    w, h, r = W / 2 + off, H / 2 + off, max((R if r is None else r) + off, 0.15)
    pts = []
    arcs = [((w - r, h - r), 0), ((-w + r, h - r), 90), ((-w + r, -h + r), 180), ((w - r, -h + r), 270)]
    for i, (c, a0) in enumerate(arcs):
        for k in range(13):
            a = math.radians(a0 + 90 * k / 12)
            pts.append((Vector((c[0] + r * math.cos(a), c[1] + r * math.sin(a), 0)), Vector((math.cos(a), math.sin(a), 0))))
        c2, a2 = arcs[(i + 1) % 4]
        s = pts[-1][0]
        e = Vector((c2[0] + r * math.cos(math.radians(a2)), c2[1] + r * math.sin(math.radians(a2)), 0))
        n = pts[-1][1]
        cnt = max(int((e - s).length / step), 1)
        for k in range(1, cnt):
            pts.append((s.lerp(e, k / cnt), n))
    return pts


def sweep(name, path, profile, mat, smooth=35, closed_profile=True):
    n, m = len(path), len(profile)
    verts = [p + nn * o + Vector((0, 0, z)) for p, nn in path for o, z in profile]
    faces = []
    for i in range(n):
        for j in range(m if closed_profile else m - 1):
            a, b = i * m + j, i * m + (j + 1) % m
            c, d = ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j
            faces.append((a, b, c, d))
    return obj(name, verts, faces, mat, smooth)


def tube(name, pts, rad, mat, sides=12, flat=1.0, smooth=50, ridge=0.0, ridges=0, spin=0.0):
    """Schlauch entlang pts mit Radius rad(t). flat = Höhe (z) im Verhältnis zur Breite."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    verts, faces = [], []
    for i, p in enumerate(pts):
        t = i / (n - 1)
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
        up = side.cross(d).normalized()
        r = max(rad(t), 0.002)
        if ridges:
            r *= 1 + ridge * (abs(math.sin(t * math.pi * ridges)) - 0.5)
        for k in range(sides):
            a = 2 * math.pi * k / sides + spin
            verts.append(p + side * math.cos(a) * r + up * math.sin(a) * r * flat)
    for i in range(n - 1):
        for k in range(sides):
            faces.append((i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k))
    faces.append(tuple(range(sides)))
    faces.append(tuple((n - 1) * sides + k for k in range(sides)))
    return obj(name, verts, faces, mat, smooth)


def bez(p0, p1, p2, p3, n=28):
    p0, p1, p2, p3 = map(Vector, (p0, p1, p2, p3))
    out = []
    for i in range(n + 1):
        t = i / n
        out.append(p0 * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + p3 * t ** 3)
    return out


def rope(off, z, r, turns_per, mat, strands=2, rr=None):
    """Gedrehtes Seil rings um den Rahmen."""
    path = rect_path(off, 0.05)
    L = [0.0]
    for i in range(1, len(path)):
        L.append(L[-1] + (path[i][0] - path[i - 1][0]).length)
    total = L[-1] + (path[0][0] - path[-1][0]).length
    turns = round(total * turns_per)
    for s in range(strands):
        cen = []
        for (p, nn), d in zip(path, L):
            a = 2 * math.pi * (turns * d / total + s / strands)
            cen.append(p + nn * math.cos(a) * r + Vector((0, 0, z + math.sin(a) * r)))
        n, k = len(cen), 8
        verts, faces = [], []
        for i in range(n):
            d = (cen[(i + 1) % n] - cen[i - 1]).normalized()
            side = d.cross(Vector((0, 0, 1))).normalized()
            up = side.cross(d)
            for q in range(k):
                a = 2 * math.pi * q / k
                verts.append(cen[i] + (side * math.cos(a) + up * math.sin(a)) * (rr or r))
            for q in range(k):
                faces.append((i * k + q, i * k + (q + 1) % k, ((i + 1) % n) * k + (q + 1) % k, ((i + 1) % n) * k + q))
        obj("Seil", verts, faces, mat, 60)


def ball(p, r, mat, sz=1.0):
    vs, fs = [], []
    a, b = 16, 10
    for i in range(b + 1):
        for k in range(a):
            th, ph = math.pi * i / b, 2 * math.pi * k / a
            vs.append(Vector(p) + Vector((math.sin(th) * math.cos(ph) * r, math.sin(th) * math.sin(ph) * r, math.cos(th) * r * sz)))
    for i in range(b):
        for k in range(a):
            fs.append((i * a + k, i * a + (k + 1) % a, (i + 1) * a + (k + 1) % a, (i + 1) * a + k))
    return obj("Perle", vs, fs, mat, 60)


SHAPES = {}


def outline(kind, n=16):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        x, y = math.cos(a), math.sin(a)
        if kind == "marquise":
            y = math.copysign(abs(y) ** 1.0, y)
            x = x * (1 - 0.42 * abs(y) ** 1.6) * 0.62
        elif kind == "tropfen":  # Spitze oben
            x = x * (1 - 0.55 * max(y, 0) ** 1.3) * 0.72
        elif kind == "kissen":
            f = 1 / (abs(x) ** 4 + abs(y) ** 4) ** 0.25
            x, y = x * f * 0.86, y * f * 0.86
        pts.append(Vector((x, y, 0)))
    return pts


def gem(kind, pos, size, rot, colors, mat, setting=None, n=16, height=0.55, bezel=0.16, prongs=0, stretch=(1, 1)):
    """Geschliffener Stein: Rundiste, Krone, Tafel. colors = [tief, mittel, hell, funkeln]"""
    base = [Vector((q.x * stretch[0], q.y * stretch[1], 0)) for q in outline(kind, n)]
    half = [(base[i] + base[(i + 1) % n]) / 2 for i in range(n)]
    M = Matrix.Translation(Vector(pos)) @ Matrix.Rotation(math.radians(rot), 4, "Z")
    s, h = size, size * height
    vs, fs = [], []
    rings = [(base, 1.0, 0.0), (base, 1.0, 0.10), (half, 0.80, 0.52), (base, 0.56, 0.86), (half, 0.40, 1.0)]
    for ring, sc, z in rings:
        for p in ring:
            vs.append(M @ Vector((p.x * s * sc, p.y * s * sc, z * h)))
    for i in range(n):
        j = (i + 1) % n
        fs.append((i, j, n + j, n + i))
        fs += [(n + i, n + j, 2 * n + i), (n + j, 2 * n + j, 2 * n + i)]
        fs += [(2 * n + i, 2 * n + j, 3 * n + j), (3 * n + i, 2 * n + i, 3 * n + j)]
        fs += [(3 * n + i, 3 * n + j, 4 * n + i), (3 * n + j, 4 * n + j, 4 * n + i)]
    fs.append(tuple(4 * n + i for i in range(n)))
    o = obj("Stein", vs, fs, mat, 0)
    me = o.data
    attr = me.color_attributes.new("facet", "FLOAT_COLOR", "CORNER")
    C = [Vector(srgb(c)) for c in colors]
    lightdir = Vector((-0.5, 0.75, 0))
    for poly in me.polygons:
        c = poly.center - Vector(pos)
        d = Vector((c.x, c.y, 0))
        k = 0.5 - 0.42 * (d.normalized().dot(lightdir) if d.length > 1e-4 else 0)  # unten hell, oben tief (Lichtbrechung)
        k = min(max(k + rnd.uniform(-0.28, 0.28), 0), 1)
        colr = C[0].lerp(C[1], k * 2) if k < 0.5 else C[1].lerp(C[2], (k - 0.5) * 2)
        if len(poly.vertices) == n:
            colr = C[1].lerp(C[2], 0.22)
        elif rnd.random() < 0.09:
            colr = C[3]
        for li in poly.loop_indices:
            attr.data[li].color = (*colr, 1)
    if setting:
        path = []
        for i in range(n * 4):
            f = i / 4
            a, b = base[int(f)], base[(int(f) + 1) % n]
            path.append(a.lerp(b, f % 1) * s)
        pn = []
        for i, p in enumerate(path):
            t = path[(i + 1) % len(path)] - path[i - 1]
            nn = Vector((t.y, -t.x, 0)).normalized()
            pn.append((M @ p, (M.to_3x3() @ nn).normalized()))
        b = bezel * max(size, 0.35) + 0.05
        prof = [(-0.04, -0.35), (-0.04, h * 0.30), (b * 0.25, h * 0.42), (b * 0.7, h * 0.36), (b, h * 0.12), (b * 1.15, -0.35)]
        sweep("Fassung", pn, prof, setting, 40)
        for q in range(prongs):
            i = int((q + 0.5) * len(pn) / prongs)
            p, nn = pn[i]
            ball(p + nn * b * 0.12 + Vector((0, 0, h * 0.42)), b * 0.62, setting, 0.9)
    return o


def blade(p0, p1, p2, p3, width, mat, z=0.0, flat=0.55, n=26, tip=0.02, base=0.55, sides=4):
    """Klinge/Feder mit Mittelgrat: breit in der Mitte, spitz am Ende."""
    pts = [q + Vector((0, 0, z)) for q in bez(p0, p1, p2, p3, n)]
    f = lambda t: width * (base + (1 - base) * math.sin(min(t / 0.35, 1) * math.pi / 2)) * (1 - max(t - 0.35, 0) / 0.65) ** 0.8 + tip
    return tube("Klinge", pts, f, mat, sides, flat, 30)


def spiral(center, r0, turns, start, direction, width, mat, z=0.3, lead=None):
    """Ranke: läuft von aussen in eine Schnecke."""
    pts = []
    n = 60
    for i in range(n + 1):
        t = i / n
        r = r0 * (1 - t) ** 0.85 + 0.03
        a = math.radians(start) + direction * turns * 2 * math.pi * t
        pts.append(Vector((center[0] + r * math.cos(a), center[1] + r * math.sin(a), z + 0.12 * t)))
    if lead:
        first = pts[0]
        d = (pts[0] - pts[1]).normalized()
        pts = bez(Vector(lead), Vector(lead).lerp(first, 0.4), first + d * 0.6, first, 24)[:-1] + pts
    tube("Ranke", pts, lambda t: width * (0.35 + 0.65 * math.sin(math.pi * min(t * 1.15, 1) ** 0.8)) + 0.02, mat, 10, 0.9, 60)
    ball(pts[-1], width * 1.25, mat)


def along_path(off, spacing):
    """Gleichmässige Punkte (Ort, Normale, Tangente, Nummer, Anzahl) rings um den Rahmen."""
    path = rect_path(off, 0.02)
    L = [0.0]
    for i in range(1, len(path)):
        L.append(L[-1] + (path[i][0] - path[i - 1][0]).length)
    total = L[-1] + (path[0][0] - path[-1][0]).length
    cnt = max(round(total / spacing), 4)
    cnt += cnt % 2
    i = 0
    for q in range(cnt):
        t = total * (q + 0.5) / cnt
        while i < len(L) - 1 and L[i] < t:
            i += 1
        p, nn = path[i]
        yield p, nn, Vector((-nn.y, nn.x, 0)), q, cnt


def mirror_all():
    for x in (1, -1):
        for y in (1, -1):
            yield x, y


# ---------------------------------------------------------------- Stile
def rail(mat_out, mat_in, channel, zc=0.32):
    """Grundleiste: äusserer Wulst, Kanal, innere Lippe."""
    path = rect_path(0, 0.2)
    sweep("Rueckseite", path, [(-0.62, -0.3), (-0.62, 0.05), (0.46, 0.05), (0.46, -0.3)], channel, 20)
    sweep("Aussen", path, [(0.14, 0.0), (0.14, 0.36), (0.20, 0.50), (0.32, 0.56), (0.44, 0.48), (0.50, 0.30), (0.50, -0.3), (0.14, -0.3)], mat_out, 40)
    sweep("Innen", path, [(-0.66, -0.3), (-0.66, 0.18), (-0.60, 0.32), (-0.50, 0.36), (-0.42, 0.28), (-0.40, 0.0), (-0.40, -0.3)], mat_in, 40)


def style_limited():
    gold = metal("Gold", "#FFB01F", "#5A1E02", 0.2, 0.04)
    pale = metal("Hellgold", "#FFD873", "#8A4306", 0.2, 0.02)
    enamel = metal("Rubinlack", "#C4002F", "#25000A", 0.12, 0.0, 0.3, ao=0.4)
    ruby = gem_mat("Rubin", 0.22)
    RC = ["#4A0010", "#D6002E", "#FF3D62", "#FFD9E0"]
    DC = ["#7FB9E8", "#D9F2FF", "#FFFFFF", "#FFFFFF"]
    dia = gem_mat("Diamant", 0.45)
    rail(gold, pale, enamel)
    rope(0.60, 0.16, 0.085, 1.5, pale)
    hw, hh = W / 2, H / 2
    # Goldranke im roten Kanal: Welle mit Blättern
    pts = list(along_path(-0.13, 0.09))
    waves = round(len(pts) * 0.09 / 1.5)
    wave = [p + nn * 0.17 * math.sin(2 * math.pi * waves * q / cnt) + Vector((0, 0, 0.13)) for p, nn, t, q, cnt in pts]
    tube("Welle", wave + wave[:1], lambda t: 0.05, pale, 8, 1, 60)
    for p, nn, t, q, cnt in along_path(-0.13, 0.75):
        s = 1 if q % 2 == 0 else -1
        blade(p + nn * 0.02 * s, p + t * 0.12 - nn * s * 0.14, p + t * 0.3 - nn * s * 0.2, p + t * 0.52 - nn * s * 0.05, 0.085, gold, 0.14)
        ball(p - nn * s * 0.12 + Vector((0, 0, 0.12)), 0.085, pale)
    for sx, sy in mirror_all():
        c = Vector((sx * (hw - 0.12), sy * (hh - 0.12), 0))
        # Krallen, die den Eckstein greifen und an den Leisten entlangfegen
        for ax, ay in ((1, 0), (0, 1)):
            along = Vector((-sx * ax, -sy * ay, 0))
            out = Vector((sx * ay, sy * ax, 0))
            blade(c + out * 0.35, c + out * 1.15 + along * 0.7, c + along * 2.0 + out * 0.75, c + along * 3.5 + out * 0.42, 0.36, gold, 0.55)
            blade(c + out * 0.2, c + out * 0.75 + along * 0.7, c + along * 1.5 + out * 0.45, c + along * 2.5 + out * 0.02, 0.24, pale, 0.85)
            blade(c + along * 0.3 - out * 0.1, c + along * 0.9 - out * 0.7, c + along * 1.5 - out * 0.8, c + along * 2.3 - out * 0.55, 0.22, gold, 0.45)
            # Dorn nach aussen
            blade(c + out * 0.3 + along * 0.5, c + out * 0.9 + along * 0.7, c + out * 1.2 + along * 0.95, c + out * 1.35 + along * 1.55, 0.22, pale, 0.42)
        d = Vector((sx, sy, 0)).normalized()
        blade(c + d * 0.4, c + d * 0.9, c + d * 1.4, c + d * 2.0, 0.42, gold, 0.42, 0.6, base=1.0)
        gem("kissen", c + Vector((0, 0, 0.72)), 0.86, 45, RC, ruby, gold, 16, 0.62, prongs=4)
    # Krone oben: grosser Tropfen-Rubin mit Schwingen
    top = Vector((0, hh + 0.05, 0))
    for s in (1, -1):
        for i, (L, up, wd) in enumerate([(4.4, 0.45, 0.42), (3.9, 1.05, 0.42), (3.2, 1.5, 0.42), (2.4, 1.8, 0.40), (1.55, 1.98, 0.36)]):
            blade(top + Vector((s * 0.45, 0.0, 0)), top + Vector((s * L * 0.4, -0.15 + up * 0.15, 0)), top + Vector((s * L * 0.8, up * 0.35, 0)),
                  top + Vector((s * L, up, 0)), wd, gold if i % 2 == 0 else pale, 0.5 + i * 0.11)
        blade(top + Vector((s * 0.4, -0.2, 0)), top + Vector((s * 1.2, -0.75, 0)), top + Vector((s * 2.0, -0.75, 0)), top + Vector((s * 2.7, -0.42, 0)), 0.2, pale, 0.5)
        gem("rund", top + Vector((s * 1.35, 0.02, 1.05)), 0.27, 0, DC, dia, gold, 12, 0.6)
        gem("rund", top + Vector((s * 2.1, 0.02, 0.92)), 0.19, 0, DC, dia, gold, 12, 0.6)
    gem("tropfen", top + Vector((0, 0.12, 1.15)), 1.12, 0, RC, ruby, gold, 20, 0.55, prongs=5)
    gem("marquise", top + Vector((0, 1.52, 0.75)), 0.52, 0, RC, ruby, gold, 16, 0.6)
    # unten
    bot = Vector((0, -hh - 0.02, 0))
    for s in (1, -1):
        for L, up, wd, z in [(2.7, 0.25, 0.28, 0.5), (1.8, 0.75, 0.27, 0.7)]:
            blade(bot + Vector((s * 0.3, 0, 0)), bot + Vector((s * L * 0.4, 0.1, 0)), bot + Vector((s * L * 0.8, -up * 0.4, 0)), bot + Vector((s * L, -up, 0)), wd, gold if z < 0.6 else pale, z)
        gem("rund", bot + Vector((s * 1.05, 0.05, 0.85)), 0.2, 0, DC, dia, gold, 12, 0.6)
    gem("marquise", bot + Vector((0, 0, 0.85)), 0.72, 90, RC, ruby, gold, 20, 0.6)
    # Seiten
    for s in (1, -1):
        m = Vector((s * (hw - 0.02), 0, 0))
        for u in (1, -1):
            blade(m + Vector((0, u * 0.2, 0)), m + Vector((s * 0.35, u * 0.7, 0)), m + Vector((s * 0.3, u * 1.3, 0)), m + Vector((0, u * 2.0, 0)), 0.25, gold, 0.5)
        gem("marquise", m + Vector((0, 0, 0.72)), 0.62, 0, RC, ruby, gold, 20, 0.6)


def crystal(p, d, length, r, colors, mat, tilt=0.5, sides=6):
    """Kristallspitze, wächst von p in Richtung d."""
    d = Vector((d[0], d[1], tilt)).normalized()
    side = d.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(d)
    a0 = rnd.uniform(0, 1)
    vs = []
    off = side * rnd.uniform(-0.2, 0.2) * r + up * rnd.uniform(-0.2, 0.2) * r
    for f, rr in ((0, 0.72), (0.70, 1.0)):
        for k in range(sides):
            a = 2 * math.pi * (k + a0) / sides
            vs.append(Vector(p) + d * length * (f + (0.07 * math.sin(k * 2.3) if f else 0)) + (side * math.cos(a) + up * math.sin(a)) * r * rr)
    vs.append(Vector(p) + d * length + off)
    fs = [tuple(range(sides))]
    for k in range(sides):
        j = (k + 1) % sides
        fs += [(k, j, sides + j, sides + k), (sides + k, sides + j, 2 * sides)]
    o = obj("Kristall", vs, fs, mat, 0)
    attr = o.data.color_attributes.new("facet", "FLOAT_COLOR", "CORNER")
    C = [Vector(srgb(c)) for c in colors]
    for poly in o.data.polygons:
        k = min(max(0.42 - 0.35 * poly.normal.x + 0.2 * poly.normal.y + rnd.uniform(-0.2, 0.2), 0), 1)
        for li, vi in zip(poly.loop_indices, poly.vertices):
            f = (o.data.vertices[vi].co - Vector(p)).dot(d) / length
            q = min(max(k * 0.6 + f * 0.5, 0), 1)
            c = C[0].lerp(C[1], q * 2) if q < 0.5 else C[1].lerp(C[2], (q - 0.5) * 2)
            attr.data[li].color = (*c, 1)
    return o


def style_season():
    steel = metal("Platin", "#F2F6FF", "#2A2468", 0.2, 0.02)
    dark = metal("Nachtstahl", "#5A48B8", "#0C0628", 0.2, 0.05)
    chan = metal("Kanal", "#2A1470", "#05020F", 0.25, 0.05)
    cry = gem_mat("Amethyst", 0.26)
    ice = gem_mat("Eis", 0.32)
    AM = ["#1E0466", "#7A1FF0", "#D79BFF", "#FFFFFF"]
    IC = ["#034C9E", "#12B4F5", "#A8F4FF", "#FFFFFF"]
    rail(steel, steel, chan)
    # eingelassene Amethyste, dazwischen kleine Eissteine in Stahl
    for p, nn, t, q, cnt in along_path(-0.13, 0.92):
        rot = math.degrees(math.atan2(nn.y, nn.x))
        gem("kissen", p + Vector((0, 0, 0.06)), 0.42, rot, AM, cry, None, 12, 0.62, stretch=(0.58, 0.98))
        gem("kissen", p + t * 0.46 + Vector((0, 0, 0.12)), 0.13, rot + 45, IC, ice, dark, 8, 0.8)
    hw, hh = W / 2, H / 2

    def cluster(c, main, spread, count, L, r, z=0.35):
        for i in range(count):
            f = (i / (count - 1) - 0.5) * 2 if count > 1 else 0
            a = main + math.radians(f * spread + rnd.uniform(-6, 6))
            ln = L * (1 - 0.52 * abs(f) ** 1.2) * rnd.uniform(0.88, 1.12)
            d = (math.cos(a), math.sin(a))
            use, m = (IC, ice) if i % 4 == 1 else (AM, cry)
            crystal(Vector(c) + Vector((d[0] * 0.15, d[1] * 0.15, z + rnd.uniform(-0.1, 0.15) + (0.35 if abs(f) < 0.3 else 0))), d, ln, r * (1 - 0.35 * abs(f)), use, m, rnd.uniform(0.12, 0.5))

    for sx, sy in mirror_all():
        c = Vector((sx * (hw - 0.15), sy * (hh - 0.15), 0))
        diag = math.atan2(sy, sx)
        cluster(c, diag, 118, 9, 2.15, 0.40)
        for ax, ay in ((1, 0), (0, 1)):
            along = Vector((-sx * ax, -sy * ay, 0))
            out = Vector((sx * ay, sy * ax, 0))
            blade(c + out * 0.25, c + out * 0.85 + along * 0.8, c + along * 2.2 + out * 0.6, c + along * 3.6 + out * 0.35, 0.34, steel, 0.5)
            blade(c - out * 0.2, c - out * 0.75 + along * 0.8, c + along * 1.6 - out * 0.75, c + along * 2.6 - out * 0.5, 0.24, dark, 0.45)
            for k, (q, ln) in enumerate([(1.35, 0.95), (2.0, 0.7)]):
                a = math.atan2((out * 0.9 + along * 0.5).y, (out * 0.9 + along * 0.5).x)
                crystal(c + along * q + out * 0.25 + Vector((0, 0, 0.35)), (math.cos(a), math.sin(a)), ln, 0.24 - k * 0.04, IC if k else AM, ice if k else cry, 0.35)
        gem("kissen", c + Vector((0, 0, 0.85)), 0.70, 45, IC, ice, steel, 16, 0.6, prongs=4)
    top = Vector((0, hh + 0.05, 0))
    cluster(top + Vector((0, 0.1, 0)), math.pi / 2, 78, 13, 1.95, 0.44)
    for s in (1, -1):
        blade(top + Vector((s * 0.4, 0, 0)), top + Vector((s * 1.4, -0.35, 0)), top + Vector((s * 2.6, 0.2, 0)), top + Vector((s * 3.7, 0.5, 0)), 0.36, steel, 0.6)
        blade(top + Vector((s * 0.4, -0.15, 0)), top + Vector((s * 1.2, -0.8, 0)), top + Vector((s * 2.0, -0.7, 0)), top + Vector((s * 2.9, -0.4, 0)), 0.24, dark, 0.5)
        gem("rund", top + Vector((s * 1.45, 0.0, 1.0)), 0.25, 0, IC, ice, steel, 12, 0.6)
    gem("marquise", top + Vector((0, 0.0, 1.15)), 0.86, 90, IC, ice, steel, 20, 0.6, prongs=4)
    bot = Vector((0, -hh - 0.02, 0))
    cluster(bot, -math.pi / 2, 78, 7, 1.35, 0.32)
    for s in (1, -1):
        blade(bot + Vector((s * 0.3, 0, 0)), bot + Vector((s * 1.1, 0.3, 0)), bot + Vector((s * 2.0, -0.1, 0)), bot + Vector((s * 2.9, -0.35, 0)), 0.3, steel, 0.55)
    gem("marquise", bot + Vector((0, 0.05, 0.95)), 0.62, 90, IC, ice, steel, 20, 0.6)
    for s in (1, -1):
        m = Vector((s * (hw - 0.02), 0, 0))
        cluster(m, 0 if s > 0 else math.pi, 86, 5, 0.95, 0.24)
        gem("marquise", m + Vector((0, 0, 0.72)), 0.55, 0, IC, ice, steel, 20, 0.6)


def style_skelett():
    bone = metal("Knochen", "#F3E3BE", "#5A3512", 0.42, 0.22, 0.0, 5.0, 1.0)
    old = metal("AlterKnochen", "#D9BE8C", "#3E220A", 0.5, 0.3, 0.0, 7.0, 1.0)
    bronze = metal("Bronze", "#D9843A", "#2A1005", 0.25, 0.08)
    leather = metal("Grund", "#3A2413", "#0B0502", 0.6, 0.4, 0.0, 9.0, 0.6)
    tox = gem_mat("Giftstein", 0.5)
    TC = ["#0E4A08", "#58D916", "#D8FF7A", "#FFFFFF"]
    hw, hh = W / 2, H / 2
    path0 = rect_path(0, 0.2)
    sweep("Grund", path0, [(-0.62, -0.3), (-0.62, 0.12), (-0.5, 0.22), (0.4, 0.22), (0.52, 0.12), (0.52, -0.3)], leather, 40)
    sweep("Bronzekante", path0, [(-0.70, -0.3), (-0.70, 0.22), (-0.62, 0.32), (-0.52, 0.28), (-0.48, -0.3)], bronze, 40)
    sweep("Bronzekante", path0, [(0.42, -0.3), (0.44, 0.24), (0.54, 0.30), (0.62, 0.2), (0.62, -0.3)], bronze, 40)
    # Wirbelsäule: Wirbel dicht an dicht
    path = rect_path(-0.05, 0.02)
    L = [0.0]
    for i in range(1, len(path)):
        L.append(L[-1] + (path[i][0] - path[i - 1][0]).length)
    total = L[-1] + 0.02
    cnt = round(total / 0.74)
    for q in range(cnt):
        target = total * (q + 0.5) / cnt
        i = min(range(len(L)), key=lambda k: abs(L[k] - target))
        p, nn = path[i]
        t = Vector((-nn.y, nn.x, 0))
        o = Vector((0, 0, 0.32))
        tube("Wirbel", [p - t * 0.27 + o, p - t * 0.18 + o, p + o, p + t * 0.18 + o, p + t * 0.27 + o],
             lambda x: 0.21 + 0.10 * abs(2 * x - 1) ** 2, bone, 14, 1.0, 60)
        for s in (1, -1):  # Rippen-Fortsätze
            tube("Fortsatz", bez(p + nn * s * 0.12 + o, p + nn * s * 0.32 + o + Vector((0, 0, 0.12)), p + nn * s * 0.46 + t * 0.1 + o, p + nn * s * 0.60 + t * 0.22 + Vector((0, 0, 0.26)), 10),
                 lambda x: 0.105 * (1 - 0.55 * x), bone, 10, 1, 60)
        ball(p + Vector((0, 0, 0.62)), 0.115, old, 1.1)

    def horn(p0, p1, p2, p3, w, z=0.5, ridges=9, m=bone):
        pts = [q + Vector((0, 0, z)) for q in bez(p0, p1, p2, p3, 70)]
        tube("Horn", pts, lambda t: w * (1 - t) ** 0.72 + 0.015, m, 16, 0.95, 70, 0.13, ridges)

    def cap(p, d, r):
        d = Vector(d).normalized()
        tube("Kappe", [Vector(p) - d * 0.16, Vector(p) - d * 0.12, Vector(p) + d * 0.12, Vector(p) + d * 0.16], lambda t: r * (1.0 if 0.2 < t < 0.8 else 0.9), bronze, 18, 1, 40)

    for sx, sy in mirror_all():
        c = Vector((sx * (hw - 0.12), sy * (hh - 0.12), 0))
        for ax, ay in ((1, 0), (0, 1)):
            along = Vector((-sx * ax, -sy * ay, 0))
            out = Vector((sx * ay, sy * ax, 0))
            horn(c + out * 0.15 + along * 0.3, c + out * 1.35 + along * 0.7, c + out * 1.55 + along * 2.1, c + out * 0.75 + along * 3.5, 0.46, 0.55)
            cap(c + out * 0.62 + along * 0.52 + Vector((0, 0, 0.55)), out * 1.2 + along * 0.45, 0.47)
            horn(c - out * 0.1 + along * 0.4, c - out * 0.7 + along * 0.9, c - out * 0.85 + along * 1.5, c - out * 0.55 + along * 2.2, 0.24, 0.5, 5, old)
        d = Vector((sx, sy, 0)).normalized()
        horn(c + d * 0.4, c + d * 1.0, c + d * 1.5, c + d * 2.05, 0.44, 0.45, 5)
        cap(c + d * 0.92 + Vector((0, 0, 0.45)), d, 0.42)
        gem("rund", c + Vector((0, 0, 0.9)), 0.74, 20, TC, tox, bronze, 16, 0.65, prongs=6)
    top = Vector((0, hh, 0))
    for s in (1, -1):
        horn(top + Vector((s * 0.35, 0.1, 0)), top + Vector((s * 1.6, -0.3, 0)), top + Vector((s * 3.3, 0.1, 0)), top + Vector((s * 3.3, 1.75, 0)), 0.56, 0.7, 11)
        cap(top + Vector((s * 0.98, -0.02, 0.72)), Vector((s, -0.12, 0)), 0.60)
        horn(top + Vector((s * 0.3, 0.3, 0)), top + Vector((s * 0.9, 0.6, 0)), top + Vector((s * 1.6, 0.8, 0)), top + Vector((s * 1.75, 1.7, 0)), 0.34, 0.6, 6, old)
        for k in range(3):  # Reisszähne nach innen
            x = s * (0.75 + k * 0.5)
            horn(top + Vector((x, -0.35, 0)), top + Vector((x, -0.6, 0)), top + Vector((x - s * 0.05, -0.8, 0)), top + Vector((x - s * 0.12, -1.12 + k * 0.14, 0)), 0.20 - k * 0.025, 0.45, 0)
    gem("tropfen", top + Vector((0, 0.18, 1.05)), 0.98, 0, TC, tox, bronze, 20, 0.6, prongs=5)
    bot = Vector((0, -hh, 0))
    for s in (1, -1):
        horn(bot + Vector((s * 0.3, 0, 0)), bot + Vector((s * 1.0, 0.25, 0)), bot + Vector((s * 2.0, 0.1, 0)), bot + Vector((s * 2.5, -1.0, 0)), 0.40, 0.65, 8)
        cap(bot + Vector((s * 0.75, 0.09, 0.66)), Vector((s, 0.15, 0)), 0.42)
    gem("marquise", bot + Vector((0, 0, 0.95)), 0.68, 90, TC, tox, bronze, 20, 0.6)
    for s in (1, -1):
        m = Vector((s * (hw - 0.02), 0, 0))
        for u in (1, -1):
            horn(m + Vector((0, u * 0.25, 0)), m + Vector((s * 0.7, u * 0.5, 0)), m + Vector((s * 0.95, u * 1.1, 0)), m + Vector((s * 0.6, u * 1.9, 0)), 0.27, 0.55, 6)
        gem("rund", m + Vector((0, 0, 0.85)), 0.46, 0, TC, tox, bronze, 14, 0.6)


def polished(name, light, mid, dark, rough=0.16, metallic=1.0, bands=0.022):
    """Glattes Metall mit weichen, schrägen Lichtbahnen quer über die ganze Karte."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    co = n.new("ShaderNodeTexCoord")
    w = n.new("ShaderNodeTexWave")
    w.wave_type, w.bands_direction, w.wave_profile = "BANDS", "DIAGONAL", "SIN"
    w.inputs["Scale"].default_value = bands
    w.inputs["Distortion"].default_value = 0.6
    w.inputs["Detail"].default_value = 0
    l.new(co.outputs["Object"], w.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.05, (*srgb(dark), 1)
    e[1].position, e[1].color = 0.95, (*srgb(light), 1)
    x = e.new(0.5)
    x.color = (*srgb(mid), 1)
    l.new(w.outputs["Color"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], p.inputs["Base Color"])
    return m


def style_einfach(outer, inlay, lip):
    path = rect_path(0, 0.1)
    sweep("Grund", path, [(-0.50, -0.3), (-0.50, 0.02), (0.40, 0.02), (0.40, -0.3)], inlay, 20)
    arc = [(0.20 + 0.25 * math.cos(math.radians(a)), 0.34 * math.sin(math.radians(a)) + 0.06) for a in range(0, 181, 12)]
    sweep("Aussen", path, [(0.45, -0.3)] + arc + [(-0.05, -0.3)], outer, 60)
    arc = [(-0.18 + 0.12 * math.cos(math.radians(a)), 0.13 * math.sin(math.radians(a)) + 0.03) for a in range(0, 181, 15)]
    sweep("Farblinie", path, [(-0.06, -0.3)] + arc + [(-0.30, -0.3)], inlay, 60)
    arc = [(-0.41 + 0.10 * math.cos(math.radians(a)), 0.20 * math.sin(math.radians(a)) + 0.05) for a in range(0, 181, 15)]
    sweep("Innen", path, [(-0.31, -0.3)] + arc + [(-0.51, -0.3)], lip, 60)


def style_limited_einfach():
    g = polished("Gold", "#FFE9A0", "#FFC945", "#EFA01C")
    style_einfach(g, polished("Rubinlack", "#E0104A", "#CF0A40", "#BB0636", 0.14, 0.3), g)


def style_season_einfach():
    g = polished("Silber", "#FFFFFF", "#E2E9FF", "#B4C1EC")
    style_einfach(g, polished("Violett", "#8F3BFF", "#7F2BF5", "#6E1FE0", 0.14, 0.3), g)


def style_skelett_einfach():
    b = polished("Elfenbein", "#EFE2C2", "#E2D0A6", "#CDB586", 0.35, 0.0)
    style_einfach(b, polished("Gruen", "#6FC21E", "#60B016", "#529C10", 0.14, 0.2), polished("Bronze", "#F0A860", "#B86B28", "#7A3E12"))


# ---------------------------------------------------------------- 22.12.2026: verfeinerte Prunk-Rahmen ("krass", weniger
# Kleinkram, grössere klare Formen, damit sie auch auf der kleinen Karte lesbar sind) + Weihnachten
def rail_krass(outer, inlay, lip):
    path = rect_path(0, 0.08)
    sweep("Grund", path, [(-0.62, -0.3), (-0.62, 0.05), (0.40, 0.05), (0.40, -0.3)], inlay, 20)
    arc = [(0.30 + 0.27 * math.cos(math.radians(a)), 0.44 * math.sin(math.radians(a)) + 0.08) for a in range(0, 181, 10)]
    sweep("Aussen", path, [(0.57, -0.3)] + arc + [(0.03, -0.3)], outer, 60)
    arc = [(-0.53 + 0.14 * math.cos(math.radians(a)), 0.30 * math.sin(math.radians(a)) + 0.08) for a in range(0, 181, 12)]
    sweep("Innen", path, [(-0.39, -0.3)] + arc + [(-0.67, -0.3)], lip, 60)


def corners():
    for sx, sy in mirror_all():
        c = Vector((sx * (W / 2 - 0.1), sy * (H / 2 - 0.1), 0))
        yield c, Vector((sx, sy, 0)).normalized(), [(Vector((-sx, 0, 0)), Vector((0, sy, 0))), (Vector((0, -sy, 0)), Vector((sx, 0, 0)))]


def style_limited_krass():
    gold = polished("Gold", "#FFE48A", "#FFB81F", "#D87A06", 0.17)
    pale = polished("Hellgold", "#FFF6CF", "#FFDB73", "#E9A02C", 0.15)
    enamel = polished("Rubinlack", "#D90640", "#A8022F", "#6E001E", 0.12, 0.3)
    ruby, dia = gem_mat("Rubin", 0.3), gem_mat("Diamant", 0.5)
    RC = ["#5A0012", "#E2002F", "#FF4A6C", "#FFE3E8"]
    DC = ["#8CC4F0", "#DDF4FF", "#FFFFFF", "#FFFFFF"]
    rail_krass(gold, enamel, pale)
    for p, nn, t, q, cnt in along_path(-0.17, 1.5):
        gem("rund", p + Vector((0, 0, 0.12)), 0.15, 0, DC, dia, pale, 10, 0.7)
    for c, d, arms in corners():
        for along, out in arms:
            blade(c + out * 0.2, c + out * 1.35 + along * 0.6, c + along * 2.3 + out * 0.95, c + along * 4.0 + out * 0.38, 0.50, gold, 0.5)
            blade(c + out * 0.1, c + out * 0.8 + along * 0.7, c + along * 1.7 + out * 0.5, c + along * 2.9 + out * 0.05, 0.30, pale, 0.85)
        blade(c + d * 0.4, c + d * 0.9, c + d * 1.5, c + d * 2.15, 0.52, gold, 0.42, 0.6, base=1.0)
        gem("kissen", c + Vector((0, 0, 0.75)), 1.0, 45, RC, ruby, pale, 16, 0.6, prongs=4)
    top = Vector((0, H / 2 + 0.05, 0))
    for s in (1, -1):
        for i, (L, up, wd) in enumerate([(4.3, 0.55, 0.50), (3.5, 1.25, 0.50), (2.5, 1.75, 0.50), (1.4, 2.0, 0.46)]):
            blade(top + Vector((s * 0.45, 0, 0)), top + Vector((s * L * 0.4, -0.15 + up * 0.15, 0)), top + Vector((s * L * 0.8, up * 0.35, 0)),
                  top + Vector((s * L, up, 0)), wd, gold if i % 2 == 0 else pale, 0.5 + i * 0.14)
        gem("rund", top + Vector((s * 1.55, 0.0, 1.15)), 0.30, 0, DC, dia, pale, 12, 0.6)
    gem("tropfen", top + Vector((0, 0.18, 1.2)), 1.32, 0, RC, ruby, pale, 20, 0.55, prongs=5)
    bot = Vector((0, -H / 2 - 0.02, 0))
    for s in (1, -1):
        for L, up, wd, z, m in [(3.0, 0.35, 0.36, 0.5, gold), (1.9, 0.95, 0.34, 0.7, pale)]:
            blade(bot + Vector((s * 0.3, 0, 0)), bot + Vector((s * L * 0.4, 0.1, 0)), bot + Vector((s * L * 0.8, -up * 0.4, 0)), bot + Vector((s * L, -up, 0)), wd, m, z)
        m = Vector((s * (W / 2), 0, 0))
        for u in (1, -1):
            blade(m + Vector((0, u * 0.2, 0)), m + Vector((s * 0.5, u * 0.8, 0)), m + Vector((s * 0.4, u * 1.5, 0)), m + Vector((s * 0.1, u * 2.4, 0)), 0.33, gold, 0.5)
        gem("marquise", m + Vector((0, 0, 0.75)), 0.78, 0, RC, ruby, pale, 20, 0.6)
    gem("marquise", bot + Vector((0, 0, 0.9)), 0.92, 90, RC, ruby, pale, 20, 0.6)


def style_season_krass():
    steel = polished("Platin", "#FFFFFF", "#DCE6FF", "#8E9AD6", 0.15)
    dark = polished("Violettstahl", "#A46BFF", "#6A2BE0", "#3A0F9A", 0.15)
    chan = polished("Kanal", "#5A1FD0", "#3A0FA0", "#200668", 0.12, 0.3)
    cry, ice = gem_mat("Amethyst", 0.34), gem_mat("Eis", 0.38)
    AM = ["#2A0880", "#8A2BFF", "#DDA6FF", "#FFFFFF"]
    IC = ["#0456B0", "#18BCFA", "#B4F6FF", "#FFFFFF"]
    rail_krass(steel, chan, steel)
    for p, nn, t, q, cnt in along_path(-0.17, 1.5):
        gem("kissen", p + Vector((0, 0, 0.12)), 0.18, 45, IC, ice, steel, 8, 0.8)

    def cluster(c, main, spread, count, L, r, z=0.35):
        for i in range(count):
            f = (i / (count - 1) - 0.5) * 2
            a = main + math.radians(f * spread)
            d = (math.cos(a), math.sin(a))
            use, m = (IC, ice) if i % 2 == 1 else (AM, cry)
            crystal(Vector(c) + Vector((d[0] * 0.15, d[1] * 0.15, z + 0.4 * (1 - abs(f)))), d, L * (1 - 0.42 * abs(f) - (0.12 if i % 2 else 0)), r * (1 - 0.25 * abs(f)), use, m, 0.22)

    for c, d, arms in corners():
        cluster(c, math.atan2(d.y, d.x), 92, 7, 2.35, 0.50)
        for along, out in arms:
            blade(c + out * 0.2, c + out * 1.0 + along * 0.8, c + along * 2.4 + out * 0.75, c + along * 4.0 + out * 0.36, 0.44, steel, 0.5)
            blade(c, c + out * 0.5 + along * 0.8, c + along * 1.8 + out * 0.25, c + along * 2.9 - out * 0.05, 0.26, dark, 0.8)
        gem("kissen", c + Vector((0, 0, 0.95)), 0.92, 45, IC, ice, steel, 16, 0.6, prongs=4)
    top, bot = Vector((0, H / 2 + 0.05, 0)), Vector((0, -H / 2 - 0.02, 0))
    cluster(top + Vector((0, 0.1, 0)), math.pi / 2, 72, 9, 2.15, 0.52)
    cluster(bot, -math.pi / 2, 66, 5, 1.7, 0.42)
    for s in (1, -1):
        blade(top + Vector((s * 0.4, 0, 0)), top + Vector((s * 1.4, -0.35, 0)), top + Vector((s * 2.8, 0.3, 0)), top + Vector((s * 4.1, 0.7, 0)), 0.46, steel, 0.65)
        blade(bot + Vector((s * 0.3, 0, 0)), bot + Vector((s * 1.1, 0.3, 0)), bot + Vector((s * 2.1, -0.1, 0)), bot + Vector((s * 3.1, -0.45, 0)), 0.38, steel, 0.6)
        m = Vector((s * (W / 2), 0, 0))
        cluster(m, 0 if s > 0 else math.pi, 70, 5, 1.35, 0.34)
        gem("marquise", m + Vector((0, 0, 0.8)), 0.70, 0, IC, ice, steel, 20, 0.6)
    gem("marquise", top + Vector((0, 0.0, 1.2)), 1.05, 90, IC, ice, steel, 20, 0.6, prongs=4)
    gem("marquise", bot + Vector((0, 0.05, 1.0)), 0.78, 90, IC, ice, steel, 20, 0.6)


def style_skelett_krass():
    bone = metal("Knochen", "#FFF3D2", "#8A5A24", 0.35, 0.10, 0.0, 3.0, 1.1)
    old = metal("AlterKnochen", "#E8CE98", "#5A3512", 0.42, 0.14, 0.0, 4.0, 1.0)
    bronze = polished("Bronze", "#FFC27A", "#C9742B", "#7A3A0E", 0.2)
    ground = metal("Grund", "#4A2C14", "#140803", 0.5, 0.15, 0.0, 6.0, 0.6)
    tox = gem_mat("Giftstein", 0.6)
    TC = ["#0F5A08", "#5FE818", "#DCFF86", "#FFFFFF"]
    rail_krass(bone, ground, bronze)
    for p, nn, t, q, cnt in along_path(0, 0.98):  # Rippen, die über die Leiste greifen
        o = Vector((0, 0, 0.3))
        tube("Rippe", bez(p + nn * 0.62 + Vector((0, 0, 0.1)), p + nn * 0.45 + Vector((0, 0, 0.75)), p - nn * 0.05 + t * 0.05 + Vector((0, 0, 0.62)), p - nn * 0.42 + t * 0.12 + Vector((0, 0, 0.16)), 18),
             lambda x: 0.20 * (1 - 0.55 * x), bone, 14, 0.9, 60)

    def horn(p0, p1, p2, p3, w, z=0.5, ridges=6, m=bone):
        pts = [q + Vector((0, 0, z)) for q in bez(p0, p1, p2, p3, 70)]
        tube("Horn", pts, lambda t: w * (1 - t) ** 0.72 + 0.015, m, 18, 0.95, 70, 0.07, ridges)

    def cap(p, d, r):
        d = Vector(d).normalized()
        tube("Kappe", [Vector(p) - d * 0.2, Vector(p) - d * 0.15, Vector(p) + d * 0.15, Vector(p) + d * 0.2], lambda t: r * (1.0 if 0.2 < t < 0.8 else 0.88), bronze, 20, 1, 40)

    for c, d, arms in corners():
        for along, out in arms:
            horn(c + out * 0.1 + along * 0.3, c + out * 1.5 + along * 0.7, c + out * 1.65 + along * 2.3, c + out * 0.7 + along * 3.9, 0.58, 0.55)
            cap(c + out * 0.66 + along * 0.52 + Vector((0, 0, 0.55)), out * 1.2 + along * 0.45, 0.58)
        horn(c + d * 0.4, c + d * 1.0, c + d * 1.6, c + d * 2.2, 0.54, 0.45, 4)
        cap(c + d * 1.0 + Vector((0, 0, 0.45)), d, 0.50)
        gem("rund", c + Vector((0, 0, 1.0)), 0.90, 20, TC, tox, bronze, 16, 0.65, prongs=6)
    top, bot = Vector((0, H / 2, 0)), Vector((0, -H / 2, 0))
    for s in (1, -1):
        horn(top + Vector((s * 0.35, 0.1, 0)), top + Vector((s * 1.8, -0.4, 0)), top + Vector((s * 3.7, 0.0, 0)), top + Vector((s * 3.5, 2.05, 0)), 0.72, 0.75, 8)
        cap(top + Vector((s * 1.15, -0.04, 0.78)), Vector((s, -0.12, 0)), 0.75)
        horn(top + Vector((s * 0.3, 0.3, 0)), top + Vector((s * 0.9, 0.7, 0)), top + Vector((s * 1.7, 0.9, 0)), top + Vector((s * 1.75, 2.0, 0)), 0.42, 0.65, 4, old)
        horn(bot + Vector((s * 0.3, 0, 0)), bot + Vector((s * 1.1, 0.3, 0)), bot + Vector((s * 2.3, 0.15, 0)), bot + Vector((s * 2.7, -1.3, 0)), 0.52, 0.7, 6)
        cap(bot + Vector((s * 0.85, 0.12, 0.72)), Vector((s, 0.15, 0)), 0.54)
        m = Vector((s * (W / 2), 0, 0))
        for u in (1, -1):
            horn(m + Vector((0, u * 0.25, 0)), m + Vector((s * 0.9, u * 0.5, 0)), m + Vector((s * 1.2, u * 1.3, 0)), m + Vector((s * 0.7, u * 2.3, 0)), 0.36, 0.6, 5)
        gem("rund", m + Vector((0, 0, 0.95)), 0.60, 0, TC, tox, bronze, 14, 0.6)
    gem("tropfen", top + Vector((0, 0.2, 1.1)), 1.22, 0, TC, tox, bronze, 20, 0.6, prongs=5)
    gem("marquise", bot + Vector((0, 0, 1.0)), 0.88, 90, TC, tox, bronze, 20, 0.6)


def style_christmas_krass():
    gold = polished("Gold", "#FFF0AE", "#FFC633", "#DE8A10", 0.16)
    red = metal("Zuckerrot", "#F0102E", "#7A0014", 0.12, 0.0, 0.0, ao=0.5)
    white = metal("Zuckerweiss", "#FFFFFF", "#B9C8E0", 0.14, 0.0, 0.0, ao=0.5)
    green = metal("Tannengruen", "#17A53E", "#02380F", 0.25, 0.0, 0.0, ao=0.7)
    chan = polished("Gruenlack", "#0F8A3A", "#08692A", "#03431A", 0.14, 0.2)
    snowm = metal("Schnee", "#FFFFFF", "#8DB8EA", 0.55, 0.12, 0.0, 4.0, 0.9)
    ruby, ice = gem_mat("Rubin", 0.3), gem_mat("Eis", 0.4)
    RC = ["#5A0012", "#E2002F", "#FF4A6C", "#FFE3E8"]
    IC = ["#5AAEE8", "#A9E2FF", "#EAFBFF", "#FFFFFF"]
    rail_krass(gold, chan, gold)
    # Zuckerstange: dicker rot-weisser Wulst aussen, schräge Streifen
    path = rect_path(0.18, 0.04)
    L = [0.0]
    for i in range(1, len(path)):
        L.append(L[-1] + (path[i][0] - path[i - 1][0]).length)
    total = L[-1] + (path[0][0] - path[-1][0]).length
    n, k, stripes = len(path), 28, 2 * round(total / 1.5)
    vs, fs, mi = [], [], []
    for (p, nn) in path:
        for q in range(k):
            a = 2 * math.pi * q / k
            vs.append(p + nn * math.cos(a) * 0.42 + Vector((0, 0, 0.30 + math.sin(a) * 0.42)))
    for i in range(n):
        for q in range(k):
            j, r = (i + 1) % n, (q + 1) % k
            fs.append((i * k + q, i * k + r, j * k + r, j * k + q))
            mi.append(int(math.floor((L[i] / total * stripes + 2 * q / k))) % 2)
    o = obj("Zuckerstange", vs, fs, red, 60)
    o.data.materials.append(white)
    o.data.polygons.foreach_set("material_index", mi)
    for p, nn, t, q, cnt in along_path(-0.17, 1.5):
        ball(p + Vector((0, 0, 0.14)), 0.13, gold)

    def leaf(p, ang, ln, wd, z):
        p, a = Vector(p), math.radians(ang)
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        m, vs, fs = 24, [], []
        for i in range(m + 1):
            t = i / m
            w = wd * (math.sin(math.pi * min(t * 0.97 + 0.03, 1)) ** 0.7) * (0.66 + 0.34 * abs(math.cos(math.pi * t * 4)) ** 1.6)
            c = p + d * ln * t + Vector((0, 0, z + 0.28 * math.sin(math.pi * t)))
            vs += [c + s * w - Vector((0, 0, 0.10)), c + s * w * 0.5 + Vector((0, 0, 0.10)), c + Vector((0, 0, 0.02)), c - s * w * 0.5 + Vector((0, 0, 0.10)), c - s * w - Vector((0, 0, 0.10))]
        for i in range(m):
            for q in range(4):
                fs.append((i * 5 + q, i * 5 + q + 1, i * 5 + q + 6, i * 5 + q + 5))
        obj("Blatt", vs, fs, green, 40)

    def star(p, r, z):
        vs = [Vector(p) + Vector((0, 0, z + 0.75))]
        for i in range(10):
            a, rr = math.pi / 2 + i * math.pi / 5, r if i % 2 == 0 else r * 0.47
            vs.append(Vector(p) + Vector((math.cos(a) * rr, math.sin(a) * rr, z)))
        obj("Stern", vs, [(0, 1 + i, 1 + (i + 1) % 10) for i in range(10)], gold, 0)

    for c, d, arms in corners():
        a = math.degrees(math.atan2(d.y, d.x))
        for da, ln in ((-88, 2.5), (88, 2.5), (-36, 2.0), (36, 2.0)):
            leaf(c, a + da, ln, 0.62, 0.72 - abs(da) * 0.002)
        for q in range(3):
            b = math.radians(a + 90 + 120 * q)
            ball(c + Vector((math.cos(b) * 0.42, math.sin(b) * 0.42, 1.25)), 0.46, red)
    top, bot = Vector((0, H / 2, 0)), Vector((0, -H / 2, 0))
    # Schneehaube oben mit Eiszapfen
    mb = bpy.data.metaballs.new("Schnee")
    mb.resolution = mb.render_resolution = 0.09
    mb.threshold = 0.35
    mo = bpy.data.objects.new("Schnee", mb)
    col.objects.link(mo)
    mb.materials.append(snowm)

    def blob(x, y, z, r):
        e = mb.elements.new()
        e.co, e.radius = (x, y, z), r
    span = W / 2 - 1.1
    cnt = int(span * 2 / 0.45)
    for i in range(cnt + 1):
        x = -span + 2 * span * i / cnt
        blob(x, H / 2 + 0.42 + 0.16 * math.sin(i * 1.7), 0.75, 0.82 + 0.12 * math.sin(i * 2.3))
        if i % 2 == 0:
            blob(x + 0.1, H / 2 - 0.02 - 0.22 * abs(math.sin(i * 1.9)), 0.85, 0.62)
    for s in (1, -1):  # kleine Schneepolster unten auf der Leiste
        for i in range(6):
            blob(s * (2.2 + i * 0.42), -H / 2 + 0.32, 0.55, 0.50 - 0.05 * abs(i - 2.5))
    for i in range(int(span * 2 / 0.95)):
        x = -span + 0.5 + 0.95 * i
        if abs(x) > 1.3:
            crystal((x, H / 2 - 0.35, 0.6), (0, -1), 0.65 + 0.5 * abs(math.sin(i * 2.1)), 0.17, IC, ice, 0.05)
    leaf(top, 158, 2.7, 0.62, 1.35)
    leaf(top, 22, 2.7, 0.62, 1.35)
    star(top + Vector((0, 0.45, 0)), 1.75, 1.45)
    gem("rund", top + Vector((0, 0.45, 2.05)), 0.52, 0, RC, ruby, gold, 16, 0.6)
    for da in (200, -20):
        leaf(bot, da, 2.2, 0.55, 0.85)
    gem("marquise", bot + Vector((0, 0, 1.15)), 0.92, 90, RC, ruby, gold, 20, 0.6)
    for s in (1, -1):
        m = Vector((s * (W / 2 + 0.05), 0, 0))
        for u in (1, -1):
            leaf(m, 90 * u, 1.9, 0.46, 0.75)
        gem("marquise", m + Vector((0, 0, 1.05)), 0.72, 0, RC, ruby, gold, 20, 0.6)


{"Limited": style_limited, "Season": style_season, "Skelett": style_skelett, "LimitedEinfach": style_limited_einfach,
 "SeasonEinfach": style_season_einfach, "SkelettEinfach": style_skelett_einfach,
 "LimitedKrass": style_limited_krass, "SeasonKrass": style_season_krass, "SkelettKrass": style_skelett_krass, "ChristmasKrass": style_christmas_krass}[STYLE]()

# ---------------------------------------------------------------- Licht, Kamera
world = bpy.data.worlds.new("Studio")
scene.world = world
world.use_nodes = True
n, l = world.node_tree.nodes, world.node_tree.links
bg = n["Background"]
tc = n.new("ShaderNodeTexCoord")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(tc.outputs["Generated"], sep.inputs[0])
ramp = n.new("ShaderNodeValToRGB")
cr = ramp.color_ramp
stops = [(0.0, 0.03), (0.30, 0.10), (0.44, 0.75), (0.52, 0.22), (0.66, 0.35), (0.78, 1.15), (0.90, 0.45), (1.0, 0.9)]
cr.elements[0].position, cr.elements[0].color = stops[0][0], (stops[0][1],) * 3 + (1,)
cr.elements[1].position, cr.elements[1].color = stops[-1][0], (stops[-1][1],) * 3 + (1,)
for pos, v in stops[1:-1]:
    e = cr.elements.new(pos)
    e.color = (v, v, v * 1.04, 1)
m1 = n.new("ShaderNodeMath")
m1.operation = "MULTIPLY_ADD"
m1.inputs[1].default_value, m1.inputs[2].default_value = 0.5, 0.5
mix = n.new("ShaderNodeVectorMath")
mix.operation = "DOT_PRODUCT"
mix.inputs[1].default_value = (-0.45, 0.80, 0.40)
l.new(tc.outputs["Generated"], mix.inputs[0])
l.new(mix.outputs["Value"], m1.inputs[0])
l.new(m1.outputs[0], ramp.inputs["Fac"])
l.new(ramp.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 1.0


def area(loc, size, power, color):
    d = bpy.data.lights.new("Licht", "AREA")
    d.size, d.energy, d.color = size, power, color
    o = bpy.data.objects.new("Licht", d)
    o.location = loc
    o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    col.objects.link(o)


area((-14, 18, 16), 7, 5200, (1, 0.96, 0.88))
area((17, 6, 12), 5, 1900, (0.80, 0.88, 1))
area((4, -18, 10), 6, 1500, (1, 0.85, 0.95))

cam = bpy.data.cameras.new("Kamera")
cam.type = "ORTHO"
cw, ch = W + 2 * MARGIN, H + 2 * MARGIN
cam.ortho_scale = max(cw, ch)
co = bpy.data.objects.new("Kamera", cam)
co.location = (0, 0, 30)
col.objects.link(co)
scene.camera = co
px = 1024 / max(cw, ch)
scene.render.resolution_x, scene.render.resolution_y = round(cw * px), round(ch * px)
scene.render.resolution_percentage = PERCENT
scene.render.film_transparent = True
scene.render.engine = "CYCLES"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = True
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == kind
        scene.cycles.device = "GPU"
        break
    except Exception as e:
        print("GPU", kind, e)
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "Medium High Contrast" if "Medium High Contrast" in [x.name for x in []] else "None"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
if len(args) > 5:
    bpy.ops.wm.save_as_mainfile(filepath=args[5])
print("FERTIG", OUT, scene.render.resolution_x, scene.render.resolution_y)
