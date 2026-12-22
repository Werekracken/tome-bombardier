-- The addon loads: init.lua turns on its parts, its hook loads its data, and players can pick the class.
-- Runs in the unit suite. The integration suite loads all of it into ToME's own code.

local lu = require "vendor.luaunit"
local engine = require "support.engine"
local simple_world = require "support.simple_world"

local tests = {}

function tests.test_every_part_of_the_addon_is_turned_on_and_loaded()
	local init = engine.env{}
	engine.load("init.lua", init)
	-- ToME ignores a folder that init.lua doesn't turn on, without any error.
	for _, part in ipairs{"data", "hooks", "overload"} do
		lu.assertTrue(rawget(init, part), part.." isn't turned on in init.lua")
	end
	lu.assertEquals(init.short_name, "bombardier") -- ToME mounts the data folder as /data-<short_name>/

	local hooks, loaded = {}, {}
	local function loader() return {loadDefinition = function(_, path) loaded[path] = true end} end
	engine.load("hooks/load.lua", engine.env{
		require = engine.requirer{
			["engine.class"] = {bindHook = function(_, name, f) hooks[name] = f end},
			["engine.Birther"] = loader(),
			["engine.DamageType"] = loader(),
			["engine.interface.ActorTalents"] = loader(),
			["engine.interface.ActorTemporaryEffects"] = loader(),
		},
	})
	lu.assertNotNil(hooks["ToME:load"], "nothing is hooked to ToME:load")
	hooks["ToME:load"]()
	-- The other tests load these same files.
	lu.assertEquals(loaded, {
		["/data-bombardier/damage_types.lua"] = true, ["/data-bombardier/talents/talents.lua"] = true,
		["/data-bombardier/timed_effects.lua"] = true, ["/data-bombardier/birth/mage.lua"] = true,
	})
end

function tests.test_players_can_pick_the_class_and_learn_all_its_talents()
	local world = simple_world()
	local mage, class = {descriptor_choices = {subclass = {}}}, nil
	engine.load("data/birth/mage.lua", engine.env{
		getBirthDescriptor = function(type, name) return type == "class" and name == "Mage" and mage or nil end,
		newBirthDescriptor = function(def) class = def end,
		-- The integration tests check that ToME's own talents exist.
		ActorTalents = setmetatable({}, {__index = function(_, id)
			return (world.talents[id] or not id:find("BOMBARDIER")) and id or nil
		end}),
		resolvers = setmetatable({}, {__index = function() return function() return {} end end}),
	})
	lu.assertEquals({class.type, class.name}, {"subclass", "Bombardier"})
	lu.assertEquals(mage.descriptor_choices.subclass.Bombardier, "allow")
	lu.assertEquals(class.talents.T_BOMBARDIER_THROW_BOMB, 1)
	for tree in pairs(world.trees) do lu.assertNotNil(class.talents_types[tree], tree) end
end

function tests.test_every_talent_and_effect_has_an_icon()
	local world = simple_world()
	local function assertIcon(image, id)
		local file = io.open("overload/data/gfx/"..image, "rb")
		lu.assertNotNil(file, id.." has no icon at "..image)
		file:close()
	end
	for id, t in pairs(world.talents) do assertIcon("talents/"..t.short_name:lower()..".png", id) end
	for id, effect in pairs(world.effects) do if id:find("BOMBARDIER") then assertIcon(effect.image, id) end end
end

return tests
