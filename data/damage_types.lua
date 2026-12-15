-- Same as the game's ACID_CORRODE, but the corrode effect is resisted with
-- Spellpower instead of Mindpower, so Caustic Mire scales like the rest of the
-- Bombardier's spells.
newDamageType{
	name = _t("corrosive acid", "damage type"), type = "BOMBARDIER_ACID_CORRODE", text_color = "#GREEN#",
	projector = function(src, x, y, type, dam, state)
		state = DamageType.initState(state)
		DamageType.useImplicitCrit(src, state)
		if _G.type(dam) == "number" then dam = {dur = 4, armor = dam/2, defense = dam/2, dam = dam, atk=dam/2} end
		local target = game.level.map(x, y, Map.ACTOR)
		if target then
			DamageType:get(DamageType.ACID).projector(src, x, y, DamageType.ACID, dam.dam, state)
			target:setEffect(target.EFF_CORRODE, dam.dur, {atk=dam.atk, armor=dam.armor, defense=dam.defense, apply_power=src:combatSpellpower()})
		end
	end,
}
