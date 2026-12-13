::QoLCollection.HooksMod.hook("scripts/entity/tactical/actor", function(q) {
	q.setDirty = @(__original) { function setDirty( _v )
	{
		__original(_v);
		if (_v && ::Tactical.isActive())
		{
			::QoLCollection.HitchanceOverlay.markDirty();
			::QoLCollection.StatusOverlay.markDirty();
			::QoLCollection.MoraleBars.markDirty();
			::QoLCollection.OneClick.markDirty();
			::QoLCollection.ActionList.markDirty();
		}
	}}.setDirty;

	q.onMovementFinish = @(__original) { function onMovementFinish( _tile )
	{
		__original(_tile);
		if (::Tactical.isActive())
		{
			::QoLCollection.HitchanceOverlay.markDirty();
			::QoLCollection.StatusOverlay.markDirty();
			::QoLCollection.MoraleBars.markDirty();
			::QoLCollection.OneClick.markDirty();
			::QoLCollection.ActionList.markDirty();
		}
	}}.onMovementFinish;

	q.onAppearanceChanged = @(__original) { function onAppearanceChanged( _appearance, _setDirty = true )
	{
		local wasTinted = ::Tactical.isActive() && ::QoLCollection.EndedTurnTint.isTinted(this);
		if (wasTinted)
		{
			::QoLCollection.EndedTurnTint.restoreActor(this);
			__original(_appearance, false);
			if (this.isAlive() && this.isTurnDone() && ::QoLCollection.getSetting("TintEndedTurnCharacters") == true)
				::QoLCollection.EndedTurnTint.applyTint(this);
			if (_setDirty)
				this.setDirty(true);
			return;
		}

		__original(_appearance, _setDirty);
	}}.onAppearanceChanged;

	q.onDamageReceived = @(__original) { function onDamageReceived( _attacker, _skill, _hitInfo )
	{
		local ret = __original(_attacker, _skill, _hitInfo);
		if (::Tactical.isActive())
			::QoLCollection.MoraleBars.markDirty();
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
			::QoLCollection.MoraleBars.markDirty(true);
	}}.onFactionChanged;

	q.kill = @(__original) { function kill( _killer = null, _skill = null, _fatalityType = ::Const.FatalityType.None, _silent = false )
	{
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.restoreActor(this);
			::QoLCollection.MoraleBars.markDirty(true);
		}

		__original(_killer, _skill, _fatalityType, _silent);
	}}.kill;

	q.onDeath = @(__original) { function onDeath( _killer, _skill, _tile, _fatalityType )
	{
		if (::Tactical.isActive())
		{
			::QoLCollection.EndedTurnTint.restoreActor(this);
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
