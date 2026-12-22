"""Erzeugt src/shared/Animations/DragonHybridProfiles.luau: Bewegungs-Werte der 120 Fusions-Hybride (Config/DragonHybrids).

Aufruf:  python -B tools/attacks/drachen_hybride.py
Liest die Gelenke aus src/shared/ModelData/Dragons/<Name>.luau. Gleiche Regeln wie tools/attacks/drachen.py: Bodendrachen
schlagen ruhig mit den Flügeln, Zusatzgelenke (zweite Köpfe, Zusatzflügel, Ringe, Bänder ...) schwingen leicht.
Zeigt Gelenke an, für die es keine Regel gibt (sie bleiben starr).
"""
import io
import os
import re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
P = lambda *a: os.path.join(ROOT, *a)
read = lambda p: io.open(p, encoding="utf-8").read()

NAMES = re.findall(r'id = "Hybrid_(\w+)"', read(P("src", "shared", "Config", "DragonHybrids.luau")))
# Gelenke, die Locomotion selbst bewegt
STD = re.compile(r"^(Root|Body|Hips|Chest|Spine\d*|Neck\d*|Head|Jaw|Tail\d*|Wing(Tip)?[LR]|(Leg|Arm|Front|Hind)\w*|Foot\w*|Hand[LR]|Toe\w*|Paw[LR]|Flipper(Front|Back|Hind)?[LR])$")

# Ruhige Haltung, wo der Bauplan allein nicht passt (nach dem Ansehen der Modelle)
OWN = {}
RULES = [  # (Muster, Funktion(Treffer) -> [(Art, Ausschlag, Hz, Phase)])
    (r"H(\d+)Neck(\d*)$", lambda m: [("x", 0.05, 0.27, int(m[1]) * 1.45), ("y", 0.05, 0.19, int(m[1]) * 1.45 + 1)]),
    (r"H(\d+)Head$", lambda m: [("y", 0.12, 0.16, int(m[1]) * 1.45 + 2), ("x", 0.05, 0.27, int(m[1]) * 1.45 + 0.8)]),
    (r"H(\d+)Jaw$", lambda m: [("x", 0.05, 0.27, int(m[1]) * 1.45)]),
    (r"Wing(?!Tip)(\w*?)([LR])\d*$", lambda m: [("f", -0.14 if m[2] == "L" else 0.14, 0, -0.7)]),
    (r"Wing\w*Tip\w*?([LR])\d*$", lambda m: [("f", -0.09 if m[1] == "L" else 0.09, 0, -1.5)]),
    (r"Ear([LR])$", lambda m: [("z", -0.14 if m[1] == "L" else 0.14, 0.5, 0)]),
    (r"(Tail|Fluke|Whip|Tent)\w*?(\d*)$", lambda m: [("y", 0.12, 0.3, -0.7 * int(m[2] or 0))]),
    (r"(Ribbon|Band|Str|Streamer|Scarf|Whisker|Barb|Feeler|Antenna|Tassel|Bell|Lure|Lantern|Pendant)\w*?(\d*)$", lambda m: [("x", 0.1, 0.4, int(m[2] or 0) * 1.2), ("y", 0.08, 0.3, int(m[2] or 0) * 1.9)]),
    (r"(Ring|Halo|Orbit|Gear|Wheel|Disc|SunDisc)\w*$", lambda m: [("y", 0.2, 0.12, 0), ("ty", 0.1, 0.25, 0)]),
    (r"(Moon|Sun|Star|Orb|Pearl|Planet|Smoke|Shard|Float|Mask|Rune|Ball|Comet|Crystal|Cloud|Flame|Spark|Ember)\w*?(\d*)$", lambda m: [("ty", 0.14, 0.25, int(m[2] or 0) * 1.4)]),
    (r"(Fan|Crown|Crest|Hood|Cloak|Cape|Sail|Mane|Quills|Dorsal|Antlers?|Flower|Leaf|Fin|Claw|Pincer|Horn|Scythe|Trunk|Tusk)\w*$", lambda m: [("x", 0.05, 0.3, 0)]),
]

out, offen = [], {}
for n in NAMES:
    p = P("src", "shared", "ModelData", "Dragons", n + ".luau")
    if not os.path.exists(p):
        print("(noch) kein Modell:", n)
        continue
    t = read(p)
    joints = re.findall(r'\{\s*"(\w+)",\s*"\w*",\s*-?[\d.e-]+,\s*-?[\d.e-]+,\s*-?[\d.e-]+\s*\}', t)
    plan = re.search(r'bodyPlan\s*=\s*"(\w+)"', t)[1]
    size = float(re.search(r"size\s*=\s*\{\s*[\d.]+,\s*([\d.]+)", t)[1])
    prof = {}
    if "WingL" in joints and plan not in ("Pterosaur", "Avian") and "gait" not in OWN.get(n, {}):
        small = size < 6
        prof = dict(groundWingBeat=True, wingFlapIdle=0.13 if small else 0.1, wingIdleHz=0.8 if small else 0.5,
                    wingBeatWalk=0.17 if small else 0.13, wingHz=1.1 if small else 0.7, tailWagIdle=0.13)
    prof.update(OWN.get(n, {}))
    extras = []
    for j in dict.fromkeys(joints):
        if STD.match(j):
            continue
        for pat, fn in RULES:
            m = re.match(pat, j)
            if m:
                extras += [(j, *x) for x in fn(m)]
                break
        else:
            offen.setdefault(j, []).append(n)
    f = [f"{k} = {str(v).lower() if isinstance(v, bool) else (chr(34) + v + chr(34) if isinstance(v, str) else v)}" for k, v in prof.items()]
    if extras:
        f.append("extras = { " + ", ".join(f'{{ "{j}", "{k}", {round(a, 3)}, {h}, {round(ph, 2)} }}' for j, k, a, h, ph in extras) + " }")
    if f:
        out.append(f"\t{n} = {{ " + ", ".join(f) + " },")
io.open(P("src", "shared", "Animations", "DragonHybridProfiles.luau"), "w", encoding="utf-8", newline="\n").write("""--!nonstrict
-- ERZEUGT von tools/attacks/drachen_hybride.py aus den Gelenken der Modelle, nicht von Hand ändern.
-- Bewegungs-Werte der Fusions-Hybride (22.12.2026), Form wie Animations/DragonProfiles. Schlüssel = Modell-Name.
return {
""" + "\n".join(out) + "\n}\n")
print(len(out), "Profile; ohne Regel:", offen or "keine")
