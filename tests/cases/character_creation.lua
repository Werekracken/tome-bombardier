-- A new Bombardier, made by ToME's own character creation with its own talents and items. Runs in the
-- integration suite only.

local lu = require "vendor.luaunit"
local real_world = require "support.real_world"

local tests = {}

function tests.test_a_new_bombardier_is_ready_to_throw_bombs()
	local world = real_world()
	lu.assertEquals(world.descriptor("class", "Mage").descriptor_choices.subclass.Bombardier, "allow")
	local class = world.descriptor("subclass", "Bombardier")
	for tree in pairs(class.talents_types) do lu.assertNotNil(world.trees[tree], tree.." isn't a talent tree") end

	local bomber = world.newCharacter(class)
	for id in pairs(class.talents) do lu.assertTrue(bomber:knowTalent(id), id) end
	lu.assertEquals(bomber:getInven("MAINHAND")[1].subtype, "staff")
	lu.assertEquals(bomber:getInven("BODY")[1].subtype, "light")
	lu.assertEquals(#bomber:getInven("INVEN"), 3) -- spare gems to make more ammunition from
	lu.assertTrue(world.gems(bomber) >= 40)

	local foe = world.newActor{name = "foe", faction = "enemies", x = 21, y = 20}
	bomber.getTarget = function() return foe.x, foe.y, foe end
	lu.assertTrue(bomber:useTalent("T_BOMBARDIER_FIRE_INFUSION"))
	bomber.energy.value = 1000
	lu.assertTrue(bomber:useTalent("T_BOMBARDIER_THROW_BOMB"))
	lu.assertTrue(foe.hits.FIRE > 0)
end

return tests
