// Curved health & armor arcs on the back side of every visible living character:
//   - Inner arc: Health bar, with an active Nine Lives icon at its base (until triggered) and
//     temporary injury/bleeding icons stacked on the inside between the arc and the character.
//   - Outer arc (just outside the health bar): Head Armor (top half), small gap, Body Armor
//     (bottom half).
//   - Fixed-capacity layered tracking (default 120 per full arc, configurable): values above 120
//     render a deeper-colored backing bar underneath the brighter active top bar; only the final
//     <= 120 bar reveals the dark empty track behind it.
//   - Active damage-reduction abilities or passives (e.g. Indomitable, One with the Shield,
//     Nimble, Battle Forged, Poise, Bone Platings, etc.) add a yellow glowing outline to the
//     affected bar(s).
::QoLCollection.MoraleBars <- {
	__RecomputeInterval = 0.10,
	__State = null,

	// World-unit geometry centered on the character torso at Zoom = 1
	ArcBoxWorld = 96.0,			// Square SVG viewBox size in world units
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
		this.__State.IsDirty = true;
		this.__State.LastComputeTime = -1.0;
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
		{
			if (this.__State != null && !this.__State.LoggedInit && ::Tactical.isActive())
			{
				this.__State.LoggedInit = true;
				::logInfo("QoLCollection MoraleBars disabled via EnableMoraleBarsOverlay setting.");
			}
			return false;
		}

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

	function getOpacity()
	{
		local val = ::QoLCollection.getSetting("MoraleBarsOpacity");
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
			return 6.0;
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

	function detectDamageReduction( _actor )
	{
		local res = {
			head = false,
			body = false,
			hp = false
		};

		local props = _actor.getCurrentProperties();
		if (props != null)
		{
			if (props.DamageReceivedTotalMult < 0.99)
			{
				res.head = true;
				res.body = true;
				res.hp = true;
			}
			if (props.DamageReceivedArmorMult < 0.99)
			{
				res.head = true;
				res.body = true;
			}
			if (props.DamageReceivedRegularMult < 0.99 || props.DamageReceivedDirectMult < 0.99)
			{
				res.hp = true;
			}
		}

		local skills = _actor.getSkills();
		if (skills == null)
			return res;

		// Full damage reduction actives / effects
		local fullEffectIDs = [
			"effects.indomitable",
			"effects.rf_bone_platings",
			"effects.bone_platings",
			"effects.rf_whimpering_veil",
			"effects.berserker_rage",
			"effects.orc_berserker_potion",
			"effects.rachegeist_potion",
			"effects.possessed_undead",
			"effects.rf_legatus_command"
		];
		foreach (eid in fullEffectIDs)
		{
			local eff = skills.getSkillByID(eid);
			if (eff != null && !eff.isGarbage() && !eff.isHidden())
			{
				res.head = true;
				res.body = true;
				res.hp = true;
				break;
			}
		}

		// Conditional full DR perks (Hardened / Reforged)
		if (!res.head || !res.body || !res.hp)
		{
			local zweikampf = skills.getSkillByID("perk.hd_zweikampf");
			if (zweikampf != null && !zweikampf.isGarbage() && !zweikampf.isHidden())
			{
				res.head = true;
				res.body = true;
				res.hp = true;
			}

			local anchor = skills.getSkillByID("perk.hd_anchor");
			if (anchor != null && !anchor.isGarbage() && !anchor.isHidden())
			{
				res.head = true;
				res.body = true;
				res.hp = true;
			}

			local feralRage = skills.getSkillByID("perk.rf_feral_rage");
			if (feralRage != null && !feralRage.isGarbage() && "m" in feralRage && "RageStacks" in feralRage.m && feralRage.m.RageStacks > 0)
			{
				res.head = true;
				res.body = true;
				res.hp = true;
			}
		}

		// Armor DR perks (Battle Forged)
		if (!res.head || !res.body)
		{
			local bf = skills.getSkillByID("perk.battle_forged");
			if (bf != null && !bf.isGarbage() && !bf.isHidden())
			{
				res.head = true;
				res.body = true;
			}
		}

		// Nimble (Vanilla: HP DR; Reforged: HP and/or Armor DR)
		local nimble = skills.getSkillByID("perk.nimble");
		if (nimble != null && !nimble.isGarbage() && !nimble.isHidden())
		{
			if ("getHitpointsDamage" in nimble)
			{
				if (nimble.getHitpointsDamage() < 0.995)
					res.hp = true;
				if ("getArmorDamage" in nimble && nimble.getArmorDamage() < 0.995)
				{
					res.head = true;
					res.body = true;
				}
			}
			else
			{
				res.hp = true;
			}
		}

		// Reforged Poise (HP and/or Armor DR)
		local poise = skills.getSkillByID("perk.rf_poise");
		if (poise != null && !poise.isGarbage() && !poise.isHidden())
		{
			if ("getHitpointsDamage" in poise && poise.getHitpointsDamage() < 0.995)
				res.hp = true;
			if ("getArmorDamage" in poise && poise.getArmorDamage() < 0.995)
			{
				res.head = true;
				res.body = true;
			}
		}

		// Health DR passives (Hardened One with the Shield, Brace for Impact; Reforged Man of Steel, Soul Link)
		if (!res.hp)
		{
			local owts = skills.getSkillByID("perk.hd_one_with_the_shield");
			if (owts != null && !owts.isGarbage())
			{
				local active = ("isEnabled" in owts) ? owts.isEnabled() : !owts.isHidden();
				if (active)
					res.hp = true;
			}
		}

		if (!res.hp)
		{
			local brace = skills.getSkillByID("perk.hd_brace_for_impact");
			if (brace != null && !brace.isGarbage() && !brace.isHidden())
				res.hp = true;
		}

		if (!res.hp)
		{
			local mos = skills.getSkillByID("perk.rf_man_of_steel");
			if (mos != null && !mos.isGarbage() && !mos.isHidden())
				res.hp = true;
		}

		if (!res.hp)
		{
			local soulLink = skills.getSkillByID("perk.rf_soul_link");
			if (soulLink != null && !soulLink.isGarbage() && ("hasLink" in soulLink) && soulLink.hasLink())
				res.hp = true;
		}

		// Body armor upgrades that reduce HP damage (e.g. Additional Fur Padding)
		if (!res.hp)
		{
			local items = _actor.getItems();
			if (items != null)
			{
				local bodyItem = items.getItemAtSlot(::Const.ItemSlot.Body);
				if (bodyItem != null && ("getUpgrade" in bodyItem))
				{
					local upg = bodyItem.getUpgrade();
					if (upg != null && ("getID" in upg))
					{
						local uid = upg.getID();
						if (uid != null && uid.tolower().find("fur_padding") != null)
							res.hp = true;
					}
				}
			}
		}

		return res;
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

	function collectSideIcons( _actor )
	{
		local icons = [];
		local seen = {};
		local skills = _actor.getSkills();
		if (skills == null)
			return icons;

		// 1. Active combat injuries (temporary & semi injuries)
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

		// 2. Active bleeding effect(s)
		local bleed = skills.getSkillByID("effects.bleeding");
		if (bleed != null && !bleed.isGarbage() && !bleed.isHidden())
		{
			local bIcon = bleed.getIcon();
			if (bIcon == null || bIcon == "")
				bIcon = bleed.getIconColored();
			if (bIcon == null || bIcon == "")
				bIcon = "skills/status_effect_01.png";
			if (!(bIcon in seen))
			{
				seen[bIcon] <- true;
				icons.push(bIcon);
			}
		}
		else
		{
			local effects = skills.query(::Const.SkillType.StatusEffect, false, true);
			foreach (eff in effects)
			{
				if (eff == null || eff.isGarbage() || eff.isHidden())
					continue;
				local sid = eff.getID();
				if (sid != null && sid.find("effects.") == 0 && sid.tolower().find("bleed") != null)
				{
					local bIcon = eff.getIcon();
					if (bIcon == null || bIcon == "")
						bIcon = eff.getIconColored();
					if (bIcon == null || bIcon == "")
						bIcon = "skills/status_effect_01.png";
					if (!(bIcon in seen))
					{
						seen[bIcon] <- true;
						icons.push(bIcon);
					}
					break;
				}
			}
		}

		return icons;
	}

	function computeActorGeometry( _actor, _camera, _camPos, _uiScale, _turnOrder, _turnFontScale = 0.8, _offsetY = 6.0, _isTravelling = false )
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

		// Turn Order Numbers mod font size scaled by configurable MoraleBarsTurnOrderScale (default 0.8)
		local turnScale = _turnOrder > 0 ? ::Math.maxf(0.25, 0.40 - 0.01 * _turnOrder) : 0.30;
		local turnFontPx = ::Math.maxf(9.0, ::Math.minf(72.0, this.TurnNumberGlyphH * turnScale * _turnFontScale * f));

		if (tile.Level > _camera.Level)
		{
			local levelDrop = (tile.Level - _camera.Level) * 40.0;
			local cx = (worldPos.X - _camPos.X) * f;
			local cy = (_camPos.Y - worldPos.Y + levelDrop) * f;
			local elevatedSize = ::Math.maxf(44.0, ::Math.minf(120.0, 56.0 / _uiScale));
			return {
				x = cx,
				y = cy,
				size = elevatedSize,
				turnFontPx = ::Math.maxf(9.0, ::Math.minf(48.0, 22.0 * _turnFontScale / _uiScale)),
				facingRight = facingRight
			};
		}

		local anchorX = (worldPos.X - _camPos.X) * f;
		local anchorY = (_camPos.Y - (worldPos.Y + _offsetY)) * f;
		local boxSize = ::Math.maxf(44.0, ::Math.minf(220.0, this.ArcBoxWorld * f));

		return {
			x = anchorX,
			y = anchorY,
			size = boxSize,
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
			local arcCapacity = this.getArcCapacity();
			local offsetX = this.getOffsetX();
			local offsetY = this.getOffsetY();
			local curvature = this.getCurvature();
			local showTurnOrder = ::QoLCollection.getSetting("ShowTurnOrderAboveMoraleBars") == true;
			local turnFontScale = this.getTurnOrderScale();

			if (s.IsDirty && (now - s.LastComputeTime >= this.__RecomputeInterval || s.LastContentKey == null))
			{
				s.IsDirty = false;
				s.LastComputeTime = now;

				local turnMap = showTurnOrder ? this.buildTurnOrderMap() : {};
				local nav = ::Tactical.getNavigator();
				local entries = [];
				local actors = [];
				local contentKey = format("%.2f|%i|%.1f|%.1f|%.2f|%i|%.2f", opacity, arcCapacity, offsetX, offsetY, curvature, showTurnOrder ? 1 : 0, turnFontScale);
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

					local sideIcons = this.collectSideIcons(actor);
					local nineLivesIcon = this.getNineLivesIcon(actor);
					local dr = this.detectDamageReduction(actor);

					local turnOrder = (showTurnOrder && (id in turnMap)) ? turnMap[id] : 0;
					local waited = showTurnOrder && turnOrder > 0 && actor.isWaitActionSpent() && !actor.isTurnDone();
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
					local worldPos = tile.Pos;
					if (isTravelling)
					{
						local actorPos = actor.getPos();
						if (actorPos != null)
							worldPos = actorPos;
					}

					local hDmgInt = ::Math.round(headDmgAbs * 10.0);
					local bDmgInt = ::Math.round(bodyDmgAbs * 10.0);
					local hpDmgInt = ::Math.round(hpDmgAbs * 10.0);

					local actorRef = (actor instanceof ::WeakTableRef) ? actor : ::WeakTableRef(actor);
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
						hp = hp,
						capacity = arcCapacity,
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
						drHead = dr.head,
						drBody = dr.body,
						drHp = dr.hp,
						nineLivesIcon = nineLivesIcon,
						sideIcons = sideIcons,
						turnOrder = turnOrder,
						waited = waited,
						opacity = opacity
					});

					contentKey += "|" + id + ":" + (facingRight ? "R" : "L")
						+ ":" + hp + ":" + headArmor + (hadHeadArmor ? "H" : "") + ":" + bodyArmor + (hadBodyArmor ? "B" : "")
						+ ":" + hDmgInt + ":" + bDmgInt + ":" + hpDmgInt + ":" + (hpLethal ? "K" : "")
						+ ":" + (dr.head ? "1" : "0") + (dr.body ? "1" : "0") + (dr.hp ? "1" : "0")
						+ ":" + nineLivesIcon
						+ ":" + turnOrder + (waited ? "*" : "")
						+ ":" + sideIcons.len();
					foreach (ic in sideIcons)
						contentKey += "," + ic;

					if (isTravelling)
						posKey += "|" + id + ":T" + ::Math.round(worldPos.X) + "," + ::Math.round(worldPos.Y);
					else
						posKey += "|" + id + ":" + tile.ID + ":" + (facingRight ? "R" : "L");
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
					if (!s.LoggedInit)
					{
						s.LoggedInit = true;
						::logInfo(format("QoLCollection MoraleBars active: actors=%i, arcCapacity=%i, opacity=%.2f", entries.len(), arcCapacity, opacity));
					}
					this.callJS("QoL_setMoraleBars", entries);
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
				return;
			}

			// Lightweight camera pan/zoom position update between full recomputes
			this.syncPositionsNow();
		}
		catch (err)
		{
			::logError("QoLCollection MoraleBars error: " + err);
		}
	}

	// Ultra-lightweight camera/position sync called immediately after camera drag, zoom,
	// scrolling (onUpdate), and pre-render (onRender) so bars stay locked to characters.
	function syncPositionsNow()
	{
		if (this.__State == null)
			return;
		local s = this.__State;
		if (!s.HasEntries || s.TrackedActors.len() == 0)
			return;
		if (!this.canDisplay())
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

::QoLCollection.MoraleBars.reset();
