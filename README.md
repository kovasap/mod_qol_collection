# Battle Brothers QoL Collection

A savegame-compatible, freely removable collection of tactical and roster
Quality-of-Life improvements for Battle Brothers.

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
  (including dual-hit skills like Split Man).
- **Nine Lives & Curved Icon Columns**: Shows an active Nine Lives icon at the
  base of the health bar, temporary injuries/bleeding along the inside of the
  health bar, and active status effects (excluding morale state) along the
  outside of the armor bar.
- **Configurable Layout & Occlusion**: Adjust length, horizontal/vertical
  offset, curvature, separate bar and icon opacities, optional terrain
  height-level occlusion, optional foliage/object occlusion (respecting Hide
  Trees), or native world-space rendering behind weapons and morale flags.

## Turn Order Indicators

- **Yellow Turn-Order Dot**: Enabled by default; places a sliding yellow dot
  along the inner edge of each unit's health bar tracking live turn order (top =
  acting now/next, bottom = acting last, including waited units) and
  disappearing once a unit ends its turn.
- **Turn Order Numbers**: Optional Turn Order Numbers-style numerals above each
  unit's bars (with waited `*` indicator and configurable scale), toggleable
  permanently or previewed on hover via the HUD Initiative button.

## Compact Vertical Combat HUD

Enabled by default (**Hide Bottom Turn Order Bar (Vertical Skills)**):

- Removes the bottom turn-order portrait strip to open up battlefield space.
- Arranges the active bro's abilities vertically beside the stats panel (ability
  `1` on top) and lays out clickable target lists horizontally to the right of
  each ability.
- Strips backing plates from the wait/end buttons and adds a matching Initiative
  button above Wait Round displaying the acting bro's live Initiative—hover to
  preview turn-order numbers on the map, click to toggle them on or off.

## Skill-Bar Target Lists

Displays clickable target portraits beside each usable targeted skill in the
skill bar, ordered by highest hit chance (or yellow status chance):

- **One-Click Execution & Hover Priming**: Click any target portrait to use the
  skill immediately, or hover it to prime the skill and update overlays across
  the battlefield.
- **Damage-Encoded Target Blink**: Hovering a target portrait or aiming an
  attack blinks every affected target (including all AOE targets) by expected
  impact: light/dark grey (armor), light/dark red (health), black (lethal),
  blended colors for mixed damage, or yellow for non-damaging skills.

## Click-to-Open Target Ability Popup

Clicking directly on an enemy, ally, or the active character while idle (or
during movement preview) opens a compact ability popup at the cursor showing
usable attacks, ally/self skills, and bag weapon swaps.
Hovering previews damage and blinks targets; clicking executes immediately.

## Enemy Hit-Chance Overlay

Shows a color-coded hit-chance percentage over targetable enemies (defaulting to
the ability in slot `1` and live-updating on skill hover or selection).

## Ended-Turn Character Grey Tint

Slightly desaturates and dims characters—including their baseplates—once they
have ended their turn for the round, making remaining actors easy to spot at a
glance.
Restores cleanly on the next round, death, or when toggled off.

## On-Character Status Visuals

Adds persistent, diegetic visual cues directly on character models for common
Vanilla, Reforged, and Hardened status effects that lack on-model sprites—such
as Staggered (backward recoil tilt & motion arcs), Overwhelmed (stacking inward
chevrons), Goblin/Spider Poison, Bleeding, Shellshocked, Debilitated,
Taunt/Taunted, Riposte/Return Favor/Rebuke, Indomitable, Adrenaline, Killing
Frenzy, Dodge, Hooked Shield, Dismantled/Dented Armor, Frostbound/Grave Chill,
Rattled/Worn Down/Deep Impact, Bone Plating, Taking Aim, Disrupted Flow, and
Warded/Cursed.
All 20 visual groups are enabled by default and individually toggleable in the
**Status Visuals** settings page with an opacity slider.

## Build Notes & Stat Priorities

- Moves traits and abilities into a dedicated single-column strip between the
  character panel and the stash/perks view, freeing space for a persistent
  **Build Notes** text field (also shown beneath the stat picker during
  level-up).
- Left-click any levelable stat icon to add a green up-arrow priority marker,
  right-click for a red down-arrow, or click again to clear.
  Both notes and priority arrows persist in savegames and are safe to remove.

## Endgame Potential

Adds an **Endgame Potential** toggle beneath the character stats panel showing
each attribute's projected Level 11 value (assuming it is leveled every
remaining level), accounting for traits, permanent injuries, and
Vanilla/Reforged/Hardened talent star curves while ignoring gear and temporary
effects.

## Standalone Tactical Status Strip

Optional (off by default).
Displays a compact strip per unit containing its yellow turn-order number,
waited hourglass icon, and active status/injury icons, configurable as a bottom
row, top-of-head row, or left column with scale and opacity sliders.

## Configuration & Compatibility

- All tactical features are configurable via a 5-page **MSU Mod Options** menu
  (*Health & Armor Bars*, *Turn Order Indicators*, *Combat HUD & Targeting*,
  *Tactical Visuals*, *Status Visuals*).
- Requires **Modern Hooks** (`mod_modern_hooks >= 0.4.10`); **MSU** is
  recommended for in-game configuration.
- Compatible with Vanilla, **Reforged**, and **Hardened**.
  Savegame-compatible and freely removable.
