class_name Statuses
extends RefCounted
## Status effects (design: docs/status_effects.md): temporary conditions on a unit,
## kept in Unit.statuses as {name: turns left} (-1: until cured). An active status
## is also a skill source (see Skills.sources), so it can use any skill key under
## "effects". Keys:
##
## description: shown on the status screen (also used as its skill description).
## color:       its marker on the map tile.
## duration:    default turns (-1: until cured): how many of the afflicted unit's own
##              phases it lasts. Turns go down at the end of each of them.
## tick:        at the start of its side's phase: {"damage": [min, max]}. Tick damage
##              never kills, leaving 1 HP, unless the unit is already at 1 HP.
## spares_mount: it harms the rider alone (Poison): a rider its tick kills leaves its
##              mount on the map, riderless (not under Inseparable).
## restrict:    what it can't do (see RESTRICTIONS): "move", "act" (no commands and no
##              counterattacks: it starts its phase as having acted), "magic" (spells
##              and racial attacks), "items".
## cure_on_hit: ends when the unit takes damage (popup: `cured_text`, or "<name> ended").
## no_avoid:    its Avoid is 0 (terrain and skills included).
## control:     the AI plays its turns, player units' too. "berserk": in its side's
##              phase (a player one at the end of the player phase, so it can be cured
##              first), attacking the nearest unit of any side it can reach.
##              "spooked" (a riderless mount): as Berserk if it can fight, else it bolts
##              for the map's edge (EnemyAI); a player one acts at the end of the player
##              phase, so it can be Soothed first.
## lingers:     kept when the chapter ends (others are cleared).
## greyed:      its sprite is drawn greyed, as if it had acted, from the moment it's
##              given (Petrify: stone). Its animation stops anyway, as it can't act.
## effects:     skill keys (see Skills) that apply while it lasts.
## buff:        a helpful status: immunity doesn't block it and cures don't remove it.
## ends:        "phase_start": instead of counting down, it ends at the start of its
##              side's next phase ("Until its next turn").
## stacks:      giving it again adds a stack instead of refreshing it; its "stats" and
##              "battle" effects count once per stack (Unit.status_stacks).
## weight:      how likely a random status is this one (Hexcraft; see random_pick):
##              missing or 0, it's never picked (buffs, Spooked).
## ai_value:    how much the enemy AI wants to inflict it, in damage points: a status
##              spell scores as if it dealt that much (see ai_value()). Missing or 0:
##              the AI never casts spells that only inflict it.

static var DATA := GameData.entries("statuses")

const KEYS: Array[String] = ["description", "color", "greyed", "duration", "tick", "restrict", "cure_on_hit", "cured_text",
	"no_avoid", "control", "lingers", "effects", "buff", "ends", "stacks", "ai_value", "spares_mount", "weight"]
const RESTRICTIONS: Array[String] = ["move", "act", "magic", "items"]
const TICK_KEYS: Array[String] = ["damage"]


static func get_data(status: String) -> Dictionary:
	assert(DATA.has(status), "unknown status: " + status)
	return DATA[status]


## The status as a skill (see Skills.get_data): its effects plus its description,
## with "stats" and "battle" counted `stacks` times.
static func skill_data(status: String, stacks := 1) -> Dictionary:
	var d: Dictionary = get_data(status).get("effects", {}).duplicate(true)
	d.description = get_data(status).description
	for key in ["stats", "battle"]:
		for k in d.get(key, {}):
			d[key][k] *= stacks
	return d


static func is_buff(status: String) -> bool:
	return get_data(status).get("buff", false)


## Removes `status` from `u` along with its stacks. A unit it held at the start of the
## phase (Unit.held_by_status) gets its turn back once nothing stops it acting.
static func _remove(u: Unit, status: String) -> void:
	u.statuses.erase(status)
	u.status_stacks.erase(status)
	if u.held_by_status and not restricts(u, "act"):
		u.held_by_status = false
		u.has_acted = false


## Whether one of `u`'s statuses stops it doing `what` (see RESTRICTIONS).
static func restricts(u: Unit, what: String) -> bool:
	for s: String in u.statuses:
		if get_data(s).get("restrict", []).has(what):
			return true
	# An aura can restrict too (the Magic Seal, see Skills "aura").
	return Skills.aura_restricts(u, what)


## Whether one of `u`'s statuses has the flag `key` (e.g. "no_avoid").
static func has_flag(u: Unit, key: String) -> bool:
	for s: String in u.statuses:
		if get_data(s).get(key, false):
			return true
	return false


## Whether a status (Berserk) has the AI play `u`'s turns, against every side.
static func is_berserk(u: Unit) -> bool:
	return control(u) == "berserk"


## Whether `u` is a Spooked riderless mount (see "control").
static func is_spooked(u: Unit) -> bool:
	return control(u) == "spooked"


## The "control" of a status `u` has ("berserk", "spooked"), or "".
static func control(u: Unit) -> String:
	for s: String in u.statuses:
		var c: String = get_data(s).get("control", "")
		if c != "":
			return c
	return ""


## What giving `u` this status is worth to the AI (its `ai_value`), or 0 if `u` is
## immune, already has it, or it only stops magic and `u` has nothing to cast.
static func ai_value(u: Unit, status: String) -> float:
	var d := get_data(status)
	if u.statuses.has(status) or (not is_buff(status) and Skills.is_immune(u, status)):
		return 0.0
	if d.get("restrict", []) == ["magic"] and u.attack_spells().is_empty():
		return 0.0
	return float(d.get("ai_value", 0))


## `u` took damage: ends its cure_on_hit statuses (Sleep), with a popup each.
static func on_damaged(u: Unit) -> void:
	for s: String in u.statuses.keys():
		if get_data(s).get("cure_on_hit", false):
			_remove(u, s)
			u.popup(get_data(s).get("cured_text", s + " ended"), Color.LIGHT_GRAY, 10.0)
	u.queue_redraw()


## "3 turns", "1 turn", "Until cured" or (for `status` with "ends") "Until its next turn".
static func duration_text(turns: int, status := "") -> String:
	if status != "" and get_data(status).get("ends", "") == "phase_start":
		return TranslationServer.translate("Until its next turn")
	if turns < 0:
		return TranslationServer.translate("Until cured")
	return TranslationServer.translate_plural("%d turn", "%d turns", turns) % turns


## Inflicts `status` on `u` for `turns` (its default duration when 0). Again on a unit
## that has it: refreshes it to the longer of the two, or adds a stack. Returns false
## if `u` is immune (never to buffs).
static func inflict(u: Unit, status: String, turns := 0) -> bool:
	if not is_buff(status) and Skills.is_immune(u, status):
		return false
	if turns == 0:
		turns = get_data(status).duration
	var current: int = u.statuses.get(status, 0)
	if get_data(status).get("stacks", false) and u.statuses.has(status):
		u.status_stacks[status] = u.status_stacks.get(status, 1) + 1
	if current < 0 or turns < 0:
		u.statuses[status] = -1
	else:
		u.statuses[status] = maxi(current, turns)
	u.queue_redraw()
	return true


## Whether one of `u`'s statuses greys its sprite ("greyed").
static func greys(u: Unit) -> bool:
	for s: String in u.statuses:
		if get_data(s).get("greyed", false):
			return true
	return false


## Removes `status` from `u`; with no status, every status but buffs (and lingering
## ones too, unless `lingering`). Returns what was cured.
static func cure(u: Unit, status := "", lingering := true) -> Array[String]:
	var cured: Array[String] = []
	for s: String in u.statuses.keys():
		var all_of_them: bool = status == "" and not is_buff(s) and (lingering or not get_data(s).get("lingers", false))
		if all_of_them or s == status:
			cured.append(s)
			_remove(u, s)
	u.queue_redraw()
	return cured


## HP `u` loses to its statuses' ticks this phase start (already capped so it only
## kills a unit at 1 HP).
static func tick_damage(u: Unit) -> int:
	var total := 0
	for s: String in u.statuses:
		var dmg: Array = get_data(s).get("tick", {}).get("damage", [0, 0])
		total += randi_range(dmg[0], dmg[1])
	if total <= 0:
		return 0
	return 1 if u.hp <= 1 else mini(total, u.hp - 1)


## Whether every status of `u`'s that ticks harms the rider alone ("spares_mount"), so
## a tick that kills it leaves its mount.
static func ticks_spare_mount(u: Unit) -> bool:
	return u.statuses.keys().all(func(s: String) -> bool:
		return not get_data(s).has("tick") or get_data(s).get("spares_mount", false))


## Counts down every status by one turn; returns the ones that ran out (removed).
## Statuses that end at the start of a phase don't count down (see end_at_phase_start).
static func count_down(u: Unit) -> Array[String]:
	var ended: Array[String] = []
	for s: String in u.statuses.keys():
		if u.statuses[s] < 0 or get_data(s).get("ends", "") == "phase_start":
			continue
		u.statuses[s] -= 1
		if u.statuses[s] <= 0:
			_remove(u, s)
			ended.append(s)
	u.queue_redraw()
	return ended


## Start of `u`'s side's phase: its "ends": "phase_start" statuses end. Returns them.
static func end_at_phase_start(u: Unit) -> Array[String]:
	var ended: Array[String] = []
	for s: String in u.statuses.keys():
		if get_data(s).get("ends", "") == "phase_start":
			_remove(u, s)
			ended.append(s)
	u.queue_redraw()
	return ended


## End of a chapter: only lingering statuses carry over.
static func clear_for_next_map(u: Unit) -> void:
	for s: String in u.statuses.keys():
		if not get_data(s).get("lingers", false):
			_remove(u, s)


## Problems in DATA (unknown keys, bad effects); empty when it's fine.
## A random status, weighted by "weight" (statuses without one never come up); ""
## if none has a weight.
static func random_pick() -> String:
	var total := 0
	for s: String in DATA:
		total += int(DATA[s].get("weight", 0))
	if total <= 0:
		return ""
	var roll := randi_range(0, total - 1)
	for s: String in DATA:
		roll -= int(DATA[s].get("weight", 0))
		if roll < 0:
			return s
	return ""


static func validate() -> Array[String]:
	var problems: Array[String] = []
	for s: String in DATA:
		var d: Dictionary = DATA[s]
		for key: String in d:
			if not KEYS.has(key):
				problems.append("%s: unknown key %s" % [s, key])
		for key: String in ["description", "color", "duration"]:
			if not d.has(key):
				problems.append("%s: no %s" % [s, key])
		for r: String in d.get("restrict", []):
			if not RESTRICTIONS.has(r):
				problems.append("%s: unknown restriction %s" % [s, r])
		if d.get("ends", "phase_start") != "phase_start":
			problems.append("%s: unknown ends %s" % [s, d.ends])
		for key: String in d.get("tick", {}):
			if not TICK_KEYS.has(key):
				problems.append("%s: unknown tick key %s" % [s, key])
		if Skills.DATA.has(s):
			problems.append("%s: also a skill name" % s)
		for p in Skills.problems_in(s, skill_data(s)):
			problems.append("%s (effects)" % p)
	return problems
