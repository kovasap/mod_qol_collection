// Expose Build Notes and Stat Priority persistence callbacks on CharacterScreen.
::QoLCollection.HooksMod.hook("scripts/ui/screens/character/character_screen", function(q) {
	q.QoL_onUpdateBuildNotes <- function( _data )
	{
		if (_data == null || typeof _data != "array" || _data.len() < 2)
			return null;

		local entity = ::Tactical.getEntityByID(_data[0]);
		if (entity == null || !entity.isPlayerControlled())
			return null;

		return ::QoLCollection.BuildNotes.setNotes(entity, _data[1]);
	};

	q.QoL_onSetStatPriority <- function( _data )
	{
		if (_data == null || typeof _data != "array" || _data.len() < 3)
			return null;

		local entity = ::Tactical.getEntityByID(_data[0]);
		if (entity == null || !entity.isPlayerControlled())
			return null;

		return ::QoLCollection.BuildNotes.setStatPriority(entity, _data[1], _data[2]);
	};

	q.QoL_toggleStashPerksView <- function()
	{
		if (this.m.JSHandle != null)
		{
			this.Tooltip.hide();
			this.m.JSHandle.asyncCall("QoL_toggleStashPerksView", null);
		}
	};
});
