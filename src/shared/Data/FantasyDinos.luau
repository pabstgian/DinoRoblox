--!strict
-- Fantasy-Dinos (Mythisch/Secret-Versionen mit Namenszusatz, z.B. "Meteor-Rex") sind auf Wunsch des Designers
-- entfernt (07.12.2026). Mythisch und Secret sind jetzt echte Dinos (Seltenheit in Data/DinoStats.luau).
-- Die leere Tabelle bleibt, damit spätere Event- oder Sonder-Dinos hier wieder eingetragen werden können;
-- Format siehe Types.FantasyDino. Alle Dienste behandeln eine leere Tabelle korrekt.

local Types = require(script.Parent.Types)

local FantasyDinos: { [string]: Types.FantasyDino } = {}

return FantasyDinos
