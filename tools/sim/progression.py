#!/usr/bin/env python3
"""
progression.py - deterministische Fortschritts-Simulation (Agent 36, Balancing-Review;
umgebaut für den Designer-Entscheid "fast-paced" am 07.12.2026).

Liest alle Werte direkt aus den Luau-Dateien (src/shared/Config/*.luau, src/shared/Data/*.luau)
über luau_values.py. Keine Zahlen von Hand kopiert: Wer einen Wert in der Config ändert und das
Skript neu laufen lässt, bekommt neue Tabellen.

Deterministisch: Es wird nicht gewürfelt. Gerechnet wird mit Erwartungswerten (Poisson-Modell):
- "Zeit bis zur ersten Karte einer Seltenheit" = Median: der Zeitpunkt, an dem die Hälfte der
  Spieler dieses Typs mindestens eine solche Karte GEZOGEN hat (kumulierte Rate = ln 2). Geschenke
  der Spielzeit-Belohnungen zählen hier nicht (sie zählen für Lexikon, Pets und Hybride).
- Lexikon: erwartete Zahl gefundener Arten / Plätze (1 - e^-λ je Art bzw. Art × Variante).
- Hybride: erwartete Zahl, für die beide Eltern (in genügend Exemplaren) da sind und die
  Fossilien reichen (Kosten je Seltenheit des selteneren Elternteils).

Zeitmodell (fast-paced): eine Sitzung pro Tag. Die ersten Tage in 1-Minuten-Schritten, danach in
5-Minuten-Schritten. In jedem Schritt: Kämpfe und Ziehen anteilig (draw_share), Glück aus den bisherigen
Siegen, Trank und Zeit-Boost aus den Spielzeit-Belohnungen (Config/PlaytimeRewards.luau) nach Sitzungsminute.

Spielertypen: Kurz 30 Min./Tag (Roblox-typisch, Haupttyp), Normal 2 Std./Tag, Hardcore 6 Std./Tag,
jeweils ohne Käufe und mit Gamepass "2× Glück". Annahmen stehen in ASSUMPTIONS (unten) und
werden in der Ausgabe mitgedruckt.

Mega fast-paced (Designer-Entscheid 08.12.2026): Glück auch pro Zug (Luck.luckPerDraw), Rebirth-Faktor F =
(1 + p)^r wirkt nur im Produkt, Deckel wächst prozentual, 12 Etappen (je Welt I/II/III) mit Schwellen relativ zu
Deckel × F, Rebirth-Läufe in 1-Minuten-Schritten (rebirth_fine_hours), Gratis-Dinos der Spielzeit gehen beim Rebirth
zurück in den Briefkasten. Abschnitt "Mega fast-paced" im Bericht.

Rebirth/Welten (Designer-Entscheid 07.12.2026, Config/Rebirth.luau, Config/Worlds.luau):
- Welten öffnen sich nacheinander über das Welten-Glück (Basis + Siege + Züge, mit Rebirth-Faktor; Pets geben
  seit Welle A 08.12.2026 kein Glück mehr, nur Münzen).
  Gezogen wird nur in offenen Portalen, Geschenke kommen nur aus offenen Portalen. Gilt in ALLEN Läufen.
- Die Haupttabellen rechnen OHNE Rebirth (Spieler, der nie rebirthet). Der Abschnitt "Rebirth und Welten"
  rechnet zusätzlich Läufe, in denen der Spieler den Rebirth macht, sobald er möglich ist (simulate(..., rebirth=True)):
  alle Dinos, Level, Glücks-Siege und Welten zurück, Lexikon bleibt, Preis in Fossilien weg, Faktor und Deckel steigen.

Aufruf (aus dem Projektordner):
    python -I tools/sim/progression.py                 # Tabellen als Markdown auf stdout
    python -I tools/sim/progression.py --write-doc     # ersetzt den Abschnitt in docs/balancing.md
                                                       # zwischen <!-- SIM:START --> und <!-- SIM:END -->
    python -I tools/sim/progression.py --companion-cap 1000   # Sensitivität Pet-Glück-Deckel (früher Begleiter, seit Welle A 0)
    python -I tools/sim/progression.py --draw-share 0.7       # mehr Ziehen, weniger Kämpfen
    python -I tools/sim/progression.py --no-playtime          # ohne Spielzeit-Belohnungen
    python -I tools/sim/progression.py --traits best          # Rebirth-Läufe mit "beste Wahl" (Standard: Zufall)

Welle D 08.12.2026: Rebirth-Traits (Config/Traits.luau). In Rebirth-Läufen wählt der Spieler bei jedem Rebirth 1 von 3 Karten
(Angebot exakt wie Traits.rollOffer aufgezählt, Stapel als Erwartungswert). Im Modell wirken Fossilien pro Sieg, XP,
Pet-Münzen, Fusions- und Pack-Rabatt sowie die Chancen auf Legendär/Mythisch/Secret und Gold/Shadow; Kampf-Traits nicht
(feste Siegquote). Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): beim Beitritt Pet-Rate beim Verlassen ×
min(Offline-Zeit, Economy.coins.petIncome.offlineMaxSeconds).

Welle E 08.12.2026 (Regel-Umbau, NEUBAU_ENTSCHEIDE.md): Rebirth behält ALLE Dinos und Hybride (nur Level 1, XP 0), Münzen
auf 0, Zonen zurück auf Trias I; das erspielte Glück beginnt mit dem Start-Glück (Rebirth.luckBonus, Luck.startLuckFor).
Pets geben Münzen UND Glück (Companions.petProfiles/petLuck; Pet-Glück als Faktor im Produkt, Deckel). Spielzeit pro
Sitzung mit Münzen, Trank, Fossilien, Auto Open und einem Gamepass der Sitzung (Erwartungswert). ASSUMPTIONS["keep_dinos"]
= False rechnet die alte Regel (Vergleichstabelle im Bericht).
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
    # Plätze, die dauerhaft belegt sind (Team, Pets, Eltern für Hybride, Lieblinge).
    "kept_slots": 15,
    # Verkauft wird alles bis einschliesslich dieser Seltenheit. Gewöhnlich bis Selten bringen 0 Fossilien;
    # Episch-Doppelte werden verkauft, Legendär und seltener behalten.
    "sell_up_to": "Epic",
    # Simulierte Tage mit vollem Modell; danach nur noch Zieh-Raten mit dem Glück des letzten Tages.
    "horizon_days": 365,
    "extrapolate_days": 365 * 2000,
    # Die ersten Tage in 1-Minuten-Schritten (Minuten-Ziele), danach Schritte dieser Länge.
    "fine_days": 3,
    "coarse_step_minutes": 5,
    # Spielzeit-Belohnungen einrechnen (Config/PlaytimeRewards.luau).
    "playtime_rewards": True,
    # Rebirth-Läufe (07.12.2026): so viele Tage werden gerechnet (keine Hochrechnung danach).
    "rebirth_horizon_days": 365,
    # Rebirth-Läufe: der Spieler spart für den nächsten Rebirth; Fusionen nur aus Fossilien über dem Preis.
    "rebirth_reserve": True,
    # Mega fast-paced 08.12.2026: Rebirth-Läufe in 1-Minuten-Schritten bis zu dieser Spielzeit (Std.).
    "rebirth_fine_hours": 12.0,
    # Mega fast-paced 08.12.2026: Gratis-Dinos der Spielzeit, die im Durchgang abgeholt wurden, kommen beim Rebirth
    # zurück in den Briefkasten und werden gleich wieder abgeholt (RebirthService, docs/systeme/Rebirth.md).
    # Welle E 08.12.2026: Dinos bleiben beim Rebirth, darum keine Rückgabe mehr (die Spielzeit gibt keine Dinos mehr).
    "return_gifts": False,
    # Welle E 08.12.2026: Dinos und Hybride bleiben beim Rebirth (nur Level 1, XP 0). False = alte Regel (alles weg).
    "keep_dinos": True,
    # Welle B 08.12.2026 (Packs, B1): Pack-Käufe mit Münzen (nur im eigenen Rebirth-Lauf "mit Packs", Haupttyp).
    # Kaufregel: Ziel-Stufe = höchste Münzen-Stufe, deren Preis höchstens pack_target_share × Münzen-Einnahmen des
    # vorigen Durchgangs ist (ohne Kauf etwa der Münzstand zur Mitte des Durchgangs); 1. Durchgang: Stufe 1. Sobald
    # die Münzen für die Ziel-Stufe reichen, kauft er das teuerste leistbare Pack (mindestens die Ziel-Stufe),
    # höchstens pack_max_per_minute pro Spielminute. Packs kosten keine Spielzeit und zählen nicht als Glücks-Zug.
    "buy_packs": False,
    "pack_target_share": 0.25,
    "pack_max_per_minute": 6,
    # Welle D 08.12.2026 (Rebirth-Traits): Wahl beim Rebirth. "random" = Zufall (eine der 3 Karten, gleich wahrscheinlich),
    # "best" = beste Wahl nach trait_priority, "off" = ohne Traits. Gilt nur in Rebirth-Läufen. Erwartungswerte: Stapel
    # sind Bruchteile (Wahrscheinlichkeit, dass der Trait gewählt wird).
    "traits": "random",
    # "Beste Wahl": Reihenfolge der Traits, die im Modell wirken. Kampf-Traits ändern die Siegquote im Modell nicht
    # (feste Siegquote); was nicht in der Liste steht, kommt danach.
    "trait_priority": [
        "FossilsPerWin", "LuckSecret", "LuckMythic", "LuckLegendary", "XpBoost", "PetCoins", "FusionDiscount",
        "LuckGold", "LuckShadow", "PackDiscount",
    ],
}

# Mega fast-paced 08.12.2026: Momentaufnahmen in Spielstunden ("Was hat man nach ...").
SNAP_HOURS = (0.25, 1.0, 3.0, 10.0)

# (Kürzel, Anzeige, Minuten pro Tag). Der erste Typ ist der Haupttyp (Sensitivität, Ziel-Kurve).
PLAYERS = [
    ("Kurz", "Kurz (30 Min./Tag, Roblox-typisch)", 30),
    ("Normal", "Normal (2 Std./Tag)", 120),
    ("Hardcore", "Hardcore (6 Std./Tag)", 360),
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


def fmt_when(day: float, hours: float) -> str:
    """Spielzeit zuerst (Ziel-Kurve in Minuten/Stunden), Kalendertag in Klammern."""
    if day is None or math.isinf(day):
        return "nie (> 2'000 Jahre)"
    if day >= 365:
        return f"{fmt_duration_play(hours)} ({fmt_days(day)})"
    return f"{fmt_duration_play(hours)} ({fmt_days(day)})"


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
        # Mega fast-paced 08.12.2026: Glück pro Zug, Höchstfaktor des Deckels
        self.luck_per_draw = float(L.get("luckPerDraw") or 0)
        self.cap_max_factor = float(L.get("capMaxFactor") or math.inf)
        # Luck.capFor(0) = Luck.maxEarnedLuck (Rebirth hebt den Deckel später an).
        self.max_earned = L["maxEarnedLuck"]
        # Welle A 08.12.2026: Pets geben kein Glück mehr (Begleiter-Glück entfällt). Fehlen die Werte: 0.
        self.max_companion_luck = float(L.get("maxCompanionLuck") or 0)
        self.max_total = L["maxTotalLuck"]
        self.streak_tiers = sorted(L["streakTiers"], key=lambda t: t["wins"])
        self.pass_mult = L["gamepassMultiplier"]
        self.potion_mult = L["potion"]["multiplier"]
        self.potion_minutes = L["potion"]["durationSeconds"] / 60
        self.companion_luck = L.get("companionLuck") or {}
        self.exponent = L["rarityExponent"]
        self.cap = L["rarityMaxProbability"]
        self.max_non_common = L["maxNonCommonShare"]
        self.one_in = {r: self.rarity_def[r]["oneIn"] for r in self.rarities}

        comp = cfg["companions"]
        self.companion_slots = comp["freeSlots"]
        self.companion_cap = float(comp.get("maxLuckBonus") or 0) if companion_cap is None else companion_cap

        D = cfg["draw"]
        self.cooldown = D["cooldownSeconds"]
        self.fast_cooldown = D["fastOpenCooldownSeconds"]
        self.inventory_slots = D["inventory"]["startSlots"]

        E = cfg["economy"]
        self.eco = E
        mult = cfg["lab"]["costMultiplier"]
        by_rarity = E.get("fusionCostByRarity") or {}
        self.fusion_cost_by_rarity = {r: max(0, math.floor(by_rarity.get(r, 0) * mult + 0.5)) for r in self.rarities}

        # Varianten (feste Chancen, ein Wurf)
        self.variant_q = {}
        rest = 1.0
        for v in cfg["variants"]:
            if v.get("oneIn"):
                self.variant_q[v["id"]] = 1 / v["oneIn"]
                rest -= 1 / v["oneIn"]
        self.variant_q["None"] = rest
        self.variant_ids = [v["id"] for v in cfg["variants"]]
        # Münzen-Wirtschaft 08.12.2026: Verkauf in Münzen (Economy.coins). Ältere Stände: Verkauf in Fossilien.
        C = E.get("coins") or None
        self.coins_enabled = bool(C)
        if C:
            self.sell_price = C["sellPrice"]
            sell_variant = C.get("variantMultiplier") or {}
            br = C.get("battleReward") or {}
            self.coins_win = float(br.get("win") or 0)
            self.coins_loss = float(br.get("loss") or 0)
            bps = C.get("battlePetSeconds") or {}
            self.coins_win_pet_s = float(bps.get("win") or 0)
            self.coins_loss_pet_s = float(bps.get("loss") or 0)
            self.coins_event = float(C.get("eventMultiplier") or 1)
            pi = C.get("petIncome") or {}
            self.pet_base = pi.get("baseByRarity") or {}
            self.pet_per_level = float(pi.get("perLevel") or 0)
            self.pet_max_level_factor = float(pi.get("maxLevelFactor") or 0)
            pet_variant = pi.get("variantMultiplier") or {}
            self.pet_variant_mult = sum(self.variant_q[v] * float(pet_variant.get(v, 1)) for v in self.variant_q)
            # Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): Rate beim Verlassen × min(offline, offlineMaxSeconds)
            self.pet_offline_enabled = bool(pi.get("offlineEnabled"))
            self.pet_offline_max_s = max(float(pi.get("offlineMaxSeconds") or 0), 0.0)
            self.pet_offline_factor = max(float(pi.get("offlineFactor") or 0), 0.0)
            self.pet_offline_cap = max(float(pi.get("offlineCap") or 0), 0.0)
        else:
            self.sell_price = E["sellPrice"]
            sell_variant = E.get("variantSellMultiplier") or {}
            self.coins_win = self.coins_loss = 0.0
            self.coins_win_pet_s = self.coins_loss_pet_s = 0.0
            self.coins_event = 1.0
            self.pet_base = {}
            self.pet_per_level = 0.0
            self.pet_max_level_factor = 0.0
            self.pet_variant_mult = 1.0
            self.pet_offline_enabled = False
            self.pet_offline_max_s = self.pet_offline_factor = self.pet_offline_cap = 0.0
        self.variant_sell_mult = sum(self.variant_q[v] * float(sell_variant.get(v, 1)) for v in self.variant_q)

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
        self.pool_all = {r: [d for d in self.dino_ids if self.dino_rarity[d] == r] for r in self.rarities}

        # Welle E 08.12.2026: Pets geben Münzen UND Glück. Profil je Art (Companions.getPetProfileId: Override, sonst
        # Kampf-Rolle). Im Modell: Durchschnitt der Profil-Faktoren je Seltenheit (der Spieler hat viele Arten; "Beste
        # ausrüsten" mischt Münzen und Glück, darum der Mittelwert statt der Extremwerte).
        profiles = comp.get("petProfiles") or {}
        by_role = comp.get("petProfileByRole") or {}
        overrides = comp.get("petProfileOverrides") or {}
        self.pet_coin_mult = {}
        self.pet_luck_mult = {}
        for r in self.rarities:
            ids = self.pool_all.get(r) or []
            cm = lm = 0.0
            for d in ids:
                prof_id = overrides.get(d) or by_role.get(ds[d].get("role") or "") or "Balanced"
                prof = profiles.get(prof_id) or {}
                cm += float(prof.get("coins", 1) if prof else 1)
                lm += float(prof.get("luck", 1) if prof else 1)
            self.pet_coin_mult[r] = cm / len(ids) if ids else 1.0
            self.pet_luck_mult[r] = lm / len(ids) if ids else 1.0
        pl = comp.get("petLuck") or {}
        self.pet_luck_base = pl.get("baseByRarity") or {}
        self.pet_luck_per_level = float(pl.get("perLevel") or 0)
        self.pet_luck_max_level_factor = float(pl.get("maxLevelFactor") or 0)
        pl_var = pl.get("variantMultiplier") or {}
        self.pet_luck_variant_mult = sum(self.variant_q[v] * float(pl_var.get(v, 1)) for v in self.variant_q)
        self.pet_luck_max_percent = float(pl.get("maxPercent") or 0)
        stacking = L.get("stacking") or {}
        self.pet_luck_factor_cap = float((stacking.get("caps") or {}).get("pets") or math.inf)
        self.pet_luck_for_worlds = bool(L.get("petLuckCountsForWorlds"))

        # Hybride (Kosten = Seltenheit des selteneren Elternteils)
        order = self.rarities
        self.hybrids = [(h["id"], h["parents"][0], h["parents"][1]) for h in cfg["hybrids"]]
        self.hybrid_rarity = {k: v["rarity"] for k, v in cfg["hybridStats"].items()}
        self.hybrid_cost = {}
        for hid, pa, pb in self.hybrids:
            rarer = max(self.dino_rarity[pa], self.dino_rarity[pb], key=order.index)
            self.hybrid_cost[hid] = self.fusion_cost_by_rarity[rarer]

        # Leveln
        lv = cfg["leveling"]
        self.max_level = lv["maxLevel"]
        c = lv["xpCurve"]
        self.xp_need = [0]  # xp_need[n] = XP von Level n auf n+1
        self.cum_xp = [0.0, 0.0]  # cum_xp[level] = Gesamt-XP bis Level
        for n in range(1, self.max_level):
            need = max(1, math.floor(c["baseXp"] + c["growth"] * n ** c["exponent"]))
            self.xp_need.append(need)
            self.cum_xp.append(self.cum_xp[-1] + need)

        # Saison-Pass
        sp = cfg["seasonPass"]
        self.sp = sp
        self.season_days = sp["seasonLengthDays"]
        self.tier_cum = [0]
        for t in range(1, sp["tierCount"] + 1):
            self.tier_cum.append(self.tier_cum[-1] + sp["xpPerTier"]["baseXp"] + sp["xpPerTier"]["growth"] * (t - 1))

        # Spielzeit-Belohnungen
        pt = cfg.get("playtime") or {}
        self.playtime = sorted(pt.get("rewards") or [], key=lambda r: r["minutes"]) if pt.get("enabled") else []

        self.balance = cfg["balance"]

        # Rebirth/Welten 07.12.2026 (Config/Luck.luau capPerRebirth, Config/Rebirth.luau, Config/Worlds.luau)
        self.cap_per_rebirth = max(float(L.get("capPerRebirth") or 0), 0.0)
        W = cfg.get("worlds") or {}
        self.worlds_enabled = bool(W.get("enabled"))
        self.world_order = [p for p in (W.get("order") or []) if p in self.pool] or list(self.portals)
        self.start_world = W.get("startWorld") or self.world_order[0]
        # Mega fast-paced 08.12.2026: 12 Etappen (Config/Worlds.luau stages). Etappen-Pools = Heim-Arten + geliehene.
        self.stage_defs = []
        self.stage_order = []
        self.stage_share = {}
        self.stage_name = {}
        self.stage_world = {}
        if self.worlds_enabled:
            for s in W.get("stages") or []:
                sid = s["id"]
                ids = []
                for d in list(s.get("dinoIds") or []) + list(s.get("borrowed") or []):
                    if d in ds and d not in ids:
                        ids.append(d)
                by = {r: [] for r in self.rarities}
                for d in ids:
                    by[ds[d]["rarity"]].append(d)
                self.pool[sid] = by
                self.stage_defs.append(s)
                self.stage_order.append(sid)
                self.stage_share[sid] = float(s.get("share") or 0)
                self.stage_name[sid] = s.get("name") or sid
                self.stage_world[sid] = s.get("world")
        self.start_stage = W.get("startStage") or (self.stage_order[0] if self.stage_order else self.start_world)
        self.stage_bonus = list(W.get("stageBonus") or [1, 1, 1])
        # Portale ausserhalb der Welten-Reihenfolge sind immer offen (wie Worlds.isUnlocked).
        self.always_open = [p for p in self.portals if p not in self.world_order]
        RB = cfg.get("rebirth") or {}
        self.rebirth_enabled = bool(RB.get("enabled"))
        self.rebirth_factor_per = max(float(RB.get("luckFactorPerRebirth") or 0), 0.0)
        self.required_world = RB.get("requiredWorld") or None
        # Welt-ID als Bedingung = deren Etappe I (wie Worlds.toStage)
        if self.required_world in self.world_order and self.stage_order:
            self.required_world = f"{self.required_world}_1"
        self.rebirth_max = int(RB.get("maxCount") or 0)
        self.rebirth_price_cfg = RB.get("price") or {"base": 0, "linear": 0, "growth": 1, "roundTo": 1, "max": 0}
        # Welle E 08.12.2026: Start-Glück nach dem Rebirth (Rebirth.luckBonus, wie Luck.startLuckFor)
        lb = RB.get("luckBonus") or {}
        self.start_luck_enabled = bool(lb.get("enabled"))
        max_share = min(max(float(lb.get("maxShare") if lb.get("maxShare") is not None else 1), 0.0), 1.0)
        self.start_luck_share = min(max(float(lb.get("startShare") or 0), 0.0), max_share)
        self.start_luck_round = max(int(lb.get("roundTo") or 1), 1)
        # Welle E 08.12.2026: Gamepass der Sitzung (Spielzeit 60 Min.), Luck3x-Faktor, Triple Open, Pass-Wirkungen
        self.session_pass_pool = list((pt.get("sessionPass") or {}).get("pool") or [])
        self.gamepass_mults = {k: float(v) for k, v in (L.get("gamepassMultipliers") or {}).items()}
        self.triple_cards = float(D.get("tripleOpenCardsPerDraw") or 1)

        # Welle B 08.12.2026 (Packs, B1): Münzen-Packs (Stufe 1–7, Pool = Etappen bis maxStage) und Spezial-Packs
        # gegen Fossilien. Ältere Stände ohne `currency`: alles Fossilien-Packs.
        self.pack_cap_rarities = set(E.get("packCapRarities") or [])
        self.fossil_packs = []
        self.coin_packs = []
        for p in E.get("packs") or []:
            if (p.get("currency") or "Fossils") == "Coins":
                self.coin_packs.append(p)
            else:
                self.fossil_packs.append(p)
        self.coin_packs.sort(key=lambda p: p.get("tier") or 0)
        # Welle D 08.12.2026: Rebirth-Traits (Config/Traits.luau)
        TR = cfg.get("traits") or {}
        self.traits_enabled = bool(TR.get("enabled")) and bool(TR.get("list"))
        self.trait_offer_size = max(int(TR.get("offerSize") or 0), 1)
        self.trait_tier_weights = {k: float(v) for k, v in (TR.get("tierWeights") or {}).items()}
        self.trait_tier_order = list(TR.get("tierOrder") or [])
        self.trait_caps = TR.get("caps") or {}
        self.trait_by_id = {d["id"]: d for d in TR.get("list") or []}
        self.trait_offerable = [
            d for d in TR.get("list") or []
            if d.get("offer") and self.trait_tier_weights.get(d["tier"], 0) > 0 and float(d.get("weight") or 0) > 0
        ]
        self._trait_cache = {}
        self.pack_pool = {}  # Pack-ID -> Seltenheit -> [ids] (nur Münzen-Packs mit maxStage)
        for p in self.coin_packs:
            last = p.get("maxStage")
            if not last or last not in self.stage_order:
                continue
            by = {r: [] for r in self.rarities}
            for sid in self.stage_order[: self.stage_order.index(last) + 1]:
                for r in self.rarities:
                    for d in self.pool[sid][r]:
                        if d not in by[r]:
                            by[r].append(d)
            self.pack_pool[p["id"]] = by

    # --- Packs (Welle B 08.12.2026) -------------------------------------------
    @staticmethod
    def pack_price(pack: dict) -> float:
        """Preis in der Währung des Packs (Münzen-Packs: priceCoins, Spezial-Packs: priceCurrency)."""
        if (pack.get("currency") or "Fossils") == "Coins":
            return float(pack.get("priceCoins") or 0)
        return float(pack.get("priceCurrency") or 0)

    def pack_probabilities(self, luck: float, pack: dict) -> dict:
        """Wie Packs.rarityProbabilities: Glück × luckMultiplier, Deckel × capMultiplier für packCapRarities."""
        g = min(max(luck * float(pack.get("luckMultiplier") or 1), 1.0), self.max_total * 100)
        cap_mult = max(float(pack.get("capMultiplier") or 1), 1.0)
        res = {}
        s = 0.0
        for r in self.non_common:
            cap = self.cap[r] * (cap_mult if r in self.pack_cap_rarities else 1.0)
            p = min(g ** self.exponent[r] / self.one_in[r], min(cap, 1.0))
            res[r] = p
            s += p
        if s > self.max_non_common:
            k = self.max_non_common / s
            for r in res:
                res[r] *= k
            s = self.max_non_common
        res["Common"] = max(1 - s, 0.0)
        return res

    # --- Rebirth-Traits (Welle D 08.12.2026) -------------------------------------
    def trait_capped(self, tid: str, stacks: float) -> bool:
        """Wie Traits.isCapped. "Species" (Dino-Boni) gilt als nie voll (viele Arten)."""
        d = self.trait_by_id.get(tid)
        if d is None:
            return True
        if tid == "Species":
            return False
        value = float(d.get("value") or 0)
        return value <= 0 or stacks * value >= float(d.get("max") or 0) - 1e-9

    def trait_pick_probs(self, stacks: dict, mode: str, priority: list) -> dict:
        """Wahrscheinlichkeit je Trait, beim nächsten Rebirth gewählt zu werden. Angebot wie Traits.rollOffer (Karte für
        Karte: Seltenheit nach tierWeights unter den Seltenheiten mit Kandidaten, dann Trait nach weight; ohne Doppelte,
        ohne Traits am Deckel), exakt aufgezählt. mode "random": jede Karte gleich wahrscheinlich; "best": erste nach priority."""
        capped = frozenset(d["id"] for d in self.trait_offerable if self.trait_capped(d["id"], stacks.get(d["id"], 0.0)))
        key = (mode, capped, tuple(priority))
        if key in self._trait_cache:
            return self._trait_cache[key]
        rank = {tid: i for i, tid in enumerate(priority)}
        result: dict = {}

        def card_dist(taken: set) -> dict:
            by_tier: dict = {}
            for d in self.trait_offerable:
                tid = d["id"]
                if tid in capped or (tid in taken and tid != "Species"):
                    continue
                by_tier.setdefault(d["tier"], []).append(d)
            total = sum(self.trait_tier_weights[t] for t in self.trait_tier_order if t in by_tier)
            out: dict = {}
            if total <= 0:
                return out
            for t in self.trait_tier_order:
                if t not in by_tier:
                    continue
                pt = self.trait_tier_weights[t] / total
                ws = sum(float(d["weight"]) for d in by_tier[t])
                for d in by_tier[t]:
                    out[d["id"]] = out.get(d["id"], 0.0) + pt * float(d["weight"]) / ws
            return out

        def finish(offer: list, prob: float):
            if not offer or prob <= 0:
                return
            if mode == "best":
                choice = min(offer, key=lambda t: rank.get(t, len(rank)))
                result[choice] = result.get(choice, 0.0) + prob
            else:
                for t in offer:
                    result[t] = result.get(t, 0.0) + prob / len(offer)

        def walk(offer: list, prob: float):
            if len(offer) >= self.trait_offer_size:
                finish(offer, prob)
                return
            dist = card_dist(set(offer))
            if not dist:
                finish(offer, prob)
                return
            for tid, p in dist.items():
                walk(offer + [tid], prob * p)

        walk([], 1.0)
        self._trait_cache[key] = result
        return result

    def trait_bonuses(self, stacks: dict) -> dict:
        """Wie Traits.getBonuses (nur Wirkungen, die das Modell kennt). Stapel als Erwartungswert (Bruchteile)."""
        caps = self.trait_caps
        b = {"rarity": {}, "variant": {}, "packDiscount": 0.0, "petCoins": 0.0, "fossilsPerWin": 0.0,
             "fusionDiscount": 0.0, "xp": 0.0}
        simple = {"packDiscount": "packDiscount", "petCoins": "petCoins", "fossilsPerWin": "fossilsPerWin",
                  "fusionDiscount": "fusionDiscount", "xp": "xp"}
        for tid, n in stacks.items():
            d = self.trait_by_id.get(tid)
            if d is None or n <= 0:
                continue
            v = min(n * float(d.get("value") or 0), float(d.get("max") or 0))
            e = d.get("effect")
            if e == "rarityChance" and d.get("rarity"):
                r = d["rarity"]
                b["rarity"][r] = min(b["rarity"].get(r, 0.0) + v, float(caps.get("chancePct", math.inf)))
            elif e == "variantChance" and d.get("variant"):
                vid = d["variant"]
                b["variant"][vid] = min(b["variant"].get(vid, 0.0) + v, float(caps.get("chancePct", math.inf)))
            elif e in simple:
                b[e] = min(b[e] + v, float(caps.get(simple[e], math.inf)))
        return b

    @staticmethod
    def apply_rarity_chances(probs: dict, bonus: dict) -> dict:
        """Wie Traits.applyRarityChances: relativ nach dem Glück-Deckel, Gewöhnlich = Rest."""
        if not bonus:
            return probs
        out = {r: p * (1 + max(bonus.get(r, 0.0), 0.0)) for r, p in probs.items() if r != "Common"}
        s = sum(out.values())
        if s > 1:
            out = {r: p / s for r, p in out.items()}
            s = 1.0
        out["Common"] = max(1 - s, 0.0)
        return out

    def variant_probs(self, bonus: dict) -> dict:
        """Wie Variants.getProbabilities(Traits.variantMultipliers): Variante × (1 + Bonus), höchstens ×10, None = Rest."""
        out = {}
        for v in self.cfg["variants"]:
            if v.get("oneIn"):
                out[v["id"]] = min(1 + max(bonus.get(v["id"], 0.0), 0.0), 10.0) / v["oneIn"]
        out["None"] = max(1 - sum(out.values()), 0.0)
        return out

    @staticmethod
    def discounted(price: float, discount: float) -> float:
        """Wie Traits.discounted (Packs, Fusion): gerundet, Rabatt höchstens 90 %."""
        d = min(max(discount, 0.0), 0.9)
        if d <= 0:
            return price
        return max(math.floor(price * (1 - d) + 0.5), 0)

    # --- Rebirth und Welten (07.12.2026) ---------------------------------------
    def cap_for(self, rebirths: int) -> float:
        """Wie Luck.capFor (mega fast-paced 08.12.2026: prozentual mit Höchstfaktor, ganzzahlig)."""
        factor = min((1 + self.cap_per_rebirth) ** rebirths, self.cap_max_factor)
        return math.floor(self.max_earned * factor + 0.5)

    def rebirth_factor(self, rebirths: int) -> float:
        """Wie Rebirth.getLuckFactor (mega fast-paced 08.12.2026: (1 + p)^r)."""
        return (1 + self.rebirth_factor_per) ** rebirths

    @staticmethod
    def round_threshold(value: float) -> float:
        """Wie Worlds.roundThreshold (2 gültige Stellen)."""
        if value <= 0:
            return 0.0
        digits = math.floor(math.log10(value) + 1e-9)
        step = 10 ** max(digits - 1, 0)
        return math.floor(value / step + 0.5) * step

    def stage_threshold(self, sid: str, rebirths: int) -> float:
        """Wie Worlds.getThreshold (Etappe): share × capFor(r) × F(r), gerundet; Start-Etappe 0."""
        if sid == self.start_stage:
            return 0.0
        share = self.stage_share.get(sid, math.inf)
        if share <= 0:
            return 0.0
        return self.round_threshold(share * self.cap_for(rebirths) * self.rebirth_factor(rebirths))

    def rebirth_price(self, rebirths: int) -> float:
        """Wie Rebirth.getPrice."""
        p = self.rebirth_price_cfg
        value = p["base"] * (1 + p["linear"] * rebirths) * p["growth"] ** rebirths
        step = max(int(p["roundTo"]), 1)
        value = math.floor(value / step + 0.5) * step
        return min(max(value, 0), p["max"])

    def wins_for_cap(self, rebirths: int) -> int:
        """Wie Luck.winsForCap (nur Siege, ohne F; Welle E: ohne das Start-Glück)."""
        per_win = self.luck_per_win
        missing = max(self.cap_for(rebirths) - self.start_luck(rebirths), 0)
        return math.ceil(missing / per_win - 1e-9) if per_win > 0 else 10**9

    def draws_for_cap(self, rebirths: int) -> int:
        """Wie Luck.drawsForCap (nur Züge; Welle E: ohne das Start-Glück)."""
        missing = max(self.cap_for(rebirths) - self.start_luck(rebirths), 0)
        return math.ceil(missing / self.luck_per_draw - 1e-9) if self.luck_per_draw > 0 else 10**9

    def start_luck(self, rebirths: int) -> float:
        """Wie Luck.startLuckFor (Welle E 08.12.2026): startShare × capFor(r), gerundet; r = 0: 0."""
        if rebirths <= 0 or not self.start_luck_enabled:
            return 0.0
        cap = self.cap_for(rebirths)
        step = self.start_luck_round
        return min(max(math.floor(self.start_luck_share * cap / step + 0.5) * step, 0.0), cap)

    def earned(self, wins: float, draws: float, rebirths: int) -> float:
        """Wie Luck.getEarnedLuck: Start-Glück + Siege × luckPerWin + Züge × luckPerDraw, gedeckelt, OHNE F."""
        raw = self.start_luck(rebirths) + wins * self.luck_per_win + draws * self.luck_per_draw
        return min(raw, self.cap_for(rebirths))

    def start_unlocked(self) -> list:
        if not self.worlds_enabled:
            return list(self.portals)
        if self.stage_order:
            return [self.start_stage] + list(self.always_open)
        return [self.start_world] + list(self.always_open)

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
        """(gedeckeltes, ungedeckeltes) Pet-Glück (früher Begleiter-Glück, seit Welle A 0) der besten `freeSlots` Dinos.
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
                luck += float(self.companion_luck.get(r, 0) or 0) * (p_at_least - prev)
                prev = p_at_least
        return min(luck, self.companion_cap, self.max_companion_luck), luck

    def pet_coins_per_second(self, owned_by_rarity: dict, level: int) -> float:
        """Münzen-Wirtschaft 08.12.2026: Münzen/s der besten `freeSlots` Pets (Economy.coins.petIncome, Formel des
        Pets-Agenten: Basis je Seltenheit × Level-Faktor × Variante). Level = Level der Team-Dinos (Näherung),
        Variante als Erwartungswert, ohne Hybride (vorsichtig). Nur aktive Spielzeit (Offline: nichts)."""
        if not self.pet_base:
            return 0.0
        # Welle E 08.12.2026: × Münzen-Faktor des Profils (Mittel je Seltenheit)
        base = self._best_slots_sum(
            owned_by_rarity, {r: float(self.pet_base.get(r, 0) or 0) * self.pet_coin_mult.get(r, 1.0) for r in self.rarities}
        )
        level_factor = 1 + self.pet_per_level * max(level - 1, 0)
        if self.pet_max_level_factor > 0:
            level_factor = min(level_factor, self.pet_max_level_factor)
        return base * level_factor * self.pet_variant_mult

    def _best_slots_sum(self, owned_by_rarity: dict, value: dict) -> float:
        """Erwartete Summe eines Werts je Seltenheit über die besten `freeSlots` Exemplare (Poisson, selten zuerst)."""
        order = list(reversed(self.rarities))  # selten -> häufig
        cum = []
        total = 0.0
        for r in order:
            total += owned_by_rarity.get(r, 0.0)
            cum.append((r, total))
        out = 0.0
        for k in range(1, self.companion_slots + 1):
            prev = 0.0
            for r, lam in cum:
                p_at_least = poisson_tail(lam, k)
                out += value.get(r, 0.0) * (p_at_least - prev)
                prev = p_at_least
        return out

    def pet_luck_percent(self, owned_by_rarity: dict, level: int) -> float:
        """Welle E 08.12.2026: Pet-Glück in Prozent der besten `freeSlots` Pets (Companions.getPetLuckBase × Profil,
        Summe gedeckelt mit petLuck.maxPercent). Level wie bei den Münzen (Näherung), Variante als Erwartungswert."""
        if not self.pet_luck_base:
            return 0.0
        base = self._best_slots_sum(
            owned_by_rarity,
            {r: float(self.pet_luck_base.get(r, 0) or 0) * self.pet_luck_mult.get(r, 1.0) for r in self.rarities},
        )
        level_factor = 1 + self.pet_luck_per_level * max(level - 1, 0)
        if self.pet_luck_max_level_factor >= 1:
            level_factor = min(level_factor, self.pet_luck_max_level_factor)
        pct = base * level_factor * self.pet_luck_variant_mult
        if self.pet_luck_max_percent > 0:
            pct = min(pct, self.pet_luck_max_percent)
        return pct

    def pet_luck_factor(self, percent: float) -> float:
        """Wie Luck.compute: 1 + Prozent / 100, höchstens Luck.stacking.caps.pets."""
        return min(1 + max(percent, 0.0) / 100, self.pet_luck_factor_cap)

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
    def sell_value_per_card(self, probs: dict, sell_up_to: str, dup_share: dict | None = None) -> float:
        """Erlös pro gezogener Karte. Verkauft werden nur Doppelte (dup_share = Anteil der Züge einer Seltenheit,
        deren Art man schon hat); ohne dup_share alle Karten."""
        limit = self.rarities.index(sell_up_to)
        # Münzen-Wirtschaft 08.12.2026: in Münzen (Economy.coins.sellPrice × Event-Faktor), sonst Fossilien
        return sum(
            probs[r] * float(self.sell_price.get(r, 0) or 0) * (dup_share[r] if dup_share else 1.0)
            for r in self.rarities[: limit + 1]
        ) * self.variant_sell_mult * (self.coins_event if self.coins_enabled else 1.0)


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


def overlap(a: float, b: float, intervals: list[tuple[float, float]]) -> float:
    """Anteil von [a, b), der von der Vereinigung der Intervalle bedeckt ist."""
    if b <= a or not intervals:
        return 0.0
    covered = 0.0
    cur_end = a
    for s, e in sorted(intervals):
        s2, e2 = max(s, cur_end), min(e, b)
        if e2 > s2:
            covered += e2 - s2
            cur_end = e2
    return covered / (b - a)


# ---------------------------------------------------------------------------
# Simulation eines Spielertyps
# ---------------------------------------------------------------------------
class Result:
    def __init__(self):
        self.first_day = {}  # Seltenheit -> Kalendertag (Median, gezogen), inf wenn nie
        self.first_hours = {}  # Spielstunden
        self.first_variant_day = {}
        self.first_variant_hours = {}
        self.share_after = {}  # (Seltenheit, Tag) -> Anteil der Spieler mit >= 1
        self.lexicon = {}  # Tag -> dict
        self.level = {}  # Tag -> Level
        self.level_when = {}  # Ziel-Level -> (Tag, Spielstunden)
        self.first_battle_levels = (0, 0)  # (Level nach erstem Sieg, nach erster Niederlage), Start Level 1
        self.balance = {}  # Tag -> Fossilien
        self.income = {}  # Tag -> dict pro Tag
        self.gross_when = {}  # Pack-ID -> (Tag, Spielstunden), ab dem die Einnahmen den Preis decken
        self.luck = {}  # Tag -> Gesamtglück (ohne Serie, ohne Trank)
        self.luck_cap_when = (math.inf, math.inf)
        self.companion_cap_day = math.inf
        self.companion = {}
        self.season_tier = []
        self.cards_per_hour = 0.0
        self.inventory_full_minutes = 0.0
        self.hybrid_first_when = (math.inf, math.inf)
        self.hybrid_by_rarity_when = {}  # Seltenheit (seltenerer Elternteil) -> (Tag, Stunden) erster Hybrid dieser Stufe
        self.gifts_per_day = {}
        self.fusions = {}
        # Rebirth/Welten 07.12.2026
        self.world_when = {}  # (Durchgang, Portal) -> (Kalendertag, Spielstunden seit Durchgangsbeginn)
        self.rebirth_when = {}  # n -> (Kalendertag, Spielstunden gesamt) des n-ten Rebirths
        self.rebirth_price = {}  # n -> bezahlter Preis
        self.pass_first = {}  # (Durchgang, Seltenheit) -> (Kalendertag, Spielstunden seit Durchgangsbeginn)
        self.rebirth_count = {}  # Tag -> Anzahl Rebirths
        # Mega fast-paced 08.12.2026
        self.stage_when = {}  # (Durchgang, Etappe) -> (Kalendertag, Minuten seit Durchgangsbeginn, Spielstunden gesamt)
        self.rebirth_fossils = {}  # n -> Fossilien direkt vor dem Bezahlen
        self.snapshots = {}  # Spielstunden -> dict (Was hat man nach ...)
        # Münzen-Wirtschaft 08.12.2026
        self.coins_balance = {}  # Tag -> Münzen am Tagesende
        self.coin_income = {}  # Tag -> {"battle", "sell", "pet"} pro Tag
        self.coins_lost = {}  # n -> Münzen, die der n-te Rebirth auf 0 setzt
        self.coin_minute = {}  # Spielstunden (SNAP_HOURS) -> Münzen pro Spielminute aus {"battle", "sell", "pet"}
        # Welle B 08.12.2026 (Packs, B1): Münzen-Verlauf je Durchgang (nur Rebirth-Läufe, ohne Pack-Käufe gerechnet,
        # wenn buy_packs aus ist) und Pack-Käufe
        self.pass_coin_trace = {}  # Durchgang -> [(Minuten seit Durchgangsbeginn, Münzen, Pet-Münzen/s)]
        self.pass_minutes = {}  # Durchgang -> Dauer in Minuten (abgeschlossene Durchgänge)
        self.pack_buys = {}  # Durchgang -> {Pack-ID: Anzahl}
        self.pack_first = {}  # Pack-ID -> (Durchgang, Minuten seit Durchgangsbeginn, Spielstunden gesamt) erster Kauf
        self.packs_opened = {}  # Spielstunden (SNAP_HOURS) -> Packs insgesamt
        self.pack_coins_spent = 0.0
        # Welle D 08.12.2026: Rebirth-Traits (Erwartungswerte) und Pet-Offline-Einkommen
        self.trait_stacks = {}  # n -> erwartete Stapel je Trait nach dem n-ten Rebirth
        self.trait_bonus = {}  # n -> Traits-Boni (Game.trait_bonuses) nach dem n-ten Rebirth
        self.offline_coins = 0.0  # Münzen aus Pet-Offline-Einkommen insgesamt
        self.offline_per_day = {}  # Tag -> Gutschrift beim Beitritt


def simulate(game: Game, minutes_per_day: float, luck_pass: bool, a: dict, rebirth: bool = False) -> Result:
    """rebirth=True: Rebirth, sobald möglich (Rebirth/Welten 07.12.2026). Sonst nie (Haupttabellen)."""
    res = Result()
    w = a["win_rate"]
    s_draw = a["draw_share"]
    free_slots = max(game.inventory_slots - a["kept_slots"], 1)
    sec_per_card = game.cooldown + a["sell_overhead_seconds"] / free_slots
    sec_per_card_fast = game.fast_cooldown + a["sell_overhead_seconds"] / free_slots
    res.cards_per_hour = 3600 / sec_per_card
    res.inventory_full_minutes = free_slots * game.cooldown / 60

    xp_per_battle = w * game.eco["xpPerWin"] + (1 - w) * game.eco["xpPerLoss"]
    fossils_per_battle = w * game.eco["currencyPerWin"] + (1 - w) * game.eco["currencyPerLoss"]
    # Münzen-Wirtschaft 08.12.2026: Münzen pro Kampf (Economy.coins.battleReward)
    def coins_per_battle_at(pet_rate: float) -> float:
        # Economy.getBattleCoins: max(battleReward, battlePetSeconds × Pet-Münzen/s)
        win = max(game.coins_win, game.coins_win_pet_s * pet_rate)
        loss = max(game.coins_loss, game.coins_loss_pet_s * pet_rate)
        return (w * win + (1 - w) * loss) * game.coins_event

    coins_per_battle = coins_per_battle_at(0.0)
    sp = game.sp
    pass_xp_per_battle = w * sp["xpPerWin"] + (1 - w) * sp["xpPerLoss"]
    base_mult = game.pass_mult if luck_pass else 1.0
    res.first_battle_levels = (
        game.level_for_xp(game.eco["xpPerWin"]),
        game.level_for_xp(game.eco["xpPerLoss"]),
    )

    rewards = [r for r in game.playtime if r["minutes"] <= minutes_per_day] if a["playtime_rewards"] else []
    potion_iv = []
    boost_iv = {"Luck2x": [], "FastOpen": []}
    for r in rewards:
        if r["kind"] == "Potion":
            potion_iv.append((r["minutes"], r["minutes"] + (r.get("seconds") or 0) / 60))
        elif r["kind"] == "Boost" and r.get("passKey") in boost_iv:
            boost_iv[r["passKey"]].append((r["minutes"], r["minutes"] + (r.get("seconds") or 0) / 60))
    res.gifts_per_day = {r: sum(1 for x in rewards if x["kind"] == "Dino" and x.get("rarity") == r) for r in game.rarities}
    # Welle E 08.12.2026: Gamepass der Sitzung (Spielzeit, meist 60 Min.): zufällig aus dem Pool ohne eigene Pässe, gilt
    # bis zum Ende der Sitzung. Im Modell als Erwartungswert (jeder Pass mit gleichem Gewicht). Wirkung im Modell:
    # Luck2x/Luck3x (Glück), FastOpen (Abklingzeit), TripleOpen (Karten pro Zug), DoubleFossils (Fossilien aus Kämpfen),
    # DoubleXp (XP). AutoOpen und RebirthDiscount wirken im Modell nicht (vorsichtig).
    sess_start = next((float(x["minutes"]) for x in rewards if x["kind"] == "SessionPass"), None)
    sess_pool = [k for k in game.session_pass_pool if not (luck_pass and k == "Luck2x")]
    sess_w = {k: 1 / len(sess_pool) for k in sess_pool} if sess_start is not None and sess_pool else {}
    sess_iv = [(sess_start, math.inf)] if sess_w else []

    lam = {d: 0.0 for d in game.dino_ids}  # erwartete Exemplare je Art (gezogen + geschenkt)
    dup_share = {r: 0.0 for r in game.rarities}  # Anteil der Züge je Seltenheit, deren Art schon da ist
    hazard = {r: 0.0 for r in game.rarities}
    vhazard = {v: 0.0 for v in game.variant_q if v != "None"}
    luck_wins = 0.0
    total_xp = 0.0
    fossils = 0.0
    gross = 0.0
    fused = {hid: 0.0 for hid, _, _ in game.hybrids}
    potion_bank = 0.0  # Trank-Minuten aus dem Saison-Pass (Vorrat)
    season_xp = 0.0
    season_tier_claimed = 0
    play_hours = 0.0
    companion_luck = 0.0
    # Münzen-Wirtschaft 08.12.2026
    coins = 0.0
    pet_rate = 0.0  # Münzen pro Sekunde der Pets
    pet_luck_pct = 0.0  # Welle E 08.12.2026: Pet-Glück in Prozent (Faktor im Produkt)
    keep_dinos = bool(a.get("keep_dinos", True))  # Welle E 08.12.2026: Dinos bleiben beim Rebirth (Level 1)
    # Rebirth/Welten 07.12.2026
    lam_off = {d: 0.0 for d in game.dino_ids}  # Exemplare früherer Durchgänge (zählen nur fürs Lexikon)
    fused_off = {hid: 0.0 for hid, _, _ in game.hybrids}
    rebirths = 0
    unlocked = game.start_unlocked()
    # Welle D 08.12.2026: Rebirth-Traits (nur Rebirth-Läufe). Stapel als Erwartungswert, Boni zentral wie Traits.getBonuses.
    trait_mode = a.get("traits", "off") if (rebirth and game.traits_enabled) else "off"
    trait_priority = list(a.get("trait_priority") or [])
    trait_stacks: dict = {}
    tb = game.trait_bonuses(trait_stacks)
    variant_q = dict(game.variant_q)
    # Mega fast-paced 08.12.2026: Glücks-Züge im Durchgang, Gratis-Dinos des Durchgangs (Seltenheiten)
    luck_draws = 0.0
    pass_gifts: list = []
    gifted = {r: 0.0 for r in game.rarities}
    snap_left = list(SNAP_HOURS) if rebirth else []
    # Welle B 08.12.2026: Pack-Käufe (nur Rebirth-Lauf mit a["buy_packs"])
    buy_packs = bool(rebirth and a.get("buy_packs") and game.coin_packs and game.coins_enabled)
    pass_income = 0.0  # Münzen-Einnahmen im laufenden Durchgang (vor Käufen)
    prev_pass_income = 0.0
    packs_total = 0
    pack_allow = 0.0  # angesparte Kauf-Erlaubnis (pack_max_per_minute)
    pass_idx = 1
    pass_start_hours = 0.0
    pass_hazard = {r: 0.0 for r in game.rarities}
    fine_until = a["fine_days"]
    res.world_when[(1, game.start_world)] = (0.0, 0.0)
    res.stage_when[(1, game.start_stage)] = (0.0, 0.0, 0.0)
    LN2 = math.log(2)
    # Welle B 08.12.2026: "Pack leistbar ab" (Einnahmen seit Spielbeginn) nur für die Spezial-Packs gegen Fossilien
    packs = list(game.fossil_packs)
    hyb_by_cost = sorted(game.hybrids, key=lambda h: game.hybrid_cost[h[0]])
    hyb_rarer = {
        hid: max(game.dino_rarity[pa], game.dino_rarity[pb], key=game.rarities.index) for hid, pa, pb in game.hybrids
    }

    uses = {}
    for hid, pa, pb in game.hybrids:
        uses.setdefault(pa, []).append((hid, pb))
        uses.setdefault(pb, []).append((hid, pa))

    def hybrids_possible() -> dict:
        # Pro Elternteil die Hybride nach Leichtigkeit (anderer Elternteil häufiger zuerst) ordnen
        rank = {}
        for parent, lst in uses.items():
            ordered = sorted(lst, key=lambda t: -lam[t[1]])
            for i, (hid, _) in enumerate(ordered, start=1):
                rank[(hid, parent)] = i
        return {hid: poisson_tail(lam[pa], rank[(hid, pa)]) * poisson_tail(lam[pb], rank[(hid, pb)]) for hid, pa, pb in game.hybrids}

    def owned_by_rarity() -> dict:
        out = {r: 0.0 for r in game.rarities}
        for d, l in lam.items():
            out[game.dino_rarity[d]] += l
        return out

    def record_lexicon(day: int):
        # Lexikon zählt auch Dinos früherer Durchgänge (Rebirth löscht das Lexikon nicht).
        ever = {d: lam[d] + lam_off[d] for d in lam}
        species = sum(1 - math.exp(-l) for l in ever.values())
        slots = sum(1 - math.exp(-l * q) for l in ever.values() for q in game.variant_q.values())
        by_rarity = {r: 0.0 for r in game.rarities}
        for d, l in ever.items():
            by_rarity[game.dino_rarity[d]] += 1 - math.exp(-l)
        hybrids = sum(fused.values()) + sum(fused_off.values())
        res.lexicon[day] = {"species": species, "slots": slots, "hybrids": hybrids, "by_rarity": by_rarity}

    def open_pool(rarity: str) -> list:
        """Arten dieser Seltenheit in den offenen Portalen (ohne Doppelte)."""
        seen = []
        for pid in unlocked:
            for d in game.pool[pid][rarity]:
                if d not in seen:
                    seen.append(d)
        return seen

    def allocate(cards_by_rarity: dict):
        """Gezogene Karten eines Blocks gehen an das Portal mit den meisten neuen Arten pro Zug."""
        total = sum(cards_by_rarity.values())
        if total <= 0:
            return
        best, best_val = None, -1.0
        for pid in unlocked:  # Rebirth/Welten 07.12.2026: nur offene Portale
            val = 0.0
            for r in game.rarities:
                ids = game.pool[pid][r]
                if ids and cards_by_rarity[r] > 0:
                    val += sum(math.exp(-lam[d]) for d in ids) * cards_by_rarity[r] / len(ids)
            if val > best_val:
                best, best_val = pid, val
        for r in game.rarities:
            ids = game.pool[best][r]
            if not ids:
                # Stufe im Portal leer: DrawService nimmt die nächst häufigere Stufe
                for r2 in reversed(game.rarities[: game.rarities.index(r)]):
                    if game.pool[best][r2]:
                        ids = game.pool[best][r2]
                        break
            if ids:
                add = cards_by_rarity[r] / len(ids)
                for d in ids:
                    lam[d] += add

    def update_dup_share():
        for r in game.rarities:
            ids = open_pool(r)
            dup_share[r] = 1 - sum(math.exp(-lam[d]) for d in ids) / len(ids) if ids else 1.0

    def gift(rarity: str):
        ids = open_pool(rarity)  # PlaytimeService: nur Arten aus offenen Welten
        if ids:
            for d in ids:
                lam[d] += 1 / len(ids)
            gifted[rarity] += 1

    def try_fusion(day: int, hours: float):
        nonlocal fossils
        possible = hybrids_possible()
        spent = 0.0
        for hid, _, _ in hyb_by_cost:
            room = possible[hid] - fused[hid]
            if room <= 1e-9:
                continue
            cost = game.discounted(game.hybrid_cost[hid], tb["fusionDiscount"])  # Welle D: Trait "Fusions-Rabatt"
            # Rebirth-Läufe: Fossilien bis zum nächsten Rebirth-Preis sind reserviert.
            reserve = game.rebirth_price(rebirths) if rebirth and a["rebirth_reserve"] and game.rebirth_enabled else 0.0
            budget = max(fossils - reserve, 0.0)
            can = room if cost <= 0 else min(room, budget / cost)
            if can > 0:
                fused[hid] += can
                spent += can * cost
                fossils -= can * cost
        total = sum(fused.values())
        if total >= 0.5 and math.isinf(res.hybrid_first_when[0]):
            res.hybrid_first_when = (day, hours)
        for hid, rr in hyb_rarer.items():
            if rr not in res.hybrid_by_rarity_when:
                tot_r = sum(fused[h] for h, r2 in hyb_rarer.items() if r2 == rr)
                if tot_r >= 0.5:
                    res.hybrid_by_rarity_when[rr] = (day, hours)
        return spent

    horizon = a["rebirth_horizon_days"] if rebirth else a["horizon_days"]
    last_day = horizon if rebirth else a["extrapolate_days"]
    day = 0
    day_hazard = {r: 0.0 for r in game.rarities}
    day_vhazard = {v: 0.0 for v in vhazard}
    while day < last_day:
        day += 1
        if day > horizon:
            # Hochrechnung: Glück wie am letzten vollen Tag (gedeckelt), nur noch erste Treffer.
            for r in game.rarities:
                before = hazard[r]
                hazard[r] += day_hazard[r]
                if r not in res.first_day and hazard[r] >= LN2 and day_hazard[r] > 0:
                    frac = (LN2 - before) / (hazard[r] - before)
                    res.first_day[r] = day - 1 + frac
                    res.first_hours[r] = play_hours + frac * minutes_per_day / 60
            for v in vhazard:
                before = vhazard[v]
                vhazard[v] += day_vhazard[v]
                if v not in res.first_variant_day and vhazard[v] >= LN2:
                    frac = (LN2 - before) / (vhazard[v] - before)
                    res.first_variant_day[v] = day - 1 + frac
                    res.first_variant_hours[v] = play_hours + frac * minutes_per_day / 60
            play_hours += minutes_per_day / 60
            if len(res.first_day) == len(game.rarities) and len(res.first_variant_day) == len(vhazard):
                break
            continue

        # Rebirth: der Tag nach einem Rebirth wieder in 1-Minuten-Schritten (fine_until).
        # Mega fast-paced 08.12.2026: Rebirth-Läufe bis rebirth_fine_hours Spielzeit immer in 1-Minuten-Schritten.
        fine_now = day <= fine_until or (rebirth and play_hours < a["rebirth_fine_hours"])
        step = 1.0 if fine_now else float(a["coarse_step_minutes"])
        n_steps = max(1, math.ceil(minutes_per_day / step))
        # Blöcke für die Portalwahl/Pets/Fusion: an den ersten Tagen jeder Schritt, sonst etwa 8 pro Tag.
        chunk_every = 1 if fine_now else max(1, n_steps // 8)
        chunk_cards = {r: 0.0 for r in game.rarities}
        day_hazard = {r: 0.0 for r in game.rarities}
        day_vhazard = {v: 0.0 for v in vhazard}
        inc = {"battle": 0.0, "sell": 0.0, "pass": 0.0, "playtime": 0.0, "fusion": 0.0}
        coin_inc = {"battle": 0.0, "sell": 0.0, "pet": 0.0, "offline": 0.0, "playtime": 0.0}
        battles_today = 0.0
        # Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): beim Beitritt Pet-Rate beim Verlassen (Ende der letzten
        # Sitzung) × min(Offline-Zeit, offlineMaxSeconds). Eine Sitzung pro Tag: offline = 24 Std. minus Sitzung.
        if day > 1 and game.coins_enabled and game.pet_offline_enabled and pet_rate > 0:
            away = max(24 * 60 - minutes_per_day, 0.0) * 60
            credit = pet_rate * min(away, game.pet_offline_max_s) * game.pet_offline_factor
            if game.pet_offline_cap > 0:
                credit = min(credit, game.pet_offline_cap)
            coins += credit
            pass_income += credit
            coin_inc["offline"] += credit
            res.offline_coins += credit
            res.offline_per_day[day] = credit

        for k in range(n_steps):
            t0 = k * step
            t1 = min((k + 1) * step, minutes_per_day)
            dt = t1 - t0
            if dt <= 0:
                break
            # Trank: Spielzeit-Belohnung, dazu Vorrat aus dem Saison-Pass für unbedeckte Zeit
            pc = overlap(t0, t1, potion_iv)
            if pc < 1 and potion_bank > 0:
                use = min(potion_bank, (1 - pc) * dt)
                potion_bank -= use
                pc += use / dt
            # Welle E 08.12.2026: Anteil des Schritts mit Gamepass der Sitzung (Erwartungswert je Pass)
            spc = overlap(t0, t1, sess_iv)
            lc = 0.0 if luck_pass else min(overlap(t0, t1, boost_iv["Luck2x"]) + spc * sess_w.get("Luck2x", 0.0), 1.0)
            l3 = spc * sess_w.get("Luck3x", 0.0)
            fc = min(overlap(t0, t1, boost_iv["FastOpen"]) + spc * sess_w.get("FastOpen", 0.0), 1.0)
            tc = spc * sess_w.get("TripleOpen", 0.0)
            dfc = spc * sess_w.get("DoubleFossils", 0.0)
            dxc = spc * sess_w.get("DoubleXp", 0.0)

            battles = dt * (1 - s_draw) * 60 / a["battle_cycle_seconds"]
            wins = battles * w
            draws_n = dt * s_draw * 60 * ((1 - fc) / sec_per_card + fc / sec_per_card_fast)
            cards = draws_n * (1 + (game.triple_cards - 1) * tc)  # Triple Open: mehr Karten, gleich viele Züge

            # Mega fast-paced 08.12.2026 (Luck.compute): erspieltes Glück = Siege × luckPerWin + Züge × luckPerDraw,
            # gedeckelt mit capFor(r), OHNE F. F wirkt genau einmal, als Faktor im Produkt.
            factor = game.rebirth_factor(rebirths)
            cap_now = game.cap_for(rebirths)
            earned = game.earned(luck_wins + wins / 2, luck_draws + cards / 2, rebirths)
            additive = game.base_luck + earned + companion_luck
            probs = {r: 0.0 for r in game.rarities}
            # Welle E 08.12.2026: Pet-Glück als Faktor nach dem Rebirth-Faktor (Luck.compute, Deckel caps.pets)
            pet_mult = game.pet_luck_factor(pet_luck_pct)
            # Gamepass-Faktor: der höchste zählt (Luck.gamepassMultipliers). Luck3x nur aus dem Gamepass der Sitzung.
            gp3 = game.gamepass_mults.get("Luck3x", game.pass_mult)
            w3 = min(l3, 1.0)
            w2 = lc * (1 - w3)
            gp_states = ((base_mult, 1 - w2 - w3), (base_mult * game.pass_mult, w2), (max(gp3, base_mult), w3))
            for potion_on, wp in ((False, 1 - pc), (True, pc)):
                for gp, wb in gp_states:
                    weight = wp * wb
                    if weight <= 0:
                        continue
                    mult = gp * factor * pet_mult * (game.potion_mult if potion_on else 1.0)
                    pr = game.expected_probabilities(additive, mult, w)
                    for r in probs:
                        probs[r] += weight * pr[r]
            # Welle D 08.12.2026: Traits "Glück auf Legendär/Mythisch/Secret" (relativ, nach dem Glück-Deckel)
            if tb["rarity"]:
                probs = game.apply_rarity_chances(probs, tb["rarity"])

            now_hours = play_hours + t0 / 60
            for r in game.rarities:
                before = hazard[r]
                add = cards * probs[r]
                hazard[r] += add
                day_hazard[r] += add
                if r not in res.first_day and hazard[r] >= LN2:
                    frac = (LN2 - before) / (hazard[r] - before)
                    res.first_day[r] = day - 1 + (t0 + frac * dt) / minutes_per_day
                    res.first_hours[r] = now_hours + frac * dt / 60
            # Erste Karte je Durchgang (Rebirth 07.12.2026), Spielzeit ab Durchgangsbeginn
            for r in game.rarities:
                before = pass_hazard[r]
                add = cards * probs[r]
                pass_hazard[r] += add
                if (pass_idx, r) not in res.pass_first and pass_hazard[r] >= LN2 and add > 0:
                    frac = (LN2 - before) / (pass_hazard[r] - before)
                    res.pass_first[(pass_idx, r)] = (
                        day - 1 + (t0 + frac * dt) / minutes_per_day,
                        now_hours + frac * dt / 60 - pass_start_hours,
                    )
            for v in vhazard:
                before = vhazard[v]
                add = cards * variant_q[v]  # Welle D: Traits "Glück auf Gold/Shadow"
                vhazard[v] += add
                day_vhazard[v] += add
                if v not in res.first_variant_day and vhazard[v] >= LN2:
                    frac = (LN2 - before) / (vhazard[v] - before)
                    res.first_variant_day[v] = day - 1 + (t0 + frac * dt) / minutes_per_day
                    res.first_variant_hours[v] = now_hours + frac * dt / 60

            for r in game.rarities:
                chunk_cards[r] += cards * probs[r]
            luck_wins += wins
            luck_draws += draws_n  # Glücks-Züge zählen Züge (Triple Open: 3 Karten, 1 Zug)
            battles_today += battles
            end_hours = play_hours + t1 / 60
            end_day = day - 1 + t1 / minutes_per_day
            earned_end = game.earned(luck_wins, luck_draws, rebirths)
            if rebirths == 0 and earned_end >= cap_now - 1e-9 and math.isinf(res.luck_cap_when[0]):
                res.luck_cap_when = (end_day, end_hours)

            # Fossilien
            # Welle D 08.12.2026: Trait "Fossilien pro Sieg" (nur Siege, wie BattleService)
            e_b = battles * (fossils_per_battle + w * game.eco["currencyPerWin"] * tb["fossilsPerWin"])
            e_b *= 1 + dfc  # Welle E: DoubleFossils als Gamepass der Sitzung (Erwartungswert)
            e_s = cards * game.sell_value_per_card(probs, a["sell_up_to"], dup_share)
            # Münzen-Wirtschaft 08.12.2026: Verkauf bringt Münzen (keine Fossilien mehr); Kämpfe und Pets auch Münzen
            if game.coins_enabled:
                c_b = battles * coins_per_battle_at(pet_rate)
                c_p = pet_rate * dt * 60
                coins += e_s + c_b + c_p
                coin_inc["sell"] += e_s
                coin_inc["battle"] += c_b
                coin_inc["pet"] += c_p
                pass_income += e_s + c_b + c_p
                e_s = 0.0
                if buy_packs:
                    # Welle B 08.12.2026: Pack-Käufe mit Münzen (Kaufregel in ASSUMPTIONS)
                    ref = a["pack_target_share"] * prev_pass_income
                    target = game.coin_packs[0]
                    def coin_price(cp):  # Welle D: Trait "Pack-Rabatt"
                        return game.discounted(game.pack_price(cp), tb["packDiscount"])

                    for cp in game.coin_packs:
                        if coin_price(cp) <= ref:
                            target = cp
                    pack_allow = min(pack_allow + a["pack_max_per_minute"] * dt, a["pack_max_per_minute"] * 2)
                    # Glück beim Öffnen: Grundglück × Rebirth-Faktor × Gamepass (ohne Serie, Trank, Boost: vorsichtig)
                    luck_now = min(max(additive * factor * base_mult, 1.0), game.max_total)
                    while pack_allow >= 1 and coins >= coin_price(target):
                        best = target
                        for cp in game.coin_packs:
                            if coin_price(cp) <= coins and coin_price(cp) >= coin_price(best):
                                best = cp
                        price = coin_price(best)
                        coins -= price
                        pack_allow -= 1
                        packs_total += 1
                        res.pack_coins_spent += price
                        res.pack_buys.setdefault(pass_idx, {})
                        res.pack_buys[pass_idx][best["id"]] = res.pack_buys[pass_idx].get(best["id"], 0) + 1
                        if best["id"] not in res.pack_first:
                            res.pack_first[best["id"]] = (pass_idx, (end_hours - pass_start_hours) * 60, end_hours)
                        n_cards = float(best.get("cardCount") or 0)
                        pp = game.apply_rarity_chances(game.pack_probabilities(luck_now, best), tb["rarity"])
                        pool = game.pack_pool.get(best["id"]) or {r: open_pool(r) for r in game.rarities}
                        for r in game.rarities:
                            add_cards = n_cards * pp[r]
                            ids = pool.get(r) or []
                            if not ids:
                                for r2 in reversed(game.rarities[: game.rarities.index(r)]):
                                    if pool.get(r2):
                                        ids = pool[r2]
                                        break
                            if ids and add_cards > 0:
                                for d in ids:
                                    lam[d] += add_cards / len(ids)
                            # zählt als "gezogen" (erste Mythisch/Secret), Zeitpunkt = Ende des Schritts
                            hazard[r] += add_cards
                            day_hazard[r] += add_cards
                            if r not in res.first_day and hazard[r] >= LN2:
                                res.first_day[r] = end_day
                                res.first_hours[r] = end_hours
                            pass_hazard[r] += add_cards
                            if (pass_idx, r) not in res.pass_first and pass_hazard[r] >= LN2 and add_cards > 0:
                                res.pass_first[(pass_idx, r)] = (end_day, end_hours - pass_start_hours)
                        # Doppelte bis Episch verkaufen (wie beim Ziehen)
                        sale = n_cards * game.sell_value_per_card(pp, a["sell_up_to"], dup_share)
                        coins += sale
                        coin_inc["sell"] += sale
                if rebirth:
                    res.pass_coin_trace.setdefault(pass_idx, []).append(
                        ((end_hours - pass_start_hours) * 60, coins, pet_rate)
                    )
            e_p = 0.0
            # Spielzeit-Belohnungen, die in diesem Schritt fällig werden (sofort abgeholt)
            for r in rewards:
                if t0 < r["minutes"] <= t1 or (k == 0 and r["minutes"] <= 0):
                    if r["kind"] == "Dino":
                        gift(r.get("rarity", "Common"))
                        pass_gifts.append(r.get("rarity", "Common"))
                    elif r["kind"] == "Currency":
                        e_p += r.get("amount") or 0
                    elif r["kind"] == "Coins" and game.coins_enabled:
                        # Welle E 08.12.2026: Münzen = max(amount, petSeconds × Pet-Münzen/s) (PlaytimeService)
                        amt = max(float(r.get("amount") or 0), float(r.get("petSeconds") or 0) * pet_rate)
                        coins += amt
                        pass_income += amt
                        coin_inc["playtime"] += amt
            fossils += e_b + e_s + e_p
            gross += e_b + e_s + e_p
            inc["battle"] += e_b
            inc["sell"] += e_s
            inc["playtime"] += e_p
            for pack in packs:
                if pack["id"] not in res.gross_when and gross >= pack["priceCurrency"]:
                    res.gross_when[pack["id"]] = (end_day, end_hours)

            # XP
            total_xp += battles * xp_per_battle * (1 + tb["xp"]) * (1 + dxc)  # Welle D: Trait "XP-Bonus"; Welle E: DoubleXp
            lvl = game.level_for_xp(total_xp)
            for target in LEVEL_TARGETS:
                if lvl >= target and target not in res.level_when:
                    res.level_when[target] = (end_day, end_hours)

            if (k + 1) % chunk_every == 0 or k == n_steps - 1:
                allocate(chunk_cards)
                update_dup_share()
                chunk_cards = {r: 0.0 for r in game.rarities}
                companion_luck, raw = game.companion_bonus(owned_by_rarity())
                if game.companion_cap > 0 and raw >= game.companion_cap and math.isinf(res.companion_cap_day):
                    res.companion_cap_day = end_day
                pet_rate = game.pet_coins_per_second(owned_by_rarity(), lvl) * (1 + tb["petCoins"])  # Welle D: Trait "Pet-Münzen"
                pet_luck_pct = game.pet_luck_percent(owned_by_rarity(), lvl)  # Welle E 08.12.2026
                inc["fusion"] -= try_fusion(end_day, end_hours)

            # Welten/Etappen (mega fast-paced 08.12.2026): nacheinander über das Welten-Glück (ohne Serie/Trank/Gamepass),
            # Schwellen relativ zu Deckel × F der Stufe (Worlds.getThreshold).
            if game.worlds_enabled and game.stage_order:
                world_luck = (game.base_luck + earned_end + companion_luck) * factor
                if game.pet_luck_for_worlds:  # Welle E: Luck.petLuckCountsForWorlds (Standard aus)
                    world_luck *= game.pet_luck_factor(pet_luck_pct)
                for sid in game.stage_order:
                    if sid in unlocked:
                        continue
                    if world_luck >= game.stage_threshold(sid, rebirths):
                        unlocked.append(sid)
                        res.stage_when[(pass_idx, sid)] = (end_day, (end_hours - pass_start_hours) * 60, end_hours)
                        if game.stage_world.get(sid) and sid.endswith("_1"):
                            res.world_when[(pass_idx, game.stage_world[sid])] = (end_day, end_hours - pass_start_hours)
                        update_dup_share()
                    else:
                        break

            # Rebirth, sobald möglich (nur Rebirth-Läufe)
            if rebirth and game.rebirth_enabled and rebirths < game.rebirth_max:
                price = game.rebirth_price(rebirths)
                world_ok = (not game.worlds_enabled) or (not game.required_world) or game.required_world in unlocked
                cap_ok = earned_end >= cap_now - 1e-9
                if world_ok and cap_ok and fossils >= price:
                    res.rebirth_fossils[rebirths + 1] = fossils
                    fossils -= price
                    # Münzen-Wirtschaft 08.12.2026: der Rebirth setzt die Münzen auf 0 (Fossilien bleiben)
                    res.coins_lost[rebirths + 1] = coins
                    coins = 0.0
                    pet_rate = 0.0
                    rebirths += 1
                    res.rebirth_when[rebirths] = (end_day, end_hours)
                    res.rebirth_price[rebirths] = price
                    # Welle D 08.12.2026: 1 Trait aus 3 (sofort gewählt; der nächste Rebirth wartet im Spiel auf die Wahl)
                    if trait_mode != "off":
                        for tid, pr_t in game.trait_pick_probs(trait_stacks, trait_mode, trait_priority).items():
                            trait_stacks[tid] = trait_stacks.get(tid, 0.0) + pr_t
                        tb = game.trait_bonuses(trait_stacks)
                        variant_q = game.variant_probs(tb["variant"])
                        res.trait_stacks[rebirths] = dict(trait_stacks)
                        res.trait_bonus[rebirths] = tb
                    # Welle E 08.12.2026: Dinos und Hybride bleiben (nur Level 1). keep_dinos = False rechnet die alte Regel.
                    if not keep_dinos:
                        for d in lam:
                            lam_off[d] += lam[d]
                            lam[d] = 0.0
                        for hid in fused:
                            fused_off[hid] += fused[hid]
                            fused[hid] = 0.0
                    luck_wins = 0.0
                    luck_draws = 0.0
                    total_xp = 0.0
                    companion_luck = 0.0
                    unlocked = game.start_unlocked()
                    res.pass_minutes[pass_idx] = (end_hours - pass_start_hours) * 60
                    prev_pass_income = pass_income  # Welle B 08.12.2026: Bezug für die Ziel-Stufe der Pack-Käufe
                    pass_income = 0.0
                    pass_idx += 1
                    pass_start_hours = end_hours
                    pass_hazard = {r: 0.0 for r in game.rarities}
                    res.world_when[(pass_idx, game.start_world)] = (end_day, 0.0)
                    res.stage_when[(pass_idx, game.start_stage)] = (end_day, 0.0, end_hours)
                    fine_until = day + 1
                    chunk_cards = {r: 0.0 for r in game.rarities}
                    # Gratis-Dinos des Durchgangs zurück in den Briefkasten und gleich wieder abholen (Art aus Trias I).
                    # Zurückgekommene Dinos zählen nicht wieder (überleben genau einen Rebirth).
                    if a["return_gifts"]:
                        for rr_gift in pass_gifts:
                            gift(rr_gift)
                    pass_gifts = []
                    update_dup_share()
                    companion_luck, _ = game.companion_bonus(owned_by_rarity())
                    # Welle E 08.12.2026: Pets bleiben, aber auf Level 1 (Münzen und Glück wieder ab Level 1)
                    pet_rate = game.pet_coins_per_second(owned_by_rarity(), 1) * (1 + tb["petCoins"])
                    pet_luck_pct = game.pet_luck_percent(owned_by_rarity(), 1)

            # Momentaufnahmen (mega fast-paced 08.12.2026), nur Rebirth-Läufe
            while snap_left and end_hours >= snap_left[0] - 1e-9:
                hrs = snap_left.pop(0)
                ever = {d: lam[d] + lam_off[d] for d in lam}
                res.snapshots[hrs] = {
                    "day": end_day,
                    "rebirths": rebirths,
                    "stage": unlocked[-1] if unlocked else "",
                    # nach einem Rebirth in diesem Schritt: Glück der neuen Stufe (erspieltes Glück wieder 0)
                    "luck": (game.base_luck + game.earned(luck_wins, luck_draws, rebirths) + companion_luck)
                    * game.rebirth_factor(rebirths),
                    "drawn": dict(hazard),
                    "gifted": dict(gifted),
                    "species": sum(1 - math.exp(-l) for l in ever.values()),
                    "hybrids": sum(fused.values()) + sum(fused_off.values()),
                    "fossils": fossils,
                    "factor": game.rebirth_factor(rebirths),
                    "cap": game.cap_for(rebirths),
                    # Münzen-Wirtschaft 08.12.2026: Kontostand und Münzen pro Spielminute in diesem Moment
                    "coins": coins,
                    "coins_lost": sum(res.coins_lost.values()),
                    # Welle B 08.12.2026: geöffnete Packs (nur Lauf mit Pack-Käufen), Pet-Münzen/s
                    "packs": packs_total,
                    "pet_rate": pet_rate,
                    # Welle D 08.12.2026: Traits (Erwartungswerte)
                    "traits": tb,
                    "trait_stacks": dict(trait_stacks),
                    "offline_coins": res.offline_coins,
                    # Welle E 08.12.2026: Pet-Glück in Prozent, erspieltes Glück inkl. Start-Glück
                    "pet_luck": pet_luck_pct,
                    "species_now": sum(1 - math.exp(-l) for l in lam.values()),
                    "start_luck": game.start_luck(rebirths),
                    "level": game.level_for_xp(total_xp),
                }
                res.packs_opened[hrs] = packs_total
                # Münzen pro Spielminute (Mix wie draw_share) in diesem Moment, je Quelle
                res.coin_minute[hrs] = {
                    "battle": (1 - s_draw) * 60 / a["battle_cycle_seconds"] * coins_per_battle_at(pet_rate),
                    "sell": cards / dt * game.sell_value_per_card(probs, a["sell_up_to"], dup_share) if dt > 0 and game.coins_enabled else 0.0,
                    "pet": pet_rate * 60,
                }

        play_hours += minutes_per_day / 60

        # Saison-Pass (Gratis-Spur), einmal pro Tag
        if (day - 1) % game.season_days == 0 and day > 1:
            res.season_tier.append(game.tier_for_xp(season_xp))
            season_xp = 0.0
            season_tier_claimed = 0
        season_xp += battles_today * pass_xp_per_battle
        tier_now = game.tier_for_xp(season_xp)
        while season_tier_claimed < tier_now:
            season_tier_claimed += 1
            reward = sp["free"]["overrides"].get(season_tier_claimed) or sp["free"].get("default")
            if reward:
                if reward["type"] == "Currency":
                    inc["pass"] += reward["amount"]
                elif reward["type"] == "LuckPotion":
                    potion_bank += reward.get("count", 1) * game.potion_minutes
                elif reward["type"] == "Pack":
                    pack = next(p for p in game.eco["packs"] if p["id"] == reward["packId"])
                    inc["pass"] += pack["priceCurrency"] * reward.get("count", 1)
        fossils += inc["pass"]
        gross += inc["pass"]
        res.income[day] = inc
        res.coin_income[day] = coin_inc  # Münzen-Wirtschaft 08.12.2026
        if day in REPORT_DAYS:
            res.coins_balance[day] = coins

        companion_luck, raw = game.companion_bonus(owned_by_rarity())
        res.companion[day] = (companion_luck, raw)
        if day in LEVEL_DAYS:
            res.level[day] = game.level_for_xp(total_xp)
        if day in REPORT_DAYS:
            record_lexicon(day)
            res.balance[day] = fossils
        if day in REPORT_DAYS + (365,):
            f_now = game.rebirth_factor(rebirths)
            res.luck[day] = (
                (game.base_luck + game.earned(luck_wins, luck_draws, rebirths) + companion_luck)
                * f_now
                * base_mult
                * game.pet_luck_factor(pet_luck_pct)  # Welle E 08.12.2026: Pet-Glück
            )
            res.rebirth_count[day] = rebirths
        for rd in REPORT_DAYS + (365,):
            if day == rd:
                for r in game.rarities:
                    res.share_after[(r, rd)] = 1 - math.exp(-hazard[r])

    for r in game.rarities:
        res.first_day.setdefault(r, math.inf)
        res.first_hours.setdefault(r, math.inf)
    for v in vhazard:
        res.first_variant_day.setdefault(v, math.inf)
        res.first_variant_hours.setdefault(v, math.inf)
    return res


# ---------------------------------------------------------------------------
# Etappen-Aufteilung prüfen (mega fast-paced 08.12.2026)
# ---------------------------------------------------------------------------
def stage_split_check(cfg: dict, game: "Game") -> tuple[list[str], list[str]]:
    """Prüft Worlds.stages gegen den Kampfwert (tools/sim/audit.py, Level 1, ohne Etappen-Bonus).

    Regel (Config/Worlds.luau): je Welt und Seltenheit nach Kampfwert aufsteigend; 3+ Arten in Drittel (Rest in
    die unteren Etappen), 2 Arten in I und III, 1 Art in I. Fehlt einer Etappe eine Seltenheit, leiht sie die
    Art(en) der nächstliegenden Etappe derselben Welt (bei gleichem Abstand beide).
    Rückgabe: (Tabellenzeilen, Abweichungen).
    """
    if not game.stage_order:
        return [], []
    try:
        from audit import combat_rating  # noqa: E402  (gleicher Ordner)
    except Exception as exc:  # pragma: no cover
        return [], [f"Kampfwert nicht verfügbar ({exc})"]
    problems: list[str] = []
    rows: list[str] = []
    rating = {}
    by_world: dict = {}
    for s in game.stage_defs:
        by_world.setdefault(s.get("world"), []).append(s)
    for wid, stages in by_world.items():
        stages = sorted(stages, key=lambda s: s.get("stage", 0))
        n_st = len(stages)
        world_ids = [d for r in game.rarities for d in (game.pool.get(wid) or {}).get(r, [])]
        home_cfg = {s["id"]: list(s.get("dinoIds") or []) for s in stages}
        borrowed_cfg = {s["id"]: sorted(s.get("borrowed") or []) for s in stages}
        # jede Art der Welt genau einmal Heim
        seen = {}
        for sid, ids in home_cfg.items():
            for d in ids:
                if d in seen:
                    problems.append(f"{d} hat zwei Heim-Etappen ({seen[d]}, {sid})")
                seen[d] = sid
        for d in world_ids:
            if d not in seen:
                problems.append(f"{d} ({wid}) hat keine Heim-Etappe")
        expected = {s["id"]: [] for s in stages}
        for r in game.rarities:
            ids = [d for d in world_ids if game.dino_rarity.get(d) == r]
            for d in ids:
                if d not in rating:
                    rating[d] = combat_rating(cfg, d) or 0.0
            ids.sort(key=lambda d: rating[d])
            n = len(ids)
            if n == 0:
                continue
            if n >= 3:
                base, rest = divmod(n, 3)
                sizes = [base + (1 if i < rest else 0) for i in range(3)]
            elif n == 2:
                sizes = [1, 0, 1]
            else:
                sizes = [1, 0, 0]
            k = 0
            for i, size in enumerate(sizes[:n_st]):
                expected[stages[i]["id"]].extend(ids[k : k + size])
                k += size
        exp_borrow = {s["id"]: [] for s in stages}
        for r in game.rarities:
            has = [any(game.dino_rarity.get(d) == r for d in expected[s["id"]]) for s in stages]
            if not any(has):
                continue
            for i, s in enumerate(stages):
                if has[i]:
                    continue
                dist = min(abs(i - j) for j in range(n_st) if has[j])
                for j in range(n_st):
                    if has[j] and abs(i - j) == dist:
                        exp_borrow[s["id"]].extend(d for d in expected[stages[j]["id"]] if game.dino_rarity.get(d) == r)
        for s in stages:
            sid = s["id"]
            if sorted(home_cfg[sid]) != sorted(expected[sid]):
                extra = sorted(set(home_cfg[sid]) - set(expected[sid]))
                missing = sorted(set(expected[sid]) - set(home_cfg[sid]))
                problems.append(f"{game.stage_name[sid]}: Heim-Arten weichen vom Kampfwert ab (zu viel {extra or '–'}, fehlt {missing or '–'})")
            if borrowed_cfg[sid] != sorted(exp_borrow[sid]):
                problems.append(f"{game.stage_name[sid]}: geliehene Arten {borrowed_cfg[sid]} statt {sorted(exp_borrow[sid])}")
            home = home_cfg[sid]
            rts = [rating[d] for d in home if d in rating]
            rar = [r for r in game.rarities if any(game.dino_rarity.get(d) == r for d in home + borrowed_cfg[sid])]
            bonus = game.stage_bonus[s.get("stage", 1) - 1] if 0 < s.get("stage", 1) <= len(game.stage_bonus) else 1
            rows.append(
                f"| {game.stage_name[sid]} | {len(home)} | {len(borrowed_cfg[sid])} | {len(rar)} von {len(game.rarities)} | "
                + (f"{fmt_num(min(rts), 0)}–{fmt_num(max(rts), 0)}" if rts else "–")
                + f" | ×{fmt_num(bonus, 2)} |"
            )
    return rows, problems


# ---------------------------------------------------------------------------
# Zusatz-Auswertungen
# ---------------------------------------------------------------------------
def pack_value_table(game: Game, luck_levels: list[tuple[str, float]], cards_per_hour: float, fossils_per_hour: float, who: str) -> list[str]:
    """Pack-Wert als 'so lange Gratis-Ziehen' (gleiche erwartete Zahl Mythisch bzw. Secret)."""
    tiers = ("Mythic", "Secret")
    tier_name = {"Mythic": "Mythisch", "Secret": "Secret"}
    lines = [
        f"| Pack | Preis | Karten | Glück × | Fossilien verdienen ({who}) | "
        + " | ".join(f"Wert {tier_name[t]} ({name})" for t in tiers for name, _ in luck_levels)
        + " |",
        "|---|---|---|---|---|" + "---|" * (len(luck_levels) * len(tiers)),
    ]
    for pack in game.fossil_packs:  # Welle B 08.12.2026: Spezial-Packs (Fossilien), mit Pack-Deckeln
        row = [
            pack["displayName"],
            fmt_int(pack["priceCurrency"]),
            str(pack["cardCount"]),
            fmt_num(pack["luckMultiplier"], 1),
            fmt_duration_play(pack["priceCurrency"] / fossils_per_hour) if fossils_per_hour > 0 else "–",
        ]
        for tier in tiers:
            for _, luck in luck_levels:
                p_pack = game.pack_probabilities(luck, pack)[tier]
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
    pname = {p["id"]: p["displayName"] for p in game.eco["packs"]}
    runs = []
    for short, _, minutes in PLAYERS:
        for luck_pass in (False, True):
            label = f"{short}{' + 2× Glück' if luck_pass else ''}"
            runs.append((label, short, minutes, luck_pass, simulate(game, minutes, luck_pass, a)))
    base_runs = [r for r in runs if not r[3]]
    main = base_runs[0]
    # Welle A 08.12.2026: Pets geben kein Glück mehr (Companions.maxLuckBonus = 0) -> Texte ohne Begleiter-Glück.
    comp_on = game.companion_cap > 0
    # Rebirth/Welten 07.12.2026: zusätzliche Läufe mit Rebirth, sobald möglich (ohne Käufe)
    rb_runs = [(short, minutes, simulate(game, minutes, False, a, rebirth=True)) for short, _, minutes in PLAYERS]

    out: list[str] = []
    w = out.append
    w("<!-- SIM:START (automatisch erzeugt von tools/sim/progression.py, nicht von Hand ändern) -->")
    w("")
    w("### Annahmen der Simulation")
    w("")
    r0 = main[4]
    w(
        "- Spielertypen: " + ", ".join(f"{full}" for _, full, _ in PLAYERS)
        + f". Haupttyp ist {PLAYERS[0][0]}. Eine Sitzung pro Tag; davon {fmt_num(a['draw_share'] * 100, 0)} % am Portal, der Rest 1v1-Kämpfe "
        f"(gleichmässig gemischt). Die ersten {a['fine_days']} Tage in 1-Minuten-Schritten, danach {a['coarse_step_minutes']}-Minuten-Schritte."
    )
    w(
        f"- Ziehen ohne Gamepässe: alle {fmt_num(game.cooldown)} s eine Karte (Fast Open {fmt_num(game.fast_cooldown)} s), Inventar {game.inventory_slots} Plätze, "
        f"davon {a['kept_slots']} dauerhaft belegt. Alle {fmt_num(r0.inventory_full_minutes, 1)} Min. ist das Inventar voll, "
        f"Verkaufen kostet {fmt_num(a['sell_overhead_seconds'], 0)} s. Ergibt {fmt_int(r0.cards_per_hour)} Karten pro Stunde am Portal."
    )
    w(
        f"- Kampf: {fmt_num(a['battle_cycle_seconds'], 0)} s pro 1v1 samt Suche, Siegquote {fmt_num(a['win_rate'] * 100, 0)} % "
        f"(faires Matchmaking). Glück = Basis + Glücks-Siege × {fmt_num(game.luck_per_win)} (Deckel `Luck.capFor(0)` = {fmt_int(game.max_earned)})"
        + (
            f" + Pet-Glück (beste {game.companion_slots}, Deckel {fmt_int(game.companion_cap)})"
            if comp_on
            else " + Züge × " + fmt_num(game.luck_per_draw)
            + (
                f"; Welle E: Pet-Glück als Faktor (beste {game.companion_slots} Pets, höchstens +{fmt_int(game.pet_luck_max_percent)} %, "
                f"Faktor höchstens ×{fmt_num(game.pet_luck_factor_cap, 1)}), nicht für die Etappen"
                if game.pet_luck_base
                else "; Pets geben kein Glück, nur Münzen"
            )
        )
        + "; Serie als Erwartungswert über die Serienlänge. "
        "Glück wächst im Modell als Erwartungswert schon während des ersten Kampfes (etwas optimistisch für die ersten 2–3 Minuten)."
    )
    if a["playtime_rewards"] and game.playtime:
        items = ", ".join(f"{int(r['minutes'])} Min. {r['label']}" for r in game.playtime)
        w(
            f"- Spielzeit-Belohnungen (`Config/PlaytimeRewards.luau`, Welle E: pro Sitzung, eine Sitzung pro Tag), sofort abgeholt: {items}. "
            "Trank und Zeit-Boost laufen ab dem Abholen in Echtzeit; was nach dem Sitzungsende übrig ist, verfällt. "
            "Münzen = max(Menge, petSeconds × Pet-Münzen/s). Gamepass der Sitzung als Erwartungswert über den Pool ohne eigene Pässe "
            "(wirkt im Modell: 2×/3× Glück, Fast Open, Triple Open, 2× Fossilien, 2× XP; Auto Open und Rebirth-Rabatt nicht)."
        )
    else:
        w("- Ohne Spielzeit-Belohnungen.")
    sold_free = [rname[r] for r in game.rarities[: game.rarities.index(a["sell_up_to"]) + 1] if float(game.sell_price.get(r, 0) or 0) <= 0]
    costs = " / ".join(fmt_int(game.fusion_cost_by_rarity[r]) for r in game.rarities)
    sell_unit = "Münzen" if game.coins_enabled else cfg["economy"]["currency"]["displayName"]
    w(
        f"- Verkauft werden Doppelte bis {rname[a['sell_up_to']]} (Erlös in {sell_unit}; {', '.join(sold_free) or 'keine'} ohne Erlös, nur Platz frei), "
        f"seltener wird behalten. Fusion, sobald beide Eltern da sind und die Fossilien reichen (Kosten nach Seltenheit des selteneren "
        f"Elternteils, Gewöhnlich … Secret: {costs}; billigste zuerst). Keine Packs gekauft (ausser im Abschnitt „Packs (Welle B)“); „Pack leistbar ab“ = Einnahmen seit Spielbeginn "
        "decken den Preis (wer dafür spart). Gratis-Spur des Saison-Passes eingerechnet (Fossilien, Trank)."
    )
    w(
        "- Deterministisch, ohne Würfeln: Erwartungswerte (Poisson). „Erste Karte“ = Median, also der Zeitpunkt, an dem die Hälfte "
        "der Spieler dieses Typs mindestens eine gezogen hat. Zeiten = reine Spielzeit, Kalendertag in Klammern. Tage über 1 Jahr sind hochgerechnet."
    )
    if game.worlds_enabled and game.stage_order:
        ths = ", ".join(f"{game.stage_name[s]} {fmt_int(game.stage_threshold(s, 0))}" for s in game.stage_order)
        w(
            f"- Glück (mega fast-paced 08.12.2026): erspielt = Glücks-Siege × {fmt_num(game.luck_per_win)} + Züge × {fmt_num(game.luck_per_draw)} "
            f"(Deckel `Luck.capFor(r)` = {fmt_int(game.max_earned)} × min({fmt_num(1 + game.cap_per_rebirth, 2)}^r, {fmt_num(game.cap_max_factor, 1)})), "
            f"Rebirth-Faktor F = {fmt_num(1 + game.rebirth_factor_per, 2)}^r nur im Produkt."
        )
        w(
            f"- Etappen (`Config/Worlds.luau`, 12 = 4 Welten × I/II/III): nacheinander über das Welten-Glück ((Basis + erspielt) × F; "
            f"ohne Serie, Trank und Gamepass). Schwelle = Anteil × Deckel × F der Stufe, ohne Rebirth: {ths}. Gezogen wird in der offenen Etappe "
            "mit den meisten neuen Arten pro Zug, Geschenke kommen aus offenen Etappen. Alle Tabellen ausser „Rebirth und Etappen“ rechnen OHNE "
            "Rebirth (Spieler, der nie rebirthet)."
        )
    w("")

    # 0. Ziel-Kurve
    w("### Ziel-Kurve (Designer-Vorgabe fast-paced, ohne Käufe)")
    w("")
    w("| Ziel | Vorgabe (Kurz) | " + " | ".join(short for short, _, _ in PLAYERS) + " |")
    w("|---|---|" + "---|" * len(PLAYERS))

    def when_rarity(res, r):
        return fmt_when(res.first_day[r], res.first_hours[r])

    def when_tuple(t):
        d, h = t
        return fmt_when(d, h) if not math.isinf(d) else "nie"

    rows = [
        ("Episch gezogen", "2–3 Min.", lambda res: when_rarity(res, "Epic")),
        ("Legendär gezogen", "10–15 Min.", lambda res: when_rarity(res, "Legendary")),
        ("Mythisch gezogen", "in Reichweite nach 1 Std.", lambda res: when_rarity(res, "Mythic")),
        ("Secret gezogen", "5–10 Std. mit Rebirth (unten); hier ohne", lambda res: when_rarity(res, "Secret")),
        ("Rainbow gezogen", "5–10 Std.", lambda res: fmt_when(res.first_variant_day.get("Rainbow", math.inf), res.first_variant_hours.get("Rainbow", math.inf))),
        ("Level 10", "–", lambda res: when_tuple(res.level_when.get(10, (math.inf, math.inf)))),
        ("Level 100", "ca. 1 Woche", lambda res: when_tuple(res.level_when.get(100, (math.inf, math.inf)))),
        ("Level 999", "bleibt Langzeitziel", lambda res: when_tuple(res.level_when.get(999, (math.inf, math.inf)))),
        (f"Glück-Deckel {fmt_int(game.max_earned)}", "vor dem 1. Rebirth", lambda res: when_tuple(res.luck_cap_when)),
        ("erster Hybrid", "1.–2. Sitzung", lambda res: when_tuple(res.hybrid_first_when)),
    ]
    if game.worlds_enabled and game.stage_order:
        stage_targets = {"Jura_1": "ca. 2–3 Min.", "Kreide_1": "ca. 5–7 Min.", "Eiszeit_1": "ca. 9–11 Min.", "Eiszeit_3": "Min. 11–13"}
        for sid in ("Jura_1", "Kreide_1", "Eiszeit_1", "Eiszeit_3"):
            if sid not in game.stage_share:
                continue

            def stage_cell(res, s=sid):
                t = res.stage_when.get((1, s))
                return fmt_when(t[0], t[2]) if t else "nie"

            rows.append((f"{game.stage_name[sid]} offen ({fmt_int(game.stage_threshold(sid, 0))} Glück)", stage_targets[sid], stage_cell))
    for pack in game.fossil_packs:  # Welle B 08.12.2026: nur Spezial-Packs (Fossilien)
        target = {"SmallPack": "nach 1–2 Sitzungen", "MegaPack": "ca. 1 Woche"}.get(pack["id"], "–")
        rows.append((f"{pack['displayName']} ({fmt_int(pack['priceCurrency'])}) leistbar", target, (lambda pid: lambda res: when_tuple(res.gross_when.get(pid, (math.inf, math.inf))))(pack["id"])))
    for name, target, fn in rows:
        w(f"| {name} | {target} | " + " | ".join(fn(res) for _, _, _, _, res in base_runs) + " |")
    if game.rebirth_enabled:
        cells = [when_tuple(rr.rebirth_when.get(1, (math.inf, math.inf))) for _, _, rr in rb_runs]
        w(f"| erster Rebirth (Rebirth-Lauf) | höchstens 15 Min. | " + " | ".join(cells) + " |")
    first_win, first_loss = r0.first_battle_levels
    w("")
    w(
        f"Level-Ups im ersten Kampf: ein Sieg ({fmt_int(game.eco['xpPerWin'])} XP) bringt einen neuen Dino von Level 1 auf Level {first_win}, "
        f"eine Niederlage ({fmt_int(game.eco['xpPerLoss'])} XP) auf Level {first_loss}."
    )
    w("")
    w("Erster Hybrid je Stufe (Seltenheit des selteneren Elternteils = Seltenheit des Hybrids, mit Fusionskosten):")
    w("")
    hyb_rarities = [r for r in game.rarities if any(max(game.dino_rarity[pa], game.dino_rarity[pb], key=game.rarities.index) == r for _, pa, pb in game.hybrids)]
    w("| Spielertyp | " + " | ".join(f"{rname[r]} ({fmt_int(game.fusion_cost_by_rarity[r])})" for r in hyb_rarities) + " |")
    w("|---|" + "---|" * len(hyb_rarities))
    for label, _, _, _, res in base_runs:
        w(f"| {label} | " + " | ".join(when_tuple(res.hybrid_by_rarity_when.get(r, (math.inf, math.inf))) for r in hyb_rarities) + " |")
    w("")

    # 1. Erste Karte je Seltenheit
    w("### Zeit bis zur ersten gezogenen Karte jeder Seltenheit (Median)")
    w("")
    w("Spielzeit, Kalendertag in Klammern.")
    w("")
    w("| Spielertyp | " + " | ".join(rname[r] for r in game.non_common) + " |")
    w("|---|" + "---|" * len(game.non_common))
    for label, _, minutes, _, res in runs:
        w(f"| {label} | " + " | ".join(when_rarity(res, r) for r in game.non_common) + " |")
    w("")
    gifts = ", ".join(f"{rname[r]} {n}" for r, n in r0.gifts_per_day.items() if n)
    if gifts:
        w(f"Zusätzlich geschenkt pro Tag (Spielzeit-Belohnungen, ab 30 Min.): {gifts}.")
        w("")
    w("Anteil der Spieler mit mindestens einer gezogenen Karte dieser Seltenheit:")
    w("")
    w("| Spielertyp | Mythisch nach 7 / 30 / 90 Tagen | Secret nach 30 / 90 / 365 Tagen |")
    w("|---|---|---|")
    for label, _, _, _, res in runs:
        sa = res.share_after

        def g(r, d):
            return fmt_pct(sa.get((r, d), 1 - math.exp(0)))

        w(f"| {label} | {g('Mythic', 7)} / {g('Mythic', 30)} / {g('Mythic', 90)} | {g('Secret', 30)} / {g('Secret', 90)} / {g('Secret', 365)} |")
    w("")
    w("Varianten (feste Chancen, Glück wirkt nicht): erste Karte mit Variante (Median, ohne Käufe; der Glück-Pass ändert nichts).")
    w("")
    vids = [v for v in game.variant_ids if v != "None"]
    w("| Spielertyp | " + " | ".join(f"{vname[v]} (1 zu {fmt_int(1 / game.variant_q[v])})" for v in vids) + " |")
    w("|---|" + "---|" * len(vids))
    for label, _, _, _, res in base_runs:
        w(f"| {label} | " + " | ".join(fmt_when(res.first_variant_day[v], res.first_variant_hours[v]) for v in vids) + " |")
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
    for label, _, _, _, res in base_runs:
        for d in REPORT_DAYS:
            lx = res.lexicon[d]
            br = "/".join(fmt_num(lx["by_rarity"][r], 1 if lx["by_rarity"][r] < 10 else 0) for r in game.rarities)
            shown = (lx["slots"] + lx["hybrids"]) / (n_dino * n_var + n_hyb)
            w(
                f"| {label} | {d} | {fmt_num(lx['species'], 0)} | {br} | {fmt_int(lx['slots'])} | {fmt_num(lx['hybrids'], 1)} | "
                f"{fmt_num(shown * 100, 1)} % |"
            )
    w("")
    w("Zum Vergleich die Pool-Grössen: " + ", ".join(f"{rname[r]} {counts[r]}" for r in game.rarities) + ".")
    w("")

    # 3. Level
    w("### Level-Verlauf der Team-Dinos")
    w("")
    xp_battle = a["win_rate"] * game.eco["xpPerWin"] + (1 - a["win_rate"]) * game.eco["xpPerLoss"]
    c = cfg["leveling"]["xpCurve"]
    w(
        f"Ein Team aus 3 Dinos, das immer kämpft (je Kampf Ø {fmt_num(xp_battle, 0)} XP pro Dino). XP-Kurve "
        f"{fmt_num(c['baseXp'], 2)} + {fmt_num(c['growth'], 3)} × n^{fmt_num(c['exponent'], 2)} pro Level: Level 1→2 {game.xp_need[1]} XP, "
        f"10→11 {game.xp_need[10]}, 100→101 {game.xp_need[100]}, 500→501 {game.xp_need[500]}, 998→999 {game.xp_need[998]}. "
        f"Gesamt-XP bis Level 100: {fmt_int(game.cum_xp[100])}, bis {game.max_level}: {fmt_int(game.cum_xp[game.max_level])}. Der Glück-Pass ändert hier nichts."
    )
    w("")
    w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in LEVEL_DAYS) + " | " + " | ".join(f"L{t} ab" for t in LEVEL_TARGETS) + " |")
    w("|---|" + "---|" * (len(LEVEL_DAYS) + len(LEVEL_TARGETS)))
    for label, short, minutes, _, res in base_runs:
        cells = [str(res.level[d]) for d in LEVEL_DAYS]
        for t in LEVEL_TARGETS:
            if t in res.level_when:
                cells.append(fmt_days(res.level_when[t][0]))
            else:
                xp_day = minutes * (1 - a["draw_share"]) * 60 / a["battle_cycle_seconds"] * xp_battle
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
    for label, short, minutes, _, res in base_runs:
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
    w("Stand nach Fusionen, ohne Pack-Käufe. Einnahmen pro Tag am Tag 1 und am Tag 30: Siege / Verkauf / Spielzeit-Belohnungen / Saison-Pass.")
    w("")
    w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in REPORT_DAYS) + " | Einnahmen Tag 1 | Einnahmen/Tag (Tag 30) | Anteil Verkauf (Tag 30) |")
    w("|---|" + "---|" * len(REPORT_DAYS) + "---|---|---|")
    for label, _, _, _, res in runs:
        def fmt_inc(inc):
            return f"{fmt_int(inc['battle'])} / {fmt_int(inc['sell'])} / {fmt_int(inc['playtime'])} / {fmt_int(inc['pass'])}"

        inc = res.income[30]
        total = inc["battle"] + inc["sell"] + inc["pass"] + inc["playtime"]
        w(
            f"| {label} | " + " | ".join(fmt_int(res.balance[d]) for d in REPORT_DAYS)
            + f" | {fmt_inc(res.income[1])} | {fmt_inc(inc)} | {fmt_num(inc['sell'] / total * 100 if total else 0, 0)} % |"
        )
    w("")

    # 4b. Münzen und Glück aus Kämpfen (Münzen-Wirtschaft 08.12.2026)
    if game.coins_enabled:
        w("### Münzen und Glück aus Kämpfen (Münzen-Wirtschaft)")
        w("")
        cards_per_min = r0.cards_per_hour / 60
        battles_per_min = 60 / a["battle_cycle_seconds"]
        luck_draw_min = cards_per_min * game.luck_per_draw
        luck_battle_min = battles_per_min * a["win_rate"] * game.luck_per_win
        luck_per_battle = a["win_rate"] * game.luck_per_win
        luck_same_time = a["battle_cycle_seconds"] / 60 * luck_draw_min
        w(
            f"Glück pro Spielminute (ohne Rebirth-Faktor, vor dem Deckel): nur Ziehen {fmt_num(luck_draw_min, 0)} "
            f"({fmt_num(cards_per_min, 1)} Züge × {fmt_num(game.luck_per_draw)}), nur Kämpfen {fmt_num(luck_battle_min, 0)} "
            f"({fmt_num(battles_per_min, 2)} Kämpfe × {fmt_num(a['win_rate'] * 100, 0)} % Siege × {fmt_int(game.luck_per_win)}). Ein Kampf bringt im "
            f"Schnitt {fmt_int(luck_per_battle)} Glück, Ziehen in derselben Zeit {fmt_int(luck_same_time)} (Kampf ×{fmt_num(luck_per_battle / luck_same_time if luck_same_time else 0, 2)}). "
            f"Münzen pro Kampf: Sieg {fmt_int(game.coins_win)}, Niederlage {fmt_int(game.coins_loss)}, mindestens aber "
            f"{fmt_int(game.coins_win_pet_s)} / {fmt_int(game.coins_loss_pet_s)} s Pet-Einkommen (`battlePetSeconds`); Fossilien pro Kampf: Sieg "
            f"{fmt_int(game.eco['currencyPerWin'])}, Niederlage {fmt_int(game.eco['currencyPerLoss'])}."
        )
        w("")
        w(
            "Münzen pro Spielminute im Rebirth-Lauf (Mix wie oben, ohne Käufe; Verkauf = Doppelte bis "
            f"{rname[a['sell_up_to']]}, Pets = beste {game.companion_slots} Dinos mit `Economy.coins.petIncome`, Level wie das Team, nur aktive Zeit). "
            "Kontostand = Münzen in diesem Moment (der Rebirth setzt sie auf 0), verloren = Summe aller Rebirths bis dahin."
        )
        w("")
        w("| Spielertyp | nach | Kampf / Min. | Verkauf / Min. | Pets / Min. | Kontostand | durch Rebirths verloren |")
        w("|---|---|---|---|---|---|---|")
        for short, _, rr in rb_runs:
            for hrs in SNAP_HOURS:
                snap = rr.snapshots.get(hrs)
                cm = rr.coin_minute.get(hrs)
                if not snap or not cm:
                    continue
                w(
                    f"| {short} | {fmt_duration_play(hrs)} | {fmt_int(cm['battle'])} | {fmt_int(cm['sell'])} | {fmt_int(cm['pet'])} | "
                    f"{fmt_int(snap['coins'])} | {fmt_int(snap['coins_lost'])} |"
                )
        w("")
        w("Ohne Rebirth (Haupttabellen-Läufe): Münzen am Tagesende und Einnahmen pro Tag (Kampf / Verkauf / Pets, dazu die "
          "Pet-Offline-Gutschrift beim Beitritt). Münzen werden für Münzen-Packs ausgegeben (Welle B); dieser Lauf kauft keine "
          "(siehe „Packs (Welle B)“).")
        w("")
        w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in REPORT_DAYS) + " | Einnahmen Tag 1 | Einnahmen/Tag (Tag 30) |")
        w("|---|" + "---|" * len(REPORT_DAYS) + "---|---|")
        for label, _, _, luck_pass, res in runs:
            if luck_pass:
                continue

            def fmt_cinc(ci):
                off = ci.get("offline", 0.0)
                pet = f"{fmt_int(ci['pet'])}" + (f" (+{fmt_int(off)} offline)" if off > 0 else "")
                return f"{fmt_int(ci['battle'])} / {fmt_int(ci['sell'])} / {pet}"

            w(
                f"| {label} | " + " | ".join(fmt_int(res.coins_balance.get(d, 0)) for d in REPORT_DAYS)
                + f" | {fmt_cinc(res.coin_income[1])} | {fmt_cinc(res.coin_income[30])} |"
            )
        w("")
        if game.pet_offline_enabled:
            # Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026)
            w(
                f"Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): beim Beitritt Pet-Münzen/s beim Verlassen × min(Offline-Zeit, "
                f"{fmt_int(game.pet_offline_max_s)} s) × {fmt_num(game.pet_offline_factor, 1)}"
                + (f", höchstens {fmt_int(game.pet_offline_cap)}" if game.pet_offline_cap > 0 else "")
                + ". Im Modell: eine Sitzung pro Tag, offline ist immer länger als der Deckel. Anteil an den Münzen-Einnahmen am Tag 30:"
            )
            w("")
            parts = []
            for label, _, minutes, luck_pass, res in runs:
                if luck_pass:
                    continue
                ci = res.coin_income.get(30) or {}
                total = sum(ci.values())
                share = ci.get("offline", 0.0) / total if total > 0 else 0.0
                parts.append(
                    f"{label} {fmt_int(ci.get('offline', 0.0))} von {fmt_int(total)} ({fmt_pct(share)}; "
                    f"= {fmt_num(min(game.pet_offline_max_s / 60, 24 * 60 - minutes) / minutes, 1)} × aktive Pet-Zeit der Sitzung)"
                )
            w("- " + "; ".join(parts) + ".")
            w("")

    # 5. Glück
    w("### Glück")
    w("")
    w(
        "Gesamtglück ohne Serie, Trank und Zeit-Boost (Basis + Siege + Züge"
        + (" + Pet-Glück" if comp_on else "")
        + ", × Gamepass) und Zeitpunkt, an dem der Deckel für erspieltes Glück erreicht ist."
    )
    w("")
    comp_head = " Pet-Glück Tag 30 (ungedeckelt) |" if comp_on else ""
    w("| Spielertyp | " + " | ".join(f"Tag {d}" for d in REPORT_DAYS + (365,)) + f" |{comp_head} Glücks-Deckel ab |")
    w("|---|" + "---|" * (len(REPORT_DAYS) + 1) + ("---|---|" if comp_on else "---|"))
    for label, _, _, _, res in runs:
        comp, raw = res.companion[30]
        comp_cell = f" {fmt_num(comp, 1)} ({fmt_num(raw, 1)}) |" if comp_on else ""
        w(
            f"| {label} | " + " | ".join(fmt_num(res.luck[d], 0) for d in REPORT_DAYS + (365,))
            + f" |{comp_cell} {when_tuple(res.luck_cap_when)} |"
        )
    w("")

    # 5b. Rebirth und Etappen (mega fast-paced 08.12.2026)
    if game.rebirth_enabled:
        w("### Rebirth und Etappen (mega fast-paced)")
        w("")
        w(
            "Rebirth-Läufe: Der Spieler macht den Rebirth, sobald die Bedingungs-Etappe offen, der Glück-Deckel der Stufe erreicht und der Preis "
            "bezahlbar ist (ein Druck). Welle E 08.12.2026: Danach sind Münzen, Level (alle Dinos auf 1), erspieltes Glück und Etappen weg; "
            "ALLE Dinos und Hybride bleiben (Pets, Lexikon, Verkauf von Doppelten), das erspielte Glück beginnt mit dem Start-Glück "
            "(Rebirth.luckBonus). Pet-Glück als Faktor im Produkt (beste Pets, Profil-Mittel je Seltenheit). Vor dem Rebirth spart er: "
            "Fusionen nur aus Fossilien über dem nächsten Preis. Ohne Käufe. Spielzeit insgesamt seit Spielbeginn, Kalendertag in Klammern."
        )
        w("")
        last_sid = game.required_world or (game.stage_order[-1] if game.stage_order else "")
        w(f"| Rebirths r | Faktor F | Glück-Deckel | Start-Glück | Siege bis Deckel (nur Siege) | Züge bis Deckel (nur Züge) | Schwelle {game.stage_name.get(last_sid, last_sid)} | Preis (Fossilien) |")
        w("|---|---|---|---|---|---|---|---|")
        for n in (0, 1, 2, 3, 4, 5, 6, 8, 10, 15, 20):
            th = fmt_int(game.stage_threshold(last_sid, n)) if last_sid in game.stage_share else "–"
            w(
                f"| {n} | ×{fmt_num(game.rebirth_factor(n), 2)} | {fmt_int(game.cap_for(n))} | {fmt_int(game.start_luck(n))} | {game.wins_for_cap(n)} | "
                f"{game.draws_for_cap(n)} | {th} | {fmt_int(game.rebirth_price(n))} |"
            )
        w("")

        w("Rebirth 1–10 je Spielertyp: Spielzeit insgesamt bis zum Rebirth / Dauer des Durchgangs / Fossilien direkt vor dem Bezahlen.")
        w("")
        w("| Rebirth | " + " | ".join(short for short, _, _ in rb_runs) + " |")
        w("|---|" + "---|" * len(rb_runs))
        for n in range(1, 11):
            cells = []
            for short, minutes, rr in rb_runs:
                t = rr.rebirth_when.get(n)
                if not t:
                    cells.append("–")
                    continue
                prev = rr.rebirth_when[n - 1][1] if n > 1 else 0.0
                cells.append(
                    f"{fmt_duration_play(t[1])} / {fmt_duration_play(t[1] - prev)} / {fmt_int(rr.rebirth_fossils.get(n, 0))}"
                )
            w(f"| {n} | " + " | ".join(cells) + " |")
        w("")
        counts = ", ".join(
            f"{short} " + " / ".join(str(rr.rebirth_count.get(d, 0)) for d in (1, 7, 30, 90)) for short, _, rr in rb_runs
        )
        w(f"Rebirths bis Kalendertag 1 / 7 / 30 / 90: {counts}.")
        w("")

        # Welle E 08.12.2026 (Regel-Umbau): Ziele aus NEUBAU_ENTSCHEIDE.md prüfen, alte Regel zum Vergleich
        w("Welle E 08.12.2026, Ziele (NEUBAU_ENTSCHEIDE.md): 1. Rebirth nach höchstens 15 Min.; jeder weitere Durchgang länger; "
          "nach 1 Std. gute Sachen, aber noch viel offen; Secret etwas erreichbar.")
        w("")
        w("| Spielertyp | 1. Rebirth | Durchgänge 1–6 (Min.) | wachsend | nach 1 Std.: Rebirths / Arten / Legendär P(≥1) / Mythisch P(≥1) / Secret P(≥1) | Secret P(≥1) nach 3 / 10 Std. |")
        w("|---|---|---|---|---|---|")
        for short, minutes, rr in rb_runs:
            first = rr.rebirth_when.get(1)
            durs = []
            for n in range(1, 7):
                t = rr.rebirth_when.get(n)
                if not t:
                    break
                prev = rr.rebirth_when[n - 1][1] if n > 1 else 0.0
                durs.append((t[1] - prev) * 60)
            growing = all(durs[i + 1] > durs[i] - 1e-6 for i in range(len(durs) - 1)) if len(durs) > 1 else False
            first_txt = fmt_duration_play(first[1]) + (" ✓" if first[1] * 60 <= 15 + 1e-6 else " ✗") if first else "–"

            def p_at(hrs, r, _rr=rr):
                snap = _rr.snapshots.get(hrs)
                if not snap:
                    return "–"
                return fmt_pct(1 - math.exp(-(snap["drawn"].get(r, 0.0) + snap["gifted"].get(r, 0.0))))

            s1 = rr.snapshots.get(1.0)
            one_h = (
                f"{s1['rebirths']} / {fmt_num(s1['species'], 0)} von {len(game.dino_ids)} / {p_at(1.0, 'Legendary')} / "
                f"{p_at(1.0, 'Mythic')} / {p_at(1.0, 'Secret')}"
                if s1
                else "–"
            )
            w(
                f"| {short} | {first_txt} | " + " / ".join(fmt_num(d, 0) for d in durs) + f" | {'ja ✓' if growing else 'nein ✗'} | "
                f"{one_h} | {p_at(3.0, 'Secret')} / {p_at(10.0, 'Secret')} |"
            )
        w("")
        a_old = dict(a, keep_dinos=False, return_gifts=True)
        old_rr = simulate(game, PLAYERS[0][2], False, a_old, rebirth=True)
        new_rr = rb_runs[0][2]
        w(
            f"Vergleich {PLAYERS[0][0]}: neue Regel (Dinos bleiben, Level 1, Start-Glück, Pet-Glück) gegen alte Regel (alle Dinos weg, "
            "sonst gleich). Spalten: Rebirths / Arten im Inventar (erwartet, ohne frühere Durchgänge) / Pet-Glück / Pet-Münzen pro Min."
        )
        w("")
        w("| Spielzeit | neu | alt |")
        w("|---|---|---|")
        for hrs in SNAP_HOURS:
            cells = []
            for rr_cmp in (new_rr, old_rr):
                snap = rr_cmp.snapshots.get(hrs)
                if not snap:
                    cells.append("–")
                    continue
                cells.append(
                    f"{snap['rebirths']} / {fmt_num(snap.get('species_now', snap['species']), 0)} / "
                    f"{fmt_num(snap.get('pet_luck', 0.0), 1)} % / {fmt_int(snap['pet_rate'] * 60)}"
                )
            w(f"| {fmt_duration_play(hrs)} | " + " | ".join(cells) + " |")
        w("")
        w(
            "Lesart: Das Tempo der Rebirths bestimmt der Preis in Fossilien (Fossilien nur aus Kämpfen und Spielzeit), nicht das Glück; "
            "darum sind die Zeiten in beiden Regeln fast gleich. Die neue Regel macht jeden Durchgang reicher (Pets, Verkauf, Lexikon)."
        )
        w("")

        if game.stage_order:
            later = game.stage_order[1:]
            w("Etappen-Öffnung je Durchgang (Minuten Spielzeit ab Durchgangsbeginn; „–“ = im Durchgang nicht geöffnet):")
            w("")
            w("| Spielertyp | Durchgang | " + " | ".join(game.stage_name[s] for s in later) + " |")
            w("|---|---|" + "---|" * len(later))
            for short, minutes, rr in rb_runs:
                for pidx in (1, 2, 3, 5, 10):
                    if (pidx, game.start_stage) not in rr.stage_when:
                        continue
                    cells = []
                    for sid in later:
                        t = rr.stage_when.get((pidx, sid))
                        cells.append(fmt_num(t[1], 0) if t else "–")
                    w(f"| {short} | {pidx} | " + " | ".join(cells) + " |")
            w("")

        w(
            "Erste gezogene Karte im Durchgang (Median, Spielzeit ab Durchgangsbeginn; „–“ = im Durchgang nicht erreicht). "
            "Rechts: erstes Mal überhaupt mit Rebirth-Lauf (Spielzeit seit Spielbeginn) gegen den Lauf ohne Rebirth."
        )
        w("")
        w("| Spielertyp | Durchgang | Legendär | Mythisch | Secret | Durchgang dauert |")
        w("|---|---|---|---|---|---|")
        for short, minutes, rr in rb_runs:
            for pidx in (1, 2, 3, 5):
                if (pidx, game.start_stage) not in rr.stage_when:
                    continue
                cells = []
                for rid in ("Legendary", "Mythic", "Secret"):
                    t = rr.pass_first.get((pidx, rid))
                    cells.append(fmt_duration_play(t[1]) if t else "–")
                end = rr.rebirth_when.get(pidx)
                length = fmt_duration_play(end[1] - (rr.rebirth_when[pidx - 1][1] if pidx > 1 else 0.0)) if end else "offen"
                w(f"| {short} | {pidx} | " + " | ".join(cells) + f" | {length} |")
        w("")
        w("| Spielertyp | erstes Legendär | erstes Mythisch | erstes Secret | erster Hybrid | erstes Secret ohne Rebirth |")
        w("|---|---|---|---|---|---|")
        for (short, minutes, rr), base in zip(rb_runs, base_runs):
            hy = fmt_when(*rr.hybrid_first_when) if not math.isinf(rr.hybrid_first_when[0]) else "nie"
            w(
                f"| {short} | {when_rarity(rr, 'Legendary')} | {when_rarity(rr, 'Mythic')} | {when_rarity(rr, 'Secret')} | {hy} | "
                f"{when_rarity(base[4], 'Secret')} |"
            )
        w("")

        w(
            "Was hat man nach 15 Min. / 1 Std. / 3 Std. / 10 Std. Spielzeit (Rebirth-Lauf)? Legendär/Mythisch/Secret = erwartete Anzahl "
            "gezogen (+ geschenkt), „P(≥1)“ = Chance, mindestens eine zu besitzen. Arten = Lexikon-Einträge (alle Durchgänge)."
        )
        w("")
        w("| Spielertyp | Spielzeit | Rebirths | offene Etappe | Glück | Pet-Glück | Legendär | Mythisch P(≥1) | Secret P(≥1) | Hybride | Fossilien | Arten |")
        w("|---|---|---|---|---|---|---|---|---|---|---|---|")
        for short, minutes, rr in rb_runs:
            for hrs in SNAP_HOURS:
                snap = rr.snapshots.get(hrs)
                if not snap:
                    continue
                dr, gi = snap["drawn"], snap["gifted"]
                leg = dr.get("Legendary", 0.0)
                leg_txt = fmt_num(leg, 1) + (f" (+{fmt_num(gi.get('Legendary', 0.0), 0)})" if gi.get("Legendary", 0.0) > 0 else "")
                myth = 1 - math.exp(-(dr.get("Mythic", 0.0) + gi.get("Mythic", 0.0)))
                sec = 1 - math.exp(-(dr.get("Secret", 0.0) + gi.get("Secret", 0.0)))
                w(
                    f"| {short} | {fmt_duration_play(hrs)} ({fmt_days(snap['day'])}) | {snap['rebirths']} | "
                    f"{game.stage_name.get(snap['stage'], snap['stage'])} | {fmt_int(snap['luck'])} | {fmt_num(snap.get('pet_luck', 0.0), 1)} % | {leg_txt} | {fmt_pct(myth)} | "
                    f"{fmt_pct(sec)} | {fmt_num(snap['hybrids'], 1)} | {fmt_int(snap['fossils'])} | {fmt_num(snap['species'], 0)} |"
                )
        w("")

        split_rows, split_problems = stage_split_check(cfg, game)
        if split_rows:
            w(
                "Etappen-Aufteilung (Prüfung gegen den Kampfwert aus `tools/sim/audit.py`, Level 1, ohne Etappen-Bonus; je Seltenheit "
                "schwächste Arten in I, stärkste in III; fehlende Seltenheiten geliehen von der nächstliegenden Etappe):"
            )
            w("")
            w("| Etappe | Heim-Arten | geliehen | Seltenheiten | Kampfwert Heim-Arten | Etappen-Bonus |")
            w("|---|---|---|---|---|---|")
            for line in split_rows:
                w(line)
            w("")
            if split_problems:
                for line in split_problems:
                    w(f"- **Abweichung:** {line}")
            else:
                w("Aufteilung stimmt mit der Regel überein (keine Abweichung).")
            w("")

    # 5c. Rebirth-Traits (Welle D 08.12.2026)
    if game.rebirth_enabled and game.traits_enabled:
        a_off = dict(a, traits="off")
        a_best = dict(a, traits="best")
        mode_runs = []
        for (short, minutes, rr) in rb_runs:
            mode_runs.append((short, "ohne", simulate(game, minutes, False, a_off, rebirth=True)))
            mode_runs.append((short, "Zufall", rr if a.get("traits") == "random" else simulate(game, minutes, False, dict(a, traits="random"), rebirth=True)))
            mode_runs.append((short, "beste Wahl", simulate(game, minutes, False, a_best, rebirth=True)))
        tw = game.trait_tier_weights
        tw_total = sum(tw.values()) or 1.0
        p_epic = (tw.get("Epic", 0) + tw.get("Legendary", 0)) / tw_total
        p_leg = tw.get("Legendary", 0) / tw_total
        k = game.trait_offer_size
        offer_epic = 1 - (1 - p_epic) ** k
        offer_leg = 1 - (1 - p_leg) ** k
        w("### Rebirth-Traits (Welle D)")
        w("")
        w(
            f"Bei jedem Rebirth {k} Karten (`Config/Traits.luau`, Seltenheit "
            + " / ".join(f"{rname.get(t, t)} {fmt_num(tw.get(t, 0), 0)}" for t in game.trait_tier_order)
            + f"), der Spieler wählt 1. Pro Angebot mindestens eine Episch- oder Legendär-Karte: {fmt_pct(offer_epic)}, "
            f"eine Legendär-Karte: {fmt_pct(offer_leg)}. Modell: Angebot exakt wie `Traits.rollOffer` aufgezählt, Stapel als "
            "Erwartungswert. „Zufall“ = eine der Karten (gleich wahrscheinlich), „beste Wahl“ = erste Karte nach dieser Reihenfolge: "
            + ", ".join(a.get("trait_priority") or [])
            + ". Kampf-Traits (Werte, Schaden, Krit, Fenster, Heilung) wirken im Modell nicht, weil die Siegquote fest ist "
            "(faires Matchmaking); sie zählen nur als Wahl. Die Rebirth-Läufe oben rechnen mit „"
            + {"random": "Zufall", "best": "beste Wahl", "off": "ohne Traits"}.get(a.get("traits"), "Zufall")
            + "“."
        )
        w("")
        w(
            "| Spielertyp | Wahl | Rebirths nach 1 / 3 / 10 Std. | Spielzeit bis Rebirth 5 / 10 / 20 | Secret P(≥1) nach 10 Std. | "
            "Hybride nach 10 Std. | Pet-Münzen/s nach 10 Std. | Rebirths Tag 365 |"
        )
        w("|---|---|---|---|---|---|---|---|")
        for short, mode, rr in mode_runs:
            snaps = [rr.snapshots.get(h) for h in (1.0, 3.0, 10.0)]
            rbs = " / ".join(str(sn["rebirths"]) if sn else "–" for sn in snaps)
            times = " / ".join(fmt_duration_play(rr.rebirth_when[n][1]) if n in rr.rebirth_when else "–" for n in (5, 10, 20))
            s10 = rr.snapshots.get(10.0)
            sec = fmt_pct(1 - math.exp(-(s10["drawn"].get("Secret", 0.0) + s10["gifted"].get("Secret", 0.0)))) if s10 else "–"
            hyb = fmt_num(s10["hybrids"], 1) if s10 else "–"
            pet = fmt_int(s10["pet_rate"]) if s10 else "–"
            w(f"| {short} | {mode} | {rbs} | {times} | {sec} | {hyb} | {pet} | {rr.rebirth_count.get(365, 0)} |")
        w("")

        def bonus_cells(tb: dict) -> str:
            rar = tb.get("rarity") or {}
            var = tb.get("variant") or {}
            vals = [
                tb.get("fossilsPerWin", 0.0), tb.get("xp", 0.0), tb.get("petCoins", 0.0), tb.get("fusionDiscount", 0.0),
                tb.get("packDiscount", 0.0), rar.get("Legendary", 0.0), rar.get("Mythic", 0.0), rar.get("Secret", 0.0),
                var.get("Gold", 0.0), var.get("Shadow", 0.0),
            ]
            return " | ".join(f"+{fmt_num(v * 100, 1)} %" for v in vals)

        main_short = PLAYERS[0][0]
        w(
            f"Erwartete Trait-Boni ({main_short}; im Spiel hat jeder Spieler ganze Stapel, hier der Durchschnitt). "
            "Fusion und Pack = Rabatt, Legendär … Shadow = Chance relativ."
        )
        w("")
        w("| Wahl | nach | Rebirths | Fossilien/Sieg | XP | Pet-Münzen | Fusion | Pack | Legendär | Mythisch | Secret | Gold | Shadow |")
        w("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
        for short, mode, rr in mode_runs:
            if short != main_short or mode == "ohne":
                continue
            for hrs in SNAP_HOURS:
                sn = rr.snapshots.get(hrs)
                if sn:
                    w(f"| {mode} | {fmt_duration_play(hrs)} | {sn['rebirths']} | {bonus_cells(sn['traits'])} |")
            last = max(rr.trait_bonus) if rr.trait_bonus else 0
            if last:
                w(f"| {mode} | Tag 365 | {last} | {bonus_cells(rr.trait_bonus[last])} |")
        w("")
        lines = []
        for short, _, minutes in PLAYERS:
            rr = next(r for s2, m, r in mode_runs if s2 == short and m == "Zufall")
            first = rr.rebirth_when.get(1)
            n1 = rr.snapshots.get(1.0, {}).get("rebirths", 0)
            lines.append(
                f"{short}: erster Rebirth nach {fmt_duration_play(first[1]) if first else 'nie'}"
                f" ({'erfüllt' if first and first[1] <= 0.25 + 1e-9 else 'verfehlt'}: Ziel ≤ 15 Min.), nach 1 Std. {n1} Rebirths = {n1} Traits, "
                f"mindestens ein Episch+-Angebot gesehen {fmt_pct(1 - (1 - offer_epic) ** n1)}, Legendär {fmt_pct(1 - (1 - offer_leg) ** n1)}"
            )
        w("Ziele (Designer): " + "; ".join(lines) + ". Der erste Trait kommt erst mit dem ersten Rebirth; Traits ändern den ersten Rebirth nicht.")
        w("")

    # 6. Packs
    inc30 = r0.income[30]
    fossils_per_hour = (inc30["battle"] + inc30["sell"] + inc30["pass"] + inc30["playtime"]) / (PLAYERS[0][2] / 60)
    luck_levels = [
        ("neu, Glück 1", 1.0),
        (f"{PLAYERS[0][0]} Tag 7", r0.luck[7]),
        ("Glück-Deckel", 1.0 + game.max_earned),
    ]
    w("### Wert der Packs")
    w("")
    w(
        "Spezial-Packs gegen Fossilien (Münzen-Packs: Abschnitt „Packs (Welle B)“). "
        "Wert = so lange müsste man gratis ziehen, um gleich viele Mythisch- bzw. Secret-Karten zu erwarten wie aus dem Pack "
        "(Pack-Karten mit eigenem Deckel: Legendär/Mythisch/Secret × `capMultiplier`). "
        f"Fossilien verdienen: Spielzeit des Haupttyps am Tag 30 ({fmt_int(fossils_per_hour)} Fossilien pro Stunde, gemischt)."
    )
    w("")
    for line in pack_value_table(game, luck_levels, r0.cards_per_hour, fossils_per_hour, PLAYERS[0][0]):
        w(line)
    w("")

    # 6b. Packs (Welle B 08.12.2026, B1): Münzen-Packs Stufe 1–7 und Spezial-Packs
    if game.coin_packs:
        rb_main = rb_runs[0][2]
        a_buy = dict(a)
        a_buy["buy_packs"] = True
        rb_buy = simulate(game, PLAYERS[0][2], False, a_buy, rebirth=True)

        def first_affordable(rr, price):
            for n in sorted(rr.pass_coin_trace):
                for minute, c, _ in rr.pass_coin_trace[n]:
                    if c >= price:
                        return n, minute
            return None

        w("### Packs (Welle B)")
        w("")
        w(
            "Münzen-Packs (Stufe 1–7): Pool = alle Etappen bis „Pool bis“ (unabhängig von den eigenen Etappen), Glück beim Öffnen "
            "= Grundglück × Rebirth-Faktor × Gamepass × `luckMultiplier`; Legendär/Mythisch/Secret mit Deckel × `capMultiplier`. "
            "Spezial-Packs (Fossilien): Etappe frei wählbar (nur offene). "
            f"„Leistbar ab“ = {PLAYERS[0][0]} mit Rebirth, ohne Pack-Käufe: erster Moment, in dem der Kontostand im Durchgang den Preis deckt "
            "(Durchgang, Minuten seit Durchgangsbeginn). „Erster Kauf“ = gleicher Typ, kauft Packs nach folgender Regel: "
            f"Ziel-Stufe = teuerste Stufe bis {fmt_num(a['pack_target_share'] * 100, 0)} % der Einnahmen des letzten Durchgangs; "
            f"sobald die Münzen dafür reichen, das teuerste leistbare Pack (höchstens {fmt_num(a['pack_max_per_minute'], 0)} pro Minute). "
            "Doppelte bis Episch werden verkauft, Öffnungszeit nicht eingerechnet."
        )
        w("")
        w("| Stufe | Pack | Preis | Karten | Glück × | Deckel × | Pool bis | Arten | leistbar ab (ohne Kauf) | erster Kauf (mit Packs) |")
        w("|---|---|---|---|---|---|---|---|---|---|")
        for p in game.coin_packs:
            price = game.pack_price(p)
            pool = game.pack_pool.get(p["id"]) or {}
            species = len({d for ids in pool.values() for d in ids})
            fa = first_affordable(rb_main, price)
            fa_txt = f"Durchgang {fa[0]}, Min. {fmt_int(fa[1])}" if fa else "nie (im Lauf)"
            fb = rb_buy.pack_first.get(p["id"])
            fb_txt = f"Durchgang {fb[0]}, Min. {fmt_int(fb[1])} ({fmt_duration_play(fb[2])})" if fb else "nie (im Lauf)"
            w(
                f"| {p.get('tier') or '–'} | {pname[p['id']]} | {fmt_int(price)} Münzen | {fmt_int(p.get('cardCount') or 0)} | "
                f"{fmt_num(float(p.get('luckMultiplier') or 1), 0)} | {fmt_num(float(p.get('capMultiplier') or 1), 1)} | "
                f"{game.stage_name.get(p.get('maxStage'), '–')} | {species} | {fa_txt} | {fb_txt} |"
            )
        for p in game.fossil_packs:
            w(
                f"| Spezial | {pname[p['id']]} | {fmt_int(game.pack_price(p))} Fossilien | {fmt_int(p.get('cardCount') or 0)} | "
                f"{fmt_num(float(p.get('luckMultiplier') or 1), 0)} | {fmt_num(float(p.get('capMultiplier') or 1), 1)} | "
                "wählbar | – | – | – |"
            )
        w("")
        w(
            f"Mit und ohne Pack-Käufe ({PLAYERS[0][0]}, Rebirth, sonst gleich). Mythisch/Secret = Wahrscheinlichkeit, mindestens eine "
            "Karte gezogen oder aus Packs zu haben. Die Siegquote im Modell ist fest: Packs verkürzen die Durchgänge hier nicht."
        )
        w("")
        w("| nach | Packs geöffnet | Rebirths ohne / mit | Pet-Münzen/s ohne / mit | Mythisch ohne / mit | Secret ohne / mit |")
        w("|---|---|---|---|---|---|")
        for hrs in SNAP_HOURS:
            s0 = rb_main.snapshots.get(hrs)
            s1 = rb_buy.snapshots.get(hrs)
            if not s0 or not s1:
                continue

            def pct(snap, r):
                return f"{fmt_num((1 - math.exp(-snap['drawn'].get(r, 0))) * 100, 0)} %"

            w(
                f"| {fmt_duration_play(hrs)} | {fmt_int(s1['packs'])} | {s0['rebirths']} / {s1['rebirths']} | "
                f"{fmt_int(s0['pet_rate'])} / {fmt_int(s1['pet_rate'])} | {pct(s0, 'Mythic')} / {pct(s1, 'Mythic')} | "
                f"{pct(s0, 'Secret')} / {pct(s1, 'Secret')} |"
            )
        w("")
        w(f"Münzen für Packs insgesamt im Lauf: {fmt_int(rb_buy.pack_coins_spent)}.")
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
    for label, short, minutes, _, res in base_runs:
        bpd = minutes * (1 - a["draw_share"]) * 60 / a["battle_cycle_seconds"]
        tier_end = res.season_tier[0] if res.season_tier else game.tier_for_xp(bpd * pxb * game.season_days)
        days_full = total_pass / (bpd * pxb)
        w(f"| {label} | {tier_end} von {game.sp['tierCount']} | {fmt_days(days_full) if days_full <= game.season_days else 'nicht in der Saison (' + fmt_num(days_full, 0) + ' Tage nötig)'} |")
    w("")

    # 8. Engpässe (automatisch)
    w("### Engpässe und Hinweise (automatisch erkannt)")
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
    for label, short, minutes, _, res in base_runs:
        w(
            f"- **{label}:** Lexikon nach 90 Tagen {fmt_num(res.lexicon[90]['species'], 0)} von {n_dino} Arten, Hybride {fmt_num(res.lexicon[90]['hybrids'], 1)} von {n_hyb}."
            + (
                f" Pet-Glück-Deckel {fmt_int(game.companion_cap)} erreicht {fmt_days(res.companion_cap_day) if res.companion_cap_day < math.inf else 'nie'}."
                if game.companion_cap > 0
                else ""
            )
        )
    w(
        f"- **Lexikon:** Hybride haben nie eine Variante (Labor setzt `None`) und zählen darum nur einen Platz. "
        f"{n_dino} × {n_var} + {n_hyb} = {n_dino * n_var + n_hyb} Plätze, 100 % ist erreichbar."
    )
    w("")
    w("Chancen bei typischen Glückswerten (ohne Serie, Pack-Faktor 1):")
    w("")
    for nm, luck in [
        ("Glück 1", 1.0),
        (f"Glück 1 + 1 Sieg ({fmt_num(1 + game.luck_per_win, 0)})", 1.0 + game.luck_per_win),
        ("Glück 100", 100.0),
        (f"Deckel {fmt_int(1 + game.max_earned)}", 1.0 + game.max_earned),
        ("Deckel × Trank × 2× Glück", (1.0 + game.max_earned) * game.potion_mult * game.pass_mult),
    ]:
        w(f"- {nm}: {tier_luck_at(game, luck)}")
    w("")

    # 9. Sensitivität (Haupttyp, ohne Käufe)
    main_short, _, main_minutes = PLAYERS[0]
    w(f"### Sensitivität ({main_short}, ohne Käufe)")
    w("")
    w("| Variante | Episch | Legendär | Mythisch | Secret | Rainbow | Glück-Deckel | erster Hybrid | Mega-Pack leistbar |")
    w("|---|---|---|---|---|---|---|---|---|")
    variants = [
        ("Standard (wie oben)", a, companion_cap),
        ("ohne Spielzeit-Belohnungen", dict(a, playtime_rewards=False), companion_cap),
        ("30 % Ziehen, 70 % Kämpfen", dict(a, draw_share=0.3), companion_cap),
        ("70 % Ziehen, 30 % Kämpfen", dict(a, draw_share=0.7), companion_cap),
        ("Siegquote 40 % (schwächerer Spieler)", dict(a, win_rate=0.4), companion_cap),
        ("Legendär-Doppelte auch verkaufen", dict(a, sell_up_to="Legendary"), companion_cap),
    ]
    if Game(cfg, companion_cap).companion_cap > 0:
        variants.append(("Pet-Glück-Deckel 0 (keine Pets ausgerüstet)", a, 0.0))
    for nm, aa, cap in variants:
        g2 = Game(cfg, cap)
        rr = simulate(g2, main_minutes, False, aa)
        w(
            f"| {nm} | {when_rarity(rr, 'Epic')} | {when_rarity(rr, 'Legendary')} | {when_rarity(rr, 'Mythic')} | {when_rarity(rr, 'Secret')} | "
            f"{fmt_when(rr.first_variant_day['Rainbow'], rr.first_variant_hours['Rainbow'])} | {when_tuple(rr.luck_cap_when)} | {when_tuple(rr.hybrid_first_when)} | "
            f"{when_tuple(rr.gross_when.get('MegaPack', (math.inf, math.inf)))} |"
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
    ap.add_argument("--companion-cap", type=float, default=None, help="Pet-Glück-Deckel (früher Begleiter) überschreiben (Sensitivität)")
    ap.add_argument("--draw-share", type=float, default=None, help="Anteil der Spielzeit am Portal (0..1)")
    ap.add_argument("--win-rate", type=float, default=None, help="Siegquote (0..1)")
    ap.add_argument("--no-playtime", action="store_true", help="ohne Spielzeit-Belohnungen rechnen")
    ap.add_argument("--traits", choices=("random", "best", "off"), default=None,
                    help="Rebirth-Traits in den Rebirth-Läufen: Zufall, beste Wahl oder ohne (Welle D)")
    args = ap.parse_args()

    a = dict(ASSUMPTIONS)
    if args.draw_share is not None:
        a["draw_share"] = args.draw_share
    if args.win_rate is not None:
        a["win_rate"] = args.win_rate
    if args.no_playtime:
        a["playtime_rewards"] = False
    if args.traits is not None:
        a["traits"] = args.traits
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
