::QoLCollection.HooksMod.hook("scripts/entity/tactical/actor", function(q) {
	q.setDirty = @(__original) { function setDirty( _v )
	{
		__original(_v);
		if (_v && ::Tactical.isActive())
		{
			::QoLCollection.HitchanceOverlay.markDirty();
			::QoLCollection.StatusOverlay.markDirty();
			::QoLCollection.MoraleBars.markDirty();
			::QoLCollection.StatusVisuals.markDirty();
			::QoLCollection.OneClick.markDirty();
			::QoLCollection.ActionList.markDirty();
		}
	}}.setDirty;

	q.onMovementStart = @(__original) { function onMovementStart( _tile, _numTiles )
	{
		__original(_tile, _numTiles);
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.ensureAllTinted(true);
			::QoLCollection.StatusVisuals.ensureAllPoses();
		}
	}}.onMovementStart;

	q.onMovementStep = @(__original) { function onMovementStep( _tile, _levelDifference )
	{
		local ret = __original(_tile, _levelDifference);
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.ensureAllTinted(true);
			::QoLCollection.StatusVisuals.ensureAllPoses();
		}
		return ret;
	}}.onMovementStep;

	q.onMovementFinish = @(__original) { function onMovementFinish( _tile )
	{
		__original(_tile);
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.ensureAllTinted(true);
			::QoLCollection.StatusVisuals.ensureAllPoses();
			::QoLCollection.HitchanceOverlay.markDirty(true);
			::QoLCollection.StatusOverlay.markDirty();
			::QoLCollection.MoraleBars.markDirty();
			::QoLCollection.StatusVisuals.markDirty();
			::QoLCollection.OneClick.markDirty();
			::QoLCollection.ActionList.markDirty(true);
		}
	}}.onMovementFinish;

	q.onTurnEnd = @(__original) { function onTurnEnd()
	{
		__original();
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.markDirty();
		}
	}}.onTurnEnd;

	q.onDamageReceived = @(__original) { function onDamageReceived( _attacker, _skill, _hitInfo )
	{
		local ret = __original(_attacker, _skill, _hitInfo);
		if (::Tactical.isActive())
		{
			::QoLCollection.MoraleBars.markDirty();
			::QoLCollection.StatusVisuals.markDirty();
		}
		return ret;
	}}.onDamageReceived;

	q.setHitpoints = @(__original) { function setHitpoints( _h )
	{
		__original(_h);
		if (::Tactical.isActive())
			::QoLCollection.MoraleBars.markDirty();
	}}.setHitpoints;

	q.onFactionChanged = @(__original) { function onFactionChanged()
	{
		__original();
		if (::Tactical.isActive())
		{
			::QoLCollection.MoraleBars.markDirty(true);
			::QoLCollection.StatusVisuals.markDirty(true);
		}
	}}.onFactionChanged;

	q.addDefaultStatusSprites = @(__original) { function addDefaultStatusSprites()
	{
		if ("MoraleBars" in ::QoLCollection)
			::QoLCollection.MoraleBars.initActorWorldSprites(this);
		__original();
	}}.addDefaultStatusSprites;

	q.getImagePath = @(__original) { function getImagePath()
	{
		local ret = __original();
		if ("MoraleBars" in ::QoLCollection)
			return ::QoLCollection.MoraleBars.appendWorldSpriteIgnores(ret);
		return ret;
	}}.getImagePath;

	q.kill = @(__original) { function kill( _killer = null, _skill = null, _fatalityType = ::Const.FatalityType.None, _silent = false )
	{
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.restoreActor(this, "kill");
			::QoLCollection.StatusVisuals.restoreActorPoses(this);
			::QoLCollection.StatusVisuals.markDirty(true);
			::QoLCollection.MoraleBars.hideActorWorldSprites(this);
			::QoLCollection.MoraleBars.markDirty(true);
		}

		__original(_killer, _skill, _fatalityType, _silent);
	}}.kill;

	q.onDeath = @(__original) { function onDeath( _killer, _skill, _tile, _fatalityType )
	{
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.restoreActor(this, "onDeath");
			::QoLCollection.StatusVisuals.restoreActorPoses(this);
			::QoLCollection.StatusVisuals.markDirty(true);
			::QoLCollection.MoraleBars.hideActorWorldSprites(this);
			::QoLCollection.MoraleBars.markDirty(true);
		}

		__original(_killer, _skill, _tile, _fatalityType);
	}}.onDeath;

	// Override Hardened's attack hit-chance overlay so it never duplicates over our hit-chance label.
	// Note: in Modern Hooks, `q` does not reflect new slots added by other mods via `in q`, so check hasMod.
	if (::Hooks.hasMod("mod_hardened"))
	{
		q.HD_toggleHitchanceOverlay = @(__original) { function HD_toggleHitchanceOverlay( _skillId )
		{
			if (::QoLCollection.HitchanceOverlay.isAnyOverlayEnabled())
			{
				if (("Hardened" in ::getroottable()) && ::Hardened != null && ("Private" in ::Hardened) && ::Hardened.Private != null)
				{
					::Hardened.Private.IsPreviewingAttackWithHitChance = false;
				}
				if (::Tactical.isActive())
				{
					foreach (actor in ::Tactical.Entities.getAllInstancesAsArray())
					{
						if (actor != null && ("HD_ChanceToBeHit" in actor.m))
							actor.m.HD_ChanceToBeHit = null;
					}
					if (("State" in ::Tactical) && ::Tactical.State != null && ::Tactical.State.m.TacticalScreen != null)
					{
						local oo = ::Tactical.State.m.TacticalScreen.getOrientationOverlayModule();
						if (oo != null && ("HD_fullUpdateHitchanceOverlays" in oo))
							oo.HD_fullUpdateHitchanceOverlays();
					}
				}
				::QoLCollection.HitchanceOverlay.markDirty(true);
				return;
			}
			__original(_skillId);
		}}.HD_toggleHitchanceOverlay;
	}
});

// Hook the entire actor inheritance tree for onAppearanceChanged so subclasses that override
// Saturation/Brightness (e.g. bandit leaders, swordmasters, Reforged enemies) never strip the grey tint.
::QoLCollection.HooksMod.hookTree("scripts/entity/tactical/actor", function(q) {
	q.onAppearanceChanged = @(__original) { function onAppearanceChanged( _appearance, _setDirty = true )
	{
		local wasTinted = ::Tactical.isActive() && ::QoLCollection.EndedTurnTint.isTinted(this);
		local wasPosed = ::Tactical.isActive() && ::QoLCollection.StatusVisuals.isPosed(this);
		if (wasTinted || wasPosed)
		{
			if (wasTinted)
				::QoLCollection.EndedTurnTint.restoreActor(this, "onAppearanceChanged");
			if (wasPosed)
				::QoLCollection.StatusVisuals.restoreActorPoses(this);
			__original(_appearance, false);
			if (this.isAlive())
			{
				if (wasTinted && ::QoLCollection.getSetting("TintEndedTurnCharacters") == true)
					::QoLCollection.EndedTurnTint.applyTint(this);
				if (wasPosed)
					::QoLCollection.StatusVisuals.markDirty(true);
			}
			if (_setDirty)
				this.setDirty(true);
			return;
		}

		__original(_appearance, _setDirty);
	}}.onAppearanceChanged;
});
