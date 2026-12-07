"""Mapugiga – Hybrid aus Mapusaurus und Giganotosaurus (Stärke: stärker mit anderen grossen Fleischfressern).
Der riesige, hochbeinige Giganotosaurus-Körper (langer flacher Hals, langer Schwanz, lange Krallenarme) mit
dem hohen, schmalen Messer-Schädel des Mapusaurus samt gezacktem Nasenkamm und dem durchgehenden Hautkamm aus
lachsfarbenen Lappen vom Nacken bis zur Schwanzmitte. Stahlblau mit lachsrosa Kamm und dunklen Tigerstreifen.
Gross (Riese), darum die Grössenwarnung. Bauplan BigTheropod.
"""
from lib import *

A = load_recipe("Mapusaurus")
B = load_recipe("Giganotosaurus")

PAL = palette(
    (0.44, 0.51, 0.63),            # g  Stahlblau (Giga)
    light=(0.97, 0.73, 0.61),      # gl Lachs: Hautkamm, Muskelflächen (Mapu)
    dark=(0.36, 0.18, 0.15),       # gd Tigerstreifen
    darker=(0.12, 0.09, 0.12),
    belly=(0.94, 0.88, 0.78),
    mouth=(0.78, 0.32, 0.38),
    eye=(0.70, 0.92, 0.28),
)

RECIPE = hybrid(
    A, B, id="Mapugiga", plan="BigTheropod", head="a", spine="b", limbs="b",
    features=[],
    palette=PAL,
    head_kw=dict(scale=1.12, jaw_open=20),
    spine_kw=dict(scales_on=()),
    # Mapusaurus: gezackter Nasenkamm + durchgehender Hautkamm (ohne die Tigerstreifen-Extras)
    extras=A["extras"][:2],
)
RECIPE["base_scale"] = 1.2


def build():
    return assemble(RECIPE)
