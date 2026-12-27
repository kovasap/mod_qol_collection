::QoLCollection.HooksMod.hook("scripts/skills/skill_container", function(q) {
	q.add = @(__original) { function add( _skill, _order = 0 )
	{
		__original(_skill, _order);
		if (::Tactical.isActive() && _skill != null && ("FloatingDamage" in ::QoLCollection) && ::QoLCollection.FloatingDamage.isStatusEnabled())
		{
			local actor = this.getActor();
			if (actor != null)
				::QoLCollection.FloatingDamage.onSkillAdded(actor, _skill);
		}
	}}.add;

	q.update = @(__original) { function update()
	{
		__original();
		if (!this.m.IsUpdating && ::Tactical.isActive())
		{
			local actor = this.getActor();
			if (actor != null && actor.isAlive() && (!("MV_IsDoingPreviewUpdate" in actor.m) || !actor.m.MV_IsDoingPreviewUpdate))
			{
				::QoLCollection.HitchanceOverlay.markDirty();
				::QoLCollection.StatusOverlay.markDirty();
				::QoLCollection.MoraleBars.markDirty();
				::QoLCollection.StatusVisuals.markDirty();
				::QoLCollection.OneClick.markDirty();
				::QoLCollection.ActionList.markDirty();
			}
		}
	}}.update;
});
