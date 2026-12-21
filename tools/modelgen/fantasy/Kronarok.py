"""Kronarok – der Kronen-Tyrann. Secret-Belohnung für die Bestenlisten (nirgends sonst erhältlich).

Konzept: ein massiger Tyrannosaurier-Körper (Archetyp "tyrant": tiefer Schädel, Fass-Rumpf, Säulenbeine), der
eine Krone trägt: fünf nach hinten geschwungene Obsidian-Hörner auf dem Hinterkopf mit glühenden Goldspitzen.
Vom Nacken bis zur Schwanzspitze läuft ein Kamm aus Obsidian-Zacken mit leuchtendem Gold-Sockel, an der Schulter
sitzen Panzerdornen, und der Schwanz endet in einer Klinge ("Kronenklinge"). Goldene Neon-Adern an den Flanken.
Statt Rex-Ärmchen kräftige Kampfarme (lang, dick) mit eigener Hand (drei Finger + Daumen, kleine Krallen), goldener Neon-
Armschiene und Ellbogen-Dorn.

Stil wie alle Dinos: nur Quader/Keile/Pyramiden, 11 Farbrollen, Neon nur als Akzent (Rolle am = Augen, Kronen-
spitzen, Kamm-Sockel, Adern, Klingenkante). Bauplan BigTheropod -> Rex-Animationen.
Palette: Königsviolett mit Obsidian-Schwarz, Elfenbein-Bauch und Neon-Gold.
"""
from lib import *

PAL = palette(
    (0.36, 0.24, 0.54),            # g   Königsviolett
    light=(0.50, 0.38, 0.68),      # gl  Muskelflächen
    dark=(0.20, 0.13, 0.33),       # gd  Streifen, Brauen
    darker=(0.07, 0.05, 0.11),     # gdd Obsidian: Hörner, Kamm, Klinge
    belly=(0.93, 0.85, 0.66),      # b   Elfenbein
    belly_dark=(0.76, 0.64, 0.45),
    mouth=(0.80, 0.28, 0.42),
    eye=(1.0, 0.76, 0.16),         # am  Neon-Gold (Augen + alle Leuchtteile)
)


def crown(d):
    """Krone: fünf Hörner auf dem Hinterkopf, nach hinten-oben gefächert (Mitte am höchsten)."""
    # Jedes Horn steigt auf und biegt sich nach hinten; Mitte am höchsten, aussen kürzer und weiter gefächert.
    # Goldene Ringe am Ansatz bilden den Kronreif.
    hk = d.head
    sc = hk.scale
    for name, lp, ld, ln, base, curve in (
            ("crownM", (-0.02, 0.0, 0.84), (-0.25, 0.0, 1.0), 1.2, 0.2, -24),
            ("crownI", (0.12, 0.25, 0.84), (-0.22, 0.42, 1.0), 1.0, 0.18, -24),
            ("crownO", (0.32, 0.45, 0.8), (-0.12, 0.95, 0.85), 0.75, 0.16, -20)):
        for sd, s in (SIDES if lp[1] else (("", 1),)):
            start = hk.p((lp[0], s * lp[1], lp[2]), stretch=False)
            dw = hk.dir((ld[0], s * ld[1], ld[2]))
            curved_horn(d, f"{name}{sd}", start, dw, ln * sc, base * sc, segs=2, curve=curve,
                        bend_axis=hk.dir((0, 1, 0)), role="gdd", tip_role="am", collar_role="am", j=hk.joint)


def ridge(d):
    """Kamm aus Obsidian-Zacken mit Neon-Sockel vom Nacken bis zur Schwanzspitze."""
    n = 10
    for i in range(n):
        t = i / (n - 1)
        u = 0.08 + 0.86 * t
        q = along(d, ("tail", "body", "neck"), u)
        H = 0.82 * max(0.28, 1 - ((t - 0.64) / 0.64) ** 2)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.03)))
        fr = Frame(top, pitch(q["a"]))
        lod = LOD_DETAIL if (t < 0.2 or i % 2 == 1) else LOD_CORE
        d.box(f"ridgec{i}", (0.36 * H, 0.17, 0.09), (0, 0, 0.03), "am", q["joint"], frame=fr, lod=lod)
        d.add(f"ridge{i}", "pyramid", (0.3 * H, 0.13, H), fr.p((-0.08 * H, 0, 0.5 * H)), rot(fr.r, pitch(20)),
              "gdd", q["joint"])


def shoulder_armor(d):
    shoulder_spikes(d, n=1, u=0.8, length=0.95, base=0.2, out=70, back=45, up=18, role="gdd", body_role="gdd",
                    collar_role="gd", segs=1)


def veins(d):
    """Goldene Neon-Adern: schräge Streifen an den Flanken."""
    for side, s in SIDES:
        for k, (kind, u, ln, tilt) in enumerate((("body", 0.62, 1.05, 24), ("body", 0.3, 0.9, 30))):
            q = along(d, kind, u)
            fr = Frame(q["pos"], rot(pitch(q["a"]), pitch(tilt)))
            d.box(f"vein{side}{k}", (ln, 0.03, 0.07), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.05), "am",
                  q["joint"], frame=fr)


def tail_blade(d):
    """Kronenklinge an der Schwanzspitze: flache Raute (zwei Keile) mit Neon-Kante."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    q = along(d, "tail", 0.0)
    fr = Frame(vadd(tip, R(q["a"], (-0.3, 0, 0))), pitch(q["a"]))
    d.box("bladeU", (0.85, 0.08, 0.48), (0, 0, 0.23), "gdd", j, frame=fr, shape="wedge", rot=WEDGE_BACK)
    d.box("bladeD", (0.85, 0.08, 0.48), (0, 0, -0.23), "gdd", j, frame=fr, shape="wedge", rot=WEDGE_UNDER_FWD)
    d.box("bladeE", (0.95, 0.1, 0.06), (-0.04, 0, 0), "am", j, frame=fr)


def war_arms(d):
    """Kronen-Armschienen: goldener Neon-Reif am Unterarm + Obsidian-Dorn am Ellbogen nach hinten."""
    for side, s in SIDES:
        E, W = d.anchors[f"elbow_{side}"], d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        d.beam(f"bracer{side}", vlerp(E, W, 0.5), vlerp(E, W, 0.72), 0.48, 0.48, "am", j)
        curved_horn(d, f"elbspk{side}", vadd(E, (-0.04, s * 0.06, 0.02)), (-0.7, s * 0.45, 0.5), 0.75, 0.17,
                    segs=1, curve=0, role="gdd", tip_role="gdd", j=j, collar=False)


HAND_ANGLE = 0 - 28            # = lower_a + hand_a der Arme (Handfläche leicht nach unten geneigt)


def royal_hands(d):
    """Eigene Hand statt der Bibliotheks-Hand: Handfläche, drei gefächerte Finger und ein Daumen innen, jeder mit
    kleiner Obsidian-Kralle, die nach vorne-unten gebogen ist (greifend, nie nach oben)."""
    drop = ("hand", "fing", "fin", "thumbc", "elbow")
    d.parts[:] = [p for p in d.parts
                  if not (p.joint.startswith("ArmLower") and p.name.startswith(drop))]
    for side, s in SIDES:
        j = f"ArmLower{side}"
        hf = Frame(d.anchors[f"hand_{side}"], pitch(HAND_ANGLE))
        d.box(f"palm{side}", (0.3, 0.36, 0.2), (0.1, 0, 0), "g", j, frame=hf)
        digits = (("I", 0.17, -s * 0.2, 0.02, -s * 38, 0.15, 0.08),   # Daumen: innen, kurz, nach innen gedreht
                  ("A", 0.24, s * 0.12, 0.0, s * 14, 0.17, 0.085),
                  ("B", 0.27, 0.0, 0.0, 0, 0.18, 0.09),
                  ("C", 0.24, -s * 0.12, 0.0, -s * 14, 0.17, 0.085))
        for k, (nm, fl, dy, dz, spread, cl, w) in enumerate(digits):
            base = hf.p((0.22 if nm != "I" else 0.08, dy, dz))
            ff = Frame(base, rot(hf.r, yaw(spread), pitch(-22)))
            d.box(f"digit{nm}{side}", (fl, w, w * 1.05), (fl / 2, 0, 0), "gd", j, frame=ff)
            tip = ff.p((fl, 0, -0.01))
            d.add(f"hclaw{nm}{side}", "pyramid", (w * 0.8, w * 0.7, cl), ff.p((fl + cl * 0.38, 0, -cl * 0.22)),
                  rot(ff.r, pitch(-50), rot_to_dir((1, 0, 0))), "gdd", j)


def glow(d):
    """Alle Teile der Rolle am leuchten (Neon) – bleibt bei Varianten Neon."""
    for p in d.parts:
        if p.role == "am":
            p.material = "Neon"


RECIPE = dict(
    id="Kronarok",
    plan="BigTheropod",
    base_scale=1.12,           # etwas grösser als der Rex (Secret-Skalierung kommt im Spiel dazu)
    palette=PAL,
    spine=spine_preset("tyrant", tail_len=4.4, scales_on=(), stripes_on=("body",)),
    head=C(tyrant_skull, scale=1.08, jaw_open=26, tooth_len=1.15, look=30),
    limbs=[
        C(arms, style="thumbclaw", length=1.55, thick=1.75, claw_len=0.55, upper_a=-32, lower_a=0, hand_a=-28,
          spread=0.8,
          roles=dict(main="g", dark="gd", nail="gdd")),   # kleine dunkle Krallen (Wunsch: nichts Weisses)
        C(biped_legs, style="pillar", stride=(22, -12), foot="claw", toes=3, dew=True, foot_len=1.1, scale=1.12),
    ],
    features=[C(crown), C(ridge), C(shoulder_armor)],
    extras=[veins, tail_blade, war_arms, royal_hands, glow],
)


def build():
    return assemble(RECIPE)
