// Auto-Prime on Mouseover (1-Click Attack) & shared tactical targeting/tooltip helpers.
// When idle, mousing over an enemy automatically primes the active character's first usable
// basic attack so a single click executes it, and mousing over the active character primes
// their first usable self-targeting ability by index. Also syncs visible character screen rects
// for far-left docked battle tooltips and provides shared AOE preview / rich tooltip builders
// used by the Skill-Bar Target List.
::QoLCollection.OneClick <- {
	__State = null,

	function reset()
	{
		this.__State = {
			LastCharRectsKey = null,		// Deduplication key for visible character screen rects
			AutoPrimedSkillID = null,		// Skill ID currently auto-primed by hovering an enemy or self
			AutoPrimedEntityID = -1,		// Active entity ID owning the auto-primed skill
			AutoPrimedTileID = -1,			// Hovered tile ID that triggered the auto-prime
			CancelledTileID = -1,			// Tile ID where the user just manually cancelled; clears as soon as cursor leaves that tile
			IsAutoPriming = false,			// True while autoPrimeSkill is invoking setActionStateBySkill
			InAutoPrimeUpdate = false,		// Recursion guard around updateCursorAndTooltip / cancelEntitySkill
			AutoPrimeCooldownUntil = 0.0	// Brief cooldown after executing a skill before re-priming
		};
	}

	function isAutoPriming()
	{
		return this.__State != null && this.__State.IsAutoPriming;
	}

	function onManualSkillSelected()
	{
		if (this.__State == null || this.__State.IsAutoPriming)
			return;

		this.__State.AutoPrimedSkillID = null;
		this.__State.AutoPrimedEntityID = -1;
		this.__State.AutoPrimedTileID = -1;
		this.__State.CancelledTileID = -1;
	}

	function onManualCancel()
	{
		if (this.__State == null || this.__State.InAutoPrimeUpdate)
			return;

		local s = this.__State;
		s.AutoPrimedSkillID = null;
		s.AutoPrimedEntityID = -1;
		s.AutoPrimedTileID = -1;
		s.CancelledTileID = -1;

		// Remember the tile currently under the cursor only so right-click cancel stays cancelled
		// while the cursor remains stationary on that tile; moving off and hovering again re-primes.
		if (::Tactical.isActive() && !::Cursor.isOverUI())
		{
			local tile = ::Tactical.getTile(::Tactical.screenToTile(::Cursor.getX(), ::Cursor.getY()));
			if (tile != null)
				s.CancelledTileID = tile.ID;
		}
	}

	function onSkillExecuted()
	{
		if (this.__State == null)
			return;

		this.__State.AutoPrimedSkillID = null;
		this.__State.AutoPrimedEntityID = -1;
		this.__State.AutoPrimedTileID = -1;
		this.__State.CancelledTileID = -1;
		this.__State.AutoPrimeCooldownUntil = ::Time.getRealTimeF() + 0.25;
	}

	function markDirty( _force = false )
	{
		if (this.__State == null)
			return;

		if (_force)
			this.__State.LastCharRectsKey = null;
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

	function getMenuOpacity()
	{
		local v = ::QoLCollection.getSetting("AbilityMenuOpacity");
		if (v == null)
			return 1.0;
		return ::Math.maxf(0.15, ::Math.minf(1.0, v.tofloat()));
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

	function canAutoPrime()
	{
		if (::QoLCollection.getSetting("AutoPrimeOnHover") != true)
			return false;

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.isInputLocked() || state.isPaused())
			return false;

		if (state.m.MenuStack != null && state.m.MenuStack.hasBacksteps())
			return false;

		if (state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
			return false;

		if (::Time.hasEventScheduled(::TimeUnit.Virtual))
			return false;

		return true;
	}

	// Finds the active character's first usable basic attack (by ability index) targeting _tile.
	function findEnemyBasicAttack( _activeEntity, _tile )
	{
		local activeSkills = _activeEntity.getSkills().queryActives();
		foreach (skill in activeSkills)
		{
			if (skill == null || skill.isGarbage() || skill.isHidden())
				continue;
			if (!skill.isAttack() || !skill.isTargeted())
				continue;
			if (!skill.isUsable() || !skill.isAffordable())
				continue;
			if (skill.isTargetingActor() && !_tile.IsEmpty && !::isKindOf(_tile.getEntity(), "actor"))
				continue;
			if (!skill.isUsableOn(_tile))
				continue;
			return skill;
		}
		return null;
	}

	// Finds the active character's first usable self-targeting ability (by ability index).
	function findSelfFirstAbility( _activeEntity, _myTile )
	{
		local activeSkills = _activeEntity.getSkills().queryActives();
		foreach (skill in activeSkills)
		{
			if (skill == null || skill.isGarbage() || skill.isHidden())
				continue;
			if (!skill.isUsable() || !skill.isAffordable())
				continue;

			local isSelfSkill = false;
			if (!skill.isTargeted())
			{
				// Vanilla untargeted self skill (or Reforged with ConfirmSkillUse disabled)
				isSelfSkill = skill.isUsableOn(_myTile);
			}
			else if (!skill.m.IsTargeted)
			{
				// Untargeted self skill made targeted by Reforged's ConfirmSkillUse setting
				isSelfSkill = skill.isUsableOn(_myTile);
			}
			else if (!skill.isAttack() && skill.isUsableOn(_myTile))
			{
				// Explicitly targeted non-attack skill usable on self
				isSelfSkill = true;
			}

			if (isSelfSkill)
				return skill;
		}
		return null;
	}

	function cancelAutoPrime( _clearState = true )
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		local prevSkillID = s.AutoPrimedSkillID;
		s.AutoPrimedSkillID = null;
		s.AutoPrimedEntityID = -1;
		s.AutoPrimedTileID = -1;

		if (!_clearState || prevSkillID == null)
			return;

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;

		local state = ::Tactical.State;
		if (state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected && state.getSelectedSkillID() == prevSkillID)
		{
			local active = ::Tactical.TurnSequenceBar.getActiveEntity();
			s.InAutoPrimeUpdate = true;
			try
			{
				if (active != null)
					state.cancelEntitySkill(active);
				else
					state.cancelCurrentAction();
			}
			catch (err)
			{
			}
			s.InAutoPrimeUpdate = false;

			if ("HitchanceOverlay" in ::QoLCollection)
			{
				::QoLCollection.HitchanceOverlay.markDirty(true);
				::QoLCollection.HitchanceOverlay.onFrame();
			}
		}
	}

	function autoPrimeSkill( _state, _activeEntity, _skill, _tile )
	{
		local s = this.__State;
		local skillID = _skill.getID();

		if (_state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected && _state.getSelectedSkillID() == skillID)
		{
			s.AutoPrimedSkillID = skillID;
			s.AutoPrimedEntityID = _activeEntity.getID();
			s.AutoPrimedTileID = _tile.ID;
			return;
		}

		s.IsAutoPriming = true;
		s.InAutoPrimeUpdate = true;
		s.AutoPrimedSkillID = skillID;
		s.AutoPrimedEntityID = _activeEntity.getID();
		s.AutoPrimedTileID = _tile.ID;

		try
		{
			if (_skill.isTargeted())
			{
				_state.setActionStateBySkill(_activeEntity, _skill);
			}
			else
			{
				// Prime untargeted self-skills WITHOUT executing on hover; left-click executes via setActionStateByMouseEvent
				if (_state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected)
				{
					local prevSkill = _activeEntity.getSkills().getSkillByID(_state.getSelectedSkillID());
					if (prevSkill != null)
						prevSkill.onTargetDeselected();
				}

				_state.m.SelectedSkillID = skillID;
				_state.m.CurrentActionState = ::Const.Tactical.ActionState.SkillSelected;
				::Tactical.TurnSequenceBar.selectSkillById(skillID, true);
				::Tactical.TurnSequenceBar.setActiveEntityCostsPreview({
					ActionPoints = _skill.getActionPointCost(),
					Fatigue = _skill.getFatigueCost(),
					SkillID = skillID
				});
				::Tactical.getHighlighter().clear();
				::Tactical.getHighlighter().highlightRangeOfSkill(_skill, _activeEntity);
				if (!::Cursor.isOverUI())
					_state.updateCursorAndTooltip(true);
				::Tooltip.reload();
			}
		}
		catch (err)
		{
			::logError("QoLCollection AutoPrime error: " + err);
			s.AutoPrimedSkillID = null;
			s.AutoPrimedEntityID = -1;
			s.AutoPrimedTileID = -1;
		}

		s.IsAutoPriming = false;
		s.InAutoPrimeUpdate = false;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.markDirty(true);
			::QoLCollection.HitchanceOverlay.onFrame();
		}
	}

	function updateAutoPrimeOnHover()
	{
		if (this.__State == null)
			this.reset();

		local s = this.__State;
		if (s.InAutoPrimeUpdate || s.IsAutoPriming)
			return;

		if (::Time.getRealTimeF() < s.AutoPrimeCooldownUntil)
			return;

		if (!this.canAutoPrime())
		{
			if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(false);
			return;
		}

		local state = ::Tactical.State;
		// Vanilla sets IsInCameraMovementMode = true on EVERY left-click mousedown (before release);
		// simply pause auto-prime updates while mouse is held without clearing AutoPrimedSkillID!
		// Actual camera drags cancel cleanly via onCameraMovementStart().
		if (state.isInCameraMovementMode())
			return;

		if (::Cursor.isOverUI() || (("ActionList" in ::QoLCollection) && ::QoLCollection.ActionList.isListHovered()))
		{
			s.CancelledTileID = -1;
			if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(true);
			return;
		}

		local actionState = state.getCurrentActionState();
		if (actionState != null)
		{
			// Never override a manually selected skill or an active movement path preview
			if (actionState != ::Const.Tactical.ActionState.SkillSelected
				|| s.AutoPrimedSkillID == null
				|| state.getSelectedSkillID() != s.AutoPrimedSkillID)
			{
				return;
			}
		}

		local active = this.getActivePlayerEntity();
		if (active == null)
		{
			if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(false);
			return;
		}

		if (s.AutoPrimedSkillID != null && s.AutoPrimedEntityID != active.getID())
		{
			this.cancelAutoPrime(false);
		}

		// Always query the live tile under the cursor first (state.m.LastTileHovered can be stale after cancel/camera move)
		local tile = ::Tactical.getTile(::Tactical.screenToTile(::Cursor.getX(), ::Cursor.getY()));
		if (tile == null)
			tile = state.m.LastTileHovered;

		// Clear right-click cancel suppression the instant the cursor leaves that tile
		if (s.CancelledTileID != -1)
		{
			if (tile == null || tile.ID != s.CancelledTileID)
				s.CancelledTileID = -1;
			else
				return;
		}

		if (tile == null || !tile.IsDiscovered || !tile.IsOccupiedByActor)
		{
			if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(true);
			return;
		}

		local target = tile.getEntity();
		if (target == null || !target.isAlive() || target.isHiddenToPlayer())
		{
			if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(true);
			return;
		}

		local myTile = active.getTile();
		if (myTile != null && tile.isSameTileAs(myTile))
		{
			local selfSkill = this.findSelfFirstAbility(active, myTile);
			if (selfSkill != null)
				this.autoPrimeSkill(state, active, selfSkill, tile);
			else if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(true);
			return;
		}

		if (!target.isAlliedWith(active) && target.isAttackable())
		{
			local atkSkill = this.findEnemyBasicAttack(active, tile);
			if (atkSkill != null)
				this.autoPrimeSkill(state, active, atkSkill, tile);
			else if (s.AutoPrimedSkillID != null)
				this.cancelAutoPrime(true);
			return;
		}

		// Hovering an ally: unprime any auto-primed skill
		if (s.AutoPrimedSkillID != null)
			this.cancelAutoPrime(true);
	}

	// Called from tactical_state.updateCursorAndTooltip on mouse movement
	function onCursorUpdated()
	{
		if (this.__State == null)
			this.reset();

		this.updateAutoPrimeOnHover();
	}

	// Sync visible character screen rects to JS so hover tooltips can dock far-left without overlapping characters
	function syncCharacterRects()
	{
		if (this.__State == null)
			return;

		if (::QoLCollection.getSetting("EnableDockedBattleTooltips") != true)
		{
			if (this.__State.LastCharRectsKey != null)
			{
				this.__State.LastCharRectsKey = null;
				this.callJS("QoL_setCharacterRects", []);
			}
			return;
		}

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
		this.updateAutoPrimeOnHover();
	}

	function clear()
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		if (!s.IsAutoPriming)
		{
			s.AutoPrimedSkillID = null;
			s.AutoPrimedEntityID = -1;
			s.AutoPrimedTileID = -1;
			s.CancelledTileID = -1;
		}
	}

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

	// Runs _skill.onTargetSelected(_targetTile) to draw vanilla AOE/blocked-LOF map icons,
	// while recording all affected AOE tiles generically without hardcoding any skill.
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

	// Builds a rich tooltip for hovering a skill-bar target portrait:
	// the skill's full vanilla/Reforged/Hardened tooltip plus target hit chance, hit factors,
	// and expected body/head armor & HP damage breakdown.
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
				}
			}

			local previewAffected = ("ActionList" in ::QoLCollection) ? ::QoLCollection.ActionList.getPreviewAffectedTiles() : null;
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

					if (skill.isUsingHitchance())
					{
						local hc = skill.getHitchance(aoeTarget);
						tooltip.push({
							id = nextId++,
							type = "text",
							icon = isAlly ? "ui/tooltips/warning.png" : "ui/icons/hitchance.png",
							text = prefix + "[color=" + color + "]" + hc + "%[/color] chance to hit " + aoeTarget.getName()
						});
					}
					else
					{
						local killInfo = ::QoLCollection.KillChance.calculate(entity, skill, aoeTarget);
						if (killInfo != null)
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
		}

		return tooltip;
	}
};

::QoLCollection.OneClick.reset();
