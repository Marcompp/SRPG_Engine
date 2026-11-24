class_name Unit
extends Node2D
## A single unit on the map. Drawn as a colored square with an HP bar.

## The side a unit fights for (see Factions). New sides go at the end: saves store
## the number.
enum Team { PLAYER, ENEMY, ALLY, OTHER, NEUTRAL }

const PLAYER_COLOR := Color("3a6fd8")
const ENEMY_COLOR := Color("d84a3a")
const ACTED_COLOR := Color("6a6a6a")
const HP_COLOR := Color("5ee05e")
const MP_COLOR := Color("5aa0ff")
## Small corner mark showing a non-foot movement type at a glance.
const MOVE_TYPE_BADGES := {
	"horse": Color("8b5a2b"),
	"rogue": Color("1f5f2a"),
	"flying": Color("f0f0ff"),
	"ship": Color("10204a"),
	"mermaid": Color("3ad0c0"),
	"swim": Color("8fd0ff"),
	"climb": Color("b0b0b0"),
	"swim_climb": Color("8a6fd0"),
	"rogue_swim_climb": Color("3f8f6a"),
	"heavy": Color("505860"),
	"drake": Color("b06030"),
	"camel": Color("d8b060"),
	"spirit": Color("c070ff"),
}
## Corner pip on units under an Inspire buff.
const INSPIRED_COLOR := Color("ffb030")
## MP bar color when there isn't enough MP for any of the unit's spells.
const MP_EMPTY_COLOR := Color("8a8a8a")

## Who it is to the code: events, objectives, AI lists and the campaign army find units
## by it. A named unit's is its roster name. A generic's is GENERIC_KEY + its rolled
## name, which no map or event can write, so a generic never answers to a character's
## name; a recruited generic's is its name + "#n" (see BattleEvents.recruit). What the
## player sees is display_name().
var unit_name := ""
## The name a generic rolled (Names), kept as its own once recruited; "" for named
## units, which go by unit_name, and for beasts (a generic's race when it's a species).
var given_name := ""
var team: Team = Team.PLAYER
var is_lord := false
## Class name, a key of Classes.DATA. set_class() copies what the class and race
## decide (move type, tags, mounted, weapon types, abilities) into the fields below.
var unit_class := ""
## The class a unit that transforms is in, while it is.
const FORM_CLASS := "Beast"
## Movement type: one of BattleMap.MOVE_TYPES. Decides terrain costs and
## whether terrain bonuses apply. The class (or mount) and the unit's body skills
## each propose one, and the highest wins (see Races.winning_move).
var move_type := "foot"
## Effectiveness tags: the class's move type plus the mount's, race's and body
## skills' tags. Weapons are
## effective against these, and Combat.TAG_TRAITS gives weaknesses/resistances.
var tags: Array[String] = []
## Race: a key of Races.DATA (roster "race", default "Human"), or a creature's mount
## species (Races.is_species).
var race := "Human"
## Possible values of `gender` ("none": races without gender, like Ents).
const GENDERS: Array[String] = ["male", "female", "none"]
## Shown on the status screen's Bio page; rules can check it (e.g. mounts that only
## accept some riders). Roster "gender"; units without one roll it from their race's
## gender ratio (see Races.roll_gender).
var gender := "male"
## Color names its map sprite, portrait and battle sprite are painted with:
## {Races.COLOR_KEYS: "skin", "hair", "eye_l", "eye_r", "wings" ("" if its race has none)}.
## Roster "colors" sets any of
## them ("eye" sets both eyes); the rest are rolled from its race's pools (see
## Races.roll_colors).
var colors := {}
## Starts a generic's unit_name (see unit_name).
const GENERIC_KEY := "~"
## Generic units get a random name (see Names) that stays hidden: they show their
## title instead (display_name), the real name only in the info cursor on their name
## (name_blurb), and their class's initial on the map. Recruiting one makes it a named
## unit. From a roster, generic is the rule (see roster_generic): roster "generic":
## false makes a character, "generic": true a nameless boss or recruit.
var generic := false
## A generic's title: what its roster calls it ("Bandit", "Lookout"), shown instead
## of its name. "" falls back to its affiliation's title, then its class.
var title := ""
## What it belongs to (Affiliations): roster "affiliation", or the level's for its side.
var affiliation := ""
## Roster "about": a curated line for the info cursor on its name (name_blurb); its
## affiliation's description stands in when there's none.
var about := ""
## Its portrait (see Portraits.for_unit): roster "portrait" names a preset
## (data/portrait_presets.cfg) or gives a recipe; otherwise it's rolled for its gender
## and colors (a named unit's from its name, so it looks the same in every map), if
## its race has portrait parts. {} for none: the placeholder shows. A generic's shows
## generic eyes; the rolled eyes stay for when it's recruited.
var portrait := {}
## The sprite whose map head it wears, in every class (see MapSprites.worn_head): set
## once when it's made (MapSprites.starting_head; roster "head" names one), so a
## generic keeps its first class's. "" for its class's own.
var head := ""
## Bosses: roster "boss": true, or the "boss" AI preset. Defeating one is a
## biography moment.
var is_boss := false
## Guests (a map's "guests" roster) fight on the player's side for that map only:
## they never join the campaign's army, and their deaths aren't the army's.
var guest := false
## The level "groups" entry it was spawned from (see @spawn group), for @clear group;
## "" for the rest. This map only.
var group := ""
## Foes this unit has defeated.
var kills := 0
## Notable events in this unit's story, oldest first (roster "bio"); shown on the
## status screen's Biography page. Player units only. Entries are Text entries (or
## plain strings), translated when shown: see Text.render.
var biography: Array = []
## How notable each kind of biography moment is, by its English text: when the
## Biography page is full, the least notable are left out first. Unlisted: BIO_NORMAL.
const BIO_MINOR := 0
const BIO_NORMAL := 1
const BIO_MAJOR := 2
const BIOGRAPHY_PRIORITY := {
	"Fell in {map}, turn {turn}.": BIO_MAJOR,
	"Succumbed to poison in {map}, turn {turn}.": BIO_MAJOR,
	"Drowned in {map}, turn {turn}.": BIO_MAJOR,
	"Retreated from {map}, turn {turn}.": BIO_MINOR,
	"Badly wounded in {map}, turn {turn}.": BIO_NORMAL,
	"Joined the army in {map}.": BIO_MAJOR,
	"Joined the army at {map}.": BIO_MAJOR,
	"Promoted to {class} before {map}.": BIO_MAJOR,
	"Seized {map}.": BIO_MAJOR,
	"Defeated {foe} with a critical hit at {map}.": BIO_MAJOR,
	"Defeated {foe} at {map}.": BIO_MAJOR,
	"Avenged {ally} at {map}.": BIO_MAJOR,
	"Lost {mount}, their {species}, at {map}.": BIO_MAJOR,
	"Sacrificed {mount}, their {species}, at {map}.": BIO_MAJOR,
	"Survived a lethal blow from {foe} at {map}, thanks to {skill}.": BIO_NORMAL,
	"Struck down {foe}, an ally, while berserk at {map}.": BIO_NORMAL,
	"Struck down {foe}, an ally gone berserk, at {map}.": BIO_NORMAL,
	"Their {weapon} earned {trait} at {map}, after {kills} kills.": BIO_NORMAL,
	"Felled their first foe, {foe}, at {map}.": BIO_NORMAL,
	"Saw {ally} fall at {map}.": BIO_NORMAL,
	"Barely survived {foe} at {map}, with {hp} HP left.": BIO_MINOR,
}


## A biography entry's BIO_ priority.
static func biography_priority(entry: Variant) -> int:
	return BIOGRAPHY_PRIORITY.get(entry.text, BIO_NORMAL) if entry is Dictionary else BIO_NORMAL
## Mounted units can Rescue allies, and can't Shove, be Shoved or be Rescued.
var mounted := false
## The mount it's riding (see Mounts for the record), or {}. Riding reclasses it into
## the class its mount's line gives (see Classes.mount_options); getting off, back
## into its foot class.
var mount := {}
## A riderless mount on the map (Unhorse; see from_mount): its mount record, which a
## unit that Rides it gets, or the stable when the chapter is won. {} for every other unit.
var steed_record := {}
## Its tier 1 foot class: what its foot and mounted classes come from (see Classes).
## Roster "base_class"; by default its roster class, or for a promoted one the first
## class that promotes into it.
var base_class := ""
## The promoted classes it has picked, by configuration ("foot", or a mount family).
## Empty while unpromoted. A promoted unit picks the other configuration's class the
## first time it switches (prep asks; losing the mount in battle takes the first).
var branches := {}
## Roster "mounts": {family: mounted class}, overriding its base class's pairing.
var mount_classes := {}
## Weapon types the unit can equip (see Weapons). Others can still be carried.
var weapon_types: Array[String] = []
## Class abilities: "ship" (see Classes). Other special commands are skills.
var abilities: Array[String] = []
## Personal skills (roster "skills"); see Skills for every other source.
var personal_skills: Array[String] = []
## Personal level-up skills (roster "learn": {level: skill}), on top of the class's.
var learn_table := {}
## Personal level-up spells (roster "learn_spells": {level: spell}), on top of the
## class's; added to `spells`.
var spell_table := {}
## Skills learned from level-ups and scrolls, kept for good (at most Skills.LEARNED_CAP).
var learned: Array[String] = []
## Skills for one chapter only (roster "temporary", and its AI preset's: a boss bound
## to its throne, a blessing for the chapter), dropped when it ends
## (clear_temporary_skills). They count as its own skills, body ones included.
var temporary_skills: Array[String] = []
## Rescue (Thracia 776 style): the ally this unit is carrying, or null. A carried
## unit is off the map (hidden, excluded from Battle.units()) until dropped.
var carrying: Unit
## Units aboard this ship (see Classes "ship"); off the map like a carried unit.
var passengers: Array[Unit] = []
## The unit (rescuer or ship) carrying this one, or null.
var carried_by: Unit
## True while walking a path (the camera follows it).
var moving := false
## Left the map through an exit (escape objective): off the map but alive.
var escaped := false
## STR/DEF bonus from an Inspire; cleared at the start of the unit's next phase.
var inspire_bonus := 0:
	set(value):
		inspire_bonus = value
		queue_redraw()
## Gold it carries (roster "gold"): the player's side takes it by defeating the
## unit, or Steal (docs/economy.md).
var gold := 0
## Active status effects: {name: turns left} (-1: until cured). See Statuses.
var statuses := {}
## Stacks of stacking statuses (Crowd's Favor): {name: count}, 1 when missing.
var status_stacks := {}
## Encore and Double Cast: whether it took its bonus action this turn, and the one
## command its menu offers (besides Wait) while it's taking it.
var bonus_used := false
var bonus_only := ""
## The natural weapon it has chosen over what it carries, or "" for what it carries.
var natural_held := ""
## While in its beast form (Transform, class FORM_CLASS): the class it changes back
## into. "" otherwise.
var transformed_from := ""
## Enemy behavior (see AIProfiles), resolved from the roster's "ai" entry.
var ai: Dictionary = AIProfiles.resolve({})
## Galeforce-style skills: it may act again once this action is done, and it already
## did this turn (cleared at the start of its side's phase).
var refresh_pending := false
var refreshed := false
## Whether a sleeping unit's wake condition has fired.
var ai_awake := false
## Own phases it still spends waking up after that (AI "wake_delay"): it doesn't act
## or catch anyone until they're over (counted down at the start of its side's phase).
var ai_waking := 0
## Set when a player targets this unit; read by the "attacked" wake condition.
var was_attacked := false
## Whether a foe has attacked it since its phase began (any side's phase), for the
## "first_defense" skill condition (Precognition). Set once a fight with it is over.
var defended_this_phase := false
## Tiles it has moved this phase (Charge, Full Tilt); every phase starts it at 0.
var tiles_moved := 0
## A status (Sleep, Petrify) kept it from acting at the start of this phase: curing it
## gives the turn back (Statuses._remove). Every phase starts it false.
var held_by_status := false
## Whether it's currently retreating to heal.
var retreating := false
## Starting cell; the center of a "guard" unit's area.
var anchor := Vector2i.ZERO
## Its level in its current class (see Campaign.RULES "promotion" for what a class
## change does to it).
var level := 1
var exp_points := 0
## Every level it has had: its starting level plus each level-up since, whatever its
## class. Personal learn tables go by it. 0: not counted yet (an older save).
var total_level := 0
## The tiers below the class it started in (Classes.lower_tier_levels), counted once:
## with "awakening" or "per_class" promotion its internal level is total_level plus
## this (see internal_level).
var level_offset := 0
## "per_class" promotion: {class: {"level", "exp"}}, where it left each class.
var class_levels := {}
## {stat key: points}: what it had above its class's caps when it changed into it
## (see fit_caps), given back when a class with room for them comes.
var held_stats := {}
## Growth rates in percent, keyed like Experience.STATS ("hp", "str", ...).
var growths := {}
## Max HP from the roster, level-ups and promotion; `max_hp` adds skill bonuses.
var base_max_hp := 10
var max_hp: int:
	get:
		return base_max_hp + Skills.stat_bonus(self, "hp")
	set(value):
		base_max_hp = value
## Never above max HP (losing a Max HP skill, e.g. trading a ring away, lowers it).
var hp := 10:
	get:
		return mini(hp, max_hp)
	set(value):
		hp = value
		alive = value > 0
## hp > 0, without working out max HP (its skill bonuses): the battle asks it of every
## unit, all the time (Battle.units()).
var alive := true
var strength := 5
var dexterity := 5
var agility := 5
var luck := 0
var defense := 2
var intelligence := 0
## Computed properties (getters over other fields) that suspend saves must skip:
## they're rebuilt from the fields they read. Add any new computed property here.
## Also skipped: transient animation state (see Game feel below).
const SAVE_SKIP: Array[String] = ["mov", "base_mov", "max_hp", "max_mp", "weapon", "min_range", "max_range", "moving", "alive",
	"lifted", "_shown_hp", "_flash", "_bob", "_sprite", "_sprite_for", "_sprite_inputs", "_frame", "focused", "_walk", "_anim", "facing", "faces",
	"_skills_memo"]
## MOV its class gives (Classes "mov"; in a beast form, its own class's: the form's
## skill adds to that); a creature's is its species'. Nothing else sets it: a unit that
## moves more or less than its class does it through a skill.
## `mov` adds the race's bonus (see Races) and skills, and is 0 while a skill holds
## it in place (Stationed, Anchored; see free_mov).
var base_mov: int:
	get:
		if Races.is_species(race):
			return Mounts.species_data(race).mov
		return Classes.mov(own_class())
var mov_bonus := 0
var mov: int:
	get:
		return 0 if Skills.flag(self, "no_move") else free_mov()


## MOV as if nothing held it in place: what terrain it could stand on at all (see
## Battle.can_stand_on), so a Stationed unit can still be Shoved or placed by events.
func free_mov() -> int:
	if not mount.is_empty():
		return Mounts.species_data(mount.species).mov + Skills.stat_bonus(self, "mov")
	return base_mov + mov_bonus + Skills.stat_bonus(self, "mov")
## Everyone has MP: casters spend it on spells, and current MP is also magic
## defense (see Combat.magic_defense). Only casters show an MP bar on the map.
var base_max_mp := 0
var max_mp: int:
	get:
		return base_max_mp + Skills.stat_bonus(self, "mp")
	set(value):
		base_max_mp = value
var mp := 0:
	get:
		return mini(mp, max_mp)
	set(value):
		mp = value
		queue_redraw()
var spells: Array[String] = []
const MAX_ITEMS := 5

## Inventory of weapons and consumables (see Items). The first weapon in the
## list is the equipped one.
var items: Array[Dictionary] = []
var weapon: Dictionary:
	get:
		var i := equipped_index()
		if i >= 0:
			return items[i]
		var natural := natural_weapons()
		for w in natural:
			if w.name == natural_held:
				return w
		return natural[0] if not natural.is_empty() else {}
## Equipped weapon's range; 0 when unarmed.
var min_range: int:
	get:
		return weapon.get("min_rng", 0)
var max_range: int:
	get:
		return weapon.get("max_rng", 0) + (Skills.range_bonus(self, weapon.type, weapon.max_rng) if not weapon.is_empty() else 0)
## A carried unit's cell follows its carrier's, so it can be targeted there (Trade).
var cell := Vector2i.ZERO:
	set(c):
		cell = c
		if carrying:
			carrying.cell = c
		for p in passengers:
			p.cell = c
var has_acted := false:
	set(value):
		has_acted = value
		queue_redraw()

# --- Game feel (visual only, never saved) ---------------------------------------
## Units that can still act bob a pixel, in step with each other like GBA map
## sprites; the selected unit (`lifted`) bobs faster.
const BOB_PERIOD := 0.5
const LIFTED_BOB_PERIOD := 0.18
## HP per second the bar drains (or fills) toward the real HP.
const BAR_SPEED := 30.0
const HIT_FLASH_COLOR := Color(1, 1, 1, 0.85)
const BAR_LOSS_COLOR := Color("f8e070")
## Damage numbers and other popups (see popup()).
static var POPUP_FONT := UiTheme.font(UiTheme.DISPLAY_FONT, 700)
## The HP and MP bars are a little see-through, so they sit lighter on the map.
const BAR_ALPHA := 0.8
var lifted := false:
	set(value):
		lifted = value
		queue_redraw()
## HP the bar shows; it chases `hp`. -1 until first drawn, so new units start full.
var _shown_hp := -1.0
## Strength of the white flash (hit, crit wind-up), fading to 0.
var _flash := 0.0
## Current bob frame (0 or 1).
var _bob := 0
## Its map sprite (MapSprites.frames()), or {} while its class has none (it's drawn as a
## token then), and what that was made for, and the frame showing.
var _sprite := {}
var _sprite_for := ""
## What MapSprites.sprite_of() and look_for() read, plus the animation, when the sprite
## was last picked up (see _update_sprite).
var _sprite_inputs := []
## What Skills.of() remembers about it (see Skills._memo).
var _skills_memo := {}
var _frame := 0
## The animation showing (MapSprites: idle, selected, walk_down...), and the walk for
## the step it's taking while it moves along a path ("" when not walking).
var _anim := "idle"
var _walk := ""
## The walk pose it holds while it faces someone in an action (see face()), or "".
var facing := ""
## The way it last turned sideways, walking or facing someone (1 right, -1 left; 0:
## its team's way, see MapSprites.mirror): it stands facing that way after.
var faces := 0
## Under the cursor or picked to move while it can act: it plays "selected", as in GBA
## Fire Emblem (Battle sets it).
var focused := false


## A unit from a level's or event's roster entry: create(), with generic as the rule
## (see roster_generic). `guest`: from the level's "guests".
static func from_roster(p_name: String, p_team: Team, p_cell: Vector2i, stats: Dictionary, guest := false) -> Unit:
	if not stats.has("generic"):
		stats = stats.merged({"generic": roster_generic(stats, p_team, guest)})
	return create(p_name, p_team, p_cell, stats)


## Whether a roster entry on side `team` makes a generic: its "generic" if it gives
## one, else anyone but the player's own units and bosses. Guests (`guest`, or the
## entry's "guest") are lent, not the player's own: generic too. The player's units
## and recruits are characters; so are bosses, who get named and talked about.
static func roster_generic(stats: Dictionary, team: Team, guest := false) -> bool:
	if stats.has("generic"):
		return stats.generic
	return (team != Team.PLAYER or guest or stats.get("guest", false)) and not roster_boss(stats)


## Whether a roster entry is a boss: "boss": true, or the boss AI preset.
static func roster_boss(stats: Dictionary) -> bool:
	return stats.get("boss", false) or stats.get("ai", {}).get("preset", "") == "boss"


static func create(p_name: String, p_team: Team, p_cell: Vector2i, stats: Dictionary) -> Unit:
	var u := Unit.new()
	u.unit_name = p_name
	u.name = p_name if p_name != "" else "Generic"  # a node needs a name; Godot dedupes it
	u.team = p_team
	u.is_lord = stats.get("lord", false)
	u.race = stats.get("race", "Human")
	assert(Races.exists(u.race), "unknown race: " + u.race)
	u.gold = stats.get("gold", 0)
	u.gender = stats.get("gender", Races.roll_gender(u.race))
	assert(GENDERS.has(u.gender), "unknown gender: " + u.gender)
	u.colors = Races.roll_colors(u.race, stats.get("colors", {}))
	u.generic = stats.get("generic", false)
	if u.generic:
		# A beast goes by its species (rosters tell theirs apart: "Warg A").
		var beast := Races.is_species(u.race)
		u.title = u.race if beast else p_name
		u.given_name = "" if beast else Names.random(u.race, u.gender)
		u.unit_name = GENERIC_KEY + (u.given_name if u.given_name != "" else u.race)
	u.affiliation = stats.get("affiliation", _level_affiliation(p_team))
	u.about = stats.get("about", "")
	u.is_boss = roster_boss(stats)
	u.biography.assign(stats.get("bio", []))
	u.personal_skills.assign(stats.get("skills", []))
	# Its AI's temporary skills (a preset's: the boss's Anchored), then the roster's.
	u.ai = AIProfiles.resolve(stats.get("ai", {}))
	for skill: String in u.ai.temporary + stats.get("temporary", []):
		if not u.temporary_skills.has(skill):
			u.temporary_skills.append(skill)
	# Roster "statuses": statuses it starts the map with (a statue's Petrify), there before
	# anything is drawn or any scene runs.
	for status: String in stats.get("statuses", []):
		Statuses.inflict(u, status)
	# A sleeper holding still reads as Dormant until it wakes (EnemyAI.update_wake).
	if not u.ai.wake.is_empty() and u.ai.move == "hold" and not u.temporary_skills.has("Dormant"):
		u.temporary_skills.append("Dormant")
	u.learn_table = stats.get("learn", {})
	u.spell_table = stats.get("learn_spells", {})
	u.base_class = stats.get("base_class", "")
	u.mount_classes = stats.get("mounts", {})
	for family: String in u.mount_classes:
		assert(Mounts.FAMILIES.has(family), "%s: unknown mount family %s in \"mounts\"" % [p_name, family])
	u.set_class(stats["class"])
	u.anchor = p_cell
	u.level = stats.get("lv", 1)
	u.start_counting_levels()
	u.growths = stats.get("growths", {})
	u.max_hp = stats.hp
	u.hp = stats.hp
	u.strength = stats.str
	u.dexterity = stats.dex
	u.agility = stats.agi
	u.luck = stats.lck
	u.defense = stats.def
	u.intelligence = stats.get("int", 0)
	u.max_mp = stats.get("mp", 0)
	u.mp = u.max_mp
	u.spells.assign(stats.get("spells", []))
	for item_name in stats.get("items", []).slice(0, MAX_ITEMS):
		u.items.append(Items.make(item_name))
	# Roster "drops": items (by name, one each) it drops when a player unit defeats it;
	# the item's "drops" flag marks them.
	for item_name in stats.get("drops", []):
		var marked := u.items.filter(func(it: Dictionary) -> bool: return it.name == item_name and not it.get("drops", false))
		assert(not marked.is_empty(), "%s drops %s, which it doesn't carry" % [p_name, item_name])
		if not marked.is_empty():
			marked[0].drops = true
	# Roster "mount": {"species", optional "level" (default: Mounts.default_level), "name",
	# "gender", "skills", "stats", "colors", and "class": which of its promoted
	# classes a promoted unit rides as (default: the first)}: it starts riding it.
	if stats.has("mount"):
		var m: Dictionary = stats.mount
		u.mount_up(Mounts.generate(m.species, m.get("level", Mounts.default_level(u)), m), m.get("class", ""))
	# Its map head and portrait, from the class it starts in (mounted, if it rides): the
	# head first, since a rolled portrait wears that head's pieces; a given one picks it.
	var given: Variant = stats.get("portrait")
	u.head = stats.get("head", MapSprites.starting_head(given, u.unit_class, u.mount.get("species", "")))
	u.portrait = Portraits.for_unit(given, u.race, u.gender, u.colors, "" if u.generic else u.unit_name,
		u.unit_class, Factions.KEYS[p_team], MapSprites.head_pools(u.head) if given == null else {})
	# Roster "learned": skills it starts with already learned (as if from a level-up or
	# a scroll). Starting above level 1, it also knows what its learn tables teach by now.
	for skill: String in stats.get("learned", []):
		if not u.learned.has(skill):
			u.learned.append(skill)
	for lv in range(1, u.level + 1):
		for skill in u.skills_learned_at(lv, lv):
			if not u.learned.has(skill) and not Skills.has(u, skill):
				u.learned.append(skill)
	u.learned.assign(u.learned.slice(-Skills.LEARNED_CAP))
	for lv in range(1, u.level + 1):
		for spell in u.spells_learned_at(lv, lv):
			if not u.spells.has(spell):
				u.spells.append(spell)
	# Roster "transformed": it starts in its beast form.
	if stats.get("transformed", false):
		assert(u.can_transform(), "%s can't transform" % p_name)
		u.transform()
	u.set_cell(p_cell)
	return u


## A riderless mount: a creature of its species (as its race) in the class
## Mounts.riderless_class gives, with the record's own stats, level and skills.
static func from_mount(record: Dictionary, p_team: Team, p_cell: Vector2i) -> Unit:
	var s: Dictionary = record.stats
	var u := create(record.name, p_team, p_cell, {"class": Mounts.riderless_class(record.species), "race": record.species,
		"gender": record.gender, "colors": record.colors, "lv": record.level, "skills": record.get("skills", []),
		"hp": s.hp, "mp": s.mp, "str": s.str, "int": s.int, "dex": s.dex, "agi": s.agi, "lck": s.lck, "def": s.def})
	u.steed_record = record
	return u


static func weapon_reaches(w: Dictionary, dist: int) -> bool:
	return not w.is_empty() and dist >= w.min_rng and dist <= w.max_rng


## Whether `w` reaches `dist` in this unit's hands (range skills included).
func reaches(w: Dictionary, dist: int) -> bool:
	return not w.is_empty() and dist >= w.min_rng and dist <= w.max_rng + Skills.range_bonus(self, w.type, w.max_rng)


## Applies a class (also how promotion will change it; the level is kept). A foot
## class on foot also sets what its classes come from: a tier 1 one becomes its base
## class (a new one forgets its branches), a promoted one its foot branch.
func set_class(class_id: String) -> void:
	var data := Classes.get_data(class_id)
	assert(Races.allows(race, class_id), "%s can't be a %s" % [race, class_id])
	unit_class = class_id
	if mount.is_empty() and not Classes.is_mounted(class_id) and not Classes.is_creature(class_id):
		if data.get("promoted", false):
			branches["foot"] = class_id
			var bases := Classes.bases_of(class_id)
			if not bases.has(base_class):
				base_class = bases[0] if not bases.is_empty() else class_id
		elif base_class != class_id:
			base_class = class_id
			branches = {}
	var own_move: String = data.move
	var class_tag: String = data.move
	var body: String = mount.get("species", race if Races.is_species(race) else "")
	if body != "":
		# The species decides how a mounted unit or creature moves and what it counts as.
		var species := Mounts.species_data(body)
		own_move = species.move
		class_tag = species.get("tags", [species.move])[0]
	move_type = Races.winning_move([own_move] + Skills.moves(self))
	assert(BattleMap.MOVE_TYPES.has(move_type), "unknown move type: " + move_type)
	mov_bonus = Skills.foot_mov(self) if Races.FOOT_MOVES.has(data.move) else 0
	tags.assign([class_tag])
	var more: Array = data.get("tags", []) + Races.get_data(race).get("tags", []) + Skills.body_tags(self)
	if not mount.is_empty():
		more = Mounts.species_data(mount.species).get("tags", []) + more
	for tag: String in more:
		if not tags.has(tag):
			tags.append(tag)
	mounted = Classes.is_mounted(class_id)
	weapon_types.assign(data.weapons)
	abilities.assign(data.get("abilities", []))
	queue_redraw()


## The class it really is in: while transformed, the one it changes back into. What
## lasts past the form (levels, caps, what it learns, records) goes by this.
func own_class() -> String:
	return transformed_from if transformed_from != "" else unit_class


## Whether it can use the Transform command, in either direction.
func can_transform() -> bool:
	return mount.is_empty() and Skills.commands(self).has("transform")


## Takes its beast form: FORM_CLASS until it changes back.
func transform() -> void:
	transformed_from = unit_class
	natural_held = ""
	set_class(FORM_CLASS)


## Back to the class it transformed from; nothing if it isn't transformed.
func revert_form() -> void:
	if transformed_from == "":
		return
	var back := transformed_from
	transformed_from = ""
	natural_held = ""
	set_class(back)


## Drops its chapter-only skills, and what their body effects (move, tags) gave it.
func clear_temporary_skills() -> void:
	if temporary_skills.is_empty():
		return
	temporary_skills.clear()
	set_class(unit_class)


## "foot", or the family of the mount it rides.
func configuration() -> String:
	return "foot" if mount.is_empty() else Mounts.family(mount.species)


func is_promoted() -> bool:
	return not branches.is_empty()


## The foot classes it can take: see Classes.foot_options.
func foot_options() -> Array:
	return Classes.foot_options(base_class, branches)


## The classes it could ride `species` as: see Classes.mount_options. Its skills'
## "rides" (Pegasus Lover) count as overrides, under its own mount_classes.
func mount_options(species: String) -> Array:
	var overrides := Skills.rides(self)
	overrides.merge(mount_classes, true)
	return Classes.mount_options(base_class, branches, overrides, species)


## The foot class it goes back to while mounted ("" on foot): its own, or while it
## still has to pick one, its base class.
func foot_class() -> String:
	if mount.is_empty():
		return ""
	return _foot_now()


## Its foot class: the current one on foot; mounted (or placed in a mounted class),
## the one it goes back to, or its base class if that's still to pick.
func _foot_now() -> String:
	if not Classes.is_mounted(unit_class):
		return unit_class
	var options := foot_options()
	return options[0] if options.size() == 1 else base_class


## Its tags as they are on foot, which mounts' rider rules check (see Mounts).
func rider_tags() -> Array:
	if not Classes.is_mounted(unit_class):
		return tags.duplicate()
	return Mounts.rider_tags(_foot_now(), race) + Skills.body_tags(self)


## Why it can't ride `species` (translated), or "".
func ride_problem(species: String) -> String:
	if transformed_from != "":
		return tr("It can't ride in this form.")
	return Mounts.ride_problem({"class": _foot_now(), "race": race, "gender": gender, "tags": rider_tags(),
		"promoted": is_promoted(), "options": mount_options(species)}, species)


## Rides `record` (see Mounts), reclassing into the class its line gives: `pick` (one
## of mount_options) when there's a choice (prep asks), by default the first. A
## promoted unit keeps that pick for the family. Riding another mount just swaps it.
## Returns the mount it rode before, or {}.
func mount_up(record: Dictionary, pick := "") -> Dictionary:
	var before := mount
	var problem := ride_problem(record.species)
	assert(problem == "", "%s: %s" % [unit_name, problem])
	var family := Mounts.family(record.species)
	var options := mount_options(record.species)
	var new_class: String = pick if options.has(pick) else options[0]
	if is_promoted():
		branches[family] = new_class
	mount = record
	set_class(new_class)
	return before


## Gets off its mount, back into its foot class (`pick` as in mount_up), and returns
## the mount record. `forced` (unhorsed in battle): a promoted unit with no foot
## branch yet doesn't pick one; it becomes its mounted class's "dismounts_to", the
## closest foot class by weapons, even one outside its tree, and keeps its base class
## (a Swordsman's Chevalier becomes a Mariner). A race barred from it picks as usual.
func dismount(pick := "", forced := false) -> Dictionary:
	var record := mount
	if record.is_empty():
		return record
	var options := foot_options()
	var unhorsed: String = Classes.get_data(unit_class).get("dismounts_to", "") \
		if forced and is_promoted() and not branches.has("foot") else ""
	mount = {}
	if unhorsed != "" and Races.allows(race, unhorsed):
		var base := base_class
		set_class(unhorsed)
		base_class = base
		return record
	var back: String = pick if options.has(pick) else (options[0] if not options.is_empty() else base_class)
	if back != "":
		if is_promoted():
			branches["foot"] = back
		set_class(back)
	return record


## Classes it can promote into: its current class's, foot or mounted (see
## Classes.promotion_options). `level` as there.
func promotion_options(level := -1) -> Array:
	return Classes.promotion_options(base_class, branches, unit_class, level)


## Promotes into `new_class` (one of promotion_options): its class in this
## configuration from now on. The level is kept; the bonus is Campaign.promote's.
## A trainee becomes a tier 1 unit; one skipping to tier 2 takes as its base class
## the tier 1 class of its own that leads there, if any.
func promote(new_class: String) -> void:
	if Classes.is_trainee(unit_class):
		if Classes.get_data(new_class).get("promoted", false):
			for tier1: String in Classes.promotions(unit_class):
				if Classes.promotions(tier1).has(new_class):
					base_class = tier1
					break
		else:
			set_class(new_class)
			return
	branches[configuration()] = new_class
	set_class(new_class)


## A stat as it works in combat before skills: while mounted, the rider's own value
## halved (rounded down) plus the mount's (see Mounts).
func ridden(value: int, stat: String) -> int:
	if mount.is_empty():
		return value
	return floori(value / 2.0) + mount.stats.get(stat, 0)


## Changes race and reapplies the class, since the race shapes what it gives.
func set_race(new_race: String) -> void:
	race = new_race
	set_class(unit_class)


func race_data() -> Dictionary:
	return Races.get_data(race)


## Key of MOVE_TYPE_BADGES for this unit: its move type, or for foot units the
## terrain its skills make cheaper ("rogue": forests, "climb": hills, "swim": water,
## "swim_climb"...).
func badge_key() -> String:
	if move_type != "foot":
		return move_type
	var parts: Array[String] = []
	for pair in [["F", "rogue"], ["~", "swim"], ["h", "climb"]]:
		if Skills.terrain_ratio(self, pair[0]) < 1.0:
			parts.append(pair[1])
	return "_".join(parts) if not parts.is_empty() else "foot"


## The level's affiliation for `team` (Affiliations.for_side), "" outside a level.
static func _level_affiliation(team: Team) -> String:
	if not Levels.DATA.has(Levels.selected) and not Chapters.DATA.has(Levels.selected):
		return ""
	return Affiliations.for_side(Levels.get_level(Levels.selected), team)


## What the game calls it: its name, or a generic's title (its roster's, its
## affiliation's, or its class). Use unit_name for identity (events, the army).
func display_name() -> String:
	if not generic:
		return real_name()
	if title != "":
		return title
	var from_affiliation: String = Affiliations.get_data(affiliation).get("title", "")
	return from_affiliation if from_affiliation != "" else unit_class


## The info cursor's text on its name: its "about" (or its affiliation's description),
## and for a generic its real name. "" for nothing to say.
func name_blurb() -> String:
	var lines: Array[String] = []
	var text: String = about if about != "" else Affiliations.get_data(affiliation).get("description", "")
	if text != "":
		lines.append(tr(text))
	if generic and given_name != "":
		lines.append(tr("Real name: {name}.").format({"name": given_name}))
	return " ".join(lines)


## Its own name, generic or not: what the records (biographies, the fallen) call it.
func real_name() -> String:
	return given_name if given_name != "" else unit_name


## The unit's letter: its map token, and its portrait placeholder when it has no
## portrait (and, on the status screen, its class has no icon: see ClassIcon).
func token_letter() -> String:
	return unit_class.left(1) if generic else real_name().left(1)


## Its portrait, or null for none (the placeholder shows).
func portrait_texture() -> Texture2D:
	return Portraits.unit_texture(portrait, generic)


func has_ability(ability: String) -> bool:
	return abilities.has(ability)


## Skills its class's learn table teaches at class level `lv`, and its own at
## `total` (see total_level).
func skills_learned_at(lv: int, total: int) -> Array[String]:
	return _taught([[Classes.learn_table(own_class()), lv], [learn_table, total]])


## Spells its class's and its own spell tables ("learn_spells") teach, as in
## skills_learned_at.
func spells_learned_at(lv: int, total: int) -> Array[String]:
	return _taught([[Classes.get_data(own_class()).get("learn_spells", {}), lv], [spell_table, total]])


## What each [table, level] pair teaches, once each.
func _taught(pairs: Array) -> Array[String]:
	var result: Array[String] = []
	for pair: Array in pairs:
		if pair[0].has(pair[1]) and not result.has(pair[0][pair[1]]):
			result.append(pair[0][pair[1]])
	return result


## Starts total_level and level_offset from its current level and class (a new unit,
## or one from a save made before they were counted).
func start_counting_levels() -> void:
	total_level = level
	level_offset = Classes.lower_tier_levels(unit_class)


## Its level for EXP (Experience.combat_exp), by the campaign's "promotion" rule: its
## level when promotion keeps it; with "reset", its level plus the tiers below its
## class (Classes.lower_tier_levels), as GBA's promoted units count 20 more; with
## "awakening" or "per_class", every level it has had (plus the tiers below the
## class it started in).
func internal_level() -> int:
	match Campaign.rule("promotion"):
		"keep":
			return level
		"reset":
			return level + Classes.lower_tier_levels(own_class())
	return total_level + level_offset


## Fits its stats to its class's caps after a class change: what's above a cap is
## held (held_stats), and what was held comes back as far as the caps allow. So a
## mounted class with lower caps doesn't take what the unit grew on foot.
func fit_caps() -> void:
	for key: String in Experience.STATS:
		var prop: String = Experience.STATS[key]
		var total: int = get(prop) + held_stats.get(key, 0)
		var value := mini(total, stat_cap(key))
		set(prop, value)
		if total > value:
			held_stats[key] = total - value
		else:
			held_stats.erase(key)
	hp = mini(hp, max_hp)
	mp = mini(mp, max_mp)


## What its level becomes after a change from `old_class` into its current one, by
## the campaign's "promotion" rule: kept, back to 1 (with "reset", on a promotion
## only), or the level it had in this class ("per_class"). `forced` (the mount lost
## under Loyal, a story mount) keeps it under "awakening".
func class_changed(old_class: String, promoted: bool, forced := false) -> void:
	if old_class == unit_class:
		return
	fit_caps()
	match Campaign.rule("promotion"):
		"reset":
			if promoted:
				level = 1
				exp_points = 0
		"awakening":
			if not forced:
				level = 1
				exp_points = 0
		"per_class":
			class_levels[old_class] = {"level": level, "exp": exp_points}
			var back: Dictionary = class_levels.get(unit_class, {})
			level = back.get("level", 1)
			exp_points = back.get("exp", 0)


## Cap for a stat (keys as in Experience.STATS): the class's, changed by the race's.
func stat_cap(key: String) -> int:
	return Classes.caps(own_class())[key] + Races.cap_change(race, key)


## The highest level it can reach in its class (see Classes.level_cap).
func level_cap() -> int:
	return Classes.level_cap(own_class())


## Whether its own level still rises with EXP. A riderless mount's never does: it
## levels as a mount, through its record (exp_mount).
func levels_up() -> bool:
	return steed_record.is_empty() and level < level_cap()


## The mount record that earns mount EXP from what it does: its mount's, or a riderless
## mount's own ({} for neither).
func exp_mount() -> Dictionary:
	return mount if steed_record.is_empty() else steed_record


## Growth rate for a stat (%): its own, plus its race's and skills' changes.
func growth_rate(key: String) -> int:
	return growths.get(key, 0) + Races.growth_change(race, key) + Skills.growth_bonus(self, key)


func is_capped(key: String) -> bool:
	return get(Experience.STATS[key]) >= stat_cap(key)


func is_mounted() -> bool:
	return mounted


func is_ship() -> bool:
	return has_ability("ship")


## Rescue: mounted units, riderless mounts and carriers (Equine: Centaurs) can carry allies.
func can_carry() -> bool:
	return mounted or not steed_record.is_empty() or Skills.has_handling(self, "carrier")


func can_be_carried() -> bool:
	return can_be_repositioned() and not (can_carry() or is_ship())


## Whether others can move it: Shove, Rescue, warps. Not an "immovable" one (Anchored,
## Stone Body).
func can_be_repositioned() -> bool:
	return not Skills.has_handling(self, "immovable")


## MOV as shown: "--" while it can't move at all (Stationed, Anchored).
func mov_text() -> String:
	return "--" if Skills.flag(self, "no_move") else str(mov)


## Shove: mounted units can't (they Rescue instead), unless they're carriers.
func can_shove() -> bool:
	return not is_ship() and (not mounted or Skills.has_handling(self, "carrier"))


func can_be_shoved() -> bool:
	return can_be_carried()


## Free passenger slots (0 for anything that isn't a ship).
func cargo_space() -> int:
	if not is_ship():
		return 0
	return Classes.get_data(unit_class).get("capacity", 1) - passengers.size()


## Whether the unit's class can equip this item.
func can_wield(item: Dictionary) -> bool:
	return Items.is_weapon(item) and (weapon_types.has(item.type) or Weapons.is_natural(item))


## Stats as used in combat: skill bonuses (Skills "stats"), plus an Inspire bonus
## for STR and DEF.
func combat_str() -> int:
	return ridden(strength, "str") + Skills.stat_bonus(self, "str") + inspire_bonus


func combat_def() -> int:
	return ridden(defense, "def") + Skills.stat_bonus(self, "def") + inspire_bonus


## With the equipped weapon's Mys (see Weapons).
func combat_int() -> int:
	return ridden(intelligence, "int") + Skills.stat_bonus(self, "int") + (0 if weapon.is_empty() else Weapons.mys(weapon))


func combat_lck() -> int:
	return ridden(luck, "lck") + Skills.stat_bonus(self, "lck")


## DEX and AGI are halved while carrying someone (FE5's rescue penalty), unless a
## skill spares it (Escort).
func combat_dex() -> int:
	var dex := ridden(dexterity, "dex") + Skills.stat_bonus(self, "dex")
	return floori(dex / 2.0) if _carry_penalty() else dex


func combat_agi() -> int:
	var agi := ridden(agility, "agi") + Skills.stat_bonus(self, "agi")
	return floori(agi / 2.0) if _carry_penalty() else agi


func _carry_penalty() -> bool:
	return carrying != null and not Skills.flag(self, "no_carry_penalty")


func is_caster() -> bool:
	return not spells.is_empty()


## MP recovered at the start of the unit's phase (Mana Flow and the like add more).
## INT / 5 rounded up (Spells.MP_REGEN_INT), plus skills. The INT counts mounts and
## skill bonuses but not the weapon's Mys, so swapping weapons doesn't change it.
func base_mp_regen() -> int:
	var intel := maxi(0, ridden(intelligence, "int") + Skills.stat_bonus(self, "int"))
	return ceili(intel / float(Spells.MP_REGEN_INT))


func mp_regen() -> int:
	return base_mp_regen() + Skills.turn_mp(self)


func regen_mp(amount: int) -> void:
	mp = mini(max_mp, mp + amount)
	queue_redraw()


## Pays a spell's cost, in HP past its MP if a skill allows it (Spells.cost_split).
func spend_mp(amount: int) -> void:
	var split := Spells.cost_split(self, amount)
	mp -= split.get("mp", amount)
	hp -= split.get("hp", 0)
	queue_redraw()


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)
	queue_redraw()  # the bar fills up from _shown_hp
	modulate = Color(0.5, 1, 0.6)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.35)


## Spells plus racial attacks (abilities from skills): everything it can cast or use
## besides weapons.
func attack_spells() -> Array[String]:
	var result: Array[String] = []
	if not can_use_magic():
		return result
	result.assign(spells)
	for a in Skills.abilities(self):
		if not result.has(a):
			result.append(a)
	return result


## False while a status (Silence) stops it casting spells and racial attacks.
func can_use_magic() -> bool:
	return not Statuses.restricts(self, "magic")


## Distinct (min, max) reach across the unit's support (true) or offensive (false)
## spells, the ones it has the MP for.
func spell_ranges(support: bool) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for s in attack_spells():
		if Spells.is_support(s) != support or not Spells.can_afford(self, s):
			continue
		var r := Spells.reach_ranges(s, self)
		if not result.has(r):
			result.append(r)
	return result


## Whether the equipped weapon can strike at this distance.
func can_attack_at(dist: int) -> bool:
	return reaches(weapon, dist)


## Index of the equipped weapon (the first one the unit can wield) in `items`,
## or -1 when unarmed or fighting with a natural weapon.
func equipped_index() -> int:
	if natural_held != "" and Skills.natural_weapons(self).has(natural_held):
		return -1
	for i in items.size():
		if can_wield(items[i]):
			return i
	return -1


## Weapons the unit can wield (it may carry others it can't), its natural ones last.
func weapons() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in items:
		if can_wield(item):
			result.append(item)
	result.append_array(natural_weapons())
	return result


func natural_weapons() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for w in Skills.natural_weapons(self):
		result.append(Weapons.natural(w))
	return result


## The rows of an inventory list: what it carries, then its natural weapons.
func item_rows() -> Array[Dictionary]:
	var result := items.duplicate()
	result.append_array(natural_weapons())
	return result


## The item_rows() row of the equipped weapon, or -1 when unarmed.
func equipped_row() -> int:
	var i := equipped_index()
	return i if i >= 0 or weapon.is_empty() else items.size() + natural_weapons().find(weapon)


## Moves items[index] to the front, making it the equipped weapon.
func equip(index: int) -> void:
	if index < 0 or not can_wield(items[index]):
		return
	natural_held = ""
	var w := items[index]
	items.remove_at(index)
	items.push_front(w)


## Equips `w`, one of weapons().
func wield(w: Dictionary) -> void:
	if Weapons.is_natural(w):
		natural_held = w.name
	else:
		equip(items.find(w))


## Spends one use of a consumable and applies it. Removes it when used up.
func use_item(index: int) -> void:
	var item := items[index]
	match item.kind:
		"heal":
			var amount := mini(item.heal, max_hp - hp)
			heal(amount)
			popup("+%d" % amount, Color.PALE_GREEN)
		"mp":
			var amount := mini(item.mp, max_mp - mp)
			regen_mp(amount)
			popup(tr("+%d MP") % amount, MP_COLOR)
		"cure":
			Statuses.cure(self, item.get("cures", ""))
			popup(tr("Cured"), Color.PALE_GREEN)
		"status":
			Statuses.inflict(self, item.status)
			popup(tr(item.status), Statuses.get_data(item.status).color)
	item.uses -= 1
	if item.uses <= 0:
		items.remove_at(index)


## Distinct (min, max) ranges across all carried weapons.
func weapon_ranges() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for w in weapons():
		var r := Vector2i(w.min_rng, w.max_rng + Skills.range_bonus(self, w.type, w.max_rng))
		if not result.has(r):
			result.append(r)
	return result


func set_cell(c: Vector2i) -> void:
	cell = c
	position = Vector2(c * BattleMap.TILE)


func move_along(path: Array[Vector2i]) -> void:
	cell = path[-1]
	tiles_moved += path.size() - 1
	if path.size() <= 1:
		position = Vector2(cell * BattleMap.TILE)
		return
	moving = true
	# Planning a move can take a while (the AI weighing a crowded map), and the next
	# frame's delta carries that time: a tween started now would skip most of the path.
	# Start it the frame after that one.
	for i in 2:
		await get_tree().process_frame
	var tw := create_tween()
	var step := step_sound(move_type)
	for i in range(1, path.size()):
		tw.tween_callback(func() -> void:
			_walk = walk_toward(path[i] - path[i - 1])
			if path[i].x != path[i - 1].x:
				faces = signi(path[i].x - path[i - 1].x)
			if visible:
				Sound.play(step))
		tw.tween_property(self, "position", Vector2(path[i] * BattleMap.TILE), 0.07)
	await tw.finished
	moving = false
	_walk = ""


## The sound of each tile moved for `move_type`: "step_<move type>" in
## data/sounds.cfg, or plain "step".
static func step_sound(move_type: String) -> String:
	return "step_" + move_type if Sound.EFFECTS.has("step_" + move_type) else "step"


## The walk animation for a step in direction `step`.
static func walk_toward(step: Vector2i) -> String:
	if step.y > 0:
		return "walk_down"
	if step.y < 0:
		return "walk_up"
	return "walk_right" if step.x > 0 else "walk_side"


## Turns to face `toward` (a fight, a steal, a dance...) until face_clear(): the walk
## pose for that way, along whichever axis it's further on (sideways on a tie).
func face(toward: Vector2i) -> void:
	var d := toward - cell
	if d == Vector2i.ZERO:
		return
	if d.x != 0:
		faces = signi(d.x)
	facing = walk_toward(Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y)))


func face_clear() -> void:
	facing = ""


## Attack motion: a small pull back, then a quick thrust toward `toward`. A crit
## (`heavy`) flashes and holds the wind-up first, so it reads before it lands.
func lunge(toward: Vector2i, heavy := false) -> void:
	var base := Vector2(cell * BattleMap.TILE)
	var dir := Vector2(toward - cell).normalized()
	var tw := create_tween()
	if heavy:
		flash()
		tw.tween_property(self, "position", base - dir * 6.0, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.12)
	else:
		tw.tween_property(self, "position", base - dir * 3.0, 0.05)
	tw.tween_property(self, "position", base + dir * (16.0 if heavy else 12.0), 0.06) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position", base, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished


## Knocked back a little from `from` on a hit (further on a crit).
func recoil(from: Vector2i, heavy := false) -> void:
	await _hop(Vector2(cell - from).normalized() * (8.0 if heavy else 4.0), 0.05, 0.14)


## Sidesteps a missed attack from `from`.
func dodge(from: Vector2i) -> void:
	var dir := Vector2(cell - from).normalized()
	await _hop(Vector2(-dir.y, dir.x) * 8.0, 0.07, 0.12)


## Out to `offset` from the unit's cell and back.
func _hop(offset: Vector2, out_time: float, back_time: float) -> void:
	var base := Vector2(cell * BattleMap.TILE)
	var tw := create_tween()
	tw.tween_property(self, "position", base + offset, out_time).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", base, back_time).set_trans(Tween.TRANS_QUAD)
	await tw.finished


## White flash over the unit's body, fading out.
func flash(strength := 1.0) -> void:
	_flash = maxf(_flash, strength)
	queue_redraw()


func notify_attacked() -> void:
	was_attacked = true


## The HP bar drains to the new HP (see _process) instead of jumping.
func take_damage(amount: int) -> void:
	var lost := mini(amount, hp)
	hp = maxi(0, hp - amount)
	if amount > 0 and hp > 0:
		Statuses.on_damaged(self)
		regen_mp(Skills.damage_mp(self, lost))  # Second Wind
	flash()


## Spends one use of the equipped weapon. Returns true if it broke
## (it is removed, and the next item becomes equipped).
## Spends one use of the equipped weapon. Returns true when that broke it (it stays,
## weakened: see Weapons.is_broken); a broken weapon doesn't lose more uses, and a
## natural one has none to lose.
func use_weapon() -> bool:
	var w := weapon
	if Weapons.is_natural(w) or Weapons.is_broken(w):
		return false
	w.uses -= 1
	return w.uses <= 0


## Floating text over the unit. `raise` lifts it (in 16 px tile pixels: callers stack
## popups by 10), so two popups at once don't overlap. It pops up past its resting
## height and settles back, then fades; `big` (crits) is larger. Drawn at the screen's
## resolution in the HUD's display font, not scaled, so it stays crisp. `at`: over that
## cell instead (the wall it hit).
func popup(text: String, color: Color, raise := 0.0, big := false, at := Vector2i(-1, -1)) -> void:
	var lift := raise * BattleMap.LEGACY_SCALE
	# Over another cell (a wall it hits): shifted there from the unit.
	var shift := Vector2(at - cell) * BattleMap.TILE if at != Vector2i(-1, -1) else Vector2.ZERO
	var label := Label.new()
	label.text = text
	label.z_index = 10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Text is drawn at its font size, then the camera's zoom magnifies it (blurry at
	# 200%). So it's drawn `zoom` times bigger and the label shrunk by as much: the
	# same size on the map, sharp at any zoom.
	var zoom := get_global_transform_with_canvas().get_scale().x
	label.scale = Vector2.ONE / zoom
	label.size = Vector2(160, 24) * zoom
	# It rises over the unit, unless that would take it off the top of the screen
	# (a unit in the top row): then it drops below the unit instead.
	var start := shift.y - 10.0 - lift
	var end := shift.y - 28.0 - lift
	if (get_global_transform_with_canvas() * Vector2(0, end)).y < 0.0:
		start = shift.y + BattleMap.TILE - 14.0 + lift
		end = shift.y + BattleMap.TILE + 4.0 + lift
	# Sideways, it's shifted in from the screen's edge (a unit in the first or last column).
	var font_size := roundi((15 if big else 12) * zoom)
	var half := POPUP_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / zoom / 2.0 + 4.0
	var center := BattleMap.TILE / 2.0 + shift.x
	var left := (get_global_transform_with_canvas() * Vector2(center - half, 0)).x
	var right := (get_global_transform_with_canvas() * Vector2(center + half, 0)).x
	if left < 0.0:
		center -= left / zoom
	elif right > get_viewport_rect().size.x:
		center -= (right - get_viewport_rect().size.x) / zoom
	label.position = Vector2(center - 80.0, start)
	label.add_theme_font_override("font", POPUP_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", roundi(4 * zoom))
	add_child(label)
	var tw := label.create_tween()
	tw.tween_property(label, "position:y", end, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35 if big else 0.25)
	tw.tween_property(label, "modulate:a", 0.0, 0.25)
	tw.tween_callback(label.queue_free)


## Blinks white a few times, then fades out.
func die() -> void:
	Sound.play("death")
	var tw := create_tween()
	for i in 3:
		tw.tween_callback(flash)
		tw.tween_interval(0.1)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished
	get_parent().remove_child(self)
	queue_free()


func _process(delta: float) -> void:
	var redraw := false
	if _shown_hp < 0.0:
		_shown_hp = hp
	elif _shown_hp != hp:
		_shown_hp = move_toward(_shown_hp, hp, BAR_SPEED * delta)
		redraw = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 5.0)
		redraw = true
	if _update_sprite():
		redraw = true
	# Bobbing and animation run on the wall clock, so every unit moves in step. Tokens
	# that can't act stand still (a walking one still walks); a lifted one (being placed)
	# bobs faster. Sprites keep animating once they've acted, unless they can't act at all.
	var bob := 0
	var frame := 0
	var awake := hp > 0 and not Statuses.restricts(self, "act")
	if _walk != "" or awake and not has_acted:
		var period := LIFTED_BOB_PERIOD if lifted else BOB_PERIOD
		bob = int(Time.get_ticks_msec() / (period * 1000.0)) % 2
	if not _sprite.is_empty() and (_walk != "" or awake):
		frame = MapSprites.frame_at(_sprite.durations, Time.get_ticks_msec())
	if bob != _bob or frame != _frame:
		_bob = bob
		_frame = frame
		redraw = true
	if redraw:
		queue_redraw()


## Picks up its map sprite when its class, mount, side, colors, weapon or animation
## changes. True if it did.
func _update_sprite() -> bool:
	_anim = animation()
	# Called every frame, so it first checks what the sprite is made from, compared by
	# value, and only works out the look (dictionaries, var_to_str) when that changed.
	var inputs := [unit_class, race, mount, move_type, weapon, gender, guest, team, head, colors, _anim]
	if inputs == _sprite_inputs:
		return false
	_sprite_inputs = inputs.duplicate(true)
	var name := MapSprites.sprite_of(self)
	var look := MapSprites.look_for(self)
	var made_for := "%s|%s|%s" % [name, var_to_str(look), _anim]
	if made_for == _sprite_for:
		return false
	_sprite_for = made_for
	_sprite = MapSprites.frames(name, look, _anim) if name != "" else {}
	return true


## The animation it should show: walking along a path, the way it faces in an action,
## "selected" when focused (or lifted) and able to act, else idle.
func animation() -> String:
	if moving and _walk != "":
		return _walk
	if facing != "":
		return facing
	if (focused or lifted) and not has_acted and hp > 0 and not Statuses.restricts(self, "act"):
		return "selected"
	return "idle"


func _draw() -> void:
	# The token and the marks are placeholder art for 16 px tiles, scaled up (see
	# BattleMap.LEGACY_SCALE). The token bobs; the HP and MP bars underneath stay put.
	var px := BattleMap.LEGACY_SCALE
	# A unit added or changed mid-frame (an event, reinforcements, a load) can be drawn
	# before its next _process: without this it shows the token for a frame.
	_update_sprite()
	if not _sprite.is_empty():
		_draw_sprite()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * px)
	else:
		draw_set_transform(Vector2(0, -_bob) * px, 0.0, Vector2.ONE * px)
		var body: Color = ACTED_COLOR if looks_spent() else Factions.color_of(self)
		draw_rect(Rect2(2, 1, 12, 11), body)
		draw_rect(Rect2(2, 1, 12, 11), Color.BLACK, false, 1.0)
		# Its class's icon (the marks below stay on top), or its initial if it has none.
		var icon := ClassIcon.for_class(unit_class)
		if not icon.is_empty():
			ClassIcon.paint(self, icon, Vector2(4, 3), 1.0)
		else:
			draw_string(ThemeDB.fallback_font, Vector2(2, 10), token_letter(),
				HORIZONTAL_ALIGNMENT_CENTER, 12, 9, Color.WHITE)
	if is_lord:
		draw_rect(Rect2(5, 0, 6, 2), Color.GOLD)
	# A map sprite already shows the mount, so only the placeholder token gets the badge.
	if _sprite.is_empty() and MOVE_TYPE_BADGES.has(badge_key()):
		draw_rect(Rect2(11, 2, 2, 2), MOVE_TYPE_BADGES[badge_key()])
	if inspire_bonus > 0:
		draw_rect(Rect2(11, 5, 2, 2), INSPIRED_COLOR)
	# One dot per status, up the left edge.
	var i := 0
	for status: String in statuses:
		draw_rect(Rect2(3, 9 - 3 * i, 2, 2), Statuses.get_data(status).color)
		i += 1
	var aboard: Unit = carrying if carrying else (passengers[0] if not passengers.is_empty() else null)
	if aboard:
		# Small flag in the carried unit's color.
		var flag: Color = Factions.color_of(aboard)
		draw_rect(Rect2(3, 2, 3, 3), Color.WHITE)
		draw_rect(Rect2(3.5, 2.5, 2, 2), flag.lightened(0.3))
	if _flash > 0.0 and _sprite.is_empty():
		draw_rect(Rect2(2, 1, 12, 11), Color(HIT_FLASH_COLOR, HIT_FLASH_COLOR.a * _flash))
	draw_set_transform(Vector2.ZERO)
	# Thin bars near the tile's bottom edge, under the feet. HP: what's being drained (or
	# filled) shows in BAR_LOSS_COLOR until the bar catches up, and missing HP is dark.
	if shows_hp_bar():
		var shown := _shown_hp if _shown_hp >= 0.0 else float(hp)
		var low := minf(shown, hp) / max_hp
		var high := maxf(shown, hp) / max_hp
		_draw_bar(27, 2, 0.0, low, HP_COLOR)
		_draw_bar(27, 2, low, high, BAR_LOSS_COLOR)
		_draw_bar(27, 2, high, 1.0, Color.BLACK)
	# The MP bar keeps its place with or without the HP bar, so it doesn't jump.
	if is_caster():
		# No dark backing for MP, so spent MP doesn't read like missing HP.
		_draw_bar(29, 2, 0.0, float(mp) / max_mp, MP_COLOR if can_cast_any() else MP_EMPTY_COLOR)


## The map sprite: shadow, body (greyed once it has acted, or by a status: Petrify), and
## the hit flash over it, mirrored as its animation says (MapSprites.mirror()).
func _draw_sprite() -> void:
	var cell: int = _sprite.cell
	var src := Rect2(_frame * cell, 0, cell, cell)
	var at := Rect2(-Vector2(_sprite.tile), Vector2(cell, cell))
	MapSprites.mirror_on_tile(self, MapSprites.mirror(_sprite, _anim, team, faces))
	if _sprite.shadow:
		draw_texture_rect_region(_sprite.shadow, at, src, Color(1, 1, 1, MapSprites.SHADOW_ALPHA))
	draw_texture_rect_region(_sprite.acted if looks_spent() else _sprite.body, at, src)
	if _flash > 0.0:
		draw_texture_rect_region(_sprite.flash, at, src, Color(1, 1, 1, HIT_FLASH_COLOR.a * _flash))


## Whether it's drawn greyed: it has acted, or a status greys it (Statuses.greys).
func looks_spent() -> bool:
	return has_acted or Statuses.greys(self)


## Whether the map draws this unit's HP bar (the HP bars option). "When hurt" hides it
## at full HP, once a healing bar has finished filling up.
func shows_hp_bar() -> bool:
	match Settings.value("hp_bars"):
		"off":
			return false
		"hurt":
			var shown := _shown_hp if _shown_hp >= 0.0 else float(hp)
			return hp < max_hp or shown < max_hp
	return true


## Whether the unit has enough MP for at least one of its spells.
func can_cast_any() -> bool:
	for s in spells:
		if Spells.can_afford(self, s):
			return true
	return false


## One segment of a bar, from `from` to `to` (fractions of its width). Segments don't
## overlap, so the see-through colors don't mix.
func _draw_bar(y: float, height: float, from: float, to: float, color: Color) -> void:
	if to > from:
		draw_rect(Rect2(4 + 24.0 * from, y, 24.0 * (to - from), height), Color(color, color.a * BAR_ALPHA))
