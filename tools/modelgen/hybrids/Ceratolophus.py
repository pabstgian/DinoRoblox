"""Ceratolophus = Ceratosaurus + Cryolophosaurus (Stärke: Hornkamm, ignoriert einen Teil der Verteidigung).
Bauplan Raptor.

Konzept: "Eiskronen-Jäger". Ein Ceratosaurus-Körper mit hohem Ruderschwanz und Osteodermreihe, aber mit dem
steilen dicken Hals des Cryolophosaurus, der den Kopf hoch trägt. Auf dem kurzen hohen Kopf sitzen beide
Kopfzierden: vorne die Nasenhorn-Klinge des Ceratosaurus, über den Augen der quer stehende gewellte Fächerkamm
des Cryolophosaurus, und dazwischen verbindet eine Reihe Eiskristall-Zacken Horn und Kamm zu einem einzigen
"Hornkamm". Die Rückenschuppen sind als Eiskristalle gefärbt.
Eltern-Merkmale:
- Ceratosaurus: abeli_skull mit hoher Nasenhorn-Klinge (rote Vorderkante) und kleinen Tränenbein-Hörnern,
  riesige Säbelzähne im weit offenen Maul, abeli-Rumpf mit hohem Krokodil-Ruderschwanz, durchgehende Reihe
  spitzer Knochenschuppen von Nacken bis Schwanz, Greifarme (grasp3), Läuferbeine, blutrote Querstreifen.
- Cryolophosaurus: quer stehender, gewellter Fächerkamm über den Augen mit Zacken, Sockel-Wulst und Hörnchen an
  beiden Enden, kurzer, dicker, steil aufgerichteter Hals, hoch getragener Schwanz, Tiefblau mit hellblauem Bauch.
Hybrid-Eigenheit: Hornkamm aus Nasenhorn + Kristallgrat + Querfächer (Silhouette: Sägelinie von der Nase bis
hinter die Augen, von vorne ein breiter Fächer), eisige Farben mit Kristall-Rückenreihe.
Stärke "Hornkamm, ignoriert einen Teil der Verteidigung": Kopfstoss mit dem Hornkamm.
Palette: Eisblau (Tiefblau des Cryolophosaurus aufgehellt), eisweisse Kristalle und Kamm, blutrote Streifen und
Hornkante (Ceratosaurus), dunkles Nachtblau, eisblaue leuchtende Augen.
"""
from lib import *
from hybrids._q1_tools import autolod, bands, diet

PAL = palette(
    (0.46, 0.63, 0.84),            # g  Eisblau
    light=(0.86, 0.95, 1.0),       # gl Eisweiss: Kamm, Kristalle, Horn
    dark=(0.80, 0.16, 0.14),       # gd Blutrot: Streifen, Hornkante, Zacken (Ceratosaurus)
    darker=(0.08, 0.12, 0.27),     # gdd Nachtblau
    belly=(0.88, 0.94, 0.99),
    belly_dark=(0.66, 0.78, 0.90),
    mouth=(0.80, 0.30, 0.36),
    eye=(0.50, 0.95, 1.0),         # eisblau leuchtende Augen
    teeth=(1.0, 0.98, 0.92),
)

CS = 2.4    # Grösse des Fächerkamms
HL = 2.5    # Länge der Nasenhorn-Klinge


def fan_crest(d):
    """Cryolophosaurus-Querkamm auf dem Ceratosaurus-Schädel: Sockel-Wulst, 5 gewellte Kammscheiben (leicht nach
    vorne geneigt), rote Zacken, gefurchte Rückseite und Hörnchen an beiden Enden."""
    hk = d.head
    z0 = 0.8
    hk.box("fanbase", (0.34, 0.74, 0.12), (0.38, 0, z0 + 0.02), "gdd", stretch=False)
    for k, h in enumerate((0.22, 0.32, 0.36, 0.32, 0.22)):
        y = -0.28 + 0.14 * k
        hk.box(f"fan{k}", (0.12, 0.13, h * CS), (0.4, y, z0 + h * CS / 2), "gl", rot_=pitch(-12), stretch=False)
    for k, y in enumerate((-0.14, 0.0, 0.14)):
        hk.box(f"fanz{k}", (0.11, 0.11, 0.13 * CS), (0.37, y, z0 + (0.32, 0.36, 0.32)[k] * CS + 0.06 * CS), "gd",
               shape="pyramid", uniform=True, stretch=False, lod=LOD_CORE if k == 1 else LOD_DETAIL)
    for k, (y, h) in enumerate(((-0.14, 0.42), (0.0, 0.5), (0.14, 0.42))):
        hk.box(f"fanback{k}", (0.12, 0.12, h * CS * 0.6), (0.26, y, z0 + h * CS * 0.3), "gl", rot_=pitch(-12),
               stretch=False, lod=LOD_CORE if k == 1 else LOD_DETAIL)
    for side, s in SIDES:
        start = hk.p((0.4, s * 0.36, z0 + 0.06), stretch=False)
        d.spike(f"fanhorn{side}", 0.09 * hk.scale, 0.3 * hk.scale, start, hk.dir((0.15, s * 0.6, 0.8)), "gl",
                hk.joint)


def horn_edge(d):
    """Ceratosaurus: blutrote Vorderkante auf der (eisweissen) Nasenhorn-Klinge, rote Brauen-Akzente."""
    hk = d.head
    hk.box("nhedge", (0.05, 0.1, 0.24 * HL), (1.11, 0, 0.67 + 0.12 * HL), "gd")
    for side, s in SIDES:
        hk.box(f"browr{side}", (0.3, 0.05, 0.06), (0.45, 0.42 * s, 0.68), "gd", stretch=False, lod=LOD_DETAIL)


def crystal_ridge(d):
    """Hybrid: Kristallgrat zwischen Nasenhorn und Fächerkamm (eisweisse Zacken mit roten Spitzen)."""
    hk = d.head
    for k, (x, h) in enumerate(((0.56, 0.38), (0.7, 0.48), (0.84, 0.4))):
        hk.pyramid(f"icer{k}", (0.16, 0.12, h), (x, 0, 0.76 + h / 2), "gl" if k % 2 == 0 else "gd",
                   rot_=pitch(-10))


RECIPE = dict(
    id="Ceratolophus", plan="Raptor",
    base_scale=1.02,
    palette=PAL,
    # Ceratosaurus-Rumpf (Ruderschwanz) mit dem steilen dicken Cryolophosaurus-Hals und höherem Schwanz
    spine=spine_preset("abeli", back_z=2.05, body_len=2.2, body_w=0.94, body_h=1.12, body_rise=0.3,
                       n_neck=2, neck_len=0.95, neck_angle=62, neck_bend=-26, neck_w=0.66, neck_end=0.54,
                       tail_len=4.0, tail_base=0.8, tail_end=0.14, tail_lift=0.6, tail_bend=1.2, tail_flat=1.6,
                       stripes_on=(), roles=dict(top="gdd")),
    head=C(abeli_skull, scale=0.98, snout=1.25, height=1.0, width=0.9, tilt=-6, jaw_open=26, tooth_len=1.55,
           horns="nose", horn_len=HL, horn_role="gl"),
    limbs=[
        C(arms, style="grasp3", length=0.7, thick=1.0, claw_len=0.95, roles=dict(dark="gdd")),
        C(biped_legs, style="runner", stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.1, scale=0.98,
          roles=dict(dark="gdd")),
    ],
    features=[
        # Ceratosaurus-Osteodermreihe als Eiskristalle (eisweiss mit roter Basis)
        C(back_plates, n=11, kinds=("tail", "body", "neck"), u_from=0.14, u_to=0.95, height=0.42, alternate=False,
          shape="spike", role="gl", tip_role="gd", peak=0.62, min_h=0.5),
    ],
    extras=[horn_edge, fan_crest, crystal_ridge,
            bands("rstripe", (("body", 0.7), ("body", 0.38), ("body", 0.06), ("tail", 0.8), ("tail", 0.6),
                              ("tail", 0.4)), role="gd", thick=0.12, h=0.62, z=0.12, low_from=5),
            diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
