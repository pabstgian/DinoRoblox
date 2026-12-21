"""Yanglong = Yangchuanosaurus + Guanlong (Stärke: Kombo-Muster leichter zu treffen). Bauplan Raptor.

Konzept: Kronen-Tiger. Der schwere goldgelbe Yangchuanosaurus-Körper mit Schulterbuckel und Tigerstreifen trägt
auf dem kurzen hohen Schädel einen riesigen, hauchdünnen Guanlong-Hohlkamm, der höher ist als der Kopf selbst.
In der Seitenansicht entstehen zwei Spitzen hintereinander: die Kamm-Krone und der Schulterbuckel.
Eltern-Merkmale:
  Yangchuanosaurus – carcharo-Schädel (kurz, hoch, Klingenzähne) mit Nasenhorn und Knubbelleiste, hoher
                     Schulterbuckel mit Knubbeln über einem Rückenfirst, langer schwerer Schwanz, dicke
                     Läuferbeine, schwarze Tiger-Querbänder auf Goldgelb.
  Guanlong         – hoher dünner Helmkamm von der Nase bis hinter den Schädel mit dunklen Kammfenstern und
                     Dorn nach hinten, korallenrote Federmähne, lange Greifarme mit 3 Fingern und Unterarmfedern,
                     Federfahne am Schwanz.
Hybrid-Eigenheit: Hohlkamm in Übergrösse, der die Tigerstreifen weiterführt (schwarze Bänder quer über den
korallenroten Kamm) – Kamm + Buckel als Doppelspitze. Stärke "Kombo-Muster leichter": der Kamm dient als
Signal (Takt-Anzeiger) beim Kombo-Angriff.
Palette: Goldgelb (Yangchuano) mit schwarzen Tigerstreifen, Korallenrot (Guanlong) für Kamm, Mähne und Federn.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, mod

YANG = mod("Yangchuanosaurus")
GUAN = mod("Guanlong")

PAL = palette(
    (0.90, 0.62, 0.18),            # g  Goldgelb (Yangchuanosaurus)
    light=(0.96, 0.50, 0.44),      # gl Korallenrot (Guanlong): Kamm, Mähne, Federn, Muskelflächen
    dark=(0.13, 0.10, 0.08),       # gd schwarze Tigerstreifen
    darker=(0.36, 0.09, 0.14),     # gdd Dunkelrot: Kammkante, Kammfenster, Knubbel
    belly=(0.99, 0.93, 0.80),
    mouth=(0.84, 0.36, 0.40),
    eye=(0.98, 0.88, 0.20),
)


def hollow_crest(d, h=1.35, x_from=0.0, x_to=1.95, n=6):
    """Guanlong-Hohlkamm auf dem Yangchuano-Schädel: dünne Kammplatte von der Nase bis hinter den Schädel,
    hinten (über den Augen) am höchsten, mit Kammfenstern, schwarzen Tigerbändern quer darüber, Randleiste und
    Dorn nach hinten."""
    hk = d.head
    x0, x1 = hk.X(-0.15), hk.X(2.15)

    def base_z(x):                       # Oberkante des Keil-Schädels (carcharo_skull "topw")
        return 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)

    def prof(t):                         # Kammhöhe über dem Schädel (t=0 hinten ... 1 vorne)
        return h * (0.72 + 0.5 * t if t < 0.35 else max(0.12, 0.895 - 1.15 * (t - 0.35)))

    w = (x_to - x_from) / n
    tops = []
    for i in range(n):
        x = x_from + w * (i + 0.5)
        t = (x - x_from) / (x_to - x_from)
        bz = base_z(x) - 0.06
        H = prof(t) + 0.06
        hk.box(f"hcrest{i}", (w + 0.02, 0.06, H), (x, 0, bz + H / 2), "gl")
        tops.append((x, bz + H))
        if i in (1, 3):
            hk.box(f"hcwin{i}", (w * 0.6, 0.075, H * 0.4), (x, 0, bz + H * 0.52), "gdd")
        if i in (0, 2, 4):
            hk.box(f"hcband{i}", (w * 0.28, 0.08, H * 0.92), (x + w * 0.5, 0, bz + H * 0.5), "gd")
    edge = [(x_from - 0.02, tops[0][1] - 0.04)] + tops[1::2] + [(x_to + 0.04, base_z(x_to) + 0.1)]
    for i, ((xa, za), (xb, zb)) in enumerate(zip(edge, edge[1:])):
        d.beam(f"hcrim{i}", hk.p((xa, 0, za)), hk.p((xb, 0, zb)), 0.09 * hk.scale, 0.08 * hk.scale, "gdd",
               hk.joint, up=hk.dir((0, 0, 1)), extend=0.04)
    xb, zb = tops[0]
    start = hk.p((xb - w * 0.3, 0, zb - 0.05))
    d.spike("hcspur", (0.14 * hk.scale, 0.05 * hk.scale), 0.55 * hk.scale, start, hk.dir((-0.9, 0, 0.3)), "gl",
            hk.joint)
    hk.set_anchor("crest_top", (tops[1][0], 0, tops[1][1]))


RECIPE = dict(
    id="Yanglong", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=spine_preset("carcharo", n_neck=1, neck_len=0.75, neck_angle=20, neck_w=0.86, neck_end=0.74,
                       back_z=2.15, body_len=2.4, body_w=1.1, body_h=1.2, body_rise=0.05, n_tail=6,
                       tail_len=5.2, tail_base=0.94, tail_end=0.14, tail_lift=-0.05, tail_bend=0.9, tail_flat=1.2,
                       profile=("keel", "hump"), hump_at="shoulder", hump_h=0.85, hump_len=0.55, stripes_on=()),
    head=C(carcharo_skull, scale=0.95, snout=0.9, height=1.12, width=1.0, tilt=-6, jaw_open=20, tooth_len=1.1),
    limbs=[
        C(arms, style="grasp3", length=1.15, thick=1.05, claw_len=1.25),
        C(biped_legs, style="runner", stride=(22, -14), foot="claw", toes=3, dew=True, thick=1.4, scale=1.0),
    ],
    features=[
        C(horns, where="nose", length=0.2, base=0.15, segs=1, up=80, out=0, curve=0, role="gd", tip_role="w",
          collar_role="gdd"),
        C(feather_coat, regions=("neck",), n_neck=2, rows=(60.0,), length=0.42, width=0.42, lift=24.0,
          role="gl", role2="gdd"),
        C(feathers, region="arms", n=3, length=0.42, width=0.16, role="gl", role2="gd"),
    ],
    extras=[hollow_crest, YANG.nasal_knobs, YANG.tiger_bands, YANG.hump_knobs, GUAN.tail_tuft, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
