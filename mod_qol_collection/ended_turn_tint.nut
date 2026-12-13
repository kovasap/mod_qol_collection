// Slightly tints characters on the tactical map grey once they have ended their turn
// for the current round, making it immediately clear who has already acted.
// Saves each sprite layer's original Saturation and Color and restores them cleanly
// on new round, death (before corpse creation), character screen open, battle end,
// appearance updates, or when the setting is toggled off.
::QoLCollection.EndedTurnTint <- {
	__SatMult = 0.28,
	__BrightMult = 0.80,
	__SyncInterval = 0.12,
	__ModelLayers = [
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

	function reset()
	{
		this.restoreAll();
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
			this.restoreAll();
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
			local origColor = sp.Color;
			savedLayers[name] <- {
				sat = origSat,
				color = origColor
			};

			sp.Saturation = origSat * this.__SatMult;

			try
			{
				local dimmed = ::createColor("#ffffff");
				dimmed.R = ::Math.clamp(::Math.round(origColor.R * this.__BrightMult), 0, 255);
				dimmed.G = ::Math.clamp(::Math.round(origColor.G * this.__BrightMult), 0, 255);
				dimmed.B = ::Math.clamp(::Math.round(origColor.B * this.__BrightMult), 0, 255);
				dimmed.A = origColor.A;
				sp.Color = dimmed;
			}
			catch (err)
			{
				// Fallback to Saturation-only desaturation if Color channels are unavailable
			}
		}

		this.__State.TintedActors[aid] <- {
			actor = ::WeakTableRef(_actor),
			layers = savedLayers
		};
	}

	function ensureTintApplied( _actor )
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

			local expectedSat = saved.sat * this.__SatMult;
			if (::Math.abs(sp.Saturation - expectedSat) > 0.05)
			{
				sp.Saturation = expectedSat;
				try
				{
					local dimmed = ::createColor("#ffffff");
					dimmed.R = ::Math.clamp(::Math.round(saved.color.R * this.__BrightMult), 0, 255);
					dimmed.G = ::Math.clamp(::Math.round(saved.color.G * this.__BrightMult), 0, 255);
					dimmed.B = ::Math.clamp(::Math.round(saved.color.B * this.__BrightMult), 0, 255);
					dimmed.A = saved.color.A;
					sp.Color = dimmed;
				}
				catch (err)
				{
				}
			}
		}
	}

	function restoreActor( _actor )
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

		local actor = _knownActor;
		if (actor == null && entry.actor != null && !entry.actor.isNull())
			actor = entry.actor.get();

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
			if (saved.color != null)
				sp.Color = saved.color;
		}
	}

	function restoreAll()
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
			this.restoreActorByID(aid);
		}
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
			this.reset();

		if (::QoLCollection.getSetting("TintEndedTurnCharacters") != true)
		{
			if (this.__State.TintedActors.len() > 0)
				this.restoreAll();
			return;
		}

		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		{
			if (this.__State.TintedActors.len() > 0)
				this.restoreAll();
			return;
		}

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
		{
			if (this.__State.TintedActors.len() > 0)
				this.restoreAll();
			return;
		}

		local now = ::Time.getRealTimeF();
		if (!this.__State.IsDirty && now - this.__State.LastSyncTime < this.__SyncInterval)
			return;

		this.__State.IsDirty = false;
		this.__State.LastSyncTime = now;

		local activeEntity = null;
		if ("TurnSequenceBar" in ::Tactical && ::Tactical.TurnSequenceBar != null)
			activeEntity = ::Tactical.TurnSequenceBar.getActiveEntity();
		local activeId = activeEntity != null ? activeEntity.getID() : -1;

		local aliveIDs = {};
		foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
		{
			if (actor == null || !actor.isAlive() || !actor.isPlacedOnMap())
				continue;

			local aid = actor.getID();
			aliveIDs[aid] <- true;

			local shouldTint = actor.isTurnDone() && (aid != activeId);
			local currentlyTinted = (aid in this.__State.TintedActors);

			if (shouldTint && !currentlyTinted)
			{
				this.applyTint(actor);
			}
			else if (shouldTint && currentlyTinted)
			{
				this.ensureTintApplied(actor);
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
			this.restoreActorByID(aid);
		}
	}
};

::QoLCollection.EndedTurnTint.reset();
