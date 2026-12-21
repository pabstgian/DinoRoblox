# Drachen bauen: Anleitung für alle 124 Modelle

Quelle der Ideen: `docs/drachen/drachen-liste.md` (Körperform, Details, Seltenheit, Grösse 1-10, Angriffe). Der Stil der
8 Probe-Drachen ist vom Nutzer freigegeben. Wichtigster Wunsch: **jeder Drache sieht klar anders aus**, zuerst durch
Umriss und Körperform, dann durch Details. Alle bleiben Drachen: Drachenkopf (`dhead`), Hörner, Schuppen/Zacken.

## LEHREN AUS DER BEWERTUNG (Runde 1): gehen allen anderen Regeln vor
Zwei unabhängige Prüfer haben alle 124 benotet. Beste Modelle = Vorbilder: Opaline, Dualflare, Shadefang, Skystrider,
Eclipsar, Veilwing, Helionox, Rimelord. Gemeinsam: klarer gebogener Hals, Brust und schmale Taille, grosse offene Flügel ab der
SCHULTER, abgewinkelte Beine, langer verjüngter Schwanz, EIN Merkmal. Die Fehler der schwachen Modelle:
1. **Thema frisst den Drachen.** Tier, Berg, Maske, Vulkan, Horn liefern nur EIN Merkmal. Hals, Hörner, Schwanz, Flügel und
   Haltung bleiben Drache. Kein Extra grösser als ein Flügel, keins verdeckt Kopf, Hals, Brust oder Flügelansatz.
2. **Mensch im Kostüm** (aufrecht, Gürtel, Rock, Waffe). Auch Kaiser und Krieger sind Drachen: waagrechter oder schräger
   Drachenkörper, langer Hals, Rüstung am Drachenleib. Waffen als Klauen, Hörner, Schwanzspitze statt in Händen.
3. **Flügel**: er muss aussehen, als könnte er fliegen. Spannweite mindestens 1,3 x Körperlänge ohne Schwanz (Common 0,9 x), Ansatz oben an
   der Schulter, echter Flügelbau (Arm, Handgelenk, 3-5 Finger, zusammenhängende Haut oder dicht überlappende Federn),
   Fläche schräg gestellt, sodass sie von der Seite UND von vorne sichtbar ist. Keine losen Splitter, Paddel, Stäbe, zugeklappten Schirme.
4. **Säulenbeine**: `legs4`/`stump_leg` nicht mehr benutzen. Neu: `drake_legs4` (gleicher Aufruf) und `drake_leg(..., front=True/False)`.
5. **Kasten-Rumpf**: neu `torso(d, pts, sizes, ...)` mit Hüfte, Taille, Brust, Halsansatz. Kein Würfel, keine Tonne ohne Taille.
   Ausnahme nur, wenn "rund und dick" das Merkmal ist: dann `ball` mit klarem Hals, Beinen und Flügeln.
6. **Kein Hals / Kopf am Boden**: mindestens 2 Halsstücke, Kopf höher als der Rücken (geduckte Drachen: mindestens auf Rückenhöhe).
7. **Hundekopf bei Commons**: Schnauze länger und nach vorne schmaler, Nasenlöcher statt Nasenbalken, zwei Hörner nach
   hinten, Augen schräg nach vorne sichtbar. Kopfformen untereinander verschieden.
8. **Geröll**: Rauch, Wolle, Wolken, Fell nicht aus verdrehten Würfeln, sondern aus wenigen grossen geordneten Formen (`mane`, `blade`).
9. **Teile, die wie Fehler wirken**: schwebende Fäuste, halbe Flügel, abgeschnittene Körper, Lücken. Weglassen oder verbinden.
Dreibein-Test: Man muss den Drachen in ALLEN drei Ansichten erkennen: schräg vorne, Seite, vorne. Prüfbild:
`python tools/modelgen/tests/dragon_jury.py build/preview/jury/<paket> <Id> ...`

## WICHTIGSTE REGEL (Wunsch des Nutzers, 21.12.2026): es müssen wirklich Drachen sein
Auf den ersten Blick soll man "Drache" sagen, nicht "Tier" oder "Gegenstand". Darum hat fast jedes Modell mindestens
vier davon: Drachenkopf mit Schnauze und Hörnern, deutlicher Hals, Schuppen/Bauchplatten, Rückenzacken, langer
Drachenschwanz mit eigener Spitze, Flughaut- oder andere Drachenflügel, Krallen. Die Tier-Angabe in der Liste
(Katze, Hirsch, Wolf, Pinguin, Käfer ...) ist nur ein HAUCH: Haltung, Proportion oder ein Merkmal. Also "Drache, der an
einen Hirsch erinnert", nicht "Hirsch mit Hörnern". Kindliche Commons sind Drachenbabys. Eindrucksvolle Fantasy-Wesen sind auch gut, solange sie nach Drache aussehen.
Trotzdem darf kein Modell einem anderen ähneln: Körperbau, Haltung, Flügelform, Horntyp, Schwanzspitze, Kopfform und
Farbe jedes Mal bewusst anders wählen (auf 4 Beinen, Wyvern, sitzend, fliegend, geduckt, Schlange, Lindwurm, dick,
dürr, langhalsig, gepanzert ...).

## FLÜGEL-PFLICHT (Wunsch des Nutzers): 80-90 % der Drachen haben Flügel
Ohne Flügel bleiben NUR: Septahydra, Trihydron, Jadelong, Ouroborox, Obsidianth, Ribbonar, Leviafrost.
ALLE anderen bekommen gut sichtbare Flügel,
auch wenn die Liste keine nennt oder "ohne Flügel" sagt. Man muss sie im Umriss erkennen, nicht nur als Stummel; nur
Commons dürfen kleine Babyflügel haben. Flügelform jedes Mal anders: Flughaut (`bat_wing`, 2 bis 5 Finger), Federn,
Kristallklingen, Flossen, Blätter, zerrissen, gefaltet, halb offen, weit gespannt, nach oben gestellt, 2 Paare.
Gelenke Wing/WingTip (L/R). Teile dafür notfalls an Rumpf und Kleinkram sparen.

## Stil je Seltenheit (Wunsch des Nutzers: am Anfang einfache, stilistische Drachen)
| Seltenheit | Teile | Stil |
|---|---|---|
| Common | 60-120 | einfach, niedlich, wenige grosse klare Formen, EIN Erkennungsmerkmal, grosse Augen, 2-3 Hauptfarben |
| Rare | 90-150 | noch schlicht, ein bis zwei Besonderheiten |
| Epic | 130-190 | eigene Körperform mit deutlichen Details |
| Legendary | 170-235 | eindrucksvoll, Schmuck, Leuchtteile |
| Mythic | 200-250 | sehr detailreich, besondere Körperform |
| Secret | 220-250 | das Prachtvollste der Insel, Kaiser |

Eine Common darf nie so aufwendig wirken wie eine Epic. Weniger Teile heisst nicht hingeschludert: saubere Formen.

## Ablauf
1. Rezept `tools/modelgen/dragons/<Name>.py` schreiben (Name genau wie in der Liste).
2. `python tools/modelgen/build.py <Name> ... --preview` (muss `[OK ]` melden; Höhen-/Breiten-WARNUNG ist egal)
3. `python tools/modelgen/tests/dragon_sheet.py check <Name> ...` meldet lose Teile und passende `base_scale` und schreibt
   `build/preview/check/<Name>.png` (4 Ansichten, so wie Roblox es zeichnet).
4. Bild mit Read ansehen und verbessern. Erst fertig, wenn: aus dem Umriss sofort erkennbar, Gesicht gut lesbar (Augen,
   Schnauze, Maul nicht verdeckt), nichts schwebt ungewollt, nichts sieht wie ein zufälliger Klotz aus.
Immer alle Modelle eines Schritts in EINEM Befehl bauen und prüfen. Zum Anschauen mehrerer auf einmal:
`python tools/modelgen/tests/dragon_sheet.py grid build/preview/check/<paket>.png "Paket" <Name> ...`

## Regeln
- `tools/modelgen/lib/` und `dragons/_bausteine.py` NICHT ändern (mehrere arbeiten gleichzeitig). Eigene Helfer ins
  eigene Rezept. Nur die eigenen Dateien anfassen. Kein git commit, nichts in Roblox Studio, kein Rojo, keine Uploads.
- Eigene Entwürfe, keine Figuren aus bestehenden Spielen, Filmen oder Serien.
- Achsen: X vorne, Y links, Z oben. Links = +Y = Endung L, rechts = R (`for sd, s in SIDES`).
- Alle 11 Farbrollen nutzen (g gl gd gdd b bd p pd w k am). `am` leuchtet (Neon), Augen sind `am`.
- Flächen aus Quadern und Keilen (`tri`, `blade`, `plate`, `feather`). Pyramiden (`spike`, `horn`-Spitze) nur klein.
- Pflicht-Gelenke für alle: Body, Head, Jaw, Tail1 (auch ohne Schwanz: kleiner Stummel). Dazu je Bauplan
  (`tools/modelgen/lib/checks.py`): Avian = Neck, Wing, LegUpper, Foot (L/R); Pterosaur = Neck, Wing, WingTip;
  MarineReptile = FlipperFront; Sprawler/Ceratopsian/Armored/Sauropod = Neck, LegUpper, FrontUpper;
  Raptor/BigTheropod = Neck, LegUpper, LegLower, Foot, ArmUpper; Other = nichts weiter.
  Den Bauplan nach der Bewegung wählen: läuft auf 4 Beinen, läuft auf 2 Beinen, fliegt, schwimmt/schwebt, sonst Other.
  Zusätzliche bewegliche Teile (Extra-Köpfe, Arme, Flügelpaare, Orbits) bekommen eigene Gelenke mit klaren Namen.
- Jedes Gelenk braucht mindestens ein Teil. Teilnamen kurz halten und nie wie ein Gelenk nennen.
- `finish(d, never=("vorsilbe",))`: Teile, die auch in der vereinfachten Ansicht bleiben müssen, damit nichts schwebt.
- Gewollt Schwebendes (Perle, Masken, Prismen) ist erlaubt, muss aber absichtlich aussehen.
- Farben nach Insel: Tempel = Grün, Jade, Stein, Gold, Terrakotta. Kristall = Violett, Türkis, Rosa, Silber, Glas.
  Feuer = Rot, Orange, Gelb, Kohle, Obsidian. Eis = Blau, Weiss, Türkis, Nordlicht. Innerhalb des Pakets die Hauptfarbe
  abwechseln, damit nicht zehn gleichfarbige Drachen nebeneinander stehen. Klare, kräftige, eher helle Farben:
  dunkle Drachen brauchen helle oder leuchtende Akzente, sonst sieht man im Spiel nur einen dunklen Fleck.

## Vorbilder (vor dem Start lesen)
- `dragons/_bausteine.py`: alle Bausteine
- `dragons/Mosling.py`: Common, einfach
- `dragons/Jadelong.py`: Festival-/Schlangendrache (`serpent`, `antler`, `whisker`, `mane`)
- `dragons/Verdrakon.py` (Vierbeiner mit Flügeln), `Phoenash.py` (Vogel), `Crystarion.py` (aufrecht), `Moltenarch.py`
  (Arme), `Auroravel.py` (Wal), `Iridrax.py`, `Septahydra.py`: nur bei Bedarf ansehen

## Schlangen- und Festival-Drachen (Wunsch des Nutzers: lange traditionelle Drachen wie beim chinesischen Drachentanz)
Langer gewellter Körper mit Zackenkamm, Mähne, Geweih, Barteln, grossen Augen. Als Festival-Drache bauen:
Jadelong (fertig), Serafyr, Obsidianth, Ribbonar. Als Schlangen-/Seedrache mit eigener Haltung: Slithik, Plumazol,
Ouroborox, Smokrill, Leviafrost. Jeder mit anderer Körperkurve (Welle, Spirale, Ring, Bögen, aufgerichtet).
