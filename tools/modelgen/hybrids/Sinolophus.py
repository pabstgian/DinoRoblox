"""Sinolophus = Sinraptor + Monolophosaurus (Stärke: senkt das gegnerische Tempo). Bauplan Raptor.

Konzept: "Dreizack-Kamm". Ein schlanker Sinraptor-Hetzjäger in der waagrechten Monolophosaurus-Haltung
(Kopf, Hals, Rücken und Schwanz auf einer Linie). Auf dem flachen langen Sinraptor-Kopf steht in der Mitte der
massive goldene Monolophosaurus-Knochenkamm mit flachem Dach und Kammfenstern, links und rechts davon die zwei
niedrigen gezackten Sinraptor-Leisten. Hinten läuft der Mittelkamm in einen langen Kammdorn aus, der über den
Nacken nach hinten ragt.
Eltern-Merkmale:
- Sinraptor: carcharo_skull flach und lang mit Klingenzähnen, Doppelleiste (twin_crest), schlanker carcharo-Rumpf
  mit Rückenfirst, dünner langer Schwanz, Läuferbeine, Greifarme (grasp3), dunkle Flanken-Längsstreifen, Violett.
- Monolophosaurus: einzelner massiver Längskamm mit flachem hellem Dach, Rampe nach vorne, dunklen Kammfenstern,
  waagrechte Linie Kopf-Hals-Rücken-Schwanz, goldgelbe Flecken, Türkis.
Hybrid-Eigenheit: Dreifach-Kamm (Mittelkamm + Doppelleiste) mit nach hinten ragendem Kammdorn über dem Nacken;
dazu goldene Querbänder als "Bremsmuster".
Stärke "senkt das gegnerische Tempo": der Kammdorn als Drohsignal, flache Lauer-Haltung.
Palette: Blauviolett (Sinraptor) mit türkisen Muskelflächen und Bauchseiten (Monolophosaurus), goldgelbe Kämme,
Flecken und Bänder, dunkelviolette Kammfenster.
"""
from lib import *
from hybrids._q1_tools import autolod, bands, diet, mod

SINR = mod("Sinraptor")

PAL = palette(
    (0.42, 0.38, 0.68),            # g  Blauviolett (Sinraptor)
    light=(0.34, 0.78, 0.76),      # gl Türkis (Monolophosaurus)
    dark=(0.96, 0.78, 0.18),       # gd Goldgelb: Kämme, Flecken, Bänder (Monolophosaurus)
    darker=(0.17, 0.11, 0.30),     # gdd Dunkelviolett: Kammfenster, Zacken
    belly=(0.82, 0.95, 0.92),
    belly_dark=(0.70, 0.74, 0.80),
    mouth=(0.88, 0.40, 0.46),
    eye=(1.0, 0.50, 0.12),
)


def _top(hk, x):
    """Oberkante der carcharo-Keil-Oberseite an x (kopf-lokal, wie twin_crest)."""
    x0, x1 = hk.X(-0.15), hk.X(2.15)
    return 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)


def side_crests(d):
    """Sinraptor-Doppelleiste dunkelviolett (wie beim Sinraptor dunkler als der Körper), damit sie sich vom
    goldenen Mittelkamm abhebt; Zacken türkis."""
    for p in d.parts:
        if p.name.startswith("tcrestt"):
            p.role = "gl"
        elif p.name.startswith("tcrest"):
            p.role = "gdd"


def mono_crest(d):
    """Monolophosaurus-Mittelkamm auf dem Sinraptor-Schädel: Kammwand bis zu einer fast waagrechten Dachlinie,
    helles Dach, steile Rampe vorne, dunkle Kammfenster; hinten der Kammdorn über den Nacken (Hybrid)."""
    hk = d.head
    xs = (0.32, 0.66, 1.0, 1.34)

    def roof(x):
        return 1.2 - 0.1 * x
    for k, x in enumerate(xs):
        z0 = _top(hk, x) - 0.04
        h = roof(x) - z0
        hk.box(f"mcrest{k}", (0.36, 0.09, h), (x, 0, z0 + h / 2), "gd")
    hk.box("mroof", (1.4, 0.15, 0.06), (0.83, 0, roof(0.83) + 0.02), "gl", rot_=pitch(-4))
    z0 = _top(hk, 1.72)
    hk.box("mramp", (0.6, 0.09, roof(1.5) - z0), (1.74, 0, z0 + (roof(1.5) - z0) / 2 - 0.02), "gd", shape="wedge")
    for side, s in SIDES:
        for k, x in enumerate((0.6, 1.08)):
            zc = (roof(x) + _top(hk, x)) / 2
            hk.box(f"mwin{side}{k}", (0.22, 0.03, 0.16), (x, s * 0.05, zc), "gdd",
                   lod=LOD_CORE if k == 0 else LOD_DETAIL)
    # Kammdorn: vom Kamm-Hinterende schräg nach hinten-oben über den Nacken
    start = hk.p((0.18, 0, roof(0.18) - 0.06), stretch=False)
    curved_horn(d, "mthorn", start, hk.dir((-1.0, 0, 0.28)), 1.05 * hk.scale, 0.11 * hk.scale, segs=2, curve=-6,
                bend_axis=hk.dir((0, 1, 0)), role="gd", tip_role="gdd", collar_role="gdd", j=hk.joint, taper=0.6,
                collar=False)


RECIPE = dict(
    id="Sinolophus", plan="Raptor",
    base_scale=1.0,
    palette=PAL,
    # Sinraptor-Rumpf (schlanker carcharo mit First) in der waagrechten Monolophosaurus-Haltung
    spine=spine_preset("carcharo", back_z=2.35, body_len=2.15, body_w=0.8, body_h=0.9, body_rise=0.04,
                       neck_len=0.95, neck_angle=14, neck_bend=-4, neck_w=0.56, neck_end=0.46,
                       tail_len=4.5, tail_base=0.56, tail_end=0.07, tail_lift=0.2, tail_bend=1.0,
                       stripes_on=(), roles=dict(top="gdd")),
    head=C(carcharo_skull, scale=0.9, snout=1.22, height=0.84, width=0.88, tilt=-4, jaw_open=16, tooth_len=0.95),
    limbs=[
        C(arms, style="grasp3", length=0.95, thick=0.85, claw_len=1.15, roles=dict(dark="gdd")),
        C(biped_legs, style="runner", stride=(26, -16), foot="claw", toes=3, dew=False, thick=0.95, scale=1.08,
          roles=dict(dark="gdd")),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=6, size=0.15, role="gd", seed=4, lod=LOD_DETAIL),
    ],
    extras=[SINR.twin_crest, side_crests, mono_crest, SINR.body_stripes,
            bands("gband", (("body", 0.62), ("body", 0.22), ("tail", 0.8), ("tail", 0.55), ("tail", 0.3)),
                  role="gd", thick=0.16, h=0.78, z=0.1, low_from=4),
            diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
