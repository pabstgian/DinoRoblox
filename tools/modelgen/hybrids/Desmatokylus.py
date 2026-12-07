"""Desmatokylus = Desmatosuchus + Ankylosaurus. Niedriger Desmatosuchus-Spreizbeiner mit zwei Paar sehr langen
Schulterstacheln, bedeckt vom Osteoderm-Panzer (Knubbel, Seitenstacheln) des Ankylosaurus, mit dessen breitem
Hörnerkopf und der grossen Keulenspitze am Schwanz. Steingrau mit orangebraunen Platten. Plan Sprawler."""
from lib import *

A = load_recipe("Desmatosuchus")
B = load_recipe("Ankylosaurus")

PAL = palette(
    (0.54, 0.48, 0.42),                 # g  Steingrau
    light=(0.70, 0.64, 0.56),
    dark=(0.72, 0.46, 0.26),            # gd Orangebraun (Platten, Keule)
    darker=(0.20, 0.15, 0.12),
    belly=(0.90, 0.84, 0.68),
    mouth=(0.86, 0.46, 0.46),
    eye=(1.0, 0.78, 0.14),
)

osteo = [e for e in B["extras"] if e.__name__ == "osteoderm"][0]
trim = [e for e in B["extras"] if e.__name__ == "trim_low"]


def skull_horns(d):
    """Ankylosaurus-Schädelhörner (nur oben, Teilezahl)."""
    horns(d, where="skull", length=0.45, base=0.17, segs=1, up=-10, out=65, curve=0, role="gdd", tip_role="bd")


def armor(d):
    osteo(d, n=5, size=0.52, rows=(0.0, 0.3), spike_len=0.62)


RECIPE = hybrid(
    A, B, id="Desmatokylus", plan="Sprawler",
    head="b", spine="a", limbs="a",
    features=["a:shoulder_spikes", "b:club_tail"],
    extras=[armor, skull_horns] + trim,
    palette=PAL,
    base_scale=1.0,
    head_kw=dict(scale=0.65, width=1.3),
)


def build():
    return assemble(RECIPE)
