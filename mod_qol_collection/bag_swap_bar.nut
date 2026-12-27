// In-Battle Quick-Swap Bag Bar controller.
// Renders clickable bag-slot icons to the left of the active brother's stats panel
// (replacing / overriding third-party bag bars such as Extra Keybinds / Streamlined UI),
// with native item tooltips, AP cost / Quick Hands badges, ammo counts, and 1-click swapping.
::QoLCollection.BagSwapBar <- {
	__LastSig = "",
	__Visible = false,

	function isEnabled()
	{
		return ::QoLCollection.getSetting("EnableBattleBagSwapBar") == true;
	}

	function reset()
	{
		this.__LastSig = "";
		this.__Visible = false;
	}

	function markDirty()
	{
		this.__LastSig = "";
	}

	function callJS( _fn, _data )
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;

		local screen = ::Tactical.State.m.TacticalScreen;
		if (screen != null && screen.m.JSHandle != null)
			screen.m.JSHandle.asyncCall(_fn, _data);
	}

	function clear()
	{
		if (this.__Visible || this.__LastSig != "")
		{
			this.__Visible = false;
			this.__LastSig = "";
			this.callJS("QoL_setBagSwapBar", { visible = false, entityId = 0, slots = [] });
		}
	}

	function onSettingChanged()
	{
		if (!this.isEnabled())
			this.clear();
		else
			this.markDirty();
	}

	function onSlotClicked( _bagIndex )
	{
		if (!this.isEnabled())
			return;
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;
		if (typeof _bagIndex != "integer")
		{
			try { _bagIndex = _bagIndex.tointeger(); } catch (err) { return; }
		}
		if (_bagIndex < 0)
			return;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.isInputLocked() || state.isPaused())
			return;

		// Cancel any active move preview or selected skill cleanly before swapping weapons/items
		if (state.getCurrentActionState() == ::Const.Tactical.ActionState.ComputePath)
		{
			local act = ::Tactical.TurnSequenceBar.getActiveEntity();
			if (act != null)
				state.cancelEntityPath(act);
		}
		else if (state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected)
		{
			state.setActionStateBySkillIndex(-1);
		}

		if ("Keybinds" in ::QoLCollection)
		{
			::QoLCollection.Keybinds.executeBagSwap(state, _bagIndex);
		}

		this.markDirty();
		if ("MoraleBars" in ::QoLCollection) ::QoLCollection.MoraleBars.markDirty(true);
		if ("StatusVisuals" in ::QoLCollection) ::QoLCollection.StatusVisuals.markDirty(true);
		this.onFrame();
	}

	function onFrame()
	{
		if (!this.isEnabled())
		{
			this.clear();
			return;
		}

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		{
			this.clear();
			return;
		}

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
		{
			this.clear();
			return;
		}
		if (state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
		{
			this.clear();
			return;
		}
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
		{
			this.clear();
			return;
		}

		local active = ::Tactical.TurnSequenceBar.getActiveEntity();
		if (active == null || !active.isAlive() || !active.isPlacedOnMap() || !active.isPlayerControlled())
		{
			this.clear();
			return;
		}

		local items = active.getItems();
		if (items == null)
		{
			this.clear();
			return;
		}

		local charScreen = state.m.CharacterScreen;
		local unlockedSlots = items.getUnlockedBagSlots();
		if (unlockedSlots <= 0)
		{
			this.clear();
			return;
		}

		local emptyBagSlots = 0;
		for (local i = 0; i < unlockedSlots; ++i)
		{
			if (items.getItemAtBagSlot(i) == null)
				++emptyBagSlots;
		}

		local eid = active.getID();
		local curAP = active.getActionPoints();
		local sig = format("%i|%i|%i", eid, curAP, unlockedSlots);
		local slots = [];

		for (local i = 0; i < unlockedSlots; ++i)
		{
			local item = items.getItemAtBagSlot(i);
			if (item == null)
			{
				slots.push({
					slot = i,
					empty = true
				});
				sig += "|E";
				continue;
			}

			local instId = item.getInstanceID();
			local icon = item.getIcon();
			local overlay = ("getIconOverlay" in item) ? item.getIconOverlay() : "";
			local isChangeable = item.isChangeableInBattle() && item.getSlotType() != ::Const.ItemSlot.Bag;
			local apCost = 4;
			local affordable = false;

			if (isChangeable && charScreen != null)
			{
				try
				{
					local targetItems = charScreen.helper_queryEquipmentTargetItems(items, item);
					local hasSpace = (emptyBagSlots >= targetItems.slotsNeeded - 1);
					local involved = [item, targetItems.firstItem, targetItems.secondItem];
					apCost = items.getActionCost(involved);
					affordable = hasSpace && items.isActionAffordable(involved);
				}
				catch (err)
				{
					affordable = false;
				}
			}

			local ammoText = "";
			if (("getAmmoMax" in item) && item.getAmmoMax() > 0)
			{
				ammoText = "" + item.getAmmo();
			}

			slots.push({
				slot = i,
				empty = false,
				instanceId = instId,
				icon = icon != null ? icon : "",
				overlay = overlay != null ? overlay : "",
				isChangeable = isChangeable,
				apCost = apCost,
				affordable = affordable,
				ammoText = ammoText
			});

			sig += format("|%s:%s:%i:%i:%s", "" + instId, icon != null ? icon : "", apCost, affordable ? 1 : 0, ammoText);
		}

		if (sig != this.__LastSig)
		{
			this.__LastSig = sig;
			this.__Visible = true;
			this.callJS("QoL_setBagSwapBar", {
				visible = true,
				entityId = eid,
				slots = slots
			});
		}
	}
};
