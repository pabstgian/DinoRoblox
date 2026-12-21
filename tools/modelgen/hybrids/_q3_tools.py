"""Kleine Hilfen für die Hybride des Pakets q3 (Meerestiere, Schlangen, Echsen, Frösche: Basilodon ... Allowolf).
Kein Rezept (Name beginnt mit "_", build.py überspringt die Datei). Import in den Rezepten:
    from hybrids._q3_tools import *

autolod(keep)             extras-Funktion (zuletzt): kleinste Kernteile -> LOD_DETAIL, bis detail=low <= keep Teile
rotate_subtree(d, jn, R)  dreht ein Gelenk samt Kind-Gelenken und Teilen um seinen Drehpunkt (Ruhepose)
sprawl(d, out)            Spreizbein-Pose wie Megalania (Oberschenkel/-arm zur Seite, Unterschenkel senkrecht)
recolor(d, pred, role)    Rolle aller Teile ändern, für die pred(part) wahr ist
budget(n)                 extras-Funktion: wirft LOD_DETAIL-Kleinteile (kleinste zuerst) raus, bis <= n Teile
mod(id), diet, drop, lowcut  aus _p1_tools (unverändert)
"""
from lib import *  # noqa: F401,F403
from lib import LOD_CORE, LOD_DETAIL
from lib.core import mmul, mvec
from hybrids._p1_tools import mod, diet, drop, lowcut  # noqa: F401


def autolod(keep=158):
    """extras-Funktion (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low <= keep Teile.
    Jedes Gelenk behält mindestens ein Kernteil."""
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


def budget(n=248):
    """extras-Funktion: entfernt die kleinsten LOD_DETAIL-Teile, bis das Modell <= n Teile hat."""
    def _budget(d):
        if d.count() <= n:
            return
        det = sorted([p for p in d.parts if p.lod == LOD_DETAIL], key=lambda p: p.volume)
        for p in det:
            if d.count() <= n:
                break
            d.parts.remove(p)
    return _budget


def _subtree(d, jn):
    out, changed = {jn}, True
    while changed:
        changed = False
        for n, j in d.joints.items():
            if j.parent in out and n not in out:
                out.add(n)
                changed = True
    return out


def rotate_subtree(d, jn, Rm):
    """Dreht Gelenk jn samt allen Kind-Gelenken und Teilen um seinen Drehpunkt (Ruhepose-Vorwärtskinematik)."""
    sub = _subtree(d, jn)
    c = d.joints[jn].pivot
    for p in d.parts:
        if p.joint in sub:
            p.pos = vadd(c, mvec(Rm, vsub(p.pos, c)))
            p.rot = mmul(Rm, p.rot)
    for n in sub:
        if n != jn:
            d.joints[n].pivot = vadd(c, mvec(Rm, vsub(d.joints[n].pivot, c)))


def sprawl(d, out=58.0, front=True, hind=True):
    """Spreizbein-Pose: Oberschenkel/-arm um 'out' Grad zur Seite, Unterschenkel zurück senkrecht."""
    pairs = []
    if hind:
        pairs.append(("LegUpper", "LegLower"))
    if front:
        pairs.append(("FrontUpper", "FrontLower"))
    for side, s in SIDES:
        for up, low in pairs:
            rotate_subtree(d, f"{up}{side}", roll(s * out))
            rotate_subtree(d, f"{low}{side}", roll(-s * out))


def recolor(d, pred, role):
    for p in d.parts:
        if pred(p):
            p.role = role
