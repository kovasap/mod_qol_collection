::QoLCollection.HooksMod.hook("scripts/states/tactical_state", function(q) {
	q.initMap = @(__original) { function initMap()
	{
		::QoLCollection.OneClick.reset();
		::QoLCollection.ActionList.reset();
		::QoLCollection.HitchanceOverlay.reset();
		::QoLCollection.StatusOverlay.reset();
		::QoLCollection.MoraleBars.reset();
		::QoLCollection.StatusVisuals.reset();
		::QoLCollection.EndedTurnTint.reset("initMap");
		__original();
	}}.initMap;

	q.onBattleEnded = @(__original) { function onBattleEnded()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.StatusVisuals.clear();
		::QoLCollection.EndedTurnTint.restoreAll("onBattleEnded");
		__original();
	}}.onBattleEnded;

	q.onFinish = @(__original) { function onFinish()
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.StatusVisuals.clear();
		::QoLCollection.EndedTurnTint.restoreAll("onFinish");
		::QoLCollection.OneClick.reset();
		::QoLCollection.ActionList.reset();
		::QoLCollection.HitchanceOverlay.reset();
		::QoLCollection.StatusOverlay.reset();
		::QoLCollection.MoraleBars.reset();
		::QoLCollection.StatusVisuals.reset();
		::QoLCollection.EndedTurnTint.reset("onFinish");
		__original();
	}}.onFinish;

	q.showCharacterScreen = @(__original) { function showCharacterScreen( _forced = false )
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clear();
		::QoLCollection.HitchanceOverlay.clear();
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.StatusVisuals.clear();
		::QoLCollection.EndedTurnTint.restoreAll("showCharacterScreen");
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

	q.onUpdate = @(__original) { function onUpdate()
	{
		__original();
		::QoLCollection.MoraleBars.syncPositionsNow();
		::QoLCollection.StatusVisuals.syncPositionsNow();
		::QoLCollection.StatusVisuals.ensureAllPoses();
		::QoLCollection.EndedTurnTint.ensureAllTinted(false);
	}}.onUpdate;

	q.onRender = @(__original) { function onRender()
	{
		::QoLCollection.MoraleBars.syncPositionsNow();
		::QoLCollection.StatusVisuals.syncPositionsNow();
		::QoLCollection.StatusVisuals.ensureAllPoses();
		::QoLCollection.EndedTurnTint.ensureAllTinted(false);
		__original();
	}}.onRender;

	q.computeEntityPath = @(__original) { function computeEntityPath( _activeEntity, _mouseEvent )
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.ActionList.clearPreview();
		::QoLCollection.ActionList.stopBlinking();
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
		if (_mouse.getID() == 6)
		{
			::QoLCollection.HitchanceOverlay.onMouseMove(_mouse.getX(), _mouse.getY());
		}
		// Prevent mouse-wheel camera zoom while scrolling inside the Action List panel
		if (_mouse.getID() == 7 && ::QoLCollection.ActionList.isListHovered())
		{
			return true;
		}
		local ret = __original(_mouse);
		// Immediately sync curved bars after mouse-drag panning (ID 6) or wheel zoom (ID 7)
		if (_mouse.getID() == 6 || _mouse.getID() == 7)
		{
			::QoLCollection.MoraleBars.syncPositionsNow();
			::QoLCollection.StatusVisuals.syncPositionsNow();
		}
		return ret;
	}}.onMouseInput;

	q.setActionStateByMouseEvent = @(__original) { function setActionStateByMouseEvent( _mouseEvent )
	{
		if (_mouseEvent.getID() == 1 && !this.wasInCameraMovementMode())
		{
			// Never let a left-click on our floating ability popup fall through into computeEntityPath,
			// which would clear the popup before JS's async QoL_onSkillClicked callback arrives.
			if (::QoLCollection.OneClick.isBarHovered() || (::QoLCollection.OneClick.isClickPopupOpen() && ::Cursor.isOverUI()))
			{
				return true;
			}

			if (this.m.CurrentActionState == null || this.m.CurrentActionState == ::Const.Tactical.ActionState.ComputePath)
			{
				if (::QoLCollection.OneClick.onBattlefieldLeftClick(_mouseEvent))
				{
					return true;
				}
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
