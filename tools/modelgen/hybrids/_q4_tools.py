"""Kleine Hilfen für die Hybride des Pakets q4 (Langhälse, Riesen-Säuger: Supercamarus ... Acrobear).
Kein Rezept (Name beginnt mit "_", build.py überspringt die Datei). Import in den Rezepten:
    from hybrids._q4_tools import *

leg_shape(hind, front)    extras-Fabrik: formt die Bein-Quader (Faktoren X vorne, Y quer, Z Länge) wie bei den
                          Sauropoden-Eltern; Schlüssel thighU, thighD, shin, knee, meta und foot (Fuss grösser)
autolod(keep)             extras-Funktion (zuletzt): kleinste Kernteile zu LOD_DETAIL, bis detail=low <= keep
chain(d, name, pts, ...)  verjüngte Quaderkette durch Weltpunkte (Rüssel, Stosszahn, Schwanzpeitsche)
seg_box(...)              Quader im Rahmen eines Wirbelsäulen-Punkts (along) – kurze Schreibweise
Dazu aus _p1_tools: drop, diet, mod, lowcut.
"""
from lib import *  # noqa: F401,F403
from lib import LOD_CORE, LOD_DETAIL
from hybrids._p1_tools import drop, diet, mod, lowcut  # noqa: F401


def leg_shape(hind, front=None):
    """extras-Fabrik: formt die Bein-Quader aus lib.leg() nach (Säulen statt Blöcke).
    hind/front = dict(thighU=(fx, fy, fz), thighD=(..), shin=(..), knee=(..), meta=(..), foot=k)."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            if not cfg:
                continue
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
                k = cfg.get("foot", 1.0)
                if k != 1.0 and f"{pre}footpt_{side}" in d.anchors:
                    F = d.anchors[f"{pre}footpt_{side}"]
                    for p in d.parts:
                        if p.name in (f"{pre}foot{side}", f"{pre}pad{side}") or p.name.startswith(f"{pre}nail{side}"):
                            p.size = (p.size[0] * k, p.size[1] * k, p.size[2])
                            p.pos = (F[0] + (p.pos[0] - F[0]) * k, F[1] + (p.pos[1] - F[1]) * k, p.pos[2])
    return shape_legs


def autolod(keep=158):
    """extras-Funktion (ganz zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep
    Teile hat. Jedes Gelenk behält mindestens ein LOD-1-Teil."""
    def _autolod(d):
        core = [p for p in d.parts if p.lod <= LOD_CORE]
        per = {}
        for p in core:
            per[p.joint] = per.get(p.joint, 0) + 1
        for p in sorted(core, key=lambda p: p.volume):
            if d.count(1) <= keep:
                break
            if per[p.joint] > 1:
                p.lod = LOD_DETAIL
                per[p.joint] -= 1
    return _autolod


def chain(d, name, pts, widths, role, j, lod=LOD_CORE, up=(0, 0, 1), heights=None):
    """Verjüngte Quaderkette durch Weltpunkte pts (len(widths) = len(pts) - 1)."""
    for k in range(len(pts) - 1):
        w = widths[k]
        h = heights[k] if heights else w
        d.beam(f"{name}{k}", pts[k], pts[k + 1], w, h, role, j, lod=lod, up=up, extend=w * 0.5)


def seg_box(d, name, kinds, u, size, local, role, lod=LOD_CORE, rot=IDENT):
    """Quader im Rahmen des Wirbelsäulen-Punkts along(d, kinds, u); local relativ zur Mittellinie.
    Gibt das along-dict zurück (pos, a, w, h, joint)."""
    q = along(d, kinds, u)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box(name, size, local, role, q["joint"], frame=fr, lod=lod, rot=rot)
    return q


def neck_angles(path, angles, neck_len=None, wh=None):
    """Ersetzt die Halspunkte eines spine_path-dicts: je Halssegment ein eigener Winkel (Grad, von hinten nach
    vorne), z.B. (72, 60, 34, 8) = S-Hals (steil aus der Schulter, vorne waagrecht). neck_len = Gesamtlänge
    (Standard: wie bisher), wh = optionale neue (Breite, Höhe) je Halssegment."""
    import math
    n_neck = path["n_neck"]
    assert len(angles) == n_neck
    pts = list(path["pts"])
    base = len(pts) - n_neck
    old = pts[base - 1:]
    if neck_len is None:
        neck_len = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(old, old[1:]))
    seg = neck_len / n_neck
    x, z = pts[base - 1]
    for k, ang in enumerate(angles):
        x += seg * math.cos(math.radians(ang))
        z += seg * math.sin(math.radians(ang))
        pts[base + k] = (round(x, 3), round(z, 3))
    out = dict(path, pts=pts)
    if wh is not None:
        out["wh"] = list(path["wh"][:len(path["wh"]) - n_neck]) + list(wh)
    return out
