"""Morgenrot-Eoraptor (Secret) – Eoraptor-Form im Licht des ersten Morgens: Koerper verlaeuft von Rosenkorall zu
Goldpfirsich, dunkle Magenta-Streifen, eine aufgehende Neon-Sonne mit Strahlenkranz auf dem Ruecken, goldener
Strahlenfaecher am Hinterkopf, Lichtfunken auf dem Rumpf und leuchtende Schwanzspitze."""
import math
from lib import *

BASE = load_recipe("Eoraptor")


def _neon(d, n=1):
    """Letzte n Teile als Neon markieren."""
    for p in d.parts[-n:]:
        p.material = "Neon"


def rising_sun(d):
    """Halbe Sonnenscheibe (3 Stufen) quer ueber dem Schulterruecken + 7 Strahlen, alles Neon."""
    q = along(d, ("body",), 0.55)
    fr = Frame(vadd(q["pos"], R(q["a"], (0.0, 0.0, q["h"] / 2 + 0.02))), pitch(q["a"]))
    j = q["joint"]
    steps = ((0.62, 0.12), (0.48, 0.12), (0.30, 0.1))
    z = 0.0
    for k, (wd, hz) in enumerate(steps):
        d.box(f"sun{k}", (wd, 0.07, hz), (0, 0, z + hz / 2), "am", j, frame=fr, material="Neon")
        z += hz
    cz = 0.0
    for k in range(7):
        ang = math.radians(-72 + 144 * k / 6)
        dirv = (math.sin(ang), 0.0, math.cos(ang))
        L = 0.5 if k % 2 == 0 else 0.34
        r0 = 0.3
        base = (dirv[0] * r0, 0.0, cz + 0.12 + dirv[2] * r0 * 0.6)
        d.spike(f"ray{k}", 0.1, L, fr.p(base), fr.dir(dirv), "am", j, frame=None)
        _neon(d)


def dawn_fan(d):
    """Faecher aus goldenen Lichtstrahlen am Hinterkopf (wie ein Federschopf aus Licht)."""
    hk = d.head
    for k in range(5):
        a = math.radians(25 + 32 * k)
        dw = hk.dir((-math.cos(a), 0.0, math.sin(a)))
        d.spike(f"dawn{k}", 0.08, 0.5 if k % 2 == 0 else 0.36, hk.p((0.15, 0.0, 0.62), stretch=False), dw, "am",
                hk.joint)
        _neon(d)


def tail_glow(d):
    """Leuchtende Schwanzspitze: Neon-Quader + zwei Lichtfunken-Zacken."""
    q = along(d, ("tail",), 0.03)
    d.box("tailglow", (0.22, q["w"] * 1.4, q["h"] * 1.4), q["pos"], "am", q["joint"], rot=pitch(q["a"]),
          material="Neon")
    for sd, s in SIDES:
        d.spike(f"tailray{sd}", 0.07, 0.3, vadd(q["pos"], R(q["a"], (-0.1, s * 0.1, 0.0))),
                R(q["a"], (-0.6, s * 0.7, 0.2)), "am", q["joint"])
        _neon(d)


RECIPE = derive(
    BASE, id="MorgenrotEoraptor",
    palette=palette((0.96, 0.56, 0.46), light=(1.0, 0.82, 0.54), dark=(0.74, 0.27, 0.42), darker=(0.34, 0.14, 0.36),
                    belly=(1.0, 0.94, 0.74), belly_dark=(0.90, 0.76, 0.56), mouth=(0.95, 0.45, 0.55),
                    mouth_dark=(0.62, 0.22, 0.38), eye=(1.0, 0.95, 0.55), pupil=(0.22, 0.08, 0.28),
                    teeth=(1.0, 0.98, 0.92), am=(1.0, 0.82, 0.25)),
    add_features=[
        C(spots, kinds=("body", "tail"), n=7, size=0.16, role="am", material="Neon", seed=5, lod=LOD_CORE,
          u_from=0.1, u_to=0.9, top=False),
    ],
    extras=[rising_sun, dawn_fan, tail_glow],
)


def build():
    return assemble(RECIPE)
