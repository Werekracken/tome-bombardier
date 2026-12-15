-- Class: Bombardier
-- Loads the Bombardier damage type, talents, timed effects and birth descriptor
-- after the game loads its own definitions.

local class = require "engine.class"
local Birther = require "engine.Birther"
local DamageType = require "engine.DamageType"
local ActorTalents = require "engine.interface.ActorTalents"
local ActorTemporaryEffects = require "engine.interface.ActorTemporaryEffects"

class:bindHook("ToME:load", function(self, data)
	DamageType:loadDefinition("/data-bombardier/damage_types.lua")
	ActorTalents:loadDefinition("/data-bombardier/talents/talents.lua")
	ActorTemporaryEffects:loadDefinition("/data-bombardier/timed_effects.lua")
	Birther:loadDefinition("/data-bombardier/birth/mage.lua")
end)
