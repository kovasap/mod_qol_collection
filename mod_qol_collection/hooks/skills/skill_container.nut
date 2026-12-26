::QoLCollection.HooksMod.hook("scripts/skills/skill_container", function(q) {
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
