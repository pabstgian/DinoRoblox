# Balancing: Dinos, Hybride, Fantasy-Dinos

Agent 2 (Stats & Fakten). Daten in `src/shared/Data/`:

| Datei | Inhalt |
|---|---|
| `DinoStats.luau` | 124 Dinos (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere, Abschnitt 4a): Seltenheit, Rolle, HP/Angriff/Verteidigung/Tempo (Level 1), Spezialfähigkeit, echter Fakt, bodyPlan, Ernährung, Tags |
| `HybridStats.luau` | 50 Hybride (Auswahl aus den 100 des Prompts): Seltenheit, Werte, Spezialfähigkeit, Passiv (maschinenlesbar), Fantasie-Text, Ernährung, Tags |
| `SpecialTypes.luau` | Katalog aller 31 Effekt-Typen (Spezial und Passiv) mit Parametern |
| `Balance.luau` | Regeln und Zahlen, nach denen die Werte erzeugt wurden, plus Level-Skalierung, Stärkewert-Vorschlag und Kampf-Empfehlungen |
| `Types.luau` | gemeinsame Luau-Typen |
| `init.luau` | bündelt alles: `Data.DinoStats`, `Data.getBaseStats(id)`, `Data.getStatsAtLevel(id, level)`, `Data.getSpecial(id)`, `Data.getPassive(id)`, `Data.getFact(id)`, `Data.getTags(id)` |

Die IDs folgen der Namensregel aus `AGENTEN_KONTEXT.md` (z. B. `TyrannosaurusRex`, `Rexatops`). Namen, Portale, Hybrid-Eltern und Zieh-Chancen stehen bei Agent 1 in `src/shared/Config/` und werden hier nicht doppelt gepflegt. Fantasy-Dinos gibt es derzeit keine (Abschnitt 7).

## 1. Kampfmodell, auf dem die Zahlen beruhen

Die Werte sind auf die Kampf-Konfiguration von Agent 1 abgestimmt (`Config/Battle.luau`, `Config/Rarities.luau`). Ändert Agent 16 dort etwas Grundlegendes, verschiebt sich die Kampfdauer. Die Daten bleiben aber in sich stimmig.

- **Normaler Treffer** (Empfehlung, `Balance.normalHitDamage`): Schaden = A × A / (A + D). A = Angriff des Angreifers, D = Verteidigung des Ziels. Die Formel ist skalenfrei: Wachsen Angriff, Verteidigung und HP mit dem Level gleich stark, bleibt die Kampfdauer gleich.
- **Angriffstakt:** `Config.Battle.autoAttackIntervalSeconds` (1,8 s) × 100 / Tempo. Empfohlen ist eine Begrenzung auf 0,8 bis 3,0 s (`Balance.attackInterval(speed, baseInterval)`).
- **Spezial:** Schaden = power × normaler Treffer × Kombo-Faktor. Der Kombo-Faktor ist das Mittel der Kreis-Bewertungen aus der Config (Perfekt 1,0, Gut 0,65, Verpasst 0,25). Die Ladezeit (5 / 5 / 5,5 / 6 / 6,5 / 7 / 8 s) und die Kreis-Anzahl (3 / 3 / 4 / 4 / 5 / 6 / 7) kommen aus `Config.Rarities`.
- **Super:** 2,5 × Spezial, wenn die Leiste voll ist (100 Punkte, Perfekt +10, Gut +5 pro Kreis). Im Modell anteilig eingerechnet.
- **Blocken:** 50 % weniger Schaden, Warnung 1 s vorher (Prompt bzw. `Config.Battle.block`).
- **Krit** (gesetzter Wert, `Balance.Battle`): Grundchance 5 %, Faktor 1,5.
- **Effekte:** Gleiche Effekte stapeln nicht, der stärkere zählt. Nach einer Betäubung folgen 3 s Immunität.

Die Rechnungen nehmen an, dass ein Spieler im Mittel einen Kombo-Faktor von 0,7 erreicht und die Hälfte der Blocks gelingt.

## 2. Stat-Bereiche pro Seltenheit (Level 1)

Grundlage ist ein ausgewogener Gewöhnlich-Dino mit HP 1350, Angriff 100, Verteidigung 100 und Tempo 100. Pro Seltenheit werden Angriff und Verteidigung mit dem Seltenheitsfaktor multipliziert. HP bekommen zusätzlich den HP-Faktor: Seltene Dinos haben stärkere Spezials und mehr Kreise (also mehr Super), und ohne den Ausgleich wären Kämpfe zwischen seltenen Teams kürzer. Das Tempo steigt nur um 3 Punkte pro Stufe. Mythisch und Secret sind die hochgestuften echten Dinos (Abschnitt 4).

| Seltenheit | Faktor A/V | HP-Faktor | Kampfwert* | HP | Angriff | Verteidigung | Tempo | Spezial-power (Strike) |
|---|---|---|---|---|---|---|---|---|
| Gewöhnlich | 1,00 | 1,000 | 1,00 | 1120–1770 | 88–119 | 81–121 | 81–129 | 2,2 |
| Ungewöhnlich | 1,10 | 1,070 | 1,19 | 1320–2110 | 98–131 | 88–127 | 80–129 | 2,5 |
| Selten | 1,21 | 1,142 | 1,40 | 1540–2480 | 106–145 | 98–145 | 82–133 | 2,8 |
| Episch | 1,33 | 1,167 | 1,57 | 1870–2870 | 119–154 | 107–160 | 86–139 | 3,1 |
| Legendär | 1,46 | 1,238 | 1,84 | 2000–3280 | 128–176 | 123–146 | 89–136 | 3,4 |
| Mythisch | 1,61 | 1,326 | 2,19 | 2280–3410 | 151–195 | 147–168 | 99–113 | 3,8 |
| Secret | 1,77 | 1,371 | 2,49 | 2760–4110 | 161–215 | 159–184 | 99–110 | 4,2 |

Bereiche nachgeführt von Agent 36 (07.12.2026) aus den aktuellen Daten (inkl. Eiszeit und hochgestufte Dinos). Die oberen Grenzen bei Secret (Shonisaurus 4110 HP, Megalodon Angriff 215) folgen aus den Rollen-Vorlagen (Koloss bzw. Damage) und sind keine Ausreisser, siehe Abschnitt 13.

\*Kampfwert = HP × ausgeteilter Schaden pro Sekunde / erlittener Schaden pro Sekunde gegen einen Referenzgegner, relativ zu Gewöhnlich. Ein Episch-Dino ist also etwa 1,6-mal so stark wie ein Gewöhnlich-Dino auf gleichem Level. Jede Stufe ist 12–19 % stärker als die vorige.

**Spezial-Stärke:** `power` = Grundstärke der Seltenheit minus Kosten des Effekts. Reiner Treffer (Strike) und MultiHit kosten 0, ArmorPierce und Bleed 0,3, Slow, Weaken und EnergySteal 0,4, Stun, Shield und Buff 0,5, Heal 0,6. Hybride bekommen +0,1. Effekt-Parameter wachsen leicht mit der Seltenheitsstufe i (0 = Gewöhnlich … 6 = Secret): ArmorPierce 0,35 + 0,05·i, Blutung 0,06 × Angriff pro s für 4 + 0,5·i s, Betäubung 1,0 + 0,1·i s, Slow 25 % + 2,5 %·i für 4 s, Weaken 20 % + 2,5 %·i für 5 s, Heal 10 % + 1,5 %·i der max. HP, Shield 35 % + 3 %·i für 3 s, Buff 20 % + 3 %·i für 6 s, EnergySteal 30 % + 3 %·i. Die fertigen Werte stehen direkt in den Daten. Seltene Dinos haben also stärkere Spezials, brauchen aber mehr und schwierigere Kreise. Das entspricht dem Prompt.

## 3. Rollenprinzip

Jeder Dino hat eine Rolle (`role`). Alle Rollen haben innerhalb einer Seltenheit denselben Kampfwert, nur die Verteilung ist anders. Jeder Dino weicht zusätzlich um bis zu ±5 % bei Angriff und Verteidigung und ±4 Tempo ab, und die HP gleichen das wieder aus. So sind keine zwei Dinos gleich, aber keiner ist stärker.

| Rolle | Vorlage A / V / T (Gewöhnlich) | HP | Typische Dinos |
|---|---|---|---|
| Balanced (Ausgewogen) | 100 / 100 / 100 | 1350 | Allosaurus, Stegosaurus, Iguanodon, Plesiosaurus |
| Damage (Schaden) | 116 / 94 / 90 | 1183 | T. rex, Spinosaurus, Giganotosaurus, Mosasaurus |
| Speed (Schnell) | 100 / 84 / 126 | 1283 | Velociraptor, Pteranodon, Compsognathus, Gallimimus |
| Tank, Variante Panzer | 92 / 116 / 84 | 1556 | Ankylosaurus, Triceratops, Nodosaurus |
| Tank, Variante Koloss | 92 / 100 / 80 | 1722 | Brachiosaurus, Argentinosaurus, Shonisaurus |

Verteilung (124 inkl. Eiszeit): 33 Tank, 31 Balanced, 29 Damage, 31 Speed. Ohne Eiszeit: 26 Tank, 25 Balanced, 23 Damage, 26 Speed.

Zeit bis zum K.O. in Sekunden (Zeile greift Spalte an, gleiche Seltenheit, Mittelwerte):

| | Balanced | Damage | Speed | Panzer | Koloss |
|---|---|---|---|---|---|
| Balanced | 30 | 26 | 27 | 38 | 39 |
| Damage | 26 | 22 | 23 | 32 | 33 |
| Speed | 26 | 22 | 23 | 33 | 33 |
| Panzer | 38 | 32 | 33 | 48 | 49 |
| Koloss | 39 | 33 | 34 | 49 | 50 |

Die Rollen wurden bewusst nicht extrem gestreut. Bei stärkeren Unterschieden würde ein Kampf Tank gegen Tank über 3 Minuten dauern.

## 4. Seltenheiten pro Portal

**Stand 07.12.2026:** Fantasy-Dinos sind entfernt. Mythisch und Secret sind jetzt echte Dinos, die aus Legendär/Episch hochgestuft wurden (Designer-Entscheid). Jedes Portal hat jede Stufe von Gewöhnlich bis Secret.

| Portal | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret | Summe |
|---|---|---|---|---|---|---|---|---|
| Trias | 5 | 4 | 2 | 1 | 1 | 1 | 1 | 15 |
| Jura | 10 | 8 | 6 | 2 | 2 | 2 | 1 | 31 |
| Kreide | 16 | 13 | 12 | 6 | 4 | 3 | 1 | 55 |
| Eiszeit | 4 | 4 | 5 | 4 | 3 | 2 | 1 | 23 |
| Gesamt | 35 | 29 | 25 | 13 | 10 | 8 | 4 | 124 |

- **Secret:** Shonisaurus (Trias), Brachiosaurus (Jura), Tyrannosaurus rex (Kreide), Megalodon (Eiszeit).
- **Mythisch:** Dimetrodon (Trias), Stegosaurus, Allosaurus (Jura), Spinosaurus, Giganotosaurus, Mosasaurus (Kreide), Titanoboa, Mammoth (Eiszeit).
- **Legendär:** Postosuchus (Trias), Torvosaurus, Liopleurodon (Jura), Argentinosaurus, Carcharodontosaurus, Dreadnoughtus, Quetzalcoatlus (Kreide).
- **Episch:** Herrerasaurus (Trias), Diplodocus, Dilophosaurus (Jura), Triceratops, Velociraptor, Ankylosaurus, Therizinosaurus, Pteranodon, Deinosuchus (Kreide).
- **Gewöhnlich:** kleine oder wenig bekannte Arten wie Eoraptor, Compsognathus, Mussaurus, Psittacosaurus, Microraptor, Dimorphodon und die meisten Hadrosaurier.

Hochgestuft wurden 15 Dinos (Skript-Umrechnung mit den Faktoren aus Abschnitt 2: Angriff/Verteidigung × Faktor-Verhältnis, HP × Faktor- und HP-Faktor-Verhältnis, Tempo +3 je Stufe, `power` = neue Grundstärke minus Effektkosten). Die Effekt-Parameter der Spezials (Dauer, Prozent) hat Agent 36 am 07.12.2026 auf die neue Stufe nachgerechnet (Abschnitt 13). Shonisaurus liegt mit 4110 HP über dem alten Secret-Bereich, das folgt aus der Koloss-Vorlage und ist im Kampfwert gleich stark wie die anderen Secret (Abschnitt 13).

Begründung: Die Ikonen jedes Zeitalters sind jetzt die seltensten Karten (T. rex, Brachiosaurus, Shonisaurus als Secret). Die Anzahl fällt ungefähr mit jeder Stufe, so wie die Zieh-Chancen. Ist eine Stufe in einem Portal leer, nimmt das Ziehen die nächst häufigere (DrawService).

### 4a. Eiszeit-Portal und Beelzebufo (07.12.2026, Designer-Auftrag)

Neues 4. Portal `Eiszeit` (Anzeige „Eiszeit-Portal“, Zeitalter „Känozoikum“) mit 23 Tieren, dazu Beelzebufo im Kreide-Portal. Es sind keine Dinosaurier (`isDinosaur = false`), sie werden aber wie Dinos behandelt: Karten, Ziehen, Kampf, Lexikon, Begleiter, Park, Leveln. Seltenheiten wie vom Designer vorgeschlagen.

| Id | Anzeige | Seltenheit | Rolle | HP | A | V | T | Spezial (Typ, power) | bodyPlan |
|---|---|---|---|---|---|---|---|---|---|
| Megalodon | Megalodon | Secret | Damage | 2760 | 215 | 159 | 107 | Riesenzahn-Biss (Bleed 7 s, 3,9) | MarineReptile |
| Titanoboa | Titanoboa | Mythisch | Balanced | 2790 | 167 | 158 | 113 | Würgegriff (Stun 1,5 s, 3,3) | Other |
| Mammoth | Wollmammut | Mythisch | Tank (Koloss) | 3410 | 151 | 168 | 99 | Stosszahn-Ramme (ArmorPierce 0,6, 3,5) | Mammal |
| Paraceratherium | Paraceratherium | Legendär | Tank (Koloss) | 3080 | 135 | 141 | 95 | Erdbebenschritt (Slow 35 %, 3,0) | Mammal |
| Sabertooth | Sabertooth | Legendär | Damage | 2090 | 171 | 140 | 102 | Säbelbiss (Bleed 6 s, 3,1) | Mammal |
| Basilosaurus | Basilosaurus | Legendär | Speed | 2410 | 143 | 123 | 136 | Königswelle (MultiHit 3, 3,4) | MarineReptile |
| Argentavis | Argentavis | Episch | Speed | 1980 | 134 | 107 | 138 | Kondorsturz (Strike, 3,1) | Bird |
| DireBear | Kurznasenbär | Episch | Damage | 1900 | 150 | 127 | 99 | Prankenschlag (Stun 1,3 s, 2,6) | Mammal |
| Megatherium | Riesenfaultier | Episch | Tank (Koloss) | 2870 | 119 | 130 | 86 | Faultierkralle (ArmorPierce 0,5, 2,8) | Mammal |
| Gigantopithecus | Gigantopithecus | Episch | Balanced | 1980 | 136 | 135 | 112 | Riesenkraft (Buff Angriff 29 %, 2,6) | Mammal |
| WoollyRhino | Wollnashorn | Selten | Tank (Panzer) | 1960 | 116 | 145 | 92 | Hornstoss (Stun 1,2 s, 2,3) | Mammal |
| Megaloceros | Riesenhirsch | Selten | Balanced | 1860 | 125 | 116 | 102 | Geweihstoss (ArmorPierce 0,45, 2,5) | Mammal |
| Direwolf | Schreckenswolf | Selten | Speed | 1820 | 117 | 106 | 133 | Rudelangriff (MultiHit 3, 2,8) | Mammal |
| Thylacoleo | Beutellöwe | Selten | Damage | 1580 | 144 | 113 | 96 | Knochenbrecher (Strike, 2,8) | Mammal |
| Andrewsarchus | Andrewsarchus | Selten | Balanced | 1780 | 126 | 117 | 107 | Kieferknacker (Weaken Verteidigung 25 %, 2,4) | Mammal |
| Beelzebufo (Kreide) | Riesenfrosch | Selten | Damage | 1730 | 137 | 110 | 95 | Teufelssprung (Strike, 2,8) | Other |
| Doedicurus | Riesengürteltier | Ungewöhnlich | Tank (Panzer) | 1740 | 104 | 124 | 91 | Stachelkeule (Stun 1,1 s, 2,0) | Mammal |
| Daeodon | Höllenschwein | Ungewöhnlich | Balanced | 1650 | 108 | 111 | 100 | Höllenbiss (ArmorPierce 0,4, 2,2) | Mammal |
| Megalania | Megalania | Ungewöhnlich | Damage | 1330 | 131 | 103 | 95 | Waranbiss (Bleed/Gift 4,5 s, 2,2) | Other |
| Chalicotherium | Chalicotherium | Ungewöhnlich | Tank (Koloss) | 2110 | 98 | 109 | 85 | Krallenwehr (Shield 38 %, 2,0) | Mammal |
| Dodo | Dodo | Gewöhnlich | Balanced | 1430 | 97 | 97 | 101 | Fruchtsnack (Heal 10 %, 1,6) | Bird |
| Castoroides | Riesenbiber | Gewöhnlich | Tank (Panzer) | 1630 | 89 | 117 | 84 | Biberburg (Shield 35 %, 1,7) | Mammal |
| Procoptodon | Riesenkänguru | Gewöhnlich | Speed | 1290 | 101 | 82 | 124 | Känguru-Tritt (Strike, 2,2) | Mammal |
| Kairuku | Riesenpinguin | Gewöhnlich | Speed | 1340 | 99 | 81 | 124 | Tauchjagd (MultiHit 2, 2,2) | Bird |

Wie gerechnet (Skript, gleiche Regeln wie für die 100 Dinos):
- Rollen-Vorlage (Abschnitt 3) × Seltenheitsfaktor A/V, Tempo +3 je Stufe, HP-Vorlage × Faktor × HP-Faktor (Abschnitt 2).
- Jedes Tier weicht fest (aus der Id abgeleitet) um bis zu ±5 % bei Angriff/Verteidigung und ±4 Tempo ab. Die HP gleichen den Kampfwert wieder auf die Vorlage aus (Modell: Kampfwert ∝ HP × A²/(A+D_ref) × (A_ref+D) × Tempo-Anteil 0,555). Das Modell trifft die 100 bestehenden Dinos auf ±3 % genau.
- `power` = Grundstärke der Seltenheit minus Effektkosten. Die Effekt-Parameter sind (anders als bei den 15 hochgestuften Dinos) für die richtige Stufe gerechnet (Abschnitt 2).
- Rollen nach dem Tier: Pflanzenfresser-Kolosse (Mammut, Paraceratherium, Riesenfaultier, Chalicotherium) sind Koloss-Tanks, gepanzerte bzw. gedrungene Tiere (Wollnashorn, Riesengürteltier, Riesenbiber) Panzer-Tanks, Raubtiere mit starkem Biss Damage, Jäger im Rudel, Schwimmer und Flieger Speed.
- Megalodon liegt mit Angriff 215 einen Punkt über dem alten Secret-Bereich (Streuung +5 %); im Kampfwert ist er gleich stark wie T. rex.

Fakten: auf Deutsch, vorsichtig formuliert, Zahlen nur wo gut belegt (z. B. Titanoboa ca. 13 m, Wollmammut bis vor ca. 4000 Jahren auf der Wrangelinsel, Riesenhirsch-Geweih bis 3,6 m, Kairuku ca. 1,3 m, Andrewsarchus-Schädel über 80 cm, La-Brea-Funde: über 2000 Sabertooth, über 3600 Schreckenswölfe). Wo Forscher uneins sind, steht „wohl“ oder „vielleicht“ (Argentavis-Spannweite 5–7 m, Beelzebufo frass vielleicht junge Dinos, Titanoboa frass wohl Fische).

Begründung der Seltenheiten: Die bekanntesten Tiere (Megalodon, Wollmammut, Säbelzahnkatze) sind am seltensten, kleine oder exotische (Dodo, Riesenbiber, Riesenkänguru, Riesenpinguin) gewöhnlich. Das Portal ist kleiner als Kreide und hat oben mehr Plätze (4 Episch, 3 Legendär, 2 Mythisch); jede Stufe ist besetzt, also fällt kein Zug auf eine andere Stufe zurück.

Zeitliche Einordnung: Das Portal heisst Eiszeit, das Zeitalter im Lexikon ist „Känozoikum“ (Erdneuzeit). Einige Tiere lebten lange vor der Eiszeit (Titanoboa vor ca. 60 Mio. Jahren, Basilosaurus, Andrewsarchus, Paraceratherium, Kairuku, Daeodon, Megalodon bis ca. 3,6 Mio. Jahre). Der Tag heisst trotzdem für alle `Eiszeit`, damit Team- und Arena-Regeln ein Portal = ein Zeitalter-Tag behalten.

## 5. bodyPlan-Gruppen (für die 10 Modell-Pakete)

| bodyPlan | Anzahl | IDs |
|---|---|---|
| BigTheropod | 15 | Allosaurus, Torvosaurus, TyrannosaurusRex, Spinosaurus, Giganotosaurus, Baryonyx, Suchomimus, Albertosaurus, Tarbosaurus, Acrocanthosaurus, Carcharodontosaurus, Yutyrannus, Daspletosaurus, Gorgosaurus, Mapusaurus |
| Raptor | 15 | Dilophosaurus, Ceratosaurus, Compsognathus, Megalosaurus, Monolophosaurus, Guanlong, Cryolophosaurus, Yangchuanosaurus, Sinraptor, Velociraptor, Carnotaurus, Deinonychus, Utahraptor, Troodon, Majungasaurus |
| Sauropod | 15 | Plateosaurus, Mussaurus, Melanorosaurus, Brachiosaurus, Diplodocus, Apatosaurus, Brontosaurus, Camarasaurus, Mamenchisaurus, Supersaurus, Barosaurus, Argentinosaurus, Dreadnoughtus, Saltasaurus, Amargasaurus |
| Ceratopsian | 7 | Triceratops, Styracosaurus, Pachyrhinosaurus, Protoceratops, Psittacosaurus, Torosaurus, Kosmoceratops |
| Armored | 8 | Stegosaurus, Kentrosaurus, Gigantspinosaurus, Scelidosaurus, Huayangosaurus, Ankylosaurus, Euoplocephalus, Nodosaurus |
| Ornithopod | 8 | Parasaurolophus, Pachycephalosaurus, Iguanodon, Edmontosaurus, Maiasaura, Corythosaurus, Ouranosaurus, Stygimoloch |
| Pterosaur | 7 | Eudimorphodon, Dimorphodon, Rhamphorhynchus, Pterodactylus, Pteranodon, Quetzalcoatlus, Tapejara |
| MarineReptile | 10 | Nothosaurus, Shonisaurus, Plesiosaurus, Liopleurodon, Ichthyosaurus, Mosasaurus, Elasmosaurus, Kronosaurus, Megalodon, Basilosaurus |
| Triassic | 9 | Coelophysis, Herrerasaurus, Eoraptor, Liliensternus, Staurikosaurus, Postosuchus, Desmatosuchus, Tanystropheus, Dimetrodon |
| Other | 11 | Archaeopteryx, Therizinosaurus, Gallimimus, Oviraptor, Microraptor, Deinocheirus, Sarcosuchus, Deinosuchus, Titanoboa, Megalania, Beelzebufo |
| Mammal (neu) | 16 | Mammoth, Paraceratherium, Sabertooth, DireBear, Megatherium, Gigantopithecus, WoollyRhino, Megaloceros, Direwolf, Thylacoleo, Andrewsarchus, Doedicurus, Daeodon, Chalicotherium, Castoroides, Procoptodon |
| Bird (neu) | 3 | Argentavis, Dodo, Kairuku |

Grenzfälle, auch im Kopf von `DinoStats.luau` erklärt:
- Die Liste hat rund 40 Theropoden. Damit keine Gruppe über 15 kommt:
  - Schwere Arten ab ca. 8–9 m gehören zu BigTheropod, die Spinosauriden eingeschlossen (Rex-Bauplan plus Segel bzw. Krokodilschnauze).
  - Schlanke oder mittelgrosse Jäger bis ca. 8 m gehören zu Raptor, zum Beispiel Carnotaurus, Ceratosaurus, Dilophosaurus und Megalosaurus.
  - Die frühen Trias-Theropoden gehören zum Trias-Paket.
- Die Prosauropoden Plateosaurus, Mussaurus und Melanorosaurus gehören zu Sauropod, weil sie dieselben Bauteile haben: langer Hals und kleiner Kopf.
- Psittacosaurus ist zweibeinig, wird aber als früher Ceratopsier mit Schnabel und Wangenhörnern geführt. Scelidosaurus gehört als früher Panzer-Dino zu Armored.
- Nothosaurus und Shonisaurus gehören zu MarineReptile, nicht zu Triassic, weil sie Flossen haben.
- Eiszeit (07.12.2026): `bodyPlan` ist ein freier Text (`Types.DinoStat`), deshalb gibt es zwei neue Gruppen. Mammal umfasst alle Land-Säugetiere (16, eine mehr als die sonstige Obergrenze 15; bei Bedarf teilbar in Rüssel-/Huftiere und Raubtiere). Bird umfasst Argentavis, Dodo und Kairuku. Megalodon (Hai) und Basilosaurus (Wal) gehören wegen des Flossen-Bauplans zu MarineReptile, obwohl sie keine Reptilien sind. Titanoboa, Megalania und Beelzebufo gehören als Sonderformen zu Other. Die Modelle (`ModelData`) haben eigene Baupläne; die Gruppe hier ist nur die Daten-Gruppe.
- Krokodile (Sarcosuchus, Deinosuchus) gehören wie vorgegeben zu Other. Postosuchus und Desmatosuchus sind ebenfalls Krokodil-Verwandte und könnten im Notfall Bauteile mit ihnen teilen.

## 6. Hybride

Regeln:
- **Seltenheit** = die des selteneren Elternteils, **seit fast-paced 07.12.2026 auch Mythisch und Secret** (Designer-Entscheid a, Abschnitt 15.5; bis dahin höchstens Legendär). Stand jetzt: 20 Secret, 8 Mythisch, 1 Legendär, 17 Episch, 2 Selten, 2 Gewöhnlich. Der folgende Satz ist der alte Stand: Stand der 50 Hybride (Agent 36, 07.12.2026): 17 haben den T. rex als Elternteil; 29 legendär, 17 episch, 2 selten, 2 gewöhnlich. Dreadnokylus ist seit der Hochstufung von Dreadnoughtus legendär (Abschnitt 13). Achtung: 28 der 50 brauchen einen Mythisch- oder Secret-Elternteil und sind dann schwächer als dieser (Abschnitt 13, Befund 2).
- **Basiswerte** = Durchschnitt der Eltern-Vorlagen, auf die Hybrid-Seltenheit hochgerechnet. Merkmale aus dem Prompt wie „sehr schnell“, „aber langsam“ oder „wenig HP“ formen die Werte (`shape`).
- **Kampfwert-Ziel (fast-paced 07.12.2026, gilt jetzt):** Vorlage wie unten, dann HP, Angriff und Verteidigung × `Balance.HybridStatFactor` = 1,165 (Tempo bleibt). Ein Hybrid ist auf gleichem Level ×1,56 bis ×1,85 so stark wie sein stärkerer Elternteil (Median ×1,71, `audit.py`, Abschnitt 15.5). Die Punkte darunter sind der alte Stand (Vorlage):
  - Hybride mit `StatBonus`-Passiv haben den Bonus eingerechnet und landen bei 1,10 × eines normalen Dinos gleicher Seltenheit.
  - Hybride mit Mechanik-Passiv landen bei 1,05 × (ohne das Passiv).
  - Die nächste Seltenheitsstufe liegt bei ca. 1,12–1,19 ×. Ein Hybrid ist also besser als seine Eltern, schlägt aber nicht die nächste Stufe. Damit ist er nicht übermächtig.
- **„In seinem Bereich stärker als beide Eltern“:**
  - Mechanik-Passive (Erstschlag, Rückschaden, Ausweichen usw.) haben die Eltern nicht.
  - Bei `StatBonus` wurde geprüft, dass jeder erhöhte Wert inklusive Bonus über dem höheren Elternwert liegt.
  - Einzige Ausnahme ist Eoraptorex („alle Werte leicht erhöht“): +8 % auf alle eigenen Werte, Kampfwert 1,10 über dem T. rex. Angriff und Verteidigung bleiben aber knapp unter dem T. rex, denn alle vier Werte über beiden Eltern wären übermächtig.
- **„Im Spiel“-Aussagen**, geprüft gegen alle 211 Einträge, Passiv eingerechnet (Stand der 100 Hybride; Argentibrachio und Gigaspinus gehören nicht zu den 50 ausgewählten, Ankylotops und Ichthyoraptor gelten weiter):
  - Argentibrachio hat die meisten HP (4137 effektiv).
  - Gigaspinus hat den höchsten Angriff (222 effektiv).
  - Ankylotops hat die höchste Verteidigung (215 effektiv).
  - Ichthyoraptor ist der schnellste Wasser-Dino (Tempo 177 effektiv).
- **Passive** sind maschinenlesbar: `passive.id` = `passive.type` = Schlüssel in `SpecialTypes.luau`, mit Parametern. Häufigste Typen: StatBonus (21), Reflect (10), MultiHit (6), Stun (5). Insgesamt werden 27 Passiv-Typen genutzt.
- **Tags** für Team- und Arena-Regeln:
  - Lebensraum: `Land`, `Wasser`, `Luft`. Zeitalter: `Trias`, `Jura`, `Kreide`, `Eiszeit` (neu, für alle Tiere des Eiszeit-Portals; Beelzebufo hat `Kreide`).
  - `Fleischfresser` bei Ernährung Fleisch oder Fisch. `Riese` bei sehr grossen Arten.
  - Hybride erben die Tags beider Eltern. Mischt ein Hybrid Fleisch- und Pflanzenfresser, ist er `Allesfresser`.

## 7. Fantasy-Dinos (entfernt)

Die 11 Fantasy-Dinos mit Namenszusatz (Lava-Dimetrodon, Geister-Herrerasaurus, Morgenrot-Eoraptor, Kristall-Stegosaurus, Frost-Cryolophosaurus, Gewitter-Brachiosaurus, Zeitriss-Allosaurus, Meteor-Rex, Sturm-Quetzalcoatlus, Tiefsee-Mosasaurus, Polarlicht-Spinosaurus) sind am 07.12.2026 auf Wunsch des Designers entfernt worden. Seit der Fehler-Runde C sind auch die Reste im Code entfernt (`Data/FantasyDinos.luau`, Typ `FantasyDino`, `Data.getFantasyPool`, `Portals.fantasyDinoIds`; `docs/ABGLEICH.md` V4). Spätere Event-Dinos sind normale Einträge in `DinoStats` mit Zeitraum in `Config/Limited.luau`. Mythisch und Secret siehe Abschnitt 4.

## 8. Level-Skalierung bis 999

Empfohlene Formel (in `Balance.statsAtLevel`):

```
Wert(Level) = Basiswert × (1 + 0,005 × (Level − 1))     für HP, Angriff, Verteidigung
Tempo(Level) = Basis-Tempo                               (skaliert nicht)
```

**Geändert am 07.12.2026 (Fehler-Runde):** `Balance.Level.perLevel` 0,02 → 0,005 (Befund 6 in 13.2). Bei 0,02 wirkte das Level bis ×20,96, die Seltenheit nur bis ×2,18; ein neuer Legendär brauchte beim Normalspieler Level 193, bis er mithielt (jetzt Level 132, Abschnitt 14).

| Level | 1 | 10 | 50 | 100 | 250 | 500 | 999 |
|---|---|---|---|---|---|---|---|
| Faktor (0,005, aktuell) | 1,00 | 1,045 | 1,245 | 1,495 | 2,245 | 3,495 | 5,99 |
| Faktor (0,02, bis 07.12.2026) | 1,00 | 1,18 | 1,98 | 2,98 | 5,98 | 10,98 | 20,96 |

Begründung:
- **Linear und leicht verständlich:** Jedes Level bringt +0,5 % des Startwerts (bis 07.12.2026: +2 %). Die XP-Kurve von Agent 19 sorgt dafür, dass hohe Level teuer werden. Die Werte selbst müssen dafür nicht abflachen.
- **Die Kampfdauer bleibt gleich:** Angriff, Verteidigung und HP wachsen gleich, und die Schadensformel A²/(A+D) ist skalenfrei. Zwei Teams auf Level 500 kämpfen also genauso lange wie zwei auf Level 1.
- **Das Tempo skaliert nicht.** Sonst würde der Angriffstakt bei hohen Leveln unter die Untergrenze von 0,8 s fallen, und die Kreise wären nicht mehr lesbar.
- **Seltenheit gegen Level** (Duell-Gleichwert, `Balance.RarityStrength`): Ein Dino der jeweiligen Seltenheit auf Level 1 ist im Duell etwa so stark wie ein Gewöhnlich-Dino auf diesem Level:

  | Seltenheit | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
  |---|---|---|---|---|---|---|
  | entspricht Gewöhnlich Level (0,005, aktuell) | 31 | 65 | 96 | 137 | 189 | 238 |
  | entspricht Gewöhnlich Level (0,02, bis 07.12.2026) | 9 | 17 | 25 | 35 | 48 | 60 |

  Leveln lohnt sich also, und Seltenheit bleibt auf gleichem Level spürbar.
- **Stärkewert für das Matchmaking (Vorschlag, `Balance.strengthValue`):** 100 × Seltenheits-Gleichwert (1,00 / 1,15 / 1,32 / 1,47 / 1,68 / 1,94 / 2,18) × Level-Faktor × (1 + Variantenbonus) × Hybrid-Faktor (bis 07.12.2026 fest 1,04; seit fast-paced pro Hybrid `Balance.hybridStrengthFactor(id)` = (Kampfwert / Median der Seltenheit)^(1/3), 1,170 bis 1,226, Ersatz 1,2). Die Team-Stärke ist die Summe der 3 Dinos. Der Wert ist proportional zur echten Kampfstärke, 500 gegen 501 bedeutet also wirklich nur 0,2 % Unterschied.
- **Hinweis zur Config:** `Config/Matchmaking.luau` rechnet additiv (Level × 1 + Seltenheitspunkte 10 … 1500). Das passt nicht zu den multiplikativen Werten. Beispiele:
  - Ein Gewöhnlich-Dino auf Level 290 bekommt dort denselben Stärkewert wie ein Legendär-Dino auf Level 1. Im Duell ist er aber etwa viermal so stark (Level-Faktor 6,78 gegen Gleichwert 1,68).
  - Auf hohen Leveln spielt die Seltenheit dort kaum noch eine Rolle.

  Empfehlung an Agent 24: den multiplikativen Vorschlag nutzen oder die Config-Formel darauf umstellen.

## 9. Kampfdauer und Können

Simulation mit Erwartungswerten: 2000 zufällige 3-gegen-3-Kämpfe pro Seltenheit, gleiche Seltenheit und gleiches Level, Kombo-Faktor 0,7, die Hälfte der Blocks gelingt, Super anteilig.

| Seltenheit | Median | 10 %–90 % | Minimum–Maximum |
|---|---|---|---|
| Gewöhnlich | 84 s | 70–102 s | 59–136 s |
| Ungewöhnlich | 80 s | 71–91 s | 62–123 s |
| Selten | 84 s | 72–101 s | 61–143 s |
| Episch | 79 s | 65–95 s | 59–122 s |
| Legendär | 79 s | 67–95 s | 53–124 s |

Fast alle Kämpfe liegen also im Ziel von 1–2 Minuten (`Config.Battle.targetDurationSeconds`). Nur Teams aus drei Tanks gegen drei Tanks dauern etwas über 2 Minuten.

**Können gegen Stärke:** Ein guter Spieler hat einen Kombo-Faktor von 0,95 und blockt jeden Spezial. Ein durchschnittlicher Spieler hat einen Kombo-Faktor von 0,7 und blockt 30 %. Der gute Spieler gewinnt im Modell sicher, auch wenn der Gegner bis zu etwa 10 % stärkere Werte hat. Ab etwa 15 % gewinnt er kaum noch.

Grund: Spezial und Super machen rund die Hälfte des Schadens aus, und Kombo und Blocken wirken direkt darauf. Zufall (Krits, zufällige Kreis-Muster) macht knappe Duelle wie 500 gegen 501 offen. Das entspricht dem Prompt: Ein besserer Spieler schlägt einen leicht stärkeren Gegner.

## 10. Gesetzte offene Werte

| Wert | Standard | Wo |
|---|---|---|
| Referenz-HP Gewöhnlich (ausgewogen) | 1350 | `Balance.ReferenceHp` |
| Seltenheitsfaktor A/V | 1,00 / 1,10 / 1,21 / 1,33 / 1,46 / 1,61 / 1,77 | `Balance.StatMultiplier` |
| HP-Zusatzfaktor | 1,000 bis 1,371 | `Balance.HpRarityFactor` |
| Tempo pro Seltenheitsstufe | +3 | `Balance.SpeedPerRarityStep` |
| Spezial-Grundstärke | 2,2 bis 4,2 | `Balance.Special.basePower` |
| Spezial-Effekt-Kosten | 0 bis 0,6 power | `Balance.Special.typeCost` |
| Angriffstakt-Grenzen | 0,8–3,0 s (Grundtakt 1,8 s aus der Config) | `Balance.Battle` |
| Krit | 5 % Grundchance, ×1,5 | `Balance.Battle` |
| Betäubungs-Immunität | 3 s | `Balance.Battle.stunImmunitySec` |
| Arena-Typen | Land, Wasser, Luft (ein Typ pro Kampf) | `Balance.Battle.arenaTypes` |
| Level-Skalierung | +0,5 % pro Level (bis 07.12.2026: +2 %), Tempo fest | `Balance.Level` |
| Varianten-Bonus auf Werte | Gold 2 % … Rainbow 12 % (oder 0, wenn rein optisch) | `Balance.VariantStatBonus` |
| Hybrid-Kampfwert | Vorlage 1,05 (Mechanik) / 1,10 (StatBonus), darauf HP/A/V × 1,165 (fast-paced 07.12.2026) | `Balance.HybridRatingTarget`, `Balance.HybridStatFactor` |
| Hybrid-Stärkewert | pro Hybrid (Kampfwert / Median)^(1/3) = 1,170–1,226; Ersatz ×1,2 (bis 07.12.2026 fest ×1,04) | `Balance.hybridStrengthFactor`, `Balance.HybridStrengthFactor` |
| Seltenheits-Gleichwert (Stärkewert) | 1,00 / 1,15 / 1,32 / 1,47 / 1,68 / 1,94 / 2,18 | `Balance.RarityStrength` |
| Anzahl Fantasy-Dinos | 0 (entfernt 07.12.2026); Mythisch 6, Secret 3 echte Dinos | `DinoStats.luau` |

## 11. Hinweise für andere Agenten

- **Agent 1 (Config):** Mythisch/Secret kommen aus `dinoIds` über die Seltenheit in `DinoStats` (`fantasyDinoIds` seit Fehler-Runde C entfernt). Hybrid-Seltenheiten stehen hier und nicht in der Config.
- **Agent 15 (Ziehen):** Alle Stufen kommen aus `DinoStats` (Mythisch/Secret sind echte Dinos).
- **Agent 16 (Kampf):** Der Katalog `SpecialTypes.luau` ist die vollständige Liste der Effekte. Jeder `special.type` und jeder `passive.id` ist dort enthalten, auch ihre Parameter. `ArenaBonus` und `Regen` mit `arenas` brauchen einen Arena-Typ pro Kampf (offener Wert: Land, Wasser oder Luft, zufällig).
- **Agent 24 (Matchmaking):** Vorschlag `Balance.strengthValue`. Die additive Config-Formel passt nicht zu den Kampfwerten (siehe Abschnitt 8).
- **Modell-Pakete:** Die Gruppen stehen in Abschnitt 5. Fantasy-Modelle gibt es derzeit keine; Grösse pro Dino über `Config/ModelSizes.luau`.

## 12. Unsicherheiten

- **Die Kampfmodell-Annahmen** (Schadensformel A²/(A+D), Kombo-Faktor im Mittel 0,7, Super anteilig) sind Empfehlungen. Takt, Ladezeiten, Kreise und Block stammen aus der Config von Agent 1. Weicht Agent 16 stark ab, etwa mit einer anderen Schadensformel, stimmen Kampfdauer und Rollen-Gleichgewicht nicht mehr genau. Die Daten bleiben trotzdem in sich konsistent.
- **Die Fakten** wurden bewusst allgemein und vorsichtig formuliert, ohne erfundene Zahlen. Zahlen stehen nur dort, wo sie gut belegt sind (z. B. Megalosaurus 1824, Brontosaurus 2015, Kosmoceratops 15 Hörner, Elasmosaurus über 70 Halswirbel). Wo die Forschung uneins ist, steht das im Text (z. B. Pachycephalosaurus-Kopfstösse, Amargasaurus-Segel, Stygimoloch als Jungtier von Pachycephalosaurus). Dimetrodon steht im Trias-Portal, deshalb erklärt sein Fakt ausdrücklich, dass er kein Dinosaurier war und lange vor den ersten Dinos lebte.
- **Ernährung:** Bei Tapejara, Troodon und Gallimimus ist die Ernährung umstritten. Gewählt wurde die übliche Einordnung (Allesfresser, Fleisch, Allesfresser).
- **Viele legendäre Hybride:** Das ist eine Folge der Hybrid-Liste im Prompt, weil der T. rex sehr oft Elternteil ist. Das Labor wird dadurch zum Weg zu legendären Karten, sobald man einen T. rex hat. Falls das zu stark wirkt, könnte man die Fusionskosten nach Seltenheit staffeln (offen, Agent 18). **Umgesetzt fast-paced 07.12.2026:** Kosten nach Seltenheit des selteneren Elternteils (Abschnitt 15).
- **Varianten-Bonus:** Ob Varianten die Werte verändern, ist im Prompt nicht eindeutig. Der Stärkewert nennt die Variante, das Aussehen ändert sich aber „nur Farbe und Material“. Der Vorschlag ist klein und lässt sich auf 0 setzen.

## 13. Balancing-Review Welle 4 (Agent 36, 07.12.2026)

Grundlage: Werte direkt aus den Luau-Dateien gelesen (`tools/sim/luau_values.py`), Prüfung der Kampfwerte mit
`python -I tools/sim/audit.py`, Fortschritt mit `python -I tools/sim/progression.py` (Ergebnis in Abschnitt 14).
Nichts in Studio getestet. Die Zieh-Chancen bis 1 zu 3 Mrd. sind Designer-Vorgabe und wurden nicht verändert.

### 13.1 Geänderte Werte

| Datei | Wert | vorher | neu | Grund |
|---|---|---|---|---|
| `Data/DinoStats.luau` | Shonisaurus Stun-Dauer | 1,4 s | 1,6 s | Secret-Stufe (1,0 + 0,1 × 6); bisher Wert der alten Stufe |
| `Data/DinoStats.luau` | Brachiosaurus Stun-Dauer | 1,4 s | 1,6 s | wie oben |
| `Data/DinoStats.luau` | Tyrannosaurus rex ArmorPierce | 0,55 | 0,65 | Secret (0,35 + 0,05 × 6) |
| `Data/DinoStats.luau` | Dimetrodon Buff Angriff | 0,29 | 0,35 | Mythisch (0,20 + 0,03 × 5) |
| `Data/DinoStats.luau` | Stegosaurus Blutung | 6 s | 6,5 s | Mythisch (4 + 0,5 × 5) |
| `Data/DinoStats.luau` | Allosaurus ArmorPierce | 0,55 | 0,60 | Mythisch |
| `Data/DinoStats.luau` | Liopleurodon ArmorPierce | 0,50 | 0,55 | Legendär (0,35 + 0,05 × 4) |
| `Data/DinoStats.luau` | Carcharodontosaurus Blutung | 5,5 s | 6 s | Legendär (4 + 0,5 × 4) |
| `Data/DinoStats.luau` | Dreadnoughtus Buff Verteidigung | 0,29 | 0,32 | Legendär (0,20 + 0,03 × 4) |
| `Data/DinoStats.luau` | Herrerasaurus Blutung | 5 s | 5,5 s | Episch (4 + 0,5 × 3) |
| `Data/HybridStats.luau` | Dreadnokylus | Episch, HP 2400, A 111, V 142, T 93, power 2,7, Shield 0,44 | Legendär, HP 2790, A 122, V 156, T 96, power 3,0, Shield 0,47 | Regel „Seltenheit des selteneren Elternteils“: Dreadnoughtus ist seit 07.12.2026 Legendär. Vorher war der Hybrid schwächer als Dreadnoughtus (auch mit +20 % HP unter dessen HP); jetzt liegt er wie die anderen StatBonus-Hybride über beiden Eltern. Umrechnung wie bei den hochgestuften Dinos |

Die übrigen 5 der 15 hochgestuften Dinos haben keine stufenabhängigen Parameter (Giganotosaurus, Mosasaurus, Postosuchus, Torvosaurus: Strike; Spinosaurus: MultiHit mit 2 Treffern, die Trefferzahl skaliert nicht). `power` stimmte bei allen 15 schon. `audit.py` prüft jetzt alle 124 Dinos und 50 Hybride auf power und Parameter: keine Abweichung mehr.

Geprüft und **nicht** geändert:
- **Shonisaurus 4110 HP:** Koloss-Vorlage × Secret ergibt 1722 × 1,77 × 1,371 ≈ 4180 HP. Wenig Angriff (161), viel HP. Kampfwert +0,2 % zum Secret-Median, also gleich stark wie T. rex (−0,2 %), Brachiosaurus (+0,8 %) und Megalodon (−0,4 %).
- **Megalodon Angriff 215:** Damage-Vorlage 116 × 1,77 × 1,05 (Streuung). Im Kampfwert gleich stark wie T. rex. Kein Ausreisser.
- **Rollen-Streuung:** Im Modell von `audit.py` liegen Speed-Dinos bis +8 %, Tanks bis −8 % vom Median ihrer Seltenheit (das Modell von Agent 2 sagt ±3 %; der Unterschied kommt von der Gewichtung des Tempos). Erst nach einem Kampftest in Studio anpassen.

### 13.2 Befunde nach Schwere

**Hoch**

1. **Fossilien-Wirtschaft kippt durch Verkaufen.** 99 % der Fossilien kommen aus dem Verkauf, nicht aus Siegen (Normal-Spieler Tag 30: rund 4'400 pro Tag aus Verkauf, 24 aus Siegen). Ab Glück ca. 200 ist Selten am Deckel (25 %) und jede vierte Karte bringt 10 Fossilien. Kontostand ohne Ausgaben: Normal 115'000 nach 30 Tagen, Hardcore 1,2 Mio. nach 90 Tagen. Folgen: „pro Sieg sehr wenig“ (Prompt) ist wirkungslos; Fusion (250) kostet 3–4 Minuten Ziehen; die Robux-Pakete sind fast nichts wert (Fossilien-Päckchen 1'500 für 49 Robux = etwa 20 Minuten Ziehen eines Normal-Spielers). Ursache in `Economy.sellPrice` (Gewöhnlich 1, Ungewöhnlich 3, Selten 10) und in `Economy.getSellPrice` (mindestens 1 Fossil pro Karte, darum lässt sich Verkaufen nicht per Wert auf 0 setzen). **Vorschlag an den Designer (Entscheid 3/4):** Gewöhnlich bis Selten ohne Fossilien „freigeben“ (Mindestpreis 0 statt 1 in `Economy.getSellPrice`), Episch und seltener behalten kleine Preise. Dann kommen die Fossilien wieder vor allem aus Siegen, Saison-Pass und Robux. Erst danach Pack-Preise und Fusionskosten festlegen. **Umgesetzt 07.12.2026 (13.4):** Mindestpreis 0, Gewöhnlich bis Selten 0. Rest siehe 13.4: Episch-Doppelte bringen jetzt 97 % der Fossilien.
2. **28 von 50 Hybriden sind praktisch unerreichbar und wären ein Verlust.** Sie brauchen einen Mythisch- oder Secret-Elternteil (T. rex allein in 17). Ein Normal-Spieler hat im Median nach 1,1 Jahren den ersten Mythisch und nach 14 Jahren den ersten Secret. Weil Hybride höchstens Legendär sind, ist der Hybrid zudem schwächer als dieser Elternteil (Duell-Kampfwert 0,47–0,53 gegen Secret-Eltern, 0,66–0,70 gegen Mythisch-Eltern, `audit.py`). Niemand fusioniert einen Secret T. rex zu einem schwächeren Rexatops. Erreichbar sind 22 Hybride, ein Normal-Spieler hat alle 22 nach etwa 30 Tagen. **Vorschlag an den Designer:** (a) Hybrid-Seltenheit = seltenerer Elternteil auch bei Mythisch/Secret (Werte hochrechnen wie bei Dreadnokylus); oder (b) bei diesen 28 den Mythisch-/Secret-Elternteil durch einen verwandten, häufigeren Dino ersetzen (z. B. T. rex durch Tarbosaurus oder Daspletosaurus); oder (c) bewusst als Secret-Projekte stehen lassen, dann aber mit Werten über dem Elternteil. **Gelöst fast-paced 07.12.2026 (Abschnitt 15.5):** Variante (a), dazu ×1,165 auf HP/A/V; jeder Hybrid ist ×1,56–1,85 so stark wie sein stärkerer Elternteil, und Mythisch/Secret fallen jetzt nach Stunden statt Jahren.
3. **Lexikon-100 % ist unmöglich.** Das Lexikon zählt 174 Einträge × 7 Varianten = 1218 Plätze. Hybride entstehen immer ohne Variante (`Lab.result.variant = "None"`, Designregel). 300 Plätze bleiben für immer leer, erreichbar sind höchstens 918 (75 %). Ursache in der Server-Logik (`LexiconService/Catalog.luau`, `closeCategory` zählt jede Kategorie × Variantenzahl). Nicht geändert (nicht mein Bereich): Hybride sollten nur einen Platz haben. **Umgesetzt 07.12.2026 (13.4):** Hybride 1 Platz, 918 Plätze, 100 % erreichbar.
4. **Begleiter-Deckel 10 macht die Slot-Gamepässe wertlos.** Der Deckel ist bei allen Spielertypen ab Tag 1 erreicht (2 seltene Begleiter genügen). Ohne Deckel hätten die 3 Gratis-Begleiter am Tag 30 schon 57–131 Glück. Die Gamepässe für 5/10/20 Slots (99–499 Robux) bringen dann kein zusätzliches Glück. Das ist gegenüber zahlenden Spielern nicht fair. **Empfehlung (Designer-Entscheid 2): Deckel 1'000.** Wirkung im Modell: erster Legendär Tag 8 statt Tag 10, Glück Tag 90 +11 % (Abschnitt 14, Sensitivität). Wert nicht geändert, nur der veraltete Kommentar in `Companions.luau`. **Umgesetzt 07.12.2026 (13.4):** Deckel 1'000.
5. **Packs sind fast wertlos.** Ein Kleines Pack (600) bringt so viele Legendär-Chancen wie 14 Sekunden Gratis-Ziehen, ein Mega-Pack (10'000) wie 2 Minuten. Grund: Der Glücksfaktor (×1,5 / ×2,5 / ×4) wirkt über den Exponenten nur ×1,34 / ×1,94 / ×2,71 pro Karte, und das Pack hat 3–10 Karten gegen 1'050 Gratis-Karten pro Stunde. Wegen der Deckel pro Karte (Legendär 2 %) kann ein Pack gegen viel Gratis-Ziehen auch mit grossen Faktoren nicht gewinnen. **Vorschlag an den Designer (Entscheid 4):** Packs auf Mythisch/Secret ausrichten (Faktor ×100 bis ×1'000; ein Mega-Pack mit ×1'000 entspricht bei Glück 1'000 rund 2,4 Stunden Ziehen für Mythisch) und die Preise erst nach Befund 1 festlegen. **Umgesetzt 07.12.2026 (13.4):** Glück ×100 / ×400 / ×1'000. Preise offen. **fast-paced 07.12.2026:** Preise 250 / 1'200 / 5'000; mit den neuen Chancen liegen Pack-Karten meist an den Deckeln (Abschnitt 15.4).

**Mittel**

6. **Neue seltene Dinos fühlen sich schwach an.** Das Level wirkt bis ×20,96, die Seltenheit nur bis ×2,18 (Legendär Level 1 = Gewöhnlich Level 35). Ein Normal-Spieler hat am Tag 30 ein Team auf Level 358. Sein erster Legendär braucht Level 193 (ca. 205 Kämpfe, gut 8 Tage), bis er mithält. Das Matchmaking nach Stärkewert verhindert, dass er dadurch Siege verliert. Der Moment „ich habe einen Legendär gezogen“ verpufft trotzdem im Kampf. Vorschlag: `Balance.Level.perLevel` von 0,02 auf etwa 0,005 (Level 999 = ×6, Legendär Level 1 = Gewöhnlich Level 137). Das ist eine grundlegende Entscheidung, deshalb nicht geändert. **Umgesetzt 07.12.2026 (13.4):** `perLevel` 0,005.
7. **Saison-Pass für Gelegenheitsspieler nicht schaffbar.** Mit 30 Min./Tag erreicht man Stufe 38 von 50. Wer Premium kauft, verpasst Stufe 40–50 (2 Grosse Packs, 5 Tränke, Mega-Pack). Normal ist am Tag 23 von 56 fertig, Hardcore am Tag 8. Vorschlag: `SeasonPass.xpPerTier.growth` 10 → 4 (9'900 Pass-XP, Gelegenheit fertig um Tag 51) oder die Premium-Höhepunkte vor Stufe 38 legen. **Umgesetzt 07.12.2026 (13.4):** growth 4, Gelegenheit fertig am Tag 51.
8. **Boss-Raid schlägt 1v1 bei allen Belohnungen ausser der Serie.** Raid: 10 Fossilien, 150 XP, 100 Pass-XP pro Sieg, zählt für Glück. 1v1: 2 / 120 / 50. Die Serie bringt bei 50 % Siegquote im Mittel nur ×1,035 Glück. Liegt die Raid-Siegquote bei 50 % oder höher, lohnt sich PvP kaum noch. Vorschlag nach dem ersten Studio-Test: Raid-Pass-XP 100 → 60, XP 150 → 120. **Umgesetzt 07.12.2026 (13.4):** Pass-XP 60, XP 120.
9. **Inventar 50 Plätze.** Beim Dauerziehen ist es alle 1,8 Minuten voll. 124 Arten und 50 Hybride passen nie gleichzeitig hinein, auch mit Gamepass nicht (150). Für den Park (Stolz der Sammlung) fehlt Platz. Vorschlag: `Draw.inventory.startSlots` 100, Gamepass +150. **Umgesetzt 07.12.2026 (13.4):** 100 Plätze, Gamepass +150.

**Niedrig / passt**

10. **Glück-Wirtschaft:** Der Deckel von 5'000 erspieltem Glück ist ein echtes Langzeitziel (Hardcore Tag 139, Normal 1,1 Jahre, Gelegenheit 4,6 Jahre). Der 2×-Glück-Pass verkürzt die Zeit bis Legendär um etwa ein Viertel und bis Mythisch um etwa ein Drittel. Er wirkt nur auf die Seltenheit, nie auf Varianten. Kein Pay-to-win-Ausreisser.
11. **Level-Kurve:** Normal Level 100 am Tag 3, Level 500 am Tag 62, Level 999 am Tag 282; Hardcore Level 999 am Tag 94; Gelegenheit rund 3 Jahre. Das passt zu „Langzeitziel für sehr aktive Spieler“.
12. **Varianten:** Den ersten Rainbow hat ein Normal-Spieler im Median am Tag 17, ein Gelegenheitsspieler am Tag 67. Die Varianten-Plätze im Lexikon füllen sich langsam (Normal nach 90 Tagen 457 von 868). Gut als Langzeitjagd.
13. **Mythisch / Secret:** Ohne Käufe hat ein Normal-Spieler den ersten Mythisch im Median nach 1,1 Jahren (45 % nach einem Jahr), den ersten Secret nach 14 Jahren (2,7 % nach einem Jahr). Ein Hardcore-Spieler braucht 132 Tage bzw. 4,7 Jahre. Das entspricht der Designer-Vorgabe „Server-Ereignis“. Die Folgen stehen in Befund 2 (Hybride) und in Abschnitt 13.3 (Langeweile).

### 13.3 Droht nach 2–3 Monaten Langeweile? (für ein mögliches Rebirth-System)

Ja, beim Normal- und Hardcore-Spieler ist die Gefahr gross:
- **Normal (2 h/Tag):** Nach etwa 30 Tagen sind alle Gewöhnlich- bis Episch-Arten und alle 22 erreichbaren Hybride gesammelt, und der Saison-Pass ist fertig (Tag 23). Nach 90 Tagen fehlen nur noch die letzten Legendär-Arten und die 12 Mythisch-/Secret-Arten. Fossilien gibt es im Überfluss und kaum etwas Sinnvolles zu kaufen (Befunde 1 und 5). Die Team-Dinos sind auf Level 600 und brauchen noch 6 Monate bis 999. Glück wächst linear, die Mythisch-Chance steigt jeden Tag nur wenig, ohne sichtbare Etappen.
- **Hardcore (6 h/Tag):** Dasselbe schon nach 2–4 Wochen. Glücks-Deckel am Tag 139, Team auf 999 am Tag 94.
- **Gelegenheit (30 Min./Tag):** Fortschritt bleibt etwa 3–4 Monate sichtbar (erster Legendär Tag 38, Lexikon langsam), danach dasselbe Bild.

Wo ein Rebirth ansetzen könnte (nicht gebaut):
1. **Pro Dino über das Fossilisieren:** Den Schalter gibt es schon (`Leveling.fossilize.resetsLevel`). Mit `true` setzt Fossilisieren den Dino auf Level 1 zurück und gibt +10 % dauerhaft. Für mehrfaches Fossilisieren mit wachsendem Bonus bräuchte `LevelingService` einen Zähler pro Dino.
2. **Konto-Rebirth über das Glück:** Auslöser, wenn der Deckel von 5'000 Glücks-Siegen erreicht ist oder das Team Level 999 hat. Zurückgesetzt werden `profile.battle.luckWins` (und auf Wunsch die Team-Level). Dafür gibt es einen dauerhaften Glücksfaktor. Er passt als weiterer Multiplikator in `Luck.compute`, neben Gamepass, Trank und Event, und erscheint in der Aufschlüsselung (`DrawService.getLuckBreakdown`).
3. **Fossilien als Rebirth-Preis:** Das bindet den Überschuss aus Befund 1.
4. **Bestenliste „Rebirths“** und eine Trophäe pro Stufe (`Data.grantTrophy` gibt es schon).

### 13.4 Fehler-Runde Teil A (07.12.2026)

Umgesetzt nach Auftrag (Befunde 1 und 3 bis 9 aus 13.2, dazu Sicherheit S1, S2, S4, S6). Simulation neu gerechnet
(`python -I tools/sim/progression.py --write-doc`, Abschnitt 14). Nichts in Studio getestet.

| Datei | Wert | vorher | neu | Grund |
|---|---|---|---|---|
| `Data/Balance.luau` | `Level.perLevel` | 0,02 | 0,005 | Befund 6: Level 999 = ×5,99 statt ×20,96; Legendär Level 1 = Gewöhnlich Level 137 statt 35 |
| `Config/Economy.luau` | `sellPrice` Gewöhnlich / Ungewöhnlich / Selten | 1 / 3 / 10 | 0 / 0 / 0 | Befund 1: Verkaufen nur noch "freigeben" (Platz frei, keine Fossilien) |
| `Config/Economy.luau` | `getSellPrice` Mindestpreis | 1 | 0 | Befund 1: sonst lässt sich der Erlös nicht abschalten |
| `Config/Economy.luau` | Pack-Glück Klein / Gross / Mega | ×1,5 / ×2,5 / ×4 | ×100 / ×400 / ×1'000 | Befund 5: Packs zielen auf Mythisch/Secret; der Wert pro Fossil steigt mit der Pack-Grösse (Mythisch-Wert pro 1'000 Fossilien bei Normal Tag 30: 10 / 13 / 13 Min.) |
| `Config/SeasonPass.luau` | `xpPerTier.growth` | 10 | 4 | Befund 7: 9'900 statt 17'250 Pass-XP, Gelegenheit schafft Stufe 50 (Tag 51) |
| `Config/Battle.luau` | `bossRaid.rewards.seasonPassXp` / `xpPerDino` | 100 / 150 | 60 / 120 | Befund 8: Raid nicht mehr klar besser als 1v1 |
| `Config/Companions.luau` | `maxLuckBonus` | 10 | 1'000 | Befund 4: Slot-Gamepässe bringen wieder Glück |
| `Config/Draw.luau` | `inventory.startSlots` / `gamepassExtraSlots` | 50 / 100 | 100 / 150 | Befund 9: Sammlung (174) passt mit Gamepass (250) hinein |
| `LexiconService/Catalog.luau` | Plätze pro Hybrid | 7 | 1 | Befund 3: 918 statt 1218 Plätze, 100 % erreichbar |
| `Config/Battle.luau` | `forfeitGivesFullReward` | true | false | Sicherheit S2: Sieg durch Aufgabe nur mit `forfeitReward` (20 s UND Schaden) belohnt |
| `Config/Battle.luau` | `forfeitReward`, `afk`, `dailyLimits` | – | 20 s / 1 Schaden; AFK < 1 Eingabe ab 20 s; 5 pro Gegner, 80 Bot, 30 Raid pro Tag | Sicherheit S2/S4 (neu) |
| `Config/Battle.luau` | `friendInvite.repeatBlockSeconds` | Konstante 30 im Dienst | 30 in der Config | Sicherheit S6 |
| `Config/Monetization.luau` | `ownershipCheck.purchaseVerifyDelays` | – | 3, 15, 60, 180 s | Sicherheit S1 (neu) |
| Client-UI (`DrawUIController/Settings`, `BattleUIController/Settings`, `LobbyController`, `Config/Tutorial.luau`) | DisplayOrder der ScreenGuis | Zieh-UI 20/40/50/60/65, Kampf 20/30/45, Lobby-Hinweis 60, Tutorial-Kampftipp 35 | Zieh-UI 20/22/24/26/28, Kampf 30/32/35, Lobby-Hinweis 12, Tutorial-Kampftipp 34 | Regel Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39 (vorher lagen Zieh-Show, Ansagen und Hinweise über dem Kampf) |

Ergebnisse der neuen Simulation (Abschnitt 14):

- **Level 999:** Normal Tag 282, Hardcore Tag 94 (≥ 60 Tage), Gelegenheit ≈ 3,1 Jahre. Unverändert, denn
  `perLevel` ändert nur die Stärke, nicht die XP-Kurve.
- **Erster Mythisch (Median):** Normal ≈ 1 Jahr (≥ 2 Monate), Hardcore Tag 123, Gelegenheit ≈ 4,1 Jahre.
  **Erster Secret:** Normal ≈ 12,7 Jahre, Hardcore ≈ 4,1 Jahre. Die Simulation kauft keine Packs; ein Mega-Pack
  ist bei Normal Tag 30 rund 2,2 Std. Gratis-Ziehen für Mythisch wert.
- **Fossilien Tag 30:** Gelegenheit 0, Normal 10'673, Hardcore 79'990 (vorher Normal rund 115'000).
- **Tagesgrenzen:** Hardcore spielt im Modell 72 Kämpfe pro Tag, unter der Bot-Grenze von 80. Die Simulation
  rechnet keine Raids und keine Aufgaben, die neuen Regeln ändern ihre Zahlen also nicht.

Neue Befunde (offen, Designer-Entscheid):

- **Episch-Doppelte tragen jetzt die Wirtschaft.** Die Simulation verkauft Episch-Doppelte (40 Fossilien). Sie
  bringen 97 % der Fossilien (Normal Tag 30: 765 pro Tag aus Verkauf, 24 aus Siegen). Behält der Spieler sie,
  hat er am Tag 30 null Fossilien (Sensitivität). Vorschlag: `sellPrice.Epic` auf etwa 10 senken oder bewusst so
  lassen. Erst danach Pack-Preise und Fusionskosten festlegen.
- **Pack-Preise passen nicht mehr zu den Einnahmen.** Ein Mega-Pack (10'000) kostet einen Normal-Spieler
  25,4 Std. Fossilien-Verdienst und ist 2,2 Std. Gratis-Ziehen (Mythisch) wert. Preise etwa durch 5 bis 10
  teilen, nachdem der Episch-Preis feststeht.
- **Fusion kommt später.** Gelegenheitsspieler haben bis Tag 30 keine 250 Fossilien und fusionieren erst danach.

## 14. Fortschritts-Simulation

Erzeugt mit `python -I tools/sim/progression.py --write-doc` (Agent 36). Das Skript liest alle Werte aus den Luau-Dateien. Nach einer Wertänderung neu laufen lassen, dann wird der Teil zwischen den Markern ersetzt. Weitere Varianten: `--companion-cap 1000`, `--draw-share 0.7`, `--win-rate 0.6`.

<!-- SIM:START (automatisch erzeugt von tools/sim/progression.py, nicht von Hand ändern) -->

### Annahmen der Simulation

- Spielertypen: Kurz (30 Min./Tag, Roblox-typisch), Normal (2 Std./Tag), Hardcore (6 Std./Tag). Haupttyp ist Kurz. Eine Sitzung pro Tag; davon 50 % am Portal, der Rest 1v1-Kämpfe (gleichmässig gemischt). Die ersten 3 Tage in 1-Minuten-Schritten, danach 5-Minuten-Schritte.
- Ziehen ohne Gamepässe: alle 3 s eine Karte (Fast Open 1 s), Inventar 100 Plätze, davon 15 dauerhaft belegt. Alle 4,2 Min. ist das Inventar voll, Verkaufen kostet 15 s. Ergibt 1'133 Karten pro Stunde am Portal.
- Kampf: 150 s pro 1v1 samt Suche, Siegquote 50 % (faires Matchmaking). Glück = Basis + Glücks-Siege × 250 (Deckel `Luck.capFor(0)` = 1'500) + Begleiter (beste 3, Deckel 1'000); Serie als Erwartungswert über die Serienlänge. Glück wächst im Modell als Erwartungswert schon während des ersten Kampfes (etwas optimistisch für die ersten 2–3 Minuten).
- Spielzeit-Belohnungen (`Config/PlaytimeRewards.luau`), jeden Tag sofort abgeholt: 3 Min. Seltener Dino, 5 Min. Glückstrank (30 Min.), 10 Min. Epischer Dino, 15 Min. 100 Fossilien, 20 Min. 2× Glück gratis (15 Min.), 25 Min. 300 Fossilien, 30 Min. Legendärer Dino. Trank und Zeit-Boost laufen ab dem Abholen in Echtzeit; was nach dem Sitzungsende übrig ist, verfällt. Geschenkte Dinos zählen für Lexikon, Begleiter und Hybride, nicht für „erste Karte gezogen“.
- Verkauft werden Doppelte bis Episch (Gewöhnlich, Ungewöhnlich, Selten ohne Erlös, nur Platz frei), seltener wird behalten. Fusion, sobald beide Eltern da sind und die Fossilien reichen (Kosten nach Seltenheit des selteneren Elternteils, Gewöhnlich … Secret: 25 / 50 / 100 / 200 / 400 / 1'000 / 2'500; billigste zuerst). Keine Packs gekauft; „Pack leistbar ab“ = Einnahmen seit Spielbeginn decken den Preis (wer dafür spart). Gratis-Spur des Saison-Passes eingerechnet (Fossilien, Trank).
- Deterministisch, ohne Würfeln: Erwartungswerte (Poisson). „Erste Karte“ = Median, also der Zeitpunkt, an dem die Hälfte der Spieler dieses Typs mindestens eine gezogen hat. Zeiten = reine Spielzeit, Kalendertag in Klammern. Tage über 1 Jahr sind hochgerechnet.
- Glück (mega fast-paced 08.12.2026): erspielt = Glücks-Siege × 250 + Züge × 10 (Deckel `Luck.capFor(r)` = 1'500 × min(1,2^r, 5)), Rebirth-Faktor F = 1,25^r nur im Produkt.
- Etappen (`Config/Worlds.luau`, 12 = 4 Welten × I/II/III): nacheinander über das Welten-Glück ((Basis + erspielt + Begleiter) × F; ohne Serie, Trank und Gamepass). Schwelle = Anteil × Deckel × F der Stufe, ohne Rebirth: Trias I 0, Trias II 90, Trias III 180, Jura I 300, Jura II 420, Jura III 540, Kreide I 680, Kreide II 830, Kreide III 980, Eiszeit I 1'100, Eiszeit II 1'300, Eiszeit III 1'400. Gezogen wird in der offenen Etappe mit den meisten neuen Arten pro Zug, Geschenke kommen aus offenen Etappen. Alle Tabellen ausser „Rebirth und Etappen“ rechnen OHNE Rebirth (Spieler, der nie rebirthet).

### Ziel-Kurve (Designer-Vorgabe fast-paced, ohne Käufe)

| Ziel | Vorgabe (Kurz) | Kurz | Normal | Hardcore |
|---|---|---|---|---|
| Episch gezogen | 2–3 Min. | 1 Min. (Tag 1) | 1 Min. (Tag 1) | 1 Min. (Tag 1) |
| Legendär gezogen | 10–15 Min. | 10 Min. (Tag 1) | 10 Min. (Tag 1) | 10 Min. (Tag 1) |
| Mythisch gezogen | in Reichweite nach 1 Std. | 57 Min. (Tag 2) | 1,3 Std. (Tag 1) | 1,3 Std. (Tag 1) |
| Secret gezogen | 5–10 Std. mit Rebirth (unten); hier ohne | 34,6 Std. (Tag 70) | 57,3 Std. (Tag 29) | 73,3 Std. (Tag 13) |
| Rainbow gezogen | 5–10 Std. | 7,3 Std. (Tag 15) | 7,3 Std. (Tag 4) | 7,3 Std. (Tag 2) |
| Level 10 | – | 6 Min. (Tag 1) | 6 Min. (Tag 1) | 6 Min. (Tag 1) |
| Level 100 | ca. 1 Woche | 3,6 Std. (Tag 8) | 3,5 Std. (Tag 2) | 3,5 Std. (Tag 1) |
| Level 999 | bleibt Langzeitziel | nie | 567 Std. (Tag 284) | 567 Std. (Tag 95) |
| Glück-Deckel 1'500 | vor dem 1. Rebirth | 13 Min. (Tag 1) | 13 Min. (Tag 1) | 13 Min. (Tag 1) |
| erster Hybrid | 1.–2. Sitzung | 6 Min. (Tag 1) | 6 Min. (Tag 1) | 6 Min. (Tag 1) |
| Jura I offen (300 Glück) | ca. 2–3 Min. | 3 Min. (Tag 1) | 3 Min. (Tag 1) | 3 Min. (Tag 1) |
| Kreide I offen (680 Glück) | ca. 5–7 Min. | 6 Min. (Tag 1) | 6 Min. (Tag 1) | 6 Min. (Tag 1) |
| Eiszeit I offen (1'100 Glück) | ca. 9–11 Min. | 9 Min. (Tag 1) | 9 Min. (Tag 1) | 9 Min. (Tag 1) |
| Eiszeit III offen (1'400 Glück) | Min. 11–13 | 12 Min. (Tag 1) | 12 Min. (Tag 1) | 12 Min. (Tag 1) |
| Kleines Pack (250) leistbar | nach 1–2 Sitzungen | 16 Min. (Tag 1) | 16 Min. (Tag 1) | 16 Min. (Tag 1) |
| Grosses Pack (1'200) leistbar | – | 49 Min. (Tag 2) | 54 Min. (Tag 1) | 54 Min. (Tag 1) |
| Mega-Pack (5'000) leistbar | ca. 1 Woche | 2,4 Std. (Tag 5) | 3,2 Std. (Tag 2) | 3,5 Std. (Tag 1) |
| erster Rebirth (Rebirth-Lauf) | höchstens 15 Min. | 15 Min. (Tag 1) | 15 Min. (Tag 1) | 15 Min. (Tag 1) |

Level-Ups im ersten Kampf: ein Sieg (120 XP) bringt einen neuen Dino von Level 1 auf Level 12, eine Niederlage (40 XP) auf Level 5.

Erster Hybrid je Stufe (Seltenheit des selteneren Elternteils = Seltenheit des Hybrids, mit Fusionskosten):

| Spielertyp | Gewöhnlich (25) | Selten (100) | Episch (200) | Legendär (400) | Mythisch (1'000) | Secret (2'500) |
|---|---|---|---|---|---|---|
| Kurz | 9 Min. (Tag 1) | 6 Min. (Tag 1) | 19 Min. (Tag 1) | 2,8 Std. (Tag 6) | 1,7 Std. (Tag 4) | 32 Std. (Tag 64) |
| Normal | 9 Min. (Tag 1) | 6 Min. (Tag 1) | 19 Min. (Tag 1) | 2,7 Std. (Tag 2) | 2,4 Std. (Tag 2) | 38,5 Std. (Tag 20) |
| Hardcore | 9 Min. (Tag 1) | 6 Min. (Tag 1) | 19 Min. (Tag 1) | 2,8 Std. (Tag 1) | 2,7 Std. (Tag 1) | 63,8 Std. (Tag 11) |

### Zeit bis zur ersten gezogenen Karte jeder Seltenheit (Median)

Spielzeit, Kalendertag in Klammern.

| Spielertyp | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|
| Kurz | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 57 Min. (Tag 2) | 34,6 Std. (Tag 70) |
| Kurz + 2× Glück | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 42 Min. (Tag 2) | 23,5 Std. (Tag 47) |
| Normal | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,3 Std. (Tag 1) | 57,3 Std. (Tag 29) |
| Normal + 2× Glück | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 44 Min. (Tag 1) | 34,3 Std. (Tag 18) |
| Hardcore | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,3 Std. (Tag 1) | 73,3 Std. (Tag 13) |
| Hardcore + 2× Glück | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 44 Min. (Tag 1) | 39,5 Std. (Tag 7) |

Zusätzlich geschenkt pro Tag (Spielzeit-Belohnungen, ab 30 Min.): Selten 1, Episch 1, Legendär 1.

Anteil der Spieler mit mindestens einer gezogenen Karte dieser Seltenheit:

| Spielertyp | Mythisch nach 7 / 30 / 90 Tagen | Secret nach 30 / 90 / 365 Tagen |
|---|---|---|
| Kurz | 95 % / 100 % / 100 % | 25 % / 60 % / 99 % |
| Kurz + 2× Glück | 99 % / 100 % / 100 % | 35 % / 76 % / 100 % |
| Normal | 100 % / 100 % / 100 % | 52 % / 91 % / 100 % |
| Normal + 2× Glück | 100 % / 100 % / 100 % | 72 % / 98 % / 100 % |
| Hardcore | 100 % / 100 % / 100 % | 84 % / 100 % / 100 % |
| Hardcore + 2× Glück | 100 % / 100 % / 100 % | 97 % / 100 % / 100 % |

Varianten (feste Chancen, Glück wirkt nicht): erste Karte mit Variante (Median, ohne Käufe; der Glück-Pass ändert nichts).

| Spielertyp | Gold (1 zu 10) | Diamond (1 zu 30) | Shadow (1 zu 100) | Neon (1 zu 400) | Galaxy (1 zu 1'500) | Rainbow (1 zu 6'000) |
|---|---|---|---|---|---|---|
| Kurz | < 1 Min. (Tag 1) | 2 Min. (Tag 1) | 7 Min. (Tag 1) | 29 Min. (Tag 1) | 1,8 Std. (Tag 4) | 7,3 Std. (Tag 15) |
| Normal | < 1 Min. (Tag 1) | 2 Min. (Tag 1) | 7 Min. (Tag 1) | 29 Min. (Tag 1) | 1,8 Std. (Tag 1) | 7,3 Std. (Tag 4) |
| Hardcore | < 1 Min. (Tag 1) | 2 Min. (Tag 1) | 7 Min. (Tag 1) | 29 Min. (Tag 1) | 1,8 Std. (Tag 1) | 7,3 Std. (Tag 2) |

### Sammelfortschritt im Lexikon

Arten = verschiedene Tiere (von 124), Plätze = Tier × Variante (von 868), Hybride (von 50). „Anzeige“ = Prozent, die das Lexikon zeigt (von 918 Plätzen; Hybride haben nur den Platz None).

| Spielertyp | Tag | Arten | davon Gew./Ung./Selt./Ep./Leg./Myth./Secret | Plätze | Hybride | Anzeige |
|---|---|---|---|---|---|---|
| Kurz | 1 | 95 | 33/27/23/8,4/2,6/0,3/0 | 129 | 6,2 | 14,7 % |
| Kurz | 7 | 113 | 35/29/25/13/8,7/2,5/0,1 | 266 | 19,7 | 31,1 % |
| Kurz | 30 | 119 | 35/29/25/13/10/6,7/0,3 | 397 | 27,1 | 46,1 % |
| Kurz | 90 | 121 | 35/29/25/13/10/8/0,8 | 485 | 30,6 | 56,1 % |
| Normal | 1 | 109 | 35/29/25/13/5,9/0,9/0 | 217 | 15,8 | 25,4 % |
| Normal | 7 | 117 | 35/29/25/13/10/5/0,2 | 384 | 25,6 | 44,7 % |
| Normal | 30 | 121 | 35/29/25/13/10/7,9/0,7 | 505 | 30 | 58,3 % |
| Normal | 90 | 122 | 35/29/25/13/10/8/1,8 | 579 | 31,7 | 66,5 % |
| Hardcore | 1 | 113 | 35/29/25/13/9,2/2/0 | 309 | 21,8 | 36,1 % |
| Hardcore | 7 | 120 | 35/29/25/13/10/7,3/0,4 | 474 | 28,2 | 54,7 % |
| Hardcore | 30 | 121 | 35/29/25/13/10/8/1,5 | 584 | 31,2 | 67 % |
| Hardcore | 90 | 123 | 35/29/25/13/10/8/3,1 | 657 | 33,5 | 75,3 % |

Zum Vergleich die Pool-Grössen: Gewöhnlich 35, Ungewöhnlich 29, Selten 25, Episch 13, Legendär 10, Mythisch 8, Secret 4.

### Level-Verlauf der Team-Dinos

Ein Team aus 3 Dinos, das immer kämpft (je Kampf Ø 80 XP pro Dino). XP-Kurve 10 + 0,12 × n^1,34 pro Level: Level 1→2 10 XP, 10→11 12, 100→101 67, 500→501 506, 998→999 1263. Gesamt-XP bis Level 100: 3'365, bis 999: 544'597. Der Glück-Pass ändert hier nichts.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Tag 180 | Tag 365 | L10 ab | L50 ab | L100 ab | L250 ab | L500 ab | L999 ab |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Kurz | 33 | 99 | 201 | 330 | 448 | 611 | Tag 1 | Tag 2 | Tag 8 | Tag 49 | Tag 231 | ≈ 3,1 Jahre |
| Normal | 74 | 194 | 375 | 607 | 820 | 999 | Tag 1 | Tag 1 | Tag 2 | Tag 13 | Tag 58 | Tag 284 |
| Hardcore | 130 | 320 | 607 | 977 | 999 | 999 | Tag 1 | Tag 1 | Tag 1 | Tag 5 | Tag 20 | Tag 95 |

Kampfwert-Faktor durch das Level: 1 + 0,005 × (Level − 1). Ein neu gezogener Dino startet auf Level 1. So viele Level braucht er, bis er so stark ist wie der alte Gewöhnlich-Dino des Teams:

| Spielertyp (ohne Käufe) | Team-Level Tag 30 | neu Episch braucht | neu Legendär braucht | Kämpfe dafür (Legendär) |
|---|---|---|---|---|
| Kurz | 201 | Level 73 | Level 39 | 8 |
| Normal | 375 | Level 191 | Level 143 | 87 |
| Hardcore | 607 | Level 348 | Level 280 | 373 |

### Kontostand (Fossilien)

Stand nach Fusionen, ohne Pack-Käufe. Einnahmen pro Tag am Tag 1 und am Tag 30: Siege / Verkauf / Spielzeit-Belohnungen / Saison-Pass.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Einnahmen Tag 1 | Einnahmen/Tag (Tag 30) | Anteil Verkauf (Tag 30) |
|---|---|---|---|---|---|---|---|
| Kurz | 0 | 2'797 | 24'881 | 90'623 | 6 / 343 / 400 / 0 | 6 / 756 / 400 / 0 | 65 % |
| Kurz + 2× Glück | 0 | 2'135 | 23'421 | 89'836 | 6 / 343 / 400 / 0 | 6 / 756 / 400 / 0 | 65 % |
| Normal | 25 | 15'699 | 90'170 | 294'427 | 24 / 2'361 / 400 / 25 | 24 / 3'024 / 400 / 0 | 88 % |
| Normal + 2× Glück | 25 | 14'163 | 88'706 | 291'979 | 24 / 2'361 / 400 / 25 | 24 / 3'024 / 400 / 0 | 88 % |
| Hardcore | 4'087 | 55'795 | 270'925 | 838'516 | 72 / 8'393 / 400 / 105 | 72 / 9'072 / 400 / 0 | 95 % |
| Hardcore + 2× Glück | 3'180 | 53'550 | 268'261 | 833'379 | 72 / 8'393 / 400 / 105 | 72 / 9'072 / 400 / 0 | 95 % |

### Glück

Gesamtglück ohne Serie, Trank und Zeit-Boost (Basis + Siege + Begleiter, × Gamepass) und Zeitpunkt, an dem der Deckel für erspieltes Glück erreicht ist.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Tag 365 | Begleiter Tag 30 (ungedeckelt) | Glücks-Deckel ab |
|---|---|---|---|---|---|---|---|
| Kurz | 1'649 | 1'899 | 2'052 | 2'269 | 2'501 | 550,8 (550,8) | 13 Min. (Tag 1) |
| Kurz + 2× Glück | 3'333 | 3'912 | 4'204 | 4'840 | 5'002 | 601,2 (601,2) | 13 Min. (Tag 1) |
| Normal | 1'729 | 2'004 | 2'202 | 2'501 | 2'501 | 701 (701) | 13 Min. (Tag 1) |
| Normal + 2× Glück | 3'590 | 4'092 | 4'751 | 5'002 | 5'002 | 874,5 (874,5) | 13 Min. (Tag 1) |
| Hardcore | 1'859 | 2'084 | 2'501 | 2'501 | 2'501 | 1'000 (1'034) | 13 Min. (Tag 1) |
| Hardcore + 2× Glück | 3'915 | 4'412 | 5'002 | 5'002 | 5'002 | 1'000 (1'340) | 13 Min. (Tag 1) |

### Rebirth und Etappen (mega fast-paced)

Rebirth-Läufe: Der Spieler macht den Rebirth, sobald die Bedingungs-Etappe offen, der Glück-Deckel der Stufe erreicht und der Preis bezahlbar ist (ein Druck). Danach sind alle Dinos, Level, erspieltes Glück und Etappen weg; das Lexikon bleibt, Gratis-Dinos der Spielzeit kommen einmal zurück. Vor dem Rebirth spart er: Fusionen nur aus Fossilien über dem nächsten Preis. Ohne Käufe. Spielzeit insgesamt seit Spielbeginn, Kalendertag in Klammern.

| Rebirths r | Faktor F | Glück-Deckel | Siege bis Deckel (nur Siege) | Züge bis Deckel (nur Züge) | Schwelle Eiszeit III | Preis (Fossilien) |
|---|---|---|---|---|---|---|
| 0 | ×1 | 1'500 | 6 | 150 | 1'400 | 150 |
| 1 | ×1,25 | 1'800 | 8 | 180 | 2'100 | 210 |
| 2 | ×1,56 | 2'160 | 9 | 216 | 3'200 | 280 |
| 3 | ×1,95 | 2'592 | 11 | 260 | 4'800 | 360 |
| 4 | ×2,44 | 3'110 | 13 | 311 | 7'200 | 450 |
| 5 | ×3,05 | 3'732 | 15 | 374 | 11'000 | 550 |
| 6 | ×3,81 | 4'479 | 18 | 448 | 16'000 | 670 |
| 8 | ×5,96 | 6'450 | 26 | 645 | 37'000 | 940 |
| 10 | ×9,31 | 7'500 | 30 | 750 | 66'000 | 1'300 |
| 15 | ×28,42 | 7'500 | 30 | 750 | 200'000 | 2'620 |
| 20 | ×86,74 | 7'500 | 30 | 750 | 620'000 | 4'890 |

Rebirth 1–10 je Spielertyp: Spielzeit insgesamt bis zum Rebirth / Dauer des Durchgangs / Fossilien direkt vor dem Bezahlen.

| Rebirth | Kurz | Normal | Hardcore |
|---|---|---|---|
| 1 | 15 Min. / 15 Min. / 150 | 15 Min. / 15 Min. / 150 | 15 Min. / 15 Min. / 150 |
| 2 | 31 Min. / 16 Min. / 210 | 31 Min. / 16 Min. / 210 | 31 Min. / 16 Min. / 210 |
| 3 | 50 Min. / 19 Min. / 280 | 56 Min. / 25 Min. / 280 | 56 Min. / 25 Min. / 280 |
| 4 | 1,2 Std. / 22 Min. / 360 | 1,4 Std. / 28 Min. / 360 | 1,4 Std. / 28 Min. / 360 |
| 5 | 1,6 Std. / 27 Min. / 450 | 1,9 Std. / 32 Min. / 450 | 1,9 Std. / 32 Min. / 450 |
| 6 | 2,2 Std. / 32 Min. / 550 | 2,5 Std. / 32 Min. / 550 | 2,5 Std. / 36 Min. / 550 |
| 7 | 2,8 Std. / 38 Min. / 670 | 3,1 Std. / 38 Min. / 670 | 3,2 Std. / 41 Min. / 670 |
| 8 | 3,6 Std. / 45 Min. / 800 | 3,9 Std. / 45 Min. / 800 | 4 Std. / 45 Min. / 800 |
| 9 | 4,5 Std. / 54 Min. / 940 | 4,8 Std. / 54 Min. / 940 | 4,9 Std. / 54 Min. / 940 |
| 10 | 5,5 Std. / 1 Std. / 1'110 | 5,8 Std. / 1 Std. / 1'110 | 5,9 Std. / 1,1 Std. / 1'110 |

Rebirths bis Kalendertag 1 / 7 / 30 / 90: Kurz 1 / 7 / 17 / 27, Normal 5 / 16 / 27 / 37, Hardcore 10 / 24 / 36 / 47.

Etappen-Öffnung je Durchgang (Minuten Spielzeit ab Durchgangsbeginn; „–“ = im Durchgang nicht geöffnet):

| Spielertyp | Durchgang | Trias II | Trias III | Jura I | Jura II | Jura III | Kreide I | Kreide II | Kreide III | Eiszeit I | Eiszeit II | Eiszeit III |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Kurz | 1 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 11 | 12 |
| Kurz | 2 | 1 | 2 | 3 | 4 | 5 | 7 | 8 | 10 | 11 | 13 | 14 |
| Kurz | 3 | 1 | 2 | 4 | 5 | 6 | 8 | 10 | 11 | 14 | 15 | 17 |
| Kurz | 5 | 2 | 3 | 5 | 7 | 9 | 11 | 14 | 16 | 19 | 21 | 24 |
| Kurz | 10 | 3 | 7 | 12 | 17 | 21 | 26 | 32 | 38 | 44 | 51 | 56 |
| Normal | 1 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 11 | 12 |
| Normal | 2 | 1 | 2 | 3 | 4 | 5 | 7 | 8 | 10 | 11 | 13 | 14 |
| Normal | 3 | 1 | 2 | 4 | 5 | 6 | 8 | 10 | 12 | 14 | 15 | 17 |
| Normal | 5 | 2 | 3 | 5 | 7 | 9 | 12 | 14 | 17 | 20 | 22 | 24 |
| Normal | 10 | 4 | 7 | 12 | 17 | 21 | 27 | 33 | 38 | 44 | 51 | 56 |
| Hardcore | 1 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 11 | 12 |
| Hardcore | 2 | 1 | 2 | 3 | 4 | 5 | 7 | 8 | 10 | 11 | 13 | 14 |
| Hardcore | 3 | 1 | 2 | 4 | 5 | 6 | 8 | 10 | 12 | 14 | 15 | 17 |
| Hardcore | 5 | 2 | 3 | 5 | 7 | 9 | 12 | 14 | 17 | 20 | 22 | 24 |
| Hardcore | 10 | 4 | 7 | 12 | 17 | 22 | 27 | 33 | 38 | 44 | 51 | 56 |

Erste gezogene Karte im Durchgang (Median, Spielzeit ab Durchgangsbeginn; „–“ = im Durchgang nicht erreicht). Rechts: erstes Mal überhaupt mit Rebirth-Lauf (Spielzeit seit Spielbeginn) gegen den Lauf ohne Rebirth.

| Spielertyp | Durchgang | Legendär | Mythisch | Secret | Durchgang dauert |
|---|---|---|---|---|---|
| Kurz | 1 | 10 Min. | – | – | 15 Min. |
| Kurz | 2 | 10 Min. | – | – | 16 Min. |
| Kurz | 3 | 10 Min. | – | – | 19 Min. |
| Kurz | 5 | 10 Min. | 22 Min. | – | 27 Min. |
| Normal | 1 | 10 Min. | – | – | 15 Min. |
| Normal | 2 | 10 Min. | – | – | 16 Min. |
| Normal | 3 | 10 Min. | – | – | 25 Min. |
| Normal | 5 | 10 Min. | – | – | 32 Min. |
| Hardcore | 1 | 10 Min. | – | – | 15 Min. |
| Hardcore | 2 | 10 Min. | – | – | 16 Min. |
| Hardcore | 3 | 10 Min. | – | – | 25 Min. |
| Hardcore | 5 | 10 Min. | – | – | 32 Min. |

| Spielertyp | erstes Legendär | erstes Mythisch | erstes Secret | erster Hybrid | erstes Secret ohne Rebirth |
|---|---|---|---|---|---|
| Kurz | 10 Min. (Tag 1) | 60 Min. (Tag 2) | 7,8 Std. (Tag 16) | 15 Min. (Tag 1) | 34,6 Std. (Tag 70) |
| Normal | 10 Min. (Tag 1) | 1,3 Std. (Tag 1) | 8,9 Std. (Tag 5) | 15 Min. (Tag 1) | 57,3 Std. (Tag 29) |
| Hardcore | 10 Min. (Tag 1) | 1,3 Std. (Tag 1) | 9,3 Std. (Tag 2) | 15 Min. (Tag 1) | 73,3 Std. (Tag 13) |

Was hat man nach 15 Min. / 1 Std. / 3 Std. / 10 Std. Spielzeit (Rebirth-Lauf)? Legendär/Mythisch/Secret = erwartete Anzahl gezogen (+ geschenkt), „P(≥1)“ = Chance, mindestens eine zu besitzen. Arten = Lexikon-Einträge (alle Durchgänge).

| Spielertyp | Spielzeit | Rebirths | offene Etappe | Glück | Legendär | Mythisch P(≥1) | Secret P(≥1) | Hybride | Fossilien | Arten |
|---|---|---|---|---|---|---|---|---|---|---|
| Kurz | 15 Min. (Tag 1) | 1 | Trias I | 25 | 1 | 8,2 % | 0,17 % | 1,7 | 0 | 73 |
| Kurz | 1 Std. (Tag 2) | 3 | Kreide I | 2'542 | 4 (+3) | 51 % | 1,4 % | 6,8 | 385 | 104 |
| Kurz | 3 Std. (Tag 6) | 7 | Jura I | 7'061 | 11,9 (+11) | 100 % | 12 % | 23,3 | 530 | 114 |
| Kurz | 10 Std. (Tag 20) | 14 | Jura II | 52'575 | 39,7 (+39) | 100 % | 63 % | 65,6 | 783 | 121 |
| Normal | 15 Min. (Tag 1) | 1 | Trias I | 25 | 1 | 8,2 % | 0,17 % | 1,7 | 0 | 73 |
| Normal | 1 Std. (Tag 1) | 3 | Jura I | 1'016 | 4 (+2) | 42 % | 1,1 % | 5,1 | 45 | 104 |
| Normal | 3 Std. (Tag 2) | 6 | Eiszeit II | 15'430 | 11,9 (+3) | 98 % | 7,5 % | 10 | 577 | 112 |
| Normal | 10 Std. (Tag 5) | 13 | Eiszeit I | 119'119 | 39,7 (+10) | 100 % | 56 % | 24,9 | 1'043 | 120 |
| Hardcore | 15 Min. (Tag 1) | 1 | Trias I | 25 | 1 | 8,2 % | 0,17 % | 1,7 | 0 | 73 |
| Hardcore | 1 Std. (Tag 1) | 3 | Jura I | 1'016 | 4 (+2) | 42 % | 1,1 % | 5,1 | 45 | 104 |
| Hardcore | 3 Std. (Tag 1) | 6 | Eiszeit I | 13'408 | 11,9 (+2) | 94 % | 5,3 % | 6,1 | 472 | 111 |
| Hardcore | 10 Std. (Tag 2) | 13 | Jura III | 57'514 | 39,7 (+4) | 100 % | 54 % | 18,4 | 476 | 120 |

Etappen-Aufteilung (Prüfung gegen den Kampfwert aus `tools/sim/audit.py`, Level 1, ohne Etappen-Bonus; je Seltenheit schwächste Arten in I, stärkste in III; fehlende Seltenheiten geliehen von der nächstliegenden Etappe):

| Etappe | Heim-Arten | geliehen | Seltenheiten | Kampfwert Heim-Arten | Etappen-Bonus |
|---|---|---|---|---|---|
| Trias I | 9 | 0 | 7 von 7 | 1'079–11'959 | ×1 |
| Trias II | 3 | 6 | 7 von 7 | 1'156–1'864 | ×1,1 |
| Trias III | 3 | 4 | 7 von 7 | 1'247–2'803 | ×1,25 |
| Jura I | 13 | 0 | 7 von 7 | 1'065–12'035 | ×1 |
| Jura II | 8 | 7 | 7 von 7 | 1'218–2'761 | ×1,1 |
| Jura III | 10 | 1 | 7 von 7 | 1'249–8'668 | ×1,25 |
| Kreide I | 21 | 0 | 7 von 7 | 1'065–11'916 | ×1 |
| Kreide II | 17 | 1 | 7 von 7 | 1'110–8'716 | ×1,1 |
| Kreide III | 17 | 1 | 7 von 7 | 1'180–8'810 | ×1,25 |
| Eiszeit I | 11 | 0 | 7 von 7 | 1'093–11'895 | ×1 |
| Eiszeit II | 6 | 3 | 7 von 7 | 1'240–5'555 | ×1,1 |
| Eiszeit III | 6 | 1 | 7 von 7 | 1'244–8'821 | ×1,25 |

Aufteilung stimmt mit der Regel überein (keine Abweichung).

### Wert der Packs

Wert = so lange müsste man gratis ziehen, um gleich viele Mythisch- bzw. Secret-Karten zu erwarten wie aus dem Pack (die Pack-Karten haben dieselben Deckel je Seltenheit). Fossilien verdienen: Spielzeit des Haupttyps am Tag 30 (2'324 Fossilien pro Stunde, gemischt).

| Pack | Preis | Karten | Glück × | Fossilien verdienen (Kurz) | Wert Mythisch (neu, Glück 1) | Wert Mythisch (Kurz Tag 7) | Wert Mythisch (Glück-Deckel) | Wert Secret (neu, Glück 1) | Wert Secret (Kurz Tag 7) | Wert Secret (Glück-Deckel) |
|---|---|---|---|---|---|---|---|---|---|---|
| Kleines Pack | 250 | 3 | 100 | 6 Min. | 16 Min. | 3 Min. | 3 Min. | 16 Min. | 3 Min. | 4 Min. |
| Grosses Pack | 1'200 | 5 | 400 | 31 Min. | 1,8 Std. | 4 Min. | 5 Min. | 1,8 Std. | 5 Min. | 7 Min. |
| Mega-Pack | 5'000 | 10 | 1'000 | 2,2 Std. | 8,8 Std. | 8 Min. | 11 Min. | 8,8 Std. | 10 Min. | 13 Min. |

### Saison-Pass

50 Stufen, 9'900 Pass-XP, Saison 56 Tage, Ø 32,5 Pass-XP pro Kampf (also 305 Kämpfe für Stufe 50).

| Spielertyp | Stufe am Saisonende | Stufe 50 erreicht nach |
|---|---|---|
| Kurz | 50 von 50 | Tag 51 |
| Normal | 50 von 50 | Tag 13 |
| Hardcore | 50 von 50 | Tag 5 |

### Engpässe und Hinweise (automatisch erkannt)

- **Inventar:** 100 Plätze reichen beim Dauerziehen für 4,2 Min.; 124 Arten plus 50 Hybride (174) passen nur mit Gamepass (250 Plätze) gleichzeitig hinein.
- **Kurz:** Lexikon nach 90 Tagen 121 von 124 Arten, Hybride 30,6 von 50. Begleiter-Deckel 1'000 erreicht Tag 157.
- **Normal:** Lexikon nach 90 Tagen 122 von 124 Arten, Hybride 31,7 von 50. Begleiter-Deckel 1'000 erreicht Tag 66.
- **Hardcore:** Lexikon nach 90 Tagen 123 von 124 Arten, Hybride 33,5 von 50. Begleiter-Deckel 1'000 erreicht Tag 29.
- **Lexikon:** Hybride haben nie eine Variante (Labor setzt `None`) und zählen darum nur einen Platz. 124 × 7 + 50 = 918 Plätze, 100 % ist erreichbar.

Chancen bei typischen Glückswerten (ohne Serie, Pack-Faktor 1):

- Glück 1: Episch 1 zu 50, Legendär 1 zu 5'000, Mythisch 1 zu 3'000'000, Secret 1 zu 150'000'000
- Glück 1 + 1 Sieg (251): Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 11'952, Secret 1 zu 597'610
- Glück 100: Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 30'000, Secret 1 zu 1'500'000
- Deckel 1'501: Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 1'999, Secret 1 zu 99'933
- Deckel × Trank × 2× Glück: Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 500, Secret 1 zu 24'983

### Sensitivität (Kurz, ohne Käufe)

| Variante | Episch | Legendär | Mythisch | Secret | Rainbow | Glück-Deckel | erster Hybrid | Mega-Pack leistbar |
|---|---|---|---|---|---|---|---|---|
| Standard (wie oben) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 57 Min. (Tag 2) | 34,6 Std. (Tag 70) | 7,3 Std. (Tag 15) | 13 Min. (Tag 1) | 6 Min. (Tag 1) | 2,4 Std. (Tag 5) |
| ohne Spielzeit-Belohnungen | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 2,3 Std. (Tag 5) | 85,3 Std. (Tag 171) | 7,3 Std. (Tag 15) | 13 Min. (Tag 1) | 6 Min. (Tag 1) | 3,8 Std. (Tag 8) |
| 30 % Ziehen, 70 % Kämpfen | 2 Min. (Tag 1) | 17 Min. (Tag 1) | 1,6 Std. (Tag 4) | 57,5 Std. (Tag 115) | 12,2 Std. (Tag 25) | 17 Min. (Tag 1) | 10 Min. (Tag 1) | 3,3 Std. (Tag 7) |
| 70 % Ziehen, 30 % Kämpfen | 1 Min. (Tag 1) | 7 Min. (Tag 1) | 45 Min. (Tag 2) | 24,7 Std. (Tag 50) | 5,2 Std. (Tag 11) | 11 Min. (Tag 1) | 5 Min. (Tag 1) | 2 Std. (Tag 4) |
| Siegquote 40 % (schwächerer Spieler) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 58 Min. (Tag 2) | 35,3 Std. (Tag 71) | 7,3 Std. (Tag 15) | 14 Min. (Tag 1) | 6 Min. (Tag 1) | 2,4 Std. (Tag 5) |
| Legendär-Doppelte auch verkaufen | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 57 Min. (Tag 2) | 34,6 Std. (Tag 70) | 7,3 Std. (Tag 15) | 13 Min. (Tag 1) | 5 Min. (Tag 1) | 2,1 Std. (Tag 5) |
| Begleiter-Deckel 0 (keine Begleiter ausgerüstet) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1 Std. (Tag 3) | 46,9 Std. (Tag 94) | 7,3 Std. (Tag 15) | 13 Min. (Tag 1) | 6 Min. (Tag 1) | 2,4 Std. (Tag 5) |

<!-- SIM:END -->

## 15. Fast-paced (Designer-Entscheid 07.12.2026)

Auftrag: Das Spiel soll sich für einen typischen Roblox-Spieler mit **30 Min. pro Tag** schnell anfühlen. Der Spielertyp
„Kurz (30 Min./Tag, Roblox-typisch)" ist jetzt der Haupttyp der Simulation (Abschnitt 14). Alle Zahlen hier stammen aus
`python -I tools/sim/progression.py` (ohne Käufe, mit Spielzeit-Belohnungen) und `python -I tools/sim/audit.py`.
Nichts davon ist in Studio getestet.

### 15.1 Ziel-Kurve und Ergebnis

| Ziel | Vorgabe (Kurz) | Kurz | Normal (2 Std.) | Hardcore (6 Std.) |
|---|---|---|---|---|
| Episch gezogen | 2–3 Min. | 2 Min. | 2 Min. | 2 Min. |
| Legendär gezogen | 10–15 Min. | 12 Min. | 12 Min. | 12 Min. |
| Mythisch gezogen | 2–4 Std. | 2,7 Std. (Tag 6) | 3,6 Std. (Tag 2) | 4,3 Std. (Tag 1) |
| Secret gezogen | 20–40 Std. | 36,8 Std. (Tag 74) | 59,9 Std. (Tag 30) | 76,4 Std. (Tag 13) |
| Rainbow gezogen | 5–10 Std. | 7,3 Std. (Tag 15) | 7,3 Std. (Tag 4) | 7,3 Std. (Tag 2) |
| Level-Ups im ersten Kampf | mehrere | Sieg: Level 1 → 12, Niederlage: → 5 | gleich | gleich |
| Level 100 | ca. 1 Woche | 3,6 Std. (Tag 8) | Tag 2 | Tag 1 |
| Level 999 | Grenze bleibt | nie (≈ 3 Jahre) | Tag 284 | Tag 95 |
| Glück-Deckel 1'500 | 1–2 Wochen | Tag 11 | Tag 3 | Tag 1 |
| erster Hybrid | 1. Sitzung | 7 Min. (mit Welten-Sperre seit Rebirth 07.12.2026: 18 Min., Abschnitt 16.4) | 7 Min. | 7 Min. |
| Kleines Pack (250) leistbar | 1–2 Sitzungen | 21 Min. (Tag 1) | Tag 1 | Tag 1 |
| Mega-Pack (5'000) leistbar | ca. 1 Woche | Tag 5 (wer spart), ca. Tag 10 mit Fusionen | Tag 2 | Tag 1 |

Normal und Hardcore brauchen für Mythisch und Secret **mehr Spielstunden** als Kurz, weil die Spielzeit-Belohnungen
(Trank, Zeit-Boost, Gratis-Dinos) pro Tag kommen und bei 30 Min. einen grösseren Anteil der Spielzeit abdecken.
In Kalendertagen sind sie trotzdem schneller.

### 15.2 Geänderte Werte

| Datei | Wert | vorher | neu |
|---|---|---|---|
| `Config/Rarities.luau` | `oneIn` Ungewöhnlich / Selten / Episch / Legendär / Mythisch / Secret | 10 / 100 / 5'000 / 300'000 / 300 Mio. / 3 Mrd. | 5 / 20 / 50 / 5'000 / 3 Mio. / 150 Mio. |
| `Config/Luck.luau` | `rarityExponent` Legendär / Mythisch / Secret | 0,72 / 0,8 / 0,7 | 1 / 1 / 1 (Ungewöhnlich 0,5, Selten 0,6, Episch 0,7 unverändert) |
| `Config/Luck.luau` | `rarityMaxProbability` Episch / Legendär / Mythisch / Secret | 0,10 / 0,02 / 0,001 / 0,0001 | 0,05 / 0,007 / 0,01 / 0,001 (Summe aller Deckel 0,618) |
| `Config/Luck.luau` | `luckPerWin` | 1 | 50 |
| `Config/Luck.luau` | `maxEarnedLuck` (= `Luck.capFor(0)`) | 5'000 | 1'500 |
| `Config/Luck.luau` | `Luck.capFor(rebirths)`, `capPerRebirth` | – | neu: Deckel = maxEarnedLuck × (1 + capPerRebirth × Rebirths), capPerRebirth 1 (Haken, kein Rebirth-System gebaut); Rebirth 07.12.2026: 0,25 (Abschnitt 16) |
| `Config/Variants.luau` | `oneIn` Gold / Diamant / Schatten / Neon / Galaxie / Rainbow | 25 / 100 / 400 / 1'500 / 6'000 / 25'000 | 10 / 30 / 100 / 400 / 1'500 / 6'000 |
| `Config/Leveling.luau` | `xpCurve` base / growth / exponent | 25 / 0,15 / 1,3 | 10 / 0,12 / 1,34 (bis Level 100: 3'365 statt 4'990 XP; bis 999: 544'597 statt 540'702 XP) |
| `Config/Economy.luau` | Pack-Preise Klein / Gross / Mega | 600 / 2'500 / 10'000 | 250 / 1'200 / 5'000 (Glück ×100 / ×400 / ×1'000 unverändert) |
| `Config/Economy.luau` | Fusionskosten | `fusionCost` = 250 für alles | `fusionCostByRarity` nach dem selteneren Elternteil: 25 / 50 / 100 / 200 / 400 / 1'000 / 2'500 |
| `Config/Lab.luau` | `Lab.getCost` | `getCost()` | `getCost(rarityA, rarityB)` × `costMultiplier` (Event-Haken bleibt), neu `getCostTable()` |
| `Config/PlaytimeRewards.luau` | Spielzeit-Belohnungen | – | neu: 3 Min. Seltener Dino, 5 Min. Glückstrank 30 Min., 10 Min. Epischer Dino, 15 Min. 100 Fossilien, 20 Min. 2× Glück 15 Min., 25 Min. 300 Fossilien, 30 Min. Legendärer Dino (Doku `docs/systeme/PlaytimeRewards.md`) |
| `Data/Balance.luau` | `HybridStatFactor` | – | neu 1,165 (HP/A/V aller Hybride) |
| `Data/Balance.luau` | `HybridStrengthFactor` (Ersatzwert) | 1,04 | 1,2; normal rechnet `Balance.hybridStrengthFactor(id)` pro Hybrid |
| `Config/Matchmaking.luau` | `bot.maxSlotDeviation` | – | neu 0,03 |
| `Data/HybridStats.luau` | Seltenheit, Werte, power und Parameter der Hybride | höchstens Legendär | seltenerer Elternteil, hochgerechnet (Abschnitt 15.5) |

Nicht geändert: Verkaufspreise (`Economy.sellPrice`, Vorgabe), Fossilien und XP pro Kampf, Serien-Glück,
Trank-Faktor, Begleiter-Glück und -Deckel, Pack-Glück.

### 15.3 Begründung der Hebel

- **Exponent 1 für Legendär, Mythisch, Secret.** „Doppeltes Glück = doppelte Chance" ist für Spieler lesbar, und
  `oneIn` legt die Zeiten direkt fest. Mit Exponent < 1 hätten die Basis-Chancen viel kleiner bleiben müssen, und
  Glück hätte kaum gewirkt.
- **Episch und Legendär über die Deckel.** Ab dem ersten Sieg (Glück 51) liegen Episch (1 zu 20) und Legendär
  (1 zu 143) an ihren Deckeln. Die Deckel bestimmen also die Zeiten (2 bzw. 12 Min.). Vor dem ersten Sieg gelten 1 zu 50
  und 1 zu 5'000. Darum **lohnt sich der erste Kampf sofort**: ohne Sieg wäre Legendär 35-mal seltener.
- **Mythisch 1 zu 3 Mio. und Secret 1 zu 150 Mio.** wirken mit dem Glück. Bei Glück 1'300–2'000 (Kurz Tag 7–30) ist
  Mythisch 1 zu 1'500–2'300 pro Karte, Secret 1 zu 75'000–115'000. Dazu kommen täglich 30 Min. Trank (×2) und 15 Min.
  2× Glück (×2) aus den Spielzeit-Belohnungen. Ohne diese Belohnungen: Mythisch 4,4 Std., Secret 87,5 Std.
  (Sensitivität in Abschnitt 14). Sie sind also Teil der Ziel-Kurve.
- **Glück pro Sieg 50, Deckel 1'500.** Kurz spielt etwa 6 Kämpfe pro Tag, gewinnt 3 und bekommt so 150 Glück pro Tag.
  Den Deckel erreicht er an Tag 11 (Ziel 1–2 Wochen). Wer mehr kämpft (30 % Ziehen, 70 % Kämpfen), erreicht ihn an
  Tag 8; wer fast nur zieht (70 / 30), an Tag 17. **Der Deckel bleibt** und wird immer über `Luck.capFor(rebirths)`
  gelesen (`Luck.getEarnedLuck`, `Luck.compute`, Anzeige in `DrawService`). Ein späteres Rebirth-System übergibt die
  Anzahl Rebirths; jeder Rebirth hebt den Deckel um 1'500 (`capPerRebirth` = 1). Rebirth-System 07.12.2026: +375 pro
  Rebirth (`capPerRebirth` = 0,25) und Faktor 1 + 0,5 × Rebirths auf Siege und Begleiter (Abschnitt 16).
- **Varianten** sind vom Glück unabhängig. Rainbow 1 zu 6'000 ergibt bei 1'133 Karten pro Stunde am Portal 7,3 Std.
  (Ziel 5–10 Std.). Die anderen Varianten sind im gleichen Verhältnis billiger geworden.
- **XP-Kurve.** Kleinere Grund-XP (10 statt 25) machen die ersten Level sehr schnell: Ein Sieg (120 XP) bringt einen
  neuen Dino von Level 1 auf Level 12. Level 100 nach 42 Kämpfen (Kurz: Tag 8). Der grössere Exponent hält die
  Gesamt-XP bis 999 etwa gleich (544'597), Level 999 bleibt ein Langzeitziel.
- **Packs.** Die Preise sind auf die Ziele gesetzt: Das Kleine Pack ist dank der Spielzeit-Fossilien (100 nach 15 Min.,
  300 nach 25 Min.) in der ersten Sitzung leistbar. Das Mega-Pack kostet etwa 5 Tage Fossilien eines Kurz-Spielers
  (Einnahmen Tag 1: 6 aus Siegen, 294 aus Verkauf, 400 aus Spielzeit; Tag 30: 6 / 756 / 400).
- **Fusion.** „Ein bisschen" Zweitwährung: Die Kosten bremsen nie. Der erste Hybrid je Stufe kommt bei Kurz mit
  Gewöhnlich nach 7 Min., Selten 15 Min., Episch 25 Min., Legendär Tag 7, Mythisch Tag 7, Secret Tag 72. Ab Legendär
  begrenzt das Ziehen der passenden Eltern, nicht der Preis (Kurz hat an Tag 7 rund 3'500 Fossilien).
- **Simulation.** Neu: Spielertyp Kurz, Spielzeit-Belohnungen (Trank, Zeit-Boost, Gratis-Dinos, Fossilien),
  Fusionskosten nach Seltenheit, Zeiten in Minuten/Stunden, Tabelle „Ziel-Kurve". Verkauft werden jetzt nur Doppelte
  (vorher jede gezogene Episch-Karte); dadurch sind die Verkaufs-Einnahmen der ersten Tage realistischer.

### 15.4 Offene Punkte (Designer)

1. **Packs an den Deckeln.** Ab Glück ca. 300 (Kurz Tag 1) liegt jede Pack-Karte am Mythisch-Deckel (1 %), ab Glück
   1'500 (Kurz ca. Tag 8) auch am Secret-Deckel (0,1 %). Dann zählt nur noch der Preis pro Karte: 83 / 240 / 500 Fossilien. Das Kleine Pack ist pro Fossil das beste.
   Ein Mega-Pack ist am Deckel so viel wert wie 11 Min. (Mythisch) bzw. 53 Min. (Secret) Gratis-Ziehen und kostet
   2,2 Std. Fossilien-Verdienst. Möglichkeiten: (a) so lassen (kleines Pack = Alltags-Pack); (b) mehr Karten im Mega-Pack;
   (c) eigener, höherer Deckel für Pack-Karten (z. B. Faktor pro Pack in `Luck.rarityProbabilities`).
2. **Legendär wird häufig.** Am Deckel (1 zu 143) zieht ein Spieler am Portal etwa 8 Legendäre pro Stunde.
   `Rarities.serverAnnouncement` ist für Legendär an: Auf einem vollen Server gibt es dann etwa jede Minute eine
   Ansage. STUDIO-TEST; eventuell Ansage erst ab Mythisch.
3. **Fossilien-Überschuss später.** Ohne Käufe hat Kurz am Tag 30 rund 25'600 Fossilien, am Tag 90 rund 91'400.
   Weitere Ausgaben (z. B. Rebirth, Abschnitt 13.3) fehlen noch. **Gelöst 07.12.2026:** Der Rebirth-Preis bindet den
   Überschuss (Kurz mit Rebirth Tag 90: rund 1'550 Fossilien, Abschnitt 16.3).
4. **Hybrid gegen hochgelevelten Elternteil.** Ein neuer Hybrid (Level 1) ist etwa so stark wie sein stärkerer
   Elternteil auf Level 33–47. Die Labor-Vorschau warnt, wenn ein Elternteil jetzt stärker ist (Abschnitt 15.5).
5. **Zahlende Spieler.** Mit Glück-Deckel, vollen Begleitern, 2× Glück, Trank sowie Triple und Fast Open (G ≈ 10'000,
   10'800 Karten/Std.) kommt Secret rechnerisch nach 1,4 Std. Dauerziehen, Mythisch alle 1,7 Min. (`docs/systeme/Draw.md` 3).
   Das ist etwa 40-mal schneller als ein Kurz-Spieler ohne Käufe. Designer-Entscheid, ob das so gewollt ist.
6. **Modell-Annahmen.** Erwartungswerte, eine Sitzung pro Tag, Spielzeit-Belohnungen sofort abgeholt, 50 % Siege.
   Glück wächst im Modell schon während des ersten Kampfes; die ersten 2–3 Minuten sind daher etwas optimistisch.

### 15.5 Hybride viel stärker (Designer-Präzisierung)

Vorgabe: „zahlt ein bisschen von der Zweitwährung und kriegt einen stärkeren – der sollte natürlich viel stärker sein",
Ziel ×1,5 bis ×2 gegen den stärkeren Elternteil auf gleichem Level.

- **Regel:** Seltenheit = seltenerer Elternteil, auch Mythisch und Secret. Vorlage wie bisher (Durchschnitt der
  Eltern-Vorlagen mit `shape`, auf die neue Seltenheit hochgerechnet wie Dreadnokylus), dann HP, Angriff und
  Verteidigung × `Balance.HybridStatFactor` = 1,165. Tempo bleibt (Taktgrenzen). `power` = Grundstärke der neuen
  Stufe − Effekt-Kosten + 0,1; Spezial-Parameter nach der Stufenformel.
- **Ergebnis (`audit.py`, Abschnitt „Hybride gegen ihre Eltern"):** Faktor Kampfwert Hybrid / stärkerer Elternteil
  min ×1,56 (Troodactyl), Median ×1,71, max ×1,85 (Dreadnokylus). Kein Hybrid ist schwächer als ein Elternteil.
  Kampfdauer Hybrid gegen Hybrid: Episch 29,7 s, Mythisch 23,4 s, Secret 23,8 s pro Duell (normale Dinos 30,4 / 27,1 /
  30,6 s); 3 gegen 3 bleibt bei 62–80 s.
- **Matchmaking fair:** Der Stärkewert rechnet pro Hybrid `Balance.hybridStrengthFactor(id)` = (Kampfwert / Median
  der normalen Dinos gleicher Seltenheit)^(1/3) = 1,170–1,226 (Median 1,195; Ersatzwert 1,2). Bots bauen ihr Team
  slotweise mit derselben Formel (`MatchmakingService/BotTeam.luau`, Abweichung pro Slot höchstens 3 %,
  `bot.maxSlotDeviation`). Details `docs/systeme/Matchmaking.md`.
- **Labor:** In der Lobby steht das DNA-Labor als Zone (`Config/Lobby.luau`, Zone `Lab`, „DNA-Labor"); Betreten öffnet
  das Fenster (`MenuController`, `ZONE_HANDLERS.Lab`), dazu der HUD-Knopf. Das Fenster zeigt oben die Kosten je
  Seltenheit. Die Vorschau zeigt vor dem Fusionieren Kosten, Kampfwert beider Eltern (so wie sie sind) und des
  Hybrids sowie den Faktor („Der Hybrid ist ×1,7 so stark wie …"). Ist ein Elternteil durch sein Level jetzt stärker,
  steht dort eine Warnung und der Faktor auf gleichem Level. Derselbe Satz steht im Bestätigungs-Dialog.

## 16. Rebirth und Welten (Designer-Entscheid 07.12.2026)

**Überholt durch Abschnitt 17 (mega fast-paced 08.12.2026):** Schwellen, Faktor, Deckel, Preis und Bestätigung.
Der Abschnitt bleibt als Begründung des ersten Entwurfs.

Auftrag: Ein Rebirth für das ganze Konto, Welten (Portale) öffnen sich nacheinander über Glück, die Belohnung ist
NUR Glück. Regeln, Ablauf, Netzwerk und Datenverlust-Schutz: `docs/systeme/Rebirth.md`. Konfiguration:
`Config/Rebirth.luau`, `Config/Worlds.luau`, `Config/Luck.luau` (`capPerRebirth`, `getRebirthMultiplier`,
`winsForCap`). Alle Zahlen aus `python -I tools/sim/progression.py` (Abschnitt 14, Tabellen „Ziel-Kurve" und
„Rebirth und Welten"). Nichts davon ist in Studio getestet.

### 16.1 Glück-Modell (Auslegung des Designer-Entscheids)

- **Rebirth-Faktor F = 1 + 0,5 × Rebirths** wirkt dauerhaft auf das **Glück aus Siegen** (jeder Sieg zählt
  50 × F) und auf das **Begleiter-Glück** (× F). Die Basis (1) und die Zeit-Boni (Serie, Gamepass, Trank, Event)
  bleiben ohne Faktor. Formel: `erspielt = min(Glücks-Siege × 50 × F, Luck.capFor(r))`,
  `Gesamtglück = (1 + erspielt + Begleiter × F) × Serie × Gamepass × Trank × Event`.
- **Deckel** `Luck.capFor(r) = 1'500 × (1 + 0,25 × r)`: 1'500 / 1'875 / 2'250 / 2'625 / 3'000 ...
  (`capPerRebirth` 1 → 0,25).
- **Warum so und nicht „F × Gesamtglück":** Die Rebirth-Bedingung ist „Deckel erreicht". Der Deckel wird in Siegen
  gemessen (`capFor / 50`). Ein Faktor nur auf dem Gesamtglück würde die Ziehchancen verbessern, aber keinen
  Durchgang verkürzen; mit steigendem Deckel würde jeder Durchgang sogar länger. Mit F auf den Siegen braucht ein
  Durchgang `capFor(r) / (50 × F)` Siege: **30 / 25 / 23 / 21 / 20 / 20 ... → 15**. Darum muss `capPerRebirth`
  kleiner als 0,5 bleiben.
- **Alternative für den Designer:** `capPerRebirth` = 0,5. Dann ist das Glück am Deckel genau F-mal so hoch wie im
  ersten Durchgang, aber jeder Durchgang braucht wieder 30 Siege (nicht schneller).
- **Shop-Ausbau 08.12.2026 (Designer-Vorgabe "prozentual stapeln"):** F ist zusätzlich ein Faktor im Produkt:
  `Gesamtglück = (1 + erspielt + Begleiter) × Serie × F × Pass × Gratis-Boost × Trank × Max-Glück × Server × Event`
  (`Luck.stacking`). Das Tempo bis zum Deckel bleibt `50 × F` pro Sieg; vor dem Deckel wirkt F dadurch doppelt
  (offen für die Umstellung von F). Die Simulation rechnet so (Tabellen unten neu erzeugt).
- **Welten-Glück** = das dauerhafte Glück (`Luck.compute(...).permanent`, seit 08.12.2026 = (1 + erspielt + Begleiter) × F), ohne Serie,
  Gamepass, Trank, Zeit-Boost und Event (`Worlds.countTemporaryBoosts = false`). Eine Welt soll nicht durch einen
  15-Minuten-Boost oder einen Kauf aufgehen.

### 16.2 Gewählte Werte

| Datei | Wert | neu |
|---|---|---|
| `Config/Worlds.luau` | `thresholds` (Welten-Glück) | Trias 0, Jura 150, Kreide 550, Eiszeit 1'100 |
| `Config/Luck.luau` | `capPerRebirth` | 1 (ohne Wirkung) → 0,25 |
| `Config/Rebirth.luau` | `luckFactorPerRebirth` | 0,5 (Designer) |
| `Config/Rebirth.luau` | `price` (Fossilien) | 5'000 × (1 + 0,1 × r): 5'000 / 5'500 / 6'000 / 6'500 / 7'000 ... (+500 pro Rebirth, gerundet auf 500) |
| `Config/Rebirth.luau` | `requiredWorld` | Eiszeit |
| `Config/Rebirth.luau` | `trophyCounts` | 1–10, 15, 20, 25, 30, 40, 50, 75, 100, 150, 200, 250, 500, 999 (`Rebirth_<n>`) |
| `Config/Rebirth.luau` | `confirm` | Halten 2 s, Token 30 s, Mindestabstand 5 s |
| `Config/Leaderboards.luau` | neue Liste | „Meiste Rebirths", `DinoLB_Rebirths_v1` |

### 16.3 Ergebnis (Simulation, ohne Käufe)

| Ziel | Vorgabe (Kurz) | Kurz | Normal | Hardcore |
|---|---|---|---|---|
| Jura offen (1. Durchgang) | nach ca. der 1. Sitzung | 16 Min. (Tag 1) | 16 Min. | 16 Min. |
| Kreide offen | Tag 2–3 | 1,4 Std. (Tag 3) | Tag 1 | Tag 1 |
| Eiszeit offen | Tag 5–7 | 3 Std. (Tag 6) | Tag 2 | Tag 1 |
| 1. Rebirth | 1–2 Wochen | 5 Std. (Tag 10) | Tag 3 | Tag 1 |
| 2. / 3. / 5. Rebirth | schneller | Tag 19 / 26 / 40 | Tag 5 / 7 / 11 | Tag 2 / 3 / 4 |
| Dauer Durchgang 1 / 2 / 3 / 5 | jeder kürzer | 10 / 8,3 / 7,5 / 6,7 Tage | 2,5 / 2,1 / 1,9 / 2,4 Tage | 0,8 / 0,7 / 0,7 / 0,8 Tage |
| Eiszeit offen im 2. / 3. / 5. Durchgang | – | 1,9 / 1,3 / 0,75 Std. | 1,9 / 1,3 / 0,9 Std. | 1,9 / 1,4 / 0,8 Std. |
| Rebirths bis Tag 30 / 90 / 365 | – | 3 / 11 / 31 | 11 / 25 / 60 | 23 / 46 / 104 |
| Fossilien Tag 90 mit / ohne Rebirth | Überschuss binden | 1'554 / 91'453 | 5'615 / 294'511 | 19'374 / 838'485 |
| Legendär im Durchgang 1 / 3 | – | 12 / 10 Min. | 12 / 12 Min. | 12 / 11 Min. |
| Mythisch im Durchgang 1 / 3 | – | 2,7 / 1,7 Std. | 3,6 / 2,1 Std. | 4,3 / 2,9 Std. |
| Secret im Durchgang 1 / 3 | – | nicht im Durchgang (5 / 3,8 Std. lang) | nicht im Durchgang | nicht im Durchgang |
| erstes Secret überhaupt mit / ohne Rebirth | – | 32,6 / 36,8 Std. | 42,3 / 59,9 Std. | 48,5 / 76,4 Std. |

- **Kurz** ist bis zum 5. Rebirth durch den Deckel begrenzt: Jeder Durchgang ist kürzer. Danach bindet der steigende
  Preis (Kurz verdient etwa 1'000 Fossilien pro Tag): Durchgang 6–8 dauern 7 / 7,3 / 8 Tage.
- **Normal und Hardcore** sind fast nur durch den Deckel begrenzt (5 Std. Spielzeit für den ersten Durchgang,
  danach 4 Std. und weniger). Hardcore macht etwa einen Rebirth pro Tag.
- **Secret** fällt in keinem Durchgang vor dem nächsten Rebirth (Median); der Rebirth bringt das erste Secret über
  alle Durchgänge aber früher (höheres Glück im Schnitt).
- **Preis-Varianten** (Kurz, Rebirth-Tage): +1'000 pro Rebirth (linear 0,2): Durchgang 5 dauert 8,3 Tage (länger als 4);
  Wachstum ×1,1 pro Rebirth: ähnlich, Hardcore nur 44 statt 104 Rebirths im ersten Jahr. Gewählt: +500, damit Kurz
  bis zum 5. Rebirth spürbar schneller wird.

### 16.4 Auswirkungen auf bestehende Ziele (Abschnitt 14)

- Die Haupttabellen in Abschnitt 14 rechnen jetzt mit Welten-Sperre, aber ohne Rebirth. Seltenheiten sind vom Portal
  unabhängig: Episch, Legendär, Mythisch, Secret und Varianten bleiben gleich.
- **Erster Hybrid** jetzt 18 Min. statt 7 Min. (nur Trias-Eltern bis Jura offen ist; Ziel „1.–2. Sitzung" erfüllt).
- Lexikon nach 30/90 Tagen praktisch unverändert (bei Kurz sind ab Tag 6 alle Welten offen).
- Nach einem Rebirth fällt die Bestenliste „Seltenste Sammlung" (zählt nur Karten im Besitz). „Höchstes Dino-Level"
  bleibt (`stats.highestLevel`), „Meiste Siege" bleibt.

### 16.5 Offene Punkte (Designer)

1. **Hardcore-Rebirths.** Rund 1 Rebirth pro Tag, 104 im ersten Jahr (Faktor ×53, Deckel 40'500). Die
   Seltenheits-Deckel (Mythisch 1 %, Secret 0,1 %) begrenzen die Wirkung, aber die Bestenliste „Rebirths" wird von
   Vielspielern dominiert. Möglichkeit: Preis mit `growth` > 1 (z. B. 1,03) oder ein Mindestabstand in Tagen.
2. **Kurz ab dem 6. Rebirth.** Der Preis bindet wieder, Durchgänge werden langsam länger (Durchgang 6 / 8 / 10 / 12: 7 / 8 / 8,7 / 9,7 Tage).
   Gewollt (Überschuss binden) oder Preis flacher?
3. **Handel über Welten.** Ein Spieler in Trias kann Eiszeit-Dinos ertauschen (der Handel prüft keine Welten).
   Absichtlich nicht gesperrt; Designer-Entscheid.
4. **Bot-Teams** nutzen weiter alle Dinos (Stärke-Abgleich über den Kampfwert, nicht über Welten).
5. **Begleiter × Faktor.** Mit vielen Rebirths wächst das Begleiter-Glück über den Begleiter-Deckel (1'000) hinaus
   (Deckel gilt vor dem Faktor). Gewollt, weil „dauerhafter Faktor auf das Glück"; sonst Faktor nur auf Siege.
6. **Bestehende Spielstände:** Beim ersten Laden öffnen sich alle Welten, deren Schwelle das Welten-Glück erreicht.
   Wer weniger als 150 Welten-Glück hat, verliert den Zugang zu Jura bis Eiszeit, bis er sie neu erreicht.

## 17. Mega fast-paced (Designer-Vorgabe 08.12.2026)

Vorgabe (Kurz = 30 Min./Tag, ohne Käufe): Jura ca. Min. 2–3, Kreide ca. 5–7, Eiszeit ca. 9–11, 1. Rebirth nach
höchstens 15 Min., 2. nach weiteren ~15–20, 3. nach weiteren ~20–25, danach langsam länger (+5 Min. pro Rebirth) bis
ca. 60–90 Min.; nach 1 Std. 3 Rebirths, mehrere Legendär, Mythisch in Reichweite, erste Hybride; erstes Secret nach
ca. 5–10 Std.; 12 Etappen (4 Welten × I/II/III), Eiszeit III ca. Min. 11–13. Simulation: Abschnitt 14
(„Rebirth und Etappen (mega fast-paced)“), erzeugt mit `python -I tools/sim/progression.py --write-doc`.

### 17.1 Glück stapelt prozentual, F wirkt genau einmal

- `Rebirth.getLuckFactor(r) = 1,25^r` (`luckFactorPerRebirth` 0,25; Vorgabe „Start 0,5, lieber kleiner“). 0,5 hätte
  nach 10 Rebirths ×58 ergeben und Secret schon nach wenigen Stunden an den Deckel gebracht; 0,25 gibt ×9,3 nach 10
  und ×87 nach 20.
- Vorher wirkte F zweimal: als Tempo der Siege (`50 × F` pro Sieg in `getEarnedLuck`) und als Faktor im Produkt.
  Jetzt zählt `Luck.getEarnedLuck` ohne F; F steht nur noch im Produkt von `Luck.compute`. Das Tempo bis zum Deckel
  ist darum in jedem Durchgang gleich (Glück pro Spielminute), die Länge eines Durchgangs folgt nur dem Deckel.
- `Luck.capFor(r) = 1'500 × min(1,2^r, 5)`: wächst prozentual (+20 % pro Rebirth) und hört bei ×5 (7'500, ab
  Rebirth 9) auf. Damit wachsen die Durchgänge von 15 auf ca. 63 Min. und bleiben dann gleich (Vorgabe 60–90).
- Der Deckel pro Karte (`rarityMaxProbability`) bleibt das Werkzeug gegen unendliches Glück. Secret 0,001 ->
  0,00025: ohne Senkung läge Secret nach ~15 Rebirths bei 1 zu 1'000 pro Zug (rund 1 Secret pro 2 Std. Spielzeit);
  jetzt höchstens 1 zu 4'000 (rund 1 pro 7 Std.). Die Anzeige hängt bei Seltenheiten am Deckel „(Höchstwert)“ an
  (`Luck.formatOneIn(p, capped)`, Feld `capped` in den Chancen).

### 17.2 Glück aus Siegen UND Zügen, Schwellen relativ zum Deckel

- In 15 Min. gibt es nur etwa 3 Kämpfe (150 s pro Kampf, halbe Zeit am Portal). Darum zählt jetzt auch jeder Zug:
  `luckPerDraw` = 10 (ca. 9,4 Züge pro Spielminute bei halber Zeit am Portal = ~94 Glück/Min.) und `luckPerWin` =
  250 (0,1 Siege/Min. = ~25 Glück/Min.). Zusammen ~120 Welten-Glück pro Minute: Deckel 1'500 nach ~12,5 Min.
  Packs zählen nicht (sonst kauft man sich durch die Welten), Triple Open zählt einmal pro Zug.
- Ziehtempo unverändert (3 s, Fast Open 1 s): es ist schon an der Grenze dessen, was man mitliest.
- Etappen-Schwelle = Anteil × Deckel(r) × F(r) (`Worlds.getThreshold(id, r)`), auf 2 gültige Stellen gerundet. Weil
  Welten-Glück und Schwelle beide mit F und dem Deckel skalieren, öffnen die Etappen in jedem Durchgang in derselben
  Reihenfolge und zum gleichen Anteil des Durchgangs. Anteile 0,06 … 0,95 aus der Simulation (Tabelle in
  `Config/Worlds.luau`). Eiszeit III bei 0,95 heisst: kurz vor dem Deckel, der Rebirth folgt dann über den Preis.

### 17.3 Etappen: Aufteilung, Leihen, Bonus

- Aufteilung je Welt und Seltenheit nach dem Grund-Kampfwert (Level 1, `tools/sim/audit.py` = `Data.getCombatRating`):
  3 und mehr Arten in Drittel (Rest in die unteren Etappen), 2 Arten in I und III, 1 Art in I. So ist Etappe I immer
  die schwächste, III die stärkste.
- **Entscheid Leihen:** Fehlt einer Etappe eine Seltenheit (Trias hat z. B. nur einen Secret), leiht sie die Art(en)
  der nächstliegenden Etappe derselben Welt (bei gleichem Abstand beide). Gewählt statt „Seltenheit weglassen“, weil
  sonst die Chancen pro Etappe springen würden (leere Stufe fällt auf die nächsthäufigere) und Secret in den meisten
  Etappen unmöglich wäre. Geliehene Arten behalten den Bonus ihrer Heim-Etappe. Keine neuen Tiere oder Modelle.
- Hybride zählen zur höchsten Etappe ihrer Eltern (`Worlds.getHomeStage(id, parents)`).
- **Bonus** II ×1,1, III ×1,25 auf den Kampfwert (Werte HP/Angriff/Verteidigung × Bonus^(1/3) = +3,2 % bzw. +7,7 %,
  etwa 6 bzw. 15 Level). Begründung: Etappe III kommt im Durchgang nur 3–4 Min. nach Etappe I; der Bonus macht den
  Aufstieg im Kampf spürbar, ohne eine Seltenheit zu überholen (nächste Seltenheit ≈ +15 % Werte,
  `Balance.RarityStrength`). Wirkt in `Leveling.getStats`, `BattleService/Fighters` und im Matchmaking-Stärkewert;
  `Data.getCombatRating` bleibt der Grund-Kampfwert (Sortierung, Hybrid-Vergleich, audit.py gleich).
- Prüfung: die Simulation vergleicht die Listen in `Config/Worlds.luau` mit der Regel (Tabelle „Etappen-Aufteilung“
  in Abschnitt 14, Stand: keine Abweichung).

### 17.4 Rebirth-Preis und Fossilien

- Quellen in den ersten 15 Min.: Verkauf doppelter Episch (40), Siege (2), Spielzeit-Belohnung 100 nach 15 Min. Der
  1. Rebirth (150) ist genau nach 15 Min. bezahlbar. Danach `150 × (1 + 0,3·r) × 1,08^r`: 210 / 280 / 360 / 450 /
  550 … 1'300 nach 10. Er bindet den Überschuss (vorher wuchs das Konto ohne Rebirth auf 90'000 bis Tag 90), ist aber
  für Kurz-Spieler fast nie der Engpass (Spielzeit-Fossilien jeden Tag). Vielspieler bekommen die 400 Spielzeit-Fossilien
  nur in der ersten halben Stunde; ihre Durchgänge 3–5 hängen am Preis (25–32 statt 19–27 Min.).
- Rebirth −50 % (Gamepass) und Rebirth-Skip (Produkt) wirken weiter nur auf den Preis.

### 17.5 Ein Druck, Sperren, HUD

- Kein Halten, kein zweiter Dialog: Remote `Rebirth.Request` führt sofort aus. Das Fenster zeigt vorher weiter in Rot,
  was verloren geht. Server-Schutz: Rate-Limit 1/s, Sperre pro Spieler, 5 s Abstand nach einem Rebirth,
  `expectedCount` im Profil-Schritt. Gesperrt bei Kampf, Handel und Ziehung/Auto Open (mit Meldung).
- HUD-Knopf „Rebirth bereit!“ leuchtet, sobald die Bedingungen erfüllt sind (Attribut `RebirthReady`).

### 17.6 Spielzeit-Belohnungen und Gratis-Dinos

- Die Belohnungen (3 / 5 / 10 / 15 / 20 / 25 / 30 Min.) passen zum Tempo: Selten nach 3 Min., Trank nach 5, Episch nach
  10, 100 Fossilien nach 15 (bezahlen den 1. Rebirth), 2× Glück nach 20, 300 Fossilien nach 25, Legendär nach 30.
  Keine Änderung.
- Gratis-Dinos gehen beim Rebirth nicht verloren: noch vorhandene kommen einmal zurück in den Briefkasten und werden
  sofort neu ausgeliefert (Trias-I-Art, Level 1). Sie überleben genau einen Rebirth, sonst würden sich die täglichen
  Gratis-Dinos über Wochen aufstapeln. Dinos, die schon im Briefkasten lagen, bleiben immer (Regeln
  `docs/systeme/Rebirth.md` 1a).

### 17.7 Ergebnis (Simulation, Auszug aus Abschnitt 14)

| Ziel (Kurz, ohne Käufe) | Vorgabe | Ergebnis |
|---|---|---|
| Jura I / Kreide I / Eiszeit I offen | 2–3 / 5–7 / 9–11 Min. | 3 / 6 / 9 Min. |
| Eiszeit III offen | Min. 11–13 | Min. 12 |
| 1. Rebirth | ≤ 15 Min. | 15 Min. (Preis 150, Deckel bei 13 Min.) |
| 2. / 3. Rebirth (Dauer des Durchgangs) | +15–20 / +20–25 Min. | +16 / +19 Min. (Normal +16 / +25) |
| Durchgänge 4–10 | langsam länger bis 60–90 Min. | 22 / 27 / 32 / 38 / 45 / 54 / 60 Min., danach ca. 63 |
| nach 1 Std. | 3 Rebirths, mehrere Legendär, Mythisch in Reichweite, erste Hybride | 3 Rebirths (50 Min.), 4 Legendär gezogen + 3 geschenkt, Mythisch 51 %, 6,8 Hybride |
| erstes Secret | 5–10 Std. | 7,8 Std. (Normal 8,9, Hardcore 9,3; ohne Rebirth 35–73 Std.) |
| nach 10 Std. | noch viel zu tun | 14 Rebirths, Secret zu 63 %, 121 von 124 Arten, 66 Hybride (Kurz) |

Was hat man nach 15 Min. / 1 Std. / 3 Std. / 10 Std. (Kurz): 1 / 3 / 7 / 14 Rebirths; Legendär gezogen 1 / 4 / 12 / 40
(+ geschenkt 0 / 3 / 11 / 39); Mythisch mindestens einer 8 % / 51 % / 100 % / 100 %; Secret 0,2 % / 1,4 % / 12 % / 63 %;
Arten im Lexikon 73 / 104 / 114 / 121. Tabellen für Normal und Hardcore in Abschnitt 14.
