local page = ::QoLCollection.Mod.ModSettings.addPage("General");

local onSettingChanged = function( _oldValue )
{
	if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		return;

	if ("HitchanceOverlay" in ::QoLCollection)
		::QoLCollection.HitchanceOverlay.markDirty(true);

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

// --- Skill-Bar Target Lists & Hit-Chance Overlay ---
page.addBooleanSetting(
	"EnableActionListMenu",
	::QoLCollection.Defaults.EnableActionListMenu,
	"Skill-Bar Target Lists",
	"Display a vertical list of clickable target portraits directly above each usable targeted ability icon in the bottom skill bar for one-click execution."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"EnableBaseHitchanceOverlay",
	::QoLCollection.Defaults.EnableBaseHitchanceOverlay,
	"Show Hit Chance % on Enemies",
	"Display the active character's chance to hit targetable enemies over their morale flag (defaulting to the basic attack in slot 1, and updating on skill hover or selection)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowOverlayArmorDmgPct",
	::QoLCollection.Defaults.ShowOverlayArmorDmgPct,
	"Show Blinking Armor Damage Preview",
	"Show a blinking white preview overlay on each targetable enemy's curved armor arc indicating how much armor the attack would remove."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowOverlayHealthDmgPct",
	::QoLCollection.Defaults.ShowOverlayHealthDmgPct,
	"Show Health Damage Preview",
	"Highlight in solid yellow the portion of each targetable enemy's curved health arc that the attack would remove."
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

page.addRangeSetting(
	"AbilityMenuOpacity",
	::QoLCollection.Defaults.AbilityMenuOpacity,
	0.15,
	1.0,
	0.05,
	"Skill-Bar & Hit-Chance Opacity",
	"Transparency of the skill-bar target portraits and enemy hit-chance numbers (0.15 = very transparent, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

page.addDivider("MoraleBarsDivider");

// --- Curved Parenthesis Health & Armor Bars Around Characters ---
page.addBooleanSetting(
	"EnableMoraleBarsOverlay",
	::QoLCollection.Defaults.EnableMoraleBarsOverlay,
	"Curved Health & Armor Bars Around Characters",
	"Display curved health (inner) and armor (outer: head top, body bottom) arcs behind each character, with layered backing bars for pools above capacity, injury icons, Nine Lives indicator, and damage-reduction glow."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsArcCapacity",
	::QoLCollection.Defaults.MoraleBarsArcCapacity,
	60,
	240,
	10,
	"Arc Capacity (HP / Armor per Bar)",
	"Amount of health or armor represented by one full curved bar layer (default 120). Pools above this show a deeper-colored backing bar underneath."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsOffsetX",
	::QoLCollection.Defaults.MoraleBarsOffsetX,
	14,
	70,
	2,
	"Bar Horizontal Offset",
	"Horizontal distance from the character center to the curved health/armor bars (default 50)."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsOffsetY",
	::QoLCollection.Defaults.MoraleBarsOffsetY,
	-10,
	60,
	2,
	"Bar Vertical Offset",
	"Vertical position of the curved health/armor bars relative to the character (lower moves bars down, default 6)."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsCurvature",
	::QoLCollection.Defaults.MoraleBarsCurvature,
	0.0,
	1.5,
	0.05,
	"Bar Curvature",
	"Curvature of the health and armor arcs (0.0 = straight vertical bars, 0.15 = subtle default curve, 1.5 = deep curve)."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsOpacity",
	::QoLCollection.Defaults.MoraleBarsOpacity,
	0.05,
	1.0,
	0.05,
	"Curved Bars & Turn Numbers Opacity",
	"Transparency of the curved health/armor arcs, injury icons, Nine Lives icon, and turn order numbers (0.7 = 70% default, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowTurnOrderAboveMoraleBars",
	::QoLCollection.Defaults.ShowTurnOrderAboveMoraleBars,
	"Show Turn Order Numbers Above Curved Bars",
	"Display each character's turn order number centered above their curved health and armor bars, styled to match the Turn Order Numbers mod."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"MoraleBarsTurnOrderScale",
	::QoLCollection.Defaults.MoraleBarsTurnOrderScale,
	0.4,
	1.8,
	0.05,
	"Turn Order Number Scale",
	"Font size multiplier for the turn order numbers displayed above the health and armor bars (0.8 = default)."
).addAfterChangeCallback(onSettingChanged);

page.addDivider("TacticalHelpersDivider");

// --- Ended-Turn Tint & Optional Status Strip ---
page.addBooleanSetting(
	"TintEndedTurnCharacters",
	::QoLCollection.Defaults.TintEndedTurnCharacters,
	"Grey Tint Ended-Turn Characters",
	"Slightly desaturate and dim characters on the tactical map after they have ended their turn for the round."
).addAfterChangeCallback(onSettingChanged);

page.addBooleanSetting(
	"ShowTacticalStatusStrip",
	::QoLCollection.Defaults.ShowTacticalStatusStrip,
	"Show Tactical Status & Turn Order Strip",
	"Display turn order numbers, waited status, and active status/injury icons in a separate strip on each visible character during tactical combat."
).addAfterChangeCallback(onSettingChanged);

page.addEnumSetting(
	"TacticalStatusIconsLayout",
	::QoLCollection.Defaults.TacticalStatusIconsLayout,
	["Bottom Row", "Top of Head", "Left Column"],
	"Status Strip Position",
	"Place each character's status/injury icon strip in a horizontal row below the character, on top of their head, or in a vertical column to their left."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"TacticalStatusIconsScale",
	::QoLCollection.Defaults.TacticalStatusIconsScale,
	0.5,
	1.8,
	0.05,
	"Status Strip Icon Scale",
	"Size multiplier for the tactical status/injury icon strip."
).addAfterChangeCallback(onSettingChanged);

page.addRangeSetting(
	"TacticalStatusIconsOpacity",
	::QoLCollection.Defaults.TacticalStatusIconsOpacity,
	0.15,
	1.0,
	0.05,
	"Status Strip Opacity",
	"Transparency of the tactical status/injury icon strip (0.15 = very transparent, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);
