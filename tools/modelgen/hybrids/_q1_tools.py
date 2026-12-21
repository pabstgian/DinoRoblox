"""Kleine Hilfen für die Hybride des Pakets q1 (Raubsaurier: Megalosuchus ... Ceratolophus). Kein Rezept
(Name beginnt mit "_", build.py überspringt die Datei). Import in den Rezepten:   from hybrids._q1_tools import *

autolod(keep)             extras-Funktion (zuletzt): kleinste Kernteile -> LOD_DETAIL, bis detail=low <= keep Teile
bands(prefix, spots, ...) extras-Funktion: Querbänder über Rumpf/Schwanz/Hals (Liste von (kind, u))
ScaledHead(hk, k, off)    Stellvertreter für d.head mit eigenem Massstab/Versatz (fremde Kopf-Merkmale wie das
                          Megaloceros-Geweih auf einen anderen Schädel setzen)
diet, drop, mod           aus hybrids._p1_tools (unverändert weitergereicht)
"""
from lib import *  # noqa: F401,F403
from lib import LOD_CORE, LOD_DETAIL
from lib.core import mvec
from hybrids._p1_tools import diet, drop, mod  # noqa: F401


def autolod(keep=158):
    """extras-Funktion (ganz ans Ende): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens
    keep Teile hat. Jedes Gelenk behält mindestens ein LOD-1-Teil."""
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


def bands(prefix, spots, role="gd", thick=0.12, h=0.6, z=0.18, low_from=99):
    """extras-Funktion: Querbänder (Ringe über Rücken und Flanken) an (kind, u)-Stellen der Wirbelsäule.
    h = Anteil der Segmenthöhe, z = Versatz nach oben (Anteil), low_from = ab diesem Index LOD_DETAIL."""
    def _bands(d):
        for k, (kind, u) in enumerate(spots):
            q = along(d, kind, u)
            fr = Frame(q["pos"], pitch(q["a"]))
            d.box(f"{prefix}{k}", (thick, q["w"] + 0.035, q["h"] * h), (0, 0, q["h"] * z), role, q["joint"],
                  frame=fr, lod=LOD_CORE if k < low_from else LOD_DETAIL)
    return _bands


class ScaledHead:
    """Stellvertreter für einen HeadKit: kopf-lokale Punkte werden mit k skaliert und um off (kopf-lokal, in
    Einheiten des echten Kopfes) verschoben. Reicht für Merkmal-Funktionen, die hk.p(..., False), hk.dir,
    hk.box(..., stretch=False), hk.scale und hk.joint benutzen (z.B. Megaloceros.antlers)."""

    def __init__(self, hk, k, off=(0.0, 0.0, 0.0)):
        self.hk, self.k, self.off = hk, k, off
        self.scale = hk.scale * k
        self.joint = hk.joint
        self.jaw_joint = hk.jaw_joint
        self.d = hk.d
        self.anchors, self.local = hk.anchors, hk.local

    def p(self, l, stretch=False, jaw=False):
        o = self.off
        return self.hk.p((o[0] + l[0] * self.k, o[1] + l[1] * self.k, o[2] + l[2] * self.k), stretch=False)

    def dir(self, v):
        return self.hk.dir(v)

    def R(self, local_rot=IDENT, jaw=False):
        return self.hk.R(local_rot, jaw)

    def box(self, name, size, at, role="g", j=None, rot_=IDENT, jaw=False, lod=LOD_CORE, stretch=False,
            shape="box", uniform=False):
        return self.d.add(name, shape, vmul(size, self.scale), self.p(at), self.hk.R(rot_), role, j or self.joint,
                          lod)

    def pyramid(self, name, size, at, role="w", j=None, rot_=IDENT, jaw=False, lod=LOD_CORE, stretch=False):
        return self.box(name, size, at, role, j, rot_, jaw, lod, stretch, shape="pyramid")


def with_head(proxy_fn, feature_fn):
    """extras-Funktion: ruft feature_fn(d) auf, während d.head = proxy_fn(d.head) ist."""
    def _with_head(d):
        real = d.head
        d.head = proxy_fn(real)
        try:
            feature_fn(d)
        finally:
            d.head = real
    _with_head.__name__ = f"with_head_{getattr(feature_fn, '__name__', 'fn')}"
    return _with_head


def world_dir(hk, v):
    """Kopf-lokale Richtung -> Welt (Kurzform)."""
    return mvec(hk.frame.r, v)
