// Unified per-frame camera & moving-actor IPC sync across MoraleBars and StatusVisuals
// (reads camera once and emits at most one Squirrel->JS asyncCall per frame/input event).
::QoLCollection.syncOverlayCameraNow <- function()
{
	if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		return;

	local screen = ::Tactical.State.m.TacticalScreen;
	if (screen == null || screen.m.JSHandle == null)
		return;

	local hasBars = ("MoraleBars" in ::QoLCollection) && ::QoLCollection.MoraleBars.__State != null && ::QoLCollection.MoraleBars.__State.HasEntries;
	local hasVisuals = ("StatusVisuals" in ::QoLCollection) && ::QoLCollection.StatusVisuals.__State != null && ::QoLCollection.StatusVisuals.__State.HasEntries;
	local hasFloating = ("FloatingDamage" in ::QoLCollection) && (::Time.getRealTimeF() <= ::QoLCollection.FloatingDamage.__ActiveUntil);
	if (!hasBars && !hasVisuals && !hasFloating)
		return;

	local camera = ::Tactical.getCamera();
	local camPos = camera.getPos();
	local uiScale = ::Settings.getVideoMode().UIScale;
	local nav = ::Tactical.getNavigator();

	local barsDelta = hasBars ? ::QoLCollection.MoraleBars.collectCameraSyncDelta(camera, camPos, uiScale, nav) : null;
	local svDelta = hasVisuals ? ::QoLCollection.StatusVisuals.collectCameraSyncDelta(camera, camPos, uiScale, nav) : null;
	local fdMoved = hasFloating && ::QoLCollection.FloatingDamage.needsCameraSync(camera, camPos, uiScale);

	if (barsDelta != null || svDelta != null || fdMoved)
	{
		screen.m.JSHandle.asyncCall("QoL_syncOverlayCamera", {
			camX = camPos.X,
			camY = camPos.Y,
			zoom = camera.Zoom,
			level = camera.Level,
			uiScale = uiScale,
			bars = barsDelta,
			statusVisuals = svDelta
		});
	}
};

::QoLCollection.HooksMod.hook("scripts/states/tactical_state", function(q) {
	q.initMap = @(__original) { function initMap()
	{
		::QoLCollection.OneClick.reset();
		::QoLCollection.ActionList.reset();
		::QoLCollection.HitchanceOverlay.reset();
		::QoLCollection.StatusOverlay.reset();
		::QoLCollection.MoraleBars.reset();
		::QoLCollection.StatusVisuals.reset();
		::QoLCollection.FloatingDamage.reset();
		::QoLCollection.BagSwapBar.reset();
		::QoLCollection.EndedTurnTint.reset("initMap");
		::QoLCollection.Keybinds.loadPersistence();
		if ("disableExtraKeybindsMod" in ::QoLCollection)
			::QoLCollection.disableExtraKeybindsMod(true);
		::QoLCollection.Keybinds.resetLiveKeys();
		::QoLCollection.Keybinds.cancelCapture(false);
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
		::QoLCollection.FloatingDamage.clear();
		::QoLCollection.BagSwapBar.clear();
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
		::QoLCollection.FloatingDamage.clear();
		::QoLCollection.BagSwapBar.clear();
		::QoLCollection.EndedTurnTint.restoreAll("onFinish");
		::QoLCollection.OneClick.reset();
		::QoLCollection.ActionList.reset();
		::QoLCollection.HitchanceOverlay.reset();
		::QoLCollection.StatusOverlay.reset();
		::QoLCollection.MoraleBars.reset();
		::QoLCollection.StatusVisuals.reset();
		::QoLCollection.FloatingDamage.reset();
		::QoLCollection.BagSwapBar.reset();
		::QoLCollection.EndedTurnTint.reset("onFinish");
		::QoLCollection.Keybinds.resetLiveKeys();
		::QoLCollection.Keybinds.cancelCapture(false);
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
		::QoLCollection.FloatingDamage.clear();
		::QoLCollection.BagSwapBar.clear();
		::QoLCollection.EndedTurnTint.restoreAll("showCharacterScreen");
		__original(_forced);
	}}.showCharacterScreen;

	q.setActionStateBySkill = @(__original) { function setActionStateBySkill( _activeEntity, _skill )
	{
		if (!::QoLCollection.OneClick.isAutoPriming())
		{
			::QoLCollection.OneClick.onManualSkillSelected();
			::QoLCollection.OneClick.clear();
		}
		::QoLCollection.ActionList.stopBlinking();
		::QoLCollection.ActionList.clearPreview();
		__original(_activeEntity, _skill);
		::QoLCollection.HitchanceOverlay.markDirty(true);
		::QoLCollection.HitchanceOverlay.onFrame();
	}}.setActionStateBySkill;

	q.executeEntitySkill = @(__original) { function executeEntitySkill( _activeEntity, _targetTile )
	{
		::QoLCollection.OneClick.onSkillExecuted();
		return __original(_activeEntity, _targetTile);
	}}.executeEntitySkill;

	q.onUpdate = @(__original) { function onUpdate()
	{
		__original();
		::QoLCollection.syncOverlayCameraNow();
		::QoLCollection.StatusVisuals.ensureAllPoses();
		::QoLCollection.EndedTurnTint.ensureAllTinted(false);
	}}.onUpdate;

	q.onRender = @(__original) { function onRender()
	{
		::QoLCollection.syncOverlayCameraNow();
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
		::QoLCollection.OneClick.onManualCancel();
		::QoLCollection.ActionList.stopBlinking();
		::QoLCollection.ActionList.clearPreview();
		local ret = __original();
		::QoLCollection.HitchanceOverlay.markDirty(true);
		::QoLCollection.HitchanceOverlay.onFrame();
		return ret;
	}}.cancelCurrentAction;

	q.onCameraMovementStart = @(__original) { function onCameraMovementStart()
	{
		::QoLCollection.OneClick.cancelAutoPrime(true);
		::QoLCollection.OneClick.clear();
		__original();
	}}.onCameraMovementStart;

	q.onKeyInput = @(__original) { function onKeyInput( _key )
	{
		if (::QoLCollection.Keybinds.onStateKeyInput(this, ::QoLCollection.Keybinds.StateTactical, _key))
			return false;
		return __original(_key);
	}}.onKeyInput;

	q.helper_activateSkillByKey = @(__original) { function helper_activateSkillByKey( _key )
	{
		// Handled by ::QoLCollection.Keybinds (rebindable Ability Slots 1-12 + Specific Skill overrides)
		return;
	}}.helper_activateSkillByKey;

	q.helper_handleContextualKeyInput = @(__original) { function helper_handleContextualKeyInput( _key )
	{
		// Suppress vanilla's hardcoded WASD/Q/Z/Arrow/PgUp/PgDn camera pan/zoom on key hold
		// since ::QoLCollection.Keybinds handles rebindable camera pan/zoom cleanly.
		if (_key.getState() == 1 && ::QoLCollection.Keybinds.isVanillaTacticalCameraKey(_key.getKey()) && ::QoLCollection.Keybinds.canExecuteTacticalAction(this))
		{
			return false;
		}
		return __original(_key);
	}}.helper_handleContextualKeyInput;

	q.onMouseInput = @(__original) { function onMouseInput( _mouse )
	{
		if (::QoLCollection.Keybinds.onStateMouseInput(this, ::QoLCollection.Keybinds.StateTactical, _mouse))
			return false;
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
		// Immediately sync curved bars & status visuals after mouse-drag panning (ID 6) or wheel zoom (ID 7)
		if (_mouse.getID() == 6 || _mouse.getID() == 7)
		{
			::QoLCollection.syncOverlayCameraNow();
		}
		return ret;
	}}.onMouseInput;

	q.updateCursorAndTooltip = @(__original) { function updateCursorAndTooltip( _skillSelected = false )
	{
		__original(_skillSelected);
		::QoLCollection.OneClick.onCursorUpdated();
		::QoLCollection.ActionList.onCursorUpdated();
	}}.updateCursorAndTooltip;
});
