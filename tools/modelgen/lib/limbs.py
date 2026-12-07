"""Gliedmassen: Beine (2/4), Arme, Flügel, Flossen.

Gelenk-Namen (verbindlich):
  Hinterbeine (alle Läufer):  LegUpperL/R (Hüfte), LegLowerL/R (Knie), FootL/R (Knöchel)
  Vorderbeine (Vierbeiner):   FrontUpperL/R (Schulter), FrontLowerL/R (Ellbogen), FrontFootL/R (Handgelenk)
  Arme (Zweibeiner):          ArmUpperL/R (Schulter), ArmLowerL/R (Ellbogen; Hand + Krallen gehören dazu)
  Flügel:                     WingL/R (Schulter), WingTipL/R (Handgelenk)
  Flossen:                    FlipperFrontL/R, FlipperBackL/R
"""
from .core import (Frame, IDENT, pitch, yaw, roll, rot, mmul, mvec, vadd, vsub, vmul, vlerp, vlen, R,
                   rot_x_to_dir, rot_to_dir, LOD_CORE, LOD_DETAIL, SIDES)


# ---------------------------------------------------------------- ein Bein (Rex-Prinzip)
# Bein-Stile (Archetypen): Faktoren für thick, thigh, shin, meta und Zusatzwinkel für knee/ankle
LEG_STYLES = {
    "pillar": (1.3, 1.02, 0.98, 0.7, 10.0, -12.0),    # dick, kurzer Mittelfuss, fast gerade (Tyrannen, Megalosaurier)
    "runner": (0.8, 0.96, 1.3, 1.42, -6.0, 8.0),      # lange dünne Schiene, langer Mittelfuss (Abelisaurier, Coelophysis)
    "raptor": (0.86, 1.0, 1.08, 0.9, 0.0, 4.0),       # 2 Bodenzehen + angehobene Sichelkralle
    "stubby": (1.12, 0.92, 0.62, 0.7, 12.0, -10.0),   # kurze Schiene, breiter Paddelfuss (Spinosaurier)
    "bird": (0.58, 0.92, 1.32, 1.38, -4.0, 6.0),      # dünn, lange Zehen + Hallux nach hinten
}


def leg(d, side, s, hip, names=("LegUpper", "LegLower", "Foot"), parent="Body", scale=1.0, thick=1.0,
        thigh=1.0, shin=1.0, meta=1.0, hip_a=0.0, knee=-45.0, ankle=62.0, foot="claw", toes=3, claws=True,
        dew=True, foot_len=1.0, toe_spread=1.0, muscle=True, roles=None, prefix=None, sickle=False, style=None):
    """Ein Bein wie beim Rex: Oberschenkel aus 2 Teilen (Hüftmuskel + unten schmaler), Kniescheibe,
    Unterschenkel, Mittelfuss mit Schuppenplatte, Fuss, Zehen, Krallen, Afterkralle.

    hip      Welt-Punkt des Hüft-/Schultergelenks
    hip_a    Winkel des Oberschenkels (positiv = Knie nach vorne), knee/ankle relativ dazu (Rex: -45 / +62)
    thigh/shin/meta  Längenfaktoren, thick = Dickenfaktor, scale = alles
    foot     "claw" (Theropode), "hoof" (stumpfe Hufe), "pillar" (Säulenfuss Sauropode/Stegosaurus),
             "webbed" (Schwimmhäute/Flugsaurier)
    sickle   True: grosse Sichelkralle an der Innenzehe (Raptoren, nur foot="claw")
    style    Bein-Archetyp (Standard None = Rex-Bein), wirkt als Faktor auf thick/thigh/shin/meta und als
             Zusatzwinkel auf knee/ankle (LEG_STYLES), plus eigene Teile:
             "pillar" Säulenbein: dick, kurzer Mittelfuss, Keil-Muskel hinten am Oberschenkel
             "runner" Läuferbein: lange dünne Schiene + Schienbein-Kamm (Keil), langer Mittelfuss
             "raptor" 2 Bodenzehen + angehobene, gebogene Sichelkralle an der Innenzehe
             "stubby" kurze Schiene, breiter Paddelfuss mit Schwimmhaut
             "bird"   dünn, lange Zehen, Hallux (Zehe nach hinten), keine Afterkralle
    """
    ro = dict(dict(main="g", dark="gd", nail="w", hoof="bd"), **(roles or {}))
    up_j, low_j, foot_j = (f"{n}{side}" for n in names)
    pre = prefix if prefix is not None else ""
    if style is not None:
        if style not in LEG_STYLES:
            raise ValueError(f"Unbekannter Bein-Stil '{style}' – erlaubt: {tuple(LEG_STYLES)}")
        f_th, f_tl, f_sl, f_ml, dk, da = LEG_STYLES[style]
        thick, thigh, shin, meta = thick * f_th, thigh * f_tl, shin * f_sl, meta * f_ml
        knee, ankle = knee + dk, ankle + da
        if style == "raptor":
            toes, dew, sickle = (2 if toes == 3 else toes), False, False
        elif style == "bird":
            dew, foot_len = False, foot_len * 1.25
        elif style == "stubby":
            foot_len, toe_spread = foot_len * 1.12, toe_spread * 1.4
    sc, th = scale, scale * thick
    Hp = tuple(hip)
    d.joint(up_j, parent, Hp)
    a = hip_a
    tl, sl, ml = 0.9 * thigh * sc, 0.72 * shin * sc, 0.48 * meta * sc
    fr = Frame(Hp, pitch(a))
    d.box(f"{pre}thighU{side}", (0.95 * th, 0.52 * th, 0.54 * th), (0, 0, -0.2 * tl / 0.9), ro["main"], up_j, frame=fr)
    d.box(f"{pre}thighD{side}", (0.74 * th, 0.47 * th, 0.52 * thigh * sc), (0.06 * th, 0, -0.66 * tl / 0.9), ro["main"],
          up_j, frame=fr)
    K = vadd(Hp, R(a, (0, 0, -tl)))
    d.joint(low_j, up_j, K)
    b = a + knee
    fk = Frame(K, pitch(b))
    d.box(f"{pre}shin{side}", (0.45 * th, 0.4 * th, 0.82 * sl / 0.72), (0, 0, -0.36 * sl / 0.72), ro["main"], low_j,
          frame=fk)
    d.box(f"{pre}knee{side}", (0.22 * th, 0.42 * th, 0.22 * th), (0.16 * th, 0, 0.0), ro["dark"], low_j, frame=fk)
    A = vadd(K, R(b, (0, 0, -sl)))
    d.joint(foot_j, low_j, A)
    c = b + ankle
    fa = Frame(A, pitch(c))
    d.box(f"{pre}meta{side}", (0.35 * th, 0.35 * th, 0.56 * ml / 0.48), (0, 0, -0.24 * ml / 0.48), ro["main"], foot_j,
          frame=fa)
    d.box(f"{pre}mscale{side}", (0.06 * th, 0.37 * th, 0.4 * ml / 0.48), (0.18 * th, 0, -0.24 * ml / 0.48), ro["dark"],
          foot_j, frame=fa, lod=LOD_DETAIL)
    F = vadd(A, R(c, (0, 0, -ml)))
    fl = foot_len
    if foot == "claw":
        d.box(f"{pre}foot{side}", (0.52 * th * fl, 0.44 * th, 0.15 * th), vadd(F, (0.12 * th * fl, 0, -0.03 * th)),
              ro["dark"], foot_j)
        n = toes
        for t in range(n):
            dy = (-0.15 + 0.3 * t / (n - 1)) * th * toe_spread if n > 1 else 0.0
            d.box(f"{pre}toe{side}{t}", (0.24 * th * fl, 0.11 * th, 0.11 * th),
                  vadd(F, (0.46 * th * fl, dy, -0.04 * th)), ro["dark"], foot_j)
            if claws:
                d.box(f"{pre}claw{side}{t}", (0.12 * th, 0.08 * th, 0.09 * th),
                      vadd(F, ((0.46 + 0.16) * th * fl, dy, -0.06 * th)), ro["nail"], foot_j, rot=pitch(-25))
        if sickle:
            d.spike(f"{pre}sickle{side}", 0.09 * th, 0.3 * th, vadd(F, (0.3 * th * fl, -0.15 * s * th, 0.04 * th)),
                    (0.55, 0, 1.0), ro["nail"], foot_j)
        if dew:
            d.box(f"{pre}dew{side}", (0.1 * th, 0.07 * th, 0.08 * th), vadd(F, (-0.18 * th, 0.2 * s * th, 0.04 * th)),
                  ro["nail"], foot_j, rot=pitch(20), lod=LOD_DETAIL)
        bottom = F[2] - 0.105 * th
    elif foot == "hoof":
        d.box(f"{pre}foot{side}", (0.46 * th * fl, 0.46 * th, 0.16 * th), vadd(F, (0.1 * th * fl, 0, -0.02 * th)),
              ro["dark"], foot_j)
        n = toes
        for t in range(n):
            dy = (-0.15 + 0.3 * t / (n - 1)) * th * toe_spread if n > 1 else 0.0
            d.box(f"{pre}toe{side}{t}", (0.18 * th * fl, 0.13 * th, 0.12 * th),
                  vadd(F, (0.38 * th * fl, dy, -0.04 * th)), ro["dark"], foot_j)
            d.box(f"{pre}hoof{side}{t}", (0.08 * th, 0.12 * th, 0.1 * th), vadd(F, (0.5 * th * fl, dy, -0.05 * th)),
                  ro["hoof"], foot_j, lod=LOD_DETAIL)
        bottom = F[2] - 0.1 * th
    elif foot == "pillar":
        d.box(f"{pre}foot{side}", (0.5 * th * fl, 0.5 * th, 0.2 * th), vadd(F, (0.04 * th, 0, -0.0 * th)), ro["dark"],
              foot_j)
        d.box(f"{pre}pad{side}", (0.54 * th * fl, 0.54 * th, 0.06 * th), vadd(F, (0.04 * th, 0, -0.11 * th)),
              ro["main"], foot_j, lod=LOD_DETAIL)
        n = toes
        for t in range(n):
            dy = (-0.17 + 0.34 * t / (n - 1)) * th * toe_spread if n > 1 else 0.0
            d.box(f"{pre}nail{side}{t}", (0.08 * th, 0.1 * th, 0.08 * th), vadd(F, (0.3 * th * fl, dy, -0.06 * th)),
                  ro["nail"], foot_j)
        bottom = F[2] - 0.14 * th
    elif foot == "webbed":
        d.box(f"{pre}foot{side}", (0.3 * th * fl, 0.3 * th, 0.1 * th), vadd(F, (0.08 * th * fl, 0, -0.02 * th)),
              ro["dark"], foot_j)
        n = toes
        for t in range(n):
            dy = (-0.16 + 0.32 * t / (n - 1)) * th * toe_spread if n > 1 else 0.0
            d.box(f"{pre}toe{side}{t}", (0.26 * th * fl, 0.06 * th, 0.06 * th),
                  vadd(F, (0.32 * th * fl, dy, -0.04 * th)), ro["dark"], foot_j, rot=yaw(dy / th * 60))
            if claws:
                d.box(f"{pre}claw{side}{t}", (0.07 * th, 0.05 * th, 0.05 * th),
                      vadd(F, (0.47 * th * fl, dy * 1.15, -0.05 * th)), ro["nail"], foot_j, rot=pitch(-25),
                      lod=LOD_DETAIL)
        d.box(f"{pre}web{side}", (0.26 * th * fl, 0.3 * th * toe_spread, 0.02 * th),
              vadd(F, (0.3 * th * fl, 0, -0.05 * th)), ro["dark"], foot_j, lod=LOD_DETAIL)
        bottom = F[2] - 0.07 * th
    else:
        raise ValueError(f"Unbekannter Fusstyp {foot}")
    if style is not None:
        _leg_style_parts(d, style, side, s, pre, ro, th, fl, tl, sl, fr, fk, F, foot_j, up_j, low_j, toe_spread)
    for key, val in (("hip", Hp), ("knee", K), ("ankle", A), ("footpt", F)):
        d.anchors[f"{pre}{key}_{side}"] = val
    return dict(hip=Hp, knee=K, ankle=A, foot=F, bottom=bottom)


def _leg_style_parts(d, style, side, s, pre, ro, th, fl, tl, sl, fr, fk, F, foot_j, up_j, low_j, toe_spread):
    """Zusatzteile der Bein-Stile (nur mit style=...)."""
    from .core import WEDGE_UNDER_FWD, WEDGE_UNDER_BACK
    if style == "pillar":
        # Keil-Muskel (Caudofemoralis) hinten am Oberschenkel: oben breit, läuft zum Knie spitz aus
        top = -0.2 * tl / 0.9 + 0.27 * th
        d.box(f"{pre}ham{side}", (0.34 * th, 0.48 * th, 0.75 * tl), (-0.475 * th - 0.15 * th, 0, top - 0.375 * tl),
              ro["main"], up_j, rot=WEDGE_UNDER_FWD, frame=fr, shape="wedge")
    elif style == "runner":
        # Schienbein-Kamm vorne unter dem Knie (oben breit, läuft nach unten aus)
        d.box(f"{pre}cnem{side}", (0.2 * th, 0.3 * th, 0.42 * sl), (0.225 * th + 0.09 * th, 0, -0.24 * sl),
              ro["dark"], low_j, rot=WEDGE_UNDER_BACK, frame=fk, shape="wedge")
    elif style == "raptor":
        # angehobene Innenzehe (II) mit grosser gebogener Sichelkralle, Spitze nach vorne-unten
        from .features import curved_horn
        base = vadd(F, (0.16 * th * fl, -0.17 * s * th, 0.02 * th))
        tip = vadd(base, (0.2 * th, 0, 0.13 * th))
        d.beam(f"{pre}stoe{side}", base, tip, 0.1 * th, 0.1 * th, ro["dark"], foot_j, extend=0.04)
        curved_horn(d, f"{pre}sickl{side}", tip, (0.35, 0, 1.0), 0.42 * th, 0.085 * th, segs=2, curve=-62,
                    bend_axis=(0, -1, 0), role=ro["nail"], tip_role=ro["nail"], j=foot_j, taper=0.6, collar=False)
    elif style == "stubby":
        # Schwimmhaut zwischen den Zehen (breiter Paddelfuss)
        d.box(f"{pre}pweb{side}", (0.34 * th * fl, 0.34 * th * toe_spread, 0.03 * th),
              vadd(F, (0.36 * th * fl, 0, -0.06 * th)), ro["dark"], foot_j)
    elif style == "bird":
        # Hallux: kleine Zehe nach hinten mit Kralle
        d.box(f"{pre}hallux{side}", (0.2 * th, 0.09 * th, 0.08 * th), vadd(F, (-0.2 * th, 0.06 * s * th, -0.05 * th)),
              ro["dark"], foot_j)
        d.box(f"{pre}halluxc{side}", (0.1 * th, 0.07 * th, 0.07 * th), vadd(F, (-0.34 * th, 0.06 * s * th, -0.07 * th)),
              ro["nail"], foot_j, rot=pitch(25))


def _default_hip(d, x=None, drop=0.28, spread=0.54, front=False):
    sp = d.spine
    key = "shoulder" if front else "hip"
    base = d.anchors[key]
    if x is not None:
        q = sp.at_x(x)
    else:
        q = sp.at_x(base[0])
    return (q["pos"][0], spread * q["w"], q["pos"][2] - drop * q["h"])


def biped_legs(d, hip=None, spread=None, stride=(22.0, -12.0), **kw):
    """Zwei Hinterbeine (Rex-Beine). hip=(x, y, z) für das linke Bein (rechts gespiegelt) oder None = aus Spine.
    stride=(Winkel links, Winkel rechts) -> Laufpose. Weitere Parameter siehe leg()."""
    if hip is None:
        hip = _default_hip(d)
    if spread is not None:
        hip = (hip[0], spread, hip[2])
    out = {}
    for (side, s), a in zip(SIDES, stride):
        out[side] = leg(d, side, s, (hip[0], s * abs(hip[1]), hip[2]), hip_a=a, **kw)
    d.anchors["foot_L"], d.anchors["foot_R"] = out["L"]["foot"], out["R"]["foot"]
    return out


def quad_legs(d, hind=None, front=None, hip=None, shoulder=None, stride=10.0):
    """Vier Beine. hind/front: dict mit leg()-Parametern (scale, thick, thigh, shin, meta, knee, ankle, foot ...).
    hip/shoulder: (x, y, z) linkes Hinter-/Vorderbein oder None (aus Spine: Anker hip/shoulder).
    stride: Laufpose-Winkel (diagonale Paare gegengleich), 0 = gerade stehen.

    Vorderbeine bekommen standardmässig knee=+25 (Ellbogen nach hinten), ankle=-20 und foot="hoof"."""
    hind = dict(dict(knee=-30.0, ankle=40.0, foot="hoof", toes=3, dew=False), **(hind or {}))
    front = dict(dict(knee=25.0, ankle=-20.0, foot="hoof", toes=3, dew=False, scale=0.8), **(front or {}))
    if hip is None:
        hip = _default_hip(d)
    if shoulder is None:
        shoulder = _default_hip(d, front=True, drop=0.3, spread=0.5)
    out = {}
    hind_a = hind.pop("hip_a", 0.0)
    front_a = front.pop("hip_a", 0.0)
    for side, s in SIDES:
        st = stride if side == "L" else -stride
        out["hind" + side] = leg(d, side, s, (hip[0], s * abs(hip[1]), hip[2]), hip_a=hind_a + st, **hind)
        out["front" + side] = leg(d, side, s, (shoulder[0], s * abs(shoulder[1]), shoulder[2]),
                                  names=("FrontUpper", "FrontLower", "FrontFoot"), hip_a=front_a - st,
                                  prefix="f", **front)
    return out


# ---------------------------------------------------------------- Arme
def arms(d, shoulder=None, spread=None, style="short", length=1.0, thick=1.0, claws=2, claw_len=1.0,
         upper_a=-50.0, lower_a=10.0, hand_a=-35.0, feathers=0, roles=None):
    """Arme mit Oberarm, Unterarm, Hand, Krallen. Gelenke ArmUpperL/R, ArmLowerL/R.
    style="short": Rex-Ärmchen (exakte Rex-Anordnung, mit length skaliert).
    style="long": Kette aus Oberarm/Unterarm/Hand mit Winkeln upper_a/lower_a (Raptoren, Spinosaurus,
                  Therizinosaurus mit claw_len 3, Deinocheirus).
    feathers: Anzahl Federn am Unterarm (Raptoren).
    Archetypen (eigene Standardwinkel, solange upper_a/lower_a/hand_a auf dem Standard stehen):
    style="nub":       Abelisaurier-Stummel: winziger Ober-/Unterarm, claws = Anzahl Fingerstummel (z.B. 4)
    style="grasp3":    lange Greifhand mit 3 langen zweigliedrigen Fingern + gebogenen Krallen (Raptoren,
                       Allosaurier, Coelophysis)
    style="thumbclaw": kräftiger Arm, riesige gebogene Daumenkralle + 2 kleine Finger (Spinosaurier,
                       Megalosaurier); claw_len skaliert den Daumen
    style="wingarm":   Federflügel-Arm: Schwungfedern-Fächer hinten am Unterarm/Hand + Deckfedern-Band,
                       3 Fingerkrallen vorne; feathers = Anzahl Schwungfedern (Standard 6)"""
    ro = dict(dict(main="g", dark="gd", nail="w", feather="gl", feather2="gd"), **(roles or {}))
    if style in ARM_STYLES:
        da = ARM_STYLES[style]
        upper_a = da[0] if upper_a == -50.0 else upper_a
        lower_a = da[1] if lower_a == 10.0 else lower_a
        hand_a = da[2] if hand_a == -35.0 else hand_a
    if shoulder is None:
        q = d.spine.at_x(d.anchors["shoulder"][0])
        shoulder = (q["pos"][0] - 0.05, 0.48 * q["w"], q["pos"][2] - 0.1 * q["h"])
    if spread is not None:
        shoulder = (shoulder[0], spread, shoulder[2])
    L, T = length, thick
    for side, s in SIDES:
        S = (shoulder[0], s * abs(shoulder[1]), shoulder[2])
        up_j, low_j = f"ArmUpper{side}", f"ArmLower{side}"
        d.joint(up_j, "Body", S)
        if style == "short":
            # exakte Rex-Anordnung relativ zur Schulter
            def P(v):
                return (S[0] + v[0] * L, S[1], S[2] + v[1] * L)
            d.box(f"uarm{side}", (0.4 * L, 0.16 * T, 0.18 * T), P((0.129, -0.153)), ro["main"], up_j, rot=pitch(-50))
            E = P((0.257, -0.306))
            d.joint(low_j, up_j, E)
            d.box(f"farm{side}", (0.32 * L, 0.14 * T, 0.14 * T), P((0.329, -0.353)), ro["main"], low_j, rot=pitch(10))
            d.box(f"hand{side}", (0.1 * L, 0.16 * T, 0.12 * T), P((0.499, -0.333)), ro["dark"], low_j)
            n = claws
            for f in range(n):
                dy = (-0.045 + 0.09 * f / (n - 1)) * T if n > 1 else 0.0
                d.box(f"fin{side}{f}", (0.14 * L * claw_len, 0.04 * T, 0.05 * T),
                      (S[0] + 0.609 * L, S[1] + dy, S[2] - 0.373 * L), ro["nail"], low_j, rot=pitch(-35))
            d.anchors[f"hand_{side}"] = P((0.5, -0.33))
        elif style in ARM_STYLES:
            E, W = _arm_style(d, style, side, s, S, up_j, low_j, L, T, claws, claw_len, upper_a, lower_a, hand_a,
                              feathers, ro)
            d.anchors[f"hand_{side}"] = W
        else:
            lu, lf = 0.55 * L, 0.5 * L
            E = vadd(S, R(upper_a, (lu, 0, 0)))
            d.box(f"uarm{side}", (lu + 0.08, 0.2 * T, 0.22 * T), vlerp(S, E, 0.5), ro["main"], up_j, rot=pitch(upper_a))
            d.joint(low_j, up_j, E)
            W = vadd(E, R(lower_a, (lf, 0, 0)))
            d.box(f"farm{side}", (lf + 0.06, 0.16 * T, 0.17 * T), vlerp(E, W, 0.5), ro["main"], low_j,
                  rot=pitch(lower_a))
            d.box(f"elbow{side}", (0.14 * T, 0.2 * T, 0.14 * T), E, ro["dark"], low_j, lod=LOD_DETAIL)
            hf = Frame(W, pitch(lower_a + hand_a))
            d.box(f"hand{side}", (0.16 * L, 0.18 * T, 0.12 * T), (0.06 * L, 0, 0), ro["dark"], low_j, frame=hf)
            n = claws
            for f in range(n):
                dy = (-0.06 + 0.12 * f / (n - 1)) * T if n > 1 else 0.0
                cl = 0.2 * L * claw_len
                d.box(f"fing{side}{f}", (0.1 * L, 0.05 * T, 0.06 * T), (0.17 * L, dy, 0), ro["dark"], low_j, frame=hf)
                d.add(f"fin{side}{f}", "pyramid", (0.06 * T, 0.05 * T, cl),
                      hf.p((0.22 * L + cl * 0.45, dy, -0.02)), mmul(hf.r, mmul(pitch(-20), rot_to_dir((1, 0, 0)))),
                      ro["nail"], low_j)
            for k in range(feathers):
                t = (k + 0.5) / feathers
                pnt = vlerp(E, W, t)
                fl = 0.35 * L * (0.7 + 0.3 * t)
                d.box(f"armf{side}{k}", (0.1, 0.04, fl), vadd(pnt, (-0.03, s * 0.03, -fl / 2 - 0.05)),
                      ro["feather"] if k % 2 == 0 else ro["feather2"], low_j, rot=pitch(lower_a + 20))
            d.anchors[f"hand_{side}"] = W
        d.anchors[f"elbow_{side}"] = E


ARM_STYLES = {           # Standardwinkel upper_a, lower_a, hand_a
    "nub": (-75.0, -55.0, -20.0),
    "grasp3": (-40.0, -45.0, -25.0),
    "thumbclaw": (-60.0, -15.0, -35.0),
    "wingarm": (-30.0, -60.0, -20.0),
}


def _arm_style(d, style, side, s, S, up_j, low_j, L, T, claws, claw_len, upper_a, lower_a, hand_a, feathers, ro):
    """Arm-Archetypen. Legt ArmLower an, gibt (Ellbogen, Handgelenk) zurück."""
    from .features import curved_horn
    lu, lf, tu, tf = {"nub": (0.24, 0.12, 0.18, 0.15), "grasp3": (0.6, 0.55, 0.19, 0.15),
                      "thumbclaw": (0.52, 0.46, 0.26, 0.22), "wingarm": (0.55, 0.52, 0.18, 0.14)}[style]
    lu, lf = lu * L, lf * L
    E = vadd(S, R(upper_a, (lu, 0, 0)))
    d.box(f"uarm{side}", (lu + 0.06, tu * T, (tu + 0.02) * T), vlerp(S, E, 0.5), ro["main"], up_j, rot=pitch(upper_a))
    d.joint(low_j, up_j, E)
    W = vadd(E, R(lower_a, (lf, 0, 0)))
    d.box(f"farm{side}", (lf + 0.05, tf * T, (tf + 0.01) * T), vlerp(E, W, 0.5), ro["main"], low_j, rot=pitch(lower_a))
    hf = Frame(W, pitch(lower_a + hand_a))
    if style == "nub":
        # winzige Hand mit Fingerstummeln (keine echten Krallen)
        d.box(f"hand{side}", (0.08 * L, 0.15 * T, 0.1 * T), (0.03 * L, 0, 0), ro["dark"], low_j, frame=hf)
        n = max(1, claws)
        for f in range(n):
            dy = (-0.05 + 0.1 * f / (n - 1)) * T if n > 1 else 0.0
            d.box(f"nub{side}{f}", (0.06 * L * claw_len, 0.035 * T, 0.04 * T), (0.09 * L, dy, -0.01), ro["nail"],
                  low_j, frame=hf, lod=LOD_CORE if f in (0, n - 1) else LOD_DETAIL)
    elif style == "grasp3":
        # Mittelhand + 3 lange Finger, in der Seitenansicht gefächert (I kurz, II lang, III mittel)
        d.box(f"hand{side}", (0.16 * L, 0.12 * T, 0.11 * T), (0.07 * L, 0, 0), ro["dark"], low_j, frame=hf)
        d.box(f"elbow{side}", (0.12 * T, 0.18 * T, 0.12 * T), E, ro["dark"], low_j, lod=LOD_DETAIL)
        for f, (fl, fan) in enumerate(((0.16, 22.0), (0.27, 0.0), (0.22, -20.0))):
            ff = Frame(hf.p((0.14 * L, 0, 0)), mmul(hf.r, pitch(fan)))
            fl = fl * L
            d.box(f"fing{side}{f}", (fl, 0.045 * T, 0.05 * T), (fl / 2, 0, 0), ro["dark"], low_j, frame=ff)
            cl = 0.11 * L * claw_len
            d.add(f"fin{side}{f}", "pyramid", (0.05 * T, 0.04 * T, cl), ff.p((fl + cl * 0.4, 0, -0.02)),
                  mmul(ff.r, mmul(pitch(-40), rot_to_dir((1, 0, 0)))), ro["nail"], low_j)
    elif style == "thumbclaw":
        # kräftige Hand, 2 kleine Finger, riesige Daumenkralle (Haken nach unten)
        d.box(f"hand{side}", (0.16 * L, 0.2 * T, 0.15 * T), (0.06 * L, 0, 0), ro["dark"], low_j, frame=hf)
        d.box(f"elbow{side}", (0.18 * T, 0.26 * T, 0.18 * T), E, ro["dark"], low_j, lod=LOD_DETAIL)
        for f in range(2):
            dz = -0.03 * T * f
            lod = LOD_CORE if f == 0 else LOD_DETAIL
            d.box(f"fing{side}{f}", (0.1 * L, 0.05 * T, 0.06 * T), (0.17 * L, s * 0.04 * T * f, dz), ro["dark"],
                  low_j, frame=hf, lod=lod)
            d.add(f"fin{side}{f}", "pyramid", (0.06 * T, 0.05 * T, 0.12 * L), hf.p((0.27 * L, s * 0.04 * T * f, dz)),
                  mmul(hf.r, mmul(pitch(-30), rot_to_dir((1, 0, 0)))), ro["nail"], low_j, lod=lod)
        start = hf.p((0.12 * L, -s * 0.1 * T, 0.02))
        curved_horn(d, f"thumbc{side}", start, hf.dir((1.0, -s * 0.25, 0.25)), 0.5 * L * claw_len, 0.12 * T, segs=2,
                    curve=-45, bend_axis=hf.dir((0, 1, 0)), role=ro["nail"], tip_role=ro["nail"], j=low_j,
                    taper=0.55, collar=False)
    elif style == "wingarm":
        # Hand mit 3 Krallen vorne, Schwungfedern-Fächer nach hinten-unten, Deckfedern-Band
        d.box(f"hand{side}", (0.24 * L, 0.1 * T, 0.1 * T), (0.11 * L, 0, 0), ro["dark"], low_j, frame=hf)
        for f in range(3):
            dz = (0.03 - 0.03 * f) * T
            d.add(f"fin{side}{f}", "pyramid", (0.04 * T, 0.035 * T, 0.12 * L), hf.p((0.27 * L, 0, dz)),
                  mmul(hf.r, mmul(pitch(-45), rot_to_dir((1, 0, 0)))), ro["nail"], low_j,
                  lod=LOD_CORE if f == 1 else LOD_DETAIL)
        n = feathers or 6
        tip = hf.p((0.24 * L, 0, 0))
        for k in range(n):
            t = k / max(1, n - 1)
            p = vlerp(vlerp(E, W, 0.25), tip, t)
            fl = (0.34 + 0.32 * t) * L
            dv = (-0.62 + 0.22 * t, s * 0.1, -0.78)
            end = vadd(p, vmul(dv, fl))
            d.beam(f"wfa{side}{k}", vadd(p, (0, s * 0.02, 0)), end, 0.05, 0.13 * L,
                   ro["feather"] if k % 2 == 0 else ro["feather2"], low_j)
        d.beam(f"wcov{side}", vadd(E, (0, s * 0.05, -0.05)), vadd(tip, (0, s * 0.05, -0.05)), 0.06, 0.16 * L,
               ro["feather2"], low_j)
    return E, W


# ---------------------------------------------------------------- Flügel
def wings(d, shoulder=None, style="membrane", span=3.2, chord=1.1, sweep=8.0, dihedral=6.0, wrist=0.42,
          panels=(4, 5), claws=3, bone=0.12, roles=None, feather_count=7):
    """Flügel links/rechts. Gelenke WingL/R (Schulter), WingTipL/R (Handgelenk).
    style="membrane": Flugsaurier-Flughaut aus gestuften Platten + Knochen an der Vorderkante + 3 Fingerkrallen.
    style="feather":  Federflügel (Archaeopteryx/Microraptor): Knochen + Schwungfedern + Deckfedern.
    span    Länge eines Flügels (Schulter bis Spitze), chord = Flügeltiefe an der Schulter
    sweep   Pfeilung nach hinten (Grad), dihedral = V-Stellung nach oben (Grad)
    wrist   Lage des Handgelenks (Anteil der Spannweite)"""
    ro = dict(dict(bone="g", edge="gd", membrane="gl", membrane2="g", vein="gd", nail="w", feather="gl",
                   feather2="gd", tip="gdd", covert="g"), **(roles or {}))
    if shoulder is None:
        q = d.spine.at_x(d.anchors["shoulder"][0])
        shoulder = (q["pos"][0], 0.45 * q["w"], q["pos"][2] + 0.1 * q["h"])
    for side, s in SIDES:
        S = (shoulder[0], s * abs(shoulder[1]), shoulder[2])
        wf = Frame(S, rot(yaw(sweep * s), roll(dihedral * s)))
        wj, tj = f"Wing{side}", f"WingTip{side}"
        d.joint(wj, "Body", S)
        wl = span * wrist
        W = wf.p((0, s * wl, 0))
        d.joint(tj, wj, W)
        tip = wf.p((-0.15 * chord, s * span, 0))
        # Knochen an der Vorderkante
        d.beam(f"wbone{side}", S, W, bone * 1.2, bone, ro["bone"], wj, up=wf.dir((0, 0, 1)))
        d.beam(f"wfing{side}", W, tip, bone * 0.8, bone * 0.7, ro["bone"], tj, up=wf.dir((0, 0, 1)))
        d.beam(f"wedge{side}", wf.p((0.02, s * 0.05, bone * 0.55)), wf.p((-0.1 * chord, s * (span - 0.1), bone * 0.4)),
               bone * 0.5, 0.03, ro["edge"], tj, up=wf.dir((0, 0, 1)), lod=LOD_DETAIL)
        for k in range(claws):
            d.spike(f"wclaw{side}{k}", 0.05, 0.12, vadd(W, wf.dir((0.03, s * 0.04 * (k - 1), -0.02 + 0.03 * k))),
                    wf.dir((1, s * 0.25 * (k - 1), -0.3)), ro["nail"], tj, lod=LOD_CORE if k == 1 else LOD_DETAIL)
        if style == "membrane":
            ni, no = panels
            slices = [(i / ni * wl, (i + 1) / ni * wl, wj) for i in range(ni)]
            slices += [(wl + i / no * (span - wl), wl + (i + 1) / no * (span - wl), tj) for i in range(no)]
            for i, (y0, y1, jj) in enumerate(slices):
                t = (y0 + y1) / 2 / span
                c = chord * max(0.12, (1 - t) ** 0.8)
                lead = -0.15 * chord * t
                role = ro["membrane"] if i % 2 == 0 else ro["membrane2"]
                d.box(f"wm{side}{i}", (c, y1 - y0 + 0.02, 0.04), wf.p((lead - c / 2, s * (y0 + y1) / 2, 0)), role, jj,
                      rot=wf.r)
                if i % 2 == 1 and i < len(slices) - 1:
                    d.box(f"wv{side}{i}", (c * 0.9, 0.03, 0.05), wf.p((lead - c * 0.48, s * y1, 0.005)), ro["vein"], jj,
                          rot=wf.r, lod=LOD_DETAIL)
        else:
            n = feather_count
            for i in range(n):
                t = (i + 0.5) / n
                y = t * span * 0.98
                jj = wj if y < wl else tj
                fl = chord * (0.75 + 0.5 * t) if t > 0.4 else chord * (0.7 + 0.3 * t)
                lead = -0.15 * chord * t
                fr = Frame(wf.p((lead, s * y, 0)), mmul(wf.r, yaw(s * (-8 + 26 * t))))
                d.box(f"wf{side}{i}", (fl, span / n * 0.9, 0.04), (-fl / 2, 0, 0),
                      ro["feather"] if i % 2 == 0 else ro["feather2"], jj, frame=fr)
                d.box(f"wft{side}{i}", (0.12 * chord, span / n * 0.92, 0.045), (-fl + 0.06 * chord, 0, 0.002),
                      ro["tip"], jj, frame=fr, lod=LOD_DETAIL)
                if i % 2 == 0:
                    d.box(f"wc{side}{i}", (fl * 0.4, span / n * 1.8, 0.05), (-fl * 0.2, 0, 0.03), ro["covert"], jj,
                          frame=fr)
        d.anchors[f"wing_tip_{side}"] = tip
        d.anchors[f"wrist_{side}"] = W


# ---------------------------------------------------------------- Flossen
def flippers(d, front=None, back=None, roles=None):
    """Paddelflossen. front/back: dict(at=(x,y,z) linke Flosse oder None, length, width, sweep, droop) oder False.
    Gelenke FlipperFrontL/R, FlipperBackL/R. Je Flosse 9 Teile (gestufte Paddel, Kante, Fingerknochen)."""
    ro = dict(dict(main="g", edge="gd", trail="gl", bone="bd"), **(roles or {}))
    specs = []
    if front is not False:
        f = dict(dict(at=None, length=1.3, width=0.5, sweep=40.0, droop=18.0), **(front or {}))
        if f["at"] is None:
            q = d.spine.at_x(d.anchors["shoulder"][0])
            f["at"] = (q["pos"][0], 0.45 * q["w"], q["pos"][2] - 0.3 * q["h"])
        specs.append(("Front", f))
    if back is not False:
        b = dict(dict(at=None, length=0.9, width=0.4, sweep=50.0, droop=15.0), **(back or {}))
        if b["at"] is None:
            q = d.spine.at_x(d.anchors["hip"][0])
            b["at"] = (q["pos"][0], 0.42 * q["w"], q["pos"][2] - 0.3 * q["h"])
        specs.append(("Back", b))
    for name, f in specs:
        L, W = f["length"], f["width"]
        for side, s in SIDES:
            A = (f["at"][0], s * abs(f["at"][1]), f["at"][2])
            jn = f"Flipper{name}{side}"
            d.joint(jn, "Body", A)
            fr = Frame(A, rot(yaw(f["sweep"] * s), roll(-f["droop"] * s)))
            steps = ((0.0, 0.28, 0.75, 0.16), (0.28, 0.62, 1.0, 0.12), (0.62, 0.86, 0.75, 0.09), (0.86, 1.0, 0.42, 0.07))
            for i, (y0, y1, wfac, h) in enumerate(steps):
                w = W * wfac
                d.box(f"fl{name[0]}{side}{i}", (w, (y1 - y0) * L + 0.02, h), (-w * 0.35, s * (y0 + y1) / 2 * L, 0),
                      ro["main"], jn, frame=fr)
            d.box(f"fle{name[0]}{side}", (0.07, L * 0.9, 0.1), (W * 0.15, s * L * 0.47, 0.01), ro["edge"], jn, frame=fr)
            d.box(f"flt{name[0]}{side}", (0.06, L * 0.6, 0.08), (-W * 0.85, s * L * 0.5, 0), ro["trail"], jn,
                  frame=fr)
            for k in range(3):
                d.box(f"flb{name[0]}{side}{k}", (0.04, L * 0.55, 0.13), (-W * (0.15 + 0.2 * k), s * L * 0.45, 0.0),
                      ro["bone"], jn, frame=fr, lod=LOD_DETAIL)
