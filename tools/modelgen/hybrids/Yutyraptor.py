"""Yutyraptor = Yutyrannus + Velociraptor ("Schneesturm-Jäger"). Bauplan Raptor.

Konzept: grosser, geduckter, zottig gefiederter Jäger: dicke Federmähne wie ein Löwenkragen um den Hals, langes
abstehendes Federkleid an Rumpf und Schwanz, Federhosen bis zu den Zehen, grosse Federflügel-Arme, die wie ein
Mantel über die Beute gehoben sind (Federvorhang hängt von den erhobenen Armen). Leichter langer Tyrannen-Kopf mit Nasenkamm.

Eltern-Merkmale:
- Yutyrannus: tyrant_skull (lang und leicht) mit Nasenkamm (head_crest "ridge") und Federschopf, Federmähne
  entlang Hals und Rücken, Federfächer am Schwanzende.
- Velociraptor: Sichelkralle (Raptor-Beine, style="raptor"), Federflügel-Arme mit Schwungfedern (wingarm), Federkleid aus
  Schindelplatten, steifer Stabschwanz mit seitlicher Federfahne.
Hybrid-Eigenheit: Löwen-Halskrause (Federring rund um den Hals) + Federhosen bis über die Füsse (Schneeschuhe),
Mantel-Haltung: tief geduckt, Flügel-Arme erhoben, Kopf gesenkt.
Stärke "gefiedert, kältefest, schnell": dichtestes Federkleid der Gruppe, Raptor-Läuferbeine.
Palette: Silbergrau mit rostroten Federspitzen, eisblaues Auge.
"""
import math

from lib import *

PAL = palette(
    (0.70, 0.71, 0.74),            # g  Silbergrau
    light=(0.92, 0.92, 0.94),
    dark=(0.78, 0.36, 0.14),       # gd Rost: Federspitzen, Bänder, Kamm
    darker=(0.20, 0.18, 0.20),
    belly=(0.98, 0.96, 0.92),
    belly_dark=(0.82, 0.80, 0.76),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.42, 0.84, 1.0),
)


def ruff(d, n=10, length=1.15):
    """Löwen-Halskrause: Ring langer Federplatten um den Halsansatz, nach hinten-aussen abstehend."""
    q = along(d, "neck", 0.15)
    j = q["joint"]
    for i in range(n):
        phi = -150 + 300 * i / (n - 1)
        fr = Frame(q["pos"], rot(pitch(q["a"]), roll(-phi), pitch(38)))
        r0 = q["w"] * 0.4
        d.box(f"ruff{i}", (0.06, 0.34, length), (0, 0, r0 + length / 2), "gd" if i % 2 else "gl", j, frame=fr)


def mane_and_plume(d):
    """Yutyrannus-Mähne auf Rücken/Schwanz (Platten schräg nach hinten) + Federfächer am Schwanzende."""
    for kinds, n, L, u0, u1 in ((("body",), 3, 0.62, 0.15, 0.95), (("tail",), 3, 0.55, 0.5, 0.95)):
        for i in range(n):
            u = u0 + (u1 - u0) * i / max(1, n - 1)
            q = along(d, kinds, u)
            a = q["a"]
            top = vadd(q["pos"], R(a, (0, 0, q["h"] / 2 - 0.02)))
            end = vadd(top, vmul(R(a, (-0.75, 0, 0.62)), L))
            d.beam(f"mane{kinds[0][0]}{i}", top, end, 0.07, 0.34,
                   "gd" if i % 2 == 0 else "gl", q["joint"])
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    for k in range(5):
        t = (k - 2) / 2.0
        ang = math.radians(34 * t)
        end = vadd(tip, (-0.9 * math.cos(ang), 0.9 * math.sin(ang), 0.06 * (2 - abs(t) * 2)))
        d.beam(f"plume{k}", tip, end, 0.2, 0.05, "gd" if k % 2 == 0 else "gl", j)


def boots(d):
    """Federhosen: Federplatten an Schienbein und Mittelfuss bis über die Zehen (kältefest)."""
    for sd, s in SIDES:
        K, A, F = d.anchors[f"knee_{sd}"], d.anchors[f"ankle_{sd}"], d.anchors[f"footpt_{sd}"]
        for i, (p0, p1, jn, ln) in enumerate(((K, A, f"LegLower{sd}", 0.5), (A, F, f"Foot{sd}", 0.42))):
            for k in range(2):
                p = vadd(vlerp(p0, p1, 0.3 + 0.4 * k), (0.0, s * 0.12, 0))
                end = vadd(p, (-ln * 0.7, s * 0.16, -ln * 0.6))
                d.beam(f"boot{sd}{i}{k}", p, end, 0.05, 0.22, "gl" if (i + k) % 2 == 0 else "gd", jn,
                       lod=LOD_DETAIL if k == 1 else LOD_CORE)


RECIPE = dict(
    id="Yutyraptor", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=spine_preset("raptor", n_tail=6, n_neck=2, tail_len=4.0, body_len=2.0, body_w=1.0, body_h=1.06,
                       back_z=1.85, body_rise=0.05, tail_base=0.6, tail_end=0.14, tail_lift=0.05, tail_bend=1.0,
                       neck_len=0.95, neck_angle=30, neck_bend=-26, neck_w=0.62, neck_end=0.52,
                       stripes_on=(), scales_on=(), muscles_on=(), belly_on=("body", "neck")),
    head=C(tyrant_skull, scale=0.7, snout=1.28, width=0.82, height=0.86, tilt=-12, jaw_open=18, tooth_len=0.9,
           look=18, bosses=False),
    limbs=[
        C(arms, style="wingarm", length=1.4, thick=0.95, feathers=7, upper_a=28.0, lower_a=8.0, hand_a=-30.0,
          roles=dict(feather="gl", feather2="gd")),
        C(biped_legs, style="raptor", stride=(26, -4), scale=0.9, thick=1.1, knee=-60, ankle=74, foot="claw",
          toes=3),
    ],
    features=[
        C(head_crest, style="ridge", size=0.85, role="gd", edge_role="gdd"),
        C(feather_crest, n=4, length=0.55, width=0.12, role="gd", role2="gl", lift=55),
        C(feather_coat, regions=("body", "neck", "thigh", "tail"), n=3, n_neck=2, n_thigh=3, rows=(72.0,),
          ridge=False, length=0.5, width=0.42, lift=28.0, role="g", role2="gl"),
    ],
    extras=[ruff, mane_and_plume, boots],
)


def build():
    return assemble(RECIPE)
