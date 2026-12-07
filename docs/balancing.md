# Balancing: Dinos, Hybride, Fantasy-Dinos

Agent 2 (Stats & Fakten). Daten in `src/shared/Data/`:

| Datei | Inhalt |
|---|---|
| `DinoStats.luau` | 124 Dinos (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere, Abschnitt 4a): Seltenheit, Rolle, HP/Angriff/Verteidigung/Tempo (Level 1), Spezialfähigkeit, echter Fakt, bodyPlan, Ernährung, Tags |
| `HybridStats.luau` | 50 Hybride (Auswahl aus den 100 des Prompts): Seltenheit, Werte, Spezialfähigkeit, Passiv (maschinenlesbar), Fantasie-Text, Ernährung, Tags |
| `FantasyDinos.luau` | leer (Fantasy-Dinos entfernt 07.12.2026), bleibt für spätere Event-Dinos |
| `SpecialTypes.luau` | Katalog aller 31 Effekt-Typen (Spezial und Passiv) mit Parametern |
| `Balance.luau` | Regeln und Zahlen, nach denen die Werte erzeugt wurden, plus Level-Skalierung, Stärkewert-Vorschlag und Kampf-Empfehlungen |
| `Types.luau` | gemeinsame Luau-Typen |
| `init.luau` | bündelt alles: `Data.DinoStats`, `Data.getBaseStats(id)`, `Data.getStatsAtLevel(id, level)`, `Data.getSpecial(id)`, `Data.getPassive(id)`, `Data.getFact(id)`, `Data.getTags(id)`, `Data.getFantasyPool(portal, rarity)` |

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
| Ungewöhnlich | 1,10 | 1,070 | 1,19 | 1320–2000 | 98–130 | 88–127 | 80–129 | 2,5 |
| Selten | 1,21 | 1,142 | 1,40 | 1540–2480 | 106–145 | 98–145 | 82–131 | 2,8 |
| Episch | 1,33 | 1,167 | 1,57 | 1820–2820 | 117–154 | 114–160 | 89–139 | 3,1 |
| Legendär | 1,46 | 1,238 | 1,84 | 1930–3110 | 133–177 | 133–152 | 89–110 | 3,4 |
| Mythisch | 1,61 | 1,326 | 2,19 | 2350–3230 | 155–194 | 148–168 | 98–113 | 3,8 |
| Secret | 1,77 | 1,371 | 2,49 | 2580–3450 | 173–214 | 145–175 | 109–143 | 4,2 |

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

Hochgestuft wurden 15 Dinos (Skript-Umrechnung mit den Faktoren aus Abschnitt 2: Angriff/Verteidigung × Faktor-Verhältnis, HP × Faktor- und HP-Faktor-Verhältnis, Tempo +3 je Stufe, `power` = neue Grundstärke minus Effektkosten). **Nicht** neu gerechnet sind die Effekt-Parameter der Spezials (Dauer, Prozent); sie gehören noch zur alten Stufe. Shonisaurus liegt mit 4110 HP über dem alten Secret-Bereich (Tank-Vorlage), siehe `OPEN_VALUES.md`.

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
- **Seltenheit** = die des selteneren Elternteils, höchstens Legendär (nie Mythisch oder Secret, auch wenn ein Elternteil seit 07.12.2026 Mythisch/Secret ist). Weil 29 Hybride den T. rex als Elternteil haben, sind 51 legendär, 32 episch, 8 selten, 5 ungewöhnlich und 4 gewöhnlich.
- **Basiswerte** = Durchschnitt der Eltern-Vorlagen, auf die Hybrid-Seltenheit hochgerechnet. Merkmale aus dem Prompt wie „sehr schnell“, „aber langsam“ oder „wenig HP“ formen die Werte (`shape`).
- **Kampfwert-Ziel:**
  - Hybride mit `StatBonus`-Passiv haben den Bonus eingerechnet und landen bei 1,10 × eines normalen Dinos gleicher Seltenheit.
  - Hybride mit Mechanik-Passiv landen bei 1,05 × (ohne das Passiv).
  - Die nächste Seltenheitsstufe liegt bei ca. 1,12–1,19 ×. Ein Hybrid ist also besser als seine Eltern, schlägt aber nicht die nächste Stufe. Damit ist er nicht übermächtig.
- **„In seinem Bereich stärker als beide Eltern“:**
  - Mechanik-Passive (Erstschlag, Rückschaden, Ausweichen usw.) haben die Eltern nicht.
  - Bei `StatBonus` wurde geprüft, dass jeder erhöhte Wert inklusive Bonus über dem höheren Elternwert liegt.
  - Einzige Ausnahme ist Eoraptorex („alle Werte leicht erhöht“): +8 % auf alle eigenen Werte, Kampfwert 1,10 über dem T. rex. Angriff und Verteidigung bleiben aber knapp unter dem T. rex, denn alle vier Werte über beiden Eltern wären übermächtig.
- **„Im Spiel“-Aussagen**, geprüft gegen alle 211 Einträge, Passiv eingerechnet:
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

Die 11 Fantasy-Dinos mit Namenszusatz (Lava-Dimetrodon, Geister-Herrerasaurus, Morgenrot-Eoraptor, Kristall-Stegosaurus, Frost-Cryolophosaurus, Gewitter-Brachiosaurus, Zeitriss-Allosaurus, Meteor-Rex, Sturm-Quetzalcoatlus, Tiefsee-Mosasaurus, Polarlicht-Spinosaurus) sind am 07.12.2026 auf Wunsch des Designers entfernt worden. `Data/FantasyDinos.luau` ist eine leere Tabelle und bleibt für spätere Event-Dinos (Format `Types.FantasyDino`). Mythisch und Secret siehe Abschnitt 4.

## 8. Level-Skalierung bis 999

Empfohlene Formel (in `Balance.statsAtLevel`):

```
Wert(Level) = Basiswert × (1 + 0,02 × (Level − 1))      für HP, Angriff, Verteidigung
Tempo(Level) = Basis-Tempo                               (skaliert nicht)
```

| Level | 1 | 10 | 50 | 100 | 250 | 500 | 999 |
|---|---|---|---|---|---|---|---|
| Faktor | 1,00 | 1,18 | 1,98 | 2,98 | 5,98 | 10,98 | 20,96 |

Begründung:
- **Linear und leicht verständlich:** Jedes Level bringt sichtbar +2 % des Startwerts. Die XP-Kurve von Agent 19 sorgt dafür, dass hohe Level teuer werden. Die Werte selbst müssen dafür nicht abflachen.
- **Die Kampfdauer bleibt gleich:** Angriff, Verteidigung und HP wachsen gleich, und die Schadensformel A²/(A+D) ist skalenfrei. Zwei Teams auf Level 500 kämpfen also genauso lange wie zwei auf Level 1.
- **Das Tempo skaliert nicht.** Sonst würde der Angriffstakt bei hohen Leveln unter die Untergrenze von 0,8 s fallen, und die Kreise wären nicht mehr lesbar.
- **Seltenheit gegen Level** (Duell-Gleichwert, `Balance.RarityStrength`): Ein Dino der jeweiligen Seltenheit auf Level 1 ist im Duell etwa so stark wie ein Gewöhnlich-Dino auf diesem Level:

  | Seltenheit | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
  |---|---|---|---|---|---|---|
  | entspricht Gewöhnlich Level | 9 | 17 | 25 | 35 | 48 | 60 |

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
| Level-Skalierung | +2 % pro Level, Tempo fest | `Balance.Level` |
| Varianten-Bonus auf Werte | Gold 2 % … Rainbow 12 % (oder 0, wenn rein optisch) | `Balance.VariantStatBonus` |
| Hybrid-Kampfwert | 1,05 (Mechanik) / 1,10 (StatBonus) | `Balance.HybridRatingTarget` |
| Hybrid-Stärkewert | ×1,04 | `Balance.HybridStrengthFactor` |
| Seltenheits-Gleichwert (Stärkewert) | 1,00 / 1,15 / 1,32 / 1,47 / 1,68 / 1,94 / 2,18 | `Balance.RarityStrength` |
| Anzahl Fantasy-Dinos | 0 (entfernt 07.12.2026); Mythisch 6, Secret 3 echte Dinos | `DinoStats.luau` |

## 11. Hinweise für andere Agenten

- **Agent 1 (Config):** `fantasyDinoIds` in den Portalen sind leer; Mythisch/Secret kommen aus `dinoIds` über die Seltenheit in `DinoStats`. Hybrid-Seltenheiten stehen hier und nicht in der Config.
- **Agent 15 (Ziehen):** Alle Stufen kommen aus `DinoStats` (Mythisch/Secret sind echte Dinos); `FantasyDinos` ist leer.
- **Agent 16 (Kampf):** Der Katalog `SpecialTypes.luau` ist die vollständige Liste der Effekte. Jeder `special.type` und jeder `passive.id` ist dort enthalten, auch ihre Parameter. `ArenaBonus` und `Regen` mit `arenas` brauchen einen Arena-Typ pro Kampf (offener Wert: Land, Wasser oder Luft, zufällig).
- **Agent 24 (Matchmaking):** Vorschlag `Balance.strengthValue`. Die additive Config-Formel passt nicht zu den Kampfwerten (siehe Abschnitt 8).
- **Modell-Pakete:** Die Gruppen stehen in Abschnitt 5. Fantasy-Modelle gibt es derzeit keine; Grösse pro Dino über `Config/ModelSizes.luau`.

## 12. Unsicherheiten

- **Die Kampfmodell-Annahmen** (Schadensformel A²/(A+D), Kombo-Faktor im Mittel 0,7, Super anteilig) sind Empfehlungen. Takt, Ladezeiten, Kreise und Block stammen aus der Config von Agent 1. Weicht Agent 16 stark ab, etwa mit einer anderen Schadensformel, stimmen Kampfdauer und Rollen-Gleichgewicht nicht mehr genau. Die Daten bleiben trotzdem in sich konsistent.
- **Die Fakten** wurden bewusst allgemein und vorsichtig formuliert, ohne erfundene Zahlen. Zahlen stehen nur dort, wo sie gut belegt sind (z. B. Megalosaurus 1824, Brontosaurus 2015, Kosmoceratops 15 Hörner, Elasmosaurus über 70 Halswirbel). Wo die Forschung uneins ist, steht das im Text (z. B. Pachycephalosaurus-Kopfstösse, Amargasaurus-Segel, Stygimoloch als Jungtier von Pachycephalosaurus). Dimetrodon steht im Trias-Portal, deshalb erklärt sein Fakt ausdrücklich, dass er kein Dinosaurier war und lange vor den ersten Dinos lebte.
- **Ernährung:** Bei Tapejara, Troodon und Gallimimus ist die Ernährung umstritten. Gewählt wurde die übliche Einordnung (Allesfresser, Fleisch, Allesfresser).
- **Viele legendäre Hybride:** Das ist eine Folge der Hybrid-Liste im Prompt, weil der T. rex sehr oft Elternteil ist. Das Labor wird dadurch zum Weg zu legendären Karten, sobald man einen T. rex hat. Falls das zu stark wirkt, könnte man die Fusionskosten nach Seltenheit staffeln (offen, Agent 18).
- **Varianten-Bonus:** Ob Varianten die Werte verändern, ist im Prompt nicht eindeutig. Der Stärkewert nennt die Variante, das Aussehen ändert sich aber „nur Farbe und Material“. Der Vorschlag ist klein und lässt sich auf 0 setzen.
