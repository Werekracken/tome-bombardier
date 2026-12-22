# Testing

How this addon is tested and why. The approach comes from the [Gnomes addon](https://github.com/Werekracken/tome-gnomes/blob/main/TESTING.md), which also explains how to use it in other Tales of Maj'Eyal (ToME) addons.

## Intent

The most coverage and impact from a small number of tests. Each test should protect something that matters to players, ideally several things at once, and cost little to keep up to date. Cover what the addon is for first, then what could spoil a game, such as errors, wasted gems or bombs that hurt friends. Skip rare cases with little effect, and anything another test already covers.

- **Test behavior:** a bomb costs a gem and mana, harms foes with its infusion's element and leaves friends unharmed.
- **Don't test data:** how much damage, how long and how far are balance.
- **Leave to playtesting:** balance, how effects look, and whether enemies use these talents well.

## Running the checks

Run them before committing **and after every ToME update**.

| Check | What it catches | Windows | Linux | CI (Linux) |
|---|---|---|---|---|
| Luacheck | Typos in names, unused code | Yes | Yes | Yes |
| Unit tests | Bugs in the addon's own logic | Yes | Yes | Yes |
| Integration tests | ToME changing something the addon relies on, or the addon naming something ToME doesn't have | Yes, needs ToME | No | No |

### Windows

Install LuaJIT with `winget install DEVCOM.LuaJIT`, and put [`luacheck.exe`](https://github.com/lunarmodules/luacheck/releases) in a folder on your PATH. Then this runs everything:

```powershell
powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
```

The integration tests look for ToME in the default Steam folder. If yours is elsewhere, set `TOME_DIR` to the folder that contains `t-engine.exe`. No DLC is needed. If ToME isn't found, they fail. Without the game, add `-SkipIntegration` to run everything else.

### Linux

Install LuaJIT and Luacheck, for example from your distribution's packages or LuaRocks. Then, from the repo's root folder:

```bash
luacheck .
luajit tests/run.lua unit
```

The integration tests are Windows only: `tests/support/gamecode.lua` uses Windows paths and Windows' own `tar`.

## Approach

**Load the real addon files.** Both suites load the addon through its own `ToME:load` hook, so every file has to load. The addon's code isn't rearranged to suit the tests. In the unit tests, using a global with no stub is an error, not a silent `nil`.

**Use the talents.** `tests/cases/talent_behavior.lua` puts a Bombardier on a small field with a friend on one side and a foe on the other, uses each talent, and looks at who was hit, by what, and what it cost.

**Run the same scenarios twice.** The danger with stubs is that ToME changes, they don't, and the tests keep passing. So the scenarios are written once and run on two worlds:

- `tests/support/simple_world.lua` (unit): a short imitation of ToME's actors, map, damage types and effects.
- `tests/support/real_world.lua` (integration): ToME's own code for these, started without the game by `tests/support/tome.lua`. Display, sound, luck and line of sight (the field is open) stay stubbed.

If the imitation goes stale, the two disagree.

**Create a character with ToME's code.** `tests/cases/character_creation.lua` (integration) applies the class the way ToME's character creation does, then checks its trees, talents and starting items, and throws a bomb.

**Read the game's files, don't start the game.** ToME's archives (`.team`) are zip files. `tests/support/gamecode.lua` reads single files from them with Windows' own `tar`. No game code is copied into this repo.

**Fail quickly and say what broke.** Checks on ToME's text use `gamecode.assertHas`, not LuaUnit's own text checks such as `assertStrContains`. Those put the whole file in the failure message and can take minutes to report it. No test here searches ToME's text yet, because running its code tells more.

## Decisions

| Decision | Why |
|---|---|
| LuaJIT, not Lua 5.3 or later | ToME embeds LuaJIT 2.0.2 (Lua 5.1). Lua 5.3 and later accept code that breaks in the game. |
| LuaUnit, not busted | LuaUnit is one Lua file, kept in `tests/vendor`. busted needs LuaRocks and compiled modules, which is awkward on Windows. |
| Integration tests don't run on CI | They need ToME, which can't be put on a public server. |
| Integration tests fail, not skip, when ToME isn't found | A check that quietly didn't run looks the same as one that passed. |
| Luck always favors the attacker | Every effect that can land does, so results don't vary. |
| `tests/`, `Tools/` and this file stay out of the released addon | Players don't need them. ToME loads only `init.lua`, `data`, `hooks` and `overload`, so copy just those. |

## Adding a test

1. Add a scenario to `tests/cases/talent_behavior.lua`, and it runs in both suites. For what a new character starts with, add to `tests/cases/character_creation.lua`. Put a new test file in `tests/cases`, say at the top which suites it runs in, and add it to them in `tests/run.lua`.
2. If it needs a new stub, keep it to a few lines. If it needs another of ToME's talent files, add that to the list in `tests/support/tome.lua`. To check ToME's text instead, use `gamecode.assertHas`.
3. **Break the addon on purpose and check that the test fails.** For a bug fix, check that it fails without the fix.

If an integration test fails after a ToME update and the same unit test passes, ToME's code no longer behaves like the imitation, or now uses something the tests don't stub. Fix the addon and its stub together, then playtest that feature.
