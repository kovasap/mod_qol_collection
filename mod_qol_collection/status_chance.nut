// Generic status-effect chance calculator for abilities that deal reduced or zero weapon damage
// while applying a status effect or displacement (e.g. Knock Out, Strike Down, Knock Over,
// Knock Back, Hook, Repel, Disarm, Shield Bash, Bearded Blade, Hook Shield, Throw Net,
// Throw Flash Pot, Throw Acid Flask, Taunt, Line Breaker, and modded equivalents).
// Purely read-only (never mutates actor, skill, or item state).
::QoLCollection.StatusChance <- {

	function toPct( _prob )
	{
		if (_prob <= 0.0)
			return 0;
		if (_prob >= 1.0)
			return 100;
		return ::Math.clamp(::Math.round(_prob * 100.0), 1, 99);
	}

	function unwrapItem( _item )
	{
		if (_item == null)
			return null;
		if (_item instanceof ::WeakTableRef)
			return _item.isNull() ? null : _item.get();
		return _item;
	}

	// Returns true if _skill deals zero weapon damage or reduced damage compared to a normal attack.
	function isReducedOrZeroDamage( _attacker, _skill, _target, _skillProps )
	{
		local skillId = _skill.getID();

		// Exclude full-damage utility attacks that invoke a free weapon AOO or charge attack
		if (skillId == "actives.rf_swordmaster_kick"
			|| skillId == "actives.rf_swordmaster_push_through"
			|| skillId == "actives.rf_swordmaster_tackle"
			|| skillId == "actives.gore"
			|| skillId == "actives.charge")
		{
			return false;
		}

		// Non-attack targeted skills (e.g. Taunt, Hook Shield) deal zero weapon damage
		if (!_skill.isAttack())
			return true;

		if (_skillProps.DamageTotalMult <= 0.0)
			return true;

		local dmgTypeMult = _skill.isRanged() ? _skillProps.RangedDamageMult : _skillProps.MeleeDamageMult;
		if (dmgTypeMult <= 0.0)
			return true;

		if (_skillProps.DamageRegularMax <= 0 && _skillProps.DamageMinimum <= 0)
			return true;

		// Targeted utility skills (Knock Back, Hook, Repel, Throw Net, Flash Pot, Net Pull, Line Breaker, etc.)
		if (_skill.getOrder() == ::Const.SkillOrder.UtilityTargeted)
			return true;

		// Compare DamageTotalMult against sibling offensive attacks from the same weapon (immune to attacker-wide buffs/debuffs),
		// falling back to the attacker's baseline CurrentProperties.DamageTotalMult.
		local refMult = _attacker.getCurrentProperties().DamageTotalMult;
		local myItem = this.unwrapItem(_skill.getItem());
		if (myItem != null)
		{
			local maxSiblingMult = 0.0;
			foreach (other in _attacker.getSkills().queryActives())
			{
				if (other == null || other == _skill || other.isGarbage())
					continue;
				if (!other.isAttack() || !other.isTargeted() || !other.isUsingHitchance())
					continue;
				if (other.getOrder() != ::Const.SkillOrder.OffensiveTargeted)
					continue;
				if (this.unwrapItem(other.getItem()) != myItem)
					continue;

				local savedOtherHCB = ("m" in other && "HitChanceBonus" in other.m) ? other.m.HitChanceBonus : null;
				local otherProps = _attacker.getSkills().buildPropertiesForUse(other, _target);
				if (savedOtherHCB != null)
					other.m.HitChanceBonus = savedOtherHCB;
				if (otherProps.DamageTotalMult > maxSiblingMult)
					maxSiblingMult = otherProps.DamageTotalMult;
			}
			if (maxSiblingMult > 0.0)
				refMult = maxSiblingMult;
		}

		if (refMult > 0.0 && _skillProps.DamageTotalMult < refMult * 0.90)
			return true;

		return false;
	}

	// Extracts a percentage value (0..100) from a tooltip text line (e.g. "Has a [color=...]75%[/color] chance to ...")
	function extractPercentFromText( _text )
	{
		if (_text == null || typeof _text != "string")
			return null;

		local pctIdx = _text.find("%");
		while (pctIdx != null)
		{
			local start = pctIdx - 1;
			while (start >= 0 && _text[start] >= '0' && _text[start] <= '9')
				--start;

			if (start < pctIdx - 1)
			{
				// Ignore signed hit-chance bonuses like "+25%" or "-15%"
				if (start < 0 || (_text[start] != '+' && _text[start] != '-'))
				{
					local val = _text.slice(start + 1, pctIdx).tointeger();
					if (val >= 0 && val <= 100)
						return val;
				}
			}
			pctIdx = _text.find("%", pctIdx + 1);
		}

		return null;
	}

	// Generic detection of status effect & on-hit chance (0..100) from skill fields, mechanics, and tooltip text.
	// Returns null if _skill does not apply a status effect / displacement.
	// Otherwise returns { OnHitChance = 0..100, Label = "...", Reason = null|"..." }.
	function detectOnHitEffect( _attacker, _skill, _target )
	{
		local skillId = _skill.getID();

		// Never treat shield destruction or pure terrain/damage bombs as status-effect skills
		if (skillId == "actives.split_shield"
			|| skillId == "actives.throw_smoke_bomb"
			|| skillId == "actives.throw_fire_bomb"
			|| skillId == "actives.throw_holy_water")
		{
			return null;
		}

		local tp = _target.getCurrentProperties();
		local ap = _attacker.getCurrentProperties();
		local userTile = _attacker.getTile();
		local targetTile = _target.getTile();

		// 1. Stun skills (Knock Out, Strike Down, Knock Over, Golem Knock Out, and modded StunChance skills)
		if (("StunChance" in _skill.m) && _skill.m.StunChance > 0)
		{
			local chance = _skill.m.StunChance;
			if (ap.IsSpecializedInMaces && (skillId == "actives.knock_out" || skillId == "actives.knock_over" || skillId == "actives.strike_down"))
				chance = 100;

			if (tp.IsImmuneToStun)
				return { OnHitChance = 0, Label = "Stun", Reason = "Immune to Stun" };

			local existingStun = _target.getSkills().getSkillByID("effects.stunned");
			if (existingStun != null)
			{
				// Hardened Strike Down can overwrite a shorter stun if HD_StunDuration > current turns
				if (("HD_StunDuration" in _skill.m) && existingStun.getTurns() < _skill.m.HD_StunDuration)
				{
					// Allowed to upgrade stun duration
				}
				else
				{
					return { OnHitChance = 0, Label = "Stun", Reason = "Already Stunned" };
				}
			}

			return { OnHitChance = ::Math.clamp(chance, 0, 100), Label = "Stun", Reason = null };
		}

		// 2. Pull / Knock Back / Displacement skills (Knock Back, Hook, Repel, Line Breaker, Net Pull, etc.)
		if (("getPulledToTile" in _skill) || ("findTileToKnockBackTo" in _skill)
			|| skillId == "actives.knock_back" || skillId == "actives.hook" || skillId == "actives.repel"
			|| skillId == "actives.line_breaker" || skillId == "actives.rf_net_pull")
		{
			local isPull = (("getPulledToTile" in _skill) || skillId == "actives.hook" || skillId == "actives.rf_net_pull");
			local label = isPull ? "Pull" : "Knock Back";

			if (tp.IsImmuneToKnockBackAndGrab)
				return { OnHitChance = 0, Label = label, Reason = "Immune to " + label };

			if (tp.IsRooted)
				return { OnHitChance = 0, Label = label, Reason = "Target is Rooted" };

			local destTile = null;
			if ("getPulledToTile" in _skill)
				destTile = _skill.getPulledToTile(userTile, targetTile);
			else if ("findTileToKnockBackTo" in _skill)
				destTile = _skill.findTileToKnockBackTo(userTile, targetTile);
			else
				destTile = targetTile;

			if (destTile == null)
				return { OnHitChance = 0, Label = label, Reason = "No open tile" };

			if (skillId == "actives.rf_net_pull" && tp.IsImmuneToRoot)
				return { OnHitChance = 100, Label = "Pull", Reason = null };

			return { OnHitChance = 100, Label = label, Reason = null };
		}

		// 3. Disarm skills (Disarm, Hardened Bearded Blade, etc.)
		if (skillId == "actives.disarm" || skillId == "actives.hd_bearded_blade")
		{
			if (tp.IsImmuneToDisarm)
				return { OnHitChance = 0, Label = "Disarm", Reason = "Immune to Disarm" };

			if (skillId == "actives.disarm" && tp.IsStunned)
				return { OnHitChance = 0, Label = "Disarm", Reason = "Target is Stunned" };

			return { OnHitChance = 100, Label = "Disarm", Reason = null };
		}

		// 4. Daze skills (Reforged Shield Bash, Throw Flash Pot, etc.)
		if (skillId == "actives.rf_shield_bash" || skillId == "actives.throw_daze_bomb")
		{
			if (tp.IsImmuneToDaze)
				return { OnHitChance = 0, Label = "Daze", Reason = "Immune to Daze" };

			return { OnHitChance = 100, Label = "Daze", Reason = null };
		}

		// 5. Net / Root skills
		if (skillId == "actives.throw_net" || skillId == "actives.rf_schrat_small_root")
		{
			local label = skillId == "actives.throw_net" ? "Net" : "Root";
			if (tp.IsImmuneToRoot)
				return { OnHitChance = 0, Label = label, Reason = "Immune to Root" };
			if (tp.IsRooted)
				return { OnHitChance = 0, Label = label, Reason = "Already Rooted" };

			return { OnHitChance = 100, Label = label, Reason = null };
		}

		// 6. Acid Flask
		if (skillId == "actives.throw_acid_flask")
		{
			if (_target.getFlags().has("lindwurm"))
				return { OnHitChance = 0, Label = "Acid", Reason = "Immune to Acid" };

			local bodyImmune = _target.getFlags().has("body_immune_to_acid") || _target.getArmor(::Const.BodyPart.Body) <= 0;
			local headImmune = _target.getFlags().has("head_immune_to_acid") || _target.getArmor(::Const.BodyPart.Head) <= 0;
			if (bodyImmune && headImmune)
				return { OnHitChance = 0, Label = "Acid", Reason = "No vulnerable armor" };

			return { OnHitChance = 100, Label = "Acid", Reason = null };
		}

		// 7. Reforged Grave Chill Bomb
		if (skillId == "actives.rf_throw_grave_chill_bomb")
		{
			if (tp.IsImmuneToPoison || _target.getFlags().has("undead") || tp.FatigueEffectMult == 0.0)
				return { OnHitChance = 0, Label = "Chill", Reason = "Immune" };

			return { OnHitChance = 100, Label = "Chill", Reason = null };
		}

		// 8. Reforged Hook Shield
		if (skillId == "actives.rf_hook_shield")
		{
			if (!_target.isArmedWithShield())
				return { OnHitChance = 0, Label = "Hook Shield", Reason = "No shield" };

			return { OnHitChance = 100, Label = "Hook Shield", Reason = null };
		}

		// 9. Taunt
		if (skillId == "actives.taunt")
		{
			return { OnHitChance = 100, Label = "Taunt", Reason = null };
		}

		// 10. Generic fallback for any other modded reduced/zero-damage skill that applies a status effect
		local tooltip = _skill.getTooltip();
		if (tooltip == null)
			return null;

		foreach (entry in tooltip)
		{
			if (entry == null || !("text" in entry) || typeof entry.text != "string")
				continue;
			if (("type" in entry) && (entry.type == "title" || entry.type == "description"))
				continue;
			if (("icon" in entry) && typeof entry.icon == "string")
			{
				local iconLower = entry.icon.tolower();
				if (iconLower.find("warning") != null || iconLower.find("vision") != null || iconLower.find("hitchance") != null)
					continue;
			}

			local lower = entry.text.tolower();
			if (lower.find("cannot be used") != null || lower.find("can not be used") != null || lower.find("while rooted") != null || lower.find("while stunned") != null)
				continue;

			local parsedPct = this.extractPercentFromText(entry.text);
			local baseChance = parsedPct != null ? parsedPct : 100;

			if (lower.find("stun") != null)
			{
				if (tp.IsImmuneToStun)
					return { OnHitChance = 0, Label = "Stun", Reason = "Immune to Stun" };
				if (_target.getSkills().hasSkill("effects.stunned"))
					return { OnHitChance = 0, Label = "Stun", Reason = "Already Stunned" };
				return { OnHitChance = baseChance, Label = "Stun", Reason = null };
			}
			if (lower.find("daze") != null)
			{
				if (tp.IsImmuneToDaze)
					return { OnHitChance = 0, Label = "Daze", Reason = "Immune to Daze" };
				return { OnHitChance = baseChance, Label = "Daze", Reason = null };
			}
			if (lower.find("disarm") != null)
			{
				if (tp.IsImmuneToDisarm)
					return { OnHitChance = 0, Label = "Disarm", Reason = "Immune to Disarm" };
				return { OnHitChance = baseChance, Label = "Disarm", Reason = null };
			}
			if (lower.find("stagger") != null)
			{
				return { OnHitChance = baseChance, Label = "Stagger", Reason = null };
			}
			if (lower.find("root") != null || lower.find("ensnare") != null || lower.find("trap in net") != null)
			{
				if (tp.IsImmuneToRoot)
					return { OnHitChance = 0, Label = "Root", Reason = "Immune to Root" };
				if (tp.IsRooted)
					return { OnHitChance = 0, Label = "Root", Reason = "Already Rooted" };
				return { OnHitChance = baseChance, Label = "Root", Reason = null };
			}
			if (lower.find("poison") != null)
			{
				if (tp.IsImmuneToPoison)
					return { OnHitChance = 0, Label = "Poison", Reason = "Immune to Poison" };
				return { OnHitChance = baseChance, Label = "Poison", Reason = null };
			}
			if (lower.find("bleed") != null)
			{
				if (tp.IsImmuneToBleeding)
					return { OnHitChance = 0, Label = "Bleed", Reason = "Immune to Bleeding" };
				return { OnHitChance = baseChance, Label = "Bleed", Reason = null };
			}
			if (lower.find("debilitat") != null || lower.find("wither") != null || lower.find("sleep") != null || lower.find("charm") != null)
			{
				return { OnHitChance = baseChance, Label = "Status", Reason = null };
			}
		}

		return null;
	}

	// Returns null if _skill is NOT a reduced/zero-damage status-effect skill on _target.
	// Otherwise returns:
	// {
	//   Chance = 0..100,       // Overall probability the status effect will be applied
	//   OnHitChance = 0..100,  // Conditional probability on hit (or direct probability if no hitchance)
	//   Label = "Stun",        // Human-readable status name for tooltips
	//   Reason = null | "..."  // Explanation when OnHitChance == 0 (immunity / already affected / blocked)
	// }
	function calculate( _attacker, _skill, _target, _hitchance = null )
	{
		if (_attacker == null || _skill == null || _target == null)
			return null;

		if (!_skill.isTargeted() || !_target.isAlive() || !_target.isPlacedOnMap() || !_target.isAttackable())
			return null;

		local savedHCB = ("m" in _skill && "HitChanceBonus" in _skill.m) ? _skill.m.HitChanceBonus : null;
		local p = _attacker.getSkills().buildPropertiesForUse(_skill, _target);
		if (savedHCB != null)
			_skill.m.HitChanceBonus = savedHCB;
		if (!this.isReducedOrZeroDamage(_attacker, _skill, _target, p))
			return null;

		local effect = this.detectOnHitEffect(_attacker, _skill, _target);
		if (effect == null)
			return null;

		local overallChance = effect.OnHitChance;
		if (overallChance > 0 && _hitchance != null)
		{
			overallChance = this.toPct((_hitchance / 100.0) * (effect.OnHitChance / 100.0));
		}

		return {
			Chance = overallChance,
			OnHitChance = effect.OnHitChance,
			Label = effect.Label,
			Reason = effect.Reason
		};
	}
};
