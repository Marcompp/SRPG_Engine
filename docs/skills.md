# Skills (design notes)

Design for the skill system. Nothing here is implemented yet. Modeled on the FE8 Skill
System hack: skills come from many sources, are data, and plug into a fixed set of
moments in the game (before combat, each strike, after combat, turn start, the unit
menu...).

## Goals

- One system for everything a unit "has": class abilities (Dance, Inspire), racial
  traits (Troll regeneration, Human EXP bonus), personal skills, weapon and item
  skills, and skills learned from levels or scrolls.
- Most skills are **pure data** in `data/skills.cfg`, built from a small set of
  effect types. Skills that don't fit get a named handler in code (an escape hatch,
  not the default).
- Every number the player sees (forecast, stats screen) already includes skill
  effects, so the AI and the forecast agree with what happens.

## Where skills come from

A unit's skills are the union of these sources, recomputed when any of them changes:

| Source | Data | Notes |
|---|---|---|
| Personal | roster `"skills": [...]` | Character-specific (FE's personal skills) |
| Class | `Classes.DATA[c].skills` | Lost on reclass/promotion unless learned |
| Class, by level | `Classes.DATA[c].learn: {5: "Canto", 15: "Luna"}` | Learned for good when reaching the level in that class |
| Personal, by level | roster `"learn": {10: "Miracle"}` | Same, per character |
| Race | `Races.DATA[r].skills` | Racial traits become skills (see Migration) |
| Equipped weapon | `Weapons.DATA[w].skills` | Only while equipped (e.g. a Wo Dao-like crit sword) |
| Held item | `Items.DATA[i].skills` | Only while in the inventory (rings, charms) |
| Scroll | item kind `"scroll"`, `"skill": "Vantage"` | Using it teaches the skill for good; the scroll is used up |
| Temporary | roster `"temporary": [...]`, AI preset `temporary` | For one chapter (level design: a boss bound to its throne; a blessing given for a chapter); dropped when the chapter ends. The `turret` preset grants Stationed (MOV --), `boss` Anchored (MOV --, can't be Shoved, Rescued or warped); a sleeper holding still (AI `wake`, move `hold`) gets Dormant until it wakes (a label only: its MOV still counts for the danger zone); a recruited unit loses its preset's and Dormant. Scenery: Untargetable (nothing but Talk can pick it), Unselectable (can't be selected or inspected; left out of the unit list, side counts, danger zone and rout goals) and Statue (both, and it counts as breakable terrain: broken by tile rules, AI breakers included, and dies when broken). Pair a Statue with Petrify (roster `"statuses": ["Petrify"]`) to keep it still and grey from the start |

"Learned" skills (from levels and scrolls) are stored on the unit (`Unit.learned`, at
most 5) and saved; so are temporary ones (`Unit.temporary_skills`, no cap), until the
chapter ends. The others are derived from class, race, roster and inventory every
time. Temporary skills count as the unit's own, body skills (`handling`, `move`)
included.

## What a skill can do

A skill is a dictionary with a name, a description, and one or more effects. Each
effect has a **kind**, saying when it applies, and optional **conditions**.

### Effect kinds

| Kind | When | Examples |
|---|---|---|
| `stats` | Always (or while its conditions on the unit hold: `hp_below`, `hp_above`, `mounted`): flat changes to stats, MOV, max HP/MP | Celerity (+1 MOV), Strength +2, Flee (+2 MOV at half HP) |
| `battle` | When combat numbers are computed (forecast, AI, the real fight): changes to Atk, Def, Hit, Avo, Crit, Crit avoid, AS | Wrath, Darting Blow, Fortress, Charm-like auras |
| `rules` | Combat structure: strike order and counters | Vantage, Desperation, Quick Riposte, Wary Fighter, Close/Distant Counter, Dazzle (no counter) |
| `proc` | Each strike, with an activation rate | Luna, Sol, Pavise, Aegis, Coup de Grâce, Miracle, Astra |
| `proc_factor` | Multiplies every proc's activation rate, defensive ones too (the highest counts) | Way of the Sword (x1.5) |
| `after_combat` | Once the fight is over | Lifetaker (heal on kill), Galeforce (act again after a kill), Poison Strike, Savage Blow, Flow and Crowd Pleaser (`gain_status`: a buff on a kill) |
| `miss_crit`, `auto_weapon`, `bonus_action` | In and around a fight: Crit after misses, switching weapons when attacked, a second Dance or cast, an attack after another action | Fury, Master at Arms, Encore, Double Cast, Flourish and Leverage (player units only for now) |
| `rally_status` | When it Inspires: cures its targets (but lingering statuses and buffs) and gives them a status | Hold the Line (Unbroken) |
| `turn_start` | Start of the unit's phase | Renewal (heal %), MP regen, MP per missing HP (Bloodwell), Imbue |
| `rest` | When it Waits without having acted (moving and trading are fine; an enemy that only moves counts too): heal %, MP %, a forage (an item found on an unspent tile of a terrain, which is then spent for the map), a status | Hale and Hearty, Meditation, Forage, Forced March |
| `command` | Adds an entry to the unit menu | Dance, Inspire, Steal, Rally, Berserk (Rampage: gives itself Berserk, ending its turn; player units), Vault (Phantom: jump over an adjacent unit of any side, ending its turn; player units), Jump (two tiles straight, over anything, ending its turn; no class yet) |
| `map` | Movement and positioning | Pass (move through enemies), Pathfinder (all terrain costs 1), Canto (move again after acting), Gallop (Canto with full MOV) |
| `canto_after` | Canto, but only after some actions (dance, steal, open, loot, door) | Footwork (after Dancing), Getaway (after Stealing, Looting, or opening a chest or door) |
| `range_factor` | Multiplies spells' max range, after every bonus | Remote Casting (x2) |
| `overlooked` | Enemy AI: it attacks and heads for the unit only with nobody else to go for | Forgettable |
| `per_gold` | Battle modifiers that grow with the army's gold (per step, up to a max) | Golden Lance (+1 Atk per 1000 gold, up to +5) |
| `per_foe` | Battle modifiers for each foe within a radius | Battle Turner (+1 Atk and DEF per foe within 3) |
| `per_tile_moved` | Battle modifiers for each tile moved this phase (the AI doesn't plan around it) | Charge (+3 Hit), Full Tilt (+2 Crit) |
| `foe_battle` | Battle modifiers for whoever fights it (Oblivious foes ignore them) | Dread (-10 Hit, Crit and Crit avoid) |
| `ranged_bonus` | Max range on its own phase for attacks that reach 2 or more; the danger zone counts it, counters don't | Longshot (+1) |
| `no_carry_penalty`, `lower_defense`, `effective_tiles`, `shared_heal`, `weapon_mp` | Rescue without the DEX/AGI halving; weapon strikes against the lower of DEF and magic defense; triple might against breakable tiles; healing an ally heals itself too; MP per HP its weapons take off in a fight | Escort, Holy Strike, Battering, Shared Blessing, Syphon |
| `ignore_terrain`, `pierce`, `strike_reduction`, `mana_burn`, `weapon_element`, `twin_strikes` | Its attacks ignore the target's terrain; a share of DEF its strikes always ignore; less damage from each weapon strike (heeds conditions on the unit: Rampage, while Berserk); MP taken from whoever it hits; an element its weapon strikes count as; each strike twice when it initiates and doesn't double | From Above, Rend, Ironscale, Rampage, Mana Burn, Sacred Blade, Raking Talons |
| `damage_mp` | MP recovered per HP lost, whatever hurt it | Second Wind (1 MP per HP) |
| `sturdy` | Above a fraction of max HP, no single strike (weapon or spell) brings it below 1 HP | Unbreakable (above half) |
| `oblivious` | Foes' skills and auras give them no combat bonuses against it (penalties still count); hostile auras skip it; restrictions (Magic Seal) still apply | Oblivious |
| `crit_factor`, `crit_per_missing_mp`, `precision`, `crit_per_foe_hp` | When Crit is computed: multiply the final chance (heeds conditions on the unit: Frenzy, with a status ailment), add Crit per missing MP, add the hit chance over 100, add Crit per HP the target has left | Killing Machine and Frenzy (x2), Spellburn, Precision, Cleave (half the target's HP) |
| `effective` | Tags its weapons and spells are effective against | Exorcism (undead) |
| `status_spell_hit`, `spell_cost`, `inspire_range` | Spells and commands: Hit with status spells, spell cost, Inspire's reach | Hex, Mana Thrift (half), Muster (2 tiles) |
| `hp_per_mp` | When paying for a spell: MP it lacks, paid in HP instead | Blood Magic (1 HP per MP, never the last HP) |
| `triangle` | When the weapon triangle is computed: multiplies it, for both sides | Triangle Adept (x2) |
| `exp` | EXP and growth | Paragon (EXP x2), the Human EXP bonus, growth boosts |
| `aura` | Wraps a `battle` effect, or restrictions as statuses have, for units within a radius (allies, enemies or all) | Charisma (+10 Hit/Avo to allies within 3), Anathema, Magic Seal (no magic nearby) |
| `aura_immune`, `weapon_immunity` | Auras that skip the unit; weapon strikes dealing it 0 | Seal Ward, Physical Immunity |

### Conditions

Shared by every kind, so new skills rarely need code. All listed conditions must hold:

- `initiating` / `defending`: who started the fight
- `phase`: "player" / "enemy"
- `hp_below` / `hp_above`: fraction of max HP
- `foe_hp_below`: the foe's HP, likewise (Pragmatist)
- `has_status`: true, any status ailment (not a buff: Frenzy); or a status name or list (Rampage: "Berserk")
- `foe_promoted`: the foe's class is a promoted one (Underdog)
- `range`: e.g. [1, 1] for melee only
- `weapon_type`: "sword", "bow"... (own equipped weapon)
- `foe_tag`: the opponent has a tag ("flying", "horse", "spirit"...)
- `adjacent_ally` / `no_adjacent_ally`
- `adjacent_gender`: an ally of that gender next to it (Lady's Man)
- `foe_casting`: the foe attacks it with a spell, its counter included (Spellbreaker)
- `first_defense`: it's defending, and no foe has attacked it yet this phase (Precognition)
- `terrain`: standing on certain terrain keys
- `foe_terrain_bonus`: the foe gets DEF or Avo from its tile (Boarder)
- `mounted`: true / false; the only condition `terrain_ratios` checks (Trail Crosser)
- `foe_mounted`: the foe rides a mount (Brace)
- `foe_cant_counter`: it attacks, and the foe can't strike back (Cutthroat)
- `casting`: it attacks with a spell (Heavenly Casting)
- `foe_slower`: the foe has less AGI (Skydance)
- `carrying`: carrying a unit (Reckless Devotion)
- `turn`: a turn number or [first, last] (Eager)
- `stats` heed only the conditions on the unit alone: `hp_below`, `hp_above`, `mounted`, `carrying`, `turn`

### Activation rates (procs)

`"rate"` is either a number (fixed %) or a stat expression evaluated on the skill's
owner: `"dex"`, `"lck"`, `"dex/2"`, `"lv"`. FE uses SKL for most procs; DEX is the
closest stat here. Procs show the skill name as a popup when they fire. They are not
in the forecast (as in FE), and the AI ignores them when choosing targets.

### Proc effects

A small fixed set covers most of FE: `pierce` (ignore a fraction of DEF: Luna),
`drain` (heal a fraction of damage dealt: Sol), `reduce` (cut damage taken by a
fraction: Pavise/Aegis), `extra_strikes` (Astra), `lethal` (instant kill), `survive`
(survive a lethal hit at 1 HP: Miracle), `damage_bonus` (+X damage), `other_stat` (+part of
the stat it isn't attacking with: Duality, the one proc that also rolls on spells),
`stat_damage` (+part of a named stat: Tail Slam, half its DEF).

### Escape hatch

`"handler": "galeforce"` names a function in `scripts/skill_handlers.gd`, called at the
skill's kind's moment with the unit and context. Only for skills the data can't
express.

## Example data

```gdscript
"Wrath":        {"desc": "+20 Crit at or below half HP.",
                 "battle": {"crit": 20}, "if": {"hp_below": 0.5}},
"Darting Blow": {"desc": "+5 AS when initiating combat.",
                 "battle": {"as": 5}, "if": {"initiating": true}},
"Vantage":      {"desc": "Strikes first when attacked at or below half HP.",
                 "rules": ["vantage"], "if": {"defending": true, "hp_below": 0.5}},
"Luna":         {"desc": "DEX% chance to ignore half the foe's DEF.",
                 "proc": {"on": "attack", "rate": "dex", "effect": "pierce", "value": 0.5}},
"Pavise":       {"desc": "DEX% chance to halve melee damage taken.",
                 "proc": {"on": "defend", "rate": "dex", "effect": "reduce", "value": 0.5},
                 "if": {"range": [1, 1]}},
"Celerity":     {"desc": "+1 MOV.", "stats": {"mov": 1}},
"Renewal":      {"desc": "Recovers 10% HP at the start of each turn.", "turn_start": {"heal": 0.1}},
"Dance":        {"desc": "Refresh an adjacent ally that has acted.", "command": "dance"},
"Galeforce":    {"desc": "Can act again after defeating a foe on its own phase (once per turn).",
                 "handler": "galeforce"},
```

## Where it plugs into the code

- **`scripts/skills.gd`** (`Skills`): the data (from `data/skills.cfg`), plus `Skills.of(u)` (every source,
  deduplicated, in a stable order) and helpers to sum `stats`/`battle` effects whose
  conditions hold.
- **Unit**: `learned` (saved), `skills()` (cached, invalidated when the class, level,
  items or equipped weapon change). `combat_str()` and friends add `stats` effects.
- **Combat**: the formulas get a single per-matchup entry point (attacker, defender,
  map, who initiated) that applies `battle` effects and auras, so the forecast, the
  AI and the real strikes share the numbers. `strike_order` reads `rules`. Each
  strike rolls the striker's and the target's procs.
- **BattleActions**: `after_combat` effects after `_finish_exchange`; commands
  replace `has_ability("dance")`-style checks.
- **BattlePhases**: `turn_start` effects at the start of each side's phase (next to
  healing tiles).
- **BattleInput**: the unit menu lists command skills.
- **UI**: the status screen's Skills page lists skills with their source; detail
  mode shows the description. Proc popups in battle. The info panel's "Skill:" line
  lists command skills.
- **Level-ups**: reaching a level in a class's or roster's `learn` table teaches the
  skill, with a popup after the level-up window.

## Migration

Existing special cases become skills, so there's one system instead of three:

- Class abilities "dance" and "inspire" → command skills Dance and Inspire on the
  Performer and Flagbearer classes. "ship" stays a class property (it's about what
  the class is, not something it does).
- Race traits → race skills: Human EXP bonus (Adaptable), Troll HP regen
  (Regeneration), Fairy MP regen, poison immunity. Race "move", "tags", "banned",
  "carrier" etc. stay race properties.

## Build order

Steps 1-3 are done. Step 4 (content) is in progress: the class skills agreed so far
are in the README's Classes table. Rules for class skills: base classes get few,
low-impact skills that reinforce the class identity (learned at Lv 10 as small
rewards for sticking with the class); innate skills are the class's identity and a
promoted class lists its own full set; class skills end up on enemies, so they must
not change damage or attack speed depending on who attacks, nor add damage procs
(Coup de Grâce on Assassin is the accepted exception). Still open: the cavalry line's Lv 10 and promoted skills, personal skills and
loot. Limits for now: procs only on weapon strikes; Canto only for
player units (the AI doesn't plan around it); auras only carry `battle` modifiers.
Auras and adjacency conditions see the map's units through `Skills.field`, set by
the battle scene.

1. Core: `Skills` data and sources (personal, class, race, weapon, item, learned),
   `stats` effects, scrolls, level-learned skills, status screen page, save/load.
   Migrate Dance/Inspire and the racial traits.
2. Combat: `battle` effects with conditions, `rules` (strike order), `proc` effects
   with popups.
3. Around combat: `after_combat`, `turn_start`, `map` (Pass, Pathfinder, Canto),
   `aura`, `exp`.
4. Content: a starter set of FE skills across classes, races, a few skill weapons,
   rings and scrolls, used on the test maps and in the campaign.

## Earmarked

Ideas kept for later, not in the data yet:
- **Hex:** +15 Hit with status spells (Sleep, Silence, Poison...). Now planned as the
  Occultist's innate skill, with Blood Magic moving to its Lv 10 (see the lineup in
  classes.md).

## Decided

- **Learned skills are capped at 5** (`Skills.LEARNED_CAP`). Learning a sixth (level-up
  or scroll) asks which to forget, or not to learn the new one; a scroll that isn't
  learned isn't used up. Enemies that are full just don't learn.
- **Promotion drops the old class's skills** (they come from the class). Skills the
  unit *learned* from its old class's level table are learned skills, so they stay.
- **Some skills exclude others** (`excludes`: Inseparable excludes Loyal). Both ways,
  nothing grants one to a unit or mount that has the other: a scroll's Use is greyed,
  learning skips it, and any random grant should leave it out of its pool. A unit that
  ends up with both anyway has the excluded one switched off (gone from `Skills.of`
  and the status screen).
- **Skills are visible on both sides' status screens**, except skills marked
  `"hidden": true`, which never show anywhere (player or enemy), proc popups included.
- Units that start above level 1 already know what their learn tables teach up to
  that level (keeping the last 5). A roster's `"learned"` lists skills it starts
  with already learned, on top of those.
