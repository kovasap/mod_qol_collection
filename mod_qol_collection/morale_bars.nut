// Compact backgroundless square health & armor bar overlay above each character's morale flag.
// For every visible living character on the tactical map (player, ally, and enemy):
//   - Anchored directly above the character's morale flag (bottom-left for allies facing right,
//     bottom-right for enemies facing left), scaled to match the morale flag width.
//   - Stacked rectangles forming an exact square with zero background:
//       Top:    Head armor bar
//       Middle: Body armor bar
//       Bottom: Health bar
//   - Configurable opacity (default 30%).
//   - Displays blinking damage preview segments directly on the armor and health bars
//     showing how much armor/health an attack would remove.
//   - Displays active temporary/semi injury icon(s) right next to the health bar, on the side
//     away from where the character is facing.
//   - Triggers a subtle animated bleeding drip effect on the health bar when bleeding.
//   - Optional toggleable Turn Order Number directly above the bars matching the font,
//     size, scaling, and colors of the Turn Order Numbers mod.
::QoLCollection.MoraleBars <- {
	__RecomputeInterval = 0.10,
	__State = null,

	// World-unit geometry matching the vanilla morale flag position & width at Zoom = 1
	FlagOffsetX = 31.0,		// Horizontal distance from tile center to center of morale flag
	FlagTopOffsetY = 19.0,	// World units above tile center where the top of the morale flag sits
	FlagWidthWorld = 30.0,	// Width of the morale flag in world units (square side length = W)
	TurnNumberGlyphH = 93.5,	// Exact glyph height in Turn Order Numbers sprite sheet

	function reset()
	{
		this.__State = {
			IsDirty = true,
			LastComputeTime = -1.0,
			LastContentKey = null,
			LastPositionKey = null,
			TrackedActors = [],
			DamagePreviews = {},
			HasEntries = false
		};
	}

	function markDirty( _force = false )
	{
		if (this.__State == null)
			return;

		this.__State.IsDirty = true;
		if (_force)
			this.__State.LastContentKey = null;
	}

	function setDamagePreviews( _previewMap )
	{
		if (this.__State == null)
			this.reset();

		this.__State.DamagePreviews = _previewMap != null ? _previewMap : {};
		this.__State.IsDirty = true;
		this.__State.LastComputeTime = -1.0;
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
		s.TrackedActors = [];
		s.LastContentKey = null;
		s.LastPositionKey = null;
		s.IsDirty = true;

		if (s.HasEntries)
		{
			s.HasEntries = false;
			this.callJS("QoL_clearMoraleBars", null);
		}
	}

	function canDisplay()
	{
		if (::QoLCollection.getSetting("EnableMoraleBarsOverlay") != true)
			return false;

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
			return false;

		if (state.m.MenuStack != null && state.m.MenuStack.hasBacksteps())
			return false;

		if (state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
			return false;

		return true;
	}

	function getOpacity()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsOpacity");
		if (val == null)
			return 0.30;
		return ::Math.maxf(0.05, ::Math.minf(1.0, val.tofloat()));
	}

	function buildTurnOrderMap()
	{
		local map = {};
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return map;

		local entities = ::Tactical.TurnSequenceBar.m.CurrentEntities;
		if (entities == null)
			return map;

		// Matches Turn Order Numbers mod: idx 0 is the currently active unit (omitted),
		// idx 1 is next, idx 2 is second-next, etc.
		for (local i = 1; i < entities.len(); ++i)
		{
			local e = entities[i];
			if (e != null && e.isAlive())
			{
				local idx = i > 99 ? 99 : i;
				map[e.getID()] <- idx;
			}
		}
		return map;
	}

	function collectInjuryIcons( _actor )
	{
		local icons = [];
		local seen = {};
		local skills = _actor.getSkills();
		if (skills == null)
			return icons;

		local filter = ::Const.SkillType.TemporaryInjury | ::Const.SkillType.SemiInjury;
		local list = skills.query(filter, false, true);
		foreach (sk in list)
		{
			if (sk == null || sk.isGarbage() || sk.isHidden())
				continue;
			if (sk.isType(::Const.SkillType.Background))
				continue;

			local icon = sk.getIcon();
			if (icon == null || icon == "")
				icon = sk.getIconColored();
			if (icon == null || icon == "")
				continue;

			if (icon in seen)
				continue;
			seen[icon] <- true;
			icons.push(icon);
		}

		return icons;
	}

	function isActorBleeding( _actor )
	{
		local skills = _actor.getSkills();
		if (skills == null)
			return false;

		if (skills.hasSkill("effects.bleeding"))
			return true;

		local effects = skills.query(::Const.SkillType.StatusEffect, false, true);
		foreach (eff in effects)
		{
			if (eff == null || eff.isGarbage() || eff.isHidden())
				continue;
			local sid = eff.getID();
			if (sid != null && sid.find("effects.") == 0 && sid.tolower().find("bleed") != null)
				return true;
		}

		return false;
	}

	function computeActorGeometry( _actor, _camera, _camPos, _uiScale, _turnOrder, _isTravelling = false )
	{
		local tile = _actor.getTile();
		local worldPos = tile.Pos;
		if (_isTravelling)
		{
			local actorPos = _actor.getPos();
			if (actorPos != null)
				worldPos = actorPos;
		}
		local f = 1.0 / (_camera.Zoom * _uiScale);
		local facingRight = _actor.isAlliedWithPlayer();

		// Turn Order Numbers mod font size: 93.5 * max(0.25, 0.40 - 0.01 * turnOrder) world px
		local turnScale = _turnOrder > 0 ? ::Math.maxf(0.25, 0.40 - 0.01 * _turnOrder) : 0.30;
		local turnFontPx = ::Math.maxf(12.0, ::Math.minf(64.0, this.TurnNumberGlyphH * turnScale * f));

		if (tile.Level > _camera.Level)
		{
			local levelDrop = (tile.Level - _camera.Level) * 40.0;
			local markerRadius = 20.0 / _uiScale;
			local cx = (worldPos.X - _camPos.X) * f;
			local cy = (_camPos.Y - worldPos.Y + levelDrop) * f;
			local elevatedSize = ::Math.maxf(15.0, ::Math.minf(52.0, 20.0 / _uiScale));
			return {
				x = cx + (facingRight ? -markerRadius : markerRadius),
				y = cy - markerRadius * 0.25,
				size = elevatedSize,
				turnFontPx = ::Math.maxf(12.0, ::Math.minf(40.0, 22.0 / _uiScale)),
				facingRight = facingRight
			};
		}

		local offsetX = facingRight ? -this.FlagOffsetX : this.FlagOffsetX;
		local anchorX = (worldPos.X + offsetX - _camPos.X) * f;
		local anchorY = (_camPos.Y - worldPos.Y - this.FlagTopOffsetY) * f;
		local sqSize = ::Math.maxf(15.0, ::Math.minf(72.0, this.FlagWidthWorld * f));

		return {
			x = anchorX,
			y = anchorY,
			size = sqSize,
			turnFontPx = turnFontPx,
			facingRight = facingRight
		};
	}

	function onFrame()
	{
		if (this.__State == null)
			this.reset();

		if (!this.canDisplay())
		{
			this.clear();
			return;
		}

		try
		{
			local s = this.__State;
			local now = ::Time.getRealTimeF();
			local camera = ::Tactical.getCamera();
			local camPos = camera.getPos();
			local uiScale = ::Settings.getVideoMode().UIScale;
			local opacity = this.getOpacity();
			local showTurnOrder = ::QoLCollection.getSetting("ShowTurnOrderAboveMoraleBars") == true;

			if (s.IsDirty && (now - s.LastComputeTime >= this.__RecomputeInterval || s.LastContentKey == null))
			{
				s.IsDirty = false;
				s.LastComputeTime = now;

				local turnMap = showTurnOrder ? this.buildTurnOrderMap() : {};
				local nav = ::Tactical.getNavigator();
				local entries = [];
				local actors = [];
				local contentKey = format("%.2f|%i", opacity, showTurnOrder ? 1 : 0);
				local posKey = format("%f,%f,%f,%i,%f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale);

				foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
				{
					if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
						continue;

					local tile = actor.getTile();
					if (tile == null)
						continue;

					local isTravelling = nav.isTravelling(actor);
					local id = actor.getID();
					local hpPct = ::Math.maxf(0.0, ::Math.minf(1.0, actor.getHitpointsPct()));

					local headCur = actor.getArmor(::Const.BodyPart.Head);
					local headMax = actor.getArmorMax(::Const.BodyPart.Head);
					local headPct = headMax > 0 ? ::Math.maxf(0.0, ::Math.minf(1.0, headCur.tofloat() / headMax.tofloat())) : 0.0;

					local bodyCur = actor.getArmor(::Const.BodyPart.Body);
					local bodyMax = actor.getArmorMax(::Const.BodyPart.Body);
					local bodyPct = bodyMax > 0 ? ::Math.maxf(0.0, ::Math.minf(1.0, bodyCur.tofloat() / bodyMax.tofloat())) : 0.0;

					local injuryIcons = this.collectInjuryIcons(actor);
					local isBleeding = this.isActorBleeding(actor);

					local turnOrder = (showTurnOrder && (id in turnMap)) ? turnMap[id] : 0;
					local waited = showTurnOrder && turnOrder > 0 && actor.isWaitActionSpent() && !actor.isTurnDone();
					local isAllied = actor.isAlliedWithPlayer();

					local headDmg = 0.0;
					local bodyDmg = 0.0;
					local hpDmg = 0.0;
					local hpLethal = false;
					if (id in s.DamagePreviews)
					{
						local p = s.DamagePreviews[id];
						headDmg = p.headDmg;
						bodyDmg = p.bodyDmg;
						hpDmg = p.hpDmg;
						hpLethal = p.hpLethal;
					}

					local geom = this.computeActorGeometry(actor, camera, camPos, uiScale, turnOrder, isTravelling);

					local hpInt = ::Math.round(hpPct * 1000.0);
					local headInt = ::Math.round(headPct * 1000.0);
					local bodyInt = ::Math.round(bodyPct * 1000.0);
					local hDmgInt = ::Math.round(headDmg * 1000.0);
					local bDmgInt = ::Math.round(bodyDmg * 1000.0);
					local hpDmgInt = ::Math.round(hpDmg * 1000.0);

					actors.push({
						actor = ::WeakTableRef(actor),
						id = id,
						turnOrder = turnOrder
					});

					entries.push({
						id = id,
						x = geom.x,
						y = geom.y,
						size = geom.size,
						turnFontPx = geom.turnFontPx,
						facingRight = geom.facingRight,
						isAllied = isAllied,
						hpPct = hpPct,
						headPct = headPct,
						bodyPct = bodyPct,
						headDmg = headDmg,
						bodyDmg = bodyDmg,
						hpDmg = hpDmg,
						hpLethal = hpLethal,
						injuryIcons = injuryIcons,
						isBleeding = isBleeding,
						turnOrder = turnOrder,
						waited = waited,
						opacity = opacity
					});

					contentKey += "|" + id + ":" + (geom.facingRight ? "R" : "L")
						+ ":" + hpInt + ":" + headInt + ":" + bodyInt
						+ ":" + hDmgInt + ":" + bDmgInt + ":" + hpDmgInt + ":" + (hpLethal ? "K" : "")
						+ ":" + (isBleeding ? "B" : "")
						+ ":" + turnOrder + (waited ? "*" : "")
						+ ":" + injuryIcons.len();
					foreach (ic in injuryIcons)
						contentKey += "," + ic;

					if (isTravelling)
						posKey += "|" + id + ":T" + ::Math.round(geom.x) + "," + ::Math.round(geom.y);
					else
						posKey += "|" + id + ":" + tile.ID + ":" + (geom.facingRight ? "R" : "L");
				}

				s.TrackedActors = actors;

				if (entries.len() == 0)
				{
					this.clear();
					return;
				}

				if (contentKey != s.LastContentKey)
				{
					s.LastContentKey = contentKey;
					s.LastPositionKey = posKey;
					s.HasEntries = true;
					this.callJS("QoL_setMoraleBars", entries);
					return;
				}

				if (posKey != s.LastPositionKey)
				{
					s.LastPositionKey = posKey;
					local positions = [];
					foreach (e in entries)
					{
						positions.push({
							id = e.id,
							x = e.x,
							y = e.y,
							size = e.size,
							turnFontPx = e.turnFontPx,
							facingRight = e.facingRight
						});
					}
					this.callJS("QoL_updateMoraleBarPositions", positions);
				}
				return;
			}

			// Lightweight camera pan/zoom position update between full recomputes
			if (s.HasEntries && s.TrackedActors.len() > 0)
			{
				local posKey = format("%f,%f,%f,%i,%f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale);
				local valid = [];
				local nav = ::Tactical.getNavigator();

				foreach (item in s.TrackedActors)
				{
					if (item.actor == null || item.actor.isNull())
						continue;
					local a = item.actor.get();
					if (a == null || !a.isAlive() || !a.isPlacedOnMap() || a.isHiddenToPlayer())
						continue;
					local tile = a.getTile();
					if (tile == null)
						continue;

					local isTravelling = nav.isTravelling(a);
					local geom = this.computeActorGeometry(a, camera, camPos, uiScale, item.turnOrder, isTravelling);
					valid.push({
						id = a.getID(),
						x = geom.x,
						y = geom.y,
						size = geom.size,
						turnFontPx = geom.turnFontPx,
						facingRight = geom.facingRight
					});
					if (isTravelling)
						posKey += "|" + item.id + ":T" + ::Math.round(geom.x) + "," + ::Math.round(geom.y);
					else
						posKey += "|" + item.id + ":" + tile.ID + ":" + (geom.facingRight ? "R" : "L");
				}

				if (posKey != s.LastPositionKey)
				{
					s.LastPositionKey = posKey;
					this.callJS("QoL_updateMoraleBarPositions", valid);
				}
			}
		}
		catch (err)
		{
			::logError("QoLCollection MoraleBars error: " + err);
		}
	}
};

::QoLCollection.MoraleBars.reset();
