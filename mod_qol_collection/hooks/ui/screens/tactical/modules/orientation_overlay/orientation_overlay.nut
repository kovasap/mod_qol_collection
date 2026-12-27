::QoLCollection.HooksMod.hook("scripts/ui/screens/tactical/modules/orientation_overlay/orientation_overlay", function(q) {
	// Per-frame driver during tactical combat.
	// Runs after vanilla, Reforged, and Hardened hooks so we can observe their overlay state.
	q.update = @(__original) { function update()
	{
		__original();
		::QoLCollection.OneClick.onFrame();
		::QoLCollection.ActionList.onFrame();
		::QoLCollection.HitchanceOverlay.onFrame();
		::QoLCollection.StatusOverlay.onFrame();
		::QoLCollection.MoraleBars.onFrame();
		::QoLCollection.StatusVisuals.onFrame();
		::QoLCollection.BagSwapBar.onFrame();
		::QoLCollection.EndedTurnTint.onFrame();
	}}.update;

	// Suppress Hardened's duplicate enemy attack hit-chance overlay (preserving player ZOC dodge preview)
	if (::Hooks.hasMod("mod_hardened"))
	{
		q.HD_getActorOverlayEntry = @(__original) { function HD_getActorOverlayEntry( _actor )
		{
			local entry = __original(_actor);
			if (_actor != null && !_actor.isPlayerControlled() && ::QoLCollection.HitchanceOverlay.shouldSuppressHardenedOverlay())
			{
				entry.visible = false;
				if ("chanceToBeHit" in entry)
					delete entry.chanceToBeHit;
			}
			return entry;
		}}.HD_getActorOverlayEntry;
	}
});
