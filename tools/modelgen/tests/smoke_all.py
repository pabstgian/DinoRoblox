"""Baut Testmodelle mit allen dokumentierten Optionen (Absturz-Test) und rendert sie nach build/preview/smoke/.
    python tools/modelgen/tests/smoke_all.py [--render]"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MG = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MG))
sys.path.insert(0, MG)
from lib import *  # noqa
from lib.export import export_forma, render_preview  # noqa

BASE_SPINE = dict(path=spine_path(), tail_joints=3)
PAL = palette((0.5, 0.55, 0.4))
LEGS = C(biped_legs, scale=1.0)
CASES = {
    "crest_helmet": [C(crest_head, crest="helmet")],
    "crest_spike": [C(crest_head, crest="spike")],
    "crest_ridge": [C(theropod_head), C(head_crest, style="ridge")],
    "crest_double": [C(theropod_head), C(head_crest, style="double")],
    "crest_fan": [C(theropod_head), C(head_crest, style="fan")],
    "styraco": [C(ceratopsian_head), C(horns, where="nose", length=1.0), C(frill, long_spikes=6)],
    "kosmo": [C(ceratopsian_head), C(horns, where="brow", length=0.4), C(frill, hooks=8)],
    "carno": [C(theropod_head, brow_horns=False), C(horns, where="brow", length=0.5, out=80, up=10)],
    "iguanodon": [C(beak_head, hook=True), C(horns, at=(0.4, 0.3, 0.0), length=0.3)],
    "rhampho": [C(pterosaur_head, teeth=True, crest="sail"), C(tail_fin, style="paddle", height=0.4)],
    "ichthy": [C(marine_head, snout=1.5), C(tail_fin, style="crescent"), C(dorsal_fin)],
    "croc": [C(marine_head, eyes_top=True, snout=1.4), C(scutes, rows=4, side_spikes=2)],
    "stygi": [C(dome_head, spikes=True)],
    "kentro": [C(beak_head), C(back_plates, shape="spike", n=6), C(shoulder_spikes, n=2)],
    "avian": [C(theropod_head, scale=0.5), C(wings, style="feather"), C(feathers, region="legs"),
              C(feathers, region="body", top=True)],
    "hump": [C(sauropod_head, arch=0), C(sail, profile="hump", height=0.6), C(spots, n=8)],
}


def main(render):
    out = os.path.join(ROOT, "build", "preview", "smoke")
    os.makedirs(out, exist_ok=True)
    ok = True
    for name, comps in CASES.items():
        rec = dict(id=name, plan="Other", palette=PAL, spine=BASE_SPINE, head=comps[0], limbs=[LEGS],
                   features=comps[1:])
        try:
            d = assemble(rec)
            errs = [m for m in validate(d) if m[0] == "FEHLER" and "Teile" not in m[1]]
            print(f"{'OK ' if not errs else 'ERR'} {name:<14} {d.count()} Teile", errs or "")
            if render:
                fp = os.path.join(out, name + ".forma")
                export_forma(d, fp)
                render_preview(fp, None, fp[:-6] + ".png", view="iso", size=500)
        except Exception as e:
            ok = False
            import traceback
            traceback.print_exc()
            print("ERR", name, e)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main("--render" in sys.argv))
