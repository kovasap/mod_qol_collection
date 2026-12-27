// Skill-Bar Target List & AOE Multi-Target Blink controller.
// Displays a vertical column of clickable target portraits directly above each usable
// targeted ability icon in the bottom Turn Sequence Bar skill bar.
// Hovering a target portrait previews the skill (AP/Fatigue, AOE/LOF, far-left tooltip,
// and enemy bottom-right overlays) and blinks all hit targets yellow (including every
// actor hit by AOE abilities). Clicking a target portrait executes the ability in one click.
::QoLCollection.ActionList <- {
	__RecomputeInterval = 0.1,
	__BlinkInterval = 1.5,
	__State = null,

	function reset()
	{
		this.__State = {
			IsDirty = true,
			LastComputeTime = -1.0,
			IsVisible = false,
			IsListHovered = false,
			ActiveEntityID = -1,
			SkillColumns = [],			// Array of { skillId, skillName, targets = [...] }
			TargetActions = {},			// targetId -> sorted array of target entries across all skills
			TileToTargetID = {},		// tile.ID -> targetId
			LastDataKey = null,			// Deduplication key for full rebuild
			LastFocusKey = null,		// Deduplication key for JS battlefield target focus
			HoveredTargetID = -1,		// Battlefield-hovered targetId
			HoveredRowKey = null,		// Currently hovered target button key (skillId@targetId)
			HoveredBarSkillID = null,	// Skill ID currently hovered on the bottom skill bar
			BlinkTargetIDs = [],		// Array of entity IDs currently blinking (supports AOE)
			BlinkStyles = {},			// entityId -> { color, highlight, factor, saturation }
			BlinkRepeat = false,		// True when blinking continuously
			LastBlinkTime = -1.0,
			SelectedHoverKey = null,	// Deduplication key for SkillSelected battlefield hover blink
			EnemyTargetCount = 0,		// Number of distinct viable enemy targets across all skills
			IsPreviewActive = false,
			PreviewSkill = null,		// WeakTableRef to currently previewed skill
			PreviewTile = null,			// Target tile of currently previewed skill
			PreviewAffectedTiles = null
		};
	}

	function markDirty( _force = false )
	{
		if (this.__State == null)
			return;

		this.__State.IsDirty = true;
		if (_force)
			this.__State.LastDataKey = null;
	}

	function isListHovered()
	{
		return this.__State != null && this.__State.IsListHovered;
	}

	function isBlinkingActor( _actorId )
	{
		if (this.__State == null || this.__State.BlinkTargetIDs.len() == 0)
			return false;
		foreach (tid in this.__State.BlinkTargetIDs)
		{
			if (tid == _actorId)
				return true;
		}
		return false;
	}

	function getPreviewAffectedTiles()
	{
		if (this.__State == null)
			return null;
		return this.__State.PreviewAffectedTiles;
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

	function canShow()
	{
		if (::QoLCollection.getSetting("EnableActionListMenu") != true)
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

		local actionState = state.getCurrentActionState();
		if (actionState != null && actionState != ::Const.Tactical.ActionState.SkillSelected && actionState != ::Const.Tactical.ActionState.ComputePath && actionState != ::Const.Tactical.ActionState.TravelPath)
			return false;

		if (::Time.hasEventScheduled(::TimeUnit.Virtual))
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
		if (active.isPlayingRenderAnimation() || active.getSkills().isBusy())
			return null;

		return active;
	}

	function getTileSafe( _x, _y )
	{
		return ::QoLCollection.OneClick.getTileSafe(_x, _y);
	}

	function compareTargets( _a, _b )
	{
		if (_a.sortGroup != _b.sortGroup)
			return _a.sortGroup < _b.sortGroup ? -1 : 1;

		if (_a.sortPrimary != _b.sortPrimary)
			return _a.sortPrimary > _b.sortPrimary ? -1 : 1;

		if (_a.sortKill != _b.sortKill)
			return _a.sortKill > _b.sortKill ? -1 : 1;

		if (_a.sortDmg != _b.sortDmg)
			return _a.sortDmg > _b.sortDmg ? -1 : 1;

		if (_a.sortStatus != _b.sortStatus)
			return _a.sortStatus > _b.sortStatus ? -1 : 1;

		if (_a.isSelf != _b.isSelf)
			return _a.isSelf ? 1 : -1;

		if (_a.targetId != _b.targetId)
			return _a.targetId < _b.targetId ? -1 : 1;

		return 0;
	}

	function buildTargetEntry( _activeEntity, _skill, _target, _tile, _isSelf, _isAlly )
	{
		local tid = _target.getID();
		local hitchance = null;
		local statusChance = null;
		local armorDmgPct = null;
		local hpDmgPct = null;
		local hpLethal = false;
		local lethalState = 0; // 0 = non-lethal, 1 = likely/avg lethal, 2 = guaranteed lethal on hit
		local killChance = null;
		local avgDmg = 0;

		local isEnemyTarget = (!_isSelf && !_isAlly && _target.isAttackable());
		if (isEnemyTarget)
		{
			if (_skill.isUsingHitchance() && (_skill.isAttack() || _skill.getID() == "actives.rf_hook_shield"))
				hitchance = _skill.getHitchance(_target);

			local statusInfo = ::QoLCollection.StatusChance.calculate(_activeEntity, _skill, _target, hitchance);
			local combatInfo = ::QoLCollection.KillChance.calculate(_activeEntity, _skill, _target);

			if (statusInfo != null)
			{
				statusChance = statusInfo.Chance;
			}
			else if (combatInfo != null)
			{
				local useHead = (combatInfo.HeadChance > 50);
				local hasArmor = combatInfo.IsDualBodyPart
					? (useHead ? (combatInfo.HeadHasArmor || combatInfo.HeadSecHasArmor) : (combatInfo.BodyHasArmor || combatInfo.BodySecHasArmor))
					: (useHead ? combatInfo.HeadHasArmor : combatInfo.BodyHasArmor);
				if (hasArmor)
				{
					armorDmgPct = combatInfo.IsDualBodyPart
						? (useHead ? combatInfo.HeadCombinedRemArmorPct : combatInfo.BodyCombinedRemArmorPct)
						: (useHead ? combatInfo.HeadRemArmorPct : combatInfo.BodyRemArmorPct);
				}

				local rawRemHp = useHead ? combatInfo.HeadRawRemHpPct : combatInfo.BodyRawRemHpPct;
				hpLethal = (rawRemHp >= 100);
				hpDmgPct = useHead ? combatInfo.HeadRemHpPct : combatInfo.BodyRemHpPct;
				avgDmg = rawRemHp;
				killChance = combatInfo.Total;

				if (::QoLCollection.getSetting("ShowActionListLethalSkull") == true)
				{
					local partGuaranteed = useHead ? combatInfo.HeadGuaranteedKills : combatInfo.BodyGuaranteedKills;
					if (killChance >= 100 || partGuaranteed)
						lethalState = 2;
					else if (hpLethal || killChance >= 50)
						lethalState = 1;
				}
			}
		}

		local sortGroup = 2;
		local sortPrimary = 0;
		if (hitchance != null)
		{
			sortGroup = 0;
			sortPrimary = hitchance;
		}
		else if (isEnemyTarget)
		{
			sortGroup = 1;
			sortPrimary = statusChance != null ? statusChance : 100;
		}

		return {
			rowKey = _skill.getID() + "@" + tid,
			entityId = _activeEntity.getID(),
			skillId = _skill.getID(),
			skillName = _skill.getName(),
			targetId = tid,
			targetName = _target.getName(),
			targetImagePath = _target.getImagePath(),
			targetImageOffsetX = _target.isDiscovered() ? _target.getImageOffsetX() : 0,
			targetImageOffsetY = _target.isDiscovered() ? _target.getImageOffsetY() : 0,
			isSelf = _isSelf,
			isAlly = _isAlly,
			tileX = _tile.SquareCoords.X,
			tileY = _tile.SquareCoords.Y,
			hitchance = hitchance,
			statusChance = statusChance,
			armorDmgPct = armorDmgPct,
			hpDmgPct = hpDmgPct,
			hpLethal = hpLethal,
			lethalState = lethalState,
			sortGroup = sortGroup,
			sortPrimary = sortPrimary,
			sortKill = killChance != null ? killChance : -1,
			sortDmg = avgDmg,
			sortStatus = statusChance != null ? statusChance : -1
		};
	}

	// Collect viable target lists grouped per usable targeted skill on the active character's skill bar
	function collectSkillColumns( _activeEntity )
	{
		local skillColumns = [];
		local targetActions = {};
		local tileToTargetID = {};
		local enemyTargetIDs = {};
		local nav = ::Tactical.getNavigator();
		local cmp = this.compareTargets.bindenv(this);
		local activeId = _activeEntity.getID();

		// Collect all candidate visible living actors once (including self)
		local candidates = [];
		local myTile = _activeEntity.getTile();
		if (myTile != null && myTile.IsDiscovered)
		{
			candidates.push({ actor = _activeEntity, tile = myTile, isSelf = true, isAlly = false });
		}

		foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
		{
			if (actor == null || actor.getID() == activeId || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
				continue;
			if (nav.isTravelling(actor))
				continue;

			local tile = actor.getTile();
			if (tile == null || !tile.IsDiscovered)
				continue;

			candidates.push({
				actor = actor,
				tile = tile,
				isSelf = false,
				isAlly = actor.isAlliedWith(_activeEntity)
			});
		}

		local activeSkills = _activeEntity.getSkills().queryActives();
		foreach (skill in activeSkills)
		{
			if (skill == null || skill.isGarbage() || skill.isHidden())
				continue;
			if (!skill.isTargeted() || !skill.isUsable() || !skill.isAffordable())
				continue;

			local targets = [];
			foreach (c in candidates)
			{
				if (skill.isTargetingActor() && !::isKindOf(c.actor, "actor"))
					continue;
				if (!skill.isUsableOn(c.tile))
					continue;

				local entry = this.buildTargetEntry(_activeEntity, skill, c.actor, c.tile, c.isSelf, c.isAlly);
				targets.push(entry);

				local tid = entry.targetId;
				if (!(tid in targetActions))
					targetActions[tid] <- [];
				targetActions[tid].push(entry);
				tileToTargetID[c.tile.ID] <- tid;

				if (!c.isSelf && !c.isAlly)
					enemyTargetIDs[tid] <- true;
			}

			if (targets.len() > 0)
			{
				if (targets.len() > 1)
					targets.sort(cmp);

				skillColumns.push({
					skillId = skill.getID(),
					skillName = skill.getName(),
					targets = targets
				});
			}
		}

		foreach (_tid, list in targetActions)
		{
			if (list.len() > 1)
				list.sort(cmp);
		}

		return {
			SkillColumns = skillColumns,
			TargetActions = targetActions,
			TileToTargetID = tileToTargetID,
			EnemyTargetCount = enemyTargetIDs.len()
		};
	}

	function buildDataKey( _activeEntity, _columns )
	{
		local opacity = ::QoLCollection.OneClick.getMenuOpacity();
		local key = format("%.2f|%i|%i|%i|%i",
			opacity,
			_activeEntity.getID(), _activeEntity.getActionPoints(), _activeEntity.getFatigue(), _columns.len()
		);

		foreach (col in _columns)
		{
			key += "|C:" + col.skillId;
			foreach (t in col.targets)
			{
				key += "," + t.targetId + ":" + t.tileX + "," + t.tileY
					+ ":" + (t.hitchance == null ? "" : t.hitchance)
					+ ":" + (t.statusChance == null ? "" : t.statusChance)
					+ ":" + (t.armorDmgPct == null ? "" : t.armorDmgPct)
					+ ":" + (t.hpDmgPct == null ? "" : t.hpDmgPct)
					+ ":" + (t.hpLethal ? "K" : "")
					+ ":" + t.lethalState;
			}
		}
		return key;
	}

	// ---- Damage-Encoded Target Blink (Supports Single Target & Multi-Target AOE) ----

	function makeRgbColor( _r, _g, _b )
	{
		local r = ::Math.clamp(::Math.round(_r), 0, 255);
		local g = ::Math.clamp(::Math.round(_g), 0, 255);
		local b = ::Math.clamp(::Math.round(_b), 0, 255);
		return ::createColor(format("#%02x%02x%02x", r, g, b));
	}

	function makeDefaultYellowBlinkStyle()
	{
		return {
			color = ::createColor("#ffe044"),
			highlight = ::createColor("#ffe044"),
			factor = ::Const.Combat.ShakeEffectArmorHitFactor,
			saturation = ::Const.Combat.ShakeEffectArmorSaturation
		};
	}

	// Encodes expected damage (using the more likely hit location: head if HeadChance > 50, else body):
	//   - Light grey: light armor damage (<= 50% of remaining armor)
	//   - Dark grey:  heavy armor damage (> 50% of remaining armor)
	//   - Light red:  light health damage (<= 50% of remaining health)
	//   - Dark red:   heavy health damage (> 50% of remaining health)
	//   - Black:      death (>= 100% of remaining health)
	// Blends armor & health colors proportionally when both take significant damage.
	function computeTargetBlinkStyle( _activeEntity, _skill, _target )
	{
		if (_activeEntity == null || _skill == null || _target == null)
			return this.makeDefaultYellowBlinkStyle();

		if (!_skill.isAttack() || !_target.isAttackable())
			return this.makeDefaultYellowBlinkStyle();

		local info = ::QoLCollection.KillChance.calculate(_activeEntity, _skill, _target);
		if (info == null)
			return this.makeDefaultYellowBlinkStyle();

		local useHead = (info.HeadChance > 50);
		local remArmorPct = 0;
		if (info.IsDualBodyPart)
		{
			remArmorPct = useHead ? info.HeadCombinedRemArmorPct : info.BodyCombinedRemArmorPct;
		}
		else
		{
			local hasArmor = useHead ? info.HeadHasArmor : info.BodyHasArmor;
			remArmorPct = hasArmor ? (useHead ? info.HeadRemArmorPct : info.BodyRemArmorPct) : 0;
		}
		local rawRemHpPct = useHead ? info.HeadRawRemHpPct : info.BodyRawRemHpPct;
		local avgKills = useHead ? info.HeadAvgKills : info.BodyAvgKills;

		// Black: lethal hit
		if (avgKills || rawRemHpPct >= 100)
		{
			return {
				color = this.makeRgbColor(14, 14, 16),
				highlight = this.makeRgbColor(6, 6, 8),
				factor = 0.75,
				saturation = 0.0
			};
		}

		if (remArmorPct <= 0 && rawRemHpPct <= 0)
			return this.makeDefaultYellowBlinkStyle();

		// Armor color palette (light grey vs dark grey for >50% remaining armor)
		local armR, armG, armB, armHiR, armHiG, armHiB, armFac;
		if (remArmorPct > 50)
		{
			armR = 72.0; armG = 76.0; armB = 82.0;
			armHiR = 52.0; armHiG = 55.0; armHiB = 60.0;
			armFac = 0.62;
		}
		else
		{
			armR = 230.0; armG = 232.0; armB = 236.0;
			armHiR = 212.0; armHiG = 216.0; armHiB = 222.0;
			armFac = 0.55;
		}
		local armSat = 0.05;

		// Health color palette (light red vs dark red for >50% remaining health)
		local hpR, hpG, hpB, hpHiR, hpHiG, hpHiB, hpFac;
		if (rawRemHpPct > 50)
		{
			hpR = 135.0; hpG = 16.0; hpB = 16.0;
			hpHiR = 96.0; hpHiG = 8.0; hpHiB = 8.0;
			hpFac = 0.65;
		}
		else
		{
			hpR = 255.0; hpG = 130.0; hpB = 125.0;
			hpHiR = 240.0; hpHiG = 88.0; hpHiB = 82.0;
			hpFac = 0.55;
		}
		local hpSat = 1.0;

		// Pure armor if health damage is absent or negligible compared to significant armor damage
		local wHp = 0.0;
		local wArm = 0.0;
		if (rawRemHpPct <= 0 || (rawRemHpPct < 10 && remArmorPct >= 15))
		{
			wArm = 1.0;
		}
		else if (remArmorPct <= 0 || (remArmorPct < 10 && rawRemHpPct >= 15))
		{
			wHp = 1.0;
		}
		else
		{
			local total = remArmorPct.tofloat() + rawRemHpPct.tofloat();
			wHp = rawRemHpPct.tofloat() / total;
			wArm = 1.0 - wHp;
		}

		return {
			color = this.makeRgbColor(armR * wArm + hpR * wHp, armG * wArm + hpG * wHp, armB * wArm + hpB * wHp),
			highlight = this.makeRgbColor(armHiR * wArm + hpHiR * wHp, armHiG * wArm + hpHiG * wHp, armHiB * wArm + hpHiB * wHp),
			factor = armFac * wArm + hpFac * wHp,
			saturation = armSat * wArm + hpSat * wHp
		};
	}

	function pulseBlinkActor( _actor, _style = null )
	{
		if (_actor == null || !_actor.isAlive() || !_actor.isPlacedOnMap() || _actor.isHiddenToPlayer())
			return;

		local tile = _actor.getTile();
		if (tile == null)
			return;

		local layers = null;
		if ("ShakeLayers" in _actor.m && _actor.m.ShakeLayers != null && _actor.m.ShakeLayers.len() > 0)
		{
			layers = _actor.m.ShakeLayers[_actor.m.ShakeLayers.len() - 1];
		}
		else if ("ShakeCharacterLayers" in ::Const && ::Const.BodyPart.All < ::Const.ShakeCharacterLayers.len())
		{
			layers = ::Const.ShakeCharacterLayers[::Const.BodyPart.All];
		}

		if (layers == null || layers.len() == 0)
			return;

		local st = _style != null ? _style : this.makeDefaultYellowBlinkStyle();
		::Tactical.getShaker().cancel(_actor);
		::Tactical.getShaker().shake(
			_actor,
			tile,
			3,
			st.color,
			st.highlight,
			st.factor,
			st.saturation,
			layers,
			1.0
		);
	}

	function startBlinkTargets( _targetIds, _repeat = false, _styleMap = null )
	{
		if (this.__State == null)
			return;

		this.stopBlinking();

		if (_targetIds == null || _targetIds.len() == 0)
			return;

		local validIds = [];
		local styles = {};
		local seen = {};
		foreach (tid in _targetIds)
		{
			if (tid == null || (tid in seen))
				continue;
			seen[tid] <- true;

			local actor = ::Tactical.getEntityByID(tid);
			if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
				continue;

			local st = (_styleMap != null && (tid in _styleMap)) ? _styleMap[tid] : this.makeDefaultYellowBlinkStyle();
			validIds.push(tid);
			styles[tid] <- st;
			this.pulseBlinkActor(actor, st);
		}

		this.__State.BlinkTargetIDs = validIds;
		this.__State.BlinkStyles = styles;
		this.__State.BlinkRepeat = _repeat && validIds.len() > 0;
		this.__State.LastBlinkTime = ::Time.getRealTimeF();
	}

	function stopBlinking()
	{
		if (this.__State == null)
			return;

		if (this.__State.BlinkTargetIDs.len() > 0)
		{
			foreach (tid in this.__State.BlinkTargetIDs)
			{
				local prev = ::Tactical.getEntityByID(tid);
				if (prev != null && prev.isAlive() && prev.isPlacedOnMap())
				{
					::Tactical.getShaker().cancel(prev);
				}
			}
		}
		this.__State.BlinkTargetIDs = [];
		this.__State.BlinkStyles = {};
		this.__State.BlinkRepeat = false;
		this.__State.LastBlinkTime = -1.0;
		this.__State.SelectedHoverKey = null;
	}

	function updateBlink()
	{
		if (this.__State == null || !this.__State.BlinkRepeat || this.__State.BlinkTargetIDs.len() == 0)
			return;

		local now = ::Time.getRealTimeF();
		if (now - this.__State.LastBlinkTime < this.__BlinkInterval)
			return;

		local stillAlive = [];
		foreach (tid in this.__State.BlinkTargetIDs)
		{
			local actor = ::Tactical.getEntityByID(tid);
			if (actor != null && actor.isAlive() && actor.isPlacedOnMap() && !actor.isHiddenToPlayer())
			{
				stillAlive.push(tid);
				local st = (tid in this.__State.BlinkStyles) ? this.__State.BlinkStyles[tid] : null;
				this.pulseBlinkActor(actor, st);
			}
		}

		this.__State.BlinkTargetIDs = stillAlive;
		if (stillAlive.len() == 0)
			this.__State.BlinkRepeat = false;
		this.__State.LastBlinkTime = now;
	}

	// Handle battlefield hover while a skill is selected (click or number key):
	// blinks every hit enemy with its damage-encoded color and updates bar damage previews.
	function updateSelectedSkillTargetHover()
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		if (s.IsListHovered || s.HoveredRowKey != null)
			return;

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		{
			if (s.SelectedHoverKey != null)
				this.stopBlinking();
			return;
		}

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.isPaused() || ::Cursor.isOverUI())
		{
			if (s.SelectedHoverKey != null)
			{
				this.stopBlinking();
				if ("HitchanceOverlay" in ::QoLCollection)
					::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			}
			return;
		}

		if (state.getCurrentActionState() != ::Const.Tactical.ActionState.SkillSelected || state.getSelectedSkillID() == null)
		{
			if (s.SelectedHoverKey != null)
			{
				this.stopBlinking();
				if ("HitchanceOverlay" in ::QoLCollection)
					::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			}
			return;
		}

		local active = this.getActivePlayerEntity();
		if (active == null)
		{
			if (s.SelectedHoverKey != null)
			{
				this.stopBlinking();
				if ("HitchanceOverlay" in ::QoLCollection)
					::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			}
			return;
		}

		local skill = active.getSkills().getSkillByID(state.getSelectedSkillID());
		if (skill == null || skill.isGarbage() || !skill.isAttack() || !skill.isTargeted() || !skill.isUsable() || !skill.isAffordable())
		{
			if (s.SelectedHoverKey != null)
			{
				this.stopBlinking();
				if ("HitchanceOverlay" in ::QoLCollection)
					::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			}
			return;
		}

		local hoveredTile = ::Tactical.getTile(::Tactical.screenToTile(::Cursor.getX(), ::Cursor.getY()));
		if (hoveredTile == null || !skill.isUsableOn(hoveredTile))
		{
			if (s.SelectedHoverKey != null)
			{
				this.stopBlinking();
				if ("HitchanceOverlay" in ::QoLCollection)
					::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			}
			return;
		}

		local hoverKey = format("%i|%s|%i", active.getID(), skill.getID(), hoveredTile.ID);
		if (hoverKey == s.SelectedHoverKey)
			return;

		local affectedTiles = ::QoLCollection.OneClick.collectAffectedTilesSilent(skill, hoveredTile);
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
			styleMap[hid] <- this.computeTargetBlinkStyle(active, skill, hitActor);
		}

		if (blinkIds.len() > 0)
		{
			this.startBlinkTargets(blinkIds, true, styleMap);
			s.SelectedHoverKey = hoverKey;
			// For AOE attacks, focus bar previews & hit chances on all affected targets (including secondary tiles);
			// for single-target selected attacks, HitchanceOverlay already previews all enemies in range.
			if (affectedTiles.len() > 1 && ("HitchanceOverlay" in ::QoLCollection))
			{
				::QoLCollection.HitchanceOverlay.setPreviewSkill(skill, hoveredTile, affectedTiles);
			}
		}
		else if (s.SelectedHoverKey != null)
		{
			this.stopBlinking();
			if ("HitchanceOverlay" in ::QoLCollection)
				::QoLCollection.HitchanceOverlay.clearPreviewSkill();
		}
	}

	// ---- Skill Priming, Preview & Execution ----

	// Prime (select) a targeted ability just as if the player clicked its skill icon in the bottom bar,
	// without toggling it off if it is already selected.
	function primeSkill( _activeEntity, _skill )
	{
		if (_activeEntity == null || _skill == null || _skill.isGarbage())
			return false;
		if (!_skill.isTargeted() || !_skill.isUsable() || !_skill.isAffordable())
			return false;
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen() || state.isInputLocked() || state.isPaused())
			return false;

		local actionState = state.getCurrentActionState();
		if (actionState == ::Const.Tactical.ActionState.TravelPath || actionState == ::Const.Tactical.ActionState.ExecuteSkill)
			return false;

		if (this.__State != null && this.__State.HoveredBarSkillID != null)
		{
			this.__State.HoveredBarSkillID = null;
			if ("HitchanceOverlay" in ::QoLCollection)
				::QoLCollection.HitchanceOverlay.clearHoveredBarSkill();
		}

		if (actionState == ::Const.Tactical.ActionState.SkillSelected && state.getSelectedSkillID() == _skill.getID())
			return true;

		state.setActionStateBySkill(_activeEntity, _skill);
		return (state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected && state.getSelectedSkillID() == _skill.getID());
	}

	function previewAction( _activeEntity, _skillId, _tileX, _tileY )
	{
		if (_activeEntity == null || _skillId == null)
			return [];

		local skill = _activeEntity.getSkills().getSkillByID(_skillId);
		if (skill == null || skill.isGarbage() || !skill.isUsable() || !skill.isAffordable())
			return [];

		local targetTile = skill.isTargeted() ? this.getTileSafe(_tileX, _tileY) : _activeEntity.getTile();
		if (skill.isTargeted() && (targetTile == null || !skill.isUsableOn(targetTile)))
			return [];

		this.clearPreview();

		local s = this.__State;
		s.PreviewSkill = ::WeakTableRef(skill);
		s.PreviewTile = targetTile;
		s.IsPreviewActive = true;

		// Always pass SkillID so Hardened / Modular Vanilla does not treat this as a movement ZOC preview
		::Tactical.TurnSequenceBar.setActiveEntityCostsPreview({
			ActionPoints = skill.getActionPointCost(),
			Fatigue = skill.getFatigueCost(),
			SkillID = skill.getID()
		});

		local affectedTiles = [];
		if (skill.isTargeted() && targetTile != null)
		{
			affectedTiles = ::QoLCollection.OneClick.previewTargetSelection(skill, targetTile);
		}
		s.PreviewAffectedTiles = affectedTiles;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			local state = ::Tactical.State;
			local isPrimedSame = (state != null && state.getCurrentActionState() == ::Const.Tactical.ActionState.SkillSelected && state.getSelectedSkillID() == skill.getID());
			// When primed for a single-target skill, keep HitchanceOverlay in 'selected' mode so ALL
			// targetable enemies show updated hit chances & bar previews; for AOE skills, preview all splash tiles.
			if (!isPrimedSame || affectedTiles.len() > 1)
			{
				::QoLCollection.HitchanceOverlay.setPreviewSkill(skill, targetTile, affectedTiles);
			}
			else
			{
				::QoLCollection.HitchanceOverlay.clearPreviewSkill();
				::QoLCollection.HitchanceOverlay.markDirty(true);
				::QoLCollection.HitchanceOverlay.onFrame();
			}
		}

		return affectedTiles;
	}

	function clearPreview( _refreshOverlay = true )
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		local isTacticalActive = ::Tactical.isActive() && ("State" in ::Tactical) && ::Tactical.State != null;
		local isIdle = isTacticalActive && (::Tactical.State.getCurrentActionState() == null);

		// Always clear portrait target overlay icons (onTargetDeselected only clears overlay icons,
		// preserving any primed SkillSelected range highlights).
		if (s.PreviewSkill != null && !s.PreviewSkill.isNull())
		{
			if (isTacticalActive)
				s.PreviewSkill.get().onTargetDeselected();
		}
		else if (s.IsPreviewActive && isTacticalActive)
		{
			::Tactical.getHighlighter().clearOverlayIcons();
		}

		if (s.IsPreviewActive)
		{
			s.IsPreviewActive = false;
			if (isIdle && ("TurnSequenceBar" in ::Tactical) && ::Tactical.TurnSequenceBar != null)
			{
				::Tactical.TurnSequenceBar.resetActiveEntityCostsPreview();
			}
		}

		s.PreviewSkill = null;
		s.PreviewTile = null;
		s.PreviewAffectedTiles = null;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			local cleared = ::QoLCollection.HitchanceOverlay.clearPreviewSkill();
			if (_refreshOverlay && cleared && isTacticalActive)
				::QoLCollection.HitchanceOverlay.onFrame();
		}
	}

	function executeAction( _activeEntity, _skillId, _tileX, _tileY )
	{
		if (_activeEntity == null || _skillId == null)
			return false;

		local skill = _activeEntity.getSkills().getSkillByID(_skillId);
		if (skill == null || skill.isGarbage())
			return false;

		if (!skill.isUsable() || !skill.isAffordable())
		{
			::Tactical.TurnSequenceBar.flashProgressbars(!skill.isAffordableBasedOnAP(), !skill.isAffordableBasedOnFatigue());
			return false;
		}

		local targetTile = skill.isTargeted() ? this.getTileSafe(_tileX, _tileY) : _activeEntity.getTile();
		if (targetTile == null)
			return false;

		if (skill.isTargeted() && !skill.isUsableOn(targetTile))
			return false;

		this.clear();

		local state = ::Tactical.State;
		state.m.WasInCameraMovementMode = false;
		state.m.SelectedSkillID = skill.getID();
		state.m.CurrentActionState = ::Const.Tactical.ActionState.SkillSelected;
		state.executeEntitySkill(_activeEntity, targetTile);

		this.markDirty(true);
		if ("HitchanceOverlay" in ::QoLCollection)
			::QoLCollection.HitchanceOverlay.markDirty(true);
		if ("StatusOverlay" in ::QoLCollection)
			::QoLCollection.StatusOverlay.markDirty(true);

		return true;
	}

	// ---- Battlefield Target Hover Highlighting & Direct Click ----

	function clearBattlefieldFocus()
	{
		if (this.__State == null)
			return;

		local s = this.__State;
		local wasFocused = (s.HoveredTargetID != -1 || s.LastFocusKey != null);
		s.HoveredTargetID = -1;
		s.LastFocusKey = null;

		if (wasFocused)
		{
			this.callJS("QoL_setActionListTargetFocus", null);
		}
	}

	function updateBattlefieldTargetHover( _cursorPhysX = null, _cursorPhysY = null )
	{
		if (this.__State == null || !this.__State.IsVisible)
			return;

		local s = this.__State;
		if (s.IsListHovered || ::Cursor.isOverUI())
		{
			if (s.HoveredTargetID != -1)
				this.clearBattlefieldFocus();
			return;
		}

		local physX = _cursorPhysX != null ? _cursorPhysX : ::Cursor.getX();
		local physY = _cursorPhysY != null ? _cursorPhysY : ::Cursor.getY();
		local hoveredTile = ::Tactical.getTile(::Tactical.screenToTile(physX, physY));

		local targetId = -1;
		if (hoveredTile != null && (hoveredTile.ID in s.TileToTargetID))
		{
			local candId = s.TileToTargetID[hoveredTile.ID];
			if (candId in s.TargetActions)
			{
				local candActor = ::Tactical.getEntityByID(candId);
				if (candActor != null && candActor.isAlive() && candActor.isPlacedOnMap())
				{
					targetId = candId;
				}
			}
		}

		if (targetId == -1 || !(targetId in s.TargetActions))
		{
			this.clearBattlefieldFocus();
			return;
		}

		local actions = s.TargetActions[targetId];
		if (actions.len() == 0)
		{
			this.clearBattlefieldFocus();
			return;
		}

		local selectedRow = actions[0];
		s.HoveredTargetID = targetId;

		local focusKey = format("%i|%s", targetId, selectedRow.rowKey);
		if (focusKey != s.LastFocusKey)
		{
			s.LastFocusKey = focusKey;
			this.callJS("QoL_setActionListTargetFocus", {
				targetId = targetId,
				activeRowKey = selectedRow.rowKey
			});
		}
	}

	// Optional direct left-click execution on battlefield targets when idle (no skill selected)
	function onBattlefieldLeftClick( _mouseEvent )
	{
		if (this.__State == null || !this.__State.IsVisible)
			return false;

		if (!this.canShow())
			return false;

		if (this.__State.IsListHovered || ::Cursor.isOverUI())
			return false;

		local state = ::Tactical.State;
		if (state.wasInCameraMovementMode() || state.getCurrentActionState() != null)
			return false;

		local active = this.getActivePlayerEntity();
		if (active == null)
			return false;

		this.updateBattlefieldTargetHover(_mouseEvent.getX(), _mouseEvent.getY());

		local s = this.__State;
		if (s.HoveredTargetID == -1 || !(s.HoveredTargetID in s.TargetActions))
			return false;

		local actions = s.TargetActions[s.HoveredTargetID];
		if (actions.len() == 0)
			return false;

		local row = actions[0];
		return this.executeAction(active, row.skillId, row.tileX, row.tileY);
	}

	// ---- Sync & Lifecycle ----

	function sync( _forceRebuild = false )
	{
		if (this.__State == null)
			this.reset();

		if (!this.canShow())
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
		local collected = this.collectSkillColumns(active);
		if (collected.SkillColumns.len() == 0)
		{
			this.clear();
			return;
		}

		local dataKey = this.buildDataKey(active, collected.SkillColumns);

		s.SkillColumns = collected.SkillColumns;
		s.TargetActions = collected.TargetActions;
		s.TileToTargetID = collected.TileToTargetID;
		s.EnemyTargetCount = collected.EnemyTargetCount;
		s.ActiveEntityID = active.getID();
		s.IsDirty = false;
		s.LastComputeTime = ::Time.getRealTimeF();

		if (!_forceRebuild && s.IsVisible && s.LastDataKey == dataKey)
		{
			this.updateBattlefieldTargetHover();
			return;
		}

		s.IsVisible = true;
		s.IsListHovered = false;
		s.HoveredRowKey = null;
		s.LastDataKey = dataKey;
		s.LastFocusKey = null;

		this.callJS("QoL_setActionList", {
			activeEntityId = active.getID(),
			opacity = ::QoLCollection.OneClick.getMenuOpacity(),
			columns = collected.SkillColumns
		});

		this.updateBattlefieldTargetHover();
	}

	function onCursorUpdated()
	{
		if (this.__State == null)
			this.reset();

		this.updateSelectedSkillTargetHover();

		if (!this.canShow())
		{
			if (this.__State.IsVisible)
				this.clear();
			return;
		}

		if (this.__State.IsVisible)
		{
			this.updateBattlefieldTargetHover();
		}
	}

	function onFrame()
	{
		if (this.__State == null)
			this.reset();

		local s = this.__State;
		this.updateSelectedSkillTargetHover();

		if (!this.canShow())
		{
			if (s.IsVisible || s.IsPreviewActive)
				this.clear();
			else if (s.SelectedHoverKey == null && s.BlinkTargetIDs.len() > 0)
				this.stopBlinking();
			this.updateBlink();
			return;
		}

		local active = this.getActivePlayerEntity(true);
		if (active == null)
		{
			if (s.IsVisible || s.IsPreviewActive || s.BlinkTargetIDs.len() > 0)
				this.clear();
			return;
		}

		// While the active player is walking between tiles, keep existing columns steady instead of blinking off
		if (::Tactical.getNavigator().isTravelling(active))
		{
			return;
		}

		if (s.IsVisible && s.ActiveEntityID != active.getID())
		{
			this.clear();
			this.sync(true);
			return;
		}

		local now = ::Time.getRealTimeF();
		if (!s.IsVisible || (s.IsDirty && now - s.LastComputeTime >= this.__RecomputeInterval))
		{
			this.sync(false);
		}
		else
		{
			this.updateBattlefieldTargetHover();
		}

		this.updateBlink();
	}

	function clear()
	{
		if (this.__State == null)
			return;

		this.stopBlinking();
		this.clearPreview(false);

		local s = this.__State;
		s.IsListHovered = false;
		s.ActiveEntityID = -1;
		s.SkillColumns = [];
		s.TargetActions = {};
		s.TileToTargetID = {};
		s.EnemyTargetCount = 0;
		s.LastDataKey = null;
		s.LastFocusKey = null;
		s.HoveredTargetID = -1;
		s.HoveredRowKey = null;
		s.HoveredBarSkillID = null;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.clearHoveredBarSkill();
		}

		if (s.IsVisible)
		{
			s.IsVisible = false;
			this.callJS("QoL_hideActionList", null);
		}
	}

	// ---- JS -> Squirrel Callbacks ----

	function onListMouseEnter()
	{
		if (this.__State == null)
			this.reset();

		this.__State.IsListHovered = true;
		if (this.__State.SelectedHoverKey != null)
		{
			this.stopBlinking();
			if ("HitchanceOverlay" in ::QoLCollection)
				::QoLCollection.HitchanceOverlay.clearPreviewSkill();
		}
		this.clearBattlefieldFocus();
	}

	function onListMouseLeave()
	{
		if (this.__State == null)
			return;

		this.__State.IsListHovered = false;
		this.__State.HoveredRowKey = null;
		this.stopBlinking();
		this.clearPreview();

		if (this.canShow() && this.__State.IsVisible)
		{
			this.updateBattlefieldTargetHover();
		}
		this.updateSelectedSkillTargetHover();
	}

	function onRowHoverEnter( _data )
	{
		if (_data == null || !this.canShow())
			return;

		local active = this.getActivePlayerEntity();
		if (active == null)
			return;

		local skill = active.getSkills().getSkillByID(_data.skillId);
		if (skill == null || skill.isGarbage())
			return;

		// Prime the ability (same effect as clicking its icon) so hit chances update across
		// all targets and clicking any valid battlefield target immediately executes it.
		this.primeSkill(active, skill);

		local s = this.__State;
		s.HoveredRowKey = ("rowKey" in _data) ? _data.rowKey : null;
		local affectedTiles = this.previewAction(active, _data.skillId, _data.tileX, _data.tileY);

		// Collect ALL actors hit by this ability (single target or full AOE) with damage-encoded blink colors
		local blinkIds = [];
		local styleMap = {};
		local seen = {};
		local enemyHitCount = 0;

		if (affectedTiles != null && affectedTiles.len() > 0)
		{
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
				styleMap[hid] <- this.computeTargetBlinkStyle(active, skill, hitActor);

				if (!hitActor.isAlliedWith(active))
					++enemyHitCount;
			}
		}

		if ("targetId" in _data && _data.targetId != null && !(_data.targetId in seen))
		{
			local primaryActor = ::Tactical.getEntityByID(_data.targetId);
			if (primaryActor != null && primaryActor.isAlive() && primaryActor.isPlacedOnMap() && !primaryActor.isHiddenToPlayer())
			{
				blinkIds.push(_data.targetId);
				styleMap[_data.targetId] <- this.computeTargetBlinkStyle(active, skill, primaryActor);
				if (!primaryActor.isAlliedWith(active))
					++enemyHitCount;
			}
		}

		if (blinkIds.len() > 0)
		{
			local shouldRepeat = (blinkIds.len() > 1) || (enemyHitCount > 0);
			this.startBlinkTargets(blinkIds, shouldRepeat, styleMap);
		}
	}

	function onRowHoverLeave( _data )
	{
		if (this.__State == null)
			return;

		if (_data != null && ("rowKey" in _data) && this.__State.HoveredRowKey != null && this.__State.HoveredRowKey != _data.rowKey)
			return;

		this.__State.HoveredRowKey = null;
		this.stopBlinking();
		this.clearPreview();
	}

	function onRowClicked( _data )
	{
		if (_data == null || !this.canShow())
			return;

		local active = this.getActivePlayerEntity();
		if (active == null)
			return;

		this.executeAction(active, _data.skillId, _data.tileX, _data.tileY);
	}

	// Called when hovering an ability icon directly in the bottom Turn Sequence Bar skill bar
	function onSkillBarHoverEnter( _data )
	{
		if (_data == null || !("skillId" in _data) || _data.skillId == null)
			return;

		if (this.__State == null)
			this.reset();

		this.__State.HoveredBarSkillID = _data.skillId;

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.setHoveredBarSkill(_data.skillId);
		}

		// For untargeted AOE attacks like Round Swing, blink all hit adjacent enemies yellow
		local active = this.getActivePlayerEntity();
		if (active != null)
		{
			local skill = active.getSkills().getSkillByID(_data.skillId);
			if (skill != null && !skill.isGarbage() && !skill.isTargeted() && skill.isAttack() && skill.isUsable() && skill.isAffordable())
			{
				local myTile = active.getTile();
				if (myTile != null)
				{
					local hitIds = [];
					local styleMap = {};
					for (local d = 0; d < 6; ++d)
					{
						if (!myTile.hasNextTile(d))
							continue;
						local nextTile = myTile.getNextTile(d);
						if (nextTile != null && nextTile.IsVisibleForPlayer && nextTile.IsOccupiedByActor && ::Math.abs(myTile.Level - nextTile.Level) <= 1)
						{
							local target = nextTile.getEntity();
							if (target != null && target.isAlive() && !target.isHiddenToPlayer() && target.isAttackable())
							{
								local tid = target.getID();
								hitIds.push(tid);
								styleMap[tid] <- this.computeTargetBlinkStyle(active, skill, target);
							}
						}
					}
					if (hitIds.len() > 0)
					{
						this.startBlinkTargets(hitIds, true, styleMap);
					}
				}
			}
		}
	}

	function onSkillBarHoverLeave( _data )
	{
		local sid = (_data != null && "skillId" in _data) ? _data.skillId : null;
		if (this.__State != null)
		{
			if (sid == null || this.__State.HoveredBarSkillID == sid)
			{
				this.__State.HoveredBarSkillID = null;
				if (this.__State.HoveredRowKey == null)
					this.stopBlinking();
			}
		}

		if ("HitchanceOverlay" in ::QoLCollection)
		{
			::QoLCollection.HitchanceOverlay.clearHoveredBarSkill(sid);
		}
	}
};

::QoLCollection.ActionList.reset();
