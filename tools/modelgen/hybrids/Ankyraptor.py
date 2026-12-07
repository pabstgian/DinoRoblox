"""Ankyraptor = Ankylosaurus + Velociraptor (Stärke: schneller Panzer mit Keulenschwanz). Bauplan Raptor.

Konzept: Panzer-Sprinter. Ein tief geduckter Raptor rennt auf stark eingeknickten Sichelkrallen-Beinen; über dem
Rücken trägt er einen flachen, breiten Ankylo-Panzer, der wie ein Schildkrötenpanzer seitlich weit über den Körper
hinausragt und rundum Randstacheln trägt. Der lange steife Raptor-Schwanz endet in einer schweren Knochenkeule.
- Ankylosaurus: Osteoderm-Panzer mit Kegeln (Mittelreihe) und Seitenstacheln, Keulenschwanz mit Ringen,
  Hörnchen hinten am Schädel und an den Wangen.
- Velociraptor: raptor_skull, Beine style="raptor" mit Sichelkralle, Federflügel-Arme (wingarm), steifer
  gerader Stabschwanz, Federkleid an Hals und Oberschenkel.
- Hybrid-Eigenheit: zweibeiniger Panzerläufer in Duck-Haltung; der Panzer steht seitlich weit über (Dach-Form).
Palette: Basalt-Grüngrau mit rostrotem Panzer, Knochen-Stacheln und gelben Augen.
"""
import re

from lib import *

PAL = palette(
    (0.38, 0.45, 0.40),            # g  Basalt-Grüngrau
    light=(0.62, 0.70, 0.60),      # gl Federn, Muskelflächen
    dark=(0.74, 0.36, 0.17),       # gd Rost: Panzerplatten, Keule, Streifen
    darker=(0.16, 0.12, 0.10),     # gdd Panzerrand, Plattenfugen
    belly=(0.90, 0.86, 0.72),
    belly_dark=(0.90, 0.82, 0.62), # bd Knochen: Kegel, Randstacheln
    mouth=(0.84, 0.38, 0.42),
    eye=(1.0, 0.86, 0.14),
)


def carapace(d, n=5, width=2.1, u_from=0.56, u_to=0.97, spike_len=0.6):
    """Breiter Rückenpanzer über Schwanzansatz und Rumpf: Mittelplatte + 2 schräg abfallende Randplatten +
    Knochenkegel + Randstacheln je Scheibe (Dach-Form, ragt seitlich weit über den Körper)."""
    for i in range(n):
        t = i / (n - 1)
        u = u_from + (u_to - u_from) * t
        q = along(d, ("tail", "body"), u)
        j, a = q["joint"], q["a"]
        f = 0.7 + 0.3 * (1 - abs(t - 0.55) / 0.55)
        L = 0.62
        W = width * f
        top = q["h"] / 2 + 0.06
        fr = Frame(q["pos"], pitch(a))
        d.box(f"shell{i}", (L, W * 0.5, 0.26), (0, 0, top + 0.09), "gd" if i % 2 == 0 else "gdd", j, frame=fr)
        d.add(f"shellk{i}", "pyramid", (0.32, 0.32, 0.46 * f), fr.p((0, 0, top + 0.21 + 0.23 * f)), fr.r, "bd", j)
        for sd, s in SIDES:
            d.box(f"shellr{sd}{i}", (L * 0.96, W * 0.3, 0.12), (0, s * W * 0.36, top - 0.04), "gd", j, frame=fr,
                  rot=roll(-s * 28))
            d.spike(f"shells{sd}{i}", 0.16, spike_len * f, fr.p((0, s * W * 0.5, top - 0.12)),
                    fr.dir((-0.35, s * 1.0, -0.25)), "bd", j)


def trim_low(d):
    """Zweiter Querstreifen je Schwanzsegment nur bei detail=full (spart Teile bei detail=low)."""
    for p in d.parts:
        if re.fullmatch(r"s\d+st1", p.name):
            p.lod = LOD_DETAIL


RECIPE = dict(
    id="Ankyraptor", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=spine_preset("raptor", n_tail=5, tail_len=3.4, back_z=1.5, body_rise=0.0, body_len=1.7, body_w=0.98,
                       body_h=0.78, tail_base=0.5, tail_end=0.16, tail_lift=0.12, neck_angle=30, neck_bend=-12,
                       neck_w=0.5, neck_end=0.42, neck_len=0.7, stripes_on=("tail",), roles=dict(top="gdd")),
    head=C(raptor_skull, scale=0.7, snout=1.0, width=1.15, tilt=-4, jaw_open=18),
    limbs=[
        C(arms, style="wingarm", length=0.85, thick=0.85, feathers=4),
        C(biped_legs, style="raptor", stride=(44, 10), scale=0.82, thick=1.1, knee=-82, ankle=86, foot="claw",
          toes=3),
    ],
    features=[
        C(club_tail, size=0.78, role="gd", knob_role="bd"),
        C(horns, where="skull", length=0.58, base=0.16, segs=1, up=-5, out=60, curve=0, role="gdd", tip_role="bd"),
        C(horns, where="cheek", length=0.28, base=0.12, segs=1, up=-35, out=70, curve=0, role="gdd", tip_role="bd"),
        C(feather_coat, regions=("neck", "thigh"), n_neck=2, n_thigh=2, rows=(62.0,), length=0.34, width=0.4,
          role="gl", role2="g", detail_every=1),
    ],
    extras=[carapace, trim_low],
)


def build():
    return assemble(RECIPE)
