class_name BattleTargeting
extends RefCounted
## Picking a target (part of BattleInput, as `input.targeting`): a unit (TARGETING
## with `targets`), a cell (TARGETING with `cells`, for CELL_MODES) or an area
## spell's center (AREA_TARGET), with the forecast for each. Confirming runs the
## action in BattleActions.

## Targeting modes that pick a cell (`cells`) rather than a unit (`targets`).
const CELL_MODES: Array[String] = ["drop", "unload", "break", "door", "jump"]

var input: BattleInput
var battle: Battle:
	get: return input.battle
var selected: Unit:
	get: return input.selected

## What TARGETING is picking for: "attack", "spell", "ability", "dance", "trade",
## "steal", "talk", "shove", "drag_back", "vault", "soothe", "tame", "ride", "rescue", "give", "take", "board",
## "inspire", or one of CELL_MODES.
var mode := "attack"
var targets: Array[Unit] = []
## Cells to pick from while `mode` is one of CELL_MODES. For "spell" and "ability",
## the breakable tiles the spell can hit, picked after `targets` (index past its end).
var cells: Array[Vector2i] = []
var index := 0
## Spell (or racial attack) being targeted, or "".
var active_spell := ""
## Cells an area spell may be centered on while in AREA_TARGET.
var area_centers: Array[Vector2i] = []
## Passenger a ship is unloading.
var unload_passenger: Unit
## Unit the next unit targeting starts on, when it's among the targets (the
## player picked it from the map before moving). Used once.
var preferred: Unit
## What Q/E switch between while attacking: the weapons (item dictionaries) or attack
## spells the unit could attack with, in the order they were when targeting began
## (equipping moves a weapon to the front of the inventory).
var _arsenal: Array = []


func _init(owner: BattleInput) -> void:
	input = owner


## Picks one of `units` for `target_mode` ("attack", "dance", "trade", "steal",
## "shove", "drag_back", "vault", "soothe", "tame", "ride", "rescue", "give", "take", "board" or
## "inspire").
func start_units(target_mode: String, units: Array[Unit]) -> void:
	active_spell = ""
	_start(target_mode, units)


func start_spell(spell_name: String) -> void:
	active_spell = spell_name
	if Spells.get_spell(spell_name).target == "area":
		mode = "spell"
		start_area()
		return
	_start("spell", Spells.targets_for(selected, spell_name, battle.targets()),
		Spells.tile_targets(selected, spell_name, battle.map))


## A racial attack (Fire Breath...): targeted like a single-target spell, but X goes
## back to the unit menu.
func start_ability(ability: String) -> void:
	active_spell = ability
	_start("ability", Spells.targets_for(selected, ability, battle.targets()),
		Spells.tile_targets(selected, ability, battle.map))


## `tiles`: breakable tiles a spell can hit, picked after the units.
func _start(target_mode: String, units: Array[Unit], tiles: Array[Vector2i] = []) -> void:
	mode = target_mode
	targets = units
	cells = tiles
	_arsenal = []
	if mode == "attack":
		for w in selected.weapons():
			if not battle.actions.enemies_in_range(selected, w).is_empty():
				_arsenal.append(w)
	elif mode == "spell" and not Spells.is_support(active_spell):
		for s in battle.actions.castable_spells(selected):
			if not Spells.is_support(s) and Spells.get_spell(s).target != "area":
				_arsenal.append(s)
	index = maxi(0, targets.find(preferred)) if preferred else 0
	preferred = null
	battle.state = Battle.State.TARGETING
	show_target()


## Picks one of `choices` for `target_mode` ("drop", "unload", "break", "door" or "jump").
func start_cells(target_mode: String, choices: Array[Vector2i]) -> void:
	active_spell = ""
	mode = target_mode
	cells = choices
	index = 0
	battle.state = Battle.State.TARGETING
	show_target()


func start_unload(passenger: Unit) -> void:
	unload_passenger = passenger
	start_cells("unload", battle.actions.landing_cells(selected, passenger))


# --- Input (TARGETING) ----------------------------------------------------------

## The breakable tile a spell is aimed at, or (-1, -1) when the target is a unit.
func target_tile() -> Vector2i:
	if mode in ["spell", "ability"] and index >= targets.size() and index - targets.size() < cells.size():
		return cells[index - targets.size()]
	return Vector2i(-1, -1)


## The weapons (or attack spells) that reach the highlighted target, in _arsenal order.
func choices_for_target() -> Array:
	if mode not in ["attack", "spell"]:
		return []
	var tile := target_tile()
	if tile != Vector2i(-1, -1):
		return _arsenal.filter(func(s) -> bool: return Spells.tile_targets(selected, s, battle.map).has(tile))
	if targets.is_empty():
		return []
	var target := targets[index]
	var distance := BattleMap.distance(selected.cell, target.cell)
	return _arsenal.filter(func(w) -> bool:
		if mode == "attack":
			return selected.reaches(w, distance)
		return Spells.targets_for(selected, w, battle.targets()).has(target))


## Q/E: attacks the same target with the next (`dir` 1) or previous weapon or spell
## that reaches it. Returns false when there's no other.
func cycle_weapon(dir: int) -> bool:
	var choices := choices_for_target()
	if choices.size() < 2:
		return false
	var tile := target_tile()
	var target: Unit = targets[index] if tile == Vector2i(-1, -1) else null
	var current: Variant = selected.weapon if mode == "attack" else active_spell
	var next: Variant = choices[wrapi(choices.find(current) + dir, 0, choices.size())]
	if mode == "attack":
		selected.wield(next)
		targets = battle.actions.enemies_in_range(selected, selected.weapon)
	else:
		active_spell = next
		targets = Spells.targets_for(selected, active_spell, battle.targets())
		cells = Spells.tile_targets(selected, active_spell, battle.map)
	index = targets.find(target) if target else targets.size() + cells.find(tile)
	show_target()
	return true


func step(dir: Vector2i) -> void:
	var count := cells.size() if mode in CELL_MODES else targets.size() + cells.size()
	index = wrapi(index + (1 if dir.x + dir.y > 0 else -1), 0, count)
	show_target()


func accept() -> void:
	battle.ui.hide_forecast()
	# The action turns it again if it holds a pose; else it keeps the way it turned.
	selected.face_clear()
	if mode == "trade":
		targets[index].face(selected.cell)
		targets[index].face_clear()
		input.trade.open(targets[index])
		return
	if mode == "steal":
		input.menus.open_steal_menu(targets[index])
		return
	if mode == "ride":
		# Which class to ride as (rides at once when there's no choice).
		input.menus.open_ride_menu(targets[index])
		return
	battle.state = Battle.State.BUSY
	battle.map.clear_ranges()
	# An attack from 2 or more tiles away is a "ranged_attack" (Skirmish's Canto).
	input.last_action = "ranged_attack" if mode == "attack" \
		and BattleMap.distance(selected.cell, targets[index].cell) >= 2 else mode
	var actions := battle.actions
	match mode:
		"unload":
			# Unloading doesn't end the ship's turn, but commits its move.
			await actions.do_unload(selected, unload_passenger, cells[index])
			input.move_committed = true
			input.menus.open_unit_menu()
			return
		"give", "take":
			# Handing a carried unit over doesn't end the turn either, but commits the move.
			if mode == "give":
				await actions.hand_over(selected, targets[index], tr("Give"))
			else:
				await actions.hand_over(targets[index], selected, tr("Take"))
			input.move_committed = true
			battle.cursor.cell = selected.cell
			input.menus.open_unit_menu()
			return
		"talk":
			# Talking doesn't end the unit's turn either, but commits its move.
			await battle.events.run_talk(selected, targets[index])
			input.move_committed = true
			battle.map.clear_ranges()
			battle.cursor.cell = selected.cell
			if battle.phases.check_game_over():
				return
			input.menus.open_unit_menu()
			return
		"drop":
			await actions.do_drop(selected, cells[index])
		"break":
			await actions.do_break(selected, cells[index])
		"door":
			await actions.do_open_door(selected, cells[index])
		"jump":
			await actions.do_jump(selected, cells[index])
		"rescue":
			await actions.do_rescue(selected, targets[index])
		"soothe":
			await actions.do_soothe(selected, targets[index])
		"tame":
			await actions.do_tame(selected, targets[index])
		"dance":
			await actions.do_dance(selected, targets[index])
		"board":
			await actions.do_board(selected, targets[index])
		"inspire":
			await actions.do_inspire(selected)
		"shove":
			await actions.do_shove(selected, targets[index])
		"drag_back":
			await actions.do_drag_back(selected, targets[index])
		"vault":
			await actions.do_vault(selected, targets[index])
		_:
			if target_tile() != Vector2i(-1, -1):
				await actions.cast_at_tile(selected, target_tile(), active_spell)
			elif active_spell and Spells.is_support(active_spell):
				await actions.cast_heal(selected, targets[index], active_spell)
			elif active_spell:
				await actions.do_spell_attack(selected, targets[index], active_spell)
			else:
				await actions.do_combat(selected, targets[index])
	input.finish_action()


func cancel() -> void:
	battle.ui.hide_forecast()
	battle.map.clear_ranges()
	selected.face_clear()
	battle.cursor.cell = selected.cell
	match mode:
		"attack":
			input.menus.open_attack_menu()
		"spell":
			input.menus.open_magic_menu()
		_:
			input.menus.open_unit_menu()


## Shows the highlighted target's forecast, with the unit turned toward it.
func show_target() -> void:
	var tile := target_tile()
	if mode in CELL_MODES:
		selected.face(cells[index])
	elif tile != Vector2i(-1, -1):
		selected.face(tile)
		battle.cursor.cell = tile
		input.show_action_ranges(selected, input.spell_reach(selected, [active_spell]), tile)
		var hp := battle.map.breakable_hp(tile)
		var damage := battle.actions.spell_tile_damage(selected, active_spell, tile)
		battle.ui.show_cell_forecast(tr("%s  HP %d -> %d") % [battle.map.breakable_name(tile), hp, maxi(0, hp - damage)],
			battle.cursor.cell)
		return
	elif mode != "inspire":
		selected.face(targets[index].cell)
	if mode in ["break", "door"]:
		var cell := cells[index]
		battle.cursor.cell = cell
		if mode == "break":
			input.show_action_ranges(selected, input.weapon_reach(selected, selected.weapon), cell)
		else:
			battle.map.show_area([], [cell])
		var tile_name := battle.map.breakable_name(cell)
		if mode == "door":
			battle.ui.show_cell_forecast(tr("Open Door"), battle.cursor.cell)
		else:
			var hp := battle.map.breakable_hp(cell)
			battle.ui.show_cell_forecast(tr("%s  HP %d -> %d") % [tile_name, hp, maxi(0, hp - battle.actions.tile_damage(selected, cell))], battle.cursor.cell)
		return
	if mode == "jump":
		battle.cursor.cell = cells[index]
		battle.map.show_area([], [cells[index]])
		battle.ui.show_cell_forecast(tr("Jump to {terrain}").format({"terrain": battle.map.terrain_at(cells[index]).name}),
			battle.cursor.cell)
		return
	if mode in ["drop", "unload"]:
		var cell := cells[index]
		battle.cursor.cell = cell
		battle.map.show_area([], [cell])
		var passenger := selected.carrying if mode == "drop" else unload_passenger
		battle.ui.show_drop_forecast(passenger, battle.map.terrain_at(cell).name, battle.cursor.cell,
			"Drop {unit}" if mode == "drop" else "Unload {unit}")  # i18n
		return
	if mode == "inspire":
		var allies := battle.actions.inspire_targets(selected)
		battle.cursor.cell = selected.cell
		battle.map.show_area([], allies.map(func(a: Unit) -> Vector2i: return a.cell))
		battle.ui.show_inspire_forecast(allies, Classes.inspire_bonus(selected.level), battle.cursor.cell)
		return
	var target := targets[index]
	battle.cursor.cell = target.cell
	if mode == "attack":
		input.show_action_ranges(selected, input.weapon_reach(selected, selected.weapon), target.cell)
	elif mode in ["spell", "ability"]:
		input.show_action_ranges(selected, input.spell_reach(selected, [active_spell]), target.cell)
	if mode == "rescue":
		battle.map.show_area([], [target.cell])
		battle.ui.show_rescue_forecast(target, battle.cursor.cell)
	elif mode == "dance":
		var d: Dictionary = battle.actions.duet(selected, target)
		if d:
			battle.map.show_area([], d.refreshed.map(func(a: Unit) -> Vector2i: return a.cell))
		battle.ui.show_dance_forecast(target, d, battle.cursor.cell)
	elif mode == "board":
		battle.map.show_area([], [target.cell])
		battle.ui.show_board_forecast(target, battle.cursor.cell)
	elif mode == "shove":
		var dest := battle.actions.shove_destination(selected, target)
		battle.map.show_area([], [dest])
		battle.ui.show_shove_forecast(target, battle.map.terrain_at(dest).name, battle.cursor.cell)
	elif mode == "vault":
		battle.map.show_area([], [battle.actions.vault_destination(selected, target)])
		battle.ui.show_cell_forecast(tr("Vault over {unit}").format({"unit": target.display_name()}), battle.cursor.cell)
	elif mode == "drag_back":
		battle.map.show_area([], [battle.actions.drag_back_destination(selected, target), selected.cell])
		battle.ui.show_cell_forecast(tr("Drag Back {unit}").format({"unit": target.display_name()}), battle.cursor.cell)
	elif mode == "trade":
		battle.ui.show_trade_preview(target, battle.cursor.cell)
	elif mode in ["give", "take"]:
		battle.map.show_area([], [target.cell])
		var text := tr("Give {unit} to {ally}") if mode == "give" else tr("Take {unit} from {ally}")
		var passenger := selected.carrying if mode == "give" else target.carrying
		battle.ui.show_cell_forecast(text.format({"unit": passenger.display_name(), "ally": target.display_name()}), battle.cursor.cell)
	elif mode == "talk":
		battle.map.show_area([], [target.cell])
		battle.ui.show_cell_forecast(tr("Talk to {unit}").format({"unit": target.display_name()}), battle.cursor.cell)
	elif mode == "soothe" or mode == "tame":
		battle.map.show_area([], [target.cell])
		var text := tr("Soothe {unit}") if mode == "soothe" else tr("Tame {unit}")
		battle.ui.show_cell_forecast(text.format({"unit": target.display_name()}), battle.cursor.cell)
	elif mode == "ride":
		battle.map.show_area([], [target.cell])
		var classes: Array = selected.mount_options(target.steed_record.species).map(func(c: String) -> String: return tr(c))
		battle.ui.show_cell_forecast(tr("Ride {unit} as a {class}").format({"unit": target.display_name(),
			"class": " / ".join(PackedStringArray(classes))}), battle.cursor.cell)
	elif mode == "steal":
		var names: Array[String] = []
		for i in battle.actions.stealable_items(selected, target):
			names.append(target.items[i].name)
		battle.ui.show_cell_forecast(tr("Steal from {unit}").format({"unit": target.display_name()}) + "\n" + ", ".join(names),
			battle.cursor.cell)
	elif active_spell and Spells.is_support(active_spell):
		var spell := Spells.get_spell(active_spell)
		battle.ui.show_heal_forecast(selected, target, active_spell, Spells.heal_amount(selected, spell, target), battle.cursor.cell)
	elif active_spell:
		var spell := Spells.get_spell(active_spell)
		battle.ui.show_forecast(selected, target, Combat.spell_forecast(selected, target, spell, battle.map), battle.cursor.cell,
			active_spell, not spell.get("physical", false), choices_for_target().size() > 1)  # MP is magic defense: shown for magic only
	else:
		battle.ui.show_forecast(selected, target, Combat.forecast(selected, target, battle.map), battle.cursor.cell,
			"", false, choices_for_target().size() > 1)


# --- Area spells (AREA_TARGET) ------------------------------------------------

## Free cursor limited to the spell's cast range; starts on the center hitting the most
## enemies (then the most breakable tiles).
func start_area() -> void:
	area_centers = Spells.area_centers(selected, active_spell, battle.map, battle.targets())
	var best := selected.cell
	var best_count := -1
	for c in area_centers:
		# Foes count first; breakable tiles only break ties.
		var count := Spells.area_targets(selected, active_spell, c, battle.targets(), battle.map).size() * 100 \
			+ Spells.area_tiles(active_spell, c, battle.map).size()
		if count > best_count:
			best = c
			best_count = count
	battle.cursor.cell = best
	battle.state = Battle.State.AREA_TARGET
	show_area_preview()


func area_move(dir: Vector2i) -> void:
	var to := area_step(area_centers, battle.cursor.cell, dir)
	if to != battle.cursor.cell:
		battle.cursor.cell = to
		show_area_preview()


## Where the area cursor goes from `from` when `dir` is pressed, among `centers`; `from`
## if nowhere. Gaps in the centers (the caster's own cell, tiles a terraform can't take)
## don't stop it: the nearest center straight ahead, however far; failing that, the
## nearest center further that way in a group cut off from the cursor's own (fewest
## steps, then closest to the line). Cells of its own group off the line don't count,
## so at the edge of the range it stops instead of sliding along it.
static func area_step(centers: Array[Vector2i], from: Vector2i, dir: Vector2i) -> Vector2i:
	var ahead := centers.filter(func(c: Vector2i) -> bool: return _along(c - from, dir) > 0)
	var side := Vector2i(dir.y, dir.x)
	var in_line := ahead.filter(func(c: Vector2i) -> bool: return _along(c - from, side) == 0)
	if not in_line.is_empty():
		in_line.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _along(a - from, dir) < _along(b - from, dir))
		return in_line[0]
	# The cursor's group: centers joined to it side by side.
	var group := {from: true}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_back()
		for d in BattleMap.DIRS:
			var next := cur + d
			if not group.has(next) and centers.has(next):
				group[next] = true
				frontier.append(next)
	var best := from
	var best_key := Vector2i(-1, -1)
	for c: Vector2i in ahead:
		if group.has(c):
			continue
		var key := Vector2i(BattleMap.distance(from, c), absi(_along(c - from, side)))
		if best_key.x < 0 or key.x < best_key.x or (key.x == best_key.x and key.y < best_key.y):
			best = c
			best_key = key
	return best


## How far `v` goes along `axis` (a unit direction).
static func _along(v: Vector2i, axis: Vector2i) -> int:
	return v.x * axis.x + v.y * axis.y


func area_accept() -> void:
	if not Spells.can_cast_at(selected, active_spell, battle.cursor.cell, battle.targets(), battle.map):
		return
	battle.ui.hide_forecast()
	battle.state = Battle.State.BUSY
	input.last_action = "spell"
	await battle.actions.cast_area(selected, battle.cursor.cell, active_spell)
	input.finish_action()


func area_cancel() -> void:
	battle.ui.hide_forecast()
	battle.map.clear_ranges()
	selected.face_clear()
	battle.cursor.cell = selected.cell
	input.menus.open_magic_menu()


func area_victims() -> Array[Unit]:
	return Spells.area_targets(selected, active_spell, battle.cursor.cell, battle.targets(), battle.map)


func show_area_preview() -> void:
	selected.face(battle.cursor.cell)
	battle.map.show_area(area_centers, Spells.area_cells(active_spell, battle.cursor.cell, battle.map))
	var spell := Spells.get_spell(active_spell)
	var rows: Array = []
	for v in area_victims():
		rows.append([v.display_name(), v.hp, Combat.spell_damage(selected, v, spell, battle.map),
			Combat.spell_hit_chance(selected, v, spell, battle.map)])
	for cell in Spells.area_tiles(active_spell, battle.cursor.cell, battle.map):
		rows.append([battle.map.breakable_name(cell), battle.map.breakable_hp(cell),
			battle.actions.spell_tile_damage(selected, active_spell, cell), 100])
	var note := ""
	if spell.has("terraform"):
		note = "%s -> %s" % [battle.map.terrain_at(battle.cursor.cell).name, BattleMap.TERRAIN[spell.terraform].name]
	battle.ui.show_area_forecast(selected, active_spell, rows, battle.cursor.cell, note)
