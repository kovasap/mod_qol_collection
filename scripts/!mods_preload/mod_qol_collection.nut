::QoLCollection <- {
	ID = "mod_qol_collection",
	Name = "QoL Collection",
	Version = "1.0.0",
	Defaults = {
		EnableActionListMenu = true,
		HideTurnOrderBar = true,
		AbilityMenuOpacity = 1.0,
		EnableBaseHitchanceOverlay = true,
		ShowOverlayArmorDmgPct = true,
		ShowOverlayHealthDmgPct = true,
		HitchanceOverlayScale = 1.0,
		EnableMoraleBarsOverlay = true,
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
		TurnOrderShowBarDot = true,
		TintEndedTurnCharacters = true,
		ShowTacticalStatusStrip = false,
		TacticalStatusIconsLayout = "Bottom Row",
		TacticalStatusIconsScale = 1.0,
		TacticalStatusIconsOpacity = 1.0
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

// Queue after MSU, Modular Vanilla, Dynamic Perks, Reforged, Hardened, and Balanced Backgrounds if present
::QoLCollection.HooksMod.queue([">mod_msu", ">mod_modular_vanilla", ">mod_dynamic_perks", ">mod_reforged", ">mod_hardened", ">mod_balanced_backgrounds"], function() {
	if (::Hooks.hasMod("mod_msu") && ("MSU" in ::getroottable()))
	{
		::QoLCollection.Mod = ::MSU.Class.Mod(::QoLCollection.ID, ::QoLCollection.Version, ::QoLCollection.Name);
	}

	::include("mod_qol_collection/load.nut");
});
