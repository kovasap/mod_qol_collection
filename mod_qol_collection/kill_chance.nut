// Exact combat outcome calculator for attack abilities:
// - Exact discrete "percent chance to kill if hit" across independent regular & armor rolls
// - Average percentage of armor and health taken off the target for normal (body) and headshot hits
// - Whether the average hit for each body part would kill the target
// - Effective headshot percentage including all perks, traits, backgrounds, skills, and mod modifiers
// Purely read-only (never mutates actor, skill, or item state).
::QoLCollection.KillChance <- {

	function toPct( _prob )
	{
		if (_prob <= 0.0)
			return 0;
		if (_prob >= 1.0)
			return 100;
		return ::Math.clamp(::Math.round(_prob * 100.0), 1, 99);
	}

	// Returns null if _skill is not a hitpoint-damaging attack on _target.
	// Otherwise returns:
	// {
	//   Total, Head, Body, HeadChance,
	//   BodyArmorPct, BodyHpPct, BodyAvgKills,
	//   HeadArmorPct, HeadHpPct, HeadAvgKills
	// }
	function calculate( _attacker, _skill, _target )
	{
		if (_attacker == null || _skill == null || _target == null)
			return null;

		if (!_skill.isAttack() || !_target.isAlive() || !_target.isPlacedOnMap() || !_target.isAttackable())
			return null;

		local p = _attacker.getSkills().buildPropertiesForUse(_skill, _target);
		if (p.DamageTotalMult <= 0.0)
			return null;

		local isRanged = _skill.isRanged();
		if ((isRanged ? p.RangedDamageMult : p.MeleeDamageMult) <= 0.0)
			return null;

		local skillId = _skill.getID();
		if (skillId == "actives.split_shield" || skillId == "actives.knock_back" || skillId == "actives.hook" || skillId == "actives.repel" || skillId == "actives.line_breaker")
			return null;

		if (!_skill.isUsingHitchance() && _skill.getOrder() == ::Const.SkillOrder.UtilityTargeted && skillId != "actives.rf_swordmaster_push_through" && skillId != "actives.rf_swordmaster_tackle")
			return null;

		local minRoll = ::Math.floor(p.DamageRegularMin);
		local maxRoll = ::Math.floor(p.DamageRegularMax);
		if (maxRoll < minRoll)
			maxRoll = minRoll;

		if (maxRoll <= 0 && p.DamageMinimum <= 0)
			return null;

		local canDie = _target.isAbleToDie();
		local nineLives = _target.getSkills().getSkillByID("perk.nine_lives");
		local hasNineLives = (nineLives != null && !nineLives.isSpent());
		local isLethalAllowed = canDie && !hasNineLives;

		// Headshot chance (supporting Hardened's target-aware Temp context when present)
		local headChanceRaw;
		if (("Hardened" in ::getroottable()) && ::Hardened != null && ("Temp" in ::Hardened) && ::Hardened.Temp != null)
		{
			local oldT = ::Hardened.Temp.TargetToBeHit;
			local oldS = ::Hardened.Temp.SkillToBeHitWith;
			local oldU = ::Hardened.Temp.UserWantingToHit;
			::Hardened.Temp.TargetToBeHit = ::WeakTableRef(_target);
			::Hardened.Temp.SkillToBeHitWith = ::WeakTableRef(_skill);
			::Hardened.Temp.UserWantingToHit = ::WeakTableRef(_attacker);
			try
			{
				headChanceRaw = p.getHitchance(::Const.BodyPart.Head);
			}
			catch (err)
			{
				headChanceRaw = 25;
			}
			::Hardened.Temp.TargetToBeHit = oldT;
			::Hardened.Temp.SkillToBeHitWith = oldS;
			::Hardened.Temp.UserWantingToHit = oldU;
		}
		else
		{
			headChanceRaw = p.getHitchance(::Const.BodyPart.Head);
		}

		local headChance = ::Math.clamp(::Math.floor(headChanceRaw), 0, 100);
		local bodyChance = 100 - headChance;

		local dist = _attacker.getTile().getDistanceTo(_target.getTile());
		local atkDmgMult = (isRanged ? p.RangedDamageMult : p.MeleeDamageMult) * p.DamageTotalMult;
		local regMult = p.DamageRegularMult;
		local armMult = p.DamageArmorMult;
		local distBonus = dist * p.DamageAdditionalWithEachTile;
		local directFrac = ::Math.minf(1.0, p.DamageDirectMult * (_skill.getDirectDamage() + p.DamageDirectAdd + (isRanged ? p.DamageDirectRangedAdd : p.DamageDirectMeleeAdd)));
		local hasSteelBrow = _target.getSkills().hasSkill("perk.steel_brow");
		local dmgMin = p.DamageMinimum;
		local targetHP = _target.getHitpoints();
		local targetHPMax = _target.getHitpointsMax();
		local mitMult = ::Const.Combat.ArmorDirectDamageMitigationMult;

		// Read-only defender properties (buildPropertiesForDefense has no side effects)
		local dBase = _target.getSkills().buildPropertiesForDefense(_attacker, _skill);

		// Apply read-only Nimble & Battle Forged modifiers (works across Vanilla, Reforged, and Hardened)
		local dummyHitInfo = clone ::Const.Tactical.HitInfo;
		dummyHitInfo.DamageDirect = directFrac;

		local nimble = _target.getSkills().getSkillByID("perk.nimble");
		if (nimble != null)
		{
			nimble.onBeforeDamageReceived(_attacker, _skill, dummyHitInfo, dBase);
		}

		local battleForged = _target.getSkills().getSkillByID("perk.battle_forged");
		if (battleForged != null)
		{
			battleForged.onBeforeDamageReceived(_attacker, _skill, dummyHitInfo, dBase);
		}

		// Read-only body armor attachment checks (avoiding Bone Plating state mutation)
		local bodyBlockedByBonePlating = false;
		local bodyDirectMultBonus = 1.0;
		local bodyMeleeMultBonus = 1.0;
		local bodyRangedMultBonus = 1.0;

		local bodyArmor = _target.getItems().getItemAtSlot(::Const.ItemSlot.Body);
		if (bodyArmor != null && ("getUpgrade" in bodyArmor))
		{
			local upgrade = bodyArmor.getUpgrade();
			if (upgrade != null)
			{
				local upgId = upgrade.getID();
				if (upgId == "armor_upgrade.bone_platings" && ("IsUsed" in upgrade.m) && !upgrade.m.IsUsed && directFrac < 1.0)
				{
					bodyBlockedByBonePlating = true;
				}
				else if (upgId == "armor_upgrade.additional_padding")
				{
					bodyDirectMultBonus = 0.66;
				}
				else if (upgId == "armor_upgrade.horn_plate")
				{
					bodyMeleeMultBonus = 0.9;
				}
				else if (upgId == "armor_upgrade.unhold_fur")
				{
					bodyRangedMultBonus = 0.8;
				}
			}
		}

		local n = maxRoll - minRoll + 1;
		local minFloor = ::Math.min(::Math.round(dmgMin), ::Math.round(dmgMin * dBase.DamageReceivedTotalMult));
		local curHpPct = targetHPMax > 0 ? ::Math.clamp(::Math.round((targetHP.tofloat() / targetHPMax.tofloat()) * 100.0), 0, 100) : 0;
		if (targetHP > 0 && curHpPct == 0)
			curHpPct = 1;

		local evalBodyPart = function( _bodyPart )
		{
			local isBody = (_bodyPart == ::Const.BodyPart.Body);
			local actualArmor = _target.getArmor(_bodyPart);
			local armorMax = _target.getArmorMax(_bodyPart);
			local hasArmor = (actualArmor > 0 && armorMax > 0);
			local curArmorPct = hasArmor ? ::Math.clamp(::Math.round((actualArmor.tofloat() / armorMax.tofloat()) * 100.0), 1, 100) : 0;

			if (isBody && bodyBlockedByBonePlating)
			{
				return {
					KillProb = 0.0,
					HasArmor = hasArmor,
					CurArmorPct = curArmorPct,
					ArmorPct = 0,
					ArmorErr = 0,
					RemArmorPct = 0,
					RemArmorErr = 0,
					HpPct = 0,
					HpErr = 0,
					RemHpPct = 0,
					RawRemHpPct = 0,
					RemHpErr = 0,
					AvgKills = false,
					GuaranteedKills = false
				};
			}

			local bodyDamageMult = hasSteelBrow ? 1.0 : p.DamageAgainstMult[_bodyPart];
			local defDmgMult = dBase.DamageReceivedTotalMult * (isRanged ? dBase.DamageReceivedRangedMult : dBase.DamageReceivedMeleeMult);
			if (isBody)
				defDmgMult *= (isRanged ? bodyRangedMultBonus : bodyMeleeMultBonus);

			local defDirectMult = dBase.DamageReceivedDirectMult * (isBody ? bodyDirectMultBonus : 1.0);
			local defRegMult = dBase.DamageReceivedRegularMult * defDmgMult;
			local defArmMult = dBase.DamageReceivedArmorMult * defDmgMult;
			local regReduction = dBase.DamageRegularReduction;
			local armReduction = dBase.DamageArmorReduction;
			local startArmor = directFrac < 1.0 ? (dBase.Armor[_bodyPart] * dBase.ArmorMult[_bodyPart]) : 0.0;

			local calcArmorDmg = function( _rArm )
			{
				if (directFrac >= 1.0 || startArmor <= 0.0)
					return 0.0;

				local baseArm = _rArm * armMult + distBonus;
				if (baseArm < 0.0) baseArm = 0.0;
				local effArm = (baseArm * atkDmgMult - armReduction) * defArmMult;
				local armDmg = ::Math.minf(startArmor, effArm);
				return armDmg > 0.0 ? armDmg : 0.0;
			};

			local calcDamage = function( _rReg, _rArm )
			{
				local baseReg = _rReg * regMult + distBonus;
				if (baseReg < 0.0) baseReg = 0.0;
				local effReg = (baseReg * atkDmgMult - regReduction) * defRegMult;

				local armorDmg = calcArmorDmg(_rArm);
				local armor = startArmor - armorDmg;

				local hpDmg = effReg * directFrac * defDirectMult - armor * mitMult;
				if (hpDmg < 0.0) hpDmg = 0.0;

				if (armor <= 0.0 || directFrac >= 1.0)
				{
					local overflow = effReg * ::Math.maxf(0.0, 1.0 - directFrac * defDirectMult) - armorDmg;
					if (overflow > 0.0)
						hpDmg += overflow;
				}

				hpDmg = hpDmg * bodyDamageMult;
				local rounded = ::Math.round(hpDmg);
				local finalDmg = rounded > minFloor ? rounded : minFloor;
				return finalDmg > 0 ? finalDmg : 0;
			};

			// 1. Exact average armor damage (1D O(n) sum)
			local avgArmorDmg = 0.0;
			if (startArmor > 0.0 && directFrac < 1.0)
			{
				local sumArm = 0.0;
				for (local rArm = minRoll; rArm <= maxRoll; ++rArm)
				{
					sumArm += calcArmorDmg(rArm);
				}
				avgArmorDmg = sumArm / n.tofloat();
			}

			// 2. Average HP damage & exact kill probability
			local killProb = 0.0;
			local avgHpDmg = 0.0;

			if (startArmor <= 0.0 || directFrac >= 1.0)
			{
				// 1D exact over rReg
				local kills = 0;
				local sumHp = 0.0;
				for (local rReg = minRoll; rReg <= maxRoll; ++rReg)
				{
					local d = calcDamage(rReg, minRoll);
					sumHp += d;
					if (isLethalAllowed && d >= targetHP)
						++kills;
				}
				avgHpDmg = sumHp / n.tofloat();
				killProb = kills.tofloat() / n.tofloat();
			}
			else
			{
				// Exact kill probability via O(n) two-pointer sweep
				if (isLethalAllowed)
				{
					if (calcDamage(maxRoll, maxRoll) < targetHP)
					{
						killProb = 0.0;
					}
					else if (calcDamage(minRoll, minRoll) >= targetHP)
					{
						killProb = 1.0;
					}
					else
					{
						local threshold = maxRoll + 1;
						local killingPairs = 0;
						for (local rReg = minRoll; rReg <= maxRoll; ++rReg)
						{
							while (threshold > minRoll && calcDamage(rReg, threshold - 1) >= targetHP)
							{
								--threshold;
							}
							if (threshold <= maxRoll)
							{
								killingPairs += (maxRoll - threshold + 1);
							}
						}
						killProb = killingPairs.tofloat() / (n * n).tofloat();
					}
				}

				// Average HP damage: exact 2D sum when n <= 25, stratified 17x17 grid for wide ranges
				if (n <= 25)
				{
					local sumHp = 0.0;
					for (local rReg = minRoll; rReg <= maxRoll; ++rReg)
					{
						for (local rArm = minRoll; rArm <= maxRoll; ++rArm)
						{
							sumHp += calcDamage(rReg, rArm);
						}
					}
					avgHpDmg = sumHp / (n * n).tofloat();
				}
				else
				{
					local samples = 17;
					local step = (maxRoll - minRoll).tofloat() / (samples - 1).tofloat();
					local sumHp = 0.0;
					for (local i = 0; i < samples; ++i)
					{
						local rReg = minRoll + step * i;
						for (local j = 0; j < samples; ++j)
						{
							local rArm = minRoll + step * j;
							sumHp += calcDamage(rReg, rArm);
						}
					}
					avgHpDmg = sumHp / (samples * samples).tofloat();
				}
			}

			local minArmorDmg = calcArmorDmg(minRoll);
			local maxArmorDmg = calcArmorDmg(maxRoll);
			local minArmorPct = armorMax > 0 ? ::Math.clamp(::Math.round((minArmorDmg / armorMax.tofloat()) * 100.0), 0, 100) : 0;
			local maxArmorPct = armorMax > 0 ? ::Math.clamp(::Math.round((maxArmorDmg / armorMax.tofloat()) * 100.0), 0, 100) : 0;
			local armorPct = armorMax > 0 ? ::Math.clamp(::Math.round((avgArmorDmg / armorMax.tofloat()) * 100.0), 0, 100) : 0;
			local armorErr = ::Math.max(0, ::Math.round((maxArmorPct - minArmorPct) / 2.0));
			local minRemArmorPct = actualArmor > 0 ? ::Math.clamp(::Math.round((minArmorDmg / actualArmor.tofloat()) * 100.0), 0, 100) : 0;
			local maxRemArmorPct = actualArmor > 0 ? ::Math.clamp(::Math.round((maxArmorDmg / actualArmor.tofloat()) * 100.0), 0, 100) : 0;
			local remArmorPct = actualArmor > 0 ? ::Math.clamp(::Math.round((avgArmorDmg / actualArmor.tofloat()) * 100.0), 0, 100) : 0;
			local remArmorErr = ::Math.max(0, ::Math.round((maxRemArmorPct - minRemArmorPct) / 2.0));

			local minHpDmg = calcDamage(minRoll, minRoll);
			local maxHpDmg = calcDamage(maxRoll, maxRoll);
			local minHpPct = targetHPMax > 0 ? ::Math.max(0, ::Math.round((minHpDmg.tofloat() / targetHPMax.tofloat()) * 100.0)) : 0;
			local maxHpPct = targetHPMax > 0 ? ::Math.max(0, ::Math.round((maxHpDmg.tofloat() / targetHPMax.tofloat()) * 100.0)) : 0;
			local hpPct = targetHPMax > 0 ? ::Math.max(0, ::Math.round((avgHpDmg / targetHPMax.tofloat()) * 100.0)) : 0;
			local hpErr = ::Math.max(0, ::Math.round((maxHpPct - minHpPct) / 2.0));
			local minRemHpPct = targetHP > 0 ? ::Math.max(0, ::Math.round((minHpDmg.tofloat() / targetHP.tofloat()) * 100.0)) : 0;
			local maxRemHpPct = targetHP > 0 ? ::Math.max(0, ::Math.round((maxHpDmg.tofloat() / targetHP.tofloat()) * 100.0)) : 0;
			local rawRemHpPct = targetHP > 0 ? ::Math.max(0, ::Math.round((avgHpDmg / targetHP.tofloat()) * 100.0)) : 0;
			local remHpPct = ::Math.clamp(rawRemHpPct, 0, 100);
			local remHpErr = ::Math.max(0, ::Math.round((maxRemHpPct - minRemHpPct) / 2.0));
			local avgKills = isLethalAllowed && (avgHpDmg >= targetHP);
			local guaranteedKills = isLethalAllowed && ((rawRemHpPct - remHpErr) >= 100);

			return {
				KillProb = killProb,
				HasArmor = hasArmor,
				CurArmorPct = curArmorPct,
				ArmorPct = armorPct,
				ArmorErr = armorErr,
				RemArmorPct = remArmorPct,
				RemArmorErr = remArmorErr,
				HpPct = hpPct,
				HpErr = hpErr,
				RemHpPct = remHpPct,
				RawRemHpPct = rawRemHpPct,
				RemHpErr = remHpErr,
				AvgKills = avgKills,
				GuaranteedKills = guaranteedKills
			};
		};

		local emptyPart = { KillProb = 0.0, HasArmor = false, CurArmorPct = 0, ArmorPct = 0, ArmorErr = 0, RemArmorPct = 0, RemArmorErr = 0, HpPct = 0, HpErr = 0, RemHpPct = 0, RawRemHpPct = 0, RemHpErr = 0, AvgKills = false, GuaranteedKills = false };
		local bodyRes = bodyChance > 0 ? evalBodyPart(::Const.BodyPart.Body) : emptyPart;
		local headRes = headChance > 0 ? evalBodyPart(::Const.BodyPart.Head) : emptyPart;
		local totalProb = (headChance / 100.0) * headRes.KillProb + (bodyChance / 100.0) * bodyRes.KillProb;

		return {
			Total = this.toPct(totalProb),
			Head = this.toPct(headRes.KillProb),
			Body = this.toPct(bodyRes.KillProb),
			HeadChance = headChance,
			CurHpPct = curHpPct,
			BodyHasArmor = bodyRes.HasArmor,
			BodyCurArmorPct = bodyRes.CurArmorPct,
			BodyArmorPct = bodyRes.ArmorPct,
			BodyArmorErr = bodyRes.ArmorErr,
			BodyRemArmorPct = bodyRes.RemArmorPct,
			BodyRemArmorErr = bodyRes.RemArmorErr,
			BodyHpPct = bodyRes.HpPct,
			BodyHpErr = bodyRes.HpErr,
			BodyRemHpPct = bodyRes.RemHpPct,
			BodyRawRemHpPct = bodyRes.RawRemHpPct,
			BodyRemHpErr = bodyRes.RemHpErr,
			BodyAvgKills = bodyRes.AvgKills,
			BodyGuaranteedKills = bodyRes.GuaranteedKills,
			HeadHasArmor = headRes.HasArmor,
			HeadCurArmorPct = headRes.CurArmorPct,
			HeadArmorPct = headRes.ArmorPct,
			HeadArmorErr = headRes.ArmorErr,
			HeadRemArmorPct = headRes.RemArmorPct,
			HeadRemArmorErr = headRes.RemArmorErr,
			HeadHpPct = headRes.HpPct,
			HeadHpErr = headRes.HpErr,
			HeadRemHpPct = headRes.RemHpPct,
			HeadRawRemHpPct = headRes.RawRemHpPct,
			HeadRemHpErr = headRes.RemHpErr,
			HeadAvgKills = headRes.AvgKills,
			HeadGuaranteedKills = headRes.GuaranteedKills
		};
	}
};
