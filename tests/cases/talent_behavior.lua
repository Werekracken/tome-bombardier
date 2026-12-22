-- The Bombardier's talents, used the way a player would, with friends and foes around. Runs in both
-- suites: on an imitation of ToME's code (unit) and on ToME's own (integration).

local lu = require "vendor.luaunit"

-- Each infusion: the element it adds, what its bombs can do to foes, and the coating they leave on friends.
local infusions = {
	{"FIRE", "T_BOMBARDIER_FIRE_INFUSION", "EFF_BURNING_SHOCK", "T_BOMBARDIER_FIRE_POWER", "EFF_BOMBARDIER_FIRE_POWER"},
	{"COLD", "T_BOMBARDIER_FROST_INFUSION", "EFF_SLOW", "T_BOMBARDIER_ICE_ARMOUR", "EFF_ICE_ARMOUR"},
	{"ACID", "T_BOMBARDIER_ACID_INFUSION", "EFF_DISARMED", "T_BOMBARDIER_CAUSTIC_CLEANSE", "EFF_BOMBARDIER_CAUSTIC_CLEANSE"},
	{"LIGHTNING", "T_BOMBARDIER_LIGHTNING_INFUSION", "EFF_DAZED", "T_BOMBARDIER_DYNAMIC_RECHARGE", "EFF_BOMBARDIER_DYNAMIC_RECHARGE"},
}

-- newWorld is one of simple_world.lua or real_world.lua.
return function(newWorld)
	local tests = {}
	local world, bomber, friend, foe

	local function newActor(name, faction, x, y) return world.newActor{name = name, faction = faction, x = x, y = y} end

	-- A Bombardier who aims at the foe next to them, with a friend on the other side.
	function tests.setUp()
		world = newWorld()
		bomber = newActor("bomber", "players", 20, 20)
		friend = newActor("friend", "players", 19, 20)
		foe = newActor("foe", "enemies", 21, 20)
		bomber.getTarget = function() return foe.x, foe.y, foe end
		world.giveGems(bomber, 10)
		world.learn(bomber, "T_BOMBARDIER_EXPLOSION_EXPERT", 5) -- blasts reach everyone here
	end

	local function use(id)
		if not bomber:knowTalent(id) then world.learn(bomber, id, 5) end
		bomber.energy.value = 1000 -- a new turn
		return bomber:useTalent(id)
	end

	local function assertFriendsUnharmed()
		for _, actor in ipairs{bomber, friend} do
			lu.assertEquals(actor.hits, {}, actor.name)
			lu.assertEquals(actor.life, actor.max_life, actor.name)
		end
	end

	function tests.test_a_bomb_costs_a_gem_and_mana_and_harms_only_foes()
		world.learn(bomber, "T_BOMBARDIER_CONCUSSIVE_BLAST", 5)
		lu.assertTrue(use("T_BOMBARDIER_THROW_BOMB"))
		lu.assertEquals(world.gems(bomber), 9)
		lu.assertTrue(bomber:getMana() < bomber.max_mana)
		lu.assertTrue(foe.hits.PHYSICAL > 0)
		lu.assertTrue(foe.life < foe.max_life)
		lu.assertNotNil(foe:hasEffect("EFF_INTIMIDATED"))
		lu.assertNil(friend:hasEffect("EFF_INTIMIDATED"))
		assertFriendsUnharmed()
	end

	function tests.test_each_infusion_changes_bombs_and_melee_attacks_and_coats_friends()
		for i, infusion in ipairs(infusions) do
			tests.setUp()
			local element, sustain, affliction, passive, coating = unpack(infusion)
			world.learn(bomber, passive, 5)
			use(sustain)
			lu.assertTrue(bomber.inc_damage[element] > 0, element)
			lu.assertTrue(bomber.melee_project[element] > 0, element)

			lu.assertTrue(use("T_BOMBARDIER_THROW_BOMB"))
			lu.assertTrue(foe.hits[element] > 0, element)
			lu.assertNotNil(foe:hasEffect(affliction), affliction)
			lu.assertNil(foe:hasEffect(coating), coating)
			lu.assertNotNil(bomber:hasEffect(coating), coating)
			lu.assertNotNil(friend:hasEffect(coating), coating)
			assertFriendsUnharmed()

			-- Another infusion takes its place, bonuses and all.
			use(infusions[i % #infusions + 1][2])
			lu.assertNil(bomber:isTalentActive(sustain))
			lu.assertEquals(bomber.inc_damage[element] or 0, 0, element)
			lu.assertEquals(bomber.melee_project[element] or 0, 0, element)
		end
	end

	function tests.test_nothing_is_spent_when_a_gem_talent_cannot_be_used()
		local function assertNothingSpent(id, gems)
			world.giveGems(bomber, 1)
			if gems == 0 then bomber:removeObject(bomber:getInven("QUIVER"), 1) end
			lu.assertFalse(use(id) and true or false, id)
			lu.assertEquals(world.gems(bomber), gems, id)
			lu.assertEquals(bomber:getMana(), bomber.max_mana, id)
			lu.assertNil(bomber.talents_cd[id], id)
		end
		for _, id in ipairs{"T_BOMBARDIER_THROW_BOMB", "T_BOMBARDIER_SHOCKWAVE_BOMB", "T_BOMBARDIER_THUNDERCLAP"} do
			assertNothingSpent(id, 0)
		end
		assertNothingSpent("T_BOMBARDIER_SHOCKWAVE_BOMB", 1) -- needs two
		bomber.getTarget = function() end -- the player changes their mind
		assertNothingSpent("T_BOMBARDIER_THROW_BOMB", 1)
		assertNothingSpent("T_BOMBARDIER_THUNDERCLAP", 1)
	end

	function tests.test_bombs_have_the_effects_of_their_gem()
		for id, gems in pairs{T_BOMBARDIER_THROW_BOMB = 1, T_BOMBARDIER_SHOCKWAVE_BOMB = 2} do
			tests.setUp()
			foe.knockback_immune = 1 -- a knocked back foe has left the tile by the time the gem's own damage lands
			world.giveGems(bomber, 10, {
				splash = {type = "ACID", dam = 5}, stun = {chance = 10, dur = 3}, daze = {chance = 10, dur = 3},
				leech = 10, mana = 1000, power = 10, range = 2,
			})
			bomber.life = 500
			lu.assertTrue(use(id), id)
			lu.assertEquals(world.gems(bomber), 10 - gems, id)
			lu.assertTrue(foe.hits.PHYSICAL > 0, id)
			lu.assertTrue(foe.hits.ACID > 0, id)
			lu.assertNotNil(foe:hasEffect("EFF_STUNNED"), id)
			lu.assertNotNil(foe:hasEffect("EFF_DAZED"), id)
			lu.assertTrue(bomber.life > 500, id)
			lu.assertEquals(friend.hits, {}, id)
		end
	end

	function tests.test_the_other_attacks_hit_foes_and_leave_friends_alone()
		for id, expected in pairs{
			T_BOMBARDIER_SHOCKWAVE_BOMB = {"PHYSICAL", knockback = true},
			T_BOMBARDIER_FLASH_FREEZE = {"COLD", "EFF_FROZEN_FEET"},
			T_BOMBARDIER_THUNDERCLAP = {"LIGHTNING", "EFF_DAZED", knockback = true},
			T_BOMBARDIER_DISSOLVING_ACID = {"ACID"},
		} do
			tests.setUp()
			lu.assertTrue(use(id), id)
			lu.assertTrue(foe.hits[expected[1]] > 0, id)
			if expected[2] then lu.assertNotNil(foe:hasEffect(expected[2]), id) end
			lu.assertEquals(foe.x > 21, expected.knockback or false, id)
			assertFriendsUnharmed()
		end
	end

	function tests.test_thunderclap_only_knocks_back_foes_immune_to_stuns()
		foe.stun_immune = 1
		use("T_BOMBARDIER_THUNDERCLAP")
		lu.assertTrue(foe.hits.LIGHTNING > 0)
		lu.assertNil(foe:hasEffect("EFF_DAZED"))
		lu.assertTrue(foe.x > 21, "not knocked back")
	end

	function tests.test_lasting_areas_harm_only_foes()
		lu.assertTrue(use("T_BOMBARDIER_CAUSTIC_MIRE"))
		world.mapEffectsAct()
		lu.assertTrue(foe.hits.ACID > 0)
		lu.assertNotNil(foe:hasEffect("EFF_CORRODE"))
		assertFriendsUnharmed()

		-- The storm follows the caster to someone who was out of its reach.
		local distant = newActor("distant foe", "enemies", 30, 20)
		lu.assertTrue(use("T_BOMBARDIER_FIRE_STORM"))
		world.mapEffectsAct()
		lu.assertTrue(foe.hits.FIRE > 0)
		lu.assertNil(distant.hits.FIRE)
		world.move(bomber, 28)
		world.mapEffectsAct()
		world.mapEffectsAct()
		lu.assertTrue(distant.hits.FIRE > 0)
		assertFriendsUnharmed()
	end

	function tests.test_dissolving_acid_strips_only_what_it_should()
		local kept = {"EFF_BOMBARDIER_FIRE_POWER", "EFF_CONFUSED"} -- magical, and harmful
		-- A mental sustain, and one that isn't.
		local mental = world.talents.T_BOMBARDIER_BODY_OF_ICE
		for _, id in ipairs{mental.id, "T_BOMBARDIER_FIRE_INFUSION"} do
			world.learn(foe, id, 1)
			foe.energy.value = 1000
			lu.assertTrue(foe:useTalent(id), id)
		end
		for _, id in ipairs{"EFF_HEROISM", "EFF_EVASION", unpack(kept)} do foe:setEffect(id, 10, {}) end
		mental.is_mind = true
		lu.assertTrue(use("T_BOMBARDIER_DISSOLVING_ACID"))
		mental.is_mind = nil
		lu.assertNil(foe:isTalentActive(mental.id))
		lu.assertNotNil(foe:isTalentActive("T_BOMBARDIER_FIRE_INFUSION"))
		lu.assertNil(foe:hasEffect("EFF_HEROISM"))
		lu.assertNil(foe:hasEffect("EFF_EVASION"))
		for _, id in ipairs(kept) do lu.assertNotNil(foe:hasEffect(id), id) end
	end

	function tests.test_auras_strike_foes_within_range_each_turn()
		for id, element in pairs{T_BOMBARDIER_BODY_OF_FIRE = "FIRE", T_BOMBARDIER_LIVING_LIGHTNING = "LIGHTNING"} do
			tests.setUp()
			lu.assertTrue(use(id), id)
			bomber:actBase()
			lu.assertTrue(foe.hits[element] > 0, id)
			assertFriendsUnharmed()

			local t = world.talents[id]
			world.move(foe, 21 + bomber:getTalentRange(t)) -- just out of reach
			foe.hits = {}
			bomber:actBase()
			lu.assertEquals(foe.hits, {}, id)
		end
	end

	function tests.test_body_of_fire_goes_out_when_mana_runs_out()
		use("T_BOMBARDIER_BODY_OF_FIRE")
		bomber.mana, bomber.mana_regen = 0, 0
		bomber:actBase()
		lu.assertNil(bomber:isTalentActive("T_BOMBARDIER_BODY_OF_FIRE"))
	end

	-- Random bosses can have these talents. ToME asks a talent how useful it is before an enemy uses it.
	function tests.test_enemies_can_judge_their_use()
		local bomb = world.talents.T_BOMBARDIER_THROW_BOMB
		local value = bomb.tactical.ATTACKAREA or bomb.tactical.attackarea -- ToME makes them lower case
		lu.assertEquals(value(bomber, bomb), {PHYSICAL = 2})
		for _, infusion in ipairs(infusions) do
			use(infusion[2])
			lu.assertEquals(value(bomber, bomb), {[infusion[1]] = 2})
		end

		local aura = world.talents.T_BOMBARDIER_BODY_OF_FIRE
		world.learn(bomber, aura.id, 5)
		bomber.ai_state, bomber.ai_target = {}, {}
		lu.assertFalse(aura.on_pre_use_ai(bomber, aura) and true or false) -- nobody to burn
		bomber.ai_target.actor = foe
		lu.assertTrue(aura.on_pre_use_ai(bomber, aura) and true or false)
	end

	function tests.test_living_lightning_speeds_up_after_heavy_damage()
		use("T_BOMBARDIER_LIVING_LIGHTNING")
		local function energyGained(lost)
			bomber.life = bomber.life - lost
			local before = 1000
			bomber.energy.value = before
			bomber:act()
			return bomber.energy.value - before
		end
		lu.assertEquals(energyGained(100), 0)
		lu.assertTrue(energyGained(300) > 0)
		lu.assertEquals(energyGained(0), 0) -- only once
	end

	function tests.test_sustains_leave_nothing_behind_when_turned_off()
		local bonuses = {
			"inc_damage", "melee_project", "resists", "on_melee_hit", "damage_affinity", "ignore_direct_crits", "movement_speed",
		}
		local function total()
			local sum = 0
			for _, name in ipairs(bonuses) do
				local value = bomber[name] or 0
				if type(value) == "number" then value = {value} end
				for _, v in pairs(value) do sum = sum + v end
			end
			return sum
		end
		for id, t in pairs(world.talents) do
			if id:find("^T_BOMBARDIER_") and t.mode == "sustained" then
				tests.setUp()
				local before = total()
				lu.assertTrue(use(id) , id)
				lu.assertTrue(total() > before, id)
				bomber.talents_cd = {}
				lu.assertTrue(use(id) , id)
				lu.assertAlmostEquals(total(), before, 1e-6, id)
			end
		end
	end

	function tests.test_coatings_do_their_job_and_wear_off()
		friend:setEffect("EFF_BOMBARDIER_FIRE_POWER", 1, {penetration = 20, crit = 5})
		lu.assertEquals(friend.resists_pen.all, 20)
		lu.assertEquals({friend.combat_physcrit, friend.combat_spellcrit, friend.combat_mindcrit}, {5, 5, 5})

		-- One harmful physical effect at once and one each turn. Others stay.
		for _, id in ipairs{"EFF_STUNNED", "EFF_DISARMED", "EFF_CONFUSED", "EFF_EVASION"} do friend:setEffect(id, 10, {}) end
		local function ailments()
			return (friend:hasEffect("EFF_STUNNED") and 1 or 0) + (friend:hasEffect("EFF_DISARMED") and 1 or 0)
		end
		friend:setEffect("EFF_BOMBARDIER_CAUSTIC_CLEANSE", 2, {resist = 10})
		lu.assertEquals(friend.resists.PHYSICAL, 10)
		lu.assertEquals(ailments(), 1)

		friend.talents_cd = {T_BOMBARDIER_THROW_BOMB = 5, T_BOMBARDIER_FIRE_STORM = 1}
		friend:setEffect("EFF_BOMBARDIER_DYNAMIC_RECHARGE", 2, {chance = 50})
		friend:actBase()
		lu.assertEquals(ailments(), 0)
		lu.assertNotNil(friend:hasEffect("EFF_CONFUSED"))
		lu.assertNotNil(friend:hasEffect("EFF_EVASION"))
		lu.assertTrue(friend.talents_cd.T_BOMBARDIER_THROW_BOMB <= 4)
		lu.assertNil(friend.talents_cd.T_BOMBARDIER_FIRE_STORM)

		for _ = 1, 3 do friend:actBase() end
		for _, name in ipairs{"FIRE_POWER", "CAUSTIC_CLEANSE", "DYNAMIC_RECHARGE"} do
			lu.assertNil(friend:hasEffect("EFF_BOMBARDIER_"..name), name)
		end
		lu.assertEquals({friend.resists_pen.all or 0, friend.combat_spellcrit, friend.resists.PHYSICAL or 0}, {0, 0, 0})
	end

	function tests.test_every_description_can_be_built()
		local count = 0
		for id, t in pairs(world.talents) do
			if id:find("^T_BOMBARDIER_") then
				count = count + 1
				world.giveGems(bomber, 1)
				lu.assertIsString((t.info(bomber, t)), id) -- before learning it, as on the levelup screen
				world.learn(bomber, id, 5)
				lu.assertIsString((t.info(bomber, t)), id)
				bomber:removeObject(bomber:getInven("QUIVER"), 1)
				lu.assertIsString((t.info(bomber, t)), id)
			end
		end
		lu.assertEquals(count, 20)
		for _, name in ipairs{"FIRE_POWER", "CAUSTIC_CLEANSE", "DYNAMIC_RECHARGE"} do
			local effect = world.effects["EFF_BOMBARDIER_"..name]
			lu.assertIsString((effect.long_desc(bomber, effect.parameters)), name)
		end
	end

	return tests
end
