// Non-attack skill cursor mapping:
// Preserves any skill's explicit custom cursor (Bandage, Drink, Rotation, etc.), keeps the
// Attack sword cursor for attack skills, uses Boot for movement/repositioning skills, and
// uses the Give (open hand) cursor for other non-attack self/ally/utility abilities.
::QoLCollection.HooksMod.hook("scripts/skills/skill", function(q) {
	q.getCursorForTile = @(__original) { function getCursorForTile( _tile )
	{
		local ret = __original(_tile);
		if (ret != ::Const.UI.Cursor.Attack)
			return ret;

		if (this.isAttack())
			return ret;

		local id = this.getID();
		if (id == "actives.footwork"
			|| id == "actives.darkflight"
			|| id == "actives.rf_leap"
			|| id == "actives.rf_step_aside"
			|| id == "actives.jump"
			|| id == "actives.teleport"
			|| (id != null && (id.find("footwork") != null || id.find("leap") != null || id.find("step_aside") != null)))
		{
			return ::Const.UI.Cursor.Boot;
		}

		return ::Const.UI.Cursor.Give;
	}}.getCursorForTile;
});
