::QoLCollection.HooksMod.hook("scripts/states/main_menu_state", function(q) {
	q.onInit = @(__original) { function onInit()
	{
		__original();
		::QoLCollection.Keybinds.loadPersistence();
		if ("disableExtraKeybindsMod" in ::QoLCollection)
			::QoLCollection.disableExtraKeybindsMod(true);
	}}.onInit;

	q.onKeyInput = @(__original) { function onKeyInput( _key )
	{
		if (::QoLCollection.Keybinds.onStateKeyInput(this, ::QoLCollection.Keybinds.StateMainMenu, _key))
			return false;
		return __original(_key);
	}}.onKeyInput;

	q.onMouseInput = @(__original) { function onMouseInput( _mouse )
	{
		if (::QoLCollection.Keybinds.onStateMouseInput(this, ::QoLCollection.Keybinds.StateMainMenu, _mouse))
			return false;
		return __original(_mouse);
	}}.onMouseInput;
});
