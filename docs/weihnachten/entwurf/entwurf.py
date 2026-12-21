import bpy, math, random, sys, os, re
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox -> Blender

DINO = {}
for f in ("a.txt", "b.txt", "c.txt", "d.txt"):
    cur = None
    for line in open(os.path.join(HERE, f), encoding="utf8"):
        line = line.strip()
        if line.startswith("#"):
            cur = DINO.setdefault(line[1:], [])
        elif cur is not None and line.count(";") >= 17:
            p = line.split(";")
            v = [float(x) for x in p[3:18]]
            m = Matrix(((v[3], v[4], v[5], v[0]), (v[6], v[7], v[8], v[1]), (v[9], v[10], v[11], v[2]), (0, 0, 0, 1)))
            cur.append(dict(n=p[0], k=p[2], m=m, s=v[12:15], c=p[18], r=p[19], neon=p[20] == "N"))


def lin(h):
    if isinstance(h, str):
        h = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in h]


MATS = {}


def mat(col, glow=0.0, rough=0.55, metal=0.0, alpha=1.0):
    key = (col, glow, rough, metal, alpha)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    c = lin(col) + [1]
    b.inputs["Base Color"].default_value = c
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        m.surface_render_method = "BLENDED"
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = glow
    MATS[key] = m
    return m


CUBE = [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, .5, -.5), (-.5, .5, -.5), (-.5, -.5, .5), (.5, -.5, .5), (.5, .5, .5), (-.5, .5, .5)]
CUBEF = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
WEDGE = [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (-.5, .5, .5), (.5, .5, .5)]
WEDGEF = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)]
CORNER = [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (.5, .5, -.5)]
CORNERF = [(0, 1, 2, 3), (0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)]


def mesh(verts, faces, size, world, material, bevel=0.0):
    me = bpy.data.meshes.new("p")
    me.from_pydata([(v[0] * size[0], v[1] * size[1], v[2] * size[2]) for v in verts], [], faces)
    me.materials.append(material)
    me.validate()
    o = bpy.data.objects.new("p", me)
    bpy.context.collection.objects.link(o)
    o.matrix_world = C @ world
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 2
    return o


def T(x, y, z):
    return Matrix.Translation((x, y, z))


def R(ax, deg):
    return Matrix.Rotation(math.radians(deg), 4, ax)


def box(m, size, material, bevel=None):
    return mesh(CUBE, CUBEF, size, m, material, min(size) * .12 if bevel is None else bevel)


def ball(m, d, material, seg=20):
    me = bpy.data.meshes.new("s")
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=d / 2)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(me)
    me.materials.append(material)
    o = bpy.data.objects.new("s", me)
    bpy.context.collection.objects.link(o)
    o.matrix_world = C @ m
    return o


def cone(a, b, r1, r2, material, seg=12):
    """Kegel von a nach b (Roblox-Koordinaten)."""
    import bmesh
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=max(r2, 1e-4), depth=d.length)
    me = bpy.data.meshes.new("c")
    bm.to_mesh(me)
    me.materials.append(material)
    o = bpy.data.objects.new("c", me)
    bpy.context.collection.objects.link(o)
    o.matrix_world = C @ (Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    return o


RED, DRED, WHITE, GOLD, GREEN, BLACK = "c81e28", "8e1119", "f7f7f4", "ffc93c", "1f8a43", "1c1c22"
LIGHTS = ["ff3b3b", "ffd23b", "3bff74", "3bb6ff", "ff6be6"]


def fur():
    return mat(WHITE, rough=.95)


def dino(name, recolor=None, off=None, skip=None):
    off = off or Matrix()
    for p in DINO[name]:
        if skip and skip(p):
            continue
        col, glow = p["c"], 2.0 if p["neon"] else 0
        if recolor:
            r = recolor(p)
            if r:
                col, glow = r if isinstance(r, tuple) else (r, 0)
        v, f = (CUBE, CUBEF) if p["k"] == "Block" else (WEDGE, WEDGEF) if p["k"] == "WedgePart" else (CORNER, CORNERF)
        mesh(v, f, p["s"], off @ p["m"], mat(col, glow), 0.012 if min(p["s"]) > .1 else 0)


def part(name, n):
    return next(p for p in DINO[name] if p["n"] == n)


def santa_hat(base, w, d, lean=9, side=-13, h=1.0):
    """base = Mitte der Kopf-Oberseite."""
    red = mat(RED, rough=.85)
    box(base @ T(0, .1 * w, 0), (w * 1.12, .24 * w, d * 1.12), fur(), .07 * w)
    m = base @ T(0, .2 * w, 0)
    for i, k in enumerate((.94, .78, .6, .42, .26)):
        step = .26 * w * h
        m = m @ R("X", lean) @ R("Z", side) @ T(0, step * .5, 0)
        box(m, (w * k, step * 1.35, d * k), red, .04 * w)
        m = m @ T(0, step * .5, 0)
    ball(m @ T(0, .1 * w, 0), .42 * w, fur())


def top_hat(base, w):
    bl = mat(BLACK, rough=.6)
    box(base @ T(0, .05 * w, 0), (1.5 * w, .1 * w, 1.5 * w), bl)
    box(base @ T(0, .5 * w, 0), (w, .85 * w, w), bl)
    box(base @ T(0, .2 * w, 0), (1.05 * w, .2 * w, 1.05 * w), mat(RED, rough=.7))
    box(base @ T(0, .2 * w, -.53 * w), (.22 * w, .24 * w, .05 * w), mat(GOLD, metal=.8, rough=.3))


def bell(m, s):
    g = mat(GOLD, metal=.9, rough=.25)
    ball(m, s, g)
    box(m @ T(0, -.1 * s, 0), (s * 1.06, .1 * s, s * 1.06), mat("c98a14", metal=.9, rough=.3))
    ball(m @ T(0, -.5 * s, 0), .28 * s, mat(BLACK))


def scarf(p, sx=1.14, sy=1.14, th=.42, col=RED, tail=1.7, bellsize=.5, z=0):
    m, s = p["m"], p["s"]
    r, w = mat(col, rough=.9), fur()
    X, Y = s[0] * sx, s[1] * sy
    box(m @ T(0, 0, z), (X, Y, th), r, .07)
    for i in range(-2, 3):
        box(m @ T(i * X / 4.2, 0, z), (X * .07, Y * 1.02, th * 1.03), w, .01)
    for k in (-1, 1):
        box(m @ T(0, k * Y * .25, z), (X * 1.02, Y * .07, th * 1.03), w, .01)
    t = m @ T(X * .54, -Y * .15, z) @ R("Z", 8)
    for i in range(5):
        box(t @ T(0, -(i + .5) * tail / 5, 0), (.12, tail / 5 * 1.02, th * .95), r if i % 2 == 0 else w, .02)
    if bellsize:
        bell(m @ T(0, -Y * .5 - bellsize * .35, z - th * .5), bellsize)


def bulb(p, d=.2, i=0):
    glow(p if isinstance(p, Matrix) else T(*p), d, LIGHTS[i % 5], 3.0, .17)


def wire(pts, r=.025):
    g = mat("1b4a2c")
    for a, b in zip(pts, pts[1:]):
        if (Vector(a) - Vector(b)).length > .01:
            cone(a, b, r, r, g, 6)


def antlers(base, s):
    br = mat("7a4a24", rough=.8)
    for k in (-1, 1):
        a = Vector((k * .22 * s, 0, 0))
        pts = [a, a + Vector((k * .35 * s, .55 * s, .1 * s)), a + Vector((k * .5 * s, 1.15 * s, .25 * s)), a + Vector((k * .35 * s, 1.7 * s, .3 * s))]
        W = lambda v: base @ v
        for i in range(3):
            cone(W(pts[i]), W(pts[i + 1]), (.12 - .025 * i) * s, (.095 - .025 * i) * s, br, 6)
        for i, d in ((1, (k * .42, .3, -.1)), (2, (k * .4, .3, 0)), (1, (-k * .05, .42, -.35))):
            cone(W(pts[i]), W(pts[i] + Vector(d) * s), .08 * s, .03 * s, br, 6)


def bow(m, s, col=GOLD):
    g = mat(col, rough=.35, metal=.3 if col == GOLD else 0)
    for k in (-1, 1):
        ball(m @ R("Z", k * 14) @ T(k * .62 * s, .12 * s, 0) @ Matrix.Diagonal((1.15, .72, .5, 1)), s, g)
        box(m @ R("Z", k * 32) @ T(k * .12 * s, -.55 * s, .02 * s), (.24 * s, .95 * s, .12 * s), g, .04 * s)
    ball(m, .46 * s, g)


def present(m, s, col, rib):
    box(m @ T(0, s * .5, 0), (s, s, s), mat(col), .03 * s)
    box(m @ T(0, s * .5, 0), (s * 1.03, s * 1.02, s * .18), mat(rib), 0)
    box(m @ T(0, s * .5, 0), (s * .18, s * 1.02, s * 1.03), mat(rib), 0)
    bow(m @ T(0, s * 1.1, 0), s * .35, rib)


def carrot(a, b, r):
    cone(a, b, r, .02, mat("ff7a1a"), 10)


WRAP = re.compile(r"^(Body|Neck|s\d|chest|cape|keel|flk|gill|scar|flank|bump|ut[LRf\d]|neckm|Scute|wither|spot)")


def section(name, c, axis, half, inc=WRAP, off=None):
    """Punkte aller passenden Teile in der Scheibe um c (senkrecht zu axis) als 2D-Hülle."""
    c, a = Vector(c), Vector(axis).normalized()
    u = Vector((1, 0, 0)) if abs(a.x) < .9 else Vector((0, 0, 1))
    v = a.cross(u).normalized()
    u = v.cross(a).normalized()
    pts = []
    for p in DINO[name]:
        if not inc.match(p["n"]):
            continue
        V = [p["m"] @ Vector((x * p["s"][0], y * p["s"][1], z * p["s"][2])) for x, y, z in (CUBE if p["k"] == "Block" else WEDGE if p["k"] == "WedgePart" else CORNER)]
        for i in range(len(V)):
            for j in range(i + 1, len(V)):
                for k in range(15):
                    q = V[i].lerp(V[j], k / 14) - c
                    if abs(q.dot(a)) <= half:
                        pts.append((round(q.dot(u), 3), round(q.dot(v), 3)))
    return hull(pts), c, a, u, v


def hull(pts):
    pts = sorted(set(pts))

    def half(ps):
        h = []
        for p in ps:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(p)
        return h
    a, b = half(pts), half(pts[::-1])
    h = a[:-1] + b[:-1]
    out = []  # winzige Kanten weglassen
    for p in h:
        if not out or math.dist(p, out[-1]) > .18:
            out.append(p)
    return out


def band(sec, width, t, material, shift=0.0, gap=.03, stripe=None, step=.55):
    """Band, das eng um den Körper liegt."""
    h, c, a, u, v = sec
    n = len(h)
    run = 0.0
    for i in range(n):
        p, q = Vector(h[i]), Vector(h[(i + 1) % n])
        d = q - p
        L = d.length
        e = d.normalized()
        o = Vector((e.y, -e.x))
        m2 = (p + q) / 2 + o * (gap + t / 2)
        X = u * e.x + v * e.y
        Y = u * o.x + v * o.y
        pos = c + u * m2.x + v * m2.y + a * shift
        M = Matrix(((X.x, Y.x, a.x, pos.x), (X.y, Y.y, a.y, pos.y), (X.z, Y.z, a.z, pos.z), (0, 0, 0, 1)))
        box(M, (L + 2 * t * .75, t, width), material, t * .3)
        if stripe:
            x = step - (run % step)
            while x < L:
                box(M @ T(x - L / 2, 0, 0), (step * .36, t * 1.1, width * 1.02), stripe, t * .25)
                x += step
        run += L


def sidepoint(sec, frac=.35):
    h, c, a, u, v = sec
    best = max(h, key=lambda p: p[0])
    return c + u * best[0]


def outer(name, y0, y1, z0, z1, side=1):
    best = -9
    for p in DINO[name]:
        for x, y, z in CUBE:
            q = p["m"] @ Vector((x * p["s"][0], y * p["s"][1], z * p["s"][2]))
            if y0 <= q.y <= y1 and z0 <= q.z <= z1:
                best = max(best, q.x * side)
    return best


def scarf2(name, c, axis, w=.55, t=.16, col=RED, col2=WHITE, L=1.5, tw=.5, knot=None, bells=0, sec=None):
    sec = sec or section(name, c, axis, w * .62)
    r, s = mat(col, rough=.95), mat(col2, rough=.95)
    band(sec, w * .62, t, r, -w * .28, .03, s, .62)
    band(sec, w * .62, t * 1.25, r, w * .24, .05, s, .7)
    k = Vector(knot) if knot else sidepoint(sec) + Vector((t, -.1, 0))
    box(Matrix.Translation(k) @ R("X", 20), (t * 2.2, tw * .95, tw * .95), r, .06)
    for j, (dz, LL, tilt) in enumerate(((-.22 * tw, L, 7), (.3 * tw, L * .78, -9))):
        x = k.x + t * .3
        if name:
            x = max(x, outer(name, k.y - LL, k.y, k.z - .6, k.z + .6) + t * .7)
        B = Matrix.Translation((x + j * .05, k.y - .05, k.z + dz)) @ R("X", tilt)
        n = 6
        for i in range(n):
            box(B @ T(0, -(i + .5) * LL / n, 0), (t * .8, LL / n * 1.03, tw), r if i % 2 == 0 else s, .03)
        for f in range(4):
            box(B @ T(0, -LL - .08, (f - 1.5) * tw / 4.2), (t * .6, .18, tw * .15), s, .01)
    if bells:
        bell(Matrix.Translation(k + Vector((t * 1.6, -.1, 0))), bells)


def glow(m, d, col, strength=6.0, a=.2):
    """Leuchtkugel mit weichem Schein."""
    ball(m, d, mat(col, strength, rough=.2), 16)
    for k, al in ((1.45, a * .5),):
        o = ball(m, d * k, mat(col, strength * .5, alpha=al), 14)
        o.visible_shadow = False


def aura(c, r, h, cols, n=46, seed=3, ring=True, flakes=10, light=60, swirl=0):
    c = Vector(c)
    random.seed(seed)
    camdir = Vector((math.sin(math.radians(AZ)), 0, -math.cos(math.radians(AZ))))
    front = lambda x, y, z: (Vector((x, 0, z)) - Vector((c.x, 0, c.z))).normalized().dot(camdir) > .25 and y > 1.0
    if ring:
        for k, (rr, al) in enumerate(((r, .75), (r * 1.1, .16))):
            N = 40
            for i in range(N):
                a0, a1 = i / N * 2 * math.pi, (i + 1) / N * 2 * math.pi
                p, q = Vector((math.cos(a0) * rr, .06, math.sin(a0) * rr)), Vector((math.cos(a1) * rr, .06, math.sin(a1) * rr))
                o = cone(c + p, c + q, .05 if k == 0 else .09, .05 if k == 0 else .09, mat(cols[0], 4.0, alpha=al), 6)
                o.visible_shadow = False
    for i in range(n):
        a = random.uniform(0, 2 * math.pi)
        d = r * random.uniform(.8, 1.12)
        y = random.uniform(.1, h)
        s = random.uniform(.05, .11) * (1.25 - .6 * y / h) * r / 4.5
        if front(c.x + math.cos(a) * d, y, c.z + math.sin(a) * d):
            continue
        box(T(c.x + math.cos(a) * d, y, c.z + math.sin(a) * d) @ R("Y", random.uniform(0, 90)) @ R("X", 45), (s, s * 2.2, s), mat(random.choice(cols), 5.0), 0)
    for i in range(flakes):
        a = random.uniform(0, 2 * math.pi)
        fy = random.uniform(.6, h)
        if front(c.x + math.cos(a) * r, fy, c.z + math.sin(a) * r):
            continue
        flake(T(c.x + math.cos(a) * r, fy, c.z + math.sin(a) * r) @ R("Y", random.uniform(20, 60)), random.uniform(.3, .6))
    for s in range(swirl):
        N = 60
        for i in range(N):
            t = i / N
            a = t * 2.6 * math.pi + s * 2 * math.pi / swirl
            rr = r * (1.05 - .12 * t)
            b = .2 * math.sin(math.pi * min(1, t * 1.15 + .05)) + .03
            if front(c.x + math.cos(a) * rr, .3 + t * h, c.z + math.sin(a) * rr):
                continue
            box(T(c.x + math.cos(a) * rr, .3 + t * h, c.z + math.sin(a) * rr) @ R("Y", -math.degrees(a)) @ R("X", 28), (b * .5, b * .8, .5), mat(cols[(i + s) % len(cols)], 3.2, alpha=.85), .02)
    if light:
        for dy, e in ((1.2, light), (h * .8, light * .6)):
            L = bpy.data.lights.new("a", "POINT")
            L.energy = e * 4
            L.color = lin(cols[0])
            L.shadow_soft_size = 1.5
            o = bpy.data.objects.new("a", L)
            bpy.context.collection.objects.link(o)
            o.location = C @ Vector((c.x + r * .7, dy, c.z - r * .5))


# ---------------------------------------------------------------- Szenen
def s_trex():
    dino("TyrannosaurusRex")
    h = part("TyrannosaurusRex", "Head")
    santa_hat(h["m"] @ T(0, h["s"][1] / 2, .15), 1.45, 1.25)
    n = part("TyrannosaurusRex", "Neck")["m"]
    c, ax = n @ Vector((0, 0, -.12)), n.to_3x3() @ Vector((0, 0, -1))
    scarf2("TyrannosaurusRex", c, ax, .72, .2, L=1.35, tw=.5, bells=.42, sec=section("TyrannosaurusRex", c, ax, .3, re.compile(r"^(Neck|neckm)")))


def bauble(p, d, col):
    p = Vector(p)
    cone(p + Vector((0, d * .5, 0)), p + Vector((0, d * .5 + .28, 0)), .025, .025, mat(GOLD), 6)
    cone(p + Vector((0, d * .42, 0)), p + Vector((0, d * .62, 0)), d * .17, d * .17, mat(GOLD, metal=.8, rough=.3), 10)
    glow(Matrix.Translation(p), d, col, .75, .13)
    cone(p + Vector((0, -.07 * d, 0)), p + Vector((0, .07 * d, 0)), d * .505, d * .505, mat(GOLD, .3, metal=.6, rough=.3), 20)


def s_trike():
    dino("Triceratops")
    glow(T(0, 2.75, -5.75), .72, "ff2222", 1.8, .16)
    for k in (-1, 1):
        for i, (hx, hy, hz) in enumerate(((.7, 3.55, -4.45), (.85, 3.72, -5.35))):
            bauble((k * hx, hy - .62, hz), .62, ["ff2b3a", "ffc21f"][i])
    rim = [(1.85, 3.9, -2.35), (1.95, 4.35, -2.05), (1.7, 4.82, -1.65), (1.2, 5.1, -1.3), (.6, 5.25, -1.08), (0, 5.3, -1.0)]
    rim = rim + [(-a, b, c) for a, b, c in reversed(rim[:-1])]
    wire(rim)
    for i, p in enumerate(rim):
        bulb(p, .3, i)
    for i, (x, y, z) in enumerate(((1.05, 3.62, -2.85), (0, 4.45, -2.42), (-1.05, 3.62, -2.85))):
        bauble((x, y + .12, z), .72, ["28b8ff", "35d45a", "e34be0"][i])
    sec = section("Triceratops", (0, 2.9, .4), (0, 0, 1), .15)
    h, c, a, u, v = sec
    side = sorted([p for p in h if p[0] > 0], key=lambda p: -p[1])
    pts = [tuple(c + u * p[0] * 1.03 + v * p[1] * 1.03) for p in h]
    wire(pts + pts[:1], .04)
    n = 0
    for a0, b0 in zip(pts, pts[1:] + pts[:1]):
        L = (Vector(a0) - Vector(b0)).length
        for q in range(max(1, int(L / .55))):
            n += 1
            bulb(tuple(Vector(a0).lerp(Vector(b0), (q + .5) / max(1, int(L / .55)))), .26, n)


def s_brachio():
    dino("Brachiosaurus")
    segs = [Vector((0, 3.7, -1.35)), Vector((0, 4.558, -1.704)), Vector((0, 5.5, -1.95)), Vector((0, 6.447, -2.105)), Vector((0, 7.2, -2.35))]
    rad = [.92, .68, .56, .46, .4]
    pts = []
    N = 46
    for i in range(N + 1):
        t = i / N * (len(segs) - 1)
        j = min(int(t), len(segs) - 2)
        f = t - j
        c = segs[j].lerp(segs[j + 1], f)
        r = rad[j] * (1 - f) + rad[j + 1] * f
        a = i / N * 5.2 * 2 * math.pi
        pts.append((c.x + math.cos(a) * r, c.y, c.z + math.sin(a) * r))
    wire(pts)
    for i in range(1, N, 2):
        bulb(pts[i], .19, i // 2)
    antlers(T(0, 8.12, -2.85), .72)
    ball(T(0, 7.42, -4.1), .4, mat("ff2222", 1.8))


def s_mega():
    dino("Megalodon")
    santa_hat(T(0, 4.47, -6.35), 1.9, 1.7)
    z = -3.55
    sec = section("Megalodon", (0, 3.35, z), (0, 0, 1), .5)
    band(sec, .95, .12, mat(RED, rough=.45), 0, .04)
    band(sec, .28, .19, mat(GOLD, metal=.4, rough=.3), 0, .04)
    top = max(sec[1].y + p[1] * sec[4].y for p in sec[0])
    bow(T(0, top + .62, z), 1.55)
    bow(Matrix.Translation(sidepoint(sec) + Vector((.32, .35, 0))) @ R("Y", 90), 1.05)


def ice():
    return mat("bfe9ff", .25, rough=.08)


def flake(m, s):
    w = mat("e9f8ff", 2.2)
    for a in (0, 60, 120):
        q = m @ R("Z", a)
        box(q, (s, s * .09, s * .05), w, 0)
        for k in (-1, 1):
            for b in (45, -45):
                box(q @ T(k * s * .32, 0, 0) @ R("Z", b), (s * .3, s * .07, s * .05), w, 0)


def s_dragon():
    D = "Dragon_TyrannosaurusRex"
    dino(D)
    i = 0
    for side in ("L", "R"):
        for f in range(4):
            p = part(D, "wf%s%d" % (side, f))
            L = p["s"][2]
            pts = []
            for j in range(6):
                q = p["m"] @ Vector((0, .16, -L / 2 + L * j / 5))
                pts.append(tuple(q))
            wire(pts, .03)
            for j in range(6):
                i += 1
                bulb(pts[j], .24, i)
        for h in range(4):
            p = part(D, "ho%s%d" % (side, h))
            c = p["m"].translation
            for dz in (-.2, .12):
                cone((c.x, c.y - .02, c.z + dz), (c.x, c.y - .75 + .09 * h, c.z + dz), .1, .005, ice(), 6)
    random.seed(4)
    for _ in range(42):
        flake(T(random.uniform(-7, 7), random.uniform(.6, 10.5), random.uniform(-4, 4)) @ R("Y", random.uniform(-40, 40)) @ R("Z", random.uniform(0, 60)), random.uniform(.25, .6))


def sleigh(o):
    r, dr = mat(RED, rough=.3), mat(DRED, rough=.4)
    g = mat(GOLD, metal=.85, rough=.25)
    w = fur()
    P = lambda x, y, z: o @ Vector((x, y, z))
    # Kufen: geschwungen, mit Streben und Trittbrett
    for k in (-1, 1):
        pts = [(2.5, .55), (2.2, .2), (1.2, .12), (0, .1), (-1.6, .12), (-2.5, .3), (-3.05, .8), (-3.1, 1.35), (-2.75, 1.62), (-2.45, 1.4)]
        for a, b in zip(pts, pts[1:]):
            cone(P(k * 1.12, a[1], a[0]), P(k * 1.12, b[1], b[0]), .1, .1, g, 10)
            ball(o @ T(k * 1.12, b[1], b[0]), .2, g, 10)
        for z in (-1.3, 0, 1.3):
            cone(P(k * 1.12, .12, z), P(k * .95, .95, z + .1), .08, .08, g, 8)
        for z in (-1.3, 1.3):
            cone(P(k * 1.12, .5, z), P(k * 1.12, .5, z + .9 * (1 if z < 0 else -1)), .05, .05, g, 8)
    # Wanne aus geschwungenen Platten
    side = [(-2.05, 1.25, 1.0), (-1.4, 1.0, 1.15), (-.6, .95, 1.1), (.3, 1.0, 1.2), (1.1, 1.05, 1.55), (1.75, 1.1, 2.05)]
    box(o @ T(0, .95, -.1), (2.2, .22, 3.9), dr, .05)
    for k in (-1, 1):
        for z, y, h in side:
            box(o @ T(k * 1.12, y + h / 2, z), (.16, h, .86), r, .05)
            box(o @ T(k * 1.12, y + h + .06, z), (.3, .16, .88), g, .06)
            box(o @ T(k * 1.12, y + h + .17, z), (.34, .12, .8), w, .05)
        for z, y, h in side[1:5]:
            box(o @ T(k * 1.215, y + h * .5, z) @ R("X", 45), (.05, .34, .34), g, .02)
            box(o @ T(k * 1.235, y + h * .5, z) @ R("X", 45), (.05, .16, .16), mat("28c06a", .8), .01)
        box(o @ T(k * 1.22, 1.15, -.2), (.06, .1, 3.7), g, .02)
        # Laternen vorne
        box(o @ T(k * 1.2, 2.75, -2.05), (.1, .7, .1), g, .02)
        glow(o @ T(k * 1.2, 3.2, -2.05), .32, "ffd27a", 5.0, .22)
        box(o @ T(k * 1.2, 3.42, -2.05), (.4, .1, .4), g, .03)
        box(o @ T(k * 1.2, 2.99, -2.05), (.4, .08, .4), g, .03)
        # Lichterkette am Rand
        L = [(k * 1.32, y + h - .12 - .18 * (i % 2), z) for i, (z, y, h) in enumerate(side)]
        L2 = []
        for a, b in zip(L, L[1:]):
            L2 += [a, tuple((Vector(a) + Vector(b)) / 2 + Vector((0, -.12, 0)))]
        L2.append(L[-1])
        wire([tuple(P(*v)) for v in L2], .025)
        for i, v in enumerate(L2):
            bulb(tuple(P(*v)), .17, i)
    # Front: geschwungener Bug mit Kranz und Schleife
    for i, (y, z, a) in enumerate(((1.25, -2.4, -20), (1.75, -2.62, -8), (2.25, -2.6, 14))):
        box(o @ T(0, y, z) @ R("X", a), (2.25, .56, .2), r if i % 2 == 0 else dr, .05)
    box(o @ T(0, 2.58, -2.5), (2.45, .18, .32), g, .06)
    for i in range(14):
        a = i / 14 * 2 * math.pi
        box(o @ T(math.cos(a) * .42, 1.85 + math.sin(a) * .42, -2.8) @ R("Z", math.degrees(a)), (.26, .2, .2), mat("1f7a40" if i % 2 else "2f9a55"), .04)
        if i % 4 == 0:
            ball(o @ T(math.cos(a) * .42, 1.85 + math.sin(a) * .42, -2.93), .13, mat(RED, .5), 8)
    bow(o @ T(0, 1.45, -2.98), .42, RED)
    # Rückwand hoch, mit Polster und Stern
    box(o @ T(0, 2.35, 2.12) @ R("X", 8), (2.35, 2.5, .2), r, .08)
    box(o @ T(0, 3.62, 2.32) @ R("X", 8), (2.5, .2, .36), g, .07)
    box(o @ T(0, 3.76, 2.34) @ R("X", 8), (2.45, .14, .4), w, .06)
    for a in (0, 45):
        box(o @ T(0, 2.5, 2.27) @ R("X", 8) @ R("Z", a), (.75, .75, .06), g, .02)
    # Sitzbank mit Polster
    box(o @ T(0, 1.3, .35), (2.05, .5, .8), mat("6b3f1d"), .05)
    for x in (-.66, 0, .66):
        box(o @ T(x, 1.62, .35), (.64, .24, .84), mat("f2e2c4", rough=.9), .1)
    # Sack und Geschenke
    ball(o @ T(-.1, 2.35, 1.35) @ Matrix.Diagonal((1, 1.15, .85, 1)), 1.75, mat("7b4d2a", rough=.95), 24)
    box(o @ T(-.1, 3.28, 1.35), (.8, .14, .8), g, .05)
    box(o @ T(-.1, 3.5, 1.35) @ R("Y", 20), (.95, .36, .95), mat("8a5a33", rough=.95), .14)
    present(o @ T(.72, 1.75, .9) @ R("Y", 20), .72, "2f8fe0", "ffffff")
    present(o @ T(-.82, 1.75, .85) @ R("Y", -12), .62, GREEN, RED)
    present(o @ T(.1, 3.55, 1.35) @ R("Y", 35) @ R("Z", 10), .55, "f2c230", RED)
    present(o @ T(.45, 1.1, -1.35) @ R("Y", 14), .85, "d64bd0", "ffffff")
    present(o @ T(-.5, 1.1, -1.2) @ R("Y", -18), .95, "f2c230", RED)
    present(o @ T(-.05, 1.1, -.45) @ R("Y", 40), .65, "28b8ff", GOLD)
    candy(P(.95, 1.4, -.9), P(1.0, 2.9, -.7), .1, 8)
    for i in range(5):
        bell(o @ T(-.9 + i * .45, 1.0, -2.72), .2)


def s_dragon_sleigh():
    D = "Dragon_TyrannosaurusRex"
    dino(D)
    h = part(D, "Head")
    santa_hat(h["m"] @ T(0, h["s"][1] / 2 + .25, .1), .95, .85)
    o = T(0, 0, 8.6)
    sleigh(o)
    rope = mat("6b3f1d")
    for k in (-1, 1):
        a = Vector((k * .85, 2.2, -.6))
        b = Vector((k * 1.0, 1.0, 5.9))
        prev = a
        for i in range(1, 11):
            t = i / 10
            q = a.lerp(b, t)
            q.y -= math.sin(t * math.pi) * .45
            cone(prev, q, .05, .05, rope, 6)
            if i % 2 == 0 and i < 10:
                bell(T(q.x, q.y - .18, q.z), .26)
            prev = q


def g_ginger():
    aura((0, 0, -1.4), 3.1, 4.2, ["ffb347", "ff6bb5", "fff3e2"], 40, 5, flakes=4, light=25)
    ic = {"g": "a8622e", "gl": "c47c40", "gd": "fff3e2", "gdd": "fff3e2", "b": "c98a4e", "bd": "a8622e", "w": "ffffff"}
    N = "Velociraptor"
    dino(N, lambda p: ic.get(p["r"]))
    # Zuckerguss-Knöpfe auf dem Rücken
    cols = ["e8323c", "2fb457", "ffd23b", "3b9dff", "ff6bb5"]
    tops = [p for p in DINO[N] if p["n"].startswith("s") and p["n"].endswith("top")]
    for i, p in enumerate(tops):
        c = p["m"] @ Vector((0, p["s"][1] * .5 + .05, 0))
        ball(T(*c), .2, mat(cols[i % 5], .1, rough=.2))
    b = part(N, "Neck")
    bow(b["m"] @ T(0, -.36, -.12) @ R("X", -30), .5, RED)
    santa_hat(part(N, "Head")["m"] @ T(0, .2, .06), .46, .42)
    # Zuckerstange
    ca = Vector((1.35, 0, -3.1))
    for i in range(12):
        cone(ca + Vector((0, i * .2, 0)), ca + Vector((0, (i + 1) * .2, 0)), .1, .1, mat(RED if i % 2 else WHITE, rough=.2))
    for i in range(8):
        a, c2 = math.pi * i / 8, math.pi * (i + 1) / 8
        cc = ca + Vector((0, 2.4, -.4))
        cone(cc + Vector((0, math.sin(a) * .4, math.cos(a) * .4)), cc + Vector((0, math.sin(c2) * .4, math.cos(c2) * .4)), .1, .1, mat(RED if i % 2 else WHITE, rough=.2))


SNOW = {"g": "f3f8fc", "gl": "ffffff", "gd": "c3d8e8", "gdd": "a9c6dc", "b": "ffffff", "bd": "d6e4ee"}


def coal(c, d=.24):
    ball(T(*c), d, mat("17171b", rough=.7), 8)


def twig(a, b, k):
    br = mat("5d3a1c", rough=.9)
    a, b = Vector(a), Vector(b)
    cone(a, b, .07, .045, br, 6)
    d = (b - a)
    for off in ((0, .45, .2), (0, .5, -.25), (k * .15, .15, -.45)):
        cone(a + d * .72, a + d * .72 + Vector(off) + d * .12, .045, .02, br, 6)


def g_ankylo():
    N = "Ankylosaurus"

    def rc(p):
        if p["n"].startswith("horn"):
            return "9fd6f5"
        return SNOW.get(p["r"])
    dino(N, rc)
    s = part(N, "snout2")["m"].translation
    carrot((0, s.y + .1, s.z - .15), (0, s.y + .05, s.z - 1.35), .24)
    h = part(N, "Head")
    top_hat(h["m"] @ T(0, h["s"][1] / 2 + .02, .1), .95)
    n = part(N, "Neck")["m"]
    c, ax = n @ Vector((0, 0, -.08)), n.to_3x3() @ Vector((0, 0, -1))
    scarf2(N, c, ax, .6, .2, col=GREEN, L=1.05, tw=.48, sec=section(N, c, ax, .25, re.compile(r"^(Neck|neckm)")))
    aura((0, 0, -1), 4.6, 5.2, ["9fe4ff", "ffffff", "d6f3ff"], 44, 6, flakes=12, light=40)
    for z in (-1.9, -.9, .1, 1.1):
        coal((0, 3.62 if z > -1.5 else 3.45, z), .34)
    for k in (-1, 1):
        twig((k * 1.3, 2.9, -1.4), (k * 2.9, 4.3, -1.7), k)


def santa_rc(p):
    m = {"g": "c2202b", "gl": "f4f4f0", "gd": "8e1119", "gdd": "1c1c22", "b": "f4f4f0", "bd": "dcdcd6"}
    if p["r"] in ("g", "gl") and p["m"].translation.z < -3.2:
        return "b98a5e"
    head = p["n"] in ("Head", "snout", "snoutw", "Jaw", "jawtaper") or p["n"].startswith("brow")
    if head:
        return "b98a5e" if not p["n"].startswith("brow") else "f4f4f0"
    return m.get(p["r"])


def santa_deco(boss=False):
    N = "TyrannosaurusRex"
    h = part(N, "Head")
    santa_hat(h["m"] @ T(0, h["s"][1] / 2, .15), 1.5, 1.3)
    j = part(N, "Jaw")
    w = fur()
    # Bart: Blöcke unter und neben dem Kiefer
    for i, (z, L) in enumerate(((-1.0, .7), (-.55, 1.0), (-.1, 1.25), (.35, 1.1), (.8, .8))):
        for x in (-.45, 0, .45):
            l = L * (1.0 if x == 0 else .75)
            box(j["m"] @ T(x, -.2 - l / 2, z), (.5, l, .48), w, .1)
    for k in (-1, 1):
        box(h["m"] @ T(k * .5, -.32, -1.75) @ R("Z", -k * 14), (.62, .26, .3), w, .08)
    n = part(N, "Neck")
    box(n["m"], (1.75, 1.8, .55), w, .15)
    # Gürtel
    b = part(N, "Body")
    bl = mat(BLACK, rough=.4)
    m = b["m"] @ T(0, 0, 1.0)
    box(m, (2.3, 2.5, .5), bl, .05)
    for k in (-1, 1):
        box(m @ T(k * 1.17, 0, 0), (.1, .7, .7), mat(GOLD, metal=.9, rough=.25), .03)
        box(m @ T(k * 1.2, 0, 0), (.1, .4, .4), bl, .01)
    # Sack
    sk = b["m"] @ T(0, 2.0, .6)
    ball(sk, 2.3, mat("7b4d2a", rough=.95))
    box(sk @ T(0, 1.2, .1) @ R("Y", 25), (.7, .5, .7), mat("7b4d2a", rough=.95), .15)
    box(sk @ T(0, 1.02, .1), (.8, .14, .8), mat(GOLD, metal=.5), .03)
    if boss:
        present(sk @ T(.55, .8, -.5) @ R("Z", -25), .55, GREEN, RED)
        present(sk @ T(-.6, .75, -.3) @ R("Z", 25), .5, "2f8fe0", "ffffff")


def g_santa():
    dino("TyrannosaurusRex", santa_rc)
    santa_deco()
    aura((0, 0, -.8), 4.3, 6.8, ["ffd45a", "ff4b4b", "fff6d8"], 52, 7, flakes=6, light=45)


def snowbreath(o, d, n, spread, seed=2):
    random.seed(seed)
    for i in range(n):
        t = (i + 1) / n
        p = o + d * t + Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-.4, .4))) * spread * t
        ball(T(*p), .12 + .5 * t * random.uniform(.5, 1), mat("e6f6ff", .7, rough=.9), 10)
        if i % 3 == 0:
            flake(T(*(p + Vector((0, .4, 0)))) @ R("Y", 70), .5 + .4 * t)


def dummy(o, shirt="2f6fd0"):
    y = mat("f5cd30")
    box(o @ T(0, 1.5 * .33 * 3, 0), (.66, .66, .33), mat(shirt), .02)
    for k in (-1, 1):
        box(o @ T(k * .5, 1.5, 0), (.33, .66, .33), y, .02)
        box(o @ T(k * .17, .83, 0), (.32, .66, .33), mat("4b9a3a"), .02)
    box(o @ T(0, 2.02, 0), (.4, .4, .4), y, .08)


def shard(a, b, r, col="aee6ff", g=.5, seg=6):
    cone(a, b, r, .01, mat(col, g, rough=.06), seg)


def candy(a, b, r, n=7):
    a, b = Vector(a), Vector(b)
    for i in range(n):
        cone(a.lerp(b, i / n), a.lerp(b, (i + 1) / n), r * (1 - i / n * .75), r * (1 - (i + 1) / n * .75), mat("ffffff" if i % 2 else "e01b2a", .12, rough=.2), 10)


def boss_rc(p):
    m = {"g": "7d0a17", "gl": "c9a23a", "gd": "17171f", "gdd": "0f0f15", "b": "24242e", "bd": "c9a23a", "w": "dff6ff", "k": "0a0a0f"}
    if p["r"] == "am":
        return ("35e6ff", 7.0)
    if p["m"].translation.z < -3.2 and p["r"] in ("g", "gl", "gd"):
        return "2a2f3d" if p["r"] == "g" else "3f4a60" if p["r"] == "gl" else "12141c"
    return m.get(p["r"])


def g_boss():
    N = "TyrannosaurusRex"
    dino(N, boss_rc)
    h, j, b = part(N, "Head"), part(N, "Jaw"), part(N, "Body")
    gold = mat(GOLD, .15, metal=.9, rough=.22)
    blk = mat("14141b", rough=.35)
    w = fur()
    # Kronen-Hut: grosser Hut mit Goldreif und Eiszacken
    H = h["m"] @ T(0, h["s"][1] / 2 + .05, .2)
    santa_hat(H @ T(0, .22, 0), 1.75, 1.55, lean=10, side=-15, h=1.15)
    box(H @ T(0, .1, 0), (2.1, .3, 1.9), gold, .05)
    for i in range(12):
        a = i / 12 * 2 * math.pi
        p = H @ Vector((math.cos(a) * 1.05, .2, math.sin(a) * .95))
        q = H @ Vector((math.cos(a) * 1.4, 1.0 + .35 * (i % 2), math.sin(a) * 1.25))
        shard(p, q, .16)
    # Eis-Geweih
    for k in (-1, 1):
        P = [Vector((k * .95, 5.9, -3.6)), Vector((k * 1.9, 6.7, -3.2)), Vector((k * 2.6, 7.8, -2.9)), Vector((k * 2.4, 9.1, -2.8))]
        for i in range(3):
            cone(P[i], P[i + 1], .26 - .06 * i, .2 - .06 * i, mat("8fdcff", .8, rough=.08), 6)
        for i, d in ((1, (k * 1.1, .5, -.5)), (1, (k * .1, 1.1, -1.1)), (2, (k * 1.0, .8, .1)), (2, (-k * .1, .7, -.9)), (3, (k * .5, .7, 0))):
            shard(P[i], P[i] + Vector(d), .15, "bff0ff", 1.0)
    # Eisbart
    random.seed(8)
    for i in range(6):
        for x in (-.62, -.31, 0, .31, .62):
            z = -1.35 + i * .45
            L = (1.9 - abs(x) * 1.2) * (1 - abs(i - 2.2) * .13) * random.uniform(.8, 1.1)
            p = j["m"] @ Vector((x, -.12, z))
            shard(p, p + Vector((x * .25, -L, .12)), .2, ["eafaff", "bfeaff", "9adcff"][i % 3], .35)
    for k in (-1, 1):
        for i in range(3):
            p = h["m"] @ Vector((k * .35, -.38, -1.75))
            shard(p, p + Vector((k * (1.0 + i * .2), .1 - i * .35, .25)), .14, "eafaff", .4)
    # Pelzkragen und Schulterpanzer mit Zuckerstangen-Dornen
    n_ = part(N, "Neck")["m"]
    sec = section(N, n_ @ Vector((0, 0, 0)), n_.to_3x3() @ Vector((0, 0, -1)), .3, re.compile(r"^(Neck|neckm)"))
    band(sec, .8, .34, w, 0, .04)
    for k in (-1, 1):
        for i, (y, z, s) in enumerate(((4.55, -1.9, 1.0), (3.9, -1.75, .85))):
            box(T(k * (1.2 + .1 * i), y, z) @ R("Z", -k * (25 + 20 * i)), (.32, .9 * s, 1.3 * s), blk, .08)
            box(T(k * (1.3 + .1 * i), y - .02, z) @ R("Z", -k * (25 + 20 * i)), (.24, .96 * s, .3), gold, .04)
        for i, (z, L) in enumerate(((-2.25, 1.5), (-1.8, 1.9), (-1.35, 1.5))):
            candy((k * 1.25, 4.75, z), (k * (1.25 + L * .75), 4.75 + L, z - .25), .22)
        bell(T(k * 1.75, 3.35, -1.95), .62)
    # Gürtel
    m = b["m"] @ T(0, 0, 1.0)
    sb = section(N, m.translation, m.to_3x3() @ Vector((0, 0, 1)), .35)
    band(sb, .62, .16, blk, 0, .03)
    band(sb, .16, .2, gold, .25, .03)
    sp = sidepoint(sb)
    box(Matrix.Translation(sp + Vector((.2, 0, 0))), (.16, 1.0, 1.0), gold, .06)
    glow(Matrix.Translation(sp + Vector((.3, 0, 0))), .42, "35e6ff", 3.0)
    # Eiskristalle auf dem Rücken
    tops = sorted([p for p in DINO[N] if re.match(r"^s\d+top$", p["n"])], key=lambda p: p["m"].translation.z)
    for i, p in enumerate(tops):
        c = p["m"] @ Vector((0, 0, 0))
        L = [1.3, 1.9, 2.5, 2.7, 2.4, 2.0, 1.6, 1.3, 1.0, .8, .6][min(i, 10)]
        shard(c, c + Vector((0, L, .55)), .3 + .06 * L, "8fdcff", .7)
        for k in (-1, 1):
            shard(c, c + Vector((k * L * .45, L * .7, .5)), .2 + .03 * L, "d3f5ff", .6)
    # Geschenke an Goldketten
    for k in (-1, 1):
        for i, (y, z, col, rb) in enumerate(((2.75, .2, "17733a", GOLD), (2.9, 1.25, "3a1560", GOLD))):
            present(T(k * 1.35, y - .5, z) @ R("Y", 15 * k), .8, col, rb)
            for q in range(5):
                box(T(k * 1.32, y + .55 + q * .16, z) @ R("Y", 90 * (q % 2)), (.07, .2, .14), gold, .02)
    # Lichterkette um den Schwanz und Kugel-Keule
    tail = [Vector((0, 3.62, 1.7)), Vector((0, 3.7, 2.9)), Vector((0, 3.83, 3.9)), Vector((0, 3.95, 4.8)), Vector((0, 4.08, 5.8))]
    pts = []
    for i in range(49):
        t = i / 48 * 4
        q = min(int(t), 3)
        c = tail[q].lerp(tail[q + 1], t - q)
        r = .85 * (1 - i / 48) + .22
        a = i / 48 * 5 * 2 * math.pi
        pts.append((c.x + math.cos(a) * r, c.y + math.sin(a) * r, c.z))
    wire(pts, .04)
    for i in range(1, 48, 2):
        bulb(pts[i], .22, i // 2)
    e = Vector((0, 4.15, 6.9))
    glow(Matrix.Translation(e), 1.7, "e01226", .9, .12)
    cone(e + Vector((0, 0, -.13)), e + Vector((0, 0, .13)), .87, .87, gold, 24)
    for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (.7, .7, 0), (-.7, .7, 0), (.7, -.7, 0), (-.7, -.7, 0)):
        d = Vector(d).normalized()
        shard(e + d * .7, e + d * 1.6, .22, "d3f5ff", .7)
    # Stiefel: Pelzrand und Goldsohle
    for k, z, y in ((-1, -.809, 1.217), (1, .311, 1.306)):
        box(T(k * .876, y + .35, z), (1.12, .4, 1.25), w, .12)
        shard((k * 1.4, y + .2, z), (k * 2.1, y + .9, z + .1), .16, "d3f5ff", .7)
    aura((0, 0, .2), 6.4, 9.5, ["35c8ff", "bff0ff", "ff2f3f"], 90, 11, flakes=22, light=120, swirl=3)
    snowbreath(Vector((0, 4.35, -6.4)), Vector((0, -2.6, -5.2)), 30, .9)
    for i, x in enumerate((-3.4, -1.9, 1.2, 2.6)):
        dummy(T(x, -.02, -9.6 - .4 * (i % 2)) @ Matrix.Scale(.8, 4), ["2f6fd0", "c23b3b", "3b9b58", "8a52c9"][i])


def ringpts(r, n=12):
    return [(math.cos(i / n * 2 * math.pi) * r, math.sin(i / n * 2 * math.pi) * r) for i in range(n)]


def vox(c, r, sy=1.0, tones=("bcd3e4", "dce9f3", "f4f9fd", "ffffff")):
    """Schneekugel aus Pixel-Scheiben, wie die Baumkronen im Spiel."""
    c = Vector(c)
    n = 7
    for i in range(n):
        y = -1 + (2 * i + 1) / n
        w = math.sqrt(max(.12, 1 - y * y)) * r * 2
        m = mat(tones[0 if i == 0 else 1 if i <= 1 else 2 if i <= 4 else 3], rough=.95)
        h = 2 * r / n * sy * 1.04
        for a, b in ((1.0, .56), (.56, 1.0), (.82, .82)):
            box(T(c.x, c.y + y * r * sy, c.z), (w * a, h + .006 * (a > .9), w * b), m, .035)


def g_longsnow():
    sn, lo, hi = mat("f4f9fd", rough=.95), mat("c3d8e8", rough=.95), mat("ffffff", rough=.95)
    ck = mat("15151a", rough=.4)
    # Beine: dicke Schneesäulen mit Eis-Zehen
    for k in (-1, 1):
        for z, h in ((-1.05, 3.0), (1.75, 2.6)):
            x = k * 1.02
            box(T(x, h * .5 + .3, z), (.98, h * .9, .98), sn, .08)
            box(T(x, h * .78, z), (1.18, h * .42, 1.2), sn, .1)
            box(T(x, .3, z - .05), (1.16, .6, 1.2), lo, .1)
            for q in (-1, 0, 1):
                box(T(x + q * .36, .17, z - .68), (.28, .32, .24), mat("8fd0f2", .25, rough=.15), .04)
    # Rumpf: eine grosse Schneekugel, dahinter eine kleinere
    vox((0, 3.45, .1), 2.15, .92)
    vox((0, 3.2, 2.3), 1.55, .92)
    for (y, z, r) in ((3.05, 3.75, 1.0), (2.95, 4.75, .72), (2.95, 5.5, .5), (3.0, 6.05, .32)):
        vox((0, y, z), r, .95)
    # Hals: drei klar getrennte Kugeln, nach oben kleiner
    for (y, z, r) in ((5.75, -1.35, 1.3), (7.55, -2.0, 1.02), (9.0, -2.45, .8)):
        vox((0, y, z), r, .95)
    # Kopf: eckig wie bei den anderen Dinos
    H = T(0, 10.3, -2.95) @ R("X", -3)
    box(H, (1.42, 1.12, 1.4), hi, .09)
    box(H @ T(0, .05, .55), (1.2, .95, .7), sn, .09)
    box(H @ T(0, -.12, -1.15), (1.12, .66, 1.15), hi, .08)
    box(H @ T(0, .22, -.95), (.7, .16, 1.1), sn, .04)
    box(H @ T(0, -.62, -.95), (.98, .24, 1.35), lo, .06)
    box(H @ T(0, -.47, -1.0), (.9, .1, 1.3), mat("7b2a3a"), .01)
    for k in (-1, 1):
        # Kohle-Augen, gross und klar
        box(H @ T(k * .72, .16, -.3), (.1, .52, .5), ck, .03)
        box(H @ T(k * .78, .29, -.42), (.05, .17, .17), mat("ffffff", 1.5), .01)
        box(H @ T(k * .78, .06, -.18), (.05, .09, .09), mat("ffffff", 1.0), .01)
        box(H @ T(k * .73, .5, -.32) @ R("X", 10), (.2, .13, .66), ck, .03)
        box(H @ T(k * .73, -.2, -.12), (.05, .17, .26), mat("ff9fb0"), .02)
        for q in range(4):  # Kohle-Mund
            box(H @ T(k * .57, -.34 + .035 * abs(q - 1.5) ** 2, -.72 - q * .26), (.09, .12, .13), ck, .02)
        box(H @ T(k * .22, .06, -1.73), (.12, .1, .05), ck, .01)
    # Karotte: sitzt vorne auf der Schnauze
    for q in range(6):
        w = .4 * (1 - q * .15)
        box(H @ T(0, -.12, -1.85 - q * .24) @ R("Z", 8 * (q % 2)), (w, w, .27), mat("ff7a1a" if q % 2 == 0 else "f06a10", rough=.7), .03)
    top_hat(H @ T(-.05, .56, .1) @ R("Z", 7), 1.15)
    # Schal eng am Hals
    ax = Vector((0, .98, -.18)).normalized()
    u = Vector((1, 0, 0))
    sq = [(.74, .42), (.42, .74), (-.42, .74), (-.74, .42), (-.74, -.42), (-.42, -.74), (.42, -.74), (.74, -.42)]
    scarf2(None, None, None, .5, .13, L=1.35, tw=.46, sec=(sq[::-1] if False else hull(sq), Vector((0, 9.62, -2.62)), ax, u, ax.cross(u)))
    # Knöpfe, Zweige, Eiszapfen
    for y, z in ((5.35, -2.68), (6.2, -2.6), (7.55, -3.06)):
        box(T(0, y, z), (.3, .3, .16), ck, .05)
    for k in (-1, 1):
        twig((k * 1.15, 6.0, -1.4), (k * 3.0, 7.4, -1.9), k)
        for i in range(6):
            shard((k * 1.55, 2.7, -.6 + i * .5), (k * 1.6, 1.8 + .25 * (i % 2), -.6 + i * .5), .12, "bfeaff", .4)
    aura((0, 0, .4), 5.0, 10.0, ["9fe4ff", "ffffff", "d6f3ff"], 60, 12, flakes=16, light=45)


TRIKEHEAD = re.compile(r"^(horn_|frill|flash|jugal)")


def g_icetrike():
    """Eiszapfen-Triceratops, neu: Gletscher-Körper, Eis-Fächer statt Kragen, riesige Eiszapfen-Hörner."""
    N = "Triceratops"

    def rc(p):
        if p["r"] == "am":
            return ("e8ffff", 6.0)
        return {"g": "3f9bd6", "gl": "bfeeff", "gd": "1d5f9e", "gdd": "143f70", "b": "dff7ff", "bd": "8fcdf0", "w": "ffffff"}.get(p["r"])
    dino(N, rc, skip=lambda p: TRIKEHEAD.match(p["n"]))
    # Fächer aus Eisplatten
    c = Vector((0, 3.35, -2.55))
    n = 11
    for i in range(n):
        a = math.radians(-18 + i * 216 / (n - 1))
        d = Vector((math.cos(a), math.sin(a) * .92, .42 + .25 * math.sin(a)))
        L = (3.1 if i % 2 == 0 else 2.35) * (1.0 + .12 * math.sin(a))
        cone(c + d * .3, c + d * L * .62, .2, .42, mat("6cc6f2" if i % 2 else "a9e6ff", .4, rough=.06), 4)
        cone(c + d * L * .62, c + d * L * 1.12, .42, .01, mat("bff0ff" if i % 2 else "e6fbff", .75, rough=.05), 4)
    for r, col, z in ((1.45, "2a78bd", .1), (1.05, "8fd8fb", -.02), (.62, "e6fbff", -.12)):
        cone(c + Vector((0, .25, z + .2)), c + Vector((0, .3, z)), r, r, mat(col, .25, rough=.1), 8)
    # Hörner
    for k in (-1, 1):
        P = [Vector((k * .62, 3.55, -3.85)), Vector((k * .95, 4.1, -5.3)), Vector((k * 1.15, 5.0, -6.7)), Vector((k * 1.1, 6.2, -7.7))]
        R0 = (.42, .32, .2, .01)
        for i in range(3):
            cone(P[i], P[i + 1], R0[i], R0[i + 1], mat(["7fd0f7", "b5ecff", "f0fdff"][i], .5 + .25 * i, rough=.05), 6)
        for i in range(4):  # Eiszapfen hängen an den Hörnern
            q = P[0].lerp(P[1], .25 + i * .25) if i < 3 else P[1].lerp(P[2], .4)
            shard(q + Vector((0, -.2, 0)), q + Vector((0, -1.15 - .2 * (i % 2), 0)), .13, "e6fbff", .7)
        for i in range(6):  # am Bauch
            z = -1.0 + i * .52
            shard((k * 1.0, 2.15, z), (k * 1.05, 1.0 + .25 * (i % 2), z), .17, "d3f5ff", .55)
        for i in range(3):  # am Kiefer
            z = -3.2 - i * .75
            shard((k * .5, 1.75, z), (k * .52, .75 + .2 * i, z), .14, "e6fbff", .6)
        shard((k * .8, 2.3, -3.1), (k * 2.0, 2.0, -3.3), .24, "bff0ff", .7)
    shard((0, 3.05, -5.35), (0, 4.75, -6.15), .27, "e6fbff", .8)
    # Rücken: Kristalle auf Schnee
    tops = sorted([p for p in DINO[N] if re.match(r"^s\d+top$", p["n"])], key=lambda p: p["m"].translation.z)
    for i, p in enumerate(tops):
        q = p["m"].translation
        s = max(.35, 1.5 - .16 * i)
        box(T(q.x, q.y + .08, q.z), (p["s"][0] * 1.5 + .3, .3, p["s"][2] * 1.05), mat("ffffff", rough=.95), .1)
        if q.z > -1.6:
            shard((0, q.y, q.z), (0, q.y + s * 1.25, q.z + .45), .3 * s + .06, "9fe0ff", .7)
            for k in (-1, 1):
                shard((k * .25, q.y, q.z), (k * (.3 + s * .6), q.y + s * .85, q.z + .35), .2 * s + .05, "e6fbff", .7)
    aura((0, 0, -1.2), 5.2, 6.4, ["6fd6ff", "e6fbff", "ffffff"], 56, 13, flakes=14, light=60)


def c_lobby():
    tr, sn = mat("6a4a34"), mat("f3f8fc", rough=.95)
    g1, g2 = mat("1f7a40"), mat("259150")
    # Stamm mit Tor
    for k in (-1, 1):
        box(T(k * 4.3, 4.6, 0), (2.6, 9.2, 5), tr, .05)
        for q in range(4):
            box(T(k * (4.3 + (q % 2) * .5), 1.2 + q * 2.1, -.3 + (q % 3) * .3), (2.7, 1.5, 5.3), mat(['6a4a34', '523726', '5e402c', '75533b'][q]), .05)
        box(T(k * 6.2, .7, -.8), (2.4, 1.4, 2.4), mat("523726"), .05)
    box(T(0, 8.4, 0), (11.2, 2.4, 5), tr, .05)
    box(T(0, 3.5, .4), (6, 7, .5), mat("2ab4ff", .8))
    for i in range(3):
        box(T(0, 3.5, -.0) @ R("Z", i * 30), (4.2 - i, 4.2 - i, .3), mat(["7fd9ff", "a9e8ff", "d3f5ff"][i], .55), .02)
    fr = mat(GOLD, metal=.7, rough=.3)
    for k in (-1, 1):
        box(T(k * 3.0, 3.5, -2.6), (.5, 7, .5), fr)
    box(T(0, 7.1, -2.6), (6.5, .5, .5), fr)
    bow(T(0, 7.5, -3.0), 1.7, RED)
    # Krone
    K, up = 1.42, 1.2
    layers = {}
    for p in DINO["Baum_Schnee"]:
        q, sz = p["m"].translation, p["s"]
        if p["n"] == "Stamm":
            continue
        box(T(q.x * K, q.y * K + up, q.z * K), [v * K for v in sz], mat(p["c"], rough=.9), .04)
        if p["c"] == "2a6b4d":
            key = round(q.y)
            layers.setdefault(key, []).append((sz[0] * K / 2, sz[2] * K / 2, q.y * K + up))
    n = 0
    for li, key in enumerate(sorted(layers)):
        L = layers[key]
        y = L[0][2]

        def rad(a):  # Rand der Pixel-Scheibe in Richtung a
            best = 0
            for hx, hz, _ in L:
                t = min(hx / max(abs(math.cos(a)), 1e-6), hz / max(abs(math.sin(a)), 1e-6))
                best = max(best, t)
            return best
        R0 = max(max(a, b) for a, b, _ in L)
        N = max(10, int(R0 * 2.6))
        pts = []
        for i in range(N + 1):
            a = i / N * 2 * math.pi + li * .3
            r = rad(a) + .12
            pts.append((math.cos(a) * r, y - .35 + .7 * abs(math.sin(i * math.pi / 3)), math.sin(a) * r))
        wire(pts, .06)
        for i, p in enumerate(pts[:-1]):
            n += 1
            if i % 3 == 1:
                s_ = .95 + .5 * R0 / 15
                box(T(p[0] * 1.03, p[1] - 1.0, p[2] * 1.03) @ R("Y", -math.degrees(math.atan2(p[2], p[0]))), (s_, s_, s_), mat([RED, GOLD, "2fa8ff", "d64bd0", "ff8a1f"][(i // 3 + li) % 5], .55, rough=.2), .12)
                box(T(p[0] * 1.03, p[1] - 1.0 + s_ * .6, p[2] * 1.03), (s_ * .35, s_ * .3, s_ * .35), mat(GOLD, metal=.7), .02)
            else:
                bulb(p, .5, n)
    y = 41.3 * K + up
    # Pixel-Stern
    st = mat("ffd84a", 2.2)
    for x, row in enumerate(("0001000", "0011100", "1111111", "0111110", "0011100", "0110110", "0100010")):
        for q, ch in enumerate(row):
            if ch == "1":
                box(T((q - 3) * .72, y + 4.2 - x * .72, 0), (.74, .74, .9), st, .04)
    # Geschenke unter dem Baum
    random.seed(5)
    cols = [("e8323c", WHITE), (GREEN, GOLD), ("2f8fe0", WHITE), (GOLD, RED), ("d64bd0", WHITE)]
    for i in range(26):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(9, 14)
        x, z = math.cos(a) * d, math.sin(a) * d
        if z < 0 and abs(x) < 5:
            continue
        present(T(x, 0, z) @ R("Y", random.uniform(0, 90)), random.uniform(1.4, 2.8), *cols[i % 5])
    # tägliche Geschenke: 7 Tage im Halbkreis, werden grösser
    for i in range(7):
        a = math.radians(-172 + i * 27.3)
        if 3 <= i:
            a += math.radians(0)
        x, z = math.cos(a) * 15.5, math.sin(a) * 15.5
        if abs(x) < 4:
            x = 5 if x >= 0 else -5
        sz = 1.7 + i * .33
        box(T(x, .2, z), (sz + 1, .5, sz + 1), mat("ffd84a" if i == 0 else "ffffff", 1.2 if i == 0 else 0), .05)
        present(T(x, .4, z) @ R("Y", 15 * i), sz, *(cols[i % 5] if i < 6 else (GOLD, RED)))
    # fallende Geschenke mit Fallschirm
    for i, (x, h, z) in enumerate(((-20, 27, -8), (21, 24, -5), (-15, 45, -10))):
        present(T(x, h, z) @ R("Y", 30 * i), 1.5, *cols[i])
        ball(T(x, h + 3.6, z) @ Matrix.Diagonal((1, .55, 1, 1)), 3.6, mat([RED, GREEN, "2f8fe0"][i]))
        for k in (-1, 1):
            cone((x + k * .6, h + 1.5, z), (x + k * 1.6, h + 3.4, z), .05, .05, mat("ffffff"), 6)
    # Shop mit Weihnachts-Ei
    o = T(-22, 0, -7) @ R("Y", -30)
    wd = mat("8a5530")
    box(o @ T(0, 1.2, 0), (8, 2.4, 3), wd)
    box(o @ T(0, 2.5, 0), (8.6, .3, 3.5), sn)
    for k in (-1, 1):
        box(o @ T(k * 3.8, 4.2, 1.2), (.5, 5.5, .5), wd)
        box(o @ T(k * 3.8, 4.2, -1.2), (.5, 5.5, .5), wd)
    for i in range(8):
        box(o @ T(-3.9 + i * 1.115, 7.1, -.2) @ R("X", -14), (1.12, .3, 5), mat(RED if i % 2 else "ffffff"), .02)
    e = o @ T(0, 4.3, 0)
    ball(e @ Matrix.Diagonal((1, 1.28, 1, 1)), 2.7, mat("e33b45", .1, rough=.25), 32)
    for dy, c, wd2 in ((.55, "ffffff", 2.62), (-.1, GOLD, 2.78), (-.75, GREEN, 2.5)):
        cone(e @ Vector((0, dy, 0)), e @ Vector((0, dy + .32, 0)), wd2 / 2, wd2 / 2 * .99, mat(c, .1), 32)
    for i, x in enumerate((-2.9, 2.9)):
        present(o @ T(x, 2.65, 0) @ R("Y", 20), 1.1, *cols[i + 1])
    # Spieler
    for i, (x, z) in enumerate(((-1.4, -10), (1.2, -21), (-18, -14), (9.5, -20))):
        dummy(T(x, -1.1, z) @ Matrix.Scale(2.1, 4), ["2f6fd0", "c23b3b", "3b9b58", "8a52c9"][i])
    # Schnee
    for i in range(150):
        ball(T(random.uniform(-36, 36), random.uniform(1, 62), random.uniform(-26, 6)), random.uniform(.2, .45), mat("ffffff", 1.2), 8)


SCENES = {
    "A1_trex": (s_trex, (0, 4.0, -1.6), 18, 40, 8),
    "A2_trike": (s_trike, (0, 2.9, -2.2), 13.5, 36, 8),
    "A3_langhals": (s_brachio, (0, 5.0, -1.0), 21, 40, 4),
    "A4_megalodon": (s_mega, (0, 3.9, -2.6), 21, 40, 10),
    "A5_drache": (s_dragon, (0, 4.8, -.6), 20, 22, 6),
    "A6_schlitten": (s_dragon_sleigh, (0, 4.3, 3.2), 32, 62, 9),
    "A7_schlitten_nah": (s_dragon_sleigh, (0, 2.1, 8.6), 11.5, 70, 16),
    "B1_lebkuchen": (g_ginger, (0, 1.9, -1.6), 11, 42, 8),
    "B2_schneemann": (g_ankylo, (0, 2.3, -1.8), 15.5, 46, 11),
    "B3_santarex": (g_santa, (0, 4.0, -1.6), 18, 42, 6),
    "B4_schneehals": (g_longsnow, (0, 6.0, .2), 27, 46, 4),
    "B5_eistrike": (g_icetrike, (0, 3.3, -2.4), 18.5, 40, 9),
    "B6_boss": (g_boss, (0, 4.6, -3.2), 28.5, 54, 3),
    "C1_lobby": (c_lobby, (-1.5, 30, 0), 150, 16, 7),
}


AZ = 40


def setup(look, dist, az, el, dusk=False):
    global AZ
    AZ = az
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.13, .19, .42, 1) if dusk else (.32, .5, .78, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .75
    # Schneeboden mit Hügeln
    snow = mat("eef5fb", rough=.95)
    me = bpy.data.meshes.new("g")
    n, S = 60, 160
    random.seed(1)
    v = [((i / n - .5) * S, (j / n - .5) * S, 0) for j in range(n + 1) for i in range(n + 1)]
    v = [(x, y, max(0, (math.hypot(x, y) - 22) * .1) * (1 + .6 * math.sin(x * .21) * math.cos(y * .17))) for x, y, _ in v]
    f = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(n) for i in range(n)]
    me.from_pydata(v, [], f)
    me.materials.append(snow)
    for p in me.polygons:
        p.use_smooth = True
    bpy.context.collection.objects.link(bpy.data.objects.new("g", me))
    # Tannen im Hintergrund
    for i in range(34):
        a = i / 34 * 2 * math.pi + random.uniform(-.06, .06)
        d = random.uniform(24, 40)
        x, z, hgt = math.cos(a) * d, math.sin(a) * d, random.uniform(.8, 1.5)
        if (x * math.sin(math.radians(az)) - z * math.cos(math.radians(az))) > 3:
            continue  # nicht vor der Kamera
        y = max(0, (d - 22) * .1)
        k_ = .3 * hgt
        for p in DINO["Baum_Schnee"]:
            q = p["m"].translation
            box(T(x + q.x * k_, y + q.y * k_, z + q.z * k_), [v * k_ for v in p["s"]], mat(p["c"], rough=.95), 0)
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 2.1 if dusk else 3.0
    sun.angle = .06
    sun.color = (.9, .92, 1) if dusk else (1, .95, .86)
    so = bpy.data.objects.new("sun", sun)
    bpy.context.collection.objects.link(so)
    cam = bpy.data.cameras.new("c")
    cam.lens = 50
    co = bpy.data.objects.new("c", cam)
    bpy.context.collection.objects.link(co)
    L = C @ Vector(look)
    a, e = math.radians(az), math.radians(el)
    # vorne = -Z (Roblox) = +Y (Blender)
    dirv = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    co.location = L + dirv * dist
    co.location.z = max(co.location.z, .8)
    co.rotation_euler = (L - co.location).to_track_quat("-Z", "Y").to_euler()
    sd = Vector((math.sin(a + .7), math.cos(a + .7), 1.15))
    so.rotation_euler = (-sd).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    for e_ in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = e_
            break
        except TypeError:
            pass
    sc.eevee.taa_render_samples = 24
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 1000, 760


only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, (fn, look, dist, az, el) in SCENES.items():
    if only and not any(name.startswith(o) for o in only):
        continue
    setup(look, dist, az, el, name[0] in "BC")
    fn()
    lo = min((o.matrix_world @ Vector(c)).z for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("g") and abs(o.matrix_world.translation.x) < 8 and abs(o.matrix_world.translation.y) < 12 for c in o.bound_box)
    for o in bpy.data.objects:
        if o.name == "g":
            o.location.z = lo
    bpy.context.scene.render.filepath = os.path.join(HERE, "out", name + ".png")
    bpy.ops.render.render(write_still=True)
    print("OK", name, round(lo, 2))
