::QoLCollection <- {
	ID = "mod_qol_collection",
	Name = "QoL Collection",
	Version = "1.0.0",
	Defaults = {
		EnableActionListMenu = true,
		ActionListRemainingDmgFormat = true,
		EnableOneClickAbilities = true,
		AlwaysShowAbilityMenus = false,
		AvoidCharactersInMenuPlacement = true,
		AbilityMenuOffsetX = 0,
		AbilityMenuOffsetY = 0,
		AbilityMenuScale = 1.0,
		AbilityMenuOpacity = 1.0,
		ShowSkillAPCost = false,
		ShowWeaponSwaps = true,
		ShowKillChance = false,
		EnableBaseHitchanceOverlay = true,
		ShowOverlayArmorDmgPct = true,
		ShowOverlayHealthDmgPct = true,
		HitchanceOverlayScale = 1.0,
		EnableTacticalStatusIcons = true,
		TacticalStatusIconsLayout = "Bottom Row",
		TacticalStatusIconsScale = 1.0,
		TacticalStatusIconsOpacity = 1.0,
		EnableMoraleBarsOverlay = true,
		MoraleBarsOpacity = 0.30,
		ShowTurnOrderAboveMoraleBars = false,
		TintEndedTurnCharacters = true,
		ExtendHardenedBandageWindow = true
	},
	Mod = null,

	function getSetting( _id )
	{
		if (this.Mod != null && "ModSettings" in this.Mod && this.Mod.ModSettings != null)
		{
			local setting = this.Mod.ModSettings.getSetting(_id);
			if (setting != null)
				return setting.getValue();
		}
		return _id in this.Defaults ? this.Defaults[_id] : null;
	}
};

::QoLCollection.HooksMod <- ::Hooks.register(::QoLCollection.ID, ::QoLCollection.Version, ::QoLCollection.Name);
::QoLCollection.HooksMod.require("mod_modern_hooks >= 0.4.10");

// Queue after MSU, Modular Vanilla, Dynamic Perks, Reforged, Hardened, and Balanced Backgrounds if present
::QoLCollection.HooksMod.queue([">mod_msu", ">mod_modular_vanilla", ">mod_dynamic_perks", ">mod_reforged", ">mod_hardened", ">mod_balanced_backgrounds"], function() {
	if (::Hooks.hasMod("mod_msu") && ("MSU" in ::getroottable()))
	{
		::QoLCollection.Mod = ::MSU.Class.Mod(::QoLCollection.ID, ::QoLCollection.Version, ::QoLCollection.Name);
	}

	::include("mod_qol_collection/load.nut");
});
