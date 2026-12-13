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

- **One-Click Execution**: Clicking any target portrait above an ability icon
  executes that ability on that target immediately.
- **Hover Previews & Damage-Encoded Target Blink**: Hovering a target portrait
  above an ability—or hovering an enemy on the battlefield with an attack
  selected—previews the ability (AP/Fatigue, AOE/LOF icons, far-left tooltip,
  enemy hit-chance overlay, and blinking damage preview on the target's
  armor/health bars) and continuously blinks every hit target (including all
  AOE targets) in a color encoding expected damage on the more likely hit
  location (head or body): **light grey** (light armor damage), **dark grey**
  (`>50%` remaining armor), **light red** (light health damage), **dark red**
  (`>50%` remaining health), **black** (lethal), or a proportional blend when
  both armor and health take significant damage. Non-damaging abilities blink
  yellow.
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

Displays a compact strip of tactical combat indicators directly on every visible
character on the battlefield (inspired by Unrecognized UI and Turn Order Numbers):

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

## Morale-Flag Health & Armor Bars

Displays a compact, backgroundless square directly above each visible
character's morale flag (matching the width of the morale flag and scaling with
camera zoom):

- **Square Stacked Bars**: Three equal-width bars stacked into a square with no
  background — **Head Armor** (top, light silver), **Body Armor** (middle,
  steel grey), and **Health** (bottom, red).
- **Configurable Opacity**: Defaults to `30%` opacity and can be toggled or
  adjusted via MSU mod options (**Compact Health & Armor Bars Above Morale Flag**
  and **Morale Flag Health & Armor Bars Opacity**).
- **Blinking Damage Preview**: When an attack targets or can hit an enemy
  (default slot 1 attack, hovered/selected skill, or hovered target portrait),
  the expected amount of armor and health removed blinks directly on the
  corresponding armor and health bars.
- **Injury Icon**: When a character has any active combat injury, its injury
  icon is displayed right next to the health bar on the side away from where the
  character is facing (left for allies facing right, right for enemies facing
  left).
- **Bleeding Drip Effect**: When a character is bleeding, a subtle animated
  crimson drip effect descends from the health bar.
- **Optional Turn Order Numbers Above Bars**: Toggleable via MSU mod options
  (**Show Turn Order Numbers Above Health Bars**), displays each character's
  turn order number directly above their bars using the same font (`Cinzel-Bold`),
  size scaling, colors, and waited `*` indicator as the Turn Order Numbers mod.

## Ended-Turn Character Grey Tint

Toggleable via MSU mod options (**Grey Tint Ended-Turn Characters**). Characters
who have already ended their turn for the current round have their tactical map
model slightly desaturated and dimmed grey so it is immediately clear who has
already acted, automatically restoring to full color on the next round.

## Extended Bandage Window (Hardened)

When the Hardened overhaul mod is installed, bandages can treat fresh temporary
injuries for **2 rounds** after they are received instead of 1 (granting 1
additional turn to bandage fresh injuries). Toggleable via MSU mod options.

## Compatability

Should be compatible with Reforged and Hardened.
