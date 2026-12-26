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
		::QoLCollection.MoraleBars.syncHudLayout(true);
	}

	if ("EndedTurnTint" in ::QoLCollection)
	{
		::QoLCollection.EndedTurnTint.onSettingChanged();
	}

	if ("StatusVisuals" in ::QoLCollection)
	{
		::QoLCollection.StatusVisuals.onSettingChanged();
	}
};

// ============================================================================
// Page 1: Curved Health & Armor Bars
// ============================================================================
local barsPage = ::QoLCollection.Mod.ModSettings.addPage("CurvedBars", "Health & Armor Bars");

barsPage.addTitle("QoL_Title_CurvedBars", "Curved Health & Armor Bars");

barsPage.addBooleanSetting(
	"EnableMoraleBarsOverlay",
	::QoLCollection.Defaults.EnableMoraleBarsOverlay,
	"Enable Curved Health & Armor Bars",
	"Display curved health (inner) and armor (outer: head top, body bottom) arcs behind each character, with deeper-colored layered backing bars for pools above capacity and a Nine Lives indicator."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsChunked",
	::QoLCollection.Defaults.MoraleBarsChunked,
	"Chunked Health & Armor Bars",
	"Render the curved health and armor bars out of small discrete chunks along the curve instead of continuous smooth strokes."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsOccludeByTerrain",
	::QoLCollection.Defaults.MoraleBarsOccludeByTerrain,
	"Occlude Bar UI by Terrain (Height Levels)",
	"Clip or hide a unit's health and armor bar UI when occluded by higher terrain height levels (units above the active camera elevation slice or standing behind taller southern hills/cliffs)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsOccludeByFoliage",
	::QoLCollection.Defaults.MoraleBarsOccludeByFoliage,
	"Occlude Bar UI by Foliage & Objects",
	"Fade or hide a unit's health and armor bar UI when standing inside hiding brush/reeds or behind trees, bushes, and tall map objects (respects the Hide Trees toggle)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsDrawBehindSprites",
	::QoLCollection.Defaults.MoraleBarsDrawBehindSprites,
	"Draw Bars Behind Weapons & Morale Flag (World Space)",
	"Render health and armor bars as native world-space actor sprites behind wielded weapons, shields, morale flags, and front units. Note: Battle Brothers' engine renders world-space sprites in the same depth pass as southern grass and elevated terrain, so bars will also be occluded by front grass/terrain when enabled. Leave off (default) so bars are never hidden behind grass or terrain."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsArcCapacity",
	::QoLCollection.Defaults.MoraleBarsArcCapacity,
	60,
	240,
	10,
	"Arc Capacity (HP / Armor per Bar)",
	"Amount of health or armor represented by one full curved bar layer (default 120). Pools above this show a deeper-colored backing bar underneath."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsLength",
	::QoLCollection.Defaults.MoraleBarsLength,
	40,
	110,
	2,
	"Bar Vertical Size (Length)",
	"Total vertical length of the curved health and armor bars in world units (default 68)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsOffsetX",
	::QoLCollection.Defaults.MoraleBarsOffsetX,
	14,
	70,
	2,
	"Bar Horizontal Offset",
	"Horizontal distance from the character center to the curved health/armor bars (default 50)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsOffsetY",
	::QoLCollection.Defaults.MoraleBarsOffsetY,
	-10,
	60,
	2,
	"Bar Vertical Offset",
	"Vertical position of the curved health/armor bars relative to the character (lower moves bars down, default 28)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsCurvature",
	::QoLCollection.Defaults.MoraleBarsCurvature,
	0.0,
	1.5,
	0.05,
	"Bar Curvature",
	"Curvature of the health and armor arcs (0.0 = straight vertical bars, 0.15 = subtle default curve, 1.5 = deep curve)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsOpacity",
	::QoLCollection.Defaults.MoraleBarsOpacity,
	0.05,
	1.0,
	0.05,
	"Health & Armor Bars Opacity",
	"Transparency of the curved health and armor bars and turn order numbers (0.7 = 70% default, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addDivider("QoL_Divider_BarColumns");
barsPage.addTitle("QoL_Title_BarColumns", "Curved Icon Columns & Turn Numbers");

barsPage.addRangeSetting(
	"MoraleBarsIconsOpacity",
	::QoLCollection.Defaults.MoraleBarsIconsOpacity,
	0.05,
	1.0,
	0.05,
	"Effect, Injury & Nine Lives Icons Opacity",
	"Transparency of the curved status effect icons, injury/bleeding icons, and Nine Lives icon at the base of the health bar (0.7 = 70% default, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsShowInjuriesColumn",
	::QoLCollection.Defaults.MoraleBarsShowInjuriesColumn,
	"Show Injury & Bleeding Column",
	"Display active temporary injuries and bleeding icons in a curved column between the health bar and the character."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsShowEffectsColumn",
	::QoLCollection.Defaults.MoraleBarsShowEffectsColumn,
	"Show Status Effects Column",
	"Display active combat status effect icons in a curved column along the outside of the armor bars."
).addAfterChangeCallback(onSettingChanged);

// ============================================================================
// Page 2: Turn Order Indicators
// ============================================================================
local turnOrderPage = ::QoLCollection.Mod.ModSettings.addPage("TurnOrder", "Turn Order Indicators");

turnOrderPage.addTitle("QoL_Title_TurnNumbers", "Turn Order Numbers");

turnOrderPage.addBooleanSetting(
	"ShowTurnOrderAboveMoraleBars",
	::QoLCollection.Defaults.ShowTurnOrderAboveMoraleBars,
	"Show Turn Order Numbers Above Bars",
	"Display each character's turn order number centered above their curved health and armor bars, styled to match the Turn Order Numbers mod."
).addAfterChangeCallback(onSettingChanged);

turnOrderPage.addRangeSetting(
	"MoraleBarsTurnOrderScale",
	::QoLCollection.Defaults.MoraleBarsTurnOrderScale,
	0.4,
	1.8,
	0.05,
	"Turn Order Number Scale",
	"Font size multiplier for the turn order numbers displayed above the health and armor bars (0.8 = default)."
).addAfterChangeCallback(onSettingChanged);

turnOrderPage.addDivider("QoL_Divider_NonNumericTurnOrder");
turnOrderPage.addTitle("QoL_Title_NonNumericTurnOrder", "Bar Turn-Order Indicator");

turnOrderPage.addBooleanSetting(
	"TurnOrderShowBarDot",
	::QoLCollection.Defaults.TurnOrderShowBarDot,
	"Yellow Turn-Order Dot",
	"Place a sliding yellow dot along the inner edge of each remaining unit's curved health bar (top = acting next, bottom = acting last this round)."
).addAfterChangeCallback(onSettingChanged);

// ============================================================================
// Page 2: Combat HUD & Targeting
// ============================================================================
local hudPage = ::QoLCollection.Mod.ModSettings.addPage("CombatHUD", "Combat HUD & Targeting");

hudPage.addTitle("QoL_Title_HUDLayout", "Turn Bar & Skill Bar Layout");

hudPage.addBooleanSetting(
	"HideTurnOrderBar",
	::QoLCollection.Defaults.HideTurnOrderBar,
	"Hide Bottom Turn Order Bar (Vertical Skills)",
	"Remove the bottom turn-order portrait bar, arrange the active character's abilities vertically beside their stat panel (ability 1 on top), lay out enemy target lists horizontally to the right of each ability, and place an Initiative / turn-order hover-and-toggle button above the wait/end buttons."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"EnableActionListMenu",
	::QoLCollection.Defaults.EnableActionListMenu,
	"Skill-Bar Target Lists",
	"Display clickable target portraits next to each usable targeted ability icon in the skill bar for one-click execution."
).addAfterChangeCallback(onSettingChanged);

hudPage.addDivider("QoL_Divider_HitChance");
hudPage.addTitle("QoL_Title_HitChance", "Hit Chance & Damage Previews");

hudPage.addBooleanSetting(
	"EnableBaseHitchanceOverlay",
	::QoLCollection.Defaults.EnableBaseHitchanceOverlay,
	"Show Hit Chance % on Enemies",
	"Display the active character's chance to hit targetable enemies over their morale flag (defaulting to the basic attack in slot 1, and updating on skill hover or selection)."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"ShowOverlayArmorDmgPct",
	::QoLCollection.Defaults.ShowOverlayArmorDmgPct,
	"Show Blinking Armor Damage Preview",
	"Show a blinking white preview overlay on each targetable enemy's curved armor arc indicating how much armor the attack would remove."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"ShowOverlayHealthDmgPct",
	::QoLCollection.Defaults.ShowOverlayHealthDmgPct,
	"Show Health Damage Preview",
	"Highlight in solid yellow the portion of each targetable enemy's curved health arc that the attack would remove."
).addAfterChangeCallback(onSettingChanged);

hudPage.addRangeSetting(
	"HitchanceOverlayScale",
	::QoLCollection.Defaults.HitchanceOverlayScale,
	0.6,
	1.8,
	0.1,
	"Hit Chance Label Scale",
	"Size multiplier for the hit-chance numbers shown on enemies."
).addAfterChangeCallback(onSettingChanged);

hudPage.addRangeSetting(
	"AbilityMenuOpacity",
	::QoLCollection.Defaults.AbilityMenuOpacity,
	0.15,
	1.0,
	0.05,
	"Skill-Bar & Hit-Chance Opacity",
	"Transparency of the skill-bar target portraits and enemy hit-chance numbers (0.15 = very transparent, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

// ============================================================================
// Page 3: Tactical Visuals & Legacy Status Strip
// ============================================================================
local visualsPage = ::QoLCollection.Mod.ModSettings.addPage("TacticalVisuals", "Tactical Visuals");

visualsPage.addTitle("QoL_Title_EndedTurn", "Ended-Turn Visuals");

visualsPage.addBooleanSetting(
	"TintEndedTurnCharacters",
	::QoLCollection.Defaults.TintEndedTurnCharacters,
	"Grey Tint Ended-Turn Characters",
	"Slightly desaturate and dim characters on the tactical map after they have ended their turn for the round."
).addAfterChangeCallback(onSettingChanged);

visualsPage.addDivider("QoL_Divider_StatusStrip");
visualsPage.addTitle("QoL_Title_StatusStrip", "Standalone Status & Turn Strip");

visualsPage.addBooleanSetting(
	"ShowTacticalStatusStrip",
	::QoLCollection.Defaults.ShowTacticalStatusStrip,
	"Show Tactical Status & Turn Order Strip",
	"Display turn order numbers, waited status, and active status/injury icons in a separate strip on each visible character during tactical combat."
).addAfterChangeCallback(onSettingChanged);

visualsPage.addEnumSetting(
	"TacticalStatusIconsLayout",
	::QoLCollection.Defaults.TacticalStatusIconsLayout,
	["Bottom Row", "Top of Head", "Left Column"],
	"Status Strip Position",
	"Place each character's status/injury icon strip in a horizontal row below the character, on top of their head, or in a vertical column to their left."
).addAfterChangeCallback(onSettingChanged);

visualsPage.addRangeSetting(
	"TacticalStatusIconsScale",
	::QoLCollection.Defaults.TacticalStatusIconsScale,
	0.5,
	1.8,
	0.05,
	"Status Strip Icon Scale",
	"Size multiplier for the tactical status/injury icon strip."
).addAfterChangeCallback(onSettingChanged);

visualsPage.addRangeSetting(
	"TacticalStatusIconsOpacity",
	::QoLCollection.Defaults.TacticalStatusIconsOpacity,
	0.15,
	1.0,
	0.05,
	"Status Strip Opacity",
	"Transparency of the tactical status/injury icon strip (0.15 = very transparent, 1.0 = fully opaque)."
).addAfterChangeCallback(onSettingChanged);

// ============================================================================
// Page 5: On-Character Status Visuals
// ============================================================================
local statusVisPage = ::QoLCollection.Mod.ModSettings.addPage("StatusVisuals", "Status Visuals");

statusVisPage.addTitle("QoL_Title_StatusVisMaster", "On-Character Status Indicators");

statusVisPage.addBooleanSetting(
	"EnableStatusVisuals",
	::QoLCollection.Defaults.EnableStatusVisuals,
	"Enable On-Character Status Visuals",
	"Render persistent diegetic visual cues directly on characters for combat status effects that lack native map indicators (Staggered, Overwhelmed, Poison, Bleeding, Riposte, Indomitable, and more)."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addRangeSetting(
	"StatusVisualsOpacity",
	::QoLCollection.Defaults.StatusVisualsOpacity,
	0.2,
	1.0,
	0.05,
	"Status Visuals Opacity",
	"Overall opacity of the on-character status visual overlays (0.9 = default)."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addDivider("QoL_Divider_StatusVisDebuffs");
statusVisPage.addTitle("QoL_Title_StatusVisDebuffs", "Combat Debuffs & DoTs");

statusVisPage.addBooleanSetting(
	"StatusVis_Staggered",
	::QoLCollection.Defaults.StatusVis_Staggered,
	"Staggered (Recoil Tilt & Arcs)",
	"Tilt staggered characters slightly backward on their heels with curved impact recoil arcs behind their shoulders."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Overwhelmed",
	::QoLCollection.Defaults.StatusVis_Overwhelmed,
	"Overwhelmed (Stacking Pressure Chevrons)",
	"Show inward-pointing orange-red pressure chevrons around the upper shoulders matching the current Overwhelmed stack count."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Poison",
	::QoLCollection.Defaults.StatusVis_Poison,
	"Poisoned (Goblin Haze & Spider Venom)",
	"Show rising toxic yellow-green wisps for Goblin Poison and dripping dark-green venom droplets for Spider Poison."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Bleeding",
	::QoLCollection.Defaults.StatusVis_Bleeding,
	"Bleeding (Falling Blood Drops)",
	"Show animated falling crimson blood droplets on actively bleeding characters (scaled by bleed stacks)."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Shellshocked",
	::QoLCollection.Defaults.StatusVis_Shellshocked,
	"Shellshocked (Ringing Shockwaves)",
	"Show softly pulsing concentric shockwave arcs beside the head of shellshocked units."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Debilitated",
	::QoLCollection.Defaults.StatusVis_Debilitated,
	"Debilitated (Cracked Blade Glyph)",
	"Show a small cracked-sword indicator near the weapon arm of debilitated units."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Taunt",
	::QoLCollection.Defaults.StatusVis_Taunt,
	"Taunted & Taunting (Aggro Mark / Ring)",
	"Show a pulsing red aggro mark above taunted enemies and a bold crimson shield-ring around the taunting character's base."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addDivider("QoL_Divider_StatusVisStances");
statusVisPage.addTitle("QoL_Title_StatusVisStances", "Active Stances & Buffs");

statusVisPage.addBooleanSetting(
	"StatusVis_Riposte",
	::QoLCollection.Defaults.StatusVis_Riposte,
	"Riposte / Return Favor / Rebuke (Counter Glint)",
	"Show a glinting metallic crossed-blade counter indicator on the weapon arm for Riposte, Reforged Return Favor, and Hardened Rebuke."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Indomitable",
	::QoLCollection.Defaults.StatusVis_Indomitable,
	"Indomitable (Iron Fortress Brace)",
	"Frame indomitable units with heavy bronze-gold fortress brackets around their baseplate and shoulders."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Adrenaline",
	::QoLCollection.Defaults.StatusVis_Adrenaline,
	"Adrenaline (Rising Speed Lines)",
	"Show bright rising speed streaks on characters primed with Adrenaline."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_KillingFrenzy",
	::QoLCollection.Defaults.StatusVis_KillingFrenzy,
	"Killing Frenzy (Battle Embers)",
	"Show subtle flickering crimson and amber embers around characters in a Killing Frenzy."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Dodge",
	::QoLCollection.Defaults.StatusVis_Dodge,
	"Dodge (Wind-Streak Afterimage)",
	"Show subtle wind-streak lines behind the shoulders while Dodge is actively granting defense."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addDivider("QoL_Divider_StatusVisOverhaul");
statusVisPage.addTitle("QoL_Title_StatusVisOverhaul", "Reforged & Hardened Effects");

statusVisPage.addBooleanSetting(
	"StatusVis_HookedShield",
	::QoLCollection.Defaults.StatusVis_HookedShield,
	"Hooked Shield (Pulled Shield & Red X)",
	"Tilt and shift a hooked shield outward with a crisp red cross overlay."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_ArmorDamage",
	::QoLCollection.Defaults.StatusVis_ArmorDamage,
	"Dismantled & Dented Armor (Fracture Cracks)",
	"Show bright orange armor fracture lines over the chest/helmet for Dismantled Armor and Dented Armor."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_Cold",
	::QoLCollection.Defaults.StatusVis_Cold,
	"Frostbound & Grave Chill (Ice Crystals)",
	"Show pale icy-blue frost crystals around the shoulders and baseplate for Frostbound and Grave Chill."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_FatigueDebuffs",
	::QoLCollection.Defaults.StatusVis_FatigueDebuffs,
	"Rattled / Worn Down / Deep Impact",
	"Show trembling jitter arcs around the head for Rattled and heavy downward sweat/weight arcs for Worn Down and Deep Impact."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_BonePlating",
	::QoLCollection.Defaults.StatusVis_BonePlating,
	"Bone Plating (Intact Bone Pip)",
	"Show a small pale bone-shield emblem on the chest while Bone Plating is intact and ready to absorb a hit."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_TakingAim",
	::QoLCollection.Defaults.StatusVis_TakingAim,
	"Taking Aim (Crosshair Reticle)",
	"Show a crisp golden crosshair reticle near the weapon when Taking Aim is active."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_DisruptedFlow",
	::QoLCollection.Defaults.StatusVis_DisruptedFlow,
	"Disrupted Flow (Stacking Broken-Wave Pips)",
	"Show stacking jagged amber broken-wave pips matching Disrupted Flow stacks."
).addAfterChangeCallback(onSettingChanged);

statusVisPage.addBooleanSetting(
	"StatusVis_WardCurse",
	::QoLCollection.Defaults.StatusVis_WardCurse,
	"Warded & Cursed (Ward Ring / Hex Wisps)",
	"Show a pale-blue protective base ring for Warded and rising dark-violet hex wisps for Cursed."
).addAfterChangeCallback(onSettingChanged);
