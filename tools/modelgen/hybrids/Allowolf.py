"""Allowolf – Hybrid aus Allosaurus und Direwolf (Mythisch, Stärke: Rudeljäger, greift immer zuerst an).
Bauplan Ceratopsian (Säuger-Vierbeiner wie der Direwolf).

Konzept: "Saurier-Wolf". Ein langbeiniger Schreckenswolf im Lauf, mit dickem Fell, Halskrause, dunklem Sattel
und buschigem Hängeschwanz – aber vorne sitzt der lange, keilförmige Allosaurus-Schädel mit den dreieckigen
Augenhörnern, Knubbelleisten über der Schnauze und einer Reihe Klingenzähne. Hinter den Hörnern stehen noch die
spitzen Wolfsohren, über den Rücken laufen die Allosaurus-Querstreifen mit Goldsaum.

Eltern-Merkmale:
- Allosaurus: carcharo-Schädel (lang, niedrig, Oberseite ein langer Keil), grosse dreieckige Augenhörner,
  zwei knubbelige Leisten über die Schnauze, Klingenzähne, rot-orange mit Gold, dunkle Querstreifen mit
  goldenem Saum.
- Direwolf: Wolfskörper mit langem waagrechtem Rücken, tiefer Brust und dunklem Sattel, lange schlanke
  Läuferbeine mit Pfoten, dicke Halskrause, buschiger Hängeschwanz mit dunkler Spitze, spitze Stehohren.
Hybrid-Eigenheit: Fellkörper mit Saurierkopf (Hörner + Ohren zugleich), Saurier-Streifen im Wolfsfell.
Stärke: Rudeljäger (greift immer zuerst an) – schlanker Läufer in Sprungstellung.
Palette: rostrotes Wolfsfell (Allosaurus-Orange trifft Wolfsgrau), goldene Halskrause und Streifensaum,
dunkler Sattel, cremeweisser Bauch, gelbe Augen.
"""
from lib import *
from hybrids._q3_tools import mod, autolod, budget

ALLO = mod("Allosaurus")
WOLF = mod("Direwolf")


def wolf_ears(d):
    """Spitze Wolfs-Stehohren hinter den Augenhörnern (am Hinterkopf)."""
    hk = d.head
    for side, s in SIDES:
        hk.pyramid(f"ear{side}", (0.3, 0.16, 0.5), (-0.1, 0.27 * s, 0.9), "g", rot_=roll(-16 * s), stretch=False)
        hk.box(f"earin{side}", (0.03, 0.09, 0.2), (0.06, 0.27 * s, 0.8), "p", stretch=False, lod=LOD_DETAIL)
        hk.pyramid(f"eartip{side}", (0.14, 0.09, 0.16), (-0.1, 0.3 * s, 1.1), "gdd", rot_=roll(-16 * s),
                   stretch=False)
        hk.box(f"cruff{side}", (0.4, 0.12, 0.44), (-0.02, 0.37 * s, 0.28), "gl", stretch=False)


def allo_stripes(d):
    """Allosaurus-Querstreifen (dunkel mit Goldsaum) quer über den Wolfsrücken."""
    for k, u in enumerate((0.12, 0.38, 0.62)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"bstripe{k}", (0.12, q["w"] + 0.06, q["h"] * 0.5), (0, 0, q["h"] * 0.26), "gd", q["joint"], frame=fr)
        d.box(f"bstripeg{k}", (0.05, q["w"] + 0.065, q["h"] * 0.4), (0.1, 0, q["h"] * 0.3), "gl", q["joint"],
              frame=fr, lod=LOD_DETAIL)


PAL = palette(
    (0.70, 0.42, 0.26),            # g  Rostrot-Fell (Allosaurus-Orange + Wolfsgrau)
    light=(0.96, 0.74, 0.38),      # gl Gold: Halskrause, Streifensaum, Hornspitzen
    dark=(0.32, 0.18, 0.14),       # gd dunkler Sattel, Streifen, Hörner
    darker=(0.15, 0.09, 0.08),     # gdd Ohr- und Schwanzspitze, Augenwülste
    belly=(0.95, 0.89, 0.76),      # b  cremeweiss
    belly_dark=(0.76, 0.66, 0.54),
    mouth=(0.80, 0.32, 0.38),
    eye=(1.0, 0.82, 0.14),
)

RECIPE = dict(
    id="Allowolf",
    plan="Ceratopsian",
    base_scale=0.82,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=1.75, body_len=2.7, neck_len=0.95, hip_x=-1.2,
                        back_z=3.0, body_rise=0.14, body_curve=1.0, body_arch=0.06, body_w=0.9, body_h=1.0,
                        tail_base=0.28, tail_end=0.36, tail_lift=-1.0, tail_bend=0.8, neck_angle=40,
                        neck_bend=-14, neck_w=0.74, neck_end=0.62),
        tail_joints=3, belly_from=4, hip_u=0.16, shoulder_u=0.84,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(carcharo_skull, scale=0.7, snout=0.95, height=1.05, width=1.0, tilt=-6, jaw_open=24, chin=False),
    limbs=[
        C(quad_legs, stride=14,
          hind=dict(scale=1.18, thick=0.74, thigh=1.0, shin=1.1, meta=1.0, hip_a=22, knee=-62, ankle=50, foot="claw",
                    toes=4, toe_spread=1.0, foot_len=0.85),
          front=dict(scale=1.2, thick=0.78, thigh=0.95, shin=1.1, meta=0.55, hip_a=-10, knee=12, ankle=10,
                     foot="claw", toes=4, foot_len=0.85)),
    ],
    features=[
        C(horns, where="brow", length=0.5, base=0.2, segs=1, up=72, out=6, curve=0, role="gd", tip_role="gl",
          collar_role="gdd"),
    ],
    extras=[WOLF.leg_shape(hind=dict(thighU=(0.8, 0.9, 1.0), thighD=(0.8, 0.85, 1.0)),
                           front=dict(thighU=(0.7, 0.9, 1.0), thighD=(0.8, 0.9, 1.0))),
            WOLF.mane, WOLF.saddle, WOLF.bushy_tail, ALLO.snout_ridges, wolf_ears, allo_stripes,
            budget(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
