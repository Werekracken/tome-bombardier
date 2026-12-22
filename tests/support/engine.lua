-- The few pieces of ToME that the addon's files need in order to load outside the game.
-- Keep it small: if a stub needs ToME's own rules to be useful, test against the real game code
-- instead (see gamecode.lua). A short imitation of those rules is fine when the same tests also run on
-- ToME's own code (see simple_world.lua).

local M = {}

-- ToME adds these to strings. The real tformat also translates.
string.tformat = string.format -- luacheck: ignore 122 142 143
function string.capitalize(s) return s:sub(1, 1):upper()..s:sub(2) end -- luacheck: ignore 122 142 143

--- An environment for addon files. Using a global that is neither standard Lua nor in stubs is an
-- error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	stubs._t = stubs._t or function(s) return s end
	stubs.print = function() end -- the addon prints to the game's log
	return setmetatable(stubs, {__index = function(_, name)
		local value = _G[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 2) end
		return value
	end})
end

--- Run one of the addon's files in env. ToME mounts the data folder as /data-bombardier/.
function M.load(path, env, ...)
	return setfenv(assert(loadfile((path:gsub("^/data%-bombardier/", "data/")))), env)(...)
end

--- A stand-in for require that only knows the given modules.
function M.requirer(modules)
	return function(name)
		return modules[name] or error("module '"..name.."' not found (no stub)", 2)
	end
end

return M
