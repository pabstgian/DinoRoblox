"""Tarboceros = Tarbosaurus + Megaloceros (Stärke: Geweih-Tyrann, erster Treffer doppelt). Bauplan BigTheropod.

Konzept: "Geweih-Tyrann". Ein langer, flach pirschender Tarbosaurus, auf dessen schmalem Tyrannenkopf das
riesige Schaufelgeweih des Riesenhirschs sitzt: gewölbte Schaufeln mit hellem Innenfeld und vielen Sprossen,
Spannweite mehrfach so breit wie der Körper. Dazu Hirsch-Merkmale am Körper: Schulterbuckel, dunkler Halskragen
mit hängender Kehlmähne und ein heller Spiegel am Hinterteil.
Eltern-Merkmale:
- Tarbosaurus: tyrant_skull lang, niedrig und schmal mit Sägekante aus Nasenhöckern und Wangenstacheln,
  flach gestreckte Pirsch-Haltung (Hals schräg nach vorne, sehr langer gerader Schwanz), winzige Ärmchen (nub),
  Säulenbeine, Wüstensand.
- Megaloceros: Schaufelgeweih (Rose, Stange, Aug- und Mittelspross, 3x2 gewölbte Schaufelplatten,
  Sprossen vorne/oben/hinten), Schulterbuckel, dunkler Halskragen, Kehlmähne, heller Spiegel, Rehbraun.
Hybrid-Eigenheit: Geweih auf einem Raubsaurier-Kopf (breiteste Silhouette des Pakets), Hirsch-Kragen am Hals.
Stärke "erster Treffer doppelt": Geweihstoss.
Palette: Rehbraun-Sand (Mischung), dunkler Kragen und Sättel, knochenbeiges Geweih mit weissen Sprossen,
orange Augen.
"""
from lib import *
from hybrids._q1_tools import ScaledHead, autolod, diet, drop, mod, with_head

TARB = mod("Tarbosaurus")
MEGA = mod("Megaloceros")

PAL = palette(
    (0.68, 0.52, 0.32),            # g  Rehbraun-Sand
    light=(0.86, 0.74, 0.54),      # gl helle Flanken, Geweih-Innenfeld
    dark=(0.36, 0.22, 0.12),       # gd dunkler Halskragen, Sättel, Kehlmähne
    darker=(0.20, 0.13, 0.08),     # gdd Rose, Hornbasis, Augenhöhle
    belly=(0.95, 0.90, 0.78),      # b  Bauch, Spiegel
    belly_dark=(0.86, 0.78, 0.60), # bd Geweih (Knochen-Beige)
    mouth=(0.80, 0.36, 0.38),
    eye=(0.94, 0.42, 0.10),
)


def antlers(d):
    """Megaloceros-Schaufelgeweih (Original-Funktion des Riesenhirschs), auf den Tyrannen-Schädel gesetzt:
    Massstab 0.55 des Hirsch-Geweihs, Wurzel hinter den Augen auf dem Schädeldach."""
    with_head(lambda hk: ScaledHead(hk, 0.55, (0.36, 0.0, 0.5)), MEGA.antlers)(d)


def trim(d):
    """Teile sparen: feine Randzacken + Innenfelder des Geweihs, die hinteren Tarbosaurus-Sättel, die
    Schwanzquaste des Hirschs (der Saurierschwanz bleibt glatt)."""
    drop(d, "tfray", "palmin", "tailtip")
    d.remove(lambda p: p.name in ("saddle4", "saddle5"))


RECIPE = dict(
    id="Tarboceros",
    plan="BigTheropod",
    base_scale=0.95,
    palette=PAL,
    # Tarbosaurus-Pirschhaltung: niedriger Rücken, Hals schräg nach vorne, sehr langer gerader Schwanz
    spine=spine_preset("tyrant", n_tail=5, tail_len=4.7, hip_x=-0.75, back_z=1.98, body_rise=0.12, body_w=1.28,
                       body_h=1.36, tail_base=0.9, tail_lift=0.14, tail_bend=1.0, neck_len=0.95, neck_angle=28,
                       neck_bend=-14, neck_w=0.94, neck_end=0.78, scales_on=("body",)),
    head=C(tyrant_skull, scale=1.0, snout=1.22, width=0.78, height=0.9, tilt=-6, jaw_open=18, look=14,
           bosses=False),
    limbs=[
        C(arms, style="nub", length=0.75, thick=0.8, claws=2),
        C(biped_legs, style="pillar", stride=(24, -14), foot="claw", toes=3, dew=True, scale=1.0, foot_len=1.05),
    ],
    features=[],
    extras=[TARB.tarbo_face, TARB.saddles, antlers, MEGA.body_marks, trim, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
