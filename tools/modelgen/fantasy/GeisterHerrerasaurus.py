"""Geister-Herrerasaurus – Herrerasaurus-Form als blasser Geist: durchscheinender Koerper (Glass), kalte blaue
Schatten, leuchtende Geisteraugen und Geisterflammen (Neon) entlang Ruecken, Schwanz und Hals, Seelenfunken in der Luft."""
from lib import *

BASE = load_recipe("Herrerasaurus")

GHOST_ROLES = ("g", "gl", "gd", "gdd", "b", "bd")


def ghostify(d):
    """Koerper aus Glas: alle Haut-Teile bekommen das Material Glass (Zaehne, Augen, Maul bleiben normal)."""
    for p in d.parts:
        if p.role in GHOST_ROLES and p.material is None:
            p.material = "Glass"


def ghost_flames(d):
    """Geisterflammen: Reihe schlanker Neon-Zacken entlang Rueckenlinie von Hals bis Schwanz, wechselnd links/rechts."""
    n = 9
    for i in range(n):
        u = 0.08 + 0.88 * i / (n - 1)
        q = along(d, ("tail", "body", "neck"), u)
        H = 0.55 * (0.55 + 0.45 * min(1.0, q["w"] / 0.9))
        s = 1 if i % 2 == 0 else -1
        pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.18, q["h"] / 2 + H * 0.45)))
        d.add(f"flame{i}", "pyramid", (0.2, 0.1, H), pos, rot(pitch(q["a"]), roll(14 * s)), "am", q["joint"],
              LOD_CORE, "Neon")


def soul_sparks(d):
    """Schwebende Seelenfunken hinter dem Schwanz und ueber den Beinen (kleine Neon-Wuerfel)."""
    spots_ = ((0.15, 0.4, 0.4), (0.3, -0.45, 0.7), (0.5, 0.5, 0.2), (0.7, -0.4, 0.5), (0.85, 0.35, 0.8))
    for i, (u, y, dz) in enumerate(spots_):
        q = along(d, ("tail",), u)
        pos = vadd(q["pos"], (0.0, y, dz))
        d.add(f"spark{i}", "box", (0.11, 0.11, 0.11), pos, IDENT, "am", q["joint"], LOD_DETAIL, "Neon")
    for sd, s in SIDES:
        q = along(d, ("body",), 0.5)
        d.add(f"wisp{sd}", "box", (0.14, 0.14, 0.14), vadd(q["pos"], (0.1, s * 0.8, -0.1)), IDENT, "am", q["joint"],
              LOD_DETAIL, "Neon")


RECIPE = derive(
    BASE, id="GeisterHerrerasaurus",
    palette=palette((0.78, 0.86, 0.94), light=(0.92, 0.96, 1.0), dark=(0.50, 0.62, 0.80), darker=(0.30, 0.38, 0.60),
                    belly=(0.96, 0.98, 1.0), belly_dark=(0.78, 0.84, 0.94), mouth=(0.55, 0.78, 0.92),
                    mouth_dark=(0.28, 0.42, 0.62), eye=(0.45, 1.0, 0.85), pupil=(0.02, 0.10, 0.18),
                    teeth=(0.98, 0.99, 1.0)),
    extras=[ghost_flames, soul_sparks, ghostify],
)


def build():
    return assemble(RECIPE)
