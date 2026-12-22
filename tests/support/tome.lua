-- Starts ToME's own Lua code outside the game, for the integration tests: its classes, talents, damage
-- types, effects and items, read from the installed game, then the addon on top through its own hook, in
-- the order the game does it. Only what's written in C is stubbed: display, sound, and the field of view.

local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"

local function noop() end

-- Of ToME's hundreds of talent files, those that define what the addon uses. The others, which are
-- skipped, would take most of the time.
local talent_files = {
	["misc/misc.lua"] = true, ["misc/objects.lua"] = true, ["techniques/techniques.lua"] = true, ["techniques/combat-training.lua"] = true,
	["cunning/cunning.lua"] = true, ["spells/spells.lua"] = true, ["spells/stone-alchemy.lua"] = true,
}

-- Stands in for display code: any field, call or arithmetic on it gives itself.
local anything = {}
do
	local function self() return anything end
	setmetatable(anything, {
		__index = self, __call = self, __newindex = noop, __mul = self, __add = self, __sub = self,
		__div = self, __pow = self, __unm = self, __metatable = anything,
	})
end
local function isDisplay(module)
	return module:find("[dD]ialog") or module:find("^engine%.ui%.") or module == "engine.Shader"
		or module == "engine.Tiles" or module == "engine.Chat" or module == "engine.Savefile"
end

-- Field of view on an open field with no walls.
local function newFov()
	local fov = {newCache = function() return anything end}
	function fov.distance(x1, y1, x2, y2) return math.floor(math.sqrt((x2 - x1)^2 + (y2 - y1)^2) + 0.5) end
	local function each(x, y, w, h, radius, apply, inside)
		for px = math.max(0, x - radius), math.min(w - 1, x + radius) do
			for py = math.max(0, y - radius), math.min(h - 1, y + radius) do
				if fov.distance(x, y, px, py) <= radius and inside(px, py) then apply(nil, px, py) end
			end
		end
	end
	function fov.calc_circle(x, y, w, h, radius, _, apply)
		each(x, y, w, h, radius, apply, function() return true end)
	end
	function fov.calc_beam_any_angle(x, y, w, h, radius, angle, _, _, dx, dy, _, apply)
		each(x, y, w, h, radius, apply, function(px, py)
			local off = math.abs(math.deg(math.atan2(py - y, px - x) - math.atan2(dy, dx))) % 360
			return (px ~= x or py ~= y) and math.min(off, 360 - off) <= angle / 2
		end)
	end
	function fov.line_base(x1, y1, x2, y2, _, _, start_at_end)
		local steps, i = math.max(math.abs(x2 - x1), math.abs(y2 - y1)), 0
		if start_at_end then i = steps end
		return {step = function(_, past_end)
			i = i + 1
			if i > steps and not past_end then return end
			return math.floor(x1 + (x2 - x1) * i / steps + 0.5), math.floor(y1 + (y2 - y1) * i / steps + 0.5)
		end}
	end
	return fov
end

local function boot(rng)
	local G = setmetatable({}, {__index = _G}) -- the globals ToME sees, kept apart from the tests' own
	local loaded = {lpeg = anything}
	local files = {}
	for _, archive in ipairs{"tome", "gfx"} do
		for path in gamecode.list(archive):gmatch("[^\n]+") do files["/"..path] = true end
	end

	G._G, G.rng, G.print = G, rng, noop
	G.table, G.math = setmetatable({}, {__index = table}), setmetatable({}, {__index = math})
	G.package = {loaded = loaded, seeall = noop}
	G.__uids, G.__class_module = {}, true -- set by the engine before it loads anything else
	G.config = {settings = {tome = {smooth_move = 0}}}
	G.fs = {exists = function(path) return files[path] end, list = function() return {} end, getRealPath = noop}
	G.core = {
		display = anything, map = anything, game = {getTime = function() return 0 end}, fov = newFov(),
		shader = {active = function() return false end, allow = function() return false end},
	}

	function G.loadfile(path)
		-- ToME mounts the addon's folders under these names.
		local addon_path, is_addon = path:gsub("^/(%a+)([-/])bombardier/", "%1/")
		if is_addon > 0 then return setfenv(assert(loadfile(addon_path)), G) end
		local talent_file = path:match("^/data/talents/(.*)")
		if talent_file and not talent_files[talent_file] then return noop end
		path = path:gsub("^/", "")
		local text = path:find("^engine/") and gamecode.engine(path) or gamecode.tome(path)
		return setfenv(assert(loadstring(text, "@/"..path)), G)
	end
	function G.loadstring(...) return setfenv(assert(loadstring(...)), G) end
	function G.dofile(path) return G.loadfile(path)() end

	-- Lua's own module() would put ToME's classes among the tests' globals.
	function G.module(name, ...)
		local class, parent = {_NAME = name}, G
		class._M = class
		for part in name:gmatch("([^.]+)%.") do
			parent[part] = rawget(parent, part) or {}
			parent = parent[part]
		end
		parent[name:match("[^.]*$")], loaded[name] = class, class
		for _, option in ipairs{...} do option(class) end
		setfenv(2, setmetatable({}, {__newindex = class, __index = function(_, k)
			local v = rawget(class, k)
			if v == nil then return G[k] end
			return v
		end}))
	end
	function G.require(name)
		if not loaded[name] then
			local module = isDisplay(name) and anything or G.loadfile(name:gsub("%.", "/")..".lua")(name)
			loaded[name] = module or loaded[name] or true
		end
		return loaded[name]
	end

	G.dofile("/engine/utils.lua")
	function G.string.toTString(s) return {s} end -- only splits text into colors for display
	G.dofile("/engine/colors.lua")
	G.require "engine.class"
	G.require("engine.I18N"):setLocale("en_US")
	-- Particles are display code, but asking for some that don't exist is an error in the game.
	G.require("engine.Particles").new = function(name)
		assert(files["/data/gfx/particles/"..name..".lua"], "ToME has no particles called "..name)
		return {shiftCustom = noop, dieDisplay = noop}
	end
	return G
end

-- What ToME's mod/load.lua does, as far as it matters here. Runs with ToME's globals.
local function load()
	-- luacheck: push ignore 111 112 113 143
	dofile("/engine/resolvers.lua")
	dofile("/mod/resolvers.lua")
	local defs = {
		ActorInventory = require "engine.interface.ActorInventory", ActorStats = require "engine.interface.ActorStats",
	}
	for statement in gamecode.tome("mod/load.lua"):gmatch("\n(Actor%a+:define%u%l+%b())") do
		local class = defs[statement:match("^%a+")]
		if class then setfenv(assert(loadstring(statement)), setmetatable(defs, {__index = _G}))() end
	end
	require("engine.DamageType"):loadDefinition("/data/damage_types.lua")
	require("engine.interface.ActorTalents"):loadDefinition("/data/talents.lua")
	require("engine.interface.ActorTemporaryEffects"):loadDefinition("/data/timed_effects.lua")
	dofile("/data/resources.lua")

	-- ToME's own mages name talents from the files that weren't loaded.
	local Birther = require "engine.Birther"
	Birther:loadDefinition("/data/birth/classes/mage.lua", setmetatable({
		ActorTalents = setmetatable({}, {__index = function(_, id) return id end}),
		newBirthDescriptor = function(def) Birther:newBirthDescriptor(def) end,
	}, {__index = _G}))

	assert(loadfile("/hooks/bombardier/load.lua"))()
	class:triggerHook{"ToME:load"}

	require("mod.class.interface.ActorAI").AI_InitializeData()
	require "mod.class.Actor" -- copies the talent and effect ids, so it has to come last
	require "mod.class.Object"
	local Map = require "engine.Map"
	Map.viewport = {width = 0, height = 0, mwidth = 0, mheight = 0}
	Map.tile_w, Map.tile_h, Map.zoom, Map.display_x, Map.display_y = 1, 1, 1, 0, 0
	-- luacheck: pop
end

local G, boot_error, dice

--- ToME's globals, with the addon loaded. rng is ToME's random number generator from then on.
return function(rng)
	gamecode.need("gfx")
	if boot_error then lu.fail(boot_error) end
	dice = rng
	if not G then
		G = boot(setmetatable({}, {__index = function(_, name) return dice[name] end}))
		-- Starting takes a while, so do it once, even if it fails.
		local ok, err = xpcall(setfenv(load, setmetatable({gamecode = gamecode}, {__index = G})), debug.traceback)
		if not ok then boot_error = err lu.fail(err) end
	end
	return G
end
