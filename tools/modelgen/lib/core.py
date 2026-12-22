"""Grundbausteine der Dino-Bauteil-Bibliothek.

Koordinaten (Modell-Raum, wie im Original-Rex-Generator):
    X = vorne (Schnauze), Y = links, Z = oben.   Einheit = "Modell-Einheit" (rex ~3.7 hoch).
Die Umrechnung nach Roblox (Y oben, -Z vorne) passiert erst beim Export (export.py).

Winkel-Konventionen (Grad):
    pitch(a)  Nase hoch bei a > 0   (wie R(a, ...) im Rex-Skript)
    yaw(a)    Nase nach links (+Y) bei a > 0
    roll(a)   linke Seite (+Y) nach oben bei a > 0
"""
import math

IDENT = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
SIDES = (("L", 1), ("R", -1))          # for side, s in SIDES:  (L = +Y, R = -Y)
SHAPES = ("box", "wedge", "pyramid", "ball")   # ball = Kugel (22.12.2026, Weihnachts-Drachen)
LOD_CORE, LOD_DETAIL = 1, 2            # LOD_DETAIL-Teile fallen bei detail="low" weg


# ---------------------------------------------------------------- Mathe
def _rx(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def _ry(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def _rz(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def mmul(A, B):
    return tuple(tuple(sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def mvec(A, v):
    return tuple(A[i][0] * v[0] + A[i][1] * v[1] + A[i][2] * v[2] for i in range(3))


def mT(A):
    return tuple(tuple(A[j][i] for j in range(3)) for i in range(3))


def vadd(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vmul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def vlerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def vlen(a):
    return math.sqrt(a[0] ** 2 + a[1] ** 2 + a[2] ** 2)


def pitch(a):
    """Nase hoch bei a>0 (dreht +X Richtung +Z). Entspricht R(a, v) im Rex-Skript."""
    return _ry(-a)


def yaw(a):
    """Nase nach links (+Y) bei a>0."""
    return _rz(a)


def roll(a):
    """Linke Seite (+Y) hoch bei a>0."""
    return _rx(a)


def rot(*mats):
    """rot(A, B, C) = A*B*C  (C wird zuerst angewendet)."""
    out = IDENT
    for m in mats:
        out = mmul(out, m)
    return out


def flip_down():
    """Pyramide mit Spitze nach unten (für obere Zähne)."""
    return _rx(180)


def mirror_rot(R):
    """Spiegelt eine Rotation an der XZ-Ebene (links <-> rechts)."""
    S = ((1, 0, 0), (0, -1, 0), (0, 0, 1))
    return mmul(mmul(S, R), S)


def R(a, v):
    """Original-Hilfsfunktion des Rex-Skripts: dreht v um pitch a."""
    return mvec(pitch(a), v)


class Frame:
    """Lokales Koordinatensystem: Ursprung + Rotation (+ optionale Streckung je Achse)."""

    def __init__(self, origin=(0.0, 0.0, 0.0), rot=IDENT, scale=(1.0, 1.0, 1.0)):
        self.o = tuple(float(c) for c in origin)
        self.r = rot
        self.s = scale if isinstance(scale, tuple) else (scale, scale, scale)

    def p(self, local):
        """Lokaler Punkt -> Welt."""
        l = (local[0] * self.s[0], local[1] * self.s[1], local[2] * self.s[2])
        return vadd(self.o, mvec(self.r, l))

    def size(self, size):
        return (size[0] * self.s[0], size[1] * self.s[1], size[2] * self.s[2])

    def rot(self, local_rot=IDENT):
        return mmul(self.r, local_rot)

    def sub(self, local_origin, local_rot=IDENT, scale=None):
        """Unter-Frame (z.B. Kiefer am Gelenk). Erbt die Streckung, wenn scale=None."""
        return Frame(self.p(local_origin), mmul(self.r, local_rot), self.s if scale is None else scale)

    def dir(self, local_dir):
        return mvec(self.r, local_dir)


WORLD = Frame()


# ---------------------------------------------------------------- Teile & Gelenke
class Part:
    __slots__ = ("name", "shape", "size", "pos", "rot", "role", "joint", "lod", "material")

    def __init__(self, name, shape, size, pos, rot, role, joint, lod=LOD_CORE, material=None):
        self.name, self.shape, self.size, self.pos, self.rot = name, shape, size, pos, rot
        self.role, self.joint, self.lod, self.material = role, joint, lod, material

    def corners(self):
        hx, hy, hz = self.size[0] / 2, self.size[1] / 2, self.size[2] / 2
        out = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    out.append(vadd(self.pos, mvec(self.rot, (sx * hx, sy * hy, sz * hz))))
        return out

    @property
    def volume(self):
        v = self.size[0] * self.size[1] * self.size[2]
        return v / 3 if self.shape == "pyramid" else (v / 2 if self.shape == "wedge" else v)


class Joint:
    __slots__ = ("name", "parent", "pivot")

    def __init__(self, name, parent, pivot):
        self.name, self.parent, self.pivot = name, parent, tuple(pivot)


class Dino:
    """Sammelt Teile, Gelenke, Farbrollen und Ankerpunkte eines Modells.

    d.spine  -> Spine-Objekt (nach spine())
    d.head   -> HeadInfo (nach einer *_head()-Funktion)
    d.anchors-> dict mit benannten Punkten (hip, shoulder, neck_end, tail_tip ...)
    """

    def __init__(self, id, palette, plan="Other", base_scale=1.0):
        from .palette import ROLES
        self.id = id
        self.plan = plan
        self.base_scale = base_scale
        self.palette = dict(palette)
        missing = [r for r in ROLES if r not in self.palette]
        if missing:
            raise ValueError(f"Palette fehlt Rollen: {missing}")
        self.parts = []
        self.joints = {"Root": Joint("Root", None, (0, 0, 0))}
        self.joint_order = ["Root"]
        self.anchors = {}
        self.spine = None
        self.head = None
        self._names = set()
        self.meta = {}

    # ---- Gelenke
    def joint(self, name, parent, pivot):
        """Legt ein Gelenk an (oder verschiebt es). parent muss existieren."""
        if parent is not None and parent not in self.joints:
            raise ValueError(f"Eltern-Gelenk '{parent}' von '{name}' existiert nicht")
        if name in self.joints:
            self.joints[name].parent = parent
            self.joints[name].pivot = tuple(pivot)
        else:
            self.joints[name] = Joint(name, parent, pivot)
            self.joint_order.append(name)
        return name

    def has_joint(self, name):
        return name in self.joints

    # ---- Teile
    def _unique(self, name):
        if name not in self._names:
            self._names.add(name)
            return name
        i = 2
        while f"{name}_{i}" in self._names:
            i += 1
        n = f"{name}_{i}"
        self._names.add(n)
        return n

    def add(self, name, shape, size, pos, rot=IDENT, role="g", j="Body", lod=LOD_CORE, material=None):
        if shape not in SHAPES:
            raise ValueError(f"Unbekannte Form {shape}")
        if role not in self.palette:
            raise ValueError(f"Unbekannte Farbrolle '{role}' bei Teil {name}")
        size = tuple(max(0.01, abs(float(c))) for c in size)
        p = Part(self._unique(name), shape, size, tuple(float(c) for c in pos), rot, role, j, lod, material)
        self.parts.append(p)
        return p

    def box(self, name, size, at=(0, 0, 0), role="g", j="Body", rot=IDENT, frame=None, lod=LOD_CORE,
            material=None, shape="box"):
        """Quader. Mit frame=Frame(...) sind at/rot lokal zum Frame (size wird mit frame.s gestreckt)."""
        if frame is not None:
            return self.add(name, shape, frame.size(size), frame.p(at), frame.rot(rot), role, j, lod, material)
        return self.add(name, shape, size, at, rot, role, j, lod, material)

    def pyramid(self, name, size, at=(0, 0, 0), role="w", j="Body", rot=IDENT, frame=None, lod=LOD_CORE,
                material=None):
        """Vierseitige Pyramide, Spitze lokal +Z. size=(Basis X, Basis Y, Höhe). rot=flip_down() -> Spitze unten."""
        return self.box(name, size, at, role, j, rot, frame, lod, material, shape="pyramid")

    def wedge(self, name, size, at=(0, 0, 0), role="g", j="Body", rot=IDENT, frame=None, lod=LOD_CORE,
              material=None):
        """Keil: Boden voll, hohe senkrechte Seite hinten (-X), Schräge fällt nach vorne (+X) ab
        (= Roblox-WedgePart ohne Drehung)."""
        return self.box(name, size, at, role, j, rot, frame, lod, material, shape="wedge")

    def spike(self, name, base, length, at, direction, role="gdd", j="Body", lod=LOD_CORE, frame=None):
        """Pyramide, deren Spitze in Richtung 'direction' (Weltvektor bzw. Frame-lokal) zeigt."""
        if frame is not None:
            at = frame.p(at)
            direction = frame.dir(direction)
            base = base * frame.s[0]
            length = length * frame.s[0]
        rot_ = rot_to_dir(direction)
        center = vadd(at, vmul(_norm(direction), length / 2))
        bx, by = (base, base) if not isinstance(base, tuple) else base
        return self.add(name, "pyramid", (bx, by, length), center, rot_, role, j, lod)

    def beam(self, name, a, b, w, h, role="g", j="Body", lod=LOD_CORE, up=(0, 0, 1), extend=0.0):
        """Quader von Punkt a nach Punkt b (Welt), Querschnitt w (Y) x h (Z)."""
        d = vsub(b, a)
        L = vlen(d) + extend
        rot_ = rot_x_to_dir(d, up)
        return self.add(name, "box", (L, w, h), vlerp(a, b, 0.5), rot_, role, j, lod)

    # ---- Abfragen
    def bbox(self, max_lod=LOD_DETAIL):
        lo, hi = [1e9] * 3, [-1e9] * 3
        for p in self.parts:
            if p.lod > max_lod:
                continue
            for c in p.corners():
                for i in range(3):
                    lo[i] = min(lo[i], c[i])
                    hi[i] = max(hi[i], c[i])
        return tuple(lo), tuple(hi)

    def roles_used(self):
        return sorted({p.role for p in self.parts})

    def count(self, max_lod=LOD_DETAIL):
        return sum(1 for p in self.parts if p.lod <= max_lod)

    def translate(self, dv):
        for p in self.parts:
            p.pos = vadd(p.pos, dv)
        for jn in self.joints.values():
            if jn.name != "Root":
                jn.pivot = vadd(jn.pivot, dv)
        for k, v in list(self.anchors.items()):
            if isinstance(v, tuple) and len(v) == 3:
                self.anchors[k] = vadd(v, dv)

    def ground(self):
        """Verschiebt das Modell so, dass der tiefste Punkt auf z=0 steht."""
        lo, _ = self.bbox()
        self.translate((0, 0, -lo[2]))
        return -lo[2]

    def remove(self, predicate):
        """Entfernt Teile, für die predicate(part) True ist (z.B. für Hybride)."""
        self.parts = [p for p in self.parts if not predicate(p)]

    def gable(self, name, size, at=(0, 0, 0), role="g", j="Body", rot=IDENT, frame=None, lod=LOD_CORE, down=False):
        """Satteldach aus 2 Keilen (Teile name+"L"/name+"R"): First entlang lokal X.
        size=(Länge X, Gesamtbreite Y, Höhe Z), at = Mitte der Grundfläche + Höhe/2.
        down=True: umgekehrt (tiefste Kante unten in der Mitte, z.B. gerundeter Bauch)."""
        L, W, H = size
        out = []
        for side, s in SIDES:
            wr = (GABLE_DOWN_L if s > 0 else GABLE_DOWN_R) if down else (GABLE_L if s > 0 else GABLE_R)
            off = mvec(rot, (0.0, s * W / 4, 0.0))
            out.append(self.box(name + side, (W / 2, L, H), vadd(at, off), role, j, mmul(rot, wr), frame, lod,
                                shape="wedge"))
        return out

    def mirror_copy(self, parts, from_side="L", to_side="R"):
        """Spiegelt die gegebenen Teile (Y -> -Y) und ersetzt L->R in Namen und Gelenken."""
        out = []
        for p in parts:
            name = p.name[:-1] + to_side if p.name.endswith(from_side) else p.name + to_side
            jn = p.joint[:-1] + to_side if p.joint.endswith(from_side) else p.joint
            out.append(self.add(name, p.shape, p.size, (p.pos[0], -p.pos[1], p.pos[2]), mirror_rot(p.rot),
                                p.role, jn, p.lod, p.material))
        return out


def _norm(v):
    l = vlen(v) or 1.0
    return (v[0] / l, v[1] / l, v[2] / l)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def rot_to_dir(direction, ref=(1, 0, 0)):
    """Rotation, deren lokale +Z-Achse in 'direction' zeigt."""
    z = _norm(direction)
    if abs(z[0] * ref[0] + z[1] * ref[1] + z[2] * ref[2]) > 0.95:
        ref = (0, 1, 0)
    y = _norm(_cross(z, ref))
    x = _cross(y, z)
    return ((x[0], y[0], z[0]), (x[1], y[1], z[1]), (x[2], y[2], z[2]))


def rot_x_to_dir(direction, up=(0, 0, 1)):
    """Rotation, deren lokale +X-Achse in 'direction' zeigt (Z möglichst nach 'up')."""
    x = _norm(direction)
    if abs(x[0] * up[0] + x[1] * up[1] + x[2] * up[2]) > 0.98:
        up = (1, 0, 0) if abs(x[0]) < 0.9 else (0, 1, 0)
    y = _norm(_cross(up, x))
    z = _cross(x, y)
    return ((x[0], y[0], z[0]), (x[1], y[1], z[1]), (x[2], y[2], z[2]))


def cycle(seq, i):
    return seq[i % len(seq)]


# Keil-Ausrichtungen (rot= für d.wedge / hk.box(shape="wedge")). Grundform ohne Drehung: Boden voll, hohe
# senkrechte Seite hinten (-X), Schräge fällt nach vorne (+X) ab.
WEDGE_FWD = IDENT                       # oben: hoch hinten, fällt nach vorne ab (Stirn -> Nase)
WEDGE_BACK = _rz(180)                   # oben: hoch vorne, fällt nach hinten ab (aufgebogene Schnauze)
WEDGE_UNDER_BACK = _rx(180)             # unten: tief hinten, steigt nach vorne (Kinn, Kiefer-Ende)
WEDGE_UNDER_FWD = _ry(180)              # unten: tief vorne, steigt nach hinten (überhängende Schnauze)
GABLE_L, GABLE_R = _rz(90), _rz(-90)    # Dach-Hälften (First in der Mitte, Länge entlang X)
GABLE_DOWN_L, GABLE_DOWN_R = mmul(_rx(180), _rz(-90)), mmul(_rx(180), _rz(90))   # umgekehrtes Dach (Bauch)

# Zacken-Muster aus dem Rex (Neigung der Zähne in Grad, Längen)
TOOTH_TILT = (6, -5, 3, -7, 4, -3, 7, -4, 5, -6, 3)
UPPER_TOOTH_LEN = (0.12, 0.19, 0.13, 0.23, 0.14, 0.21, 0.12, 0.18, 0.13, 0.16, 0.11)
LOWER_TOOTH_LEN = (0.11, 0.17, 0.12, 0.2, 0.13, 0.18, 0.12, 0.15, 0.11)
