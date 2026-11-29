extends "res://tests/test_base.gd"
## Quality of life, info panel, unit list, objective, suspend/resume/restart, options, auto save, turn rewind.


# --- Quality of life ----------------------------------------------------------


func test_jump_to_next_unit() -> void:
	var waiting: Array = b.units_of(Unit.Team.PLAYER)
	b.cursor.cell = Vector2i(5, 5)  # empty tile
	await press(KEY_A)
	check_eq(b.cursor.cell, waiting[0].cell, "from an empty tile: first unit that hasn't acted")
	await press(KEY_A)
	check_eq(b.cursor.cell, waiting[1].cell, "then the next one")
	waiting[2].has_acted = true
	await press(KEY_A)
	check_eq(b.cursor.cell, waiting[3].cell, "units that already acted are skipped")
	b.cursor.cell = waiting[-1].cell
	await press(KEY_A)
	check_eq(b.cursor.cell, waiting[0].cell, "wraps around to the first")


func test_next_unit_of_another_side() -> void:
	var enemies: Array[Unit] = b.units_of(Unit.Team.ENEMY)
	b.cursor.cell = enemies[0].cell
	await press(KEY_A)
	check_eq(b.cursor.cell, enemies[1].cell, "on an enemy: the next enemy")
	b.cursor.cell = enemies[-1].cell
	await press(KEY_A)
	check_eq(b.cursor.cell, enemies[0].cell, "wrapping around")


func test_acted_unit_opens_map_menu() -> void:
	var lord := unit_named("Lord")
	lord.has_acted = true
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	check_eq(b.input.menus.context, "map", "Z on a unit that acted: the map menu, as on an empty tile")


func test_cursor_follows_info_screens() -> void:
	var players: Array[Unit] = b.units_of(Unit.Team.PLAYER)
	b.cursor.cell = players[0].cell
	await press(KEY_D)
	await press(KEY_DOWN)
	await press(KEY_X)
	check_eq(b.cursor.cell, players[1].cell, "closing the stats screen: the cursor is on the unit it was flipped to")
	# The unit list: X also leaves the cursor on the selected unit.
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Units")
	await press(KEY_DOWN)
	await press(KEY_DOWN)
	var picked: Unit = b.ui.unit_list.selected_unit()
	await press(KEY_X)
	check_eq(b.cursor.cell, picked.cell, "closing the unit list: the cursor is on its unit")
	# Stats opened from the list: flipping units moves the list's selection.
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Units")
	await press(KEY_D)
	await press(KEY_DOWN)
	var flipped: Unit = b.input.status_unit
	await press(KEY_X)
	check_eq(b.ui.unit_list.selected_unit(), flipped, "back in the list, on the unit flipped to")


func test_pick_target_from_map() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var other := _spawn_enemy(Vector2i(7, 7))
	lord.set_cell(Vector2i(3, 6))
	lord.items.assign([Items.make("Cheap Sword")])  # melee only
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_DOWN)
	for i in 3:
		await press(KEY_RIGHT)
	var hovered_cell: Vector2i = b.cursor.cell
	check(b.input.reach.cells.has(hovered_cell), "(the test's last hovered cell is in reach)")
	await press(KEY_UP)
	check_eq(b.cursor.cell, brig.cell, "cursor on the Brigand")
	await press(KEY_Z)
	check_eq(lord.cell, hovered_cell, "Z on an enemy: moves to the last cell hovered, as it can attack from there")
	check_eq(b.input.menus.context, "attack", "and picks the weapon")
	await press(KEY_Z)
	check_eq(b.input.targeting.targets[b.input.targeting.index], brig, "then targets that enemy, not another in range")
	check(b.input.targeting.targets.has(other), "(another enemy was in range)")
	# X goes back through the menus, and the move can be undone.
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	check_eq(lord.cell, Vector2i(3, 6), "undone like any move")
	# Hovering somewhere it can't attack from: the nearest cell that can.
	b.cursor.cell = lord.cell
	b.input.last_reach_cell = Vector2i(3, 5)
	b.cursor.cell = brig.cell
	await press(KEY_Z)
	check_eq(BattleMap.distance(lord.cell, brig.cell), 1, "moves next to it")
	check_eq(BattleMap.distance(lord.cell, Vector2i(3, 5)), 3, "on the cell nearest the last hovered")


func test_pick_ally_to_heal_from_map() -> void:
	var cleric := unit_named("Cleric")
	var lord := unit_named("Lord")
	isolate([cleric, lord])
	await process_frame
	cleric.set_cell(Vector2i(2, 6))
	lord.set_cell(Vector2i(5, 6))
	b.cursor.cell = cleric.cell
	await press(KEY_Z)
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	check_eq(b.state, b.State.SELECTED, "a healthy ally: nothing to do")
	lord.hp = 5
	await press(KEY_Z)
	check_eq(BattleMap.distance(cleric.cell, lord.cell), 1, "a hurt ally: moves next to it")
	check_eq(b.input.menus.context, "magic", "and opens the magic menu")
	await pick("Heal  4MP")
	check_eq(b.input.targeting.targets[b.input.targeting.index], lord, "targeting the ally")


func test_fast_forward_enemy_phase() -> void:
	Battle.speed_boost = 1.0  # this test checks the real game speed
	Input.action_press("cancel")
	await process_frame
	check_eq(Engine.time_scale, 1.0, "holding X on the player phase does nothing")
	b.enemy_phase = true
	await process_frame
	check_eq(Engine.time_scale, Settings.value("fast_forward_speed"), "holding X on the enemy phase speeds up the game")
	check(b.ui._fast_forward.visible, "with an on-screen indicator")
	Input.action_release("cancel")
	await process_frame
	check_eq(Engine.time_scale, 1.0, "back to normal when released")
	check(not b.ui._fast_forward.visible, "indicator hidden")
	b.enemy_phase = false


func test_level_up_layout() -> void:
	Battle.speed_boost = 1.0  # the gains come in a frame apart or more, so their order shows
	var lord := unit_named("Lord")
	var before := {}
	var gains := {}
	for key in Experience.STATS:
		before[key] = 5
		if key != "int":  # a stat that didn't rise still shows
			gains[key] = 1
	var rows: Dictionary = b.ui._level_rows
	b.ui.show_level_up(lord, before, gains)
	var order: Array[String] = []
	while b.ui._revealing:
		for key: String in rows:
			if rows[key][2].text != "" and not order.has(key):
				order.append(key)
		await process_frame
	check_eq(order, ["hp", "str", "dex", "agi", "mp", "lck", "def"] as Array[String],
		"gains come in down the left column, then the right")
	for pair in BattleUI.LEVEL_UP_LAYOUT:
		var left: Label = rows[pair[0]][0]
		var right: Label = rows[pair[1]][0]
		check(is_equal_approx(left.global_position.y, right.global_position.y) and left.global_position.x < right.global_position.x,
			"%s and %s side by side" % pair)
	check(rows.hp[0].global_position.y < rows.str[0].global_position.y, "HP above STR")
	check(rows.int[0].visible and rows.int[1].text == "5", "INT shows without a gain")
	while b.ui._level_up.visible:
		await process_frame


func test_level_up_waits_for_confirm() -> void:
	var lord := unit_named("Lord")
	b.ui.level_up_waits = true
	lord.exp_points = 95
	var done := [false]
	var run := func():
		await b.actions.gain_exp(lord, 33)
		done[0] = true
	run.call()
	var e := InputEventKey.new()
	e.physical_keycode = KEY_Z
	e.keycode = KEY_Z
	e.pressed = true
	while not b.ui._level_up.visible:
		await process_frame
	check(b.ui._revealing, "the gains come in one by one")
	b.ui._unhandled_input(e)
	await process_frame
	check(b.ui._level_up.visible, "Z while they do doesn't close the window...")
	while b.ui._revealing:
		await process_frame
	check(b.ui._skip_reveal, "...it shows the rest at once")
	await create_timer(2.6).timeout
	check(b.ui._level_up.visible, "level-up window still up after the old 2 s timeout")
	check(not done[0], "and the game waits")
	b.ui._unhandled_input(e)
	await process_frame
	await process_frame
	check(not b.ui._level_up.visible, "Z closes it")
	await create_timer(1.5).timeout
	check(done[0], "and the game carries on")
	check(not b.ui._exp.visible, "the EXP bar closes when it's done")


func test_end_turn_warning() -> void:
	var waiting: int = b.units_of(Unit.Team.PLAYER).size()
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("End Turn")
	check_eq(b.input.menus.context, "end_turn", "End Turn with units waiting asks first")
	check_eq(b.ui.menu_options, ["Cancel", "End Turn"], "Cancel is listed (and selected) first")
	check(b.ui._menu_prompt.text.contains("%d units haven't acted" % waiting), "the prompt says how many")
	await press(KEY_Z)
	check_eq(b.state, b.State.IDLE, "Z right away cancels")
	check(not b.enemy_phase, "turn not ended")
	await press(KEY_Z)
	await pick("End Turn")
	await pick("End Turn")
	check(b.enemy_phase or b.turn == 2, "confirming ends the turn")
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame


# --- Info panel, unit list, objective -----------------------------------------


func test_info_panel_terrain_bonus() -> void:
	var lord := unit_named("Lord")
	lord.set_cell(Vector2i(4, 0))  # forest: DEF +1, AVO +20
	b.cursor.cell = lord.cell
	b.input.refresh_info()
	check_eq([b.ui._terrain_name.text, b.ui._terrain_bonus.text], ["Forest", "DEF +1 · AVO +20"], "foot unit sees the forest bonus")
	lord.move_type = "flying"
	b.input.refresh_info()
	check_eq(b.ui._terrain_bonus.text, "No bonus (Flying)", "a flier gets no terrain bonus")
	lord.move_type = "foot"
	b.map.set_terrain(Vector2i(5, 2), "=")
	b.cursor.cell = Vector2i(5, 2)
	b.input.refresh_info()
	check_eq([b.ui._terrain_name.text, b.ui._terrain_bonus.text], ["Path", "DEF +0 · AVO -20"], "negative bonuses read AVO -20, not AVO +-20")


func test_unit_list() -> void:
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Units")
	var list: UnitListScreen = b.ui.unit_list
	check_eq(b.state, b.State.UNIT_LIST, "map menu > Units opens the list")
	check(list.visible, "list shown")
	check_eq(list.all_units.size(), b.units().size(), "has every unit on the map")
	check_eq(list.units.size(), b.units_of(Unit.Team.PLAYER).size(), "opens on the army")
	# A: the next side.
	await press(KEY_A)
	check(not list.units.is_empty() and list.units.all(func(u: Unit) -> bool: return u.team == list.units[0].team)
		and list.units[0].team != Unit.Team.PLAYER, "A shows another side")
	# Q/E: the page.
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = pressed
		b.input._input(e)
	check_eq(list.PAGES[list.page], "Combat", "E: the next page")
	check(list._heads.get_children().any(func(n: Label) -> bool: return n.text == "Atk"), "with its columns")
	# Sort by level (the third column): highest first.
	await press(KEY_RIGHT)
	await press(KEY_RIGHT)
	check_eq(list.sort_key, "lv", "Right twice: sort by level")
	var levels: Array = list.units.map(func(u): return u.level)
	var sorted_levels := levels.duplicate()
	sorted_levels.sort()
	sorted_levels.reverse()
	check_eq(levels, sorted_levels, "sorted high to low")
	# D opens the status screen; closing it comes back to the list.
	await press(KEY_DOWN)
	var picked := list.selected_unit()
	await press(KEY_D)
	check(b.state == b.State.STATUS and b.ui.status_screen.unit == picked, "D shows the unit's status")
	await press(KEY_X)
	check_eq(b.state, b.State.UNIT_LIST, "closing the status screen returns to the list")
	# Z jumps the cursor to the unit.
	await press(KEY_Z)
	check_eq(b.state, b.State.IDLE, "Z closes the list")
	check_eq(b.cursor.cell, picked.cell, "and puts the cursor on the unit")
	check(not list.visible, "list hidden")


func test_situation_screen() -> void:
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Situation")
	var screen: SituationScreen = b.ui.situation_screen
	check_eq(b.state, b.State.OBJECTIVE, "map menu > Situation opens it")
	check(screen.visible, "shown")
	var texts := _label_texts(screen)
	check(texts.has("River Crossing"), "names the map")
	check(texts.has("Defeat every enemy."), "victory condition")
	check(texts.has("Lord falls."), "defeat condition, naming the Leader")
	check(texts.has("%d enemies left" % b.foes_left(Unit.Team.PLAYER).size()), "the rout's progress")
	check(texts.has("1"), "turn number")
	check_eq(screen.info.sides.map(func(s: Dictionary) -> Array: return [s.key, s.name, s.units]),
		[["player", "Player", b.units_of(Unit.Team.PLAYER).size()], ["enemy", "Enemy", b.units_of(Unit.Team.ENEMY).size()]],
		"each side's units")
	await press(KEY_RIGHT)
	check_eq(screen.page, 1, "Right: the Forces page")
	check(_label_texts(screen).has("Toward you"), "its ledger")
	await press(KEY_LEFT)
	check_eq(screen.page, 0, "Left: back")
	check(texts.has(PrepUi.thousands(b.gold)), "the gold")
	check_eq(screen._map.board.units.size(), b.units().size(), "the map shows every unit")
	check_eq(screen._map.board.cursor, Vector2i(5, 5), "and the cursor")
	await press(KEY_X)
	check_eq(b.state, b.State.IDLE, "X closes it")
	check(not screen.visible, "and hides it")


## A situation with a limit, guests and a long goal: the header and column fit.
func test_situation_screen_layout() -> void:
	var screen: SituationScreen = b.ui.situation_screen
	screen.show_info({"chapter": "Chapter 12", "title": "The Long Road to Greywall", "turn": 19,
		"turn_limit": 24, "victory": "Seize the gatehouse of Greywall Keep with Rosalind within 24 turns.",
		"goal_marker": "marked", "progress": "", "defeat": ["Rosalind falls", "Turn 24 ends", "Captain Thorne falls",
		"Pell falls", "A Neutral unit gets next to your Leader"],
		"sides": _sides([["player", "Player", 12], ["guest", "Guest", 1], ["enemy", "Enemy", 30], ["other", "Other", 6],
			["neutral", "Neutral", 4], ["ally", "Ally", 3]]), "gold": 123456, "board": Minimap.board_of(b)})
	var labels := _labels(screen)
	var in_column := labels.filter(func(l: Label) -> bool: return SituationScreen.COLUMN.has_point(l.position))
	var lowest_text := 0.0
	var top_row := INF
	for l: Label in in_column:
		var bottom := l.position.y + PrepUi.text_height(l)
		if ["12", "1", "30", "6", "4", "3", "Player", "Guest", "Enemy", "Other", "Neutral", "Ally"].has(l.text):
			top_row = minf(top_row, l.position.y)
		else:
			lowest_text = maxf(lowest_text, bottom)
	check(lowest_text < top_row - 20, "the conditions end above the unit counts (%d < %d)" % [lowest_text, top_row])
	var title: Label = labels.filter(func(l: Label) -> bool: return l.text.begins_with("The Long"))[0]
	var tab: Label = labels.filter(func(l: Label) -> bool: return l.text == "Situation")[0]
	check(title.position.x + title.get_combined_minimum_size().x < tab.position.x, "the title stops before the tabs")
	for l: Label in in_column:
		check(l.position.x + l.get_combined_minimum_size().x <= SituationScreen.COLUMN.end.x, "'%s' fits across" % l.text)
	check(labels.any(func(l: Label) -> bool: return l.text == " / 24"), "the turn limit")
	# Forces with six sides: the ledger and the attack grid fit in their panel.
	screen.change_page(1)
	var lowest := 0.0
	for c in screen._content.get_children():
		if c is Control and SituationScreen.LEDGER.has_point(c.position):
			lowest = maxf(lowest, c.position.y + c.size.y)
	check(lowest <= SituationScreen.LEDGER.end.y, "the ledger and grid fit (%d)" % lowest)
	screen.close()


## Side rows for a layout test: [key, name, units] filled out.
func _sides(rows: Array) -> Array:
	return rows.map(func(r: Array) -> Dictionary: return {"key": r[0], "name": r[1], "units": r[2],
		"affiliation": "Mercenaries", "leader": "Captain Thorne", "stance": "Hostile", "attacks": ["player"]})


func _labels(node: Node) -> Array:
	var found := []
	for c in node.get_children():
		if c is Label and c.is_visible_in_tree():
			found.append(c)
		found.append_array(_labels(c))
	return found


func _label_texts(node: Node) -> Array:
	return _labels(node).map(func(l: Label) -> String: return l.text)


## The map as it stands marks the objective's tiles too, as the prep preview does.
func test_board_minimap_marks_objective() -> void:
	b.map.objective_cells = [Vector2i(0, 0)] as Array[Vector2i]
	var board := Minimap.board_of(b)
	check_eq(board.marked, [Vector2i(0, 0)], "the board carries the seize tile")
	var mini := Minimap.new()
	mini.board = board
	check(mini.legend().any(func(row: Array) -> bool: return row[0] == "marked"), "and draws it")
	mini.free()
	b.map.objective_cells = [] as Array[Vector2i]


## An army without a Leader loses when every unit falls, and says so.
func test_leaderless_army_defeat() -> void:
	var players: Array = Levels.get_level("river_crossing").players.duplicate(true)
	for d: Dictionary in players:
		d.erase("lord")
	Levels.patches["river_crossing"] = {"players": players}
	var level := Levels.get_level("river_crossing")
	check(not Objectives.has_lord(level), "the patched army has no Leader")
	check_eq(Objectives.defeat_lines({"type": "rout"}, level), ["All your units fall"] as Array[String],
		"the wipe line instead of the Leader's")
	var lord := unit_named("Lord")
	lord.hp = 0
	check_eq(Objectives.result(b), "", "a lost unit isn't defeat without a Leader")
	for u in b.units_of(Unit.Team.PLAYER):
		u.hp = 0
	check_eq(Objectives.result(b), "defeat", "losing them all is")
	Levels.patches = {}


## The victory text names the Leader and the seized tile; a level can write its own.
func test_objective_texts() -> void:
	var level := Levels.get_level("river_crossing")
	var seize := {"type": "seize", "cell": Vector2i(1, 4)}
	var tile: String = BattleMap.TERRAIN[level.layout[4][1]].name
	check_eq(Objectives.victory_text(seize, level), "Seize the %s with Lord." % tile, "seize: the tile and the Leader")
	check_eq(Objectives.victory_text(seize), "Seize the marked tile with your Leader.", "without a level")
	check_eq(Objectives.victory_text({"type": "escape", "cells": []}, level), "Escape with Lord.", "escape")
	check_eq(Objectives.victory_text({"type": "survive", "turns": 8}), "Survive for 8 turns.", "survive")
	check_eq(Objectives.victory_text({"type": "boss", "boss": "Garm", "turn_limit": 10}),
		"Defeat Garm within 10 turns.", "a turn limit")
	check_eq(Objectives.victory_text({"type": "seize", "cell": Vector2i.ZERO, "text": "Seize the gatehouse", "turn_limit": 6}, level),
		"Seize the gatehouse within 6 turns.", "a level's own goal, still with its limit")
	check_eq(Objectives.leader_name(level.merged({"leaders": {"player": "Rosalind"}})), "Rosalind",
		"a level can name the Leader")
	check_eq(Objectives.defeat_lines({"type": "defend", "turns": 5, "cell": Vector2i.ZERO, "turn_limit": 9,
		"protect": ["Elder"]}, level), ["Lord falls", "An enemy reaches the marked tile", "Turn 9 ends", "Elder falls"]
		as Array[String], "each way to lose, a line")
	b.turn = 3
	check_eq(Objectives.progress_text({"type": "survive", "turns": 5}, b), "3 turns left", "survive counts this turn")
	check_eq(Objectives.progress_text({"type": "seize", "cell": Vector2i.ZERO}, b), "", "seize shows none")
	b.turn = 1


# --- Suspend / resume / restart -----------------------------------------------


func test_suspend_round_trip() -> void:
	var lord := unit_named("Lord")
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	# Change a bit of everything.
	lord.set_cell(Vector2i(5, 2))
	lord.hp = 7
	lord.luck = 13
	lord.items[0].uses = 10
	lord.has_acted = true
	lord.biography.append("Suspended mid-battle.")
	fighter.set_cell(Vector2i(4, 6))
	archer.set_cell(Vector2i(5, 6))
	await b.actions.do_rescue(fighter, archer)
	brig.ai_awake = true
	brig.was_attacked = true
	b.map.set_terrain(Vector2i(3, 4), "M")
	b.turn = 3
	b.danger_on = true
	b.marked.assign([brig])
	var brig_key := brig.unit_name  # a generic's hidden key
	var before := SaveGame.capture(b)
	SaveGame.write_suspend(b)
	# Resume into a fresh battle scene.
	Levels.resume = true
	b.queue_free()
	await process_frame
	await _fresh_battle()
	check_eq(var_to_str(SaveGame.capture(b)), var_to_str(before), "resumed battle captures identically")
	lord = unit_named("Lord")
	fighter = unit_named("Fighter")
	check_eq(lord.cell, Vector2i(5, 2), "unit position")
	check_eq(lord.hp, 7, "HP")
	check_eq(lord.items[0].uses, 10, "item uses")
	check(lord.has_acted, "acted units stay acted")
	check_eq(lord.position, Vector2(Vector2i(5, 2) * BattleMap.TILE), "drawn where it stands")
	check(fighter.carrying != null and fighter.carrying.unit_name == "Archer", "carried unit restored")
	check(not b.units().has(fighter.carrying) and not fighter.carrying.visible, "and still off the map")
	check_eq(b.map.terrain_key(Vector2i(3, 4)), "M", "terrain changes restored")
	check_eq(b.turn, 3, "turn")
	check_eq(b.state, b.State.IDLE, "resumes on the player phase, ready for input")
	check(b.marked.size() == 1 and b.marked[0].unit_name == brig_key, "marked enemies restored")
	SaveGame.delete_suspend()


func test_title_screen_offers_resume() -> void:
	SaveGame.write_suspend(b)
	var title: Node = load(MenuScreen.TITLE_SCENE).instantiate()
	root.add_child(title)
	await process_frame
	check_eq(title.choices[0].id, "resume", "a Resume entry comes first")
	check_eq(title.choices[0].label, "Resume: River Crossing, Turn 1", "it names the map and turn")
	check_eq(title.index, 0, "and is preselected")
	title.queue_free()
	SaveGame.delete_suspend()
	title = load(MenuScreen.TITLE_SCENE).instantiate()
	root.add_child(title)
	await process_frame
	check(title.choices[0].id != "resume", "no suspend, no Resume entry")
	title.queue_free()


func test_suspend_discarded_when_map_ends() -> void:
	SaveGame.write_suspend(b)
	for e in b.units_of(Unit.Team.ENEMY):
		e.hp = 0
	b.phases.check_game_over()
	check_eq(b.state, b.State.GAME_OVER, "victory")
	check(not SaveGame.has_suspend(), "the finished map's suspend is deleted")


func test_combat_numbers_show_during_a_fight() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	brig.set_cell(lord.cell + Vector2i.RIGHT)
	for u in [lord, brig]:
		u.max_hp = 99
		u.hp = 99
	var f := Combat.forecast(lord, brig, b.map)
	b.ui.show_combat(lord, brig, f)
	var hud: CombatHud = b.ui.combat_hud
	check(hud.visible, "the numbers show for the fight")
	check_eq(hud.units, [brig, lord] as Array[Unit], "the player's side on the right")
	check_eq(hud._sides[1].values.HIT.text, str(f.atk.hit), "the attacker's hit")
	check(hud._sides[1].values.DMG.text.begins_with(str(f.atk.dmg)), "and damage")
	hud.striking(lord)
	check(hud._sides[0].panel.modulate != Color.WHITE and hud._sides[1].panel.modulate == Color.WHITE,
		"the striker's window is lit, the other dimmed")
	b.ui.hide_combat()
	await b.actions.do_combat(lord, brig)
	check(not hud.visible, "and go once it's over")
	check_eq(hud._sides[0].hp.text, str(brig.hp), "after the bars caught up with the HP")


func test_forecast_panel() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	brig.set_cell(lord.cell + Vector2i.RIGHT)
	lord.personal_skills.assign(["Sol"])
	var f := Combat.forecast(lord, brig, b.map)
	check_eq(Vector2i(f.atk.hp_after, f.def.hp_after),
		Combat.hp_after(lord, brig, Combat.strike_order(lord, brig, b.map), f.atk.dmg, f.def.dmg),
		"HP after the fight follows the strike order")
	b.ui.show_forecast(lord, brig, f, lord.cell)
	var panel: ForecastPanel = b.ui._forecast
	check(panel.visible, "the forecast shows")
	check(panel.chip_texts(0).has("Sol %d%%" % Skills.proc_rate(lord, "Sol")), "a proc skill shows its odds")
	lord.agility = 60
	brig.agility = 0
	f = Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.strikes, 2, "(the Lord doubles)")
	b.ui.show_forecast(lord, brig, f, lord.cell)
	check_eq(panel.stat_text(0, "dmg"), "%d ×2" % f.atk.dmg, "the strikes beside the damage")
	brig.hp = 1
	f = Combat.forecast(lord, brig, b.map)
	b.ui.show_forecast(lord, brig, f, lord.cell)
	check_eq(panel.hp_text(1), "1 › KO", "a fight that would fell the foe shows a skull")
	f.can_counter = false
	b.ui.show_forecast(lord, brig, f, lord.cell)
	check_eq([panel.stat_text(1, "dmg"), panel.stat_text(1, "hit")], ["", ""], "a foe that can't strike back is locked")


func test_forecast_layouts_read_alike() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	brig.set_cell(lord.cell + Vector2i.RIGHT)
	lord.personal_skills.assign(["Sol"])
	lord.agility = 60
	brig.agility = 0
	var f := Combat.forecast(lord, brig, b.map)
	var panel: ForecastPanel = b.ui._forecast
	var readings := []
	for choice in Settings.option_for("forecast").choices:
		Settings.set_value("forecast", choice[0])
		b.ui.show_forecast(lord, brig, f, lord.cell)
		check_eq(panel.layout, choice[0], "the forecast follows the option")
		readings.append([panel.weapon_text(0), panel.hp_text(1), panel.stat_text(0, "dmg"), panel.chip_texts(0)])
	check_eq(readings[1], readings[0], "cards show what the plates do")
	check_eq(readings[2], readings[0], "and so does the strip")
	check(panel.size.x > b.ui._hd.root.size.x * 0.8, "the strip runs across the screen")
	reset_settings()


func test_forecast_cycles_weapons() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	brig.set_cell(lord.cell + Vector2i.RIGHT)
	lord.items.assign([Items.make("Cheap Sword"), Items.make("Potion"), Items.make("Poisoned Sword")])
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Attack")
	await press(KEY_Z)
	var panel: ForecastPanel = b.ui._forecast
	check_eq(panel.weapon_text(0), "Cheap Sword", "(attacking with the Cheap Sword)")
	check(panel._sides[0].chevrons[0].visible, "chevrons mark that Q/E can switch weapons")
	await _cycle_key(KEY_E)
	check_eq([lord.weapon.name, panel.weapon_text(0)], ["Poisoned Sword", "Poisoned Sword"], "E equips the next weapon and shows its forecast")
	check_eq(b.input.targeting.targets[b.input.targeting.index], brig, "on the same target")
	await _cycle_key(KEY_E)
	check_eq(lord.weapon.name, "Cheap Sword", "and wraps around, in the order they were in")
	await _cycle_key(KEY_Q)
	check_eq(lord.weapon.name, "Poisoned Sword", "Q goes back")
	await press(KEY_X)
	await press(KEY_X)
	lord.items.assign([Items.make("Cheap Sword")])
	await pick("Attack")
	await press(KEY_Z)
	check(not panel._sides[0].chevrons[0].visible, "no chevrons with a single weapon")
	await _cycle_key(KEY_E)
	check_eq(lord.weapon.name, "Cheap Sword", "E does nothing then")


## Presses and releases Q or E while targeting (BattleInput takes them in _input).
func _cycle_key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		b.input._input(e)
	await process_frame


func test_hp_after_counts_every_strike() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	lord.hp = 10
	brig.hp = 8
	var order := [[lord, brig], [brig, lord], [lord, brig], [brig, lord]]
	check_eq(Combat.hp_after(lord, brig, order, 5, 3), Vector2i(4, 0),
		"the Brigand's second counter counts, though the Lord's second hit fells it first")
	lord.hp = 8
	brig.hp = 3
	check_eq(Combat.hp_after(lord, brig, [[lord, brig], [brig, lord]], 13, 9), Vector2i(0, 0),
		"a foe the first blow fells still shows the counter that could fell the Lord")


func test_items_and_trade_windows() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.items.append(Items.make("Potion"))
	await open_menu_in_place(lord)
	await pick("Items")
	var window: ItemWindow = b.ui.item_window
	check(window.visible and not b.ui._menu.visible, "Items shows the item window in place of the menu")
	check_eq(b.ui.menu_options.size(), lord.items.size(), "the menu still holds an entry per item")
	await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(b.input.menus.context, "item", "Z opens the item's commands")
	check(window.visible and b.ui._menu.visible, "under the list")
	await press(KEY_X)
	await press(KEY_X)
	check(not window.visible, "the window closes with the menu")
	# Trade: the same rows, side by side.
	var mate := unit_named("Archer")
	mate.set_cell(lord.cell + Vector2i.RIGHT)
	b.input.trade.open(mate)
	check(window.visible, "Trade uses it too")
	b.input.trade.cancel()
	check(not window.visible, "and closes it")


func test_restart_asks_first() -> void:
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Restart")
	check_eq(b.input.menus.context, "restart", "Restart asks for confirmation")
	check_eq(b.ui.menu_options, ["Cancel", "Restart"], "Cancel first")
	await press(KEY_Z)
	check_eq(b.state, b.State.IDLE, "Z right away cancels")


func test_restart_back_to_prep() -> void:
	Campaign.start_new()
	Campaign.active = true
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Restart")
	check(b.ui.menu_options.has("Back to Prep"), "a campaign chapter can go back to its prep screen")
	await press(KEY_Z)
	Levels.patches[Campaign.chapter_id()] = {"prep": false}
	await press(KEY_Z)
	await pick("Restart")
	check_eq(b.ui.menu_options, ["Cancel", "Restart"], "but not one without a prep screen")
	await press(KEY_Z)
	Levels.patches = {}


# --- Options ------------------------------------------------------------------


func test_options_screen_saves() -> void:
	Battle.speed_boost = 1.0  # this test checks the real game speed
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Options")
	check_eq(b.state, b.State.OPTIONS, "map menu > Options opens it")
	check(b.ui.options_screen.visible, "options screen shown")
	await press(KEY_RIGHT)  # Game speed: Normal -> Fast
	check_eq(Settings.value("game_speed"), 1.5, "Right changes the highlighted option")
	var zoom: Vector2 = b.camera.zoom
	await _options_tab(KEY_E)
	check_eq(b.ui.options_screen.rows()[0].key, "danger_zone_default", "E flips to the Map tab")
	check_eq(b.ui.options_screen.index, 0, "on its first row")
	await press(KEY_RIGHT)  # Danger zone at start: Off -> On
	check_eq(Settings.value("danger_zone_default"), true, "Right changes an option on another tab")
	check_eq(b.camera.zoom, zoom, "flipping tabs doesn't zoom the map")
	await _options_tab(KEY_Q)
	check_eq(b.ui.options_screen.rows()[0].key, "game_speed", "Q flips back")
	await press(KEY_X)
	check_eq(b.state, b.State.IDLE, "X closes it")
	await process_frame
	check_eq(Engine.time_scale, 1.5, "game speed applies right away")
	Settings.reload()
	check_eq(Settings.value("game_speed"), 1.5, "saved to disk and read back")
	check_eq(Settings.value("danger_zone_default"), true, "every changed option is saved")
	reset_settings()
	await process_frame
	check_eq(Engine.time_scale, 1.0, "back to normal speed")


## Presses and releases a tab key (Q/E) on the options screen, which takes them in
## _input, ahead of the battle camera.
func _options_tab(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		b.ui.options_screen._input(e)
	await process_frame


func test_option_danger_zone_at_start() -> void:
	Settings.set_value("danger_zone_default", true)
	b.queue_free()
	await process_frame
	await _fresh_battle()
	check(b.danger_on and not b.map.danger_cells.is_empty(), "battle starts with the danger zone on")
	reset_settings()


func test_option_auto_end_turn_off() -> void:
	Settings.set_value("auto_end_turn", false)
	var lord := unit_named("Lord")
	for u in b.units_of(Unit.Team.PLAYER):
		if u != lord:
			u.has_acted = true
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Wait")
	check(not b.enemy_phase and b.state == b.State.IDLE, "everyone acted, but the turn waits for End Turn")
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("End Turn")
	check(b.enemy_phase or b.turn == 2, "End Turn with nobody waiting ends it without asking")
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	reset_settings()


func test_option_level_up_auto() -> void:
	Settings.set_value("level_up_wait", false)
	b.ui.level_up_waits = true  # the window itself would wait...
	var lord := unit_named("Lord")
	lord.exp_points = 95
	await b.actions.gain_exp(lord, 33)  # ...but the option says Auto, so this returns on its own
	check(not b.ui._level_up.visible, "Auto: the level-up window closes by itself")
	reset_settings()


## The Lord's sword breaks on its last use, against a Brigand next to it.
func _break_lords_sword() -> Unit:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	lord.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(6, 2))
	lord.items[0].uses = 1
	lord.dexterity = 100
	return lord


func test_notice_waits_for_confirm() -> void:
	var lord := _break_lords_sword()
	b.ui.notices_wait = true
	var done := [false]
	var run := func():
		await b.actions.do_combat(lord, unit_named("Brigand", Unit.Team.ENEMY))
		done[0] = true
	run.call()
	while not b.ui._notice.visible:
		await process_frame
	check_eq(b.ui._notice_text.text, "Cheap Sword broke!", "the notice says which weapon broke")
	check(b.ui._notice_icon.visible and not b.ui._notice_icon.pixels.is_empty(), "with the weapon's icon")
	await create_timer(2.0).timeout
	check(b.ui._notice.visible and not done[0], "it holds the fight until Z")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_Z
	e.keycode = KEY_Z
	e.pressed = true
	b.ui._unhandled_input(e)
	await process_frame
	check(not b.ui._notice.visible, "Z closes it")
	while not done[0]:
		await process_frame


func test_notices_queue() -> void:
	b.ui.notice_closed.connect(func(): pass)
	b.ui.show_notice("First")
	b.ui.show_notice("Second")
	check_eq(b.ui._notice_text.text, "First", "the first notice shows")
	await b.ui.notice_closed
	await process_frame
	check(b.ui._notice.visible and b.ui._notice_text.text == "Second", "then the second, in its turn")
	await b.ui.notice_closed


func test_option_notices_off() -> void:
	Settings.set_value("notices", "off")
	var lord := _break_lords_sword()
	b.ui.notices_wait = true  # it would wait, if it showed
	var shown := [false]
	b.ui.notice_closed.connect(func(): shown[0] = true)
	var said := [""]
	lord.child_entered_tree.connect(func(n): if n is Label and n.text.ends_with("broke!"): said[0] = n.text)
	await b.actions.do_combat(lord, unit_named("Brigand", Unit.Team.ENEMY))
	check(not shown[0], "Off: no notice box")
	check_eq(said[0], "Cheap Sword broke!", "the popup over the unit says it instead")
	reset_settings()


func test_enemy_news_stays_a_popup() -> void:
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	check(not b.actions.shows_notice(brig), "another side's broken weapon or loot isn't a notice")
	check(b.actions.shows_notice(unit_named("Lord")), "the player's is")


func test_chest_item_notice() -> void:
	var lord := unit_named("Lord")
	var shown: Array[String] = []
	b.ui.notice_closed.connect(func(): shown.append(b.ui._notice_text.text))
	var before := lord.items.size()
	await b.actions.receive_item(lord, "Potion")
	check_eq(lord.items.size(), before + 1, "the item is given")
	check_eq(shown, ["Got Potion"] as Array[String], "and announced in a notice")


func test_objective_window() -> void:
	b.cursor.cell = Vector2i(2, 5)
	b.input.refresh_info()
	check(b.ui.goal_visible(), "shown while browsing the map")
	check_eq(b.ui._goal_text.text, Objectives.short_text(Objectives.of(Levels.get_level(Levels.selected))), "the goal")
	check(b.ui._goal_turn.text.begins_with(b.turn_text()), "and the turn")
	check(b.ui._goal.position.x < b.ui._hd.root.size.x / 2.0, "on the cursor's side (left)")
	b.cursor.cell = Vector2i(12, 5)
	b.input.refresh_info()
	check(b.ui._goal.position.x > b.ui._hd.root.size.x / 2.0, "it follows the cursor to the right")
	var lord := unit_named("Lord")
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	check(not b.ui.goal_visible(), "hidden while a unit is moving")
	await press(KEY_X)
	check(b.ui.goal_visible(), "back when it's deselected")
	Settings.set_value("objective_window", false)
	b.input.refresh_info()
	check(not b.ui.goal_visible(), "Options: Objective window off hides it")
	reset_settings()


func test_rout_goal_counts_foes() -> void:
	var foes: int = b.threats_to(Unit.Team.PLAYER).size()
	check(b.goal_lines()[1].ends_with(tr("%d left") % foes), "a rout shows how many foes are left")


func test_option_autocursor() -> void:
	var lord := unit_named("Lord")
	b.cursor.cell = Vector2i(5, 5)
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check_eq(b.cursor.cell, lord.cell, "Autocursor: each player phase starts on the Lord")
	Settings.set_value("autocursor", false)
	b.cursor.cell = Vector2i(5, 5)
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check_eq(b.cursor.cell, Vector2i(5, 5), "off: back where the cursor was at End Turn")
	reset_settings()
	# A scene at the start of the phase leaves the view where it ended, not back where
	# the last enemy acted: from there it goes on to the healed units and the Lord.
	b.cursor.cell = Vector2i(5, 5)
	await b.events.run([["camera", Vector2i(0, 0)]])
	check_eq(b.cursor.cell, Vector2i(5, 5), "a scene ends with the cursor back where it was")
	b.events.stay_after_scene = true
	await b.events.run([["camera", Vector2i(0, 0)]])
	check_eq(b.cursor.cell, Vector2i(0, 0), "or where the scene left it, at a phase start")
	b.events.stay_after_scene = false
	check_eq(b.events.load_text("== turn %d ==\n@flag phase_scene" % (b.turn + 1)), [], "test event parses")
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check(b.events.flags.get("phase_scene", false), "a scene at the start of the phase played")
	check_eq(b.cursor.cell, lord.cell, "and the phase still starts on the Lord")
	check(not b.events.stay_after_scene, "later scenes go back where they were")


func test_option_text_speed() -> void:
	var box: DialogueBox = b.ui.dialogue
	DialogueBox.auto_advance = false
	Settings.set_value("text_speed", 0.0)
	box.visible = true
	box.say({}, 0, "An instant line.")
	await process_frame
	check_eq(box._text.visible_characters, -1, "Instant: the whole line shows at once")
	box.advance()
	# Same time, typed by hand: Fast shows twice the letters.
	Settings.set_value("text_speed", 2.0)
	box.say({}, 0, "A line typed out letter by letter.")
	box._process(0.2)
	var fast: int = box._text.visible_characters
	box.advance()
	box.advance()
	Settings.set_value("text_speed", 1.0)
	box.say({}, 0, "A line typed out letter by letter.")
	box._process(0.2)
	check_eq(fast, 2 * box._text.visible_characters, "Fast types twice as many letters as Normal")
	box.advance()
	box.advance()
	box.close()
	DialogueBox.auto_advance = true
	reset_settings()


func test_title_screen_entries() -> void:
	SaveGame.delete_suspend()
	var title: Node = load(MenuScreen.TITLE_SCENE).instantiate()
	root.add_child(title)
	await process_frame
	check_eq(title.choices.map(func(c): return c.id), ["campaign", "level_select", "options", "credits", "quit"],
		"Campaign, Level Select, Options, Credits, Quit")
	# Options and Credits open over the title; Z or X closes them.
	title.index = 2
	_menu_press(title, KEY_Z)
	check(title._options.visible, "Options opens the options screen")
	_menu_press(title, KEY_X)
	check(not title._options.visible, "and X closes it")
	title.index = 3
	_menu_press(title, KEY_Z)
	check(title._credits.visible, "Credits opens the credits")
	check(title._credits._text.get_child_count() > 0, "listing data/credits.cfg")
	_menu_press(title, KEY_X)
	check(not title._credits.visible, "and X closes them")
	# Quit asks first, Cancel selected.
	title.index = 4
	_menu_press(title, KEY_Z)
	check(title.is_asking(), "Quit asks for confirmation")
	check_eq(title._confirm_list.selected().id, "Cancel", "Cancel is selected first")
	_menu_press(title, KEY_Z)
	check(not title.is_asking() and title.is_inside_tree(), "Cancel stays on the title")
	_menu_press(title, KEY_Z)
	_menu_press(title, KEY_X)
	check(not title.is_asking(), "X cancels too")
	title.queue_free()


func test_level_select_lists_test_maps() -> void:
	Levels.selected = Levels.ORDER[2]
	var select: Node = load(MenuScreen.LEVEL_SELECT_SCENE).instantiate()
	root.add_child(select)
	await process_frame
	check_eq(select.choices.map(func(c): return c.level), Array(Levels.ORDER), "every test map, nothing else")
	check_eq(select.index, 2, "starting on the last one played")
	select.queue_free()
	Levels.selected = "river_crossing"


## Sends a key press to a MenuScreen.
func _menu_press(screen: MenuScreen, code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	screen._unhandled_input(e)


func test_auto_save() -> void:
	SaveGame.delete_suspend()
	await b.phases.start_player_phase()
	var data := SaveGame.read_suspend()
	check(not data.is_empty(), "the player phase auto-saves")
	check_eq(data.get("turn", 0), b.turn, "at the current turn")
	SaveGame.delete_suspend()
	Settings.set_value("auto_save", false)
	await b.phases.start_player_phase()
	check(SaveGame.read_suspend().is_empty(), "unless turned off")
	Settings.set_value("auto_save", true)
	# The quit prompt says what's kept.
	b.cursor.cell = Vector2i(7, 9)
	await press(KEY_Z)
	await pick("Quit")
	check(b.ui._menu_title.contains("resume from the start of this turn"), "quit prompt mentions the auto save")
	SaveGame.delete_suspend()


func test_turn_rewind() -> void:
	check_eq(b.turn_history.size(), 1, "a snapshot at the start of turn 1")
	check_eq(b.rewinds_left, 3, "3 rewinds per map by default")
	var lord := unit_named("Lord")
	var start_cell := lord.cell
	var brigands := func() -> int:
		return b.units_of(Unit.Team.ENEMY).filter(func(e): return e.unit_name == "Brigand").size()
	var brigands_before: int = brigands.call()
	remove_unit(unit_named("Brigand", Unit.Team.ENEMY))
	await b.phases.end_player_phase()
	while b.state != b.State.IDLE:
		await process_frame
	check_eq(b.turn, 2, "turn 2")
	check_eq(b.turn_history.size(), 2, "and its snapshot")
	lord = unit_named("Lord")
	lord.set_cell(Vector2i(5, 2))
	lord.hp = 3
	# Map menu > Rewind > Turn 1.
	b.cursor.cell = Vector2i(7, 9)
	await press(KEY_Z)
	await pick("Rewind")
	check_eq(b.ui.menu_options, ["Turn 2", "Turn 1"] as Array[String], "newest turn first")
	# Each turn previews its board: Turn 1 has the Brigand that was removed since.
	var preview: Minimap = b.ui._board_map
	check(b.ui._board_panel.visible, "the menu shows the turn's board")
	var count_now: int = preview.board.units.size()
	await press(KEY_DOWN)
	check_eq(preview.board.units.size(), count_now + 1, "and changes with the highlighted turn")
	await press(KEY_UP)
	await pick("Turn 1")
	while b.state != b.State.IDLE:
		await process_frame
	lord = unit_named("Lord")
	check_eq(b.turn, 1, "back to turn 1")
	check_eq(lord.cell, start_cell, "units where they were")
	check_eq(lord.hp, lord.max_hp, "with their HP")
	check_eq(brigands.call(), brigands_before, "the fallen are back")
	check_eq(b.turn_history.size(), 1, "later snapshots dropped")
	check_eq(b.rewinds_left, 2, "a use spent")
	check(not lord.has_acted, "the player phase starts over")
	# History and uses survive suspend/resume.
	var saved: Dictionary = SaveGame.capture(b)
	check_eq(saved.history.size(), 1, "history is saved")
	check_eq(saved.rewinds_left, 2, "so are the uses")
	# Out of uses (or Off): no Rewind in the map menu.
	b.rewinds_left = 0
	await press(KEY_X)
	b.cursor.cell = Vector2i(7, 9)
	await press(KEY_Z)
	check(not b.ui.menu_options.has("Rewind"), "no uses left, no Rewind")
	await press(KEY_X)
	SaveGame.delete_suspend()


func test_rewind_greys_an_untouched_turn() -> void:
	# Turn 1 with nothing done yet: nothing to rewind to, so no Rewind.
	check(b.phases.turn_untouched(), "nothing has happened yet")
	check(not b.phases.can_rewind(), "no Rewind on an untouched first turn")
	b.danger_on = not b.danger_on
	check(b.phases.turn_untouched(), "the danger zone doesn't count")
	b.danger_on = not b.danger_on
	await b.phases.end_player_phase()
	while b.state != b.State.IDLE:
		await process_frame
	# Turn 2, untouched: its entry is greyed out, and the menu starts on turn 1.
	b.cursor.cell = Vector2i(7, 9)
	await press(KEY_Z)
	await pick("Rewind")
	check(b.ui.menu_disabled.has(0), "this turn's entry is greyed out")
	check_eq(b.ui.menu_index, 1, "the menu starts on the turn before")
	await press(KEY_UP)
	check_eq(b.ui._board_caption.text, tr("Nothing to undo this turn yet"), "the preview says why")
	await press(KEY_Z)
	check_eq(b.state, b.State.MENU, "and it can't be picked")
	check_eq(b.turn, 2, "still turn 2")
	await press(KEY_X)
	await press(KEY_X)
	# Once a unit has acted, the turn's start is worth going back to.
	unit_named("Lord").has_acted = true
	check(not b.phases.turn_untouched(), "a unit acted")
	b.cursor.cell = Vector2i(7, 9)
	await press(KEY_Z)
	await pick("Rewind")
	check(b.ui.menu_disabled.is_empty(), "nothing greyed out")
	await press(KEY_X)
	await press(KEY_X)
	SaveGame.delete_suspend()


# --- UI theme (docs/ui_theme.md) -----------------------------------------------


func test_ui_theme() -> void:
	var t := UiTheme.hd()
	var body := t.default_font as FontVariation
	var names := t.get_font("font", "NameLabel") as FontVariation
	check(body.base_font != null and names.base_font != null, "both fonts load")
	check_eq(names.variation_opentype.values(), [700], "names are bold")
	check(names.spacing_glyph > 0, "and letter-spaced in the same variation")
	for f in [body, names]:
		var missing := Array("áéíóúüñÁÉÍÓÚÜÑ¡¿".split("")).filter(func(c): return not f.has_char(c.unicode_at(0)))
		check(missing.is_empty(), "%s covers Spanish (missing: %s)" % [f.base_font.resource_path.get_file(), missing])
	check(t.get_stylebox("panel", "PanelContainer") is GildedStyleBox, "panels are gilded")
	var plate := t.get_stylebox("panel", "PlatePanel") as GildedStyleBox
	check(not plate.corners and not plate.inner_line, "the name plate is a plain gold-edged box")
	var layer := UiLayer.new()
	check_eq(layer.root.size, Vector2(1280, 720), "the HD layer is laid out in 1280x720 units")
	check_eq(layer.scale * layer.root.size, Vector2(640, 360), "scaled down onto the 640x360 game")
	check_eq(layer.frame.size, UiLayer.FRAME, "full-screen menus get a 960x640 frame")
	layer.free()
	var bar := GildedBar.new()
	bar.ratio = 1.5
	check_eq(bar.ratio, 1.0, "a bar can't overfill")
	bar.max_ratio = 1.6
	bar.ratio = 1.35
	check_eq(bar.ratio, 1.35, "unless it may run past its track (a stat past its cap)")
	bar.ratio = 3.0
	check_eq(bar.ratio, 1.6, "up to max_ratio")
	bar.free()


func test_motes_stay_over_the_map() -> void:
	var atmosphere: Atmosphere = b.get_children().filter(func(n): return n is Atmosphere)[0]
	atmosphere._clip_motes()
	var screen := b.get_viewport().get_visible_rect()
	var on_screen: Rect2 = b.map.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,
		Vector2(b.map.cols, b.map.rows) * BattleMap.TILE)
	var clip := Rect2(atmosphere._mote_clip.position, atmosphere._mote_clip.size)
	check(on_screen.size.x < screen.size.x, "the test map is narrower than the screen")
	check(clip.is_equal_approx(on_screen.intersection(screen)), "the motes are clipped to the map (%s, map %s)" % [clip, on_screen])
	check(atmosphere._mote_clip.clip_contents and atmosphere._motes.get_parent().get_parent() == atmosphere._mote_clip, "by their clip")
	# They drift over the map, not the screen: a point of the map stays put under them.
	var corner := Vector2(BattleMap.TILE, BattleMap.TILE)
	check(atmosphere._motes.local_coords, "the motes live in their world's space")
	check((atmosphere._mote_world.get_global_transform_with_canvas() * corner).is_equal_approx(
		b.map.get_global_transform_with_canvas() * corner), "which is the map's, on screen")


# --- Map markers (see MapMarkers) ------------------------------------------------

func test_markers_effective_and_crit_warnings() -> void:
	var stats := {"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3}
	var flier := Unit.create("Flier", Unit.Team.PLAYER, Vector2i(2, 2), stats.merged({"class": "Swordsman",
		"race": "Harpy", "items": ["Cheap Sword"]}))
	var archer := Unit.create("Archer", Unit.Team.ENEMY, Vector2i(6, 2), stats.merged({"class": "Archer",
		"items": ["Cheap Bow"]}))
	var killer := Unit.create("Killer", Unit.Team.ENEMY, Vector2i(6, 4), stats.merged({"class": "Swordsman",
		"items": ["Cheap Sword", "Lethal Sword"]}))
	var plain := Unit.create("Plain", Unit.Team.ENEMY, Vector2i(6, 6), stats.merged({"class": "Axeman",
		"items": ["Cheap Axe"]}))
	isolate([])
	for u in [flier, archer, killer, plain]:
		b.units_root.add_child(u)
	check_eq(MapMarkers.warning(archer, flier), "effective", "a bow is effective against a flier")
	check_eq(MapMarkers.warning(killer, flier), "crit", "a carried (not equipped) Lethal Sword: crit warning")
	check_eq(killer.weapon.name, "Cheap Sword", "trying its weapons leaves the inventory as it was")
	check_eq(MapMarkers.warning(plain, flier), "", "nothing special: no warning")
	check_eq(MapMarkers.warning(flier, archer), "", "a player unit isn't warned about")
	# The subject: the hovered player unit while browsing.
	b.cursor.cell = flier.cell
	b.input.refresh_info()
	check_eq(b.markers.subject(), flier, "hovering a player unit makes it the subject")
	b.markers._update_warnings(flier)
	check_eq(b.markers._warnings, {archer: "effective", killer: "crit"}, "the foes it's warned about")
	check_eq(b.markers._weak, {}, "and none it's effective against")
	var lancer := Unit.create("Lancer", Unit.Team.PLAYER, Vector2i(2, 6), stats.merged({"class": "Footman",
		"items": ["Cheap Spear", "Pike"]}))
	var rider := Unit.create("Rider", Unit.Team.ENEMY, Vector2i(8, 6), stats.merged({"class": "Swordsman",
		"mount": {"species": "Rouncey"}, "items": ["Cheap Sword"]}))
	for u in [lancer, rider]:
		b.units_root.add_child(u)
	check(MapMarkers.is_effective(lancer, rider) and not MapMarkers.is_effective(lancer, archer),
		"a carried Pike is effective against a rider only")
	b.markers._update_warnings(lancer)
	check_eq(b.markers._weak, {rider: true}, "the foes it gets a green ! over")
	b.cursor.cell = archer.cell
	b.input.refresh_info()
	check_eq(b.markers.subject(), null, "hovering a foe: no subject")


func test_status_screen_second_column() -> void:
	make_characters("Brigand")
	var errors: Array = b.events.load_text("""
== talk Lord, Brigand ==
Lord: Hello.
""")
	check_eq(errors, [], "test events parse")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var screen: StatusScreen = b.ui.status_screen
	# On foot: MOV, statuses and Talk; nothing about carrying.
	b.ui.show_status(lord)
	var texts := _texts(screen)
	check(texts.has("MOV") and texts.has("Status"), "MOV and Status always show")
	check(not texts.has("Carrying") and not texts.has("Mount") and not texts.has("Capacity"), "a unit on foot carries nothing")
	check(texts.has("Talk") and texts.any(func(t): return t.begins_with("Brigand")), "Talk lists who it can talk to")
	check(texts.has("Cheap Sword") and texts.has("Atk"), "the equipped weapon above the combat numbers")
	# Pop-ups are drawn at the zoom's size and shrunk back, so they stay sharp.
	Settings.set_value("zoom", 2.0)
	await process_frame
	await process_frame
	lord.popup("Test", Color.WHITE)
	var pop: Label = lord.get_children().filter(func(n): return n is Label)[-1]
	check(is_equal_approx(pop.scale.x, 1.0 / b.camera.zoom.x) and b.camera.zoom.x > 1.0
		and pop.get_theme_font_size("font_size") == roundi(12 * b.camera.zoom.x),
		"zoomed in, a pop-up's font grows with the zoom and its label shrinks by as much")
	# A unit at the map's edge: a long pop-up is shifted in to stay on screen.
	var home := lord.cell
	lord.set_cell(Vector2i(0, 5))
	b.camera.follow(lord.cell)
	await b.camera.settle()
	lord.popup("A very long pop-up message", Color.WHITE)
	pop = lord.get_children().filter(func(n): return n is Label)[-1]
	var text_w: float = pop.get_theme_font("font").get_string_size(pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		pop.get_theme_font_size("font_size")).x * pop.scale.x
	var mid := pop.position.x + 80.0
	var left_edge := (lord.get_global_transform_with_canvas() * Vector2(mid - text_w / 2.0, 0)).x
	check(left_edge >= 0.0, "a pop-up at the left edge stays on screen (%.1f)" % left_edge)
	lord.set_cell(home)
	Settings.set_value("zoom", 1.0)
	b.ui.hide_status()
	b.ui.show_status(brig)
	check(_texts(screen).has("Lord"), "and the other side sees it too (an enemy to recruit)")
	b.ui.hide_status()
	# Riding: the mount's name and what it carries; its type in the left column; the
	# mount's effect on each stat on its bar.
	lord.mount_up(Mounts.generate("Rouncey", 3, {"name": "Bayard"}))
	b.ui.show_status(lord)
	texts = _texts(screen)
	check(texts.has("Mount") and texts.has("Bayard"), "riders show their mount")
	check(texts.has("Carrying") and texts.has("--"), "and who they carry (no one)")
	check(texts.has("Type") and texts.has("H"), "the left column shows its type (horse)")
	check(Glossary.tag("horse").contains("Effective against it"), "and the type's help names what's effective against it")
	var changed := screen._page.get_children().filter(func(n): return n is GildedBar and n.change != 0.0)
	check(not changed.is_empty(), "the mount's effect shows on the stat bars")
	b.ui.hide_status()
	# A stat past its cap runs on past the bar's outline (which stays the cap's length).
	lord.strength = lord.stat_cap("str") + 7
	b.ui.show_status(lord)
	var past: Array = screen._page.get_children().filter(func(n): return n is GildedBar and n.ratio > 1.0)
	check(past.size() == 1, "a stat past its cap runs past its bar's outline")
	if past.size() == 1:
		check_eq(past[0].size.x, lord.stat_cap("str") * StatusScreen.BAR_PER_POINT, "the outline stays the cap's length")
	b.ui.hide_status()
	# Ships: the capacity, then a line per seat.
	Levels.selected = "coastal_raid"
	b.queue_free()
	await process_frame
	await _fresh_battle()
	Levels.selected = "river_crossing"  # restore before any check can bail out
	var galley := unit_named("Galley")
	b.ui.show_status(galley)
	texts = _texts(b.ui.status_screen)
	check(texts.has("Capacity") and texts.has("0/2"), "a ship shows its capacity")
	check_eq(texts.count("\u00b7  --"), 2, "and an empty line per seat")
	b.ui.hide_status()


func test_markers_talk_boss_and_loot() -> void:
	make_characters("Brigand")
	var errors: Array = b.events.load_text("""
== talk Lord, Brigand ==
Lord: Hello.
""")
	check_eq(errors, [], "test events parse")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	lord.set_cell(Vector2i(1, 1))
	brig.set_cell(Vector2i(10, 8))
	check(b.events.talk_partners(lord).has(brig), "a talk partner anywhere on the map")
	check(b.events.talk_targets(lord).is_empty(), "though Talk itself still needs it adjacent")
	brig.gold = 0
	brig.items.assign([Items.make("Cheap Axe")])
	check(not MapMarkers.has_loot(brig), "only weapons and no gold: no loot")
	brig.items.append(Items.make("Potion"))
	check(MapMarkers.has_loot(brig), "something stealable: loot")
	brig.items.pop_back()
	brig.gold = 100
	check(MapMarkers.has_loot(brig), "gold: loot")
	check(not MapMarkers.has_loot(lord), "never on player units")


func test_forecast_cycles_to_natural_weapon() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	brig.set_cell(lord.cell + Vector2i.RIGHT)
	lord.items.assign([Items.make("Cheap Sword")])
	lord.personal_skills.assign(["Fang"])
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Attack")
	check_eq(b.ui.menu_options, ["Cheap Sword  46", "Fang"] as Array[String], "the weapon list offers it")
	await press(KEY_Z)
	var panel: ForecastPanel = b.ui._forecast
	await _cycle_key(KEY_E)
	check_eq([lord.weapon.name, panel.weapon_text(0)], ["Fang", "Fang"], "E reaches the natural weapon")
	await _cycle_key(KEY_E)
	check_eq(lord.weapon.name, "Cheap Sword", "and wraps back to the sword")
	await press(KEY_X)
	await press(KEY_X)


func test_status_screen_shows_natural_weapon() -> void:
	var lord := unit_named("Lord")
	lord.personal_skills.assign(["Fang"])
	var screen: StatusScreen = b.ui.status_screen
	b.cursor.cell = lord.cell
	await press(KEY_D)
	await press(KEY_RIGHT)
	check(_texts(screen).has("Fang"), "the Items page lists it")
	await press(KEY_X)
	lord.items.clear()
	await press(KEY_D)
	check(_texts(screen).has("Fang"), "and the Stats page shows it as equipped")
	await press(KEY_X)
