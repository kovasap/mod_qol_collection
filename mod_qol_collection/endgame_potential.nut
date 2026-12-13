// Endgame Potential (Expected Level-11 Attribute Projection) calculator.
// Ported from mod_balanced_backgrounds for Vanilla, Reforged, and Hardened compatibility.
// Computes each attribute's expected Level-11 value if chosen on every remaining level-up,
// including traits, permanent injuries, and talent stars/Xs while excluding gear and
// temporary injuries/effects. Purely read-only.
::QoLCollection.EndgamePotential <- {

	function roundInt( _x )
	{
		return _x >= 0.0 ? ::Math.floor(_x + 0.5).tointeger() : (-::Math.floor(-_x + 0.5)).tointeger();
	}

	function normalizeTalentValue( _t )
	{
		return _t >= 128 ? (_t - 256) : _t;
	}

	function hasMod( _modId )
	{
		return ("Hooks" in ::getroottable()) && ::Hooks.hasMod(_modId);
	}

	function getLevelUpExpectation( _attrIdx, _talent )
	{
		local lvlCfg = ::Const.AttributesLevelUp[_attrIdx];
		local baseMin = lvlCfg.Min;
		local baseMax = lvlCfg.Max;
		local minGain = baseMin;
		local maxGain = baseMax;
		local avgGain = 0.5 * (baseMin + baseMax);

		if (_talent < 0)
		{
			minGain = baseMin;
			maxGain = ::Math.max(baseMin, baseMax + _talent);
			avgGain = 0.5 * (minGain + maxGain);
		}
		else if (_talent == 1)
		{
			minGain = baseMin + 1;
			maxGain = baseMax;
			avgGain = 0.5 * (minGain + maxGain);
		}
		else if (_talent == 2)
		{
			if (this.hasMod("mod_hardened"))
			{
				minGain = baseMin + 1;
				maxGain = baseMax + 1;
				avgGain = 0.5 * (minGain + maxGain);
			}
			else if (this.hasMod("mod_reforged"))
			{
				minGain = baseMax - 1;
				maxGain = baseMax + 1;
				avgGain = baseMax.tofloat();
			}
			else
			{
				minGain = baseMax;
				maxGain = baseMax;
				avgGain = baseMax.tofloat();
			}
		}
		else if (_talent >= 3)
		{
			minGain = baseMin + 2;
			maxGain = baseMax + 1;
			avgGain = 0.5 * (minGain + maxGain);
		}

		return {
			Min = minGain,
			Max = maxGain,
			Avg = avgGain
		};
	}

	function computeExpectedProjectedStats( _actor )
	{
		if (_actor == null || !("getTalents" in _actor))
			return null;

		// Prefer Reforged/Hardened's native getProjectedAttributes() when available
		if ("getProjectedAttributes" in _actor)
		{
			local proj = _actor.getProjectedAttributes();
			if (proj != null && proj.len() >= ::Const.Attributes.COUNT)
			{
				local self = this;
				local midAt = function( _idx )
				{
					local pair = proj[_idx];
					return (pair != null && pair.len() >= 2) ? self.roundInt(0.5 * (pair[0] + pair[1])) : 0;
				};

				return {
					Hitpoints    = midAt(::Const.Attributes.Hitpoints),
					Fatigue      = midAt(::Const.Attributes.Fatigue),
					Bravery      = midAt(::Const.Attributes.Bravery),
					Initiative   = midAt(::Const.Attributes.Initiative),
					MeleeSkill   = midAt(::Const.Attributes.MeleeSkill),
					RangeSkill   = midAt(::Const.Attributes.RangedSkill),
					MeleeDefense = midAt(::Const.Attributes.MeleeDefense),
					RangeDefense = midAt(::Const.Attributes.RangedDefense)
				};
			}
		}

		// Standalone fallback (Vanilla and any mod without getProjectedAttributes)
		local baseProps = _actor.getBaseProperties().getClone();
		local skills = _actor.getSkills();

		if (skills != null)
		{
			local wasUpdating = skills.m.IsUpdating;
			skills.m.IsUpdating = true;

			foreach (s in skills.getSkillsByFunction(@( _skill ) _skill.isType(::Const.SkillType.Trait) || _skill.isType(::Const.SkillType.PermanentInjury)))
			{
				s.onUpdate(baseProps);
			}

			skills.m.IsUpdating = wasUpdating;
		}

		local remaining = ::Math.max(0, ::Const.XP.MaxLevelWithPerkpoints - _actor.getLevel() + _actor.getLevelUps());
		local talents = _actor.getTalents();
		local self = this;

		local projVal = function( _attrIdx, _baseVal )
		{
			local t = (talents != null && _attrIdx < talents.len()) ? self.normalizeTalentValue(talents[_attrIdx]) : 0;
			local exp = self.getLevelUpExpectation(_attrIdx, t);
			return self.roundInt(_baseVal + remaining * exp.Avg);
		};

		return {
			Hitpoints    = projVal(::Const.Attributes.Hitpoints, baseProps.getHitpoints()),
			Fatigue      = projVal(::Const.Attributes.Fatigue, baseProps.getStamina()),
			Bravery      = projVal(::Const.Attributes.Bravery, baseProps.getBravery()),
			Initiative   = projVal(::Const.Attributes.Initiative, baseProps.getInitiative()),
			MeleeSkill   = projVal(::Const.Attributes.MeleeSkill, baseProps.getMeleeSkill()),
			RangeSkill   = projVal(::Const.Attributes.RangedSkill, baseProps.getRangedSkill()),
			MeleeDefense = projVal(::Const.Attributes.MeleeDefense, baseProps.getMeleeDefense()),
			RangeDefense = projVal(::Const.Attributes.RangedDefense, baseProps.getRangedDefense())
		};
	}
};
