// Unified Keybind Remapping Manager for Battle Brothers (Vanilla, Reforged, Hardened, MSU, Extra Keybinds).
//
// Features:
//   - Unlocks full Squirrel-captured mouse inputs (Middle Click, Mouse 4 / Side Back, Mouse 5 / Side Forward,
//     Right Click, Scroll Wheel Up/Down) + keyboard keys & Ctrl/Shift/Alt modifiers across ALL actions.
//   - Rebindable Index-Based Ability Slots (Slots 1-12) replacing vanilla's hardcoded 1-0 / Numpad keys.
//   - Specific Skill keybinds (30+ preset tactical skills + dynamic "+ Add Skill" for any skill in Vanilla,
//     Reforged, Hardened, or other mods) that override index-based ability keybinds when the active character
//     possesses that skill, and gracefully fall through when they do not.
//   - Built-in Extra Keybinds actions (Quick Bag Swaps 1-4, Camera Elevation Up/Down, Camera Zoom & Pan,
//     Wait Round, Toggle Combat Log, Retreat, Toggle Turn Order Numbers).
//   - Direct two-way sync with all Vanilla (MSU), Reforged, Hardened, Extra Keybinds, and third-party MSU keybinds.
//   - Dual-bind slots (Bind 1 & Bind 2) per action, conflict detection, and persistent storage via MSU PersistentData.
::QoLCollection.Keybinds <- {
	StateWorld = 1,
	StateTactical = 2,
	StateMainMenu = 4,

	__Initialized = false,
	__LoadedPersistence = false,
	__Capture = null,			// { actionId, slot, isJS, pressedMods, modOnlyCandidate }
	__CaptureIgnoreUntil = 0.0,
	__PressedMods = {},			// Live held modifiers ("ctrl", "shift", "alt")
	__HeldKeys = {},			// Live held non-modifier keys for continuous camera pan/zoom
	__Bindings = {},			// QoL-owned actionId -> [bind1, bind2]
	__CustomSkills = [],		// Array of { id = "actives.xxx", name = "Skill Name" }
	__KeyMapSQ = {
		"1" : "1", "2" : "2", "3" : "3", "4" : "4", "5" : "5",
		"6" : "6", "7" : "7", "8" : "8", "9" : "9", "10" : "0",
		"11" : "a", "12" : "b", "13" : "c", "14" : "d", "15" : "e",
		"16" : "f", "17" : "g", "18" : "h", "19" : "i", "20" : "j",
		"21" : "k", "22" : "l", "23" : "m", "24" : "n", "25" : "o",
		"26" : "p", "27" : "q", "28" : "r", "29" : "s", "30" : "t",
		"31" : "u", "32" : "v", "33" : "w", "34" : "x", "35" : "y",
		"36" : "z",
		"37" : "backspace", "38" : "tab", "39" : "enter", "40" : "space",
		"41" : "escape", "44" : "end", "45" : "home", "46" : "pagedown",
		"47" : "pageup", "48" : "left", "49" : "up", "50" : "right",
		"51" : "down", "53" : "insert", "54" : "delete",
		"55" : "n0", "56" : "n1", "57" : "n2", "58" : "n3", "59" : "n4",
		"60" : "n5", "61" : "n6", "62" : "n7", "63" : "n8", "64" : "n9",
		"71" : "f1", "72" : "f2", "73" : "f3", "74" : "f4", "75" : "f5",
		"76" : "f6", "77" : "f7", "78" : "f8", "79" : "f9", "80" : "f10",
		"81" : "f11", "82" : "f12", "83" : "f13", "84" : "f14", "85" : "f15",
		"86" : "f16", "87" : "f17", "88" : "f18", "89" : "f19", "90" : "f20",
		"91" : "f21", "92" : "f22", "93" : "f23", "94" : "f24",
		"95" : "ctrl", "96" : "shift", "97" : "alt"
	},
	__MouseMapSQ = {
		"1" : "leftclick",
		"2" : "rightclick",
		"3" : "middleclick",
		"4" : "sidebackward",
		"5" : "sideforward"
	},

	// Preset Specific Skills (override index-based ability slots when the active bro has the skill)
	__PresetSkills = [
		// Stances & Defensive / Utility
		{ key = "shieldwall",       name = "Shieldwall",                ids = ["actives.shieldwall"],                                                          desc = "Raise shield into Shieldwall (overrides ability slot keybind)." },
		{ key = "riposte",          name = "Riposte / Return Favor",    ids = ["actives.riposte", "actives.return_favor", "actives.hd_rebuke"],                desc = "Activate Riposte, Reforged Return Favor, or Hardened Rebuke." },
		{ key = "spearwall",        name = "Spearwall",                 ids = ["actives.spearwall"],                                                           desc = "Activate Spearwall." },
		{ key = "indomitable",      name = "Indomitable",               ids = ["actives.indomitable"],                                                         desc = "Activate Indomitable." },
		{ key = "recover",          name = "Recover",                   ids = ["actives.recover"],                                                             desc = "Use Recover to halve accumulated Fatigue." },
		{ key = "adrenaline",       name = "Adrenaline",                ids = ["actives.adrenaline"],                                                          desc = "Activate Adrenaline to act first next round." },
		{ key = "rotation",         name = "Rotation",                  ids = ["actives.rotation"],                                                            desc = "Select Rotation to swap tiles with an ally." },
		{ key = "footwork",         name = "Footwork",                  ids = ["actives.footwork"],                                                            desc = "Select Footwork to disengage safely." },
		{ key = "taunt",            name = "Taunt",                     ids = ["actives.taunt"],                                                               desc = "Select Taunt." },
		{ key = "rally",            name = "Rally the Troops",          ids = ["actives.rally_the_troops"],                                                    desc = "Use Rally the Troops." },
		{ key = "bandage",          name = "First Aid / Bandage",       ids = ["actives.bandage_ally"],                                                        desc = "Select Bandage Ally." },
		{ key = "wake_ally",        name = "Wake Ally",                 ids = ["actives.wake_ally"],                                                           desc = "Select Wake Ally." },
		{ key = "break_free",       name = "Break Free",                ids = ["actives.break_free"],                                                          desc = "Attempt to Break Free from nets or roots." },
		{ key = "release_dog",      name = "Unleash Wardog / Wolf",     ids = ["actives.unleash_wardog", "actives.unleash_wolf", "actives.unleash_hound"],     desc = "Select Unleash Wardog / Wolf / Hound." },
		{ key = "release_falcon",   name = "Release Falcon",            ids = ["actives.release_falcon"],                                                      desc = "Use Release Falcon to reveal hidden tiles." },
		{ key = "sprint",           name = "Sprint (Reforged)",         ids = ["actives.rf_sprint"],                                                           desc = "Activate Reforged Sprint." },
		{ key = "adjust_armor",     name = "Adjust Dented Armor (RF)",  ids = ["actives.rf_adjust_dented_armor"],                                              desc = "Use Reforged Adjust Dented Armor." },
		// Ranged & Reload
		{ key = "reload",           name = "Reload Weapon",             ids = ["actives.reload_bolt", "actives.reload_handgonne", "actives.rf_sling_heavy_stone"], desc = "Reload Crossbow, Handgonne, or Heavy Sling." },
		{ key = "quick_shot",       name = "Quick Shot / Shoot",        ids = ["actives.quick_shot", "actives.shoot_bolt", "actives.fire_handgonne", "actives.sling_stone"], desc = "Select primary ranged shot (Quick Shot / Shoot Bolt / Fire Handgonne / Sling)." },
		{ key = "aimed_shot",       name = "Aimed Shot",                ids = ["actives.aimed_shot"],                                                          desc = "Select Aimed Shot." },
		{ key = "take_aim",         name = "Take Aim (Reforged)",       ids = ["actives.rf_take_aim"],                                                         desc = "Activate Reforged Take Aim." },
		{ key = "throw_weapon",     name = "Throw Weapon",              ids = ["actives.throw_javelin", "actives.throw_axe", "actives.throw_spear", "actives.throw_balls"], desc = "Select Throw Javelin, Axe, Spear, or Bola." },
		{ key = "throw_net",        name = "Throw Net",                 ids = ["actives.throw_net"],                                                           desc = "Select Throw Net." },
		{ key = "throw_bomb",       name = "Throw Bomb / Pot",          ids = ["actives.throw_fire_bomb", "actives.throw_daze_bomb", "actives.throw_smoke_bomb", "actives.throw_acid_flask", "actives.throw_holy_water", "actives.rf_throw_grave_chill_bomb"], desc = "Select equipped Fire, Flash, Smoke, Acid, Holy Water, or Grave Chill bomb." },
		// Control & Tactical Attacks
		{ key = "knock_back",       name = "Knock Back / Shield Bash",  ids = ["actives.knock_back", "actives.rf_shield_bash"],                                desc = "Select Knock Back or Reforged Shield Bash." },
		{ key = "repel",            name = "Repel",                     ids = ["actives.repel"],                                                               desc = "Select Repel." },
		{ key = "hook",             name = "Hook / Hook Shield",        ids = ["actives.hook", "actives.rf_hook_shield", "actives.rf_net_pull"],               desc = "Select Hook, Reforged Hook Shield, or Net Pull." },
		{ key = "stun",             name = "Knock Out / Strike Down",   ids = ["actives.knock_out", "actives.strike_down"],                                    desc = "Select Knock Out or Strike Down." },
		{ key = "disarm",           name = "Disarm / Bearded Blade",    ids = ["actives.disarm", "actives.hd_bearded_blade"],                                  desc = "Select Disarm or Hardened Bearded Blade." },
		{ key = "split_shield",     name = "Split Shield",              ids = ["actives.split_shield"],                                                        desc = "Select Split Shield." },
		{ key = "puncture",         name = "Puncture",                  ids = ["actives.puncture"],                                                            desc = "Select Puncture." },
		{ key = "deathblow",        name = "Deathblow",                 ids = ["actives.deathblow"],                                                           desc = "Select Deathblow." },
		{ key = "lunge",            name = "Lunge",                     ids = ["actives.lunge"],                                                               desc = "Select Lunge." },
		{ key = "between_eyes",     name = "Between the Eyes (RF)",     ids = ["actives.rf_between_the_eyes"],                                                 desc = "Activate Reforged Between the Eyes." }
	],

	// Additional popular weapon & combat skills offered in the "+ Add Specific Skill" dropdown
	__ExtraSkillCatalog = [
		{ id = "actives.slash",              name = "Slash" },
		{ id = "actives.gash",               name = "Gash" },
		{ id = "actives.thrust",             name = "Thrust" },
		{ id = "actives.stab",               name = "Stab" },
		{ id = "actives.overhead_strike",    name = "Overhead Strike" },
		{ id = "actives.split",              name = "Split" },
		{ id = "actives.swing",              name = "Swing" },
		{ id = "actives.split_man",          name = "Split Man" },
		{ id = "actives.round_swing",        name = "Round Swing" },
		{ id = "actives.chop",               name = "Chop" },
		{ id = "actives.cleave",             name = "Cleave" },
		{ id = "actives.decapitate",         name = "Decapitate" },
		{ id = "actives.whip",               name = "Whip" },
		{ id = "actives.bash",               name = "Bash" },
		{ id = "actives.cudgel",             name = "Cudgel" },
		{ id = "actives.batter",             name = "Batter" },
		{ id = "actives.destroy_armor",      name = "Destroy Armor" },
		{ id = "actives.demolish_armor",     name = "Demolish Armor" },
		{ id = "actives.shatter",            name = "Shatter" },
		{ id = "actives.smite",              name = "Smite" },
		{ id = "actives.flail",              name = "Flail" },
		{ id = "actives.lash",               name = "Lash" },
		{ id = "actives.pound",              name = "Pound" },
		{ id = "actives.thresh",             name = "Thresh" },
		{ id = "actives.hail",               name = "Hail" },
		{ id = "actives.impale",             name = "Impale" },
		{ id = "actives.reap",               name = "Reap" },
		{ id = "actives.strike",             name = "Strike" },
		{ id = "actives.prong",              name = "Prong" },
		{ id = "actives.perforate",          name = "Perforate" },
		{ id = "actives.skewer",             name = "Skewer" },
		{ id = "actives.line_breaker",       name = "Line Breaker" },
		{ id = "actives.rf_sword_thrust",    name = "Sword Thrust (RF)" },
		{ id = "actives.rf_gouge",           name = "Gouge (RF)" },
		{ id = "actives.rf_deep_impact",     name = "Deep Impact (RF)" },
		{ id = "actives.rf_cleaving_split",  name = "Cleaving Split (RF)" },
		{ id = "actives.rf_cleaving_swing",  name = "Cleaving Swing (RF)" }
	],

	// Default bindings for QoL-owned actions (Slots 1-12, Specific Skills, Bag Swaps, Camera & Tactical QoL)
	function getQoLActionDefinitions()
	{
		local defs = [];

		// 1. Index-Based Ability Slots 1..12 (replaces vanilla hardcoded 1..0 / Numpad 0..9 / Shift+1..2)
		for (local i = 1; i <= 12; ++i)
		{
			local b1 = "";
			local b2 = "";
			if (i <= 9)
			{
				b1 = "" + i;
				b2 = "n" + i;
			}
			else if (i == 10)
			{
				b1 = "0";
				b2 = "n0";
			}
			else if (i == 11)
			{
				b1 = "shift+1";
				b2 = "";
			}
			else if (i == 12)
			{
				b1 = "shift+2";
				b2 = "";
			}

			defs.push({
				id = "qol_slot_" + i,
				kind = "slot",
				slotIndex = i - 1,
				category = "slots",
				context = "tactical",
				name = "Ability Slot " + i,
				desc = "Activate the character's ability at position " + i + " on the skill bar. Overridden if a Specific Skill bind on the same key is present on the active character.",
				defaults = [b1, b2]
			});
		}

		// 2. Preset Specific Skills (all default unbound so they never hijack existing binds until configured)
		foreach (sk in this.__PresetSkills)
		{
			defs.push({
				id = "qol_skill_" + sk.key,
				kind = "skill",
				skillIDs = sk.ids,
				category = "skills",
				context = "tactical",
				name = sk.name,
				desc = sk.desc,
				defaults = ["", ""]
			});
		}

		// 2b. User-added Custom Specific Skills
		foreach (cs in this.__CustomSkills)
		{
			defs.push({
				id = "qol_cskill_" + cs.id,
				kind = "skill",
				skillIDs = [cs.id],
				customSkillId = cs.id,
				category = "skills",
				context = "tactical",
				name = cs.name,
				desc = "Custom specific skill bind (" + cs.id + "). Overrides index-based ability keybinds when available on the active character.",
				defaults = ["", ""],
				removable = true
			});
		}

		// 3. Bag Swaps, Camera Elevation, Zoom, Pan & Tactical QoL (Extra Keybinds featureset built-in)
		for (local b = 1; b <= 4; ++b)
		{
			defs.push({
				id = "qol_bag_" + b,
				kind = "bag",
				bagIndex = b - 1,
				category = "extra",
				context = "tactical",
				name = "Quick Swap Bag Slot " + b,
				desc = "Immediately equip or swap the item in pocket/bag slot " + b + " during tactical combat (respects AP cost and bag space).",
				defaults = ["", ""]
			});
		}

		defs.push({
			id = "qol_cam_level_up",
			kind = "tactical",
			category = "extra",
			context = "tactical",
			name = "Camera Elevation Up",
			desc = "Raise the tactical camera elevation slice by one height level.",
			defaults = ["", ""]
		});

		defs.push({
			id = "qol_cam_level_down",
			kind = "tactical",
			category = "extra",
			context = "tactical",
			name = "Camera Elevation Down",
			desc = "Lower the tactical camera elevation slice by one height level.",
			defaults = ["", ""]
		});

		defs.push({
			id = "qol_cam_zoom_in",
			kind = "camera_hold",
			category = "extra",
			context = "tactical",
			name = "Camera Zoom In",
			desc = "Zoom the tactical camera in (holdable or pressable).",
			defaults = ["pageup", ""]
		});

		defs.push({
			id = "qol_cam_zoom_out",
			kind = "camera_hold",
			category = "extra",
			context = "tactical",
			name = "Camera Zoom Out",
			desc = "Zoom the tactical camera out (holdable or pressable).",
			defaults = ["pagedown", ""]
		});

		defs.push({
			id = "qol_cam_pan_up",
			kind = "camera_hold",
			category = "extra",
			context = "tactical",
			name = "Camera Pan Up (Combat)",
			desc = "Pan the tactical camera upward while held.",
			defaults = ["w", "up"]
		});

		defs.push({
			id = "qol_cam_pan_down",
			kind = "camera_hold",
			category = "extra",
			context = "tactical",
			name = "Camera Pan Down (Combat)",
			desc = "Pan the tactical camera downward while held.",
			defaults = ["s", "down"]
		});

		defs.push({
			id = "qol_cam_pan_left",
			kind = "camera_hold",
			category = "extra",
			context = "tactical",
			name = "Camera Pan Left (Combat)",
			desc = "Pan the tactical camera left while held.",
			defaults = ["a", "left"]
		});

		defs.push({
			id = "qol_cam_pan_right",
			kind = "camera_hold",
			category = "extra",
			context = "tactical",
			name = "Camera Pan Right (Combat)",
			desc = "Pan the tactical camera right while held.",
			defaults = ["d", "right"]
		});

		// Native Wait Round for All (only add standalone if Reforged doesn't already provide Tactical_WaitRound)
		if (!this.hasMSUKeybind("mod_reforged", "Tactical_WaitRound"))
		{
			defs.push({
				id = "qol_wait_turn_all",
				kind = "tactical",
				category = "combat",
				context = "tactical",
				name = "Wait Turn for All Characters",
				desc = "Wait turn for all remaining player characters this round.",
				defaults = ["", ""]
			});
		}

		defs.push({
			id = "qol_toggle_turn_order",
			kind = "tactical",
			category = "extra",
			context = "tactical",
			name = "Toggle Turn Order Numbers",
			desc = "Toggle turn order numbers above every character's curved health and armor bars.",
			defaults = ["", ""]
		});

		defs.push({
			id = "qol_toggle_combat_log",
			kind = "tactical",
			category = "extra",
			context = "tactical",
			name = "Toggle Combat Log",
			desc = "Expand or collapse the tactical combat log.",
			defaults = ["", ""]
		});

		defs.push({
			id = "qol_tactical_retreat",
			kind = "tactical",
			category = "extra",
			context = "tactical",
			name = "Retreat / Flee Battle",
			desc = "Open the tactical retreat prompt.",
			defaults = ["", ""]
		});

		defs.push({
			id = "qol_roster_toggle_perks",
			kind = "roster",
			category = "general",
			context = "roster",
			name = "Toggle Stash / Perks View (Roster)",
			desc = "Switch between the Stash (or Ground) inventory view and the Perks view while the Character / Roster screen is open.",
			defaults = ["p", ""]
		});

		return defs;
	}

	function hasMSU()
	{
		return ("MSU" in ::getroottable()) && ::MSU != null && ("Key" in ::MSU) && ("System" in ::MSU) && ("Keybinds" in ::MSU.System);
	}

	function hasMSUKeybind( _modID, _kbID )
	{
		if (!this.hasMSU())
			return false;
		local byMod = ::MSU.System.Keybinds.KeybindsByMod;
		return (_modID in byMod) && (_kbID in byMod[_modID]);
	}

	// Patch MSU's key maps so Middle Click, Side Mouse 4, Side Mouse 5, and Scroll Wheel are valid
	// and dispatched across ALL MSU keybinds (Vanilla, Reforged, Hardened, Extra Keybinds, etc.).
	function patchMSUMouseSupport()
	{
		if (!this.hasMSU())
			return;

		local extraSQ = {
			"3" : "middleclick",
			"4" : "sidebackward",
			"5" : "sideforward"
		};

		foreach (k, v in extraSQ)
		{
			if (!(k in ::MSU.Key.MouseMapSQ))
				::MSU.Key.MouseMapSQ[k] <- v;
			if (!(v in ::MSU.Key.ReverseMouseMapSQ))
				::MSU.Key.ReverseMouseMapSQ[v] <- k;
		}

		// Allow wheelup / wheeldown in MSU validation too (dispatched by our onMouseInput hook)
		if (!("wheelup" in ::MSU.Key.ReverseMouseMapSQ))
			::MSU.Key.ReverseMouseMapSQ["wheelup"] <- "7_3";
		if (!("wheeldown" in ::MSU.Key.ReverseMouseMapSQ))
			::MSU.Key.ReverseMouseMapSQ["wheeldown"] <- "7_4";
	}

	function normalizeCombo( _raw )
	{
		if (_raw == null || typeof _raw != "string")
			return "";
		local s = strip(_raw).tolower();
		if (s == "")
			return "";

		local parts = split(s, "+");
		local clean = [];
		foreach (p in parts)
		{
			local t = strip(p);
			if (t != "")
				clean.push(t);
		}
		if (clean.len() == 0)
			return "";

		local mainKey = clean.pop();
		if (clean.len() > 1)
			clean.sort();

		local out = "";
		foreach (m in clean)
			out += m + "+";
		out += mainKey;
		return out;
	}

	function isModifierKeyName( _name )
	{
		return _name == "ctrl" || _name == "shift" || _name == "alt";
	}

	function isMouseOnlyKeyName( _name )
	{
		return _name == "middleclick" || _name == "sidebackward" || _name == "sideforward" || _name == "wheelup" || _name == "wheeldown";
	}

	function comboContainsMouseOnly( _combo )
	{
		if (_combo == null || _combo == "")
			return false;
		foreach (part in split(_combo, "+"))
		{
			if (this.isMouseOnlyKeyName(part))
				return true;
		}
		return false;
	}

	function buildComboWithMods( _mainKey, _modsTable )
	{
		local mods = [];
		foreach (m, _v in _modsTable)
		{
			if (m != _mainKey)
				mods.push(m);
		}
		if (mods.len() > 1)
			mods.sort();

		local out = "";
		foreach (m in mods)
			out += m + "+";
		out += _mainKey;
		return out;
	}

	function initDefaults()
	{
		local defs = this.getQoLActionDefinitions();
		foreach (def in defs)
		{
			if (!(def.id in this.__Bindings))
			{
				this.__Bindings[def.id] <- [def.defaults[0], def.defaults[1]];
			}
		}
	}

	function init()
	{
		if (this.__Initialized)
			return;
		this.__Initialized = true;
		this.patchMSUMouseSupport();
		this.initDefaults();
	}

	function loadPersistence()
	{
		this.init();
		if (this.__LoadedPersistence)
			return;

		if (::QoLCollection.Mod == null || !("PersistentData" in ::QoLCollection.Mod) || ::QoLCollection.Mod.PersistentData == null)
			return;

		try
		{
			if (::QoLCollection.Mod.PersistentData.hasFile("Keybinds"))
			{
				local data = ::QoLCollection.Mod.PersistentData.readFile("Keybinds");
				if (data != null && typeof data == "table")
				{
					if ("customSkills" in data && typeof data.customSkills == "array")
					{
						this.__CustomSkills = [];
						local seen = {};
						foreach (cs in data.customSkills)
						{
							if (cs != null && typeof cs == "table" && ("id" in cs) && ("name" in cs) && !(cs.id in seen))
							{
								seen[cs.id] <- true;
								this.__CustomSkills.push({ id = cs.id, name = cs.name });
							}
						}
					}

					this.initDefaults();

					if ("bindings" in data && typeof data.bindings == "table")
					{
						foreach (aid, pair in data.bindings)
						{
							if (typeof pair == "array" && pair.len() >= 2)
							{
								this.__Bindings[aid] <- [
									this.normalizeCombo(pair[0]),
									this.normalizeCombo(pair[1])
								];
							}
						}
					}
				}
			}
			this.__LoadedPersistence = true;
		}
		catch (err)
		{
			::logError("QoLCollection Keybinds loadPersistence error: " + err);
		}
	}

	function savePersistence()
	{
		if (::QoLCollection.Mod == null || !("PersistentData" in ::QoLCollection.Mod) || ::QoLCollection.Mod.PersistentData == null)
			return;

		try
		{
			local saveBindings = {};
			foreach (aid, pair in this.__Bindings)
			{
				if (typeof pair == "array" && pair.len() >= 2)
				{
					saveBindings[aid] <- [pair[0], pair[1]];
				}
			}

			local saveSkills = [];
			foreach (cs in this.__CustomSkills)
			{
				saveSkills.push({ id = cs.id, name = cs.name });
			}

			::QoLCollection.Mod.PersistentData.createFile("Keybinds", {
				version = 1,
				bindings = saveBindings,
				customSkills = saveSkills
			});
		}
		catch (err)
		{
			::logError("QoLCollection Keybinds savePersistence error: " + err);
		}
	}

	// ---- MSU Keybind Enumeration & Two-Way Sync ----

	function classifyMSUKeybind( _modID, _kbID, _kb )
	{
		if (_modID == "vanilla")
		{
			if (_kbID.find("tactical_") == 0)
				return { category = "combat", context = "tactical" };
			if (_kbID.find("world_") == 0)
				return { category = "world", context = "world" };
			return { category = "general", context = "all" };
		}

		if (_modID == "mod_extra_keybinds")
		{
			return { category = "extra_mod", context = "tactical" };
		}

		if (_kb instanceof ::MSU.Class.KeybindSQ)
		{
			local st = _kb.getState();
			if (st == ::MSU.Key.State.Tactical)
				return { category = (_modID == "mod_reforged" || _modID == "mod_hardened") ? "combat" : "other_mods", context = "tactical" };
			if (st == ::MSU.Key.State.World)
				return { category = (_modID == "mod_reforged" || _modID == "mod_hardened") ? "world" : "other_mods", context = "world" };
		}

		if (_modID == "mod_reforged" || _modID == "mod_hardened")
		{
			if (_kbID == "CompareItemTooltips")
				return { category = "general", context = "all" };
			if (_kbID.find("Tactical") != null || _kbID.find("Skill") != null)
				return { category = "combat", context = "tactical" };
			return { category = "other_mods", context = "all" };
		}

		return { category = "other_mods", context = "all" };
	}

	function parseMSUBindString( _str )
	{
		if (_str == null || typeof _str != "string" || _str == "")
			return { b1 = "", b2 = "", extra = [] };

		local parts = split(_str, "/");
		local clean = [];
		foreach (p in parts)
		{
			local c = this.normalizeCombo(p);
			if (c != "")
				clean.push(c);
		}

		local b1 = clean.len() > 0 ? clean[0] : "";
		local b2 = clean.len() > 1 ? clean[1] : "";
		local extra = [];
		for (local i = 2; i < clean.len(); ++i)
			extra.push(clean[i]);

		return { b1 = b1, b2 = b2, extra = extra };
	}

	function getMSUModDisplayName( _modID )
	{
		if (_modID == "vanilla") return "Vanilla";
		if (_modID == "mod_reforged") return "Reforged";
		if (_modID == "mod_hardened") return "Hardened";
		if (_modID == "mod_extra_keybinds") return "Extra Keybinds";
		if (this.hasMSU() && ::MSU.System.ModSettings.hasPanel(_modID))
			return ::MSU.System.ModSettings.getPanel(_modID).getName();
		return _modID;
	}

	function cleanMSUDisplayName( _modID, _kbID, _name )
	{
		local n = (_name != null && _name != "") ? _name : _kbID;
		// Fix well-known vanilla MSU typo ("Toggle Retinue SCreen")
		if (_modID == "vanilla" && _kbID == "world_toggleRetinueButton" && n == "Toggle Retinue SCreen")
			n = "Toggle Retinue Screen";
		if (_modID == "vanilla" && _kbID == "tactical_hideCharacterScreen")
			n = "Close Battle Prep Screen";
		return n;
	}

	function queryKeybindTableData()
	{
		this.loadPersistence();

		local rows = [];
		local defs = this.getQoLActionDefinitions();

		// 1. Add all QoL-owned rows (Slots, Specific Skills, Bag Swaps, Camera, Tactical QoL)
		foreach (def in defs)
		{
			local pair = (def.id in this.__Bindings) ? this.__Bindings[def.id] : [def.defaults[0], def.defaults[1]];
			local isModified = (pair[0] != def.defaults[0] || pair[1] != def.defaults[1]);
			rows.push({
				id = def.id,
				kind = def.kind,
				category = def.category,
				context = def.context,
				name = def.name,
				desc = def.desc,
				source = (def.kind == "slot" || def.kind == "skill") ? "QoL" : "QoL / Extra",
				isJS = false,
				bind1 = pair[0],
				bind2 = pair[1],
				extraCount = 0,
				default1 = def.defaults[0],
				default2 = def.defaults[1],
				isModified = isModified,
				removable = ("removable" in def) ? def.removable : false,
				customSkillId = ("customSkillId" in def) ? def.customSkillId : ""
			});
		}

		// 2. Add all MSU keybinds (Vanilla, Reforged, Hardened, and other active MSU mods).
		// Skip mod_extra_keybinds since QoL Collection disables it and provides all of its actions natively.
		if (this.hasMSU())
		{
			local modOrder = ["vanilla", "mod_reforged", "mod_hardened"];
			local seenMod = {};
			foreach (m in modOrder)
				seenMod[m] <- true;

			local allMods = [];
			foreach (m in modOrder)
			{
				if (m in ::MSU.System.Keybinds.KeybindsByMod)
					allMods.push(m);
			}
			foreach (m, _tbl in ::MSU.System.Keybinds.KeybindsByMod)
			{
				if (!(m in seenMod) && m != ::QoLCollection.ID && m != "mod_extra_keybinds")
					allMods.push(m);
			}

			foreach (modID in allMods)
			{
				local kbMap = ::MSU.System.Keybinds.KeybindsByMod[modID];
				if (kbMap == null || kbMap.len() == 0)
					continue;

				local sourceName = this.getMSUModDisplayName(modID);

				// Preserve MSU settings page order when available
				local orderedIDs = [];
				local seenID = {};
				if (::MSU.System.ModSettings.hasPanel(modID))
				{
					local panel = ::MSU.System.ModSettings.getPanel(modID);
					if (panel.hasPage("Keybinds"))
					{
						local kbPage = panel.getPage("Keybinds");
						local pageEls = ("getAllElementsAsArray" in kbPage) ? kbPage.getAllElementsAsArray() : [];
						foreach (el in pageEls)
						{
							local eid = el.getID();
							if (eid in kbMap)
							{
								orderedIDs.push(eid);
								seenID[eid] <- true;
							}
						}
					}
				}
				foreach (kbID, _kb in kbMap)
				{
					if (!(kbID in seenID))
						orderedIDs.push(kbID);
				}

				foreach (kbID in orderedIDs)
				{
					local kb = kbMap[kbID];
					local cls = this.classifyMSUKeybind(modID, kbID, kb);
					local setting = null;
					local curVal = kb.getKeyCombinations();
					local defVal = curVal;
					if (::MSU.System.ModSettings.hasPanel(modID) && ::MSU.System.ModSettings.getPanel(modID).hasSetting(kbID))
					{
						setting = ::getModSetting(modID, kbID);
						curVal = setting.getValue();
						defVal = setting.getDefaultValue();
					}

					local parsed = this.parseMSUBindString(curVal);
					local defParsed = this.parseMSUBindString(defVal);
					local isJS = (kb instanceof ::MSU.Class.KeybindJS);

					rows.push({
						id = "msu::" + modID + "::" + kbID,
						kind = "msu",
						modID = modID,
						kbID = kbID,
						category = cls.category,
						context = cls.context,
						name = this.cleanMSUDisplayName(modID, kbID, kb.getName()),
						desc = kb.getDescription(),
						source = sourceName,
						isJS = isJS,
						bind1 = parsed.b1,
						bind2 = parsed.b2,
						extraCount = parsed.extra.len(),
						default1 = defParsed.b1,
						default2 = defParsed.b2,
						isModified = (curVal != defVal),
						removable = false,
						customSkillId = ""
					});
				}
			}
		}

		// 3. Annotate conflicts (same non-empty key combo in overlapping context, noting skill->slot override)
		this.annotateConflicts(rows);

		return {
			rows = rows,
			availableSkills = this.discoverAvailableSkills()
		};
	}

	function contextsOverlap( _c1, _c2 )
	{
		if (_c1 == "all" || _c2 == "all")
			return true;
		return _c1 == _c2;
	}

	function annotateConflicts( _rows )
	{
		// Build combo -> array of row indices
		local byCombo = {};
		for (local i = 0; i < _rows.len(); ++i)
		{
			local r = _rows[i];
			r.conflict1 <- "";
			r.conflict2 <- "";
			r.override1 <- false;
			r.override2 <- false;

			if (r.bind1 != "")
			{
				if (!(r.bind1 in byCombo)) byCombo[r.bind1] <- [];
				byCombo[r.bind1].push(i);
			}
			if (r.bind2 != "" && r.bind2 != r.bind1)
			{
				if (!(r.bind2 in byCombo)) byCombo[r.bind2] <- [];
				byCombo[r.bind2].push(i);
			}
		}

		for (local i = 0; i < _rows.len(); ++i)
		{
			local r = _rows[i];
			for (local slot = 1; slot <= 2; ++slot)
			{
				local combo = (slot == 1) ? r.bind1 : r.bind2;
				if (combo == "" || !(combo in byCombo))
					continue;

				local peers = byCombo[combo];
				if (peers.len() <= 1)
					continue;

				local others = [];
				local onlySkillSlotPair = true;
				foreach (j in peers)
				{
					if (j == i)
						continue;
					local o = _rows[j];
					if (!this.contextsOverlap(r.context, o.context))
						continue;
					// Ignore world event 1-6 vs world speed 1-3 (vanilla intentional)
					if (r.id.find("world_event_") != null && o.id.find("world_speed") != null)
						continue;
					if (o.id.find("world_event_") != null && r.id.find("world_speed") != null)
						continue;
					// Ignore Open/Close Character Screen sharing C/I or Campfire sharing P/Escape
					if ((r.id.find("CharacterScreen") != null && o.id.find("CharacterScreen") != null)
						|| (r.id.find("Campfire") != null && o.id.find("Retinue") != null)
						|| (o.id.find("Campfire") != null && r.id.find("Retinue") != null))
						continue;

					others.push(o.name);
					if (!((r.kind == "skill" && (o.kind == "slot" || o.kind == "skill")) || (r.kind == "slot" && o.kind == "skill")))
					{
						onlySkillSlotPair = false;
					}
				}

				if (others.len() > 0)
				{
					local txt = others[0];
					for (local k = 1; k < others.len() && k < 3; ++k)
						txt += ", " + others[k];
					if (others.len() > 3)
						txt += " (+" + (others.len() - 3) + ")";

					if (slot == 1)
					{
						r.conflict1 = txt;
						r.override1 = onlySkillSlotPair;
					}
					else
					{
						r.conflict2 = txt;
						r.override2 = onlySkillSlotPair;
					}
				}
			}
		}
	}

	// Discovers active skills from live player bros (tactical or world roster) + popular weapon catalog
	// so players can add a custom specific-skill bind for any Vanilla, Reforged, Hardened, or modded skill.
	function discoverAvailableSkills()
	{
		local existing = {};
		foreach (sk in this.__PresetSkills)
		{
			foreach (sid in sk.ids)
				existing[sid] <- true;
		}
		foreach (cs in this.__CustomSkills)
			existing[cs.id] <- true;

		local found = [];
		local seen = {};

		local collectActor = function( _actor )
		{
			if (_actor == null)
				return;
			local skills = _actor.getSkills();
			if (skills == null)
				return;
			foreach (sk in skills.queryActives())
			{
				if (sk == null || sk.isGarbage() || sk.isHidden())
					continue;
				local sid = sk.getID();
				if (sid == null || sid == "" || (sid in existing) || (sid in seen))
					continue;
				seen[sid] <- true;
				found.push({ id = sid, name = sk.getName() });
			}
		};

		if (::Tactical.isActive() && ("Entities" in ::Tactical) && ::Tactical.Entities != null)
		{
			foreach (a in ::Tactical.Entities.getInstancesOfFaction(::Const.Faction.Player))
				collectActor(a);
		}
		else if (("World" in ::getroottable()) && ::World != null && ("getPlayerRoster" in ::World) && ::World.getPlayerRoster() != null)
		{
			try
			{
				foreach (b in ::World.getPlayerRoster().getAll())
					collectActor(b);
			}
			catch (err)
			{
			}
		}

		foreach (entry in this.__ExtraSkillCatalog)
		{
			if (!(entry.id in existing) && !(entry.id in seen))
			{
				seen[entry.id] <- true;
				found.push({ id = entry.id, name = entry.name });
			}
		}

		found.sort(function( _a, _b ) {
			return _a.name <=> _b.name;
		});

		return found;
	}

	// ---- Mutation RPCs from JS Keybinds Table ----

	function setKeybindSlot( _actionId, _slot, _combo )
	{
		this.loadPersistence();
		local norm = this.normalizeCombo(_combo);
		local slotIdx = (_slot == 2) ? 1 : 0;

		if (_actionId.find("msu::") == 0)
		{
			if (!this.hasMSU())
				return this.queryKeybindTableData();

			local rest = _actionId.slice(5);
			local sep = rest.find("::");
			if (sep == null)
				return this.queryKeybindTableData();

			local modID = rest.slice(0, sep);
			local kbID = rest.slice(sep + 2);
			if (!this.hasMSUKeybind(modID, kbID))
				return this.queryKeybindTableData();

			local kb = ::MSU.System.Keybinds.KeybindsByMod[modID][kbID];
			local isJS = (kb instanceof ::MSU.Class.KeybindJS);
			if (isJS && this.comboContainsMouseOnly(norm))
			{
				return {
					error = "UI-only (JS) keybinds cannot use Middle/Side Mouse or Wheel.",
					data = this.queryKeybindTableData()
				};
			}

			local setting = (::MSU.System.ModSettings.hasPanel(modID) && ::MSU.System.ModSettings.getPanel(modID).hasSetting(kbID))
				? ::getModSetting(modID, kbID)
				: null;

			local curStr = setting != null ? setting.getValue() : kb.getKeyCombinations();
			local parsed = this.parseMSUBindString(curStr);
			local b1 = parsed.b1;
			local b2 = parsed.b2;

			if (slotIdx == 0)
			{
				b1 = norm;
				if (b1 != "" && b1 == b2)
					b2 = "";
			}
			else
			{
				b2 = norm;
				if (b2 != "" && b2 == b1)
					b1 = "";
			}

			local outParts = [];
			if (b1 != "") outParts.push(b1);
			if (b2 != "") outParts.push(b2);
			foreach (ex in parsed.extra)
			{
				if (ex != "" && ex != b1 && ex != b2)
					outParts.push(ex);
			}

			local newStr = "";
			for (local i = 0; i < outParts.len(); ++i)
			{
				if (i > 0) newStr += "/";
				newStr += outParts[i];
			}

			if (setting != null)
			{
				setting.set(newStr, true, true);
				if (setting.getPersistence())
					::MSU.System.ModSettings.exportSettingToPersistentData(setting);
			}
			return { error = "", data = this.queryKeybindTableData() };
		}

		// QoL-owned action
		if (!(_actionId in this.__Bindings))
			this.__Bindings[_actionId] <- ["", ""];

		local pair = this.__Bindings[_actionId];
		pair[slotIdx] = norm;
		if (norm != "" && pair[1 - slotIdx] == norm)
			pair[1 - slotIdx] = "";

		this.savePersistence();
		return { error = "", data = this.queryKeybindTableData() };
	}

	function addCustomSkill( _skillId, _skillName )
	{
		this.loadPersistence();
		if (_skillId == null || _skillId == "")
			return this.queryKeybindTableData();

		local aid = "qol_cskill_" + _skillId;
		local exists = false;
		foreach (cs in this.__CustomSkills)
		{
			if (cs.id == _skillId)
			{
				exists = true;
				break;
			}
		}

		if (!exists)
		{
			local label = (_skillName != null && _skillName != "") ? _skillName : _skillId;
			this.__CustomSkills.push({ id = _skillId, name = label });
			this.__Bindings[aid] <- ["", ""];
			this.savePersistence();
		}

		return this.queryKeybindTableData();
	}

	function removeCustomSkill( _skillId )
	{
		this.loadPersistence();
		for (local i = this.__CustomSkills.len() - 1; i >= 0; --i)
		{
			if (this.__CustomSkills[i].id == _skillId)
				this.__CustomSkills.remove(i);
		}
		local aid = "qol_cskill_" + _skillId;
		if (aid in this.__Bindings)
			delete this.__Bindings[aid];

		this.savePersistence();
		return this.queryKeybindTableData();
	}

	function resetAction( _actionId )
	{
		this.loadPersistence();

		if (_actionId.find("msu::") == 0)
		{
			if (this.hasMSU())
			{
				local rest = _actionId.slice(5);
				local sep = rest.find("::");
				if (sep != null)
				{
					local modID = rest.slice(0, sep);
					local kbID = rest.slice(sep + 2);
					if (::MSU.System.ModSettings.hasPanel(modID) && ::MSU.System.ModSettings.getPanel(modID).hasSetting(kbID))
					{
						local setting = ::getModSetting(modID, kbID);
						setting.reset();
						if (setting.getPersistence())
							::MSU.System.ModSettings.exportSettingToPersistentData(setting);
					}
				}
			}
			return this.queryKeybindTableData();
		}

		foreach (def in this.getQoLActionDefinitions())
		{
			if (def.id == _actionId)
			{
				this.__Bindings[def.id] <- [def.defaults[0], def.defaults[1]];
				this.savePersistence();
				break;
			}
		}

		return this.queryKeybindTableData();
	}

	function resetAll()
	{
		this.loadPersistence();

		// Reset all QoL-owned bindings
		foreach (def in this.getQoLActionDefinitions())
		{
			this.__Bindings[def.id] <- [def.defaults[0], def.defaults[1]];
		}
		this.savePersistence();

		// Reset Vanilla & Extra Keybinds MSU keybinds
		if (this.hasMSU())
		{
			local resetMods = ["vanilla", "mod_reforged", "mod_hardened"];
			local toExport = [];
			foreach (modID in resetMods)
			{
				if (!(modID in ::MSU.System.Keybinds.KeybindsByMod))
					continue;
				if (!::MSU.System.ModSettings.hasPanel(modID))
					continue;
				local panel = ::MSU.System.ModSettings.getPanel(modID);
				foreach (kbID, _kb in ::MSU.System.Keybinds.KeybindsByMod[modID])
				{
					if (panel.hasSetting(kbID))
					{
						local setting = ::getModSetting(modID, kbID);
						setting.reset();
						if (setting.getPersistence())
							toExport.push(setting);
					}
				}
			}
			if (toExport.len() > 0)
				::MSU.System.ModSettings.exportSettingsToPersistentData(toExport);
		}

		return this.queryKeybindTableData();
	}

	// ---- Squirrel-Side Live Key & Mouse Button Capture ----

	function isCapturing()
	{
		return this.__Capture != null;
	}

	function startCapture( _actionId, _slot, _isJS = false )
	{
		this.__Capture = {
			actionId = _actionId,
			slot = _slot,
			isJS = (_isJS == true),
			pressedMods = {},
			modOnlyCandidate = null
		};
		if (this.hasMSU())
			::MSU.System.Keybinds.InputDenied = true;
	}

	function cancelCapture( _notifyJS = false )
	{
		local wasCapturing = (this.__Capture != null);
		this.__Capture = null;
		this.__CaptureIgnoreUntil = ::Time.getRealTimeF() + 0.12;
		if (this.hasMSU())
			::MSU.System.Keybinds.InputDenied = false;

		if (_notifyJS && wasCapturing && this.hasMSU() && ::MSU.SettingsScreen != null && ::MSU.SettingsScreen.m.JSHandle != null)
		{
			::MSU.SettingsScreen.m.JSHandle.asyncCall("QoL_onKeyCaptureCancelled", null);
		}
	}

	function commitCapture( _combo )
	{
		if (this.__Capture == null)
			return;

		local cap = this.__Capture;
		this.__Capture = null;
		this.__CaptureIgnoreUntil = ::Time.getRealTimeF() + 0.15;
		if (this.hasMSU())
			::MSU.System.Keybinds.InputDenied = false;

		local res = this.setKeybindSlot(cap.actionId, cap.slot, _combo);
		if (this.hasMSU() && ::MSU.SettingsScreen != null && ::MSU.SettingsScreen.m.JSHandle != null)
		{
			::MSU.SettingsScreen.m.JSHandle.asyncCall("QoL_onKeyCaptured", {
				actionId = cap.actionId,
				slot = cap.slot,
				combo = _combo,
				error = res.error,
				tableData = res.data
			});
		}
	}

	function handleCaptureKeyInput( _key )
	{
		if (this.__Capture == null)
		{
			if (::Time.getRealTimeF() < this.__CaptureIgnoreUntil)
				return true;
			return false;
		}

		local kStr = _key.getKey().tostring();
		local state = _key.getState(); // 1 = Press, 0 = Release
		if (!(kStr in this.__KeyMapSQ))
			return true;

		local name = this.__KeyMapSQ[kStr];

		// Escape cancels capture without closing Mod Settings
		if (name == "escape")
		{
			if (state == 0)
				this.cancelCapture(true);
			return true;
		}

		// Modifier keys: allow combining (Ctrl+Mouse4, Shift+Q) OR standalone tap (Shift)
		if (this.isModifierKeyName(name))
		{
			if (state == 1)
			{
				this.__Capture.pressedMods[name] <- true;
				this.__Capture.modOnlyCandidate = name;
			}
			else
			{
				local wasCandidate = (this.__Capture.modOnlyCandidate == name);
				if (name in this.__Capture.pressedMods)
					delete this.__Capture.pressedMods[name];
				if (wasCandidate && this.__Capture.pressedMods.len() == 0)
				{
					this.commitCapture(name);
				}
			}
			return true;
		}

		// Any normal key commits on press with currently held modifiers
		if (state == 1)
		{
			this.__Capture.modOnlyCandidate = null;
			local combo = this.buildComboWithMods(name, this.__Capture.pressedMods);
			this.commitCapture(combo);
		}
		return true;
	}

	function handleCaptureMouseInput( _mouse )
	{
		local id = _mouse.getID();
		if (this.__Capture == null)
		{
			if (id != 6 && id != 1 && ::Time.getRealTimeF() < this.__CaptureIgnoreUntil)
				return true;
			return false;
		}

		// Allow mouse movement and left clicks on UI buttons (Cancel, another cell, × clear, etc.)
		if (id == 6 || id == 1)
			return false;

		local state = _mouse.getState();

		// Scroll wheel (ID 7: state 3 = up, state 4 = down)
		if (id == 7)
		{
			local wheelName = (state == 3) ? "wheelup" : ((state == 4) ? "wheeldown" : null);
			if (wheelName != null)
			{
				this.__Capture.modOnlyCandidate = null;
				local combo = this.buildComboWithMods(wheelName, this.__Capture.pressedMods);
				this.commitCapture(combo);
			}
			return true;
		}

		local idStr = id.tostring();
		if (idStr in this.__MouseMapSQ)
		{
			if (state == 0) // Mouse button press
			{
				this.__Capture.modOnlyCandidate = null;
				local combo = this.buildComboWithMods(this.__MouseMapSQ[idStr], this.__Capture.pressedMods);
				this.commitCapture(combo);
			}
			return true;
		}

		return false;
	}

	// ---- Live Runtime Input Tracking & Action Execution ----

	function resetLiveKeys()
	{
		this.__PressedMods = {};
		this.__HeldKeys = {};
	}

	function isKeyBoundToAction( _actionId, _combo )
	{
		if (_combo == "" || !(_actionId in this.__Bindings))
			return false;
		local pair = this.__Bindings[_actionId];
		return pair[0] == _combo || pair[1] == _combo;
	}

	function isSingleKeyHeldForAction( _actionId )
	{
		if (!(_actionId in this.__Bindings))
			return false;
		local pair = this.__Bindings[_actionId];
		for (local i = 0; i < 2; ++i)
		{
			local c = pair[i];
			if (c != "" && (c in this.__HeldKeys))
				return true;
		}
		return false;
	}

	function hasAnyTacticalQoLBinding( _combo )
	{
		if (_combo == "")
			return false;
		foreach (aid, pair in this.__Bindings)
		{
			if (pair[0] == _combo || pair[1] == _combo)
				return true;
		}
		return false;
	}

	function getActivePlayerActor()
	{
		if (!::Tactical.isActive() || !("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
			return null;
		local active = ::Tactical.TurnSequenceBar.getActiveEntity();
		if (active == null || !active.isAlive() || !active.isPlacedOnMap() || !active.isPlayerControlled())
			return null;
		return active;
	}

	function canExecuteTacticalAction( _state )
	{
		if (_state == null || _state.isInLoadingScreen() || _state.isBattleEnded() || _state.isInCharacterScreen())
			return false;
		if (_state.m.MenuStack.hasBacksteps())
			return false;
		if (_state.m.TacticalMenuScreen != null && _state.m.TacticalMenuScreen.isVisible())
			return false;
		return true;
	}

	function canExecuteRosterAction( _state )
	{
		if (_state == null || _state.isInLoadingScreen())
			return false;
		if (!("CharacterScreen" in _state.m) || _state.m.CharacterScreen == null)
			return false;
		local cs = _state.m.CharacterScreen;
		// Note: cs.isAnimating() also returns true while any popup dialog (Level Up, Dismiss,
		// Rename, or focused Build Notes textarea) is open.
		if (!cs.isVisible() || cs.isAnimating())
			return false;
		if (!("JSHandle" in cs.m) || cs.m.JSHandle == null)
			return false;
		return true;
	}

	function dispatchRosterCombo( _state, _combo )
	{
		if (_combo == "" || !this.canExecuteRosterAction(_state))
			return false;

		this.loadPersistence();
		if (this.isKeyBoundToAction("qol_roster_toggle_perks", _combo))
		{
			_state.m.CharacterScreen.QoL_toggleStashPerksView();
			return true;
		}
		return false;
	}

	function executeSpecificSkill( _state, _skillIDs )
	{
		if (_state.isInputLocked())
			return false;

		local active = this.getActivePlayerActor();
		if (active == null)
			return false;

		local skills = active.getSkills();
		if (skills == null)
			return false;

		local foundSkill = null;
		foreach (sid in _skillIDs)
		{
			local sk = skills.getSkillByID(sid);
			if (sk != null && !sk.isGarbage() && !sk.isHidden())
			{
				foundSkill = sk;
				break;
			}
		}

		// Active bro doesn't have this specific skill -> return false so slot fallback can run!
		if (foundSkill == null)
			return false;

		if (!foundSkill.isUsable() || !foundSkill.isAffordable())
		{
			::Tactical.TurnSequenceBar.flashProgressbars(!foundSkill.isAffordableBasedOnAP(), !foundSkill.isAffordableBasedOnFatigue());
			return true; // Still override index-based slot because the bro HAS this skill
		}

		_state.setActionStateBySkill(active, foundSkill);
		return true;
	}

	function executeSkillSlot( _state, _slotIndex )
	{
		if (_state.isInputLocked())
			return false;

		local active = this.getActivePlayerActor();
		if (active == null)
			return false;

		local actives = active.getSkills().queryActives();
		if (_slotIndex < 0 || _slotIndex >= actives.len())
			return false;

		_state.setActionStateBySkillIndex(_slotIndex);
		return true;
	}

	function executeBagSwap( _state, _bagIndex )
	{
		if (_state.isInputLocked())
			return false;

		local active = this.getActivePlayerActor();
		if (active == null)
			return false;

		local charScreen = _state.m.CharacterScreen;
		if (charScreen == null)
			return false;

		local items = active.getItems();
		if (items == null)
			return false;

		local item = items.getItemAtBagSlot(_bagIndex);
		if (item == null || item.getSlotType() == ::Const.ItemSlot.Bag)
			return true;

		if (!item.isChangeableInBattle())
		{
			::Tactical.EventLog.log("[color=" + ::Const.UI.Color.NegativeValue + "]Cannot swap " + item.getName() + " in battle![/color]");
			return true;
		}

		local targetItems = charScreen.helper_queryEquipmentTargetItems(items, item);
		local unlockedSlots = items.getUnlockedBagSlots();
		local emptyBagSlots = 0;
		for (local i = 0; i < unlockedSlots; ++i)
		{
			if (items.getItemAtBagSlot(i) == null)
				++emptyBagSlots;
		}

		if (emptyBagSlots < targetItems.slotsNeeded - 1)
		{
			::Tactical.EventLog.log("[color=" + ::Const.UI.Color.NegativeValue + "]Not enough space in bag to swap items![/color]");
			return true;
		}

		local involved = [item, targetItems.firstItem, targetItems.secondItem];
		items.getActionCost(involved);

		if (!items.isActionAffordable(involved))
		{
			::Tactical.TurnSequenceBar.flashProgressbars(true, false);
			return true;
		}

		// Perform swap cleanly
		if (targetItems.firstItem != null && !items.unequip(targetItems.firstItem))
			return true;
		if (targetItems.secondItem != null && !items.unequip(targetItems.secondItem))
			return true;
		if (!items.removeFromBag(item))
			return true;

		if (!items.equip(item))
		{
			items.addToBag(item, _bagIndex);
			if (targetItems.firstItem != null) items.equip(targetItems.firstItem);
			if (targetItems.secondItem != null) items.equip(targetItems.secondItem);
			return true;
		}

		if (targetItems.firstItem != null)
			items.addToBag(targetItems.firstItem, _bagIndex);
		if (targetItems.secondItem != null)
			items.addToBag(targetItems.secondItem);

		items.payForAction(involved);
		active.getSkills().update();
		::Tactical.TurnSequenceBar.updateEntity(active.getID());

		if ("OneClick" in ::QoLCollection) ::QoLCollection.OneClick.markDirty();
		if ("ActionList" in ::QoLCollection) ::QoLCollection.ActionList.markDirty(true);
		if ("HitchanceOverlay" in ::QoLCollection) ::QoLCollection.HitchanceOverlay.markDirty(true);
		if ("BagSwapBar" in ::QoLCollection) ::QoLCollection.BagSwapBar.markDirty();
		return true;
	}

	function executeTacticalUtility( _state, _actionId )
	{
		if (_actionId == "qol_cam_level_up")
		{
			_state.topbar_options_onSwitchMapLevelUpButtonClicked();
			return true;
		}
		if (_actionId == "qol_cam_level_down")
		{
			_state.topbar_options_onSwitchMapLevelDownButtonClicked();
			return true;
		}
		if (_actionId == "qol_wait_turn_all")
		{
			if (_state.isInputLocked()) return false;
			if (!("TurnSequenceBar" in ::Tactical) || ::Tactical.TurnSequenceBar == null)
				return false;
			if ("RF_onWaitTurnAllButtonPressed" in ::Tactical.TurnSequenceBar)
			{
				::Tactical.TurnSequenceBar.RF_onWaitTurnAllButtonPressed();
				return true;
			}
			if ("onWaitTurnAllButtonPressed" in ::Tactical.TurnSequenceBar)
			{
				::Tactical.TurnSequenceBar.onWaitTurnAllButtonPressed();
				return true;
			}
			return false;
		}
		if (_actionId == "qol_toggle_turn_order")
		{
			if ("MoraleBars" in ::QoLCollection)
				::QoLCollection.MoraleBars.toggleTurnOrderNumbers();
			return true;
		}
		if (_actionId == "qol_toggle_combat_log")
		{
			if (_state.m.TacticalScreen != null)
			{
				local logMod = _state.m.TacticalScreen.getTopbarEventLogModule();
				if (logMod != null && ("m" in logMod) && logMod.m.JSHandle != null)
					logMod.m.JSHandle.asyncCall("expand", null);
			}
			return true;
		}
		if (_actionId == "qol_tactical_retreat")
		{
			if (_state.isInputLocked()) return false;
			_state.topbar_options_onFleeButtonClicked();
			return true;
		}
		return false;
	}

	// Dispatches QoL tactical actions in strict priority order:
	//   1. Specific Skills (override index-based ability slots!)
	//   2. Index-Based Ability Slots (1-12)
	//   3. Quick Bag Swaps (1-4)
	//   4. Tactical Utility (Elevation, Wait Round, Combat Log, Turn Order, Retreat)
	function dispatchTacticalCombo( _state, _combo, _isDiscrete = false )
	{
		if (_combo == "" || !this.canExecuteTacticalAction(_state))
			return false;

		this.loadPersistence();
		local defs = this.getQoLActionDefinitions();

		// Pass 1: Specific Skills (highest priority - overrides ability slots!)
		foreach (def in defs)
		{
			if (def.kind == "skill" && this.isKeyBoundToAction(def.id, _combo))
			{
				if (this.executeSpecificSkill(_state, def.skillIDs))
					return true;
			}
		}

		// Pass 2: Index-Based Ability Slots (1-12)
		foreach (def in defs)
		{
			if (def.kind == "slot" && this.isKeyBoundToAction(def.id, _combo))
			{
				if (this.executeSkillSlot(_state, def.slotIndex))
					return true;
			}
		}

		// Pass 3: Quick Bag Swaps (1-4)
		foreach (def in defs)
		{
			if (def.kind == "bag" && this.isKeyBoundToAction(def.id, _combo))
			{
				if (this.executeBagSwap(_state, def.bagIndex))
					return true;
			}
		}

		// Pass 4: Tactical Utility
		foreach (def in defs)
		{
			if (def.kind == "tactical" && this.isKeyBoundToAction(def.id, _combo))
			{
				if (this.executeTacticalUtility(_state, def.id))
					return true;
			}
		}

		// Pass 5: Discrete wheel/click zoom only for non-holdable triggers (mouse wheel / mouse buttons);
		// keyboard zoom keys are handled continuously by handleTacticalCameraHold on key hold.
		if (_isDiscrete)
		{
			if (this.isKeyBoundToAction("qol_cam_zoom_in", _combo))
			{
				::Tactical.getCamera().zoomBy(0.35);
				return true;
			}
			if (this.isKeyBoundToAction("qol_cam_zoom_out", _combo))
			{
				::Tactical.getCamera().zoomBy(-0.35);
				return true;
			}
		}

		return false;
	}

	// Handles continuous camera pan & zoom on key hold in tactical_state
	function handleTacticalCameraHold( _state, _combo )
	{
		if (!this.canExecuteTacticalAction(_state) || _state.isInputLocked() || _state.m.IsDeveloperModeEnabled)
			return false;

		local dt = ::Time.getDelta();
		if (this.isKeyBoundToAction("qol_cam_pan_left", _combo))
		{
			::Tactical.getCamera().move(-1500.0 * dt, 0);
			return true;
		}
		if (this.isKeyBoundToAction("qol_cam_pan_right", _combo))
		{
			::Tactical.getCamera().move(1500.0 * dt, 0);
			return true;
		}
		if (this.isKeyBoundToAction("qol_cam_pan_up", _combo))
		{
			::Tactical.getCamera().move(0, 1500.0 * dt);
			return true;
		}
		if (this.isKeyBoundToAction("qol_cam_pan_down", _combo))
		{
			::Tactical.getCamera().move(0, -1500.0 * dt);
			return true;
		}
		if (this.isKeyBoundToAction("qol_cam_zoom_in", _combo))
		{
			::Tactical.getCamera().zoomBy(dt * ::Math.max(60, ::Time.getFPS()) * 0.15);
			return true;
		}
		if (this.isKeyBoundToAction("qol_cam_zoom_out", _combo))
		{
			::Tactical.getCamera().zoomBy(-dt * ::Math.max(60, ::Time.getFPS()) * 0.15);
			return true;
		}
		return false;
	}

	// Returns true if _keyCode is one of vanilla tactical_state's hardcoded camera pan/zoom keys
	// (A=11, Q=27, Left=48, D=14, Right=50, W=33, Z=36, Up=49, S=29, Down=51, PgDn=46, PgUp=47)
	function isVanillaTacticalCameraKey( _keyCode )
	{
		return _keyCode == 11 || _keyCode == 27 || _keyCode == 48
			|| _keyCode == 14 || _keyCode == 50
			|| _keyCode == 33 || _keyCode == 36 || _keyCode == 49
			|| _keyCode == 29 || _keyCode == 51
			|| _keyCode == 46 || _keyCode == 47;
	}

	// ---- Entry Points from State Hooks ----

	function onStateKeyInput( _state, _stateFlag, _key )
	{
		this.loadPersistence();

		if (this.handleCaptureKeyInput(_key))
			return true;

		local kStr = _key.getKey().tostring();
		if (!(kStr in this.__KeyMapSQ))
			return false;

		local name = this.__KeyMapSQ[kStr];
		local keyState = _key.getState(); // 1 = Press/Hold, 0 = Release

		if (this.isModifierKeyName(name))
		{
			if (keyState == 1)
				this.__PressedMods[name] <- true;
			else if (name in this.__PressedMods)
				delete this.__PressedMods[name];
			return false;
		}

		local combo = this.buildComboWithMods(name, this.__PressedMods);

		if (keyState == 1)
		{
			this.__HeldKeys[combo] <- true;

			if (_stateFlag == this.StateTactical)
			{
				if (this.handleTacticalCameraHold(_state, combo))
					return true;
			}
			return false;
		}

		// keyState == 0 (Release): trigger discrete roster & tactical QoL actions
		if (combo in this.__HeldKeys)
			delete this.__HeldKeys[combo];
		// Clean up any stale modifier+key entries if a modifier was released before the main key
		local suffix = "+" + name;
		local staleHeld = [];
		foreach (hk, _v in this.__HeldKeys)
		{
			if (hk == name || (hk.len() > suffix.len() && hk.slice(hk.len() - suffix.len()) == suffix))
				staleHeld.push(hk);
		}
		foreach (hk in staleHeld)
			delete this.__HeldKeys[hk];

		if (_stateFlag == this.StateWorld || _stateFlag == this.StateTactical)
		{
			if (this.dispatchRosterCombo(_state, combo))
				return true;
		}

		if (_stateFlag == this.StateTactical)
		{
			if (this.dispatchTacticalCombo(_state, combo, false))
				return true;
		}

		return false;
	}

	function onStateMouseInput( _state, _stateFlag, _mouse )
	{
		this.loadPersistence();

		if (this.handleCaptureMouseInput(_mouse))
			return true;

		local id = _mouse.getID();
		if (id == 6)
			return false;

		local mState = _mouse.getState();

		// Scroll wheel (ID 7: state 3 = wheelup, state 4 = wheeldown)
		if (id == 7)
		{
			local wheelName = (mState == 3) ? "wheelup" : ((mState == 4) ? "wheeldown" : null);
			if (wheelName == null)
				return false;

			local combo = this.buildComboWithMods(wheelName, this.__PressedMods);

			if (_stateFlag == this.StateWorld || _stateFlag == this.StateTactical)
			{
				if (this.dispatchRosterCombo(_state, combo))
					return true;
			}

			if (_stateFlag == this.StateTactical)
			{
				if (this.dispatchTacticalCombo(_state, combo, true))
					return true;
			}

			// Forward wheel bindings to MSU KeybindsSystem (supports both Press and Release keybinds)
			if (this.hasMSU() && (combo in ::MSU.System.Keybinds.KeybindsByKey))
			{
				if (::MSU.System.Keybinds.call(combo, _state, _stateFlag, ::MSU.Key.KeyState.Press | ::MSU.Key.KeyState.Release))
					return true;
			}

			return false;
		}

		// Mouse buttons (only handle button release mState == 1 for QoL actions;
		// MSU handles its own mouse buttons via our patched MouseMapSQ!)
		local idStr = id.tostring();
		if (!(idStr in this.__MouseMapSQ))
			return false;

		if (id == 1)
			return false; // Never intercept left-click for QoL actions

		local combo = this.buildComboWithMods(this.__MouseMapSQ[idStr], this.__PressedMods);

		if (mState == 1 && (_stateFlag == this.StateWorld || _stateFlag == this.StateTactical))
		{
			if (this.dispatchRosterCombo(_state, combo))
				return true;
		}

		if (mState == 1 && _stateFlag == this.StateTactical)
		{
			if (this.dispatchTacticalCombo(_state, combo, true))
				return true;
		}

		return false;
	}
};

::QoLCollection.Keybinds.init();

// Cleanly disables mod_extra_keybinds at runtime while QoL Collection is installed & active,
// without overwriting the user's persisted mod_extra_keybinds config on disk.
::QoLCollection.__ExtraKeybindsDisabledLogged <- false;
::QoLCollection.disableExtraKeybindsMod <- function( _lockSettings = false )
{
	if (!("Hooks" in ::getroottable()) || ::Hooks == null || !::Hooks.hasMod("mod_extra_keybinds"))
		return;

	local removedBinds = 0;
	local disabledSettings = 0;

	if (("MSU" in ::getroottable()) && ::MSU != null && ("System" in ::MSU))
	{
		// 1. Remove every SQ and JS keybind registered by mod_extra_keybinds so none of them can fire
		if ("Keybinds" in ::MSU.System && ::MSU.System.Keybinds != null
			&& "mod_extra_keybinds" in ::MSU.System.Keybinds.KeybindsByMod)
		{
			local kbTable = ::MSU.System.Keybinds.KeybindsByMod["mod_extra_keybinds"];
			if (kbTable != null)
			{
				local ids = [];
				foreach (id, _kb in kbTable)
					ids.push(id);

				foreach (id in ids)
				{
					try
					{
						::MSU.System.Keybinds.remove("mod_extra_keybinds", id);
						++removedBinds;
					}
					catch (err)
					{
					}
				}
			}
		}

		// 2. Disable mod_extra_keybinds settings in memory (Persistence=false so uninstalling QoL restores them)
		if ("ModSettings" in ::MSU.System && ::MSU.System.ModSettings != null
			&& ::MSU.System.ModSettings.hasPanel("mod_extra_keybinds"))
		{
			local panel = ::MSU.System.ModSettings.getPanel("mod_extra_keybinds");
			local lockMsg = "Disabled while QoL Collection is active (replaced by QoL Collection Keybinds & Bag Quick-Swap Bar).";
			local pages = ("getPages" in panel) ? panel.getPages() : null;
			if (pages != null)
			{
				foreach (page in pages)
				{
					local els = ("getAllElementsAsArray" in page) ? page.getAllElementsAsArray() : [];
					foreach (el in els)
					{
						try
						{
							if (el == null)
								continue;
							if (el instanceof ::MSU.Class.BooleanSetting)
							{
								if (!el.isLocked())
									el.set(false, true, false, false, false, false);
								if (_lockSettings && !el.isLocked())
									el.lock(lockMsg);
								++disabledSettings;
							}
							else if (el instanceof ::MSU.Class.KeybindSetting)
							{
								if (!el.isLocked())
									el.set("", true, false, false, false, false);
								if (_lockSettings && !el.isLocked())
									el.lock(lockMsg);
								++disabledSettings;
							}
						}
						catch (err)
						{
						}
					}
				}
			}
		}
	}

	if (!::QoLCollection.__ExtraKeybindsDisabledLogged)
	{
		::QoLCollection.__ExtraKeybindsDisabledLogged = true;
		::logInfo(format("QoLCollection: Disabled mod_extra_keybinds at runtime (keybinds removed=%i, settings disabled=%i)", removedBinds, disabledSettings));
	}
};
