"""Kosmoceros – Hybrid aus Kosmoceratops und Megaloceros (Stärke: Prunkkragen mit Geweih, Spezial lädt
schneller). Bauplan Ceratopsian.

Konzept: "Geweih-Krone". Ein hochbeiniger Riesenhirsch trägt einen violetten Ceratopsier-Kopf mit breitem
Prunkkragen. Aus den beiden Kragen-Ecken wachsen die riesigen Megaloceros-Schaufeln heraus, über die
Kragen-Oberkante biegen sich die Kosmoceratops-Haken nach vorn: Kragen und Geweih bilden zusammen eine einzige
riesige Krone, viel breiter als das Tier lang ist hoch.

Eltern-Merkmale:
- Kosmoceratops: Ceratopsier-Schädel mit Papageienschnabel, breiter Nackenschild mit nach vorn gebogenen Haken
  an der Oberkante, zur Seite und nach unten gebogene Brauenhörner, kleiner Nasenhöcker, Violett, türkise Augen.
- Megaloceros: gewaltiges Schaufelgeweih (gewölbte Schaufeln, Sprossen nach vorn, aussen und hinten), hoher
  Schulterbuckel mit dunklem Halskragen und Kehlmähne, lange dünne Beine mit Paarhufen, heller Spiegel am
  Hinterteil, kurzer Wedel, rehbrauner Körper.
Hybrid-Eigenheit: das Geweih wächst aus den Kragen-Ecken statt aus der Stirn (Kragen + Geweih = Krone),
violette Mähne und Halskragen verbinden den Hirschkörper mit dem Ceratopsier-Kopf.
Stärke: Prunk-Display – das Spezial lädt schneller.
Palette: Megaloceros-Rehbraun für den Körper, Kosmoceratops-Violett für Kragen, Mähne und Halskragen,
knochenbeiges Geweih, türkise Augen.
"""
from lib import *
from lib.core import mvec
from hybrids._q5_tools import autolod, diet, mod, LocalHead

MG = mod("Megaloceros")
KO = mod("Kosmoceratops")

PAL = palette(
    (0.56, 0.38, 0.22),            # g  Rehbraun (Megaloceros)
    light=(0.80, 0.62, 0.84),      # gl Lavendel: Kragen-Innenfeld, Flanken
    dark=(0.48, 0.26, 0.56),       # gd Violett (Kosmoceratops): Kragen, Halskragen, Mähne
    darker=(0.20, 0.12, 0.20),     # gdd Hufe, Hornbasis, Schnabel
    belly=(0.94, 0.88, 0.76),      # b  Bauch, Spiegel, Haken
    belly_dark=(0.82, 0.72, 0.54), # bd Geweih (Knochen-Beige)
    mouth=(0.80, 0.42, 0.46),
    eye=(0.35, 0.85, 0.95),
)

FRILL = dict(width=2.4, height=1.4, tilt=62, curve=8, rows=4)


def frill_hooks(d, n=6, length=0.55):
    """Kosmoceratops-Haken entlang der Kragen-Oberkante (gleiche Geometrie wie im Eltern-Rezept, eigene Masse)."""
    saved = dict(KO.FRILL)
    KO.FRILL.update(FRILL)
    try:
        KO.frill_hooks(d, n=n, length=length)
    finally:
        KO.FRILL.clear()
        KO.FRILL.update(saved)


def frill_antlers(d, scale=0.46, z_frac=0.5):
    """Megaloceros-Schaufelgeweih, dessen Wurzeln an den Kragen-Ecken sitzen. Ohne Augspross/Mittelspross
    (die würden durch den Kragen stechen) und ohne die Fransen-Zacken."""
    hk = d.head
    sc = hk.scale
    H, W = FRILL["height"] * sc, FRILL["width"] * sc
    org = hk.p(hk.local["skull_back"], stretch=False)
    fr = Frame(org, rot(hk.frame.r, pitch(90 - FRILL["tilt"])))
    P = fr.p((0.0, 0.0, z_frac * H))                  # Kragen-Mitte auf der Höhe der Geweih-Wurzeln
    lh = LocalHead(d, P, hk.frame.r, scale, hk.joint, spread=W * 0.46 - 0.2 * scale)
    lh.origin = vsub(P, mvec(hk.frame.r, (0.12 * scale, 0.0, 0.62 * scale)))
    n0 = len(d.parts)
    real = d.head
    d.head = lh
    try:
        MG.antlers(d)
    finally:
        d.head = real
    new = d.parts[n0:]
    d.parts[n0:] = [p for p in new if not p.name.startswith(("brow", "bez", "tfray", "palmin"))]


RECIPE = dict(
    id="Kosmoceros",
    plan="Ceratopsian",
    base_scale=0.78,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.5, body_len=2.7, neck_len=1.5, hip_x=-1.25,
                        back_z=2.75, body_rise=0.3, body_curve=1.2, body_arch=0.08, body_w=1.08, body_h=1.22,
                        tail_base=0.3, tail_end=0.16, tail_lift=-0.3, tail_bend=1.0, neck_angle=52, neck_bend=-12,
                        neck_w=0.76, neck_end=0.6),
        tail_joints=1, neck_joints=2, belly_from=2, hip_u=0.18, shoulder_u=0.84,
        stripes_on=(), scales_on=(),
    ),
    head=C(ceratopsian_head, scale=0.86, snout=0.95, tilt=-12, jaw_open=8, cheek_horns=False),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=0.62, thigh=1.15, shin=1.25, meta=1.55, hip_a=8, knee=-40, ankle=36,
                    foot="hoof", toes=2, toe_spread=0.8),
          front=dict(scale=1.0, thick=0.55, thigh=0.85, shin=1.5, meta=1.75, knee=8, ankle=-6, foot="hoof", toes=2,
                     toe_spread=0.8)),
    ],
    features=[
        C(horns, where="brow", length=0.7, base=0.14, segs=2, up=20, out=70, curve=-18, role="b", tip_role="w"),
        C(horns, where="nose", length=0.24, base=0.14, segs=1, up=66, out=0, curve=-8, collar=False),
        C(frill, rim=5, role="gd", inner_role="gl", rim_role="gdd", spot_role="g", **FRILL),
    ],
    extras=[frill_hooks, frill_antlers, MG.body_marks, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
