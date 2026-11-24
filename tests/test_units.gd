extends "res://tests/test_base.gd"
## Levels and movement types, mounted units, classes, weapon effectiveness, races, generic names, kills and biography moments, the Dragon.


# --- Levels and movement types ------------------------------------------------


func test_all_levels_are_valid() -> void:
	for id in Levels.ORDER:
		var level := Levels.get_level(id)
		var layout: Array = level.layout
		for row in layout:
			check_eq(row.length(), layout[0].length(), "%s: rows have equal length" % id)
			for key in row:
				check(BattleMap.TERRAIN.has(key), "%s: unknown terrain '%s'" % [id, key])
		var taken := {}
		for data in level.players + level.enemies:
			var cell: Vector2i = data.cell
			check(Classes.DATA.has(data.get("class", "")), "%s: %s has a known class" % [id, data.name])
			if not Classes.DATA.has(data.get("class", "")):
				continue
			var cls := Classes.get_data(data["class"])
			for item_name in data.get("items", []):
				if Weapons.DATA.has(item_name):
					check(cls.weapons.has(Weapons.DATA[item_name].type),
						"%s: %s (%s) can wield its %s" % [id, data.name, data["class"], item_name])
			var race: String = data.get("race", "Human")
			check(Races.exists(race), "%s: %s has a known race" % [id, data.name])
			if not Races.DATA.has(race):
				continue
			check(Races.allows(race, data["class"]), "%s: %s can be a %s" % [id, race, data["class"]])
			var move_type := Races.move_type(race, data["class"])
			var key: String = layout[cell.y][cell.x]
			check(BattleMap.cost_for(key, move_type) >= 0,
				"%s: %s (%s) can stand on its start tile '%s'" % [id, data.name, move_type, key])
			check(not taken.has(cell), "%s: %s shares a start tile" % [id, data.name])
			taken[cell] = true


func test_level_select_loads_coastal_raid() -> void:
	Levels.selected = "coastal_raid"
	b.queue_free()
	await process_frame
	await _fresh_battle()
	Levels.selected = "river_crossing"  # restore before any check can bail out
	check_eq(b.map.terrain_key(Vector2i(13, 4)), "T", "island fort loaded")
	var pegasus := unit_named("Pegasus")
	var siren := unit_named("Siren")
	var lord := unit_named("Lord")
	check(pegasus != null and pegasus.move_type == "flying", "roster loaded with move types")
	check(pegasus.is_mounted() and pegasus.unit_class == "Flier", "and classes (a Footman on a pegasus)")
	var galley: Unit = unit_named("Galley")
	check(galley != null and galley.is_ship(), "player Galley is a ship")
	# The island is out of reach on foot (sea costs 6 > MOV 5), but not for fliers and mermaids.
	check(b.map.move_cost(Vector2i(11, 4), "foot") > lord.mov, "foot units can never step into the sea")
	check(b.map.cost_field(Vector2i(13, 4), "flying").has(pegasus.cell), "fliers can")
	check(b.map.cost_field(Vector2i(12, 5), "mermaid").has(siren.cell), "mermaids can (via the river mouth)")


func test_move_type_costs() -> void:
	var fighter := unit_named("Fighter")
	isolate([fighter])
	var m: BattleMap = b.map
	# The full terrain spec: MOV cost per move type, in this column order.
	var types := ["foot", "heavy", "horse", "mermaid", "ship", "flying", "spirit"]
	var x := -1.0
	var spec := {
		".": [1, 1, 1, 3, 6, 1, 1],
		"=": [0.7, 0.7, 0.7, 1.5, 5, 1, 1],
		"H": [1, 1, 1.2, 1, 10, 1, 1],
		"T": [1.5, 1.5, 1.5, 1.5, 1.5, 1, 1],
		"S": [1, 1, 1.5, 2, 5, 1, 1],
		"D": [1.5, 1.5, 3, 2, 4, 1, 1],
		"F": [2, 2, 4, 3, 10, 1, 1],
		"#": [10, 10, 20, 10, 20, 1, 1],
		"E": [8, 8, 16, 8, 20, 1, 1],
		"h": [4, 10, 10, 10, 20, 1, 1],
		"M": [7, 15, 15, 15, 20, 1, 1],
		"~": [6, 8, 8, 1, 1, 1, 1],
		"L": [6, 8, 8, 1, 1, 1, 1],
		"W": [6, 8, 8, 1, 1, 1, 1],
		"v": [20, 20, 20, 6, 8, 1, 1],
		"*": [1, 1, 1.5, 2, 5, 1, 1],
		"i": [1.5, 1, 2, 1, 4, 1, 1],
		"_": [1, 1, 1.5, 3, 10, 1.5, 1],
		"c": [1, 1, 1.5, 3, 10, 1.5, 1],
		"K": [1, 1, 1.5, 3, 10, 1.5, 1],
		"s": [1, 1, 1.5, 3, 10, 1.5, 1],
		"X": [x, x, x, x, x, x, 1],
		"G": [x, x, x, x, x, x, 1],
		"I": [2, 2, 2, 2, 20, 2, 1],
		"O": [x, x, x, x, x, 1, 1],
		"|": [x, x, x, x, x, 1, 1],
		"x": [x, x, x, x, x, x, 1],
		"/": [x, x, x, x, x, 1, 1],
		"Y": [x, x, x, x, x, 1, 1],
		"+": [x, x, x, x, x, x, 1],
		"B": [1, 1, 1, 1, 1, 1, 1],
	}
	check_eq(spec.size(), BattleMap.TERRAIN.size(), "every terrain is covered by the spec")
	for key in spec:
		for i in types.size():
			var got := BattleMap.cost_for(key, types[i])
			check(is_equal_approx(got, float(spec[key][i])),
				"%s (%s) for %s: expected %s, got %s" % [BattleMap.TERRAIN[key].name, key, types[i], spec[key][i], got])
	# Only fliers and spirits ignore terrain bonuses.
	check_eq(BattleMap.NO_TERRAIN_BONUS, ["flying", "spirit"], "fliers and spirits get no terrain bonuses")
	# Reachability follows the unit's type: (8, 4) is across the river from (6, 4).
	fighter.set_cell(Vector2i(6, 4))
	fighter.mov = 2
	check(not m.get_reachable(fighter, b.units()).cells.has(Vector2i(8, 4)), "foot can't cross the river")
	fighter.move_type = "flying"
	check(m.get_reachable(fighter, b.units()).cells.has(Vector2i(8, 4)), "flier crosses it")
	fighter.move_type = "ship"
	fighter.set_cell(Vector2i(7, 4))
	var ship_cells: Dictionary = m.get_reachable(fighter, b.units()).cells
	check(ship_cells.keys().all(func(c): return m.terrain_key(c) == "~"), "ship stays on water")


func test_flying_gets_no_terrain_bonus() -> void:
	var fighter := unit_named("Fighter")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([fighter, brig])
	brig.set_cell(Vector2i(4, 0))  # forest: DEF +1, AVO +20
	fighter.set_cell(Vector2i(3, 0))
	var grounded := Combat.damage(fighter, brig, b.map)
	var grounded_hit := Combat.hit_chance(fighter, brig, b.map)
	brig.move_type = "flying"
	check_eq(Combat.damage(fighter, brig, b.map), grounded + 1, "flier loses the forest's DEF +1")
	check(Combat.hit_chance(fighter, brig, b.map) > grounded_hit, "and its avoid bonus")


# --- Mounted units: no Shove, Rescue/Drop -------------------------------------


func test_mounted_units_cannot_shove() -> void:
	var fighter := unit_named("Fighter")
	var knight := unit_named("Knight")
	isolate([fighter, knight])
	fighter.set_cell(Vector2i(4, 6))
	knight.set_cell(Vector2i(5, 6))
	check(b.actions.can_shove(fighter, knight), "two foot units can shove")
	fighter.set_class("Jouster")
	check(not b.actions.can_shove(fighter, knight), "a mounted unit can't shove")
	check(not b.actions.can_shove(knight, fighter), "a mounted unit can't be shoved")
	ride(knight, "Pegasus")
	fighter.set_class("Axeman")
	check(not b.actions.can_shove(fighter, knight), "Fliers are mounted")
	knight.dismount()
	knight.set_race("Harpy")
	knight.set_class("Archer")
	check(knight.move_type == "flying" and b.actions.can_shove(fighter, knight),
		"Harpies fly but aren't mounted, so they can be shoved")


func test_rescue_rules() -> void:
	var fighter := unit_named("Fighter")
	var knight := unit_named("Knight")
	var archer := unit_named("Archer")
	isolate([fighter, knight, archer])
	fighter.set_cell(Vector2i(4, 6))
	knight.set_cell(Vector2i(5, 6))
	archer.set_cell(Vector2i(3, 6))
	check(b.actions.rescue_targets(fighter).is_empty(), "foot units can't rescue")
	fighter.set_class("Jouster")
	check_eq(b.actions.rescue_targets(fighter).size(), 2, "a mounted unit can rescue adjacent foot allies")
	ride(archer, "Pegasus")
	check_eq(b.actions.rescue_targets(fighter), [knight], "mounted allies can't be rescued")
	archer.dismount()
	archer.set_race("Harpy")
	archer.set_class("Archer")
	check(b.actions.rescue_targets(fighter).has(archer), "unmounted fliers (Harpy) can be rescued")
	archer.set_class("Galley")
	check(not b.actions.rescue_targets(fighter).has(archer), "ships can't be rescued")


func test_rescue_and_drop_ferry() -> void:
	var fighter := unit_named("Fighter")
	var lord := unit_named("Lord")
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	# An idle Archer keeps the player phase open; the Brigand avoids an instant Victory.
	isolate([fighter, lord, archer, brig])
	archer.set_cell(Vector2i(0, 0))
	brig.set_cell(Vector2i(14, 9))
	ride(fighter, "Rouncey")  # a Jouster, with the horse's Canto
	fighter.set_cell(Vector2i(4, 6))
	lord.set_cell(Vector2i(5, 6))
	var as_before := Combat.attack_speed(fighter)
	# Rescue: select the Fighter, stay in place, Rescue the Lord.
	b.cursor.cell = fighter.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Rescue")
	check_eq(b.map.area_cells, [lord.cell], "rescue target previewed")
	await press(KEY_Z)
	check(b.input.canto_move, "a Jouster has Canto")
	await press(KEY_X)  # stay put
	check(fighter.carrying == lord and lord.carried_by == fighter, "Lord is being carried")
	check(not b.units().has(lord), "carried units are off the map")
	check(not lord.visible, "and hidden")
	check(fighter.has_acted, "rescuing ends the rescuer's turn")
	check_eq(b.state, b.State.IDLE, "a carried Lord isn't a defeat")
	check(Combat.attack_speed(fighter) < as_before, "carrying halves AGI (attack speed drops)")
	# Next turn: ride east and drop the Lord, who can still act.
	fighter.has_acted = false
	b.cursor.cell = fighter.cell
	await press(KEY_Z)
	for i in 4:
		await press(KEY_RIGHT)
	await press(KEY_Z)
	check_eq(fighter.cell, Vector2i(8, 6), "carrier moved (across the river ford)")
	await pick("Drop")
	var drop_cell: Vector2i = b.input.targeting.cells[0]
	await press(KEY_Z)
	await press(KEY_X)  # no Canto move
	check(fighter.carrying == null and lord.carried_by == null, "dropped")
	check_eq(lord.cell, drop_cell, "Lord set down on the chosen cell")
	check(b.units().has(lord) and lord.visible, "back on the map")
	check(fighter.has_acted, "dropping ends the carrier's turn")
	check(not lord.has_acted, "the dropped Lord can still act")
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	check_eq(b.state, b.State.SELECTED, "and can be selected to move on")


func test_fallen_carrier_drops_passenger() -> void:
	var fighter := unit_named("Fighter")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([fighter, lord, brig])
	fighter.set_class("Jouster")
	fighter.set_cell(Vector2i(4, 6))
	lord.set_cell(Vector2i(5, 6))
	await b.actions.do_rescue(fighter, lord)
	brig.set_cell(Vector2i(4, 5))
	fighter.hp = 1
	brig.dexterity = 60  # guaranteed hit
	await b.actions.do_combat(brig, fighter)
	check(not is_instance_valid(fighter) or fighter.hp <= 0, "carrier fell")
	check_eq(lord.cell, Vector2i(4, 6), "passenger set down where the carrier fell")
	check(b.units().has(lord) and lord.visible and lord.carried_by == null, "passenger back on the map")


func test_give_and_take() -> void:
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([fighter, archer, lord, brig])
	brig.set_cell(Vector2i(14, 9))
	ride(fighter, "Rouncey")
	ride(archer, "Rouncey")
	fighter.set_cell(Vector2i(4, 6))
	archer.set_cell(Vector2i(4, 7))
	lord.set_cell(Vector2i(5, 6))
	await b.actions.do_rescue(fighter, lord)
	fighter.set_cell(Vector2i(3, 6))
	check_eq(lord.cell, fighter.cell, "a carried unit's cell follows its carrier")
	fighter.set_cell(Vector2i(4, 6))
	check(b.actions.take_targets(archer) == [fighter], "a free carrier next to one can Take")
	# Give: the Fighter hands the Lord to the Archer, and can still act.
	b.cursor.cell = fighter.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Give")
	check_eq(b.input.targeting.targets, [archer] as Array[Unit], "Give: to the adjacent free carrier")
	await press(KEY_Z)
	check(archer.carrying == lord and lord.carried_by == archer and fighter.carrying == null, "given to the Archer")
	check_eq(lord.cell, archer.cell, "where its new carrier is")
	check_eq(b.state, b.State.MENU, "back in the unit menu")
	check(not fighter.has_acted and b.input.move_committed, "Give doesn't end the turn, but commits the move")
	check(not b.ui.menu_options.has("Give"), "nothing left to give")
	# Take: and back again.
	await pick("Take")
	await press(KEY_Z)
	check(fighter.carrying == lord and lord.carried_by == fighter and archer.carrying == null, "taken back")
	check(b.actions.give_targets(archer).is_empty(), "only a carrier can Give")


func test_trade_with_carried_unit() -> void:
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([fighter, archer, lord, brig])
	brig.set_cell(Vector2i(14, 9))
	ride(fighter, "Rouncey")
	fighter.set_cell(Vector2i(4, 6))
	lord.set_cell(Vector2i(5, 6))
	archer.set_cell(Vector2i(4, 7))
	await b.actions.do_rescue(fighter, lord)
	check(b.actions.trade_partners(fighter).has(lord), "the carrier trades with its passenger")
	var partners: Array[Unit] = b.actions.trade_partners(archer)
	check_eq(partners.find(lord), partners.find(fighter) + 1, "a unit next to the carrier can too, right after the carrier")
	# The Archer trades its first item to the Lord.
	var given: String = archer.items[0].name
	var lord_count := lord.items.size()
	b.cursor.cell = archer.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Trade")
	while b.input.targeting.targets[b.input.targeting.index] != lord:
		await press(KEY_RIGHT)
	check_eq(b.cursor.cell, fighter.cell, "the cursor shows the passenger on its carrier")
	await press(KEY_Z)
	check_eq(b.input.trade.partner, lord, "trading with the Lord")
	await press(KEY_Z)
	await press(KEY_Z)
	check_eq(lord.items.size(), lord_count + 1, "the Lord got an item")
	check_eq(lord.items[-1].name, given, "the Archer's")


func test_status_screen_carrier_link() -> void:
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([fighter, archer, lord, brig])
	ride(fighter, "Rouncey")
	fighter.set_cell(Vector2i(4, 6))
	lord.set_cell(Vector2i(5, 6))
	archer.set_cell(Vector2i(0, 0))
	await b.actions.do_rescue(fighter, lord)
	b.input.open_status(fighter)
	check(b.ui.status_screen._hint.text.contains("Z: Lord"), "the hint names the carried unit")
	await press(KEY_Z)
	check_eq(b.input.status_unit, lord, "Z: the carried Lord")
	check_eq(b.ui.status_screen.unit, lord, "shown")
	await press(KEY_Z)
	check_eq(b.input.status_unit, fighter, "Z again: back to the carrier")
	await press(KEY_Z)
	await press(KEY_UP)
	check_eq(b.input.status_unit, fighter, "Up from the passenger: its carrier")
	await press(KEY_Z)
	await press(KEY_DOWN)
	check_eq(b.input.status_unit, archer, "Down from the passenger: the unit after its carrier")
	b.input.status_unit = lord
	await press(KEY_X)
	check_eq(b.cursor.cell, fighter.cell, "closing on the passenger leaves the cursor on its carrier")


# --- Classes ------------------------------------------------------------------


func test_class_data_is_consistent() -> void:
	for id in Classes.DATA:
		var c: Dictionary = Classes.DATA[id]
		check(BattleMap.MOVE_TYPES.has(c.move), "%s: known move type %s" % [id, c.move])
		check(not c.weapons.is_empty() or c.get("creature", false), "%s: wields something" % id)
		for t in c.weapons:
			check(Weapons.DATA.values().any(func(w): return w.type == t), "%s: weapon type %s exists" % [id, t])
		var trainee := Classes.is_trainee(id)
		for p in Classes.promotions(id):
			check(Classes.DATA.has(p) and Classes.DATA[p].get("promoted", false) != trainee,
				"%s: promotes into a %s class (%s)" % [id, "tier 1" if trainee else "promoted", p])
		for p in c.get("skips_to", []):
			check(trainee and Classes.DATA.has(p) and Classes.DATA[p].get("promoted", false),
				"%s: a trainee skipping to a promoted class (%s)" % [id, p])
	check_eq(Classes.offered_promotions("Guard"), ["Juggernaut", "Vanguard"], "Guard -> Juggernaut or Vanguard (by default)")
	check_eq(Classes.offered_promotions("Sentry"), ["Juggernaut", "Paviser"], "Sentry -> Juggernaut or Paviser (by default)")
	var lord := unit_named("Lord")
	lord.level = 7
	lord.set_class("Swordmaster")
	check_eq(lord.level, 7, "changing class keeps the level")


func test_class_weapon_restrictions() -> void:
	var lord := unit_named("Lord")
	var mage := unit_named("Mage")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	lord.items.push_front(Items.make("Cheap Axe"))
	check_eq(lord.weapon.name, "Cheap Sword", "a Swordsman skips the axe it can't wield")
	lord.equip(0)
	check_eq(lord.items[0].name, "Cheap Axe", "equip() refuses weapons the class can't wield")
	check(lord.weapons().all(func(w): return w.type == "sword"), "weapons() lists only wieldable ones")
	check_eq(mage.weapon.name, "Quarterstaff", "Mages wield staves")
	clear_board([mage, brig])
	mage.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(6, 2))
	check_eq(Combat.triangle(mage, brig), 0, "staves sit outside the triangle")
	check(Combat.can_counter(brig, mage), "a staff counters in melee")
	# The items menu marks the axe as unusable.
	lord.set_cell(Vector2i(4, 4))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Items")
	check(b.ui.menu_options[0].ends_with("(x)"), "unusable weapon is marked (x)")


func test_hedge() -> void:
	var m: BattleMap = b.map
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([brig])
	var hedge := Vector2i(4, 5)
	m.set_terrain(hedge, "E")
	brig.set_cell(hedge + Vector2i.UP)
	brig.set_class("Axeman")
	check_eq(m.unit_cost(brig, hedge), 8.0, "a hedge costs a foot unit 8")
	check(not m.get_reachable(brig, b.units()).cells.has(hedge), "more than a MOV 5 foot unit has")
	brig.set_class("Berserker")  # MOV 6
	brig.personal_skills.assign(["Celerity"])
	brig.statuses["Marching"] = 1
	check_eq(brig.mov, 9, "MOV boosts: Celerity +1, Marching +2")
	check(m.get_reachable(brig, b.units()).cells.has(hedge), "but enough MOV boosts get it in")
	brig.personal_skills.clear()
	brig.statuses.erase("Marching")
	brig.set_class("Axeman")
	brig.set_class("Tracker")
	check_eq(m.unit_cost(brig, hedge), 8.0, "Forester doesn't count hedges as forests")
	check_eq(BattleMap.cost_for("E", "heavy"), 8.0, "armor pays what foot pays")
	for move in ["horse", "camel", "drake"]:
		check_eq(BattleMap.cost_for("E", move), 16.0, "%s pays double" % move)
	check_eq(BattleMap.cost_for("E", "flying"), 1.0, "fliers cross a hedge for 1")
	check_eq([m.terrain_def(hedge), m.terrain_avoid(hedge)], [3, 30], "good cover")
	m.set_terrain(hedge, "F")


func test_swim_and_climb_costs() -> void:
	# Exact costs are in test_move_type_costs; this checks what they mean on a map.
	var m: BattleMap = b.map
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	check(brig.move_type == "foot" and Skills.has(brig, "Climbing"), "Brigands are foot units that climb")
	isolate([brig])
	brig.set_cell(Vector2i(1, 3))  # next to the (2, 3) mountain
	check_eq(m.unit_cost(brig, Vector2i(2, 3)), 4.0, "Climbing: mountains cost 4")
	check(m.get_reachable(brig, b.units()).cells.has(Vector2i(2, 3)), "a MOV 5 climber can scale a mountain")
	brig.set_class("Axeman")
	check(not m.get_reachable(brig, b.units()).cells.has(Vector2i(2, 3)), "a MOV 5 foot unit can't (7)")
	brig.set_cell(Vector2i(6, 0))  # next to the river at (7, 0)
	brig.set_class("Corsair")
	check_eq(m.unit_cost(brig, Vector2i(7, 0)), 2.0, "Swimming: rivers cost 2")
	check(m.get_reachable(brig, b.units()).cells.has(Vector2i(7, 0)), "a swimmer wades into the river")
	check_eq(m.unit_cost(brig, Vector2i(4, 5)), 2.0, "but forests cost what they cost any foot unit")
	# Berserkers keep the Brute's Climbing, but don't swim.
	brig.set_class("Berserker")
	check_eq(m.unit_cost(brig, Vector2i(7, 0)), 6.0, "a Berserker doesn't swim: the river costs it 6")
	brig.set_cell(Vector2i(1, 3))
	check(m.get_reachable(brig, b.units()).cells.has(Vector2i(2, 3)), "and scales the mountain")
	# Scouts: Forester.
	brig.set_class("Tracker")
	check_eq(m.unit_cost(brig, Vector2i(4, 5)), 1.5, "Forester: forests cost 1.5")
	# Terrain skills multiply the move type's cost: a horse with Swimming still pays 4 in
	# forests, and a third of its 8 in rivers.
	brig.set_class("Jouster")
	brig.learned.assign(["Swimming"])
	check_eq(m.unit_cost(brig, Vector2i(4, 5)), 4.0, "a swimming horse is still slow in forests")
	check_eq(m.unit_cost(brig, Vector2i(7, 0)), 2.67, "but swims: a third of its river cost")
	# Ratios: never under 1 MOV nor dearer when below 1; above 1, a penalty; they multiply.
	check_eq(BattleMap.ratio_cost(1.5, 0.5), 1.0, "a bonus never takes a cost under 1")
	check_eq(BattleMap.ratio_cost(0.7, 0.5), 0.7, "nor raises a cost already under 1")
	check_eq(BattleMap.ratio_cost(2.0, 2.0), 4.0, "a ratio above 1 is a penalty")
	brig.set_class("Tracker")
	brig.learned.assign(["Forester"])
	check_eq(m.unit_cost(brig, Vector2i(4, 5)), 1.5, "the same skill from two sources counts once")


func test_inspire_buffs_adjacent_allies() -> void:
	var banner := unit_named("Flagbearer")
	var knight := unit_named("Knight")
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([banner, knight, fighter, archer, brig])
	banner.set_cell(Vector2i(4, 6))
	knight.set_cell(Vector2i(5, 6))
	fighter.set_cell(Vector2i(4, 7))
	archer.set_cell(Vector2i(6, 6))
	brig.set_cell(Vector2i(5, 5))
	var dmg_before := Combat.damage(knight, brig, b.map)
	var taken_before := Combat.damage(brig, knight, b.map)
	b.cursor.cell = banner.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Inspire")
	check_eq(b.map.area_cells.size(), 2, "both adjacent allies are previewed")
	await press(KEY_Z)
	check_eq(knight.inspire_bonus, 1, "Lv 1 Inspire: +1")
	check_eq(fighter.inspire_bonus, 1, "every adjacent ally is inspired")
	check_eq(archer.inspire_bonus, 0, "allies 2 tiles away are not")
	check_eq(Combat.damage(knight, brig, b.map), dmg_before + 1, "+1 STR")
	check_eq(Combat.damage(brig, knight, b.map), maxi(0, taken_before - 1), "+1 DEF")
	check(banner.has_acted, "Inspire ends the Flagbearer's turn")
	check_eq(banner.exp_points, roundi(Experience.INSPIRE_EXP * 1.1), "Inspire EXP (Human x1.1)")
	check_eq(Classes.inspire_bonus(5), 2, "Lv 5: +2")
	check_eq(Classes.inspire_bonus(20), 5, "Lv 20: +5")
	b.phases.clear_inspire(Unit.Team.ENEMY)
	check_eq(knight.inspire_bonus, 1, "lasts through the enemy phase")
	b.phases.clear_inspire(Unit.Team.PLAYER)
	check_eq(knight.inspire_bonus, 0, "gone at the next player phase")


func test_ship_board_and_unload() -> void:
	var ship := unit_named("Archer")
	var lord := unit_named("Lord")
	var knight := unit_named("Knight")
	var fighter := unit_named("Fighter")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	# An idle Fighter keeps the player phase open; the Brigand avoids an instant Victory.
	isolate([ship, lord, knight, fighter, brig])
	ship.set_class("Galley")
	ship.set_cell(Vector2i(7, 4))
	lord.set_cell(Vector2i(6, 4))
	knight.set_cell(Vector2i(6, 5))
	fighter.set_cell(Vector2i(0, 0))
	brig.set_cell(Vector2i(14, 9))
	check(not b.actions.can_shove(lord, ship), "ships can't be shoved")
	# The Lord boards without moving.
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Board")
	check_eq(b.map.area_cells, [ship.cell], "ship previewed")
	await press(KEY_Z)
	check(lord.carried_by == ship and ship.passengers == [lord], "Lord is aboard")
	check(not b.units().has(lord) and not lord.visible, "passengers are off the map")
	check(lord.has_acted, "boarding ends the boarder's turn")
	check_eq(b.state, b.State.IDLE, "a Lord aboard isn't a defeat")
	# The Knight walks up to the ship and boards: now it's full.
	b.cursor.cell = knight.cell
	await press(KEY_Z)
	await press(KEY_UP)
	await press(KEY_Z)
	await pick("Board")
	await press(KEY_Z)
	check_eq(ship.passengers.size(), 2, "two aboard")
	fighter.set_cell(Vector2i(8, 4))
	check(b.actions.board_targets(fighter).is_empty(), "a full ship takes nobody else")
	fighter.set_cell(Vector2i(0, 0))
	# New phase: passengers are refreshed even while aboard.
	await b.phases.start_player_phase()
	check(not lord.has_acted and not knight.has_acted, "passengers get their action back")
	# The ship sails one tile and unloads the Lord, then the Knight, without ending its turn.
	b.cursor.cell = ship.cell
	await press(KEY_Z)
	await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(ship.cell, Vector2i(7, 5), "ship moved")
	await pick("Unload")
	check_eq(b.state, b.State.MENU, "two passengers: pick who to unload")
	await pick("Lord")
	var lord_cell: Vector2i = b.input.targeting.cells[0]
	await press(KEY_Z)
	check(lord.carried_by == null and lord.visible and b.units().has(lord), "Lord unloaded")
	check_eq(lord.cell, lord_cell, "onto the chosen cell")
	check(not ship.has_acted, "unloading doesn't end the ship's turn")
	check_eq(b.state, b.State.MENU, "the ship's menu reopens")
	await press(KEY_X)
	check_eq(ship.cell, Vector2i(7, 5), "after unloading, cancel no longer undoes the move")
	await pick("Unload")
	await press(KEY_Z)
	check(ship.passengers.is_empty() and b.units().has(knight), "Knight unloaded too")
	check(not b.ui.menu_options.has("Unload"), "nothing left to unload")
	await pick("Wait")
	check(ship.has_acted, "Wait ends the ship's turn")
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	check_eq(b.state, b.State.SELECTED, "the unloaded Lord can act")


func test_sunk_ship_sets_passengers_ashore() -> void:
	var ship := unit_named("Archer")
	var knight := unit_named("Knight")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([ship, knight, brig])
	ship.set_class("Galley")
	ship.set_cell(Vector2i(7, 4))
	knight.set_cell(Vector2i(6, 4))
	await b.actions.do_board(knight, ship)
	brig.set_cell(Vector2i(8, 4))
	ship.hp = 1
	brig.dexterity = 60  # guaranteed hit
	await b.actions.do_combat(brig, ship)
	check(not is_instance_valid(ship) or ship.hp <= 0, "ship sank")
	check(b.units().has(knight) and knight.visible and knight.carried_by == null, "passenger back on the map")
	check_eq(b.map.move_cost(knight.cell, knight.move_type) >= 0, true, "on a cell it can stand on")
	check_eq(BattleMap.distance(knight.cell, Vector2i(7, 4)), 1, "next to where the ship sank")


# --- Weapon effectiveness -----------------------------------------------------


func test_effectiveness_triples_might() -> void:
	# Each weapon goes to a class that can wield it (classes restrict weapon types).
	var archer := unit_named("Archer")
	var knight := unit_named("Knight")
	var fighter := unit_named("Fighter")
	var target := unit_named("Cleric")
	isolate([archer, knight, fighter, target])
	target.set_cell(Vector2i(6, 2))  # plain: no terrain DEF
	var cases := [
		["Cheap Bow", "flying", archer], ["Pike", "horse", knight],
		["Hammer", "heavy", fighter], ["Woodcutter", "ship", fighter],
	]
	for c in cases:
		var attacker: Unit = c[2]
		attacker.set_cell(Vector2i(4, 2) if c[0] == "Cheap Bow" else Vector2i(5, 2))
		give_weapon(attacker, c[0])
		check_eq(attacker.weapon.name, c[0], "%s equipped" % c[0])
		var mt: int = Weapons.DATA[c[0]].mt
		var tri := Combat.triangle(attacker, target)
		target.tags.assign(["foot"])
		var normal := Combat.damage(attacker, target, b.map)
		check_eq(normal, maxi(0, attacker.strength + mt + tri - target.defense), "%s vs foot: normal damage" % c[0])
		target.tags.assign([c[1]])
		check(Combat.is_effective(attacker.weapon, target), "%s is effective vs %s" % [c[0], c[1]])
		check_eq(Combat.damage(attacker, target, b.map), attacker.strength + mt * 3 + tri - target.defense,
			"%s vs %s: might x3" % [c[0], c[1]])
		attacker.items.remove_at(0)
		attacker.set_cell(Vector2i(0, 9 - cases.find(c)))
	# Effectiveness counts on counters too: an archer's bow shoots down a flier at range 2.
	target.tags.assign(["flying"])
	archer.set_cell(Vector2i(8, 2))
	check_eq(Combat.forecast(target, archer, b.map).def.multiplier, 3, "counter forecast flags effectiveness")


func test_spirits_resist_non_silver_weapons() -> void:
	var blade := unit_named("Fighter")
	var wraith := unit_named("Archer")
	var mage := unit_named("Mage")
	isolate([blade, wraith, mage])
	blade.set_cell(Vector2i(5, 2))
	wraith.set_cell(Vector2i(6, 2))
	blade.strength = 15  # enough to hurt through DEF either way
	give_weapon(blade, "Cheap Axe")
	var full := Combat.damage(blade, wraith, b.map)
	wraith.tags.assign(["spirit"])
	check_eq(Combat.damage(blade, wraith, b.map), floori(full / 2.0), "non-silver weapon: half damage")
	check(Combat.side_stats(blade, wraith, b.map).resisted, "forecast flags the resistance")
	# Silver: not resisted, and effective (x3 might).
	blade.items.remove_at(0)
	give_weapon(blade, "Silver Axe")
	var mt: int = Weapons.DATA["Silver Axe"].mt
	check_eq(Combat.damage(blade, wraith, b.map), blade.strength + mt * 3 - wraith.defense,
		"silver weapon: full damage, might x3")
	check(not Combat.side_stats(blade, wraith, b.map).resisted, "silver isn't resisted")
	# Magic isn't a physical weapon: spirits take it normally.
	var fire := Spells.get_spell("Ember")
	mage.set_cell(Vector2i(4, 2))
	var vs_spirit := Combat.spell_damage(mage, wraith, fire, b.map)
	wraith.tags.assign(["foot"])
	check_eq(vs_spirit, Combat.spell_damage(mage, wraith, fire, b.map), "spells ignore spirit resistance")


func test_forecast_shows_effectiveness() -> void:
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([archer, brig])
	archer.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(7, 2))
	brig.tags.assign(["flying"])
	b.ui.show_forecast(archer, brig, Combat.forecast(archer, brig, b.map), archer.cell)
	check(b.ui._forecast.is_effective(0), "the attacker's weapon is marked effective")
	check(not b.ui._forecast.is_effective(1), "(the defender's isn't)")


func test_ai_prefers_effective_weapon() -> void:
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var knight := unit_named("Knight")
	isolate([brig, knight])
	check_eq(knight.move_type, "heavy", "the Knight (Guard) wears heavy armor")
	brig.items.assign([Items.make("Cheap Axe"), Items.make("Hammer")])
	brig.set_cell(Vector2i(5, 2))
	knight.set_cell(Vector2i(6, 2))
	var plan: Dictionary = EnemyAI._best_attack(brig, b, {brig.cell: 0})
	check_eq(plan.get("weapon", {}).get("name", ""), "Hammer", "AI picks the Hammer vs armor")


# --- Races --------------------------------------------------------------------


func test_race_class_bans() -> void:
	for c in [
		["Naga", "Jouster", false], ["Naga", "Charger", false], ["Naga", "Footman", true],
		["Centaur", "Guard", true], ["Minotaur", "Outrider", false],
		["Harpy", "Guard", false], ["Harpy", "Jouster", true], ["Ent", "Gallant", false],
		["Ent", "Tracker", true], ["Ent", "Archer", true], ["Ent", "Sentry", true], ["Ent", "Phantom", false],
		["Stoneborn", "Tracker", true], ["Stoneborn", "Gladiator", true], ["Stoneborn", "Mariner", true],
		["Stoneborn", "Rogue", false], ["Stoneborn", "Assassin", false],
		["Stoneborn", "Jouster", false], ["Stoneborn", "Guard", true],
		["Stoneborn", "Axeman", true], ["Human", "Wayfarer", true],
	]:
		check_eq(Races.allows(c[0], c[1]), c[2], "%s %s allowed" % [c[0], c[1]])
	for r in Races.DATA:
		check(Races.DATA[r].has("description"), "%s has a description" % r)


func test_race_movement_and_tags() -> void:
	var fighter := unit_named("Fighter")  # Axeman
	var knight := unit_named("Knight")  # Guard
	var thief := unit_named("Thief", Unit.Team.ENEMY)  # Rogue
	var galley := unit_named("Archer")
	check_eq(fighter.tags, ["foot"] as Array[String], "a Human's tags are its class's")
	fighter.set_race("Naga")
	check_eq(fighter.move_type, "mermaid", "Nagas always move as aquatic")
	check(fighter.tags.has("foot") and fighter.tags.has("aquatic") and fighter.tags.has("reptile"),
		"and keep the class tag next to their own")
	knight.set_race("Centaur")
	check_eq(knight.move_type, "horse", "Centaur Guard moves as a horse")
	check(knight.tags.has("heavy") and knight.tags.has("horse"), "but is still a heavy target")
	check_eq(knight.mov_bonus, 0, "no MOV bonus outside foot and scout classes")
	knight.set_class("Footman")
	var base := Classes.mov("Footman")
	check_eq(knight.mov, base + 1, "+1 MOV in a foot class")
	knight.set_race("Lizal")
	check(Skills.has(knight, "Trail Crosser") and is_equal_approx(b.map.unit_cost(knight, Vector2i(7, 0)), 2.0)
		and is_equal_approx(b.map.unit_cost(knight, Vector2i(2, 3)), 4.0), "Lizal on foot swims and climbs")
	check_eq(knight.badge_key(), "swim_climb", "and shows it on its badge")
	check_eq(knight.mov, base, "bonus gone with the race")
	thief.set_class("Tracker")
	thief.set_race("Lizal")
	check(is_equal_approx(b.map.unit_cost(thief, Vector2i(4, 5)), 1.5)
		and is_equal_approx(b.map.unit_cost(thief, Vector2i(7, 0)), 2.0)
		and is_equal_approx(b.map.unit_cost(thief, Vector2i(2, 3)), 4.0), "a Lizal scout keeps scout movement too")
	knight.set_class("Jouster")
	check(knight.move_type == "horse" and Skills.terrain_ratio(knight, "~") == 1.0
		and Skills.terrain_ratio(knight, "M") == 1.0, "a Lizal rider just rides")
	fighter.set_race("Harpy")
	check_eq(fighter.move_type, "flying", "Harpies fly")
	fighter.set_class("Jouster")
	check_eq(fighter.move_type, "horse", "unless mounted")
	check(fighter.tags.has("flying"), "but still count as fliers")
	fighter.set_race("Ghost")
	check_eq(fighter.move_type, "spirit", "Ghosts always move as spirits")
	fighter.set_class("Axeman")
	fighter.set_race("Stoneborn")
	check(fighter.move_type == "heavy" and fighter.tags.has("heavy"), "Stoneborn move and count as heavy")
	check_eq(fighter.mov, Classes.mov("Axeman") - 1, "Stone Body: -1 MOV in a foot class")
	fighter.set_class("Guard")
	check_eq(fighter.mov, Classes.mov("Guard"), "not in armour, already that slow")
	fighter.set_class("Axeman")
	for race in ["Harpy", "Fairy"]:
		fighter.set_race(race)
		check_eq(fighter.mov, Classes.mov("Axeman") + 1, "%s: Fleet, +1 MOV in a foot class" % race)
	fighter.set_race("Stoneborn")
	fighter.set_race("Ent")
	check(fighter.move_type == "heavy" and not fighter.tags.has("heavy"), "Ents only move as heavy")
	galley.set_class("Galley")
	galley.set_race("Naga")
	check_eq(galley.move_type, "ship", "ships outrank other movement")
	galley.set_race("Ghost")
	check_eq(galley.move_type, "spirit", "but spirits outrank ships")


func test_movement_priority() -> void:
	var fighter := unit_named("Fighter")  # Axeman
	check_eq(Races.winning_move(["foot", "mermaid"]), "mermaid", "a skill beats a class of the same rank")
	check_eq(Races.winning_move(["horse", "flying"]), "horse", "horse beats flying")
	fighter.set_race("Naga")
	fighter.set_class("Guard")
	check_eq(fighter.move_type, "heavy", "a Naga in armor moves as heavy (heavy outranks aquatic)")
	check(fighter.tags.has("aquatic"), "and still counts as aquatic")
	fighter.set_class("Axeman")
	fighter.set_race("Human")
	fighter.personal_skills.append("Winged")
	fighter.set_class("Axeman")
	check(fighter.move_type == "flying" and fighter.tags.has("flying"), "a personal Winged skill flies too")
	fighter.mount_up(Mounts.generate("Rouncey"))
	check_eq(fighter.move_type, "horse", "a winged rider moves as its horse")
	check(fighter.tags.has("flying") and fighter.tags.has("horse"), "and counts as both")
	fighter.dismount()
	fighter.personal_skills.clear()
	fighter.set_race("Ghost")
	check(fighter.ride_problem("Rouncey") != "", "a Ghost doesn't ride: horses shy away from spirits")
	fighter.set_race("Human")
	fighter.items.append(Items.make("Power Ring"))
	check(Skills.innate(fighter).size() < Skills.of(fighter).size(), "equipment skills aren't innate")


func test_race_stats() -> void:
	var lord := unit_named("Lord")
	check_eq(lord.stat_cap("str"), 20, "Humans keep the class caps")
	lord.set_race("Ent")
	check_eq(lord.stat_cap("hp"), 90, "Ents: HP cap +10")
	check_eq(lord.stat_cap("agi"), 17, "AGI cap -3")
	check_eq(lord.stat_cap("def"), 23, "DEF cap +3")
	lord.growths = {"agi": 40, "def": 30}
	check_eq(lord.growth_rate("agi"), 30, "AGI growth -10")
	check_eq(lord.growth_rate("def"), 40, "DEF growth +10")
	lord.set_race("Elf")
	check_eq(lord.growth_rate("str"), 0, "unlisted stats keep their growth")
	lord.agility = 23
	check(lord.is_capped("agi") and lord.stat_cap("agi") == 23, "Elves: AGI cap 23")


func test_race_weaknesses_and_resistances() -> void:
	var fighter := unit_named("Fighter")  # Axeman
	var soldier := unit_named("Knight")  # Guard (spears)
	var target := unit_named("Cleric")
	isolate([fighter, soldier, target])
	target.set_cell(Vector2i(6, 2))  # plain: no terrain DEF
	soldier.set_cell(Vector2i(5, 2))
	fighter.set_cell(Vector2i(7, 2))
	fighter.strength = 15
	soldier.strength = 15
	var spear := Items.make("Cheap Spear")
	var axe := Items.make("Cheap Axe")
	# Weak (x2): spears vs aquatic, axes vs wooden.
	var human_dmg := Combat.damage(soldier, target, b.map)
	target.set_race("Naga")
	check_eq(Combat.multiplier(spear, target), 2, "spears are x2 vs aquatic")
	check_eq(Combat.damage(soldier, target, b.map), human_dmg + spear.mt, "spear might doubled vs Naga")
	target.set_race("Ent")
	check_eq(Combat.multiplier(axe, target), 2, "axes are x2 vs wooden")
	check_eq(Combat.multiplier(Items.make("Hammer"), target), 2, "the Hammer is just an axe vs Ents")
	# Effective (x3) beats Weak and isn't stacked with it.
	soldier.set_race("Centaur")
	check_eq(Combat.multiplier(Items.make("Hammer"), soldier), 3, "Hammer effective vs a Centaur Guard")
	check_eq(Combat.multiplier(Items.make("Pike"), soldier), 3, "and so is the Pike")
	# Undead: silver is x2; a Ghost's spirit tag makes it x3 instead (no stacking).
	var silver := Items.make("Silver Axe")
	target.set_race("Skeleton")
	check_eq(Combat.multiplier(silver, target), 2, "silver x2 vs Skeletons")
	check(not Combat.resists(target, axe), "Skeletons don't resist iron")
	target.set_race("Ghost")
	check_eq(Combat.multiplier(silver, target), 3, "silver x3 vs Ghosts (spirit), not x6")
	check(Combat.resists(target, axe), "Ghosts resist iron like any spirit")
	check(not Combat.resists(target, silver), "but not silver")


func test_race_spell_elements() -> void:
	var mage := unit_named("Mage")
	var target := unit_named("Cleric")
	isolate([mage, target])
	target.set_cell(Vector2i(6, 2))
	mage.set_cell(Vector2i(5, 2))
	mage.intelligence = 20
	target.mp = 0
	var fire := Spells.get_spell("Ember")
	var spike := Spells.get_spell("Earth Spike")
	var full := Combat.spell_damage(mage, target, fire, b.map)
	target.set_race("Naga")
	check_eq(Combat.spell_damage(mage, target, fire, b.map), floori(full / 2.0),
		"Nagas resist Fire once, though both Aquatic and Reptile resist it")
	check(Combat.spell_forecast(mage, target, fire, b.map).atk.resisted, "forecast flags it")
	target.set_race("Ent")
	check_eq(Combat.spell_damage(mage, target, fire, b.map), full + fire.power, "Ents take x2 Fire power")
	check_eq(Combat.spell_forecast(mage, target, fire, b.map).atk.multiplier, 2, "forecast shows x2")
	var spike_full: int = mage.intelligence + spike.power
	check_eq(Combat.spell_damage(mage, target, spike, b.map), floori(spike_full / 2.0), "and resist Earth")
	target.set_race("Ghost")
	check_eq(Combat.spell_damage(mage, target, fire, b.map), full + fire.power, "the undead burn too")


func test_race_carry_and_shove() -> void:
	var fighter := unit_named("Fighter")
	var knight := unit_named("Knight")
	var archer := unit_named("Archer")
	isolate([fighter, knight, archer])
	fighter.set_cell(Vector2i(4, 6))
	knight.set_cell(Vector2i(5, 6))
	archer.set_cell(Vector2i(3, 6))
	fighter.set_race("Centaur")
	check(b.actions.can_shove(fighter, knight), "Centaurs can shove")
	check(not b.actions.can_shove(knight, fighter), "but can't be shoved")
	check_eq(b.actions.rescue_targets(fighter).size(), 2, "and can carry allies on foot")
	archer.set_class("Jouster")
	check(not b.actions.rescue_targets(archer).has(fighter), "but can't be carried")
	fighter.set_race("Human")
	fighter.set_class("Jouster")
	knight.set_race("Ent")
	check(not b.actions.rescue_targets(fighter).has(knight), "Ents can't be carried")
	fighter.set_class("Axeman")
	check(not b.actions.can_shove(fighter, knight), "or shoved")
	knight.set_race("Stoneborn")
	check(not b.actions.can_shove(fighter, knight), "nor can the Stoneborn")
	archer.set_cell(Vector2i(0, 0))  # clear the landing cell
	check(b.actions.can_shove(knight, fighter), "though they can shove others")


func test_race_regen_and_exp() -> void:
	var lord := unit_named("Lord")
	var mage := unit_named("Mage")
	isolate([lord, mage])
	lord.set_cell(Vector2i(6, 2))  # plain: no tile healing
	lord.set_race("Troll")
	lord.hp = 5
	await b.phases.heal_on_tiles(Unit.Team.PLAYER)
	check_eq(lord.hp, 5 + ceili(lord.max_hp * 0.1), "Trolls regenerate 10% HP")
	var base := mage.base_mp_regen()
	mage.intelligence = 0
	check_eq(mage.mp_regen(), 0, "INT 0 regains no MP")
	mage.intelligence = 1
	check_eq(mage.mp_regen(), 1, "INT 1 regains 1 MP")
	mage.intelligence = 5
	check_eq(mage.mp_regen(), 1, "INT 5 regains 1 MP")
	mage.intelligence = 6
	check_eq(mage.mp_regen(), 2, "INT 6 regains 2 MP (rounded up)")
	mage.intelligence = 20
	check_eq(mage.mp_regen(), 4, "INT 20 regains 4 MP")
	base = mage.base_mp_regen()
	mage.set_race("Fairy")
	check_eq(mage.mp_regen(), base + ceili(mage.max_mp * 0.15), "Fairies recover 15% of max MP more")
	mage.set_race("Human")
	mage.learned.append("Mana Flow")
	check_eq(mage.mp_regen(), base + 1, "Mana Flow, now a learnable skill: 1 more")
	lord.exp_points = 0
	await b.actions.gain_exp(lord, 10)
	check_eq(lord.exp_points, 10, "Trolls earn plain EXP")
	lord.set_race("Human")
	await b.actions.gain_exp(lord, 10)
	check_eq(lord.exp_points, 21, "Humans earn 10% more")


func test_generic_names() -> void:
	var data := {"class": "Brute", "items": ["Cheap Axe"], "hp": 20, "str": 5, "dex": 1, "agi": 4,
		"lck": 0, "def": 3, "generic": true, "gender": "female"}
	var u := Unit.create("Brigand", Unit.Team.ENEMY, Vector2i.ZERO, data)
	check(u.generic, "marked generic")
	check(Names.DEFAULT.female.has(u.given_name), "a random name for its gender (%s)" % u.given_name)
	check_eq(u.unit_name, Unit.GENERIC_KEY + u.given_name, "its key: one no map or event can write")
	check_eq(u.token_letter(), "B", "its map token shows the class's initial")
	u.free()
	data.erase("generic")
	u = Unit.create("Brigand", Unit.Team.ENEMY, Vector2i.ZERO, data)
	check_eq(u.unit_name, "Brigand", "named units keep their roster name")
	u.free()
	# Campaign generics; bosses keep their names.
	await start_chapter(1)
	var enemies: Array[Unit] = b.units_of(Unit.Team.ENEMY)
	check(enemies.filter(func(e): return e.generic).size() >= 5, "chapter enemies are generics")
	check(unit_named("Commander", Unit.Team.ENEMY) != null, "the boss keeps its name")
	check(unit_named("Commander", Unit.Team.ENEMY).is_boss, "and is a boss")


func _generic(roster_name: String, extra := {}) -> Unit:
	var data := {"class": "Brute", "items": ["Cheap Axe"], "hp": 20, "str": 5, "dex": 1, "agi": 0,
		"lck": 0, "def": 3, "generic": true, "gender": "male"}
	return Unit.create(roster_name, Unit.Team.ENEMY, Vector2i.ZERO, data.merged(extra, true))


func test_generic_titles_and_blurbs() -> void:
	# The title: the roster's name, else its affiliation's title, else its class.
	var u := _generic("Lookout", {"affiliation": "bandits"})
	check_eq(u.display_name(), "Lookout", "the roster names it")
	check(u.given_name != "", "its real name is rolled (%s)" % u.given_name)
	check_eq(u.name_blurb(), "A criminal involved in banditry. Real name: %s." % u.given_name,
		"its blurb: the affiliation's description, then its real name")
	u.free()
	u = _generic("", {"affiliation": "bandits"})
	check_eq(u.display_name(), "Bandit", "unnamed: its affiliation's title")
	u.free()
	u = _generic("")
	check_eq(u.display_name(), "Brute", "no affiliation either: its class")
	check_eq(u.name_blurb(), "Real name: %s." % u.given_name, "just its real name")
	u.free()
	# A level names an affiliation per side; a roster's own wins.
	Levels.patches[Levels.selected] = {"affiliations": {"enemy": "pirates"}}
	u = _generic("")
	check_eq(u.affiliation, "pirates", "the level's affiliation for its side")
	check_eq(u.display_name(), "Pirate", "and its title")
	u.free()
	u = _generic("", {"affiliation": "mercenaries"})
	check_eq(u.affiliation, "mercenaries", "a roster's own affiliation wins")
	u.free()
	Levels.patches.erase(Levels.selected)
	# Named units show their name; "about" is their curated line.
	var named := Unit.create("Gorr", Unit.Team.ENEMY, Vector2i.ZERO, {"class": "Brute", "items": [],
		"hp": 20, "str": 5, "dex": 1, "agi": 0, "lck": 0, "def": 3,
		"about": "A young knight. Wise and talented.", "affiliation": "bandits"})
	check_eq(named.display_name(), "Gorr", "a named unit shows its name")
	check_eq(named.name_blurb(), "A young knight. Wise and talented.", "its about, over its affiliation's")
	named.free()


func test_generic_names_stay_hidden() -> void:
	var lord := unit_named("Lord")
	var u := _generic("Lookout", {"affiliation": "bandits"})
	u.set_cell(lord.cell + Vector2i.RIGHT)
	b.units_root.add_child(u)
	var real := u.given_name
	var foe_label: Variant = b.actions.foe_label(u)
	check_eq(Text.render(foe_label), "%s the Lookout" % real, "biographies name it: \"%s the Lookout\"" % real)
	# The status screen shows the title; the info cursor on it tells the real name.
	b.ui.show_status(u)
	var screen: StatusScreen = b.ui.status_screen
	var texts := _texts(screen)
	check(texts.has("Lookout"), "the status screen shows its title")
	check(not texts.any(func(t: String) -> bool: return t.contains(real)), "and not its real name")
	var on_name: Array = screen._entries.filter(func(e: Dictionary) -> bool: return e.node is Label and e.node.text == "Lookout")
	check(on_name.size() == 1 and on_name[0].text.ends_with("Real name: %s." % real), "the info cursor on its name has it")
	b.ui.status_screen.hide()
	# The unit list and the unit card.
	b.ui.unit_list.open(b.units())
	b.ui.unit_list.select_unit(u)
	check(b.ui.unit_list.units.has(u), "it's listed")
	var listed: Array = []
	var stack: Array[Node] = [b.ui.unit_list]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label:
			listed.append(node.text)
		stack.append_array(node.get_children())
	check(listed.has("Lookout") and not listed.any(func(t: String) -> bool: return t.contains(real)),
		"the unit list shows its title, not its name")
	b.ui.unit_list.hide()
	b.ui._fill_card(u)
	check_eq(b.ui._card_name.text, "Lookout", "the unit card shows its title")


func test_recruited_generic_steps_out() -> void:
	var u := _generic("Lookout", {"affiliation": "bandits"})
	var real := u.given_name
	b.events.recruit(u)
	check(not u.generic, "recruited, it's no longer generic")
	check_eq(u.unit_name, real + "#1", "its key: its name + #n, apart from any authored name")
	check_eq(u.display_name(), real, "it shows its real name")
	check_eq(u.token_letter(), real.left(1), "its token too")
	check_eq(Text.render(u.biography[-1]), "Known as Lookout (Bandits) before joining.", "its biography keeps what it was")
	check_eq(u.name_blurb(), "A criminal involved in banditry.", "its blurb keeps its affiliation, not the real-name line")
	u.free()
	u = _generic("")
	b.events.recruit(u)
	check_eq(Text.render(u.biography[-1]), "Known as Brute before joining.", "without an affiliation")
	u.free()


func test_generic_names_dont_answer_to_events() -> void:
	# A generic that rolls a character's name isn't that character to events.
	var lord := unit_named("Lord")
	var u := _generic("Bandit")
	u.given_name = "Lord"
	u.unit_name = Unit.GENERIC_KEY + "Lord"
	u.set_cell(lord.cell + Vector2i.RIGHT)
	b.units_root.add_child(u)
	check_eq(b.events.find_unit("Lord"), lord, "events find the Lord, not a generic named Lord")
	check_eq(u.display_name(), "Bandit", "it still shows its title")
	# Two recruits with one name get keys of their own.
	var first := _generic("Bandit")
	var second := _generic("Bandit")
	first.given_name = "Kyle"
	second.given_name = "Kyle"
	b.units_root.add_child(first)
	b.units_root.add_child(second)
	b.events.recruit(first)
	b.events.recruit(second)
	check_eq([first.unit_name, second.unit_name], ["Kyle#1", "Kyle#2"], "Kyle#1 and Kyle#2")
	check_eq([first.display_name(), second.display_name()], ["Kyle", "Kyle"], "both show as Kyle")


func test_kills_and_biography_moments() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	var dealt: Array[Unit] = []
	var bio := lord.biography.size()
	# First kill: unit and weapon kill counts, a biography entry.
	b.actions._apply_strike(lord, brig, {"hit": true, "crit": false, "dmg": 99}, dealt)
	check_eq(lord.kills, 1, "the kill counts")
	check_eq(lord.weapon.get("kills", 0), 1, "and so does the weapon's")
	check(Glossary.item(lord.weapon).contains("Kills: 1"), "shown in the weapon's description")
	check_eq(lord.biography.size(), bio + 1, "a biography entry")
	check(Text.render(lord.biography[-1]).begins_with("Felled their first foe, %s the Brigand" % brig.real_name()), "for the first kill (a generic: its name and title)")
	# A boss, with a critical hit.
	var boss := _spawn_enemy(Vector2i(6, 6))
	boss.is_boss = true
	boss.unit_name = "Warlord"
	b.actions._apply_strike(lord, boss, {"hit": true, "crit": true, "dmg": 99}, dealt)
	check(Text.render(lord.biography[-1]).begins_with("Defeated Warlord with a critical hit"), "boss kill noted")
	# Spells don't count toward the equipped weapon's kills.
	var foe := _spawn_enemy(Vector2i(6, 6))
	b.actions._apply_strike(lord, foe, {"hit": true, "crit": false, "dmg": 99, "spell": true}, dealt)
	check_eq(lord.kills, 3, "spell kills count for the unit")
	check_eq(lord.weapon.kills, 2, "but not for its weapon")
	# A close call, once per battle.
	foe = _spawn_enemy(Vector2i(6, 6))
	bio = lord.biography.size()
	lord.hp = lord.max_hp
	b.actions._apply_strike(foe, lord, {"hit": true, "crit": false, "dmg": lord.max_hp - 1}, dealt)
	check(Text.render(lord.biography[-1]).begins_with("Barely survived"), "close call noted")
	lord.hp = lord.max_hp
	b.actions._apply_strike(foe, lord, {"hit": true, "crit": false, "dmg": lord.max_hp - 1}, dealt)
	check_eq(lord.biography.size(), bio + 1, "once per battle")
	# Saved by Miracle.
	lord.hp = 10
	b.actions._apply_strike(foe, lord, {"hit": true, "crit": false, "dmg": 9, "procs": [[lord, "Miracle"]]}, dealt)
	check(Text.render(lord.biography[-1]).contains("thanks to Miracle"), "Miracle saves are noted")
	# Enemies get no entries.
	var enemy_bio := foe.biography.size()
	b.actions._apply_strike(lord, foe, {"hit": true, "crit": false, "dmg": foe.max_hp - 1}, dealt)
	check_eq(foe.biography.size(), enemy_bio, "enemies have no biography")


func test_dragon_and_fire_breath() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	b.units_root.add_child(Unit.create("Idle", Unit.Team.PLAYER, Vector2i(0, 0), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}))
	# The race: flies, counts as a flier and a reptile, breathes fire.
	lord.spells.clear()  # this Lord knows Earth Spike
	lord.set_race("Dragon")
	check_eq(lord.move_type, "flying", "Dragons fly")
	check(lord.tags.has("flying") and lord.tags.has("reptile"), "flier and reptile tags")
	check_eq(Skills.abilities(lord), ["Fire Breath"] as Array[String], "Fire Breath")
	check(not lord.is_caster(), "not a caster (no MP bar, no Magic menu)")
	# STR + 6 against DEF, fire: a Brigand takes it plainly, a reptile resists it.
	var breath := Spells.get_spell("Fire Breath")
	var expected := maxi(0, lord.combat_str() + 6 - brig.combat_def())
	check_eq(Combat.spell_damage(lord, brig, breath, b.map), expected, "STR + 6 vs DEF")
	brig.set_race("Lizal")
	check_eq(Combat.spell_damage(lord, brig, breath, b.map), floori(expected / 2.0), "reptiles resist fire")
	brig.set_race("Human")
	# Threat range includes the breath (range 2).
	lord.items.clear()
	check(b.offense_ranges(lord).has(Vector2i(1, 2)), "breath reach shows in its ranges")
	# Used from its own unit menu entry, with a spell-style forecast; no MP spent.
	var mp := lord.mp
	await open_menu_in_place(lord)
	check(not b.ui.menu_options.has("Magic"), "no Magic menu")
	await pick("Fire Breath")
	check_eq(b.input.targeting.mode, "ability", "targeting the breath")
	await press(KEY_X)
	check_eq(b.input.menus.context, "unit", "X goes back to the unit menu")
	await pick("Fire Breath")
	brig.hp = 99
	brig.max_hp = 99
	await press(KEY_Z)
	check(lord.has_acted, "breathing ends the turn")
	check_eq(lord.mp, mp, "no MP spent")
	# The AI breathes too: an unarmed enemy Dragon attacks with it.
	brig.set_race("Dragon")
	brig.transform()  # already in form: otherwise it would spend the turn changing
	brig.items.clear()
	brig.has_acted = false
	lord.hp = lord.max_hp
	var hp_before := lord.hp
	brig.set_cell(Vector2i(7, 6))  # range 2 from the Lord at (5, 6)
	brig.ai = AIProfiles.resolve({"move": "hold"})
	lord.agility = 0
	brig.dexterity = 100
	await EnemyAI.take_turn(brig, b)
	check(lord.hp < hp_before, "the enemy Dragon breathed on the Lord")



# --- Transforming -------------------------------------------------------------


func _shifter(race: String, extra := {}) -> Unit:
	return Unit.create(race, Unit.Team.PLAYER, Vector2i(5, 7), {"class": "Swordsman", "race": race,
		"items": ["Cheap Sword"], "hp": 20, "str": 5, "int": 4, "dex": 5, "agi": 5, "lck": 5, "def": 5}.merged(extra, true))


func test_transform_command() -> void:
	var lord := unit_named("Lord")
	var wolf := _shifter("Werewolf")
	clear_board([lord])
	b.units_root.add_child(wolf)
	await process_frame
	var str_before := wolf.combat_str()
	var agi_before := wolf.combat_agi()
	var mov_before := wolf.mov
	await open_menu_in_place(wolf)
	await pick("Transform")
	await get_tree_timer(0.7)
	check_eq(wolf.unit_class, "Beast", "it's a Beast")
	check(wolf.has_acted, "and the turn is spent")
	check_eq(wolf.weapon.name, "Claw", "it fights with a Claw")
	check_eq(wolf.items.size(), 1, "its sword stays in the inventory")
	check(not wolf.can_wield(wolf.items[0]), "but can't be used")
	check_eq(wolf.combat_str(), str_before + 3, "STR")
	check_eq(wolf.combat_agi(), agi_before + 3, "AGI")
	check_eq(wolf.mov, mov_before + 1, "MOV")
	check(wolf.tags.has("beast"), "it counts as a beast")
	check(Skills.has(wolf, "Feral"), "with the Beast's skill")
	check_eq(wolf.base_class, "Swordsman", "its class line is untouched")
	wolf.has_acted = false
	await open_menu_in_place(wolf)
	await pick("Transform")
	await get_tree_timer(0.7)
	check_eq(wolf.unit_class, "Swordsman", "back to what it was")
	check_eq(wolf.weapon.name, "Cheap Sword", "armed again")
	check_eq(wolf.combat_str(), str_before, "the boost is gone")
	check(not wolf.tags.has("beast"), "and the beast tag")
	check(wolf.natural_weapons().is_empty(), "and the Claw")
	check(not Skills.has(wolf, "Feral"), "and the Beast's skill")
	wolf.queue_free()


func get_tree_timer(seconds: float) -> void:
	await b.get_tree().create_timer(seconds).timeout


func test_forms_differ() -> void:
	var dragon := _shifter("Dragon", {"spells": ["Spark"], "transformed": true})
	check_eq(dragon.unit_class, "Beast", "a roster can start it in form")
	check_eq(dragon.transformed_from, "Swordsman", "remembering what it was")
	check_eq(dragon.weapon.name, "Fang", "a dragon gets a Fang")
	check(Skills.abilities(dragon).has("Fire Breath"), "keeps Fire Breath")
	check_eq(dragon.move_type, "flying", "keeps flying")
	check(dragon.spells.has("Spark") and dragon.attack_spells().has("Spark"), "and its spells")
	check_eq(dragon.combat_def(), 5 + 4, "DEF")
	dragon.revert_form()
	check(dragon.natural_weapons().is_empty(), "no Fang in human form")
	check(Skills.abilities(dragon).has("Fire Breath"), "Fire Breath stays")
	dragon.free()
	var human := _shifter("Human")
	check(not human.can_transform(), "other races can't")
	human.free()
	var rider := _shifter("Dragon", {"mount": {"species": "Rouncey"}})
	check(not rider.can_transform(), "not while mounted")
	rider.free()
	var wolf := _shifter("Werewolf", {"transformed": true})
	check(wolf.ride_problem("Rouncey") != "", "and it can't mount in form")
	wolf.free()


func test_form_keeps_its_class_progress() -> void:
	var wolf := _shifter("Werewolf", {"class": "Swordmaster", "transformed": true})
	check_eq(wolf.own_class(), "Swordmaster", "its real class")
	check_eq(wolf.stat_cap("str"), Classes.caps("Swordmaster").str, "its caps")
	check_eq(wolf.level_cap(), Classes.level_cap("Swordmaster"), "its level cap")
	var swordmaster_skill: Array = Classes.learn_table("Swordmaster").values()
	if not swordmaster_skill.is_empty():
		var lv: int = Classes.learn_table("Swordmaster").keys()[0]
		check(wolf.skills_learned_at(lv, lv).has(swordmaster_skill[0]), "what its class teaches")
	var back := SaveGame.unit_from_dict(SaveGame.unit_to_dict(wolf))
	check_eq(back.unit_class, "Beast", "saved in form")
	check_eq(back.transformed_from, "Swordmaster", "with what it was")
	back.revert_form()
	check_eq(back.unit_class, "Swordmaster", "and turns back after loading")
	check_eq(back.branches.get("foot", ""), "Swordmaster", "with its branch")
	back.free()
	wolf.free()


func test_form_ends_with_the_map() -> void:
	var wolf := _shifter("Werewolf", {"transformed": true})
	Campaign._reset_for_next_map(wolf)
	check_eq(wolf.unit_class, "Swordsman", "changes back when the map ends")
	check_eq(wolf.transformed_from, "", "with nothing left over")
	wolf.free()


func test_death_in_form_is_recorded_as_its_class() -> void:
	var wolf := _shifter("Werewolf", {"transformed": true})
	b.units_root.add_child(wolf)
	await process_frame
	var deaths: int = b.campaign_deaths.size()
	b.actions._record_death(wolf, "Fell")
	check_eq(b.campaign_deaths.size(), deaths + 1, "recorded")
	check_eq(b.campaign_deaths[-1].unit.unit_class, "Swordsman", "under the class it really was")
	b.campaign_deaths.pop_back()
	b.fallen_names.pop_back()
	wolf.queue_free()


func test_ai_transforms_when_a_foe_is_close() -> void:
	var lord := unit_named("Lord")
	var dragon := _shifter("Dragon")
	dragon.team = Unit.Team.ENEMY
	clear_board([lord])
	b.units_root.add_child(dragon)
	await process_frame
	dragon.set_cell(lord.cell + Vector2i(3, 0))
	await EnemyAI.take_turn(dragon, b)
	check_eq(dragon.unit_class, "Beast", "takes its form as the fight nears")
	check(dragon.has_acted, "which spends its turn")
	var cell := dragon.cell
	dragon.has_acted = false
	await EnemyAI.take_turn(dragon, b)
	check_eq(dragon.unit_class, "Beast", "and never changes back")
	check(dragon.cell != cell or lord.hp < lord.max_hp, "it fights on as a beast")
	dragon.queue_free()
