#!/usr/bin/env python3
"""
audit.py - Prüfung der Kampfwerte (Agent 36, Balancing-Review).

Liest DinoStats/HybridStats/Balance/Rarities direkt aus den Luau-Dateien und prüft:
1. Spezial-Stärke (power) = Grundstärke der Seltenheit - Effektkosten (+0,1 bei Hybriden).
2. Effekt-Parameter der Spezials passen zur Seltenheitsstufe i (Formeln aus docs/balancing.md 2):
   ArmorPierce 0,35+0,05i · Bleed 4+0,5i s · Stun 1,0+0,1i s · Slow 25 %+2,5 %·i · Weaken 20 %+2,5 %·i ·
   Heal 10 %+1,5 %·i · Shield 35 %+3 %·i · Buff 20 %+3 %·i · EnergySteal 30 %+3 %·i
3. Kampfwert je Dino (Modell wie docs/balancing.md 1: Treffer A²/(A+V), Takt 1,8 s × 100/Tempo,
   Spezial mit Kombo 0,7, Super anteilig, halbe Blocks) gegen einen festen Referenzgegner
   (Gewöhnlich 100/100) und Ausreisser je Seltenheit.
4. Hybride gegen ihre Eltern (gleiches Level): ist der Hybrid stärker als der stärkere Elternteil?

Aufruf: python -I tools/sim/audit.py   (Markdown auf stdout, Rückgabewert 1 bei Parameter-Fehlern)
"""

from __future__ import annotations

import statistics
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from luau_values import load_config  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

PARAM_RULES = {
    "ArmorPierce": {"pct": lambda i: 0.35 + 0.05 * i},
    "Bleed": {"duration": lambda i: 4 + 0.5 * i, "pctOfAttackPerSec": lambda i: 0.06},
    "Stun": {"duration": lambda i: 1.0 + 0.1 * i},
    "Slow": {"pct": lambda i: 0.25 + 0.025 * i, "duration": lambda i: 4},
    "Weaken": {"pct": lambda i: 0.20 + 0.025 * i, "duration": lambda i: 5},
    "Heal": {"pctMaxHp": lambda i: 0.10 + 0.015 * i},
    "Shield": {"pct": lambda i: 0.35 + 0.03 * i, "duration": lambda i: 3},
    "Buff": {"pct": lambda i: 0.20 + 0.03 * i, "duration": lambda i: 6},
    "EnergySteal": {"pct": lambda i: 0.30 + 0.03 * i},
}


def rating(stat: dict, rarity_def: dict, power: float, bonus: dict | None = None) -> float:
    """Relativer Kampfwert gegen einen festen Referenzgegner (Angriff 100, Verteidigung 100)."""
    hp, a, d, sp = stat["hp"], stat["attack"], stat["defense"], stat["speed"]
    if bonus:
        hp *= 1 + bonus.get("hp", 0)
        a *= 1 + bonus.get("attack", 0)
        d *= 1 + bonus.get("defense", 0)
        sp *= 1 + bonus.get("speed", 0)
    ref = 100.0
    interval = min(max(1.8 * 100 / sp, 0.8), 3.0)
    special = power * 0.7 * (1 + 2.5 * rarity_def["comboCircles"] * 6 / 100) * 0.75 / rarity_def["specialChargeSeconds"]
    out = a * a / (a + ref) * (1.025 / interval + special)
    return hp * out * (ref + d) / ref**2


def main() -> int:
    cfg = load_config(ROOT)
    ds, hs = cfg["dinoStats"], cfg["hybridStats"]
    bal = cfg["balance"]
    order = bal["RarityOrder"]
    rdef = {r["id"]: r for r in cfg["rarities"]}
    base_power = bal["Special"]["basePower"]
    cost = bal["Special"]["typeCost"]
    hybrid_bonus = bal["Special"]["hybridPowerBonus"]
    rname = {r["id"]: r["displayName"] for r in cfg["rarities"]}
    errors = 0
    out: list[str] = []
    w = out.append

    # 1 + 2: Spezials
    w("#### Spezial-Stärke und Effekt-Parameter je Seltenheit")
    w("")
    bad = []
    for kind, table in (("Dino", ds), ("Hybrid", hs)):
        for did, s in table.items():
            sp = s["special"]
            i = order.index(s["rarity"])
            expected_power = base_power[s["rarity"]] - cost.get(sp["type"], 0) + (hybrid_bonus if kind == "Hybrid" else 0)
            if abs(sp["power"] - expected_power) > 0.051:
                bad.append(f"| {did} | {kind} | {rname[s['rarity']]} | power | {sp['power']} | {round(expected_power, 2)} |")
            for key, fn in PARAM_RULES.get(sp["type"], {}).items():
                if key in sp["params"]:
                    exp = round(fn(i), 3)
                    got = sp["params"][key]
                    if abs(got - exp) > 0.006:
                        bad.append(f"| {did} | {kind} | {rname[s['rarity']]} | {sp['type']}.{key} | {got} | {exp} |")
    if bad:
        errors += len(bad)
        w("| Id | Art | Seltenheit | Wert | ist | Formel |")
        w("|---|---|---|---|---|---|")
        out.extend(bad)
    else:
        w(f"Alle {len(ds)} Dinos und {len(hs)} Hybride: power und Effekt-Parameter passen zur Seltenheitsstufe.")
    w("")

    # 3: Kampfwert
    rows = {k: rating(s, rdef[s["rarity"]], s["special"]["power"]) for k, s in ds.items()}
    med = {r: statistics.median([rows[k] for k in ds if ds[k]["rarity"] == r]) for r in order}
    w("#### Kampfwert je Seltenheit (Median, Gewöhnlich = 1)")
    w("")
    w("| " + " | ".join(rname[r] for r in order) + " |")
    w("|" + "---|" * len(order))
    w("| " + " | ".join(f"{med[r] / med['Common']:.2f}".replace(".", ",") for r in order) + " |")
    w("")
    w("Grösste Abweichungen innerhalb einer Seltenheit (Modell, ohne Effekte der Spezials):")
    w("")
    w("| Id | Seltenheit | Rolle | Abweichung vom Median | HP / A / V / T |")
    w("|---|---|---|---|---|")
    devs = sorted(ds, key=lambda k: -abs(rows[k] / med[ds[k]["rarity"]] - 1))
    for k in devs[:8]:
        s = ds[k]
        w(f"| {k} | {rname[s['rarity']]} | {s['role']} | {(rows[k] / med[s['rarity']] - 1) * 100:+.1f} % | {s['hp']} / {s['attack']} / {s['defense']} / {s['speed']} |".replace(".", ","))
    for k in ("Shonisaurus", "Megalodon", "TyrannosaurusRex", "Brachiosaurus"):
        if k in ds:
            s = ds[k]
            w(f"| {k} (geprüft) | {rname[s['rarity']]} | {s['role']} | {(rows[k] / med[s['rarity']] - 1) * 100:+.1f} % | {s['hp']} / {s['attack']} / {s['defense']} / {s['speed']} |".replace(".", ","))
    w("")

    # 4: Hybride gegen Eltern
    w("#### Hybride gegen ihre Eltern (gleiches Level)")
    w("")
    worse = []
    better = 0
    for h in cfg["hybrids"]:
        st = hs[h["id"]]
        p = st["passive"]
        bonus = p["params"].get("stats") if p["type"] == "StatBonus" else None
        hr = rating(st, rdef[st["rarity"]], st["special"]["power"], bonus)
        pa, pb = h["parents"]
        best = max((pa, pb), key=lambda x: rows[x])
        ratio = hr / rows[best]
        if ratio < 1:
            worse.append((h["id"], st["rarity"], best, ds[best]["rarity"], ratio, ds[pa]["rarity"], ds[pb]["rarity"]))
        else:
            better += 1
    w(f"{better} von {len(cfg['hybrids'])} Hybriden sind stärker als ihr stärkerer Elternteil (Kampfwert-Modell, StatBonus eingerechnet, Mechanik-Passive nicht).")
    w("Schwächer als ein Elternteil (die Fusion verbraucht den stärkeren Dino und gibt einen schwächeren zurück):")
    w("")
    w("| Hybrid | Seltenheit | stärkerer Elternteil | dessen Seltenheit | Hybrid / Elternteil |")
    w("|---|---|---|---|---|")
    for hid, hr_, best, br, ratio, ra, rb in sorted(worse, key=lambda t: t[4]):
        w(f"| {hid} | {rname[hr_]} | {best} | {rname[br]} | {ratio:.2f} |".replace(".", ","))
    w("")
    sys.stdout.reconfigure(encoding="utf-8")
    print("\n".join(out))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
