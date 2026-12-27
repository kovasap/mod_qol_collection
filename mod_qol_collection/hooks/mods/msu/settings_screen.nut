// Attach Keybinds Manager RPC endpoints directly onto MSU's already-instantiated SettingsScreen
// so our rich Keybinds table inside QoL Collection's MSU Mod Options communicates cleanly with Squirrel.
if (("MSU" in ::getroottable()) && ::MSU != null && ("SettingsScreen" in ::MSU) && ::MSU.SettingsScreen != null)
{
	local screen = ::MSU.SettingsScreen;

	screen.QoL_queryKeybindTable <- function()
	{
		return ::QoLCollection.Keybinds.queryKeybindTableData();
	};

	screen.QoL_startKeyCapture <- function( _data )
	{
		if (_data == null)
			return;
		local isJS = ("isJS" in _data) ? (_data.isJS == true) : false;
		::QoLCollection.Keybinds.startCapture(_data.actionId, _data.slot, isJS);
	};

	screen.QoL_cancelKeyCapture <- function()
	{
		::QoLCollection.Keybinds.cancelCapture(false);
	};

	screen.QoL_setKeybindSlot <- function( _data )
	{
		if (_data == null)
			return null;
		return ::QoLCollection.Keybinds.setKeybindSlot(_data.actionId, _data.slot, _data.combo);
	};

	screen.QoL_addCustomSkill <- function( _data )
	{
		if (_data == null)
			return null;
		return ::QoLCollection.Keybinds.addCustomSkill(_data.id, _data.name);
	};

	screen.QoL_removeCustomSkill <- function( _data )
	{
		if (_data == null)
			return null;
		return ::QoLCollection.Keybinds.removeCustomSkill(_data.id);
	};

	screen.QoL_resetKeybindAction <- function( _data )
	{
		if (_data == null)
			return null;
		return ::QoLCollection.Keybinds.resetAction(_data.actionId);
	};

	screen.QoL_resetAllKeybinds <- function()
	{
		return ::QoLCollection.Keybinds.resetAll();
	};

	// Always release live key capture when Mod Settings closes or cancels
	if ("hide" in screen)
	{
		local origHide = screen.hide;
		screen.hide = function()
		{
			::QoLCollection.Keybinds.cancelCapture(false);
			return origHide.call(this);
		};
	}

	if ("onCancelButtonPressed" in screen)
	{
		local origCancel = screen.onCancelButtonPressed;
		screen.onCancelButtonPressed = function()
		{
			::QoLCollection.Keybinds.cancelCapture(false);
			return origCancel.call(this);
		};
	}

	if ("onSaveButtonPressed" in screen)
	{
		local origSave = screen.onSaveButtonPressed;
		screen.onSaveButtonPressed = function( _data )
		{
			::QoLCollection.Keybinds.cancelCapture(false);
			return origSave.call(this, _data);
		};
	}

	if ("onResetButtonPressed" in screen)
	{
		local origReset = screen.onResetButtonPressed;
		screen.onResetButtonPressed = function( _data )
		{
			if (_data != null && ("panelID" in _data) && ("pageID" in _data)
				&& _data.panelID == ::QoLCollection.ID && _data.pageID == "Keybinds")
			{
				::QoLCollection.Keybinds.cancelCapture(false);
				local tableData = ::QoLCollection.Keybinds.resetAll();
				if (this.m.JSHandle != null)
					this.m.JSHandle.asyncCall("QoL_onKeybindsTableUpdated", { error = "", tableData = tableData });
				return;
			}
			return origReset.call(this, _data);
		};
	}
}
