local onSettingChanged = function( _oldValue )
{
	if (!::Tactical.isActive() || !("State" in ::Tactical) || ::Tactical.State == null)
		return;

	if ("HitchanceOverlay" in ::QoLCollection)
	{
		::QoLCollection.HitchanceOverlay.markDirty(true);
		if (::QoLCollection.HitchanceOverlay.shouldSuppressHardenedOverlay())
			::QoLCollection.HitchanceOverlay.clearHardenedHitchanceOverlay();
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
		::QoLCollection.MoraleBars.onSettingChanged();
	}

	if ("EndedTurnTint" in ::QoLCollection)
	{
		::QoLCollection.EndedTurnTint.onSettingChanged();
	}

	if ("StatusVisuals" in ::QoLCollection)
	{
		::QoLCollection.StatusVisuals.onSettingChanged();
	}

	if ("FloatingDamage" in ::QoLCollection)
	{
		::QoLCollection.FloatingDamage.onSettingChanged();
	}

	if ("BagSwapBar" in ::QoLCollection)
	{
		::QoLCollection.BagSwapBar.onSettingChanged();
	}

	if ("OneClick" in ::QoLCollection && ::QoLCollection.getSetting("AutoPrimeOnHover") != true)
	{
		::QoLCollection.OneClick.cancelAutoPrime(true);
	}

	if (("Reforged" in ::getroottable()) && ::Reforged != null && ("HitchanceOverlay" in ::Reforged) && ::Reforged.HitchanceOverlay != null)
	{
		::Reforged.HitchanceOverlay.setDirty();
	}
};

// ============================================================================
// Page 1: Curved Health & Armor Bars & Turn Order Indicators
// ============================================================================
local barsPage = ::QoLCollection.Mod.ModSettings.addPage("CurvedBars", "Bars & Turn Order");

barsPage.addTitle("QoL_Title_CurvedBars", "Curved Health & Armor Bars");

barsPage.addBooleanSetting(
	"EnableMoraleBarsOverlay",
	::QoLCollection.Defaults.EnableMoraleBarsOverlay,
	"Enable Curved Health & Armor Bars",
	"Display curved health (inner) and armor (outer: head top, body bottom) arcs behind each character, with deeper-colored layered backing bars for pools above capacity and a Nine Lives indicator."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MinimalBattlefieldUI",
	::QoLCollection.Defaults.MinimalBattlefieldUI,
	"Minimal Battlefield UI (Threat ! Only)",
	"Hide all curved bars, icon columns, and turn dots next to characters on the battlefield. Instead, show only a red exclamation mark (!) next to allies who can be one-shot — or a yellow exclamation mark (!) if they can be two-shot — by enemies that can reach and attack them in one turn without breaking Zone of Control (including ranged attacks with at least 10% hit chance). Can also be toggled live from the HUD button column."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"ShowMovePreviewThreat",
	::QoLCollection.Defaults.ShowMovePreviewThreat,
	"Show Move-Preview Threat (!)",
	"When previewing a move to a new tile, display a red (!) (1-shot) or yellow (!) (2-shot) on that destination tile whenever moving there changes the brother's danger level (using 1-turn ZoC-respecting enemy reachability and ranged attacks with >= 10% hit chance)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"ShowCollateralMoveThreat",
	::QoLCollection.Defaults.ShowCollateralMoveThreat,
	"Show Collateral ZoC-Release Warnings on Move Preview",
	"During a move preview, also flag other allied brothers with a red/yellow (!) if stepping away drops your Zone of Control on an enemy that can now reach and 1-shot or 2-shot them."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"HighlightThreateningEnemies",
	::QoLCollection.Defaults.HighlightThreateningEnemies,
	"Blink Threatening Enemies on Move Preview",
	"When clicking a tile to prime a move that introduces or raises a 1-shot (red) or 2-shot (yellow) danger, blink the responsible enemy or enemies once in red or yellow."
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

barsPage.addDivider("QoL_Divider_TurnNumbers");
barsPage.addTitle("QoL_Title_TurnNumbers", "Turn Order Indicators");

barsPage.addBooleanSetting(
	"TurnOrderShowBarDot",
	::QoLCollection.Defaults.TurnOrderShowBarDot,
	"Yellow Turn-Order Dot",
	"Place a sliding yellow dot along the inner edge of each remaining unit's curved health bar (top = acting next, bottom = acting last this round)."
).addAfterChangeCallback(onSettingChanged);

local hasStandaloneTurnOrder = ("Hooks" in ::getroottable()) && ::Hooks != null
	&& (::Hooks.hasMod("mod_turn_order") || ::Hooks.hasMod("mod_turn_order_numbers"));
local turnOrderDesc = "Display each character's turn order number centered above their curved health and armor bars, styled to match the Turn Order Numbers mod.";
if (hasStandaloneTurnOrder)
	turnOrderDesc += " Note: Standalone Turn Order Numbers mod detected — keep this off (or remove the standalone mod) to avoid duplicate numbers; QoL automatically suppresses overlapping persistent numbers when both are installed unless toggled via the HUD button.";

barsPage.addBooleanSetting(
	"ShowTurnOrderAboveMoraleBars",
	::QoLCollection.Defaults.ShowTurnOrderAboveMoraleBars,
	"Show Turn Order Numbers Above Bars",
	turnOrderDesc
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsTurnOrderScale",
	::QoLCollection.Defaults.MoraleBarsTurnOrderScale,
	0.4,
	1.8,
	0.05,
	"Turn Order Number Scale",
	"Font size multiplier for the turn order numbers displayed above the health and armor bars (0.8 = default)."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsTurnOrderOffsetX",
	::QoLCollection.Defaults.MoraleBarsTurnOrderOffsetX,
	-60,
	60,
	2,
	"Turn Order Number Horizontal Offset",
	"Shift the turn order numbers left (negative) or right (positive) relative to the character center (0 = centered). When 'Relative to Character Facing' is enabled, negative values move the number behind the character (left for friendlies, right for enemies) and positive values move it in front."
).addAfterChangeCallback(onSettingChanged);

barsPage.addBooleanSetting(
	"MoraleBarsTurnOrderOffsetRelative",
	::QoLCollection.Defaults.MoraleBarsTurnOrderOffsetRelative,
	"Turn Order Horizontal Offset Relative to Facing",
	"Mirror the Turn Order Number Horizontal Offset for enemies so negative values place the number behind every character (left for friendlies, right for enemies) and positive values place it in front."
).addAfterChangeCallback(onSettingChanged);

barsPage.addRangeSetting(
	"MoraleBarsTurnOrderOffsetY",
	::QoLCollection.Defaults.MoraleBarsTurnOrderOffsetY,
	-60,
	60,
	2,
	"Turn Order Number Vertical Offset",
	"Shift the turn order numbers down (negative) or up (positive) above the character (0 = default)."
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
	"EnableBattleBagSwapBar",
	::QoLCollection.Defaults.EnableBattleBagSwapBar,
	"Show In-Battle Bag Quick-Swap Bar",
	"Display clickable bag-slot item icons to the left of the active brother's stats panel for 1-click weapon/item swapping in combat (with AP cost, Quick Hands 0-AP indicator, ammo counts, and native item tooltips). Cleanly overrides third-party bag-swap widgets such as Extra Keybinds."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"EnableActionListMenu",
	::QoLCollection.Defaults.EnableActionListMenu,
	"Skill-Bar Target Lists",
	"Display clickable target portraits next to each usable targeted ability icon in the skill bar for one-click execution."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"ShowActionListLethalSkull",
	::QoLCollection.Defaults.ShowActionListLethalSkull,
	"Show Lethal Skull Pip on Target Portraits",
	"Display a small skull badge in the corner of skill-bar target portraits when an attack is likely (red-tinted) or guaranteed (gold glow) to kill the target on hit."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"AutoPrimeOnHover",
	::QoLCollection.Defaults.AutoPrimeOnHover,
	"Auto-Prime Skill on Mouseover (1-Click Attack)",
	"Automatically prime the active character's first usable basic attack when mousing over an enemy so you can attack in one click, and prime the first usable self-targeting ability by index when mousing over the active character."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"EnableDockedBattleTooltips",
	::QoLCollection.Defaults.EnableDockedBattleTooltips,
	"Dock Battle Tooltips to Bottom-Right",
	"Dock tactical character, tile, skill, and target tooltips to the right side of the screen (bottom-right, clear of the combat log and abilities) so tooltips never cover characters or skill bars."
).addAfterChangeCallback(onSettingChanged);

hudPage.addRangeSetting(
	"DockedTooltipGraceMs",
	::QoLCollection.Defaults.DockedTooltipGraceMs,
	300,
	3000,
	100,
	"Docked Battle Tooltip Grace Delay (ms)",
	"How long a locked character or ability tooltip docked off to the side in battle stays open after moving your cursor off the character/ability, giving you time to move over and hover nested tooltips (1500 ms default)."
);

hudPage.addBooleanSetting(
	"DimUnaffordableSkillsOnMove",
	::QoLCollection.Defaults.DimUnaffordableSkillsOnMove,
	"Dim Unaffordable Skills During Move Preview",
	"While previewing a move to a destination tile, dim skills in the skill bar that will not have enough remaining Action Points or Fatigue (or cannot be fired from melee Zone of Control) after completing that move."
).addAfterChangeCallback(onSettingChanged);

hudPage.addDivider("QoL_Divider_HitChance");
hudPage.addTitle("QoL_Title_HitChance", "Hit Chance & Damage Previews");

hudPage.addBooleanSetting(
	"EnableBaseHitchanceOverlay",
	::QoLCollection.Defaults.EnableBaseHitchanceOverlay,
	"Show QoL Hit Chance % on Characters",
	"Display this mod's hit-chance percentage icons over characters (off by default so Reforged's or Hardened's built-in hit-chance numbers display natively). Curved bar HP and armor damage previews work independently of this option."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"ShowReforgedHitchanceDmgPct",
	::QoLCollection.Defaults.ShowReforgedHitchanceDmgPct,
	"Show Armor & HP Damage % on Reforged Hit-Chance Labels",
	"Next to Reforged's hit-chance percentage on enemies, display stacked average % of remaining armor (top, silver-grey) and remaining health (bottom, red) destroyed on a hit to the most likely body part with that ability."
).addAfterChangeCallback(onSettingChanged);

hudPage.addBooleanSetting(
	"ShowReforgedToBeHitDmgPct",
	::QoLCollection.Defaults.ShowReforgedToBeHitDmgPct,
	"Show Enemy Damage % & Lethal Skull on Reforged Incoming Hit-Chance",
	"Next to Reforged's enemy-to-hit row (toBeHit), also display stacked expected % of your brother's remaining armor and health destroyed, plus a skull icon if that hit can one-shot your brother."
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

visualsPage.addBooleanSetting(
	"EnableFloatingDamageNumbers",
	::QoLCollection.Defaults.EnableFloatingDamageNumbers,
	"Floating Damage % Numbers",
	"Float animated damage numbers off characters whenever an attack lands, showing the percentage of remaining armor (silver-grey) and remaining health (red, or skull on lethal hit) removed by that attack."
).addAfterChangeCallback(onSettingChanged);

visualsPage.addBooleanSetting(
	"EnableFloatingStatusPopups",
	::QoLCollection.Defaults.EnableFloatingStatusPopups,
	"Floating Combat Event Popups (Stun / Injury / Debuffs)",
	"Float lightweight animated callouts off characters for key combat events: injuries inflicted and major debuffs (Stunned, Dazed, Staggered, Netted, Rooted, Disarmed, Poisoned, Bleeding, Asleep, Charmed)."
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
	"Render persistent diegetic visual cues directly on characters for combat status effects that lack native map indicators (Staggered, Overwhelmed, Poison, Riposte, Indomitable, and more)."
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

// ============================================================================
// Page 5: Unified Keybinds Manager (Rendered by qol_keybinds_ui.js)
// ============================================================================
local keybindsPage = ::QoLCollection.Mod.ModSettings.addPage("Keybinds", "Keybinds");
keybindsPage.addTitle("QoL_Title_Keybinds", "Unified Keybinds Manager");
