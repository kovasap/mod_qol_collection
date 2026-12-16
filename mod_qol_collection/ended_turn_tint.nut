// Slightly tints characters on the tactical map grey once they have ended their turn
// for the current round, making it immediately clear who has already acted.
// Saves each sprite layer's original Saturation and Color and restores them cleanly
// on new round, death (before corpse creation), character screen open, battle end,
// appearance updates, or when the setting is toggled off.
::QoLCollection.EndedTurnTint <- {
	__SatMult = 0.28,
	__SocketSatMult = 0.12,
	__BrightMult = 0.80,
	__SyncInterval = 0.12,
	__ModelLayers = [
		"socket",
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
		"legs_back",
		"legs_front",
		"wolf",
		"wolf_head",
		"wolf_armor",
		"arms_icon",
		"shield_icon",
		"charm_body",
		"charm_head",
		"charm_hair",
		"charm_armor",
		"rf_draugr_body",
		"rf_draugr_head",
		"rf_helmet_adornment",
		"rf_surcoat_adornment",
		"rf_vampire_blood_head",
		"book"
	],
	__State = null,

	function resolveActor( _aid, _entry )
	{
		local actor = null;
		if (_entry != null && _entry.actor != null && !_entry.actor.isNull())
			actor = _entry.actor.get();
		if (actor == null && ::Tactical.isActive())
			actor = ::Tactical.getEntityByID(_aid);
		return actor;
	}

	function reset( _reason = "reset" )
	{
		this.restoreAll(_reason);
		this.__State = {
			TintedActors = {},
			IsDirty = true,
			LastSyncTime = -1.0
		};
	}

	function markDirty()
	{
		if (this.__State != null)
			this.__State.IsDirty = true;
	}

	function onSettingChanged()
	{
		if (::QoLCollection.getSetting("TintEndedTurnCharacters") != true)
		{
			this.restoreAll("onSettingChanged");
		}
		this.markDirty();
	}

	function getActorLayerNames( _actor )
	{
		local seen = {};
		local names = [];

		foreach (name in this.__ModelLayers)
		{
			if (!(name in seen) && _actor.hasSprite(name))
			{
				seen[name] <- true;
				names.push(name);
			}
		}

		if ("ShakeLayers" in _actor.m && _actor.m.ShakeLayers != null && _actor.m.ShakeLayers.len() > 0)
		{
			local shakeAll = _actor.m.ShakeLayers[_actor.m.ShakeLayers.len() - 1];
			if (shakeAll != null)
			{
				foreach (name in shakeAll)
				{
					if (!(name in seen) && _actor.hasSprite(name))
					{
						seen[name] <- true;
						names.push(name);
					}
				}
			}
		}

		return names;
	}

	function readColorRGB( _color )
	{
		if (_color == null)
			return { r = 255, g = 255, b = 255 };

		try
		{
			return {
				r = ::Math.clamp(::Math.round(_color.R), 0, 255),
				g = ::Math.clamp(::Math.round(_color.G), 0, 255),
				b = ::Math.clamp(::Math.round(_color.B), 0, 255)
			};
		}
		catch (err)
		{
			return { r = 255, g = 255, b = 255 };
		}
	}

	function makeRgbColor( _r, _g, _b )
	{
		local r = ::Math.clamp(::Math.round(_r), 0, 255);
		local g = ::Math.clamp(::Math.round(_g), 0, 255);
		local b = ::Math.clamp(::Math.round(_b), 0, 255);
		return ::createColor(format("#%02x%02x%02x", r, g, b));
	}

	function applyTint( _actor )
	{
		if (this.__State == null || _actor == null || !_actor.isAlive())
			return;

		local aid = _actor.getID();
		if (aid in this.__State.TintedActors)
			return;

		local savedLayers = {};
		local names = this.getActorLayerNames(_actor);
		foreach (name in names)
		{
			local sp = _actor.getSprite(name);
			if (sp == null)
				continue;

			local origSat = sp.Saturation;
			local rgb = this.readColorRGB(sp.Color);
			local satMult = (name == "socket") ? this.__SocketSatMult : this.__SatMult;
			local expectedSat = origSat * satMult;
			local tR = ::Math.clamp(::Math.round(rgb.r * this.__BrightMult), 0, 255);
			local tG = ::Math.clamp(::Math.round(rgb.g * this.__BrightMult), 0, 255);
			local tB = ::Math.clamp(::Math.round(rgb.b * this.__BrightMult), 0, 255);

			sp.Saturation = expectedSat;
			sp.Color = this.makeRgbColor(tR, tG, tB);

			// Store immutable RGB integers rather than raw Color userdata references
			// so in-place C++ sprite color resets can never corrupt saved or tinted colors.
			savedLayers[name] <- {
				sat = origSat,
				oR = rgb.r,
				oG = rgb.g,
				oB = rgb.b,
				tintedSat = expectedSat,
				tR = tR,
				tG = tG,
				tB = tB
			};
		}

		local weakRef = (_actor instanceof ::WeakTableRef) ? _actor : ::WeakTableRef(_actor);
		this.__State.TintedActors[aid] <- {
			actor = weakRef,
			layers = savedLayers
		};
	}

	function ensureTintApplied( _actor, _forceColor = false )
	{
		if (this.__State == null || _actor == null || !_actor.isAlive())
			return;

		local aid = _actor.getID();
		if (!(aid in this.__State.TintedActors))
			return;
		if (("ActionList" in ::QoLCollection) && ::QoLCollection.ActionList.isBlinkingActor(aid))
			return;

		local entry = this.__State.TintedActors[aid];
		foreach (name, saved in entry.layers)
		{
			if (!_actor.hasSprite(name))
				continue;

			local sp = _actor.getSprite(name);
			if (sp == null)
				continue;

			local expectedSat = saved.tintedSat;
			local curSat = sp.Saturation;
			local satDrifted = (::Math.abs(curSat - expectedSat) > 0.02);
			local colorDrifted = false;
			local curC = sp.Color;
			if (curC != null)
			{
				colorDrifted = (::Math.abs(curC.R - saved.tR) > 2 || ::Math.abs(curC.G - saved.tG) > 2 || ::Math.abs(curC.B - saved.tB) > 2);
			}

			if (satDrifted || colorDrifted || _forceColor)
			{
				sp.Saturation = expectedSat;
				sp.Color = this.makeRgbColor(saved.tR, saved.tG, saved.tB);
			}
		}
	}

	// Fast per-frame / pre-render enforcement so no sprite reset during movement,
	// visibility updates, or subclass appearance changes can ever produce a 1-frame flash.
	function ensureAllTinted( _forceColor = false )
	{
		if (this.__State == null || this.__State.TintedActors.len() == 0)
			return;
		if (::QoLCollection.getSetting("TintEndedTurnCharacters") != true)
			return;

		foreach (aid, entry in this.__State.TintedActors)
		{
			local actor = this.resolveActor(aid, entry);
			if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap())
				continue;
			this.ensureTintApplied(actor, _forceColor);
		}
	}

	function restoreActor( _actor, _reason = "restoreActor" )
	{
		if (this.__State == null || _actor == null)
			return;

		this.restoreActorByID(_actor.getID(), _actor);
	}

	function restoreActorByID( _actorId, _knownActor = null )
	{
		if (this.__State == null || !(_actorId in this.__State.TintedActors))
			return;

		local entry = this.__State.TintedActors[_actorId];
		delete this.__State.TintedActors[_actorId];

		local actor = _knownActor != null ? _knownActor : this.resolveActor(_actorId, entry);
		if (actor == null)
			return;

		foreach (name, saved in entry.layers)
		{
			if (!actor.hasSprite(name))
				continue;

			local sp = actor.getSprite(name);
			if (sp == null)
				continue;

			sp.Saturation = saved.sat;
			sp.Color = this.makeRgbColor(saved.oR, saved.oG, saved.oB);
		}
	}

	function restoreAll( _reason = "unknown" )
	{
		if (this.__State == null)
			return;

		local ids = [];
		foreach (aid, _entry in this.__State.TintedActors)
		{
			ids.push(aid);
		}
		foreach (aid in ids)
		{
			this.restoreActorByID(aid, null);
		}
	}

	// Determines whether an actor has ended their turn for the current round using TurnSequenceBar's
	// authoritative entity lists rather than actor.isTurnDone(), because Battle Brothers' isTurnDone()
	// returns false for finished actors while any unit is travelling on the map.
	function hasActorEndedTurn( _actor, _activeId, _allTurnIDs, _remainingIDs )
	{
		if (_actor == null)
			return false;
		local aid = _actor.getID();
		if (aid == _activeId)
			return false;
		if (("IsTurnDone" in _actor.m) && _actor.m.IsTurnDone)
			return true;
		if (_allTurnIDs != null && _remainingIDs != null && (aid in _allTurnIDs) && !(aid in _remainingIDs))
			return true;
		return false;
	}

	function isTinted( _actor )
	{
		if (this.__State == null || _actor == null)
			return false;
		return (_actor.getID() in this.__State.TintedActors);
	}

	function onFrame()
	{
		if (this.__State == null)
			this.reset("onFrame:init");

		if (::QoLCollection.getSetting("TintEndedTurnCharacters") != true)
		{
			if (this.__State.TintedActors.len() > 0)
				this.restoreAll("onFrame:disabled");
			return;
		}

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		{
			if (this.__State.TintedActors.len() > 0)
				this.restoreAll("onFrame:notActive");
			return;
		}

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
		{
			if (this.__State.TintedActors.len() > 0)
				this.restoreAll("onFrame:stateBlocked");
			return;
		}

		// Always enforce tint on already-tinted actors every frame (zero delay)
		this.ensureAllTinted(false);

		local now = ::Time.getRealTimeF();
		if (!this.__State.IsDirty && now - this.__State.LastSyncTime < this.__SyncInterval)
			return;

		this.__State.IsDirty = false;
		this.__State.LastSyncTime = now;

		local activeEntity = null;
		local allTurnIDs = null;
		local remainingIDs = null;
		if ("TurnSequenceBar" in ::Tactical && ::Tactical.TurnSequenceBar != null)
		{
			local tsb = ::Tactical.TurnSequenceBar;
			activeEntity = tsb.getActiveEntity();
			if (tsb.getCurrentRound() > 0 && tsb.m.CurrentEntities.len() > 0)
			{
				allTurnIDs = {};
				foreach (e in tsb.m.AllEntities)
				{
					if (e != null && e.isAlive())
						allTurnIDs[e.getID()] <- true;
				}
				remainingIDs = {};
				foreach (e in tsb.m.CurrentEntities)
				{
					if (e != null && e.isAlive())
						remainingIDs[e.getID()] <- true;
				}
			}
		}
		local activeId = activeEntity != null ? activeEntity.getID() : -1;

		local aliveIDs = {};
		foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
		{
			if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap())
				continue;

			local aid = actor.getID();
			aliveIDs[aid] <- true;

			local shouldTint = this.hasActorEndedTurn(actor, activeId, allTurnIDs, remainingIDs);
			local currentlyTinted = (aid in this.__State.TintedActors);

			if (shouldTint && !currentlyTinted)
			{
				this.applyTint(actor);
			}
			else if (shouldTint && currentlyTinted)
			{
				this.ensureTintApplied(actor, false);
			}
			else if (!shouldTint && currentlyTinted)
			{
				this.restoreActorByID(aid, actor);
			}
		}

		// Clean up any stale tracked entries
		local stale = [];
		foreach (aid, _entry in this.__State.TintedActors)
		{
			if (!(aid in aliveIDs))
				stale.push(aid);
		}
		foreach (aid in stale)
		{
			this.restoreActorByID(aid, null);
		}
	}
};

::QoLCollection.EndedTurnTint.reset();
