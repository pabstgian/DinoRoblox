--!strict
--[[
	ProceduralAnim – Anbindung der Begleiter an Shared.Animations (Agent 34).

	Früher eine eigene Platzhalter-Animation; jetzt leitet das Modul nur noch an das gemeinsame
	Animations-Modul weiter (src/shared/Animations, Doku docs/systeme/Animations.md). Dort laufen alle
	Modelle über einen Takt-Treiber, mit Bauplänen, Sonderfällen je Dino und Abstands-LOD.

	AUSTAUSCHBARE SCHNITTSTELLE (AnimProvider), unverändert für CompanionController/init.luau:

	    attach(model, info)   -- Modell wurde neu im Spiel; info = Grösse, Bauplan
	    detach(model)         -- Modell geht zurück in den Pool/wird zerstört: Pose zurücksetzen
	    play(model, name)     -- "Walk" oder "Idle" (andere Namen aus Shared.Animations gehen auch)
	    fly(model, on)        -- mitfliegen: "Walk" schlägt dann mit den Flügeln, Beine angelegt (22.12.2026)
	    step(model, dt, speed)-- jede Aktualisierung; speed = Studs pro Sekunde (bestimmt die Schrittfrequenz)

	Umschalten im Controller: CompanionController.setAnimProvider(provider).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animations: any =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Animations") :: ModuleScript)

export type AnimInfo = {
	length: number, -- Studs, nach Skalierung
	height: number,
	scale: number,
	bodyPlan: string,
}

export type AnimProvider = {
	attach: (model: Model, info: AnimInfo) -> (),
	detach: (model: Model) -> (),
	play: (model: Model, name: string) -> (),
	step: ((model: Model, dt: number, speed: number) -> ())?,
	fly: ((model: Model, on: boolean) -> ())?,
}

local ProceduralAnim = {}

function ProceduralAnim.attach(model: Model, info: AnimInfo)
	-- Bauplan kommt aus dem Modell-Attribut "BodyPlan"; info.bodyPlan nur, falls das Attribut fehlt.
	local opts: { [string]: any } = {}
	if model:GetAttribute("BodyPlan") == nil and info.bodyPlan ~= "" then
		opts.bodyPlan = info.bodyPlan
	end
	Animations.attach(model, opts)
	Animations.play(model, "Idle")
end

function ProceduralAnim.detach(model: Model)
	Animations.stop(model)
end

function ProceduralAnim.play(model: Model, name: string)
	Animations.play(model, name)
end

function ProceduralAnim.fly(model: Model, on: boolean)
	Animations.setFlying(model, on)
end

function ProceduralAnim.step(model: Model, _dt: number, speed: number)
	-- Die Pose rechnet der Takt-Treiber von Shared.Animations (mit eigenem Abstands-LOD);
	-- hier kommt nur die Geschwindigkeit für die Schrittfrequenz an.
	Animations.setMoveSpeed(model, speed)
end

return ProceduralAnim :: AnimProvider
