class_name BattleMap
extends Node2D
## Terrain grid, pathfinding and range highlights.

const TILE := 32
## The placeholder art (terrain doodles, objects, unit tokens, cursor, map markers) was
## drawn for 16 px tiles. It keeps those coordinates, in LEGACY_TILE cells, and is drawn
## scaled up by LEGACY_SCALE until real 32 px art replaces it.
const LEGACY_TILE := 16
const LEGACY_SCALE := TILE / 16.0
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

## Movement types (a class's "move"): what the unit is: foot (most units), heavy
## (armor), horse, drake (mounted on a drake: easy on hills, mountains and sand, as
## slow as a horse in forests), camel (very fast on sand and dunes, otherwise a horse),
## mermaid (aquatic), ship (seafaring), flying, spirit. A unit's race
## can override its class's move type (see Races). Terrain specialties (Swimming,
## Climbing, Forester) are skills with "terrain_ratios" (see Skills, unit_cost()).
const MOVE_TYPES: Array[String] = ["foot", "heavy", "horse", "drake", "camel", "mermaid", "ship", "flying", "spirit"]
## Move types that get no DEF/AVO from terrain (they pass over it).
const NO_TERRAIN_BONUS: Array[String] = ["flying", "spirit"]
const IMPASSABLE := -1.0

## Terrain: DEF/AVO bonuses, `heal` and `mp_heal` (fractions of max HP and MP restored
## at the start of the occupant's phase) and `cost`: MOV spent to enter, by move type. "*" is the cost for
## every type not listed; -1 = impassable. Fliers pay 1 wherever they aren't listed,
## and spirits always pay 1 (see cost_for()).
## `breakable`: {"hp", "becomes", "bridge"} for tiles that can be broken; `tags`:
## effectiveness tags breakable tiles take damage by (tile_tags).
static var TERRAIN := GameData.entries("terrain")

## Water a fallen trunk can bridge, and how many tiles of it.
const BRIDGEABLE: Array[String] = ["~", "L"]
const BRIDGE_LENGTH := 3


## MOV a unit of `move_type` spends entering terrain `key` (-1 = impassable).
static func cost_for(key: String, move_type: String) -> float:
	if move_type == "spirit":
		return 1.0
	var cost: Dictionary = TERRAIN[key].cost
	if cost.has(move_type):
		return cost[move_type]
	if move_type == "flying":
		return 1.0
	return cost["*"]

const MOVE_COLOR := Color(0.3, 0.5, 1.0, 0.5)
const ATTACK_COLOR := Color(1.0, 0.25, 0.25, 0.45)
const SUPPORT_COLOR := Color(0.3, 1.0, 0.4, 0.4)
## Status-only spells (Sleep, Silence...): yellow, since purple is the danger zone.
const STATUS_COLOR := Color(1.0, 0.85, 0.15, 0.45)
const AREA_COLOR := Color(1.0, 0.6, 0.1, 0.55)
const DANGER_COLOR := Color(0.6, 0.1, 0.75, 0.3)
const DANGER_EDGE_COLOR := Color(0.85, 0.3, 1.0, 0.9)
const MARKED_COLOR := Color(0.9, 0.1, 0.1, 0.3)
const MARKED_EDGE_COLOR := Color(1.0, 0.35, 0.35, 0.95)
const ARROW_COLOR := Color(1.0, 0.85, 0.25, 0.95)
const DEPLOY_COLOR := Color(0.4, 0.85, 1.0, 0.25)
const DEPLOY_EDGE_COLOR := Color(0.55, 0.9, 1.0, 0.95)
## A light wave that sweeps diagonally across the range highlights, like GBA Fire
## Emblem's shimmering move tiles. Peak alpha, and the wave's speed and wavelength.
const SHIMMER_ALPHA := 0.16
const SHIMMER_SPEED := 4.0
const SHIMMER_SPREAD := 0.6

var cols := 0
var rows := 0
## Remaining HP of breakable tiles (cracked walls, doors...), by cell.
var tile_hp := {}
## The map's "tile_hp": {terrain key: HP} over the terrain's own (see max_tile_hp).
var tile_hp_overrides := {}
## The units on the map (Battle.units), for those that count as breakable terrain
## (Skills "as_terrain"; see terrain_unit_at). Unset: none.
var field := Callable()
## Live terrain: starts as the level's layout and can be changed by spells (see set_terrain).
var grid: Array[String] = []
var move_cells: Array = []
var attack_cells: Array = []
var support_cells: Array = []
var status_cells: Array = []
var area_cells: Array = []
## Threat overlays, drawn under the other highlights: every enemy (purple,
## toggled by the player) and the enemies the player has marked (red).
var danger_cells: Dictionary = {}:
	set(value):
		danger_cells = value
		queue_redraw()
var marked_cells: Dictionary = {}:
	set(value):
		marked_cells = value
		queue_redraw()
## Check Map (formation): the chapter's deploy cells, and the cell of the unit
## picked up to move (outlined), or (-1, -1).
var deploy_cells: Dictionary = {}:
	set(value):
		deploy_cells = value
		queue_redraw()
var held_cell := Vector2i(-1, -1):
	set(value):
		held_cell = value
		queue_redraw()
## Planned movement path for the selected unit, start cell first.
var arrow_path: Array[Vector2i] = []:
	set(value):
		arrow_path = value
		queue_redraw()
## Map objects from the level's "objects": dictionaries with "type" ("village",
## "chest", "shop" or "ranch"), "cell", "item" and/or "gold" (the reward; see
## docs/economy.md), "stock" (a shop's entries, see Shop, copied here to count down as
## they sell; a ranch's offers, rolled here from its spec, see Ranch), "keeper" (a
## shop's, see Shop), "loot_gold" (a village's gold for a player's Loot)
## and "state": "intact", "visited" (village a player visited), "looted" (village
## destroyed by Loot) or "opened" (chest).
var objects: Array = []
## Objective tiles to outline (see Objectives.marked_cells) and the objective type.
var objective_cells: Array[Vector2i] = []
var objective_type := ""
## Cells a fleeing unit must not reach (objective "getaway"), outlined in red.
var getaway_cells: Array = []
## Draws the shimmer on top of the highlights. Its own layer, so the shimmer
## doesn't redraw the whole map every frame.
var _shimmer: Node2D


func _ready() -> void:
	_shimmer = Node2D.new()
	_shimmer.draw.connect(_draw_shimmer)
	add_child(_shimmer)


func _process(_delta: float) -> void:
	if not (move_cells.is_empty() and attack_cells.is_empty() and support_cells.is_empty() and status_cells.is_empty()):
		_shimmer.queue_redraw()


func _draw_shimmer() -> void:
	var t := Time.get_ticks_msec() / 1000.0 * SHIMMER_SPEED
	for cells in [move_cells, attack_cells, support_cells, status_cells]:
		for c: Vector2i in cells:
			var a := SHIMMER_ALPHA * (0.5 + 0.5 * sin(t - (c.x + c.y) * SHIMMER_SPREAD))
			_shimmer.draw_rect(Rect2(Vector2(c * TILE), Vector2(TILE, TILE)), Color(1, 1, 1, a))


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## `hp`: a map's "tile_hp", {terrain key: HP} over the terrain's own breakable HP.
func load_layout(layout: Array, hp := {}) -> void:
	grid.assign(layout)
	rows = grid.size()
	cols = grid[0].length()
	tile_hp.clear()
	tile_hp_overrides = hp
	for y in rows:
		for x in cols:
			if not breakable_info(Vector2i(x, y)).is_empty():
				tile_hp[Vector2i(x, y)] = max_tile_hp(Vector2i(x, y))
	queue_redraw()


## Cells with something breakable on them, for Break, spells and the AI: breakable
## tiles, and units that count as terrain (terrain_units). Every breakable thing is
## found through here, breakable_hp(), breakable_name() and tile_tags(); only saving
## and loading read tile_hp itself.
func breakable_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(tile_hp.keys())
	for u in terrain_units():
		if not result.has(u.cell):
			result.append(u.cell)
	return result


## HP left of what's breakable at `cell`, or -1 for nothing. A unit that counts as
## terrain stands for its tile.
func breakable_hp(cell: Vector2i) -> int:
	var u := terrain_unit_at(cell)
	return u.hp if u else tile_hp.get(cell, -1)


## What's breakable at `cell`, by name (popups and forecasts).
func breakable_name(cell: Vector2i) -> String:
	var u := terrain_unit_at(cell)
	return u.display_name() if u else terrain_at(cell).name


## Units on the map that count as breakable terrain (Skills "as_terrain").
func terrain_units() -> Array[Unit]:
	var result: Array[Unit] = []
	if field.is_valid():
		for u: Unit in field.call():
			if Skills.flag(u, "as_terrain"):
				result.append(u)
	return result


## The unit counting as breakable terrain on `cell`, or null.
func terrain_unit_at(cell: Vector2i) -> Unit:
	# terrain_units() on `cell`, cell first: skills are slow to ask about every unit.
	if field.is_valid():
		for u: Unit in field.call():
			if u.cell == cell and Skills.flag(u, "as_terrain"):
				return u
	return null


## A breakable tile's full HP: the map's override for its terrain, or the terrain's own.
func max_tile_hp(cell: Vector2i) -> int:
	var u := terrain_unit_at(cell)
	if u:
		return u.max_hp
	if breakable_info(cell).is_empty():
		return 0
	return tile_hp_overrides.get(terrain_key(cell), breakable_info(cell).hp)


## A breakable tile's effectiveness tags (terrain "tags"): a wooden door is weak to
## axes and fire, as a unit with that tag would be (Combat.tile_multiplier). A unit
## that counts as terrain has its own tags.
func tile_tags(cell: Vector2i) -> Array:
	var u := terrain_unit_at(cell)
	if u:
		return u.tags
	return terrain_at(cell).get("tags", []) if in_bounds(cell) else []


## {"hp", "becomes", ...} for a breakable tile, or {}.
func breakable_info(cell: Vector2i) -> Dictionary:
	if not in_bounds(cell):
		return {}
	return terrain_at(cell).get("breakable", {})


func is_door(cell: Vector2i) -> bool:
	return in_bounds(cell) and terrain_at(cell).get("door", false)


## Damages a breakable tile; returns true if that broke it.
func damage_tile(cell: Vector2i, amount: int, from: Vector2i) -> bool:
	tile_hp[cell] = maxi(0, tile_hp.get(cell, 0) - amount)
	queue_redraw()
	if tile_hp[cell] > 0:
		return false
	break_tile(cell, from)
	return true


## Turns a breakable tile into what it becomes. A trunk falls into the water: away
## from `from` (the breaker's cell) if there's water that way, otherwise toward the
## first side that has some, bridging up to BRIDGE_LENGTH tiles.
func break_tile(cell: Vector2i, from: Vector2i) -> void:
	var info := breakable_info(cell)
	set_terrain(cell, info.becomes)
	if info.get("bridge", false):
		var delta := cell - from
		var away := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
		var dirs: Array[Vector2i] = [away]
		dirs.append_array(DIRS)
		for d in dirs:
			if d != Vector2i.ZERO and BRIDGEABLE.has(_key_or_empty(cell + d)):
				var c := cell + d
				for i in BRIDGE_LENGTH:
					if not BRIDGEABLE.has(_key_or_empty(c)):
						break
					set_terrain(c, "B")
					c += d
				break


func _key_or_empty(cell: Vector2i) -> String:
	return terrain_key(cell) if in_bounds(cell) else ""


func load_objects(list: Array, objective: Dictionary) -> void:
	objects = []
	for o in list:
		var copy: Dictionary = o.duplicate()
		copy["state"] = copy.get("state", "intact")
		if copy.get("type", "") == "ranch" and not copy.has("stock"):
			copy["stock"] = Ranch.roll(copy)
		elif copy.get("type", "") == "shop":
			copy["stock"] = Shop.entries(copy.get("stock", []))  # its own, to sell from
		objects.append(copy)
	objective_type = objective.type
	objective_cells = Objectives.marked_cells(objective)
	getaway_cells = objective.get("getaway", {}).get("cells", [])
	queue_redraw()


## The map object on `cell`, or {} if there's none.
func object_at(cell: Vector2i) -> Dictionary:
	for o in objects:
		if o.cell == cell:
			return o
	return {}


## Villages not yet visited or looted, and chests not yet opened (not shops or ranches).
func lootable_objects() -> Array:
	return objects.filter(func(o): return o.state == "intact" and o.type != "shop" and o.type != "ranch")


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func terrain_at(cell: Vector2i) -> Dictionary:
	return TERRAIN[grid[cell.y][cell.x]]


func terrain_key(cell: Vector2i) -> String:
	return grid[cell.y][cell.x]


## Changes a tile's terrain (e.g. Earth Spike raising a mountain).
func set_terrain(cell: Vector2i, key: String) -> void:
	var row := grid[cell.y]
	grid[cell.y] = row.substr(0, cell.x) + key + row.substr(cell.x + 1)
	tile_hp.erase(cell)
	if TERRAIN[key].has("breakable"):
		tile_hp[cell] = max_tile_hp(cell)
	queue_redraw()


## Cost to enter `cell` for a unit of `move_type` (-1 = impassable or off the map).
func move_cost(cell: Vector2i, move_type := "foot") -> float:
	if not in_bounds(cell):
		return IMPASSABLE
	return cost_for(terrain_key(cell), move_type)


func terrain_def(cell: Vector2i) -> int:
	return terrain_at(cell).def


func terrain_avoid(cell: Vector2i) -> int:
	return terrain_at(cell).avo


## Terrain DEF/AVO the unit actually gets where it stands (fliers get none).
func unit_terrain_def(u: Unit) -> int:
	return 0 if NO_TERRAIN_BONUS.has(u.move_type) else _amplified(u, terrain_def(u.cell))


func unit_terrain_avoid(u: Unit) -> int:
	return 0 if NO_TERRAIN_BONUS.has(u.move_type) else _amplified(u, terrain_avoid(u.cell))


## A tile bonus with `u`'s Skills "terrain_bonus_factor" applied (Attunement: 1.5,
## rounded down). Penalties (a negative Avo) stay as they are.
func _amplified(u: Unit, bonus: int) -> int:
	if bonus <= 0:
		return bonus
	return floori(bonus * maxf(1.0, Skills.highest_float(u, "terrain_bonus_factor")))


## Fraction of max HP this cell restores at the start of its occupant's phase.
func terrain_heal(cell: Vector2i) -> float:
	return terrain_at(cell).get("heal", 0.0)


## Fraction of max MP this cell restores at the start of its occupant's phase.
func terrain_mp_heal(cell: Vector2i) -> float:
	return terrain_at(cell).get("mp_heal", 0.0)


func healing_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in rows:
		for x in cols:
			if terrain_heal(Vector2i(x, y)) > 0.0:
				result.append(Vector2i(x, y))
	return result


## Dijkstra limited by the unit's MOV. Allies can be passed through but not
## stopped on; enemies block. Returns {"cells": {cell: cost}, "parents": {cell: prev}}.
## What entering `cell` costs `u`: its move type's cost, changed by its terrain
## skills' ratio r (Swimming, Climbing, Forester; see Skills.terrain_ratio): below 1,
## min(cost, max(1, cost x r)), so never under 1 MOV nor dearer; above 1, cost x r.
## Impassable stays impassable. 1 with Pathfinder.
func unit_cost(u: Unit, cell: Vector2i) -> float:
	var cost := move_cost(cell, u.move_type)
	if in_bounds(cell) and cost > 0:
		cost = ratio_cost(cost, Skills.terrain_ratio(u, terrain_key(cell)))
	if cost > 0 and Skills.map_rules(u).has("pathfinder"):
		return 1.0
	return cost


## A move cost changed by a terrain skills' ratio (see unit_cost), to the hundredth (so a
## mountain's 7 x 0.5714 is 4).
static func ratio_cost(cost: float, ratio: float) -> float:
	var changed := snappedf(cost * ratio, 0.01)
	if ratio < 1.0:
		return minf(cost, maxf(1.0, changed))
	return changed


## Cells `unit` can reach with `budget` MOV (default: its MOV): {"cells": {cell: cost},
## "parents": {cell: previous cell}, "through": [cells]}. Enemies block the way, unless
## it has Pass. "cells" are where it can stop; "through", the cells in reach that a
## friendly unit stands on (it can pass, not stop).
func get_reachable(unit: Unit, units: Array[Unit], budget := -1.0) -> Dictionary:
	if budget < 0:
		budget = 0.0 if Statuses.restricts(unit, "move") else unit.mov
	var passes := Skills.map_rules(unit).has("pass")
	var occupied := {}
	for u in units:
		occupied[u.cell] = u
	# Units that count as terrain are walls to everyone, Pass or not. Asked only of the
	# units the search runs into (a crowded map has far more than it reaches).
	var walls := {}
	var is_wall := func(c: Vector2i) -> bool:
		if not walls.has(c):
			walls[c] = Skills.flag(occupied[c], "as_terrain")
		return walls[c]
	var costs := {unit.cell: 0.0}
	var parents := {}
	var frontier: Array[Vector2i] = [unit.cell]
	# The unit's cost to enter a cell only depends on the cell's terrain.
	var by_terrain := {}
	while not frontier.is_empty():
		var best := 0
		for i in frontier.size():
			if costs[frontier[i]] < costs[frontier[best]]:
				best = i
		var cur: Vector2i = frontier[best]
		frontier.remove_at(best)
		for d in DIRS:
			var nxt := cur + d
			var key := terrain_key(nxt) if in_bounds(nxt) else ""
			if not by_terrain.has(key):
				by_terrain[key] = unit_cost(unit, nxt)
			var step: float = by_terrain[key]
			if step < 0:
				continue
			if occupied.has(nxt) and (not Factions.friendly(unit.team, occupied[nxt].team) and not passes
					or is_wall.call(nxt)):
				continue
			var total: float = costs[cur] + step
			# Costs can be fractional (Path 0.7), so allow for float rounding.
			if total > budget + 0.001 or (costs.has(nxt) and costs[nxt] <= total):
				continue
			costs[nxt] = total
			parents[nxt] = cur
			frontier.append(nxt)
	var cells := {}
	var through: Array[Vector2i] = []
	for cell in costs:
		if occupied.has(cell) and occupied[cell] != unit:
			if Factions.friendly(unit.team, occupied[cell].team):
				through.append(cell)
			continue
		cells[cell] = costs[cell]
	return {"cells": cells, "parents": parents, "through": through}


func build_path(parents: Dictionary, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [to]
	var cur := to
	while cur != from:
		cur = parents[cur]
		path.push_front(cur)
	return path


## Cells attackable from any of the given move cells with any of the given
## (min, max) ranges, excluding the move cells themselves.
func get_attack_cells(move_set: Dictionary, ranges: Array[Vector2i]) -> Array:
	var max_range := 0
	for r in ranges:
		max_range = maxi(max_range, r.y)
	var result := {}
	for c in move_set:
		for dx in range(-max_range, max_range + 1):
			for dy in range(-max_range, max_range + 1):
				var dist := absi(dx) + absi(dy)
				if dist < 1 or not ranges.any(func(r: Vector2i) -> bool: return dist >= r.x and dist <= r.y):
					continue
				var t: Vector2i = c + Vector2i(dx, dy)
				if in_bounds(t) and not move_set.has(t):
					result[t] = true
	return result.keys()


## Unbounded terrain-cost distance from `target` to every cell (ignores units),
## for a unit of `move_type`. Used by the AI to approach targets around obstacles.
## `extra` gives costs for cells that are otherwise impassable (the AI uses it to
## plan through breakable tiles and doors).
## `mover`: a Unit (its own costs, skills included) or a move type name.
func cost_field(target: Vector2i, mover: Variant = "foot", extra := {}) -> Dictionary:
	var costs := {target: 0.0}
	var frontier: Array[Vector2i] = [target]
	# The mover's cost to enter a cell only depends on the cell's terrain (and a Unit's
	# costs go through its skills, which are slow to ask a thousand times).
	var by_terrain := {}
	while not frontier.is_empty():
		var best := 0
		for i in frontier.size():
			if costs[frontier[i]] < costs[frontier[best]]:
				best = i
		var cur: Vector2i = frontier[best]
		frontier.remove_at(best)
		for d in DIRS:
			var nxt := cur + d
			var step: float
			if extra.has(nxt):
				step = extra[nxt]
			else:
				var key := terrain_key(nxt) if in_bounds(nxt) else ""
				if not by_terrain.has(key):
					by_terrain[key] = unit_cost(mover, nxt) if mover is Unit else move_cost(nxt, mover)
				step = by_terrain[key]
			if step < 0:
				continue
			var total: float = costs[cur] + step
			if costs.has(nxt) and costs[nxt] <= total:
				continue
			costs[nxt] = total
			frontier.append(nxt)
	return costs


## Move, attack, support and status spell ranges. A cell shows its most hostile
## use: attack, then status, then support.
func show_ranges(moves: Array, attacks: Array, supports: Array = [], statuses: Array = []) -> void:
	move_cells = moves
	attack_cells = attacks
	status_cells = statuses.filter(func(c: Vector2i) -> bool: return not attacks.has(c))
	support_cells = supports.filter(func(c: Vector2i) -> bool: return not attacks.has(c) and not statuses.has(c))
	queue_redraw()


## Highlights an area spell's blast: `cast_cells` = where it can be aimed, `blast` = what it hits.
func show_area(cast_cells: Array, blast: Array) -> void:
	move_cells = []
	support_cells = []
	status_cells = []
	attack_cells = cast_cells
	area_cells = blast
	queue_redraw()


func clear_ranges() -> void:
	move_cells = []
	attack_cells = []
	support_cells = []
	status_cells = []
	area_cells = []
	arrow_path = []
	queue_redraw()
	if _shimmer:
		_shimmer.queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * LEGACY_SCALE)
	for y in rows:
		for x in cols:
			_draw_tile(Vector2i(x, y))
	_draw_objects()
	_draw_zone(danger_cells, DANGER_COLOR, DANGER_EDGE_COLOR)
	_draw_zone(marked_cells, MARKED_COLOR, MARKED_EDGE_COLOR)
	_draw_zone(deploy_cells, DEPLOY_COLOR, DEPLOY_EDGE_COLOR)
	for c in move_cells:
		draw_rect(Rect2(Vector2(c * LEGACY_TILE), Vector2(LEGACY_TILE, LEGACY_TILE)), MOVE_COLOR)
	for c in attack_cells:
		draw_rect(Rect2(Vector2(c * LEGACY_TILE), Vector2(LEGACY_TILE, LEGACY_TILE)), ATTACK_COLOR)
	for c in support_cells:
		draw_rect(Rect2(Vector2(c * LEGACY_TILE), Vector2(LEGACY_TILE, LEGACY_TILE)), SUPPORT_COLOR)
	for c in status_cells:
		draw_rect(Rect2(Vector2(c * LEGACY_TILE), Vector2(LEGACY_TILE, LEGACY_TILE)), STATUS_COLOR)
	for c in area_cells:
		draw_rect(Rect2(Vector2(c * LEGACY_TILE), Vector2(LEGACY_TILE, LEGACY_TILE)), AREA_COLOR)
	if held_cell.x >= 0:
		draw_rect(Rect2(Vector2(held_cell * LEGACY_TILE) + Vector2(1, 1), Vector2(LEGACY_TILE - 2, LEGACY_TILE - 2)), ARROW_COLOR, false, 2.0)
	_draw_arrow()


## Tinted cells with an outline on the zone's border, so it reads even under other overlays.
func _draw_zone(cells: Dictionary, fill: Color, edge: Color) -> void:
	for c in cells:
		var o := Vector2(c * LEGACY_TILE)
		draw_rect(Rect2(o, Vector2(LEGACY_TILE, LEGACY_TILE)), fill)
		for d in DIRS:
			if cells.has(c + d):
				continue
			var a := o + Vector2(LEGACY_TILE / 2.0, LEGACY_TILE / 2.0) + Vector2(d) * (LEGACY_TILE / 2.0 - 0.5)
			var side := Vector2(d.y, d.x) * (LEGACY_TILE / 2.0)
			draw_line(a - side, a + side, edge, 1.0)


## Villages, chests and objective tiles, drawn over the terrain.
func _draw_objects() -> void:
	for o in objects:
		var p := Vector2(o.cell * LEGACY_TILE)
		match o.type:
			"village":
				match o.state:
					"intact":  # yellow banner on the roof
						draw_rect(Rect2(p + Vector2(11, 1), Vector2(1, 6)), Color("5a4630"))
						draw_rect(Rect2(p + Vector2(12, 1), Vector2(3, 2)), Color("f0c030"))
					"visited":  # door closed
						draw_rect(Rect2(p + Vector2(7, 10), Vector2(2, 4)), Color("3a3a3a"))
					"looted":  # burned down
						draw_rect(Rect2(p + Vector2(2, 2), Vector2(12, 12)), Color(0.15, 0.1, 0.08, 0.75))
						draw_line(p + Vector2(4, 12), p + Vector2(12, 4), Color("ff7030"), 1.0)
			"shop":  # blue awning with a gold coin
				draw_rect(Rect2(p + Vector2(2, 2), Vector2(12, 3)), Color("3a6fd8"))
				draw_rect(Rect2(p + Vector2(2, 2), Vector2(12, 3)), Color.BLACK, false, 1.0)
				draw_circle(p + Vector2(8, 10), 2.5, Color("f0c030"))
			"ranch":  # a fence with a gold coin
				draw_rect(Rect2(p + Vector2(2, 5), Vector2(12, 2)), Color("8b5a2b"))
				draw_rect(Rect2(p + Vector2(2, 9), Vector2(12, 2)), Color("8b5a2b"))
				for x: int in [3, 7, 11]:
					draw_rect(Rect2(p + Vector2(x, 3), Vector2(2, 10)), Color("6a4320"))
				draw_circle(p + Vector2(8, 8), 2.0, Color("f0c030"))
			"chest":
				var body := Color("8b5a2b")
				draw_rect(Rect2(p + Vector2(4, 7), Vector2(8, 6)), body)
				draw_rect(Rect2(p + Vector2(4, 7), Vector2(8, 6)), Color.BLACK, false, 1.0)
				if o.state == "opened":
					draw_rect(Rect2(p + Vector2(5, 8), Vector2(6, 2)), Color("2a1a0a"))
					draw_rect(Rect2(p + Vector2(4, 4), Vector2(8, 2)), body)
				else:
					draw_rect(Rect2(p + Vector2(7, 9), Vector2(2, 2)), Color("f0c030"))
	var colors := {"seize": Color("f0c030"), "defend": Color("50a0ff"), "escape": Color("50e070")}
	for c in objective_cells:
		var p := Vector2(c * LEGACY_TILE)
		var color: Color = Color("e05050") if getaway_cells.has(c) else colors.get(objective_type, Color.WHITE)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(LEGACY_TILE - 2, LEGACY_TILE - 2)), color, false, 2.0)


func _draw_arrow() -> void:
	if arrow_path.size() < 2:
		return
	var points := PackedVector2Array()
	for c in arrow_path:
		points.append(Vector2(c * LEGACY_TILE) + Vector2(LEGACY_TILE / 2.0, LEGACY_TILE / 2.0))
	draw_polyline(points, ARROW_COLOR, 4.0)
	# Arrowhead at the destination.
	var tip := points[-1]
	var dir := (tip - points[-2]).normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip + dir * 5.0, tip - dir * 2.0 + side * 5.0,
		tip - dir * 2.0 - side * 5.0]), ARROW_COLOR)


func _draw_tile(cell: Vector2i) -> void:
	var key: String = grid[cell.y][cell.x]
	var o := Vector2(cell * LEGACY_TILE)
	draw_rect(Rect2(o, Vector2(LEGACY_TILE, LEGACY_TILE)), TERRAIN[key].color)
	match key:
		"F":
			draw_colored_polygon(PackedVector2Array([o + Vector2(8, 2), o + Vector2(13, 11), o + Vector2(3, 11)]), Color("24572a"))
			draw_rect(Rect2(o + Vector2(7, 11), Vector2(2, 3)), Color("5a3b1e"))
		"M":
			draw_colored_polygon(PackedVector2Array([o + Vector2(8, 2), o + Vector2(15, 14), o + Vector2(1, 14)]), Color("6b5a40"))
			draw_colored_polygon(PackedVector2Array([o + Vector2(8, 2), o + Vector2(10, 6), o + Vector2(6, 6)]), Color("eeeeee"))
		"~":
			draw_line(o + Vector2(3, 5), o + Vector2(8, 5), Color("8fc0f0"))
			draw_line(o + Vector2(8, 11), o + Vector2(13, 11), Color("8fc0f0"))
		"W":
			draw_line(o + Vector2(2, 4), o + Vector2(6, 4), Color("5a8ad0"))
			draw_line(o + Vector2(9, 9), o + Vector2(14, 9), Color("5a8ad0"))
			draw_line(o + Vector2(3, 13), o + Vector2(7, 13), Color("5a8ad0"))
		"S":
			for dot in [Vector2(3, 4), Vector2(10, 3), Vector2(6, 9), Vector2(12, 12), Vector2(3, 13)]:
				draw_rect(Rect2(o + dot, Vector2(1, 1)), Color("b8a668"))
		"T":
			# Small stone keep with battlements and a door.
			draw_rect(Rect2(o + Vector2(3, 5), Vector2(10, 9)), Color("b8b0a0"))
			for bx in [3, 7, 11]:
				draw_rect(Rect2(o + Vector2(bx, 3), Vector2(2, 2)), Color("b8b0a0"))
			draw_rect(Rect2(o + Vector2(7, 10), Vector2(2, 4)), Color("5a4630"))
		"=":
			draw_line(o + Vector2(0, 5), o + Vector2(16, 5), Color("b0946a"))
			draw_line(o + Vector2(0, 11), o + Vector2(16, 11), Color("b0946a"))
		"H":
			draw_rect(Rect2(o + Vector2(4, 7), Vector2(8, 7)), Color("e0d0b0"))
			draw_colored_polygon(PackedVector2Array([o + Vector2(8, 2), o + Vector2(13, 7), o + Vector2(3, 7)]), Color("b04030"))
			draw_rect(Rect2(o + Vector2(7, 10), Vector2(2, 4)), Color("5a4630"))
		"D":
			draw_arc(o + Vector2(8, 13), 6.0, PI, TAU, 8, Color("a88a40"), 1.0)
			draw_arc(o + Vector2(5, 7), 4.0, PI, TAU, 6, Color("a88a40"), 1.0)
		"#":
			for tx in [4, 11]:
				draw_colored_polygon(PackedVector2Array([o + Vector2(tx, 1), o + Vector2(tx + 4, 9), o + Vector2(tx - 4, 9)]), Color("173a18"))
				draw_colored_polygon(PackedVector2Array([o + Vector2(tx, 6), o + Vector2(tx + 4, 14), o + Vector2(tx - 4, 14)]), Color("173a18"))
		"E":
			# A clipped block of hedge, lit along the top.
			draw_rect(Rect2(o + Vector2(1, 3), Vector2(14, 12)), Color("1d4a26"))
			draw_rect(Rect2(o + Vector2(1, 3), Vector2(14, 3)), Color("4a9a52"))
			for dot in [Vector2(3, 8), Vector2(8, 7), Vector2(12, 9), Vector2(5, 12), Vector2(11, 13)]:
				draw_rect(Rect2(o + dot, Vector2(1, 1)), Color("3a7f44"))
		"h":
			draw_arc(o + Vector2(8, 14), 7.0, PI, TAU, 10, Color("6f7a3a"), 2.0)
		"L":
			draw_line(o + Vector2(4, 6), o + Vector2(9, 6), Color("9ccaf5"))
			draw_line(o + Vector2(7, 11), o + Vector2(12, 11), Color("9ccaf5"))
		"v":
			for vx in [3, 7, 11]:
				draw_line(o + Vector2(vx, 0), o + Vector2(vx, 16), Color("eef6ff"), 1.0)
		"*":
			for dot in [Vector2(3, 3), Vector2(11, 5), Vector2(6, 10), Vector2(13, 12), Vector2(2, 13)]:
				draw_rect(Rect2(o + dot, Vector2(1, 1)), Color("aebdcc"))
		"i":
			draw_line(o + Vector2(3, 12), o + Vector2(12, 3), Color("eaf8ff"), 1.0)
			draw_line(o + Vector2(8, 14), o + Vector2(14, 8), Color("eaf8ff"), 1.0)
		"_":
			draw_line(o + Vector2(8, 0), o + Vector2(8, 16), Color("7a746a"))
			draw_line(o + Vector2(0, 8), o + Vector2(16, 8), Color("7a746a"))
		"c":
			draw_rect(Rect2(o + Vector2(1, 0), Vector2(1, 16)), Color("d0b050"))
			draw_rect(Rect2(o + Vector2(14, 0), Vector2(1, 16)), Color("d0b050"))
		"K":
			# A high-backed seat on the carpet.
			draw_rect(Rect2(o + Vector2(5, 2), Vector2(6, 8)), Color("d0b050"))
			draw_rect(Rect2(o + Vector2(4, 9), Vector2(8, 3)), Color("d0b050"))
			draw_rect(Rect2(o + Vector2(4, 12), Vector2(2, 3)), Color("8a6a20"))
			draw_rect(Rect2(o + Vector2(10, 12), Vector2(2, 3)), Color("8a6a20"))
		"s":
			for sy in [3, 7, 11]:
				draw_rect(Rect2(o + Vector2(1, sy), Vector2(14, 2)), Color("aaa396"))
				draw_line(o + Vector2(1, sy + 2.5), o + Vector2(15, sy + 2.5), Color("5e5850"))
		"X":
			for by in [0, 5, 10]:
				draw_line(o + Vector2(0, by + 4.5), o + Vector2(16, by + 4.5), Color("2e2a27"))
				var bx := 4 if by % 10 == 0 else 10
				draw_line(o + Vector2(bx, by), o + Vector2(bx, by + 4), Color("2e2a27"))
		"I":
			draw_rect(Rect2(o + Vector2(5, 1), Vector2(6, 14)), Color("c8c2b6"))
			draw_rect(Rect2(o + Vector2(4, 1), Vector2(8, 2)), Color("dcd6ca"))
			draw_rect(Rect2(o + Vector2(4, 13), Vector2(8, 2)), Color("dcd6ca"))
		"O":
			draw_rect(Rect2(o + Vector2(2, 2), Vector2(12, 12)), Color("000000"))
		"|", "/":
			for fx in [2, 8, 14]:
				draw_rect(Rect2(o + Vector2(fx - 1, 3), Vector2(2, 11)), Color("7a4e28"))
			draw_rect(Rect2(o + Vector2(0, 6), Vector2(16, 1)), Color("8b5a2b"))
			if key == "/":  # broken rail and a split post
				draw_rect(Rect2(o + Vector2(0, 10), Vector2(6, 1)), Color("8b5a2b"))
				draw_line(o + Vector2(8, 3), o + Vector2(10, 8), Color("2a1a0a"), 1.0)
			else:
				draw_rect(Rect2(o + Vector2(0, 10), Vector2(16, 1)), Color("8b5a2b"))
		"x":
			for by in [0, 5, 10]:
				draw_line(o + Vector2(0, by + 4.5), o + Vector2(16, by + 4.5), Color("2e2a27"))
			# Crack running down the wall.
			draw_polyline(PackedVector2Array([o + Vector2(9, 0), o + Vector2(7, 5), o + Vector2(10, 9),
				o + Vector2(6, 16)]), Color("c8bfb4"), 1.0)
		"Y":
			draw_circle(o + Vector2(8, 8), 6.0, Color("6b4423"))
			draw_arc(o + Vector2(8, 8), 4.0, 0, TAU, 12, Color("a07850"), 1.0)
			draw_arc(o + Vector2(8, 8), 2.0, 0, TAU, 8, Color("a07850"), 1.0)
		"+":
			draw_rect(Rect2(o + Vector2(2, 1), Vector2(12, 15)), Color("7a4e28"))
			draw_rect(Rect2(o + Vector2(2, 1), Vector2(12, 15)), Color("3a2410"), false, 1.0)
			draw_line(o + Vector2(8, 1), o + Vector2(8, 16), Color("3a2410"), 1.0)
			draw_rect(Rect2(o + Vector2(9, 8), Vector2(2, 2)), Color("f0c030"))
		"G":
			# Iron bars over dark wood.
			draw_rect(Rect2(o + Vector2(1, 1), Vector2(14, 15)), Color("5a3a1c"))
			for gx in [3, 7, 11]:
				draw_rect(Rect2(o + Vector2(gx, 1), Vector2(2, 15)), Color("8a8a90"))
			draw_rect(Rect2(o + Vector2(1, 7), Vector2(14, 2)), Color("8a8a90"))
		"B":
			draw_rect(Rect2(o + Vector2(0, 3), Vector2(16, 10)), Color("9a6a3a"))
			for px in [4, 8, 12]:
				draw_line(o + Vector2(px, 3), o + Vector2(px, 13), Color("6b4423"), 1.0)
	draw_rect(Rect2(o, Vector2(LEGACY_TILE, LEGACY_TILE)), Color(0, 0, 0, 0.12), false, 1.0)
