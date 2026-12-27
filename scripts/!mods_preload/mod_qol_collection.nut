::QoLCollection <- {
	ID = "mod_qol_collection",
	Name = "QoL Collection",
	Version = "1.0.0",
	Defaults = {
		EnableActionListMenu = true,
		ShowActionListLethalSkull = true,
		HideTurnOrderBar = true,
		EnableBattleBagSwapBar = true,
		AutoPrimeOnHover = true,
		EnableDockedBattleTooltips = true,
		DockedTooltipGraceMs = 1500,
		AbilityMenuOpacity = 1.0,
		EnableBaseHitchanceOverlay = false,
		ShowReforgedHitchanceDmgPct = true,
		ShowReforgedToBeHitDmgPct = true,
		ShowOverlayArmorDmgPct = true,
		ShowOverlayHealthDmgPct = true,
		HitchanceOverlayScale = 1.0,
		EnableMoraleBarsOverlay = true,
		MinimalBattlefieldUI = false,
		ShowMovePreviewThreat = true,
		ShowCollateralMoveThreat = true,
		HighlightThreateningEnemies = true,
		DimUnaffordableSkillsOnMove = true,
		MoraleBarsChunked = true,
		MoraleBarsDrawBehindSprites = false,
		MoraleBarsOccludeByTerrain = false,
		MoraleBarsOccludeByFoliage = false,
		MoraleBarsArcCapacity = 120,
		MoraleBarsLength = 68,
		MoraleBarsOffsetX = 50,
		MoraleBarsOffsetY = 28,
		MoraleBarsCurvature = 0.15,
		MoraleBarsOpacity = 0.7,
		MoraleBarsIconsOpacity = 0.7,
		MoraleBarsShowInjuriesColumn = true,
		MoraleBarsShowEffectsColumn = true,
		ShowTurnOrderAboveMoraleBars = false,
		MoraleBarsTurnOrderScale = 0.8,
		MoraleBarsTurnOrderOffsetX = 0,
		MoraleBarsTurnOrderOffsetRelative = false,
		MoraleBarsTurnOrderOffsetY = 0,
		TurnOrderShowBarDot = true,
		TintEndedTurnCharacters = true,
		EnableFloatingDamageNumbers = true,
		EnableFloatingStatusPopups = true,
		ShowTacticalStatusStrip = false,
		TacticalStatusIconsLayout = "Bottom Row",
		TacticalStatusIconsScale = 1.0,
		TacticalStatusIconsOpacity = 1.0,
		EnableStatusVisuals = true,
		StatusVisualsOpacity = 0.9,
		StatusVis_Staggered = true,
		StatusVis_Overwhelmed = true,
		StatusVis_Poison = true,
		StatusVis_Shellshocked = true,
		StatusVis_Debilitated = true,
		StatusVis_Taunt = true,
		StatusVis_Riposte = true,
		StatusVis_Indomitable = true,
		StatusVis_Adrenaline = true,
		StatusVis_KillingFrenzy = true,
		StatusVis_Dodge = true,
		StatusVis_HookedShield = true,
		StatusVis_ArmorDamage = true,
		StatusVis_Cold = true,
		StatusVis_FatigueDebuffs = true,
		StatusVis_BonePlating = true,
		StatusVis_TakingAim = true,
		StatusVis_DisruptedFlow = true,
		StatusVis_WardCurse = true
	},
	Mod = null,

	function getSetting( _id )
	{
		if (!(_id in this.Defaults))
			return null;

		if (this.Mod != null && "ModSettings" in this.Mod && this.Mod.ModSettings != null)
		{
			try
			{
				local setting = this.Mod.ModSettings.getSetting(_id);
				if (setting != null)
					return setting.getValue();
			}
			catch (err)
			{
			}
		}
		return this.Defaults[_id];
	}
};

::QoLCollection.HooksMod <- ::Hooks.register(::QoLCollection.ID, ::QoLCollection.Version, ::QoLCollection.Name);
::QoLCollection.HooksMod.require("mod_modern_hooks >= 0.4.10");

// Queue after MSU, Nested Tooltips, Modular Vanilla, Dynamic Perks, Reforged, Hardened, Extra Keybinds, and Balanced Backgrounds if present
::QoLCollection.HooksMod.queue([">mod_msu", ">mod_nested_tooltips", ">mod_modular_vanilla", ">mod_dynamic_perks", ">mod_reforged", ">mod_hardened", ">mod_extra_keybinds", ">mod_balanced_backgrounds"], function() {
	if (::Hooks.hasMod("mod_msu") && ("MSU" in ::getroottable()))
	{
		::QoLCollection.Mod = ::MSU.Class.Mod(::QoLCollection.ID, ::QoLCollection.Version, ::QoLCollection.Name);
	}

	::include("mod_qol_collection/load.nut");
});

// Cleanly disable mod_extra_keybinds at runtime while QoL Collection is active
::QoLCollection.HooksMod.queue([">mod_msu", ">mod_extra_keybinds"], function() {
	if ("disableExtraKeybindsMod" in ::QoLCollection)
		::QoLCollection.disableExtraKeybindsMod(false);
}, ::Hooks.QueueBucket.AfterHooks);

::QoLCollection.HooksMod.queue([">mod_msu", ">mod_extra_keybinds"], function() {
	if ("disableExtraKeybindsMod" in ::QoLCollection)
		::QoLCollection.disableExtraKeybindsMod(true);
}, ::Hooks.QueueBucket.FirstWorldInit);
