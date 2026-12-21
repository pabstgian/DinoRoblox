# Dino-Lexikon (LexiconService)

Agent 23. Code: `src/server/Services/LexiconService/` (`init.luau`, `Catalog.luau`). Kein Config-File (die wenigen Werte stehen oben in `init.luau` unter `SETTINGS`).

Das Lexikon ist das Sammelbuch: alle Dinos je mit allen 7 Varianten, Hybride mit genau einem Platz (Variante `None`). Der Dienst **liest nur**. Eingetragen wird vom Spielstand-Dienst selbst (`Data.addDino`, auch bei Handel und Labor; `Data.markLexicon`). Das Lexikon schrumpft nie, auch nicht, wenn der Dino verkauft, verbraucht oder getauscht wird.

## Umfang (aus den Config-Dateien gezählt, nicht von Hand)

**Eier statt Packs (09.12.2026, Designer-Entscheid):** Gezählt werden die Arten mit Ei (`Config/Eggs.luau`) und
die Hybride (50, seit 14.12.2026 100). **Nachtrag 09.12.2026 (Entscheid des Nutzers):** Alle 124 Arten liegen in einem Ei, die Liste der
Arten ohne Ei (`Eggs.retiredDinos`, "Ruheständler") ist leer. Die Regeln für Ruheständler unten bleiben als Haken,
falls später eine Art ihr Ei verliert. 10 Arten sind in ein anderes Zeitalter umgezogen (`Eggs.movedDinos`), ihre
Kategorie ist das neue Zeitalter.

| Kategorie (`category`) | Quelle | zählende Einträge | Plätze (Dinos × 7, Hybride × 1) | Ruheständler (`retired`) |
|---|---|---|---|---|
| `Trias` | `Config.Portals` (Trias) | 19 | 133 | 0 |
| `Jura` | `Config.Portals` (Jura) | 26 | 182 | 0 |
| `Kreide` | `Config.Portals` (Kreide) | 50 | 350 | 0 |
| `Eiszeit` | `Config.Portals` (Eiszeit) | 29 | 203 | 0 |
| `Hybrids` | `Config.Hybrids` | 100 | 100 | – |
| **Gesamt** | | **224** | **968** | **0** (Katalog: 224 Einträge) |

Hybride 51–100 (14.12.2026): angehängt hinter Hybrid 50, der Katalog wächst von 174 auf 224 Einträge und von 918 auf
968 Plätze. Fund-Karten alter Profile bleiben gültig (`lexicon.hybrids[id]` nach Id, nicht nach Index).

**Ruheständler zählen nur, wenn man sie hat:** Ein Ruheständler mit irgendeiner gefundenen Variante zählt als
Eintrag (gefunden und gesamt +1), und jede **gefundene** Variante zählt als Platz (gefunden und gesamt +1). Nicht
gefundene Varianten eines Ruheständlers zählen nicht, denn er wird nie mehr gezogen. So bleiben 100 % mit den
zählenden Einträgen erreichbar, und ein alter Fund senkt den Prozentwert nie. "Haben" heisst: im Lexikon eingetragen
(das Lexikon schrumpft nie), nicht "jetzt im Inventar".

Stand vor dem 09.12.2026: Trias 15, Jura 31, Kreide 55, Eiszeit 23 Dinos, alle zählend (174 Einträge, 918 Plätze).
Das Folgende beschreibt die Plätze-Regel, die weiter gilt:

918 = 124 Dinos × 7 Varianten (`None, Gold, Diamond, Shadow, Neon, Galaxy, Rainbow`, Reihenfolge wie `Config.Variants.list`) + 50 Hybride × 1 (seit 14.12.2026: + 100 Hybride × 1 = 968). Ein "Platz" ist eine Kombination aus Eintrag und Variante. Hybride haben nur den Platz `None`, weil das Labor sie immer ohne Variante erzeugt (Designregel). Bis zur Fehler-Runde vom 07.12.2026 zählten sie 7 Plätze (1218 gesamt); 300 Plätze blieben so für immer leer und 100 % waren unmöglich (`docs/balancing.md` 13.2, Befund 3). Steht in einem alten Profil eine andere Variante eines Hybrids, zählt sie als dieser eine Platz (`Catalog.computeMasks`). Ein Eintrag gilt als **entdeckt**, sobald irgendeine seiner Varianten gefunden ist.

Dinos liegen in `profile.lexicon.dinos`, Hybride in `profile.lexicon.hybrids`. Die Kategorie `Fantasy` ist seit Fehler-Runde C entfernt (`docs/ABGLEICH.md` V4). Der Katalog entsteht beim Laden aus den Config-Listen; bei neuen Dinos oder Hybriden wächst er von selbst mit. Die Reihenfolge der Einträge ist fest (siehe unten); wer sie ändert (z. B. Dino in anderes Portal), verschiebt die Indizes. Das ist unkritisch, weil Client und Server den Katalog nur über `GetCatalog` austauschen und nichts Indexbasiertes gespeichert wird.

## Was sieht der Spieler? (Entscheidung)

| | nicht gefunden (Maske 0) | entdeckt |
|---|---|---|
| Modell | **Silhouette** (nur Umriss, einfarbig dunkel) | volles Modell |
| Name | `???` | Name |
| Nummer | `#001` (= `index`) | ja |
| Zeitalter / Kategorie | ja (Trias, Jura, Kreide, Eiszeit, Hybrid) | ja |
| Seltenheit, Werte, Spezial, Fakt, Eltern (Hybrid) | **verborgen** | sichtbar |
| Varianten-Leiste | 7 leere Plätze (Hybrid: 1) | gefundene Varianten in Farbe, übrige als Silhouette-Plätze; Hybrid nur `None` |

Begründung: Zeitalter und Nummer genügen als Anreiz ("da fehlt noch was in der Kreide"), ohne die Seltenheit zu verraten (das würde das Ziehen entwerten) und ohne bei Hybriden die Eltern zu nennen (das würde das Labor vorwegnehmen). Die Variante eines gefundenen Eintrags wird in ihrer Optik nur gezeigt, wenn genau diese Variante gefunden ist.

**Was der Server wirklich liefert:** Der Katalog enthält je Eintrag nur `id`, `kind`, `category`, `portal` und `slots` (Anzahl Plätze: 7 oder 1). Keine Namen, keine Seltenheit, keine Werte. Die `id` braucht der Client, um die Silhouette aus den Modelldaten zu bauen; sie darf in der UI **nicht** angezeigt werden. Für gefundene Einträge liest die UI Name, Seltenheit, Werte und Fakt aus den ohnehin geteilten Modulen (`Shared.Config`, `Shared.Data`).

**Ehrlicher Hinweis:** `Shared.Config` und `Shared.Data` liegen in `ReplicatedStorage`. Ein Exploit-Client kann sie lesen, also ist die Geheimhaltung der Details eine Regel der Darstellung, kein Schutz. Echter Schutz hiesse, Stats und Fakten aus dem geteilten Ordner auf den Server zu verlegen. Das ist hier nicht nötig (die Details haben keinen Geldwert).

## Katalog und Masken

Reihenfolge der Einträge (`index` 1..224): Trias (Pool-Reihenfolge wie in `Portals.luau`), Jura, Kreide, Eiszeit, dann Hybride (Reihenfolge wie `Hybrids.luau`), **dann die Ruheständler** (Reihenfolge wie `Dinos.luau`, `category` = ihr Zeitalter, `retired = true`; seit dem Nachtrag 09.12.2026 keine). So sind die Nummern der zählenden Einträge lückenlos: #001–#124 Arten mit Ei, #125–#174 Hybride. Die Kategorie-Felder `first`/`last`/`entries`/`slots` beschreiben nur den Block der zählenden Einträge; `retiredEntries` nennt die Ruheständler der Kategorie.

Jeder Eintrag hat eine **Maske** (0..127, bei Hybriden nur 0 oder 1). Bit `k-1` gehört zur k-ten Variante in `catalog.variants` (`None` = Bit 0 = Wert 1, `Gold` = 2, `Diamond` = 4, `Shadow` = 8, `Neon` = 16, `Galaxy` = 32, `Rainbow` = 64).

Übertragung der Sammlung: **ein Byte pro Eintrag** in einem `buffer` (224 Byte statt 968 Wahrheitswerte). Der Katalog (ca. 224 kleine Tabellen) wird nur einmal pro Client geholt.

## Remotes (System `Lexicon`, `ReplicatedStorage.Remotes.Lexicon`)

| Name | Art | Richtung | Parameter | Antwort / Inhalt |
|---|---|---|---|---|
| `GetCatalog` | RemoteFunction | Client fragt | keine | Katalog (siehe unten), `nil` bei zu vielen Anfragen |
| `GetCollection` | RemoteFunction | Client fragt | keine | `{ masks: buffer, progress: Progress }`, `nil` bei zu vielen Anfragen oder wenn das Profil nicht lädt |
| `NewEntry` | RemoteEvent | Server → Client | `payload` | siehe unten |

Der Client kann **nichts** schreiben oder auswählen: Es gibt keinen Parameter, den er manipulieren könnte, und kein `OnServerEvent`. Anfragen sind begrenzt (`GetCatalog` 0,5/s, `GetCollection` 1/s je Spieler, Burst das Doppelte; bei Überschreitung kommt `nil`).

### Katalog (`GetCatalog`)

```lua
{
	version = 3,
	variants = { "None", "Gold", "Diamond", "Shadow", "Neon", "Galaxy", "Rainbow" },
	categories = { { id = "Trias", displayName = "Trias", first = 1, last = 19, entries = 19, slots = 133, retiredEntries = 0 }, ... },
	entries = { { id = "Coelophysis", kind = "Dino", category = "Trias", portal = "Trias", slots = 7 }, ... }, -- Index = Position; Hybride: slots = 1; Ruheständler: retired = true
	entryCount = 224,     -- alle Einträge inkl. Ruheständler (Länge der Masken)
	slotCount = 968,      -- Plätze ohne Ruheständler
	countedEntries = 224, -- zählende Einträge (Arten mit Ei + Hybride)
	retiredCount = 0,     -- seit dem Nachtrag 09.12.2026
}
```

`kind`: `"Dino"`, `"Hybrid"`. `portal` nur bei Dino. `retired = true` nur bei Arten ohne Ei (sonst fehlt das Feld).
Version 3 (09.12.2026): Feld `retired`, Ruheständler am Ende, `retiredEntries`, `countedEntries`, `retiredCount`.

**Client (Lexikon-Fenster):** Ruheständler (`entry.retired`) nur anzeigen, wenn gefunden (Maske ≠ 0); sonst
erscheinen 20 Silhouetten, die man nie mehr ziehen kann. Fortschritt immer aus `progress` (Server) nehmen, nicht
aus `slotCount`/`entryCount` des Katalogs.

### Sammlung (`GetCollection`) und Dekodieren

```lua
local catalog = Net.func("Lexicon", "GetCatalog"):InvokeServer()
local snapshot = Net.func("Lexicon", "GetCollection"):InvokeServer()

for index, entry in catalog.entries do
	local mask = buffer.readu8(snapshot.masks, index - 1)
	if mask ~= 0 then
		-- entdeckt; Variante k (1-basiert) gefunden: bit32.btest(mask, bit32.lshift(1, k - 1))
	else
		-- Silhouette
	end
end
```

`progress` (Typ `Progress`):

```lua
{
	total = { found = 12, total = 968, percent = 1.2, entriesFound = 9, entries = 224 }, -- + gefundene Ruheständler
	categories = { Trias = Count, Jura = Count, Kreide = Count, Eiszeit = Count, Hybrids = Count },
	variants = { None = { found = 9, total = 224, percent = 4.0 }, Gold = { found = 2, total = 124, ... }, ... }, -- total ohne Hybride ausser bei None; gefundene Ruheständler-Varianten zählen dazu
}
```

`found/total` zählt Plätze (Eintrag × Variante), `entriesFound/entries` zählt entdeckte Einträge. Gefundene Ruheständler erhöhen beide Seiten gleich (siehe Umfang). `percent` hat eine Nachkommastelle und wird **abgerundet**: 100 steht nur bei vollständiger Sammlung.

### Ereignis `NewEntry` ("Neu im Lexikon!")

```lua
{
	message = "Neu im Lexikon!",
	entries = {                       -- meist 1 Element, bei Dreifach-Ziehen/Handel mehrere
		{ index = 5, id = "Eoraptor", kind = "Dino", category = "Trias", variant = "Gold", isNewEntry = true },
	},
	progress = Progress,              -- Stand nach dem Neu-Eintrag
}
```

`isNewEntry = true`: der Eintrag war vorher ganz unbekannt (grosse Meldung, Silhouette wird aufgedeckt). `false`: nur eine neue Variante eines bekannten Eintrags (kleine Meldung). Bei mehreren Varianten desselben neuen Eintrags im selben Schritt trägt nur die erste `isNewEntry = true`.

Das Ereignis kommt beim ersten Fund von: Ziehen, Labor (Enthüllung), Handel, und sonst jeder Änderung an `dinos`/`trade`/`lexicon`. Beim Beitritt gibt es **kein** Ereignis (der Ausgangsstand wird still festgehalten). Der Client hält seine Masken aktuell, indem er die Bits der `entries` setzt (idempotent). Bei Zweifel `GetCollection` erneut holen (höchstens 1/s).

Änderungen werden 0,25 s gesammelt und dann einmal verglichen (`SETTINGS.checkDelaySeconds`). Dreifach-Ziehen, Auto-Open und Handel erzeugen so ein einziges Ereignis. Kosten eines Vergleichs: ca. 174 Einträge × 7 Schlüssel, im Mikrosekunden-Bereich.

## Server-API (für andere Dienste)

| Funktion | Zweck |
|---|---|
| `LexiconService.getEntries(player): { EntryState }?` | alle 174 Einträge mit `found`, `mask`, `variants`, `retired` (Vertrag aus `SCHNITTSTELLEN.md`; `retired` seit 09.12.2026), liest direkt aus dem Profil. `nil`, wenn das Profil nicht geladen ist. |
| `LexiconService.getProgress(player): Progress?` | Fortschritt gesamt, je Kategorie, je Variante |
| `LexiconService.isFound(player, id, variant?): boolean` | ist der Eintrag (oder genau diese Variante) gefunden |
| `LexiconService.getCatalog()` | der öffentliche Katalog |
| `LexiconService.NewEntry:Connect(fn(player, added))` | Signal bei Neu-Einträgen (z. B. für spätere Erfolge) |

## Gesetzte Werte

| Wert | Standard | Wo |
|---|---|---|
| Sammelzeit für Änderungen | 0,25 s | `init.luau` `SETTINGS.checkDelaySeconds` |
| Meldungstext | "Neu im Lexikon!" | `SETTINGS.message` |
| Rate-Limit `GetCatalog` / `GetCollection` | 0,5 / 1 pro Sekunde | `SETTINGS.rateGetCatalog`, `rateGetCollection` |
| Wartezeit auf das Profil in `GetCollection` | 10 s | `SETTINGS.profileWaitSeconds` |
| Sichtbarkeit nicht gefundener Einträge | Silhouette, `???`, Nummer, Zeitalter | UI-Regel (oben) |

## Unsicherheiten

- `buffer` über RemoteFunction ist laut Roblox unterstützt, wurde hier aber nicht in Studio getestet.
- Das Schema `lexicon.{dinos,hybrids}[id][variant] = true` kommt aus `Types/Profile.luau`; der Dienst ignoriert unbekannte IDs und Varianten.
