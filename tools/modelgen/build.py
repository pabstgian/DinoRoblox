"""Baut Dino-Modelle: tools/modelgen/dinos/*.py (+ hybrids/*.py) -> src/shared/ModelData/{Dinos,Hybrids}/<Id>.luau

Aufruf (im Projektordner):
    python tools/modelgen/build.py                       # alle bauen + prüfen
    python tools/modelgen/build.py Triceratops Stegosaurus   # nur diese
    python tools/modelgen/build.py Triceratops --preview  # + build/preview/<Id>.glb und .png (Forma)
    python tools/modelgen/build.py --check               # nur prüfen, nichts schreiben
    python tools/modelgen/build.py --templates --preview # Bauplan-Vorlagen (templates/) prüfen + rendern
Ordner: dinos/ -> ModelData/Dinos, hybrids/ -> ModelData/Hybrids, fantasy/ -> ModelData/Fantasy,
        dragons/ -> ModelData/Dragons (Drachenwelt)
Optionen: --view quad|iso|front|right|top  --size 1000  --low (Vorschau in detail=low)

Exit-Code 1, wenn ein Dino Fehler hat (dann wird seine .luau NICHT geschrieben).
"""
import glob
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

from lib import assemble, validate, export_luau, export_forma, render_preview, STUDS_PER_UNIT  # noqa: E402
from lib.recipe import load_module  # noqa: E402

OUT = {"dinos": os.path.join(ROOT, "src", "shared", "ModelData", "Dinos"),
       "hybrids": os.path.join(ROOT, "src", "shared", "ModelData", "Hybrids"),
       "fantasy": os.path.join(ROOT, "src", "shared", "ModelData", "Fantasy"),
       "dragons": os.path.join(ROOT, "src", "shared", "ModelData", "Dragons"),
       "templates": None}   # Vorlagen werden nur geprüft/gerendert, nie nach ModelData geschrieben
PREVIEW = os.path.join(ROOT, "build", "preview")


def find_sources(ids, templates=False):
    found = []
    for folder in (("templates",) if templates else ("dinos", "hybrids", "fantasy", "dragons")):
        for p in sorted(glob.glob(os.path.join(HERE, folder, "*.py"))):
            name = os.path.splitext(os.path.basename(p))[0]
            if name.startswith("_"):
                continue
            if ids and name not in ids:
                continue
            found.append((folder, name, p))
    return found


def build_one(folder, name, path, args):
    mod = load_module(name, folder)
    d = mod.build() if hasattr(mod, "build") else assemble(mod.RECIPE)
    msgs = validate(d)
    if folder == "dragons" and 50 <= d.count() <= 250:   # einfache Drachen (Common/Rare) dürfen unter 150 Teilen bleiben
        msgs = [m for m in msgs if not m[1].startswith(f"{d.count()} Teile")]
    if name.startswith("XmasDragon") and d.count() <= 330:   # Weihnachts-Drachen: mehr Details (Wunsch des Nutzers 22.12.2026), low bleibt klein
        msgs = [m for m in msgs if not m[1].startswith(f"{d.count()} Teile")]
    if d.id != name:
        msgs.append(("FEHLER", f"Dateiname {name} != id {d.id}"))
    errors = [m for m in msgs if m[0] == "FEHLER"]
    lo, hi = d.bbox()
    k = STUDS_PER_UNIT * d.base_scale
    status = "OK " if not errors else "ERR"
    print(f"[{status}] {d.id:<24} {d.plan:<14} Teile {d.count():>3} (low {d.count(1):>3})  "
          f"Gelenke {len(d.joints):>2}  Grösse L{(hi[0] - lo[0]) * k:5.1f} H{(hi[2] - lo[2]) * k:4.1f} "
          f"B{(hi[1] - lo[1]) * k:4.1f} Studs")
    for lvl, text in msgs:
        print(f"      {lvl}: {text}")
    if not errors and not args["check"] and OUT[folder]:
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        export_luau(d, os.path.join(OUT[folder], d.id + ".luau"), source=rel)
    if args["preview"]:
        os.makedirs(PREVIEW, exist_ok=True)
        fp = os.path.join(PREVIEW, d.id + (".low" if args["low"] else "") + ".forma")
        export_forma(d, fp, max_lod=1 if args["low"] else 2)
        base = os.path.splitext(fp)[0]
        ok, info = render_preview(fp, base + ".glb", base + ".png", view=args["view"], size=args["size"])
        print(f"      Vorschau: {os.path.relpath(base + '.png', ROOT)}" if ok else f"      Vorschau fehlgeschlagen: {info}")
    return not errors


def main(argv):
    args = dict(preview=False, check=False, low=False, view="quad", size=1000, templates=False)
    ids = []
    it = iter(argv)
    for a in it:
        if a == "--preview":
            args["preview"] = True
        elif a == "--check":
            args["check"] = True
        elif a == "--templates":
            args["templates"] = True
        elif a == "--low":
            args["low"] = True
        elif a == "--view":
            args["view"] = next(it)
        elif a == "--size":
            args["size"] = int(next(it))
        elif a.startswith("-"):
            print(__doc__)
            return 2
        else:
            ids.append(a)
    srcs = find_sources(ids, args["templates"])
    if not srcs:
        print("Keine Dino-Skripte gefunden", ids)
        return 1
    t0 = time.time()
    ok_all = True
    for folder, name, path in srcs:
        try:
            ok_all &= build_one(folder, name, path, args)
        except Exception as e:  # ein kaputtes Skript darf die anderen nicht aufhalten
            import traceback
            traceback.print_exc()
            print(f"[ERR] {name}: {e}")
            ok_all = False
    print(f"{len(srcs)} Modell(e) in {time.time() - t0:.1f}s – {'alles OK' if ok_all else 'FEHLER vorhanden'}")
    return 0 if ok_all else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
