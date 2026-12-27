::QoLCollection.HooksMod.hook("scripts/ui/screens/tactical/modules/turn_sequence_bar/turn_sequence_bar", function(q) {
	local refreshExternalTurnOrderMod = function( _tsb )
	{
		if (!("updateTurnOrderNumbers" in _tsb))
			return;
		if (!("TurnOrderNumbers" in ::getroottable()) || ::TurnOrderNumbers == null)
			return;
		try
		{
			if (::Tactical.isActive() && !("InShutdown" in _tsb.m && _tsb.m.InShutdown == true) && !("IsBattleEnded" in _tsb.m && _tsb.m.IsBattleEnded == true))
				_tsb.updateTurnOrderNumbers();
		}
		catch (err)
		{
		}
	};

	q.initNextTurn = @(__original) { function initNextTurn( _force = false )
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clearHoveredBarSkill();
		::QoLCollection.HitchanceOverlay.markDirty(true);
		::QoLCollection.StatusOverlay.markDirty(true);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusVisuals.markDirty(true);
		::QoLCollection.EndedTurnTint.markDirty();
		__original(_force);
	}}.initNextTurn;

	q.initNextTurnBecauseOfWait = @(__original) { function initNextTurnBecauseOfWait()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clearHoveredBarSkill();
		::QoLCollection.HitchanceOverlay.markDirty(true);
		::QoLCollection.StatusOverlay.markDirty(true);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusVisuals.markDirty(true);
		::QoLCollection.EndedTurnTint.markDirty();
		__original();
		refreshExternalTurnOrderMod(this);
	}}.initNextTurnBecauseOfWait;

	q.initNextRound = @(__original) { function initNextRound()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clearHoveredBarSkill();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.markDirty(true);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusVisuals.markDirty(true);
		::QoLCollection.EndedTurnTint.restoreAll("initNextRound");
		::QoLCollection.EndedTurnTint.markDirty();
		__original();
		refreshExternalTurnOrderMod(this);
	}}.initNextRound;

	q.removeEntity = @(__original) { function removeEntity( _entity )
	{
		__original(_entity);
		::QoLCollection.HitchanceOverlay.markDirty();
		::QoLCollection.StatusOverlay.markDirty(true);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusVisuals.markDirty(true);
		::QoLCollection.OneClick.markDirty();
		::QoLCollection.ActionList.markDirty();
		refreshExternalTurnOrderMod(this);
	}}.removeEntity;

	q.updateEntity = @(__original) { function updateEntity( _entityId )
	{
		__original(_entityId);
		::QoLCollection.HitchanceOverlay.markDirty();
		::QoLCollection.StatusOverlay.markDirty();
		::QoLCollection.MoraleBars.markDirty();
		::QoLCollection.StatusVisuals.markDirty();
		::QoLCollection.OneClick.markDirty();
		::QoLCollection.ActionList.markDirty();
	}}.updateEntity;

	q.pushEntityBack = @(__original) { function pushEntityBack( _entityId )
	{
		__original(_entityId);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusOverlay.markDirty(true);
		refreshExternalTurnOrderMod(this);
	}}.pushEntityBack;

	q.moveEntityToFront = @(__original) { function moveEntityToFront( _entityId )
	{
		__original(_entityId);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusOverlay.markDirty(true);
		refreshExternalTurnOrderMod(this);
	}}.moveEntityToFront;

	q.insertEntity = @(__original) { function insertEntity( _entity )
	{
		__original(_entity);
		::QoLCollection.MoraleBars.markDirty(true);
		::QoLCollection.StatusOverlay.markDirty(true);
		refreshExternalTurnOrderMod(this);
	}}.insertEntity;

	q.onEntityEnteredFirstSlot = @(__original) { function onEntityEnteredFirstSlot( _entityId )
	{
		__original(_entityId);
		::QoLCollection.MoraleBars.markDirty(true);
		refreshExternalTurnOrderMod(this);
	}}.onEntityEnteredFirstSlot;
});
