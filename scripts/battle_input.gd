class_name BattleInput
extends Node
## Player input: the browse/select/menu/targeting state machine (Battle.state),
## the cursor, selecting and moving units, and the info screens. Owns the state of
## whatever the player is doing with the selected unit. Its parts, in their own
## files: the menus (BattleMenus), targeting (BattleTargeting), the trade screen
## (BattleTrade) and the prep screen's Check Map (BattleFormation). What actually
## happens when a unit acts lives in BattleActions.

## Emitted with the picked index when a `choose` prompt is answered.
signal choice_made(index: int)

var battle: Battle

var menus := BattleMenus.new(self)
var targeting := BattleTargeting.new(self)
var trade := BattleTrade.new(self)
var shop := BattleShop.new(self)
var convoy := BattleConvoy.new(self)
var ranch := BattleRanch.new(self)
var formation := BattleFormation.new(self)

## The selected unit bobs faster while it's selected (Unit.lifted).
var selected: Unit:
	set(value):
		if is_instance_valid(selected):
			selected.lifted = false
		selected = value
		if value:
			value.lifted = true
var origin_cell := Vector2i.ZERO
var reach := {}
## Set once the selected unit trades or unloads; its move can no longer be undone.
var move_committed := false
## Unit (either side) under the cursor while browsing, whose ranges are shown, or null.
var hovered: Unit
## MOV the selected unit may spend on this move (its MOV, or what's left for Canto),
## and what its last move cost.
var move_budget := 0.0
var moved_cost := 0.0
## The selected unit's tiles_moved before this move, so undoing the move restores it.
var tiles_before_move := 0
## True while the selected unit is on its Canto move (picking where to go, or at
## the Wait menu after it): it can only wait afterwards.
var canto_move := false
## How far the current Canto move may go from where it acted, in tiles (0: no limit;
## Skirmish: 1). See Skills.canto_tiles.
var canto_tiles := 0
## The last action confirmed ("dance", "attack", "steal", "open"...), for Canto that
## only follows some (Skills "canto_after").
var last_action := ""
## Planned path for the selected unit; follows the cursor's trail when it can.
var arrow: Array[Vector2i] = []
## The last cell in the selected unit's reach the cursor was on: where it stands to
## act on a unit picked straight from the map, if it can from there.
var last_reach_cell := Vector2i.ZERO
## Unit picked from the map while moving (Z on an enemy or a hurt ally): after the
## move, the menu for acting on it opens with it as the target.
var quick_target: Unit
## Unit shown on the stats screen, and the state to return to when it closes.
var status_unit: Unit
var status_return_state := Battle.State.IDLE


# --- Input --------------------------------------------------------------------

## Q/E (zoom_out/zoom_in) held down, so a trigger pull steps only once.
var _cycle_held := {}


## Q/E while choosing whom to attack: the next weapon or spell that reaches the target.
## Taken here, before the battle camera can use them for zooming.
func _input(event: InputEvent) -> void:
	# Q/E on the unit list: its page.
	if battle.state == Battle.State.UNIT_LIST:
		for action in ["zoom_out", "zoom_in"]:
			if event.is_action_pressed(action):
				if not _cycle_held.get(action, false):
					battle.ui.unit_list.change_page(1 if action == "zoom_in" else -1)
					Sound.play("cursor")
				_cycle_held[action] = true
				get_viewport().set_input_as_handled()
			elif event.is_action_released(action):
				_cycle_held[action] = false
		return
	if battle.state != Battle.State.TARGETING or targeting.mode not in ["attack", "spell"] \
			or battle.ui.awaiting_confirm():
		return
	for action in ["zoom_out", "zoom_in"]:
		if event.is_action_pressed(action):
			if not _cycle_held.get(action, false):
				Sound.play("cursor" if targeting.cycle_weapon(1 if action == "zoom_in" else -1) else "invalid")
			_cycle_held[action] = true
			get_viewport().set_input_as_handled()
		elif event.is_action_released(action):
			_cycle_held[action] = false


func _unhandled_input(event: InputEvent) -> void:
	# The notice box and level-up window take their own keys (UI._unhandled_input), and
	# can come up mid-scene, so leave the keys to them.
	if battle.state == Battle.State.BUSY or battle.ui.awaiting_confirm():
		return
	var dir := _dir_from(event)
	var accept := event.is_action_pressed("confirm")
	var cancel := event.is_action_pressed("cancel")
	var danger := event.is_action_pressed("danger_zone")
	var info := event.is_action_pressed("unit_info")
	var next := event.is_action_pressed("next_unit")
	var skip := event.is_action_pressed("skip")
	if dir == Vector2i.ZERO and not accept and not cancel and not danger and not info and not next and not skip:
		return
	get_viewport().set_input_as_handled()
	_input_sound(dir, accept, cancel)

	# Map-view shortcuts, available while browsing or choosing where to move.
	if battle.state in [Battle.State.IDLE, Battle.State.SELECTED, Battle.State.FORMATION]:
		if danger:
			battle.danger_on = not battle.danger_on
			battle.refresh_threat()
			return
		if info:
			var u := battle.shown_unit_at(battle.cursor.cell)
			if u:
				open_status(u)
			return

	match battle.state:
		Battle.State.IDLE:
			if next:
				jump_to_next_unit()
			elif dir != Vector2i.ZERO:
				move_cursor(dir)
			elif accept:
				var u := battle.shown_unit_at(battle.cursor.cell)
				if u and u.team == Unit.Team.PLAYER and not u.has_acted and not Statuses.restricts(u, "act") \
						and not Statuses.is_berserk(u):
					select(u)
				elif u and Factions.hostile(u.team, Unit.Team.PLAYER):
					toggle_mark(u)
				else:
					# An empty tile, a unit that already acted, or one that's no threat.
					open_map_menu()
		Battle.State.FORMATION:
			if next:
				jump_to_next_unit()
			elif dir != Vector2i.ZERO:
				move_cursor(dir)
			elif accept:
				formation.accept()
			elif cancel and formation.held:
				formation.drop_held()
			elif cancel:
				formation.leave()
		Battle.State.SELECTED:
			if dir != Vector2i.ZERO:
				move_cursor(dir)
				update_arrow(battle.cursor.cell)
				if reach.cells.has(battle.cursor.cell):
					last_reach_cell = battle.cursor.cell
			elif accept and reach.cells.has(battle.cursor.cell):
				move_selected(battle.cursor.cell)
			elif accept:
				var u := battle.unit_at(battle.cursor.cell)
				if u and not canto_move:
					move_to_act_on(u)
			elif cancel and canto_move:
				finish_action(true)
			elif cancel:
				battle.map.clear_ranges()
				battle.cursor.cell = selected.cell
				selected = null
				battle.state = Battle.State.IDLE
				refresh_info()
		Battle.State.UNIT_LIST:
			var list := battle.ui.unit_list
			if dir.y != 0:
				list.move(dir.y)
			elif dir.x != 0:
				list.change_sort(dir.x)
			elif next:
				list.change_side(1)
			elif accept and list.selected_unit():
				close_unit_list()
			elif info and list.selected_unit():
				open_status(list.selected_unit())
			elif cancel:
				close_unit_list()
		Battle.State.DIALOGUE:
			if skip:
				battle.events.skip()
			elif accept:
				battle.ui.dialogue.advance()
		Battle.State.CHOICE:
			if dir.y != 0:
				battle.ui.menu_move(dir.y)
			elif accept or cancel:
				battle.ui.hide_menu()
				choice_made.emit(battle.ui.menu_index if accept else battle.ui.menu_options.size() - 1)
		Battle.State.OPTIONS:
			if dir.y != 0:
				battle.ui.options_screen.move(dir.y)
			elif dir.x != 0:
				battle.ui.options_screen.change(dir.x)
			elif accept or cancel:
				battle.ui.options_screen.close()
				# Units that can't act don't redraw on their own (the HP bars option).
				for u in battle.units():
					u.queue_redraw()
				browse()
		Battle.State.OBJECTIVE:
			# Left/Right: page; Z or X: close.
			if accept or cancel:
				battle.ui.hide_situation()
				browse()
			elif dir.x != 0:
				battle.ui.situation_screen.change_page(dir.x)
		Battle.State.STATUS:
			# Browsing: Up/Down = unit, Left/Right = page, D = detail mode, X = close,
			# Z = the unit it carries or is carried by (as in Thracia 776).
			# Detail mode: arrows move the highlight, D or X go back to browsing.
			var screen := battle.ui.status_screen
			if screen.detail:
				if dir != Vector2i.ZERO:
					screen.move_detail(dir)
				elif info or cancel:
					screen.exit_detail()
			elif dir.y != 0:
				cycle_status(dir.y)
			elif dir.x != 0:
				screen.change_page(dir.x)
			elif info:
				screen.enter_detail()
			elif accept and screen.linked_unit():
				status_unit = screen.linked_unit()
				battle.ui.show_status(status_unit)
			elif cancel:
				close_status()
		Battle.State.MENU:
			if dir.y != 0:
				battle.ui.menu_move(dir.y)
			elif accept and not battle.ui.menu_disabled.has(battle.ui.menu_index):
				battle.ui.hide_menu()
				menus.accept()
			elif cancel:
				battle.ui.hide_menu()
				menus.cancel()
		Battle.State.TARGETING:
			if dir != Vector2i.ZERO:
				targeting.step(dir)
			elif accept:
				targeting.accept()
			elif cancel:
				targeting.cancel()
		Battle.State.AREA_TARGET:
			if dir != Vector2i.ZERO:
				targeting.area_move(dir)
			elif accept:
				targeting.area_accept()
			elif cancel:
				targeting.area_cancel()
		Battle.State.TRADE:
			if dir != Vector2i.ZERO:
				trade.move(dir)
			elif accept:
				trade.accept()
			elif cancel:
				trade.cancel()
		Battle.State.CONVOY:
			if dir != Vector2i.ZERO:
				convoy.move(dir)
			elif accept:
				convoy.accept()
			elif cancel:
				convoy.cancel()
		Battle.State.SHOP:
			if dir != Vector2i.ZERO:
				shop.move(dir)
			elif accept:
				shop.accept()
			elif cancel:
				shop.cancel()
			elif danger:
				shop.toggle()
		Battle.State.RANCH:
			if dir != Vector2i.ZERO:
				ranch.move(dir)
			elif accept:
				ranch.accept()
			elif cancel:
				ranch.cancel()
			elif danger:
				ranch.toggle()
		Battle.State.GAME_OVER:
			# A won map's outro plays first.
			if accept:
				await battle.phases.play_outro()
			if Campaign.active:
				if accept:
					battle.phases.continue_campaign()
				elif cancel:
					Campaign.active = false
					get_tree().change_scene_to_file(MenuScreen.CAMPAIGN_SCENE)
			elif accept:
				get_tree().reload_current_scene()
			elif cancel:
				get_tree().change_scene_to_file(MenuScreen.LEVEL_SELECT_SCENE)


## Menu sounds for a key press. On the map, the cursor sounds only when it moves
## (move_cursor); dialogue and the options screen make their own. Confirm is
## "select" on the map, "confirm" in menus and "invalid" where it does nothing.
func _input_sound(dir: Vector2i, accept: bool, cancel: bool) -> void:
	var state := battle.state
	if state in [Battle.State.DIALOGUE, Battle.State.OPTIONS]:
		return
	if accept:
		if not _accept_valid():
			Sound.play("invalid")
		elif state in [Battle.State.IDLE, Battle.State.FORMATION, Battle.State.SELECTED, Battle.State.TARGETING,
				Battle.State.AREA_TARGET]:
			Sound.play("select")
		else:
			Sound.play("confirm")
	elif cancel and state != Battle.State.IDLE:
		Sound.play("cancel")
	elif dir != Vector2i.ZERO and not state in [Battle.State.IDLE, Battle.State.SELECTED, Battle.State.FORMATION]:
		Sound.play("cursor")


## Whether confirm does something here (the same checks _unhandled_input makes).
func _accept_valid() -> bool:
	var cell := battle.cursor.cell
	match battle.state:
		Battle.State.SELECTED:
			if reach.cells.has(cell):
				return true
			var u := battle.unit_at(cell)
			return u != null and not canto_move and not quick_cells(selected, u).is_empty()
		Battle.State.FORMATION:
			var held := formation.held
			if held == null:
				return true
			var u := battle.unit_at(cell)
			return u == held or (formation.can_place(held, cell) and (u == null or formation.can_place(u, held.cell)))
		Battle.State.AREA_TARGET:
			return Spells.can_cast_at(selected, targeting.active_spell, cell, battle.targets(), battle.map)
		Battle.State.UNIT_LIST:
			return battle.ui.unit_list.selected_unit() != null
		Battle.State.MENU:
			return not battle.ui.menu_disabled.has(battle.ui.menu_index)
		Battle.State.SHOP:
			return shop.can_accept()
		Battle.State.CONVOY:
			return convoy.can_accept()
		Battle.State.RANCH:
			return ranch.can_accept()
	return true


func _dir_from(event: InputEvent) -> Vector2i:
	if event.is_action_pressed("ui_left", true):
		return Vector2i.LEFT
	if event.is_action_pressed("ui_right", true):
		return Vector2i.RIGHT
	if event.is_action_pressed("ui_up", true):
		return Vector2i.UP
	if event.is_action_pressed("ui_down", true):
		return Vector2i.DOWN
	return Vector2i.ZERO


func move_cursor(dir: Vector2i) -> void:
	var cell := (battle.cursor.cell + dir).clamp(Vector2i.ZERO, Vector2i(battle.map.cols - 1, battle.map.rows - 1))
	if cell != battle.cursor.cell:
		Sound.play("cursor")
	battle.cursor.cell = cell
	refresh_info()


## Moves the cursor to the next player unit that hasn't acted, in roster order,
## wrapping around (FE's L button). On another side's unit, goes to the next unit
## of that side instead.
func jump_to_next_unit() -> void:
	var here := battle.shown_unit_at(battle.cursor.cell)
	var units: Array[Unit] = []
	if here and here.team != Unit.Team.PLAYER:
		units = battle.shown_units_of(here.team)
	else:
		for u in battle.shown_units_of(Unit.Team.PLAYER):
			if waiting(u):
				units.append(u)
	if units.is_empty():
		return
	var i := units.find(here)
	battle.cursor.cell = units[(i + 1) % units.size()].cell
	Sound.play("cursor")
	refresh_info()


func open_map_menu() -> void:
	battle.ui.hide_info()
	var options: Array[String] = ["Units", "Situation", "Options", "Suspend", "Restart", "Quit", "End Turn"]  # i18n
	if battle.phases.can_rewind():
		options.insert(3, "Rewind")  # i18n
	menus.open("map", options)


## Whether the player's unit `u` still waits for orders this phase: not one that acted,
## nor a Berserk one, which acts on its own at the end of the phase.
func waiting(u: Unit) -> bool:
	return not u.has_acted and not Statuses.is_berserk(u)


## End Turn with units still waiting asks first; Cancel is selected by default.
func confirm_end_turn() -> void:
	var count := battle.units_of(Unit.Team.PLAYER).filter(waiting).size()
	if count == 0 or not Settings.value("end_turn_warning"):
		battle.phases.end_player_phase()
		return
	var options: Array[String] = ["Cancel", "End Turn"]  # i18n
	menus.open("end_turn", options, tr_n("End turn? %d unit hasn't acted", "End turn? %d units haven't acted",
		count) % count)


## Asks the player to pick one of `options` mid-action (e.g. which skill to forget)
## and returns its index. Cancel picks the last option, so make that the safe one.
func choose(options: Array[String], title: String) -> int:
	var previous := battle.state
	battle.state = Battle.State.CHOICE
	battle.ui.show_menu(options, battle.cursor.cell, title)
	var index: int = await choice_made
	battle.state = previous
	return index


func refresh_info() -> void:
	# It asks about every unit on the map several times (hover ranges, the objective's
	# count): with skills checked once per unit, a crowded map keeps up with the cursor.
	Skills.cached(_refresh_info)


func _refresh_info() -> void:
	var cell := battle.cursor.cell
	var terrain := battle.map.terrain_at(cell)
	# A unit that counts as terrain shows as a breakable tile: its name and HP.
	if battle.map.terrain_unit_at(cell) and not battle.shown_unit_at(cell):
		terrain = terrain.duplicate()
		terrain.name = battle.map.breakable_name(cell)
	battle.ui.update_info(battle.shown_unit_at(cell), terrain, cell, battle.map.breakable_hp(cell),
		battle.map.max_tile_hp(cell))
	# The objective window shows while browsing the map, not while a unit is moving.
	if Settings.value("objective_window") and battle.state in [Battle.State.IDLE, Battle.State.FORMATION]:
		battle.ui.show_goal(battle.goal_lines(), battle.cursor.cell)
	else:
		battle.ui.hide_goal()
	update_hover()


# --- Selecting and moving -----------------------------------------------------

func select(u: Unit) -> void:
	selected = u
	move_committed = false
	quick_target = null
	origin_cell = u.cell
	move_budget = u.mov
	moved_cost = 0.0
	reach = battle.map.get_reachable(u, battle.units())
	show_unit_ranges(u, reach)
	battle.ui.hide_goal()
	_start_path()


## Shows a unit's move (blue), attack (red), status spell (yellow) and support
## (green) ranges. Cells in reach that friendly units stand on are blue too (it can
## pass through them), though it can only act from where it can stop.
func show_unit_ranges(u: Unit, unit_reach: Dictionary) -> void:
	var cells: Dictionary = unit_reach.cells
	var through: Array = unit_reach.through
	var outside := func(found: Array) -> Array:
		return found.filter(func(c: Vector2i) -> bool: return not through.has(c))
	battle.map.show_ranges(cells.keys() + through, outside.call(battle.map.get_attack_cells(cells, battle.offense_ranges(u))),
		outside.call(battle.map.get_attack_cells(cells, Skills.as_own_phase(u, u.spell_ranges.bind(true)))),
		outside.call(battle.map.get_attack_cells(cells, battle.status_ranges(u))))


## An action's ranges from where `u` stands (the action menu and targeting): attack
## (red), support (green) and status spell (yellow) reaches, with `target` shaded on top.
func show_action_ranges(u: Unit, ranges: Dictionary, target := Vector2i(-1, -1)) -> void:
	var here := {u.cell: 0}
	var map := battle.map
	var cells := func(kind: String) -> Array:
		var r: Array[Vector2i] = []
		r.assign(ranges.get(kind, []))
		return map.get_attack_cells(here, r)
	map.area_cells = [target] if target != Vector2i(-1, -1) else []
	map.show_ranges([], cells.call("attack"), cells.call("support"), cells.call("status"))


## {"attack", "support", "status"} reaches of weapon `w`.
func weapon_reach(u: Unit, w: Dictionary) -> Dictionary:
	var r: Array[Vector2i] = [Vector2i(w.min_rng, w.max_rng + Skills.range_bonus(u, w.type, w.max_rng))]
	return {"attack": r}


## {"attack", "support", "status"} reaches of spells `spell_names` (as hovering a unit
## shows them: an area spell reaches its cast range plus its radius).
func spell_reach(u: Unit, spell_names: Array) -> Dictionary:
	var result := {"attack": [] as Array[Vector2i], "support": [] as Array[Vector2i], "status": [] as Array[Vector2i]}
	for s: String in spell_names:
		var kind := "support" if Spells.is_support(s) else ("status" if Spells.get_spell(s).get("status_only", false) else "attack")
		var r := Spells.reach_ranges(s, u)
		if not result[kind].has(r):
			result[kind].append(r)
	return result


## Starts picking where the selected unit moves (SELECTED), from where it stands.
func _start_path() -> void:
	arrow = [selected.cell]
	battle.map.arrow_path = arrow.duplicate()
	last_reach_cell = selected.cell
	battle.cursor.cell = selected.cell
	battle.state = Battle.State.SELECTED
	refresh_info()


## Extends the arrow along the cursor's trail while that stays one of the cheapest
## paths there (so tracing a detour never costs canto MOV); otherwise the cheapest
## path. Hidden while out of range.
func update_arrow(target: Vector2i) -> void:
	if target != selected.cell and not reach.parents.has(target):
		arrow = []
	elif arrow.has(target):
		arrow = arrow.slice(0, arrow.find(target) + 1)
	elif not arrow.is_empty() and BattleMap.distance(arrow[-1], target) == 1 \
			and path_cost(arrow) + battle.map.unit_cost(selected, target) <= move_budget:
		arrow.append(target)
	else:
		arrow = battle.map.build_path(reach.parents, selected.cell, target)
	if reach.cells.has(target) and path_cost(arrow) > reach.cells[target] + 0.001:
		arrow = battle.map.build_path(reach.parents, selected.cell, target)
	battle.map.arrow_path = arrow.duplicate()


func path_cost(path: Array[Vector2i]) -> float:
	var total := 0.0
	for c in path.slice(1):
		total += battle.map.unit_cost(selected, c)
	return total


func move_selected(dest: Vector2i) -> void:
	battle.state = Battle.State.BUSY
	battle.map.clear_ranges()
	battle.ui.hide_info()
	var path := arrow if not arrow.is_empty() and arrow[-1] == dest \
		else battle.map.build_path(reach.parents, selected.cell, dest)
	moved_cost = path_cost(path)
	tiles_before_move = selected.tiles_moved
	await selected.move_along(path)
	# The danger zone as it would be with the unit here (it blocks enemies' paths
	# now, and its old cell is free), while it still picks its action.
	battle.refresh_threat()
	# An area event's scene commits the move (it can't be undone after a cutscene).
	if await battle.events.on_area(selected):
		move_committed = true
		if battle.phases.check_game_over():
			return
		if not is_instance_valid(selected) or selected.hp <= 0 or selected.team != Unit.Team.PLAYER:
			finish_action(true)
			return
	if canto_move:
		menus.open_canto_menu()
	elif quick_target:
		_open_quick_menu()
	else:
		menus.open_unit_menu()


## X at the unit menu: back to where it started its move, picking where to go again.
func undo_move() -> void:
	selected.set_cell(origin_cell)
	selected.tiles_moved = tiles_before_move
	battle.refresh_threat()
	if canto_move:
		_pick_canto_move()
	else:
		select(selected)


## Z on a unit while picking where to move: an enemy to attack, or a hurt ally
## to heal. Moves to a cell it can do that from (the last cell in its reach the
## cursor was on, if it can from there; otherwise the nearest one to it), then
## opens the menu for it with that unit as the target. Does nothing if no cell works.
func move_to_act_on(u: Unit) -> void:
	var cells := quick_cells(selected, u)
	if cells.is_empty():
		return
	var dest: Vector2i = cells[0]
	for c in cells:
		var closer := BattleMap.distance(c, last_reach_cell) < BattleMap.distance(dest, last_reach_cell)
		var as_close := BattleMap.distance(c, last_reach_cell) == BattleMap.distance(dest, last_reach_cell)
		if closer or (as_close and reach.cells[c] < reach.cells[dest]):
			dest = c
	quick_target = u
	update_arrow(dest)
	move_selected(dest)


## Cells in the selected unit's reach from which it could act on `target`: hit it
## with a weapon or an attack spell (a foe), or heal it (a hurt ally).
func quick_cells(u: Unit, target: Unit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not battle.targets().has(target):
		return result
	for c in reach.cells:
		if _can_act_on_from(u, target, BattleMap.distance(c, target.cell)):
			result.append(c)
	return result


func _can_act_on_from(u: Unit, target: Unit, dist: int) -> bool:
	var foe := Factions.hostile(u.team, target.team)
	if foe:
		for w in u.weapons():
			if u.reaches(w, dist):
				return true
	elif not Factions.friendly(u.team, target.team) or target.hp >= target.max_hp:
		return false
	for s in u.spells if u.can_use_magic() else []:
		var spell := Spells.get_spell(s)
		var wanted := "enemy" if foe else "ally"
		if spell.target == wanted and Spells.can_afford(u, s) and Spells.reaches(s, dist, u):
			return true
	return false


## After a move to act on `quick_target`: its weapon menu (a foe in weapon range)
## or the magic menu, which then target it first. The unit menu if neither fits now.
func _open_quick_menu() -> void:
	var target := quick_target
	quick_target = null
	targeting.preferred = target
	if not battle.targets().has(target):
		menus.open_unit_menu()
	elif Factions.hostile(selected.team, target.team) and selected.weapons().any(func(w: Dictionary) -> bool:
			return selected.reaches(w, BattleMap.distance(selected.cell, target.cell))):
		menus.open_attack_menu()
	elif battle.actions.castable_spells(selected).any(func(s: String) -> bool:
			return Spells.targets_for(selected, s, battle.targets()).has(target)):
		menus.open_magic_menu()
	else:
		menus.open_unit_menu()


## Ends the selected unit's action. Galeforce-style skills let it act again; Canto
## lets it move with the MOV it has left, unless `no_canto` (it waited, or that
## was its Canto move).
func finish_action(no_canto := false) -> void:
	if canto_move:
		no_canto = true
		canto_move = false
	# Before canto or a bonus action: the zone without whoever the action killed.
	battle.refresh_threat()
	if is_instance_valid(selected):
		selected.bonus_only = ""
		if selected.hp > 0 and _offer_bonus_action():
			return
	if is_instance_valid(selected) and selected.hp > 0:
		if selected.refresh_pending:
			selected.refresh_pending = false
			battle.cursor.cell = selected.cell
		elif not no_canto and start_canto():
			return
		else:
			selected.has_acted = true
			battle.cursor.cell = selected.cell
	# The next unit's actions start afresh (an action like Visit doesn't set one).
	last_action = ""
	selected = null
	quick_target = null
	targeting.preferred = null
	battle.map.clear_ranges()
	if battle.phases.check_game_over():
		return
	var all_acted := not battle.units_of(Unit.Team.PLAYER).any(waiting)
	if all_acted and Settings.value("auto_end_turn"):
		battle.phases.end_player_phase()
		return
	battle.state = Battle.State.IDLE
	refresh_info()


## Encore and Double Cast (Skills "bonus_action"): once per turn, after Dancing or
## casting, the unit's menu comes back with just that command and Wait; Flourish and
## Leverage bring back Attack (or Magic) the same way. Returns whether it did.
func _offer_bonus_action() -> bool:
	if selected.escaped or selected.carried_by or battle.phases.check_game_over():
		return false
	for skill in Skills.of(selected):
		var kind: String = Skills.get_data(skill).get("bonus_action", "")
		# Leverage: a movement command, then an attack. Not once per turn: nothing but
		# the attack can follow, so it can't repeat.
		if kind == "leverage" and BattleActions.command_is(last_action, "movement") 				and battle.actions.can_attack_any(selected):
			_offer_bonus(skill, "Attack")  # i18n
			return true
		if selected.bonus_used:
			continue
		var dance := kind == "dance" and last_action == "dance" and not battle.actions.dance_targets(selected).is_empty()
		var magic := kind == "magic" and last_action == "spell" and not battle.actions.castable_spells(selected).is_empty()
		# Flourish: a spell, then a weapon attack, or the other way round.
		var strike := kind == "flourish" and last_action == "spell" and battle.actions.can_attack_any(selected)
		var spell := kind == "flourish" and last_action in ["attack", "ranged_attack"] \
			and not battle.actions.castable_spells(selected).is_empty()
		if dance or magic or strike or spell:
			selected.bonus_used = true
			_offer_bonus(skill, "Dance" if dance else ("Attack" if strike else "Magic"))  # i18n
			return true
	return false


## The unit menu with just `command` and Wait, after `skill`'s bonus action.
func _offer_bonus(skill: String, command: String) -> void:
	selected.bonus_only = command
	move_committed = true
	battle.map.clear_ranges()
	battle.cursor.cell = selected.cell
	selected.popup(skill, Color.GOLD)
	menus.open_unit_menu()


## Canto: if the selected unit can still move somewhere with the MOV left, lets
## the player pick where (SELECTED, with only movement shown), then Wait. Returns
## whether it did. Also X at the unit menu after an action that keeps the turn
## (Talk, Trade...): backing out gives up the rest of the turn for the move.
func start_canto() -> bool:
	var rules := Skills.map_rules(selected)
	var allowed := rules.has("canto") or (last_action != "" and Skills.canto_after(selected, last_action))
	# A limited canto_after move (Skirmish: 1 tile); full Canto has no limit.
	canto_tiles = 0 if rules.has("canto") or last_action == "" else Skills.canto_tiles(selected, last_action)
	last_action = ""
	# Not once it has left the map (Escape) or been picked up.
	if not allowed or selected.escaped or selected.carried_by or battle.phases.check_game_over():
		return false
	# Gallop: the Canto move has its full MOV.
	var left := float(selected.mov) if rules.has("gallop") else move_budget - moved_cost
	origin_cell = selected.cell
	if _canto_reach(left).cells.size() <= 1:
		return false
	canto_move = true
	selected.bonus_only = ""
	move_committed = false
	move_budget = left
	origin_cell = selected.cell
	_pick_canto_move()
	selected.popup(tr("Canto"), Color.LIGHT_SKY_BLUE)
	return true


func _pick_canto_move() -> void:
	moved_cost = 0.0
	reach = _canto_reach(move_budget)
	battle.map.show_ranges(reach.cells.keys() + reach.through, [])
	_start_path()


## Where the Canto move can go with `budget`: within canto_tiles of where it acted
## when that's limited.
func _canto_reach(budget: float) -> Dictionary:
	var r: Dictionary = battle.map.get_reachable(selected, battle.units(), budget)
	if canto_tiles > 0:
		for c: Vector2i in r.cells.keys():
			if BattleMap.distance(c, origin_cell) > canto_tiles:
				r.cells.erase(c)
		r.through = r.through.filter(func(c: Vector2i) -> bool: return BattleMap.distance(c, origin_cell) <= canto_tiles)
		# The arrow's paths too, or it still points past the limit (where the unit
		# can't go).
		for c: Vector2i in r.parents.keys():
			if not r.cells.has(c) and not r.through.has(c):
				r.parents.erase(c)
	return r


# --- Map info: unit ranges, marks, stats screen, unit list, objective ---------

## Back to looking around the map: the player phase, or Check Map before the battle.
func browse() -> void:
	battle.state = Battle.State.FORMATION if formation.active else Battle.State.IDLE
	refresh_info()


## While browsing, shows the move/attack ranges of whichever unit is under the cursor.
func update_hover() -> void:
	if battle.state != Battle.State.IDLE and battle.state != Battle.State.FORMATION:
		return
	hovered = battle.shown_unit_at(battle.cursor.cell)
	if not hovered:
		battle.map.clear_ranges()
	elif hovered.team != Unit.Team.PLAYER:
		# AI units show where their behavior lets them act (a boss: just its tile).
		# Allies in its way show as passable only when its behavior lets it move freely.
		var full: Dictionary = battle.map.get_reachable(hovered, battle.units())
		var cells := EnemyAI.movement_cells(hovered, battle)
		var through: Array = full.through if cells.size() == full.cells.size() else []
		show_unit_ranges(hovered, {"cells": cells, "parents": full.parents, "through": through})
	else:
		show_unit_ranges(hovered, battle.map.get_reachable(hovered, battle.units()))


## Z on an enemy adds/removes its threat from the red overlay.
func toggle_mark(u: Unit) -> void:
	if battle.marked.has(u):
		battle.marked.erase(u)
	else:
		battle.marked.append(u)
	battle.refresh_threat()


func open_status(u: Unit) -> void:
	status_return_state = battle.state
	status_unit = u
	battle.state = Battle.State.STATUS
	battle.ui.hide_info()
	battle.ui.show_status(u)


## Up/Down flips through the shown unit's side, in roster order. A carried unit sits
## right after its carrier: Up goes back to the carrier, Down to the one after it.
func cycle_status(step: int) -> void:
	var carrier := status_unit.carried_by
	if carrier and step < 0:
		status_unit = carrier
	else:
		var anchor := carrier if carrier else status_unit
		var side := battle.shown_units_of(anchor.team)
		status_unit = side[wrapi(side.find(anchor) + step, 0, side.size())]
	battle.ui.show_status(status_unit)


## Back to where the stats screen was opened from, on the unit it was flipped to
## (the cursor goes to it while browsing; the unit list selects it). On a carried
## unit, that's its carrier.
func close_status() -> void:
	battle.ui.hide_status()
	battle.state = status_return_state
	var shown := status_unit.carried_by if status_unit.carried_by else status_unit
	if status_return_state == Battle.State.UNIT_LIST:
		battle.ui.unit_list.select_unit(shown)
		return
	if status_return_state in [Battle.State.IDLE, Battle.State.FORMATION] and battle.units().has(shown):
		battle.cursor.cell = shown.cell
	refresh_info()


func open_unit_list() -> void:
	battle.state = Battle.State.UNIT_LIST
	battle.ui.hide_info()
	battle.ui.unit_list.open(battle.shown_units(),
		"%s · %s" % [tr(Levels.get_level(Levels.selected).name), battle.turn_text()])


## Closes the list with the cursor on the unit selected in it.
func close_unit_list() -> void:
	var list := battle.ui.unit_list
	var target := list.selected_unit()
	list.close()
	if target and battle.units().has(target):
		battle.cursor.cell = target.cell
	browse()


## Map menu > Situation's sides: one row for each side with units, the player's own
## first, then its guests, then the rest in phase order: {"key" (a Minimap marker),
## "name", "affiliation" (the name of the level's for the side, else of the one most of
## its units share), "leader" (see _side_leader), "units", "stance" toward the player
## (a SituationScreen.STANCES id), "attacks": [keys of the sides shown it's
## hostile to]}. Carried units count; escaped ones and scenery (unselectable) don't,
## nor reinforcements still to come.
func side_rows(level: Dictionary) -> Array:
	var members := {}
	for u in battle.all_units():
		if u.escaped or Skills.flag(u, "unselectable"):
			continue
		var key: String = "guest" if u.team == Unit.Team.PLAYER and u.guest else Factions.KEYS[u.team]
		if not members.has(key):
			members[key] = []
		members[key].append(u)
	var keys: Array[String] = []
	for key: String in ["player", "guest", "enemy", "other", "neutral", "ally"]:
		if members.has(key):
			keys.append(key)
	var rows := []
	for key in keys:
		var team := _team_of(key)
		var stance := "You" if key == "player" else "Hostile" if Factions.hostile(team, Unit.Team.PLAYER) 			else "Allied" if key in ["guest", "ally"] else "Not hostile"
		var attacks := keys.filter(func(k: String) -> bool: return Factions.hostile(team, _team_of(k)))
		rows.append({"key": key, "name": tr("Guest") if key == "guest" else tr(Factions.NAMES[team]),
			"affiliation": _side_affiliation(level, team, members[key]), "leader": _side_leader(level, key, members[key]),
			"units": members[key].size(), "stance": stance, "attacks": attacks})
	return rows


static func _team_of(key: String) -> Unit.Team:
	return Unit.Team.PLAYER if key == "guest" else Factions.from_key(key) as Unit.Team


## The translated name of a side's affiliation: the level's for it, else the one most of
## `units` share, else "".
static func _side_affiliation(level: Dictionary, team: Unit.Team, units: Array) -> String:
	var id := Affiliations.for_side(level, team)
	if id == "":
		var counts := {}
		for u: Unit in units:
			if u.affiliation != "":
				counts[u.affiliation] = counts.get(u.affiliation, 0) + 1
		for a: String in counts:
			if id == "" or counts[a] > counts[id]:
				id = a
	return TranslationServer.translate(Affiliations.get_data(id).get("name", ""))


## Who leads a side: the level's "leaders" entry for it (by side key, "guest" for the
## guests), else the player's Lord (Objectives.leader_name) or another side's first
## boss among `units`, else "".
static func _side_leader(level: Dictionary, key: String, units: Array) -> String:
	var named: String = level.get("leaders", {}).get(key, "")
	if named != "":
		return named
	if key == "player":
		return Objectives.leader_name(level)
	if key == "guest":
		return ""
	for u: Unit in units:
		if u.is_boss:
			return u.display_name()
	return ""


## Map menu > Situation (SituationScreen): the victory text and its progress, the
## defeat conditions, the turn and every side's units, beside the map as it stands
## with the cursor on it.
func open_situation() -> void:
	var level := Levels.get_level(Levels.selected)
	var objective := Objectives.of(level)
	var names := SituationScreen.split_name(tr(level.name))
	var board := Minimap.board_of(battle, null)
	board["cursor"] = battle.cursor.cell
	var turn_limit: int = objective.turns if objective.type in ["survive", "defend"] 		else objective.get("turn_limit", 0)
	battle.state = Battle.State.OBJECTIVE
	battle.ui.show_situation({
		"chapter": names[0], "title": names[1], "turn": battle.turn, "turn_limit": turn_limit,
		"victory": Objectives.victory_text(objective, level), "goal_marker": SituationScreen.goal_marker(objective),
		"progress": Objectives.progress_text(objective, battle), "defeat": Objectives.defeat_lines(objective, level),
		"sides": side_rows(level), "gold": battle.gold, "board": board,
	})
