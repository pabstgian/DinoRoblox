"""Suchomimus – "Krokodil-Nachahmer", der hochbeinige Spinosaurier. Unterschiede zu den Verwandten:
- KEIN Segel (Spinosaurus) und kein Höckerkamm: nur ein niedriger, langer gezackter Hautkamm, der flach über
  Hüfte und Schwanzwurzel läuft (wie ein Kamm, nicht hoch).
- hochgebaut und aufrecht: Rumpf steigt nach vorne an, langer schräger Hals, sehr lange schlanke Beine
  (Spinosaurus: kurze dicke Beine, waagrechter Fassrumpf; Baryonyx: geduckt, tief).
- sehr lange, schmale Schnauze, nach unten gebogen (Kopf geneigt + hängende Schnauzenspitze).
- lange Arme mit auffälliger Daumenkralle, schlanker langer Schwanz (hoch getragen), blaugrüne Querstreifen.
Bauplan BigTheropod."""
import math

from lib import *

PAL = palette(
    (0.84, 0.70, 0.40),            # g  Wüstensand-Gold
    light=(0.95, 0.85, 0.58),
    dark=(0.30, 0.52, 0.60),       # gd Blaugrün: Streifen + Kamm
    darker=(0.17, 0.27, 0.33),
    belly=(0.97, 0.93, 0.80),
    mouth=(0.84, 0.44, 0.44),
    eye=(0.90, 0.35, 0.12),
)


def thumb_claws(d):
    """Auffällige, nach vorne-unten gebogene Daumenkralle (2 Teile: Basis + Spitze)."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        mid = vadd(h, (0.2, s * 0.06, -0.12))
        d.beam(f"thumbb{side}", h, mid, 0.1, 0.11, "w", f"ArmLower{side}")
        d.spike(f"thumb{side}", 0.1, 0.42, mid, (0.35, s * 0.1, -0.95), "w", f"ArmLower{side}")


def hooked_snout(d):
    """Nach unten gebogene Schnauzenspitze: hängender Haken oben + passendes Kinn am Unterkiefer."""
    hk = d.head
    hk.box("hook", (0.3, 0.5, 0.3), (1.98, 0, 0.06), "gd", rot_=pitch(-28))
    hk.box("hooktip", (0.14, 0.36, 0.2), (2.1, 0, -0.1), "g", rot_=pitch(-40))
    hk.box("chin", (0.22, 0.48, 0.14), (1.74, 0, -0.2), "g", jaw=True)


def low_crest(d):
    """Niedriger, langer Hautkamm über Hüfte und Schwanzwurzel: flache Leiste + kleine Zacken."""
    n = 9
    u0, u1 = 0.38, 0.8          # entlang ("tail", "body"): Schwanzwurzel .. vordere Hüfte
    segs = [sg for sg in d.spine.segs if sg.kind in ("tail", "body")]
    L = sum(sg.len for sg in segs) * (u1 - u0) / n
    for i in range(n):
        t = (i + 0.5) / n
        q = along(d, ("tail", "body"), u0 + (u1 - u0) * t)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.05)))
        fr = Frame(top, pitch(q["a"]))
        H = 0.16 + 0.12 * math.sin(math.pi * t)
        d.box(f"crest{i}", (L * 1.04, 0.07, H), (0, 0, H / 2), "gd", q["joint"], frame=fr)
        d.pyramid(f"cresttip{i}", (L * 0.7, 0.06, 0.16), (L * 0.1, 0, H + 0.07), "gdd", q["joint"], frame=fr,
                  rot=pitch(-12))


RECIPE = dict(
    id="Suchomimus",
    plan="BigTheropod",
    # Grösse: 1.1 = etwas grösser als der Rex, aber schlank. Nur hier ändern.
    base_scale=1.1,
    palette=PAL,
    spine=dict(
        # aufrecht: Rumpf steigt nach vorne an, Hals schräg nach oben, Kopf nach unten geneigt
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.6, body_len=2.2, neck_len=1.3, hip_x=-1.0,
                        back_z=2.8, body_rise=0.7, body_curve=1.3, body_w=0.82, body_h=0.92, tail_base=0.56,
                        tail_end=0.09, tail_lift=0.35, tail_bend=1.6, neck_angle=46, neck_bend=-16, neck_w=0.56,
                        neck_end=0.44),
        tail_joints=3, belly_from=2, hip_u=0.22, shoulder_u=0.88, scales_on=(),
    ),
    head=C(theropod_head, scale=0.84, snout=2.1, width=0.48, height=0.68, jaw_open=12, tilt=-26, teeth=True,
           brow_horns=False, bumps=0, nose_ridge=False, tooth_len=0.8),
    limbs=[
        C(arms, style="long", length=1.2, thick=1.0, claws=2, claw_len=1.0, upper_a=-62, lower_a=10, hand_a=-40),
        C(biped_legs, stride=(24, -14), foot="claw", toes=3, dew=True, thick=0.78, scale=1.2, thigh=1.08,
          shin=1.25, meta=1.3),
    ],
    features=[],
    extras=[thumb_claws, hooked_snout, low_crest],
)


def build():
    return assemble(RECIPE)
