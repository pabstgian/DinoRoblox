#!/usr/bin/env python3
"""
progression.py - deterministische Fortschritts-Simulation (Agent 36, Balancing-Review).

Liest alle Werte direkt aus den Luau-Dateien (src/shared/Config/*.luau, src/shared/Data/*.luau)
über luau_values.py. Keine Zahlen von Hand kopiert: Wer einen Wert in der Config ändert und das
Skript neu laufen lässt, bekommt neue Tabellen.

Deterministisch: Es wird nicht gewürfelt. Gerechnet wird mit Erwartungswerten (Poisson-Modell):
- "Zeit bis zur ersten Karte einer Seltenheit" = Median: der Zeitpunkt, an dem die Hälfte der
  Spieler dieses Typs mindestens eine solche Karte hat (kumulierte Rate = ln 2).
- Lexikon: erwartete Zahl gefundener Arten / Plätze (1 - e^-λ je Art bzw. Art × Variante).
- Hybride: erwartete Zahl, für die beide Eltern (in genügend Exemplaren) da sind und die
  Fossilien reichen.

Spielertypen: Gelegenheit 30 Min./Tag, Normal 2 Std./Tag, Hardcore 6 Std./Tag,
jeweils ohne Käufe und mit Gamepass "2× Glück". Annahmen stehen in ASSUMPTIONS (unten) und
werden in der Ausgabe mitgedruckt.

Aufruf (aus dem Projektordner):
    python -I tools/sim/progression.py                 # Tabellen als Markdown auf stdout
    python -I tools/sim/progression.py --write-doc     # ersetzt den Abschnitt in docs/balancing.md
                                                       # zwischen <!-- SIM:START --> und <!-- SIM:END -->
    python -I tools/sim/progression.py --companion-cap 1000   # Sensitivität Begleiter-Deckel
    python -I tools/sim/progression.py --draw-share 0.7       # mehr Ziehen, weniger Kämpfen
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from luau_values import load_config  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

# ---------------------------------------------------------------------------
# Annahmen (nicht in der Config, darum hier; alle in der Ausgabe genannt)
# ---------------------------------------------------------------------------
ASSUMPTIONS = {
    # Anteil der Spielzeit am Portal (Rest: Kämpfe 1v1). Glück gibt es nur aus Siegen.
    "draw_share": 0.5,
    # Dauer eines 1v1 samt Suche, Vorlauf und Ergebnis (Kampf selbst ca. 80 s, docs/balancing.md 9;
    # 150 s wie in docs/systeme/Leveling.md).
    "battle_cycle_seconds": 150.0,
    # Siegquote bei fairem Matchmaking (Stärkewert proportional zur Kampfkraft).
    "win_rate": 0.5,
    # Verkaufen: alle N Karten ist das Inventar voll, Verkaufen per Filter dauert so lange (s).
    "sell_overhead_seconds": 15.0,
    # Plätze, die dauerhaft belegt sind (Team, Begleiter, Eltern für Hybride, Lieblinge).
    "kept_slots": 15,
    # Verkauft wird alles bis einschliesslich dieser Seltenheit. Seit der Fehler-Runde 07.12.2026 bringen
    # Gewöhnlich bis Selten 0 Fossilien; Episch-Doppelte (40) werden verkauft, Legendär und seltener behalten.
    "sell_up_to": "Epic",
    # Simulierte Tage mit vollem Modell; danach nur noch Glück und Zieh-Raten (für Mythisch/Secret).
    "horizon_days": 365,
    "extrapolate_days": 365 * 2000,
    # Zieh-Blöcke pro Tag (jeder Block geht an das Portal mit den meisten neuen Arten pro Zug).
    "chunks_per_day": 8,
}

PLAYERS = [
    ("Gelegenheit", 30),
    ("Normal", 120),
    ("Hardcore", 360),
]

REPORT_DAYS = (1, 7, 30, 90)
LEVEL_DAYS = (1, 7, 30, 90, 180, 365)
LEVEL_TARGETS = (10, 50, 100, 250, 500, 999)


# ---------------------------------------------------------------------------
# Formatierung (deutsch: Dezimalkomma, Apostroph als Tausendertrennung)
# ---------------------------------------------------------------------------
def fmt_int(x: float) -> str:
    s = f"{int(round(x)):,}".replace(",", "'")
    return s


def fmt_num(x: float, digits: int = 1) -> str:
    if abs(x) >= 1000:
        return fmt_int(x)
    s = f"{x:.{digits}f}".replace(".", ",")
    if "," in s:
        s = s.rstrip("0").rstrip(",")
    return s


def fmt_pct(x: float) -> str:
    p = x * 100
    if p == 0:
        return "0 %"
    if p >= 10:
        return f"{fmt_num(p, 0)} %"
    if p >= 1:
        return f"{fmt_num(p, 1)} %"
    if p >= 0.01:
        return f"{fmt_num(p, 2)} %"
    return f"{p:.1e} %".replace(".", ",")


def fmt_duration_play(hours: float) -> str:
    if hours < 1 / 60:
        return "< 1 Min."
    if hours < 1:
        return f"{fmt_num(hours * 60, 0)} Min."
    if hours < 100:
        return f"{fmt_num(hours, 1)} Std."
    return f"{fmt_int(hours)} Std."


def fmt_days(days: float) -> str:
    if days <= 1:
        return "Tag 1"
    if days < 365:
        return f"Tag {fmt_int(math.ceil(days))}"
    years = days / 365
    if years < 100:
        text = fmt_num(years, 1)
        return f"≈ {text} Jahr" if text == "1" else f"≈ {text} Jahre"
    return f"≈ {fmt_int(years)} Jahre"


# ---------------------------------------------------------------------------
# Spielregeln aus der Config
# ---------------------------------------------------------------------------
class Game:
    def __init__(self, cfg: dict, companion_cap: float | None = None):
        self.cfg = cfg
        self.rarities = [r["id"] for r in cfg["rarities"]]
        self.rarity_def = {r["id"]: r for r in cfg["rarities"]}
        self.non_common = self.rarities[1:]
        L = cfg["luck"]
        self.base_luck = L["baseLuck"]
        self.luck_per_win = L["luckPerWin"]
        self.max_earned = L["maxEarnedLuck"]
        self.max_companion_luck = L["maxCompanionLuck"]
        self.max_total = L["maxTotalLuck"]
        self.streak_tiers = sorted(L["streakTiers"], key=lambda t: t["wins"])
        self.pass_mult = L["gamepassMultiplier"]
        self.potion_mult = L["potion"]["multiplier"]
        self.potion_minutes = L["potion"]["durationSeconds"] / 60
        self.companion_luck = L["companionLuck"]
        self.exponent = L["rarityExponent"]
        self.cap = L["rarityMaxProbability"]
        self.max_non_common = L["maxNonCommonShare"]
        self.one_in = {r: self.rarity_def[r]["oneIn"] for r in self.rarities}

        comp = cfg["companions"]
        self.companion_slots = comp["freeSlots"]
        self.companion_cap = comp["maxLuckBonus"] if companion_cap is None else companion_cap

        D = cfg["draw"]
        self.cooldown = D["cooldownSeconds"]
        self.inventory_slots = D["inventory"]["startSlots"]

        E = cfg["economy"]
        self.eco = E
        self.fusion_cost = E["fusionCost"] * cfg["lab"]["costMultiplier"]

        # Varianten (feste Chancen, ein Wurf)
        self.variant_q = {}
        rest = 1.0
        for v in cfg["variants"]:
            if v.get("oneIn"):
                self.variant_q[v["id"]] = 1 / v["oneIn"]
                rest -= 1 / v["oneIn"]
        self.variant_q["None"] = rest
        self.variant_ids = [v["id"] for v in cfg["variants"]]

        # Dinos, Pools
        ds = cfg["dinoStats"]
        self.dino_rarity = {k: v["rarity"] for k, v in ds.items()}
        self.portals = []
        self.pool = {}  # portal -> rarity -> [ids]
        for p in cfg["portals"]:
            pid = p["id"]
            self.portals.append(pid)
            by = {r: [] for r in self.rarities}
            for did in p["dinoIds"]:
                by[ds[did]["rarity"]].append(did)
            self.pool[pid] = by
        self.dino_ids = [d for p in self.portals for r in self.rarities for d in self.pool[p][r]]
        self.dino_portal = {d: p for p in self.portals for r in self.rarities for d in self.pool[p][r]}

        # Hybride
        self.hybrids = [(h["id"], h["parents"][0], h["parents"][1]) for h in cfg["hybrids"]]
        self.hybrid_rarity = {k: v["rarity"] for k, v in cfg["hybridStats"].items()}

        # Leveln
        lv = cfg["leveling"]
        self.max_level = lv["maxLevel"]
        c = lv["xpCurve"]
        self.cum_xp = [0.0, 0.0]  # cum_xp[level] = Gesamt-XP bis Level
        for n in range(1, self.max_level):
            need = max(1, math.floor(c["baseXp"] + c["growth"] * n ** c["exponent"]))
            self.cum_xp.append(self.cum_xp[-1] + need)

        # Saison-Pass
        sp = cfg["seasonPass"]
        self.sp = sp
        self.season_days = sp["seasonLengthDays"]
        self.tier_cum = [0]
        for t in range(1, sp["tierCount"] + 1):
            self.tier_cum.append(self.tier_cum[-1] + sp["xpPerTier"]["baseXp"] + sp["xpPerTier"]["growth"] * (t - 1))

        self.balance = cfg["balance"]

    # --- Glück --------------------------------------------------------------
    def probabilities(self, luck: float) -> dict:
        """Wie Luck.rarityProbabilities (Pack-Faktor schon in `luck`)."""
        g = min(max(luck, 1.0), self.max_total * 100)
        res = {}
        s = 0.0
        for r in self.non_common:
            p = min(g ** self.exponent[r] / self.one_in[r], self.cap[r])
            res[r] = p
            s += p
        if s > self.max_non_common:
            k = self.max_non_common / s
            for r in res:
                res[r] *= k
            s = self.max_non_common
        res["Common"] = max(1 - s, 0.0)
        return res

    def streak_distribution(self, win_rate: float) -> list[tuple[float, float]]:
        """Stationäre Verteilung der Siegesserie: P(Serie >= k) = w^k."""
        out = []
        prev_mult, prev_thr = 1.0, 0
        for tier in self.streak_tiers:
            weight = win_rate ** prev_thr - win_rate ** tier["wins"]
            out.append((prev_mult, weight))
            prev_mult, prev_thr = tier["multiplier"], tier["wins"]
        out.append((prev_mult, win_rate ** prev_thr))
        return out

    def expected_probabilities(self, additive: float, multiplier: float, win_rate: float, extra: float = 1.0) -> dict:
        acc = {r: 0.0 for r in self.rarities}
        for m, wt in self.streak_distribution(win_rate):
            total = min(max(additive * m * multiplier, 1.0), self.max_total)
            for r, p in self.probabilities(total * extra).items():
                acc[r] += wt * p
        return acc

    def companion_bonus(self, owned_by_rarity: dict) -> tuple[float, float]:
        """(gedeckeltes, ungedeckeltes) Begleiter-Glück der besten `freeSlots` Dinos.
        owned_by_rarity: erwartete Anzahl Exemplare je Seltenheit (Poisson)."""
        order = list(reversed(self.rarities))  # selten -> häufig
        cum = []
        total = 0.0
        for r in order:
            total += owned_by_rarity.get(r, 0.0)
            cum.append((r, total))
        luck = 0.0
        for k in range(1, self.companion_slots + 1):
            prev = 0.0
            for r, lam in cum:
                p_at_least = poisson_tail(lam, k)
                luck += self.companion_luck[r] * (p_at_least - prev)
                prev = p_at_least
        return min(luck, self.companion_cap, self.max_companion_luck), luck

    # --- Leveln -------------------------------------------------------------
    def level_for_xp(self, xp: float) -> int:
        lo, hi = 1, self.max_level
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if self.cum_xp[mid] <= xp:
                lo = mid
            else:
                hi = mid - 1
        return lo

    def tier_for_xp(self, xp: float) -> int:
        t = 0
        while t < self.sp["tierCount"] and self.tier_cum[t + 1] <= xp:
            t += 1
        return t

    # --- Wirtschaft ---------------------------------------------------------
    def sell_value_per_card(self, probs: dict, sell_up_to: str) -> float:
        limit = self.rarities.index(sell_up_to)
        vmult = sum(self.variant_q[v] * self.eco["variantSellMultiplier"][v] for v in self.variant_q)
        return sum(probs[r] * self.eco["sellPrice"][r] for r in self.rarities[: limit + 1]) * vmult


def poisson_tail(lam: float, k: int) -> float:
    """P(N >= k) für N ~ Poisson(lam)."""
    if k <= 0:
        return 1.0
    if lam <= 0:
        return 0.0
    if lam > 50 + 10 * k:
        return 1.0
    term = math.exp(-lam)
    cdf = term
    for j in range(1, k):
        term *= lam / j
        cdf += term
    return max(0.0, 1.0 - cdf)


# ---------------------------------------------------------------------------
# Simulation eines Spielertyps
# ---------------------------------------------------------------------------
class Result:
    def __init__(self):
        self.first_median_day = {}  # Seltenheit -> Kalendertag (Median), inf wenn nie
        self.first_median_hours = {}  # Spielstunden
        self.first_variant_day = {}
        self.first_variant_hours = {}
        self.share_after = {}  # (Seltenheit, Tag) -> Anteil der Spieler mit >= 1
        self.lexicon = {}  # Tag -> dict
        self.level = {}  # Tag -> Level
        self.level_day = {}  # Ziel-Level -> Tag
        self.balance = {}  # Tag -> Fossilien
        self.income = {}  # Tag -> dict pro Tag
        self.luck = {}  # Tag -> Gesamtglück (ohne Serie)
        self.luck_cap_day = math.inf
        self.companion_cap_day = math.inf
        self.companion = {}
        self.season_tier = []  # erreichte Stufe am Ende jeder Saison
        self.cards_per_hour = 0.0
        self.inventory_full_minutes = 0.0
        self.hybrid_blocked = 0
        self.fusions = {}


def simulate(game: Game, minutes_per_day: float, luck_pass: bool, a: dict) -> Result:
    res = Result()
    w = a["win_rate"]
    draw_min = minutes_per_day * a["draw_share"]
    battle_min = minutes_per_day - draw_min
    battles_per_day = battle_min * 60 / a["battle_cycle_seconds"]
    free_slots = max(game.inventory_slots - a["kept_slots"], 1)
    sec_per_card = game.cooldown + a["sell_overhead_seconds"] / free_slots
    cards_per_day = draw_min * 60 / sec_per_card
    res.cards_per_hour = 3600 / sec_per_card
    res.inventory_full_minutes = free_slots * game.cooldown / 60

    xp_per_battle = w * game.eco["xpPerWin"] + (1 - w) * game.eco["xpPerLoss"]
    fossils_per_battle = w * game.eco["currencyPerWin"] + (1 - w) * game.eco["currencyPerLoss"]
    sp = game.sp
    pass_xp_per_battle = w * sp["xpPerWin"] + (1 - w) * sp["xpPerLoss"]
    multiplier = game.pass_mult if luck_pass else 1.0

    lam = {d: 0.0 for d in game.dino_ids}  # erwartete gezogene Exemplare je Art
    hazard = {r: 0.0 for r in game.rarities}
    vhazard = {v: 0.0 for v in game.variant_q if v != "None"}
    luck_wins = 0.0
    total_xp = 0.0
    fossils = 0.0
    fused = 0.0
    potion_bank = 0.0  # Trank-Minuten
    season_xp = 0.0
    season_tier_claimed = 0
    play_hours = 0.0
    companion_luck = 0.0
    companion_raw = 0.0
    LN2 = math.log(2)

    # Hybride, die einen Mythisch- oder Secret-Elternteil brauchen
    top = {"Mythic", "Secret"}
    res.hybrid_blocked = sum(1 for _, pa, pb in game.hybrids if game.dino_rarity[pa] in top or game.dino_rarity[pb] in top)

    def hybrids_possible() -> float:
        # Pro Elternteil die Hybride nach Leichtigkeit (anderer Elternteil häufiger zuerst) ordnen
        uses = {}
        for hid, pa, pb in game.hybrids:
            uses.setdefault(pa, []).append((hid, pb))
            uses.setdefault(pb, []).append((hid, pa))
        rank = {}
        for parent, lst in uses.items():
            lst.sort(key=lambda t: -lam[t[1]])
            for i, (hid, _) in enumerate(lst, start=1):
                rank[(hid, parent)] = i
        return sum(poisson_tail(lam[pa], rank[(hid, pa)]) * poisson_tail(lam[pb], rank[(hid, pb)]) for hid, pa, pb in game.hybrids)

    def owned_by_rarity() -> dict:
        out = {r: 0.0 for r in game.rarities}
        for d, l in lam.items():
            out[game.dino_rarity[d]] += l
        return out

    def record_lexicon(day: int):
        species = sum(1 - math.exp(-l) for l in lam.values())
        slots = sum(1 - math.exp(-l * q) for l in lam.values() for q in game.variant_q.values())
        by_rarity = {r: 0.0 for r in game.rarities}
        for d, l in lam.items():
            by_rarity[game.dino_rarity[d]] += 1 - math.exp(-l)
        res.lexicon[day] = {
            "species": species,
            "slots": slots,
            "hybrids": fused,
            "by_rarity": by_rarity,
        }

    horizon = a["horizon_days"]
    last_day = a["extrapolate_days"]
    chunks = a["chunks_per_day"]
    day = 0
    while day < last_day:
        day += 1
        full = day <= horizon
        # --- Kämpfe (Glück für die Züge des Tages: Mitte des Tages) ---
        wins_today = battles_per_day * w
        luck_wins_mid = luck_wins + wins_today / 2
        earned = min(luck_wins_mid * game.luck_per_win, game.max_earned)
        additive = game.base_luck + earned + companion_luck
        probs = game.expected_probabilities(additive, multiplier, w)
        if potion_bank > 0 and draw_min > 0:
            share = min(potion_bank, draw_min) / draw_min
            probs_p = game.expected_probabilities(additive, multiplier * game.potion_mult, w)
            probs = {r: (1 - share) * probs[r] + share * probs_p[r] for r in probs}
            potion_bank -= min(potion_bank, draw_min)

        # --- Erste Treffer (Median) ---
        for r in game.rarities:
            before = hazard[r]
            hazard[r] += cards_per_day * probs[r]
            if r not in res.first_median_day and hazard[r] >= LN2:
                frac = (LN2 - before) / (hazard[r] - before)
                res.first_median_day[r] = day - 1 + frac
                res.first_median_hours[r] = play_hours + frac * minutes_per_day / 60
        for v in vhazard:
            before = vhazard[v]
            vhazard[v] += cards_per_day * game.variant_q[v]
            if v not in res.first_variant_day and vhazard[v] >= LN2:
                frac = (LN2 - before) / (vhazard[v] - before)
                res.first_variant_day[v] = day - 1 + frac
                res.first_variant_hours[v] = play_hours + frac * minutes_per_day / 60
        for rd in REPORT_DAYS + (365,):
            if day == rd:
                for r in game.rarities:
                    res.share_after[(r, rd)] = 1 - math.exp(-hazard[r])

        luck_wins += wins_today
        play_hours += minutes_per_day / 60
        if luck_wins * game.luck_per_win >= game.max_earned and day < res.luck_cap_day:
            res.luck_cap_day = day

        if full:
            # --- Arten ziehen: Blöcke an das Portal mit den meisten neuen Arten pro Zug ---
            per_chunk = cards_per_day / chunks
            for _ in range(chunks):
                best, best_val = None, -1.0
                for pid in game.portals:
                    val = 0.0
                    for r in game.rarities:
                        ids = game.pool[pid][r]
                        if ids:
                            rate = probs[r] / len(ids)
                            val += sum(math.exp(-lam[d]) for d in ids) * rate
                    if val > best_val:
                        best, best_val = pid, val
                for r in game.rarities:
                    ids = game.pool[best][r]
                    if ids:
                        add = per_chunk * probs[r] / len(ids)
                        for d in ids:
                            lam[d] += add

            # --- Begleiter: beste 3 eigenen Dinos ---
            companion_luck, companion_raw = game.companion_bonus(owned_by_rarity())
            if companion_raw >= game.companion_cap and day < res.companion_cap_day:
                res.companion_cap_day = day
            res.companion[day] = (companion_luck, companion_raw)

            # --- Fossilien ---
            inc_battle = battles_per_day * fossils_per_battle
            inc_sell = cards_per_day * game.sell_value_per_card(probs, a["sell_up_to"])
            inc_pass = 0.0
            # Saison-Pass (Gratis-Spur)
            season_index = (day - 1) // game.season_days
            if (day - 1) % game.season_days == 0 and day > 1:
                res.season_tier.append(game.tier_for_xp(season_xp))
                season_xp = 0.0
                season_tier_claimed = 0
            season_xp += battles_per_day * pass_xp_per_battle
            tier_now = game.tier_for_xp(season_xp)
            while season_tier_claimed < tier_now:
                season_tier_claimed += 1
                reward = sp["free"]["overrides"].get(season_tier_claimed) or sp["free"].get("default")
                if reward:
                    if reward["type"] == "Currency":
                        inc_pass += reward["amount"]
                    elif reward["type"] == "LuckPotion":
                        potion_bank += reward.get("count", 1) * game.potion_minutes
                    elif reward["type"] == "Pack":
                        pack = next(p for p in game.eco["packs"] if p["id"] == reward["packId"])
                        inc_pass += pack["priceCurrency"] * reward.get("count", 1)
            fossils += inc_battle + inc_sell + inc_pass

            # --- Hybride (Fusion, wenn Eltern da und Fossilien reichen) ---
            spent = 0.0
            possible = hybrids_possible()
            if possible > fused and game.fusion_cost > 0:
                can = min(possible - fused, fossils / game.fusion_cost)
                fused += can
                spent = can * game.fusion_cost
                fossils -= spent
            elif possible > fused:
                fused = possible
            res.income[day] = {"battle": inc_battle, "sell": inc_sell, "pass": inc_pass, "fusion": -spent}

            # --- XP ---
            total_xp += battles_per_day * xp_per_battle
            lvl = game.level_for_xp(total_xp)
            for target in LEVEL_TARGETS:
                if lvl >= target and target not in res.level_day:
                    res.level_day[target] = day

            if day in LEVEL_DAYS:
                res.level[day] = lvl
            if day in REPORT_DAYS:
                record_lexicon(day)
                res.balance[day] = fossils
            if day in REPORT_DAYS + (365,):
                res.luck[day] = (game.base_luck + min(luck_wins * game.luck_per_win, game.max_earned) + companion_luck) * multiplier
        else:
            if len(res.first_median_day) == len(game.rarities) and len(res.first_variant_day) == len(vhazard) and res.luck_cap_day < math.inf:
                break
    for r in game.rarities:
        res.first_median_day.setdefault(r, math.inf)
        res.first_median_hours.setdefault(r, math.inf)
    return res


# ---------------------------------------------------------------------------
# Zusatz-Auswertungen
# ---------------------------------------------------------------------------
def pack_value_table(game: Game, luck_levels: list[tuple[str, float]], cards_per_hour: float, fossils_per_hour: float) -> list[str]:
    """Pack-Wert als 'so viele Sekunden Gratis-Ziehen' (gleiche erwartete Zahl Legendär bzw. Mythisch)."""
    tiers = ("Legendary", "Mythic")
    tier_name = {"Legendary": "Legendär", "Mythic": "Mythisch"}
    lines = [
        "| Pack | Preis | Karten | Glück × | Fossilien verdienen (Normal) | "
        + " | ".join(f"Wert {tier_name[t]} ({name})" for t in tiers for name, _ in luck_levels)
        + " |",
        "|---|---|---|---|---|" + "---|" * (len(luck_levels) * len(tiers)),
    ]
    for pack in game.eco["packs"]:
        row = [
            pack["displayName"],
            fmt_int(pack["priceCurrency"]),
            str(pack["cardCount"]),
            fmt_num(pack["luckMultiplier"], 1),
            fmt_duration_play(pack["priceCurrency"] / fossils_per_hour) if fossils_per_hour > 0 else "–",
        ]
        for tier in tiers:
            for _, luck in luck_levels:
                p_pack = game.probabilities(luck * pack["luckMultiplier"])[tier]
                p_free = game.probabilities(luck)[tier]
                draws = pack["cardCount"] * p_pack / p_free
                seconds = draws / cards_per_hour * 3600
                row.append(fmt_duration_play(seconds / 3600) if seconds >= 60 else f"{fmt_num(seconds, 0)} s")
        lines.append("| " + " | ".join(row) + " |")
    return lines


def tier_luck_at(game: Game, luck: float) -> str:
    p = game.probabilities(luck)
    return ", ".join(f"{game.rarity_def[r]['displayName']} 1 zu {fmt_int(1 / p[r])}" for r in ("Epic", "Legendary", "Mythic", "Secret"))


# ---------------------------------------------------------------------------
# Ausgabe
# ---------------------------------------------------------------------------
def build_report(cfg: dict, a: dict, companion_cap: float | None) -> str:
    game = Game(cfg, companion_cap)
    rname = {r: game.rarity_def[r]["displayName"] for r in game.rarities}
    vname = {v["id"]: v["displayName"] for v in cfg["variants"]}
    runs = []
    for name, minutes in PLAYERS:
        for luck_pass in (False, True):
            label = f"{name}{' + 2× Glück' if luck_pass else ''}"
            runs.append((label, name, minutes, luck_pass, simulate(game, minutes, luck_pass, a)))

    out: list[str] = []
    w = out.append
    w("<!-- SIM:START (automatisch erzeugt von tools/sim/progression.py, nicht von Hand ändern) -->")
    w("")
    w("### Annahmen der Simulation")
    w("")
    r0 = runs[0][4]
    w(
        f"- Spielzeit pro Tag: Gelegenheit {PLAYERS[0][1]} Min., Normal {PLAYERS[1][1]} Min., Hardcore {PLAYERS[2][1]} Min. "
        f"Davon {fmt_num(a['draw_share'] * 100, 0)} % am Portal, der Rest 1v1-Kämpfe."
    )
    w(
        f"- Ziehen ohne Gamepässe: alle {fmt_num(game.cooldown)} s eine Karte, Inventar {game.inventory_slots} Plätze, "
        f"davon {a['kept_slots']} dauerhaft belegt. Alle {fmt_num(r0.inventory_full_minutes, 1)} Min. ist das Inventar voll, "
        f"Verkaufen kostet {fmt_num(a['sell_overhead_seconds'], 0)} s. Ergibt {fmt_int(r0.cards_per_hour)} Karten pro Stunde am Portal."
    )
    w(
        f"- Kampf: {fmt_num(a['battle_cycle_seconds'], 0)} s pro 1v1 samt Suche, Siegquote {fmt_num(a['win_rate'] * 100, 0)} % "
        f"(faires Matchmaking). Glück = Basis + Glücks-Siege × {game.luck_per_win} (Deckel {fmt_int(game.max_earned)}) + Begleiter "
        f"(beste {game.companion_slots}, Deckel {fmt_int(game.companion_cap)}); Serie als Erwartungswert über die Serienlänge."
    )
    sold_free = [rname[r] for r in game.rarities[: game.rarities.index(a["sell_up_to"]) + 1] if game.eco["sellPrice"][r] <= 0]
    w(
        f"- Verkauft wird alles bis {rname[a['sell_up_to']]} (Doppelte; {', '.join(sold_free) or 'keine'} ohne Erlös, nur Platz frei), "
        f"seltener wird behalten. Fusion, sobald beide Eltern da "
        f"sind und {fmt_int(game.fusion_cost)} Fossilien reichen. Keine Packs gekauft (Bewertung der Packs unten). "
        f"Gratis-Spur des Saison-Passes eingerechnet (Fossilien, Trank)."
    )
    w(
        "- Deterministisch, ohne Würfeln: Erwartungswerte (Poisson). „Erste Karte“ = Median, also der Tag, an dem die Hälfte "
        "der Spieler dieses Typs mindestens eine hat. Tage über 1 Jahr sind hochgerechnet (Glück wächst weiter bis zum Deckel)."
    )
    w("")

    # 1. Erste Karte je Seltenheit
    w("### Zeit bis zur ersten Karte jeder Seltenheit (Median)")
    w("")
    w("Kalendertag und reine Spielzeit in Klammern.")
    w("")
    w("| Spielertyp | " + " | ".join(rname[r] for r in game.non_common) + " |")
    w("|---|" + "---|" * len(game.non_common))
    for label, _, minutes, _, res in runs:
        cells = []
        for r in game.non_common:
            d = res.first_median_day[r]
            h = res.first_median_hours[r]
            if math.isinf(d):
                cells.append("nie (> 2'000 Jahre)")
            elif d < 365:
                cells.append(f"{fmt_days(d)} ({fmt_duration_play(h)})")
            else:
                cells.append(f"{fmt_days(d)}")
        w(f"| {label} | " + " | ".join(cells) + " |")
    w("")
    w("Anteil der Spieler mit mindestens einer Karte dieser Seltenheit:")
    w("")
    w("| Spielertyp | Legendär nach 30 / 90 / 365 Tagen | Mythisch nach 90 / 365 Tagen | Secret nach 365 Tagen |")
    w("|---|---|---|---|")
    for label, _, _, _, res in runs:
        w(
            f"| {label} | {fmt_pct(res.share_after[('Legendary', 30)])} / {fmt_pct(res.share_after[('Legendary', 90)])} / "
            f"{fmt_pct(res.share_after[('Legendary', 365)])} | {fmt_pct(res.share_after[('Mythic', 90)])} / "
            f"{fmt_pct(res.share_after[('Mythic', 365)])} | {fmt_pct(res.share_after[('Secret', 365)])} |"
        )
    w("")
    w("Varianten (feste Chancen, Glück wirkt nicht): erste Karte mit Variante (Median, ohne Käufe; der Glück-Pass ändert nichts).")
    w("")
    vids = [v for v in game.variant_ids if v != "None"]
    w("| Spielertyp | " + " | ".join(vname[v] for v in vids) + " |")
    w("|---|" + "---|" * len(vids))
    for label, _, _, luck_pass, res in runs:
        if luck_pass:
            continue
        w(f"| {label} | " + " | ".join(fmt_days(res.first_variant_day[v]) + f" ({fmt_duration_play(res.first_variant_hours[v])})" for v in vids) + " |")
    w("")

    # 2. Lexikon
    n_dino = len(game.dino_ids)
    n_var = len(game.variant_q)
    n_hyb = len(game.hybrids)
    w("### Sammelfortschritt im Lexikon")
    w("")
    w(
        f"Arten = verschiedene Tiere (von {n_dino}), Plätze = Tier × Variante (von {n_dino * n_var}), Hybride (von {n_hyb}). "
        f"„Anzeige“ = Prozent, die das Lexikon zeigt (von {n_dino * n_var + n_hyb} Plätzen; Hybride haben nur den Platz None)."
    )
    w("")
    w("| Spielertyp | Tag | Arten | davon Gew./Ung./Selt./Ep./Leg./Myth./Secret | Plätze | Hybride | Anzeige |")
    w("|---|---|---|---|---|---|---|")
    counts = {r: sum(1 for d in game.dino_ids if game.dino_rarity[d] == r) for r in game.rarities}
    for label, _, _, _, res in runs:
        for d in REPORT_DAYS:
            lx = res.lexicon[d]
            br = "/".join(fmt_num(lx["by_rarity"][r], 1 if lx["by_rarity"][r] < 10 else 0) for r in game.rarities)
            shown = (lx["slots"] + lx["hybrids"]) / (n_dino * n_var + n_hyb)
            w(
                f"| {label} | {d} | {fmt_num(lx['species'], 0)} | {br} | {fmt_int(lx['slots'])} | {fmt_num(lx['hybrids'], 1)} | "
                f"{fmt_num(shown * 100, 1)} % |"
            )
    w("")
    w(
        "Zum Vergleich die Pool-Grössen: "
        + ", ".join(f"{rname[r]} {counts[r]}" for r in game.rarities)
        + f". Hybride mit Mythisch- oder Secret-Elternteil: {r0.hybrid_blocked} von {n_hyb}."
    )
    w("")

    # 3. Level
    w("### Level-Verlauf der Team-Dinos")
    w("")
    xp_battle = a["win_rate"] * game.eco["xpPerWin"] + (1 - a["win_rate"]) * game.eco["xpPerLoss"]
    w(
        f"Ein Team aus 3 Dinos, das immer kämpft (je Kampf Ø {fmt_num(xp_battle, 0)} XP pro Dino). "
        f"Gesamt-XP bis Level {game.max_level}: {fmt_int(game.cum_xp[game.max_level])}. Der Glück-Pass ändert hier nichts."
    )
    w("")
    w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in LEVEL_DAYS) + " | " + " | ".join(f"L{t} ab" for t in LEVEL_TARGETS) + " |")
    w("|---|" + "---|" * (len(LEVEL_DAYS) + len(LEVEL_TARGETS)))
    for label, name, _, luck_pass, res in runs:
        if luck_pass:
            continue
        cells = [str(res.level[d]) for d in LEVEL_DAYS]
        for t in LEVEL_TARGETS:
            if t in res.level_day:
                cells.append(fmt_days(res.level_day[t]))
            else:
                xp_day = (PLAYERS[[p[0] for p in PLAYERS].index(name)][1] * (1 - a["draw_share"]) * 60 / a["battle_cycle_seconds"]) * xp_battle
                cells.append(fmt_days(game.cum_xp[t] / xp_day))
        w(f"| {label} | " + " | ".join(cells) + " |")
    w("")
    lm = cfg["balance"]["Level"]["perLevel"]
    rs = cfg["balance"]["RarityStrength"]
    w(
        f"Kampfwert-Faktor durch das Level: 1 + {fmt_num(lm, 3)} × (Level − 1). Ein neu gezogener Dino startet auf Level 1. "
        "So viele Level braucht er, bis er so stark ist wie der alte Gewöhnlich-Dino des Teams:"
    )
    w("")
    w("| Spielertyp (ohne Käufe) | Team-Level Tag 30 | neu Episch braucht | neu Legendär braucht | Kämpfe dafür (Legendär) |")
    w("|---|---|---|---|---|")
    for label, name, minutes, luck_pass, res in runs:
        if luck_pass:
            continue
        L = res.level[30]
        team = 1 + lm * (L - 1)
        out_row = [label, str(L)]
        for r in ("Epic", "Legendary"):
            need = max(1, math.ceil((team / rs[r] - 1) / lm + 1))
            out_row.append(f"Level {need}")
        need_leg = max(1, math.ceil((team / rs["Legendary"] - 1) / lm + 1))
        out_row.append(fmt_int(game.cum_xp[min(need_leg, game.max_level)] / xp_battle))
        w("| " + " | ".join(out_row) + " |")
    w("")

    # 4. Kontostand
    cur = cfg["economy"]["currency"]["displayName"]
    w(f"### Kontostand ({cur})")
    w("")
    w(f"Stand nach Fusionen (je {fmt_int(game.fusion_cost)}), ohne Pack-Käufe. Einnahmen pro Tag am Tag 30: Siege / Verkauf / Saison-Pass.")
    w("")
    w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in REPORT_DAYS) + " | Einnahmen/Tag (Tag 30) | Anteil Verkauf |")
    w("|---|" + "---|" * len(REPORT_DAYS) + "---|---|")
    for label, _, _, _, res in runs:
        inc = res.income[30]
        total = inc["battle"] + inc["sell"] + inc["pass"]
        w(
            f"| {label} | " + " | ".join(fmt_int(res.balance[d]) for d in REPORT_DAYS)
            + f" | {fmt_int(inc['battle'])} / {fmt_int(inc['sell'])} / {fmt_int(inc['pass'])} | {fmt_num(inc['sell'] / total * 100 if total else 0, 0)} % |"
        )
    w("")

    # 5. Glück
    w("### Glück")
    w("")
    w("Gesamtglück ohne Serie (Basis + Siege + Begleiter, × Gamepass) und Tag, an dem der Deckel für erspieltes Glück erreicht ist.")
    w("")
    w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in REPORT_DAYS + (365,)) + " | Begleiter Tag 30 (ungedeckelt) | Glücks-Deckel ab |")
    w("|---|" + "---|" * (len(REPORT_DAYS) + 1) + "---|---|")
    for label, _, _, _, res in runs:
        comp, raw = res.companion[30]
        w(
            f"| {label} | " + " | ".join(fmt_num(res.luck[d], 0) for d in REPORT_DAYS + (365,))
            + f" | {fmt_num(comp, 1)} ({fmt_num(raw, 1)}) | {fmt_days(res.luck_cap_day)} |"
        )
    w("")

    # 6. Packs
    normal = next(rr for rr in runs if rr[0] == "Normal")[4]
    inc30 = normal.income[30]
    fossils_per_hour = (inc30["battle"] + inc30["sell"] + inc30["pass"]) / (PLAYERS[1][1] / 60)
    luck_levels = [("neu, Glück 1", 1.0), ("Normal Tag 30", normal.luck[30]), ("Glück-Deckel ×2", (1 + game.max_earned) * game.pass_mult)]
    w("### Wert der Packs")
    w("")
    w(
        "Wert = so lange müsste man gratis ziehen, um gleich viele Legendär- bzw. Mythisch-Karten zu erwarten wie aus dem Pack. "
        f"Fossilien verdienen: Spielzeit eines Normal-Spielers am Tag 30 ({fmt_int(fossils_per_hour)} Fossilien pro Stunde, gemischt)."
    )
    w("")
    for line in pack_value_table(game, luck_levels, normal.cards_per_hour, fossils_per_hour):
        w(line)
    w("")

    # 7. Saison-Pass
    w("### Saison-Pass")
    w("")
    total_pass = game.tier_cum[-1]
    pxb = a["win_rate"] * game.sp["xpPerWin"] + (1 - a["win_rate"]) * game.sp["xpPerLoss"]
    w(
        f"{game.sp['tierCount']} Stufen, {fmt_int(total_pass)} Pass-XP, Saison {game.season_days} Tage, Ø {fmt_num(pxb, 1)} Pass-XP pro Kampf "
        f"(also {fmt_int(total_pass / pxb)} Kämpfe für Stufe {game.sp['tierCount']})."
    )
    w("")
    w("| Spielertyp | Stufe am Saisonende | Stufe 50 erreicht nach |")
    w("|---|---|---|")
    for label, name, minutes, luck_pass, res in runs:
        if luck_pass:
            continue
        bpd = minutes * (1 - a["draw_share"]) * 60 / a["battle_cycle_seconds"]
        tier_end = res.season_tier[0] if res.season_tier else game.tier_for_xp(bpd * pxb * game.season_days)
        days_full = total_pass / (bpd * pxb)
        w(f"| {label} | {tier_end} von {game.sp['tierCount']} | {fmt_days(days_full) if days_full <= game.season_days else 'nicht in der Saison (' + fmt_num(days_full, 0) + ' Tage nötig)'} |")
    w("")

    # 8. Engpässe (automatisch)
    w("### Engpässe (automatisch erkannt)")
    w("")
    with_pass = game.inventory_slots + cfg["draw"]["inventory"]["gamepassExtraSlots"]
    collection = n_dino + n_hyb
    if with_pass < collection:
        fit = f"{n_dino} Arten plus {n_hyb} Hybride passen nie gleichzeitig hinein (auch mit Gamepass nicht: {with_pass})."
    elif game.inventory_slots < collection:
        fit = f"{n_dino} Arten plus {n_hyb} Hybride ({collection}) passen nur mit Gamepass ({with_pass} Plätze) gleichzeitig hinein."
    else:
        fit = f"{n_dino} Arten plus {n_hyb} Hybride ({collection}) passen schon ohne Gamepass hinein."
    w(f"- **Inventar:** {game.inventory_slots} Plätze reichen beim Dauerziehen für {fmt_num(r0.inventory_full_minutes, 1)} Min.; {fit}")
    for label, name, minutes, luck_pass, res in runs:
        if luck_pass:
            continue
        mythic = res.first_median_day["Mythic"]
        secret = res.first_median_day["Secret"]
        w(
            f"- **{label}:** Mythisch im Median {fmt_days(mythic)}, Secret {fmt_days(secret)}. "
            f"Lexikon nach 90 Tagen {fmt_num(res.lexicon[90]['species'], 0)} von {n_dino} Arten, Hybride {fmt_num(res.lexicon[90]['hybrids'], 1)} von {n_hyb}. "
            f"Begleiter-Deckel {fmt_int(game.companion_cap)} erreicht {fmt_days(res.companion_cap_day) if res.companion_cap_day < math.inf else 'nie'}."
        )
    w(f"- **Hybride:** {r0.hybrid_blocked} von {n_hyb} brauchen einen Mythisch- oder Secret-Elternteil und sind praktisch unerreichbar.")
    w(
        f"- **Lexikon:** Hybride haben nie eine Variante (Labor setzt `None`) und zählen darum nur einen Platz. "
        f"{n_dino} × {n_var} + {n_hyb} = {n_dino * n_var + n_hyb} Plätze, 100 % ist erreichbar."
    )
    w("")
    w("Chancen bei typischen Glückswerten (ohne Serie):")
    w("")
    for nm, luck in [("Glück 1", 1.0), ("Glück 100", 100.0), ("Glück 1'000", 1000.0), ("Deckel 5'001", 1.0 + game.max_earned), ("Deckel × 2 (Pass)", (1.0 + game.max_earned) * game.pass_mult)]:
        w(f"- {nm}: {tier_luck_at(game, luck)}")
    w("")

    # 9. Sensitivität (Normal-Spieler, ohne Käufe)
    w("### Sensitivität (Normal, ohne Käufe)")
    w("")
    w("| Variante | Legendär (Median) | Mythisch (Median) | Glück Tag 90 | Arten Tag 90 | Fossilien Tag 30 |")
    w("|---|---|---|---|---|---|")
    variants = [
        ("Standard (wie oben)", a, companion_cap),
        (
            (f"Begleiter-Deckel 10 statt {fmt_int(game.companion_cap)} (alt)", a, 10.0)
            if game.companion_cap != 10
            else (f"Begleiter-Deckel 1'000 statt {fmt_int(game.companion_cap)}", a, 1000.0)
        ),
        ("30 % Ziehen, 70 % Kämpfen", dict(a, draw_share=0.3), companion_cap),
        ("70 % Ziehen, 30 % Kämpfen", dict(a, draw_share=0.7), companion_cap),
        ("Siegquote 60 % (guter Spieler)", dict(a, win_rate=0.6), companion_cap),
        ("Episch-Doppelte behalten (Annahme vor 07.12.2026)", dict(a, sell_up_to="Rare"), companion_cap),
    ]
    for nm, aa, cap in variants:
        g2 = Game(cfg, cap)
        rr = simulate(g2, PLAYERS[1][1], False, aa)
        w(
            f"| {nm} | {fmt_days(rr.first_median_day['Legendary'])} | {fmt_days(rr.first_median_day['Mythic'])} | "
            f"{fmt_num(rr.luck[90], 0)} | {fmt_num(rr.lexicon[90]['species'], 0)} | {fmt_int(rr.balance[30])} |"
        )
    w("")
    w("<!-- SIM:END -->")
    return "\n".join(out)


def write_doc(report: str) -> None:
    doc = ROOT / "docs" / "balancing.md"
    text = doc.read_text(encoding="utf-8")
    start = text.find("<!-- SIM:START")
    end = text.find("<!-- SIM:END -->")
    if start < 0 or end < 0:
        raise SystemExit("Marker <!-- SIM:START ... --> / <!-- SIM:END --> fehlen in docs/balancing.md")
    end += len("<!-- SIM:END -->")
    # newline="\n": auf Windows sonst CRLF (die Datei ist mit LF eingecheckt).
    with doc.open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(text[:start] + report + text[end:])


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", default=str(ROOT), help="Projektordner (Standard: zwei Ebenen über diesem Skript)")
    ap.add_argument("--write-doc", action="store_true", help="Abschnitt in docs/balancing.md ersetzen")
    ap.add_argument("--companion-cap", type=float, default=None, help="Begleiter-Deckel überschreiben (Sensitivität)")
    ap.add_argument("--draw-share", type=float, default=None, help="Anteil der Spielzeit am Portal (0..1)")
    ap.add_argument("--win-rate", type=float, default=None, help="Siegquote (0..1)")
    args = ap.parse_args()

    a = dict(ASSUMPTIONS)
    if args.draw_share is not None:
        a["draw_share"] = args.draw_share
    if args.win_rate is not None:
        a["win_rate"] = args.win_rate
    cfg = load_config(args.root)
    report = build_report(cfg, a, args.companion_cap)
    if args.write_doc:
        write_doc(report)
        print("docs/balancing.md aktualisiert.")
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        print(report)


if __name__ == "__main__":
    main()
