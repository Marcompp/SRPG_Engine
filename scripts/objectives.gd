class_name Objectives
extends RefCounted
## Map objectives. A level's "objective" dictionary (default {"type": "rout"}):
##   {"type": "rout"}                               defeat every enemy
##   {"type": "boss", "boss": "Name"}               defeat the named enemy
##   {"type": "seize", "cell": Vector2i}            the Lord uses Seize on that tile
##   {"type": "survive", "turns": N}                still standing when turn N ends
##   {"type": "defend", "turns": N, "cell": Vector2i} as survive, but an enemy on the cell loses
##   {"type": "escape", "cells": [Vector2i, ...]}   the Lord uses Escape on an exit tile
## Any type can add "text": the victory text in full, instead of the generated one
## (see victory_text), and "turn_limit": N: losing when turn N ends without a win (N turns to
## do it, shown as "Turn 3 / N").
## Any type can add "protect": ["Name", ...]: losing if one of those units falls
## (green allies or neutrals to keep alive; units that haven't arrived yet count as fine), and "caught_by": a side key ("neutral",
## "yellow"...): losing if a unit of that side is ever next to the player's Lord (the
## Royal Guard catching a runaway princess; see the "pursuer" AI preset). The danger
## zone shows where they could catch it. And "getaway": {"unit": "Name", "cells":
## [Vector2i, ...]}: losing if that unit reaches one of the cells (a thief escaping
## with the loot; the cells are marked on the map).
## Losing a Lord always loses (when the side has one: see has_lord; without one,
## losing every unit does). Routing the enemy also wins every type except
## seize and escape (as in Fire Emblem, those need the Lord's command), unless the
## objective says "rout": false (a siege whose waves come later: an empty map at the
## start isn't a win).

const DEFAULT := {"type": "rout"}


static func of(level: Dictionary) -> Dictionary:
	var obj = level.get("objective", DEFAULT)
	return obj if obj is Dictionary else DEFAULT


## Translated: the goal in full. A level's objective can word the goal with "text"
## (e.g. "Seize the gatehouse with Rosalind", no period); else it's made from the objective, naming the
## Leader and the seized tile's terrain from `level` (without one: "your Leader", "the
## marked tile"). A "turn_limit" adds "within X turns".
static func victory_text(obj: Dictionary, level := {}) -> String:
	var leader := leader_name(level)
	var text: String
	match obj.type if not obj.has("text") else "text":
		"text":
			text = TranslationServer.translate(obj.text)
		"boss":
			text = TranslationServer.translate("Defeat %s") % obj.boss
		"seize":
			var tile := _terrain_name(level, obj.cell)
			if tile != "" and leader != "":
				text = TranslationServer.translate("Seize the {tile} with {leader}").format({"tile": tile, "leader": leader})
			else:
				text = TranslationServer.translate("Seize the marked tile with your Leader")
		"survive":
			text = TranslationServer.translate_plural("Survive for %d turn", "Survive for %d turns", obj.turns) % obj.turns
		"defend":
			text = TranslationServer.translate_plural("Defend for %d turn", "Defend for %d turns", obj.turns) % obj.turns
		"escape":
			text = TranslationServer.translate("Escape with {leader}").format({"leader": leader}) if leader != "" 				else TranslationServer.translate("Escape with your Leader")
		_:
			text = TranslationServer.translate("Defeat every enemy")
	if obj.has("turn_limit"):
		text = TranslationServer.translate_plural("{goal} within %d turn", "{goal} within %d turns",
			obj.turn_limit).format({"goal": text}) % obj.turn_limit
	return text + "."


## Translated: the goal in a few words, for the objective window on the map.
static func short_text(obj: Dictionary) -> String:
	match obj.type:
		"boss":
			return TranslationServer.translate("Defeat %s") % obj.boss
		"seize":
			return TranslationServer.translate("Seize the tile")
		"survive":
			return TranslationServer.translate("Survive")
		"defend":
			return TranslationServer.translate("Defend the tile")
		"escape":
			return TranslationServer.translate("Escape")
	return TranslationServer.translate("Rout the enemy")


## Translated: each way to lose, a sentence without its period. The Leader is named
## from `level` (without one: "Your Leader"); an army without a Leader (has_lord) loses
## when every unit falls instead. An empty `level`: the army has a Leader.
static func defeat_lines(obj: Dictionary, level := {}) -> Array[String]:
	var lines: Array[String] = []
	if level.is_empty() or has_lord(level):
		var leader := leader_name(level)
		lines.append(TranslationServer.translate("{unit} falls").format({"unit": leader}) if leader != ""
			else TranslationServer.translate("Your Leader falls"))
	else:
		lines.append(TranslationServer.translate("All your units fall"))
	if obj.type == "defend":
		lines.append(TranslationServer.translate("An enemy reaches the marked tile"))
	if obj.has("turn_limit"):
		lines.append(TranslationServer.translate("Turn {turn} ends").format({"turn": obj.turn_limit}))
	for unit_name: String in obj.get("protect", []):
		lines.append(TranslationServer.translate("{unit} falls").format({"unit": unit_name}))
	if obj.has("getaway"):
		lines.append(TranslationServer.translate("{unit} gets away").format({"unit": obj.getaway.unit}))
	if obj.has("caught_by"):
		lines.append(TranslationServer.translate("A {side} unit gets next to your Leader").format({
			"side": TranslationServer.translate(Factions.NAMES[Factions.from_key(obj.caught_by)])}))
	return lines


## Translated: defeat_lines as one paragraph of sentences.
static func defeat_text(obj: Dictionary, level := {}) -> String:
	return ". ".join(defeat_lines(obj, level)) + "."


## Translated: how far along the goal is, in a few words, or "": the foes left on a
## rout, the turns left (this one included) on survive and defend.
static func progress_text(obj: Dictionary, battle: Battle) -> String:
	match obj.type:
		"rout":
			var left := battle.foes_left(Unit.Team.PLAYER).filter(
				func(u: Unit) -> bool: return not Statuses.is_spooked(u)).size()
			return TranslationServer.translate_plural("%d enemy left", "%d enemies left", left) % left
		"survive", "defend":
			var left := maxi(obj.turns - battle.turn + 1, 0)
			return TranslationServer.translate_plural("%d turn left", "%d turns left", left) % left
	return ""


## The name of the player's Leader on `level`: its "leaders" entry for the player
## ({"player": "Name"}), else the army's Lord (the campaign's, on a chapter with
## deploy cells), else "".
static func leader_name(level: Dictionary) -> String:
	var named: String = level.get("leaders", {}).get("player", "")
	if named != "":
		return named
	if level.is_empty():
		return ""
	if level.has("deploy"):
		for d: Dictionary in Campaign.army:
			if d.is_lord:
				return d.unit_name
		return ""
	for d: Dictionary in level.get("players", []):
		if d.get("lord", false):
			return d.get("name", "")
	return ""


## The translated name of the terrain at `cell` on the level as it starts, or "".
static func _terrain_name(level: Dictionary, cell: Vector2i) -> String:
	var layout: Array = level.get("layout", [])
	if cell.y >= layout.size() or cell.x >= String(layout[cell.y]).length():
		return ""
	var terrain: Dictionary = BattleMap.TERRAIN.get(layout[cell.y][cell.x], {})
	return TranslationServer.translate(terrain.get("name", ""))


## Cells the map marks for the objective (seize tile, defended tile, exits).
static func marked_cells(obj: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	match obj.type:
		"seize", "defend":
			result.append(obj.cell)
		"escape":
			result.assign(obj.cells)
	if obj.has("getaway"):
		result.append_array(obj.getaway.cells)
	return result


## Whether `u` could Seize from where it stands.
static func can_seize(obj: Dictionary, u: Unit) -> bool:
	return obj.type == "seize" and u.is_lord and u.cell == obj.cell


static func can_escape(obj: Dictionary, u: Unit) -> bool:
	return obj.type == "escape" and obj.cells.has(u.cell)


## "victory", "defeat" or "" for the battle's current state. `turn_over` is true
## right after an enemy phase ends (when survive/defend count a turn as done, and a
## turn limit runs out). An event's @win or @lose decides it outright.
static func result(battle: Battle, turn_over := false) -> String:
	var level := Levels.get_level(Levels.selected)
	var obj := of(level)
	if battle.forced_result != "":
		return battle.forced_result
	if has_lord(level):
		if not _lord_alive(battle):
			return "defeat"
	elif not _army_alive(battle):
		return "defeat"
	for unit_name: String in obj.get("protect", []):
		if battle.fallen_names.has(unit_name):
			return "defeat"
	if obj.type == "defend":
		for e in battle.threats_to(Unit.Team.PLAYER):
			if e.cell == obj.cell:
				return "defeat"
	if obj.has("caught_by") and is_caught(battle, obj):
		return "defeat"
	if obj.has("getaway"):
		for u in battle.units():
			if u.unit_name == obj.getaway.unit and obj.getaway.cells.has(u.cell):
				return "defeat"
	if battle.objective_done:
		return "victory"
	# Every unit hostile to the player: red, purple, provoked yellow (see Factions); not
	# Spooked mounts, which have nobody to fight for, nor scenery (Battle.foes_left).
	var routed: bool = obj.get("rout", true) and not _foe_standing(battle)
	match obj.type:
		"seize", "escape":
			pass
		"boss":
			if routed or not battle.all_units().any(
					func(u: Unit) -> bool: return u.team != Unit.Team.PLAYER and u.unit_name == obj.boss):
				return "victory"
		"survive", "defend":
			if routed or (turn_over and battle.turn >= obj.turns):
				return "victory"
		_:
			if routed:
				return "victory"
	if obj.has("turn_limit") and turn_over and battle.turn >= obj.turn_limit:
		return "defeat"
	return ""


## Whether any of Battle.foes_left(PLAYER) isn't a Spooked mount: the map isn't routed.
## Stops at the first one, as this runs after every move (skills are slow to ask about).
static func _foe_standing(battle: Battle) -> bool:
	for u in battle.units():
		if Factions.hostile(u.team, Unit.Team.PLAYER) and not Statuses.is_spooked(u) \
				and not Skills.flag(u, "unselectable") and Battle.is_targetable(u):
			return true
	return false


## Whether a unit of the "caught_by" side stands next to a player Lord on the map. A
## sleeping one (AI "wake", or a status that stops it acting) catches nobody, nor
## does one still waking up (AI "wake_delay").
static func is_caught(battle: Battle, obj: Dictionary) -> bool:
	return not catch(battle, obj).is_empty()


## [catcher, Lord] for the first catch on the map (see is_caught), or [].
static func catch(battle: Battle, obj: Dictionary) -> Array[Unit]:
	for u in catchers(battle, obj):
		if EnemyAI.is_asleep(u) or EnemyAI.is_waking(u) or Statuses.restricts(u, "act"):
			continue
		for lord in battle.units_of(Unit.Team.PLAYER):
			if lord.is_lord and BattleMap.distance(u.cell, lord.cell) == 1:
				return [u, lord]
	return []


## The units of the objective's "caught_by" side (none without one).
static func catchers(battle: Battle, obj: Dictionary) -> Array[Unit]:
	var result: Array[Unit] = []
	if obj.has("caught_by"):
		result = battle.units_of(Factions.from_key(obj.caught_by))
	return result


## Whether the player's side has a Lord on `level`: in the campaign's army (a chapter),
## else in the level's own players. A side can have none (Ragefest's mercenaries, a
## band of equals): no Lord's fall loses, and nobody can Seize, Escape or be caught, so
## its chapters don't use those objectives (the data tests check).
static func has_lord(level: Dictionary) -> bool:
	if level.has("deploy"):
		return Campaign.army.any(func(d): return d.is_lord)
	return level.get("players", []).any(func(d): return d.get("lord", false))


## A carried or escaped Lord is still alive, so this looks past units().
static func _lord_alive(battle: Battle) -> bool:
	return _player_alive(battle, func(u: Unit) -> bool: return u.is_lord)


## Whether any of the player's own units (not guests) still lives, carried or escaped.
static func _army_alive(battle: Battle) -> bool:
	return _player_alive(battle, func(u: Unit) -> bool: return not u.guest)


static func _player_alive(battle: Battle, which: Callable) -> bool:
	for u in battle.units_root.get_children():
		if u is Unit and u.hp > 0 and u.team == Unit.Team.PLAYER and which.call(u):
			return true
	return false
