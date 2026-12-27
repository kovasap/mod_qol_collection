// Tactical Status Effects, Injuries, Waited Indicator & Turn Order Number overlay controller.
// Displays for every visible living character on the tactical map:
//   1. Turn order number in the current round (first element, colored by active/player/ally/enemy)
//   2. Dedicated waited hourglass icon when the character has waited this turn
//   3. All active status effect and temporary/semi injury icons
// Supports Bottom Row (default) and Left Column layouts plus user scale & camera zoom scaling.
::QoLCollection.StatusOverlay <- {
	__RecomputeInterval = 0.15,
	__State = null,

	function reset()
	{
		this.__State = {
			IsDirty = true,
			LastComputeTime = -1.0,
			LastContentKey = null,
			LastPositionKey = null,
			TrackedActors = [],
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
			this.callJS("QoL_clearStatusOverlays", null);
		}
	}

	function canDisplay()
	{
		if (::QoLCollection.getSetting("ShowTacticalStatusStrip") != true)
			return false;
		if (::QoLCollection.getSetting("MinimalBattlefieldUI") == true)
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

	function getLayout()
	{
		local val = ::QoLCollection.getSetting("TacticalStatusIconsLayout");
		if (val == "Left Column")
			return "left";
		if (val == "Top of Head")
			return "top";
		return "bottom";
	}

	function getScale()
	{
		local val = ::QoLCollection.getSetting("TacticalStatusIconsScale");
		if (val == null)
			return 1.0;
		return ::Math.maxf(0.5, ::Math.minf(1.8, val.tofloat()));
	}

	function getOpacity()
	{
		local val = ::QoLCollection.getSetting("TacticalStatusIconsOpacity");
		if (val == null)
			return 1.0;
		return ::Math.maxf(0.15, ::Math.minf(1.0, val.tofloat()));
	}

	function buildTurnOrderMap()
	{
		local map = {};
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return map;

		local entities = ::Tactical.TurnSequenceBar.m.CurrentEntities;
		if (entities == null)
			return map;

		for (local i = 0; i < entities.len(); ++i)
		{
			local e = entities[i];
			if (e != null && e.isAlive())
			{
				map[e.getID()] <- i + 1;
			}
		}
		return map;
	}

	function collectActorIcons( _actor, _waited )
	{
		local icons = [];
		local seen = {};
		local skills = _actor.getSkills();
		if (skills == null)
			return icons;

		local filter = ::Const.SkillType.StatusEffect | ::Const.SkillType.TemporaryInjury | ::Const.SkillType.SemiInjury;
		local list = skills.query(filter, false, true);

		foreach (s in list)
		{
			if (s == null || s.isGarbage() || s.isHidden())
				continue;

			// Skip pure passive traits/backgrounds if any carry StatusEffect flags
			if (s.isType(::Const.SkillType.Background))
				continue;

			local sid = s.getID();
			// Avoid duplicating our dedicated waited hourglass icon with Hardened's hd_wait effect
			if (_waited && sid == "effects.hd_wait")
				continue;

			local icon = s.getIcon();
			if (icon == null || icon == "")
				icon = s.getIconColored();
			if (icon == null || icon == "")
				continue;

			if (icon in seen)
				continue;
			seen[icon] <- true;
			icons.push(icon);
		}

		return icons;
	}

	function computeActorAnchor( _actor, _layout, _camera, _camPos, _uiScale, _isTravelling = false )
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
		local cx = (worldPos.X - _camPos.X) * f;
		local levelDrop = tile.Level > _camera.Level ? (tile.Level - _camera.Level) * 40.0 : 0.0;
		local cy = (_camPos.Y - worldPos.Y + levelDrop) * f;

		if (_layout == "left")
		{
			return {
				x = cx - 48.0 * f,
				y = cy - 88.0 * f
			};
		}

		if (_layout == "top")
		{
			if (tile.Level > _camera.Level)
			{
				return {
					x = cx,
					y = cy - 26.0 / _uiScale
				};
			}
			return {
				x = cx,
				y = cy - 102.0 * f
			};
		}

		return {
			x = cx,
			y = cy + 20.0 * f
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

		local s = this.__State;
		local now = ::Time.getRealTimeF();
		local camera = ::Tactical.getCamera();
		local camPos = camera.getPos();
		local uiScale = ::Settings.getVideoMode().UIScale;
		local layout = this.getLayout();
		local scale = this.getScale();
		local opacity = this.getOpacity();

		if (s.IsDirty && (now - s.LastComputeTime >= this.__RecomputeInterval || s.LastContentKey == null))
		{
			s.IsDirty = false;
			s.LastComputeTime = now;

			local turnMap = this.buildTurnOrderMap();
			local nav = ::Tactical.getNavigator();
			local entries = [];
			local actors = [];
			local contentKey = format("%s|%.2f|%.2f", layout, scale, opacity);
			local posKey = format("%f,%f,%f,%i,%f|%s|%.2f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale, layout, scale);

			foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
			{
				if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
					continue;

				local tile = actor.getTile();
				if (tile == null)
					continue;

				local isTravelling = nav.isTravelling(actor);
				local id = actor.getID();
				local turnOrder = (id in turnMap) ? turnMap[id] : 0;
				local role = "enemy";
				if (turnOrder == 1)
					role = "active";
				else if (actor.isPlayerControlled())
					role = "player";
				else if (actor.isAlliedWithPlayer())
					role = "ally";

				local waited = actor.isWaitActionSpent() && !actor.isTurnDone();
				local icons = this.collectActorIcons(actor, waited);
				local anchor = this.computeActorAnchor(actor, layout, camera, camPos, uiScale, isTravelling);

				actors.push({
					actor = ::WeakTableRef(actor),
					id = id
				});

				entries.push({
					id = id,
					x = anchor.x,
					y = anchor.y,
					layout = layout,
					scale = scale,
					opacity = opacity,
					zoom = camera.Zoom,
					turnOrder = turnOrder,
					role = role,
					waited = waited,
					icons = icons
				});

				contentKey += "|" + id + ":" + turnOrder + ":" + role + ":" + (waited ? "W" : "") + ":" + icons.len();
				foreach (ic in icons)
					contentKey += "," + ic;

				if (isTravelling)
					posKey += "|" + id + ":T" + ::Math.round(anchor.x) + "," + ::Math.round(anchor.y);
				else
					posKey += "|" + id + ":" + tile.ID;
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
				this.callJS("QoL_setStatusOverlays", entries);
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
						zoom = e.zoom
					});
				}
				this.callJS("QoL_updateStatusOverlayPositions", positions);
			}
			return;
		}

		// Lightweight camera pan/zoom position update between full recomputes
		if (s.HasEntries && s.TrackedActors.len() > 0)
		{
			local posKey = format("%f,%f,%f,%i,%f|%s|%.2f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale, layout, scale);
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
				local anchor = this.computeActorAnchor(a, layout, camera, camPos, uiScale, isTravelling);
				valid.push({
					id = a.getID(),
					x = anchor.x,
					y = anchor.y,
					zoom = camera.Zoom
				});
				if (isTravelling)
					posKey += "|" + item.id + ":T" + ::Math.round(anchor.x) + "," + ::Math.round(anchor.y);
				else
					posKey += "|" + item.id + ":" + tile.ID;
			}

			if (posKey != s.LastPositionKey)
			{
				s.LastPositionKey = posKey;
				this.callJS("QoL_updateStatusOverlayPositions", valid);
			}
		}
	}
};

::QoLCollection.StatusOverlay.reset();
