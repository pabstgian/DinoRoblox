"""Rezepte: ein Dino = Wirbelsäule + Kopf + Gliedmassen + Merkmale + Palette (als Daten).

Damit lassen sich Hybride (Kopf von A + Körper von B ...) und Fantasy-Versionen (Basis + Zusatzblöcke) bauen,
ohne Code zu kopieren.

RECIPE = dict(
    id="Triceratops", plan="Ceratopsian", base_scale=1.0,
    palette=palette((0.55, 0.45, 0.32)),
    spine=dict(path=spine_path(...), tail_joints=3, ...),     # Parameter für spine()
    head=C(ceratopsian_head, scale=1.1),                        # genau ein Kopf
    limbs=[C(quad_legs, hind=dict(...), front=dict(...))],
    features=[C(horns, where="brow", length=1.2), C(frill, width=2.0)],
    extras=[my_function],                                       # optional: fn(d) für Sonderblöcke
)
"""
import copy
import importlib.util
import os

from .core import Dino
from .spine import spine


def C(fn, **kw):
    """Bauteil-Aufruf als Daten: C(horns, where="nose", length=0.4)."""
    return (fn, kw)


def assemble(recipe):
    """Baut aus einem Rezept ein fertiges, auf den Boden gestelltes Dino-Objekt."""
    d = Dino(recipe["id"], recipe["palette"], recipe.get("plan", "Other"), recipe.get("base_scale", 1.0))
    sp = dict(recipe["spine"])
    path = sp.pop("path", None)
    if path:
        sp = dict(path, **sp)
    spine(d, **sp)
    if recipe.get("head"):
        fn, kw = recipe["head"]
        fn(d, **kw)
    for fn, kw in recipe.get("limbs", []):
        fn(d, **kw)
    for fn, kw in recipe.get("features", []):
        fn(d, **kw)
    for fn in recipe.get("extras", []):
        fn(d)
    d.meta["recipe"] = recipe
    d.ground()
    return d


def _fname(item):
    return item[0].__name__ if isinstance(item, tuple) else getattr(item, "__name__", str(item))


def pick_features(recipe, names="*"):
    """Merkmale eines Rezepts nach Funktionsnamen auswählen: pick_features(A, ["horns", "frill"])."""
    feats = recipe.get("features", [])
    if names == "*":
        return list(feats)
    if isinstance(names, str):
        names = [names]
    return [f for f in feats if _fname(f) in names]


def hybrid(a, b, id, head="a", spine="b", limbs="b", features=("a:*", "b:*"), palette=None, plan=None,
           base_scale=None, head_kw=None, spine_kw=None, limbs_kw=None, extras=()):
    """Kombiniert zwei Rezepte zu einem Hybrid-Rezept.

    head/spine/limbs = "a" oder "b" (von welchem Elternteil). features: Liste aus
        "a:*" / "b:*" (alle Merkmale), "a:horns" / "b:back_plates" (nach Funktionsname) oder C(...)-Einträgen.
    palette: fertige Palette (z.B. mix_palettes(A["palette"], B["palette"], 0.4)); Standard = 50/50-Mischung.
    head_kw / spine_kw / limbs_kw: Parameter überschreiben (z.B. head_kw=dict(scale=0.9)).
    """
    from .palette import mix_palettes
    src = {"a": a, "b": b}
    out = dict(id=id, plan=plan or src[spine].get("plan", "Other"),
               base_scale=base_scale or src[spine].get("base_scale", 1.0))
    out["palette"] = palette or mix_palettes(a["palette"], b["palette"], 0.5)
    out["spine"] = copy.deepcopy(dict(src[spine]["spine"], **(spine_kw or {})))
    fn, kw = src[head]["head"]
    out["head"] = (fn, dict(kw, **(head_kw or {})))
    out["limbs"] = [(f, dict(k, **(limbs_kw or {}).get(f.__name__, {}))) for f, k in src[limbs].get("limbs", [])]
    feats = []
    for sel in features:
        if isinstance(sel, tuple):
            feats.append(sel)
            continue
        who, _, names = sel.partition(":")
        feats += pick_features(src[who], names or "*")
    out["features"] = feats
    out["extras"] = list(extras)
    return out


def derive(base, id, palette=None, add_features=(), remove_features=(), extras=(), **changes):
    """Ableitung eines Rezepts (Fantasy-Version, z.B. Meteor-Rex): gleiche Form + Zusatzblöcke.
    remove_features: Funktionsnamen, die wegfallen. changes: weitere Schlüssel überschreiben (head=..., spine=...)."""
    out = dict(base)
    out["id"] = id
    if palette:
        out["palette"] = palette
    out["features"] = [f for f in base.get("features", []) if _fname(f) not in remove_features] + list(add_features)
    out["extras"] = list(base.get("extras", [])) + list(extras)
    out.update(changes)
    return out


_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load_module(dino_id, folder=None):
    """Lädt tools/modelgen/{dinos,hybrids,fantasy,templates}/<id>.py als Modul."""
    for folder in ((folder,) if folder else ("dinos", "hybrids", "fantasy", "templates")):
        p = os.path.join(_ROOT, folder, dino_id + ".py")
        if os.path.exists(p):
            spec = importlib.util.spec_from_file_location(f"modelgen_{folder}_{dino_id}", p)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod
    raise FileNotFoundError(f"Kein Dino-Skript für {dino_id}")


def load_recipe(dino_id, frozen=True):
    """RECIPE eines anderen Dinos laden (für Hybride): A = load_recipe("TyrannosaurusRex").
    Hat das Dino-Skript ein HYBRID_RECIPE (eingefrorene Fassung vor einem Umbau, siehe load_frozen), liefert
    load_recipe diese, damit bestehende Hybride gleich bleiben. frozen=False liefert immer das aktuelle RECIPE."""
    mod = load_module(dino_id)
    if frozen and hasattr(mod, "HYBRID_RECIPE"):
        return mod.HYBRID_RECIPE
    return mod.RECIPE


def load_frozen(dino_id, version="_v1"):
    """Eingefrorene alte Fassung eines umgebauten Dinos laden: tools/modelgen/dinos/<version>/<id>.py (Modul).
    Im neuen Rezept: HYBRID_RECIPE = load_frozen("TyrannosaurusRex").RECIPE."""
    return load_module(dino_id, os.path.join("dinos", version))
