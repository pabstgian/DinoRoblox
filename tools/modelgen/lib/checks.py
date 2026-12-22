"""Prüfungen für build.py. validate(d) -> Liste von (stufe, text), stufe = "FEHLER" oder "WARNUNG"."""
from .core import LOD_CORE
from .palette import ROLES

MIN_PARTS, MAX_PARTS = 150, 250

# Pflicht-Gelenke je Bauplan (Animationen verlassen sich darauf)
REQUIRED = {
    "_all": ("Root", "Body", "Head", "Jaw", "Tail1"),
    "BigTheropod": ("Neck", "LegUpperL", "LegUpperR", "LegLowerL", "LegLowerR", "FootL", "FootR", "ArmUpperL",
                    "ArmUpperR"),
    "Raptor": ("Neck", "LegUpperL", "LegUpperR", "LegLowerL", "LegLowerR", "FootL", "FootR", "ArmUpperL",
               "ArmUpperR"),
    "Ornithopod": ("Neck", "LegUpperL", "LegUpperR", "FootL", "FootR"),
    "Sauropod": ("Neck", "LegUpperL", "LegUpperR", "FrontUpperL", "FrontUpperR"),
    "Ceratopsian": ("Neck", "LegUpperL", "LegUpperR", "FrontUpperL", "FrontUpperR"),
    "Armored": ("Neck", "LegUpperL", "LegUpperR", "FrontUpperL", "FrontUpperR"),
    "Pterosaur": ("Neck", "WingL", "WingR", "WingTipL", "WingTipR"),
    "MarineReptile": ("FlipperFrontL", "FlipperFrontR"),
    "Sprawler": ("Neck", "LegUpperL", "LegUpperR", "FrontUpperL", "FrontUpperR"),
    "Avian": ("Neck", "WingL", "WingR", "LegUpperL", "LegUpperR", "FootL", "FootR"),
    "Other": (),
}
PLANS = tuple(k for k in REQUIRED if k != "_all")


def validate(d):
    msgs = []
    n = d.count()
    if not (MIN_PARTS <= n <= MAX_PARTS):
        msgs.append(("FEHLER", f"{n} Teile – erlaubt {MIN_PARTS}..{MAX_PARTS}"))
    missing = [r for r in ROLES if r not in d.palette]
    if missing:
        msgs.append(("FEHLER", f"Palette ohne Rollen {missing}"))
    unused = [r for r in ROLES if r not in d.roles_used()]
    if unused:
        msgs.append(("FEHLER", f"Farbrollen nicht genutzt: {unused} (jeder Dino nutzt alle 11 Rollen)"))
    for p in d.parts:
        if p.joint not in d.joints:
            msgs.append(("FEHLER", f"Teil {p.name}: Gelenk '{p.joint}' existiert nicht"))
        if p.role not in d.palette:
            msgs.append(("FEHLER", f"Teil {p.name}: unbekannte Rolle '{p.role}'"))
    clash = sorted({p.name for p in d.parts} & set(d.joints))
    if clash:
        msgs.append(("FEHLER", f"Teilnamen gleich wie Gelenk-Namen: {clash} (Gelenk-Namen sind reserviert)"))
    core_by_joint = {}
    for p in d.parts:
        if p.lod <= LOD_CORE:
            core_by_joint[p.joint] = core_by_joint.get(p.joint, 0) + 1
    for jn in d.joint_order:
        if jn != "Root" and core_by_joint.get(jn, 0) == 0:
            msgs.append(("FEHLER", f"Gelenk {jn} hat kein Kern-Teil (LOD 1) – braucht mindestens eins"))
    for jn in d.joint_order:
        j = d.joints[jn]
        if j.parent and j.parent not in d.joints:
            msgs.append(("FEHLER", f"Gelenk {jn}: Eltern {j.parent} fehlt"))
    lo, hi = d.bbox()
    if abs(lo[2]) > 0.002:
        msgs.append(("FEHLER", f"steht nicht auf dem Boden (tiefster Punkt z={lo[2]:.3f})"))
    if d.plan not in PLANS:
        msgs.append(("FEHLER", f"Unbekannter Bauplan '{d.plan}' – erlaubt: {', '.join(PLANS)}"))
    req = REQUIRED["_all"] + REQUIRED.get(d.plan, ())
    miss_j = [j for j in req if j not in d.joints]
    if miss_j:
        msgs.append(("FEHLER", f"Pflicht-Gelenke für {d.plan} fehlen: {miss_j}"))
    h, length, width = hi[2] - lo[2], hi[0] - lo[0], hi[1] - lo[1]
    if h < 1.0 or h > 7.0:
        msgs.append(("WARNUNG", f"Höhe {h:.2f} Einheiten ungewöhnlich (Rex 3.75) – base_scale prüfen"))
    if max(length, width) > 14:
        msgs.append(("WARNUNG", f"Länge/Breite {max(length, width):.2f} Einheiten sehr gross (Rex 8.9)"))
    nl = sum(1 for p in d.parts if p.name.endswith("L") or p.joint.endswith("L"))
    nr = sum(1 for p in d.parts if p.name.endswith("R") or p.joint.endswith("R"))
    if abs(nl - nr) > 2:
        msgs.append(("WARNUNG", f"Links/Rechts ungleich: {nl} L-Teile, {nr} R-Teile"))
    low = d.count(1)
    if low > 160:
        msgs.append(("WARNUNG", f"detail=low hat noch {low} Teile – mehr Kleinteile als LOD_DETAIL markieren"))
    return msgs
