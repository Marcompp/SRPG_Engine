extends "res://tests/test_base.gd"
## Campaign: objectives, map objects, reinforcements, the army, the prep screen, Check Map.


# --- Campaign: objectives, map objects, reinforcements, army, prep ------------


func test_all_chapters_are_valid() -> void:
	for id: String in Chapters.DATA:
		var level := Levels.get_level(id)
		var layout: Array = level.layout
		var at := func(c: Vector2i) -> String: return layout[c.y][c.x]
		var inside := func(c: Vector2i) -> bool:
			return c.x >= 0 and c.y >= 0 and c.y < layout.size() and c.x < layout[0].length()
		for row in layout:
			check_eq(row.length(), layout[0].length(), "%s: rows have equal length" % id)
		var taken := {}
		for c in level.deploy:
			check(inside.call(c) and BattleMap.cost_for(at.call(c), "foot") >= 0, "%s: deploy cell %s usable" % [id, c])
			check(not taken.has(c), "%s: deploy cell %s listed once" % [id, c])
			taken[c] = true
		for unit_name in level.get("locked", {}):
			check(taken.has(level.locked[unit_name]), "%s: %s is locked on a deploy cell" % [id, unit_name])
		var all_units: Array = level.get("enemies", []) + level.get("recruits", []) + level.get("guests", []) 			+ level.get("allies", []) + level.get("event_units", {}).values()
		for wave in level.get("reinforcements", []):
			all_units += wave.units
		for group: Array in level.get("groups", {}).values():
			all_units += group
		for data in all_units:
			check(Classes.DATA.has(data.get("class", "")), "%s: %s has a known class" % [id, data.get("name", "?")])
			var cls := Classes.get_data(data["class"])
			for item_name in data.get("items", []):
				if Weapons.DATA.has(item_name):
					check(cls.weapons.has(Weapons.DATA[item_name].type), "%s: %s can wield %s" % [id, data.get("name", "?"), item_name])
				else:
					check(Items.CONSUMABLES.has(item_name), "%s: %s carries a known item %s" % [id, data.get("name", "?"), item_name])
		for data in level.get("enemies", []) + level.get("guests", []) + level.get("allies", []):
			var move_type := Races.move_type(data.get("race", "Human"), data["class"])  # races can change movement
			check(inside.call(data.cell) and BattleMap.cost_for(at.call(data.cell), move_type) >= 0,
				"%s: %s can stand on its start tile" % [id, data.name])
			check(not taken.has(data.cell), "%s: %s shares a tile" % [id, data.name])
			taken[data.cell] = true
		for o in level.get("objects", []):
			check(inside.call(o.cell), "%s: object at %s on the map" % [id, o.cell])
			if o.has("item"):
				check(Items.CONSUMABLES.has(o.item) or Weapons.DATA.has(o.item), "%s: reward %s exists" % [id, o.item])
			for item_name: String in o.get("stock", []):
				check(Items.CONSUMABLES.has(item_name) or Weapons.DATA.has(item_name), "%s: shop item %s exists" % [id, item_name])
			# A village can give its reward through its visit event instead.
			var visit := EventScript.load_file(BattleEvents.EVENTS_DIR + id + ".txt").any(
				func(e): return e.trigger == "visit" and e.args[0].has(o.cell))
			check(o.type == "shop" or o.type == "ranch" or o.has("item") or o.has("gold") or visit, "%s: object at %s gives something" % [id, o.cell])
		var obj := Objectives.of(level)
		for c in Objectives.marked_cells(obj):
			check(inside.call(c) and BattleMap.cost_for(at.call(c), "foot") >= 0, "%s: objective tile %s reachable" % [id, c])
		if obj.type == "boss":
			check(level.get("enemies", []).any(func(e): return e.name == obj.boss), "%s: the boss is on the map" % id)


func test_seize_objective() -> void:
	await start_chapter(1)
	var lord := unit_named("Lord")
	remove_unit(unit_named("Commander", Unit.Team.ENEMY))
	lord.set_cell(Vector2i(7, 0))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	check(b.ui.menu_options.has("Seize"), "the Lord on the throne can Seize")
	await pick("Seize")
	check_eq(b.battle_result, "victory", "seizing wins")
	check(lord.biography.any(func(e): return Text.render(e).begins_with("Seized")), "logged in the Lord's biography")


func test_boss_objective() -> void:
	await start_chapter(2)
	check(not b.phases.check_game_over(), "boss alive: battle goes on")
	remove_unit(unit_named("Bandit King", Unit.Team.ENEMY))
	check(b.phases.check_game_over(), "boss down: it's over...")
	check_eq(b.battle_result, "victory", "...and won, though other enemies remain")


func test_defend_objective() -> void:
	await start_chapter(3)
	b.turn = 6
	check(not b.phases.check_game_over(true), "turn 6 of 7: not yet")
	b.turn = 7
	check(b.phases.check_game_over(true), "after enemy phase 7: over")
	check_eq(b.battle_result, "victory", "held out: victory")
	await start_chapter(3)
	var soldier: Unit = b.units_of(Unit.Team.ENEMY)[0]
	soldier.set_cell(Vector2i(6, 3))
	b.phases.check_game_over()
	check_eq(b.battle_result, "defeat", "an enemy on the town hall: defeat")


func test_escape_objective() -> void:
	await start_chapter(4)
	var lord := unit_named("Lord")
	var other: Unit = b.units_of(Unit.Team.PLAYER).filter(func(u): return not u.is_lord)[0]
	other.set_cell(Vector2i(6, 9))
	b.cursor.cell = other.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Escape")
	check(other.escaped and not b.units().has(other), "a unit escapes off the map")
	check(b.all_units().has(other), "but stays in the army")
	check_eq(b.battle_result, "", "only the Lord escaping wins")
	lord.set_cell(Vector2i(7, 9))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Escape")
	check_eq(b.battle_result, "victory", "the Lord escaping wins")


func test_villages_visit_and_loot() -> void:
	await start_chapter(0)
	var lord := unit_named("Lord")
	var items_before := lord.items.size()
	lord.set_cell(Vector2i(5, 0))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Visit")
	check_eq(b.map.object_at(Vector2i(5, 0)).state, "visited", "village visited")
	check_eq(lord.items.size(), items_before + 1, "its reward is added")
	check_eq(lord.items[-1].name, "Potion", "the village's item")
	# Campaign enemies are generics with random names: find the thief by class.
	var thief: Unit = b.units_of(Unit.Team.ENEMY).filter(func(u): return u.unit_class == "Rogue")[0]
	thief.set_cell(Vector2i(11, 2))  # one step from the other village
	await EnemyAI.take_turn(thief, b)
	check_eq(b.map.object_at(Vector2i(11, 3)).state, "looted", "the thief burns the other village")


func test_chests() -> void:
	await start_chapter(1)
	var scout := unit_named("Scout")
	var lord := unit_named("Lord")
	scout.set_cell(Vector2i(3, 2))
	b.cursor.cell = scout.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Open")
	check_eq(scout.items[-1].name, "Masterwork Sword", "a rogue opens chests without a key")
	check_eq(b.map.object_at(Vector2i(3, 2)).state, "opened", "chest opened")
	# Anyone else needs a Small Key, which is used up.
	lord.set_cell(Vector2i(11, 2))
	check(not b.actions.can_open_chest(lord), "no key, no Open")
	lord.items.append(Items.make("Small Key"))
	check(b.actions.can_open_chest(lord), "with a key: Open")
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Open")
	check(not lord.items.any(func(it): return it.name == "Small Key"), "the key is used up")
	check(lord.items.any(func(it): return it.name == "Hammer"), "and the chest's item received")


func test_reinforcements() -> void:
	await start_chapter(3)
	var before: int = b.units_of(Unit.Team.ENEMY).size()
	b.turn = 2
	b.phases.phase_side = Unit.Team.ENEMY
	await b.events.on_turn(2, "enemy")
	var arrived: Array = b.units_of(Unit.Team.ENEMY).filter(func(u): return u.has_acted)
	check_eq(b.units_of(Unit.Team.ENEMY).size(), before + 2, "turn 2: two reinforcements arrive")
	check_eq(arrived.size(), 2, "and wait until the next phase to act")
	check(b.events.fired.has("reinforcements_2"), "as the turn's reinforcement event")


func test_lent_resting_and_joining() -> void:
	# Chapter 2 lends the Cleric to the enemy (the data is changed for the test).
	Levels.patches[Chapters.ORDER[1]] = {"lent": {"Cleric": {"team": "enemy", "cell": Vector2i(1, 4), "spared": true}}}
	for falls in [false, true]:
		await start_chapter(1)
		check_eq(Campaign.away("Cleric"), "lent", "a lent unit is away")
		check(not Campaign.default_deployment().has("Cleric"), "and isn't deployed")
		var cleric := unit_named("Cleric", Unit.Team.ENEMY)
		check(cleric != null and cleric.cell == Vector2i(1, 4) and b.lent.has(cleric), "it fights for the enemy")
		if cleric == null:
			break
		if falls:
			cleric.hp = 0
			await b.actions._remove_dead_and_award([cleric] as Array[Unit], [])
		else:
			cleric.exp_points = 77
		b.events.event_units = {"Ted": {"team": "player", "class": "Brute", "items": ["Cheap Axe"], "hp": 20, "str": 5,
			"dex": 4, "agi": 3, "lck": 0, "def": 2, "mov": 5, "cell": Vector2i(2, 4)}}
		await b.events.run([["spawn", "Ted", null, {}], ["rest", "Fighter", 2], ["rest", "Archer", -1]])
		Campaign.finish_chapter(b)
		var back := Campaign.army_unit("Cleric")
		check(not back.is_empty() and Campaign.fallen.is_empty(), "falls %s: back in the army" % falls)
		if not falls:
			check_eq(back.get("exp_points"), 77, "with what it gained on the other side")
		check(not Campaign.army_unit("Ted").is_empty(), "a player unit spawned mid-chapter joins")
		check_eq(Campaign.away("Fighter"), "resting", "@rest keeps a unit out of the next chapter")
		check(not Campaign.default_deployment().has("Fighter"), "and out of the deployment")
	Levels.patches = {}
	# Each chapter counts down; -1 lasts until @unrest.
	b.events.rest_changes = {}
	b.campaign_deaths = []
	Campaign.finish_chapter(b)
	check_eq(Campaign.resting.get("Fighter", {}).get("chapters"), 1, "one chapter sat out, one to go")
	Campaign.finish_chapter(b)
	check(not Campaign.resting.has("Fighter") and Campaign.resting.has("Archer"), "two: back; until @unrest: still away")
	b.events.rest_changes = {"Archer": 0}
	Campaign.finish_chapter(b)
	check(not Campaign.resting.has("Archer"), "@unrest")


func test_chapter_intro() -> void:
	# Chapter 1 gets an intro (the data is changed for the test).
	var intro := {"trigger": "intro", "args": [], "script": [["flag", "met"]], "repeat": false, "if": [], "unless": []}
	Levels.patches[Chapters.ORDER[0]] = {"events": [intro]}
	await start_chapter(0)
	check(Campaign.intro_pending(), "an intro not seen yet plays before the prep screen")
	b.events.flags = {"met": true}
	b.events.campaign_flags = {"knows": 1}
	b.events.rest_changes = {"Fighter": 1}
	b.gold = 777
	Campaign.finish_intro(b)
	check(not Campaign.intro_pending(), "once per chapter: a retry skips it")
	check(Campaign.flags.has("knows") and Campaign.gold == 777, "its campaign flags and gold are kept")
	check_eq(Campaign.away("Fighter"), "resting", "its @rest counts this chapter")
	Campaign.load_save()
	check(not Campaign.intro_pending() and Campaign.intro_flags.has("met"), "saved with the campaign")
	b.events.load_for(Levels.selected)
	check(b.events.flags.has("met"), "the chapter's battle starts with the intro's flags")
	Levels.patches = {}


func test_chapter_without_prep() -> void:
	Campaign.start_new()
	check(not Campaign.skips_prep(), "chapters have a prep screen by default")
	Levels.patches[Chapters.ORDER[0]] = {"prep": false}
	check(Campaign.skips_prep(), "\"prep\": false skips it")
	Campaign.deploy_without_prep()
	check(Campaign.active and Levels.selected == Chapters.ORDER[0], "straight to the chapter's battle")
	check_eq(Campaign.deployed, Campaign.default_deployment(), "with the default deployment")
	Levels.patches = {}
	Campaign.active = false
	Levels.selected = "river_crossing"


func test_campaign_army_carries_over() -> void:
	await start_chapter(0)
	check_eq(Campaign.army.size(), 5, "starting army")
	var lord := unit_named("Lord")
	var fighter := unit_named("Fighter")
	lord.exp_points = 60
	lord.items.append(Items.make("Small Key"))
	fighter.hp = 0
	var involved: Array[Unit] = [fighter]
	await b.actions._remove_dead_and_award(involved, [])
	b.battle_result = "victory"
	Campaign.finish_chapter(b)
	check_eq(Campaign.chapter, 1, "on to chapter 2")
	check(Campaign.army_unit("Fighter").is_empty(), "the fallen Fighter left the army (permadeath)")
	check_eq(Campaign.fallen.size(), 1, "kept among the fallen")
	check(Text.render(Campaign.fallen[0].unit.biography[-1]).begins_with("Fell in Chapter 1"), "with the event in its biography")
	check_eq(Campaign.army_unit("Lord").exp_points, 60, "EXP carried over")
	check(Campaign.army_unit("Lord").items.any(func(it): return it.name == "Small Key"), "items carried over")
	check(not Campaign.army_unit("Scout").is_empty(), "chapter 2's recruit joined")
	check(Text.render(Campaign.army_unit("Scout").biography[-1]).begins_with("Joined the army in Chapter 2"), "and logged it")
	# Saved: a reload gets the same campaign back.
	var army_before := var_to_str(Campaign.army)
	Campaign.army = []
	check(Campaign.load_save(), "campaign saved")
	check_eq(var_to_str(Campaign.army), army_before, "and loads back unchanged")


func test_death_rules() -> void:
	check_eq(Campaign.rule("death"), "permadeath", "permadeath unless a campaign says otherwise")
	for death_rule in ["retreat", "wounded"]:
		Campaign.overrides = {"death": death_rule}
		await start_chapter(0)
		var fighter := unit_named("Fighter")
		fighter.exp_points = 40
		fighter.hp = 0
		var involved: Array[Unit] = [fighter]
		await b.actions._remove_dead_and_award(involved, [])
		check(not b.units().has(fighter), "%s: the fallen unit leaves the map" % death_rule)
		Campaign.finish_chapter(b)
		var back := Campaign.army_unit("Fighter")
		check(not back.is_empty() and Campaign.fallen.is_empty(), "%s: but not the army" % death_rule)
		check_eq(back.get("exp_points", 0), 40, "%s: with what it gained before its fall" % death_rule)
		var reloaded := SaveGame.unit_from_dict(back)
		check(reloaded.hp > 0 and reloaded.hp == reloaded.max_hp, "%s: healed for the next chapter" % death_rule)
		reloaded.free()
		check(Text.render(back.biography[-1]).begins_with("Retreated" if death_rule == "retreat" else "Badly wounded"),
			"%s: and the biography says so" % death_rule)
		check_eq(Campaign.resting.has("Fighter"), death_rule == "wounded", "%s: wounded units sit out the next chapter" % death_rule)
		check_eq(Campaign.default_deployment().has("Fighter"), death_rule == "retreat", "%s: and aren't deployed" % death_rule)
	Campaign.resting = {"Fighter": {"chapters": 1, "wounded": true}}
	Campaign.save()
	Campaign.resting = {}
	Campaign.load_save()
	check_eq(Campaign.resting, {"Fighter": {"chapters": 1, "wounded": true}}, "who's resting is saved")
	Campaign.overrides = {}


func test_death_records_and_moments() -> void:
	await start_chapter(0)
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	var lord := unit_named("Lord")
	var bandit: Unit = b.units_of(Unit.Team.ENEMY).filter(func(u): return u.unit_class == "Brute")[0]
	clear_board([fighter, archer, lord, bandit])
	fighter.set_cell(Vector2i(4, 4))
	archer.set_cell(Vector2i(4, 5))
	bandit.set_cell(Vector2i(5, 4))
	lord.set_cell(Vector2i(6, 4))
	var lethal := {"hit": true, "dmg": 999, "crit": false}
	var dealt: Array[Unit] = []
	b.actions._apply_strike(bandit, fighter, lethal, dealt)
	var involved: Array[Unit] = [bandit, fighter]
	await b.actions._remove_dead_and_award(involved, [])
	var death: Dictionary = b.campaign_deaths[-1]
	check_eq(death.killer, {"name": bandit.given_name, "class": "Brute", "team": "enemy", "title": "Bandit"},
		"the death records its killer, and a generic's title")
	check_eq(death.cell, Vector2i(4, 4), "and where it fell")
	check(Text.render(archer.biography[-1]).begins_with("Saw Fighter fall"), "an ally next to it saw it fall")
	check(lord.biography.all(func(e): return not Text.render(e).begins_with("Saw")), "one further away didn't")
	b.actions._apply_strike(lord, bandit, lethal, dealt)
	check(lord.biography.any(func(e): return Text.render(e).begins_with("Avenged Fighter")), "killing the killer avenges it")
	involved = [lord, bandit]
	await b.actions._remove_dead_and_award(involved, [])
	await process_frame
	Campaign.finish_chapter(b)
	check_eq(Campaign.fallen[0].killer.class, "Brute", "the fallen record keeps the killer")
	check_eq(Campaign.fallen[0].cell, Vector2i(4, 4), "and the cell")
	check_eq(Campaign.fallen[0].how, "Fell", "and how")


func test_drowned_passengers_count_as_deaths() -> void:
	await start_chapter(0)
	var fighter := unit_named("Fighter")
	fighter.hp = 0
	b.actions._record_death(fighter, "Drowned")
	check_eq(b.campaign_deaths[-1].how, "Drowned", "a death recorded with how it happened")
	check_eq(b.campaign_deaths[-1].unit.unit_name, "Fighter", "and the unit as it fell")
	fighter.queue_free()
	await process_frame
	Campaign.finish_chapter(b)
	check(Campaign.army_unit("Fighter").is_empty(), "a drowned unit leaves the army (it used to stay)")
	check(Text.render(Campaign.fallen[0].unit.biography[-1]).begins_with("Drowned"), "drowned, in the biography")


func test_promotion() -> void:
	Campaign.start_new()
	var lord: Dictionary = Campaign.army_unit("Lord")
	check(not Campaign.can_promote(lord), "Lv 1 can't promote")
	lord.level = 15
	check(Campaign.can_promote(lord), "Lv 15 can")
	var str_before: int = lord.strength
	var gains := Campaign.promote("Lord", "Swordmaster")
	var promoted := Campaign.army_unit("Lord")
	check_eq(promoted.unit_class, "Swordmaster", "new class")
	check_eq(promoted.level, 15, "level kept")
	check_eq(promoted.strength, str_before + Classes.promotion_bonus("Swordmaster").str, "class bonus applied")
	check_eq(gains.str, Classes.promotion_bonus("Swordmaster").str, "gains reported")
	check(Text.render(promoted.biography[-1]).begins_with("Promoted to Swordmaster"), "logged")


## promotion_branches and unavailable_classes: the first N of the ordered list that
## the campaign doesn't leave out; placing a unit in a left-out class still works.
func test_promotion_branches() -> void:
	Campaign.start_new()
	var lord: Dictionary = Campaign.army_unit("Lord")
	lord.level = Campaign.rule("promotion_levels").tier1
	var full := Classes.promotions("Swordsman")
	check_eq(Campaign.promotion_options(lord), full.slice(0, 2), "two branches by default")
	Campaign.overrides = {"promotion_branches": 1}
	check_eq(Campaign.promotion_options(lord), [full[0]], "fewer when the campaign says so, from the front")
	Campaign.overrides = {"promotion_branches": 1, "unavailable_classes": [full[0]]}
	check_eq(Campaign.promotion_options(lord), [full[1]], "an unavailable class is skipped, the next one fills in")
	check_eq(Classes.promotions("Swordsman"), full, "the full list is unchanged")
	check_eq(Classes.offered_promotions("Charger").size(), Classes.promotions("Charger").size(),
		"mounted trees offer every class whatever the count")
	Campaign.promote("Lord", full[0])
	check_eq(Campaign.army_unit("Lord").unit_class, full[0], "an unavailable class can still be given directly")
	Campaign.overrides = {}


func test_trainee_promotion() -> void:
	Campaign.start_new()
	var lord: Dictionary = Campaign.army_unit("Lord")
	lord.merge({"unit_class": "Gent", "base_class": "Gent", "branches": {}, "level": 4}, true)
	check(not Campaign.can_promote(lord), "a trainee can't promote at Lv 4")
	lord.level = Campaign.rule("promotion_levels").trainee
	check_eq(Campaign.promotion_options(lord), ["Swordsman", "Corsair"], "into tier 1 at Lv 5")
	Campaign.promote("Lord", "Swordsman")
	lord = Campaign.army_unit("Lord")
	check_eq([lord.unit_class, lord.base_class, lord.branches], ["Swordsman", "Swordsman", {}], "a tier 1 unit now")
	check(not Campaign.can_promote(lord), "which promotes again at Lv 15")
	# Staying a trainee until Lv 15 opens its own tier 2 classes too, with both bonuses.
	lord.merge({"unit_class": "Gent", "base_class": "Gent", "branches": {}, "level": Campaign.rule("promotion_levels").tier1}, true)
	check_eq(Campaign.promotion_options(lord), ["Swordsman", "Corsair", "Swashbuckler", "Phantom"], "or skip to tier 2 at Lv 15")
	var str_before: int = lord.strength
	var gains := Campaign.promote("Lord", "Swashbuckler")
	lord = Campaign.army_unit("Lord")
	check_eq([lord.unit_class, lord.base_class, lord.branches], ["Swashbuckler", "Swordsman", {"foot": "Swashbuckler"}],
		"skipped, from the tier 1 class of its own that leads there")
	var expected: int = Classes.promotion_bonus("Swashbuckler").get("str", 0) + Classes.promotion_bonus("Swordsman").get("str", 0)
	check_eq([lord.strength - str_before, gains.str], [expected, expected], "both bonuses")
	lord.merge({"unit_class": "Gent", "base_class": "Gent", "branches": {}}, true)
	Campaign.promote("Lord", "Phantom")
	check_eq(Campaign.army_unit("Lord").base_class, "Rogue", "no class of its own leads there: the first that does")


func test_prep_screen() -> void:
	Campaign.start_new()
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	check_eq(prep.picked.size(), 5, "default deployment: everyone (5 of 6 slots)")
	prep._enter("pick")
	prep._toggle_pick("Lord")
	check(prep.picked.has("Lord"), "the Lord can't be benched")
	prep._toggle_pick("Archer")
	check(not prep.picked.has("Archer"), "others can")
	Campaign.resting = {"Archer": {"chapters": 1, "wounded": true}}
	prep._toggle_pick("Archer")
	check(not prep.picked.has("Archer") and prep.message.contains("recovering"), "a wounded unit can't deploy")
	Campaign.resting = {}
	# Closing Pick Units puts the picked units first, for good.
	check(prep._army_names().find("Archer") < prep._army_names().size() - 1, "the Archer isn't last yet")
	prep._back()
	check_eq(prep._army_names()[-1], "Archer", "the benched Archer goes to the bottom")
	check_eq(prep.mode, "menu", "back at the menu")
	var order: Array = prep._army_names()
	Campaign.army = []
	Campaign.load_save()
	check_eq(Campaign.army.map(func(d): return d.unit_name), order, "the order is saved")
	# Items: Lord's Potion to the convoy and back.
	prep.current_unit = "Lord"
	prep.mode = "items"
	prep.column = 0
	prep.index = 1
	prep._move_item()
	check_eq(Campaign.convoy.size(), 1, "item stored in the convoy")
	prep.column = 1
	prep.index = 0
	prep._move_item()
	check(Campaign.convoy.is_empty() and Campaign.army_unit("Lord").items.size() == 2, "and taken back")
	prep.queue_free()


func test_prep_trade() -> void:
	Campaign.start_new()
	Campaign.save()
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	var lord: Dictionary = Campaign.army_unit("Lord")
	var archer: Dictionary = Campaign.army_unit("Archer")
	var lord_items: Array = lord.items.map(func(it): return it.name)
	var archer_items: Array = archer.items.map(func(it): return it.name)
	# Items: pick a unit, then Trade from its commands.
	prep.index = prep.MENU.find("Items")
	_prep_press(prep, KEY_Z)
	check_eq(prep.mode, "items_unit", "Items: pick a unit")
	prep.index = prep._army_names().find("Lord")
	_prep_press(prep, KEY_Z)
	check_eq(prep.mode, "items_cmd", "then a command")
	prep.index = prep.ITEM_COMMANDS.find("Trade")
	_prep_press(prep, KEY_Z)
	check(not prep._trade_partners().has("Lord"), "Trade: a partner, not the same unit")
	prep.index = prep._trade_partners().find("Archer")
	_prep_press(prep, KEY_Z)
	check_eq(prep.mode, "trade", "then trade")
	# Swap the Lord's first item with the Archer's first.
	_prep_press(prep, KEY_Z)
	check_eq(prep.held, Vector2i(0, 0), "Z picks the item up")
	check_eq(prep.column, 1, "and jumps to the other unit")
	check_eq(prep.index, archer_items.size(), "on its first empty slot")
	prep.index = 0
	_prep_press(prep, KEY_Z)
	check_eq(lord.items[0].name, archer_items[0], "swapped: the Lord has the Archer's")
	check_eq(archer.items[0].name, lord_items[0], "and the Archer the Lord's")
	# Hand the Archer's first item over: the empty slot after the Lord's items.
	prep.index = 0
	_prep_press(prep, KEY_Z)
	check_eq(prep.column, 0, "on the Lord's side")
	prep.index = lord.items.size()
	_prep_press(prep, KEY_Z)
	check_eq(lord.items.size(), lord_items.size() + 1, "handed over to the Lord")
	check_eq(archer.items.size(), archer_items.size() - 1, "from the Archer")
	# Reorder the Lord's own items: pick the first, come back across, drop it on the second.
	var order: Array = lord.items.map(func(it): return it.name)
	prep.column = 0
	prep.index = 0
	_prep_press(prep, KEY_Z)
	_prep_press(prep, KEY_LEFT)
	check_eq(prep.column, 0, "Left comes back to the Lord's side while holding")
	prep.index = 1
	_prep_press(prep, KEY_Z)
	check_eq(lord.items.map(func(it): return it.name), [order[1], order[0]] + order.slice(2), "swapped within the Lord's items")
	check_eq(archer.items.size(), archer_items.size() - 1, "the Archer's untouched")
	# Dropping an item on itself puts it back.
	_prep_press(prep, KEY_Z)
	_prep_press(prep, KEY_LEFT)
	prep.index = 1
	_prep_press(prep, KEY_Z)
	check_eq(prep.held, Vector2i(-1, -1), "dropped back where it was")
	check_eq(lord.items.map(func(it): return it.name), [order[1], order[0]] + order.slice(2), "nothing moved")
	# X with an item held puts it back; X again goes back to picking a partner.
	_prep_press(prep, KEY_Z)
	_prep_press(prep, KEY_X)
	check_eq(prep.held, Vector2i(-1, -1), "X drops the held item")
	_prep_press(prep, KEY_X)
	check_eq(prep.mode, "trade_partner", "X: back to the partners")
	_prep_press(prep, KEY_X)
	check_eq(prep.mode, "items_cmd", "X: back to the commands")
	check_eq(prep.ITEM_COMMANDS[prep.index], "Trade", "on Trade")
	prep.queue_free()


func test_prep_item_list() -> void:
	Campaign.start_new()
	var lord: Dictionary = Campaign.army_unit("Lord")
	var archer: Dictionary = Campaign.army_unit("Archer")
	lord.items.resize(mini(lord.items.size(), 2))
	archer.items.append(Items.make("Speed Ring"))
	Campaign.convoy.append(Items.make("Potion"))
	Campaign.save()
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	lord = Campaign.army_unit("Lord")
	archer = Campaign.army_unit("Archer")
	prep.current_unit = "Lord"
	prep._enter("list")
	var rows: Array = prep._list_rows()
	check_eq(rows[0].owner, "Lord", "the unit's own items come first")
	check(rows.any(func(r): return r.owner == "" and r.item.name == "Potion"), "then the convoy's")
	check(rows.any(func(r): return r.owner == "Archer" and r.item.name == "Speed Ring"), "and everyone else's")
	prep.list_tab = prep.LIST_TABS.map(func(t): return t[0]).find("axe")
	check(prep._list_rows().all(func(r): return Items.is_weapon(r.item) and r.item.type == "axe"), "a tab shows one type")
	# Find: by name, across every tab.
	prep.find_text = "speed r"
	rows = prep._list_rows()
	check(rows.size() == 1 and rows[0].item.name == "Speed Ring", "Find matches names")
	prep.index = 0
	prep._take_listed()
	check(lord.items.any(func(it): return it.name == "Speed Ring"), "Z takes it for the unit")
	check(not archer.items.any(func(it): return it.name == "Speed Ring"), "from whoever held it")
	prep.find_text = ""
	prep.list_tab = 0
	var count: int = Campaign.convoy.size()
	prep.index = 0
	prep._take_listed()
	check_eq(Campaign.convoy.size(), count + 1, "Z on its own item puts it in the convoy")
	# Give All empties the unit into the convoy.
	prep._enter("items_cmd")
	prep.index = prep.ITEM_COMMANDS.find("Give All")
	prep._accept()
	check(lord.items.is_empty() and prep.message != "", "Give All, and says so")
	check(Campaign.load_save() and Campaign.army_unit("Lord").items.is_empty(), "saved at once")
	prep.queue_free()


func test_prep_promote_grid_and_minimap() -> void:
	Campaign.start_new()
	Campaign.army_unit("Archer").level = Campaign.rule("promotion_levels").tier1
	Campaign.save()
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	# Promote shows the whole army; only those ready can be picked.
	prep._enter("promote_unit")
	check_eq(prep._row_count(), Campaign.army.size(), "every unit is on the grid")
	prep.index = prep._army_names().find("Lord")
	prep._accept()
	check(prep.mode == "promote_unit" and prep.message.contains("Lv"), "a unit not ready says when it can")
	prep.index = prep._army_names().find("Archer")
	prep._accept()
	check_eq(prep.mode, "promote_class", "a ready one picks its class")
	# Menu entries and item commands that can't be used are greyed out, and say why.
	prep._enter("menu")
	check_eq(prep._unavailable(prep.MENU.find("Promote")), "", "Promote with someone ready")
	Campaign.army_unit("Archer").level = 1
	var why: String = prep._unavailable(prep.MENU.find("Promote"))
	check(why != "", "greyed with nobody ready")
	if Campaign.all_mounts().is_empty():
		check(prep._unavailable(prep.MENU.find("Stable")) != "", "Stable greyed with no mounts")
	prep.index = prep.MENU.find("Promote")
	prep._accept()
	check(prep.mode == "menu" and prep.message == why, "Z on it says why and stays")
	prep.current_unit = "Lord"
	prep._enter("items_cmd")
	Campaign.army_unit("Lord").items.clear()
	check(prep._unavailable(prep.ITEM_COMMANDS.find("Give All")) != "", "Give All greyed with an empty bag")
	check_eq(prep._unavailable(prep.ITEM_COMMANDS.find("Trade")), "", "Trade with others in the army")
	# The menu's map preview knows what it shows.
	var preview := Minimap.new()
	preview.size = Vector2(300, 200)
	preview.level = Campaign.chapter_data()
	var keys: Array = preview.legend().map(func(r): return r[0])
	check(keys.has("lord") and keys.has("deploy") and keys.has("enemy"), "the preview marks the start and the enemies")
	preview.free()
	prep.queue_free()


func _prep_press(prep: Control, code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	prep._unhandled_input(e)


func test_prep_screen_info_and_scrolling() -> void:
	Campaign.start_new()
	for i in 20:
		Campaign.convoy.append(Items.make("Cheap Sword"))
	Campaign.save()  # the prep screen loads the campaign
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	# D on a unit: its status screen; D there: detail mode; X twice: back where it was.
	prep._enter("pick")
	prep.index = 1
	_prep_press(prep, KEY_D)
	check_eq(prep.mode, "status", "D on a unit opens its status screen")
	check_eq(prep.current_unit, prep._army_names()[1], "for the highlighted unit")
	_prep_press(prep, KEY_D)
	check(prep._status.detail, "D on the status screen enters detail mode")
	_prep_press(prep, KEY_X)
	check(not prep._status.detail and prep.mode == "status", "X leaves detail mode first")
	_prep_press(prep, KEY_X)
	check_eq(prep.mode, "pick", "then goes back to the list it came from")
	check_eq(prep.index, 1, "on the same unit")
	# D on an item: its help; any key closes it.
	prep._enter("shop")
	prep.column = 1
	_prep_press(prep, KEY_D)
	check(prep._help.visible and prep._help_label.text.begins_with("Cheap Sword"), "D on an item shows its help")
	_prep_press(prep, KEY_X)
	check(not prep._help.visible and prep.mode == "shop", "a key closes it without leaving the shop")
	# Long lists scroll to keep the highlighted row on screen.
	prep.index = 19
	prep._render()
	var shown: Vector2i = prep.shown_rows[0]
	check(shown.x > 0 and shown.y == 20, "the last convoy row is shown, rows above scrolled away")
	prep.queue_free()


func test_locked_deploy_cell() -> void:
	# The Kidnapping (demo chapter 9) locks Rosalind in her cell.
	Campaign.select("princess")
	Campaign.start_new()
	for i in range(1, 9):
		Campaign.chapter = i
		Campaign.add_recruits()
	Campaign.army.append(Campaign.army.filter(func(d): return not d.is_lord)[0].duplicate(true))
	Campaign.army[-1].unit_name = "Stand-in"
	Campaign.active = true
	Campaign.deployed = Campaign.default_deployment()
	Levels.selected = Chapters.ORDER[8]
	var cells: Array = Campaign.chapter_data().deploy
	var locked: Vector2i = Campaign.chapter_data().locked.Rosalind
	Campaign.placement["Rosalind"] = cells[4]
	Campaign.checking_map = true
	b.queue_free()
	await process_frame
	await _fresh_battle(Battle.State.FORMATION)
	var rosalind := unit_named("Rosalind")
	check_eq(rosalind.cell, locked, "a locked unit starts on its cell, whatever the placement")
	b.cursor.cell = locked
	b.input.formation.accept()
	check(b.input.formation.held == null, "Check Map can't pick it up")
	var other: Unit = b.units_of(Unit.Team.PLAYER).filter(func(u): return u != rosalind)[0]
	var home := other.cell
	b.cursor.cell = home
	b.input.formation.accept()
	b.cursor.cell = locked
	b.input.formation.accept()
	check(other.cell == home and rosalind.cell == locked, "or swap anyone onto its cell")
	b.input.formation.drop_held()
	Campaign.placement.clear()
	b.input.formation.end()
	Campaign.select(Chapters.CAMPAIGNS.keys()[0])
	Levels.selected = "river_crossing"


func test_check_map_formation() -> void:
	Campaign.start_new()
	Campaign.active = true
	Campaign.deployed = Campaign.default_deployment()
	Campaign.checking_map = true
	Levels.selected = Chapters.ORDER[0]
	b.queue_free()
	await process_frame
	await _fresh_battle(Battle.State.FORMATION)
	var cells: Array = Campaign.chapter_data().deploy
	check_eq(b.turn, 0, "Check Map doesn't start the battle")
	check_eq(b.map.deploy_cells.size(), cells.size(), "deploy cells shown")
	var lord: Unit = b.unit_at(cells[0])
	var second: Unit = b.unit_at(cells[1])
	check(lord != null and lord.is_lord, "the Lord starts on the first deploy cell")
	check(b.unit_at(cells[5]) == null, "5 units, 6 cells: the last is free")
	# Z on the Lord, Z on the second unit: they swap.
	b.cursor.cell = cells[0]
	b.input.formation.accept()
	check(b.input.formation.held == lord, "Lord picked up")
	b.cursor.cell = cells[1]
	b.input.formation.accept()
	check(lord.cell == cells[1] and second.cell == cells[0], "swapped")
	check(b.input.formation.held == null, "put down")
	# Onto an empty deploy cell, and not off the deploy cells.
	b.cursor.cell = cells[1]
	b.input.formation.accept()
	b.cursor.cell = cells[5]
	b.input.formation.accept()
	check_eq(lord.cell, cells[5], "moved to a free deploy cell")
	b.cursor.cell = cells[5]
	b.input.formation.accept()
	b.cursor.cell = Vector2i(10, 2)
	b.input.formation.accept()
	check_eq(lord.cell, cells[5], "not off the deploy cells")
	check(b.input.formation.held == lord, "still held")
	b.input.formation.drop_held()
	check_eq(Campaign.placement.get(lord.unit_name), cells[5], "placement saved")
	# Fight!: the battle starts with that layout.
	b.input.formation.end()
	b.begin()
	while b.state != Battle.State.IDLE:
		await process_frame
	check_eq(b.turn, 1, "battle started")
	check(not Campaign.checking_map and b.map.deploy_cells.is_empty(), "Check Map over")
	check_eq(lord.cell, cells[5], "layout kept")
	# A restart (or a retry) deploys the same layout; stale cells are ignored.
	var lord_name: String = lord.unit_name
	var second_name: String = second.unit_name
	Campaign.placement[second_name] = Vector2i(10, 2)
	b.queue_free()
	await process_frame
	await _fresh_battle()
	check_eq(b.unit_at(cells[5]).unit_name, lord_name, "placement used")
	check_eq(b.unit_at(cells[0]).unit_name, second_name, "a unit placed off the deploy cells takes a free one")
	# The prep screen keeps picks made before Check Map.
	Campaign.deployed = ["Lord", "Archer"]
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	check_eq(prep.picked, ["Lord", "Archer"], "picks kept")
	prep.queue_free()
	Campaign.clear_deployment()


func test_campaign_suspend_resume() -> void:
	await start_chapter(0)
	b.map.object_at(Vector2i(5, 0)).state = "visited"
	SaveGame.write_suspend(b)
	Campaign.active = false
	Levels.resume = true
	b.queue_free()
	await process_frame
	await _fresh_battle()
	check(Campaign.active, "resuming a chapter reactivates the campaign")
	check_eq(b.map.object_at(Vector2i(5, 0)).state, "visited", "map objects restored")
	check_eq(Levels.selected, "ch1", "on the right chapter")
	SaveGame.delete_suspend()


func test_chapters_enemy_phases_run() -> void:
	# Three full rounds of enemy phases on every chapter (looting, reinforcements,
	# goto/defend AI...). Runtime errors here fail the run via run_tests.sh.
	for i in Chapters.ORDER.size():
		await start_chapter(i)
		for round in 3:
			if b.state == b.State.GAME_OVER:
				break
			b.phases.end_player_phase()
			while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
				await process_frame
		check(b.state == b.State.IDLE or b.state == b.State.GAME_OVER, "%s: enemy phases settle" % Chapters.ORDER[i])


func test_marked_enemy_freed() -> void:
	# Regression: killing a marked enemy froze the game. Dead units are freed, and
	# refresh_threat() crashed rebuilding the mark list.
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	b.marked.assign([brig, sold])
	b.refresh_threat()
	remove_unit(brig)
	b.refresh_threat()
	check_eq(b.marked.size(), 1, "the freed enemy's mark is dropped")
	check(b.marked[0] == sold, "the other mark stays")
	check_eq(b.map.marked_cells, b.enemy_threat(sold), "overlay shows only the survivor's threat")


func test_quit_asks_first() -> void:
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	await pick("Quit")
	check_eq(b.input.menus.context, "quit", "Quit asks for confirmation")
	check_eq(b.ui.menu_choice(), "Cancel", "Cancel is selected first")
	await press(KEY_Z)
	check_eq(b.state, b.State.IDLE, "Cancel returns to the map")
	check(is_instance_valid(b) and b.is_inside_tree(), "still in the battle")


func test_end_turn_last_and_warning_option() -> void:
	b.cursor.cell = Vector2i(5, 5)
	await press(KEY_Z)
	check_eq(b.ui.menu_options[-1], "End Turn", "End Turn is the last map menu entry")
	await press(KEY_UP)
	check_eq(b.ui.menu_choice(), "End Turn", "so Up from the top reaches it")
	await press(KEY_X)
	Settings.set_value("end_turn_warning", false)
	await press(KEY_Z)
	await pick("End Turn")
	check(b.enemy_phase or b.turn == 2, "warning off: End Turn ends it right away, units still waiting")
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	reset_settings()


func test_prep_screen_repair() -> void:
	await start_chapter(0)
	var lord_data := Campaign.army_unit("Lord")
	lord_data.items[0].uses = 0
	Campaign.convoy.append(Weapons.make("Cheap Axe"))
	Campaign.convoy[-1].uses = 5
	Campaign.save()  # the prep screen loads the campaign from its save
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	lord_data = Campaign.army_unit("Lord")
	# Repair is the Shop's third tab.
	prep._enter("shop")
	_prep_press(prep, KEY_RIGHT)
	_prep_press(prep, KEY_RIGHT)
	check_eq(prep.mode, "repair", "the Shop has Repair")
	check_eq(prep._row_count(), 2, "a broken weapon and a worn one in the convoy")
	prep._repair()
	check_eq(lord_data.items[0].uses, Weapons.max_uses(lord_data.items[0]), "the Lord's weapon repaired")
	prep.index = 0
	prep._repair()
	check_eq(Campaign.convoy[-1].uses, Weapons.max_uses(Campaign.convoy[-1]), "and the convoy's")
	check_eq(prep._row_count(), 0, "nothing left to repair")
	prep.queue_free()


# --- Several campaigns -------------------------------------------------------

func test_campaigns_select_and_save_apart() -> void:
	var first: String = Chapters.CAMPAIGNS.keys()[0]
	Campaign.select(first)
	check_eq(Array(Chapters.ORDER), Array(Chapters.CAMPAIGNS[first].chapters), "select sets the chapter order")
	check_eq(Campaign.save_path(), Campaign.save_prefix + first + ".save", "each campaign has its own save")
	Campaign.start_new()
	check(Campaign.has_save(), "a new campaign saves")
	var file := FileAccess.open(Campaign.save_path(), FileAccess.READ)
	check_eq(file.get_var().get("campaign", ""), first, "and the save says which campaign it is")
	file.close()
	# A save from before there were several campaigns is the Border March's.
	Campaign.delete_save()
	FileAccess.open(Campaign.old_path, FileAccess.WRITE).store_var({"version": SaveGame.VERSION})
	Campaign.migrate_old_save()
	check(not FileAccess.file_exists(Campaign.old_path), "the old save is moved")
	Campaign.select(Campaign.LEGACY_ID)
	check(Campaign.has_save(), "to the Border March's save")
	Campaign.delete_save()


func test_campaign_select() -> void:
	SaveGame.delete_suspend()
	var first: String = Chapters.CAMPAIGNS.keys()[0]
	Campaign.select(first)
	Campaign.delete_save()
	var screen: CampaignSelect = load(MenuScreen.CAMPAIGN_SCENE).instantiate()
	root.add_child(screen)
	await process_frame
	check_eq(screen.choices.map(func(c): return c.campaign_id), Chapters.CAMPAIGNS.keys(), "an entry per campaign")
	check_eq(screen.choices[0].detail, "New", "a campaign without a save is new")
	# Z on one lists what can be done with it: a new one can only start.
	screen.index = 0
	screen._choose(screen.choices[0])
	check_eq(screen.choices.map(func(c): return c.id), ["new", "chapters"], "no save: New Game (and the debug Chapter Select)")
	screen._back()
	check_eq(screen.campaign_id, "", "X goes back to the campaigns")
	check_eq(screen.index, 0, "on the same one")
	# With a save: Continue, and Restart asks first.
	Campaign.select(first)
	Campaign.start_new()
	Campaign.chapter = 1
	Campaign.save()
	screen._build_choices()
	screen.refresh()
	check_eq(screen.choices[0].detail, "Chapter 2/%d" % Chapters.ORDER.size(), "a save shows its chapter")
	screen._choose(screen.choices[0])
	check_eq(screen.choices.map(func(c): return c.id), ["continue", "restart", "chapters"], "with a save: Continue, Restart")
	screen.index = 1
	screen._choose(screen.choices[1])
	check(screen.is_asking(), "Restart asks first")
	screen._answer("Cancel")
	Campaign.load_save()
	check_eq(Campaign.chapter, 1, "Cancel keeps the progress")
	# Chapter Select lists the chapters; over a save, starting one asks first.
	screen._choose(screen.choices[2])
	check_eq(screen.choices.map(func(c): return c.chapter), range(Chapters.ORDER.size()), "Chapter Select: every chapter")
	screen._choose(screen.choices[3])
	check(screen.is_asking(), "starting a chapter over a save asks first")
	screen._answer("Cancel")
	screen._back()
	check_eq(screen.list.selected().get("id", ""), "chapters", "X goes back to the actions, on Chapter Select")
	# A suspended chapter of this campaign can be resumed from here.
	Campaign.active = true
	Levels.selected = Chapters.ORDER[1]
	SaveGame.write_suspend(b)
	Campaign.active = false
	Levels.selected = "river_crossing"
	screen._build_choices()
	check_eq(screen.choices.map(func(c): return c.id), ["resume", "continue", "restart", "chapters"], "Resume comes first")
	screen.queue_free()
	SaveGame.delete_suspend()
	Campaign.delete_save()


func test_start_at_chapter() -> void:
	Campaign.select(Chapters.CAMPAIGNS.keys()[0])
	Campaign.start_at(2)
	check_eq(Campaign.chapter, 2, "the run starts at the chapter")
	var expected := []
	for i in 3:
		for data in Levels.get_level(Chapters.ORDER[i]).get("recruits", []):
			expected.append(data.name)
	check_eq(Campaign.army.map(func(u): return u.unit_name), expected, "with every recruit up to it")
	Campaign.load_save()
	check_eq(Campaign.chapter, 2, "and saves")
	var funds: int = Campaign.gold
	Campaign.start_at(2, 3000)
	Campaign.load_save()
	check_eq(Campaign.gold, funds + 3000, "extra gold, saved")
	Campaign.delete_save()
