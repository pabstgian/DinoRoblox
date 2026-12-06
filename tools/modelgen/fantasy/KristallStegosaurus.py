"""Kristall-Stegosaurus – Stegosaurus-Form in tiefem Violett-Blau, die Rückenplatten sind leuchtende
Kristalle (Sockel + Hauptkristall + Neon-Kern), Kristallbüschel an Schultern und Schwanzstacheln aus Kristall."""
import math
from lib import *

BASE = load_recipe("Stegosaurus")


def crystal_back(d, n=11, height=1.75, peak=0.55):
    """Ersetzt die Platten: je Position Sockel, schräger Hauptkristall und leuchtende Neon-Finnen."""
    for i in range(n):
        t = i / (n - 1)
        u = 0.22 + (0.9 - 0.22) * t
        q = along(d, ("tail", "body", "neck"), u)
        f = max(0.3, 1 - ((t - peak) / max(peak, 1 - peak)) ** 2)
        H = height * f
        s = 1 if i % 2 == 0 else -1
        top = vadd(q["pos"], R(q["a"], (0, s * 0.12 * q["w"], q["h"] / 2 - 0.03)))
        fr = Frame(top, rot(pitch(q["a"]), roll(7 * s)))
        j = q["joint"]
        d.box(f"cbase{i}", (0.34 * H, 0.2 * H, 0.1 * H), (0, 0, 0.05 * H), "gdd", j, frame=fr)
        d.add(f"cryst{i}", "pyramid", (0.42 * H, 0.22 * H, 0.95 * H), fr.p((0, 0, 0.1 * H + 0.475 * H)), fr.r,
              "gd", j)
        for sd, sy in SIDES:
            d.add(f"ccore{i}{sd}", "pyramid", (0.26 * H, 0.05 * H, 0.55 * H), fr.p((0, sy * 0.1 * H, 0.1 * H + 0.275 * H)),
                  fr.r, "gl", j, LOD_DETAIL, "Neon")


def crystal_cluster(d):
    """Kristallbüschel auf den Schultern (je Seite 3 Kristalle, der mittlere leuchtet)."""
    q = along(d, "body", 0.8)
    for sd, s in SIDES:
        for k, (dx, dy, lean, ln) in enumerate(((0.0, 0.5, 28, 0.6), (-0.25, 0.42, 14, 0.45), (0.22, 0.46, 40, 0.4))):
            base = vadd(q["pos"], R(q["a"], (dx, s * q["w"] * dy, q["h"] * 0.35)))
            dirv = R(q["a"], (-0.1, s * math.sin(math.radians(lean)), math.cos(math.radians(lean))))
            tip = vadd(base, vmul(dirv, ln / 2))
            d.add(f"cclu{k}{sd}", "pyramid", (0.17, 0.17, ln), tip, rot_to_dir(dirv),
                  "gl" if k == 1 else "gd", q["joint"], LOD_CORE, "Neon" if k == 1 else None)


RECIPE = derive(
    BASE, id="KristallStegosaurus",
    palette=palette((0.30, 0.28, 0.58), dark=(0.38, 0.86, 0.98), darker=(0.14, 0.10, 0.32),
                    belly=(0.80, 0.78, 0.96), eye=(1.0, 0.35, 0.85), gl=(0.78, 0.97, 1.0),
                    teeth=(0.80, 0.97, 1.0), mouth=(0.60, 0.35, 0.80)),
    remove_features=("back_plates",),
    extras=[crystal_back, crystal_cluster],
)


def build():
    return assemble(RECIPE)
