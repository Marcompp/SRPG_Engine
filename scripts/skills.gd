class_name Skills
extends RefCounted
## Skills: everything a unit has beyond its stats, from any source. Design and the
## planned effect kinds: docs/skills.md.
##
## Sources (see `sources`): personal (roster "skills"), class (Classes "skills": a
## mounted unit has only its mounted class's, not its foot class's), its mount's,
## race (Races "skills"), learned (Unit.learned: level-up tables and scrolls, at most
## LEARNED_CAP), temporary (Unit.temporary_skills: for one chapter), the equipped
## weapon's "skills" and held non-weapon items' "skills".
##
## Every skill has a "description" and any of these effects:
## stats:      flat bonuses: {"str": 2, "mov": 1} (keys of Experience.STATS, plus "mov";
##             "hp"/"mp" raise max HP/MP). Of its "if" conditions, those on the unit
##             alone apply (UNIT_CONDITIONS: Flee's "hp_below").
## weight_relief: its weapons count as this much lighter (see Combat.attack_speed).
## hp_per_mp:  when short on MP for a spell, pays the rest in HP at this rate, never its
##             last HP (see Spells.cost_split).
## triangle:   multiplies the weapon triangle in its fights, for both sides (see
##             Combat.triangle). Several such skills don't stack: the highest counts.
## crit_factor: multiplies its final Crit chance (Killing Machine: 2; the highest counts).
##             Of its "if" conditions, those on the unit alone apply (Frenzy's
##             "has_status").
## crit_per_missing_mp: +Crit per MP it's missing (Spellburn), on every attack.
## precision:  +Crit per point its hit chance goes over 100, before the cap.
## crit_per_foe_hp: +Crit per HP the target has left, rounded down (Cleave: 0.5; the
##             highest counts).
## effective:  tags its weapons and spells are effective against: ["undead"].
## status_spell_hit: +Hit with spells that inflict a status (Hex; its "if" conditions
##             apply).
## spell_cost: multiplies its spells' MP costs, rounded up (the lowest counts; see
##             Spells.cost).
## heal_factor: multiplies the HP its healing spells restore (Healer: 2; the highest
##             counts; see Spells.heal_amount).
## inspire_range: how far its Inspire reaches (1: adjacent; the highest counts).
## miss_crit:  in a fight, each strike it misses gives its next one this much Crit
##             (stacking until a strike lands; Fury).
## auto_weapon: when attacked, it first equips the weapon that does best in the weapon
##             triangle against the attacker, if it can strike back with it (Master at
##             Arms; see Combat.triangle_weapon).
## bonus_action: "dance" or "magic": once per turn, after Dancing or casting, it can do
##             that again (Encore, Double Cast); "flourish": after casting it can attack,
##             after attacking it can cast (Flourish); "leverage": after a movement
##             command (BattleActions.COMMAND_TAGS) it can still attack (Leverage),
##             not limited to once per turn, since only an attack follows. Player
##             units only for now.
## rally_status: its Inspire also cures its targets' statuses (all but lingering ones
##             and buffs) and gives them this status (Hold the Line: "Unbroken").
## command:    adds a unit menu command: "dance", "inspire", "steal", "drag_back",
##             "berserk" (gives itself Berserk and ends its turn: Rampage; player units),
##             "vault" (jumps over an adjacent unit of any side, ending its turn:
##             the Phantom; player units), "jump" (leaps two tiles in a straight line,
##             over anything, ending its turn; player units).
## turn_start: at the start of its side's phase: {"heal": fraction of max HP, "mp": MP,
##             "mp_fraction": fraction of max MP, "heal_allies": fraction of max HP for
##             adjacent allies, "heal_stat": a stat, HP equal to it (Skysong: "int"),
##             "mp_per_missing_hp": MP per HP it's missing, rounded down (Bloodwell: 0.2)}.
## rest:       when it Waits without having acted (moving and trading are fine): {"heal":
##             fraction of max HP, "mp_fraction": fraction of max MP, "forage": {"terrain":
##             [keys], "items": {item: weight}}, "status": a status it gets} (Hale and
##             Hearty, Meditation, Forage, Forced March). A forage finds one item, at
##             random by weight, on a tile of that terrain; the tile is then spent for
##             the rest of the map (see BattleActions.rest).
## terrain_ratios: {terrain key: ratio}: multiplies its move type's cost there (see
##             BattleMap.unit_cost). Below 1 it's cheaper, never under 1 MOV (Swimming,
##             Climbing, Forester); above 1, dearer. Different skills' ratios multiply;
##             the same skill from two sources (class and mount) counts once. Of its
##             "if" conditions only "mounted" applies (Trail Crosser).
## range:      max range bonus by weapon type, or "spell" for every spell: {"bow": 1}.
## ranged_bonus: max range bonus on its own phase for any weapon or spell that already
##             reaches 2 or more (Longshot). Counters on the foe's phase don't get it;
##             the danger zone and hovered ranges do (see as_own_phase).
## range_factor: multiplies spells' max range, after every bonus: {"spell": 2} (Remote
##             Casting; the highest counts). Only "spell" for now.
## abilities:  racial attacks it can use (Spells entries with "ability"): each gets
##             its own unit menu entry.
## natural_weapons: natural weapons it has (Weapons type "natural"), offered next to
##             what it carries. Only from its own skills, not ones from equipment. Its
##             "if" conditions on the unit alone count (a form's only while in it).
## exp:        multiplier on EXP earned.
## immune:     statuses it can't be given (see Statuses): ["Poison"], or ["all"].
## battle:     combat modifiers while fighting: {"atk", "def", "res" (magic defense),
##             "hit", "avo", "crit", "crit_avo", "as"} (see BATTLE_KEYS). Shown in the
##             forecast.
## rules:      change how a fight goes (see RULES): "vantage" (strike first when
##             attacked), "desperation" (follow-up right after the first strike),
##             "quick_riposte" (always double when attacked, if able to counter),
##             "wary_fighter" (nobody doubles in its fights), "no_counter" (foes can't
##             counter its attacks), "counter_any" (counters at any range when armed).
## proc:       rolls on each strike: {"on": "attack"/"defend"/"crit" (an attack proc
##             that only rolls on a crit)/"spell" (a "reduce" defense proc that rolls on
##             each spell hit it takes: Arcane Aegis; weapon strikes don't roll it)
##             that only rolls on a crit), "rate", "effect",
##             "value"}. Rate: a number, or a stat of the owner ("dex", "lck", "lv",
##             also "dex/2" or "lck*2"). Effects (see PROC_EFFECTS): "pierce" (ignore
##             `value` of the foe's DEF), "drain" (heal `value` of damage dealt),
##             "damage_bonus" (+value damage), "lethal" (kill), "reduce" (cut damage
##             taken by `value`), "survive" (a lethal hit leaves 1 HP), "other_stat"
##             (+`value` of the stat it isn't attacking with: INT on a weapon strike,
##             STR on a spell; Duality, which also rolls on spells), "lower_defense"
##             (the strike hits the lower of the foe's DEF and magic defense:
##             Runeblow), "stat_damage"
##             (+`value` of the stat named by "stat": Tail Slam). At most one
##             attack and one defense proc per strike: the first that rolls, in
##             skill order. Weapon strikes only. Not in the forecast; the AI ignores them.
## after_combat: once a fight it took part in is over, if it's still standing:
##             {"effect", "value"}: "heal" (`value` of max HP), "refresh" (act again,
##             once per turn), "damage_foe" (the foe loses `value` of its max HP, never
##             below 1), "damage_near_foe" (so do the foe's allies within 2 of it),
##             "inflict" (the foe, if still standing, gets the status named by `value`),
##             "gain_status" (it gets the status named by `value` itself: Flow).
## map:        movement rules: "pass" (move through enemies), "pathfinder" (every
##             passable tile costs 1 MOV), "canto" (move again with the MOV left after
##             acting; player units), "gallop" (its Canto has its full MOV: Gallop).
## canto_after: Canto, but only after these actions: "dance" (Footwork), "steal",
##             "open" (a chest), "loot" (a village), "door" (opening one; Getaway has
##             the last four).
## untargetable: true: nothing can pick it: attacks, spells (area blasts pass it by), the
##             AI, and every command but Talk (Battle.targets).
## unselectable: true: the player can't select or inspect it, and it's left out of the
##             unit list, the side counts, the danger zone and rout goals
##             (Battle.shown_units).
## as_terrain: true: it counts as breakable terrain: its cell is breakable (Break,
##             spells, area blasts and the AI's breaking, by tile rules: always hits, no
##             counter, crit or EXP), with its HP, name and tags; nothing can target it
##             as a unit, and nobody moves through it. Broken, it dies.
## overlooked: true: the AI attacks it, and heads for it, only when it has nobody else
##             to go for (Forgettable).
## aura:       {"radius", "affects": "allies"/"enemies"/"all", "battle": {...},
##             "restrict": [...]}: for other units within `radius` tiles (not the
##             owner): battle modifiers, and restrictions as statuses have them
##             (Statuses.RESTRICTIONS: the Magic Seal's "magic" silences everyone near).
## aura_immune: auras (skill names) that don't affect it: ["Magic Seal"].
## weapon_immunity: true: weapon strikes deal it no damage (spells do).
## crit_immune: true: nothing crits it (the Gorget's Crit Ward).
## crit_taken: crits against it multiply damage by this instead of Combat.CRIT_MULTIPLIER
##             (Deflection: 2; the lowest counts). Weapon strikes and spells alike.
## no_effective: true: effective weapons and spells aren't effective on it (Barding: the Warding Charm, Cataphracts).
## buy_discount: percent off what it pays in a shop on the map (Bargain; the highest
##             counts). Not the prep screen's Shop, and not what it sells for.
## convoy_reach: it can use the convoy on the map (the Convoy command), and so can
##             allied army units within this many tiles of it (Inventory: 1). The
##             highest counts; a campaign's only, and not for guests.
## def_per_mp: {"per": n, "max": m}: +1 DEF for every n of its current MP, at most m
##             (Mana Plate; see stat_bonus).
## res_per_def: +1 magic defense for every this many of its DEF (Arcane Hide; see
##             Combat.magic_defense).
## imbue:      {element: status}: casting a spell of that element gives it that status
##             (Imbue: "Fire Blade"..., each a weapon_element until its next turn); a
##             new one replaces the last. See BattleActions.imbue.
## auto_reach: true: when attacked by a foe its weapon can't counter, it first takes
##             up one that can (Quick Draw; Master at Arms' "auto_weapon" also
##             weighs the triangle). See Combat.triangle_weapon.
## canto_tiles: with "canto_after", how far that move may go: at most this many tiles
##             from where it acted (Skirmish: 1).
## hexcraft:   {"base", "factor"}: each foe its spells hit gets a random status
##             (Statuses.random_pick, by their "weight") with a factor * (base -
##             foe's LCK) % chance, unless the spell inflicted its own (Hexcraft).
## shove_distance: how many tiles its Shove pushes (Ram: 2), stopping before the first
##             one the target can't take (BattleActions.shove_path).
## braced:     true: foes can't Shove it; its own side still can (Braced, on heavy
##             armour). See BattleActions.can_shove.
## terrain_bonus_factor: its own tile's DEF and Avo bonuses times this (Attunement:
##             1.5, rounded down); penalties are unchanged (BattleMap.unit_terrain_avoid).
## per_gold:   battle modifiers that grow with the army's gold: {"per": 1000, "max": 5,
##             "battle": {"atk": 1}} gives +1 Atk per 1000 gold, at most 5 times (Golden
##             Lance). Its "if" conditions apply as for "battle". Player units only:
##             it's the player's gold (Golden Arm; a Golden Lance in enemy hands).
## per_tile_moved: battle modifiers for each tile it has moved this phase
##             (Unit.tiles_moved): {"battle": {"hit": 3}} (Charge, Full Tilt). Its "if"
##             conditions apply as for "battle". The AI doesn't plan around it.
## foe_battle: battle modifiers for the foes fighting it (Dread: {"hit": -10}); its "if"
##             conditions are checked for the owner. Oblivious foes ignore it.
## per_foe:    battle modifiers for each foe (a unit of a side hostile to it) within
##             `radius` tiles: {"radius": 3, "battle": {"atk": 1, "def": 1}} (Battle
##             Turner). Its "if" conditions apply as for "battle".
## damage_mp:  recovers this much MP per HP it loses, whatever hurt it (Second Wind: 1.0).
## oblivious:  true: foes' skills and auras give them no combat bonuses against it
##             (penalties still count), and hostile auras don't change its own numbers.
##             Restrictions (the Magic Seal) still apply (Oblivious).
## sturdy:     while its HP is above this fraction of max HP, no single strike (weapon
##             or spell) can bring it below 1 HP (Unbreakable: 0.5).
## growths:    growth rate bonuses on level-up: {"all": 10, "str": 5}.
## no_carry_penalty: true: carrying a unit doesn't halve its DEX and AGI (Escort).
## ignore_terrain: true: its weapon strikes and spells ignore the target's terrain DEF
##             and Avo (From Above).
## pierce:     fraction of the foe's DEF its weapon strikes always ignore (Rend: 0.25);
##             a Luna-style proc that ignores more wins.
## strike_reduction: damage taken from each weapon strike goes down by this much, never
##             below 0 (Ironscale: 2). Of its "if" conditions, those on the unit alone
##             apply (Rampage: while Berserk).
## proc_factor: multiplies its proc skills' activation chances, every kind (Way of the
##             Sword: 1.5; the highest counts).
## mana_burn:  each hit it lands (weapon or spell) takes MP from the target, this
##             fraction of the damage dealt, and gives it that MP (Mana Burn: 0.5).
## weapon_element: an element its weapon strikes count as, for weaknesses and
##             resistances (Sacred Blade: "light").
## twin_strikes: true: when it initiates and doesn't double, each of its strikes hits
##             twice, as with a brave weapon (Raking Talons).
## lower_defense: true: its weapon strikes hit the lower of the foe's DEF and magic
##             defense (Holy Strike; see Combat.damage).
## effective_tiles: true: its weapons are effective against breakable tiles (Battering;
##             see BattleActions.tile_damage).
## shared_heal: healing an ally with a spell heals itself by this fraction of what the
##             ally got (Shared Blessing: 1.0).
## weapon_mp:  MP recovered per HP its weapon strikes take off foes in a fight (Syphon:
##             0.5), rounded down, once the fight is over.
## if:         conditions for battle, rules, proc and after_combat effects (all must
##             hold; see CONDITIONS): "initiating"/"defending": true, "phase":
##             "player"/"enemy", "hp_below"/"hp_above": fraction of max HP
##             (inclusive), "foe_hp_below": the foe's, likewise (Pragmatist), "foe_promoted": true
##             (the foe's class is a promoted one: Underdog), "range": [min, max], "weapon_type"/"foe_weapon_type"/
##             "foe_tag"/"terrain": a value or a list of them, "foe_terrain_bonus": true
##             (the foe gets DEF or Avo from its tile), "adjacent_ally"/
##             "no_adjacent_ally": true, "adjacent_gender": a gender (an ally of it
##             next to the unit: Lady's Man), "killed": true (after_combat: the foe
##             died), "mounted": true/false, "carrying": true/false (carrying a
##             unit: Reckless Devotion), "turn": a turn number or [first, last] (Eager),
##             "casting": true (it attacks with a spell: Heavenly Casting),
##             "foe_slower": true (the foe has less AGI: Skydance),
##             "foe_mounted": true (the foe rides a mount: Brace), "foe_cant_counter":
##             true (it attacks, and the foe can't strike back: Cutthroat),
##             "foe_casting": true (the foe attacks it
##             with a spell, counter included: Spellbreaker), "first_defense": true (it's
##             defending, and nobody has attacked it yet this phase: Precognition),
##             "has_status": true (it has a status that isn't a buff: Frenzy) or a
##             status name or list of them (it has one: Rampage's "Berserk").
## rides:      {mount family: class}: it can ride that family whatever its class, as
##             that class (Pegasus Lover). The mount's other rules (gender, race)
##             still apply; a roster's "mounts" override wins (Unit.mount_options).
## hidden:     never shown to the player (status screen, info panel, proc popups),
##             on either side.
## excludes:   skills it can't be had with: ["Loyal"] (Inseparable). Both ways, nothing
##             grants one to a unit (or mount) that has the other (see excluded); a unit
##             that ends up with both anyway has the excluded one switched off (of()
##             and sources() leave it out).
## no_move:    true: its MOV is 0 whatever else it has, shown as "--" (Stationed,
##             Anchored).
## Body keys (racial movement and build: Winged, Equine, Stone Body...) only count
## from a unit's own skills, not equipment or statuses (see innate), and apply when
## its class is set:
## move:       a movement type it proposes. The class (or mount), and these, each
##             propose one; the highest in Races.MOVE_PRIORITY wins.
## tags:       effectiveness tags it adds (see Unit.tags): ["flying"].
## foot_mov:   extra MOV in a foot class (scouts included); negative for less (Stone Body).
## handling:   "carrier" (can Rescue and Shove in any class; can't be Rescued or
##             Shoved) or "immovable" (can't be repositioned: Shoved, Rescued, warped;
##             see Unit.can_be_repositioned).

const LEARNED_CAP := 5
const BATTLE_KEYS: Array[String] = ["atk", "def", "res", "hit", "avo", "crit", "crit_avo", "as"]
const RULES: Array[String] = ["vantage", "desperation", "quick_riposte", "wary_fighter", "no_counter",
	"counter_any"]
const PROC_EFFECTS: Array[String] = ["pierce", "drain", "damage_bonus", "lethal", "reduce", "survive", "other_stat",
	"stat_damage", "lower_defense"]
const CONDITIONS: Array[String] = ["initiating", "defending", "phase", "hp_below", "hp_above", "range",
	"weapon_type", "foe_weapon_type", "foe_tag", "terrain", "foe_terrain_bonus", "adjacent_ally", "no_adjacent_ally",
	"adjacent_gender", "killed", "mounted", "foe_casting", "first_defense", "foe_hp_below", "carrying", "turn",
	"foe_promoted", "foe_mounted", "foe_cant_counter", "casting", "foe_slower", "transformed", "has_status"]
## Conditions on the unit alone, with no fight: the ones "stats" heed.
const UNIT_CONDITIONS: Array[String] = ["hp_below", "hp_above", "mounted", "carrying", "turn", "transformed",
	"has_status"]
const EFFECT_KEYS: Array[String] = ["description", "stats", "command", "turn_start", "exp", "immune", "battle",
	"rules", "proc", "after_combat", "map", "aura", "growths", "terrain_ratios", "range", "range_factor", "weight_relief", "triangle", "hp_per_mp", "crit_factor", "crit_per_missing_mp", "precision", "crit_per_foe_hp", "effective",
	"status_spell_hit", "spell_cost", "heal_factor", "inspire_range", "rally_status", "miss_crit", "auto_weapon", "bonus_action",
	"abilities", "natural_weapons", "if", "rides", "aura_immune", "weapon_immunity", "crit_immune", "crit_taken", "no_effective",
	"hidden", "excludes", "no_move", "move", "tags", "foot_mov", "handling", "canto_after", "overlooked", "untargetable", "unselectable", "as_terrain", "per_gold", "damage_mp", "sturdy", "oblivious", "per_foe",
	"rest", "per_tile_moved", "foe_battle", "no_carry_penalty", "lower_defense", "effective_tiles", "shared_heal",
	"weapon_mp", "ranged_bonus", "ignore_terrain", "pierce", "strike_reduction", "mana_burn", "weapon_element",
	"twin_strikes", "buy_discount", "convoy_reach", "shove_distance", "braced", "terrain_bonus_factor", "def_per_mp", "res_per_def",
	"imbue", "auto_reach", "canto_tiles", "hexcraft", "proc_factor"]
const AFTER_EFFECTS: Array[String] = ["heal", "refresh", "damage_foe", "damage_near_foe", "inflict", "gain_status"]
const MAP_RULES: Array[String] = ["pass", "pathfinder", "canto", "gallop"]
## Actions "canto_after" can name.
const CANTO_ACTIONS: Array[String] = ["dance", "steal", "open", "loot", "door", "ranged_attack"]
## Weapon types and "spell", for "range".
const RANGE_KINDS: Array[String] = ["sword", "spear", "axe", "bow", "staff", "spell"]

## The units on the map, for auras and adjacency conditions (set by Battle; unset,
## e.g. in unit-only checks, they're ignored).
static var field: Callable
## The army's gold, for "per_gold" (set by Battle; unset, the campaign's).
static var funds: Callable
## The battle's turn, for the "turn" condition (set by Battle; unset, 0: never met).
static var battle_turn: Callable
## The side whose phase it is, for "ranged_bonus" (set by Battle; unset: nobody's).
static var phase_side: Callable
## While set (a side), the phase counts as that side's (see as_own_phase).
static var _assumed_side: Variant = null

static var DATA := GameData.entries("skills")
## Old skill name -> new (data/renames.cfg [skills]), for saves made before a rename.
static var RENAMED := GameData.section("renames", "skills")
## {restriction: [skills whose aura has it]} (see aura_restricts).
static var RESTRICTING := _restricting()
## The largest radius of an aura with "battle" modifiers, so battle_mods only looks at
## units that close (a wide aura that only restricts, the Magic Seal, doesn't count).
static var BATTLE_AURA_RADIUS := _battle_aura_radius()
## {skill: [skills whose "excludes" names it]}: what switches it off.
static var EXCLUDED_BY := _excluded_by()


## A skill's data; an active status counts as a skill too (see Statuses.skill_data).
static func get_data(skill: String) -> Dictionary:
	if not DATA.has(skill) and Statuses.DATA.has(skill):
		return Statuses.skill_data(skill)
	assert(DATA.has(skill), "unknown skill: " + skill)
	return DATA[skill]


## get_data, with a stacking status's effects counted once per stack `u` has.
static func data_for(u: Unit, skill: String) -> Dictionary:
	if u.status_stacks.has(skill):
		return Statuses.skill_data(skill, u.status_stacks[skill])
	return get_data(skill)


static func is_hidden(skill: String) -> bool:
	return get_data(skill).get("hidden", false)


## Every skill `u` has, in a stable order, each once (its first source wins):
## [[skill, source]], where source is "Personal", "Class", "Race", "Learned", "Temporary" or the
## name of the weapon or item that grants it. Active statuses come last (their
## effects work like skills), with their turns left as the source ("2 turns").
static func sources(u: Unit) -> Array:
	return _sources(u, true)


## The unit's own skills, with their sources: personal, class, mount, race, learned
## and temporary, but not its equipment's or statuses. Body skills (move, tags, foot_mov,
## handling) only count from these: they're applied with the class (Unit.set_class).
static func innate_sources(u: Unit) -> Array:
	return _sources(u, false)


static func innate(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for pair in innate_sources(u):
		result.append(pair[0])
	return result


static func _sources(u: Unit, equipment: bool) -> Array:
	var result := []
	var lists := _source_lists(u, equipment)
	var all := []
	for pair in lists:
		all.append_array(pair[0])
	# Switched off by another skill (excludes): as good as absent.
	var seen := {}
	for skill in _switched_off(all):
		seen[skill] = true
	for pair in lists:
		for skill: String in pair[0]:
			if not seen.has(skill):
				seen[skill] = true
				# A status's source is its turns left ("2 turns"), worked out here.
				var source: String = pair[1]
				if source == "":
					source = Statuses.duration_text(u.statuses[skill], skill)
					if u.status_stacks.get(skill, 1) > 1:
						source += " x%d" % u.status_stacks[skill]
				result.append([skill, source])
	return result


## Where `u`'s skills come from, in order: [[skills, source]] ("" for a status, see
## _sources). of() and _sources() both read it, so they agree.
static func _source_lists(u: Unit, equipment: bool) -> Array:
	var lists := [[u.personal_skills, "Personal"]]  # i18n
	if Classes.DATA.has(u.unit_class):  # unset while a unit is being built
		lists.append([Classes.get_data(u.unit_class).get("skills", []), "Class"])  # i18n
	if not u.mount.is_empty():
		lists.append([u.mount.get("skills", []), u.mount.name])
		lists.append([Mounts.species_data(u.mount.species).get("skills", []), u.mount.species])
	lists.append([Races.get_data(u.race).get("skills", []), "Race"])  # i18n
	lists.append([u.learned, "Learned"])  # i18n
	lists.append([u.temporary_skills, "Temporary"])  # i18n
	if not equipment:
		return lists
	if not u.weapon.is_empty():
		lists.append([u.weapon.get("skills", []), u.weapon.name])
	for item in u.items:
		if not Items.is_weapon(item):
			lists.append([item.get("skills", []), item.name])
	for status: String in u.statuses:
		lists.append([[status], ""])
	return lists


## {mount family: class} from its skills' "rides" (Pegasus Lover).
static func rides(u: Unit) -> Dictionary:
	var result := {}
	for skill in of(u):
		result.merge(get_data(skill).get("rides", {}))
	return result


## Every skill `u` has, in sources() order (without working out the sources: it's
## called a lot). Inside cached() it's worked out once per unit and weapon.
static func of(u: Unit) -> Array[String]:
	# Remembered on the unit while its sources and weapon stay the same (see _memo), by
	# the weapon's skills, not its name: two Cheap Axes can differ (kill traits). The map
	# reads stats (and so skills) of every unit every frame. Inside cached() the memo is
	# checked once per unit, so this is just the lookup.
	var memo := _memo(u)
	var weapon_skills: Array = u.weapon.get("skills", [])
	var by_weapon: Dictionary = memo.by_weapon
	if by_weapon.has(weapon_skills):
		return by_weapon[weapon_skills]
	var result: Array[String] = []
	for pair in _source_lists(u, true):
		for skill: String in pair[0]:
			if not result.has(skill):
				result.append(skill)
	for skill in _switched_off(result):
		result.erase(skill)
	result.make_read_only()  # shared by every caller until the unit changes
	by_weapon[weapon_skills.duplicate()] = result
	return result


## What of() and natural_weapons() remember about `u`, worked out again whenever
## anything they read changes: {"key": that snapshot, "natural": its own skills that grant
## natural weapons, in order, "by_weapon": {weapon skills: of()}}. The snapshot is compared
## by value, so lists changed in place (learned.append(), an item used up) count too, and
## so does data edited under it (a class's skills). Nothing needs to clear it.
static func _memo(u: Unit) -> Dictionary:
	# Inside cached() nothing it reads changes (equipping only reorders items, and the
	# weapon is looked up apart), so one check per unit does: checking costs more than
	# the lookups it guards, and planning asks about every unit many times.
	if _cache_depth > 0 and _memo_checked.has(u):
		return u._skills_memo
	if _cache_depth > 0:
		_memo_checked[u] = true
	var key := _memo_key(u)
	if u._skills_memo.get("key") == key:
		return u._skills_memo
	var natural := []
	for pair in _source_lists(u, false):
		for skill: String in pair[0]:
			if get_data(skill).has("natural_weapons"):
				natural.append(skill)
	u._skills_memo = {"key": key.duplicate(true), "natural": natural, "by_weapon": {}}
	return u._skills_memo


## Everything _source_lists reads but the equipped weapon (the caller adds that).
static func _memo_key(u: Unit) -> Array:
	var class_skills: Array = Classes.DATA.get(u.unit_class, {}).get("skills", [])
	var species_skills: Array = [] if u.mount.is_empty() else Mounts.species_data(u.mount.species).get("skills", [])
	return [u.personal_skills, u.unit_class, class_skills, u.mount, species_skills, u.race,
		Races.get_data(u.race).get("skills", []), u.learned, u.temporary_skills, u.items, u.statuses]


## Runs `work` with of() cached: for planning that weighs many fights (the AI) and
## changes nothing but equipped weapons and cells while it does. Nothing that adds or
## removes a skill (a status, an item, a mount) may happen inside.
static func cached(work: Callable) -> Variant:
	_cache_depth += 1
	var result: Variant = work.call()
	_cache_depth -= 1
	if _cache_depth == 0:
		_cache.clear()
		_memo_checked.clear()
	return result


static var _cache_depth := 0
static var _cache := {}
## Units whose _memo was checked in the current cached() (see _memo).
static var _memo_checked := {}


## `skill`, or what it was renamed to if it's no longer a skill (see RENAMED).
static func current_id(skill: String) -> String:
	return GameData.current_id(skill, RENAMED, [DATA])


static func has(u: Unit, skill: String) -> bool:
	return of(u).has(skill)


## The skills shown to the player, with their sources (hidden ones and statuses left
## out: statuses show on the status screen's Stats page).
static func visible_sources(u: Unit) -> Array:
	return sources(u).filter(func(pair: Array) -> bool:
		return not is_hidden(pair[0]) and not Statuses.DATA.has(pair[0]))


## Sum of `stats` bonuses for `key` ("str", "mov"...), from skills whose conditions on
## the unit hold (see UNIT_CONDITIONS).
static func stat_bonus(u: Unit, key: String) -> int:
	var total := 0
	for skill in of(u):
		var bonus: int = data_for(u, skill).get("stats", {}).get(key, 0)
		if bonus != 0 and unit_conditions_met(skill, u):
			total += bonus
		# Mana Plate: DEF from its current MP.
		var plate: Dictionary = data_for(u, skill).get("def_per_mp", {}) if key == "def" else {}
		if not plate.is_empty():
			total += mini(floori(u.mp / float(plate.per)), plate.max)
	return total


## Whether `skill`'s "if" conditions on the unit alone (UNIT_CONDITIONS) hold for `u`.
static func unit_conditions_met(skill: String, u: Unit) -> bool:
	var cond: Dictionary = get_data(skill).get("if", {})
	if cond.has("hp_below") and u.hp > u.max_hp * float(cond.hp_below):
		return false
	if cond.has("hp_above") and u.hp < u.max_hp * float(cond.hp_above):
		return false
	if cond.has("carrying") and (u.carrying != null) != bool(cond.carrying):
		return false
	if cond.has("turn"):
		var turn: int = battle_turn.call() if battle_turn.is_valid() else 0
		var span: Array = cond.turn if cond.turn is Array else [cond.turn, cond.turn]
		if turn < span[0] or turn > span[1]:
			return false
	if cond.has("transformed") and (u.transformed_from != "") != bool(cond.transformed):
		return false
	if cond.has("has_status") and not has_status(u, cond.has_status):
		return false
	return not cond.has("mounted") or u.is_mounted() == bool(cond.mounted)


## The "has_status" condition: `which` is true (any status but a buff), false (none),
## or a status name or list of them (any of those).
static func has_status(u: Unit, which: Variant) -> bool:
	if which is bool:
		var ailing := u.statuses.keys().any(func(s: String) -> bool: return not Statuses.is_buff(s))
		return ailing == which
	var names: Array = which if which is Array else [which]
	return names.any(func(s: String) -> bool: return u.statuses.has(s))


## Unit menu commands its skills grant ("dance", "inspire").
static func commands(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for skill in of(u):
		var command: String = get_data(skill).get("command", "")
		if command != "" and not result.has(command):
			result.append(command)
	return result


static func exp_multiplier(u: Unit) -> float:
	var mult := 1.0
	for skill in of(u):
		mult *= get_data(skill).get("exp", 1.0)
	return mult


## Fraction of max HP recovered at the start of its phase.
static func turn_heal(u: Unit) -> float:
	var total := 0.0
	for skill in of(u):
		total += get_data(skill).get("turn_start", {}).get("heal", 0.0)
	return total


## HP recovered at the start of its phase from "heal_stat" (Skysong: its INT).
static func turn_heal_flat(u: Unit) -> int:
	var total := 0
	for skill in of(u):
		var stat: String = get_data(skill).get("turn_start", {}).get("heal_stat", "")
		if stat != "":
			total += stat_value(u, stat)
	return total


## Elements `u`'s weapon strikes count as (Sacred Blade).
static func weapon_elements(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for skill in of(u):
		var element: String = get_data(skill).get("weapon_element", "")
		if element != "" and not result.has(element):
			result.append(element)
	return result


## Fraction of max HP `u` gives adjacent allies at the start of their phase (Prayer).
static func ally_turn_heal(u: Unit) -> float:
	var total := 0.0
	for skill in of(u):
		total += get_data(skill).get("turn_start", {}).get("heal_allies", 0.0)
	return total


## What `u`'s terrain skills multiply terrain `key`'s cost by (1.0: nothing).
static func terrain_ratio(u: Unit, key: String) -> float:
	var ratio := 1.0
	for skill in of(u):
		var mounted: Variant = get_data(skill).get("if", {}).get("mounted")
		if mounted == null or bool(mounted) == u.is_mounted():
			ratio *= get_data(skill).get("terrain_ratios", {}).get(key, 1.0)
	return ratio


## Max range bonus for weapon type `kind` ("bow"...) or "spell", whose own max range
## is `base_max` (for "ranged_bonus": a ranged attack on its own phase).
static func range_bonus(u: Unit, kind: String, base_max := 0) -> int:
	var total := 0
	var ranged := base_max >= 2 and is_own_phase(u)
	for skill in of(u):
		total += get_data(skill).get("range", {}).get(kind, 0)
		if ranged:
			total += get_data(skill).get("ranged_bonus", 0)
	return total


## Whether it's `u`'s side's phase (or as_own_phase assumes so).
static func is_own_phase(u: Unit) -> bool:
	var side: Variant = _assumed_side
	if side == null:
		side = phase_side.call() if phase_side.is_valid() else null
	return side != null and side == u.team


## Runs `work` as if it were `u`'s phase: its threat and hovered ranges show what it
## reaches when it acts, not when it counters.
static func as_own_phase(u: Unit, work: Callable) -> Variant:
	var before: Variant = _assumed_side
	_assumed_side = u.team
	var result: Variant = work.call()
	_assumed_side = before
	return result


## What `u`'s max range for `kind` ("spell") is multiplied by, after its bonuses
## (Remote Casting; 1 without).
static func range_factor(u: Unit, kind: String) -> int:
	var factor := 1
	for skill in of(u):
		factor = maxi(factor, get_data(skill).get("range_factor", {}).get(kind, 1))
	return factor


## Whether `u` gets Canto after `action` ("dance", "steal", "open", "ranged_attack": an
## attack from 2 or more tiles away; see canto_after).
static func canto_after(u: Unit, action: String) -> bool:
	return of(u).any(func(skill: String) -> bool: return get_data(skill).get("canto_after", []).has(action))


## How far the move canto_after allows after `action` may go, in tiles (0: no limit,
## the MOV it has left): the most generous of the skills that allow it (Skirmish: 1).
static func canto_tiles(u: Unit, action: String) -> int:
	var best := -1
	for skill in of(u):
		var d := get_data(skill)
		if d.get("canto_after", []).has(action):
			var tiles: int = d.get("canto_tiles", 0)
			best = 0 if tiles == 0 or best == 0 else maxi(best, tiles)
	return maxi(best, 0)


static func weight_relief(u: Unit) -> int:
	var total := 0
	for skill in of(u):
		total += get_data(skill).get("weight_relief", 0)
	return total


## The highest `key` among `u`'s skills, or `fallback` if none goes above it.
static func highest(u: Unit, key: String, fallback: int) -> int:
	var best := fallback
	for skill in of(u):
		best = maxi(best, get_data(skill).get(key, fallback))
	return best


## The highest float `key` among `u`'s skills (0.0 without).
static func highest_float(u: Unit, key: String) -> float:
	var best := 0.0
	for skill in of(u):
		best = maxf(best, get_data(skill).get(key, 0.0))
	return best


## The sum of `key` over `u`'s skills.
static func total(u: Unit, key: String) -> int:
	var sum := 0
	for skill in of(u):
		sum += get_data(skill).get(key, 0)
	return sum


## What `u`'s final Crit chance is multiplied by (Killing Machine, Frenzy; 1 without),
## from skills whose conditions on the unit hold.
static func crit_factor(u: Unit) -> int:
	var best := 1
	for skill in of(u):
		var factor: int = get_data(skill).get("crit_factor", 1)
		if factor > best and unit_conditions_met(skill, u):
			best = factor
	return best


## What a crit against `u` multiplies damage by: Combat.CRIT_MULTIPLIER, or the lowest
## "crit_taken" among its skills whose conditions on the unit hold (Deflection).
static func crit_taken(u: Unit) -> int:
	var best := Combat.CRIT_MULTIPLIER
	for skill in of(u):
		var mult: int = get_data(skill).get("crit_taken", Combat.CRIT_MULTIPLIER)
		if mult < best and unit_conditions_met(skill, u):
			best = mult
	return best


## Damage taken off each weapon strike `u` takes (Ironscale, Rampage), from skills
## whose conditions on the unit hold.
static func strike_reduction(u: Unit) -> int:
	var sum := 0
	for skill in of(u):
		var cut: int = get_data(skill).get("strike_reduction", 0)
		if cut != 0 and unit_conditions_met(skill, u):
			sum += cut
	return sum


## How many times the weapon triangle counts in `u`'s fights (1 without a skill).
static func triangle_factor(u: Unit) -> int:
	return highest(u, "triangle", 1)


## HP `u` pays per missing MP when casting (0: it can't; the highest skill counts).
static func hp_per_mp(u: Unit) -> int:
	return highest(u, "hp_per_mp", 0)


## +Hit `u` gets casting a status spell on `target`, from skills whose conditions hold.
static func status_spell_hit(u: Unit, target: Unit, map: BattleMap) -> int:
	var sum := 0
	for skill in of(u):
		if conditions_met(skill, u, target, map, true, false, true):
			sum += get_data(skill).get("status_spell_hit", 0)
	return sum


## Tags `u`'s weapons and spells are effective against, from its skills.
static func effective_tags(u: Unit) -> Array:
	var tags := []
	for skill in of(u):
		tags.append_array(get_data(skill).get("effective", []))
	return tags


## What `u`'s spells cost, as a fraction of their MP (the lowest skill counts).
static func spell_cost_factor(u: Unit) -> float:
	var factor := 1.0
	for skill in of(u):
		factor = minf(factor, get_data(skill).get("spell_cost", 1.0))
	return factor


## What `u`'s healing spells' HP is multiplied by (Healer; 1 without).
static func heal_factor(u: Unit) -> float:
	var factor := 1.0
	for skill in of(u):
		factor = maxf(factor, get_data(skill).get("heal_factor", 1.0))
	return factor


## Racial attacks (Spells names) `u`'s skills grant.
static func abilities(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for skill in of(u):
		for a: String in get_data(skill).get("abilities", []):
			if not result.has(a):
				result.append(a)
	return result


## The natural weapons `u` has, by name. Unit.weapon asks this, so it can't go through
## of(), which asks what's equipped.
static func natural_weapons(u: Unit) -> Array[String]:
	var result: Array[String] = []
	# Only the few skills that grant any (u.weapon asks for every unarmed unit, a lot).
	for skill: String in _memo(u).natural:
		if not unit_conditions_met(skill, u):
			continue
		for w: String in get_data(skill).natural_weapons:
			if not result.has(w):
				result.append(w)
	return result


## Extra MP recovered at the start of its phase: flat "mp" plus "mp_fraction" of max
## MP (rounded up).
## Damage `u` takes from a strike of `dmg`, after its "sturdy" skills (Unbreakable):
## [damage, the skill that held, or ""].
static func sturdy(u: Unit, dmg: int) -> Array:
	if dmg < u.hp or u.hp <= 1:
		return [dmg, ""]
	for skill in of(u):
		var fraction: float = get_data(skill).get("sturdy", -1.0)
		if fraction >= 0.0 and u.hp > u.max_hp * fraction:
			return [u.hp - 1, skill]
	return [dmg, ""]


## The army's gold (see funds).
static func army_gold() -> int:
	return funds.call() if funds.is_valid() else Campaign.gold


## MP `u` recovers for losing `hp` HP (Second Wind; 0 without).
static func damage_mp(u: Unit, hp: int) -> int:
	var ratio := 0.0
	for skill in of(u):
		ratio += get_data(skill).get("damage_mp", 0.0)
	return floori(hp * ratio)


## What Waiting does for `u` (see "rest"): {"heal": fraction of max HP, "mp_fraction":
## fraction of max MP, "forage": [{"terrain", "items"}...], "statuses": [names]},
## summed over its skills.
static func rest(u: Unit) -> Dictionary:
	var result := {"heal": 0.0, "mp_fraction": 0.0, "forage": [], "statuses": []}
	for skill in of(u):
		var r: Dictionary = get_data(skill).get("rest", {})
		result.heal += r.get("heal", 0.0)
		result.mp_fraction += r.get("mp_fraction", 0.0)
		if r.has("forage"):
			result.forage.append(r.forage)
		if r.has("status") and not result.statuses.has(r.status):
			result.statuses.append(r.status)
	return result


static func turn_mp(u: Unit) -> int:
	var total := 0
	var fraction := 0.0
	for skill in of(u):
		total += get_data(skill).get("turn_start", {}).get("mp", 0)
		fraction += get_data(skill).get("turn_start", {}).get("mp_fraction", 0.0)
	var per_missing := 0.0
	for skill in of(u):
		per_missing += get_data(skill).get("turn_start", {}).get("mp_per_missing_hp", 0.0)
	return total + ceili(u.max_mp * fraction) + floori((u.max_hp - u.hp) * per_missing)


# --- Body (applied with the class, from innate skills only) ---------------------------

## Movement types `u`'s own skills propose (see Races.winning_move), in skill order.
static func moves(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for skill in innate(u):
		if get_data(skill).has("move"):
			result.append(get_data(skill).move)
	return result


## Effectiveness tags `u`'s own skills add (Winged: flying).
static func body_tags(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for skill in innate(u):
		if not unit_conditions_met(skill, u):
			continue
		for tag: String in get_data(skill).get("tags", []):
			if not result.has(tag):
				result.append(tag)
	return result


## Extra MOV `u`'s own skills give in a foot class (Equine).
static func foot_mov(u: Unit) -> int:
	var total := 0
	for skill in innate(u):
		total += get_data(skill).get("foot_mov", 0)
	return total


## Whether one of `u`'s own skills has `handling` ("carrier" or "immovable").
static func has_handling(u: Unit, handling: String) -> bool:
	return innate(u).any(func(skill: String) -> bool: return get_data(skill).get("handling", "") == handling)


static func is_immune(u: Unit, status: String) -> bool:
	return of(u).any(func(skill: String) -> bool:
		var immune: Array = get_data(skill).get("immune", [])
		return immune.has(status) or immune.has("all"))


# --- Combat (see Combat) -------------------------------------------------------------

## Whether `skill`'s "if" conditions hold for `u` fighting `foe`. `initiating`: `u`
## started the fight; `spell_fight`: the initiator attacks with a spell. Terrain
## conditions fail without a map.
static func conditions_met(skill: String, u: Unit, foe: Unit, map: BattleMap, initiating: bool,
		killed := false, spell_fight := false) -> bool:
	var cond: Dictionary = get_data(skill).get("if", {})
	for key: String in cond:
		var v: Variant = cond[key]
		var list: Array = v if v is Array else [v]
		match key:
			"initiating":
				if v != initiating:
					return false
			"defending":
				if v == initiating:
					return false
			"phase":
				var phase_team := u.team if initiating else foe.team
				if (phase_team == Unit.Team.PLAYER) != (v == "player"):
					return false
			"hp_below":
				if u.hp > u.max_hp * float(v):
					return false
			"hp_above":
				if u.hp < u.max_hp * float(v):
					return false
			"foe_hp_below":
				if foe.hp > foe.max_hp * float(v):
					return false
			"foe_promoted":
				if Classes.get_data(foe.own_class()).get("promoted", false) != bool(v):
					return false
			"carrying", "turn", "has_status":
				if not unit_conditions_met(skill, u):
					return false
			"range":
				var d := BattleMap.distance(u.cell, foe.cell)
				if d < v[0] or d > v[1]:
					return false
			"weapon_type":
				if not list.has(u.weapon.get("type", "")):
					return false
			"foe_weapon_type":
				if not list.has(foe.weapon.get("type", "")):
					return false
			"foe_tag":
				if not list.any(func(t): return foe.tags.has(t)):
					return false
			"terrain":
				if map == null or not list.has(map.terrain_key(u.cell)):
					return false
			"foe_terrain_bonus":
				var covered: bool = map != null and (map.unit_terrain_def(foe) > 0 or map.unit_terrain_avoid(foe) > 0)
				if covered != bool(v):
					return false
			"adjacent_ally":
				if has_adjacent_ally(u) != bool(v):
					return false
			"no_adjacent_ally":
				if has_adjacent_ally(u) == bool(v):
					return false
			"adjacent_gender":
				if not field_units().any(func(o: Unit) -> bool:
						return o != u and o.team == u.team and o.gender == v and BattleMap.distance(o.cell, u.cell) == 1):
					return false
			"foe_casting":
				if (spell_fight and not initiating) != bool(v):
					return false
			"first_defense":
				if (not initiating and not u.defended_this_phase) != bool(v):
					return false
			"killed":
				if killed != bool(v):
					return false
			"mounted":
				if u.is_mounted() != bool(v):
					return false
			"foe_mounted":
				if foe.is_mounted() != bool(v):
					return false
			"foe_cant_counter":
				if (initiating and not Combat.can_counter(u, foe, map)) != bool(v):
					return false
			"casting":
				if (spell_fight and initiating) != bool(v):
					return false
			"foe_slower":
				if (foe.combat_agi() < u.combat_agi()) != bool(v):
					return false
	return true


## The units on the map (see field). Inside cached() it's worked out once: nobody joins
## or leaves the map in there.
static func field_units() -> Array[Unit]:
	if _cache_depth > 0 and _cache.has(_FIELD_KEY):
		return _cache[_FIELD_KEY]
	var result: Array[Unit] = []
	if field.is_valid():
		result.assign(field.call())
	if _cache_depth > 0:
		_cache[_FIELD_KEY] = result
	return result


## field_units()'s entry in _cache.
const _FIELD_KEY := "field"


## How many units of sides hostile to `u` are within `radius` tiles of it.
static func foes_within(u: Unit, radius: int) -> int:
	return field_units().filter(func(o: Unit) -> bool:
		return o != u and Factions.hostile(u.team, o.team) and BattleMap.distance(o.cell, u.cell) <= radius).size()


static func has_adjacent_ally(u: Unit) -> bool:
	return field_units().any(func(o: Unit) -> bool:
		return o != u and o.team == u.team and BattleMap.distance(o.cell, u.cell) == 1)


static func _battle_aura_radius() -> int:
	var r := 0
	for skill: String in DATA:
		var aura: Dictionary = DATA[skill].get("aura", {})
		if not aura.get("battle", {}).is_empty():
			r = maxi(r, aura.radius)
	return r


## Sum of the `battle` modifiers of `u`'s skills that apply against `foe` (every key
## of BATTLE_KEYS, 0 when none). `spell_fight`: the initiator attacks with a spell.
static func battle_mods(u: Unit, foe: Unit, map: BattleMap, initiating: bool, spell_fight := false) -> Dictionary:
	var mods := {}
	for key in BATTLE_KEYS:
		mods[key] = 0
	for skill in of(u):
		var battle: Dictionary = data_for(u, skill).get("battle", {})
		var per_gold: Dictionary = data_for(u, skill).get("per_gold", {})
		var per_foe: Dictionary = data_for(u, skill).get("per_foe", {})
		var per_tile: Dictionary = data_for(u, skill).get("per_tile_moved", {})
		if (battle.is_empty() and per_gold.is_empty() and per_foe.is_empty() and per_tile.is_empty()) \
				or not conditions_met(skill, u, foe, map, initiating, false, spell_fight):
			continue
		for key in battle:
			mods[key] += battle[key]
		if not per_gold.is_empty() and u.team == Unit.Team.PLAYER:
			var times := mini(floori(army_gold() / float(per_gold.per)), per_gold.max)
			for key in per_gold.battle:
				mods[key] += per_gold.battle[key] * times
		if not per_foe.is_empty():
			var near := foes_within(u, per_foe.radius)
			for key in per_foe.battle:
				mods[key] += per_foe.battle[key] * near
		for key in per_tile.get("battle", {}):
			mods[key] += per_tile.battle[key] * u.tiles_moved
	var oblivious := flag(u, "oblivious")
	# The foe's skills that weigh on whoever fights it (Dread).
	if foe != null and not oblivious:
		for skill in of(foe):
			var weigh: Dictionary = data_for(foe, skill).get("foe_battle", {})
			if not weigh.is_empty() and conditions_met(skill, foe, u, map, not initiating, false, spell_fight):
				for key in weigh:
					mods[key] += weigh[key]
	for o in field_units():
		var d := BattleMap.distance(o.cell, u.cell)
		if o == u or d > BATTLE_AURA_RADIUS or (oblivious and Factions.hostile(o.team, u.team)):
			continue
		for skill in of(o):
			var aura: Dictionary = get_data(skill).get("aura", {})
			if aura.get("battle", {}).is_empty() or d > aura.radius or not _aura_reaches(skill, o, u):
				continue
			for key in aura.get("battle", {}):
				mods[key] += aura.battle[key]
	# Against an oblivious foe (Ted), skills give no bonuses; penalties still count.
	if foe != null and flag(foe, "oblivious"):
		for key in mods:
			mods[key] = mini(mods[key], 0)
	return mods


## Whether `o`'s aura `skill` affects `u` (in range or not): allies, the owner's own
## side; enemies, sides the owner is hostile to; all, everyone but the owner. Not a
## unit with the skill in its "aura_immune".
static func _aura_reaches(skill: String, o: Unit, u: Unit) -> bool:
	if o == u:
		return false
	for own in of(u):
		if data_for(u, own).get("aura_immune", []).has(skill):
			return false
	match get_data(skill).aura.affects:
		"allies":
			return o.team == u.team
		"enemies":
			return Factions.hostile(o.team, u.team)
	return true


## Whether an aura near `u` restricts `what` (see Statuses.restricts).
static func aura_restricts(u: Unit, what: String) -> bool:
	if not RESTRICTING.has(what):
		return false
	for o in _restrict_holders(what) if _cache_depth > 0 else field_units():
		var d := BattleMap.distance(o.cell, u.cell)
		for skill: String in RESTRICTING[what]:
			if d <= DATA[skill].aura.radius and has(o, skill) and _aura_reaches(skill, o, u):
				return true
	return false


## Inside cached(): the field units that could hold an aura restricting `what`, from
## any source or any item they carry (weapons get equipped in there), worked out once.
static func _restrict_holders(what: String) -> Array[Unit]:
	var key := "restrict|" + what
	if _cache.has(key):
		return _cache[key]
	var result: Array[Unit] = []
	for o in field_units():
		var skills: Array = o.statuses.keys()
		for pair in _source_lists(o, false):
			skills.append_array(pair[0])
		for item in o.items:
			skills.append_array(item.get("skills", []))
		for skill: String in RESTRICTING[what]:
			if skills.has(skill):
				result.append(o)
				break
	_cache[key] = result
	return result


static func _restricting() -> Dictionary:
	var result := {}
	for skill: String in DATA:
		for r: String in DATA[skill].get("aura", {}).get("restrict", []):
			result.get_or_add(r, []).append(skill)
	return result


## Whether weapon strikes deal `u` no damage (weapon_immunity).
static func weapon_immune(u: Unit) -> bool:
	return flag(u, "weapon_immunity")


## Whether one of `u`'s skills sets the true/false effect `key`.
static func flag(u: Unit, key: String) -> bool:
	for skill in of(u):
		if data_for(u, skill).get(key, false):
			return true
	return false


## Combat rules (RULES) `u`'s skills give it against `foe`. `spell_fight`: the
## initiator attacks with a spell (Heavenly Casting).
static func rules(u: Unit, foe: Unit, map: BattleMap, initiating: bool, spell_fight := false) -> Array[String]:
	var result: Array[String] = []
	for skill in of(u):
		var list: Array = get_data(skill).get("rules", [])
		if not list.is_empty() and conditions_met(skill, u, foe, map, initiating, false, spell_fight):
			for r: String in list:
				if not result.has(r):
					result.append(r)
	return result


## `u`'s proc skills for `on` ("attack" or "defend") whose conditions hold, in order.
static func procs(u: Unit, foe: Unit, map: BattleMap, initiating: bool, on: String) -> Array[String]:
	var result: Array[String] = []
	for skill in of(u):
		var proc: Dictionary = get_data(skill).get("proc", {})
		if proc.get("on", "") == on and conditions_met(skill, u, foe, map, initiating):
			result.append(skill)
	return result


## Stats proc rates, "stat_damage" and "heal_stat" can name.
const PROC_STATS: Array[String] = ["str", "int", "dex", "agi", "lck", "def", "lv"]


## `u`'s combat value of `stat` (one of PROC_STATS).
static func stat_value(u: Unit, stat: String) -> int:
	match stat:
		"str":
			return u.combat_str()
		"int":
			return u.combat_int()
		"dex":
			return u.combat_dex()
		"agi":
			return u.combat_agi()
		"lck":
			return u.combat_lck()
		"def":
			return u.combat_def()
	return u.level


## A proc's activation chance for `u`, in percent.
static func proc_rate(u: Unit, skill: String) -> int:
	var rate: Variant = get_data(skill).proc.rate
	if not rate is String:
		return int(int(rate) * proc_factor(u))
	var m := RegEx.create_from_string("^(\\w+)(?:([*/])(\\d+))?$").search(rate)
	assert(m != null, "bad proc rate: " + rate)
	assert(PROC_STATS.has(m.get_string(1)), "bad proc rate stat: " + rate)
	var value: float = stat_value(u, m.get_string(1))
	match m.get_string(2):
		"*":
			value *= m.get_string(3).to_int()
		"/":
			value /= m.get_string(3).to_int()
	return int(int(value) * proc_factor(u))


## `u`'s after_combat effects that apply now: [{"skill", "effect", "value"}].
static func after_combat(u: Unit, foe: Unit, map: BattleMap, initiating: bool, killed: bool) -> Array:
	var result := []
	for skill in of(u):
		var after: Dictionary = get_data(skill).get("after_combat", {})
		if not after.is_empty() and conditions_met(skill, u, foe, map, initiating, killed):
			result.append({"skill": skill, "effect": after.effect, "value": after.get("value", 0.0)})
	return result


## Movement rules (MAP_RULES) from `u`'s skills.
static func map_rules(u: Unit) -> Array[String]:
	var result: Array[String] = []
	for skill in of(u):
		for r: String in get_data(skill).get("map", []):
			if not result.has(r):
				result.append(r)
	return result


## Growth rate bonus for `key` ("str"...), including "all".
static func growth_bonus(u: Unit, key: String) -> int:
	var total := 0
	for skill in of(u):
		var g: Dictionary = get_data(skill).get("growths", {})
		total += g.get("all", 0) + g.get(key, 0)
	return total


## What `u`'s proc chances are multiplied by (Way of the Sword; 1.0 without).
static func proc_factor(u: Unit) -> float:
	var best := 1.0
	for skill in of(u):
		best = maxf(best, get_data(skill).get("proc_factor", 1.0))
	return best


static func roll_proc(u: Unit, skill: String) -> bool:
	return randi_range(0, 99) < proc_rate(u, skill)


## Problems in DATA (unknown keys, effects, rules, conditions); empty when it's fine.
static func validate() -> Array[String]:
	var problems: Array[String] = []
	for skill: String in DATA:
		problems.append_array(problems_in(skill, DATA[skill]))
	return problems


## Problems in one skill's data `d` (also used for statuses' effects).
static func problems_in(skill: String, d: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if not d.has("description"):
		problems.append(skill + ": no description")
	for key: String in d:
		if not EFFECT_KEYS.has(key):
			problems.append("%s: unknown key %s" % [skill, key])
	for key: String in d.get("stats", {}):
		if not Experience.STATS.has(key) and key != "mov":
			problems.append("%s: unknown stat %s" % [skill, key])
	for key: String in d.get("battle", {}):
		if not BATTLE_KEYS.has(key):
			problems.append("%s: unknown battle key %s" % [skill, key])
	for r: String in d.get("rules", []):
		if not RULES.has(r):
			problems.append("%s: unknown rule %s" % [skill, r])
	for key: String in d.get("if", {}):
		if not CONDITIONS.has(key):
			problems.append("%s: unknown condition %s" % [skill, key])
	for r: String in d.get("map", []):
		if not MAP_RULES.has(r):
			problems.append("%s: unknown map rule %s" % [skill, r])
	if d.has("after_combat") and not AFTER_EFFECTS.has(d.after_combat.get("effect", "")):
		problems.append("%s: unknown after_combat effect" % skill)
	if d.get("after_combat", {}).get("effect", "") in ["inflict", "gain_status"] \
			and not Statuses.DATA.has(d.after_combat.get("value", "")):
		problems.append("%s: after_combat %s needs a status as its value" % [skill, d.after_combat.effect])
	if d.has("bonus_action") and not d.bonus_action in ["dance", "magic", "flourish", "leverage"]:
		problems.append("%s: unknown bonus action %s" % [skill, d.bonus_action])
	if d.has("rally_status") and not Statuses.DATA.has(d.rally_status):
		problems.append("%s: unknown rally status %s" % [skill, d.rally_status])
	if d.has("aura"):
		for key: String in d.aura.get("battle", {}):
			if not BATTLE_KEYS.has(key):
				problems.append("%s: unknown aura battle key %s" % [skill, key])
		if not d.aura.get("affects", "") in ["allies", "enemies", "all"] or not d.aura.has("radius"):
			problems.append("%s: aura needs radius and affects: allies/enemies/all" % skill)
		for r: String in d.aura.get("restrict", []):
			if not Statuses.RESTRICTIONS.has(r):
				problems.append("%s: unknown aura restriction %s" % [skill, r])
	for other: String in d.get("aura_immune", []):
		if not DATA.get(other, {}).has("aura"):
			problems.append("%s: aura_immune names %s, which has no aura" % [skill, other])
	for key: String in d.get("terrain_ratios", {}):
		if not BattleMap.TERRAIN.has(key):
			problems.append("%s: unknown terrain %s" % [skill, key])
		elif not d.terrain_ratios[key] > 0:
			problems.append("%s: terrain ratio for %s must be above 0" % [skill, key])
	for key: String in d.get("range", {}):
		if not RANGE_KINDS.has(key):
			problems.append("%s: unknown range kind %s" % [skill, key])
	for key: String in d.get("range_factor", {}):
		if key != "spell":
			problems.append("%s: unknown range_factor kind %s" % [skill, key])
		elif not (d.range_factor[key] is int and d.range_factor[key] >= 1):
			problems.append("%s: range_factor for %s must be a whole number, 1 or more" % [skill, key])
	if d.has("sturdy") and not (d.sturdy is float and d.sturdy >= 0.0 and d.sturdy < 1.0):
		problems.append("%s: sturdy must be a fraction of max HP, from 0.0 to under 1.0" % skill)
	if d.get("if", {}).has("turn"):
		var turn: Variant = d["if"].turn
		if not (turn is int or (turn is Array and turn.size() == 2)):
			problems.append("%s: turn must be a number or [first, last]" % skill)
	if d.has("per_foe"):
		var pf: Dictionary = d.per_foe
		if not (pf.get("radius", 0) is int and pf.radius > 0) or pf.get("battle", {}).is_empty():
			problems.append("%s: per_foe needs a radius (a whole number above 0) and battle" % skill)
		for key: String in pf.get("battle", {}):
			if not BATTLE_KEYS.has(key):
				problems.append("%s: unknown per_foe battle key %s" % [skill, key])
	if d.has("per_gold"):
		var g: Dictionary = d.per_gold
		if not (g.get("per", 0) is int and g.per > 0 and g.get("max", 0) is int and g.max > 0) \
				or g.get("battle", {}).is_empty():
			problems.append("%s: per_gold needs per and max (whole numbers above 0) and battle" % skill)
		for key: String in g.get("battle", {}):
			if not BATTLE_KEYS.has(key):
				problems.append("%s: unknown per_gold battle key %s" % [skill, key])
	for action: String in d.get("canto_after", []):
		if not CANTO_ACTIONS.has(action):
			problems.append("%s: unknown canto_after action %s" % [skill, action])
	if d.has("stats"):
		for key: String in d.get("if", {}):
			if not UNIT_CONDITIONS.has(key):
				problems.append("%s: stats only heed conditions on the unit (%s), not %s"
					% [skill, ", ".join(UNIT_CONDITIONS), key])
		var cond: Dictionary = d.get("if", {})
		if d.stats.has("hp") and (cond.has("hp_below") or cond.has("hp_above")):
			problems.append("%s: a max HP bonus can't depend on HP" % skill)
	if d.has("crit_factor") or d.has("strike_reduction"):
		for key: String in d.get("if", {}):
			if not UNIT_CONDITIONS.has(key):
				problems.append("%s: crit_factor and strike_reduction only heed conditions on the unit (%s), not %s"
					% [skill, ", ".join(UNIT_CONDITIONS), key])
	if d.get("if", {}).has("has_status"):
		var which: Variant = d["if"].has_status
		for status: Variant in ([] if which is bool else which if which is Array else [which]):
			if not Statuses.DATA.has(status):
				problems.append("%s: has_status names unknown status %s" % [skill, status])
	if d.get("if", {}).has("adjacent_gender") and not Unit.GENDERS.has(d["if"].adjacent_gender):
		problems.append("%s: unknown gender %s" % [skill, d["if"].adjacent_gender])
	for family: String in d.get("rides", {}):
		if not Mounts.FAMILIES.has(family) or not Classes.DATA.has(d.rides[family]):
			problems.append("%s: rides needs a mount family and a class (%s)" % [skill, family])
	for a: String in d.get("abilities", []):
		if not Spells.DATA.has(a) or not Spells.DATA[a].get("ability", false):
			problems.append("%s: %s isn't an ability in Spells" % [skill, a])
	for w: String in d.get("natural_weapons", []):
		if not Weapons.DATA.has(w) or not Weapons.is_natural(Weapons.DATA[w]):
			problems.append("%s: %s isn't a natural weapon" % [skill, w])
	for key: String in d.get("growths", {}):
		if not Experience.STATS.has(key) and key != "all":
			problems.append("%s: unknown growth %s" % [skill, key])
	for status: String in d.get("immune", []):
		if not Statuses.DATA.has(status) and status != "all":
			problems.append("%s: unknown status %s" % [skill, status])
	if d.has("move") and not BattleMap.MOVE_TYPES.has(d.move):
		problems.append("%s: unknown move type %s" % [skill, d.move])
	if d.has("handling") and not d.handling in ["carrier", "immovable"]:
		problems.append("%s: unknown handling %s" % [skill, d.handling])
	for key: String in d.get("rest", {}):
		if not key in ["heal", "mp_fraction", "forage", "status"]:
			problems.append("%s: unknown rest key %s" % [skill, key])
	if d.get("rest", {}).has("status") and not Statuses.DATA.has(d.rest.status):
		problems.append("%s: rest gives unknown status %s" % [skill, d.rest.status])
	for key: String in d.get("per_tile_moved", {}).get("battle", {}):
		if not BATTLE_KEYS.has(key):
			problems.append("%s: unknown per_tile_moved battle key %s" % [skill, key])
	if d.has("per_tile_moved") and d.per_tile_moved.get("battle", {}).is_empty():
		problems.append("%s: per_tile_moved needs battle" % skill)
	for key: String in d.get("foe_battle", {}):
		if not BATTLE_KEYS.has(key):
			problems.append("%s: unknown foe_battle key %s" % [skill, key])
	for item: String in d.get("rest", {}).get("forage", {}).get("items", {}):
		if not Items.CONSUMABLES.has(item) and not Weapons.DATA.has(item):
			problems.append("%s: forages unknown item %s" % [skill, item])
	for key: String in d.get("turn_start", {}):
		if not key in ["heal", "mp", "mp_fraction", "heal_allies", "heal_stat", "mp_per_missing_hp"]:
			problems.append("%s: unknown turn_start key %s" % [skill, key])
	if d.get("turn_start", {}).has("heal_stat") and not PROC_STATS.has(d.turn_start.heal_stat):
		problems.append("%s: unknown heal_stat %s" % [skill, d.turn_start.heal_stat])
	if d.has("proc"):
		if not PROC_EFFECTS.has(d.proc.get("effect", "")):
			problems.append("%s: unknown proc effect" % skill)
		if not d.proc.get("on", "") in ["attack", "defend", "crit", "spell"]:
			problems.append("%s: proc needs on: attack/defend" % skill)
		if d.proc.get("effect", "") == "stat_damage" and not PROC_STATS.has(d.proc.get("stat", "")):
			problems.append("%s: stat_damage needs a stat" % skill)
	return problems


## Whether `skill` may not be given to `u` (or to a mount: pass its skills as `u`),
## because of one it has: either one's "excludes" names the other. Grants by choice
## grey it out; random ones leave it out of the pool.
static func excluded(u: Variant, skill: String) -> bool:
	var have: Array = u if u is Array else of(u)
	for other: String in have:
		if get_data(other).get("excludes", []).has(skill) or get_data(skill).get("excludes", []).has(other):
			return true
	return false


## Which of `skills` another of them switches off ("excludes").
static func _switched_off(skills: Array) -> Array[String]:
	var result: Array[String] = []
	if EXCLUDED_BY.is_empty():
		return result
	for skill: String in skills:
		for by: String in EXCLUDED_BY.get(skill, []):
			if skills.has(by) and by != skill:
				result.append(skill)
				break
	return result


static func _excluded_by() -> Dictionary:
	var result := {}
	for skill: String in DATA:
		for other: String in DATA[skill].get("excludes", []):
			result.get_or_add(other, []).append(skill)
	return result
