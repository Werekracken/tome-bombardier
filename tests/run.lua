-- Runs the tests: luajit tests/run.lua [unit|integration] [LuaUnit options]
-- With no suite named, runs both. Run it from the repo root. See TESTING.md.

package.path = "./tests/?.lua;"..package.path
local lu = require "vendor.luaunit"

-- talent_behavior runs in both suites: on an imitation of ToME's code, and on ToME's own.
local talent_behavior = require "cases.talent_behavior"
local suites = {
	unit = {
		loading = require "cases.loading",
		talent_behavior = talent_behavior(require "support.simple_world"),
	},
	integration = {
		character_creation = require "cases.character_creation",
		talent_behavior = talent_behavior(require "support.real_world"),
	},
}

-- LuaUnit reads its own options from arg, so take the suite name out of it.
local names = {"unit", "integration"}
if suites[arg[1]] then names = {table.remove(arg, 1)} end

for _, suite in ipairs(names) do
	for name, tests in pairs(suites[suite]) do
		_G["Test_"..suite.."_"..name] = tests -- LuaUnit finds tests as globals named Test...
	end
end

os.exit(lu.LuaUnit.run())
