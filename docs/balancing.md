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
- **Seltenheit** = die des selteneren Elternteils, höchstens Legendär (nie Mythisch oder Secret, auch wenn ein Elternteil seit 07.12.2026 Mythisch/Secret ist). Stand der 50 Hybride (Agent 36, 07.12.2026): 17 haben den T. rex als Elternteil; 29 legendär, 17 episch, 2 selten, 2 gewöhnlich. Dreadnokylus ist seit der Hochstufung von Dreadnoughtus legendär (Abschnitt 13). Achtung: 28 der 50 brauchen einen Mythisch- oder Secret-Elternteil und sind dann schwächer als dieser (Abschnitt 13, Befund 2).
- **Basiswerte** = Durchschnitt der Eltern-Vorlagen, auf die Hybrid-Seltenheit hochgerechnet. Merkmale aus dem Prompt wie „sehr schnell“, „aber langsam“ oder „wenig HP“ formen die Werte (`shape`).
- **Kampfwert-Ziel:**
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
- **Stärkewert für das Matchmaking (Vorschlag, `Balance.strengthValue`):** 100 × Seltenheits-Gleichwert (1,00 / 1,15 / 1,32 / 1,47 / 1,68 / 1,94 / 2,18) × Level-Faktor × (1 + Variantenbonus) × (1,04 bei Hybriden). Die Team-Stärke ist die Summe der 3 Dinos. Der Wert ist proportional zur echten Kampfstärke, 500 gegen 501 bedeutet also wirklich nur 0,2 % Unterschied.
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
| Hybrid-Kampfwert | 1,05 (Mechanik) / 1,10 (StatBonus) | `Balance.HybridRatingTarget` |
| Hybrid-Stärkewert | ×1,04 | `Balance.HybridStrengthFactor` |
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
- **Viele legendäre Hybride:** Das ist eine Folge der Hybrid-Liste im Prompt, weil der T. rex sehr oft Elternteil ist. Das Labor wird dadurch zum Weg zu legendären Karten, sobald man einen T. rex hat. Falls das zu stark wirkt, könnte man die Fusionskosten nach Seltenheit staffeln (offen, Agent 18).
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
2. **28 von 50 Hybriden sind praktisch unerreichbar und wären ein Verlust.** Sie brauchen einen Mythisch- oder Secret-Elternteil (T. rex allein in 17). Ein Normal-Spieler hat im Median nach 1,1 Jahren den ersten Mythisch und nach 14 Jahren den ersten Secret. Weil Hybride höchstens Legendär sind, ist der Hybrid zudem schwächer als dieser Elternteil (Duell-Kampfwert 0,47–0,53 gegen Secret-Eltern, 0,66–0,70 gegen Mythisch-Eltern, `audit.py`). Niemand fusioniert einen Secret T. rex zu einem schwächeren Rexatops. Erreichbar sind 22 Hybride, ein Normal-Spieler hat alle 22 nach etwa 30 Tagen. **Vorschlag an den Designer:** (a) Hybrid-Seltenheit = seltenerer Elternteil auch bei Mythisch/Secret (Werte hochrechnen wie bei Dreadnokylus); oder (b) bei diesen 28 den Mythisch-/Secret-Elternteil durch einen verwandten, häufigeren Dino ersetzen (z. B. T. rex durch Tarbosaurus oder Daspletosaurus); oder (c) bewusst als Secret-Projekte stehen lassen, dann aber mit Werten über dem Elternteil.
3. **Lexikon-100 % ist unmöglich.** Das Lexikon zählt 174 Einträge × 7 Varianten = 1218 Plätze. Hybride entstehen immer ohne Variante (`Lab.result.variant = "None"`, Designregel). 300 Plätze bleiben für immer leer, erreichbar sind höchstens 918 (75 %). Ursache in der Server-Logik (`LexiconService/Catalog.luau`, `closeCategory` zählt jede Kategorie × Variantenzahl). Nicht geändert (nicht mein Bereich): Hybride sollten nur einen Platz haben. **Umgesetzt 07.12.2026 (13.4):** Hybride 1 Platz, 918 Plätze, 100 % erreichbar.
4. **Begleiter-Deckel 10 macht die Slot-Gamepässe wertlos.** Der Deckel ist bei allen Spielertypen ab Tag 1 erreicht (2 seltene Begleiter genügen). Ohne Deckel hätten die 3 Gratis-Begleiter am Tag 30 schon 57–131 Glück. Die Gamepässe für 5/10/20 Slots (99–499 Robux) bringen dann kein zusätzliches Glück. Das ist gegenüber zahlenden Spielern nicht fair. **Empfehlung (Designer-Entscheid 2): Deckel 1'000.** Wirkung im Modell: erster Legendär Tag 8 statt Tag 10, Glück Tag 90 +11 % (Abschnitt 14, Sensitivität). Wert nicht geändert, nur der veraltete Kommentar in `Companions.luau`. **Umgesetzt 07.12.2026 (13.4):** Deckel 1'000.
5. **Packs sind fast wertlos.** Ein Kleines Pack (600) bringt so viele Legendär-Chancen wie 14 Sekunden Gratis-Ziehen, ein Mega-Pack (10'000) wie 2 Minuten. Grund: Der Glücksfaktor (×1,5 / ×2,5 / ×4) wirkt über den Exponenten nur ×1,34 / ×1,94 / ×2,71 pro Karte, und das Pack hat 3–10 Karten gegen 1'050 Gratis-Karten pro Stunde. Wegen der Deckel pro Karte (Legendär 2 %) kann ein Pack gegen viel Gratis-Ziehen auch mit grossen Faktoren nicht gewinnen. **Vorschlag an den Designer (Entscheid 4):** Packs auf Mythisch/Secret ausrichten (Faktor ×100 bis ×1'000; ein Mega-Pack mit ×1'000 entspricht bei Glück 1'000 rund 2,4 Stunden Ziehen für Mythisch) und die Preise erst nach Befund 1 festlegen. **Umgesetzt 07.12.2026 (13.4):** Glück ×100 / ×400 / ×1'000. Preise offen.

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

- Spielzeit pro Tag: Gelegenheit 30 Min., Normal 120 Min., Hardcore 360 Min. Davon 50 % am Portal, der Rest 1v1-Kämpfe.
- Ziehen ohne Gamepässe: alle 3 s eine Karte, Inventar 100 Plätze, davon 15 dauerhaft belegt. Alle 4,2 Min. ist das Inventar voll, Verkaufen kostet 15 s. Ergibt 1'133 Karten pro Stunde am Portal.
- Kampf: 150 s pro 1v1 samt Suche, Siegquote 50 % (faires Matchmaking). Glück = Basis + Glücks-Siege × 1 (Deckel 5'000) + Begleiter (beste 3, Deckel 1'000); Serie als Erwartungswert über die Serienlänge.
- Verkauft wird alles bis Episch (Doppelte; Gewöhnlich, Ungewöhnlich, Selten ohne Erlös, nur Platz frei), seltener wird behalten. Fusion, sobald beide Eltern da sind und 250 Fossilien reichen. Keine Packs gekauft (Bewertung der Packs unten). Gratis-Spur des Saison-Passes eingerechnet (Fossilien, Trank).
- Deterministisch, ohne Würfeln: Erwartungswerte (Poisson). „Erste Karte“ = Median, also der Tag, an dem die Hälfte der Spieler dieses Typs mindestens eine hat. Tage über 1 Jahr sind hochgerechnet (Glück wächst weiter bis zum Deckel).

### Zeit bis zur ersten Karte jeder Seltenheit (Median)

Kalendertag und reine Spielzeit in Klammern.

| Spielertyp | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|
| Gelegenheit | Tag 1 (< 1 Min.) | Tag 1 (4 Min.) | Tag 3 (1,1 Std.) | Tag 28 (13,7 Std.) | ≈ 4,1 Jahre | ≈ 51,5 Jahre |
| Gelegenheit + 2× Glück | Tag 1 (< 1 Min.) | Tag 1 (3 Min.) | Tag 2 (49 Min.) | Tag 20 (9,7 Std.) | ≈ 2,9 Jahre | ≈ 32,4 Jahre |
| Normal | Tag 1 (< 1 Min.) | Tag 1 (2 Min.) | Tag 1 (1,5 Std.) | Tag 8 (14,3 Std.) | ≈ 1 Jahr | ≈ 12,7 Jahre |
| Normal + 2× Glück | Tag 1 (< 1 Min.) | Tag 1 (1 Min.) | Tag 1 (57 Min.) | Tag 6 (10,4 Std.) | Tag 267 (534 Std.) | ≈ 8 Jahre |
| Hardcore | Tag 1 (< 1 Min.) | Tag 1 (1 Min.) | Tag 1 (46 Min.) | Tag 3 (15,5 Std.) | Tag 123 (736 Std.) | ≈ 4,1 Jahre |
| Hardcore + 2× Glück | Tag 1 (< 1 Min.) | Tag 1 (< 1 Min.) | Tag 1 (28 Min.) | Tag 2 (11,9 Std.) | Tag 90 (535 Std.) | ≈ 2,6 Jahre |

Anteil der Spieler mit mindestens einer Karte dieser Seltenheit:

| Spielertyp | Legendär nach 30 / 90 / 365 Tagen | Mythisch nach 90 / 365 Tagen | Secret nach 365 Tagen |
|---|---|---|---|
| Gelegenheit | 54 % / 98 % / 100 % | 0,64 % / 6,2 % | 0,33 % |
| Gelegenheit + 2× Glück | 74 % / 100 % / 100 % | 1,2 % / 11 % | 0,54 % |
| Normal | 100 % / 100 % / 100 % | 5,9 % / 50 % | 3,1 % |
| Normal + 2× Glück | 100 % / 100 % / 100 % | 10 % / 70 % | 5 % |
| Hardcore | 100 % / 100 % / 100 % | 33 % / 97 % | 14 % |
| Hardcore + 2× Glück | 100 % / 100 % / 100 % | 51 % / 100 % | 21 % |

Varianten (feste Chancen, Glück wirkt nicht): erste Karte mit Variante (Median, ohne Käufe; der Glück-Pass ändert nichts).

| Spielertyp | Gold | Diamond | Shadow | Neon | Galaxy | Rainbow |
|---|---|---|---|---|---|---|
| Gelegenheit | Tag 1 (2 Min.) | Tag 1 (7 Min.) | Tag 1 (29 Min.) | Tag 4 (1,8 Std.) | Tag 15 (7,3 Std.) | Tag 62 (30,6 Std.) |
| Normal | Tag 1 (2 Min.) | Tag 1 (7 Min.) | Tag 1 (29 Min.) | Tag 1 (1,8 Std.) | Tag 4 (7,3 Std.) | Tag 16 (30,6 Std.) |
| Hardcore | Tag 1 (2 Min.) | Tag 1 (7 Min.) | Tag 1 (29 Min.) | Tag 1 (1,8 Std.) | Tag 2 (7,3 Std.) | Tag 6 (30,6 Std.) |

### Sammelfortschritt im Lexikon

Arten = verschiedene Tiere (von 124), Plätze = Tier × Variante (von 868), Hybride (von 50). „Anzeige“ = Prozent, die das Lexikon zeigt (von 918 Plätzen; Hybride haben nur den Platz None).

| Spielertyp | Tag | Arten | davon Gew./Ung./Selt./Ep./Leg./Myth./Secret | Plätze | Hybride | Anzeige |
|---|---|---|---|---|---|---|
| Gelegenheit | 1 | 62 | 35/23/4,5/0,1/0/0/0 | 76 | 0 | 8,2 % |
| Gelegenheit | 7 | 93 | 35/29/25/4,1/0,1/0/0 | 163 | 1,3 | 17,9 % |
| Gelegenheit | 30 | 102 | 35/29/25/13/0,8/0/0 | 262 | 9,2 | 29,5 % |
| Gelegenheit | 90 | 105 | 35/29/25/13/3,4/0/0 | 347 | 21,3 | 40,1 % |
| Gelegenheit + 2× Glück | 1 | 67 | 35/26/6,5/0,2/0/0/0 | 81 | 0,1 | 8,8 % |
| Gelegenheit + 2× Glück | 7 | 95 | 35/29/25/6,3/0,2/0/0 | 167 | 1,9 | 18,4 % |
| Gelegenheit + 2× Glück | 30 | 103 | 35/29/25/13/1,3/0/0 | 267 | 14,5 | 30,7 % |
| Gelegenheit + 2× Glück | 90 | 107 | 35/29/25/13/5,1/0/0 | 353 | 21,5 | 40,8 % |
| Normal | 1 | 84 | 35/29/19/0,9/0/0/0 | 129 | 0,4 | 14 % |
| Normal | 7 | 102 | 35/29/25/12/0,6/0/0 | 256 | 8 | 28,8 % |
| Normal | 30 | 107 | 35/29/25/13/4,7/0/0 | 370 | 21,5 | 42,7 % |
| Normal | 90 | 112 | 35/29/25/13/9,7/0,1/0 | 464 | 22 | 53 % |
| Normal + 2× Glück | 1 | 87 | 35/29/22/1,4/0/0/0 | 133 | 0,5 | 14,5 % |
| Normal + 2× Glück | 7 | 103 | 35/29/25/13/1,1/0/0 | 262 | 12,5 | 29,9 % |
| Normal + 2× Glück | 30 | 109 | 35/29/25/13/6,5/0/0 | 377 | 21,7 | 43,4 % |
| Normal + 2× Glück | 90 | 112 | 35/29/25/13/10/0,1/0 | 470 | 22,1 | 53,6 % |
| Hardcore | 1 | 93 | 35/29/25/4,4/0,1/0/0 | 190 | 1,7 | 20,9 % |
| Hardcore | 7 | 105 | 35/29/25/13/2,9/0/0 | 340 | 21 | 39,4 % |
| Hardcore | 30 | 112 | 35/29/25/13/9,7/0,1/0 | 464 | 22 | 52,9 % |
| Hardcore | 90 | 112 | 35/29/25/13/10/0,4/0 | 557 | 22,2 | 63,1 % |
| Hardcore + 2× Glück | 1 | 95 | 35/29/25/6,3/0,2/0/0 | 195 | 2,3 | 21,5 % |
| Hardcore + 2× Glück | 7 | 106 | 35/29/25/13/4,5/0/0 | 346 | 21,4 | 40,1 % |
| Hardcore + 2× Glück | 30 | 112 | 35/29/25/13/10/0,1/0 | 470 | 22,1 | 53,5 % |
| Hardcore + 2× Glück | 90 | 113 | 35/29/25/13/10/0,7/0 | 564 | 22,4 | 63,9 % |

Zum Vergleich die Pool-Grössen: Gewöhnlich 35, Ungewöhnlich 29, Selten 25, Episch 13, Legendär 10, Mythisch 8, Secret 4. Hybride mit Mythisch- oder Secret-Elternteil: 28 von 50.

### Level-Verlauf der Team-Dinos

Ein Team aus 3 Dinos, das immer kämpft (je Kampf Ø 80 XP pro Dino). Gesamt-XP bis Level 999: 540'702. Der Glück-Pass ändert hier nichts.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Tag 180 | Tag 365 | L10 ab | L50 ab | L100 ab | L250 ab | L500 ab | L999 ab |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Gelegenheit | 18 | 78 | 180 | 312 | 434 | 601 | Tag 1 | Tag 4 | Tag 11 | Tag 58 | Tag 245 | ≈ 3,1 Jahre |
| Normal | 54 | 173 | 358 | 597 | 817 | 999 | Tag 1 | Tag 1 | Tag 3 | Tag 15 | Tag 62 | Tag 282 |
| Hardcore | 108 | 302 | 597 | 980 | 999 | 999 | Tag 1 | Tag 1 | Tag 1 | Tag 5 | Tag 21 | Tag 94 |

Kampfwert-Faktor durch das Level: 1 + 0,005 × (Level − 1). Ein neu gezogener Dino startet auf Level 1. So viele Level braucht er, bis er so stark ist wie der alte Gewöhnlich-Dino des Teams:

| Spielertyp (ohne Käufe) | Team-Level Tag 30 | neu Episch braucht | neu Legendär braucht | Kämpfe dafür (Legendär) |
|---|---|---|---|---|
| Gelegenheit | 180 | Level 59 | Level 27 | 9 |
| Normal | 358 | Level 179 | Level 132 | 101 |
| Hardcore | 597 | Level 342 | Level 274 | 412 |

### Kontostand (Fossilien)

Stand nach Fusionen (je 250), ohne Pack-Käufe. Einnahmen pro Tag am Tag 30: Siege / Verkauf / Saison-Pass.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Einnahmen/Tag (Tag 30) | Anteil Verkauf |
|---|---|---|---|---|---|---|
| Gelegenheit | 0 | 0 | 0 | 5'814 | 6 / 87 / 0 | 94 % |
| Gelegenheit + 2× Glück | 0 | 0 | 0 | 12'525 | 6 / 149 / 0 | 96 % |
| Normal | 0 | 0 | 10'673 | 81'148 | 24 / 765 / 0 | 97 % |
| Normal + 2× Glück | 0 | 0 | 20'585 | 134'291 | 24 / 1'248 / 0 | 98 % |
| Hardcore | 0 | 3'961 | 79'990 | 498'879 | 72 / 4'371 / 0 | 98 % |
| Hardcore + 2× Glück | 0 | 9'476 | 132'639 | 810'557 | 72 / 7'125 / 0 | 99 % |

### Glück

Gesamtglück ohne Serie (Basis + Siege + Begleiter, × Gamepass) und Tag, an dem der Deckel für erspieltes Glück erreicht ist.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Tag 365 | Begleiter Tag 30 (ungedeckelt) | Glücks-Deckel ab |
|---|---|---|---|---|---|---|---|
| Gelegenheit | 20 | 67 | 156 | 384 | 1'225 | 64,5 (64,5) | ≈ 4,6 Jahre |
| Gelegenheit + 2× Glück | 42 | 142 | 337 | 783 | 2'462 | 77,6 (77,6) | ≈ 4,6 Jahre |
| Normal | 37 | 147 | 481 | 1'209 | 4'590 | 119,7 (119,7) | ≈ 1,1 Jahre |
| Normal + 2× Glück | 85 | 316 | 967 | 2'430 | 9'303 | 122,3 (122,3) | ≈ 1,1 Jahre |
| Hardcore | 83 | 361 | 1'209 | 3'414 | 5'450 | 128,1 (128,1) | Tag 139 |
| Hardcore + 2× Glück | 172 | 744 | 2'430 | 6'903 | 11'054 | 134 (134) | Tag 139 |

### Wert der Packs

Wert = so lange müsste man gratis ziehen, um gleich viele Legendär- bzw. Mythisch-Karten zu erwarten wie aus dem Pack. Fossilien verdienen: Spielzeit eines Normal-Spielers am Tag 30 (394 Fossilien pro Stunde, gemischt).

| Pack | Preis | Karten | Glück × | Fossilien verdienen (Normal) | Wert Legendär (neu, Glück 1) | Wert Legendär (Normal Tag 30) | Wert Legendär (Glück-Deckel ×2) | Wert Mythisch (neu, Glück 1) | Wert Mythisch (Normal Tag 30) | Wert Mythisch (Glück-Deckel ×2) |
|---|---|---|---|---|---|---|---|---|---|---|
| Kleines Pack | 600 | 3 | 100 | 1,5 Std. | 4 Min. | 4 Min. | 1 Min. | 6 Min. | 6 Min. | 6 Min. |
| Grosses Pack | 2'500 | 5 | 400 | 6,3 Std. | 20 Min. | 19 Min. | 2 Min. | 32 Min. | 32 Min. | 32 Min. |
| Mega-Pack | 10'000 | 10 | 1'000 | 25,4 Std. | 1,3 Std. | 37 Min. | 4 Min. | 2,2 Std. | 2,2 Std. | 1,7 Std. |

### Saison-Pass

50 Stufen, 9'900 Pass-XP, Saison 56 Tage, Ø 32,5 Pass-XP pro Kampf (also 305 Kämpfe für Stufe 50).

| Spielertyp | Stufe am Saisonende | Stufe 50 erreicht nach |
|---|---|---|
| Gelegenheit | 50 von 50 | Tag 51 |
| Normal | 50 von 50 | Tag 13 |
| Hardcore | 50 von 50 | Tag 5 |

### Engpässe (automatisch erkannt)

- **Inventar:** 100 Plätze reichen beim Dauerziehen für 4,2 Min.; 124 Arten plus 50 Hybride (174) passen nur mit Gamepass (250 Plätze) gleichzeitig hinein.
- **Gelegenheit:** Mythisch im Median ≈ 4,1 Jahre, Secret ≈ 51,5 Jahre. Lexikon nach 90 Tagen 105 von 124 Arten, Hybride 21,3 von 50. Begleiter-Deckel 1'000 erreicht nie.
- **Normal:** Mythisch im Median ≈ 1 Jahr, Secret ≈ 12,7 Jahre. Lexikon nach 90 Tagen 112 von 124 Arten, Hybride 22 von 50. Begleiter-Deckel 1'000 erreicht nie.
- **Hardcore:** Mythisch im Median Tag 123, Secret ≈ 4,1 Jahre. Lexikon nach 90 Tagen 112 von 124 Arten, Hybride 22,2 von 50. Begleiter-Deckel 1'000 erreicht nie.
- **Hybride:** 28 von 50 brauchen einen Mythisch- oder Secret-Elternteil und sind praktisch unerreichbar.
- **Lexikon:** Hybride haben nie eine Variante (Labor setzt `None`) und zählen darum nur einen Platz. 124 × 7 + 50 = 918 Plätze, 100 % ist erreichbar.

Chancen bei typischen Glückswerten (ohne Serie):

- Glück 1: Episch 1 zu 5'000, Legendär 1 zu 300'000, Mythisch 1 zu 300'000'000, Secret 1 zu 3'000'000'000
- Glück 100: Episch 1 zu 199, Legendär 1 zu 10'892, Mythisch 1 zu 7'535'659, Secret 1 zu 119'432'151
- Glück 1'000: Episch 1 zu 40, Legendär 1 zu 2'075, Mythisch 1 zu 1'194'322, Secret 1 zu 23'829'847
- Deckel 5'001: Episch 1 zu 13, Legendär 1 zu 651, Mythisch 1 zu 329'515, Secret 1 zu 7'722'919
- Deckel × 2 (Pass): Episch 1 zu 10, Legendär 1 zu 395, Mythisch 1 zu 189'257, Secret 1 zu 4'754'014

### Sensitivität (Normal, ohne Käufe)

| Variante | Legendär (Median) | Mythisch (Median) | Glück Tag 90 | Arten Tag 90 | Fossilien Tag 30 |
|---|---|---|---|---|---|
| Standard (wie oben) | Tag 8 | ≈ 1 Jahr | 1'209 | 112 | 10'673 |
| Begleiter-Deckel 10 statt 1'000 (alt) | Tag 9 | ≈ 1 Jahr | 1'091 | 112 | 7'580 |
| 30 % Ziehen, 70 % Kämpfen | Tag 10 | ≈ 1,2 Jahre | 1'639 | 111 | 6'526 |
| 70 % Ziehen, 30 % Kämpfen | Tag 7 | ≈ 1 Jahr | 777 | 112 | 12'411 |
| Siegquote 60 % (guter Spieler) | Tag 7 | Tag 335 | 1'426 | 112 | 12'625 |
| Episch-Doppelte behalten (Annahme vor 07.12.2026) | Tag 8 | ≈ 1 Jahr | 1'209 | 112 | 0 |

<!-- SIM:END -->
