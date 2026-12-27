// Persistent, diegetic on-character visuals for combat status effects that lack
// persistent on-model sprites in Vanilla, Reforged, and Hardened.
//
// Combines:
//   - Subtle native sprite pose tweaks (backward torso/head lean for Staggered;
//     outward shield tilt for Reforged's Hooked Shield), cleanly saved & restored
//     on removal, death, character screen open, battle end, or setting toggle.
//   - Zero-lag GPU-transformed SVG vector & CSS-animated diegetic indicators
//     arranged around non-colliding body zones (back-shoulder, upper-head,
//     weapon/front-arm, torso, and baseplate) via QoL_StatusVisuals.
::QoLCollection.StatusVisuals <- {
	__RecomputeInterval = 0.12,
	__State = null,

	// Upper-body / head layers tilted backward while Staggered.
	// Deliberately excludes socket, morale, legs, arms_icon (animated by vanilla weapon
	// raising/lowering), shield_icon (owned by Hooked Shield), and status_* / qb* layers.
	__StaggerLayers = [
		"body",
		"head",
		"armor",
		"surcoat",
		"helmet",
		"helmet_damage",
		"hair",
		"beard",
		"beard_top",
		"face",
		"skin",
		"head_skin",
		"tattoo_body",
		"tattoo_head",
		"scar_body",
		"scar_head",
		"injury",
		"injury_body",
		"body_injury",
		"body_blood",
		"body_blood_always",
		"body_detail",
		"body_rage",
		"head_detail",
		"head_frenzy",
		"quiver",
		"shaft",
		"armor_upgrade_back",
		"armor_upgrade_front",
		"accessory",
		"accessory_special",
		"bandage_1",
		"bandage_2",
		"bandage_3",
		"dirt",
		"eye_rings",
		"closed_eyes",
		"permanent_injury_1",
		"permanent_injury_2",
		"permanent_injury_3",
		"permanent_injury_4",
		"charm_body",
		"charm_head",
		"charm_hair",
		"charm_armor",
		"rf_draugr_body",
		"rf_draugr_head",
		"rf_helmet_adornment",
		"rf_surcoat_adornment",
		"rf_vampire_blood_head"
	],

	function resolveActor( _aid, _entry )
	{
		local actor = null;
		if (_entry != null && _entry.actor != null && !_entry.actor.isNull())
			actor = _entry.actor.get();
		if (actor == null && ::Tactical.isActive())
			actor = ::Tactical.getEntityByID(_aid);
		return actor;
	}

	function reset()
	{
		this.restoreAllPoses();
		this.__State = {
			IsDirty = true,
			LastComputeTime = -1.0,
			LastContentKey = null,
			LastPositionKey = null,
			TrackedActors = [],
			PosedActors = {},
			HasEntries = false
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
		{
			this.__State.LastContentKey = null;
			this.__State.LastComputeTime = -1.0;
		}
	}

	function onSettingChanged()
	{
		if (::QoLCollection.getSetting("EnableStatusVisuals") != true)
		{
			this.clear();
			return;
		}
		this.markDirty(true);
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

	function getOpacity()
	{
		local val = ::QoLCollection.getSetting("StatusVisualsOpacity");
		if (val == null)
			return 0.9;
		return ::Math.maxf(0.15, ::Math.minf(1.0, val.tofloat()));
	}

	function isEnabled( _key )
	{
		return ::QoLCollection.getSetting(_key) != false;
	}

	// ---- Sprite Pose Tweaks (Staggered Lean & Hooked Shield Tilt) ----

	function isPosed( _actor )
	{
		if (this.__State == null || _actor == null)
			return false;
		return (_actor.getID() in this.__State.PosedActors);
	}

	function restoreActorPosesByID( _aid, _knownActor = null )
	{
		if (this.__State == null || !(_aid in this.__State.PosedActors))
			return;

		local entry = this.__State.PosedActors[_aid];
		delete this.__State.PosedActors[_aid];

		local actor = _knownActor != null ? _knownActor : this.resolveActor(_aid, entry);
		if (actor == null)
			return;

		foreach (name, saved in entry.layers)
		{
			if (!actor.hasSprite(name))
				continue;
			local sp = actor.getSprite(name);
			if (sp != null)
				sp.Rotation = saved.origRot;
		}
	}

	function restoreActorPoses( _actor )
	{
		if (_actor == null)
			return;
		this.restoreActorPosesByID(_actor.getID(), _actor);
	}

	function restoreAllPoses()
	{
		if (this.__State == null)
			return;

		local ids = [];
		foreach (aid, _entry in this.__State.PosedActors)
			ids.push(aid);

		foreach (aid in ids)
			this.restoreActorPosesByID(aid, null);
	}

	function syncActorPose( _actor, _actorRef, _staggered, _hookedShield, _facingRight )
	{
		if (this.__State == null || _actor == null || !_actor.isAlive())
			return;

		local aid = _actor.getID();
		local desired = {};

		if (_staggered)
		{
			// Positive Rotation in BB is CCW (tilts top toward left), so lean backward away from facing
			local tiltDeg = _facingRight ? 8.0 : -8.0;
			foreach (name in this.__StaggerLayers)
			{
				if (_actor.hasSprite(name))
				{
					local sp = _actor.getSprite(name);
					if (sp != null && sp.Visible)
						desired[name] <- tiltDeg;
				}
			}
		}

		if (_hookedShield && _actor.hasSprite("shield_icon"))
		{
			local shieldSp = _actor.getSprite("shield_icon");
			if (shieldSp != null && shieldSp.Visible)
			{
				// Tilt shield forward/downward as if pulled aside by a hook
				desired["shield_icon"] <- _facingRight ? -20.0 : 20.0;
			}
		}

		if (desired.len() == 0)
		{
			if (aid in this.__State.PosedActors)
				this.restoreActorPosesByID(aid, _actor);
			return;
		}

		local entry = (aid in this.__State.PosedActors) ? this.__State.PosedActors[aid] : null;
		if (entry == null)
		{
			entry = {
				actor = _actorRef,
				layers = {}
			};
			this.__State.PosedActors[aid] <- entry;
		}
		else
		{
			entry.actor = _actorRef;
		}

		// Restore any layers that are no longer desired
		local toRemove = [];
		foreach (name, saved in entry.layers)
		{
			if (!(name in desired))
			{
				if (_actor.hasSprite(name))
				{
					local sp = _actor.getSprite(name);
					if (sp != null)
						sp.Rotation = saved.origRot;
				}
				toRemove.push(name);
			}
		}
		foreach (name in toRemove)
			delete entry.layers[name];

		// Apply or update desired layers
		foreach (name, deltaRot in desired)
		{
			if (!_actor.hasSprite(name))
				continue;
			local sp = _actor.getSprite(name);
			if (sp == null)
				continue;

			if (name in entry.layers)
			{
				local saved = entry.layers[name];
				local targetRot = saved.origRot + deltaRot;
				saved.targetRot = targetRot;
				if (::Math.abs(sp.Rotation - targetRot) > 0.1)
					sp.Rotation = targetRot;
			}
			else
			{
				local origRot = sp.Rotation;
				local targetRot = origRot + deltaRot;
				sp.Rotation = targetRot;
				entry.layers[name] <- {
					origRot = origRot,
					targetRot = targetRot
				};
			}
		}
	}

	function ensureAllPoses()
	{
		if (this.__State == null || this.__State.PosedActors.len() == 0)
			return;
		if (::QoLCollection.getSetting("EnableStatusVisuals") != true)
			return;

		foreach (aid, entry in this.__State.PosedActors)
		{
			local actor = this.resolveActor(aid, entry);
			if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap())
				continue;

			foreach (name, saved in entry.layers)
			{
				if (!actor.hasSprite(name))
					continue;
				local sp = actor.getSprite(name);
				if (sp != null && ::Math.abs(sp.Rotation - saved.targetRot) > 0.1)
					sp.Rotation = saved.targetRot;
			}
		}
	}

	function clear()
	{
		if (this.__State == null)
			return;

		this.restoreAllPoses();

		local s = this.__State;
		s.TrackedActors = [];
		s.LastContentKey = null;
		s.LastPositionKey = null;
		s.IsDirty = true;

		if (s.HasEntries)
		{
			s.HasEntries = false;
			this.callJS("QoL_clearStatusVisuals", null);
		}
	}

	// ---- Status Effect Collection ----

	function collectActorStatuses( _actor, _flags )
	{
		local skills = _actor.getSkills();
		if (skills == null)
			return null;

		local res = {
			staggered = false,
			overwhelmed = 0,
			goblinPoison = false,
			spiderPoison = false,
			shellshocked = false,
			debilitated = false,
			taunted = false,
			taunting = false,
			riposte = 0,
			indomitable = false,
			adrenaline = false,
			killingFrenzy = false,
			dodge = false,
			hookedShield = false,
			dismantled = 0,
			dentedArmor = false,
			cold = 0,
			rattled = false,
			wornDown = false,
			deepImpact = false,
			bonePlating = false,
			takingAim = false,
			disruptedFlow = 0,
			warded = false,
			cursed = false,
			any = false
		};

		local statusList = skills.query(::Const.SkillType.StatusEffect, false, true);
		foreach (sk in statusList)
		{
			if (sk == null || sk.isGarbage())
				continue;

			local id = sk.getID();
			if (id == null || id == "")
				continue;

			if (id == "effects.staggered")
			{
				if (_flags.staggered && !sk.isHidden())
				{
					res.staggered = true;
					res.any = true;
				}
			}
			else if (id == "effects.overwhelmed")
			{
				if (_flags.overwhelmed && !sk.isHidden())
				{
					local cnt = ("Count" in sk.m) ? sk.m.Count : 1;
					cnt = ::Math.clamp(cnt.tointeger(), 1, 5);
					if (cnt > res.overwhelmed)
						res.overwhelmed = cnt;
					res.any = true;
				}
			}
			else if (id == "effects.goblin_poison")
			{
				if (_flags.poison && !sk.isHidden())
				{
					res.goblinPoison = true;
					res.any = true;
				}
			}
			else if (id == "effects.spider_poison")
			{
				if (_flags.poison && !sk.isHidden())
				{
					res.spiderPoison = true;
					res.any = true;
				}
			}
			else if (id == "effects.shellshocked")
			{
				if (_flags.shellshocked && !sk.isHidden())
				{
					res.shellshocked = true;
					res.any = true;
				}
			}
			else if (id == "effects.debilitated")
			{
				if (_flags.debilitated && !sk.isHidden())
				{
					res.debilitated = true;
					res.any = true;
				}
			}
			else if (id == "effects.taunted")
			{
				if (_flags.taunt && !sk.isHidden())
				{
					res.taunted = true;
					res.any = true;
				}
			}
			else if (id == "effects.taunt")
			{
				if (_flags.taunt && !sk.isHidden())
				{
					res.taunting = true;
					res.any = true;
				}
			}
			else if (id == "effects.riposte")
			{
				if (_flags.riposte && !sk.isHidden())
				{
					if (res.riposte == 0)
						res.riposte = 1;
					res.any = true;
				}
			}
			else if (id == "effects.return_favor")
			{
				if (_flags.riposte && !sk.isHidden())
				{
					if (res.riposte < 2)
						res.riposte = 2;
					res.any = true;
				}
			}
			else if (id == "effects.hd_rebuke")
			{
				if (_flags.riposte && !sk.isHidden())
				{
					res.riposte = 3;
					res.any = true;
				}
			}
			else if (id == "effects.indomitable")
			{
				if (_flags.indomitable && !sk.isHidden())
				{
					res.indomitable = true;
					res.any = true;
				}
			}
			else if (id == "effects.adrenaline")
			{
				if (_flags.adrenaline && !sk.isHidden())
				{
					res.adrenaline = true;
					res.any = true;
				}
			}
			else if (id == "effects.killing_frenzy")
			{
				if (_flags.killingFrenzy && !sk.isHidden())
				{
					res.killingFrenzy = true;
					res.any = true;
				}
			}
			else if (id == "effects.dodge")
			{
				if (_flags.dodge && !sk.isHidden() && (!("IsHidingIconMini" in sk.m) || !sk.m.IsHidingIconMini) && _actor.getInitiative() > 0)
				{
					res.dodge = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_hooked_shield")
			{
				if (_flags.hookedShield && !sk.isHidden())
				{
					res.hookedShield = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_dismantled")
			{
				if (_flags.armorDamage && !sk.isHidden())
				{
					local bCnt = ("BodyHitCount" in sk.m) ? sk.m.BodyHitCount : 0;
					local hCnt = ("HeadHitCount" in sk.m) ? sk.m.HeadHitCount : 0;
					local total = ::Math.clamp((bCnt + hCnt).tointeger(), 1, 5);
					if (total > res.dismantled)
						res.dismantled = total;
					res.any = true;
				}
			}
			else if (id == "effects.rf_dented_armor")
			{
				if (_flags.armorDamage && !sk.isHidden())
				{
					res.dentedArmor = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_frostbound")
			{
				if (_flags.cold && !sk.isHidden())
				{
					res.cold = res.cold | 1;
					res.any = true;
				}
			}
			else if (id == "effects.rf_grave_chill" || id == "effects.hd_grave_chill")
			{
				if (_flags.cold && !sk.isHidden())
				{
					res.cold = res.cold | 2;
					res.any = true;
				}
			}
			else if (id == "effects.rf_rattled")
			{
				if (_flags.fatigueDebuffs && !sk.isHidden())
				{
					res.rattled = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_worn_down")
			{
				if (_flags.fatigueDebuffs && !sk.isHidden())
				{
					res.wornDown = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_deep_impact")
			{
				if (_flags.fatigueDebuffs && !sk.isHidden())
				{
					res.deepImpact = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_bone_platings")
			{
				if (_flags.bonePlating && !sk.isHidden())
				{
					res.bonePlating = true;
					res.any = true;
				}
			}
			else if (id == "effects.rf_take_aim")
			{
				if (_flags.takingAim && !sk.isHidden())
				{
					res.takingAim = true;
					res.any = true;
				}
			}
			else if (id == "effects.hd_disrupted_flow")
			{
				if (_flags.disruptedFlow && !sk.isHidden())
				{
					local st = ("Stacks" in sk.m) ? sk.m.Stacks : 1;
					st = ::Math.clamp(st.tointeger(), 1, 6);
					if (st > res.disruptedFlow)
						res.disruptedFlow = st;
					res.any = true;
				}
			}
			else if (id == "effects.hd_warded")
			{
				if (_flags.wardCurse && !sk.isHidden())
				{
					res.warded = true;
					res.any = true;
				}
			}
			else if (id == "effects.hd_cursed")
			{
				if (_flags.wardCurse && !sk.isHidden())
				{
					res.cursed = true;
					res.any = true;
				}
			}
		}

		// Vanilla Bone Plating check (armor upgrade on equipped body armor when not yet spent)
		if (_flags.bonePlating && !res.bonePlating)
		{
			local items = _actor.getItems();
			if (items != null)
			{
				local bodyArmor = items.getItemAtSlot(::Const.ItemSlot.Body);
				if (bodyArmor != null && ("getUpgrade" in bodyArmor))
				{
					local upgrade = bodyArmor.getUpgrade();
					if (upgrade != null && upgrade.getID() == "armor_upgrade.bone_platings")
					{
						if (!("m" in upgrade) || !("IsUsed" in upgrade.m) || !upgrade.m.IsUsed)
						{
							res.bonePlating = true;
							res.any = true;
						}
					}
				}
			}
		}

		return res.any ? res : null;
	}

	function readToggleFlags()
	{
		return {
			staggered = this.isEnabled("StatusVis_Staggered"),
			overwhelmed = this.isEnabled("StatusVis_Overwhelmed"),
			poison = this.isEnabled("StatusVis_Poison"),
			shellshocked = this.isEnabled("StatusVis_Shellshocked"),
			debilitated = this.isEnabled("StatusVis_Debilitated"),
			taunt = this.isEnabled("StatusVis_Taunt"),
			riposte = this.isEnabled("StatusVis_Riposte"),
			indomitable = this.isEnabled("StatusVis_Indomitable"),
			adrenaline = this.isEnabled("StatusVis_Adrenaline"),
			killingFrenzy = this.isEnabled("StatusVis_KillingFrenzy"),
			dodge = this.isEnabled("StatusVis_Dodge"),
			hookedShield = this.isEnabled("StatusVis_HookedShield"),
			armorDamage = this.isEnabled("StatusVis_ArmorDamage"),
			cold = this.isEnabled("StatusVis_Cold"),
			fatigueDebuffs = this.isEnabled("StatusVis_FatigueDebuffs"),
			bonePlating = this.isEnabled("StatusVis_BonePlating"),
			takingAim = this.isEnabled("StatusVis_TakingAim"),
			disruptedFlow = this.isEnabled("StatusVis_DisruptedFlow"),
			wardCurse = this.isEnabled("StatusVis_WardCurse")
		};
	}

	function onFrame()
	{
		if (this.__State == null)
			this.reset();

		if (::QoLCollection.getSetting("EnableStatusVisuals") != true || !this.isBattleUIVisible())
		{
			this.clear();
			return;
		}

		try
		{
			this.ensureAllPoses();

			local s = this.__State;
			local now = ::Time.getRealTimeF();
			local camera = ::Tactical.getCamera();
			local camPos = camera.getPos();
			local uiScale = ::Settings.getVideoMode().UIScale;

			if (s.IsDirty && (now - s.LastComputeTime >= this.__RecomputeInterval || s.LastContentKey == null))
			{
				s.IsDirty = false;
				s.LastComputeTime = now;

				local opacity = this.getOpacity();
				local flags = this.readToggleFlags();
				local nav = ::Tactical.getNavigator();
				local entries = [];
				local actors = [];
				local aliveIDs = {};
				local contentKey = format("%.2f", opacity);
				local posKey = format("%f,%f,%f,%i,%f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale);

				foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
				{
					if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap() || actor.isHiddenToPlayer())
						continue;

					local tile = actor.getTile();
					if (tile == null)
						continue;

					local id = actor.getID();
					aliveIDs[id] <- true;

					local facingRight = actor.isAlliedWithPlayer();
					local st = this.collectActorStatuses(actor, flags);
					local actorRef = (actor instanceof ::WeakTableRef) ? actor : ::WeakTableRef(actor);

					if (st == null)
					{
						if (id in s.PosedActors)
							this.restoreActorPosesByID(id, actor);
						continue;
					}

					// Apply or update sprite pose tweaks (Staggered lean / Hooked Shield tilt)
					this.syncActorPose(actor, actorRef, st.staggered, st.hookedShield, facingRight);

					local isTravelling = nav.isTravelling(actor);
					local worldPos = tile.Pos;
					if (isTravelling)
					{
						local actorPos = actor.getPos();
						if (actorPos != null)
							worldPos = actorPos;
					}

					actors.push({
						actor = actorRef,
						id = id,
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
						facingRight = facingRight,
						opacity = opacity,
						staggered = st.staggered,
						overwhelmed = st.overwhelmed,
						goblinPoison = st.goblinPoison,
						spiderPoison = st.spiderPoison,
						shellshocked = st.shellshocked,
						debilitated = st.debilitated,
						taunted = st.taunted,
						taunting = st.taunting,
						riposte = st.riposte,
						indomitable = st.indomitable,
						adrenaline = st.adrenaline,
						killingFrenzy = st.killingFrenzy,
						dodge = st.dodge,
						hookedShield = st.hookedShield,
						dismantled = st.dismantled,
						dentedArmor = st.dentedArmor,
						cold = st.cold,
						rattled = st.rattled,
						wornDown = st.wornDown,
						deepImpact = st.deepImpact,
						bonePlating = st.bonePlating,
						takingAim = st.takingAim,
						disruptedFlow = st.disruptedFlow,
						warded = st.warded,
						cursed = st.cursed
					});

					contentKey += "|" + id + ":" + (facingRight ? "R" : "L")
						+ ":" + (st.staggered ? "1" : "0")
						+ st.overwhelmed
						+ (st.goblinPoison ? "G" : "")
						+ (st.spiderPoison ? "S" : "")
						+ (st.shellshocked ? "H" : "")
						+ (st.debilitated ? "D" : "")
						+ (st.taunted ? "T" : "")
						+ (st.taunting ? "U" : "")
						+ "r" + st.riposte
						+ (st.indomitable ? "I" : "")
						+ (st.adrenaline ? "A" : "")
						+ (st.killingFrenzy ? "K" : "")
						+ (st.dodge ? "O" : "")
						+ (st.hookedShield ? "X" : "")
						+ "m" + st.dismantled
						+ (st.dentedArmor ? "E" : "")
						+ "c" + st.cold
						+ (st.rattled ? "R" : "")
						+ (st.wornDown ? "W" : "")
						+ (st.deepImpact ? "P" : "")
						+ (st.bonePlating ? "B" : "")
						+ (st.takingAim ? "M" : "")
						+ "f" + st.disruptedFlow
						+ (st.warded ? "V" : "")
						+ (st.cursed ? "C" : "");

					if (isTravelling)
						posKey += "|" + id + ":T" + ::Math.round(worldPos.X) + "," + ::Math.round(worldPos.Y);
					else
						posKey += "|" + id + ":" + tile.ID + ":" + (facingRight ? "R" : "L");
				}

				// Clean up any stale posed actors no longer alive/visible
				local stalePoses = [];
				foreach (aid, _p in s.PosedActors)
				{
					if (!(aid in aliveIDs))
						stalePoses.push(aid);
				}
				foreach (aid in stalePoses)
					this.restoreActorPosesByID(aid, null);

				s.TrackedActors = actors;

				if (entries.len() == 0)
				{
					if (s.HasEntries)
					{
						s.HasEntries = false;
						s.LastContentKey = null;
						s.LastPositionKey = null;
						this.callJS("QoL_clearStatusVisuals", null);
					}
					return;
				}

				if (contentKey != s.LastContentKey)
				{
					s.LastContentKey = contentKey;
					s.LastPositionKey = posKey;
					s.HasEntries = true;
					this.callJS("QoL_setStatusVisuals", entries);
					return;
				}

				if (posKey != s.LastPositionKey)
				{
					s.LastPositionKey = posKey;
					this.callJS("QoL_updateStatusVisualsCamera", {
						camX = camPos.X,
						camY = camPos.Y,
						zoom = camera.Zoom,
						level = camera.Level,
						uiScale = uiScale,
						moved = null
					});
				}
				return;
			}

			this.syncPositionsNow();
		}
		catch (err)
		{
			::logError("QoLCollection StatusVisuals error: " + err);
		}
	}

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
			local posKey = format("%f,%f,%f,%i,%f", _camPos.X, _camPos.Y, _camera.Zoom, _camera.Level, _uiScale);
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
				return {
					moved = moved
				};
			}
		}
		catch (err)
		{
			::logError("QoLCollection StatusVisuals sync error: " + err);
		}
		return null;
	}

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
			this.callJS("QoL_updateStatusVisualsCamera", {
				camX = camPos.X,
				camY = camPos.Y,
				zoom = camera.Zoom,
				level = camera.Level,
				uiScale = uiScale,
				moved = delta.moved
			});
		}
	}
};

::QoLCollection.StatusVisuals.reset();
