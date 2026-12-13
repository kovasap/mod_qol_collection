// Attach Build Notes, Stat Priorities, and expected Level-11 Endgame Potential
// to Character Screen UI payloads.
::QoLCollection.HooksMod.hook("scripts/ui/global/data_helper", function(q) {
	q.addCharacterToUIData = @(__original) { function addCharacterToUIData( _entity, _target )
	{
		__original(_entity, _target);
		_target.qolBuildNotes <- ::QoLCollection.BuildNotes.getNotes(_entity);
	}}.addCharacterToUIData;

	q.addStatsToUIData = @(__original) { function addStatsToUIData( _entity, _target )
	{
		__original(_entity, _target);
		_target.qolStatPriorities <- ::QoLCollection.BuildNotes.getStatPriorities(_entity);

		local proj = ::QoLCollection.EndgamePotential.computeExpectedProjectedStats(_entity);
		if (proj != null)
		{
			_target.qolProjHitpoints    <- proj.Hitpoints;
			_target.qolProjFatigue      <- proj.Fatigue;
			_target.qolProjBravery      <- proj.Bravery;
			_target.qolProjInitiative   <- proj.Initiative;
			_target.qolProjMeleeSkill   <- proj.MeleeSkill;
			_target.qolProjRangeSkill   <- proj.RangeSkill;
			_target.qolProjMeleeDefense <- proj.MeleeDefense;
			_target.qolProjRangeDefense <- proj.RangeDefense;
		}
	}}.addStatsToUIData;
});
