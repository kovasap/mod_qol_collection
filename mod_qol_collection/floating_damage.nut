// Floating Damage % Numbers controller.
// Spawns world-anchored floating damage popups whenever a landed attack removes health
// and/or armor from a visible unit, displaying the percentage of remaining HP and remaining
// armor removed by that hit.
::QoLCollection.FloatingDamage <- {
	__ActiveUntil = 0.0,
	__LastCamKey = null,
	__LoggedOnce = false,
	__LastStatusByKey = {},

	function isEnabled()
	{
		return ::QoLCollection.getSetting("EnableFloatingDamageNumbers") == true;
	}

	function isStatusEnabled()
	{
		return ::QoLCollection.getSetting("EnableFloatingStatusPopups") == true;
	}

	function unwrapSkill( _skill )
	{
		if (_skill == null)
			return null;
		if (_skill instanceof ::WeakTableRef)
			return _skill.isNull() ? null : _skill.get();
		return _skill;
	}

	function isAttackHit( _actor, _attacker, _skill )
	{
		local skill = this.unwrapSkill(_skill);
		if (skill != null)
		{
			try
			{
				return skill.isAttack();
			}
			catch (err)
			{
				return false;
			}
		}
		// Some perk/item follow-up attack hits (e.g. Hardened Hammer Mastery bonus damage)
		// pass _skill = null with an external _attacker. Exclude self-inflicted DoTs/terrain.
		return (_attacker != null && _actor != null && _attacker.getID() != _actor.getID());
	}

	function reset()
	{
		this.__ActiveUntil = 0.0;
		this.__LastCamKey = null;
		this.__LoggedOnce = false;
		this.__LastStatusByKey = {};
	}

	function needsCameraSync( _camera, _camPos, _uiScale )
	{
		if (::Time.getRealTimeF() > this.__ActiveUntil)
			return false;
		local key = format("%f,%f,%f,%i,%f", _camPos.X, _camPos.Y, _camera.Zoom, _camera.Level, _uiScale);
		if (key == this.__LastCamKey)
			return false;
		this.__LastCamKey = key;
		return true;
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
		this.__ActiveUntil = 0.0;
		this.__LastCamKey = null;
		this.callJS("QoL_clearFloatingDamage", null);
	}

	function onSettingChanged()
	{
		if (!this.isEnabled() && !this.isStatusEnabled())
			this.clear();
	}

	function canSpawnEventPopup( _actor )
	{
		if (!this.isStatusEnabled() || _actor == null)
			return false;
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return false;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
			return false;
		if (state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
			return false;
		// Suppress spawn/deployment noise before the first turn starts
		if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null || ::Tactical.TurnSequenceBar.getActiveEntity() == null)
			return false;
		if (!_actor.isAlive() || _actor.isDying() || !_actor.isPlacedOnMap() || _actor.isHiddenToPlayer())
			return false;

		local tile = _actor.getTile();
		if (tile == null || !tile.IsVisibleForPlayer)
			return false;
		return true;
	}

	function spawnStatusPopup( _actor, _text, _kind, _icon = "", _cooldown = 0.6 )
	{
		if (!this.canSpawnEventPopup(_actor))
			return;
		if (_text == null || _text == "")
			return;

		local now = ::Time.getRealTimeF();
		local aid = _actor.getID();
		local key = aid + "|" + _kind + "|" + _text;
		if ((key in this.__LastStatusByKey) && (now - this.__LastStatusByKey[key]) < _cooldown)
			return;
		this.__LastStatusByKey[key] <- now;

		local tile = _actor.getTile();
		local camera = ::Tactical.getCamera();
		local camPos = camera.getPos();
		local uiScale = ::Settings.getVideoMode().UIScale;

		this.__ActiveUntil = now + 2.0;
		this.__LastCamKey = format("%f,%f,%f,%i,%f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale);
		this.callJS("QoL_spawnFloatingStatus", {
			actorId = aid,
			wx = tile.Pos.X,
			wy = tile.Pos.Y,
			tileLevel = tile.Level,
			camX = camPos.X,
			camY = camPos.Y,
			zoom = camera.Zoom,
			camLevel = camera.Level,
			uiScale = uiScale,
			text = _text,
			kind = _kind,
			icon = _icon
		});
	}

	function onMoraleChanged( _actor, _oldState, _newState )
	{
		if (_oldState == _newState || !this.canSpawnEventPopup(_actor))
			return;

		if (_newState < _oldState)
		{
			if (_newState == ::Const.MoraleState.Fleeing)
				this.spawnStatusPopup(_actor, "FLEEING!", "morale-bad", "ui/icons/morale.png", 0.8);
			else if (_newState == ::Const.MoraleState.Breaking)
				this.spawnStatusPopup(_actor, "BREAKING", "morale-bad", "ui/icons/morale.png", 0.8);
			else if (_newState == ::Const.MoraleState.Wavering)
				this.spawnStatusPopup(_actor, "WAVERING", "morale-warn", "ui/icons/morale.png", 0.8);
		}
		else if (_newState == ::Const.MoraleState.Confident && _oldState < ::Const.MoraleState.Confident)
		{
			this.spawnStatusPopup(_actor, "CONFIDENT!", "morale-good", "ui/icons/morale.png", 0.8);
		}
	}

	function onSkillAdded( _actor, _skill )
	{
		if (_skill == null || !this.canSpawnEventPopup(_actor))
			return;
		if ("MV_IsDoingPreviewUpdate" in _actor.m && _actor.m.MV_IsDoingPreviewUpdate)
			return;

		try
		{
			if (_skill.isType(::Const.SkillType.TemporaryInjury) || _skill.isType(::Const.SkillType.PermanentInjury))
			{
				local nm = _skill.getName();
				local ic = _skill.getIcon();
				this.spawnStatusPopup(_actor, (nm != null && nm != "") ? nm : "INJURY", "injury", ic != null ? ic : "", 1.0);
				return;
			}

			local sid = _skill.getID();
			local ic = _skill.getIcon();
			if (ic == null)
				ic = "";

			switch (sid)
			{
				case "effects.stunned":
					this.spawnStatusPopup(_actor, "STUNNED", "debuff", ic, 0.8);
					break;
				case "effects.dazed":
					this.spawnStatusPopup(_actor, "DAZED", "debuff", ic, 0.8);
					break;
				case "effects.staggered":
					this.spawnStatusPopup(_actor, "STAGGERED", "debuff", ic, 0.8);
					break;
				case "effects.net":
					this.spawnStatusPopup(_actor, "NETTED", "debuff", ic, 0.8);
					break;
				case "effects.rooted":
					this.spawnStatusPopup(_actor, "ROOTED", "debuff", ic, 0.8);
					break;
				case "effects.disarmed":
					this.spawnStatusPopup(_actor, "DISARMED", "debuff", ic, 0.8);
					break;
				case "effects.sleeping":
					this.spawnStatusPopup(_actor, "ASLEEP", "debuff", ic, 0.8);
					break;
				case "effects.charmed":
					this.spawnStatusPopup(_actor, "CHARMED", "debuff", ic, 0.8);
					break;
				case "effects.shellshocked":
					this.spawnStatusPopup(_actor, "SHELLSHOCKED", "debuff", ic, 0.8);
					break;
				case "effects.distracted":
					this.spawnStatusPopup(_actor, "DISTRACTED", "debuff", ic, 0.8);
					break;
				case "effects.goblin_poison":
				case "effects.spider_poison":
					this.spawnStatusPopup(_actor, "POISONED", "poison", ic, 1.5);
					break;
				case "effects.bleeding":
					this.spawnStatusPopup(_actor, "BLEEDING", "bleed", ic, 2.0);
					break;
			}
		}
		catch (err)
		{
		}
	}

	function onDamageReceived( _actor, _attacker, _skill, _hitInfo, _preHp, _preArmor, _bodyPart, _tileX, _tileY, _tileLevel )
	{
		local wantDmg = this.isEnabled();
		local wantStatus = this.isStatusEnabled();
		if (!wantDmg && !wantStatus)
			return;
		if (_actor == null || _hitInfo == null)
			return;
		if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
			return;

		local state = ::Tactical.State;
		if (state.isBattleEnded() || state.isInCharacterScreen() || state.isInLoadingScreen())
			return;
		if (state.m.TacticalScreen == null || !state.m.TacticalScreen.isVisible())
			return;

		// Only show on landed attacks (excludes DoTs like bleed, poison, fire, acid)
		if (!this.isAttackHit(_actor, _attacker, _skill))
			return;

		local killed = !_actor.isAlive() || _actor.isDying() || _actor.getHitpoints() <= 0;
		local postHp = killed ? 0.0 : _actor.getHitpoints().tofloat();
		local hpRemoved = ::Math.maxf(0.0, _preHp - postHp);

		// When an actor dies inside onDamageReceived, their equipped armor/helmet may already
		// be dropped onto the tile before we read getArmor(); use DamageInflictedArmor in that case.
		local armorRemoved = 0.0;
		local armorBroken = false;
		if (_preArmor > 0.0)
		{
			if (killed)
			{
				local inflicted = ("DamageInflictedArmor" in _hitInfo && _hitInfo.DamageInflictedArmor != null)
					? _hitInfo.DamageInflictedArmor.tofloat()
					: 0.0;
				armorRemoved = ::Math.minf(_preArmor, ::Math.maxf(0.0, inflicted));
			}
			else
			{
				local postArmor = _actor.getArmor(_bodyPart).tofloat();
				armorRemoved = ::Math.maxf(0.0, _preArmor - postArmor);
				if (postArmor <= 0.0 && armorRemoved > 0.0)
					armorBroken = true;
			}
		}

		if (wantDmg)
		{
			local hpPct = (_preHp > 0.0 && hpRemoved > 0.0)
				? ::Math.clamp(::Math.round((hpRemoved / _preHp) * 100.0).tointeger(), 1, 100)
				: 0;
			local armorPct = (_preArmor > 0.0 && armorRemoved > 0.0)
				? ::Math.clamp(::Math.round((armorRemoved / _preArmor) * 100.0).tointeger(), 1, 100)
				: 0;

			if (hpPct > 0 || armorPct > 0)
			{
				local camera = ::Tactical.getCamera();
				local camPos = camera.getPos();
				local uiScale = ::Settings.getVideoMode().UIScale;

				this.__ActiveUntil = ::Time.getRealTimeF() + 1.8;
				this.__LastCamKey = format("%f,%f,%f,%i,%f", camPos.X, camPos.Y, camera.Zoom, camera.Level, uiScale);
				if (!this.__LoggedOnce)
				{
					this.__LoggedOnce = true;
					::logInfo(format("QoLCollection FloatingDamage spawned: actor=%i, arm=-%i%%, hp=-%i%%, killed=%s", _actor.getID(), armorPct, hpPct, killed ? "true" : "false"));
				}
				this.callJS("QoL_spawnFloatingDamage", {
					actorId = _actor.getID(),
					wx = _tileX,
					wy = _tileY,
					tileLevel = _tileLevel,
					camX = camPos.X,
					camY = camPos.Y,
					zoom = camera.Zoom,
					camLevel = camera.Level,
					uiScale = uiScale,
					hpPct = hpPct,
					armorPct = armorPct,
					isHead = (_bodyPart == ::Const.BodyPart.Head),
					killed = killed
				});
			}
		}

		if (wantStatus && armorBroken)
		{
			local isHead = (_bodyPart == ::Const.BodyPart.Head);
			this.spawnStatusPopup(
				_actor,
				isHead ? "HELM BROKEN" : "ARMOR BROKEN",
				"break",
				isHead ? "ui/icons/armor_head.png" : "ui/icons/armor_body.png",
				0.5
			);
		}
	}
};
