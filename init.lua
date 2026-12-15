long_name = "Class: Bombardier"
short_name = "bombardier"
for_module = "tome"
version = {1,7,6}
addon_version = {1,0,2}
weight = 2000
author = {"Werekracken"}
tags = {"bombardier", "Bombardier", "alchemist", "Alchemist", "class", "Class"}
homepage = "https://te4.org/user/102798/addons"
description = [[
A new Bombardier class which is a variant of the Alchemist. Bombardiers forgo using a golem in order to focus more on the effects of their bombs and their own combat viability.

[Github](https://github.com/Werekracken/tome-bombardier)
[Download](https://te4.org/games/addons/tome/bombardier)
[Forum](https://forums.te4.org/viewtopic.php?f=50&t=53176)

- No golem.
- Bombs never hurt self or allies.
- Flame bombs can stun, Ice bombs can slow and freeze, Acid bombs can disarm, and Lightning bombs can daze.
- Alchemy infusion sustain cooldowns are reduced to 10 and the usage speed made instant to encourage switching.
- The second talent in each alchemy tree is now a passive bomb effect that buffs self and allies or, in the case of the Explosives tree, debuffs enemies. The Smoke Bomb talent from the flame-alchemy tree was removed for one of these passive bomb effects.

Generic talents

- technique/combat-training
- spell/stone-alchemy
- spell/staff-combat
- cunning/survival (locked)
- spell/aegis (locked)
- spell/conveyance (locked)

Class talents

- cunning/tactical
- cunning/trapping
- spell/enhancement
- spell/explosives -- Bombardier's version of Alchemist's Explosive Admixtures
- spell/flame-alchemy -- Bombardier's version of Alchemist's Fire Alchemy
- spell/ice-alchemy -- Bombardier's version of Alchemist's Frost Alchemy
- cunning/artifice (locked)
- spell/caustic-alchemy (locked) -- Bombardier's version of Alchemist's Acid Alchemy
- spell/lightning-alchemy (locked) -- Bombardier's version of Alchemist's Energy Alchemy

## Changelog

- v1.0.0 Initial release.
- v1.0.1 Fix Flash Freeze.
- v1.0.2 Updated for ToME 1.7.6. Living Lightning now strikes only foes within its shown range, which now matches the 1.7.6 Alchemist version (3 to 5 tiles); before, it struck foes up to 6 tiles away. Thunderclap's daze now checks stun immunity instead of disarm immunity. The Dynamic Recharge effect now shows its icon. Dissolving Acid removes effects the way the 1.7.6 Alchemist version does. Fixed typos in several talent descriptions. Fire Storm now deals 20 to 175 damage per turn and can crit, and Ice Core grants 8% to 25% cold affinity, as in the 1.7.6 Alchemist versions. Caustic Mire's accuracy, armor and defense reductions now scale with Spellpower instead of Mindpower, and are resisted with Spellpower. Caustic Cleanse now lasts the number of turns its tooltip shows; before, turns in which it removed an ailment did not count.
]]
overload = true
superload = false
hooks = true
data = true
