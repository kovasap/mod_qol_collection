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
	__LastHudLayoutKey = null,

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

	function appendWorldSpriteIgnores( _path )
	{
		if (_path == null || typeof _path != "string")
			return _path;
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
			LoggedInit = false
		};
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
		}
	}

	function setTurnOrderHoverPreview( _hovered )
	{
		local next = (_hovered == true);
		if (this.__TurnOrderHovered == next)
			return;
		this.__TurnOrderHovered = next;
		this.markDirty(true);
		this.onFrame();
	}

	function isTurnOrderPersistentOn()
	{
		if (this.__TurnOrderForcedOn != null)
			return this.__TurnOrderForcedOn;
		return ::QoLCollection.getSetting("ShowTurnOrderAboveMoraleBars") == true;
	}

	function toggleTurnOrderNumbers()
	{
		local next = !this.isTurnOrderPersistentOn();
		this.__TurnOrderForcedOn = next;

		if (::QoLCollection.Mod != null && "ModSettings" in ::QoLCollection.Mod && ::QoLCollection.Mod.ModSettings != null)
		{
			try
			{
				local setting = ::QoLCollection.Mod.ModSettings.getSetting("ShowTurnOrderAboveMoraleBars");
				if (setting != null)
					setting.set(next);
			}
			catch (err)
			{
			}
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
		local turnToggleOn = this.isTurnOrderPersistentOn();
		local activeInitiative = 0;
		if (("TurnSequenceBar" in ::Tactical) && ::Tactical.TurnSequenceBar != null)
		{
			local activeEntity = ::Tactical.TurnSequenceBar.getActiveEntity();
			if (activeEntity != null && activeEntity.isAlive() && !activeEntity.isDying() && ("getInitiative" in activeEntity))
			{
				activeInitiative = ::Math.round(activeEntity.getInitiative()).tointeger();
			}
		}

		local key = format("%i|%i|%i", hideTurnBar ? 1 : 0, turnToggleOn ? 1 : 0, activeInitiative);
		if (!_force && key == this.__LastHudLayoutKey)
			return;
		this.__LastHudLayoutKey = key;

		this.callJS("QoL_setHudLayout", {
			hideTurnBar = hideTurnBar,
			turnOrderToggled = turnToggleOn,
			activeInitiative = activeInitiative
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
		if (::QoLCollection.getSetting("EnableMoraleBarsOverlay") != true)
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
				sig += e.getID() + (e.isWaitActionSpent() ? "W," : ",");
		}
		return sig;
	}

	// Returns:
	//   numMap:   entityID -> 1-based upcoming turn index (omits active unit at slot 0, matching Turn Order Numbers mod)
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
				if (i >= 1)
				{
					local idx = i > 99 ? 99 : i;
					numMap[eid] <- idx;
				}
				++total;
			}
		}
		return { numMap = numMap, orderMap = orderMap, total = total };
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

		// 2. Active status effects (excluding injuries, bleeding, backgrounds, traits, perks, and Nine Lives if shown on bar)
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

			local iconsOpacity = this.getIconsOpacity();
			local arcCapacity = this.getArcCapacity();
			local barLength = this.getBarLength();
			local offsetX = this.getOffsetX();
			local offsetY = this.getOffsetY();
			local curvature = this.getCurvature();
			local chunked = ::QoLCollection.getSetting("MoraleBarsChunked") != false;
			local occludeTerrain = ::QoLCollection.getSetting("MoraleBarsOccludeByTerrain") == true;
			local occludeFoliage = ::QoLCollection.getSetting("MoraleBarsOccludeByFoliage") == true;
			local drawInWorld = ::QoLCollection.getSetting("MoraleBarsDrawBehindSprites") == true;
			local showInjuries = ::QoLCollection.getSetting("MoraleBarsShowInjuriesColumn") != false;
			local showEffects = ::QoLCollection.getSetting("MoraleBarsShowEffectsColumn") != false;
			local showTurnOrder = this.isTurnOrderPersistentOn() || this.__TurnOrderHovered;
			local showBarNotch = ::QoLCollection.getSetting("TurnOrderShowBarDot") != false;
			local turnFontScale = this.getTurnOrderScale();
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

			if (s.IsDirty && (now - s.LastComputeTime >= this.__RecomputeInterval || s.LastContentKey == null))
			{
				s.IsDirty = false;
				s.LastComputeTime = now;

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
					"%.2f|%.2f|%i|%.1f|%.1f|%.1f|%.2f|%i|%i|%i|%i|%i|%i|%i|%i|%.2f|%i|%i",
					opacity, iconsOpacity, arcCapacity, barLength, offsetX, offsetY, curvature,
					chunked ? 1 : 0, occludeTerrain ? 1 : 0, occludeFoliage ? 1 : 0,
					drawInWorld ? 1 : 0, showInjuries ? 1 : 0, showEffects ? 1 : 0,
					showTurnOrder ? 1 : 0, showBarNotch ? 1 : 0, turnFontScale,
					camera.Level, hideTrees ? 1 : 0
				);
				local posKey = format("%f,%f,%f,%i,%f,%.2f,%.1f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale, turnFontScale, offsetY);

				foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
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

					local nineLivesIcon = this.getNineLivesIcon(actor);
					local cols = this.collectActorColumns(actor, showInjuries, showEffects, nineLivesIcon);

					local rawTurnIdx = (id in turnMap) ? turnMap[id] : 0;
					local turnOrder = showTurnOrder ? rawTurnIdx : 0;
					local waited = showTurnOrder && turnOrder > 0 && actor.isWaitActionSpent() && !actor.isTurnDone();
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

					actors.push({
						actor = actorRef,
						id = id,
						turnOrder = turnOrder,
						lastTileID = tile.ID,
						lastFacing = facingRight,
						lastWx = worldPos.X,
						lastWy = worldPos.Y,
						lastLevel = tile.Level
					});

					entries.push({
						id = id,
						wx = worldPos.X,
						wy = worldPos.Y,
						tileLevel = tile.Level,
						camX = camPos.X,
						camY = camPos.Y,
						zoom = camera.Zoom,
						camLevel = camera.Level,
						uiScale = uiScale,
						offsetY = offsetY,
						turnFontScale = turnFontScale,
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
						injuryIcons = cols.injuries,
						effectIcons = cols.effects,
						turnOrder = turnOrder,
						turnNotchFrac = turnNotchFrac,
						waited = waited,
						opacity = effOpacity,
						iconsOpacity = effIconsOpacity
					});

					contentKey += "|" + id + ":" + (facingRight ? "R" : "L") + (renderedInWorld ? "W" : "S")
						+ ":O" + ::Math.round(terrainOcc * 100.0) + "," + ::Math.round(foliageOcc * 100.0)
						+ ":" + hp + ":" + headArmor + (hadHeadArmor ? "H" : "") + ":" + bodyArmor + (hadBodyArmor ? "B" : "")
						+ ":" + hDmgInt + ":" + bDmgInt + ":" + hpDmgInt + ":" + (hpLethal ? "K" : "")
						+ ":" + nineLivesIcon
						+ ":" + turnOrder + (waited ? "*" : "") + ":N" + ::Math.round(turnNotchFrac * 100.0)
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

	// Ultra-lightweight camera/position sync called immediately after camera drag, zoom,
	// scrolling (onUpdate), and pre-render (onRender) so overlay elements stay locked to characters.
	function syncPositionsNow()
	{
		if (this.__State == null)
			return;
		local s = this.__State;
		if (!s.HasEntries)
			return;
		if (!this.isBattleUIVisible())
			return;

		try
		{
			local camera = ::Tactical.getCamera();
			local camPos = camera.getPos();
			local uiScale = ::Settings.getVideoMode().UIScale;
			local offsetY = this.getOffsetY();
			local turnFontScale = this.getTurnOrderScale();
			local nav = ::Tactical.getNavigator();

			local posKey = format("%f,%f,%f,%i,%f,%.2f,%.1f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale, turnFontScale, offsetY);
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

				local isTravelling = nav.isTravelling(a);
				local facingRight = a.isAlliedWithPlayer();
				local worldPos = tile.Pos;
				if (isTravelling)
				{
					local actorPos = a.getPos();
					if (actorPos != null)
						worldPos = actorPos;
				}

				if (isTravelling || tile.ID != item.lastTileID || facingRight != item.lastFacing || worldPos.X != item.lastWx || worldPos.Y != item.lastWy || tile.Level != item.lastLevel)
				{
					if (tile.ID != item.lastTileID)
						s.IsDirty = true;
					item.lastTileID = tile.ID;
					item.lastFacing = facingRight;
					item.lastWx = worldPos.X;
					item.lastWy = worldPos.Y;
					item.lastLevel = tile.Level;
					if (moved == null)
						moved = [];
					moved.push({
						id = item.id,
						wx = worldPos.X,
						wy = worldPos.Y,
						tileLevel = tile.Level,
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
				this.callJS("QoL_updateMoraleBarCamera", {
					camX = camPos.X,
					camY = camPos.Y,
					zoom = camera.Zoom,
					level = camera.Level,
					uiScale = uiScale,
					offsetY = offsetY,
					turnFontScale = turnFontScale,
					moved = moved
				});
			}
		}
		catch (err)
		{
			::logError("QoLCollection MoraleBars sync error: " + err);
		}
	}
};

::QoLCollection.MoraleBars.initSpriteTable();
::QoLCollection.MoraleBars.reset();
