"""Prüft die Angriffs-Rezepte der Hybride (Ersatz für tools/attacks/check.py, das im Repo fehlt).

Aufruf:  python -I -B tools/hybrids/check_attacks.py [Pfad zu AttackRecipes.luau]

Prüft:
- jeder Hybrid aus Config/Hybrids.luau hat einen Eintrag R.<Id> mit normal und bubble und steht in der hybrids-Liste;
  die hybrids-Liste enthält nichts anderes;
- Bubble der Hybride: 6–8 Effekt-Bausteine (die bestehenden 50 dürfen 4–8 haben, Stand 11.12.2026),
  keine Folge eines Hybrids gleich wie eine andere (bei einfachen Arten untereinander nur Warnung),
  kein Baustein doppelt in einer Folge;
- Bausteine aus AttackFxBlocks.GROUP (BattleUIController/AttackFxBlocks.luau), Farben aus Attacks.COLORS,
  Bewegungen/Nachbewegungen/Quellen wie in den bestehenden Rezepten bzw. Choreo.luau;
- hits = Anzahl Bewegungen, wenn move eine Liste ist (nur Warnung).
Exit-Code 1 bei Fehlern.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHARED = ROOT / "src" / "shared"
RECIPES = Path(sys.argv[1]) if len(sys.argv) > 1 else SHARED / "Animations" / "AttackRecipes.luau"
BLOCKS = ROOT / "src" / "client" / "Controllers" / "BattleUIController" / "AttackFxBlocks.luau"
ATTACKS = SHARED / "Animations" / "Attacks.luau"
HYBRIDS = SHARED / "Config" / "Hybrids.luau"

FOLLOWS = {"settle", "shake", "hop", "roar", "recoil", "stomp", "tailFlick", "proud", "spinBack"}
SOURCES = {"mouth", "head", "horn", "tail", "foot", "front", "claw", "wing", "body", "back", "ground"}
FIRST_NEW = 51  # ab diesem Hybrid gilt 6–8 Bausteine


def read(p):
    return p.read_text(encoding="utf-8")


def strings(s):
    return re.findall(r'"([^"]*)"', s)


def field(body, name):
    m = re.search(r"\b" + name + r'\s*=\s*("([^"]*)"|\{([^}]*)\})', body)
    if not m:
        return None
    return [m.group(2)] if m.group(2) is not None else strings(m.group(3))


def main():
    errors, warns = [], []
    src = read(RECIPES)
    entries = {}
    for m in re.finditer(r"^R\.(\w+) = \{\n\tnormal = \{(.*?)\},\n\tbubble = \{(.*?)\},\n\}", src, re.S | re.M):
        if m.group(1) in entries:
            errors.append(f"R.{m.group(1)} doppelt")
        entries[m.group(1)] = (m.group(2), m.group(3))
    n_defs = len(re.findall(r"^R\.\w+ = \{", src, re.M))
    if n_defs != len(entries):
        errors.append(f"{n_defs} R.-Einträge, aber nur {len(entries)} im erwarteten Format (normal/bubble)")

    blocks = set(re.findall(r"(\w+) = \"(?:charge|travel|impact|after)\"", read(BLOCKS)))
    colors_src = read(ATTACKS)
    cm = re.search(r"COLORS\s*=\s*\{(.*?)\n\}", colors_src, re.S)
    colors = set(re.findall(r"^\s*(\w+) = ", cm.group(1), re.M)) if cm else set()
    if not blocks or not colors:
        errors.append("Bausteine oder Farben nicht gefunden (Pfade/Format geändert?)")

    # Bewegungen: alle, die die bestehenden Arten benutzen (Choreo kennt sie)
    old_moves = set()
    for nb, bb in entries.values():
        old_moves.update(field(nb, "move") or [])
        old_moves.update(field(bb, "move") or [])

    hyb_ids = re.findall(r'\{ id = "(\w+)"', read(HYBRIDS))
    lm = re.search(r"local hybrids: \{ \[string\]: boolean \} = \{\}\nfor _, id in \{(.*?)\} do", src, re.S)
    listed = strings(lm.group(1)) if lm else []
    if not lm:
        errors.append("hybrids-Liste nicht gefunden")
    for i, hid in enumerate(hyb_ids, 1):
        if hid not in entries:
            errors.append(f"#{i} {hid}: kein R.{hid}")
        if hid not in listed:
            errors.append(f"#{i} {hid}: fehlt in der hybrids-Liste")
    for hid in listed:
        if hid not in hyb_ids:
            errors.append(f"hybrids-Liste: {hid} ist kein Hybrid aus Config/Hybrids.luau")
    if len(listed) != len(set(listed)):
        errors.append("hybrids-Liste hat doppelte Ids")

    seen = {}
    for rid, (nb, bb) in entries.items():
        fx = field(bb, "fx") or []
        key = tuple(fx)
        if key in seen:
            msg = f"{rid}: gleiche Bubble-Folge wie {seen[key]}: {', '.join(fx)}"
            # Fehler nur, wenn ein Hybrid beteiligt ist; bei einfachen Arten mit 1 Baustein nur Warnung
            (errors if rid in hyb_ids or seen[key] in hyb_ids else warns).append(msg)
        seen.setdefault(key, rid)
        for part, body in (("normal", nb), ("bubble", bb)):
            for b in field(body, "fx") or []:
                if b.split(":")[0] not in blocks:
                    errors.append(f"{rid}.{part}: unbekannter Baustein {b}")
            f = field(body, "follow")
            if f and f[0] not in FOLLOWS:
                errors.append(f"{rid}.{part}: unbekannte Nachbewegung {f[0]}")
        for c in ("color", "color2"):
            v = field(bb, c)
            if v and v[0] not in colors:
                errors.append(f"{rid}.bubble: unbekannte Farbe {v[0]}")
        s = field(bb, "source")
        if s and s[0] not in SOURCES:
            errors.append(f"{rid}.bubble: unbekannte Quelle {s[0]}")
        if rid in hyb_ids:
            idx = hyb_ids.index(rid) + 1
            lo = 6 if idx >= FIRST_NEW else 4
            if not lo <= len(fx) <= 8:
                errors.append(f"#{idx} {rid}: {len(fx)} Bubble-Bausteine (erlaubt {lo}–8)")
            if len(set(b.split(':')[0] for b in fx)) != len(fx):
                errors.append(f"#{idx} {rid}: Baustein doppelt in der Bubble-Folge")
            if idx >= FIRST_NEW:
                for part, body in (("normal", nb), ("bubble", bb)):
                    mv = field(body, "move") or []
                    for m in mv:
                        if m not in old_moves:
                            errors.append(f"#{idx} {rid}.{part}: Bewegung {m} benutzt sonst niemand (Choreo prüfen)")
                    h = re.search(r"\bhits = (\d+)", body)
                    if len(mv) > 1 and h and int(h.group(1)) < len(mv) - 1:
                        warns.append(f"#{idx} {rid}.{part}: {len(mv)} Bewegungen, aber hits = {h.group(1)}")

    print(f"{len(entries)} Rezepte, {len(hyb_ids)} Hybride, {len(listed)} in der hybrids-Liste, "
          f"{len(blocks)} Bausteine, {len(colors)} Farben")
    for w in warns:
        print("WARNUNG", w)
    for e in errors:
        print("FEHLER", e)
    print("OK" if not errors else f"{len(errors)} Fehler")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
