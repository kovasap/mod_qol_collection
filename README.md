# README

A savegame-compatible, freely removable collection of QoL features for Battle Brothers.

## One-click Ability Use

Instead of clicking an ability, then selecting the target, this mod makes it so
that hovering over different tiles shows the available abilities that can be
used directly over that tile.
Then, when hovering over those abilities they are previewed (e.g. stamina cost,
hit chance, etc.).
Clicking the abilities uses them right away.

Abilities that target self, such as shieldwall, recover, etc.
appear when hovering over the acting character.

This feature should be general enough to work with all abilities, instead of
hardcoding behavior for each one.

An option to swap weapons will also appear when hovering over the acting
character, if they have any in their bag.

Before selecting any abilities, a color-coded **Hit Chance %** hovers over
targetable enemies at the bottom-right corner of their portraits (on top of the
morale flag), overriding Hardened's duplicate enemy hit-chance overlay. Expected
armor and health damage is previewed directly as a **blinking highlight** on the
compact armor and health bars above the morale flag (using the more likely hit
location—body by default, or head when effective headshot chance exceeds 50%,
such as Flail's Lash).

By default this reflects the basic attack in slot `1`, and live updates whenever
hovering an ability icon in the bottom skill bar, selecting an ability (by
clicking or pressing a number key), or hovering a target portrait. Hit chance
and blinking armor/health damage previews can each be toggled independently in
MSU mod options.

## Skill-Bar Target Lists

Toggleable in MSU mod options (**Skill-Bar Target Lists**). On a player
character's turn, displays a vertical list of clickable target portraits
directly above each usable targeted ability icon in the bottom skill bar (above
the turn order row):

- **One-Click Execution & Hover Priming**: Clicking any target portrait above an
  ability icon executes that ability on that target immediately. Hovering over a
  target portrait also **primes** (selects) that ability just as if its skill
  icon were clicked, updating hit chances and bar previews across all enemies so
  you can immediately click any valid target on the battlefield to use it.
- **Hover Previews & Damage-Encoded Target Blink**: Hovering a target portrait
  above an ability—or hovering an enemy on the battlefield with an attack
  selected—previews the ability (AP/Fatigue, AOE/LOF icons, bottom-right skill
  tooltip, enemy hit-chance overlay, and damage preview on the target's
  armor/health bars) and continuously blinks every hit target (including all
  AOE targets) in a color encoding expected damage on the more likely hit
  location (head or body, or both combined for Split Man): **light grey** (light
  armor damage), **dark grey** (`>50%` remaining armor), **light red** (light
  health damage), **dark red** (`>50%` remaining health), **black** (lethal), or
  a proportional blend when both armor and health take significant damage.
  Non-damaging abilities blink yellow.
- **Click-to-Open Target Ability Popup**: Clicking directly on an enemy, ally,
  or the active character themselves before priming any ability (while idle or
  previewing a movement path) pops up a compact ability menu right where you
  clicked showing all usable attacks (on enemies), ally-targeting abilities (on
  allies), or self-targeting abilities and bag weapon swaps (on the acting
  character). Hovering an icon previews damage on the target's bars and blinks
  hit targets in damage-encoded colors; clicking executes immediately, and
  right-clicking or clicking empty ground dismisses the popup.
- **Clean Full-Portrait Hit Chance**: Targets above each ability are ordered
  with the highest hit chance closest to the ability icon, displaying a large,
  backgroundless hit chance (or yellow status chance) across the entire target
  portrait so the portrait underneath stays clearly visible.

## Build Notes

Make the roster UI a bit wider, then put all the abilities and traits in a new
column vertically laid out between the character panel and the stash/perks and
formation sections.
In the new space where abilties/traits were, add a new free form text field like
the character name and title where the player can type notes about how that
character's build should work.

Then in addition to this, make it so that left clicking the icons for stats that
can be leveled up puts a little upward green arrow above the stat, and right
clicking puts a downward red arrow.
Clicking again removes this element.
This is for the player to note to themselves what stats to prioritize on level
up.
Make it so that these settings / fields are kept when saving the game.
Make it so that the stat prioritization icons and the notes are visible when
selecting level up stats.
In this screen, the notes should appear below the stat level up screen with a
brown background.

## Endgame Potential

Adds an **Endgame Potential** checkbox toggle below the character stats panel on
the roster screen. When enabled, the eight levelable attribute bars shrink
slightly to display each stat's expected Level 11 value beside it, assuming the
stat is chosen on every remaining level-up. The projection accounts for traits,
permanent injuries, and talent stars (including Vanilla, Reforged, Hardened, and
negative talent curves), while ignoring equipped gear and temporary injuries or
effects.

## Tactical Status Icons & Turn Order

Optional (off by default; toggleable via MSU mod options **Show Tactical Status
& Turn Order Strip**). Displays a compact strip of tactical combat indicators
directly on every visible character on the battlefield (inspired by Unrecognized
UI and Turn Order Numbers):

- **Turn Order Number**: Shown in yellow as the first element of the strip (`1`,
  `2`, `3`, etc. for remaining turns in the current round, or a dimmed `–` once
  the unit has acted this round).
- **Waited Indicator**: Shows an hourglass icon whenever a character has waited
  their turn and is still waiting to finish acting this round.
- **Status Effects & Injuries**: Displays icons for all active status effects
  and temporary/semi injuries affecting the character.
- **Configurable Layout, Scale & Opacity**: Displayed by default as a horizontal
  row below each character, with MSU mod options to place it on top of the
  character's head or in a vertical column to their left, adjust icon scale and
  opacity, or toggle the overlay off.

## Morale-Flag Health Blocks & Armor Bars

Displays compact, backgroundless chunked health blocks and armor bars directly
above each visible character's morale flag (matching the width of the morale
flag and scaling with camera zoom):

- **Chunked Health & Armor Blocks Overflowing Upward**: Health, **Body Armor**
  (steel grey), and **Head Armor** (light silver) are all displayed as discrete
  blocks of `40` points each (configurable via **Bar Block Size (HP / Armor)**),
  3 blocks per row, with any remainder below the block size shown as a separate
  smaller block. Large health or armor pools overflow upward across multiple
  rows (for example, 5 rows for Unholds), while zero armor takes no space.
- **Configurable Opacity (65% Default)**: Defaults to `65%` opacity (shared by
  the bars, injury icons, and optional turn order numbers) and can be toggled or
  adjusted via MSU mod options.
- **Damage Previews**: When an attack targets or can hit an enemy (default slot
  1 attack, hovered/selected skill, or hovered target portrait), expected armor
  damage blinks (`1.5s`) across the affected chunked head/body armor blocks and
  expected health damage is highlighted steadily in black across the exact
  chunked health blocks that would be removed. Dual-hit skills like **Split
  Man** preview damage on both the head and body armor blocks along with the
  combined primary + secondary HP damage.
- **Injury & Bleeding Icon Column**: Active combat injuries and bleeding are
  displayed as larger icons in a vertical column right beside the health bars
  on the side away from where the character is facing (left side for players
  and allies, right side for enemies).
- **Optional Turn Order Numbers Above Bars**: Toggleable via MSU mod options
  (**Show Turn Order Numbers Above Health Bars**), displays each character's
  turn order number directly above their bars using the same font (`Cinzel-Bold`),
  size scaling, colors (with a brown outline), and waited `*` indicator as the
  Turn Order Numbers mod, and sharing the same opacity slider.

## Ended-Turn Character Grey Tint

Toggleable via MSU mod options (**Grey Tint Ended-Turn Characters**). Characters
who have already ended their turn for the current round have their tactical map
model slightly desaturated and dimmed grey so it is immediately clear who has
already acted, automatically restoring to full color on the next round.

## Compatability

Should be compatible with Reforged and Hardened.
