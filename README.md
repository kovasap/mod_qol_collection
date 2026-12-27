# Battle Brothers QoL Collection

A savegame-compatible, freely removable collection of tactical and roster
Quality-of-Life improvements for Battle Brothers.

An overview of this mod and some others I've been working on can be found at https://www.youtube.com/watch?v=g02Lj_zP2b8.  This might be outdated as I change things.

![Tactical Combat Overview](example.png)
*Tactical combat: chunked curved health
& armor bars with yellow damage previews, sliding yellow turn-order dots, Nine
Lives & status icon columns, enemy hit-chance overlays, and the compact vertical
HUD with Initiative/turn-order button and horizontal skill-bar target
portraits.*

![Roster Overview](roster_example.png)
*Character roster: vertical abilities &
traits column, persistent Build Notes field, and Endgame Potential projected
Level 11 stats beside each attribute bar.*

## Curved Health & Armor Bars

Displays curved health (inner) and armor (outer: head top, body bottom) arcs on
the back side of every visible unit, moving and scaling smoothly with zero
camera lag:

- **Chunked or Smooth Arcs**: Rendered as discrete black-bordered chunks along
  the curve by default (toggleable to smooth continuous strokes).
- **Fixed-Capacity Layered Bars**: Each full arc represents `120` HP or armor
  (configurable).
  Pools above capacity render a deeper-colored backing layer underneath the
  draining top layer.
  This makes it easy to see at a glance how much absolute HP units have (instead
  of seeing that your 40 HP bro is 100% health and then watching him get
  one-shot).
- **Damage Previews**: Hovering or selecting an attack highlights expected
  health damage in solid yellow and blinks expected armor damage in white
  (including dual-hit skills like Split Man and multi-hit skills like
  Three-Headed Flail Hail/Cascade and Flurry with sequential armor stripping).
- **Nine Lives & Curved Icon Columns**: Shows an active Nine Lives icon at the
  base of the health bar, temporary injuries/bleeding stacking top-down along
  the inside of the health bar, and remaining non-visual status effects
  (excluding morale state, waiting, and effects that already have on-model
  visual indicators) along the outside of the armor bar.
- **Configurable Layout & Occlusion**: Adjust length, horizontal/vertical
  offset, curvature, separate bar and icon opacities, optional terrain
  height-level occlusion, optional foliage/object occlusion (respecting Hide
  Trees), or native world-space rendering behind weapons and morale flags.

## Turn Order & Threat Indicators

- **Yellow Turn-Order Dot**: Enabled by default; places a sliding yellow dot
  along the inner edge of each unit's health bar tracking live turn order (top =
  acting now/next, bottom = acting last), turning into **two paired yellow
  dots** when a unit has waited and disappearing once a unit ends its turn.
- **Minimal Battlefield UI (Threat `!` Only)**: Toggleable from the HUD button
  column or **Bars & Turn Order** settings. Hides all curved bars, dots, and
  icon columns next to characters and instead shows only a **red `!`** next to
  allies who can be one-shot—or a **yellow `!`** if they can be two-shot—by
  enemies that can reach and attack them in one turn without breaking Zone of
  Control (including ranged attacks with at least `10%` hit chance, accounting
  for terrain AP costs, ammo/reload, line of sight, armor stripping, Bone
  Plating, and Nine Lives).
- **Move-Preview Threat `!`, Collateral ZoC Warnings & Single Threat Blink**:
  - Previewing a move to a new tile displays a red or yellow `!` on the
    destination tile whenever moving there changes the bro's danger level.
  - Also flags any *other* allied bro with a red/yellow `!` if stepping away
    drops your Zone of Control and exposes them to a new 1-shot or 2-shot
    threat.
  - Clicking to prime a move blinks the responsible enemy or enemies once in
    red (1-shot) or yellow (2-shot).
- **Turn Order Numbers**: Optional Turn Order Numbers-style numerals above each
  unit's bars (with waited `*` indicator, configurable scale, and horizontal /
  vertical offset sliders), toggleable permanently (`0` / `1`) or previewed on
  hover via the HUD toggle column. Automatically detects standalone
  `mod_turn_order` to avoid drawing duplicate numbers.

## Compact Vertical Combat HUD

Enabled by default (**Hide Bottom Turn Order Bar (Vertical Skills)**):

- Removes the bottom turn-order portrait strip to open up battlefield space.
- Arranges the active bro's abilities vertically beside the stats panel (ability
  `1` on top) and lays out clickable target lists horizontally to the right of
  each ability.
- Strips backing plates from the wait/end buttons and adds a dedicated toggle
  button column to their left with a **Turn Order Number** button (`0` when off,
  `1` when on; hover to preview, click to toggle) and a **Minimal / Full UI**
  button (`!` when minimal, bar symbol when full).
- **In-Battle Bag Quick-Swap Bar**: Displays clickable bag-slot item icons to
  the left of the active brother's stats panel (cleanly overriding third-party
  bag widgets like Extra Keybinds) with AP cost / Quick Hands `0` AP badges,
  ammo counts, native item tooltips, and one-click weapon/item swapping.
- **Non-Attack Ability Cursors**: Uses the `Give` (open hand) cursor for
  non-attack self/ally abilities and `Boot` for movement abilities like
  Footwork, while keeping `Attack` for attacks and preserving custom cursors
  (`Bandage`, `Drink`, `Rotation`).
- **Unaffordable Skill Dimming on Move Preview**: While previewing a move,
  skills that will lack enough remaining AP/Fatigue (or ranged skills blocked by
  melee Zone of Control at the destination) dim automatically in the skill bar.
- **Docked Bottom-Right Battle Tooltips**: Character, tile, and skill tooltips
  dock cleanly to the right side of the screen (away from the combat log and
  abilities) with a configurable hover-grace delay for nested tooltips.

## Skill-Bar Target Lists

Displays clickable target portraits beside each usable targeted skill in the
skill bar, ordered by highest hit chance (or yellow status chance):

- **One-Click Execution, Lethal Skull Pips & Hover Priming**: Click any target
  portrait to use the skill immediately, or hover it to prime the skill and
  update overlays across the battlefield. A small corner skull badge marks
  targets likely or guaranteed to die on hit (toggleable in **Combat HUD &
  Targeting**).
- **Damage-Encoded Target Blink**: Hovering a target portrait or aiming an
  attack blinks every affected target (including all AOE targets) by expected
  impact: light/dark grey (armor), light/dark red (health), black (lethal),
  blended colors for mixed damage, or yellow for non-damaging skills.

## Auto-Prime on Mouseover (1-Click Attack)

When idle, mousing over an enemy automatically primes the active character's
first usable basic attack so you can attack in a single click, and mousing over
the active character primes their first usable self-targeting ability by ability
index. Moving off the target unprimes cleanly, and manually selected skills or
movement previews are never overridden.

## Enemy Hit-Chance Overlay & Reforged Damage %

- **Reforged Hit-Chance Damage %** (on by default): Directly beneath Reforged's
  hit-chance number (aligned under the number, not the ability icon) on both
  player attacks (`toHit`) and incoming enemy attacks (`toBeHit`), shows
  side-by-side average % of remaining armor (left) and remaining health (right)
  destroyed on a hit to the most likely body part—omitting armor when none
  remains, matching Reforged's dimmed opacity on acted enemies, hiding
  out-of-reach ranged-only enemy labels, and adding a skull next to `toBeHit`
  when an enemy hit can one-shot your bro. Individually toggleable in **Combat
  HUD & Targeting**.
- **QoL Hit-Chance Overlay** (off by default): Optional standalone color-coded
  hit-chance percentage over targetable enemies (defaulting to slot `1` and
  live-updating on skill hover or selection). Disabled by default so Reforged's
  built-in hit-chance overlay is used natively.

## Floating Damage % & Combat Event Popups

- **Floating Damage % Numbers**: Floats animated damage numbers off characters
  whenever an attack lands, showing the percentage of remaining armor
  (silver-grey with head/body armor icon) and remaining health (red with health
  icon, or gold with skull on lethal hits) removed by the strike.
- **Floating Status & Injury Callouts**: Floats crisp color-coded callouts for
  inflicted injuries and major debuffs (`STUNNED`, `DAZED`, `STAGGERED`,
  `NETTED`, `ROOTED`, `DISARMED`, `POISONED`, `BLEEDING`, `ASLEEP`, `CHARMED`).
  Both popups are independently toggleable in **Tactical Visuals**.

## Ended-Turn Character Grey Tint

Slightly desaturates and dims characters—including their baseplates—once they
have ended their turn for the round, making remaining actors easy to spot at a
glance.
Restores cleanly on the next round, death, or when toggled off.

## On-Character Status Visuals

Adds persistent, diegetic visual cues directly on character models for common
Vanilla, Reforged, and Hardened status effects that lack on-model sprites—such
as Staggered (backward recoil tilt & motion arcs), Overwhelmed (stacking inward
chevrons), Goblin/Spider Poison, Shellshocked, Debilitated,
Taunt/Taunted, Riposte/Return Favor/Rebuke, Indomitable, Adrenaline, Killing
Frenzy, Dodge, Hooked Shield, Dismantled/Dented Armor, Frostbound/Grave Chill,
Rattled/Worn Down/Deep Impact, Bone Plating, Taking Aim, Disrupted Flow, and
Warded/Cursed.
All 19 visual groups are enabled by default and individually toggleable in the
**Status Visuals** settings page with an opacity slider.

## Build Notes & Stat Priorities

- Moves traits and abilities into a dedicated single-column strip between the
  character panel and the stash/perks view, freeing space for a persistent
  **Build Notes** text field (also shown beneath the stat picker during
  level-up).
- Left-click any levelable stat icon to add a green up-arrow priority marker,
  right-click for a red down-arrow, or click again to clear.
  Both notes and priority arrows persist in savegames and are safe to remove.
- Includes a rebindable hotkey to quickly toggle between the **Stash** and
  **Perks** tabs on the roster screen.

## Endgame Potential

Adds an **Endgame Potential** toggle beneath the character stats panel showing
each attribute's projected Level 11 value (assuming it is leveled every
remaining level), accounting for traits, permanent injuries, and
Vanilla/Reforged/Hardened talent star curves while ignoring gear and temporary
effects.

## Unified Keybinds Manager

Adds a dedicated **Keybinds** page inside the mod's MSU Mod Options formatted
as a searchable, filterable scrollable table (`Action` | `Bind 1` | `Bind 2`):

- **Full Mouse & Keyboard Capture**: Bind any keyboard key, `Ctrl`/`Shift`/`Alt`
  combo, **Middle Click**, **Side Mouse 4 / 5**, **Right Click**, or **Scroll
  Wheel Up / Down** across all game actions—capturing directly in Squirrel so
  mouse side buttons work reliably even where standard MSU menus cannot bind
  them.
- **Rebindable Ability Slots & Specific Skill Overrides**: Rebind index-based
  Ability Slots `1–12`, and bind 30+ preset Specific Skills (plus any
  additional Vanilla, Reforged, Hardened, or modded skill via **+ Add Skill**)
  that automatically override index-based slot keys whenever the active bro has
  that skill and fall through cleanly when they do not.
- **All Actions in One Place**: Unifies Vanilla (MSU), built-in Extra Keybinds
  actions (Quick Bag Swaps `1–4`, Camera Elevation Up/Down, Pan/Zoom, Wait
  Round, Combat Log, Turn Order toggle, Retreat), Reforged, Hardened, and any
  other installed MSU mods (including `mod_extra_keybinds`), with dual bind
  slots, override/conflict highlights, and per-row or full reset.

## Standalone Tactical Status Strip

Optional (off by default).
Displays a compact strip per unit containing its yellow turn-order number,
waited hourglass icon, and active status/injury icons, configurable as a bottom
row, top-of-head row, or left column with scale and opacity sliders.

## Configuration & Compatibility

- All tactical features are configurable via a 5-page **MSU Mod Options** menu
  (*Bars & Turn Order*, *Combat HUD*, *Tactical Visuals*, *Status Visuals*,
  *Keybinds*).
- Requires **Modern Hooks** (`mod_modern_hooks >= 0.4.10`); **MSU** is
  recommended for in-game configuration.
- Compatible with Vanilla, **Reforged**, and **Hardened**.
  Savegame-compatible and freely removable.
