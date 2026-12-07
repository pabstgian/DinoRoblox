"""Tarbogiga = Tarbosaurus + Giganotosaurus. Niedrige, gestreckte Tarbosaurus-Pirschhaltung mit Buckelrücken, kurzen
kräftigen Beinen, Winzig-Ärmchen und dunklen Sattelflecken (Bauplan BigTheropod), aber längerem Schwanz und dem langen,
flachen Giganotosaurus-Schädel mit gezackten Brauenkämmen und dem Zackenkamm aus spitzen Rückenschuppen
(viel HP und viel Angriff). Wüstensand mit braunen Sätteln und blauschwarzem Zackenkamm."""
import copy

from lib import *
from hybrids._p1_tools import *

A = load_recipe("Tarbosaurus")
B = load_recipe("Giganotosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_a=("gd", "b", "bd"))
PAL.update(g=(0.74, 0.62, 0.42),            # Tarbosaurus-Wüstensand
           gl=(0.90, 0.80, 0.60),
           gd=(0.42, 0.28, 0.16),           # braune Sättel
           gdd=(0.13, 0.16, 0.24))          # Giganotosaurus-Stahlschwarz: Zackenkamm, Brauenkämme

RECIPE = hybrid(
    A, B, id="Tarbogiga", plan="BigTheropod", base_scale=1.1,
    head="b", spine="a", limbs="a",
    features=[],
    palette=PAL,
    spine_kw=dict(scales_on=("tail", "body", "neck"), scale_shape="pyramid", scale_size=1.5),
    head_kw=dict(scale=1.12, snout=1.4, width=0.7, height=0.8, tilt=-6, jaw_open=20),
    extras=[extra(B, "giga_skull"), extra(A, "saddles"), diet(246)],
)


def build():
    return assemble(RECIPE)
