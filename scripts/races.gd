class_name Races
extends RefCounted
## Races: a per-unit trait (roster "race", default "Human"), independent of class.
## Design and lore notes: docs/races.md.
##
## tags:       effectiveness tags added to the class's (see Unit.tags, Combat.TAG_TRAITS).
## skills:     racial traits (see Skills): EXP bonus, regeneration, immunities, the
##             body skills for movement and build (Winged, Equine, Stone Body...) and
##             the ones that add elemental tags (Reptilian, Undead).
## banned:     classes it can't take: "mounted", a move type, or a class id ("Rogue").
## only:       move types of the only classes it can take.
## caps:       changes to the class's stat caps: {"hp": 5, "agi": -3}.
## growths:    changes to the unit's growth rates (%): {"str": 5}.
## gender_ratio: odds of each hidden gender for units without one in their roster:
##             {"female": 70, "male": 30} (default 50:50). "none": no gender.
## colors:     the pools a unit's colors are rolled from (see roll_colors): {"skin": [...],
##             "hair": [...], "eye": [...], "wings": [...]}, color names (ramps in
##             map_sprite_ramps.cfg and portrait_ramps.cfg; wings only have map sprite
##             ramps). A name listed twice is twice as likely. "hair": ["skin"]: the hair
##             is the skin's color (Stoneborn: carved hair), so every skin name needs a
##             hair ramp too. "wings" only for races with wings (Wings@race layers).

static var DATA := GameData.entries("races")
static var _species_races := {}

## Classes with terrain skills (scouts, climbers, swimmers) count as foot classes.
const FOOT_MOVES: Array[String] = ["foot"]

## Movement types by priority: the class (or the mount, for a mounted unit) and the
## unit's body skills each propose one, and the highest wins (see winning_move).
const MOVE_PRIORITY := {"spirit": 5, "ship": 4, "horse": 3, "drake": 3, "camel": 3, "flying": 2, "heavy": 1, "foot": 0,
	"mermaid": 0}

const DEFAULT_GENDER_RATIO := {"male": 50, "female": 50}

## A unit's colors (Unit.colors): color names its map sprite, portrait and battle sprite
## are painted with.
const COLOR_KEYS: Array[String] = ["skin", "hair", "eye_l", "eye_r", "wings"]
## Odds that a unit whose eyes are rolled gets two different eye colors.
const ODD_EYES_CHANCE := 0.05


## Whether `race` is a mount species rather than an entry of DATA: a creature in a
## creature class (Classes "creature") has its species as its race.
static func is_species(race: String) -> bool:
	return not DATA.has(race) and Mounts.SPECIES.has(race)


static func exists(race: String) -> bool:
	return DATA.has(race) or Mounts.SPECIES.has(race)


static func get_data(race: String) -> Dictionary:
	if is_species(race):
		return _species_race(race)
	assert(DATA.has(race), "unknown race: " + race)
	return DATA[race]


## What species `species` gives as a race. Kept out of DATA, so nothing that lists the
## races offers them.
static func _species_race(species: String) -> Dictionary:
	if not _species_races.has(species):
		var data := Mounts.species_data(species)
		var race := {"skills": data.get("skills", []), "tags": data.get("tags", []),
			"description": data.get("description", data.family)}
		if data.has("gender_ratio"):
			race["gender_ratio"] = data.gender_ratio
		_species_races[species] = race
	return _species_races[species]


## Whether a unit of `race` can take `class_id`.
static func allows(race: String, class_id: String) -> bool:
	var r := get_data(race)
	var c := Classes.get_data(class_id)
	if r.has("only") and not r.only.has(c.move):
		return false
	for ban: String in r.get("banned", []):
		if (ban == "mounted" and Classes.is_mounted(class_id)) or ban == c.move or ban == class_id:
			return false
	return true


## The movement that wins among `proposals` (the class's or mount's first, then the
## skills'): the highest in MOVE_PRIORITY. On a tie the later one wins, so a skill
## beats a class of the same rank (a Naga Footman swims).
static func winning_move(proposals: Array) -> String:
	var best: String = proposals[0]
	for move: String in proposals:
		if MOVE_PRIORITY[move] >= MOVE_PRIORITY[best]:
			best = move
	return best


## Movement type for an unmounted unit of `race` in `class_id`, from its race's skills
## alone (a unit's own skills can add more: see Unit.set_class).
static func move_type(race: String, class_id: String) -> String:
	var proposals: Array = [Classes.get_data(class_id).move]
	for skill: String in get_data(race).get("skills", []):
		if Skills.get_data(skill).has("move"):
			proposals.append(Skills.get_data(skill).move)
	return winning_move(proposals)


## The race's change to a stat cap (keys as in Experience.STATS).
static func cap_change(race: String, stat: String) -> int:
	return get_data(race).get("caps", {}).get(stat, 0)


## The race's change to a growth rate.
static func growth_change(race: String, stat: String) -> int:
	return get_data(race).get("growths", {}).get(stat, 0)


## A random hidden gender for a unit of `race`, by its gender_ratio.
static func roll_gender(race: String) -> String:
	return pick_gender(get_data(race).get("gender_ratio", DEFAULT_GENDER_RATIO))


## A gender picked by `ratio` ({gender: weight}). Mounts roll theirs this way too.
static func pick_gender(ratio: Dictionary) -> String:
	var total := 0
	for g in ratio:
		total += ratio[g]
	var pick := randi_range(1, total)
	for g: String in ratio:
		pick -= ratio[g]
		if pick <= 0:
			return g
	return ratio.keys()[-1]


## A unit's colors (COLOR_KEYS): what `given` sets (a roster's "colors"; "eye" sets both
## eyes), the rest picked from the race's pools. Eyes are a pair: set either one and the
## other matches; rolled, they differ ODD_EYES_CHANCE of the time. An empty pool gives ""
## (the art's own colors). A species has no skin or hair: its colors are a mount's.
static func roll_colors(race: String, given := {}) -> Dictionary:
	if is_species(race):
		var body := Mounts.roll_colors(race, given)
		for key in COLOR_KEYS:
			body[key] = ""
		return body
	var pools: Dictionary = get_data(race).get("colors", {})
	var colors := {"skin": given.get("skin", pick_color(pools.get("skin", [])))}
	colors["wings"] = given.get("wings", pick_color(pools.get("wings", [])))
	var matching: bool = pools.get("hair", []) == ["skin"]
	colors["hair"] = given.get("hair", colors.skin if matching else pick_color(pools.get("hair", [])))
	var eye: String = given.get("eye", "")
	if eye != "" or given.has("eye_l") or given.has("eye_r"):
		colors["eye_l"] = given.get("eye_l", eye if eye != "" else given.get("eye_r"))
		colors["eye_r"] = given.get("eye_r", eye if eye != "" else given.get("eye_l"))
		return colors
	var eyes: Array = pools.get("eye", [])
	colors["eye_l"] = pick_color(eyes)
	colors["eye_r"] = colors.eye_l
	var others := eyes.filter(func(c: String) -> bool: return c != colors.eye_l)
	if not others.is_empty() and randf() < ODD_EYES_CHANCE:
		colors["eye_r"] = pick_color(others)
	return colors


## A random name from a color pool, or "" if it's empty.
static func pick_color(pool: Array) -> String:
	return pool.pick_random() if not pool.is_empty() else ""
