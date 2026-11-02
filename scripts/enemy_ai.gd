class_name EnemyAI
extends RefCounted
## Enemy turns, driven by each unit's `ai` settings (see AIProfiles):
##   1. wake check (sleepers switch from `move` to `awake_move` for good)
##   2. retreat check (HP at or below `retreat_below` until back to `retreat_until`)
##   3. heal a wounded ally, if it has healing magic
##   4. retreating: head for a healer / healing tile / away from players
##      otherwise: make the best attack from the cells its move mode allows,
##      or fall back to that mode's movement (advance, stay, return, go to a tile)

## Casters only bother healing when it restores at least this much HP.
const MIN_USEFUL_HEAL := 5
## Score penalty per MP spent, so expensive spells are saved for worthwhile casts.
const MP_COST_WEIGHT := 20.0
## targeting "kill" multiplies the kill bonus by this.
const KILL_FOCUS := 4.0
## Bonus for damaging a target named in `priority`; large enough to dominate.
const PRIORITY_BONUS := 5000.0


# --- Behavior state ---------------------------------------------------------------

## The move mode in effect: sleeping units use `move`, woken ones `awake_move`.
static func current_move(u: Unit) -> String:
	if not u.ai.wake.is_empty() and u.ai_awake:
		return u.ai.awake_move
	return u.ai.move


## Whether `u` is a sleeper (AI "wake" settings) that hasn't woken yet.
static func is_asleep(u: Unit) -> bool:
	return not u.ai.wake.is_empty() and not u.ai_awake


## Checks a sleeping unit's wake conditions; waking also wakes the rest of its group.
static func update_wake(u: Unit, battle: Battle) -> void:
	var wake: Dictionary = u.ai.wake
	if wake.is_empty() or u.ai_awake:
		return
	# Whoever isn't on friendly terms with its side: a neutral sentry with no foes
	# still notices the player's units.
	var players: Array[Unit] = []
	for o in battle.units():
		if not Factions.friendly(u.team, o.team):
			players.append(o)
	var woke := false
	if wake.get("attacked", false) and u.was_attacked:
		woke = true
	if wake.has("turn") and battle.turn >= wake.turn:
		woke = true
	if wake.has("radius"):
		for p in players:
			if BattleMap.distance(u.cell, p.cell) <= wake.radius:
				woke = true
	if wake.get("in_threat", false):
		var reach: Dictionary = battle.map.get_reachable(u, battle.units())
		var threat := threat_from(u, battle, reach.cells)
		for p in players:
			if threat.has(p.cell):
				woke = true
	if wake.has("group"):
		for ally in _group(u, battle):
			if ally.ai_awake:
				woke = true
	if woke:
		for sleeper in [u] + _group(u, battle):
			if not sleeper.ai_awake:
				sleeper.ai_awake = true
				sleeper.ai_waking = sleeper.ai.wake_delay


## Woken but still waking up (AI "wake_delay"): it neither acts nor catches anyone.
static func is_waking(u: Unit) -> bool:
	return u.ai_awake and u.ai_waking > 0


static func update_all_wake(battle: Battle, team := Unit.Team.ENEMY) -> void:
	for e in battle.units_of(team):
		update_wake(e, battle)


## Other units on the same side sharing this unit's wake group.
static func _group(u: Unit, battle: Battle) -> Array[Unit]:
	var result: Array[Unit] = []
	var group: String = u.ai.wake.get("group", "")
	if group == "":
		return result
	for ally in battle.units_of(u.team):
		if ally != u and ally.ai.wake.get("group", "") == group:
			result.append(ally)
	return result


## Updates `retreating` from HP. Returns true when a retreat just started.
static func update_retreat(u: Unit) -> bool:
	var frac := float(u.hp) / u.max_hp
	if u.retreating and frac >= u.ai.retreat_until:
		u.retreating = false
	elif not u.retreating and u.ai.retreat_below > 0.0 and frac <= u.ai.retreat_below:
		u.retreating = true
		return true
	return false


# --- Movement areas -----------------------------------------------------------------

## Cells (with move cost) a unit in `mode` may act from, out of its full reach.
static func allowed_cells(u: Unit, mode: String, reach_cells: Dictionary) -> Dictionary:
	match mode:
		"hold":
			return {u.cell: 0}
		"guard":
			var result := {u.cell: 0}
			for c in reach_cells:
				if BattleMap.distance(c, u.anchor) <= u.ai.guard_radius:
					result[c] = reach_cells[c]
			return result
	return reach_cells


## Where an enemy could act from next phase, for the danger zone and hover ranges.
## A sleeper counts as already awake (it could wake before it acts), so this
## never understates the threat.
static func movement_cells(u: Unit, battle: Battle) -> Dictionary:
	var reach: Dictionary = battle.map.get_reachable(u, battle.units())
	var mode := current_move(u)
	if not u.ai.wake.is_empty() and not u.ai_awake:
		mode = u.ai.awake_move
	if u.retreating:
		return reach.cells
	return allowed_cells(u, mode, reach.cells)


## Cells threatened from the given movement cells with the unit's weapons and
## affordable damage spells (the movement cells themselves included).
static func threat_from(u: Unit, battle: Battle, move_cells: Dictionary) -> Dictionary:
	var cells := {}
	var ranges: Array[Vector2i] = battle.offense_ranges(u)
	if ranges.is_empty() or not u.ai.attack:
		return cells
	for c in move_cells:
		cells[c] = true
	for c in battle.map.get_attack_cells(move_cells, ranges):
		cells[c] = true
	return cells


# --- Scoring ------------------------------------------------------------------------

## How much the attacker wants to hit `target` for `dmg` at `hit`%, per its targeting settings.
static func _target_score(attacker: Unit, dmg: int, hit: int, target: Unit) -> float:
	var score: float
	match attacker.ai.targeting:
		"weakest":
			# Lowest current HP first; expected damage only breaks ties.
			score = dmg * hit * 0.1 - target.hp * 100.0
		"kill":
			score = dmg * hit - target.hp
			if dmg >= target.hp:
				score += 10.0 * hit * KILL_FOCUS
		_:
			score = dmg * hit - target.hp
			if dmg >= target.hp:
				score += 10.0 * hit
	if dmg > 0 and attacker.ai.priority.has(target.unit_name):
		score += PRIORITY_BONUS
	return score


## Expected counter damage if `target` can strike back at the enemy's current cell,
## weighted by the enemy's caution.
static func _counter_risk(enemy: Unit, target: Unit, map: BattleMap) -> float:
	if not Combat.can_counter(enemy, target, map):
		return 0.0
	return enemy.ai.caution * Combat.damage(target, enemy, map, enemy) * Combat.hit_chance(target, enemy, map, enemy)


# --- Turn ---------------------------------------------------------------------------

static func take_turn(enemy: Unit, battle: Battle) -> void:
	if Statuses.is_berserk(enemy):
		await _berserk_turn(enemy, battle)
		_finish(enemy)
		return
	var map: BattleMap = battle.map
	# "players": whoever its side is hostile to (the player's units, for enemies).
	var players: Array[Unit] = battle.foes_of(enemy)
	if players.is_empty() and current_move(enemy) != "follow" and not enemy.ai.talk:
		return
	_panned_to = null

	update_wake(enemy, battle)
	if is_waking(enemy):
		_finish(enemy)
		return
	if update_retreat(enemy):
		await _pan(enemy, battle)
		enemy.popup(TranslationServer.translate("Retreat!"), Color.LIGHT_GRAY)

	var reach: Dictionary = map.get_reachable(enemy, battle.units())
	var mode := current_move(enemy)
	var allowed: Dictionary = reach.cells if enemy.retreating else allowed_cells(enemy, mode, reach.cells)

	if enemy.ai.talk and not enemy.retreating and await _try_talk(enemy, battle, allowed, reach.parents):
		_finish(enemy)
		return

	if await _try_heal(enemy, battle, {"cells": allowed, "parents": reach.parents}):
		_finish(enemy)
		return

	if enemy.ai.get("loot", false) and not enemy.retreating and await _try_loot(enemy, battle, reach):
		_finish(enemy)
		return

	if enemy.retreating:
		var dest := _retreat_cell(enemy, battle, reach)
		if dest != enemy.cell:
			await _pan(enemy, battle)
		await enemy.move_along(map.build_path(reach.parents, enemy.cell, dest))
		if enemy.ai.retreat_attacks:
			var parting_shot := _best_attack(enemy, battle, {enemy.cell: 0})
			if not parting_shot.is_empty():
				await _execute_attack(enemy, battle, parting_shot, reach.parents)
		_finish(enemy)
		return

	var plan := _best_attack(enemy, battle, allowed) if enemy.ai.attack else {}
	if not plan.is_empty():
		await _execute_attack(enemy, battle, plan, reach.parents)
	elif enemy.ai.get("breach", false) and await _try_breach(enemy, battle, reach):
		pass
	else:
		match mode:
			"charge":
				await _advance(enemy, battle, reach, players)
			"guard":
				if enemy.cell != enemy.anchor:
					await _move_toward(enemy, battle, reach, enemy.anchor)
			"goto":
				if enemy.ai.destination != Vector2i(-1, -1):
					await _move_toward(enemy, battle, reach, enemy.ai.destination)
			"follow":
				var quarry := follow_target(enemy, battle)
				if quarry:
					await _move_toward(enemy, battle, reach, quarry.cell)
			# "hold" and "in_range" stay put.
		# It only moved (or stood still): it rests, as a player unit that Waits.
		battle.actions.rest(enemy)
	_finish(enemy)


## Brings the camera to `u` and gives a beat to see who's moving, once per turn: before
## the first thing it does that shows. A unit that ends up doing nothing (holding, or
## with nowhere better to stand) takes no time.
static func _pan(u: Unit, battle: Battle) -> void:
	if _panned_to == u:
		return
	_panned_to = u
	battle.cursor.cell = u.cell
	battle.camera.follow(u.cell)
	await battle.camera.settle()
	await battle.get_tree().create_timer(0.2).timeout


## Who _pan() last brought the camera to this turn.
static var _panned_to: Unit


## The unit a "follow" unit heads for: the one named by its `target`, else the
## player's Lord (the nearest, if there are several). Null if there's none on the map.
static func follow_target(u: Unit, battle: Battle) -> Unit:
	var best: Unit = null
	for o in battle.units():
		if o == u or not (o.unit_name == u.ai.target if u.ai.target != "" else o.is_lord and o.team == Unit.Team.PLAYER):
			continue
		if best == null or BattleMap.distance(u.cell, o.cell) < BattleMap.distance(u.cell, best.cell):
			best = o
	return best


## Berserk (either side): attacks the nearest unit of any side it can reach (by
## distance; the best way to attack that one), else walks toward the nearest unit.
## No healing, looting or retreating.
static func _berserk_turn(u: Unit, battle: Battle) -> void:
	var map: BattleMap = battle.map
	var others: Array[Unit] = battle.units().filter(func(o: Unit) -> bool: return o != u)
	if others.is_empty():
		return
	battle.cursor.cell = u.cell
	battle.camera.follow(u.cell)
	await battle.camera.settle()
	await battle.get_tree().create_timer(0.2).timeout
	others.sort_custom(func(a: Unit, b: Unit) -> bool:
		return BattleMap.distance(u.cell, a.cell) < BattleMap.distance(u.cell, b.cell))
	var reach: Dictionary = map.get_reachable(u, battle.units())
	for target in others:
		var plan := _best_attack(u, battle, reach.cells, [target])
		if not plan.is_empty():
			await _execute_attack(u, battle, plan, reach.parents)
			return
	await _move_toward(u, battle, reach, others[0].cell)


## Untyped on purpose: the enemy may have died (and been freed) during its own
## attack, and a typed parameter rejects freed objects before the check below runs.
static func _finish(enemy) -> void:
	if is_instance_valid(enemy) and enemy.hp > 0:
		enemy.has_acted = true


## Best attack from any of `cells`: every (weapon, cell, target) and every (spell,
## cell, target or blast center). Range affects the triangle and whether the target
## can counter, so each candidate is scored with the enemy standing on that cell.
## Returns {} if nothing can be attacked. `foes`: who it may attack (default: the
## player's units). Overlooked foes (Forgettable) only when nobody else can be.
static func _best_attack(enemy: Unit, battle: Battle, cells: Dictionary, foes: Array[Unit] = []) -> Dictionary:
	var players: Array[Unit] = foes if not foes.is_empty() else battle.foes_of(enemy)
	if foes.is_empty() and not enemy.ai.spare.is_empty():
		players.assign(players.filter(func(p: Unit) -> bool: return not enemy.ai.spare.has(p.unit_name)))
	var noticed := _noticed(players)
	# Scoring weighs hundreds of fights, each asking every unit's skills many times.
	return Skills.cached(func() -> Dictionary:
		var best := _best_attack_on(enemy, battle, cells, noticed)
		if best.is_empty() and noticed.size() < players.size():
			best = _best_attack_on(enemy, battle, cells, players)
		return best)


## The foes in `foes` that aren't overlooked (Skills "overlooked"), or all of them if
## every one is.
static func _noticed(foes: Array[Unit]) -> Array[Unit]:
	var result: Array[Unit] = []
	result.assign(foes.filter(func(p: Unit) -> bool: return not Skills.flag(p, "overlooked")))
	return result if not result.is_empty() else foes


## _best_attack against exactly `players`.
static func _best_attack_on(enemy: Unit, battle: Battle, cells: Dictionary, players: Array[Unit]) -> Dictionary:
	var map: BattleMap = battle.map
	var all_units: Array[Unit] = battle.units()
	var best := {}
	var best_score := -INF
	var home := enemy.cell
	var original: Dictionary = enemy.weapon
	for w in enemy.weapons():
		enemy.equip(enemy.items.find(w))
		for p in players:
			for cell in cells:
				if not enemy.can_attack_at(BattleMap.distance(cell, p.cell)):
					continue
				enemy.cell = cell
				var score: float = _target_score(enemy, Combat.damage(enemy, p, map), Combat.hit_chance(enemy, p, map), p) \
					- cells[cell] * 0.01 - _counter_risk(enemy, p, map)
				enemy.cell = home
				if score > best_score:
					best_score = score
					best = {"target": p, "cell": cell, "weapon": w, "spell": ""}
	if not original.is_empty():
		enemy.equip(enemy.items.find(original))

	for s in enemy.attack_spells():
		if Spells.is_support(s) or not Spells.can_afford(enemy, s):
			continue
		var spell := Spells.get_spell(s)
		if spell.has("terraform"):
			continue
		# A status spell scores as if it dealt its status's ai_value in damage.
		var status: String = spell.get("inflict", {}).get("status", "") if spell.get("status_only", false) else ""
		if spell.get("status_only", false) and (status == "" or spell.target != "enemy"):
			continue
		# Spending MP has a cost, so a big spell must earn its price.
		var mp_cost: float = Spells.cost(enemy, s) * MP_COST_WEIGHT
		for cell in cells:
			enemy.cell = cell
			if spell.target == "enemy":
				for p in players:
					if not Spells.reaches(s, BattleMap.distance(cell, p.cell), enemy):
						continue
					var score: float
					if status != "":
						var worth: float = Statuses.ai_value(p, status) * spell.inflict.get("chance", 100) / 100.0
						if worth <= 0.0:
							continue
						score = worth * Combat.spell_hit_chance(enemy, p, spell, map) - cells[cell] * 0.01 - mp_cost
					else:
						score = _target_score(enemy, Combat.spell_damage(enemy, p, spell, map),
							Combat.spell_hit_chance(enemy, p, spell, map), p) \
							- cells[cell] * 0.01 - _counter_risk(enemy, p, map) - mp_cost
					if score > best_score:
						best_score = score
						best = {"target": p, "cell": cell, "spell": s}
			elif spell.target == "area":
				for c in Spells.area_centers(enemy, s, map, all_units):
					var victims := Spells.area_targets(enemy, s, c, all_units, map)
					if victims.is_empty():
						continue
					var score: float = -cells[cell] * 0.01 - mp_cost
					for v in victims:
						score += _target_score(enemy, Combat.spell_damage(enemy, v, spell, map),
							Combat.spell_hit_chance(enemy, v, spell, map), v)
					if score > best_score:
						best_score = score
						best = {"target": victims[0], "cell": cell, "spell": s, "center": c}
			enemy.cell = home
	return best


static func _execute_attack(enemy: Unit, battle: Battle, plan: Dictionary, parents: Dictionary) -> void:
	var map: BattleMap = battle.map
	await _pan(enemy, battle)
	if plan.spell == "":
		enemy.equip(enemy.items.find(plan.weapon))
	await enemy.move_along(map.build_path(parents, enemy.cell, plan.cell))
	if plan.spell == "":
		battle.cursor.cell = plan.target.cell
		await battle.actions.do_combat(enemy, plan.target)
	elif Spells.get_spell(plan.spell).target == "area":
		battle.cursor.cell = plan.center
		await battle.actions.cast_area(enemy, plan.center, plan.spell)
	else:
		battle.cursor.cell = plan.target.cell
		await battle.actions.do_spell_attack(enemy, plan.target, plan.spell)


# --- Fallback movement -----------------------------------------------------------

## Advance toward the nearest player (measured by terrain cost). Units that can't
## attack follow their nearest ally instead of walking into the enemy.
static func _advance(enemy: Unit, battle: Battle, reach: Dictionary, players: Array[Unit]) -> void:
	var goals: Array[Unit] = players
	var offensive_spells := enemy.attack_spells().filter(func(s: String) -> bool: return not Spells.is_support(s))
	if enemy.weapon.is_empty() and offensive_spells.is_empty():
		goals = []
		goals.assign(battle.units_of(enemy.team).filter(func(u: Unit) -> bool: return u != enemy))
	if goals.is_empty():
		return
	goals = _noticed(goals)
	# The nearest it can get to (by terrain cost, doors and breakable tiles counted),
	# not one behind walls that only looks near; with none it can get to, the nearest.
	var field := battle.map.cost_field(enemy.cell, enemy, _obstacle_costs(enemy, battle))
	var nearest: Unit = goals[0]
	for p in goals:
		var closer: bool = field.get(p.cell, INF) < field.get(nearest.cell, INF)
		if field.get(p.cell, INF) == field.get(nearest.cell, INF):
			closer = BattleMap.distance(enemy.cell, p.cell) < BattleMap.distance(enemy.cell, nearest.cell)
		if closer:
			nearest = p
	await _move_toward(enemy, battle, reach, nearest.cell)


## Moves to the reachable cell closest (by terrain cost) to `target`, then opens or
## breaks whatever blocks the way, if that's the way it planned.
static func _move_toward(enemy: Unit, battle: Battle, reach: Dictionary, target: Vector2i) -> void:
	var map: BattleMap = battle.map
	var field := map.cost_field(target, enemy, _obstacle_costs(enemy, battle))
	var dest := _closest_cell(field, reach.cells, enemy.cell)
	if dest != enemy.cell:
		await _pan(enemy, battle)
		await enemy.move_along(map.build_path(reach.parents, enemy.cell, dest))
	await _clear_obstacle(enemy, battle, field)


# --- Breakable tiles and doors -----------------------------------------------------

## Planning costs for the breakable tiles and doors `u` could get through: a door it
## can open costs one turn, anything else the turns it takes to break, each turn
## counted as a full turn of movement. Empty if `u` doesn't break things.
static func _obstacle_costs(u: Unit, battle: Battle) -> Dictionary:
	var costs := {}
	if not u.ai.get("breaks", true):
		return costs
	var map: BattleMap = battle.map
	var damage: int = _best_tile_weapon(u).damage
	for cell in map.tile_hp:
		var turns := INF
		if map.is_door(cell) and battle.actions.can_open_chest(u):
			turns = 1
		elif damage > 0:
			turns = ceilf(float(map.tile_hp[cell]) / damage)
		if turns < INF:
			costs[cell] = turns * maxf(u.mov, 1) + 1
	return costs


## AI "breach": heads for the nearest breakable tile it can break that isn't a door
## (the way there by terrain cost, other obstacles counted, not the tile's own) and
## breaks it once in reach. False when there's none (it moves as usual).
static func _try_breach(u: Unit, battle: Battle, reach: Dictionary) -> bool:
	if _best_tile_weapon(u).damage <= 0:
		return false
	var map: BattleMap = battle.map
	var obstacles := _obstacle_costs(u, battle)
	var field := map.cost_field(u.cell, u, obstacles)
	var wall := Vector2i(-1, -1)
	var nearest := INF
	for cell in map.tile_hp:
		if map.is_door(cell) or not field.has(cell):
			continue
		var way: float = field[cell] - obstacles.get(cell, 0.0)
		if way < nearest:
			wall = cell
			nearest = way
	if wall == Vector2i(-1, -1):
		return false
	await _move_toward(u, battle, reach, wall)
	return true


## The weapon that hits tiles hardest: {"index", "damage"} (index -1 if unarmed).
static func _best_tile_weapon(u: Unit) -> Dictionary:
	var best := {"index": -1, "damage": 0}
	var original: Dictionary = u.weapon
	for w in u.weapons():
		u.equip(u.items.find(w))
		var damage := Combat.base_attack(u)
		if damage > best.damage:
			best = {"index": u.items.find(w), "damage": damage}
	if not original.is_empty():
		u.equip(u.items.find(original))
	return best


## Opens or breaks the obstacle in reach that lies furthest along the way `field`
## leads (closer to the goal than `u` is). Returns true if it did something.
static func _clear_obstacle(u: Unit, battle: Battle, field: Dictionary) -> bool:
	if not is_instance_valid(u) or u.hp <= 0 or not u.ai.get("breaks", true):
		return false
	var map: BattleMap = battle.map
	var best := Vector2i(-1, -1)
	var opens := false
	for d in BattleMap.DIRS:
		var cell := u.cell + d
		if map.is_door(cell) and battle.actions.can_open_chest(u) and field.get(cell, INF) < field.get(u.cell, INF):
			if best == Vector2i(-1, -1) or field[cell] < field[best]:
				best = cell
				opens = true
	if opens:
		await _pan(u, battle)
		battle.cursor.cell = best
		await battle.actions.do_open_door(u, best)
		return true
	var weapon: Dictionary = _best_tile_weapon(u)
	if weapon.index < 0:
		return false
	u.equip(weapon.index)
	for cell in battle.actions.breakable_cells(u, u.weapon):
		if field.get(cell, INF) < field.get(u.cell, INF) and (best == Vector2i(-1, -1) or field[cell] < field[best]):
			best = cell
	if best == Vector2i(-1, -1):
		return false
	await _pan(u, battle)
	battle.cursor.cell = best
	await battle.actions.do_break(u, best)
	return true


static func _closest_cell(field: Dictionary, cells: Dictionary, start: Vector2i) -> Vector2i:
	var dest := start
	for c in cells:
		if field.get(c, INF) < field.get(dest, INF):
			dest = c
	return dest


## Where a retreating unit heads this turn, per `retreat_to`: next to the nearest
## ally that can heal, onto the nearest free healing tile, or away from players.
static func _retreat_cell(u: Unit, battle: Battle, reach: Dictionary) -> Vector2i:
	var map: BattleMap = battle.map
	var mode: String = u.ai.retreat_to
	if mode == "healer_or_tile" or mode == "healer":
		var healer: Unit = null
		for ally in battle.units_of(u.team):
			if ally == u:
				continue
			var can_heal: bool = ally.can_use_magic() and ally.spells.any(func(s: String) -> bool:
				return Spells.is_support(s) and Spells.can_afford(ally, s))
			if can_heal and (healer == null
					or BattleMap.distance(u.cell, ally.cell) < BattleMap.distance(u.cell, healer.cell)):
				healer = ally
		if healer:
			return _closest_cell(map.cost_field(healer.cell, u), reach.cells, u.cell)
	if mode == "healer_or_tile" or mode == "tile":
		if map.terrain_heal(u.cell) > 0.0:
			return u.cell
		var tile := Vector2i(-1, -1)
		for c in map.healing_cells():
			var occupant: Unit = battle.unit_at(c)
			if occupant and occupant != u:
				continue
			if tile == Vector2i(-1, -1) or BattleMap.distance(u.cell, c) < BattleMap.distance(u.cell, tile):
				tile = c
		if tile != Vector2i(-1, -1):
			return _closest_cell(map.cost_field(tile, u), reach.cells, u.cell)
	# Away: the reachable cell farthest from the nearest foe.
	var players: Array[Unit] = battle.foes_of(u)
	var best := u.cell
	var best_dist := -1
	for c in reach.cells:
		var nearest := 999
		for p in players:
			nearest = mini(nearest, BattleMap.distance(c, p.cell))
		if nearest > best_dist:
			best_dist = nearest
			best = c
	return best


## Looters head for the nearest intact village or chest, or closed door, and loot or
## open it on arrival. Returns false when there's nothing left to loot (the unit then
## moves as usual).
static func _try_loot(enemy: Unit, battle: Battle, reach: Dictionary) -> bool:
	var map: BattleMap = battle.map
	# Villages need the Loot skill; chests, Loot or a way to open them (Lockpick, a key);
	# doors, a way to open them.
	var chests: bool = battle.actions.can_loot(enemy) or battle.actions.can_open_chest(enemy)
	var targets: Array = map.lootable_objects().filter(func(o: Dictionary) -> bool:
		return battle.actions.can_loot(enemy) if o.type == "village" else chests)
	if battle.actions.can_open_chest(enemy):
		for cell in map.tile_hp:
			if map.is_door(cell):
				targets.append({"type": "door", "cell": cell})
	if targets.is_empty():
		return false
	var field: Dictionary = {}
	var target: Dictionary = {}
	var obstacles := _obstacle_costs(enemy, battle)
	for o in targets:
		var f := map.cost_field(o.cell, enemy, obstacles)
		if not f.has(enemy.cell):
			continue
		if target.is_empty() or f[enemy.cell] < field[enemy.cell]:
			target = o
			field = f
	if target.is_empty():
		return false
	await _pan(enemy, battle)
	if enemy.cell != target.cell:
		var dest := _closest_cell(field, reach.cells, enemy.cell)
		await enemy.move_along(map.build_path(reach.parents, enemy.cell, dest))
	if enemy.cell == target.cell:
		await battle.actions.loot(enemy, target)
	else:
		# Opens the door once next to it (or clears the way to the target).
		await _clear_obstacle(enemy, battle, field)
	return true


## AI "talk": walks next to the nearest unit it has a Talk event with (either one named
## first) and starts it. False if none can be reached this turn (it moves as usual).
static func _try_talk(u: Unit, battle: Battle, cells: Dictionary, parents: Dictionary) -> bool:
	var best_cell := Vector2i(-1, -1)
	var partner: Unit = null
	for other in battle.events.talk_links(u):
		for c in cells:
			if BattleMap.distance(c, other.cell) == 1 and (best_cell == Vector2i(-1, -1) or cells[c] < cells[best_cell]):
				best_cell = c
				partner = other
	if partner == null:
		return false
	await _pan(u, battle)
	if best_cell != u.cell:
		await u.move_along(battle.map.build_path(parents, u.cell, best_cell))
	if battle.events.talk_partners(u).has(partner):
		await battle.events.run_talk(u, partner)
	else:
		await battle.events.run_talk(partner, u)
	return true


## Moves to and heals the ally that would gain the most HP. Returns true if it cast.
static func _try_heal(caster: Unit, battle: Battle, reach: Dictionary) -> bool:
	var cells: Dictionary = reach.cells
	var best_spell := ""
	var best_target: Unit = null
	var best_cell := caster.cell
	var best_amount := MIN_USEFUL_HEAL - 1
	for s in caster.spells if caster.can_use_magic() else []:
		if not Spells.is_support(s) or not Spells.can_afford(caster, s):
			continue
		var spell := Spells.get_spell(s)
		for ally in battle.units_of(caster.team):
			if ally == caster:
				continue
			var amount := Spells.heal_amount(caster, spell, ally)
			if amount <= best_amount:
				continue
			# Cheapest reachable cell the spell reaches the ally from.
			var cell_found := false
			var cast_cell := caster.cell
			for cell in cells:
				if Spells.reaches(s, BattleMap.distance(cell, ally.cell), caster) \
						and (not cell_found or cells[cell] < cells[cast_cell]):
					cast_cell = cell
					cell_found = true
			if cell_found:
				best_spell = s
				best_target = ally
				best_cell = cast_cell
				best_amount = amount
	if not best_target:
		return false
	await _pan(caster, battle)
	var map: BattleMap = battle.map
	await caster.move_along(map.build_path(reach.parents, caster.cell, best_cell))
	battle.cursor.cell = best_target.cell
	await battle.actions.cast_heal(caster, best_target, best_spell)
	return true
