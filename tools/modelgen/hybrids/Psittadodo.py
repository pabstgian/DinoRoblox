"""Psittadodo = Psittacosaurus + Dodo (Stärke: zäher Schnabel, Krits gegen ihn schwächer). Bauplan Avian.

Konzept: Borsten-Papageidodo. Ein dicker, runder Dodo mit aufrechtem S-Hals, aber mit dem kurzen, hohen,
kastigen Psittacosaurus-Kopf: orangefarbener Papageienschnabel, Wangenhörnchen und kleines Nasenhorn. Über den
ganzen Rücken bis in den Schwanzbusch zieht sich ein Kamm aus langen Psittacosaurus-Borsten, die nach hinten
oben abstehen wie bei einem Stachelschwein.
Eltern-Merkmale:
  Psittacosaurus – kurzer hoher Ceratopsier-Kopf mit Papageienschnabel (Ober- + Hakenteil), Wangenhörnchen,
                   Nasenhöcker, lange Borsten auf Schwanz und Nacken, blattgrüne Farbe, orange Schnabelfarbe.
  Dodo           – runder birnenförmiger Rumpf mit Federsäumen, Brustlatz und gefiederten "Hosen", dicker
                   aufrechter S-Hals, Stummelflügel, gekräuselter heller Schwanzbusch, kurze kräftige Läufe.
Hybrid-Eigenheit: Borstenkamm vom Nacken bis über den Schwanzbusch (höchste Stelle über der Hüfte), Hornkopf auf
Vogelkörper. Unterschied zum Dodoraptor: aufrechter Hals, Kastenkopf mit Schnabel statt Zahnkopf, Borstenkamm,
grün statt grau.
Stärke "zäher Schnabel": dicker Hornschnabel + Borstenpanzer.
Palette: Blattgrün (Psittacosaurus) mit Dodo-grauen Flügeln und Federsäumen, oranger Schnabel und Läufe.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, mod

PSIT = mod("Psittacosaurus")
DODO = mod("Dodo")

PAL = palette(
    (0.52, 0.66, 0.36),            # g  Blattgrün (Psittacosaurus)
    light=(0.74, 0.82, 0.50),      # gl Hellgrün: Muskelflächen, helle Borsten
    dark=(0.42, 0.40, 0.44),       # gd Dodo-Grau: Flügel, Federsäume, Borsten
    darker=(0.17, 0.25, 0.14),     # gdd Dunkelgrün: Hornbasis, Wangenhörner, Schuppen
    belly=(0.95, 0.92, 0.78),      # b  Brustlatz, Schwanzbusch
    belly_dark="#d98a2b",          # bd Papageien-Orange: Schnabel, Läufe
    mouth=(0.84, 0.44, 0.44),
    eye=(0.90, 0.20, 0.15),
)


def bristle_crest(d):
    """Borstenkamm: lange dünne Borsten vom Nacken über den Rücken bis über den Schwanzbusch, über der Hüfte
    am längsten, alle nach hinten-oben gerichtet."""
    spots_ = (("neck", 0.2, 0.45), ("neck", 0.6, 0.5), ("body", 0.95, 0.62), ("body", 0.72, 0.85),
              ("body", 0.5, 1.0), ("body", 0.28, 1.05), ("body", 0.08, 0.95), ("tail", 0.6, 0.8))
    for i, (kind, u, ln) in enumerate(spots_):
        q = along(d, (kind,), u)
        base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.04)))
        ang = 58 if kind != "neck" else 40
        tip = vadd(base, R(180 - ang, (ln, 0, 0)))
        d.beam(f"bristle{i}", base, tip, 0.06, 0.06, "gd" if i % 2 == 0 else "gl", q["joint"])
        if kind == "body" and i % 2 == 0:
            for side, s in SIDES:
                tip2 = vadd(base, vadd(R(180 - ang + 8, (ln * 0.7, 0, 0)), (0, s * 0.28, 0)))
                d.beam(f"bristle{side}{i}", vadd(base, (0, s * 0.1, -0.02)), tip2, 0.05, 0.05, "gdd", q["joint"],
                       lod=LOD_DETAIL)


RECIPE = dict(
    id="Psittadodo", plan="Avian", base_scale=0.45,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.6, body_len=1.9, neck_len=1.1, hip_x=-0.7,
                        back_z=1.75, body_rise=0.25, body_curve=1.0, body_arch=0.15, body_w=1.6, body_h=1.6,
                        tail_base=0.55, tail_end=0.3, tail_lift=0.25, tail_bend=1.0, neck_angle=78, neck_bend=-28,
                        neck_w=0.78, neck_end=0.64),
        tail_joints=1, neck_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.72,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(ceratopsian_head, scale=0.82, snout=0.7, height=1.2, width=0.95, tilt=-10, jaw_open=12, beak_role="bd",
           cheek_horns=True, eye_size=1.1),
    limbs=[
        C(wings, style="feather", span=0.8, chord=0.6, sweep=45, dihedral=-38, wrist=0.5, claws=0, bone=0.12,
          feather_count=3, roles=dict(bone="gd", feather="gd", feather2="g", tip="gdd", covert="gl")),
        C(biped_legs, stride=(12, -8), scale=0.7, thick=1.1, thigh=0.9, shin=0.9, meta=0.8, foot="claw", toes=3,
          dew=True, foot_len=1.1),
    ],
    features=[
        C(horns, where="nose", length=0.14, base=0.1, segs=1, up=60, out=0, curve=0, collar=False, role="gdd",
          tip_role="w"),
    ],
    extras=[PSIT.parrot_beak, DODO.tail_tuft, DODO.body_feathers, bristle_crest, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
