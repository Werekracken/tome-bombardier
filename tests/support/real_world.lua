-- The same small field as in simple_world.lua, on ToME's own code (see tome.lua), for the integration
-- tests.

local tome = require "support.tome"

local function noop() end

return function()
	local world = {}
	local G = tome{ -- luck that always lets effects land
		percent = function(chance) return chance > 0 end,
		range = function(_, max) return max end,
		avg = function(_, max) return max end,
		float = function(_, max) return max end,
		mbonus = function(max) return max end,
		normalFloat = function(mean) return mean end,
		table = function(t) return t[1], 1 end,
		tableRemove = function(t) return table.remove(t, 1) end,
		tableSample = function(t, n) return {unpack(t, 1, n)} end,
		tableIndex = function(t, ignore)
			for k in pairs(t) do if not ignore or not ignore[k] then return k end end
		end,
	}
	local Actor, DamageType = G.mod.class.Actor, G.engine.DamageType

	local at_end_of_tick = {}
	G.game = {
		energy_to_act = 1000, turn = 0, uniques = {}, zone = {},
		state = {checkPowers = function() return true end},
		flyers = {add = noop}, player = {hasQuest = noop}, party = {hasMember = noop},
		log = noop, logVisible = noop, logPlayer = noop, logSeen = noop, logNewest = noop, logRollback = noop, delayedLogDamage = noop,
		delayedLogMessage = noop, playSoundNear = noop,
		onTickEnd = function(_, f) table.insert(at_end_of_tick, f) end,
		hasEntity = function() return true end, addEntity = noop, getPlayer = noop,
		level = {
			level = 1, getEntitiesList = function() return {total = 0} end,
			addEntity = noop, removeEntity = noop, hasEntity = function() return true end,
		},
	}
	local Faction = G.engine.Faction
	Faction:add{name = "players"}
	Faction:add{name = "enemies"}
	Faction:setFactionReaction("players", "enemies", -100, true)
	local map = G.engine.Map.new(40, 40)
	map.updateMapDisplay = noop
	for x = 0, 39 do for y = 0, 39 do map:updateMap(x, y) end end
	G.game.level.map = map

	world.talents, world.effects = Actor.talents_def, Actor.tempeffect_def
	world.trees = Actor.talents_types_def

	-- Note what each target is hit by.
	for _, element in ipairs{"PHYSICAL", "FIRE", "COLD", "LIGHTNING", "ACID"} do
		local def = DamageType:get(element)
		def.real_projector = def.real_projector or def.projector
		function def.projector(src, x, y, type, dam, state)
			local target = map(x, y, G.engine.Map.ACTOR)
			if target then target.hits[element] = (target.hits[element] or 0) + dam end
			return def.real_projector(src, x, y, type, dam, state)
		end
	end

	-- Put an actor on the map, with a full turn, and make its projectiles and end of turn effects instant.
	local function enter(actor)
		actor:resolve()
		actor:resolve(nil, true)
		if not actor:knowTalent(actor.T_MANA_POOL) then actor:learnTalent(actor.T_MANA_POOL, true) end
		actor.max_mana, actor.mana = 1000, 1000
		actor.energy.value, actor.hits = 1000, {}
		actor.projectile = function(self, ...) return self:project(...) end
		function actor:useTalent(...)
			local ret = Actor.useTalent(self, ...)
			for _, f in ipairs(at_end_of_tick) do f() end
			at_end_of_tick = {}
			return ret and true or false
		end
		map(actor.x, actor.y, G.engine.Map.ACTOR, actor)
		return actor
	end
	local body = {INVEN = 100, QUIVER = 1, MAINHAND = 1, BODY = 1}

	function world.newActor(props)
		props.max_life, props.body = props.max_life or 1000, body
		props.life = props.max_life
		-- Foes never resist. Disarming acid uses mindpower.
		props.combat_spellpower, props.combat_mindpower = 200, 200
		return enter(Actor.new(props))
	end
	function world.descriptor(type, name) return G.engine.Birther:getBirthDescriptor(type, name) end
	function world.newCharacter(class)
		-- Objects from ToME's lists, without random egos.
		local Object, Zone = G.mod.class.Object, G.require "engine.Zone"
		G.game.zone = setmetatable({
			base_level = 1, specific_base_level = {}, ood_factor = 1, object_class = "mod.class.Object",
			object_list = Object:loadList{
				"/data/general/objects/gem.lua", "/data/general/objects/staves.lua", "/data/general/objects/light-armors.lua",
			},
		}, {__index = Zone})
		local actor = Actor.new{name = "bomber", faction = "players", x = 20, y = 20, body = body}
		G.engine.Birther.apply({actor = actor, descriptors = {class}})
		return enter(actor)
	end

	function world.move(actor, x) actor:move(x, actor.y, true) end
	function world.learn(actor, id, level) actor:learnTalent(id, true, level) end
	function world.giveGems(actor, count, bomb)
		local quiver = actor:getInven("QUIVER")
		quiver[1] = nil
		local function gem()
			return G.mod.class.Object.new{
				name = "gem", type = "alchemist-gem", slot = "QUIVER", alchemist_power = 5, alchemist_bomb = bomb,
				stacking = "gem", identified = true,
			}
		end
		quiver[1] = gem()
		for _ = 2, count do quiver[1]:stack(gem()) end
	end
	function world.gems(actor)
		local gem = actor:getInven("QUIVER")[1]
		return gem and gem:getNumber() or 0
	end
	function world.mapEffectsAct() map:processEffects() map:processEffects(true) end
	return world
end
