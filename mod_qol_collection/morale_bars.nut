// Curved health & armor arcs on the back side of every visible living character:
//   - Inner arc: Health bar, with an active Nine Lives icon at its base (until triggered).
//   - Outer arc (just outside the health bar): Head Armor (top half), small gap, Body Armor
//     (bottom half).
//   - Fixed-capacity layered tracking (default 120 per full bar, configurable): values above 120
//     render a deeper-colored backing bar underneath the brighter active top bar; only the final
//     <= 120 bar reveals the dark empty track behind it.
//   - UI SVG overlay rendering (default): draws crisp bars above grass, bushes, trees, and
//     terrain cliffs with zero camera lag. Optional world-space mode (MoraleBarsDrawBehindSprites)
//     draws actor sprites behind weapons/morale flags, though Battle Brothers' tile depth pass
//     will also occlude world-space sprites behind southern grass and terrain.
//   - Two optional curved icon columns that follow the exact bar curvature:
//       * Injuries & bleeding between the Health bar and the character.
//       * Active tactical status effects on the outside of the Armor bar.
//   - Optional turn order numbers above the bars (controllable via MSU setting or the compact
//     HUD square turn-order hover/toggle button).
::QoLCollection.MoraleBars <- {
	__RecomputeInterval = 0.10,
	__State = null,
	__TurnOrderHovered = false,
	__TurnOrderForcedOn = null,
	__MinimalModeForced = null,
	__LoggedStandaloneTurnOrder = false,
	__SuppressSettingClear = false,
	__LastHudLayoutKey = null,

	function hasStandaloneTurnOrderMod()
	{
		return ("Hooks" in ::getroottable()) && ::Hooks != null
			&& (::Hooks.hasMod("mod_turn_order") || ::Hooks.hasMod("mod_turn_order_numbers"));
	}

	// World-unit geometry centered on the character torso at Zoom = 1
	ArcBoxWorld = 96.0,
	TurnNumberGlyphH = 93.5,
	ArmorShiftWorld = 8.064, // Matches ARMOR_SHIFT = 8.4 in 100-unit JS space (8.4 * 0.96)
	BarWidthWorld = 4.6,

	// World-space sprite slots: 36 border sprites (qb0..qb35) drawn BEFORE 36 fill sprites (qb36..qb71)
	// Slot layout per layer: [0..17] = Health (18 max), [18..26] = Head Armor (9 max), [27..35] = Body Armor (9 max)
	WorldHpMaxSegs = 18,
	WorldArmorMaxSegs = 9,
	WorldSegTotal = 36,
	WorldSpriteCount = 72,
	WorldSpriteNames = [],
	WorldIgnoreSuffix = "",

	// Pure-Squirrel math helpers (no dependency on external Squirrel trig stdlib)
	function fastSqrt( _x )
	{
		if (_x <= 0.0)
			return 0.0;
		local r = _x > 1.0 ? _x * 0.5 : 1.0;
		for (local i = 0; i < 10; ++i)
			r = 0.5 * (r + _x / r);
		return r;
	}

	function fastSin( _rad )
	{
		local pi = 3.14159265;
		local twoPi = 6.28318531;
		local x = _rad;
		while (x > pi) x -= twoPi;
		while (x < -pi) x += twoPi;
		local sign = 1.0;
		if (x > 1.57079633)
		{
			x = pi - x;
		}
		else if (x < -1.57079633)
		{
			x = -pi - x;
		}
		local x2 = x * x;
		return sign * x * (1.0 - x2 / 6.0 * (1.0 - x2 / 20.0 * (1.0 - x2 / 42.0 * (1.0 - x2 / 72.0))));
	}

	function fastCos( _rad )
	{
		return this.fastSin(_rad + 1.57079633);
	}

	function fastAsin( _x )
	{
		local v = ::Math.maxf(-0.9999, ::Math.minf(0.9999, _x));
		local neg = v < 0.0;
		if (neg) v = -v;
		// Abramowitz & Stegun 4.4.45 minimax approximation (< 5e-5 rad error across [-1, 1])
		local res = 1.57079633 - this.fastSqrt(1.0 - v) * (1.5707288 + v * (-0.2121144 + v * (0.0742610 - v * 0.0187293)));
		return neg ? -res : res;
	}

	function initSpriteTable()
	{
		if (this.WorldSpriteNames.len() == this.WorldSpriteCount)
			return;

		this.WorldSpriteNames = [];
		local suffix = "";
		for (local i = 0; i < this.WorldSpriteCount; ++i)
		{
			local name = "qb" + i;
			this.WorldSpriteNames.push(name);
			suffix += "," + name;
		}
		this.WorldIgnoreSuffix = suffix;
	}

	function initActorWorldSprites( _actor )
	{
		if (_actor == null)
			return;
		if (::QoLCollection.getSetting("MoraleBarsDrawBehindSprites") != true)
			return;
		this.initSpriteTable();
		if (_actor.hasSprite("qb0"))
			return;

		foreach (name in this.WorldSpriteNames)
		{
			local sp = _actor.addSprite(name);
			sp.Visible = false;
			_actor.setSpriteColorization(name, false);
			_actor.setSpriteRenderToTexture(name, false);
		}
	}

	function appendWorldSpriteIgnores( _path, _actor = null )
	{
		if (_path == null || typeof _path != "string")
			return _path;
		if (_actor != null)
		{
			if (!_actor.hasSprite("qb0"))
				return _path;
		}
		else if (::QoLCollection.getSetting("MoraleBarsDrawBehindSprites") != true)
		{
			return _path;
		}
		if (this.WorldIgnoreSuffix == "")
			this.initSpriteTable();
		if (_path.find("tacticalentity(") == 0 && _path.len() > 1 && _path.slice(_path.len() - 1) == ")")
		{
			if (_path.find(",qb0") == null)
				return _path.slice(0, _path.len() - 1) + this.WorldIgnoreSuffix + ")";
		}
		return _path;
	}

	function hideActorWorldSprites( _actor )
	{
		if (_actor == null || !_actor.hasSprite("qb0"))
			return;
		foreach (name in this.WorldSpriteNames)
		{
			if (_actor.hasSprite(name))
			{
				local sp = _actor.getSprite(name);
				if (sp != null)
					sp.Visible = false;
			}
		}
	}

	function hideAllWorldSprites()
	{
		if (this.__State != null)
		{
			foreach (aid, actorRef in this.__State.WorldRenderedActors)
			{
				if (actorRef != null && !actorRef.isNull())
					this.hideActorWorldSprites(actorRef.get());
			}
			this.__State.WorldRenderedActors = {};
			this.__State.WorldBlinkSprites = [];
		}

		if (::Tactical.isActive() && ("Entities" in ::Tactical) && ::Tactical.Entities != null)
		{
			foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
			{
				if (actor != null)
					this.hideActorWorldSprites(actor);
			}
		}
	}

	function reset()
	{
		this.initSpriteTable();
		this.hideAllWorldSprites();
		this.__TurnOrderHovered = false;
		this.__TurnOrderForcedOn = null;
		this.__LastHudLayoutKey = null;
		this.__State = {
			IsDirty = true,
			LastComputeTime = -1.0,
			LastContentKey = null,
			LastPositionKey = null,
			LastTurnOrderSig = null,
			LastMovePreviewKey = "",
			LastMoveBlinkKey = "",
			LastMoveSkillsSig = "",
			LastCamLevel = -999,
			LastHideTrees = null,
			TrackedActors = [],
			WorldRenderedActors = {},
			WorldBlinkSprites = [],
			DamagePreviews = {},
			LastPreviewSig = "",
			HadHeadArmor = {},
			HadBodyArmor = {},
			HasEntries = false,
			LoggedInit = false,
			OddColShift = null
		};
	}

	// Determines whether odd-X hex columns are shifted +0.5 hex North (+1) or -0.5 hex South (-1)
	// directly from Battle Brothers' own hex adjacency so ground-plane depth sorting is exact.
	function getOddColShift()
	{
		if (this.__State != null && this.__State.OddColShift != null)
			return this.__State.OddColShift;

		local shift = 1;
		try
		{
			local t0 = ::Tactical.getTileSquare(0, 1);
			if (t0 != null && t0.hasNextTile(::Const.Direction.NE))
			{
				local ne = t0.getNextTile(::Const.Direction.NE);
				shift = (ne.SquareCoords.Y == t0.SquareCoords.Y) ? 1 : -1;
			}
		}
		catch (err)
		{
		}

		if (this.__State != null)
			this.__State.OddColShift = shift;
		return shift;
	}

	// Computes CSS z-index matching Battle Brothers' exact isometric occlusion order:
	// characters further south (smaller ground-plane half-row, visually in front and occluding
	// units behind them, including high-ground units overlapping northern units) draw on top.
	// On the same ground row, higher elevation (tile.Level) draws on top.
	function computeTileZIndex( _tile )
	{
		if (_tile == null)
			return 1000;
		local sq = _tile.SquareCoords;
		local halfRow = sq.Y * 2 + (((sq.X & 1) != 0) ? this.getOddColShift() : 0);
		return (200 - halfRow) * 10 + _tile.Level;
	}

	function onRequestSync()
	{
		if (this.__State == null)
			this.reset();
		this.__State.LastContentKey = null;
		this.__State.LastPositionKey = null;
		this.__State.LastTurnOrderSig = null;
		this.__State.LastCamLevel = -999;
		this.__State.LastHideTrees = null;
		this.__State.IsDirty = true;
		this.__State.LastComputeTime = -1.0;
		this.__LastHudLayoutKey = null;
		this.syncHudLayout(true);
	}

	function markDirty( _force = false )
	{
		if (this.__State == null)
			return;

		this.__State.IsDirty = true;
		if (_force)
		{
			this.__State.LastContentKey = null;
			this.__State.LastComputeTime = -1.0;
		}
	}

	function onSettingChanged()
	{
		if (this.__SuppressSettingClear)
		{
			this.markDirty(true);
			this.syncHudLayout(true);
			return;
		}
		this.__TurnOrderForcedOn = null;
		this.__MinimalModeForced = null;
		this.clear();
		this.markDirty(true);
		this.syncHudLayout(true);
	}

	function isMinimalMode()
	{
		if (::QoLCollection.Mod != null && "ModSettings" in ::QoLCollection.Mod && ::QoLCollection.Mod.ModSettings != null)
		{
			return ::QoLCollection.getSetting("MinimalBattlefieldUI") == true;
		}
		if (this.__MinimalModeForced != null)
			return this.__MinimalModeForced;
		return ::QoLCollection.getSetting("MinimalBattlefieldUI") == true;
	}

	function toggleMinimalMode()
	{
		if (this.__State == null)
			this.reset();
		local next = !this.isMinimalMode();
		this.__MinimalModeForced = next;

		if (::QoLCollection.Mod != null && "ModSettings" in ::QoLCollection.Mod && ::QoLCollection.Mod.ModSettings != null)
		{
			this.__SuppressSettingClear = true;
			try
			{
				local setting = ::QoLCollection.Mod.ModSettings.getSetting("MinimalBattlefieldUI");
				if (setting != null)
					setting.set(next);
			}
			catch (err)
			{
			}
			this.__SuppressSettingClear = false;
		}

		if (next)
			this.hideAllWorldSprites();
		if ("StatusOverlay" in ::QoLCollection)
		{
			::QoLCollection.StatusOverlay.clear();
			::QoLCollection.StatusOverlay.markDirty(true);
		}
		this.markDirty(true);
		this.syncHudLayout(true);
		this.onFrame();
	}

	function setTurnOrderHoverPreview( _hovered )
	{
		if (this.__State == null)
			this.reset();
		local next = (_hovered == true);
		if (this.__TurnOrderHovered == next && (!next || this.__State.HasEntries))
			return;
		this.__TurnOrderHovered = next;
		this.markDirty(true);
		this.onFrame();
	}

	function isTurnOrderPersistentOn()
	{
		local settingOn = ::QoLCollection.getSetting("ShowTurnOrderAboveMoraleBars") == true;
		// When standalone mod_turn_order is installed alongside QoL, suppress persistent
		// duplicate turn numbers by default unless the player explicitly toggled them via our HUD button.
		if (this.hasStandaloneTurnOrderMod())
		{
			if (this.__TurnOrderForcedOn != null)
				return this.__TurnOrderForcedOn;
			if (settingOn && !this.__LoggedStandaloneTurnOrder)
			{
				this.__LoggedStandaloneTurnOrder = true;
				::logInfo("QoLCollection: Standalone Turn Order Numbers mod detected; suppressing duplicate persistent turn numbers above bars (click or hover the HUD Initiative button to override).");
			}
			return false;
		}
		if (::QoLCollection.Mod != null && "ModSettings" in ::QoLCollection.Mod && ::QoLCollection.Mod.ModSettings != null)
		{
			return settingOn;
		}
		if (this.__TurnOrderForcedOn != null)
			return this.__TurnOrderForcedOn;
		return settingOn;
	}

	function toggleTurnOrderNumbers()
	{
		if (this.__State == null)
			this.reset();
		local next = !this.isTurnOrderPersistentOn();
		this.__TurnOrderForcedOn = next;

		if (::QoLCollection.Mod != null && "ModSettings" in ::QoLCollection.Mod && ::QoLCollection.Mod.ModSettings != null)
		{
			this.__SuppressSettingClear = true;
			try
			{
				local setting = ::QoLCollection.Mod.ModSettings.getSetting("ShowTurnOrderAboveMoraleBars");
				if (setting != null)
					setting.set(next);
			}
			catch (err)
			{
			}
			this.__SuppressSettingClear = false;
		}

		this.markDirty(true);
		this.syncHudLayout(true);
		this.onFrame();
	}

	function syncHudLayout( _force = false )
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;
		local screen = ::Tactical.State.m.TacticalScreen;
		if (screen == null || screen.m.JSHandle == null)
			return;

		local hideTurnBar = ::QoLCollection.getSetting("HideTurnOrderBar") == true;
		local suppressReforgedHC = ::QoLCollection.getSetting("EnableBaseHitchanceOverlay") == true;
		local turnToggleOn = this.isTurnOrderPersistentOn();
		local minimalMode = this.isMinimalMode();

		local key = format("%i|%i|%i|%i", hideTurnBar ? 1 : 0, suppressReforgedHC ? 1 : 0, turnToggleOn ? 1 : 0, minimalMode ? 1 : 0);
		if (!_force && key == this.__LastHudLayoutKey)
			return;
		this.__LastHudLayoutKey = key;

		this.callJS("QoL_setHudLayout", {
			hideTurnBar = hideTurnBar,
			suppressReforgedHC = suppressReforgedHC,
			turnOrderToggled = turnToggleOn,
			minimalMode = minimalMode
		});
	}

	function setDamagePreviews( _previewMap )
	{
		if (this.__State == null)
			this.reset();

		local nextMap = _previewMap != null ? _previewMap : {};
		local sig = "";
		if (nextMap.len() > 0)
		{
			local keys = [];
			foreach (id, _p in nextMap)
				keys.push(id);
			keys.sort();
			foreach (id in keys)
			{
				local p = nextMap[id];
				sig += "|" + id + ":" + ::Math.round(p.headDmgAbs * 10.0) + ":" + ::Math.round(p.bodyDmgAbs * 10.0) + ":" + ::Math.round(p.hpDmgAbs * 10.0) + (p.hpLethal ? "K" : "");
			}
		}

		if (sig == this.__State.LastPreviewSig)
			return;

		this.__State.LastPreviewSig = sig;
		this.__State.DamagePreviews = nextMap;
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

		this.hideAllWorldSprites();

		local s = this.__State;
		s.TrackedActors = [];
		s.LastContentKey = null;
		s.LastPositionKey = null;
		s.LastTurnOrderSig = null;
		s.LastMovePreviewKey = "";
		s.LastMoveBlinkKey = "";
		if (s.LastMoveSkillsSig != "")
		{
			s.LastMoveSkillsSig = "";
			this.callJS("QoL_setMovePreviewSkills", { active = false, unaffordable = [] });
		}
		s.IsDirty = true;

		if (s.HasEntries)
		{
			s.HasEntries = false;
			this.callJS("QoL_clearMoraleBars", null);
		}
	}

	function isBattleUIVisible()
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
			return false;

		if (state.m.TacticalMenuScreen != null && state.m.TacticalMenuScreen.isVisible())
			return false;

		if (state.m.TacticalScreen == null || state.m.TacticalScreen.m.JSHandle == null)
			return false;

		return true;
	}

	function canDisplay()
	{
		if (::QoLCollection.getSetting("EnableMoraleBarsOverlay") != true && !this.isMinimalMode())
		{
			if (this.__State != null && !this.__State.LoggedInit && ::Tactical.isActive())
			{
				this.__State.LoggedInit = true;
				::logInfo("QoLCollection MoraleBars disabled via EnableMoraleBarsOverlay setting.");
			}
			return false;
		}

		return this.isBattleUIVisible();
	}

	function getOpacity()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsOpacity");
		if (val == null)
			return 0.7;
		return ::Math.maxf(0.05, ::Math.minf(1.0, val.tofloat()));
	}

	function getIconsOpacity()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsIconsOpacity");
		if (val == null)
			return 0.7;
		return ::Math.maxf(0.05, ::Math.minf(1.0, val.tofloat()));
	}

	function getTurnOrderScale()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsTurnOrderScale");
		if (val == null)
			return 0.8;
		return ::Math.maxf(0.4, ::Math.minf(1.8, val.tofloat()));
	}

	function getTurnOrderOffsetX()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsTurnOrderOffsetX");
		if (val == null)
			return 0.0;
		return ::Math.maxf(-60.0, ::Math.minf(60.0, val.tofloat()));
	}

	function getTurnOrderOffsetY()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsTurnOrderOffsetY");
		if (val == null)
			return 0.0;
		return ::Math.maxf(-60.0, ::Math.minf(60.0, val.tofloat()));
	}

	// Returns true when _tile exerts hostile Zone of Control on _actor (optionally under a
	// read-only _moveSim = { actor, fromTile, toTile, exertsZoC } where _moveSim.actor moved).
	function isTileInHostileZoC( _actor, _tile, _alliedFactions, _zocImmune, _moveSim = null )
	{
		if (_zocImmune || _tile == null)
			return false;
		if (_tile.Properties != null && _tile.Properties.Effect != null && _tile.Properties.Effect.Type == "smoke")
			return false;

		if (_moveSim == null)
			return _tile.hasZoneOfControlOtherThan(_alliedFactions);

		for (local d = 0; d < 6; ++d)
		{
			if (!_tile.hasNextTile(d))
				continue;
			local nb = _tile.getNextTile(d);
			if (nb == null || ::Math.abs(nb.Level - _tile.Level) > 1)
				continue;

			if (nb.ID == _moveSim.toTile.ID)
			{
				if (_moveSim.exertsZoC && !_actor.isAlliedWith(_moveSim.actor))
					return true;
				continue;
			}
			if (nb.ID == _moveSim.fromTile.ID)
				continue;

			if (nb.IsOccupiedByActor)
			{
				local occ = nb.getEntity();
				if (occ != null && occ.isAlive() && !occ.isAlliedWith(_actor) && occ.hasZoneOfControl())
					return true;
			}
		}
		return false;
	}

	// Dijkstra search of all tiles _actor can reach in one turn within _maxMoveAP without breaking Zone of Control.
	// - If _actor starts in hostile ZoC (and is not ZoC-immune), it cannot move off its starting tile.
	// - If _actor steps into a tile with hostile ZoC, that tile IS reachable (can stop and attack there),
	//   but neighbors beyond it are NOT expanded (leaving it would break ZoC).
	// - When _moveSim != null, treats _moveSim.fromTile as vacated and _moveSim.toTile as occupied.
	// Returns { Tiles = [ { tile, apSpent, inZoC } ], MaxDist = int }.
	function computeReachableTilesNoZoCBreak( _actor, _startTile, _maxMoveAP, _isRooted, _zocImmune, _moveSim = null )
	{
		local alliedFactions = _actor.getAlliedFactions();
		local startInZoC = this.isTileInHostileZoC(_actor, _startTile, alliedFactions, _zocImmune, _moveSim);
		local startEntry = { tile = _startTile, apSpent = 0, inZoC = startInZoC };
		local resultTiles = [startEntry];

		if (_isRooted || _maxMoveAP <= 0 || startInZoC)
			return { Tiles = resultTiles, MaxDist = 0 };

		local rawApCosts = _actor.getActionPointCostsRaw();
		local apCosts = _actor.getActionPointCosts();
		local levelApCost = ::Math.max(0, _actor.getLevelActionPointCost());
		local maxLevels = _actor.getMaxTraversibleLevels();

		local bestCost = {};
		bestCost[_startTile.ID] <- 0;
		local entryById = {};
		entryById[_startTile.ID] <- startEntry;
		local open = [startEntry];
		local closed = {};
		local maxDist = 0;

		while (open.len() > 0)
		{
			// Pick unvisited node with minimum apSpent
			local bestIdx = 0;
			local bestVal = open[0].apSpent;
			for (local i = 1; i < open.len(); ++i)
			{
				if (open[i].apSpent < bestVal)
				{
					bestVal = open[i].apSpent;
					bestIdx = i;
				}
			}
			local cur = open[bestIdx];
			open.remove(bestIdx);

			local curId = cur.tile.ID;
			if (curId in closed)
				continue;
			closed[curId] <- true;

			// Never expand out of a hostile ZoC tile (would break ZoC)
			if (cur.inZoC)
				continue;

			for (local d = 0; d < 6; ++d)
			{
				if (!cur.tile.hasNextTile(d))
					continue;
				local nt = cur.tile.getNextTile(d);
				if (nt == null)
					continue;

				local ntId = nt.ID;
				if (_moveSim != null)
				{
					if (ntId == _moveSim.toTile.ID)
						continue;
					if (ntId != _moveSim.fromTile.ID && !nt.IsEmpty)
						continue;
				}
				else if (!nt.IsEmpty)
				{
					continue;
				}

				if (ntId in closed)
					continue;

				local tType = nt.Type;
				if (tType < 0 || tType >= rawApCosts.len() || rawApCosts[tType] <= 0)
					continue;

				local lvlDiff = ::Math.abs(nt.Level - cur.tile.Level);
				if (lvlDiff > maxLevels)
					continue;

				local stepAP = ::Math.max(1, ::Math.round(apCosts[tType]).tointeger()) + (lvlDiff > 0 ? levelApCost * lvlDiff : 0);
				local newAP = cur.apSpent + stepAP;
				if (newAP > _maxMoveAP)
					continue;

				if (!(ntId in bestCost) || newAP < bestCost[ntId])
				{
					bestCost[ntId] <- newAP;
					if (ntId in entryById)
					{
						entryById[ntId].apSpent = newAP;
					}
					else
					{
						local ntInZoC = this.isTileInHostileZoC(_actor, nt, alliedFactions, _zocImmune, _moveSim);
						local ntEntry = { tile = nt, apSpent = newAP, inZoC = ntInZoC };
						entryById[ntId] <- ntEntry;
						resultTiles.push(ntEntry);
						local distFromStart = _startTile.getDistanceTo(nt);
						if (distFromStart > maxDist)
							maxDist = distFromStart;
					}
					open.push(entryById[ntId]);
				}
			}
		}

		return { Tiles = resultTiles, MaxDist = maxDist };
	}

	// Evaluates a read-only callback with _actor.getTile() temporarily returning _originTile,
	// restoring the actor's table bit-for-bit identically afterward.
	function withActorAtTile( _actor, _originTile, _fn )
	{
		if (_originTile == null || _actor.getTile().ID == _originTile.ID)
			return _fn();

		local hadOwn = _actor.rawin("getTile");
		local origGetTile = _actor.getTile;
		if (hadOwn)
			_actor.getTile = @() _originTile;
		else
			_actor.getTile <- @() _originTile;

		local ret = null;
		try
		{
			ret = _fn();
		}
		catch (err)
		{
			if (hadOwn)
				_actor.getTile = origGetTile;
			else if (_actor.rawin("getTile"))
				delete _actor.getTile;
			throw err;
		}

		if (hadOwn)
			_actor.getTile = origGetTile;
		else if (_actor.rawin("getTile"))
			delete _actor.getTile;
		return ret;
	}

	// Collects attack-capable hostile actors and their 1-turn ZoC-respecting reachable tiles
	// (optionally simulated under _moveSim where an allied actor moved to a destination tile).
	function collectEnemyThreatDescriptors( _allActors, _moveSim = null )
	{
		local enemies = [];

		foreach (a in _allActors)
		{
			if (a == null || !a.isAlive() || !a.isPlacedOnMap() || a.isHiddenToPlayer())
				continue;
			if (a.isAlliedWithPlayer())
				continue;

			local t = a.getTile();
			if (t == null)
				continue;
			if (a.getMoraleState() == ::Const.MoraleState.Fleeing)
				continue;

			local props = a.getCurrentProperties();
			if (props != null && ("IsStunned" in props) && props.IsStunned)
				continue;

			local sc = a.getSkills();
			if (sc == null || sc.hasSkill("effects.sleeping"))
				continue;

			local maxAP = a.getActionPointsMax();
			if (maxAP <= 0)
				maxAP = 9;

			local atkSkills = [];
			local minSkillAP = 999;

			foreach (sk in sc.queryActives())
			{
				if (sk == null || sk.isGarbage() || sk.isHidden() || !sk.isAttack())
					continue;

				local apCost = sk.getActionPointCost();
				local effApCost = apCost;
				local skId = sk.getID();
				local isRanged = sk.isRanged();

				// Account for ammo and unloaded crossbows/handgonnes
				if (isRanged)
				{
					local item = ("getItem" in sk) ? sk.getItem() : null;
					local needsReload = (item != null && ("isLoaded" in item) && !item.isLoaded());
					if (needsReload)
					{
						local reloadSk = sc.getSkillByID("actives.reload_bolt");
						if (reloadSk == null)
							reloadSk = sc.getSkillByID("actives.reload_handgonne");
						local ammo = ("getAmmo" in sk) ? sk.getAmmo() : 1;
						if (reloadSk == null || (ammo != null && ammo <= 0))
							continue;
						effApCost = apCost + reloadSk.getActionPointCost();
					}
					else if ("getAmmo" in sk)
					{
						local ammo = sk.getAmmo();
						if (ammo != null && ammo <= 0)
							continue;
					}
				}

				if (effApCost > maxAP)
					continue;
				if (effApCost < minSkillAP)
					minSkillAP = effApCost;

				// Crossbows (shoot_bolt) can fire point-blank while engaged in melee; bows, throwing, slings, handgonne cannot.
				local allowInZoC = !isRanged || (skId == "actives.shoot_bolt");
				local maxLvlDiff = ("m" in sk && "MaxLevelDifference" in sk.m) ? sk.m.MaxLevelDifference : 1;

				atkSkills.push({
					skill = sk,
					apCost = effApCost,
					isRanged = isRanged,
					allowInZoC = allowInZoC,
					minRange = sk.getMinRange(),
					maxRange = sk.getMaxRange(),
					maxLvlDiff = maxLvlDiff,
					needsVis = sk.isVisibleTileNeeded(),
					usesHC = sk.isUsingHitchance()
				});
			}

			if (atkSkills.len() == 0)
				continue;

			local isRooted = (props != null && ("IsRooted" in props) && props.IsRooted);
			local zocImmune = (props != null && ("IsImmuneToZoneOfControl" in props) && props.IsImmuneToZoneOfControl);
			local maxMoveAP = ::Math.max(0, maxAP - minSkillAP);
			local reach = this.computeReachableTilesNoZoCBreak(a, t, maxMoveAP, isRooted, zocImmune, _moveSim);
			local vision = (props != null && ("getVision" in props)) ? props.getVision() : 7;

			enemies.push({
				actor = a,
				tile = t,
				skills = atkSkills,
				maxAP = maxAP,
				vision = vision,
				reachable = reach.Tiles,
				maxReachDist = reach.MaxDist
			});
		}

		return enemies;
	}

	// Evaluates threat level for _ally standing at _allyTile against precomputed _enemies:
	// Returns { level = 0|1|2, sources = [enemyID, ...] } where:
	//   2 = Red '!'   : can be one-shot by an enemy that can reach & attack in one turn without breaking ZoC
	//   1 = Yellow '!' : can be two-shot by reachable enemy hit(s) in one turn without breaking ZoC
	//   0 = None      : safe from 1-shot and 2-shot lethal threats
	// Includes ranged attacks, excluding any ranged attack with < 10% chance to hit from all reachable tiles.
	function evaluateAllyThreatAtTile( _ally, _allyTile, _enemies, _isMovePreview = false )
	{
		if (_ally == null || _allyTile == null || _enemies.len() == 0)
			return { level = 0, sources = [] };

		local allyHp = _ally.getHitpoints().tofloat();
		if (allyHp <= 0.0)
			return { level = 0, sources = [] };

		local nl = _ally.getSkills() != null ? _ally.getSkills().getSkillByID("perk.nine_lives") : null;
		local hasNineLives = (nl != null && !nl.isSpent());

		local oneShotSources = [];
		local twoShotSoloSources = [];
		local top1Dmg = 0.0;
		local top1Id = 0;
		local top2Dmg = 0.0;
		local top2Id = 0;

		local self = this;
		local runEval = function()
		{
			foreach (en in _enemies)
			{
				local baseDist = en.tile.getDistanceTo(_allyTile);
				local bestHit1 = 0.0;
				local enOneShot = false;
				local enTwoShot = false;
				local enId = en.actor.getID();

				foreach (skInfo in en.skills)
				{
					local sk = skInfo.skill;
					local maxMoveForSkill = en.maxAP - skInfo.apCost;
					// Fast upper-bound distance prune (accounts for up to +4 downhill ranged elevation bonus)
					local boundRange = skInfo.maxRange + (skInfo.isRanged ? 4 : 0) + en.maxReachDist;
					if (baseDist > boundRange)
						continue;

					// Find the best reachable tile from which this enemy can execute this attack in one turn
					// without breaking ZoC (and with >= 10% hit chance for ranged attacks).
					local bestOrigin = null;
					local bestOriginScore = -999999;

					foreach (origin in en.reachable)
					{
						if (origin.apSpent > maxMoveForSkill)
							continue;
						if (origin.inZoC && !skInfo.allowInZoC)
							continue;

						local oTile = origin.tile;
						local d = oTile.getDistanceTo(_allyTile);
						local maxR = skInfo.maxRange + (skInfo.isRanged ? ::Math.max(0, oTile.Level - _allyTile.Level) : 0);
						if (d < skInfo.minRange || d > maxR)
							continue;
						if (::Math.abs(oTile.Level - _allyTile.Level) > skInfo.maxLvlDiff)
							continue;
						if (skInfo.needsVis && !oTile.hasLineOfSightTo(_allyTile, en.vision))
							continue;

						// During move preview, _allyTile is still empty in the real map, so onVerifyTarget
						// (which checks IsOccupiedByActor on the target tile) must be bypassed on empty tiles.
						if (!_isMovePreview && !sk.onVerifyTarget(oTile, _allyTile))
							continue;

						if (skInfo.isRanged && skInfo.usesHC)
						{
							local hc = 0;
							try
							{
								hc = self.withActorAtTile(en.actor, oTile, @() sk.getHitchance(_ally));
							}
							catch (err)
							{
								hc = 0;
							}
							if (hc < 10)
								continue;

							// Prefer closer distance (higher throwing damage / accuracy) and higher elevation
							local score = (oTile.Level - _allyTile.Level) * 20 - d * 10 + hc;
							if (score > bestOriginScore)
							{
								bestOriginScore = score;
								bestOrigin = oTile;
							}
						}
						else
						{
							// Melee or non-hitchance attack: prefer highest elevation, then fewest AP spent
							local score = (oTile.Level - _allyTile.Level) * 100 - origin.apSpent;
							if (score > bestOriginScore)
							{
								bestOriginScore = score;
								bestOrigin = oTile;
							}
						}
					}

					if (bestOrigin == null)
						continue;

					local info = null;
					try
					{
						info = self.withActorAtTile(en.actor, bestOrigin, @() ::QoLCollection.KillChance.calculate(en.actor, sk, _ally, true));
					}
					catch (err)
					{
						info = null;
					}
					if (info == null)
						continue;

					local hit1Max = (info.HeadChance > 0)
						? ::Math.max(info.BodyMaxHpDmg, info.HeadMaxHpDmg).tofloat()
						: info.BodyMaxHpDmg.tofloat();
					local twoHitMax = (info.HeadChance > 0)
						? ::Math.max(info.BodyTwoHitMaxHpDmg, info.HeadTwoHitMaxHpDmg).tofloat()
						: info.BodyTwoHitMaxHpDmg.tofloat();

					if (hit1Max > bestHit1)
						bestHit1 = hit1Max;

					if (!hasNineLives && (info.Total > 0 || hit1Max >= allyHp))
					{
						enOneShot = true;
						break;
					}

					if (hasNineLives && hit1Max >= allyHp)
					{
						// Hit 1 triggers Nine Lives; a 2nd hit kills
						enTwoShot = true;
					}
					else if (!hasNineLives && twoHitMax >= allyHp)
					{
						enTwoShot = true;
					}
				}

				if (enOneShot)
					oneShotSources.push(enId);
				else if (enTwoShot)
					twoShotSoloSources.push(enId);

				if (bestHit1 > top1Dmg)
				{
					top2Dmg = top1Dmg;
					top2Id = top1Id;
					top1Dmg = bestHit1;
					top1Id = enId;
				}
				else if (bestHit1 > top2Dmg)
				{
					top2Dmg = bestHit1;
					top2Id = enId;
				}
			}
		};

		if (_isMovePreview)
			this.withActorAtTile(_ally, _allyTile, runEval);
		else
			runEval();

		if (oneShotSources.len() > 0)
			return { level = 2, sources = oneShotSources };

		local comboTwoShot = false;
		if (top2Dmg > 0.0)
		{
			if (hasNineLives && top1Dmg >= allyHp)
				comboTwoShot = true;
			else if (!hasNineLives && (top1Dmg + top2Dmg) >= allyHp)
				comboTwoShot = true;
		}

		if (twoShotSoloSources.len() > 0 || comboTwoShot)
		{
			local seen = {};
			local srcs = [];
			foreach (sid in twoShotSoloSources)
			{
				if (!(sid in seen))
				{
					seen[sid] <- true;
					srcs.push(sid);
				}
			}
			if (comboTwoShot)
			{
				if (top1Id != 0 && !(top1Id in seen))
				{
					seen[top1Id] <- true;
					srcs.push(top1Id);
				}
				if (top2Id != 0 && !(top2Id in seen))
				{
					seen[top2Id] <- true;
					srcs.push(top2Id);
				}
			}
			return { level = 1, sources = srcs };
		}

		return { level = 0, sources = [] };
	}

	// Minimal-mode & baseline threat evaluation: returns map actorId -> { level, sources }.
	function computeMinimalThreats( _allActors )
	{
		local threats = {};
		local enemies = this.collectEnemyThreatDescriptors(_allActors, null);
		if (enemies.len() == 0)
			return threats;

		foreach (a in _allActors)
		{
			if (a == null || !a.isAlive() || !a.isPlacedOnMap() || a.isHiddenToPlayer() || !a.isAlliedWithPlayer())
				continue;
			local t = a.getTile();
			if (t == null)
				continue;
			local res = this.evaluateAllyThreatAtTile(a, t, enemies, false);
			if (res.level > 0)
				threats[a.getID()] <- res;
		}

		return threats;
	}

	// Returns { actor, tile, key } when the player is previewing a move in ComputePath state, else null.
	function getMovePreviewTarget()
	{
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return null;

		local state = ::Tactical.State;
		if (state.getCurrentActionState() != ::Const.Tactical.ActionState.ComputePath)
			return null;

		local nav = ::Tactical.getNavigator();
		if (nav == null || !nav.HasValidPath)
			return null;

		local active = ::Tactical.TurnSequenceBar.getActiveEntity();
		if (active == null || !active.isAlive() || !active.isPlacedOnMap() || !active.isPlayerControlled())
			return null;
		if (nav.isTravelling(active))
			return null;

		local destTile = state.m.LastTileSelected;
		if (destTile == null || !destTile.IsEmpty || destTile.ID == active.getTile().ID)
			return null;

		return {
			actor = active,
			tile = destTile,
			key = active.getID() + ":" + destTile.ID
		};
	}

	// Evaluates move-preview threat for _actor on _destTile AND optional collateral ZoC-release warnings
	// for any other allied bro whose threat level worsens if _actor vacates their current tile.
	function computeMovePreviewThreatPackage( _actor, _destTile, _allActors, _baseThreatMap, _checkCollateral )
	{
		local empty = { destThreat = { level = 0, sources = [] }, collateralMap = {} };
		if (_actor == null || _destTile == null)
			return empty;

		local fromTile = _actor.getTile();
		if (fromTile == null)
			return empty;

		local moveSim = {
			actor = _actor,
			fromTile = fromTile,
			toTile = _destTile,
			exertsZoC = _actor.hasZoneOfControl()
		};
		local simEnemies = this.collectEnemyThreatDescriptors(_allActors, moveSim);
		if (simEnemies.len() == 0)
			return empty;

		local destThreat = (::QoLCollection.getSetting("ShowMovePreviewThreat") == true)
			? this.evaluateAllyThreatAtTile(_actor, _destTile, simEnemies, true)
			: { level = 0, sources = [] };

		local collateralMap = {};
		if (_checkCollateral)
		{
			local movingId = _actor.getID();
			foreach (other in _allActors)
			{
				if (other == null || !other.isAlive() || !other.isPlacedOnMap() || other.isHiddenToPlayer() || !other.isAlliedWithPlayer())
					continue;
				local oid = other.getID();
				if (oid == movingId)
					continue;
				local ot = other.getTile();
				if (ot == null)
					continue;

				local simRes = this.evaluateAllyThreatAtTile(other, ot, simEnemies, false);
				local baseLvl = (oid in _baseThreatMap) ? _baseThreatMap[oid].level : 0;
				if (simRes.level > baseLvl)
				{
					collateralMap[oid] <- simRes;
				}
			}
		}

		return {
			destThreat = destThreat,
			collateralMap = collateralMap
		};
	}

	// Computes skills on _movePreview.actor that will be unaffordable (AP, Fatigue, or ranged ZoC)
	// after walking along the currently previewed path, and notifies JS to dim them in the skill bar.
	function syncMovePreviewSkillDimming( _movePreview )
	{
		if (this.__State == null)
			return;

		if (_movePreview == null || ::QoLCollection.getSetting("DimUnaffordableSkillsOnMove") != true)
		{
			if (this.__State.LastMoveSkillsSig != "")
			{
				this.__State.LastMoveSkillsSig = "";
				this.callJS("QoL_setMovePreviewSkills", { active = false, unaffordable = [] });
			}
			return;
		}

		local actor = _movePreview.actor;
		local destTile = _movePreview.tile;
		local nav = ::Tactical.getNavigator();
		if (nav == null || !nav.HasValidPath)
			return;

		local curAP = actor.getActionPoints();
		local curFatFree = ::Math.max(0, actor.getFatigueMax() - actor.getFatigue());
		local remAP = curAP;
		local remFatFree = curFatFree;

		try
		{
			local settings = nav.getLastSettings();
			if (settings != null)
			{
				local origZocCost = settings.ZoneOfControlCost;
				settings.ZoneOfControlCost = 0;
				local mc = nav.getCostForPath(actor, settings, curAP, curFatFree);
				settings.ZoneOfControlCost = origZocCost;
				if (mc != null)
				{
					if (mc.IsMissingActionPoints || mc.Tiles == 0)
						remAP = 0;
					else
						remAP = ::Math.max(0, curAP - mc.ActionPoints);

					if (mc.IsMissingFatigue || mc.Tiles == 0)
						remFatFree = 0;
					else
						remFatFree = ::Math.max(0, curFatFree - mc.Fatigue);
				}
			}
		}
		catch (err)
		{
		}

		local props = actor.getCurrentProperties();
		local zocImmune = (props != null && ("IsImmuneToZoneOfControl" in props) && props.IsImmuneToZoneOfControl);
		local destInZoC = this.isTileInHostileZoC(actor, destTile, actor.getAlliedFactions(), zocImmune, null);

		local unaffordable = [];
		local sc = actor.getSkills();
		if (sc != null)
		{
			foreach (sk in sc.queryActives())
			{
				if (sk == null || sk.isGarbage() || sk.isHidden())
					continue;
				local apNeed = sk.getActionPointCost();
				local fatNeed = sk.getFatigueCost();
				local rangedBlocked = sk.isRanged() && sk.getID() != "actives.shoot_bolt" && destInZoC;
				if (apNeed > remAP || fatNeed > remFatFree || rangedBlocked)
				{
					unaffordable.push(sk.getID());
				}
			}
		}

		local sig = _movePreview.key + "|" + remAP + "|" + remFatFree + "|" + (destInZoC ? "Z" : "") + "|" + unaffordable.len();
		foreach (sid in unaffordable)
			sig += "," + sid;

		if (sig != this.__State.LastMoveSkillsSig)
		{
			this.__State.LastMoveSkillsSig = sig;
			this.callJS("QoL_setMovePreviewSkills", {
				active = true,
				unaffordable = unaffordable
			});
		}
	}

	function getArcCapacity()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsArcCapacity");
		if (val == null)
			return 120;
		return ::Math.clamp(::Math.round(val.tofloat()), 60, 240);
	}

	function getBarLength()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsLength");
		if (val == null)
			return 68.0;
		return ::Math.maxf(40.0, ::Math.minf(110.0, val.tofloat()));
	}

	function getOffsetX()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsOffsetX");
		if (val == null)
			return 50.0;
		return ::Math.maxf(14.0, ::Math.minf(70.0, val.tofloat()));
	}

	function getOffsetY()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsOffsetY");
		if (val == null)
			return 28.0;
		return ::Math.maxf(-10.0, ::Math.minf(60.0, val.tofloat()));
	}

	function getCurvature()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsCurvature");
		if (val == null)
			return 0.15;
		return ::Math.maxf(0.0, ::Math.minf(1.5, val.tofloat()));
	}

	function getNineLivesIcon( _actor )
	{
		local skills = _actor.getSkills();
		if (skills == null)
			return "";

		local nl = skills.getSkillByID("perk.nine_lives");
		if (nl == null || nl.isGarbage())
			return "";

		local spent = false;
		if ("isSpent" in nl)
			spent = nl.isSpent();
		else if ("m" in nl && "IsSpent" in nl.m)
			spent = nl.m.IsSpent;

		if (spent)
			return "";

		local icon = nl.getIcon();
		if (icon == null || icon == "")
			icon = "ui/perks/perk_07.png";
		return icon;
	}

	function getMoraleFlagInfo( _actor )
	{
		local res = {
			brush = "",
			offX = 0.0,
			offY = 0.0,
			scale = 1.0
		};
		if (_actor == null || !_actor.hasSprite("morale"))
			return res;

		local sp = _actor.getSprite("morale");
		if (sp == null || !sp.Visible)
			return res;

		local brushName = "";
		if (sp.HasBrush)
		{
			try
			{
				local br = sp.getBrush();
				if (br != null && "Name" in br)
					brushName = br.Name;
			}
			catch (err)
			{
			}
		}

		if (brushName == "")
		{
			local mState = _actor.getMoraleState();
			if (mState == ::Const.MoraleState.Confident && ("ConfidentMoraleBrush" in _actor.m))
				brushName = _actor.m.ConfidentMoraleBrush;
			else if (mState >= 0 && mState < ::Const.MoraleStateBrush.len())
				brushName = ::Const.MoraleStateBrush[mState];
		}

		if (brushName == null || brushName == "")
			return res;

		res.brush = brushName;
		try
		{
			local off = _actor.getSpriteOffset("morale");
			if (off != null)
			{
				res.offX = off.X.tofloat();
				res.offY = off.Y.tofloat();
			}
		}
		catch (err)
		{
		}

		try
		{
			if (sp.Scale > 0.0)
				res.scale = sp.Scale.tofloat();
		}
		catch (err)
		{
		}

		return res;
	}

	function getTurnOrderSignature()
	{
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return "";
		local entities = ::Tactical.TurnSequenceBar.m.CurrentEntities;
		if (entities == null || entities.len() == 0)
			return "";
		local sig = "";
		for (local i = 0; i < entities.len(); ++i)
		{
			local e = entities[i];
			if (e != null && e.isAlive())
			{
				local w = e.isWaitActionSpent() || (e.getSkills() != null && e.getSkills().hasSkill("effects.hd_wait"));
				sig += e.getID() + (w ? "W," : ",");
			}
		}
		return sig;
	}

	// Returns:
	//   numMap:   entityID -> 1-based upcoming turn index (omits active unit at living slot 0, matching Turn Order Numbers mod)
	//   orderMap: entityID -> 0-based live position among ALL living entities remaining in CurrentEntities (includes active & waited units)
	//   total:    count of living entities remaining in CurrentEntities
	function buildTurnOrderInfo()
	{
		local numMap = {};
		local orderMap = {};
		local total = 0;
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return { numMap = numMap, orderMap = orderMap, total = 0 };

		local entities = ::Tactical.TurnSequenceBar.m.CurrentEntities;
		if (entities == null)
			return { numMap = numMap, orderMap = orderMap, total = 0 };

		for (local i = 0; i < entities.len(); ++i)
		{
			local e = entities[i];
			if (e != null && e.isAlive())
			{
				local eid = e.getID();
				orderMap[eid] <- total;
				if (total >= 1)
				{
					local idx = total > 99 ? 99 : total;
					numMap[eid] <- idx;
				}
				++total;
			}
		}
		return { numMap = numMap, orderMap = orderMap, total = total };
	}

	// Effects that already have a clear native on-model visual (sprite, weapon/shield stance,
	// empty offhand, map lighting, etc.) and should not duplicate into the outer effects column.
	__NativeVisualEffectIDs = {
		["effects.shieldwall"] = true,
		["effects.spearwall"] = true,
		["special.double_grip"] = true,
		["special.rf_naked"] = true,
		["special.night"] = true,
		["effects.stunned"] = true,
		["effects.dazed"] = true,
		["effects.disarmed"] = true,
		["effects.distracted"] = true,
		["effects.charmed"] = true,
		["effects.fake_charmed"] = true,
		["effects.chilled"] = true,
		["effects.horrified"] = true,
		["effects.sleeping"] = true,
		["effects.nightmare"] = true,
		["effects.net"] = true,
		["effects.web"] = true,
		["effects.rooted"] = true,
		["effects.kraken_ensnare"] = true,
		["effects.serpent_ensnare"] = true,
		["effects.hex_master"] = true,
		["effects.hex_slave"] = true,
		["effects.insect_swarm"] = true,
		["effects.possessed_undead"] = true,
		["effects.possessing_undead"] = true,
		["effects.reforming"] = true,
		["effects.whipped"] = true,
		["effects.withered"] = true,
		["effects.smoke"] = true,
		["effects.stealth"] = true,
		["effects.berserker_rage"] = true,
		["effects.swallowed_whole"] = true,
		["effects.rf_beckoned"] = true,
		["effects.rf_whimpering_veil"] = true,
		["effects.hd_burning_roots"] = true,
		["effects.hd_feral_rage"] = true,
		["effects.hd_wait"] = true,
		["effects.wait"] = true,
		["effects.rf_wait"] = true
	},

	// Maps effects visualized by our StatusVisuals overlay to their corresponding MSU setting toggle.
	// When that visual indicator is active, omit its redundant icon from the outer effects column.
	__QoLStatusVisualSettingByID = {
		["effects.staggered"] = "StatusVis_Staggered",
		["effects.overwhelmed"] = "StatusVis_Overwhelmed",
		["effects.goblin_poison"] = "StatusVis_Poison",
		["effects.spider_poison"] = "StatusVis_Poison",
		["effects.shellshocked"] = "StatusVis_Shellshocked",
		["effects.debilitated"] = "StatusVis_Debilitated",
		["effects.taunted"] = "StatusVis_Taunt",
		["effects.taunt"] = "StatusVis_Taunt",
		["effects.riposte"] = "StatusVis_Riposte",
		["effects.return_favor"] = "StatusVis_Riposte",
		["effects.hd_rebuke"] = "StatusVis_Riposte",
		["effects.indomitable"] = "StatusVis_Indomitable",
		["effects.adrenaline"] = "StatusVis_Adrenaline",
		["effects.killing_frenzy"] = "StatusVis_KillingFrenzy",
		["effects.dodge"] = "StatusVis_Dodge",
		["effects.rf_hooked_shield"] = "StatusVis_HookedShield",
		["effects.rf_dismantled"] = "StatusVis_ArmorDamage",
		["effects.rf_dented_armor"] = "StatusVis_ArmorDamage",
		["effects.rf_frostbound"] = "StatusVis_Cold",
		["effects.rf_grave_chill"] = "StatusVis_Cold",
		["effects.hd_grave_chill"] = "StatusVis_Cold",
		["effects.rf_rattled"] = "StatusVis_FatigueDebuffs",
		["effects.rf_worn_down"] = "StatusVis_FatigueDebuffs",
		["effects.rf_deep_impact"] = "StatusVis_FatigueDebuffs",
		["effects.rf_bone_platings"] = "StatusVis_BonePlating",
		["effects.rf_take_aim"] = "StatusVis_TakingAim",
		["effects.hd_disrupted_flow"] = "StatusVis_DisruptedFlow",
		["effects.hd_warded"] = "StatusVis_WardCurse",
		["effects.hd_cursed"] = "StatusVis_WardCurse"
	},

	function shouldOmitEffectIcon( _sid, _sidLow, _eff, _actor, _statusVisOn )
	{
		if (_sid in this.__NativeVisualEffectIDs || _sidLow in this.__NativeVisualEffectIDs)
			return true;

		// Exclude any waiting status effect (represented by double yellow turn-order dots instead)
		if (_sidLow == "effects.waiting" || _sidLow.find("wait_effect") != null)
			return true;

		// Exclude effects that currently have an active QoL on-character visual indicator
		if (_statusVisOn && (_sidLow in this.__QoLStatusVisualSettingByID))
		{
			local settingKey = this.__QoLStatusVisualSettingByID[_sidLow];
			if (::QoLCollection.getSetting(settingKey) != false)
			{
				// Dodge visual is only rendered while Dodge is actively granting defense (Init > 0)
				if (_sidLow == "effects.dodge")
				{
					if ((! ("IsHidingIconMini" in _eff.m) || !_eff.m.IsHidingIconMini) && _actor.getInitiative() > 0)
						return true;
				}
				else
				{
					return true;
				}
			}
		}

		return false;
	}

	// Collects injuries + bleeding (inner column) and active combat status effects (outer column) separately.
	// Skips Nine Lives when it is already shown at the base of the health bar so it is never drawn twice.
	function collectActorColumns( _actor, _includeInjuries, _includeEffects, _nineLivesIcon = "" )
	{
		local injuries = [];
		local effects = [];
		local injurySeen = {};
		local effectSeen = {};
		local skills = _actor.getSkills();
		if (skills == null)
			return { injuries = injuries, effects = effects };

		// 1. Injuries & bleeding (tracked even if hidden so we never duplicate them into effects)
		local injFilter = ::Const.SkillType.TemporaryInjury | ::Const.SkillType.SemiInjury;
		local injList = skills.query(injFilter, false, true);
		foreach (sk in injList)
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

			if (icon in injurySeen)
				continue;
			injurySeen[icon] <- true;
			if (_includeInjuries)
				injuries.push(icon);
		}

		local bleedIds = {};
		local bleed = skills.getSkillByID("effects.bleeding");
		if (bleed != null && !bleed.isGarbage() && !bleed.isHidden())
		{
			bleedIds["effects.bleeding"] <- true;
			local bIcon = bleed.getIcon();
			if (bIcon == null || bIcon == "")
				bIcon = bleed.getIconColored();
			if (bIcon == null || bIcon == "")
				bIcon = "skills/status_effect_01.png";
			if (!(bIcon in injurySeen))
			{
				injurySeen[bIcon] <- true;
				if (_includeInjuries)
					injuries.push(bIcon);
			}
		}

		// 2. Active status effects (excluding injuries, bleeding, backgrounds, traits, perks,
		//    Nine Lives if shown on bar, morale state, waiting, and effects that already have on-model visuals)
		local statusVisOn = (::QoLCollection.getSetting("EnableStatusVisuals") != false);
		local statusList = skills.query(::Const.SkillType.StatusEffect, false, true);
		foreach (eff in statusList)
		{
			if (eff == null || eff.isGarbage() || eff.isHidden())
				continue;
			if (eff.isType(::Const.SkillType.Background) || eff.isType(::Const.SkillType.Trait) || eff.isType(::Const.SkillType.Perk))
				continue;
			if (eff.isType(::Const.SkillType.TemporaryInjury) || eff.isType(::Const.SkillType.SemiInjury) || eff.isType(::Const.SkillType.PermanentInjury))
				continue;

			local sid = eff.getID();
			if (sid != null)
			{
				local sidLow = sid.tolower();
				if (sid.find("effects.") == 0 && sidLow.find("bleed") != null)
				{
					if (!(sid in bleedIds))
					{
						local bIcon = eff.getIcon();
						if (bIcon == null || bIcon == "")
							bIcon = eff.getIconColored();
						if (bIcon == null || bIcon == "")
							bIcon = "skills/status_effect_01.png";
						if (!(bIcon in injurySeen))
						{
							injurySeen[bIcon] <- true;
							if (_includeInjuries)
								injuries.push(bIcon);
						}
					}
					continue;
				}
				if (_nineLivesIcon != "" && sidLow.find("nine_lives") != null)
					continue;
				// Never show morale state (Confident / Wavering / Breaking / Fleeing) in the status effects column
				if (sid == "special.morale.check" || sidLow == "special.hd_dummy_morale" || sidLow.find("morale_check") != null || sidLow.find("morale_state") != null)
					continue;
				// Skip effects that already have a visual indicator on the model (or Waiting -> double yellow dot)
				if (this.shouldOmitEffectIcon(sid, sidLow, eff, _actor, statusVisOn))
					continue;
			}

			if (!_includeEffects)
				continue;

			local icon = eff.getIcon();
			if (icon == null || icon == "")
				icon = eff.getIconColored();
			if (icon == null || icon == "")
				continue;

			if (_nineLivesIcon != "" && icon == _nineLivesIcon)
				continue;
			if (icon in effectSeen || icon in injurySeen)
				continue;
			effectSeen[icon] <- true;
			effects.push(icon);
		}

		return { injuries = injuries, effects = effects };
	}

	// ---- World-Space Curved Bar Geometry & Sprite Renderer ----

	function splitCapacity( _value, _capacity )
	{
		local cap = ::Math.max(10, _capacity);
		local v = ::Math.max(0, ::Math.round(_value));
		if (v <= 0)
			return { layers = 0, barVal = 0, cap = cap };
		local layers = ::Math.floor((v - 1) / cap).tointeger();
		local barVal = v - layers * cap;
		return { layers = layers, barVal = barVal, cap = cap };
	}

	function buildWorldCurveSpec( _isLeft, _offsetX, _offsetY, _barLength, _curvature )
	{
		local halfH = _barLength * 0.5;
		local apexX = _isLeft ? -_offsetX : _offsetX;
		local bulge = ::Math.maxf(0.0, _curvature) * 11.52;

		if (bulge < 0.24)
		{
			return {
				isLeft = _isLeft,
				straight = true,
				apexX = apexX,
				halfH = halfH,
				cy = _offsetY
			};
		}

		local baseR = (halfH * halfH + bulge * bulge) / (2.0 * bulge);
		local halfAngle = this.fastAsin(::Math.minf(0.999, halfH / baseR));
		local cx = _isLeft ? (apexX + baseR) : (apexX - baseR);

		return {
			isLeft = _isLeft,
			straight = false,
			apexX = apexX,
			halfH = halfH,
			baseR = baseR,
			halfAngle = halfAngle,
			cx = cx,
			cy = _offsetY
		};
	}

	// Returns { x, y, rotDeg } in actor world-offset space (+X right, +Y up, rotDeg CCW)
	function worldCurvePoint( _spec, _radialShift, _frac )
	{
		if (_spec.straight)
		{
			local dir = _spec.isLeft ? -1.0 : 1.0;
			return {
				x = _spec.apexX + dir * _radialShift,
				y = _spec.cy - _spec.halfH + _frac * (_spec.halfH * 2.0),
				rotDeg = 0.0
			};
		}

		local r = ::Math.maxf(6.0, _spec.baseR + _radialShift);
		local half = _spec.halfAngle;
		local span = half * 2.0;
		local pi = 3.14159265;
		local rad2deg = 57.2957795;

		local angle, rotDeg;
		if (_spec.isLeft)
		{
			angle = (pi + half) - _frac * span;
			rotDeg = (angle - pi) * rad2deg;
		}
		else
		{
			angle = -half + _frac * span;
			rotDeg = angle * rad2deg;
		}

		return {
			x = _spec.cx + r * this.fastCos(angle),
			y = _spec.cy + r * this.fastSin(angle),
			rotDeg = rotDeg
		};
	}

	function makeRgbColor( _r, _g, _b )
	{
		local r = ::Math.clamp(::Math.round(_r), 0, 255);
		local g = ::Math.clamp(::Math.round(_g), 0, 255);
		local b = ::Math.clamp(::Math.round(_b), 0, 255);
		return ::createColor(format("#%02x%02x%02x", r, g, b));
	}

	// Renders one curved arc section (Health, Head Armor, or Body Armor) onto the actor's native
	// world-space sprites so bars draw behind weapons, shields, morale flags, and front occluders.
	function renderWorldArcSection( _actor, _actorRef, _spec, _slotStart, _maxSegs, _opts, _blinkOut )
	{
		local value = ::Math.max(0, ::Math.round(_opts.value));
		local hadBefore = (_opts.hadBefore == true);
		local active = (value > 0 || hadBefore);

		if (!active)
		{
			for (local i = 0; i < _maxSegs; ++i)
			{
				local bName = "qb" + (_slotStart + i);
				local fName = "qb" + (this.WorldSegTotal + _slotStart + i);
				if (_actor.hasSprite(bName)) _actor.getSprite(bName).Visible = false;
				if (_actor.hasSprite(fName)) _actor.getSprite(fName).Visible = false;
			}
			return;
		}

		local fStart = _opts.fracStart;
		local fEnd = _opts.fracEnd;
		local fSpan = fEnd - fStart;
		local arcLen = (_spec.halfH * 2.0) * fSpan;
		local segCount = ::Math.clamp(::Math.round(arcLen / this.BarWidthWorld).tointeger(), 3, _maxSegs);
		local segStep = arcLen / segCount.tofloat();
		local fillScale = (segStep + 0.20) / 16.0;
		local borderScale = (segStep + 2.10) / 16.0;

		local split = this.splitCapacity(value, _opts.capacity);
		local hasFill = (value > 0);
		local hasBacking = (split.layers > 0);
		local fillFrac = hasFill ? ::Math.maxf(0.035, split.barVal.tofloat() / split.cap.tofloat()) : 0.0;
		local filledSegs = hasFill ? ::Math.clamp(::Math.round(fillFrac * segCount).tointeger(), 1, segCount) : 0;

		// Damage preview segment bounds
		local hasDmg = hasFill && (_opts.isLethal == true || _opts.dmgAbs > 0.05);
		local dmgTopMin = segCount + 1;
		local dmgTopMax = -1;
		local dmgSpillMin = segCount + 1;
		local dmgSpillMax = -1;

		if (hasDmg)
		{
			local afterVal = (_opts.isLethal == true) ? 0 : ::Math.max(0, ::Math.round(value - _opts.dmgAbs));
			local afterSplit = this.splitCapacity(afterVal, split.cap);
			local breaksLayer = (afterVal <= 0 || afterSplit.layers < split.layers);

			if (afterVal <= 0 && hasBacking)
			{
				dmgTopMin = 0;
				dmgTopMax = segCount - 1;
			}
			else if (breaksLayer)
			{
				dmgTopMin = 0;
				dmgTopMax = filledSegs - 1;
				if (hasBacking && filledSegs < segCount)
				{
					local spillStart = (split.layers - afterSplit.layers >= 2)
						? filledSegs
						: ::Math.max(filledSegs, ::Math.floor((afterSplit.barVal.tofloat() / split.cap.tofloat()) * segCount).tointeger());
					if (spillStart < segCount)
					{
						dmgSpillMin = spillStart;
						dmgSpillMax = segCount - 1;
					}
				}
			}
			else
			{
				local afterSegs = ::Math.floor((afterSplit.barVal.tofloat() / split.cap.tofloat()) * segCount).tointeger();
				if (afterSegs < filledSegs)
				{
					dmgTopMin = afterSegs;
					dmgTopMax = filledSegs - 1;
				}
			}
		}

		local opacity = _opts.opacity;
		local borderAlpha = ::Math.clamp(::Math.round(opacity * 225.0), 10, 255);
		local fillAlpha = ::Math.clamp(::Math.round(opacity * 255.0), 12, 255);
		local emptyAlpha = ::Math.clamp(::Math.round(opacity * 120.0), 8, 255);
		local spillAlpha = ::Math.clamp(::Math.round(opacity * 195.0), 12, 255);
		local borderColor = this.makeRgbColor(0, 0, 0);

		for (local i = 0; i < _maxSegs; ++i)
		{
			local bName = "qb" + (_slotStart + i);
			local fName = "qb" + (this.WorldSegTotal + _slotStart + i);
			if (!_actor.hasSprite(bName) || !_actor.hasSprite(fName))
				continue;

			local bSp = _actor.getSprite(bName);
			local fSp = _actor.getSprite(fName);

			if (i >= segCount)
			{
				bSp.Visible = false;
				fSp.Visible = false;
				continue;
			}

			local segFrac = fStart + fSpan * ((i.tofloat() + 0.5) / segCount.tofloat());
			local pt = this.worldCurvePoint(_spec, _opts.radialShift, segFrac);
			local offset = ::createVec(pt.x, pt.y);

			if (!bSp.HasBrush) bSp.setBrush("white_square");
			bSp.Visible = true;
			bSp.Scale = borderScale;
			bSp.Rotation = pt.rotDeg;
			bSp.Color = borderColor;
			bSp.Alpha = borderAlpha;
			_actor.setSpriteOffset(bName, offset);

			if (!fSp.HasBrush) fSp.setBrush("white_square");
			fSp.Visible = true;
			fSp.Scale = fillScale;
			fSp.Rotation = pt.rotDeg;
			_actor.setSpriteOffset(fName, offset);

			local isTopFill = (i < filledSegs);
			local isDmgTop = (i >= dmgTopMin && i <= dmgTopMax);
			local isDmgSpill = (i >= dmgSpillMin && i <= dmgSpillMax);

			local baseCol;
			local baseAlpha;
			if (isTopFill)
			{
				baseCol = hasBacking ? _opts.topRgb : _opts.fillRgb;
				baseAlpha = fillAlpha;
			}
			else if (hasBacking)
			{
				baseCol = _opts.backingRgb;
				baseAlpha = fillAlpha;
			}
			else
			{
				baseCol = [18, 14, 12];
				baseAlpha = emptyAlpha;
			}

			if (isDmgTop || isDmgSpill)
			{
				if (_opts.blinkDmg)
				{
					fSp.Color = this.makeRgbColor(baseCol[0], baseCol[1], baseCol[2]);
					fSp.Alpha = isDmgSpill ? spillAlpha : fillAlpha;
					_blinkOut.push({
						actor = _actorRef,
						spriteName = fName,
						baseR = baseCol[0],
						baseG = baseCol[1],
						baseB = baseCol[2],
						dmgR = _opts.dmgRgb[0],
						dmgG = _opts.dmgRgb[1],
						dmgB = _opts.dmgRgb[2],
						maxBlend = isDmgSpill ? 0.72 : 0.92
					});
				}
				else
				{
					fSp.Color = this.makeRgbColor(_opts.dmgRgb[0], _opts.dmgRgb[1], _opts.dmgRgb[2]);
					fSp.Alpha = isDmgSpill ? spillAlpha : fillAlpha;
				}
			}
			else
			{
				fSp.Color = this.makeRgbColor(baseCol[0], baseCol[1], baseCol[2]);
				fSp.Alpha = baseAlpha;
			}
		}
	}

	function renderActorWorldBars( _actor, _actorRef, _params, _blinkOut )
	{
		if (!_actor.hasSprite("qb0"))
			this.initActorWorldSprites(_actor);
		if (!_actor.hasSprite("qb0"))
			return false;

		local isLeft = _params.facingRight;
		local spec = this.buildWorldCurveSpec(isLeft, _params.offsetX, _params.offsetY, _params.barLength, _params.curvature);

		// Health (inner arc, slots 0..17)
		this.renderWorldArcSection(_actor, _actorRef, spec, 0, this.WorldHpMaxSegs, {
			value = _params.hp,
			hadBefore = true,
			capacity = _params.capacity,
			radialShift = 0.0,
			fracStart = 0.0,
			fracEnd = 1.0,
			fillRgb = [230, 45, 38],
			topRgb = [255, 82, 56],
			backingRgb = [127, 20, 17],
			dmgRgb = [255, 216, 43],
			blinkDmg = false,
			dmgAbs = _params.hpDmgAbs,
			isLethal = _params.hpLethal,
			opacity = _params.opacity
		}, _blinkOut);

		// Head Armor (outer arc top half, slots 18..26)
		this.renderWorldArcSection(_actor, _actorRef, spec, this.WorldHpMaxSegs, this.WorldArmorMaxSegs, {
			value = _params.headArmor,
			hadBefore = _params.hadHeadArmor,
			capacity = _params.capacity,
			radialShift = this.ArmorShiftWorld,
			fracStart = 0.56,
			fracEnd = 1.0,
			fillRgb = [220, 227, 236],
			topRgb = [242, 246, 252],
			backingRgb = [108, 118, 132],
			dmgRgb = [255, 255, 255],
			blinkDmg = true,
			dmgAbs = _params.headDmgAbs,
			isLethal = false,
			opacity = _params.opacity
		}, _blinkOut);

		// Body Armor (outer arc bottom half, slots 27..35)
		this.renderWorldArcSection(_actor, _actorRef, spec, this.WorldHpMaxSegs + this.WorldArmorMaxSegs, this.WorldArmorMaxSegs, {
			value = _params.bodyArmor,
			hadBefore = _params.hadBodyArmor,
			capacity = _params.capacity,
			radialShift = this.ArmorShiftWorld,
			fracStart = 0.0,
			fracEnd = 0.44,
			fillRgb = [154, 165, 179],
			topRgb = [188, 199, 214],
			backingRgb = [72, 81, 93],
			dmgRgb = [255, 255, 255],
			blinkDmg = true,
			dmgAbs = _params.bodyDmgAbs,
			isLethal = false,
			opacity = _params.opacity
		}, _blinkOut);

		return true;
	}

	function updateWorldBlink( _now )
	{
		if (this.__State == null || this.__State.WorldBlinkSprites.len() == 0)
			return;

		// 1.5s smooth blink cycle matching CSS qol-mb-dmg-blink
		local phase = (_now - ::Math.floor(_now / 1.5) * 1.5) / 1.5;
		local wave = 0.5 - 0.5 * this.fastCos(phase * 6.28318531);

		foreach (item in this.__State.WorldBlinkSprites)
		{
			if (item.actor == null || item.actor.isNull())
				continue;
			local a = item.actor.get();
			if (a == null || !a.isAlive() || !a.hasSprite(item.spriteName))
				continue;
			local sp = a.getSprite(item.spriteName);
			if (sp == null || !sp.Visible)
				continue;

			local t = 0.15 + (item.maxBlend - 0.15) * wave;
			local r = item.baseR + (item.dmgR - item.baseR) * t;
			local g = item.baseG + (item.dmgG - item.baseG) * t;
			local b = item.baseB + (item.dmgB - item.baseB) * t;
			sp.Color = this.makeRgbColor(r, g, b);
		}
	}

	// Computes terrain height-level occlusion fraction [0.0 .. 1.0]:
	//   1.0 = fully occluded (above active camera height slice, or behind a 2+ level cliff directly south)
	//   0.35..0.78 = bottom portion of the bar UI clipped behind a taller southern ridge
	function computeTerrainOcclusion( _tile, _camLevel, _facingRight )
	{
		if (_tile == null)
			return 0.0;

		// Above current camera elevation slice: hide bar UI behind sliced terrain
		if (_tile.Level > _camLevel)
			return 1.0;

		local occ = 0.0;
		local sTile = _tile.hasNextTile(::Const.Direction.S) ? _tile.getNextTile(::Const.Direction.S) : null;
		if (sTile != null && sTile.Level <= _camLevel && sTile.Level > _tile.Level)
		{
			local delta = sTile.Level - _tile.Level;
			if (delta >= 2)
				return 1.0;
			occ = ::Math.maxf(occ, 0.45);
		}

		// Side-south tile directly in front of the curved bars (SW for left-side bars, SE for right-side bars)
		local sideDir = _facingRight ? ::Const.Direction.SW : ::Const.Direction.SE;
		local sideTile = _tile.hasNextTile(sideDir) ? _tile.getNextTile(sideDir) : null;
		if (sideTile != null && sideTile.Level <= _camLevel && sideTile.Level > _tile.Level)
		{
			local sDelta = sideTile.Level - _tile.Level;
			occ = ::Math.maxf(occ, sDelta >= 2 ? 0.78 : 0.35);
		}

		// Two tiles south: a 2+ level taller cliff rises visually in front
		if (sTile != null && sTile.hasNextTile(::Const.Direction.S))
		{
			local ssTile = sTile.getNextTile(::Const.Direction.S);
			if (ssTile != null && ssTile.Level <= _camLevel && ssTile.Level >= _tile.Level + 2)
			{
				local ssDelta = ssTile.Level - _tile.Level;
				occ = ::Math.maxf(occ, ssDelta >= 3 ? 1.0 : 0.40);
			}
		}

		return occ;
	}

	function getTileFoliageStrength( _t, _allowTrees )
	{
		if (_t == null)
			return 0.0;

		local strength = 0.0;
		if (_t.IsHidingEntity)
			strength = 0.55;

		if (!_t.IsEmpty && !_t.IsOccupiedByActor)
		{
			local obj = _t.getEntity();
			if (obj != null)
			{
				local isTree = obj.hasSprite("top") || obj.hasSprite("middle");
				if (isTree)
				{
					if (_allowTrees)
						strength = ::Math.maxf(strength, obj.hasSprite("top") ? 1.0 : 0.85);
				}
				else if (("isBlockingSight" in obj) && obj.isBlockingSight())
				{
					strength = ::Math.maxf(strength, 0.75);
				}
			}
		}

		return strength;
	}

	// Computes foliage & map-object occlusion strength [0.0 .. 1.0] (respects Hide Trees toggle)
	function computeFoliageOcclusion( _tile, _facingRight, _hideTrees )
	{
		if (_tile == null)
			return 0.0;

		local allowTrees = !_hideTrees;
		local occ = 0.0;

		// Standing inside hiding brush / tall reeds
		if (_tile.IsHidingEntity)
			occ = 0.45;

		// Directly south tile
		local sTile = _tile.hasNextTile(::Const.Direction.S) ? _tile.getNextTile(::Const.Direction.S) : null;
		if (sTile != null && sTile.Level >= _tile.Level)
		{
			occ = ::Math.maxf(occ, this.getTileFoliageStrength(sTile, allowTrees));
		}

		// Side-south tile on the bar side (SW for left bars, SE for right bars)
		local sideDir = _facingRight ? ::Const.Direction.SW : ::Const.Direction.SE;
		local sideTile = _tile.hasNextTile(sideDir) ? _tile.getNextTile(sideDir) : null;
		if (sideTile != null && sideTile.Level >= _tile.Level)
		{
			occ = ::Math.maxf(occ, this.getTileFoliageStrength(sideTile, allowTrees) * 0.90);
		}

		// Tall tree canopy 2 hexes south extends up over this tile
		if (allowTrees && sTile != null && sTile.hasNextTile(::Const.Direction.S))
		{
			local ssTile = sTile.getNextTile(::Const.Direction.S);
			if (ssTile != null && !ssTile.IsEmpty && !ssTile.IsOccupiedByActor && ssTile.Level >= _tile.Level)
			{
				local obj = ssTile.getEntity();
				if (obj != null && obj.hasSprite("top"))
					occ = ::Math.maxf(occ, 0.85);
			}
		}

		return occ;
	}

	function onFrame()
	{
		if (this.__State == null)
			this.reset();

		this.syncHudLayout(false);

		if (!this.isBattleUIVisible())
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

			if (!this.canDisplay())
			{
				this.clear();
				return;
			}

			local minimalMode = this.isMinimalMode();
			local iconsOpacity = this.getIconsOpacity();
			local arcCapacity = this.getArcCapacity();
			local barLength = this.getBarLength();
			local offsetX = this.getOffsetX();
			local offsetY = this.getOffsetY();
			local curvature = this.getCurvature();
			local chunked = ::QoLCollection.getSetting("MoraleBarsChunked") != false;
			local occludeTerrain = !minimalMode && ::QoLCollection.getSetting("MoraleBarsOccludeByTerrain") == true;
			local occludeFoliage = !minimalMode && ::QoLCollection.getSetting("MoraleBarsOccludeByFoliage") == true;
			local drawInWorld = !minimalMode && ::QoLCollection.getSetting("MoraleBarsDrawBehindSprites") == true;
			local showInjuries = !minimalMode && ::QoLCollection.getSetting("MoraleBarsShowInjuriesColumn") != false;
			local showEffects = !minimalMode && ::QoLCollection.getSetting("MoraleBarsShowEffectsColumn") != false;
			local showTurnOrder = this.isTurnOrderPersistentOn() || this.__TurnOrderHovered;
			local showBarNotch = !minimalMode && ::QoLCollection.getSetting("TurnOrderShowBarDot") != false;
			local turnFontScale = this.getTurnOrderScale();
			local turnOffX = this.getTurnOrderOffsetX();
			local turnOffRelative = ::QoLCollection.getSetting("MoraleBarsTurnOrderOffsetRelative") == true;
			local turnOffY = this.getTurnOrderOffsetY();
			local hideTrees = ::Settings.getTempGameplaySettings().HideTrees == true;

			if ((occludeTerrain && camera.Level != s.LastCamLevel) || (occludeFoliage && hideTrees != s.LastHideTrees))
			{
				s.LastCamLevel = camera.Level;
				s.LastHideTrees = hideTrees;
				s.IsDirty = true;
				s.LastComputeTime = -1.0;
			}
			else
			{
				s.LastCamLevel = camera.Level;
				s.LastHideTrees = hideTrees;
			}

			// Detect live changes to TurnSequenceBar.m.CurrentEntities (Wait, Wait Round, Adrenaline, Stagger, Summons, etc.)
			if (showTurnOrder || showBarNotch)
			{
				local toSig = this.getTurnOrderSignature();
				if (toSig != s.LastTurnOrderSig)
				{
					s.LastTurnOrderSig = toSig;
					s.IsDirty = true;
					s.LastComputeTime = -1.0;
				}
			}

			// Detect live changes to movement destination preview (ComputePath state)
			local movePreview = this.getMovePreviewTarget();
			local movePreviewKey = movePreview != null ? movePreview.key : "";
			local movePreviewChanged = (movePreviewKey != s.LastMovePreviewKey);
			if (movePreviewChanged)
			{
				s.LastMovePreviewKey = movePreviewKey;
				if (movePreview == null)
					s.LastMoveBlinkKey = "";
				s.IsDirty = true;
				s.LastComputeTime = -1.0;
			}

			// Dim unaffordable skills in the skill bar during move preview
			this.syncMovePreviewSkillDimming(movePreview);

			local blinkThreatEnemies = ::QoLCollection.getSetting("HighlightThreateningEnemies") == true;

			if (s.IsDirty && (now - s.LastComputeTime >= this.__RecomputeInterval || s.LastContentKey == null))
			{
				s.IsDirty = false;
				s.LastComputeTime = now;

				local allInstances = ::Tactical.Entities.getAllInstancesAsArray();
				local checkMoveThreat = (movePreview != null && ::QoLCollection.getSetting("ShowMovePreviewThreat") == true);
				local checkCollateral = (movePreview != null && ::QoLCollection.getSetting("ShowCollateralMoveThreat") == true);
				local needBaseThreats = minimalMode || checkMoveThreat || checkCollateral;
				local threatMap = needBaseThreats ? this.computeMinimalThreats(allInstances) : {};

				local movePkg = (movePreview != null && (checkMoveThreat || checkCollateral))
					? this.computeMovePreviewThreatPackage(movePreview.actor, movePreview.tile, allInstances, threatMap, checkCollateral)
					: { destThreat = { level = 0, sources = [] }, collateralMap = {} };
				local collateralMap = movePkg.collateralMap;

				// Only show the move-preview '!' if the moving bro's danger level is actually changing
				local movingBaseLvl = (movePreview != null && (movePreview.actor.getID() in threatMap))
					? threatMap[movePreview.actor.getID()].level
					: 0;
				local moveDestChanged = (movePreview != null && movePkg.destThreat.level != movingBaseLvl);
				local showMoveDestExclam = (moveDestChanged && movePkg.destThreat.level >= 1);

				// Blink threatening enemies ONCE in yellow (2-shot) or red (1-shot) when clicking to prime the move
				if (movePreview != null && blinkThreatEnemies && movePreviewKey != s.LastMoveBlinkKey)
				{
					s.LastMoveBlinkKey = movePreviewKey;
					local blinkMap = {};
					if (showMoveDestExclam)
					{
						foreach (eid in movePkg.destThreat.sources)
						{
							if (!(eid in blinkMap) || movePkg.destThreat.level > blinkMap[eid])
								blinkMap[eid] <- movePkg.destThreat.level;
						}
					}
					foreach (oid, cRes in collateralMap)
					{
						foreach (eid in cRes.sources)
						{
							if (!(eid in blinkMap) || cRes.level > blinkMap[eid])
								blinkMap[eid] <- cRes.level;
						}
					}
					if (blinkMap.len() > 0 && ("ActionList" in ::QoLCollection))
					{
						local redStyle = {
							color = ::createColor("#ff2a24"),
							highlight = ::createColor("#ff8a80"),
							factor = 0.72,
							saturation = 1.0
						};
						local yellowStyle = {
							color = ::createColor("#ffd836"),
							highlight = ::createColor("#fff299"),
							factor = 0.65,
							saturation = 1.0
						};
						foreach (eid, lvl in blinkMap)
						{
							local enActor = ::Tactical.getEntityByID(eid);
							if (enActor != null)
								::QoLCollection.ActionList.pulseBlinkActor(enActor, lvl >= 2 ? redStyle : yellowStyle);
						}
					}
				}
				local turnInfo = (showTurnOrder || showBarNotch) ? this.buildTurnOrderInfo() : { numMap = {}, orderMap = {}, total = 0 };
				local turnMap = turnInfo.numMap;
				local orderMap = turnInfo.orderMap;
				local notchTotal = turnInfo.total;
				local nav = ::Tactical.getNavigator();
				local entries = [];
				local actors = [];
				local nextWorldActors = {};
				local nextBlinkSprites = [];
				local contentKey = format(
					"%i|%.2f|%.2f|%i|%.1f|%.1f|%.1f|%.2f|%i|%i|%i|%i|%i|%i|%i|%i|%.2f|%.1f|%i|%.1f|%i|%i",
					minimalMode ? 1 : 0, opacity, iconsOpacity, arcCapacity, barLength, offsetX, offsetY, curvature,
					chunked ? 1 : 0, occludeTerrain ? 1 : 0, occludeFoliage ? 1 : 0,
					drawInWorld ? 1 : 0, showInjuries ? 1 : 0, showEffects ? 1 : 0,
					showTurnOrder ? 1 : 0, showBarNotch ? 1 : 0, turnFontScale, turnOffX, turnOffRelative ? 1 : 0, turnOffY,
					camera.Level, hideTrees ? 1 : 0
				);
				local posKey = format("%f,%f,%f,%i,%f,%.2f,%.1f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale, turnFontScale, offsetY);

				foreach (actor in allInstances)
				{
					if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
						continue;

					local tile = actor.getTile();
					if (tile == null)
						continue;

					local isTravelling = nav.isTravelling(actor);
					local id = actor.getID();
					local hp = ::Math.max(0, ::Math.round(actor.getHitpoints()));

					local headArmor = ::Math.max(0, ::Math.round(actor.getArmor(::Const.BodyPart.Head)));
					local bodyArmor = ::Math.max(0, ::Math.round(actor.getArmor(::Const.BodyPart.Body)));
					local headArmorMax = ::Math.max(0, ::Math.round(actor.getArmorMax(::Const.BodyPart.Head)));
					local bodyArmorMax = ::Math.max(0, ::Math.round(actor.getArmorMax(::Const.BodyPart.Body)));

					if (headArmor > 0 || headArmorMax > 0)
						s.HadHeadArmor[id] <- true;
					if (bodyArmor > 0 || bodyArmorMax > 0)
						s.HadBodyArmor[id] <- true;

					local hadHeadArmor = (id in s.HadHeadArmor);
					local hadBodyArmor = (id in s.HadBodyArmor);

					local nineLivesIcon = minimalMode ? "" : this.getNineLivesIcon(actor);
					local moraleFlag = minimalMode ? { brush = "", offX = 0.0, offY = 0.0, scale = 1.0 } : this.getMoraleFlagInfo(actor);
					local cols = minimalMode ? { injuries = [], effects = [] } : this.collectActorColumns(actor, showInjuries, showEffects, nineLivesIcon);
					local threatLevel = (minimalMode && (id in threatMap)) ? threatMap[id].level : 0;
					local collateralThreat = (id in collateralMap) ? collateralMap[id].level : 0;

					local rawTurnIdx = (id in turnMap) ? turnMap[id] : 0;
					local turnOrder = showTurnOrder ? rawTurnIdx : 0;
					if (minimalMode && threatLevel == 0 && collateralThreat == 0 && turnOrder <= 0)
					{
						this.hideActorWorldSprites(actor);
						continue;
					}
					local isWaited = !actor.isTurnDone() && (actor.isWaitActionSpent() || (actor.getSkills() != null && actor.getSkills().hasSkill("effects.hd_wait")));
					local turnNotchFrac = -1.0;
					if (showBarNotch && (id in orderMap))
					{
						local posIdx = orderMap[id];
						if (notchTotal <= 1)
							turnNotchFrac = 0.94;
						else
							turnNotchFrac = 0.94 - (posIdx.tofloat() / (notchTotal - 1).tofloat()) * 0.84;
					}
					local isAllied = actor.isAlliedWithPlayer();

					local headDmgAbs = 0.0;
					local bodyDmgAbs = 0.0;
					local hpDmgAbs = 0.0;
					local hpLethal = false;
					if (id in s.DamagePreviews)
					{
						local p = s.DamagePreviews[id];
						headDmgAbs = p.headDmgAbs;
						bodyDmgAbs = p.bodyDmgAbs;
						hpDmgAbs = p.hpDmgAbs;
						hpLethal = p.hpLethal;
					}

					local facingRight = isAllied;
					local terrainOcc = occludeTerrain ? this.computeTerrainOcclusion(tile, camera.Level, facingRight) : 0.0;
					local foliageOcc = occludeFoliage ? this.computeFoliageOcclusion(tile, facingRight, hideTrees) : 0.0;
					local fullyOccluded = (terrainOcc >= 0.99 || foliageOcc >= 0.95);
					local effOpacity = foliageOcc > 0.0 ? (opacity * (1.0 - foliageOcc * 0.80)) : opacity;
					local effIconsOpacity = foliageOcc > 0.0 ? (iconsOpacity * (1.0 - foliageOcc * 0.80)) : iconsOpacity;

					local worldPos = tile.Pos;
					if (isTravelling)
					{
						local actorPos = actor.getPos();
						if (actorPos != null)
							worldPos = actorPos;
					}

					local actorRef = (actor instanceof ::WeakTableRef) ? actor : ::WeakTableRef(actor);
					local renderedInWorld = false;
					if (drawInWorld && !fullyOccluded)
					{
						renderedInWorld = this.renderActorWorldBars(actor, actorRef, {
							facingRight = facingRight,
							hp = hp,
							capacity = arcCapacity,
							barLength = barLength,
							offsetX = offsetX,
							offsetY = offsetY,
							curvature = curvature,
							headArmor = headArmor,
							bodyArmor = bodyArmor,
							hadHeadArmor = hadHeadArmor,
							hadBodyArmor = hadBodyArmor,
							headDmgAbs = headDmgAbs,
							bodyDmgAbs = bodyDmgAbs,
							hpDmgAbs = hpDmgAbs,
							hpLethal = hpLethal,
							opacity = effOpacity
						}, nextBlinkSprites);
						if (renderedInWorld)
							nextWorldActors[id] <- actorRef;
					}
					else
					{
						this.hideActorWorldSprites(actor);
					}

					local hDmgInt = ::Math.round(headDmgAbs * 10.0);
					local bDmgInt = ::Math.round(bodyDmgAbs * 10.0);
					local hpDmgInt = ::Math.round(hpDmgAbs * 10.0);
					local zIndex = this.computeTileZIndex(tile);

					actors.push({
						actor = actorRef,
						id = id,
						turnOrder = turnOrder,
						lastTileID = tile.ID,
						lastFacing = facingRight,
						lastWx = worldPos.X,
						lastWy = worldPos.Y,
						lastLevel = tile.Level,
						lastZIndex = zIndex
					});

					entries.push({
						id = id,
						wx = worldPos.X,
						wy = worldPos.Y,
						tileLevel = tile.Level,
						zIndex = zIndex,
						camX = camPos.X,
						camY = camPos.Y,
						zoom = camera.Zoom,
						camLevel = camera.Level,
						uiScale = uiScale,
						offsetY = offsetY,
						turnFontScale = turnFontScale,
						turnOffX = turnOffRelative ? (facingRight ? turnOffX : -turnOffX) : turnOffX,
						turnOffY = turnOffY,
						minimalMode = minimalMode,
						threatLevel = threatLevel,
						collateralThreat = collateralThreat,
						facingRight = facingRight,
						isAllied = isAllied,
						drawSvgBars = !renderedInWorld,
						chunked = chunked,
						terrainOcclude = terrainOcc,
						foliageOcclude = foliageOcc,
						hp = hp,
						capacity = arcCapacity,
						barLength = barLength,
						offsetX = offsetX,
						curvature = curvature,
						headArmor = headArmor,
						bodyArmor = bodyArmor,
						hadHeadArmor = hadHeadArmor,
						hadBodyArmor = hadBodyArmor,
						headDmgAbs = headDmgAbs,
						bodyDmgAbs = bodyDmgAbs,
						hpDmgAbs = hpDmgAbs,
						hpLethal = hpLethal,
						nineLivesIcon = nineLivesIcon,
						moraleBrush = moraleFlag.brush,
						moraleOffX = moraleFlag.offX,
						moraleOffY = moraleFlag.offY,
						moraleScale = moraleFlag.scale,
						injuryIcons = cols.injuries,
						effectIcons = cols.effects,
						turnOrder = turnOrder,
						turnNotchFrac = turnNotchFrac,
						waited = isWaited,
						opacity = effOpacity,
						iconsOpacity = effIconsOpacity
					});

					contentKey += "|" + id + ":" + (facingRight ? "R" : "L") + (minimalMode ? ("M" + threatLevel) : (renderedInWorld ? "W" : "S"))
						+ ":CT" + collateralThreat
						+ ":Z" + zIndex
						+ ":O" + ::Math.round(terrainOcc * 100.0) + "," + ::Math.round(foliageOcc * 100.0)
						+ ":" + hp + ":" + headArmor + (hadHeadArmor ? "H" : "") + ":" + bodyArmor + (hadBodyArmor ? "B" : "")
						+ ":" + hDmgInt + ":" + bDmgInt + ":" + hpDmgInt + ":" + (hpLethal ? "K" : "")
						+ ":" + nineLivesIcon
						+ ":M" + moraleFlag.brush + "," + ::Math.round(moraleFlag.offX) + "," + ::Math.round(moraleFlag.offY) + "," + ::Math.round(moraleFlag.scale * 100.0)
						+ ":" + turnOrder + (isWaited ? "*" : "") + ":N" + ::Math.round(turnNotchFrac * 100.0)
						+ ":I" + cols.injuries.len();
					foreach (ic in cols.injuries)
						contentKey += "," + ic;
					contentKey += ":E" + cols.effects.len();
					foreach (ec in cols.effects)
						contentKey += "," + ec;

					if (isTravelling)
						posKey += "|" + id + ":T" + ::Math.round(worldPos.X) + "," + ::Math.round(worldPos.Y);
					else
						posKey += "|" + id + ":" + tile.ID + ":" + (facingRight ? "R" : "L");
				}

				// Append move-preview destination tile threat '!' only when the bro's danger level actually changes
				if (showMoveDestExclam)
				{
					local moveThreat = movePkg.destThreat.level;
					local mpTile = movePreview.tile;
					local mpZ = this.computeTileZIndex(mpTile) + 6;
					entries.push({
						id = -999999,
						wx = mpTile.Pos.X,
						wy = mpTile.Pos.Y,
						tileLevel = mpTile.Level,
						zIndex = mpZ,
						camX = camPos.X,
						camY = camPos.Y,
						zoom = camera.Zoom,
						camLevel = camera.Level,
						uiScale = uiScale,
						offsetY = offsetY,
						turnFontScale = turnFontScale,
						turnOffX = 0.0,
						turnOffY = 0.0,
						minimalMode = true,
						isMovePreview = true,
						threatLevel = moveThreat,
						collateralThreat = 0,
						facingRight = true,
						isAllied = true,
						drawSvgBars = false,
						chunked = false,
						terrainOcclude = 0.0,
						foliageOcclude = 0.0,
						hp = 0,
						capacity = arcCapacity,
						barLength = barLength,
						offsetX = 0.0,
						curvature = 0.0,
						headArmor = 0,
						bodyArmor = 0,
						hadHeadArmor = false,
						hadBodyArmor = false,
						headDmgAbs = 0.0,
						bodyDmgAbs = 0.0,
						hpDmgAbs = 0.0,
						hpLethal = false,
						nineLivesIcon = "",
						moraleBrush = "",
						moraleOffX = 0.0,
						moraleOffY = 0.0,
						moraleScale = 1.0,
						injuryIcons = [],
						effectIcons = [],
						turnOrder = 0,
						turnNotchFrac = -1.0,
						waited = false,
						opacity = opacity,
						iconsOpacity = iconsOpacity
					});
					contentKey += "|MP:" + movePreviewKey + ":" + moveThreat + ":" + mpTile.Level;
				}

				// Hide world bar sprites on any previously rendered actor no longer visible/alive
				foreach (oldId, oldRef in s.WorldRenderedActors)
				{
					if (!(oldId in nextWorldActors) && oldRef != null && !oldRef.isNull())
						this.hideActorWorldSprites(oldRef.get());
				}
				s.WorldRenderedActors = nextWorldActors;
				s.WorldBlinkSprites = nextBlinkSprites;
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
					if (!s.LoggedInit)
					{
						s.LoggedInit = true;
						::logInfo(format("QoLCollection MoraleBars active: actors=%i, drawInWorld=%s, arcCapacity=%i, length=%.0f, opacity=%.2f", entries.len(), drawInWorld ? "true" : "false", arcCapacity, barLength, opacity));
					}
					this.callJS("QoL_setMoraleBars", entries);
					this.updateWorldBlink(now);
					return;
				}

				if (posKey != s.LastPositionKey)
				{
					s.LastPositionKey = posKey;
					this.callJS("QoL_updateMoraleBarCamera", {
						camX = camPos.X,
						camY = camPos.Y,
						zoom = camera.Zoom,
						level = camera.Level,
						uiScale = uiScale,
						offsetY = offsetY,
						turnFontScale = turnFontScale,
						moved = null
					});
				}
				this.updateWorldBlink(now);
				return;
			}

			// Lightweight camera pan/zoom position update + world-space armor blink between full recomputes
			this.updateWorldBlink(now);
			this.syncPositionsNow();
		}
		catch (err)
		{
			::logError("QoLCollection MoraleBars error: " + err);
		}
	}

	// Collect camera/actor position delta without issuing its own IPC call so
	// ::QoLCollection.syncOverlayCameraNow() can batch MoraleBars + StatusVisuals into 1 call.
	function collectCameraSyncDelta( _camera, _camPos, _uiScale, _nav )
	{
		if (this.__State == null)
			return null;
		local s = this.__State;
		if (!s.HasEntries)
			return null;
		if (!this.isBattleUIVisible())
			return null;

		try
		{
			local offsetY = this.getOffsetY();
			local turnFontScale = this.getTurnOrderScale();

			local posKey = format("%f,%f,%f,%i,%f,%.2f,%.1f", _camPos.X, _camPos.Y, _camera.Zoom, _camera.Level, _uiScale, turnFontScale, offsetY);
			local moved = null;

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

				local isTravelling = _nav.isTravelling(a);
				local facingRight = a.isAlliedWithPlayer();
				local worldPos = tile.Pos;
				if (isTravelling)
				{
					local actorPos = a.getPos();
					if (actorPos != null)
						worldPos = actorPos;
				}

				local zIndex = this.computeTileZIndex(tile);
				if (isTravelling || tile.ID != item.lastTileID || facingRight != item.lastFacing || worldPos.X != item.lastWx || worldPos.Y != item.lastWy || tile.Level != item.lastLevel || zIndex != item.lastZIndex)
				{
					if (tile.ID != item.lastTileID)
						s.IsDirty = true;
					item.lastTileID = tile.ID;
					item.lastFacing = facingRight;
					item.lastWx = worldPos.X;
					item.lastWy = worldPos.Y;
					item.lastLevel = tile.Level;
					item.lastZIndex = zIndex;
					if (moved == null)
						moved = [];
					moved.push({
						id = item.id,
						wx = worldPos.X,
						wy = worldPos.Y,
						tileLevel = tile.Level,
						zIndex = zIndex,
						facingRight = facingRight
					});
				}

				if (isTravelling)
					posKey += "|" + item.id + ":T" + ::Math.round(worldPos.X) + "," + ::Math.round(worldPos.Y);
				else
					posKey += "|" + item.id + ":" + tile.ID + ":" + (facingRight ? "R" : "L");
			}

			if (posKey != s.LastPositionKey)
			{
				s.LastPositionKey = posKey;
				return {
					offsetY = offsetY,
					turnFontScale = turnFontScale,
					moved = moved
				};
			}
		}
		catch (err)
		{
			::logError("QoLCollection MoraleBars sync error: " + err);
		}
		return null;
	}

	// Ultra-lightweight camera/position sync called immediately after camera drag, zoom,
	// scrolling (onUpdate), and pre-render (onRender) so overlay elements stay locked to characters.
	function syncPositionsNow()
	{
		if (this.__State == null || !this.__State.HasEntries || !this.isBattleUIVisible())
			return;
		local camera = ::Tactical.getCamera();
		local camPos = camera.getPos();
		local uiScale = ::Settings.getVideoMode().UIScale;
		local delta = this.collectCameraSyncDelta(camera, camPos, uiScale, ::Tactical.getNavigator());
		if (delta != null)
		{
			this.callJS("QoL_updateMoraleBarCamera", {
				camX = camPos.X,
				camY = camPos.Y,
				zoom = camera.Zoom,
				level = camera.Level,
				uiScale = uiScale,
				offsetY = delta.offsetY,
				turnFontScale = delta.turnFontScale,
				moved = delta.moved
			});
		}
	}
};

::QoLCollection.MoraleBars.initSpriteTable();
::QoLCollection.MoraleBars.reset();
