::QoLCollection.HooksMod.hook("scripts/states/tactical_state", function(q) {
	q.initMap = @(__original) { function initMap()
	{
		::QoLCollection.OneClick.reset();
		::QoLCollection.ActionList.reset();
		::QoLCollection.HitchanceOverlay.reset();
		::QoLCollection.StatusOverlay.reset();
		::QoLCollection.MoraleBars.reset();
		::QoLCollection.EndedTurnTint.reset();
		__original();
	}}.initMap;

	q.onBattleEnded = @(__original) { function onBattleEnded()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.EndedTurnTint.restoreAll();
		__original();
	}}.onBattleEnded;

	q.onFinish = @(__original) { function onFinish()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.EndedTurnTint.restoreAll();
		::QoLCollection.OneClick.reset();
		::QoLCollection.ActionList.reset();
		::QoLCollection.HitchanceOverlay.reset();
		::QoLCollection.StatusOverlay.reset();
		::QoLCollection.MoraleBars.reset();
		::QoLCollection.EndedTurnTint.reset();
		__original();
	}}.onFinish;

	q.showCharacterScreen = @(__original) { function showCharacterScreen( _forced = false )
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.EndedTurnTint.restoreAll();
		__original(_forced);
	}}.showCharacterScreen;

	q.setActionStateBySkill = @(__original) { function setActionStateBySkill( _activeEntity, _skill )
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.stopBlinking();
		::QoLCollection.ActionList.clearPreview();
		__original(_activeEntity, _skill);
		::QoLCollection.HitchanceOverlay.markDirty(true);
		::QoLCollection.HitchanceOverlay.onFrame();
	}}.setActionStateBySkill;

	q.computeEntityPath = @(__original) { function computeEntityPath( _activeEntity, _mouseEvent )
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		__original(_activeEntity, _mouseEvent);
	}}.computeEntityPath;

	q.cancelCurrentAction = @(__original) { function cancelCurrentAction()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.stopBlinking();
		::QoLCollection.ActionList.clearPreview();
		local ret = __original();
		::QoLCollection.HitchanceOverlay.markDirty(true);
		::QoLCollection.HitchanceOverlay.onFrame();
		return ret;
	}}.cancelCurrentAction;

	q.onCameraMovementStart = @(__original) { function onCameraMovementStart()
	{
		::QoLCollection.OneClick.clear();
		__original();
	}}.onCameraMovementStart;

	q.onMouseInput = @(__original) { function onMouseInput( _mouse )
	{
		// Prevent mouse-wheel camera zoom while scrolling inside the Action List panel
		if (_mouse.getID() == 7 && ::QoLCollection.ActionList.isListHovered())
		{
			return true;
		}
		return __original(_mouse);
	}}.onMouseInput;

	q.setActionStateByMouseEvent = @(__original) { function setActionStateByMouseEvent( _mouseEvent )
	{
		if (_mouseEvent.getID() == 1 && this.m.CurrentActionState == null && !this.wasInCameraMovementMode())
		{
			if (::QoLCollection.ActionList.onBattlefieldLeftClick(_mouseEvent))
			{
				return true;
			}
		}
		return __original(_mouseEvent);
	}}.setActionStateByMouseEvent;

	q.updateCursorAndTooltip = @(__original) { function updateCursorAndTooltip( _skillSelected = false )
	{
		__original(_skillSelected);
		::QoLCollection.OneClick.onCursorUpdated();
		::QoLCollection.ActionList.onCursorUpdated();
	}}.updateCursorAndTooltip;
});
