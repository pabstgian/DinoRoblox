#!/usr/bin/env python3
"""
audit.py - Prüfung der Kampfwerte (Agent 36, Balancing-Review; Hybride ×1,5–2 seit 07.12.2026).

Liest DinoStats/HybridStats/Balance/Rarities direkt aus den Luau-Dateien und prüft:
1. Spezial-Stärke (power) = Grundstärke der Seltenheit - Effektkosten (+0,1 bei Hybriden).
2. Effekt-Parameter der Spezials passen zur Seltenheitsstufe i (Formeln aus docs/balancing.md 2):
   ArmorPierce 0,35+0,05i · Bleed 4+0,5i s · Stun 1,0+0,1i s · Slow 25 %+2,5 %·i · Weaken 20 %+2,5 %·i ·
   Heal 10 %+1,5 %·i · Shield 35 %+3 %·i · Buff 20 %+3 %·i · EnergySteal 30 %+3 %·i
3. Kampfwert je Dino (Modell wie docs/balancing.md 1: Treffer A²/(A+V), Takt 1,8 s × 100/Tempo,
   Spezial mit Kombo 0,7, Super anteilig, halbe Blocks) gegen einen festen Referenzgegner
   (Gewöhnlich 100/100) und Ausreisser je Seltenheit.
4. Hybride gegen ihre Eltern (gleiches Level): Faktor Kampfwert Hybrid / stärkerer Elternteil für alle 50.
   Designer-Entscheid 07.12.2026: jeder Hybrid ×1,5 bis ×2,0. Unter ×1,0 = Fehler, ausserhalb ×1,5–2,0 = Warnung.
5. Referenzwerte für Data.getCombatRating (Luau), zum Vergleich in Studio.

Der Kampfwert ist dieselbe Formel wie Balance.getCombatRating / Data.getCombatRating in
src/shared/Data/Balance.luau (Modell-Konstanten aus Balance.CombatRating und Balance.Battle, Rechen-Reihenfolge gleich,
damit beide dieselbe Zahl liefern):

    HP, A, V, T  = Basiswerte × (1 + StatBonus-Passiv); T zusätzlich × Fossil-Tempo-Faktor
    Takt         = clamp(baseInterval × 100 / T, minAttackInterval, maxAttackInterval)
    Krit         = 1 + baseCritChance × (critMultiplier − 1)
    Spezial      = power × comboFactor × (1 + superMultiplier × Kreise × superPointsPerCircle / superBarPoints)
                   × blockFactor / Ladezeit
    Kampfwert(1) = HP × A × A / (A + refDefense) × (Krit / Takt + Spezial) × (refAttack + V) / refAttack²
    Kampfwert    = Kampfwert(1) × m³,  m = Level-Faktor × (1 + Varianten-Bonus) × Fossil-Faktor

Aufruf: python -I tools/sim/audit.py
(Markdown auf stdout, Rückgabewert 1 bei Parameter-Fehlern oder wenn ein Hybrid schwächer als ein Elternteil ist)
"""

from __future__ import annotations

import statistics
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from luau_values import LuauModule, load_config  # noqa: E402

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

#: Zielbereich des Faktors Hybrid / stärkerer Elternteil (Designer-Entscheid 07.12.2026).
HYBRID_TARGET = (1.5, 2.0)

_balance_module: LuauModule | None = None


def _balance() -> LuauModule:
    global _balance_module
    if _balance_module is None:
        _balance_module = LuauModule(ROOT / "src" / "shared" / "Data" / "Balance.luau")
    return _balance_module


def _model() -> dict:
    """Balance.CombatRating (Modell-Konstanten) und Balance.Battle (Takt-Grenzen, Krit) aus Balance.luau."""
    return {"model": _balance().field("Balance", "CombatRating"), "battle": _balance().field("Balance", "Battle")}


def rating(stat: dict, rarity_def: dict, power: float, bonus: dict | None = None, model: dict | None = None) -> float:
    """Kampfwert auf Level 1 (Balance.combatRating). Reihenfolge der Rechenschritte wie in Luau."""
    mb = model or _model()
    m, b = mb["model"], mb["battle"]
    bonus = bonus or {}
    hp = stat["hp"] * (1 + bonus.get("hp", 0))
    a = stat["attack"] * (1 + bonus.get("attack", 0))
    d = stat["defense"] * (1 + bonus.get("defense", 0))
    sp = stat["speed"] * (1 + bonus.get("speed", 0))
    interval = min(max(m["baseInterval"] * 100 / sp, b["minAttackInterval"]), b["maxAttackInterval"])
    crit = 1 + b["baseCritChance"] * (b["critMultiplier"] - 1)
    special = (
        power
        * m["comboFactor"]
        * (1 + m["superMultiplier"] * rarity_def["comboCircles"] * m["superPointsPerCircle"] / m["superBarPoints"])
        * m["blockFactor"]
        / rarity_def["specialChargeSeconds"]
    )
    out = a * a / (a + m["referenceDefense"]) * (crit / interval + special)
    return hp * out * (m["referenceAttack"] + d) / (m["referenceAttack"] * m["referenceAttack"])


def stat_bonus(entry: dict) -> dict | None:
    p = entry.get("passive")
    if p and p["type"] == "StatBonus":
        return p["params"].get("stats")
    return None


def combat_rating(cfg: dict, did: str, level: float = 1, variant: str = "None", fossilized: bool = False, model: dict | None = None) -> float | None:
    """Wie Balance.getCombatRating(id, level, variant, fossilized) in Luau. None bei unbekannter ID."""
    entry = cfg["dinoStats"].get(did) or cfg["hybridStats"].get(did)
    if entry is None:
        return None
    rdef = {r["id"]: r for r in cfg["rarities"]}.get(entry["rarity"])
    if rdef is None:
        return None
    bal = cfg["balance"]
    bonus = stat_bonus(entry) if did in cfg["hybridStats"] else None
    lvl = min(max(int(level // 1), 1), bal["Level"]["max"])
    level_factor = 1 + bal["Level"]["perLevel"] * (lvl - 1)
    variant_factor = 1 + bal["VariantStatBonus"].get(variant, 0)
    fossil_factor = 1
    speed_factor = 1
    if fossilized:
        fossil = cfg["leveling"]["fossilize"]
        fossil_factor = fossil["statMultiplier"]
        if fossil.get("affectsSpeed") is True:
            speed_factor = fossil_factor
    m = level_factor * variant_factor * fossil_factor
    stats = {"hp": entry["hp"], "attack": entry["attack"], "defense": entry["defense"], "speed": entry["speed"] * speed_factor}
    return rating(stats, rdef, entry["special"]["power"], bonus, model) * m * m * m


def fmt(x: float, digits: int = 2) -> str:
    return f"{x:.{digits}f}".replace(".", ",")


def main() -> int:
    cfg = load_config(ROOT)
    model = _model()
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
    rows = {k: combat_rating(cfg, k, model=model) for k in ds}
    hrows = {k: combat_rating(cfg, k, model=model) for k in hs}
    med = {r: statistics.median([rows[k] for k in ds if ds[k]["rarity"] == r]) for r in order}
    w("#### Kampfwert je Seltenheit (Median, Gewöhnlich = 1)")
    w("")
    w("| | " + " | ".join(rname[r] for r in order) + " |")
    w("|---|" + "---|" * len(order))
    w("| Dinos | " + " | ".join(fmt(med[r] / med["Common"]) for r in order) + " |")
    hmed = {}
    for r in order:
        vals = [hrows[k] for k in hs if hs[k]["rarity"] == r]
        hmed[r] = statistics.median(vals) if vals else None
    w("| Hybride | " + " | ".join(fmt(hmed[r] / med["Common"]) if hmed[r] else "–" for r in order) + " |")
    w("| Anzahl Hybride | " + " | ".join(str(sum(1 for k in hs if hs[k]["rarity"] == r)) for r in order) + " |")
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
    lo, hi = HYBRID_TARGET
    w("#### Hybride gegen ihre Eltern (gleiches Level)")
    w("")
    w(f"Faktor = Kampfwert des Hybrids / Kampfwert des stärkeren Elternteils (StatBonus eingerechnet, Mechanik-Passive nicht). "
      f"Ziel ×{fmt(lo, 1)} bis ×{fmt(hi, 1)}. Stärkewert-Faktor = (Kampfwert / Median der normalen Dinos gleicher Seltenheit)^(1/3), "
      f"so rechnet das Matchmaking (Balance.hybridStrengthFactor).")
    w("")
    table = []
    for h in cfg["hybrids"]:
        hid = h["id"]
        st = hs[hid]
        pa, pb = h["parents"]
        best = max((pa, pb), key=lambda x: rows[x])
        ratio = hrows[hid] / rows[best]
        weaker = min(hrows[hid] / rows[pa], hrows[hid] / rows[pb])
        strength = (hrows[hid] / med[st["rarity"]]) ** (1 / 3)
        table.append((hid, st, pa, pb, best, ratio, weaker, strength))
    table.sort(key=lambda t: t[5])
    w("| Hybrid | Seltenheit | Eltern (Seltenheit) | stärkerer Elternteil | HP / A / V / T | power | Faktor | Stärkewert-Faktor |")
    w("|---|---|---|---|---|---|---|---|")
    for hid, st, pa, pb, best, ratio, weaker, strength in table:
        flag = " ⚠" if ratio < lo or ratio > hi else ""
        w(f"| {hid} | {rname[st['rarity']]} | {pa} ({rname[ds[pa]['rarity']]}), {pb} ({rname[ds[pb]['rarity']]}) | {best} | "
          f"{st['hp']} / {st['attack']} / {st['defense']} / {st['speed']} | {fmt(st['special']['power'], 1)} | {fmt(ratio)}{flag} | {fmt(strength, 3)} |")
    w("")
    factors = [t[5] for t in table]
    below = [t for t in table if t[6] < 1]
    outside = [t for t in table if t[5] < lo or t[5] > hi]
    strengths = [t[7] for t in table]
    if below:
        errors += len(below)
        w(f"**FEHLER:** {len(below)} von {len(table)} Hybriden sind schwächer als ein Elternteil: "
          + ", ".join(f"{t[0]} (×{fmt(t[6])})" for t in below) + ".")
    else:
        w(f"Kein Hybrid ist schwächer als ein Elternteil (alle {len(table)} über ×1,0 gegen beide Eltern).")
    w(f"Faktor gegen den stärkeren Elternteil: Min ×{fmt(min(factors))}, Median ×{fmt(statistics.median(factors))}, Max ×{fmt(max(factors))}.")
    if outside:
        w(f"Warnung: {len(outside)} ausserhalb ×{fmt(lo, 1)}–{fmt(hi, 1)}: " + ", ".join(f"{t[0]} (×{fmt(t[5])})" for t in outside) + ".")
    else:
        w(f"Alle im Ziel ×{fmt(lo, 1)}–{fmt(hi, 1)}.")
    w(f"Stärkewert-Faktor (Matchmaking): Min {fmt(min(strengths), 3)}, Median {fmt(statistics.median(strengths), 3)}, Max {fmt(max(strengths), 3)} "
      f"(Ersatzwert Balance.HybridStrengthFactor = {fmt(bal['HybridStrengthFactor'], 3)}).")
    w("")

    # 5: Referenzwerte für Studio
    w("#### Referenzwerte Data.getCombatRating (Studio-Vergleich)")
    w("")
    w("| Aufruf | Wert |")
    w("|---|---|")
    samples = [
        ("Velociraptor", 1, "None", False),
        ("TyrannosaurusRex", 1, "None", False),
        ("Rexatops", 1, "None", False),
        ("Ankylotops", 1, "None", False),
        ("Raptorex", 250, "Gold", False),
        ("TyrannosaurusRex", 999, "Rainbow", True),
    ]
    for did, lvl, var, fos in samples:
        val = combat_rating(cfg, did, lvl, var, fos, model)
        w(f'| `Data.getCombatRating("{did}", {lvl}, "{var}", {str(fos).lower()})` | {val:.6f} |')
    w("")

    sys.stdout.reconfigure(encoding="utf-8")
    print("\n".join(out))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
