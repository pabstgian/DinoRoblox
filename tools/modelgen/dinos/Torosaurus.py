"""Torosaurus – riesiger Schädel, langer flacher Nackenschild mit zwei grossen Fenstern, lange Brauenhörner.

Bauplan Ceratopsian. Der Schild ist ein eigener Block-Rahmen (extras): Randbalken, Mittelsteg, zwei Fenster
(Löcher), Randzacken und Knubbel.
"""
import math
from lib import *

PAL = palette(
    (0.28, 0.55, 0.50),            # Hauptfarbe: tiefes Petrol-Grün
    light=(0.47, 0.74, 0.66),
    dark=(0.14, 0.33, 0.33),       # Streifen, Schildrand
    darker=(0.08, 0.19, 0.20),     # Schuppen, Hornbasis, Schnabel
    belly=(0.93, 0.88, 0.66),
    eye=(0.98, 0.80, 0.15),
)


def big_frill(d, width=2.1, length=1.9, tilt=28.0, T=0.1):
    """Langer, flacher Schild mit 2 Fenstern. Frame: z = Schildlänge (nach hinten-oben), y = Breite, x = Dicke.
    Raster: Fussreihe, Fensterzone (Seiten-, Mittel-Balken, 2 Löcher), Kopfreihe, Randzacken."""
    hk = d.head
    sc = hk.scale
    W, H, T = width * sc, length * sc, T * sc
    org = hk.p(hk.local["skull_back"], stretch=False)
    fr = Frame(org, rot(hk.frame.r, pitch(90 - tilt)))
    j = hk.joint
    zb, zt = 0.26 * H, 0.8 * H                        # Fensterzone von zb bis zt
    d.box("fr_base", (T, W * 0.86, zb), (0, 0, zb / 2), "g", j, frame=fr)
    d.box("fr_basel", (T * 1.4, W * 0.5, 0.07 * sc), (0.0, 0, zb * 0.5), "gl", j, frame=fr)
    d.box("fr_top", (T, W * 0.84, H - zt), (0, 0, (H + zt) / 2), "gd", j, frame=fr)
    d.box("fr_topl", (T * 1.4, W * 0.5, 0.07 * sc), (0.0, 0, (H + zt) / 2), "gl", j, frame=fr, lod=LOD_DETAIL)
    Wz = W * 0.98
    sw, mw = 0.2 * Wz, 0.14 * Wz
    for sd, s in SIDES:
        d.box(f"fr_side{sd}", (T, sw, zt - zb + 0.02), (0, s * (Wz / 2 - sw / 2), (zb + zt) / 2), "g", j, frame=fr)
        d.box(f"fr_sidei{sd}", (T * 1.4, sw * 0.4, (zt - zb) * 0.8), (0, s * (Wz / 2 - sw / 2), (zb + zt) / 2), "gl",
              j, frame=fr)
        ww = (Wz - 2 * sw - mw) / 2
        d.box(f"fr_sill{sd}", (T * 1.3, ww + 0.04, 0.05 * sc), (0.0, s * (mw / 2 + ww / 2), zb + 0.02), "gdd", j,
              frame=fr, lod=LOD_DETAIL)
    d.box("fr_mid", (T, mw, zt - zb + 0.02), (0, 0, (zb + zt) / 2), "g", j, frame=fr)
    d.box("fr_midl", (T * 1.4, mw * 0.4, (zt - zb) * 0.8), (0, 0, (zb + zt) / 2), "gd", j, frame=fr)
    # Randzacken: oben 5, seitlich je 3
    def spike(nm, y, z, oy, oz, ln=0.24, lod=LOD_CORE):
        n = math.hypot(oy, oz)
        o = (0.0, oy / n, oz / n)
        d.add(nm, "pyramid", (0.15 * sc, T * 1.3, ln * sc), fr.p((0, y + o[1] * ln * sc * 0.4, z + o[2] * ln * sc * 0.4)),
              rot(fr.r, rot_to_dir(o)), "w", j, lod=lod)
    for i in range(5):
        y = (-0.36 + 0.18 * i) * W
        spike(f"fr_rt{i}", y, H, y * 0.5 / W, 1.0, 0.3 if i % 2 == 0 else 0.22, LOD_CORE if i % 2 == 0 else LOD_DETAIL)
    for sd, s in SIDES:
        for k in range(3):
            z = (0.2 + 0.28 * k) * H
            spike(f"fr_rs{sd}{k}", s * (W * 0.43 if z < zb or z > zt else Wz / 2), z, s * 1.0, 0.25, 0.24,
                  LOD_CORE if k != 1 else LOD_DETAIL)
    hk.anchors["frill_top"] = fr.p((0, 0, H))


RECIPE = dict(
    id="Torosaurus",
    plan="Ceratopsian",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.6, body_len=3.0, neck_len=0.45,
                        hip_x=-1.25, back_z=2.15, body_rise=-0.25, body_curve=1.0, body_arch=0.1,
                        body_w=1.6, body_h=1.4, tail_base=0.9, tail_end=0.15, tail_lift=-0.75, tail_bend=1.15,
                        neck_angle=-12, neck_w=1.0, neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.4, snout=1.1, tilt=-6, jaw_open=10),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=1.15, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.05, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="brow", length=1.15, base=0.16, segs=3, up=30, out=12, curve=-6),
        C(horns, where="nose", length=0.22, base=0.14, segs=2, up=65, out=0, curve=-8),
    ],
    extras=[big_frill],
)


def build():
    return assemble(RECIPE)
