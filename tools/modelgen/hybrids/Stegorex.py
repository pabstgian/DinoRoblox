"""Stegorex = Stegosaurus + Tyrannosaurus rex. Bauplan BigTheropod.

Konzept: nach vorne abgekippter Rex-Zweibeiner (Hüfte am höchsten, Kopf tief wie ein angreifender Stier),
zwei versetzte Reihen Riesenplatten vom Schwanz bis über den Schädel, Thagomizer am hoch getragenen Schwanz.
Eltern-Merkmale:
- Stegosaurus: 2 versetzte Reihen grosser Rückenplatten, Thagomizer (2 Stachelpaare), gewölbter Rücken mit
  der Hüfte als höchstem Punkt.
- Rex: tyrant_skull mit Bananenzähnen, Winzig-Ärmchen, Säulenbeine mit Krallenfüssen, Fassbauch.
Hybrid-Eigenheit: Plattenreihe läuft bis auf den Kopf (Schädel-Platten), Stachelplatten an den Schultern.
Stärke "Rückschaden": Stacheln überall (Thagomizer, Schulterstacheln, Plattenspitzen).
Palette: Violett mit glühend orangen Platten.
"""
import re

from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.42, 0.32, 0.56),            # g  Violett
    light=(0.66, 0.56, 0.78),
    dark=(0.92, 0.42, 0.16),       # gd Platten orange
    darker=(0.22, 0.13, 0.30),
    belly=(0.93, 0.88, 0.76),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.98, 0.88, 0.20),
)


def trim_low(*pats):
    """extras-Fabrik: Kern-Teile, deren Name auf ein Muster passt, werden LOD_DETAIL (nur detail=full)."""
    rx = re.compile("|".join(pats))

    def _trim(d):
        for p in d.parts:
            if p.lod == LOD_CORE and rx.fullmatch(p.name):
                p.lod = LOD_DETAIL
    return _trim


def diamond_plates(d, n=8, u_from=0.24, u_to=0.96, height=2.3, peak=0.5):
    """Zwei versetzte Reihen rautenförmiger Riesenplatten (45 Grad gekippter Quader + Spitze), helle Ader innen."""
    for i in range(n):
        t = i / (n - 1)
        q = along(d, ("tail", "body", "neck"), u_from + (u_to - u_from) * t)
        H = height * max(0.4, 1 - ((t - peak) / max(peak, 1 - peak)) ** 2)
        s = 1 if i % 2 == 0 else -1
        fr = Frame(vadd(q["pos"], R(q["a"], (0, s * 0.13 * q["w"], q["h"] / 2))), rot(pitch(q["a"]), roll(5 * s)))
        e = H / 1.414
        j = q["joint"]
        d.box(f"dplate{i}", (e, 0.1, e), (0, 0, H * 0.38), "gd", j, frame=fr, rot=pitch(45))
        d.box(f"dplatev{i}", (e * 0.5, 0.12, e * 0.5), (0, 0, H * 0.38), "gl", j, frame=fr, rot=pitch(45),
              lod=LOD_DETAIL)
        d.pyramid(f"dplatet{i}", (H * 0.22, 0.1, H * 0.32), (0, 0, H * 0.86), "gdd", j, frame=fr)


def head_plates(d):
    """Plattenreihe auf dem Schädel: 3 kleiner werdende Platten nach vorne + Spitzen."""
    hk = d.head
    for k, (x, h) in enumerate(((-0.02, 0.62), (0.32, 0.48), (0.62, 0.34))):
        y = 0.07 * (1 if k % 2 == 0 else -1)
        hk.box(f"hplate{k}", (h * 0.75, 0.07, h * 0.62), (x, y, 0.84 + h * 0.3), "gd", stretch=False)
        hk.box(f"hplatet{k}", (h * 0.4, 0.07, h * 0.42), (x - 0.03, y, 0.84 + h * 0.6 + h * 0.18), "gdd",
               stretch=False, shape="pyramid", uniform=True)


RECIPE = dict(
    id="Stegorex",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.0, body_len=2.4, neck_len=0.8, hip_x=-0.7,
                        back_z=2.6, body_rise=-0.7, body_curve=1.0, body_arch=0.25, body_w=1.35, body_h=1.45,
                        tail_base=0.95, tail_end=0.14, tail_lift=1.0, tail_bend=1.2, neck_angle=-14, neck_bend=-4,
                        neck_w=0.95, neck_end=0.85),
        tail_joints=3, hip_u=0.25, shoulder_u=0.84, profile="round", belly_drop=0.3, scales_on=(),
    ),
    head=C(tyrant_skull, scale=0.95, tilt=-4, jaw_open=22),
    limbs=[
        C(arms, style="short", claws=2, thick=1.15, length=0.85),
        C(biped_legs, style="pillar", stride=(22, -12), foot="claw", toes=3, dew=True, foot_len=1.1, scale=1.15),
    ],
    features=[
        C(tail_spikes, pairs=2, length=1.05, base=0.13, u_from=0.03, u_to=0.14, out=30, back=28),
        C(shoulder_spikes, n=1, u=0.8, length=0.8, base=0.16, out=70, back=35, up=20),
    ],
    extras=[diamond_plates, head_plates, trim_low(r"s\d+st1", r"s\d+hl[LR]", r"tspike\d[LR]c", r"shspike\d[LR]c", r"s\d*[13579]top"), diet(246)],
)


def build():
    return assemble(RECIPE)
