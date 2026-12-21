# Zeitmaschine fuer die Drachenwelt – Blender-Baukript (Blender 5.x, Hintergrund-Modus).
# Aufruf: blender.exe -b --factory-startup --python build_zeitmaschine.py -- <Ausgabeordner> [render]
# Einheit 1 = 1 Meter. Z oben, Vorderseite = -Y.
import bpy, bmesh, math, sys, os, json
from mathutils import Vector, Matrix, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(os.getcwd(), "zeitmaschine_out")
DO_RENDER = "render" in ARGS
os.makedirs(OUT, exist_ok=True)
TAU = math.tau
rad = math.radians

# ---------------------------------------------------------------- Szene leeren
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.curves, bpy.data.cameras, bpy.data.lights):
    for d in list(coll):
        coll.remove(d)
scene = bpy.context.scene


# ---------------------------------------------------------------- Materialien
def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255
        out.append(((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92)
    return out


MATS = {}


def mat(name, color, metal=0.0, rough=0.5, emit=None, strength=0.0, glass=False, alpha=1.0, coat=0.0):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    b = m.node_tree.nodes.get("Principled BSDF")

    def setin(k, v):
        if b is not None and k in b.inputs:
            try:
                b.inputs[k].default_value = v
            except Exception:
                pass

    setin("Base Color", (*lin(color), 1))
    setin("Metallic", metal)
    setin("Roughness", rough)
    setin("Coat Weight", coat)
    if emit:
        setin("Emission Color", (*lin(emit), 1))
        setin("Emission Strength", strength)
    if glass:
        setin("Transmission Weight", 1.0)
        setin("IOR", 1.45)
    if alpha < 1:
        setin("Alpha", alpha)
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(m, attr, val)
            except Exception:
                pass
    m.diffuse_color = (*lin(emit or color), alpha)
    m.metallic = metal
    m.roughness = rough
    MATS[name] = m
    return m


mat("Stahl", "#363B4A", metal=0.85, rough=0.32)
mat("Dunkel", "#1A1C24", metal=0.6, rough=0.45)
mat("Messing", "#E0A63A", metal=1.0, rough=0.22)
mat("Kupfer", "#C8693A", metal=1.0, rough=0.3)
mat("Lack", "#5B2FA6", metal=0.25, rough=0.28, coat=0.6)
mat("Kabel", "#22252E", metal=0.0, rough=0.65)
mat("Glas", "#BFF3FF", metal=0.0, rough=0.04, glass=True, alpha=0.35)
mat("Ziffernblatt", "#FFF1D2", metal=0.0, rough=0.4, emit="#FFF1D2", strength=0.6)
mat("GlowCyan", "#3CF0FF", emit="#3CF0FF", strength=9.0)
mat("GlowViolett", "#C47CFF", emit="#C47CFF", strength=10.0)
mat("GlowAmber", "#FFB43C", emit="#FFB43C", strength=7.0)
mat("GlowRot", "#FF3B3B", emit="#FF3B3B", strength=5.0)
mat("GlowGruen", "#45FF7A", emit="#45FF7A", strength=5.0)
mat("KernGlas", "#D9B8FF", metal=0.0, rough=0.02, glass=True, alpha=0.45)
mat("Warnfarbe", "#FFD23A", metal=0.1, rough=0.4)


# ---------------------------------------------------------------- Bau-Helfer
def TR(loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    M = Matrix.Translation(Vector(loc)) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    if scale is not None:
        M = M @ Matrix.Diagonal((*scale, 1.0))
    return M


def catmull(pts, n=8, closed=False):
    P = [Vector(p) for p in pts]
    out = []
    m = len(P)
    rng = range(m) if closed else range(m - 1)
    for i in rng:
        p0 = P[(i - 1) % m] if (closed or i > 0) else P[i]
        p1 = P[i]
        p2 = P[(i + 1) % m]
        p3 = P[(i + 2) % m] if (closed or i + 2 < m) else P[(i + 1) % m]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    if not closed:
        out.append(P[-1])
    return out


class MB:
    """Sammelt Geometrie fuer EIN Objekt (ein Material). frame = Objekt-Lage (Drehpunkt fuer Animation)."""

    def __init__(self, name, material, frame=None, local=False):
        self.local = local  # True: Matrizen sind schon relativ zum Rahmen
        self.name = name
        self.mat = MATS[material]
        self.bm = bmesh.new()
        self.frame = frame if frame is not None else Matrix()
        self.inv = self.frame.inverted()

    def L(self, M):
        return M if self.local else self.inv @ M

    def _face(self, vs):
        u = []
        for v in vs:
            if v not in u:
                u.append(v)
        if len(u) >= 3:
            try:
                return self.bm.faces.new(u)
            except ValueError:
                return None
        return None

    def box(self, size, M=Matrix(), bevel=0.0, seg=2):
        Mx = self.L(M) @ Matrix.Diagonal((*size, 1.0))
        r = bmesh.ops.create_cube(self.bm, size=1.0, matrix=Mx)
        if bevel > 0:
            vs = r["verts"]
            es = list({e for v in vs for e in v.link_edges})
            bmesh.ops.bevel(self.bm, geom=es, offset=bevel, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)

    def cyl(self, r, h, M=Matrix(), seg=32, r2=None):
        bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r,
                              radius2=r if r2 is None else r2, depth=h, matrix=self.L(M))

    def sphere(self, r, M=Matrix(), seg=24, rings=12):
        bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=rings, radius=r, matrix=self.L(M))

    def lathe(self, prof, M=Matrix(), seg=64, closed=False, a0=0.0, angle=TAU, caps=True):
        Mx = self.L(M)
        full = abs(angle - TAU) < 1e-6
        cols = seg if full else seg + 1
        axis = {}
        grid = []
        for i in range(cols):
            th = a0 + angle * i / seg
            c, s = math.cos(th), math.sin(th)
            col = []
            for j, (r, z) in enumerate(prof):
                if r < 1e-6:
                    if j not in axis:
                        axis[j] = self.bm.verts.new(Mx @ Vector((0, 0, z)))
                    col.append(axis[j])
                else:
                    col.append(self.bm.verts.new(Mx @ Vector((r * c, r * s, z))))
            grid.append(col)
        n = len(prof)
        jr = n if closed else n - 1
        for i in range(seg):
            A = grid[i]
            B = grid[(i + 1) % cols] if full else grid[i + 1]
            for j in range(jr):
                j2 = (j + 1) % n
                self._face([A[j], B[j], B[j2], A[j2]])
        if not full and closed and caps:
            self._face(list(reversed(grid[0])))
            self._face(grid[-1])

    def ring(self, r_in, r_out, h, M=Matrix(), seg=64, ch=0.0):
        """Flacher Ring (Querschnitt Rechteck mit Fase ch), Achse lokal Z, Mitte z=0."""
        a, b, z = r_in, r_out, h / 2
        if ch > 0:
            prof = [(a, -z + ch), (a + ch, -z), (b - ch, -z), (b, -z + ch), (b, z - ch), (b - ch, z), (a + ch, z), (a, z - ch)]
        else:
            prof = [(a, -z), (b, -z), (b, z), (a, z)]
        self.lathe(prof, M, seg=seg, closed=True)

    def torus(self, R, r, M=Matrix(), seg=64, sides=12):
        prof = [(R + r * math.cos(TAU * k / sides), r * math.sin(TAU * k / sides)) for k in range(sides)]
        self.lathe(prof, M, seg=seg, closed=True)

    def tube(self, pts, r, sides=12, closed=False, caps=True, M=Matrix(), radii=None):
        Mx = self.L(M)
        P = [Mx @ Vector(p) for p in pts]
        n = len(P)
        if n < 2:
            return
        T = []
        for i in range(n):
            if closed:
                t = P[(i + 1) % n] - P[(i - 1) % n]
            else:
                t = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
            T.append(t.normalized())
        ref = Vector((0, 0, 1)) if abs(T[0].z) < 0.9 else Vector((1, 0, 0))
        N = T[0].cross(ref).normalized()
        rings = []
        for i in range(n):
            if i > 0:
                q = T[i - 1].rotation_difference(T[i])
                N = (q @ N).normalized()
            B = T[i].cross(N).normalized()
            rr = radii[i] if radii else r
            ring = []
            for k in range(sides):
                a = TAU * k / sides
                ring.append(self.bm.verts.new(P[i] + rr * (N * math.cos(a) + B * math.sin(a))))
            rings.append(ring)
        segs = n if closed else n - 1
        for i in range(segs):
            A, Bv = rings[i], rings[(i + 1) % n]
            for k in range(sides):
                k2 = (k + 1) % sides
                self._face([A[k], A[k2], Bv[k2], Bv[k]])
        if caps and not closed:
            self._face(list(reversed(rings[0])))
            self._face(rings[-1])

    def gear(self, r_root, r_tip, r_hole, teeth, thick, M=Matrix()):
        Mx = self.L(M)
        pts = []
        for k in range(teeth):
            base = TAU * k / teeth
            p = TAU / teeth
            for f, rr in ((0.0, r_root), (0.2, r_tip), (0.48, r_tip), (0.68, r_root)):
                pts.append((base + f * p, rr))
        z = thick / 2
        top, bot, it, ib = [], [], [], []
        for th, rr in pts:
            c, s = math.cos(th), math.sin(th)
            top.append(self.bm.verts.new(Mx @ Vector((rr * c, rr * s, z))))
            bot.append(self.bm.verts.new(Mx @ Vector((rr * c, rr * s, -z))))
            it.append(self.bm.verts.new(Mx @ Vector((r_hole * c, r_hole * s, z))))
            ib.append(self.bm.verts.new(Mx @ Vector((r_hole * c, r_hole * s, -z))))
        n = len(pts)
        for i in range(n):
            i2 = (i + 1) % n
            self._face([top[i], top[i2], it[i2], it[i]])
            self._face([bot[i], ib[i], ib[i2], bot[i2]])
            self._face([top[i], bot[i], bot[i2], top[i2]])
            self._face([it[i], it[i2], ib[i2], ib[i]])

    def gem(self, prof, M=Matrix(), sides=8):
        self.lathe(prof, M, seg=sides)

    def add_mesh(self, me, M=Matrix()):
        Mx = self.L(M)
        vs = [self.bm.verts.new(Mx @ v.co) for v in me.vertices]
        for p in me.polygons:
            self._face([vs[i] for i in p.vertices])

    def build(self, parent=None, smooth_angle=32):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        try:
            me.set_sharp_from_angle(angle=rad(smooth_angle))
        except Exception:
            pass
        me.materials.append(self.mat)
        ob = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(ob)
        ob.matrix_world = self.frame
        if parent is not None:
            ob.parent = parent
            ob.matrix_parent_inverse = parent.matrix_world.inverted()
        return ob


def text_mesh(body, size=0.3, extrude=0.03, bevel=0.006, font_bold=True):
    cu = bpy.data.curves.new("txt_" + body, "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = extrude
    cu.bevel_depth = bevel
    cu.bevel_resolution = 2
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.resolution_u = 6
    ob = bpy.data.objects.new("tmp_txt", cu)
    scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(cu)
    return me


# ---------------------------------------------------------------- Masse
TOP = 1.45  # Oberkante Sockel
C = Vector((0, 0, 6.3))  # Mitte der Ringe
PX = 4.95  # Säulen x
ROOT = bpy.data.objects.new("Zeitmaschine", None)
scene.collection.objects.link(ROOT)
ROOT.empty_display_type = "PLAIN_AXES"
ROOT.empty_display_size = 2
OBJ = {}


LIMIT = 19000  # Roblox: hoechstens 20 000 Dreiecke pro MeshPart


def split_big(ob):
    me = ob.data
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    if tris <= LIMIT:
        return [ob]
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    seen = set()
    islands = []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack = [f]
        seen.add(f.index)
        isl = []
        while stack:
            g = stack.pop()
            isl.append(g)
            for v in g.verts:
                for h in v.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        islands.append(isl)
    groups, cur, cnt = [], [], 0
    for isl in islands:
        t = sum(len(f.verts) - 2 for f in isl)
        if cur and cnt + t > LIMIT:
            groups.append(cur)
            cur, cnt = [], 0
        cur.extend(isl)
        cnt += t
    if cur:
        groups.append(cur)
    out = []
    for gi, faces in enumerate(groups):
        nb = bmesh.new()
        vm = {}
        for f in faces:
            vs = []
            for v in f.verts:
                if v.index not in vm:
                    vm[v.index] = nb.verts.new(v.co)
                vs.append(vm[v.index])
            try:
                nf = nb.faces.new(vs)
                nf.smooth = f.smooth
            except ValueError:
                pass
        nme = bpy.data.meshes.new(f"{ob.name}_{gi + 1}")
        nb.to_mesh(nme)
        nb.free()
        try:
            nme.set_sharp_from_angle(angle=rad(32))
        except Exception:
            pass
        nme.materials.append(me.materials[0])
        no = bpy.data.objects.new(f"{ob.name}_{gi + 1}", nme)
        scene.collection.objects.link(no)
        no.matrix_world = ob.matrix_world.copy()
        if ob.parent is not None:
            no.parent = ob.parent
            no.matrix_parent_inverse = ob.matrix_parent_inverse.copy()
        out.append(no)
    bm.free()
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.meshes.remove(me)
    return out


def done(mb, parent=None, smooth=32):
    ob = mb.build(parent if parent is not None else ROOT, smooth)
    parts = split_big(ob)
    for p in parts:
        OBJ[p.name] = p
    return parts[0]


# ================================================================ 1. Sockel
s = MB("TM_Sockel_Stahl", "Stahl")
s.lathe([(0, 0), (7.5, 0), (7.5, 0.36), (7.42, 0.45), (6.85, 0.45), (6.85, 0.86), (6.77, 0.95), (6.2, 0.95),
         (6.2, 1.36), (6.12, TOP), (0, TOP)], seg=192)
# Füsse: 16 Stützblöcke am Boden
for k in range(16):
    a = TAU * k / 16 + TAU / 32
    s.box((0.55, 0.42, 0.22), TR((7.62 * math.cos(a), 7.62 * math.sin(a), 0.11), (0, 0, a)), bevel=0.05, seg=2)
# Zwischenrippen an den Stufen
for k in range(32):
    a = TAU * k / 32
    for rr, z0, z1 in ((7.5, 0.0, 0.45), (6.85, 0.45, 0.95), (6.2, 0.95, TOP)):
        s.box((0.08, 0.16, (z1 - z0) * 0.8), TR(((rr + 0.03) * math.cos(a), (rr + 0.03) * math.sin(a), (z0 + z1) / 2), (0, 0, a)), bevel=0.02, seg=1)
done(s)

s = MB("TM_Sockel_Dunkel", "Dunkel")
# Fugen-Kanal unter den Bodenplatten und Lüftungsschlitze in den Stufen
s.ring(1.45, 5.8, 0.02, TR((0, 0, TOP + 0.005)), seg=128)
for k in range(48):
    a = TAU * k / 48
    for rr, z in ((7.505, 0.2), (6.855, 0.68)):
        for d in (-0.06, 0.06):
            s.box((0.015, 0.05, 0.16), TR((rr * math.cos(a) - d * math.sin(a), rr * math.sin(a) + d * math.cos(a), z), (0, 0, a)))
done(s)

s = MB("TM_Sockel_Messing", "Messing")
for R, z in ((7.44, 0.43), (6.79, 0.93), (6.14, TOP - 0.02)):
    s.torus(R, 0.05, TR((0, 0, z)), seg=192, sides=10)
for R, z in ((7.5, 0.06), (6.85, 0.5), (6.2, 1.0)):
    s.ring(R - 0.02, R + 0.035, 0.07, TR((0, 0, z)), seg=192, ch=0.012)
for R, z, n in ((7.5, 0.3, 64), (6.85, 0.78, 56), (6.2, 1.2, 48)):
    for k in range(n):
        a = TAU * (k + 0.5) / n
        s.sphere(0.042, TR((R * math.cos(a), R * math.sin(a), z)), seg=10, rings=6)
# Linse in der Mitte: Messing-Fassung
s.lathe([(1.18, TOP), (1.18, TOP + 0.08), (1.25, TOP + 0.12), (1.45, TOP + 0.12), (1.52, TOP + 0.06), (1.52, TOP)], seg=96)
for k in range(24):
    a = TAU * k / 24
    s.sphere(0.03, TR((1.35 * math.cos(a), 1.35 * math.sin(a), TOP + 0.125)), seg=8, rings=5)
# Stundenmarken auf den Platten
for k in range(12):
    a = TAU * k / 12 + TAU / 48
    big = k % 3 == 0
    s.box((0.5 if big else 0.32, 0.09 if big else 0.06, 0.03), TR((5.2 * math.cos(a), 5.2 * math.sin(a), TOP + 0.065), (0, 0, a)), bevel=0.01, seg=1)
# Kabel-Buchsen (zu den Türmen)
for k in range(4):
    a = TAU * (k + 0.5) / 4
    M = TR((7.5 * math.cos(a), 7.5 * math.sin(a), 0.22), (0, math.pi / 2, a))
    s.lathe([(0, 0.0), (0.2, 0.0), (0.2, 0.08), (0.16, 0.12), (0.16, 0.18), (0, 0.18)], M, seg=32)
done(s)

s = MB("TM_Bodenplatten_Lack", "Lack")
for k in range(24):
    s.lathe([(1.55, TOP + 0.01), (5.75, TOP + 0.01), (5.75, TOP + 0.05), (1.55, TOP + 0.05)], seg=10, closed=True,
            a0=TAU * k / 24 + 0.006, angle=TAU / 24 - 0.012)
done(s)

s = MB("TM_Sockel_Glow", "GlowCyan")
s.cyl(1.18, 0.05, TR((0, 0, TOP + 0.03)), seg=96)
s.ring(5.8, 6.0, 0.03, TR((0, 0, TOP + 0.012)), seg=192)
for R, z in ((7.5, 0.2), (6.85, 0.7)):
    for k in range(24):
        s.lathe([(R + 0.002, z - 0.02), (R + 0.012, z - 0.02), (R + 0.012, z + 0.02), (R + 0.002, z + 0.02)], seg=6,
                closed=True, a0=TAU * k / 24 + 0.03, angle=TAU / 24 * 0.45)
done(s)

# Namen der vier Zeitalter auf der Plattform (leuchtende Messing-Schrift)
s = MB("TM_Zeitalter_Schrift", "GlowAmber")
for k, nm in enumerate(("TRIAS", "JURA", "KREIDE", "EISZEIT")):
    a = rad(-135) + TAU * k / 4
    me = text_mesh(nm, size=0.34, extrude=0.02, bevel=0.004)
    s.add_mesh(me, TR((3.55 * math.cos(a), 3.55 * math.sin(a), TOP + 0.1), (0, 0, a + math.pi / 2)))
    bpy.data.meshes.remove(me)
done(s)
s = MB("TM_Zeitalter_Rahmen", "Messing")
for k in range(4):
    a = rad(-135) + TAU * k / 4
    s.lathe([(3.1, TOP + 0.05), (4.0, TOP + 0.05), (4.0, TOP + 0.075), (3.1, TOP + 0.075)], seg=24, closed=True,
            a0=a - 0.33, angle=0.66)
    for sgn in (-1, 1):
        aa = a + sgn * 0.38
        s.sphere(0.06, TR((3.55 * math.cos(aa), 3.55 * math.sin(aa), TOP + 0.08)), seg=12, rings=6)
done(s)

# ================================================================ 2. Säulen
for side in (-1, 1):
    x = PX * side
    tag = "L" if side < 0 else "R"
    s = MB(f"TM_Saeule_{tag}_Lack", "Lack")
    s.lathe([(0, TOP), (1.05, TOP), (1.05, 1.75), (0.98, 1.85), (0.9, 1.95), (0.9, 9.55), (0.98, 9.65), (1.08, 9.8),
             (1.08, 10.1), (0.98, 10.2), (0.0, 10.2)], TR((x, 0, 0), (0, 0, math.pi / 8)), seg=8)
    done(s)
    s = MB(f"TM_Saeule_{tag}_Messing", "Messing")
    for z in (2.3, 3.9, 8.6, 9.35):
        s.lathe([(0.88, z - 0.1), (0.96, z - 0.08), (0.98, z), (0.96, z + 0.08), (0.88, z + 0.1)], TR((x, 0, 0), (0, 0, math.pi / 8)), seg=8, closed=True)
    s.lathe([(1.03, 1.82), (1.1, 1.86), (1.1, 1.92), (1.03, 1.96)], TR((x, 0, 0), (0, 0, math.pi / 8)), seg=8, closed=True)
    # Krone oben
    s.lathe([(0, 10.2), (0.55, 10.2), (0.6, 10.3), (0.4, 10.42), (0.42, 10.62), (0.33, 10.86), (0.18, 10.95), (0, 10.95)],
            TR((x, 0, 0)), seg=48)
    s.sphere(0.24, TR((x, 0, 11.15)), seg=32, rings=16)
    s.cyl(0.08, 0.7, TR((x, 0, 11.62)), seg=16, r2=0.005)
    s.torus(0.3, 0.035, TR((x, 0, 11.15), (math.pi / 2, 0, 0)), seg=48, sides=8)
    for k in range(8):
        a = TAU * k / 8
        s.box((0.06, 0.06, 0.32), TR((x + 0.5 * math.cos(a), 0.5 * math.sin(a), 10.45), (0, 0, a)), bevel=0.015, seg=1)
    # Lager für den Aussenring (innen)
    inner = x - side * 0.83
    s.lathe([(0, 0), (0.6, 0), (0.6, 0.08), (0.5, 0.14), (0.45, 0.14), (0.45, 0.32), (0.36, 0.38), (0.0, 0.38)],
            TR((inner, 0, C.z), (0, -side * math.pi / 2, 0)), seg=64)
    for k in range(8):
        a = TAU * k / 8
        s.cyl(0.045, 0.05, TR((inner - side * 0.1, 0.52 * math.cos(a), C.z + 0.52 * math.sin(a)), (0, math.pi / 2, 0)), seg=6)
    # Schrauben-Reihen vorne und hinten
    for yy in (-0.84, 0.84):
        for col in (-0.22, 0.22):
            for i in range(15):
                z = 2.6 + i * 0.47
                if abs(z - C.z) < 0.5:
                    continue
                s.cyl(0.04, 0.04, TR((x + col, yy, z), (math.pi / 2, 0, 0)), seg=6)
    done(s)
    # Eck-Leisten (8 Messing-Stäbe an den Kanten des Achtecks)
    kl = MB(f"TM_Saeule_{tag}_Leisten", "Messing")
    for k in range(8):
        a = TAU * k / 8
        kl.cyl(0.03, 7.6, TR((x + 0.9 * math.cos(a), 0.9 * math.sin(a), 5.75)), seg=10)
    done(kl)
    # Energie-Fenster vorne und hinten: dunkler Rahmen, Glas, leuchtende Energie-Säule mit Ringen
    fr = MB(f"TM_Saeule_{tag}_Fenster", "Dunkel")
    ge = MB(f"TM_Saeule_{tag}_Energie", "GlowCyan")
    for yy in (-1, 1):
        for z0, z1 in ((2.55, 5.8), (6.8, 8.35)):
            h = z1 - z0
            zc = (z0 + z1) / 2
            fr.box((0.3, 0.05, h + 0.08), TR((x, yy * 0.84, zc)), bevel=0.02, seg=2)
            ge.box((0.16, 0.02, h - 0.08), TR((x, yy * 0.87, zc)))
            n = int(h / 0.22)
            for i in range(n):
                fr.box((0.22, 0.03, 0.025), TR((x, yy * 0.885, z0 + 0.15 + i * (h - 0.3) / max(n - 1, 1))))
    done(fr)
    done(ge)
    # Zahnräder aussen (eigene Objekte, Drehpunkt = Achse)
    out = x + side * 0.84
    rot = (0, side * math.pi / 2, 0)
    for nm, cz, cy, rt, n in (("Gross", 7.2, 0.0, 0.62, 22), ("Klein", 6.3, 0.62, 0.38, 14), ("Mini", 5.55, -0.2, 0.3, 11)):
        g = MB(f"TM_Zahnrad_{tag}_{nm}", "Messing", TR((out + side * 0.06, cy, cz), rot), local=True)
        g.gear(rt - 0.09, rt, rt * 0.45, n, 0.09)
        g.cyl(rt * 0.47, 0.05, Matrix(), seg=32)
        for k in range(5):
            a = TAU * k / 5
            g.box((rt * 0.55, 0.06, 0.05), Matrix.Rotation(a, 4, "Z") @ TR((rt * 0.47, 0, 0)))
        g.lathe([(0, 0.02), (0.11, 0.02), (0.11, 0.08), (0.07, 0.11), (0, 0.11)], Matrix(), seg=24)
        done(g)
    # Rohre vorne/hinten (Kupfer) mit Halterungen und Ventilrad
    k_ = MB(f"TM_Rohre_{tag}_Kupfer", "Kupfer")
    for yy in (-1.0, 1.0):
        pts = [(x + side * 0.35, yy * 0.9, TOP), (x + side * 0.35, yy * 1.0, 2.2), (x + side * 0.35, yy * 1.0, 8.9),
               (x + side * 0.2, yy * 0.98, 9.3), (x, yy * 0.95, 9.4)]
        k_.tube(catmull(pts, 10), 0.075, sides=14)
        for z in (2.9, 4.4, 7.4, 8.4):
            k_.torus(0.1, 0.02, TR((x + side * 0.35, yy * 1.0, z)), seg=24, sides=6)
    done(k_)
    hb = MB(f"TM_Rohrhalter_{tag}_Stahl", "Stahl")
    for yy in (-1.0, 1.0):
        for z in (2.9, 4.4, 7.4, 8.4):
            hb.box((0.12, 0.26, 0.1), TR((x + side * 0.35, yy * 0.9, z)), bevel=0.02, seg=1)
    done(hb)
    v = MB(f"TM_Ventil_{tag}", "GlowRot", TR((x + side * 0.35, -1.18, 5.1), (math.pi / 2, 0, 0)), local=True)
    v.torus(0.2, 0.03, Matrix(), seg=32, sides=8)
    for kk in range(4):
        v.box((0.4, 0.035, 0.035), Matrix.Rotation(TAU * kk / 8, 4, "Z"))
    v.cyl(0.05, 0.12, Matrix(), seg=12)
    done(v)

# ================================================================ 3. Bogen, Uhr, Schild
arch = []
for i in range(41):
    t = math.pi * i / 40
    arch.append((-PX * math.cos(t), 0, 10.3 + 2.25 * math.sin(t)))
s = MB("TM_Bogen_Lack", "Lack")
s.tube(arch, 0.34, sides=16)
done(s)
s = MB("TM_Bogen_Messing", "Messing")
for yy in (-0.3, 0.3):
    s.tube([(p[0], yy, p[2]) for p in arch], 0.06, sides=10)
for i in range(3, 38, 2):
    p = arch[i]
    for yy in (-0.33, 0.33):
        s.sphere(0.05, TR((p[0], yy, p[2])), seg=10, rings=6)
done(s)
# Uhr am Scheitel (Zifferblatt nach vorne)
CL = Vector((0, -0.48, 12.95))
UHR = TR(CL, (math.pi / 2, 0, 0))  # lokal +Z = -Y (nach vorne)
s = MB("TM_Uhr_Gehaeuse_Messing", "Messing")
s.lathe([(0, -0.22), (1.25, -0.22), (1.32, -0.14), (1.34, 0.04), (1.28, 0.16), (1.16, 0.2), (1.1, 0.14), (1.1, 0.08), (0, 0.08)], UHR, seg=128)
s.gear(1.3, 1.45, 1.1, 48, 0.12, UHR @ TR((0, 0, -0.12)))
for k in range(12):
    a = TAU * k / 12
    s.sphere(0.04, UHR @ TR((1.22 * math.cos(a), 1.22 * math.sin(a), 0.19)), seg=10, rings=6)
s.lathe([(0, 0.1), (0.1, 0.1), (0.1, 0.16), (0.06, 0.2), (0, 0.2)], UHR, seg=24)
done(s)
s = MB("TM_Uhr_Blatt", "Ziffernblatt")
s.cyl(1.1, 0.04, UHR @ TR((0, 0, 0.08)), seg=128)
done(s)
s = MB("TM_Uhr_Ziffern_Dunkel", "Dunkel")
for k in range(60):
    a = TAU * k / 60
    big = k % 5 == 0
    L_ = 0.14 if big else 0.06
    s.box((L_, 0.025 if not big else 0.04, 0.02), UHR @ TR(((1.0 - L_ / 2) * math.cos(a), (1.0 - L_ / 2) * math.sin(a), 0.11), (0, 0, a)))
romans = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
for k, rn in enumerate(romans):
    a = math.pi / 2 - TAU * k / 12
    me = text_mesh(rn, size=0.17, extrude=0.012, bevel=0.002)
    s.add_mesh(me, UHR @ TR((0.72 * math.cos(a), 0.72 * math.sin(a), 0.11), (0, 0, a - math.pi / 2)))
    bpy.data.meshes.remove(me)
done(s)
for nm, L_, w, ang in (("Stundenzeiger", 0.55, 0.07, rad(-60)), ("Minutenzeiger", 0.85, 0.05, rad(150))):
    h = MB(f"TM_Uhr_{nm}", "Dunkel", UHR @ TR((0, 0, 0.14)), local=True)
    h.box((w, L_, 0.02), Matrix.Rotation(ang, 4, "Z") @ TR((0, L_ / 2 - 0.08, 0)))
    h.box((w * 2.2, w * 2.2, 0.02), Matrix.Rotation(ang, 4, "Z") @ TR((0, L_ * 0.72, 0), (0, 0, math.pi / 4)))
    h.cyl(0.06, 0.03, Matrix(), seg=16)
    done(h)
# Schild "ZEITMASCHINE" an zwei Ketten unter dem Bogen
PL = Vector((0, -0.05, 11.05))
s = MB("TM_Schild_Dunkel", "Dunkel")
s.box((3.5, 0.1, 0.55), TR(PL), bevel=0.04, seg=3)
done(s)
s = MB("TM_Schild_Messing", "Messing")
s.tube(catmull([(-1.78, -0.11, 10.75), (1.78, -0.11, 10.75), (1.78, -0.11, 11.35), (-1.78, -0.11, 11.35)], 1, closed=True), 0.03, sides=8, closed=True)
me = text_mesh("ZEITMASCHINE", size=0.32, extrude=0.03, bevel=0.006)
s.add_mesh(me, TR((0, -0.11, 11.06), (math.pi / 2, 0, 0)))
bpy.data.meshes.remove(me)
me = text_mesh("ZEITMASCHINE", size=0.32, extrude=0.03, bevel=0.006)
s.add_mesh(me, TR((0, 0.01, 11.06), (math.pi / 2, 0, math.pi)))
bpy.data.meshes.remove(me)
s.tube(catmull([(-1.78, 0.01, 10.75), (1.78, 0.01, 10.75), (1.78, 0.01, 11.35), (-1.78, 0.01, 11.35)], 1, closed=True), 0.03, sides=8, closed=True)
# Dino-Fussabdrücke links/rechts
for sx in (-1.55, 1.55):
    s.cyl(0.07, 0.03, TR((sx, -0.11, 10.98), (math.pi / 2, 0, 0), (1, 1.2, 1)), seg=16)
    for dx, dz, rr in ((-0.07, 0.13, -0.5), (0, 0.16, 0), (0.07, 0.13, 0.5)):
        s.cyl(0.03, 0.03, TR((sx + dx, -0.11, 10.98 + dz), (math.pi / 2, rr, 0), (1, 2.0, 1)), seg=12)
# Ketten
for sx in (-1.3, 1.3):
    top_z = 10.3 + 2.25 * math.sin(math.acos(sx / -PX if abs(sx) < PX else 1)) - 0.3
    z = 11.33
    k = 0
    while z < top_z:
        s.torus(0.06, 0.016, TR((sx, -0.05, z + 0.06), (0, math.pi / 2 if k % 2 else 0, 0) if False else ((math.pi / 2, 0, 0) if k % 2 == 0 else (math.pi / 2, 0, math.pi / 2)), (1, 1, 1.7)), seg=16, sides=6)
        z += 0.15
        k += 1
done(s)

# ================================================================ 4. Ringe (Gyroskop)
# Aussenring: Ebene XZ (Gesicht nach vorne), dreht um X. Lager in den Säulen.
RA = TR(C)
FRONT = TR(C, (math.pi / 2, 0, 0))  # lokal Z -> -Y
s = MB("TM_Ring_Aussen", "Messing", RA)
s.ring(3.5, 3.86, 0.44, FRONT, seg=256, ch=0.05)
s.gear(3.84, 4.0, 3.7, 144, 0.3, FRONT)
for sx in (-1, 1):
    s.cyl(0.16, 0.45, TR(C + Vector((sx * 4.0, 0, 0)), (0, math.pi / 2, 0)), seg=24)
for sz in (-1, 1):
    s.lathe([(0, 0), (0.24, 0), (0.24, 0.18), (0.18, 0.24), (0, 0.24)], TR(C + Vector((0, 0, sz * 3.5)), (0 if sz < 0 else math.pi, 0, 0)), seg=32)
for k in range(48):
    a = TAU * k / 48
    for yy in (-0.225, 0.225):
        s.sphere(0.035, TR(C + Vector((3.68 * math.cos(a), yy, 3.68 * math.sin(a)))), seg=8, rings=5)
ring_out = done(s)
s = MB("TM_Ring_Aussen_Glow", "GlowAmber", RA)
for k in range(24):
    a0 = TAU * k / 24 + 0.04
    for zz in (-0.226, 0.226):
        s.lathe([(3.58, zz - 0.006), (3.78, zz - 0.006), (3.78, zz + 0.006), (3.58, zz + 0.006)], FRONT, seg=4, closed=True,
                a0=a0, angle=TAU / 24 * 0.35)
done(s, ring_out)

# Mittelring: dreht um die senkrechte Achse (lokal Z des Rahmens MIDF), Zapfen oben/unten.
MZ = rad(-38)
MIDF = TR(C, (0, 0, MZ))  # Drehpunkt/Rahmen des Mittelrings
MID = MIDF @ TR((0, 0, 0), (math.pi / 2, 0, math.pi / 2))
s = MB("TM_Ring_Mitte", "Lack", MIDF)
s.ring(2.85, 3.16, 0.34, MID, seg=224, ch=0.04)
ring_mid = done(s, ring_out)
s = MB("TM_Ring_Mitte_Messing", "Messing", MIDF)
for sz in (-1, 1):
    s.cyl(0.11, 0.42, TR(C + Vector((0, 0, sz * 3.33))), seg=20)
for k in range(8):
    a = TAU * k / 8 + TAU / 16
    s.box((0.4, 0.22, 0.42), MID @ Matrix.Rotation(a, 4, "Z") @ TR((3.0, 0, 0)), bevel=0.03, seg=2)
for k in range(64):
    a = TAU * k / 64
    for zz in (-0.172, 0.172):
        s.sphere(0.026, MID @ TR((3.1 * math.cos(a), 3.1 * math.sin(a), zz)), seg=8, rings=5)
for sy in (-1, 1):
    s.lathe([(0, 0), (0.2, 0), (0.2, 0.16), (0.15, 0.21), (0, 0.21)], MIDF @ TR((0, sy * 2.86, 0), (sy * math.pi / 2, 0, 0)), seg=32)
done(s, ring_mid)
s = MB("TM_Ring_Mitte_Glow", "GlowViolett", MIDF)
for zz in (-0.172, 0.172):
    s.ring(2.96, 3.05, 0.01, MID @ TR((0, 0, zz)), seg=224)
done(s, ring_mid)

# Innenring: dreht um die Zapfen-Achse (lokal Y des Rahmens INNF), Ebene 50 Grad geneigt.
INNF = MIDF
INN = INNF @ TR((0, 0, 0), (0, rad(50), 0))
s = MB("TM_Ring_Innen", "Stahl", INNF)
s.ring(2.2, 2.46, 0.28, INN, seg=192, ch=0.035)
for k in range(36):
    a = TAU * k / 36
    s.box((0.26, 0.04, 0.3), INN @ Matrix.Rotation(a, 4, "Z") @ TR((2.33, 0, 0)), bevel=0.01, seg=1)
ring_in = done(s, ring_mid)
s = MB("TM_Ring_Innen_Messing", "Messing", INNF)
for sy in (-1, 1):
    s.cyl(0.09, 0.42, INNF @ TR((0, sy * 2.65, 0), (math.pi / 2, 0, 0)), seg=20)
# Zeit-Skala (Messing-Ziffern I..XII) auf der Vorderseite des Innenrings
for k, rn in enumerate(romans):
    a = math.pi / 2 - TAU * k / 12
    me = text_mesh(rn, size=0.13, extrude=0.01, bevel=0.002)
    s.add_mesh(me, INN @ TR((2.33 * math.cos(a), 2.33 * math.sin(a), 0.15), (0, 0, a - math.pi / 2)))
    bpy.data.meshes.remove(me)
done(s, ring_in)
s = MB("TM_Ring_Innen_Glow", "GlowCyan", INNF)
for k in range(12):
    for zz in (-0.142, 0.142):
        s.lathe([(2.26, zz - 0.004), (2.4, zz - 0.004), (2.4, zz + 0.004), (2.26, zz + 0.004)], INN, seg=6, closed=True,
                a0=TAU * k / 12 + 0.12, angle=TAU / 12 * 0.5)
done(s, ring_in)

# ================================================================ 5. Kern: Sanduhr mit leuchtendem Zeitsand
HG = TR(C)  # Drehpunkt der Sanduhr
s = MB("TM_Sanduhr_Messing", "Messing", HG)
for sz in (-1, 1):
    M = TR(C + Vector((0, 0, sz * 1.22)), (0 if sz > 0 else math.pi, 0, 0))
    s.lathe([(0, -0.07), (0.78, -0.07), (0.82, -0.03), (0.82, 0.03), (0.76, 0.07), (0.55, 0.09), (0.45, 0.14),
             (0.2, 0.17), (0.12, 0.24), (0.15, 0.3), (0.1, 0.36), (0.05, 0.42), (0, 0.44)], M, seg=96)
    s.torus(0.8, 0.025, M, seg=96, sides=8)
    for k in range(18):
        a = TAU * k / 18
        s.sphere(0.022, M @ TR((0.66 * math.cos(a), 0.66 * math.sin(a), 0.085)), seg=8, rings=5)
post = []
for z, r in ((-1.15, 0.06), (-1.08, 0.075), (-0.95, 0.045), (-0.7, 0.04), (-0.45, 0.06), (-0.38, 0.06), (-0.3, 0.04),
             (0.3, 0.04), (0.38, 0.06), (0.45, 0.06), (0.7, 0.04), (0.95, 0.045), (1.08, 0.075), (1.15, 0.06)):
    post.append((r, z))
post = [(0, -1.15)] + post + [(0, 1.15)]
for k in range(3):
    a = TAU * k / 3 + math.pi / 2
    s.lathe(post, TR(C + Vector((0.66 * math.cos(a), 0.66 * math.sin(a), 0))), seg=20)
    s.sphere(0.07, TR(C + Vector((0.66 * math.cos(a), 0.66 * math.sin(a), 0))), seg=16, rings=8)
# Taillenring
s.torus(0.12, 0.03, TR(C), seg=48, sides=8)
hourglass = done(s, ring_in)
bulb = [(0.06, -1.14), (0.42, -1.12), (0.54, -1.02), (0.58, -0.85), (0.55, -0.62), (0.44, -0.38), (0.26, -0.18),
        (0.12, -0.07), (0.08, 0.0), (0.12, 0.07), (0.26, 0.18), (0.44, 0.38), (0.55, 0.62), (0.58, 0.85), (0.54, 1.02),
        (0.42, 1.12), (0.06, 1.14)]
s = MB("TM_Sanduhr_Glas", "Glas", HG)
s.lathe(catmull(bulb, 4), HG, seg=96)
done(s, hourglass)
s = MB("TM_Sanduhr_Sand", "GlowAmber", HG)
s.lathe([(0, -1.11), (0.41, -1.11), (0.52, -1.0), (0.55, -0.86), (0.4, -0.75), (0.2, -0.66), (0.06, -0.6), (0, -0.59)], HG, seg=64)
s.lathe([(0, 0.075), (0.08, 0.06), (0.16, 0.14), (0.3, 0.26), (0.42, 0.4), (0.5, 0.56), (0.38, 0.58), (0.2, 0.55), (0, 0.53)], HG, seg=64)
s.cyl(0.014, 0.66, TR(C + Vector((0, 0, -0.27))), seg=8)
done(s, hourglass)
s = MB("TM_Kern_Splitter", "GlowCyan", HG)
for k in range(8):
    a = TAU * k / 8
    pos = C + Vector((1.45 * math.cos(a), 1.45 * math.sin(a), 0.35 * math.sin(3 * a)))
    s.gem([(0, -0.26), (0.09, -0.06), (0.09, 0.06), (0, 0.26)], TR(pos, (rad(25) * math.cos(a), rad(25) * math.sin(a), a)), sides=6)
done(s, None, smooth=10)
s = MB("TM_Kern_Halo", "GlowViolett", HG)
s.torus(1.25, 0.025, TR(C, (rad(70), 0, rad(20))), seg=96, sides=8)
s.torus(1.38, 0.02, TR(C, (rad(-60), rad(30), 0)), seg=96, sides=8)
done(s, None)
# Strahler oben (hängt am Bogen) und Linse unten
s = MB("TM_Strahler_Messing", "Messing")
s.lathe([(0, 12.45), (0.3, 12.45), (0.36, 12.3), (0.3, 12.12), (0.42, 11.95), (0.42, 11.85), (0.25, 11.72), (0.18, 11.55),
         (0.0, 11.55)], seg=48)
for k in range(4):
    a = TAU * k / 4 + TAU / 8
    s.tube(catmull([(0.3 * math.cos(a), 0.3 * math.sin(a), 11.9), (0.38 * math.cos(a), 0.38 * math.sin(a), 11.55),
                    (0.16 * math.cos(a), 0.16 * math.sin(a), 11.3)], 6), 0.025, sides=8)
done(s)
s = MB("TM_Strahler_Glow", "GlowViolett")
s.sphere(0.13, TR((0, 0, 11.45)), seg=24, rings=12)
done(s)

# ================================================================ 6. Steuerpult
PSI = math.atan2(0.609, 0.793)
P0 = Vector((3.35, -4.35, TOP + 0.05))
G = TR(P0, (0, 0, PSI))
s = MB("TM_Pult_Stahl", "Stahl")
s.box((1.55, 0.95, 0.12), G @ TR((0, 0, 0.06)), bevel=0.03, seg=2)
s.box((1.3, 0.72, 0.85), G @ TR((0, 0.02, 0.53)), bevel=0.05, seg=3)
s.box((1.05, 0.12, 0.75), G @ TR((0, 0.42, 1.55)), bevel=0.04, seg=3)  # Monitor-Gehäuse
s.box((0.2, 0.1, 0.4), G @ TR((0, 0.45, 1.05)), bevel=0.03, seg=2)
done(s)
s = MB("TM_Pult_Lack", "Lack")
DESK = G @ TR((0, -0.02, 1.02), (rad(22), 0, 0))
s.box((1.7, 0.95, 0.1), DESK, bevel=0.035, seg=3)
for sx in (-1, 1):
    s.box((0.06, 0.6, 0.7), G @ TR((sx * 0.68, 0.02, 0.5)), bevel=0.02, seg=2)
done(s)
s = MB("TM_Pult_Dunkel", "Dunkel")
for i in range(6):
    s.box((0.9, 0.02, 0.035), G @ TR((0, -0.345, 0.3 + i * 0.08)), bevel=0.008, seg=1)
s.box((0.92, 0.02, 0.6), G @ TR((0, 0.355, 1.55)))  # Bildschirm-Rahmen
done(s)
s = MB("TM_Pult_Messing", "Messing")
# Kante um die Platte
TOPF = DESK @ TR((0, 0, 0.05))
s.tube(catmull([(-0.86, -0.49, 0), (0.86, -0.49, 0), (0.86, 0.49, 0), (-0.86, 0.49, 0)], 1, closed=True), 0.025, sides=8,
       closed=True, M=TOPF)
# Anzeigen-Fassungen (2), Hebel-Sockel (3), Knopf-Ringe
for gx in (-0.55, -0.2):
    s.lathe([(0.15, 0), (0.17, 0), (0.17, 0.05), (0.15, 0.06), (0.14, 0.03), (0.14, 0.0)], TOPF @ TR((gx, 0.2, 0)), seg=48, closed=True)
for i in range(3):
    s.box((0.08, 0.3, 0.03), TOPF @ TR((0.42 + i * 0.14, 0.12, 0.015)), bevel=0.01, seg=1)
for i in range(2):
    for j in range(4):
        s.torus(0.055, 0.012, TOPF @ TR((-0.62 + j * 0.16, -0.22 - i * 0.14, 0.01)), seg=24, sides=6)
s.torus(0.16, 0.025, TOPF @ TR((0.55, -0.27, 0.02)), seg=32, sides=8)
done(s)
s = MB("TM_Pult_Warnring", "Warnfarbe")
s.cyl(0.15, 0.03, TOPF @ TR((0.55, -0.27, 0.01)), seg=32)
done(s)
s = MB("TM_Pult_Tasten", "Stahl")
for i in range(3):
    for j in range(7):
        s.box((0.075, 0.06, 0.03), TOPF @ TR((-0.1 + j * 0.09, -0.08 - i * 0.075, 0.015)), bevel=0.008, seg=1)
done(s)
for nm, matname, idx in (("Rot", "GlowRot", (0, 1)), ("Gruen", "GlowGruen", (2, 3))):
    s = MB(f"TM_Pult_Knoepfe_{nm}", matname)
    for i in range(2):
        for j in idx:
            s.lathe([(0, 0.0), (0.04, 0.0), (0.04, 0.025), (0.03, 0.04), (0, 0.045)], TOPF @ TR((-0.62 + j * 0.16, -0.22 - i * 0.14, 0)), seg=16)
    done(s)
s = MB("TM_Startknopf", "GlowRot", TOPF @ TR((0.55, -0.27, 0.03)))
s.lathe([(0, 0), (0.12, 0), (0.12, 0.03), (0.1, 0.07), (0.06, 0.095), (0, 0.1)], TOPF @ TR((0.55, -0.27, 0.03)), seg=32)
done(s)
s = MB("TM_Pult_Bildschirm", "GlowCyan")
s.box((0.86, 0.01, 0.54), G @ TR((0, 0.345, 1.55)))
done(s)
s = MB("TM_Pult_Schrift", "Dunkel")
me = text_mesh("ZIEL", size=0.08, extrude=0.004, bevel=0.0)
s.add_mesh(me, G @ TR((0, 0.338, 1.72), (math.pi / 2, 0, 0)))
bpy.data.meshes.remove(me)
me = text_mesh("DRACHENWELT", size=0.11, extrude=0.004, bevel=0.0)
s.add_mesh(me, G @ TR((0, 0.338, 1.55), (math.pi / 2, 0, 0)))
bpy.data.meshes.remove(me)
for i in range(5):
    s.box((0.1 + 0.05 * i, 0.004, 0.025), G @ TR((-0.3 + i * 0.15, 0.338, 1.36)))
done(s)
for i in range(3):
    piv = TOPF @ TR((0.42 + i * 0.14, 0.12, 0.03), (rad(-25 + i * 20), 0, 0))
    h = MB(f"TM_Hebel_{i + 1}", "Stahl", piv)
    h.cyl(0.018, 0.32, piv @ TR((0, 0, 0.16)), seg=12)
    h.cyl(0.04, 0.03, piv @ TR((0, 0, 0)), seg=16)
    done(h)
    h = MB(f"TM_Hebel_{i + 1}_Knauf", ["GlowRot", "GlowAmber", "GlowGruen"][i], piv)
    h.sphere(0.05, piv @ TR((0, 0, 0.34)), seg=16, rings=10)
    done(h, OBJ[f"TM_Hebel_{i + 1}"])
for gi, gx in enumerate((-0.55, -0.2)):
    s = MB(f"TM_Anzeige_{gi + 1}_Blatt", "Ziffernblatt")
    s.cyl(0.145, 0.02, TOPF @ TR((gx, 0.2, 0.02)), seg=48)
    done(s)
    s = MB(f"TM_Anzeige_{gi + 1}_Skala", "Dunkel")
    for k in range(11):
        a = rad(210) - rad(240) * k / 10
        s.box((0.035, 0.008, 0.006), TOPF @ TR((gx + 0.11 * math.cos(a), 0.2 + 0.11 * math.sin(a), 0.032), (0, 0, a)))
    done(s)
    piv = TOPF @ TR((gx, 0.2, 0.035), (0, 0, rad(40 - gi * 70)))
    n = MB(f"TM_Anzeige_{gi + 1}_Nadel", "GlowRot", piv)
    n.box((0.11, 0.012, 0.006), piv @ TR((0.045, 0, 0)))
    n.cyl(0.015, 0.01, piv, seg=12)
    done(n)
    s = MB(f"TM_Anzeige_{gi + 1}_Glas", "Glas")
    s.cyl(0.15, 0.01, TOPF @ TR((gx, 0.2, 0.05)), seg=48)
    done(s)

# ================================================================ 7. Energie-Türme und Kabel
st, gl, co, ms, ku = (MB("TM_Turm_Stahl", "Stahl"), MB("TM_Turm_Glas", "Glas"), MB("TM_Turm_Spule", "GlowCyan"),
                      MB("TM_Turm_Messing", "Messing"), MB("TM_Turm_Kupfer", "Kupfer"))
kab = MB("TM_Kabel", "Kabel")
TW = []
for k in range(4):
    a = TAU * (k + 0.5) / 4
    R = 8.6
    b = Vector((R * math.cos(a), R * math.sin(a), 0))
    TW.append((a, b))
    M = TR(b)
    st.lathe([(0, 0), (0.95, 0), (0.95, 0.2), (0.85, 0.3), (0.7, 0.36), (0.62, 0.62), (0.62, 0.92), (0.5, 1.02), (0, 1.02)], M, seg=64)
    for j in range(8):
        aa = TAU * j / 8
        st.box((0.3, 0.12, 0.25), M @ TR((0.82 * math.cos(aa), 0.82 * math.sin(aa), 0.32), (0, 0, aa)), bevel=0.03, seg=1)
    gl.cyl(0.42, 2.6, M @ TR((0, 0, 2.3)), seg=48)
    ms.cyl(0.05, 2.6, M @ TR((0, 0, 2.3)), seg=12)
    helix = []
    turns, steps = 18, 22
    for i in range(turns * steps + 1):
        t = i / steps
        helix.append((0.27 * math.cos(TAU * t), 0.27 * math.sin(TAU * t), 1.15 + 2.3 * i / (turns * steps)))
    co.tube(helix, 0.03, sides=8, M=M)
    for z in (1.0, 2.3, 3.6):
        ms.torus(0.46, 0.04, M @ TR((0, 0, z)), seg=48, sides=8)
    for j in range(4):
        aa = TAU * j / 4 + TAU / 8
        ms.cyl(0.03, 2.6, M @ TR((0.47 * math.cos(aa), 0.47 * math.sin(aa), 2.3)), seg=10)
    st.lathe([(0, 3.58), (0.55, 3.58), (0.6, 3.72), (0.45, 3.88), (0.25, 3.98), (0.13, 4.6), (0, 4.6)], M, seg=64)
    for z, Rr in ((4.05, 0.52), (4.28, 0.44), (4.48, 0.36)):
        ku.torus(Rr, 0.085, M @ TR((0, 0, z)), seg=64, sides=12)
    ms.sphere(0.2, M @ TR((0, 0, 4.78)), seg=24, rings=12)
    co.sphere(0.1, M @ TR((0, 0, 5.03)), seg=16, rings=8)
    ms.cyl(0.03, 0.5, M @ TR((0, 0, 5.2)), seg=8, r2=0.003)
    # Bodenkabel zur Buchse am Sockel
    dirv = Vector((math.cos(a), math.sin(a), 0))
    sock = dirv * 7.68 + Vector((0, 0, 0.22))
    side = Vector((-dirv.y, dirv.x, 0))
    for off in (-0.25, 0.25):
        p0 = b - dirv * 0.75 + side * off + Vector((0, 0, 0.25))
        kab.tube(catmull([p0, b - dirv * 0.85 + side * off * 0.8 + Vector((0, 0, 0.06)), sock + dirv * 0.35 + side * off * 0.4 + Vector((0, 0, 0.05)), sock], 8), 0.06, sides=10)
    # Hängekabel vom Turm-Kopf zur Säule
    px = PX if math.cos(a) > 0 else -PX
    p_top = b + Vector((0, 0, 4.1)) - dirv * 0.5
    p_col = Vector((px + (0.0), 0.9 * (1 if math.sin(a) > 0 else -1), 8.9))
    pts = []
    for i in range(25):
        t = i / 24
        p = p_top.lerp(p_col, t)
        p.z -= 1.6 * math.sin(math.pi * t)
        pts.append(p)
    kab.tube(pts, 0.065, sides=10)
for ob in (st, gl, co, ms, ku, kab):
    done(ob)

# ================================================================ Hierarchie-Kontrolle und Statistik
stats = {}
total = 0
for ob in scene.objects:
    if ob.type == "MESH" and ob.name.startswith("TM_"):
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        stats[ob.name] = tris
        total += tris
stats["_TOTAL"] = total
stats["_OBJECTS"] = len([o for o in scene.objects if o.name.startswith("TM_")])
with open(os.path.join(OUT, "stats.json"), "w", encoding="utf-8") as f:
    json.dump(dict(sorted(stats.items(), key=lambda kv: -kv[1])), f, indent=1)

# ================================================================ Render-Szene (nicht exportiert)
world = bpy.data.worlds.new("Nacht")
scene.world = world
try:
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*lin("#1B1438"), 1)
    bg.inputs[1].default_value = 0.8
except Exception:
    pass
me = bpy.data.meshes.new("Render_Boden")
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, segments=96, radius=40)
bm.to_mesh(me)
bm.free()
floor = bpy.data.objects.new("Render_Boden", me)
scene.collection.objects.link(floor)
me.materials.append(mat("Render_Boden_Mat", "#2A2440", rough=0.7))


def light(name, kind, loc, energy, color="#FFFFFF", size=1.0, rot=(0, 0, 0)):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = lin(color)
    if kind == "AREA":
        ld.size = size
    elif kind in ("POINT", "SPOT"):
        ld.shadow_soft_size = size
    ob = bpy.data.objects.new(name, ld)
    ob.location = loc
    ob.rotation_euler = rot
    scene.collection.objects.link(ob)
    return ob


light("Render_Key", "AREA", (-10, -12, 16), 12000, "#FFE6C8", 8, (rad(45), 0, rad(-40)))
light("Render_Fill", "AREA", (12, -6, 8), 3500, "#9FC8FF", 8, (rad(60), 0, rad(60)))
light("Render_Rim", "AREA", (0, 14, 12), 6000, "#C47CFF", 8, (rad(-50), 0, rad(180)))
light("Render_Kern", "POINT", tuple(C), 900, "#FFB43C", 0.4)
light("Render_Linse", "POINT", (0, 0, 2.6), 150, "#3CF0FF", 0.3)

cam_d = bpy.data.cameras.new("Render_Cam")
cam_d.lens = 32
cam = bpy.data.objects.new("Render_Cam", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam


def aim(ob, loc, target):
    ob.location = loc
    d = Vector(target) - Vector(loc)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


VIEWS = {
    "1_schraeg": ((-15.5, -20.0, 10.5), (0, 0, 6.4)),
    "2_vorne": ((0, -25.0, 7.6), (0, 0, 7.0)),
    "3_pult": ((6.4, -8.6, 3.6), (2.8, -3.6, 2.4)),
    "4_kern": ((-3.2, -7.4, 7.0), (0, 0, 6.3)),
    "5_hinten": ((14.0, 17.5, 9.5), (0, 0, 6.4)),
    "6_uhr": ((2.2, -6.0, 12.2), (0, -0.4, 12.4)),
    "7_saeule": ((11.5, -5.5, 7.5), (5.2, 0, 6.6)),
}

# Speichern (vor dem Rendern), FBX nur mit TM_-Objekten und Wurzel
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Zeitmaschine.blend"))
for ob in scene.objects:
    ob.select_set(ob.name.startswith("TM_") or ob.name == "Zeitmaschine")
try:
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "Zeitmaschine.fbx"), use_selection=True,
                             object_types={"MESH", "EMPTY"}, mesh_smooth_type="FACE", add_leaf_bones=False,
                             apply_scale_options="FBX_SCALE_ALL")
except Exception as e:
    print("FBX-Export fehlgeschlagen:", e)

if DO_RENDER:
    r = scene.render
    ok = False
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            r.engine = eng
            ok = True
            break
        except Exception:
            pass
    r.resolution_x, r.resolution_y = 1600, 1000
    r.film_transparent = False
    try:
        scene.eevee.taa_render_samples = 48
    except Exception:
        pass
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    os.makedirs(os.path.join(OUT, "renders"), exist_ok=True)
    for nm, (loc, tgt) in VIEWS.items():
        aim(cam, loc, tgt)
        r.filepath = os.path.join(OUT, "renders", nm + ".png")
        bpy.ops.render.render(write_still=True)
print("FERTIG", json.dumps({"total": total}))
