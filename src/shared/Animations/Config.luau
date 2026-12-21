--!strict
--[[
	Animations/Config – Einstellungen der prozeduralen Animationen (alle OFFEN, Standardwerte).

	Winkel in Radiant, Zeiten in Sekunden. Längen (Verschiebungen) rechnen die Clips in Modell-Einheiten
	(Studs bei Massstab 1) und das Modul multipliziert sie mit dem Massstab des Modells.
	Werte pro Bauplan und Sonderfälle pro Dino stehen in Profiles.luau.
]]

local Config = {
	--- Takt-Ereignis des einen Treibers für alle Modelle:
	--- "PreSimulation" (= Stepped, läuft NACH dem Animator: Posen werden nicht überschrieben, empfohlen),
	--- "Heartbeat" (nach der Physik) oder "RenderStepped".
	-- STUDIO-TEST: Zeigt sich mit "PreSimulation" keine Pose, "Heartbeat" probieren.
	driverEvent = "PreSimulation",

	--- Wird ein Modell wegen LOD in diesem Frame nicht neu berechnet, die letzte Pose trotzdem neu schreiben.
	--- Nötig, falls der Animator (DinoBuilder legt AnimationController + Animator an) Transform jede Frame
	--- zurücksetzt. STUDIO-TEST: Hält die Pose auch ohne, auf false stellen (spart Schreibzugriffe).
	reapplyOnSkippedFrames = true,

	--- Grösster Zeitschritt pro Frame (bei Rucklern springt die Animation nicht).
	maxDelta = 0.1,

	--- Modelle ohne Parent (z.B. im Pool) werden nicht berechnet; nach so vielen Sekunden ohne Parent wird
	--- der Eintrag entfernt (Schutz gegen Speicherlecks, falls jemand stop() vergisst).
	orphanTimeout = 30,

	--- Abstands-LOD (nur Modelle in workspace; ViewportFrame/WorldModel immer volle Rate).
	lod = {
		enabled = true,
		checkInterval = 0.5, -- so oft Abstand, Massstab und "in der Welt" neu prüfen
		midDistance = 90, -- ab hier nur midInterval
		farDistance = 220, -- ab hier nur farInterval
		midInterval = 1 / 15,
		farInterval = 1 / 5,
	},

	--- Überblenden
	baseFade = 0.25, -- Idle <-> Walk
	actionFadeIn = 0.06,
	actionFadeOut = 0.15, -- stop(model, name) ohne eigene Zeit
	restartFade = 0.08, -- gleiche Animation neu gestartet: alte Instanz blendet so schnell aus

	--- Tempo nach Grösse: grosse Tiere atmen/laufen langsamer.
	--- tempo = clamp((Höhe in Studs / referenceHeight) ^ -tempoExponent, tempoMin, tempoMax)
	referenceHeight = 5.5, -- Rex bei Massstab 1
	tempoExponent = 0.35,
	tempoMin = 0.5,
	tempoMax = 1.5,

	--- Einmal-Animationen. length/impact = natürliche Dauer und Treffer-Zeitpunkt (Marker "Impact").
	--- suppress = wie stark die Animation Idle/Walk dämpft (0 = gar nicht, 1 = ganz).
	--- amp = Grundstärke der Bewegung (opts.intensity multipliziert).
	clips = {
		Attack = { length = 0.9, impact = 0.40, suppress = 0.45, amp = 1.0 },
		Special = { length = 1.6, impact = 0.95, suppress = 0.65, amp = 1.3 },
		-- Super: impact = Config.Battle.super.windupSeconds (falls vorhanden), length = impact + superRecover
		Super = { length = 2.8, impact = 1.8, suppress = 0.65, amp = 1.3 }, -- 20.12.2026: Stärke wie Special
		Hit = { length = 0.5, suppress = 0.3, amp = 1.0 },
		KO = { length = 1.4, down = 1.0, suppress = 1.0, amp = 1.0 },
		Roar = { length = 2.0, peak = 0.45, suppress = 0.6, amp = 1.0 },
		Victory = { suppress = 0.65, amp = 1.0 },
	},
	superRecover = 1.0,
	--- true: Super-Treffer-Zeitpunkt aus Config.Battle.super.windupSeconds lesen (Kampf-Takt).
	superImpactFromBattleConfig = true,

	--- Siegesanimation ohne opts.style (IDs wie Config.Battle.victoryAnimations).
	defaultVictoryStyle = "RoarShockwave",

	--- Warnungen (einmal pro Fall) im Output.
	warn = true,
}

return Config
