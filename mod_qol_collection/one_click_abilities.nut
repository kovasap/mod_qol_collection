// One-Click Ability Use & Weapon Swap controller.
// Supports both hover-only mode (default) and "Always Show All Character Ability Menus" mode.
// Collects all usable abilities generically via skill.isTargeted / skill.isUsableOn,
// plus bag weapon swaps on the acting character, previews AP/Fatigue/AOE/hitchance on hover,
// and executes immediately on click.
::QoLCollection.OneClick <- {
	__RecomputeInterval = 0.1,
	__State = null,

	function reset()
	{
		this.__State = {
			IsDirty = true,
			LastComputeTime = -1.0,
			IsVisible = false,
			IsBarHovered = false,
			HoveredTile = null,				// Tile owning the currently hovered menu (if any)
			IsHoverPreviewActive = false,
			AnchoredTiles = [],				// Array of Tactical tiles currently displaying menus
			AnchoredEntityID = -1,			// Active entity ID for which menus were built
			LastMenusKey = null,			// Deduplication key for rebuilding menu contents
			LastPositionKey = null,			// Deduplication key for repositioning menus on camera move
			LastCharRectsKey = null,		// Deduplication key for visible character screen rects
			PreviewSkill = null,			// WeakTableRef to currently hovered skill
			PreviewTile = null,				// Target tile of currently hovered skill
			PreviewAffectedTiles = null,	// Array of tiles affected by hovered skill (single or AOE)
			ClickPopupTile = null,			// Tile currently showing a click-triggered ability popup
			ClickPopupScreenX = null,		// Normalized [0..1] screen X of the click
			ClickPopupScreenY = null		// Normalized [0..1] screen Y of the click
		};
	}

	function markDirty( _force = false )
	{
		if (this.__State == null)
			return;

		this.__State.IsDirty = true;
		if (_force)
			this.__State.LastMenusKey = null;
	}

	function callJS( _fn, _data )
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;

		local screen = ::Tactical.State.m.TacticalScreen;
		if (screen != null && screen.m.JSHandle != null)
		{
			screen.m.JSHandle.asyncCall(_fn, _data);
		}
	}

	function isBarHovered()
	{
		return this.__State != null && this.__State.IsBarHovered;
	}

	function isClickPopupOpen()
	{
		return this.__State != null && this.__State.ClickPopupTile != null && this.__State.IsVisible;
	}

	function canShowClickPopup()
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.isInputLocked() || state.isInCameraMovementMode() || state.isPaused())
			return false;

		if (state.m.MenuStack != null && state.m.MenuStack.hasBacksteps())
			return false;

		if (state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
			return false;

		if (state.getCurrentActionState() != null)
			return false;

		if (::Time.hasEventScheduled(::TimeUnit.Virtual))
			return false;

		return true;
	}

	function canShowBar()
	{
		return false;
	}

	function getActivePlayerEntity()
	{
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return null;

		local active = ::Tactical.TurnSequenceBar.getActiveEntity();
		if (active == null || !active.isAlive() || !active.isPlacedOnMap() || !active.isPlayerControlled())
			return null;

		if (::Tactical.getNavigator().isTravelling(active) || active.isPlayingRenderAnimation() || active.getSkills().isBusy())
			return null;

		return active;
	}

	function getTileSafe( _x, _y )
	{
		if (_x == null || _y == null)
			return null;

		local size = ::Tactical.getMapSize();
		if (_x < 0 || _y < 0 || _x >= size.X || _y >= size.Y)
			return null;

		return ::Tactical.getTileSquare(_x, _y);
	}

	function getTileAnchorPosition( _tile )
	{
		local camera = ::Tactical.getCamera();
		local pos = camera.getPos();
		local uiScale = ::Settings.getVideoMode().UIScale;
		local f = 1.0 / (camera.Zoom * uiScale);
		local levelDrop = _tile.Level > camera.Level ? (_tile.Level - camera.Level) * 40.0 : 0.0;

		local offsetX = 0;
		local offsetY = 0;

		// Anchor center of tile; JS applies default offset + user configured offsetX/offsetY
		// and handles overlap avoidance & viewport clamping.
		return {
			x = (_tile.Pos.X - pos.X) * f,
			y = (pos.Y - _tile.Pos.Y + levelDrop) * f,
			offsetDown = 18.0 * f,
			offsetUp = 26.0 * f,
			userOffsetX = offsetX,
			userOffsetY = offsetY,
			zoom = camera.Zoom,
			uiScale = uiScale
		};
	}

	function getCameraPositionKey()
	{
		local camera = ::Tactical.getCamera();
		local pos = camera.getPos();
		return format("%f,%f,%f,%i,%f,0,0",
			pos.X, pos.Y, camera.Zoom, camera.Level, ::Settings.getVideoMode().UIScale
		);
	}

	// Collect all active abilities usable directly on _tile (generic across vanilla, Reforged, Hardened, and any modded skills)
	function collectAvailableSkills( _activeEntity, _tile, _compact = false )
	{
		local ret = [];
		local myTile = _activeEntity.getTile();
		local isSelfTile = _tile.isSameTileAs(myTile);
		local isHiddenActor = !_tile.IsEmpty && _tile.IsOccupiedByActor && _tile.getEntity().isHiddenToPlayer();
		local tileHasActor = !_tile.IsEmpty && _tile.IsOccupiedByActor && !isHiddenActor;
		local tileEntity = tileHasActor ? _tile.getEntity() : null;
		local isFriendlyTile = (tileEntity != null && (isSelfTile || tileEntity.isAlliedWith(_activeEntity)));

		local activeSkills = _activeEntity.getSkills().queryActives();
		foreach (skill in activeSkills)
		{
			if (skill == null || skill.isGarbage() || skill.isHidden())
				continue;

			if (!skill.isUsable() || !skill.isAffordable())
				continue;

			if (!skill.isTargeted())
			{
				// Self/untargeted abilities (Shieldwall, Recover, Adrenaline, Indomitable, Riposte,
				// Spearwall, Rally, Break Free, Reload, etc.) appear on the acting character.
				if (!isSelfTile)
					continue;
			}
			else
			{
				// Never leak hidden enemies in brush/fog
				if (isHiddenActor && skill.isTargetingActor())
					continue;

				// Do not show tile-targeted offensive attacks (e.g. Fire Handgonne, Fire Pot) on self or allies
				if (_compact && isFriendlyTile && skill.isAttack())
					continue;

				// Match vanilla tactical_state.updateCursorAndTooltip actor check
				if (skill.isTargetingActor() && !_tile.IsEmpty && !::isKindOf(_tile.getEntity(), "actor"))
					continue;

				if (!skill.isUsableOn(_tile))
					continue;
			}

			local icon = skill.getIcon();
			if (icon == null || icon == "")
				icon = skill.getIconColored();
			if (icon == null || icon == "")
				icon = "ui/icons/special.png";

			local hitchance = null;
			local killChance = null;
			local dmgPreview = null;
			local statusChance = null;
			local showApCost = false;
			local showKill = false;
			local isEnemyTarget = (skill.isTargeted() && tileEntity != null && tileEntity.isAlive() && tileEntity.isAttackable() && !tileEntity.isAlliedWith(_activeEntity));
			if (isEnemyTarget)
			{
				if (skill.isUsingHitchance() && (skill.isAttack() || skill.getID() == "actives.rf_hook_shield"))
					hitchance = skill.getHitchance(tileEntity);

				local statusInfo = ::QoLCollection.StatusChance.calculate(_activeEntity, skill, tileEntity, hitchance);
				if (statusInfo != null)
				{
					statusChance = statusInfo.Chance;
				}

				if (!_compact)
				{
					local combatInfo = ::QoLCollection.KillChance.calculate(_activeEntity, skill, tileEntity);
					if (statusInfo != null)
					{
						if (combatInfo != null && showKill && combatInfo.Total > 0)
							killChance = combatInfo.Total;
					}
					else if (combatInfo != null)
					{
						if (showKill && combatInfo.Total > 0)
							killChance = combatInfo.Total;

						dmgPreview = {
							headChance = combatInfo.HeadChance,
							curHpPct = combatInfo.CurHpPct,
							bodyHasArmor = combatInfo.BodyHasArmor,
							bodyCurArmorPct = combatInfo.BodyCurArmorPct,
							bodyArmorPct = combatInfo.BodyArmorPct,
							bodyArmorErr = combatInfo.BodyArmorErr,
							bodyRemArmorPct = combatInfo.BodyRemArmorPct,
							bodyRemArmorErr = combatInfo.BodyRemArmorErr,
							bodyHpPct = combatInfo.BodyHpPct,
							bodyHpErr = combatInfo.BodyHpErr,
							bodyRawRemHpPct = combatInfo.BodyRawRemHpPct,
							bodyRemHpErr = combatInfo.BodyRemHpErr,
							bodyAvgKills = combatInfo.BodyAvgKills,
							bodyGuaranteedKills = combatInfo.BodyGuaranteedKills,
							headHasArmor = combatInfo.HeadHasArmor,
							headCurArmorPct = combatInfo.HeadCurArmorPct,
							headArmorPct = combatInfo.HeadArmorPct,
							headArmorErr = combatInfo.HeadArmorErr,
							headRemArmorPct = combatInfo.HeadRemArmorPct,
							headRemArmorErr = combatInfo.HeadRemArmorErr,
							headHpPct = combatInfo.HeadHpPct,
							headHpErr = combatInfo.HeadHpErr,
							headRawRemHpPct = combatInfo.HeadRawRemHpPct,
							headRemHpErr = combatInfo.HeadRemHpErr,
							headAvgKills = combatInfo.HeadAvgKills,
							headGuaranteedKills = combatInfo.HeadGuaranteedKills
						};
					}
				}
			}

			ret.push({
				id = skill.getID(),
				name = skill.getName(),
				icon = icon,
				apCost = skill.getActionPointCost(),
				showApCost = showApCost,
				fatCost = skill.getFatigueCost(),
				hitchance = hitchance,
				killChance = killChance,
				dmgPreview = dmgPreview,
				statusChance = statusChance,
				compact = _compact
			});
		}

		return ret;
	}

	// Collect swappable weapons / offhand items from the acting character's bag
	function collectWeaponSwaps( _activeEntity, _ignoreSetting = false )
	{
		local ret = [];

		local charScreen = ::Tactical.State.m.CharacterScreen;
		if (charScreen == null)
			return ret;

		local items = _activeEntity.getItems();
		if (items == null)
			return ret;

		local unlockedSlots = items.getUnlockedBagSlots();
		local emptyBagSlots = 0;
		for (local i = 0; i < unlockedSlots; ++i)
		{
			if (items.getItemAtBagSlot(i) == null)
				++emptyBagSlots;
		}

		for (local i = 0; i < unlockedSlots; ++i)
		{
			local item = items.getItemAtBagSlot(i);
			if (item == null || item == -1)
				continue;

			if (!item.isChangeableInBattle())
				continue;

			local slotType = item.getSlotType();
			if (slotType == ::Const.ItemSlot.None || slotType == ::Const.ItemSlot.Bag)
				continue;

			// Show weapons, shields, and hand-equippable items (nets, bombs, bandages, etc.)
			local isHandItem = (slotType == ::Const.ItemSlot.Mainhand || slotType == ::Const.ItemSlot.Offhand
				|| item.isItemType(::Const.Items.ItemType.Weapon)
				|| item.isItemType(::Const.Items.ItemType.Shield));
			if (!isHandItem)
				continue;

			local targetItems = charScreen.helper_queryEquipmentTargetItems(items, item);
			if (targetItems.firstItem != null && (!targetItems.firstItem.isChangeableInBattle() || !targetItems.firstItem.isAllowedInBag()))
				continue;
			if (targetItems.secondItem != null && (!targetItems.secondItem.isChangeableInBattle() || !targetItems.secondItem.isAllowedInBag()))
				continue;

			local hasBagSpace = emptyBagSlots >= targetItems.slotsNeeded - 1;
			local involved = [item, targetItems.firstItem, targetItems.secondItem];
			local apCost = items.getActionCost(involved);
			local isAffordable = hasBagSpace && items.isActionAffordable(involved);

			ret.push({
				instanceId = item.getInstanceID(),
				bagSlot = i,
				name = item.getName(),
				icon = item.getIcon(),
				apCost = apCost,
				isAffordable = isAffordable,
				hasBagSpace = hasBagSpace
			});
		}

		return ret;
	}

	function buildMenuForTile( _activeEntity, _tile )
	{
		if (_tile == null || !_tile.IsDiscovered)
			return null;

		local skills = this.collectAvailableSkills(_activeEntity, _tile);
		local isSelfTile = _tile.isSameTileAs(_activeEntity.getTile());
		local swaps = isSelfTile ? this.collectWeaponSwaps(_activeEntity) : [];

		if (skills.len() == 0 && swaps.len() == 0)
			return null;

		return {
			id = "tile_" + _tile.ID,
			tile = _tile,
			entityId = _activeEntity.getID(),
			tileX = _tile.SquareCoords.X,
			tileY = _tile.SquareCoords.Y,
			isSelfTile = isSelfTile,
			anchor = this.getTileAnchorPosition(_tile),
			skills = skills,
			swaps = swaps
		};
	}

	function collectMenus( _activeEntity )
	{
		local menus = [];
		local alwaysShow = false;
		local s = this.__State;

		if (alwaysShow)
		{
			local seenTileIDs = {};
			local nav = ::Tactical.getNavigator();

			// 1. Acting character first (highest non-hovered priority)
			local myTile = _activeEntity.getTile();
			if (myTile != null)
			{
				seenTileIDs[myTile.ID] <- true;
				local selfMenu = this.buildMenuForTile(_activeEntity, myTile);
				if (selfMenu != null)
					menus.push(selfMenu);
			}

			// 2. All other visible living characters on the battlefield that have usable abilities
			foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
			{
				if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
					continue;
				if (nav.isTravelling(actor))
					continue;

				local tile = actor.getTile();
				if (tile == null || (tile.ID in seenTileIDs))
					continue;
				seenTileIDs[tile.ID] <- true;

				local menu = this.buildMenuForTile(_activeEntity, tile);
				if (menu != null)
					menus.push(menu);
			}

			// 3. Also show a menu on a hovered non-character tile (e.g. Footwork / Smoke Bomb / Handgonne / Unleash Dog)
			local extraTile = null;
			if (s.IsBarHovered && s.HoveredTile != null)
			{
				extraTile = s.HoveredTile;
			}
			else if (!::Cursor.isOverUI())
			{
				extraTile = ::Tactical.getTile(::Tactical.screenToTile(::Cursor.getX(), ::Cursor.getY()));
			}

			if (extraTile != null && !(extraTile.ID in seenTileIDs))
			{
				local extraMenu = this.buildMenuForTile(_activeEntity, extraTile);
				if (extraMenu != null)
					menus.push(extraMenu);
			}
		}
		else
		{
			local tile = null;
			if (s.IsBarHovered && s.HoveredTile != null)
			{
				tile = s.HoveredTile;
			}
			else if (!::Cursor.isOverUI())
			{
				tile = ::Tactical.getTile(::Tactical.screenToTile(::Cursor.getX(), ::Cursor.getY()));
			}

			if (tile != null)
			{
				local menu = this.buildMenuForTile(_activeEntity, tile);
				if (menu != null)
					menus.push(menu);
			}
		}

		return menus;
	}

	function getMenuOpacity()
	{
		local val = ::QoLCollection.getSetting("AbilityMenuOpacity");
		if (val == null)
			return 1.0;
		return ::Math.maxf(0.15, ::Math.minf(1.0, val.tofloat()));
	}

	function getMenuScale()
	{
		return 1.0;
	}

	function buildMenusKey( _activeEntity, _menus )
	{
		local alwaysShow = "0";
		local showKill = "0";
		local showAp = "0";
		local avoidChars = "1";
		local opacity = this.getMenuOpacity();
		local scale = this.getMenuScale();
		local key = format("%s|%s|%s|%s|%.2f|%.2f|%i|%i|%i", alwaysShow, showKill, showAp, avoidChars, opacity, scale, _activeEntity.getID(), _activeEntity.getActionPoints(), _activeEntity.getFatigue());
		foreach (m in _menus)
		{
			key += "|M:" + m.id;
			foreach (s in m.skills)
			{
				local dp = s.dmgPreview;
				local dpKey = dp == null ? "" : format("%i,%i,%i,%i,%i,%i,%i,%i,%i,%i,%i,%i,%i,%i,%i,%i",
					dp.headChance, dp.curHpPct,
					dp.bodyHasArmor ? 1 : 0, dp.bodyCurArmorPct, dp.bodyArmorPct, dp.bodyArmorErr, dp.bodyHpPct, dp.bodyHpErr, dp.bodyAvgKills ? 1 : 0,
					dp.headHasArmor ? 1 : 0, dp.headCurArmorPct, dp.headArmorPct, dp.headArmorErr, dp.headHpPct, dp.headHpErr, dp.headAvgKills ? 1 : 0);
				key += ",S:" + s.id + ":" + s.apCost + ":" + s.fatCost + ":" + (s.hitchance == null ? "" : s.hitchance) + ":" + (s.killChance == null ? "" : s.killChance) + ":" + (s.statusChance == null ? "" : s.statusChance) + ":" + dpKey;
			}
			foreach (w in m.swaps)
			{
				key += ",W:" + w.instanceId + ":" + w.bagSlot + ":" + w.apCost + ":" + (w.isAffordable ? "1" : "0");
			}
		}
		return key;
	}

	function buildPositionsPayload( _tiles )
	{
		local ret = [];
		foreach (t in _tiles)
		{
			if (t == null)
				continue;
			ret.push({
				id = "tile_" + t.ID,
				anchor = this.getTileAnchorPosition(t)
			});
		}
		return ret;
	}

	function buildMenusPayload( _menus )
	{
		local opacity = this.getMenuOpacity();
		local scale = this.getMenuScale();
		local avoidChars = true;
		local ret = [];
		foreach (m in _menus)
		{
			ret.push({
				id = m.id,
				entityId = m.entityId,
				tileX = m.tileX,
				tileY = m.tileY,
				isSelfTile = m.isSelfTile,
				opacity = opacity,
				scale = scale,
				avoidChars = avoidChars,
				anchor = m.anchor,
				skills = m.skills,
				swaps = m.swaps
			});
		}
		return ret;
	}

	function syncMenus( _forceRebuild = false )
	{
		if (this.__State == null)
			this.reset();

		if (!this.canShowBar())
		{
			this.clear();
			return;
		}

		local active = this.getActivePlayerEntity();
		if (active == null)
		{
			this.clear();
			return;
		}

		local s = this.__State;
		local menus = this.collectMenus(active);

		if (menus.len() == 0)
		{
			this.clear();
			return;
		}

		local menusKey = this.buildMenusKey(active, menus);
		local tiles = [];
		foreach (m in menus)
			tiles.push(m.tile);

		local posKey = this.getCameraPositionKey() + "|" + menus.len();
		foreach (t in tiles)
			posKey += "," + t.ID;

		if (!_forceRebuild && s.IsVisible && s.LastMenusKey == menusKey)
		{
			if (s.LastPositionKey != posKey)
			{
				s.LastPositionKey = posKey;
				this.callJS("QoL_updateAbilityMenuPositions", this.buildPositionsPayload(tiles));
			}
			return;
		}

		// If the previously previewed tile is no longer present, clear the stale preview
		if (s.PreviewTile != null)
		{
			local stillPresent = false;
			foreach (t in tiles)
			{
				if (t.ID == s.PreviewTile.ID)
				{
					stillPresent = true;
					break;
				}
			}
			if (!stillPresent)
				this.clearPreview();
		}

		s.IsVisible = true;
		s.AnchoredTiles = tiles;
		s.AnchoredEntityID = active.getID();
		s.LastMenusKey = menusKey;
		s.LastPositionKey = posKey;
		s.IsDirty = false;
		s.LastComputeTime = ::Time.getRealTimeF();

		this.callJS("QoL_setAbilityMenus", this.buildMenusPayload(menus));
	}

	// Build a deduplication key for click-popup menu contents so background skill/UI updates
	// never tear down and rebuild an unchanged popup while the player hovers its buttons.
	function buildClickPopupKey( _activeEntity, _tile, _skills, _swaps )
	{
		local opacity = this.getMenuOpacity();
		local key = format("C|%.2f|%i|%i|%i|%i", opacity, _activeEntity.getID(), _tile.ID, _activeEntity.getActionPoints(), _activeEntity.getFatigue());
		foreach (sk in _skills)
		{
			key += ",S:" + sk.id + ":" + sk.apCost + ":" + sk.fatCost + ":" + (sk.hitchance == null ? "" : sk.hitchance) + ":" + (sk.statusChance == null ? "" : sk.statusChance);
		}
		foreach (w in _swaps)
		{
			key += ",W:" + w.instanceId + ":" + w.bagSlot + ":" + w.apCost + ":" + (w.isAffordable ? "1" : "0");
		}
		return key;
	}

	// Build & display a compact click-triggered ability popup at the clicked screen location
	function openClickPopup( _activeEntity, _tile, _normX, _normY, _forceRebuild = true )
	{
		if (this.__State == null)
			this.reset();

		if (_activeEntity == null || _tile == null || !_tile.IsDiscovered)
			return false;

		local isSelfTile = _tile.isSameTileAs(_activeEntity.getTile());
		local skills = this.collectAvailableSkills(_activeEntity, _tile, true);
		local swaps = isSelfTile ? this.collectWeaponSwaps(_activeEntity, true) : [];

		if (skills.len() == 0 && swaps.len() == 0)
		{
			this.clear();
			return false;
		}

		local s = this.__State;
		local popupKey = this.buildClickPopupKey(_activeEntity, _tile, skills, swaps);
		if (!_forceRebuild && s.IsVisible && s.ClickPopupTile != null && s.ClickPopupTile.ID == _tile.ID && s.LastMenusKey == popupKey)
		{
			s.IsDirty = false;
			s.LastComputeTime = ::Time.getRealTimeF();
			return true;
		}

		this.clearPreview();

		local samePopupTile = (s.IsVisible && s.ClickPopupTile != null && s.ClickPopupTile.ID == _tile.ID);
		s.ClickPopupTile = _tile;
		s.ClickPopupScreenX = _normX;
		s.ClickPopupScreenY = _normY;
		s.IsVisible = true;
		if (!samePopupTile)
		{
			s.IsBarHovered = false;
			s.HoveredTile = null;
		}
		s.AnchoredTiles = [_tile];
		s.AnchoredEntityID = _activeEntity.getID();
		s.LastMenusKey = popupKey;
		s.IsDirty = false;
		s.LastComputeTime = ::Time.getRealTimeF();

		local payload = [{
			id = "click_" + _tile.ID,
			entityId = _activeEntity.getID(),
			tileX = _tile.SquareCoords.X,
			tileY = _tile.SquareCoords.Y,
			isSelfTile = isSelfTile,
			isClickPopup = true,
			clickX = _normX,
			clickY = _normY,
			opacity = this.getMenuOpacity(),
			scale = 0.88,
			avoidChars = false,
			anchor = this.getTileAnchorPosition(_tile),
			skills = skills,
			swaps = swaps
		}];

		this.callJS("QoL_setAbilityMenus", payload);
		return true;
	}

	function refreshClickPopup( _forceRebuild = false )
	{
		if (this.__State == null || this.__State.ClickPopupTile == null)
			return;

		if (!this.canShowClickPopup())
		{
			this.clear();
			return;
		}

		local active = this.getActivePlayerEntity();
		if (active == null)
		{
			this.clear();
			return;
		}

		local s = this.__State;
		local tile = s.ClickPopupTile;
		if (!tile.IsOccupiedByActor || tile.getEntity() == null || !tile.getEntity().isAlive() || tile.getEntity().isHiddenToPlayer())
		{
			this.clear();
			return;
		}

		this.openClickPopup(active, tile, s.ClickPopupScreenX, s.ClickPopupScreenY, _forceRebuild);
	}

	// Intercept idle left-clicks on an enemy, ally, or the active character themselves to open
	// a small ability popup right where the player clicked.
	function onBattlefieldLeftClick( _mouseEvent )
	{
		if (this.__State == null)
			this.reset();

		if (::Cursor.isOverUI() || this.isBarHovered())
			return false;

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.isInputLocked() || state.isInCameraMovementMode() || state.isPaused() || state.wasInCameraMovementMode())
			return false;

		if (state.m.MenuStack != null && state.m.MenuStack.hasBacksteps())
			return false;

		if (::Time.hasEventScheduled(::TimeUnit.Virtual))
			return false;

		local actionState = state.getCurrentActionState();
		if (actionState != null && actionState != ::Const.Tactical.ActionState.ComputePath)
			return false;

		local active = this.getActivePlayerEntity();
		if (active == null)
		{
			if (this.__State.ClickPopupTile != null)
				this.clear();
			return false;
		}

		local tile = ::Tactical.getTile(::Tactical.screenToTile(_mouseEvent.getX(), _mouseEvent.getY()));
		if (tile == null || !tile.IsDiscovered || !tile.IsOccupiedByActor)
		{
			// Clicking empty ground closes any open popup and lets normal movement run
			if (this.__State.ClickPopupTile != null)
				this.clear();
			return false;
		}

		local target = tile.getEntity();
		if (target == null || !target.isAlive() || target.isHiddenToPlayer())
		{
			if (this.__State.ClickPopupTile != null)
				this.clear();
			return false;
		}

		// Clicking the same character while its popup is already open toggles the popup closed
		if (this.__State.ClickPopupTile != null && this.__State.ClickPopupTile.ID == tile.ID && this.__State.IsVisible)
		{
			this.clear();
			return true;
		}

		local videoMode = ::Settings.getVideoMode();
		local normX = _mouseEvent.getX().tofloat() / ::Math.maxf(1.0, videoMode.Width.tofloat());
		local normY = _mouseEvent.getY().tofloat() / ::Math.maxf(1.0, videoMode.Height.tofloat());

		// If a movement path preview was open, cancel it only if the clicked character has usable actions
		if (actionState == ::Const.Tactical.ActionState.ComputePath)
		{
			local isSelfTile = tile.isSameTileAs(active.getTile());
			local testSkills = this.collectAvailableSkills(active, tile, true);
			local testSwaps = isSelfTile ? this.collectWeaponSwaps(active, true) : [];
			if (testSkills.len() == 0 && testSwaps.len() == 0)
				return false;

			state.cancelEntityPath(active);
		}

		return this.openClickPopup(active, tile, normX, normY);
	}

	// Called from tactical_state.updateCursorAndTooltip on mouse movement
	function onCursorUpdated()
	{
		if (this.__State == null)
			this.reset();

		// Keep a click-triggered popup open while the user moves the mouse around
		if (this.__State.ClickPopupTile != null)
			return;

		if (!this.canShowBar())
		{
			this.clear();
			return;
		}

		// Keep current menus alive while the player moves their mouse over a menu's buttons
		if (this.__State.IsBarHovered)
			return;

		local alwaysShow = false;
		if (!alwaysShow && ::Cursor.isOverUI())
		{
			this.clear();
			return;
		}

		this.syncMenus(false);
	}

	// Sync visible character screen rects to JS so hover tooltips can dock far-left without overlapping characters
	function syncCharacterRects()
	{
		if (this.__State == null)
			return;

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
		{
			if (this.__State.LastCharRectsKey != null)
			{
				this.__State.LastCharRectsKey = null;
				this.callJS("QoL_setCharacterRects", []);
			}
			return;
		}

		local camera = ::Tactical.getCamera();
		local pos = camera.getPos();
		local uiScale = ::Settings.getVideoMode().UIScale;

		local key = format("%f,%f,%f,%i,%f", pos.X, pos.Y, camera.Zoom, camera.Level, uiScale);
		local actors = [];
		foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
		{
			if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
				continue;

			local tile = actor.getTile();
			if (tile == null)
				continue;

			actors.push(actor);
			key += "|" + actor.getID() + ":" + tile.ID;
		}

		if (key == this.__State.LastCharRectsKey)
			return;

		this.__State.LastCharRectsKey = key;

		local f = 1.0 / (camera.Zoom * uiScale);
		local rects = [];
		foreach (actor in actors)
		{
			local tile = actor.getTile();
			local cx = (tile.Pos.X - pos.X) * f;
			local cy;
			if (tile.Level > camera.Level)
			{
				cy = (pos.Y - tile.Pos.Y + (tile.Level - camera.Level) * 40.0) * f;
				local r = 24.0 / uiScale;
				rects.push({
					left = cx - r,
					top = cy - r,
					width = 2.0 * r,
					height = 2.0 * r
				});
			}
			else
			{
				cy = (pos.Y - tile.Pos.Y) * f;
				rects.push({
					left = cx - 48.0 * f,
					top = cy - 102.0 * f,
					width = 96.0 * f,
					height = 126.0 * f
				});
			}
		}

		this.callJS("QoL_setCharacterRects", rects);
	}

	// Called every frame from orientation_overlay.update
	function onFrame()
	{
		if (this.__State == null)
			this.reset();

		this.syncCharacterRects();

		local s = this.__State;

		// Click-triggered popup lifecycle: stay open until dismissed, entity changes, or target becomes invalid
		if (s.ClickPopupTile != null)
		{
			if (!this.canShowClickPopup())
			{
				this.clear();
				return;
			}

			local active = this.getActivePlayerEntity();
			if (active == null || s.AnchoredEntityID != active.getID())
			{
				this.clear();
				return;
			}

			local tile = s.ClickPopupTile;
			if (!tile.IsOccupiedByActor || tile.getEntity() == null || !tile.getEntity().isAlive() || tile.getEntity().isHiddenToPlayer())
			{
				this.clear();
				return;
			}

			if (s.IsDirty && ::Time.getRealTimeF() - s.LastComputeTime >= this.__RecomputeInterval)
			{
				this.refreshClickPopup(false);
			}
			return;
		}

		if (!this.canShowBar())
		{
			if (s.IsVisible || s.IsHoverPreviewActive)
				this.clear();
			return;
		}

		local active = this.getActivePlayerEntity();
		if (active == null)
		{
			if (s.IsVisible || s.IsHoverPreviewActive)
				this.clear();
			return;
		}

		// If active entity changed, rebuild/clear immediately
		if (s.IsVisible && s.AnchoredEntityID != active.getID())
		{
			this.clear();
			this.syncMenus(true);
			return;
		}

		local alwaysShow = false;
		local now = ::Time.getRealTimeF();

		if (alwaysShow)
		{
			if (!s.IsVisible || (s.IsDirty && now - s.LastComputeTime >= this.__RecomputeInterval))
			{
				this.syncMenus(false);
				return;
			}

			// Reposition all visible menus on camera pan/zoom/offset changes
			if (s.AnchoredTiles.len() > 0)
			{
				local posKey = this.getCameraPositionKey() + "|" + s.AnchoredTiles.len();
				foreach (t in s.AnchoredTiles)
					posKey += "," + t.ID;

				if (posKey != s.LastPositionKey)
				{
					s.LastPositionKey = posKey;
					this.callJS("QoL_updateAbilityMenuPositions", this.buildPositionsPayload(s.AnchoredTiles));
				}
			}
			return;
		}

		// Hover-only mode
		if (s.IsVisible && s.AnchoredTiles.len() > 0)
		{
			if (s.IsDirty && now - s.LastComputeTime >= this.__RecomputeInterval)
			{
				this.syncMenus(false);
				return;
			}

			local posKey = this.getCameraPositionKey() + "|" + s.AnchoredTiles.len();
			foreach (t in s.AnchoredTiles)
				posKey += "," + t.ID;

			if (posKey != s.LastPositionKey)
			{
				s.LastPositionKey = posKey;
				this.callJS("QoL_updateAbilityMenuPositions", this.buildPositionsPayload(s.AnchoredTiles));
			}
			return;
		}

		// If bar wasn't visible yet (e.g. an attack animation just finished while cursor stayed on a valid tile)
		if (!s.IsBarHovered && !::Cursor.isOverUI())
		{
			this.syncMenus(false);
		}
	}

	// Runs _skill.onTargetSelected(_targetTile) to draw vanilla AOE/blocked-LOF map icons,
	// while recording all affected AOE tiles generically without hardcoding any skill.
	// Non-destructively collect all tiles affected by _skill on _targetTile without clearing
	// or duplicating vanilla's active highlighter overlay icons (safe during SkillSelected).
	function collectAffectedTilesSilent( _skill, _targetTile )
	{
		local affectedTiles = [];
		local seenIDs = {};

		local addTile = function( _t )
		{
			if (_t != null && !(_t.ID in seenIDs))
			{
				seenIDs[_t.ID] <- true;
				affectedTiles.push(_t);
			}
		};

		addTile(_targetTile);

		local fromMethod = _skill.getAffectedTiles(_targetTile);
		if (fromMethod != null)
		{
			foreach (t in fromMethod)
				addTile(t);
		}

		local highlighter = ::Tactical.getHighlighter();
		local owner = highlighter;
		if (owner instanceof ::WeakTableRef)
			owner = owner.get();
		if (typeof owner == "instance")
			owner = owner.getclass();

		if (owner != null && "addOverlayIcon" in owner)
		{
			local origAddOverlayIcon = owner.addOverlayIcon;
			local aoeIcon = ::Const.Tactical.Settings.AreaOfEffectIcon;
			owner.addOverlayIcon <- function( _icon, _tile, _x, _y )
			{
				if (_icon == aoeIcon && _tile != null)
					addTile(_tile);

				return null;
			};

			try
			{
				_skill.onTargetSelected(_targetTile);
			}
			catch (err)
			{
			}

			owner.addOverlayIcon <- origAddOverlayIcon;
		}

		return affectedTiles;
	}

	function previewTargetSelection( _skill, _targetTile )
	{
		local affectedTiles = [];
		local seenIDs = {};

		local addTile = function( _t )
		{
			if (_t != null && !(_t.ID in seenIDs))
			{
				seenIDs[_t.ID] <- true;
				affectedTiles.push(_t);
			}
		};

		addTile(_targetTile);

		local fromMethod = _skill.getAffectedTiles(_targetTile);
		if (fromMethod != null)
		{
			foreach (t in fromMethod)
				addTile(t);
		}

		local highlighter = ::Tactical.getHighlighter();
		highlighter.clearOverlayIcons();

		local owner = highlighter;
		if (owner instanceof ::WeakTableRef)
			owner = owner.get();
		if (typeof owner == "instance")
			owner = owner.getclass();

		local canWrap = (owner != null && "addOverlayIcon" in owner);
		if (canWrap)
		{
			local origAddOverlayIcon = owner.addOverlayIcon;
			local aoeIcon = ::Const.Tactical.Settings.AreaOfEffectIcon;
			owner.addOverlayIcon <- function( _icon, _tile, _x, _y )
			{
				if (_icon == aoeIcon && _tile != null)
					addTile(_tile);

				return origAddOverlayIcon.call(this, _icon, _tile, _x, _y);
			};

			try
			{
				_skill.onTargetSelected(_targetTile);
			}
			catch (err)
			{
				owner.addOverlayIcon <- origAddOverlayIcon;
				::logError("QoLCollection previewTargetSelection error: " + err);
				return affectedTiles;
			}
			owner.addOverlayIcon <- origAddOverlayIcon;
		}
		else
		{
			_skill.onTargetSelected(_targetTile);
		}

		return affectedTiles;
	}

	function clearPreview()
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		local isIdleActionState = (::Tactical.isActive() && ("State" in ::Tactical) && ::Tactical.State != null && ::Tactical.State.getCurrentActionState() == null);

		if (s.PreviewSkill != null && !s.PreviewSkill.isNull())
		{
			if (isIdleActionState)
			{
				s.PreviewSkill.get().onTargetDeselected();
			}
		}
		else if (s.IsHoverPreviewActive && isIdleActionState)
		{
			::Tactical.getHighlighter().clearOverlayIcons();
		}

		if (s.IsHoverPreviewActive)
		{
			s.IsHoverPreviewActive = false;
			if (isIdleActionState && ("TurnSequenceBar" in ::Tactical) && ::Tactical.TurnSequenceBar != null)
			{
				::Tactical.TurnSequenceBar.resetActiveEntityCostsPreview();
			}
			if ("ActionList" in ::QoLCollection)
			{
				::QoLCollection.ActionList.stopBlinking();
			}
		}

		s.PreviewSkill = null;
		s.PreviewTile = null;
		s.PreviewAffectedTiles = null;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			local cleared = ::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			if (cleared && ::Tactical.isActive() && ("State" in ::Tactical) && ::Tactical.State != null)
				::QoLCollection.HitchanceOverlay.onFrame();
		}
	}

	function clear()
	{
		if (this.__State == null)
			return;

		this.clearPreview();

		local s = this.__State;
		s.IsBarHovered = false;
		s.HoveredTile = null;
		s.AnchoredTiles = [];
		s.AnchoredEntityID = -1;
		s.LastMenusKey = null;
		s.LastPositionKey = null;
		s.ClickPopupTile = null;
		s.ClickPopupScreenX = null;
		s.ClickPopupScreenY = null;

		if (s.IsVisible)
		{
			s.IsVisible = false;
			this.callJS("QoL_hideAbilityMenus", null);
		}
	}

	function onPopupDismiss()
	{
		this.clear();
	}

	// ---- JS -> Squirrel Callbacks ----

	function onBarMouseEnter( _data )
	{
		if (this.__State == null)
			this.reset();

		this.__State.IsBarHovered = true;
		if (_data != null && typeof _data == "table" && ("tileX" in _data) && ("tileY" in _data))
		{
			this.__State.HoveredTile = this.getTileSafe(_data.tileX, _data.tileY);
		}
	}

	function onBarMouseLeave()
	{
		if (this.__State == null)
			return;

		this.__State.IsBarHovered = false;
		this.__State.HoveredTile = null;
		this.clearPreview();

		// Keep a click-triggered popup open until explicitly dismissed or another action is taken
		if (this.__State.ClickPopupTile != null)
			return;

		if (!this.canShowBar())
		{
			this.clear();
			return;
		}

		local alwaysShow = false;
		if (!alwaysShow && ::Cursor.isOverUI())
		{
			this.clear();
			return;
		}

		this.syncMenus(false);

		if (::Tactical.isActive() && ("State" in ::Tactical) && ::Tactical.State != null)
		{
			::Tactical.State.updateCursorAndTooltip();
		}
	}

	function onSkillHoverEnter( _data )
	{
		if (_data == null || (!this.canShowBar() && !this.isClickPopupOpen()))
			return;

		local active = this.getActivePlayerEntity();
		if (active == null)
			return;

		local skill = active.getSkills().getSkillByID(_data.skillId);
		if (skill == null || skill.isGarbage() || !skill.isUsable() || !skill.isAffordable())
			return;

		local targetTile = this.getTileSafe(_data.tileX, _data.tileY);
		if (skill.isTargeted() && (targetTile == null || !skill.isUsableOn(targetTile)))
			return;

		local s = this.__State;
		if (s.IsHoverPreviewActive && s.PreviewSkill != null && !s.PreviewSkill.isNull() && s.PreviewSkill.get().getID() == skill.getID())
		{
			local sameTile = (s.PreviewTile == null && targetTile == null) || (s.PreviewTile != null && targetTile != null && s.PreviewTile.ID == targetTile.ID);
			if (sameTile)
				return;
		}

		this.clearPreview();

		s.PreviewSkill = ::WeakTableRef(skill);
		s.PreviewTile = targetTile;
		s.IsHoverPreviewActive = true;

		::Tactical.TurnSequenceBar.setActiveEntityCostsPreview({
			ActionPoints = skill.getActionPointCost(),
			Fatigue = skill.getFatigueCost(),
			SkillID = skill.getID()
		});

		local affectedTiles = [];
		if (skill.isTargeted() && targetTile != null)
		{
			affectedTiles = this.previewTargetSelection(skill, targetTile);
		}
		else if (!skill.isTargeted() && skill.isAttack())
		{
			local myTile = active.getTile();
			if (myTile != null)
			{
				for (local d = 0; d < 6; ++d)
				{
					if (!myTile.hasNextTile(d))
						continue;
					local nextTile = myTile.getNextTile(d);
					if (nextTile != null && nextTile.IsVisibleForPlayer && nextTile.IsOccupiedByActor && ::Math.abs(myTile.Level - nextTile.Level) <= 1)
					{
						affectedTiles.push(nextTile);
					}
				}
			}
		}
		s.PreviewAffectedTiles = affectedTiles;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.setPreviewSkill(skill, targetTile, affectedTiles);
		}

		// Blink hit targets in damage-encoded colors (matching skill-bar portrait hover)
		if ("ActionList" in ::QoLCollection && affectedTiles.len() > 0)
		{
			local blinkIds = [];
			local styleMap = {};
			local seen = {};
			foreach (t in affectedTiles)
			{
				if (t == null || !t.IsOccupiedByActor)
					continue;
				local hitActor = t.getEntity();
				if (hitActor == null || !hitActor.isAlive() || !hitActor.isPlacedOnMap() || hitActor.isHiddenToPlayer())
					continue;

				local hid = hitActor.getID();
				if (hid in seen)
					continue;
				seen[hid] <- true;
				blinkIds.push(hid);
				styleMap[hid] <- ::QoLCollection.ActionList.computeTargetBlinkStyle(active, skill, hitActor);
			}
			if (blinkIds.len() > 0)
			{
				::QoLCollection.ActionList.startBlinkTargets(blinkIds, true, styleMap);
			}
		}
	}

	function onSkillHoverLeave( _data )
	{
		if (this.__State != null && _data != null && ("skillId" in _data) && this.__State.PreviewSkill != null && !this.__State.PreviewSkill.isNull())
		{
			if (this.__State.PreviewSkill.get().getID() != _data.skillId)
				return;
		}
		this.clearPreview();
	}

	function onSkillClicked( _data )
	{
		if (_data == null || (!this.canShowBar() && !this.isClickPopupOpen() && !this.canShowClickPopup()))
			return;

		local active = this.getActivePlayerEntity();
		if (active == null)
			return;

		local skill = active.getSkills().getSkillByID(_data.skillId);
		if (skill == null || skill.isGarbage())
			return;

		if (!skill.isUsable() || !skill.isAffordable())
		{
			::Tactical.TurnSequenceBar.flashProgressbars(!skill.isAffordableBasedOnAP(), !skill.isAffordableBasedOnFatigue());
			return;
		}

		local targetTile = skill.isTargeted() ? this.getTileSafe(_data.tileX, _data.tileY) : active.getTile();
		if (targetTile == null)
			return;

		if (skill.isTargeted() && !skill.isUsableOn(targetTile))
			return;

		this.clear();

		local state = ::Tactical.State;
		state.m.WasInCameraMovementMode = false;
		state.m.SelectedSkillID = skill.getID();
		state.m.CurrentActionState = ::Const.Tactical.ActionState.SkillSelected;
		state.executeEntitySkill(active, targetTile);

		this.markDirty(true);
		if ("ActionList" in ::QoLCollection)
		{
			::QoLCollection.ActionList.markDirty(true);
		}
		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.markDirty(true);
		}
		if ("StatusOverlay" in ::QoLCollection)
		{
			::QoLCollection.StatusOverlay.markDirty(true);
		}
	}

	function onSwapHoverEnter( _data )
	{
		if (_data == null || (!this.canShowBar() && !this.isClickPopupOpen()))
			return;

		local active = this.getActivePlayerEntity();
		if (active == null)
			return;

		this.clearPreview();

		local apCost = ("apCost" in _data && _data.apCost != null) ? _data.apCost : 0;
		this.__State.IsHoverPreviewActive = true;
		::Tactical.TurnSequenceBar.setActiveEntityCostsPreview({
			ActionPoints = apCost,
			Fatigue = 0,
			SkillID = ""
		});
	}

	function onSwapHoverLeave()
	{
		this.clearPreview();
	}

	function onSwapClicked( _data )
	{
		if (_data == null || (!this.canShowBar() && !this.isClickPopupOpen() && !this.canShowClickPopup()))
			return;

		local wasClickPopup = this.isClickPopupOpen();
		local active = this.getActivePlayerEntity();
		if (active == null)
			return;

		local charScreen = ::Tactical.State.m.CharacterScreen;
		if (charScreen == null)
			return;

		local items = active.getItems();
		local item = items.getItemByInstanceID(_data.instanceId);
		if (item == null || !item.isChangeableInBattle())
			return;

		local targetItems = charScreen.helper_queryEquipmentTargetItems(items, item);
		local unlockedSlots = items.getUnlockedBagSlots();
		local emptyBagSlots = 0;
		for (local i = 0; i < unlockedSlots; ++i)
		{
			if (items.getItemAtBagSlot(i) == null)
				++emptyBagSlots;
		}
		if (emptyBagSlots < targetItems.slotsNeeded - 1)
		{
			::Tactical.EventLog.log("[color=" + ::Const.UI.Color.NegativeValue + "]Not enough space in bag to swap items![/color]");
			return;
		}

		local involved = [item, targetItems.firstItem, targetItems.secondItem];
		items.getActionCost(involved);

		if (!items.isActionAffordable(involved))
		{
			::Tactical.TurnSequenceBar.flashProgressbars(true, false);
			return;
		}

		this.clearPreview();

		local bagSlot = ("bagSlot" in _data) ? _data.bagSlot : null;
		local res = charScreen.onEquipBagItem([active.getID(), item.getInstanceID(), bagSlot]);
		if (res == null || res == false || (typeof res == "table" && "error" in res))
			return;

		::Tactical.TurnSequenceBar.updateEntity(active.getID());

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.markDirty(true);
			::QoLCollection.HitchanceOverlay.onFrame();
		}
		if ("ActionList" in ::QoLCollection)
		{
			::QoLCollection.ActionList.markDirty(true);
		}

		// Rebuild popup or menus immediately with the updated weapons & skills
		this.markDirty(true);
		if (active.isAlive() && active.isPlacedOnMap())
		{
			if (wasClickPopup)
				this.refreshClickPopup(true);
			else
				this.syncMenus(true);
		}
		else
		{
			this.clear();
		}
	}

	// Builds a rich tooltip for hovering a skill button in our floating tile bar:
	// the skill's full vanilla/Reforged/Hardened tooltip plus target hit chance & hit factors.
	function buildSkillButtonTooltip( _entityId, _skillId, _tileCoordStr )
	{
		local entity = ::Tactical.getEntityByID(_entityId);
		if (entity == null || !entity.isAlive() || !entity.isPlacedOnMap())
			return null;

		local skill = entity.getSkills().getSkillByID(_skillId);
		if (skill == null || skill.isGarbage())
			return null;

		local tooltip = clone skill.getTooltip();

		if (!skill.isTargeted() || _tileCoordStr == null || typeof _tileCoordStr != "string")
			return tooltip;

		local commaIdx = _tileCoordStr.find(",");
		if (commaIdx == null)
			return tooltip;

		local tileX = _tileCoordStr.slice(0, commaIdx).tointeger();
		local tileY = _tileCoordStr.slice(commaIdx + 1).tointeger();
		local targetTile = this.getTileSafe(tileX, tileY);
		if (targetTile == null)
			return tooltip;

		if (skill.isAttack() || skill.isTargeted())
		{
			local nextId = 900;
			local listedIDs = {};

			if (targetTile.IsOccupiedByActor)
			{
				local target = targetTile.getEntity();
				if (target != null && target.isAlive() && !target.isHiddenToPlayer() && target.isAttackable())
				{
					listedIDs[target.getID()] <- true;
					local isAlly = target.isAlliedWith(entity);
					local color = isAlly ? ::Const.UI.Color.NegativeValue : ::Const.UI.Color.PositiveValue;
					local hc = null;

					if (skill.isUsingHitchance() && (skill.isAttack() || skill.getID() == "actives.rf_hook_shield"))
					{
						hc = skill.getHitchance(target);
						tooltip.push({
							id = nextId++,
							type = "headerText",
							icon = "ui/icons/hitchance.png",
							children = skill.getHitFactors(targetTile),
							text = "[color=" + color + "]" + hc + "%[/color] chance to hit " + target.getName()
						});
					}

					local statusInfo = !isAlly ? ::QoLCollection.StatusChance.calculate(entity, skill, target, hc) : null;
					local killInfo = skill.isAttack() ? ::QoLCollection.KillChance.calculate(entity, skill, target) : null;

					if (statusInfo != null)
					{
						local statusDetail = "";
						if (statusInfo.Reason != null)
							statusDetail = " (" + statusInfo.Reason + ")";
						else if (hc != null && statusInfo.OnHitChance < 100)
							statusDetail = format(" (%i%% on hit)", statusInfo.OnHitChance);

						tooltip.push({
							id = nextId++,
							type = "text",
							icon = "ui/icons/special.png",
							text = "[color=#f5dc4c]" + statusInfo.Chance + "%[/color] chance to apply " + statusInfo.Label + statusDetail
						});
					}
					else if (killInfo != null)
					{
						local fmtRange = function( _cur, _avg, _err )
						{
							return _err > 0 ? format("%i - %i +/- %i%%", _cur, _avg, _err) : format("%i - %i%%", _cur, _avg);
						};

						if (killInfo.HeadChance < 100)
						{
							local bodyLethal = killInfo.BodyAvgKills ? " [color=#ffd85c](Lethal)[/color]" : "";
							local bodyArmorPart = killInfo.BodyHasArmor ? ("armor [color=#b8bcc2]" + fmtRange(killInfo.BodyCurArmorPct, killInfo.BodyArmorPct, killInfo.BodyArmorErr) + "[/color], ") : "";
							tooltip.push({
								id = nextId++,
								type = "text",
								icon = killInfo.BodyAvgKills ? "ui/icons/kills.png" : "ui/icons/regular_damage.png",
								text = "Body: " + bodyArmorPart + "HP [color=#e8524a]" + fmtRange(killInfo.CurHpPct, killInfo.BodyHpPct, killInfo.BodyHpErr) + "[/color]" + bodyLethal
							});
						}

						if (killInfo.HeadChance > 0)
						{
							local headLethal = killInfo.HeadAvgKills ? " [color=#ffd85c](Lethal)[/color]" : "";
							local headArmorPart = killInfo.HeadHasArmor ? ("armor [color=#b8bcc2]" + fmtRange(killInfo.HeadCurArmorPct, killInfo.HeadArmorPct, killInfo.HeadArmorErr) + "[/color], ") : "";
							tooltip.push({
								id = nextId++,
								type = "text",
								icon = killInfo.HeadAvgKills ? "ui/icons/kills.png" : "ui/icons/chance_to_hit_head.png",
								text = "Head ([color=#e8c468]" + killInfo.HeadChance + "%[/color]): " + headArmorPart + "HP [color=#e8524a]" + fmtRange(killInfo.CurHpPct, killInfo.HeadHpPct, killInfo.HeadHpErr) + "[/color]" + headLethal
							});
						}
					}

					if (false && killInfo != null && killInfo.Total > 0)
					{
						local breakdown = "";
						if (killInfo.HeadChance == 100)
							breakdown = " (Headshot)";
						else if (killInfo.HeadChance > 0 && killInfo.HeadChance < 100)
							breakdown = format(" (Head: %i%%, Body: %i%%)", killInfo.Head, killInfo.Body);

						local killColor = killInfo.Total > 0 ? color : ::Const.UI.Color.NegativeValue;
						tooltip.push({
							id = nextId++,
							type = "text",
							icon = "ui/icons/kills.png",
							text = "[color=" + killColor + "]" + killInfo.Total + "%[/color] chance to kill if hit" + breakdown
						});
					}
				}
			}

			local previewAffected = (this.__State != null && this.__State.PreviewAffectedTiles != null) ? this.__State.PreviewAffectedTiles : null;
			if (previewAffected == null && ("ActionList" in ::QoLCollection))
				previewAffected = ::QoLCollection.ActionList.getPreviewAffectedTiles();

			if (skill.isAttack() && previewAffected != null)
			{
				foreach (aoeTile in previewAffected)
				{
					if (aoeTile == null || !aoeTile.IsOccupiedByActor)
						continue;

					local aoeTarget = aoeTile.getEntity();
					if (aoeTarget == null || !aoeTarget.isAlive() || aoeTarget.isHiddenToPlayer() || !aoeTarget.isAttackable())
						continue;

					local tid = aoeTarget.getID();
					if (tid in listedIDs)
						continue;
					listedIDs[tid] <- true;

					local isAlly = aoeTarget.isAlliedWith(entity);
					local color = isAlly ? ::Const.UI.Color.NegativeValue : ::Const.UI.Color.PositiveValue;
					local prefix = isAlly ? "Ally! " : "";
					local showKill = false;
					local killInfo = ::QoLCollection.KillChance.calculate(entity, skill, aoeTarget);
					local killText = (showKill && killInfo != null) ? format(" ([color=%s]%i%%[/color] kill)", color, killInfo.Total) : "";

					if (skill.isUsingHitchance())
					{
						local hc = skill.getHitchance(aoeTarget);
						tooltip.push({
							id = nextId++,
							type = "text",
							icon = isAlly ? "ui/tooltips/warning.png" : "ui/icons/hitchance.png",
							text = prefix + "[color=" + color + "]" + hc + "%[/color] chance to hit " + aoeTarget.getName() + killText
						});
					}
					else if (killInfo != null)
					{
						tooltip.push({
							id = nextId++,
							type = "text",
							icon = isAlly ? "ui/tooltips/warning.png" : "ui/icons/kills.png",
							text = prefix + "[color=" + color + "]" + killInfo.Total + "%[/color] chance to kill " + aoeTarget.getName()
						});
					}
				}
			}
		}

		return tooltip;
	}
};

::QoLCollection.OneClick.reset();
