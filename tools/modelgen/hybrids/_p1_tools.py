"""Kleine Hilfen für die Hybride des Pakets p1 (Rexatops ... Torvorex). Kein Rezept (Name beginnt mit "_",
build.py überspringt die Datei). Import in den Rezepten:   from hybrids._p1_tools import *

drop(d, *prefixes)        Teile entfernen, deren Name mit einem Präfix beginnt
diet(budget)              extras-Funktion: wirft unscheinbare LOD_DETAIL-Kleinteile raus, bis <= budget Teile
retune(recipe, fn, ...)   Parameter eines übernommenen Merkmals ändern (Wert oder Funktion alt -> neu)
extra(recipe, name)       extras-Funktion eines Eltern-Rezepts nach Namen holen
mod(dino_id)              Modul eines Eltern-Dinos laden (Zugriff auf dessen Hilfsfunktionen)
lowcut(prefixes)          extras-Funktion: Teile mit diesen Präfixen werden LOD_DETAIL (für detail=low)
"""
import re

from lib import *  # noqa: F401,F403
from lib import LOD_CORE, LOD_DETAIL, load_module as _load_module

# Reihenfolge, in der Kleinteile geopfert werden (unscheinbarste zuerst). Nur Teile mit lod == LOD_DETAIL.
DIET_ORDER = (
    r"s\d+bp\d",          # Bauch-Schuppenlinien
    r"s\d+sc\d",          # Rückenschuppen der Wirbelsäule
    r"shine[LR]",         # Glanzpunkte der Augen
    r"nos[LR]",           # Nasenlöcher
    r"dew[LR]",           # Afterkrallen
    r"mscale[LR]",        # Mittelfuss-Platten
    r"sscale[LR]",        # Schnauzen-Schuppen
    r"jscale[LR]",
    r"elbow[LR]",
    r"hoof[LR]\d",
    r"pad[LR]",
    r"nrid[LR]",
    r"bump\d",
    r"s\d+st1",           # zweiter Seitenstreifen je Segment
)


def drop(d, *prefixes):
    """Entfernt alle Teile, deren Name mit einem der Präfixe beginnt."""
    d.remove(lambda p: p.name.startswith(prefixes))


def diet(budget=246, order=DIET_ORDER):
    """extras-Funktion (ganz ans Ende der extras!): kürzt Kleinteile, bis das Modell <= budget Teile hat."""
    def _diet(d):
        for pat in order:
            if d.count() <= budget:
                return
            rx = re.compile(pat + "$")
            victims = [p for p in d.parts if p.lod == LOD_DETAIL and rx.match(p.name)]
            for p in victims:
                if d.count() <= budget:
                    return
                d.parts.remove(p)
    return _diet


def lowcut(*prefixes):
    """extras-Funktion: macht Teile mit diesen Namens-Präfixen zu LOD_DETAIL (fallen bei detail=low weg)."""
    def _low(d):
        for p in d.parts:
            if p.lod == LOD_CORE and p.name.startswith(prefixes):
                p.lod = LOD_DETAIL
    return _low


def retune(recipe, fn, where=None, only=None, **changes):
    """Ändert Parameter der Merkmale `fn` in recipe["features"] (bei `where` nur Hörner mit passendem where,
    bei `only` nur Merkmale, für deren Parameter-Dict only(kw) wahr ist, z.B. only=lambda kw: kw["region"] == "tail").
    Wert = Zahl/Text (ersetzen) oder Funktion alt -> neu (z.B. lambda v: v * 0.8)."""
    out = []
    for f, kw in recipe["features"]:
        if f is fn and (where is None or kw.get("where") == where) and (only is None or only(kw)):
            kw = dict(kw)
            for k, v in changes.items():
                kw[k] = v(kw[k]) if callable(v) else v
        out.append((f, kw))
    recipe["features"] = out
    return recipe


def extra(recipe, name):
    """extras-Funktion eines Eltern-Rezepts nach Funktionsname."""
    for e in recipe.get("extras", []):
        if e.__name__ == name:
            return e
    raise KeyError(f"{recipe['id']} hat kein extra '{name}'")


def mod(dino_id):
    """Modul eines Eltern-Dinos (z.B. mod("Spinosaurus").snout_crest)."""
    return _load_module(dino_id, "dinos")


REX_BODY_PREFIXES = ("sscaleNk", "sscaleChest", "sscaleF", "sscaleC", "mscaleT", "mscaleS")
REX_HEAD_PREFIXES = ("bumpPO", "bumpJ", "nridLL", "nridLR", "jscaleK", "bumpN")


def rex_head_details(rex, keep=("head",)):
    """Rex-Details des Eltern-Rezepts; `keep` = ("head",) nur Kopf, ("body",) nur Körper, ("head","body") alles."""
    fn = extra(rex, "rex_details")

    def _rex_head_details(d):
        fn(d)
        if "body" not in keep:
            drop(d, *REX_BODY_PREFIXES)
        if "head" not in keep:
            drop(d, *REX_HEAD_PREFIXES)
    return _rex_head_details
