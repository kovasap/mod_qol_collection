// Enemy hit-chance overlay & bar damage-preview feed in tactical combat.
// Displayed at the bottom-right of each enemy portrait (on top of the morale flag):
//   - Hit chance % (colored red -> green)
// Feeds expected armor & health damage previews to MoraleBars so the compact bars
// blink the exact portion of armor and health that the attack would remove.
// Shows the basic attack (slot 1) by default, and live-updates when hovering a skill icon
// in the bottom bar, selecting a skill (click or number key), or hovering a target portrait.
// Overrides Hardened's attack hit-chance overlay when enabled.
::QoLCollection.HitchanceOverlay <- {
	__RecomputeInterval = 0.1,
	__State = null,

	function reset()
	{
		this.__State = {
			IsDirty = true,
			IsComputing = false,
			LastKey = null,
			LastComputeTime = -1.0,
			LastPositionKey = null,
			Entries = null,				// null when hidden; array of { ID, Hitchance, ArmorDmgPct, HpDmgPct, HpLethal, IsAlly, IsPreview }
			LabelAnchors = [],			// CSS-pixel anchors [{ x, y }] for lightweight proximity cursor dodge
			CursorWasNear = false,
			HasDamagePreviews = false,
			PreviewSkill = null,		// WeakTableRef to target-specific hovered skill, or null
			PreviewTile = null,			// Target tile of target-specific hovered skill, or null
			PreviewAffectedTiles = null,
			HoveredBarSkillID = null	// Skill ID currently hovered in the bottom skill bar
		};
	}

	function markDirty( _force = false )
	{
		if (this.__State == null || this.__State.IsComputing)
			return;

		this.__State.IsDirty = true;
		if (_force)
			this.__State.LastKey = null;
	}

	function isAnyOverlayEnabled()
	{
		return ::QoLCollection.getSetting("EnableBaseHitchanceOverlay") == true
			|| ::QoLCollection.getSetting("ShowOverlayArmorDmgPct") == true
			|| ::QoLCollection.getSetting("ShowOverlayHealthDmgPct") == true;
	}

	function setPreviewSkill( _skill, _targetTile, _affectedTiles )
	{
		if (this.__State == null)
			this.reset();

		this.__State.PreviewSkill = _skill == null ? null : ::WeakTableRef(_skill);
		this.__State.PreviewTile = _targetTile;
		this.__State.PreviewAffectedTiles = _affectedTiles;
		this.__State.LastKey = null;
		this.__State.IsDirty = true;
		this.onFrame();
	}

	function clearPreviewSkill()
	{
		if (this.__State == null)
			return false;

		if (this.__State.PreviewSkill != null || this.__State.PreviewTile != null)
		{
			this.__State.PreviewSkill = null;
			this.__State.PreviewTile = null;
			this.__State.PreviewAffectedTiles = null;
			this.__State.LastKey = null;
			this.__State.IsDirty = true;
			return true;
		}
		return false;
	}

	function setHoveredBarSkill( _skillId )
	{
		if (this.__State == null)
			this.reset();

		if (this.__State.HoveredBarSkillID == _skillId)
			return;

		this.__State.HoveredBarSkillID = _skillId;
		this.__State.LastKey = null;
		this.__State.IsDirty = true;
		this.onFrame();
	}

	function clearHoveredBarSkill( _skillId = null )
	{
		if (this.__State == null)
			return;

		if (_skillId != null && this.__State.HoveredBarSkillID != _skillId)
			return;

		if (this.__State.HoveredBarSkillID != null)
		{
			this.__State.HoveredBarSkillID = null;
			this.__State.LastKey = null;
			this.__State.IsDirty = true;
			this.onFrame();
		}
	}

	function isReforgedOverlayActive()
	{
		return ("Reforged" in ::getroottable())
			&& ::Reforged != null
			&& ("HitchanceOverlay" in ::Reforged)
			&& ::Reforged.HitchanceOverlay != null
			&& ::Reforged.HitchanceOverlay.isShowingLabels();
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

	function clear()
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		s.LastKey = null;
		s.LastPositionKey = null;
		s.LabelAnchors = [];
		s.CursorWasNear = false;
		if (s.Entries != null)
		{
			s.Entries = null;
			this.callJS("QoL_clearHitchanceLabels", null);
		}
		if (s.HasDamagePreviews && ("MoraleBars" in ::QoLCollection))
		{
			s.HasDamagePreviews = false;
			::QoLCollection.MoraleBars.setDamagePreviews(null);
		}
	}

	function getCameraState()
	{
		local camera = ::Tactical.getCamera();
		local pos = camera.getPos();
		return {
			X = pos.X,
			Y = pos.Y,
			Zoom = camera.Zoom,
			Level = camera.Level,
			UIScale = ::Settings.getVideoMode().UIScale
		};
	}

	function getPositionKey( _camera )
	{
		local ret = format("%f,%f,%f,%i,%f", _camera.X, _camera.Y, _camera.Zoom, _camera.Level, _camera.UIScale);
		if (this.__State.Entries != null)
		{
			local nav = ::Tactical.getNavigator();
			foreach (entry in this.__State.Entries)
			{
				local actor = ::Tactical.getEntityByID(entry.ID);
				if (actor != null && nav.isTravelling(actor))
					ret += "|" + entry.ID;
			}
		}
		return ret;
	}

	// Anchored at the bottom-right of each character portrait (on top of the morale flag)
	function getLabelPosition( _actor, _camera )
	{
		local ret = {
			id = _actor.getID(),
			x = 0.0,
			y = 0.0,
			scale = 1.0,
			visible = false
		};

		if (!_actor.isAlive() || !_actor.isPlacedOnMap() || _actor.isHiddenToPlayer() || ::Tactical.getNavigator().isTravelling(_actor))
			return ret;

		local tile = _actor.getTile();
		local f = 1.0 / (_camera.Zoom * _camera.UIScale);
		local zoomScale = ::Math.maxf(0.55, ::Math.minf(1.10, 1.0 / _camera.Zoom));
		local scaleSetting = ::QoLCollection.getSetting("HitchanceOverlayScale");
		if (scaleSetting == null || scaleSetting <= 0)
			scaleSetting = 1.0;

		ret.visible = true;
		ret.scale = zoomScale * (1.5 / _camera.UIScale) * scaleSetting;

		if (tile.Level > _camera.Level)
		{
			// Bottom-right corner of the elevated portrait marker
			local levelDrop = (tile.Level - _camera.Level) * 40.0;
			local markerRadius = 20.0 / _camera.UIScale;
			ret.x = (tile.Pos.X - _camera.X) * f + markerRadius;
			ret.y = (_camera.Y - tile.Pos.Y + levelDrop) * f + markerRadius;
			return ret;
		}

		// Bottom-right corner of the character portrait (directly over the morale flag)
		ret.x = (tile.Pos.X + 40.0 - _camera.X) * f;
		ret.y = (_camera.Y - tile.Pos.Y + 14.0) * f;
		return ret;
	}

	function updateLabelAnchors( _uiData, _camera )
	{
		local vm = ::Settings.getVideoMode();
		local uiScale = (_camera.UIScale > 0) ? _camera.UIScale : 1.0;
		local halfW = (vm.Width / uiScale) * 0.5;
		local halfH = (vm.Height / uiScale) * 0.5;
		local anchors = [];
		foreach (d in _uiData)
		{
			if (d.visible)
			{
				anchors.push({
					x = halfW + d.x,
					y = halfH + d.y
				});
			}
		}
		this.__State.LabelAnchors = anchors;
	}

	function onMouseMove( _physX, _physY )
	{
		if (this.__State == null || this.__State.Entries == null || this.__State.LabelAnchors.len() == 0)
			return;

		local vm = ::Settings.getVideoMode();
		local uiScale = (vm.UIScale > 0) ? vm.UIScale : 1.0;
		local cssX = _physX / uiScale;
		local cssY = _physY / uiScale;

		local near = false;
		foreach (a in this.__State.LabelAnchors)
		{
			if (::Math.abs(cssX - a.x) <= 105.0 && ::Math.abs(cssY - a.y) <= 85.0)
			{
				near = true;
				break;
			}
		}

		if (near || this.__State.CursorWasNear)
		{
			this.__State.CursorWasNear = near;
			this.callJS("QoL_setHitchanceCursor", { x = cssX, y = cssY });
		}
	}

	function buildUIData( _entries, _camera )
	{
		local opacitySetting = ::QoLCollection.getSetting("AbilityMenuOpacity");
		local opacity = opacitySetting == null ? 1.0 : ::Math.maxf(0.15, ::Math.minf(1.0, opacitySetting.tofloat()));

		local ret = [];
		foreach (entry in _entries)
		{
			local actor = ::Tactical.getEntityByID(entry.ID);
			if (actor == null)
				continue;

			if (entry.Hitchance == null)
				continue;

			local data = this.getLabelPosition(actor, _camera);
			data.hitchance <- entry.Hitchance;
			data.isAlly <- entry.IsAlly;
			data.isPreview <- entry.IsPreview;
			data.opacity <- opacity;
			ret.push(data);
		}
		this.updateLabelAnchors(ret, _camera);
		return ret;
	}

	function buildPositionsUIData( _entries, _camera )
	{
		local ret = [];
		foreach (entry in _entries)
		{
			local actor = ::Tactical.getEntityByID(entry.ID);
			if (actor == null)
			{
				ret.push({ id = entry.ID, x = 0.0, y = 0.0, scale = 1.0, visible = false });
			}
			else
			{
				ret.push(this.getLabelPosition(actor, _camera));
			}
		}
		this.updateLabelAnchors(ret, _camera);
		return ret;
	}

	// Compute exact bar damage preview values (in actual head armor, body armor, and HP points)
	// for whichever body part is more likely to be hit (body by default, head when HeadChance > 50).
	// For dual-part attacks such as Split Man, previews BOTH head and body armor plus combined HP damage.
	function computeBarDamagePreview( _activeEntity, _skill, _target, _showArmor, _showHp )
	{
		local ret = { HeadDmgAbs = 0.0, BodyDmgAbs = 0.0, HpDmgAbs = 0.0, HpLethal = false };
		if (!_showArmor && !_showHp)
			return ret;

		local info = ::QoLCollection.KillChance.calculate(_activeEntity, _skill, _target);
		if (info == null)
			return ret;

		local useHead = (info.HeadChance > 50);
		if (_showArmor)
		{
			if (info.IsDualBodyPart)
			{
				if (useHead)
				{
					if (info.HeadHasArmor && info.HeadAvgArmorDmg > 0.0)
						ret.HeadDmgAbs = info.HeadAvgArmorDmg;
					if (info.HeadSecHasArmor && info.HeadSecAvgArmorDmg > 0.0)
						ret.BodyDmgAbs = info.HeadSecAvgArmorDmg;
				}
				else
				{
					if (info.BodyHasArmor && info.BodyAvgArmorDmg > 0.0)
						ret.BodyDmgAbs = info.BodyAvgArmorDmg;
					if (info.BodySecHasArmor && info.BodySecAvgArmorDmg > 0.0)
						ret.HeadDmgAbs = info.BodySecAvgArmorDmg;
				}
			}
			else
			{
				if (useHead && info.HeadHasArmor && info.HeadAvgArmorDmg > 0.0)
					ret.HeadDmgAbs = info.HeadAvgArmorDmg;
				else if (!useHead && info.BodyHasArmor && info.BodyAvgArmorDmg > 0.0)
					ret.BodyDmgAbs = info.BodyAvgArmorDmg;
			}
		}
		if (_showHp)
		{
			local rawRemHp = useHead ? info.HeadRawRemHpPct : info.BodyRawRemHpPct;
			local avgHpDmg = useHead ? info.HeadAvgHpDmg : info.BodyAvgHpDmg;
			if (rawRemHp >= 100)
			{
				ret.HpLethal = true;
				ret.HpDmgAbs = _target.getHitpoints().tofloat();
			}
			else if (avgHpDmg > 0.0)
			{
				ret.HpDmgAbs = avgHpDmg;
			}
		}
		return ret;
	}

	function syncMoraleBarPreviews( _entries )
	{
		if (!("MoraleBars" in ::QoLCollection))
			return;

		if (_entries == null || _entries.len() == 0)
		{
			if (this.__State != null && this.__State.HasDamagePreviews)
			{
				this.__State.HasDamagePreviews = false;
				::QoLCollection.MoraleBars.setDamagePreviews(null);
			}
			return;
		}

		local previews = {};
		foreach (entry in _entries)
		{
			if (entry.HeadDmgAbs > 0.0 || entry.BodyDmgAbs > 0.0 || entry.HpDmgAbs > 0.0 || entry.HpLethal)
			{
				previews[entry.ID] <- {
					headDmgAbs = entry.HeadDmgAbs,
					bodyDmgAbs = entry.BodyDmgAbs,
					hpDmgAbs = entry.HpDmgAbs,
					hpLethal = entry.HpLethal
				};
			}
		}

		local hasPreviews = previews.len() > 0;
		if (this.__State != null)
		{
			if (!hasPreviews && !this.__State.HasDamagePreviews)
				return;
			this.__State.HasDamagePreviews = hasPreviews;
		}
		::QoLCollection.MoraleBars.setDamagePreviews(hasPreviews ? previews : null);
	}

	// Target-specific preview (hovering a target portrait above a skill or hovering a tile bar ability)
	function computePreviewEntries( _activeEntity, _skill, _targetTile, _affectedTiles, _showHC, _showArmor, _showHp )
	{
		local entries = [];
		if (_skill == null || _skill.isGarbage())
			return entries;

		local usesHC = _skill.isUsingHitchance() && (_skill.isAttack() || _skill.getID() == "actives.rf_hook_shield");
		if (!usesHC && !_skill.isAttack())
			return entries;

		local tiles = [];
		if (_affectedTiles != null && _affectedTiles.len() > 0)
		{
			tiles = _affectedTiles;
		}
		else if (_targetTile != null)
		{
			tiles = [_targetTile];
		}

		local seen = {};
		foreach (tile in tiles)
		{
			if (tile == null || !tile.IsOccupiedByActor)
				continue;

			local target = tile.getEntity();
			if (target == null || !target.isAlive() || !target.isPlacedOnMap() || target.isHiddenToPlayer() || !target.isAttackable())
				continue;

			local id = target.getID();
			if (id in seen)
				continue;
			seen[id] <- true;

			local hc = (_showHC && usesHC) ? _skill.getHitchance(target) : null;
			local dmg = this.computeBarDamagePreview(_activeEntity, _skill, target, _showArmor, _showHp);
			if (hc == null && dmg.HeadDmgAbs <= 0.0 && dmg.BodyDmgAbs <= 0.0 && dmg.HpDmgAbs <= 0.0 && !dmg.HpLethal)
				continue;

			entries.push({
				ID = id,
				Hitchance = hc,
				HeadDmgAbs = dmg.HeadDmgAbs,
				BodyDmgAbs = dmg.BodyDmgAbs,
				HpDmgAbs = dmg.HpDmgAbs,
				HpLethal = dmg.HpLethal,
				IsAlly = target.isAlliedWith(_activeEntity),
				IsPreview = true
			});
		}

		return entries;
	}

	// Evaluate a specific skill (hovered in skill bar, selected via click/hotkey, or default slot 1)
	// against all visible targetable enemies in range.
	function computeSkillEntries( _activeEntity, _skill, _isPreview, _showHC, _showArmor, _showHp )
	{
		local entries = [];
		if (_skill == null || _skill.isGarbage() || !_skill.isUsable() || !_skill.isAffordable())
			return entries;

		local usesHC = _skill.isUsingHitchance() && (_skill.isAttack() || _skill.getID() == "actives.rf_hook_shield");
		if (!usesHC && !_skill.isAttack())
			return entries;

		local myTile = _activeEntity.getTile();
		if (myTile == null)
			return entries;

		local self = this;
		local seen = {};
		local addEnemy = function( _enemy )
		{
			if (_enemy == null || !_enemy.isAlive() || !_enemy.isPlacedOnMap() || _enemy.isHiddenToPlayer())
				return;
			if (_enemy.isAlliedWith(_activeEntity) || !_enemy.isAttackable())
				return;

			local eid = _enemy.getID();
			if (eid in seen)
				return;
			seen[eid] <- true;

			local hc = (_showHC && usesHC) ? _skill.getHitchance(_enemy) : null;
			local dmg = self.computeBarDamagePreview(_activeEntity, _skill, _enemy, _showArmor, _showHp);
			if (hc == null && dmg.HeadDmgAbs <= 0.0 && dmg.BodyDmgAbs <= 0.0 && dmg.HpDmgAbs <= 0.0 && !dmg.HpLethal)
				return;

			entries.push({
				ID = eid,
				Hitchance = hc,
				HeadDmgAbs = dmg.HeadDmgAbs,
				BodyDmgAbs = dmg.BodyDmgAbs,
				HpDmgAbs = dmg.HpDmgAbs,
				HpLethal = dmg.HpLethal,
				IsAlly = false,
				IsPreview = _isPreview
			});
		};

		if (!_skill.isTargeted())
		{
			// Untargeted attacks such as Round Swing hit adjacent tiles
			for (local d = 0; d < 6; ++d)
			{
				if (!myTile.hasNextTile(d))
					continue;
				local nextTile = myTile.getNextTile(d);
				if (nextTile != null && nextTile.IsVisibleForPlayer && nextTile.IsOccupiedByActor && ::Math.abs(myTile.Level - nextTile.Level) <= 1)
				{
					addEnemy(nextTile.getEntity());
				}
			}
			return entries;
		}

		foreach (enemy in ::Tactical.Entities.getAllInstancesAsArray())
		{
			if (enemy == null || !enemy.isAlive() || !enemy.isPlacedOnMap() || enemy.isHiddenToPlayer())
				continue;
			if (enemy.isAlliedWith(_activeEntity) || !enemy.isAttackable())
				continue;

			local enemyTile = enemy.getTile();
			if (enemyTile == null || !enemyTile.IsVisibleForPlayer)
				continue;

			if (_skill.isInRange(enemyTile) && _skill.isUsableOn(enemyTile))
			{
				addEnemy(enemy);
			}
		}

		return entries;
	}

	// Default mode: evaluate the basic attack in slot 1 (falling back to the first usable hit-chance attack)
	function computeBaseEntries( _activeEntity, _showHC, _showArmor, _showHp )
	{
		local activeSkills = _activeEntity.getSkills().queryActives();
		local basicSkill = null;

		// Prefer the skill in the 1 position (index 0)
		if (activeSkills.len() > 0)
		{
			local first = activeSkills[0];
			if (first != null && !first.isGarbage() && !first.isHidden() && first.isTargeted() && first.isAttack() && first.isUsingHitchance() && first.isUsable() && first.isAffordable())
			{
				basicSkill = first;
			}
		}

		if (basicSkill == null)
		{
			foreach (s in activeSkills)
			{
				if (s == null || s.isGarbage() || s.isHidden())
					continue;
				if (!s.isTargeted() || !s.isAttack() || !s.isUsingHitchance())
					continue;
				if (!s.isUsable() || !s.isAffordable())
					continue;

				basicSkill = s;
				break;
			}
		}

		if (basicSkill == null)
			return [];

		return this.computeSkillEntries(_activeEntity, basicSkill, false, _showHC, _showArmor, _showHp);
	}

	function canShow()
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
			return false;

		// Show when idle, when a skill is selected, or keep steady while walking;
		// hide only during movement path preview (ComputePath) so ZOC previews stay clean.
		local actionState = state.getCurrentActionState();
		if (actionState != null && actionState != ::Const.Tactical.ActionState.SkillSelected && actionState != ::Const.Tactical.ActionState.TravelPath)
			return false;

		return true;
	}

	function getActivePlayerEntity( _allowTravelling = false )
	{
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return null;

		local active = ::Tactical.TurnSequenceBar.getActiveEntity();
		if (active == null || !active.isAlive() || !active.isPlacedOnMap() || !active.isPlayerControlled())
			return null;

		if (!_allowTravelling && ::Tactical.getNavigator().isTravelling(active))
			return null;

		return active;
	}

	function onFrame()
	{
		if (this.__State == null)
			this.reset();

		if (!this.canShow())
		{
			this.clear();
			return;
		}

		local active = this.getActivePlayerEntity(true);
		if (active == null)
		{
			this.clear();
			return;
		}

		// While the active player is walking between tiles, keep existing labels smoothly positioned
		// instead of clearing and blinking them away; recompute immediately on arrival.
		if (::Tactical.getNavigator().isTravelling(active))
		{
			if (this.__State.Entries != null)
			{
				local camera = this.getCameraState();
				local posKey = this.getPositionKey(camera);
				if (posKey != this.__State.LastPositionKey)
				{
					this.__State.LastPositionKey = posKey;
					this.callJS("QoL_updateHitchancePositions", this.buildPositionsUIData(this.__State.Entries, camera));
				}
			}
			return;
		}

		local showHC = ::QoLCollection.getSetting("EnableBaseHitchanceOverlay") == true;
		local showArmor = ::QoLCollection.getSetting("ShowOverlayArmorDmgPct") == true;
		local showHp = ::QoLCollection.getSetting("ShowOverlayHealthDmgPct") == true;

		if (!showHC && !showArmor && !showHp)
		{
			this.clear();
			return;
		}

		local s = this.__State;
		local state = ::Tactical.State;
		local previewSkill = (s.PreviewSkill != null && !s.PreviewSkill.isNull()) ? s.PreviewSkill.get() : null;
		local hoveredBarSkill = (s.HoveredBarSkillID != null) ? active.getSkills().getSkillByID(s.HoveredBarSkillID) : null;
		local selectedSkill = null;
		if (state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected && state.getSelectedSkillID() != null)
		{
			selectedSkill = active.getSkills().getSkillByID(state.getSelectedSkillID());
		}

		local mode = "base";
		local activeSkillID = "";
		if (previewSkill != null)
		{
			mode = "target_preview";
			activeSkillID = previewSkill.getID();
		}
		else if (hoveredBarSkill != null)
		{
			mode = "bar_hover";
			activeSkillID = hoveredBarSkill.getID();
		}
		else if (selectedSkill != null)
		{
			mode = "selected";
			activeSkillID = selectedSkill.getID();
		}
		else if (this.isReforgedOverlayActive())
		{
			this.clear();
			return;
		}

		local myTile = active.getTile();
		local previewTileID = s.PreviewTile != null ? s.PreviewTile.ID : -1;
		local mainhand = active.getItems().getItemAtSlot(::Const.ItemSlot.Mainhand);
		local mainhandID = mainhand != null ? mainhand.getInstanceID() : "";
		local scaleSetting = ::QoLCollection.getSetting("HitchanceOverlayScale");
		local opacitySetting = ::QoLCollection.getSetting("AbilityMenuOpacity");

		local key = format("%s|%i|%i|%i|%i|%s|%s|%i|%f|%.2f|%i|%i|%i",
			mode,
			active.getID(),
			myTile.ID,
			active.getActionPoints(),
			active.getFatigue(),
			mainhandID,
			activeSkillID,
			previewTileID,
			scaleSetting == null ? 1.0 : scaleSetting.tofloat(),
			opacitySetting == null ? 1.0 : opacitySetting.tofloat(),
			showHC ? 1 : 0,
			showArmor ? 1 : 0,
			showHp ? 1 : 0
		);

		local now = ::Time.getRealTimeF();
		if (key != s.LastKey || (s.IsDirty && now - s.LastComputeTime >= this.__RecomputeInterval))
		{
			s.LastKey = key;
			s.LastComputeTime = now;
			s.IsDirty = false;

			local entries = [];
			s.IsComputing = true;
			try
			{
				if (mode == "target_preview")
				{
					entries = this.computePreviewEntries(active, previewSkill, s.PreviewTile, s.PreviewAffectedTiles, true, showArmor, showHp);
				}
				else if (mode == "bar_hover")
				{
					entries = this.computeSkillEntries(active, hoveredBarSkill, true, true, showArmor, showHp);
				}
				else if (mode == "selected")
				{
					entries = this.computeSkillEntries(active, selectedSkill, true, true, showArmor, showHp);
				}
				else
				{
					entries = this.computeBaseEntries(active, showHC, showArmor, showHp);
				}
			}
			catch (err)
			{
				s.IsComputing = false;
				::logError("QoLCollection HitchanceOverlay compute error: " + err);
				this.clear();
				return;
			}
			s.IsComputing = false;

			if (entries.len() == 0)
			{
				if (s.Entries != null)
				{
					s.Entries = null;
					this.callJS("QoL_clearHitchanceLabels", null);
				}
				this.syncMoraleBarPreviews(null);
				return;
			}

			s.Entries = entries;
			this.syncMoraleBarPreviews(entries);
			local camera = this.getCameraState();
			s.LastPositionKey = this.getPositionKey(camera);
			local uiData = this.buildUIData(entries, camera);
			if (uiData.len() > 0)
			{
				this.callJS("QoL_setHitchanceLabels", uiData);
				this.onMouseMove(::Cursor.getX(), ::Cursor.getY());
			}
			else
			{
				this.callJS("QoL_clearHitchanceLabels", null);
			}
			return;
		}

		if (s.Entries == null)
			return;

		local camera = this.getCameraState();
		local posKey = this.getPositionKey(camera);
		if (posKey != s.LastPositionKey)
		{
			s.LastPositionKey = posKey;
			this.callJS("QoL_updateHitchancePositions", this.buildPositionsUIData(s.Entries, camera));
			this.onMouseMove(::Cursor.getX(), ::Cursor.getY());
		}
	}
};

::QoLCollection.HitchanceOverlay.reset();

// Suppress Reforged's duplicate hit-chance overlay during SkillSelected or active QoL skill/target
// hover previews when our overlay is active, so its labels never overlap or block clicking targets.
if (("Reforged" in ::getroottable()) && ::Reforged != null
	&& ("HitchanceOverlay" in ::Reforged) && ::Reforged.HitchanceOverlay != null
	&& ("getSubject" in ::Reforged.HitchanceOverlay))
{
	local origRFGetSubject = ::Reforged.HitchanceOverlay.getSubject;
	::Reforged.HitchanceOverlay.getSubject = function()
	{
		if (::QoLCollection.getSetting("EnableBaseHitchanceOverlay") == true
			&& ::Tactical.isActive()
			&& ("State" in ::Tactical) && ::Tactical.State != null)
		{
			local qolState = ::QoLCollection.HitchanceOverlay.__State;
			local qolPreviewing = (qolState != null && (qolState.HoveredBarSkillID != null || qolState.PreviewSkill != null));
			if (qolPreviewing || ::Tactical.State.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected)
			{
				return null;
			}
		}
		local fn = origRFGetSubject.bindenv(this);
		return fn();
	};
}
