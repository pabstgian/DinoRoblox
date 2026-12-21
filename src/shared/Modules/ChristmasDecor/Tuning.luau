--!strict
--[[
	Tuning (Teil von ChristmasDecor): Sonderregeln für einzelne Arten, nach dem Ansehen der Bilder gesetzt.

	hat = Grösse des Huts, hatZ = Lage hinter den Augen (Anteil der Kopflänge), antlers = Grösse des Geweihs, antlerZ,
	nose = Grösse der Nase, scarf / ribbon = Lieblings-Stelle auf dem Hals (0 = Rumpf, 1 = Kopf), s0..s1 / r0..r1 = erlaubter Bereich.
]]
return {
	-- Buckel gleich hinter dem Kopf: kleinerer Hut weiter vorne
	Shonisaurus = { hat = 0.72, hatZ = -0.06 },
	Kronokentrus = { hat = 0.72, hatZ = -0.06 },
	Shonimorphodon = { hat = 0.72, hatZ = -0.06 },
	Deinospinus = { scarf = 0.6 },
} :: { [string]: { [string]: number } }
