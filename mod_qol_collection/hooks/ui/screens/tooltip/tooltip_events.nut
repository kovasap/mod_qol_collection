::QoLCollection.HooksMod.hook("scripts/ui/screens/tooltip/tooltip_events", function(q) {
	q.general_queryUIElementTooltipData = @(__original) { function general_queryUIElementTooltipData( _entityId, _elementId, _elementOwner )
	{
		if (typeof _elementId == "string")
		{
			if (_elementId.len() > 10 && _elementId.slice(0, 10) == "qol_skill:")
			{
				return ::QoLCollection.OneClick.buildSkillButtonTooltip(_entityId, _elementId.slice(10), _elementOwner);
			}

			if (_elementId == "character-screen.stats-module.QoLEndgamePotentialCheckbox")
			{
				return [
					{
						id = 1,
						type = "title",
						text = "Endgame Potential"
					},
					{
						id = 2,
						type = "description",
						text = "Display each attribute's expected value at Level 11 if chosen on every remaining level-up (including traits, permanent injuries, and talent stars, while ignoring armor, weapons, and temporary injuries)."
					}
				];
			}
		}

		return __original(_entityId, _elementId, _elementOwner);
	}}.general_queryUIElementTooltipData;
});
