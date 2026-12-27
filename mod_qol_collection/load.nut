// Register UI assets (order matters: setup.js -> overlay classes -> screen hooks)
::Hooks.registerJS("ui/mods/mod_qol_collection/setup.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/qol_hitchance_overlay.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/qol_status_overlay.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/qol_morale_bars.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/qol_status_visuals.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/qol_floating_damage.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/qol_action_list.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/js_hooks/tactical_screen.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/js_hooks/tooltip_module.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/js_hooks/character_screen.js");
::Hooks.registerJS("ui/mods/mod_qol_collection/js_hooks/qol_keybinds_ui.js");
::Hooks.registerCSS("ui/mods/mod_qol_collection/css_hooks/qol_overlays.css");
::Hooks.registerCSS("ui/mods/mod_qol_collection/css_hooks/qol_character_screen.css");
::Hooks.registerCSS("ui/mods/mod_qol_collection/css_hooks/qol_keybinds_ui.css");

// Optional MSU settings
if (::QoLCollection.Mod != null)
{
	::include("mod_qol_collection/msu_settings.nut");
}

// Core controllers
::include("mod_qol_collection/kill_chance.nut");
::include("mod_qol_collection/status_chance.nut");
::include("mod_qol_collection/build_notes.nut");
::include("mod_qol_collection/endgame_potential.nut");
::include("mod_qol_collection/hitchance_overlay.nut");
::include("mod_qol_collection/status_overlay.nut");
::include("mod_qol_collection/morale_bars.nut");
::include("mod_qol_collection/status_visuals.nut");
::include("mod_qol_collection/floating_damage.nut");
::include("mod_qol_collection/bag_swap_bar.nut");
::include("mod_qol_collection/keybinds.nut");
::include("mod_qol_collection/ended_turn_tint.nut");
::include("mod_qol_collection/one_click_abilities.nut");
::include("mod_qol_collection/action_list.nut");

// Hooks
foreach (file in ::IO.enumerateFiles("mod_qol_collection/hooks"))
{
	::include(file);
}
