// When Hardened is installed, extend the bandage injury treatment window from 1 round
// to 2 rounds after receiving a fresh temporary injury (1 additional turn).
if (::Hooks.hasMod("mod_hardened"))
{
	::QoLCollection.HooksMod.hook("scripts/skills/actives/bandage_ally_skill", function(q) {
		q.m.TreatableRoundWindow = 2;

		q.QoL_syncTreatableWindow <- function()
		{
			this.m.TreatableRoundWindow = ::QoLCollection.getSetting("ExtendHardenedBandageWindow") == true ? 2 : 1;
		};

		q.create = @(__original) { function create()
		{
			__original();
			this.QoL_syncTreatableWindow();
		}}.create;

		q.HD_hasTreatableEffects = @(__original) { function HD_hasTreatableEffects( _target )
		{
			this.QoL_syncTreatableWindow();
			return __original(_target);
		}}.HD_hasTreatableEffects;

		q.onUse = @(__original) { function onUse( _user, _targetTile )
		{
			this.QoL_syncTreatableWindow();
			return __original(_user, _targetTile);
		}}.onUse;

		q.getTooltip = @(__original) { function getTooltip()
		{
			this.QoL_syncTreatableWindow();
			local ret = __original();
			if (this.m.TreatableRoundWindow == 2)
			{
				foreach (entry in ret)
				{
					if (entry != null && ("id" in entry) && entry.id == 10 && ("text" in entry))
					{
						entry.text = ::Reforged.Mod.Tooltips.parseString(
							"Target yourself or an ally who is not [Engaged in Melee|Concept.ZoneOfControl]. Remove [$ $|Skill+bleeding_effect] from that target and treat any [Injuries|Concept.InjuryTemporary] received within the last " + ::MSU.Text.colorPositive("2") + " [rounds|Concept.Round]"
						);
						break;
					}
				}
			}
			return ret;
		}}.getTooltip;
	});
}
