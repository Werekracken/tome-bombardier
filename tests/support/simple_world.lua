-- A small field with a Bombardier, friends and foes, on a short imitation of the ToME functions the
-- addon calls, for the unit tests. real_world.lua gives the same world on ToME's own code. Both run the
-- same scenarios (cases/talent_behavior.lua), so the imitation can't drift from the game without a test
-- failing.

local engine = require "support.engine"

local function noop() end

-- ToME's damage types: the element each deals, and what it can do to its target.
local damage_types = {
	PHYSICAL = {}, FIRE = {}, COLD = {}, LIGHTNING = {}, ACID = {},
	FIRE_STUN = {"FIRE", "EFF_BURNING_SHOCK", immunity = "stun"},
	ICE_SLOW = {"COLD", "EFF_SLOW"},
	ACID_DISARM = {"ACID", "EFF_DISARMED", immunity = "disarm"},
	LIGHTNING_DAZE = {"LIGHTNING", "EFF_DAZED", immunity = "stun"},
	SPELLKNOCKBACK = {"PHYSICAL", knockback = true},
	FIRE_FRIENDS = {"FIRE"},
	COLDNEVERMOVE = {"COLD", "EFF_FROZEN_FEET", immunity = "pin"},
}

-- ToME's effects that the addon gives, and some for its cleansing talents to find.
local effects = {
	EFF_BURNING_SHOCK = {type = "physical"}, EFF_SLOW = {type = "physical"},
	EFF_DISARMED = {type = "physical"}, EFF_STUNNED = {type = "physical"},
	EFF_DAZED = {type = "physical", activate = function(self, p) self:effectTemporaryValue(p, "never_move", 1) end},
	EFF_FROZEN_FEET = {type = "physical"}, EFF_CORRODE = {type = "physical"},
	EFF_INTIMIDATED = {type = "mental"}, EFF_CONFUSED = {type = "mental"},
	EFF_OFFBALANCE = {type = "other"}, EFF_SPELLSHOCKED = {type = "other"},
	EFF_ICE_ARMOUR = {type = "physical", status = "beneficial"},
	EFF_HEROISM = {type = "mental", status = "beneficial"},
	EFF_EVASION = {type = "physical", status = "beneficial"},
}

local function distance(x1, y1, x2, y2) return math.floor(math.sqrt((x2 - x1)^2 + (y2 - y1)^2) + 0.5) end

local function circle(x, y, radius)
	local grids = {}
	for px = x - radius, x + radius do
		for py = y - radius, y + radius do
			if distance(x, y, px, py) <= radius then
				grids[px] = grids[px] or {}
				grids[px][py] = true
			end
		end
	end
	return grids
end

local function add(a, b, sign)
	if type(b) == "number" then return (a or 0) + sign * b end
	a = a or {}
	for k, v in pairs(b) do a[k] = (a[k] or 0) + sign * v end
	return a
end

return function()
	local world = {talents = {}, effects = {}, trees = {}}
	local Actor, DamageType, Map = {}, {dam_def = {}}, {ACTOR = 100, effects = {}, actors = {}}
	Actor.__index = Actor

	-- Talents and effects have T_ and EFF_ ids, which actors have as fields too.
	local rng = {
		percent = function(chance) return chance > 0 end,
		table = function(t) return t[1], 1 end,
		tableRemove = function(t) return table.remove(t, 1) end,
	}
	local game = {
		level = {map = setmetatable(Map, {__call = function(_, x, y)
			for _, actor in ipairs(Map.actors) do if actor.x == x and actor.y == y then return actor end end
		end})},
		energy_to_act = 1000, logPlayer = noop, logSeen = noop, playSoundNear = noop,
	}
	local core = {
		fov = {distance = distance, circle_grids = circle},
		shader = {active = function() return false end, allow = function() return false end},
	}
	local util = {bound = function(i, min, max) return math.min(math.max(i, min), max) end}
	local tablex = setmetatable({
		clone = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
		keys = function(t) local keys = {} for k in pairs(t) do keys[#keys+1] = k end return keys end,
	}, {__index = table})

	function DamageType.initState(state) return state or {} end
	DamageType.useImplicitCrit = noop
	function DamageType:get(id) return assert(self.dam_def[id], "no damage type "..tostring(id)) end
	function DamageType:newDamageType(def) self.dam_def[def.type], self[def.type] = def, def.type end
	for id, info in pairs(damage_types) do
		DamageType:newDamageType{type = id, name = id, projector = function(src, x, y, _, dam)
			local target = Map(x, y)
			if not target then return 0 end
			if type(dam) == "table" then dam = dam.dam end
			assert(dam > 0, "no damage")
			local element = info[1] or id
			target.hits[element] = (target.hits[element] or 0) + dam
			target.life = target.life - dam
			if info[2] and target:canBe(info.immunity) then target:setEffect(info[2], 3, {}) end
			if info.knockback and target:canBe("knockback") then target:knockback(src.x, src.y, 3) end
			return dam
		end}
	end

	function Map:addEffect(src, x, y, duration, damtype, dam, radius, _, _, _, update, selffire, friendlyfire)
		assert(selffire == 0 and friendlyfire == 0)
		local e = {src = src, x = x, y = y, duration = duration, damtype = damtype, dam = dam, radius = radius}
		e.update = update or noop
		table.insert(self.effects, e)
		return e
	end
	Map.particleEmitter = noop

	local env = engine.env{
		game = game, rng = rng, core = core, util = util, table = tablex, DamageType = DamageType, Map = Map,
		engine = {DamageType = DamageType}, Particles = {new = function(name) return {name} end},
		newDamageType = function(def) DamageType:newDamageType(def) end,
	}

	-- Any numbers will do, as long as they grow with the talent level: the tests aren't about balance.
	local function number(self, t) return 2 + self:getTalentLevel(t) end
	for _, name in ipairs{"combatTalentScale", "combatTalentLimit", "combatTalentSpellDamage"} do Actor[name] = number end
	function Actor:combatScale() return 5 end -- luacheck: ignore 212
	function Actor:combatSpellpower() return 50 end -- luacheck: ignore 212
	function Actor:combatSpellResist() return 0 end -- luacheck: ignore 212
	function Actor:spellCrit(dam) return dam end -- luacheck: ignore 212
	function Actor:damDesc(_, dam) return dam end -- luacheck: ignore 212
	function Actor:checkHit() return true end -- luacheck: ignore 212

	function Actor:getName() return self.name end
	function Actor:attr(name, change)
		if change then self[name] = (self[name] or 0) + change end
		return self[name] and self[name] ~= 0 and self[name] or nil
	end
	function Actor:canBe(what)
		if what == "knockback" and self:attr("never_move") then return false end
		return not (what and self:attr(what.."_immune"))
	end
	function Actor:reactionToward(target) return self.faction == target.faction and 100 or -100 end
	function Actor:getMana() return self.mana end
	function Actor:incMana(mana) self.mana = math.min(self.max_mana, self.mana + mana) end
	function Actor:heal(life) self.life = math.min(self.max_life, self.life + life) end
	function Actor:knockback(x, _, dist) self.x = self.x + (self.x < x and -dist or dist) end
	Actor.addShaderAura, Actor.removeShaderAura, Actor.removeParticles = noop, noop, noop
	function Actor:addParticles(particle) return particle end -- luacheck: ignore 212

	function Actor:addTemporaryValue(name, value)
		self[name] = add(self[name], value, 1)
		return {name, value}
	end
	function Actor:removeTemporaryValue(name, id)
		assert(id[1] == name)
		self[name] = add(self[name], id[2], -1)
	end
	function Actor:effectTemporaryValue(p, name, value)
		p.temporary = p.temporary or {}
		table.insert(p.temporary, self:addTemporaryValue(name, value))
	end
	Actor.talentTemporaryValue = Actor.effectTemporaryValue
	function Actor:removeAll(p) for _, id in ipairs(p.temporary or {}) do self:removeTemporaryValue(id[1], id) end end

	Actor.tempeffect_def = world.effects
	function Actor:hasEffect(id) return self.tmp[id] end
	function Actor:setEffect(id, dur, p)
		local def = assert(world.effects[id], "no such effect")
		assert(dur > 0)
		for k, v in pairs(def.parameters or {}) do if not p[k] then p[k] = v end end
		self:removeEffect(id)
		p.dur, self.tmp[id] = dur, p
		if def.activate then def.activate(self, p) end
	end
	Actor.crossTierEffect = function(self, id) self:setEffect(id, 1, {}) end
	function Actor:removeEffect(id)
		local p = self.tmp[id]
		if not p then return end
		if world.effects[id].deactivate then world.effects[id].deactivate(self, p) end
		self:removeAll(p)
		self.tmp[id] = nil
	end
	function Actor:removeEffectsFilter(_, filter, nb)
		for id in pairs(tablex.clone(self.tmp)) do
			local def = world.effects[id]
			if nb > 0 and def.type == filter.type and (def.status or "detrimental") == filter.status then
				self:removeEffect(id)
				nb = nb - 1
			end
		end
	end
	function Actor:dispel(id)
		if self.sustain_talents[id] then self:useTalent(id) else self:removeEffect(id) end
	end

	function Actor:getTalentFromId(id) return assert(world.talents[id], "no such talent") end
	function Actor:knowTalent(id) return self.talents[id] ~= nil end
	function Actor:getTalentLevelRaw(t) return self.talents[type(t) == "table" and t.id or t] or 0 end
	Actor.getTalentLevel = Actor.getTalentLevelRaw
	function Actor:callTalent(id, name, ...) return world.talents[id][name](self, world.talents[id], ...) end
	function Actor:isTalentActive(id) return self.sustain_talents[id] end
	for _, name in ipairs{"range", "radius", "target"} do
		Actor["getTalent"..name:capitalize()] = function(self, t)
			return type(t[name]) == "function" and t[name](self, t) or t[name]
		end
	end
	function Actor:useTalent(id)
		local t = self:getTalentFromId(id)
		if self.talents_cd[id] then return end
		local active = self.sustain_talents[id]
		if active then
			self:removeAll(active)
			assert(t.deactivate(self, t, active))
			self.sustain_talents[id] = nil
		elseif t.mode == "sustained" then
			for other in pairs(tablex.clone(self.sustain_talents)) do
				if t.sustain_slots and world.talents[other].sustain_slots == t.sustain_slots then self:useTalent(other) end
			end
			self.sustain_talents[id] = assert(t.activate(self, t))
			return true
		elseif not t.action(self, t) then
			return
		end
		self.mana = self.mana - (t.mana or 0)
		self.talents_cd[id] = t.cooldown
		return true
	end

	Actor.forceUseTalent = Actor.useTalent
	function Actor:aiSeeTargetPos(target) return target.x, target.y end -- luacheck: ignore 212
	function Actor:aiCheckSustainedTalent() return true end -- luacheck: ignore 212

	function Actor:getInven(name) return self.inven[name] end
	function Actor:hasAlchemistWeapon()
		local ammo = self.inven.QUIVER[1]
		if ammo and ammo.alchemist_power then return ammo end
	end
	function Actor:removeObject(inven, item) -- luacheck: ignore 212
		local o = inven[item]
		o.count = o.count - 1
		if o.count == 0 then table.remove(inven, item) end
		return o
	end

	-- An open field: a projection stops only at its range.
	function Actor:canProject(tg, x, y)
		local dist = distance(self.x, self.y, x, y)
		if tg.range and dist > tg.range then
			x = math.floor(self.x + (x - self.x) * tg.range / dist)
			y = math.floor(self.y + (y - self.y) * tg.range / dist)
		end
		return true, x, y, x, y
	end
	function Actor:project(tg, x, y, damtype, dam)
		local grids
		local _, tx, ty = self:canProject(tg, x, y)
		if tg.type == "ball" then grids = circle(tx, ty, tg.radius)
		elseif tg.type == "cone" then
			grids = circle(self.x, self.y, tg.radius)
			for px, ys in pairs(grids) do if (px - self.x) * (x - self.x) <= 0 then grids[px] = nil else grids[px] = ys end end
		else grids = {[tx] = {[ty] = true}} end
		for px, ys in pairs(grids) do
			for py in pairs(ys) do
				local target = Map(px, py)
				local friend = target and target ~= self and self:reactionToward(target) >= 0
				if not (target == self and tg.selffire == false) and not (friend and tg.friendlyfire == false)
				and not (target == self and tg.friendlyfire == false) then
					if type(damtype) == "function" then damtype(px, py)
					else DamageType:get(damtype).projector(self, px, py, damtype, dam) end
				end
			end
		end
		return grids
	end
	Actor.projectile = Actor.project -- arrives at once

	function Actor:actBase()
		for _, sustained in ipairs{true, false} do
			for id in pairs(tablex.clone(sustained and self.sustain_talents or self.tmp)) do
				local def = (sustained and world.talents or world.effects)[id]
				if def.callbackOnActBase then def.callbackOnActBase(self, sustained and def or self.tmp[id]) end
			end
		end
		for id, p in pairs(tablex.clone(self.tmp)) do
			if world.effects[id].on_timeout then world.effects[id].on_timeout(self, p) end
			p.dur = p.dur - 1
			if p.dur <= 0 then self:removeEffect(id) end
		end
	end
	function Actor:act()
		for id in pairs(self.sustain_talents) do
			local t = world.talents[id]
			if t.callbackOnAct then t.callbackOnAct(self, t) end
		end
	end

	engine.load("data/damage_types.lua", env)
	env.newEffect = function(def)
		local id = "EFF_"..def.name
		Actor[id], world.effects[id] = id, def
	end
	for id, def in pairs(effects) do Actor[id], world.effects[id] = id, def end
	engine.load("data/timed_effects.lua", env)

	local main_env = {damDesc = function(_, _, dam) return dam end}
	for i = 1, 5 do main_env["spells_req"..i], main_env["spells_req_high"..i] = {}, {} end
	env.Talents = {main_env = main_env, talents_types_def = {}}
	env.newTalentType = function(def) world.trees[def.type] = def end
	env.newTalent = function(def)
		assert(world.trees[def.type[1]], "no such talent tree")
		def.id = "T_"..def.short_name
		Actor[def.id], world.talents[def.id] = def.id, def
	end
	env.load = function(path) engine.load(path, env) end
	engine.load("data/talents/talents.lua", env)

	function world.newActor(props)
		local actor = setmetatable(props, Actor)
		actor.max_life, actor.max_mana = props.max_life or 1000, 1000
		actor.life, actor.mana = props.life or actor.max_life, 1000
		actor.energy, actor.hits, actor.tmp = {value = 1000}, {}, {}
		actor.talents, actor.talents_cd, actor.sustain_talents = {}, {}, {}
		actor.inven = {QUIVER = {}}
		table.insert(Map.actors, actor)
		return actor
	end
	function world.move(actor, x) actor.x = x end
	function world.learn(actor, id, level) actor.talents[id] = level end
	function world.giveGems(actor, count, bomb)
		actor.inven.QUIVER[1] = {alchemist_power = 5, alchemist_bomb = bomb, count = count, getNumber = function(o) return o.count end}
	end
	function world.gems(actor) return actor.inven.QUIVER[1] and actor.inven.QUIVER[1].count or 0 end
	function world.mapEffectsAct()
		for _, e in ipairs(Map.effects) do
			e.update(e)
			e.src:project({type = "ball", radius = e.radius, x = e.x, friendlyfire = false}, e.x, e.y, e.damtype, e.dam)
		end
	end
	return world
end
