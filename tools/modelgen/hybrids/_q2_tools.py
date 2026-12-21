"""Hilfen für die Hybride des Pakets q2 (kleine Jäger, Flieger, Vögel: Rhamphoraptor, Yanglong, Thylacophysis,
Scelidostern, Eudistaurus, Coelosternus, Dodoraptor, Dimorphavis, Psittadodo, Eocoptodon). Kein Rezept (Name
beginnt mit "_", build.py überspringt die Datei). Import in den Rezepten:   from hybrids._q2_tools import *

autolod(keep)             extras-Funktion (zuletzt): kleinste Kernteile -> LOD_DETAIL, bis detail=low <= keep Teile
membrane_limb(d, ...)     Flughaut-Glied (Knochen + gestufte Hautplatten) an beliebigen Gelenk-Namen: als Flügel
                          (WingL/R + WingTipL/R) oder als Arm (ArmUpperL/R + ArmLowerL/R) eines Zweibeiners
tail_vane(...)            Rautensegel an der Schwanzspitze (wie Rhamphorhynchus/Eudimorphodon), eigene Teilnamen
ring_bands(...)           Ringe/Querbänder um Schwanz, Rumpf, Hals
Dazu aus _p1_tools: drop, diet, lowcut, retune, extra, mod.
"""
from lib import *  # noqa: F401,F403
from lib import LOD_CORE, LOD_DETAIL
from hybrids._p1_tools import drop, diet, lowcut, retune, extra, mod  # noqa: F401


def autolod(keep=158):
    """extras-Funktion (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low <= keep Teile.
    Jedes Gelenk behält mindestens ein Kernteil."""
    def _autolod(d):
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
    return _autolod


def _lerp_profile(prof, t):
    """Stückweise lineare Kurve [(t, wert), ...] an der Stelle t."""
    if t <= prof[0][0]:
        return prof[0][1]
    for (t0, v0), (t1, v1) in zip(prof, prof[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
    return prof[-1][1]


def membrane_limb(d, joints=("Wing", "WingTip"), span=3.0, wrist=0.42, chords=((0.0, 1.0), (0.42, 0.85), (1.0, 0.12)),
                  sweep=10.0, sweep_out=12.0, dihedral=8.0, dihedral_out=0.0, panels=(3, 4), bone=0.12, claws=3,
                  claw_len=1.0, shoulder=None, roles=None, prefix="m", veins=True):
    """Flughaut-Glied (nach Tapejaraptor.membrane_wings) mit frei wählbaren Gelenk-Namen.
    joints=("Wing","WingTip") -> Flugsaurier-/Vogelflügel, ("ArmUpper","ArmLower") -> Flughaut-Arm eines Raptors.
    Innenteil am ersten Gelenk (Schulter), Aussenteil am zweiten (Handgelenk). Setzt Anker wrist_/wing_tip_/
    hand_/elbow_ L/R."""
    ro = dict(dict(bone="g", edge="gd", membrane="gl", membrane2="g", vein="gdd", nail="w"), **(roles or {}))
    if shoulder is None:
        q = d.spine.at_x(d.anchors["shoulder"][0])
        shoulder = (q["pos"][0], 0.45 * q["w"], q["pos"][2] + 0.1 * q["h"])
    ni, no = panels
    wl = span * wrist
    ol = span - wl
    for side, s in SIDES:
        S = (shoulder[0], s * abs(shoulder[1]), shoulder[2])
        wf = Frame(S, rot(yaw(sweep * s), roll(dihedral * s)))
        W = wf.p((0, s * wl, 0))
        tf = Frame(W, rot(yaw((sweep + sweep_out) * s), roll((dihedral + dihedral_out) * s)))
        tip = tf.p((0, s * ol, 0))
        wj, tj = f"{joints[0]}{side}", f"{joints[1]}{side}"
        d.joint(wj, "Body", S)
        d.joint(tj, wj, W)
        d.beam(f"{prefix}bone{side}", S, W, bone * 1.2, bone, ro["bone"], wj, up=wf.dir((0, 0, 1)))
        d.beam(f"{prefix}fing{side}", W, tip, bone * 0.85, bone * 0.7, ro["bone"], tj, up=tf.dir((0, 0, 1)))
        d.box(f"{prefix}knuck{side}", (bone * 1.6, bone * 1.6, bone * 1.4), W, ro["edge"], tj, rot=tf.r)
        for k in range(claws):
            d.spike(f"{prefix}claw{side}{k}", 0.05 * claw_len + 0.01, 0.13 * claw_len,
                    vadd(W, wf.dir((0.06, s * 0.05 * (k - 1), -0.02 + 0.03 * k))),
                    wf.dir((1, s * 0.25 * (k - 1), -0.35)), ro["nail"], tj, lod=LOD_CORE if k == 1 else LOD_DETAIL)
        slices = [(wf, wj, i / ni * wl, (i + 1) / ni * wl, 0.0) for i in range(ni)]
        slices += [(tf, tj, i / no * ol, (i + 1) / no * ol, wl) for i in range(no)]
        for i, (fr, jj, y0, y1, off) in enumerate(slices):
            t = (off + (y0 + y1) / 2) / span
            c = _lerp_profile(chords, t)
            role = ro["membrane"] if i % 2 == 0 else ro["membrane2"]
            d.box(f"{prefix}m{side}{i}", (c, y1 - y0 + 0.03, 0.04), fr.p((-c / 2, s * (y0 + y1) / 2, 0)), role, jj,
                  rot=fr.r)
            if veins and i % 2 == 1 and i < len(slices) - 1:
                d.box(f"{prefix}v{side}{i}", (c * 0.9, 0.03, 0.05), fr.p((-c * 0.48, s * y1, 0.005)), ro["vein"], jj,
                      rot=fr.r, lod=LOD_DETAIL)
        d.anchors[f"wing_tip_{side}"] = tip
        d.anchors[f"wrist_{side}"] = W
        d.anchors.setdefault(f"hand_{side}", W)
        d.anchors.setdefault(f"elbow_{side}", W)


def tail_vane(length=1.0, width=0.95, role="bd", edge="gdd", prof=(0.3, 0.7, 1.0, 0.85, 0.55, 0.25), u=0.04,
              upright=False, prefix="vane"):
    """Rautenförmiges Schwanzsegel an der Schwanzspitze (gestufte Platten + Mittelrippe + Spitze).
    upright=True: senkrecht stehend (Fahne) statt waagrecht."""
    def _tail_vane(d):
        q = along(d, "tail", u)
        j = d.spine.last_tail_joint
        fr = Frame(q["pos"], rot(pitch(q["a"]), roll(90)) if upright else pitch(q["a"]))
        n = len(prof)
        seg = length / n
        for i, f in enumerate(prof):
            d.box(f"{prefix}{i}", (seg + 0.02, width * f, 0.03), (-0.1 * length - seg * (i + 0.5), 0, 0), role, j,
                  frame=fr)
        d.box(f"{prefix}rib", (length * 1.05, 0.045, 0.045), (-0.1 * length - length / 2, 0, 0.012), edge, j,
              frame=fr)
        d.spike(f"{prefix}tip", 0.1, 0.24, (-0.1 * length - length, 0, 0), (-1, 0, 0), edge, j, lod=LOD_DETAIL,
                frame=fr)
    return _tail_vane


def ring_bands(spots_, role="gdd", width=0.12, prefix="ring", full=True, h_frac=0.6, lod_every=2):
    """Querbänder: spots_ = [(kind, u), ...]. full=True: Ring um das Segment, sonst Band über den Rücken."""
    def _bands(d):
        for k, (kind, u) in enumerate(spots_):
            q = along(d, kind, u)
            fr = Frame(q["pos"], pitch(q["a"]))
            lod = LOD_DETAIL if (lod_every and k % lod_every == 1) else LOD_CORE
            if full:
                d.box(f"{prefix}{k}", (width, q["w"] + 0.03, q["h"] + 0.03), (0, 0, 0), role, q["joint"], frame=fr,
                      lod=lod)
            else:
                d.box(f"{prefix}{k}", (width, q["w"] + 0.03, q["h"] * h_frac), (0, 0, q["h"] * (0.5 - h_frac / 2) + 0.02),
                      role, q["joint"], frame=fr, lod=lod)
    return _bands
