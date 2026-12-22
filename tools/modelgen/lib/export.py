"""Ausgabe: Luau-Daten für Roblox und Forma-Szene für Vorschau (.glb/.png).

Koordinaten-Umrechnung Modell -> Roblox:
    Modell:  X vorne, Y links, Z oben
    Roblox:  X rechts, Y oben, -Z vorne (LookVector)
    (x, y, z)_modell -> (-y, z, -x)_roblox     (Drehung, keine Spiegelung, det = +1)
    Rotation:  R_rbx = M * R_mod * M^T
    Teilgrösse: (sx, sy, sz)_modell -> (sy, sz, sx)_roblox
Massstab: 1 Modell-Einheit = STUDS_PER_UNIT * base_scale Studs (Rex ~5.3 Studs hoch = Spielergrösse).
Ursprung: Boden (Y=0) unter der Mitte der Bounding Box.
"""
import math
import os
import shutil
import subprocess

from .core import LOD_DETAIL
from .palette import ROLES

STUDS_PER_UNIT = 1.4
FORMAT_VERSION = 1

M = ((0, -1, 0), (0, 0, 1), (-1, 0, 0))
SHAPE_CODE = {"box": "B", "wedge": "W", "pyramid": "P", "ball": "S"}


def _m(v):
    return (-v[1], v[2], -v[0])


def _rot_to_rbx(Rm):
    out = [[0.0] * 3 for _ in range(3)]
    # R_rbx = M R M^T
    MR = [[sum(M[i][k] * Rm[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    for i in range(3):
        for j in range(3):
            out[i][j] = sum(MR[i][k] * M[j][k] for k in range(3))
    return out


def _quat(m):
    tr = m[0][0] + m[1][1] + m[2][2]
    if tr > 0:
        S = math.sqrt(tr + 1.0) * 2
        w, x, y, z = 0.25 * S, (m[2][1] - m[1][2]) / S, (m[0][2] - m[2][0]) / S, (m[1][0] - m[0][1]) / S
    elif m[0][0] > m[1][1] and m[0][0] > m[2][2]:
        S = math.sqrt(1.0 + m[0][0] - m[1][1] - m[2][2]) * 2
        w, x, y, z = (m[2][1] - m[1][2]) / S, 0.25 * S, (m[0][1] + m[1][0]) / S, (m[0][2] + m[2][0]) / S
    elif m[1][1] > m[2][2]:
        S = math.sqrt(1.0 + m[1][1] - m[0][0] - m[2][2]) * 2
        w, x, y, z = (m[0][2] - m[2][0]) / S, (m[0][1] + m[1][0]) / S, 0.25 * S, (m[1][2] + m[2][1]) / S
    else:
        S = math.sqrt(1.0 + m[2][2] - m[0][0] - m[1][1]) * 2
        w, x, y, z = (m[1][0] - m[0][1]) / S, (m[0][2] + m[2][0]) / S, (m[1][2] + m[2][1]) / S, 0.25 * S
    if w < 0:
        w, x, y, z = -w, -x, -y, -z
    return (x, y, z, w)


def _f(v, nd=3):
    s = f"{v:.{nd}f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def roblox_data(d):
    """Rechnet ein (gegroundetes) Dino-Objekt in Roblox-Daten um (Studs, relativ zu Gelenken)."""
    k = STUDS_PER_UNIT * d.base_scale
    lo, hi = d.bbox()
    cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
    shift = (-cx, -cy, -lo[2])

    def to_r(p):
        q = (p[0] + shift[0], p[1] + shift[1], p[2] + shift[2])
        r = _m(q)
        return (r[0] * k, r[1] * k, r[2] * k)

    joints = []
    jpos = {}
    for name in d.joint_order:
        jn = d.joints[name]
        pos = (0.0, 0.0, 0.0) if name == "Root" else to_r(jn.pivot)
        jpos[name] = pos
        joints.append((name, jn.parent or "", pos))
    parts = []
    for p in d.parts:
        wp = to_r(p.pos)
        jp = jpos[p.joint]
        rel = (wp[0] - jp[0], wp[1] - jp[1], wp[2] - jp[2])
        size = (p.size[1] * k, p.size[2] * k, p.size[0] * k)
        rr = _rot_to_rbx(p.rot)
        ident = all(abs(rr[i][j] - (1.0 if i == j else 0.0)) < 1e-6 for i in range(3) for j in range(3))
        q = None if ident else _quat(rr)
        parts.append(dict(name=p.name, joint=p.joint, role=p.role, shape=SHAPE_CODE[p.shape], lod=p.lod, size=size,
                          pos=rel, quat=q, material=p.material))
    bb = ((hi[1] - lo[1]) * k, (hi[2] - lo[2]) * k, (hi[0] - lo[0]) * k)
    return dict(joints=joints, parts=parts, size=bb)


def export_luau(d, path, source=None):
    """Schreibt src/shared/ModelData/Dinos/<Id>.luau."""
    data = roblox_data(d)
    full = d.count()
    low = d.count(1)
    L = []
    L.append(f"-- AUTO-GENERIERT von tools/modelgen/build.py{(' aus ' + source) if source else ''}")
    L.append("-- Nicht von Hand ändern: Python-Skript anpassen und neu bauen. Format: docs/modelle.md")
    L.append("return {")
    L.append(f'\tid = "{d.id}",')
    L.append(f'\tbodyPlan = "{d.plan}",')
    L.append(f"\tformat = {FORMAT_VERSION},")
    L.append(f"\tpartCount = {full},")
    L.append(f"\tpartCountLow = {low},")
    sx, sy, sz = data["size"]
    L.append(f"\tsize = {{ {_f(sx)}, {_f(sy)}, {_f(sz)} }}, -- Studs bei Massstab 1 (X Breite, Y Höhe, Z Länge)")
    L.append("\tpalette = {")
    for r in (*ROLES, *sorted(set(d.palette) - set(ROLES))):   # eigene Rollen (Zubehör) behalten bei Varianten ihre Farbe
        c = d.palette[r]
        L.append(f"\t\t{r} = {{ {_f(c[0])}, {_f(c[1])}, {_f(c[2])} }},")
    L.append("\t},")
    L.append("\t-- { Name, Eltern, x, y, z }  Drehpunkt im Modell-Raum (Studs, Ursprung = Boden unter der Mitte)")
    L.append("\tjoints = {")
    for name, parent, pos in data["joints"]:
        L.append(f'\t\t{{ "{name}", "{parent}", {_f(pos[0])}, {_f(pos[1])}, {_f(pos[2])} }},')
    L.append("\t},")
    L.append("\t-- { Name, Gelenk, Rolle, Form B/W/P, LOD 1/2, {Grösse}, {Position rel. Gelenk}, {Quaternion x,y,z,w}? }")
    L.append("\tparts = {")
    for p in data["parts"]:
        s = (f'\t\t{{ "{p["name"]}", "{p["joint"]}", "{p["role"]}", "{p["shape"]}", {p["lod"]}, '
             f'{{ {_f(p["size"][0])}, {_f(p["size"][1])}, {_f(p["size"][2])} }}, '
             f'{{ {_f(p["pos"][0])}, {_f(p["pos"][1])}, {_f(p["pos"][2])} }}')
        if p["quat"] is not None:
            q = p["quat"]
            s += f", {{ {_f(q[0], 4)}, {_f(q[1], 4)}, {_f(q[2], 4)}, {_f(q[3], 4)} }}"
        if p["material"]:
            s += f', mat = "{p["material"]}"'
        s += " },"
        L.append(s)
    L.append("\t},")
    L.append("}")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(L) + "\n")
    return path


# ---------------------------------------------------------------- Forma
def _euler_zyx(Rm):
    """R = Rz(g) Ry(b) Rx(a) -> (a, b, g) in Grad."""
    r20 = max(-1.0, min(1.0, Rm[2][0]))
    b = math.asin(-r20)
    if abs(r20) < 0.99999:
        a = math.atan2(Rm[2][1], Rm[2][2])
        g = math.atan2(Rm[1][0], Rm[0][0])
    else:
        a = 0.0
        g = math.atan2(-Rm[0][1], Rm[1][1])
    return math.degrees(a), math.degrees(b), math.degrees(g)


def forma_text(d, max_lod=LOD_DETAIL):
    out = []
    for r in ROLES:
        c = d.palette[r]
        out.append(f"{r} = ({c[0]}, {c[1]}, {c[2]})")
    for p in d.parts:
        if p.lod > max_lod:
            continue
        sx, sy, sz = p.size
        if p.shape == "box":
            prim = f"box({sx:.4f}, {sy:.4f}, {sz:.4f})"
        elif p.shape == "pyramid":
            prim = f"cone(0.70711, 0.0, {sz:.4f}, segs=4) | rot(0, 0, 45) | scale({sx:.4f}, {sy:.4f}, 1)"
        else:
            prim = (f"extrude2d([({-sx / 2:.4f}, {-sz / 2:.4f}), ({sx / 2:.4f}, {-sz / 2:.4f}), ({-sx / 2:.4f}, "
                    f"{sz / 2:.4f})], {-sy / 2:.4f}, {sy / 2:.4f}) | rot(90, 0, 0)")
        a, b, g = _euler_zyx(p.rot)
        rs = ""
        if abs(a) > 1e-4:
            rs += f" | rot({a:.3f}, 0, 0)"
        if abs(b) > 1e-4:
            rs += f" | rot(0, {b:.3f}, 0)"
        if abs(g) > 1e-4:
            rs += f" | rot(0, 0, {g:.3f})"
        x, y, z = p.pos
        out.append(f"{p.name} = {prim}{rs} | move({x:.4f}, {y:.4f}, {z:.4f}) | color({p.role})")
    return "\n".join(out) + "\n"


def export_forma(d, path, max_lod=LOD_DETAIL):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(forma_text(d, max_lod))
    return path


def forma_available():
    return shutil.which("forma") is not None


def render_preview(forma_path, glb_path=None, png_path=None, view="quad", size=1000):
    """Ruft die Forma-CLI auf: .glb und/oder .png. Gibt (ok, meldung) zurück."""
    if not forma_available():
        return False, "forma nicht gefunden"
    cmd = [shutil.which("forma"), "eval", "--scene", "--no-strict"]
    if glb_path:
        cmd += ["--out", glb_path]
    if png_path:
        cmd += ["--render", png_path, "--view", view, "--size", str(size)]
    cmd.append(forma_path)
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        return False, (r.stderr or r.stdout)[-800:]
    return True, "ok"
