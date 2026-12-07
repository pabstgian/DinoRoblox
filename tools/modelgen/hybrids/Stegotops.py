"""Stegotops – Stegosaurus + Triceratops: aufgebäumter Halb-Zweibeiner.

Konzept: Der Rumpf steht steil schräg (ca. 40°) auf zwei dicken Säulenbeinen, der Schwanz hängt als Stütze bis fast
zum Boden, die kurzen Vorderbeine mit Hufen hängen vorne in der Luft. Oben sitzt ein grosser Ceratopsier-Kopf.
Eltern-Merkmale:
  Stegosaurus  – Doppelreihe grosser Rückenplatten (stehen am schrägen Rücken wie ein Fächer), Thagomizer
                 (4 Schwanzstacheln), Säulenfüsse.
  Triceratops  – Papageienschnabel-Kopf mit zwei langen Stirnhörnern, Nasenhorn und Nackenschild mit Randzacken.
Hybrid-Eigenheit: aufrechte Kampfhaltung (kein Elternteil steht auf zwei Beinen), Hufe an den angehobenen
Vorderbeinen, Dornen auf den Plattenspitzen = Rückschaden (Stärke).
Bauplan Ornithopod (zweibeinig: biped_legs + arms, keine Front*-Gelenke)."""
from lib import *
from lib.core import mvec, mmul

PAL = palette(
    (0.30, 0.38, 0.55),          # g  Indigo-Blau
    light=(0.52, 0.62, 0.80),    # gl Muskelflächen, Schild-Innenfeld
    dark=(0.93, 0.44, 0.24),     # gd Koralle: Platten, Streifen, Schild
    darker=(0.18, 0.16, 0.26),   # gdd Hornbasis, Schnabel, Plattenspitzen
    belly=(0.95, 0.88, 0.72),
    mouth=(0.84, 0.40, 0.46),
    eye=(1.0, 0.82, 0.18),
)


def front_hooves(d):
    """Hufe an den angehobenen Vorderbeinen (Hand-Anker aus arms)."""
    for side, s in SIDES:
        H = d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        d.box(f"fhoof{side}", (0.26, 0.26, 0.16), vadd(H, (0.06, 0, -0.06)), "gdd", j)
        for k, dy in enumerate((-0.08, 0.08)):
            d.box(f"fhoofn{side}{k}", (0.07, 0.07, 0.07), vadd(H, (0.2, dy, -0.1)), "w", j, lod=LOD_DETAIL)
        d.spike(f"elbsp{side}", 0.08, 0.3, d.anchors[f"elbow_{side}"], (-0.6, s * 0.5, -0.2), "w", j)


def plate_thorns(d):
    """Dornen auf den grössten Platten (Rückschaden)."""
    for p in list(d.parts):
        if p.name.startswith("plate") and p.name.endswith("t") and p.size[2] > 0.18:
            tip = vadd(p.pos, mvec(p.rot, (0, 0, p.size[2] * 0.5)))
            d.spike(p.name + "x", 0.05, 0.22, tip, mvec(p.rot, (-0.3, 0, 1)), "w", p.joint, lod=LOD_DETAIL)


def autolod(d, keep=158):
    """extra (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat."""
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    per = {}
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: p.volume):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1:
            p.lod = LOD_DETAIL
            per[p.joint] -= 1


RECIPE = dict(
    id="Stegotops",
    plan="Ornithopod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.4, body_len=2.5, neck_len=0.75, hip_x=-0.55,
                        back_z=2.55, body_rise=2.35, body_curve=1.0, body_arch=0.05, body_w=1.35, body_h=1.45,
                        tail_base=0.85, tail_end=0.16, tail_lift=-2.05, tail_bend=0.8, neck_angle=40,
                        neck_bend=-25, neck_w=0.85, neck_end=0.8),
        tail_joints=3, belly_from=3, hip_u=0.12, shoulder_u=0.8, scales_on=(), stripes_on=("body",),
    ),
    head=C(ceratopsian_head, scale=1.0, tilt=-18, jaw_open=12),
    limbs=[
        C(arms, style="long", length=1.7, thick=2.1, claws=0, upper_a=-5, lower_a=-80, hand_a=0),
        C(biped_legs, stride=(14, -8), scale=1.05, thick=1.35, thigh=1.05, shin=0.95, meta=0.55, knee=-35,
          ankle=38, foot="pillar", toes=3),
    ],
    features=[
        C(back_plates, n=10, kinds=("tail", "body", "neck"), u_from=0.3, u_to=0.95, height=2.0, peak=0.6,
          parts=3, lean=7, min_h=0.3, tip_role="gdd", vein_role="gl"),
        C(tail_spikes, pairs=2, length=0.95, base=0.12, u_from=0.03, u_to=0.14, out=40, back=20),
        C(horns, where="brow", length=1.15, base=0.16, segs=3, up=30, out=12, curve=-8),
        C(horns, where="nose", length=0.4, base=0.14, segs=2, up=70, out=0, curve=-10),
        C(frill, width=1.9, height=1.25, tilt=48, curve=8, rows=4, rim=9, role="gd", inner_role="gl",
          spot_role="gdd"),
    ],
    extras=[front_hooves, plate_thorns, autolod],
)


def build():
    return assemble(RECIPE)
