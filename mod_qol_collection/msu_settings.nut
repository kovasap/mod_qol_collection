local page = ::QoLCollection.Mod.ModSettings.addPage("General");

local onSettingChanged = function( _oldValue )
{
	if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		return;

	if ("HitchanceOverlay" in ::QoLCollection)
		::QoLCollection.HitchanceOverlay.markDirty(true);

	if ("OneClick" in ::QoLCollection)
	{
		::QoLCollection.OneClick.clear();
		::QoLCollection.OneClick.markDirty(true);
	}

	if ("ActionList" in ::QoLCollection)
	{
		::QoLCollection.ActionList.clear();
		::QoLCollection.ActionList.markDirty(true);
	}

	if ("StatusOverlay" in ::QoLCollection)
	{
		::QoLCollection.StatusOverlay.clear();
		::QoLCollection.StatusOverlay.markDirty(true);
	}

	if ("MoraleBars" in ::QoLCollection)
	{
		::QoLCollection.MoraleBars.clear();
		::QoLCollection.MoraleBars.markDirty(true);
	}

	if ("EndedTurnTint" in ::QoLCollection)
	{
		::QoLCollection.EndedTurnTint.onSettingChanged();
	}
};

page.addBooleanSetting(
	"EnableActionListMenu",
	::QoLCollection.Defaults.EnableActionListMenu,
	"Skill-Bar Target Lists",
	"Display a vertical list of clickable target portraits directly above each usable targeted ability icon in the bottom skill bar for one-click execution. Replaces per-tile floating ability bars while enabled."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ActionListRemainingDmgFormat",
	::QoLCollection.Defaults.ActionListRemainingDmgFormat,
	"Action List: Remaining Armor & Health %",
	"Show the average percent (+/- error) of remaining armor and health removed by each attack in the Action List (displaying just a skull when guaranteed to exceed 100% even at minimum roll). Disable to show the full current-minus-max percentage format."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"EnableOneClickAbilities",
	::QoLCollection.Defaults.EnableOneClickAbilities,
	"One-Click Ability Use",
	"Hovering over tiles in combat displays available abilities directly over the tile for immediate preview and one-click execution."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"AlwaysShowAbilityMenus",
	::QoLCollection.Defaults.AlwaysShowAbilityMenus,
	"Always Show All Character Ability Menus",
	"Always display all available ability menus on every valid character simultaneously instead of only appearing on hover."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"AvoidCharactersInMenuPlacement",
	::QoLCollection.Defaults.AvoidCharactersInMenuPlacement,
	"Avoid Overlapping Characters",
	"Dynamically position floating ability menus so they avoid covering characters on the tactical map whenever possible."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"AbilityMenuOffsetX",
	::QoLCollection.Defaults.AbilityMenuOffsetX,
	-150,
	150,
	5,
	"Ability Menu X Offset (px)",
	"Horizontal offset in pixels for the ability menu relative to its tile. Negative shifts left, positive shifts right."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"AbilityMenuOffsetY",
	::QoLCollection.Defaults.AbilityMenuOffsetY,
	-150,
	150,
	5,
	"Ability Menu Y Offset (px)",
	"Vertical offset in pixels for the ability menu relative to its tile. Negative shifts up, positive shifts down."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"AbilityMenuScale",
	::QoLCollection.Defaults.AbilityMenuScale,
	0.5,
	1.5,
	0.05,
	"Ability Menu Scale",
	"Overall size multiplier for the floating ability menus (0.5 = half size, 1.0 = default, 1.5 = 150%). Automatically scales with camera zoom."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"AbilityMenuOpacity",
	::QoLCollection.Defaults.AbilityMenuOpacity,
	0.15,
	1.0,
	0.05,
	"Ability Menu & Stats Opacity",
	"Transparency of the ability menus and stat overlays (0.15 = very transparent, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowSkillAPCost",
	::QoLCollection.Defaults.ShowSkillAPCost,
	"Show Skill AP Cost on Icons",
	"Display the Action Point cost number badge in the top-right corner of ability icons."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowWeaponSwaps",
	::QoLCollection.Defaults.ShowWeaponSwaps,
	"Weapon Swap on Self Hover",
	"When hovering over the acting character, display bag weapons and offhand items for quick one-click swapping."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowKillChance",
	::QoLCollection.Defaults.ShowKillChance,
	"Show Chance to Kill",
	"Display the exact percent chance to kill the target if an attack hits (hidden automatically when 0%)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"EnableBaseHitchanceOverlay",
	::QoLCollection.Defaults.EnableBaseHitchanceOverlay,
	"Always Show Base Hit Chances",
	"Display the active character's base chance to hit all targetable enemies before selecting any abilities."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowOverlayArmorDmgPct",
	::QoLCollection.Defaults.ShowOverlayArmorDmgPct,
	"Show Blinking Armor Damage Preview on Bars",
	"Show a blinking preview overlay on each targetable enemy's compact armor bar indicating how much armor the attack would remove (using whichever body part is more likely to be hit)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowOverlayHealthDmgPct",
	::QoLCollection.Defaults.ShowOverlayHealthDmgPct,
	"Show Blinking Health Damage Preview on Bars",
	"Show a blinking preview overlay on each targetable enemy's compact health bar indicating how much health the attack would remove (using whichever body part is more likely to be hit)."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"HitchanceOverlayScale",
	::QoLCollection.Defaults.HitchanceOverlayScale,
	0.6,
	1.8,
	0.1,
	"Hit Chance Label Scale",
	"Size multiplier for the hit-chance numbers shown on enemies."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"EnableTacticalStatusIcons",
	::QoLCollection.Defaults.EnableTacticalStatusIcons,
	"Show Tactical Status & Turn Order Icons",
	"Display turn order numbers, waited status, and active status/injury icons on each visible character during tactical combat."
).addAfterChangeCallback(onSettingChanged);

page.addEnumSetting(
	"TacticalStatusIconsLayout",
	::QoLCollection.Defaults.TacticalStatusIconsLayout,
	["Bottom Row", "Top of Head", "Left Column"],
	"Status & Turn Order Position",
	"Place each character's turn order number and status/injury icons in a horizontal row below the character, on top of their head, or in a vertical column to their left."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"TacticalStatusIconsScale",
	::QoLCollection.Defaults.TacticalStatusIconsScale,
	0.5,
	1.8,
	0.05,
	"Status & Turn Order Icon Scale",
	"Size multiplier for the tactical turn order numbers and status/injury icons."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"TacticalStatusIconsOpacity",
	::QoLCollection.Defaults.TacticalStatusIconsOpacity,
	0.15,
	1.0,
	0.05,
	"Status & Turn Order Opacity",
	"Transparency of the tactical status/injury icon and turn order strip (0.15 = very transparent, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"EnableMoraleBarsOverlay",
	::QoLCollection.Defaults.EnableMoraleBarsOverlay,
	"Compact Health & Armor Bars Above Morale Flag",
	"Display a backgroundless square of head armor, body armor, and health bars directly above each character's morale flag, with injury icons on the outer side and a subtle bleeding drip effect."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsOpacity",
	::QoLCollection.Defaults.MoraleBarsOpacity,
	0.05,
	1.0,
	0.05,
	"Morale Flag Health & Armor Bars Opacity",
	"Transparency of the compact health and armor bars displayed above each character's morale flag (0.30 = 30% default, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowTurnOrderAboveMoraleBars",
	::QoLCollection.Defaults.ShowTurnOrderAboveMoraleBars,
	"Show Turn Order Numbers Above Health Bars",
	"Display each character's turn order number directly above their compact health and armor bars, styled to match the Turn Order Numbers mod."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"TintEndedTurnCharacters",
	::QoLCollection.Defaults.TintEndedTurnCharacters,
	"Grey Tint Ended-Turn Characters",
	"Slightly desaturate and dim characters on the tactical map after they have ended their turn for the round."
).addAfterChangeCallback(onSettingChanged);

if (::Hooks.hasMod("mod_hardened"))
{
	page.addBooleanSetting(
		"ExtendHardenedBandageWindow",
		::QoLCollection.Defaults.ExtendHardenedBandageWindow,
		"Extended Bandage Injury Window (Hardened)",
		"Allow bandages to treat fresh temporary injuries for 2 rounds after receiving them instead of 1."
	);
}
