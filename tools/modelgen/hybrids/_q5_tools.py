"""Kleine Hilfen für die Hybride des Pakets q5 (Entenschnäbel, Hornträger, Panzer: Coryparasaur ... Torospinus).
Kein Rezept (Name beginnt mit "_", build.py überspringt die Datei). Import in den Rezepten:
    from hybrids._q5_tools import *

autolod(keep)             extras-Funktion (zuletzt): kleinste Kernteile -> LOD_DETAIL, bis detail=low <= keep Teile
recolor(role, *prefixes)  extras-Funktion: Teile mit diesen Namens-Präfixen bekommen eine andere Farbrolle
LocalHead(d, origin, rot, scale, joint, spread)
                          Ersatz-Kopfrahmen für Eltern-Funktionen, die kopf-lokal bauen (z.B. das Megaloceros-
                          Geweih an einem anderen Kopf/Ort): p(), dir(), box() wie HeadKit
Aus _p1_tools weitergereicht: drop, diet, lowcut, mod, extra, retune.
"""
from lib import *  # noqa: F401,F403
from lib import LOD_CORE, LOD_DETAIL
from lib.core import mmul, mvec, vadd
from hybrids._p1_tools import drop, diet, lowcut, mod, extra, retune  # noqa: F401


def autolod(keep=158):
    """extras-Funktion (ganz ans Ende): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens
    keep Teile hat (jedes Gelenk behält mindestens ein Kernteil)."""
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


def recolor(role, *prefixes):
    """extras-Funktion: Teile, deren Name mit einem der Präfixe beginnt, bekommen die Farbrolle role."""
    def _recolor(d):
        for p in d.parts:
            if p.name.startswith(prefixes):
                p.role = role
    return _recolor


class LocalHead:
    """Kopfrahmen-Ersatz: kopf-lokale Punkte (x vorne, y links, z oben) -> Welt, Ursprung origin, Drehung rot,
    Massstab scale. spread schiebt Punkte mit |y| > 0.05 zusätzlich um spread (Welt-Einheiten) nach aussen
    (z.B. Geweih-Wurzeln an den Kragen-Ecken statt auf der Stirn)."""

    def __init__(self, d, origin, rot_, scale, joint="Head", spread=0.0):
        self.d, self.origin, self.r, self.scale, self.joint, self.spread = d, origin, rot_, scale, joint, spread

    def _loc(self, l):
        y = l[1] * self.scale
        if abs(l[1]) > 0.05:
            y += self.spread * (1 if l[1] > 0 else -1)
        return (l[0] * self.scale, y, l[2] * self.scale)

    def p(self, l, stretch=False):
        return vadd(self.origin, mvec(self.r, self._loc(l)))

    def dir(self, v):
        return mvec(self.r, v)

    def R(self, local_rot=IDENT, jaw=False):
        return mmul(self.r, local_rot)

    def box(self, name, size, at, role="g", j=None, rot_=IDENT, jaw=False, lod=LOD_CORE, stretch=False,
            shape="box", uniform=False):
        sz = tuple(c * self.scale for c in size)
        return self.d.add(name, shape, sz, self.p(at), mmul(self.r, rot_), role, j or self.joint, lod)
