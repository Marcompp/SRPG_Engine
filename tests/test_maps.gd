extends "res://tests/test_base.gd"
## Breakable tiles and doors, the camera and maps bigger than the screen.


# --- Breakable tiles and doors (Ruined Fort) ----------------------------------


func test_break_wall_through_menu() -> void:
	await start_level("ruined_fort")
	var wall := Vector2i(6, 2)
	var fighter := unit_named("Fighter")
	check_eq(b.map.tile_hp.get(wall), 20, "a cracked wall starts at 20 HP")
	check_eq(b.map.cost_for("x", "flying"), BattleMap.IMPASSABLE, "fliers can't cross walls, cracked or not")
	fighter.set_cell(Vector2i(2, 7))
	await open_menu_in_place(fighter)
	check(not b.ui.menu_options.has("Break"), "nothing breakable in reach, no Break")
	await press(KEY_X)
	await press(KEY_X)
	fighter.set_cell(Vector2i(7, 2))
	await open_menu_in_place(fighter)
	await pick("Break")
	check_eq(b.ui.menu_options.size(), 2, "both axes reach the wall")
	await press(KEY_Z)  # Cheap Axe
	check_eq(b.input.targeting.mode, "break", "then pick the tile")
	check_eq(b.cursor.cell, wall, "the cursor jumps to it")
	check(b.ui._spell_label.text.contains("Cracked Wall  HP 20 -> 5"), "forecast: STR 7 + Mt 8 = 15 damage")
	await press(KEY_Z)
	check_eq(b.map.tile_hp.get(wall), 5, "the wall takes the damage")
	b.cursor.cell = wall
	b.input.refresh_info()
	check_eq([b.ui._terrain_name.text, b.ui._terrain_bonus.text], ["Cracked Wall", "HP 5/20"], "hovering shows its remaining HP instead of terrain bonuses")
	check_eq(b.map.terrain_key(wall), "x", "and still stands")
	check(fighter.has_acted, "breaking ends the unit's turn")
	check_eq(fighter.items[0].uses, 44, "and uses the weapon")
	await b.actions.do_break(fighter, wall)
	check_eq(b.map.terrain_key(wall), "_", "broken: it becomes floor")
	check(not b.map.tile_hp.has(wall), "and has no HP left to track")
	check(b.can_stand_on(fighter, wall), "units can walk through")


func test_break_fence_and_trunk_bridge() -> void:
	await start_level("ruined_fort")
	var archer := unit_named("Archer")
	# A cracked fence becomes plain; bows break it from range.
	var fence := Vector2i(8, 5)
	archer.set_cell(Vector2i(6, 5))
	check(b.actions.breakable_in_reach(archer).has(fence), "the bow reaches the fence at range 2")
	await b.actions.do_break(archer, fence)
	check_eq(b.map.terrain_key(fence), ".", "10 HP: one shot (STR 5 + Mt 6) breaks it into a plain")
	# A trunk falls into the river next to it, away from the attacker if possible.
	var trunk := Vector2i(11, 2)
	archer.set_cell(Vector2i(9, 2))
	b.map.tile_hp[trunk] = 1
	await b.actions.do_break(archer, trunk)
	check_eq(b.map.terrain_key(trunk), ".", "the trunk leaves a plain")
	check_eq(b.map.terrain_key(Vector2i(10, 2)), "B", "and bridges the river")
	check_eq(b.map.terrain_key(Vector2i(9, 2)), ".", "the bridge stops at dry land")
	check_eq(BattleMap.cost_for("B", "mermaid"), 1.0, "water units pass under the bridge")
	# With water on both sides, it falls away from whoever broke it.
	var trunk2 := Vector2i(11, 5)
	for x in [12, 13, 14]:
		b.map.set_terrain(Vector2i(x, 5), "~")
	archer.set_cell(Vector2i(9, 5))
	b.map.tile_hp[trunk2] = 1
	await b.actions.do_break(archer, trunk2)
	check_eq(b.map.terrain_key(Vector2i(10, 5)), "~", "not toward the archer")
	for x in [12, 13, 14]:
		check_eq(b.map.terrain_key(Vector2i(x, 5)), "B", "away from it, up to 3 tiles (%d)" % x)


func test_doors_open_or_break() -> void:
	await start_level("ruined_fort")
	var door := Vector2i(3, 4)
	var scout := unit_named("Scout")
	var knight := unit_named("Knight")
	check(b.map.is_door(door), "a locked door")
	# Anyone without a key can only break it.
	knight.set_cell(Vector2i(3, 5))
	await open_menu_in_place(knight)
	check(not b.ui.menu_options.has("Open Door"), "no key, no Open Door")
	check(b.ui.menu_options.has("Break"), "but it can be broken")
	await press(KEY_X)
	await press(KEY_X)
	# A rogue opens it freely.
	knight.set_cell(Vector2i(4, 7))
	scout.set_cell(Vector2i(3, 5))
	await open_menu_in_place(scout)
	await pick("Open Door")
	check(b.ui._spell_label.text.contains("Open Door"), "forecast")
	await press(KEY_Z)
	check_eq(b.map.terrain_key(door), "_", "the door opens onto floor")
	check(scout.has_acted, "opening ends the turn")
	check(not b.map.tile_hp.has(door), "an open door has nothing left to break")
	# A Small Key works too, and is used up.
	b.map.set_terrain(door, "+")
	check_eq(b.map.tile_hp.get(door), 20, "a fresh door has full HP")
	scout.set_cell(Vector2i(5, 7))
	knight.set_cell(Vector2i(3, 5))
	knight.items.append(Items.make("Small Key"))
	await open_menu_in_place(knight)
	await pick("Open Door")
	await press(KEY_Z)
	check_eq(b.map.terrain_key(door), "_", "opened with a key")
	check(not knight.items.any(func(it): return it.name == "Small Key"), "the key is used up")
	# Getaway: Canto after opening a door.
	b.map.set_terrain(door, "+")
	knight.set_cell(Vector2i(4, 7))
	scout.set_cell(Vector2i(3, 5))
	scout.has_acted = false
	scout.personal_skills.assign(["Getaway"])
	await open_menu_in_place(scout)
	await pick("Open Door")
	await press(KEY_Z)
	check(b.input.canto_move, "Getaway: it can move after opening a door")
	await press(KEY_X)


# --- Scenery: Untargetable, Unselectable, Statue (Battle.targets / shown_units) ----

func test_statue_counts_as_breakable_terrain() -> void:
	await start_level("ruined_fort")
	var fighter := unit_named("Fighter")
	var lord := unit_named("Lord")
	isolate([fighter, lord])
	await process_frame
	lord.set_cell(Vector2i(1, 7))
	fighter.set_cell(Vector2i(3, 7))
	var statue := _spawn_enemy(Vector2i(2, 7), 20)
	statue.unit_name = "Sir Plinth"
	statue.temporary_skills.append("Statue")
	Statuses.inflict(statue, "Petrify")
	# Not a unit to anyone: no targets, no inspecting, no rout to win against it.
	check(not b.targets().has(statue), "nothing can target it")
	check(b.actions.enemies_in_range(fighter, fighter.weapon).is_empty(), "no Attack on it")
	check(b.shown_unit_at(statue.cell) == null, "the cursor doesn't see a unit there")
	check(not b.shown_units().has(statue), "nor the unit list")
	check(b.foes_left(Unit.Team.PLAYER).is_empty(), "the rout has nobody left to defeat")
	check(not b.threats_to(Unit.Team.PLAYER).has(statue), "nor the danger zone")
	statue.team = Unit.Team.PLAYER
	check(not b.map.get_reachable(fighter, b.units()).through.has(statue.cell),
		"nobody walks through it, not even its own side")
	statue.team = Unit.Team.ENEMY
	# Hovered, it shows as a tile: its name and HP.
	b.cursor.cell = statue.cell
	b.input.refresh_info()
	check_eq([b.ui._terrain_name.text, b.ui._terrain_bonus.text], ["Sir Plinth", "HP 20/20"],
		"hovering shows its name and HP, as a breakable tile's")
	# Broken as a tile: Break, by tile rules.
	check(b.actions.breakable_in_reach(fighter).has(statue.cell), "Break reaches it")
	var exp_before := fighter.exp_points
	await b.actions.do_break(fighter, statue.cell)
	check_eq(statue.hp, 5, "STR 7 + Mt 8: 15 damage, its DEF ignored")
	await b.actions.do_break(fighter, statue.cell)
	check(not is_instance_valid(statue) or not b.units().has(statue), "broken, it dies")
	check_eq(fighter.exp_points, exp_before, "no EXP for breaking it")


func test_untargetable_and_unselectable_apart() -> void:
	await start_level("ruined_fort")
	var fighter := unit_named("Fighter")
	isolate([fighter])
	await process_frame
	fighter.set_cell(Vector2i(3, 7))
	var ghost := _spawn_enemy(Vector2i(2, 7))
	ghost.temporary_skills.append("Untargetable")
	check(not b.foes_of(fighter).has(ghost), "Untargetable: no attacking it")
	check(b.shown_unit_at(ghost.cell) == ghost, "but it can be inspected")
	check(not b.map.breakable_cells().has(ghost.cell), "and it isn't terrain")
	ghost.temporary_skills.assign(["Unselectable"])
	check(b.foes_of(fighter).has(ghost), "Unselectable: it can be attacked")
	check(b.shown_unit_at(ghost.cell) == null, "but not selected or inspected")


func test_enemies_break_statues_as_terrain() -> void:
	await start_level("ruined_fort")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, brig])
	await process_frame
	brig.items.assign([Items.make("Cheap Axe")])
	brig.equip(0)
	brig.strength = 3
	lord.set_cell(Vector2i(14, 9))
	brig.set_cell(Vector2i(8, 1))
	# A statue nearer than the cracked wall at (6, 2): a wall breaker goes for it.
	var statue := _spawn_enemy(Vector2i(9, 1), 20)
	statue.team = Unit.Team.NEUTRAL
	statue.temporary_skills.append("Statue")
	Statuses.inflict(statue, "Petrify")
	brig.ai = AIProfiles.resolve({"breach": true})
	await EnemyAI.take_turn(brig, b)
	check_eq(statue.hp, 9, "breach: it breaks the statue as it would a wall (3 + 8)")
	check_eq(b.map.tile_hp.get(Vector2i(6, 2)), 20, "and leaves the wall")


func test_statue_garden_map() -> void:
	await start_level("statue_garden")
	var king := unit_named("Old King", Unit.Team.NEUTRAL)
	var maiden := unit_named("Weeping Maiden", Unit.Team.NEUTRAL)
	var gardener := unit_named("Gardener", Unit.Team.NEUTRAL)
	var shadow := unit_named("Shadow", Unit.Team.ENEMY)
	var fighter := unit_named("Fighter")
	var lord := unit_named("Lord")
	check(king.statuses.has("Petrify") and maiden.statuses.has("Petrify"), "the statues start petrified (roster statuses)")
	check(king.looks_spent() and not king.has_acted, "Petrify draws them grey before their side ever acts")
	check(not gardener.looks_spent(), "the Gardener isn't greyed")
	check(b.map.breakable_cells().has(king.cell) and b.map.breakable_cells().has(maiden.cell),
		"both statues are breakable terrain")
	check(not b.targets().has(gardener), "the Gardener can't be targeted")
	check(b.shown_unit_at(gardener.cell) == gardener, "but can be inspected")
	check(b.shown_unit_at(shadow.cell) == null and b.foes_of(lord).has(shadow), "the Shadow can be fought, not inspected")
	lord.set_cell(Vector2i(3, 2))
	check(b.events.talk_targets(lord).has(gardener), "the Lord can Talk to the Gardener")
	# A Hammer cracks Stoneborn statues faster (their heavy armor tag).
	fighter.set_cell(Vector2i(5, 3))
	var axe := Combat.weapon_tile_damage(fighter, fighter.items[0], b.map.tile_tags(king.cell))
	var hammer := Combat.weapon_tile_damage(fighter, fighter.items[1], b.map.tile_tags(king.cell))
	check(hammer > axe, "the Hammer does more to a statue than the axe (%d vs %d)" % [hammer, axe])
	await run_enemy_phases()


func test_spells_break_tiles() -> void:
	await start_level("ruined_fort")
	var lord := unit_named("Lord")
	var fighter := unit_named("Fighter")
	isolate([lord, fighter])
	await process_frame
	var fence := Vector2i(8, 5)
	var door := Vector2i(3, 4)
	var trunk := Vector2i(11, 5)
	lord.spells.assign(["Ember", "Firestorm", "Sleep", "Earth Spike", "Equinox"])
	lord.intelligence = 5
	lord.max_mp = 30
	lord.mp = 30
	var int_ := lord.combat_int()
	var ember := Spells.get_spell("Ember")
	# Which spells hit tiles: damaging ones; not status-only or terraforming ones.
	check(Spells.hits_tiles("Ember") and Spells.hits_tiles("Firestorm") and Spells.hits_tiles("Equinox"), "damaging spells hit tiles")
	check(not Spells.hits_tiles("Sleep") and not Spells.hits_tiles("Earth Spike") and not Spells.hits_tiles("Heal"),
		"status-only, terraforming and healing spells don't")
	# Damage: INT + power, tags as a unit's (wooden: weak to fire, resists water).
	check_eq(b.map.tile_tags(fence), ["wooden"], "a fence is wooden")
	check_eq(b.map.tile_tags(Vector2i(6, 2)), [], "a cracked wall has no tags")
	check_eq(Combat.spell_tile_damage(lord, ember, [], 20), int_ + 5, "Ember on a wall: INT + power")
	check_eq(Combat.spell_tile_damage(lord, ember, ["wooden"], 10), int_ + 10, "fire on wood: double power")
	check_eq(Combat.spell_tile_damage(lord, {"power": 4, "element": "water"}, ["wooden"], 10), floori((int_ + 4) / 2.0),
		"water on wood: halved")
	check_eq(Combat.spell_tile_damage(lord, Spells.get_spell("Equinox"), [], 20), 10, "Equinox halves a tile")
	check_eq(Combat.spell_tile_damage(lord, Spells.get_spell("Equinox"), [], 1), 1, "rounded up, so it can finish one")
	# Weapons go by tags too: an axe on a wooden door.
	check_eq(b.actions.tile_damage(fighter, door), fighter.combat_str() + Weapons.mt(fighter.weapon) * 2, "axes are double on doors")
	check_eq(b.actions.tile_damage(fighter, Vector2i(6, 2)), fighter.combat_str() + Weapons.mt(fighter.weapon), "but not on walls")
	# Through the Magic menu: a lone fence in reach still offers Magic.
	lord.set_cell(Vector2i(8, 7))
	check(Spells.tile_targets(lord, "Ember", b.map).has(fence), "Ember reaches the fence")
	check(not Spells.tile_targets(lord, "Sleep", b.map).has(fence), "Sleep doesn't target tiles")
	await open_menu_in_place(lord)
	await pick("Magic")
	check(not b.ui.menu_options.has("Sleep  6MP"), "Sleep has nothing to cast at")
	await pick("Ember  3MP")
	check_eq(b.input.targeting.target_tile(), fence, "the fence is the target")
	check_eq(b.cursor.cell, fence, "the cursor jumps to it")
	check(b.ui._spell_label.text.contains("Cracked Fence  HP 10 -> 0"), "forecast shows the tile's HP")
	await press(KEY_Z)
	check_eq(b.map.terrain_key(fence), ".", "the fence burns down")
	check_eq(lord.mp, 27, "Ember's MP is spent")
	check(lord.has_acted, "casting at a tile ends the turn")
	# Area spells: a blast with only a tile in it can be cast, and damages it.
	lord.has_acted = false
	lord.set_cell(Vector2i(9, 5))
	check(Spells.can_cast_at(lord, "Firestorm", trunk, b.units(), b.map), "Firestorm can be cast at a lone trunk")
	await b.actions.cast_area(lord, trunk, "Firestorm")
	check_eq(b.map.tile_hp.get(trunk), 15 - (int_ + 6), "the trunk takes INT + power x2")


func test_enemies_break_with_spells() -> void:
	await start_level("ruined_fort")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, brig])
	await process_frame
	var wall := Vector2i(6, 2)
	var door := Vector2i(3, 4)
	brig.items.assign([Items.make("Cheap Axe")])
	brig.equip(0)
	brig.spells.assign(["Ember", "Sleep"])
	brig.intelligence = 2
	brig.max_mp = 20
	brig.mp = 20
	check_eq(EnemyAI._best_tile_tool(brig, b.map, wall).spell, "", "a weak caster breaks walls with its axe")
	check_eq(EnemyAI._best_tile_tool(brig, b.map, door).spell, "", "and doors (fire and axes are both double on wood)")
	brig.intelligence = 12
	var best := EnemyAI._best_tile_tool(brig, b.map, wall)
	check_eq(best.spell, "Ember", "a strong one casts instead")
	check_eq(best.damage, brig.combat_int() + 5, "for INT + power")
	brig.mp = 0
	check_eq(EnemyAI._best_tile_tool(brig, b.map, wall).spell, "", "no MP, no spell")
	brig.mp = 20
	brig.ai = AIProfiles.resolve({"breach": true})
	lord.set_cell(Vector2i(14, 9))
	brig.set_cell(Vector2i(8, 1))
	await EnemyAI.take_turn(brig, b)
	check_eq(b.map.tile_hp.get(wall), 20 - best.damage, "breach: it casts Ember at the wall")
	check_eq(brig.mp, 17, "spending MP")


func test_tile_hp_survives_suspend() -> void:
	await start_level("ruined_fort")
	b.map.damage_tile(Vector2i(6, 2), 7, Vector2i(7, 2))
	b.map.damage_tile(Vector2i(8, 5), 10, Vector2i(7, 5))
	SaveGame.write_suspend(b)
	Levels.selected = "ruined_fort"
	Levels.resume = true
	b.queue_free()
	await process_frame
	await _fresh_battle()
	Levels.selected = "river_crossing"
	check_eq(b.map.tile_hp.get(Vector2i(6, 2)), 13, "damaged wall keeps its HP")
	check_eq(b.map.terrain_key(Vector2i(8, 5)), ".", "broken fence stays broken")
	check_eq(b.map.tile_hp.get(Vector2i(3, 4)), 20, "untouched door at full HP")
	SaveGame.delete_suspend()


func test_ruined_fort_phases_run_without_errors() -> void:
	await start_level("ruined_fort")
	await run_enemy_phases()


func test_mastery_grounds() -> void:
	await start_level("mastery_grounds")
	# Lv 20 units start knowing their masteries.
	for pair in [["Lord", "Flow"], ["Gladiator", "Crowd Pleaser"], ["Berserker", "Rampage"],
			["Vanguard", "Master at Arms"], ["Performer", "Encore"], ["Wizard", "Double Cast"],
			["Flagbearer", "Hold the Line"], ["Occultist", "Blood Magic"], ["Plunderer", "Loot"]]:
		check(Skills.has(unit_named(pair[0]), pair[1]), "%s knows %s" % pair)
	await run_enemy_phases()
	check_eq(b.map.object_at(Vector2i(15, 9)).state, "looted", "the Corsair loots the village by its side")


func test_proving_field() -> void:
	await start_level("proving_field")
	# Lv 10 tier 1s know their Lv 10 skill, Lv 20 tier 2s their mastery.
	for pair in [["Lord", "Parry"], ["Commando", "Quick Draw"], ["Spellsword", "Flourish"],
			["Battlemage", "Runeblow"], ["Stalwart", "Arcane Aegis"], ["Witch", "Hexcraft"],
			["Merchant", "Golden Arm"], ["Skirmisher", "Sally"], ["Fencer", "Riposte"], ["Bruiser", "Ram"],
			["Warder", "Max MP +5"], ["Shaman", "Attunement"], ["Phantom", "Getaway"], ["Phantom", "Vault"],
			["Berserker", "Rampage"], ["Hoplite", "Phalanx"], ["Warlock", "Bloodwell"]]:
		check(Skills.has(unit_named(pair[0]), pair[1]), "%s knows %s" % pair)
	check_eq(b.gold, 8000, "the army's gold, for Golden Arm")
	await run_enemy_phases()


func test_enemies_break_and_open_obstacles() -> void:
	await start_level("ruined_fort")
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, brig])
	await process_frame
	brig.ai = AIProfiles.resolve({})  # a charger
	brig.items.assign([Items.make("Cheap Axe")])
	brig.equip(0)
	# STR 3: the axe takes two hits for the wall (3 + 8) and the wooden door (3 + 8 x2) alike.
	brig.strength = 3
	lord.set_cell(Vector2i(2, 2))  # walled in
	# The cracked wall is the short way in: it walks up and hits it.
	brig.set_cell(Vector2i(7, 2))
	await EnemyAI.take_turn(brig, b)
	check_eq(b.map.tile_hp.get(Vector2i(6, 2)), 9, "a charger breaks the wall in its way")
	# Units that don't break things leave it alone.
	b.map.set_terrain(Vector2i(6, 2), "x")
	brig.has_acted = false
	brig.ai = AIProfiles.resolve({"breaks": false})
	await EnemyAI.take_turn(brig, b)
	check_eq(b.map.tile_hp.get(Vector2i(6, 2)), 20, "breaks: false leaves the wall alone")
	# With a Small Key, a door is quicker: it walks up and opens it.
	brig.has_acted = false
	brig.ai = AIProfiles.resolve({})
	brig.items.append(Items.make("Small Key"))
	lord.set_cell(Vector2i(3, 2))
	brig.set_cell(Vector2i(3, 7))
	await EnemyAI.take_turn(brig, b)
	check_eq(brig.cell, Vector2i(3, 5), "it walks to the door")
	check_eq(b.map.terrain_key(Vector2i(3, 4)), "_", "and opens it")
	check(not brig.items.any(func(it): return it.name == "Small Key"), "using up its key")
	check_eq(b.map.tile_hp.get(Vector2i(6, 2)), 20, "the wall is left alone")
	# A wall breaker goes for the wall even when the way to its foe is open.
	b.map.set_terrain(Vector2i(3, 4), "+")
	brig.has_acted = false
	brig.ai = AIProfiles.resolve({"breach": true})
	lord.set_cell(Vector2i(14, 9))
	brig.set_cell(Vector2i(8, 1))  # the cracked wall is the nearest breakable tile
	await EnemyAI.take_turn(brig, b)
	check_eq(b.map.tile_hp.get(Vector2i(6, 2)), 9, "breach: it walks up to the cracked wall and hits it")
	check_eq(b.map.tile_hp.get(Vector2i(3, 4)), 20, "but never a door")
	# A thief opens doors as it would chests.
	b.map.set_terrain(Vector2i(6, 2), "x")
	b.map.object_at(Vector2i(1, 3)).state = "looted"
	brig.has_acted = false
	brig.ai = AIProfiles.resolve({"preset": "thief"})
	brig.items.append(Items.make("Small Key"))
	brig.set_cell(Vector2i(3, 7))
	await EnemyAI.take_turn(brig, b)
	check_eq(b.map.terrain_key(Vector2i(3, 4)), "_", "a thief opens a door with no chest behind it")


func test_hidden_gender() -> void:
	var data := {"class": "Brute", "items": ["Cheap Axe"], "hp": 20, "str": 5, "dex": 1, "agi": 4,
		"lck": 0, "def": 3, "mov": 5}
	# Generics get a random gender.
	var seen := {}
	for i in 40:
		var u := Unit.create("Brigand", Unit.Team.ENEMY, Vector2i.ZERO, data)
		check(Unit.GENDERS.has(u.gender), "a valid gender (%s)" % u.gender)
		seen[u.gender] = true
		u.free()
	check_eq(seen.keys().size(), 2, "both genders show up among human generics")
	check(not seen.has("none"), "humans always have one")
	# Other races roll from their ratio.
	data["race"] = "Stoneborn"
	data["class"] = "Axeman"
	data["items"] = ["Cheap Axe"]
	var stone := Unit.create("Statue", Unit.Team.ENEMY, Vector2i.ZERO, data)
	check_eq(stone.gender, "none", "the Stoneborn have no gender")
	check(Names.random("Stoneborn", "none") != "", "and still get a name")
	stone.free()
	var females := 0
	for i in 400:
		if Races.roll_gender("Harpy") == "female":
			females += 1
	check(females > 230 and females < 330, "Harpies are about 70%% female (%d/400)" % females)
	data.erase("race")
	data["class"] = "Brute"
	# A roster "gender" fixes it.
	data["gender"] = "female"
	for i in 10:
		var u := Unit.create("Rider", Unit.Team.PLAYER, Vector2i.ZERO, data)
		check_eq(u.gender, "female", "roster gender is kept")
		u.free()
	# It's saved with the unit, so suspends and the campaign army keep it.
	var lord := unit_named("Lord")
	lord.gender = "female"
	var copy := SaveGame.unit_from_dict(SaveGame.unit_to_dict(lord))
	check_eq(copy.gender, "female", "gender survives saving")
	copy.free()


# --- Bigger maps (BattleCamera) -----------------------------------------------


func test_camera_on_small_and_big_maps() -> void:
	# One-screen maps never scroll.
	b.cursor.cell = Vector2i(14, 9)
	await process_frame
	check_eq(b.camera.origin, Vector2i.ZERO, "a 15x10 map doesn't scroll")
	check_eq(b.camera.screen_point(Vector2i.ZERO), Vector2(80, 20), "it sits in the middle of the 640x360 screen")
	await start_level("great_valley")
	check_eq(b.camera.view, Vector2i(20, 11), "the view is 20x11 whole tiles")
	check_eq(b.camera.origin, Vector2i(0, 9), "starts on the Lord (bottom-left)")
	check_eq(b.camera.target().y, 20 * 32 - 360.0, "the map's bottom edge on the screen's")
	check(b.camera.is_settled(), "without scrolling there")
	# Moving the cursor right scrolls once it's within 2 tiles of the edge.
	var start_x: int = b.cursor.cell.x
	for i in 18 - start_x:
		await press(KEY_RIGHT)
	check_eq(b.cursor.cell.x, 18, "cursor moved")
	check_eq(b.camera.origin.x, 1, "the view scrolled to keep 2 tiles of margin")
	check_eq(b.camera.screen_cell(b.cursor.cell).x, 17, "cursor 2 tiles from the right edge")
	for i in 20:
		await press(KEY_RIGHT)
	check_eq(b.cursor.cell.x, 29, "cursor at the map's right edge")
	check_eq(b.camera.origin.x, 10, "the view stops at the map edge")
	# Panels go to the side of the screen away from the cursor, not the map.
	b.cursor.cell = Vector2i(17, 15)
	await process_frame
	check(b.ui._away_right(b.cursor.cell), "cursor on the left of the screen: panels on the right")
	await b.camera.settle()
	check_eq(b.camera.position, b.camera.target(), "scrolling finishes")
	# A long jump (a new phase starting on the Lord) pans over several frames, fast
	# at first and slowing as it arrives; a one-tile scroll keeps up with the cursor.
	b.camera.follow(Vector2i(0, 0))
	var from: Vector2 = b.camera.position
	var far: float = from.distance_to(b.camera.target())
	b.camera._process(1.0 / 60.0)
	var first: float = from.distance_to(b.camera.position)
	check(first > 0.0 and first < far / 10.0, "a long jump pans, it doesn't teleport (%.0f of %.0f px)" % [first, far])
	while b.camera.position.distance_to(b.camera.target()) > 40.0:
		b.camera._process(1.0 / 60.0)
	var before: Vector2 = b.camera.position
	b.camera._process(1.0 / 60.0)
	check(before.distance_to(b.camera.position) < first, "and slows down as it arrives")
	check(BattleCamera.MIN_SPEED / 60.0 >= 6.0, "one tile scrolls in a few frames")
	await b.camera.settle()
	# A moving unit is followed instead of the cursor.
	var lord := unit_named("Lord")
	b.cursor.cell = lord.cell
	await process_frame
	lord.moving = true
	lord.position = Vector2(Vector2i(10, 4) * BattleMap.TILE)
	check_eq(b.camera_focus(), Vector2i(10, 4), "the camera follows a moving unit")
	lord.moving = false
	lord.set_cell(lord.cell)


func test_camera_zoom() -> void:
	await start_level("great_valley")
	var cam: BattleCamera = b.camera
	var z1: float = cam.zoom.x
	var view1: Vector2i = cam.view
	# E zooms in a level, keeping the cursor on screen.
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	cam._unhandled_input(e)
	await process_frame
	check_eq(Settings.value("zoom"), 1.5, "E steps the Zoom option up")
	check(cam.zoom.x > z1, "and the camera zooms in")
	check(cam.view.x < view1.x and cam.view.y < view1.y, "showing fewer tiles")
	var at := cam.screen_cell(b.cursor.cell)
	check(at.x >= 0 and at.x < cam.view.x and at.y >= 0 and at.y < cam.view.y, "the cursor stays on screen")
	check(cam.is_settled(), "zooming jumps there instead of scrolling")
	# Panels still go away from the cursor: screen_point is in game pixels.
	var p := cam.screen_point(b.cursor.cell)
	check(p.x >= 0 and p.x < cam.get_viewport_rect().size.x, "screen_point is on the screen")
	# Q twice zooms out past 100%: the whole 30x20 map fits (or nearly) on screen.
	cam.step_zoom(-1)
	cam.step_zoom(-1)
	await process_frame
	check_eq(Settings.value("zoom"), 0.5, "Q steps it down")
	check(cam.view.x >= view1.x, "showing more tiles")
	cam.step_zoom(-1)
	check_eq(Settings.value("zoom"), 0.5, "no level below the smallest")
	# A trigger pull sends many axis events but steps only once, until released.
	e.pressed = false
	cam._unhandled_input(e)
	var pull := func(v: float) -> void:
		var m := InputEventJoypadMotion.new()
		m.axis = JOY_AXIS_TRIGGER_RIGHT
		m.axis_value = v
		cam._unhandled_input(m)
	pull.call(0.6)
	var stepped: float = Settings.value("zoom")
	check(stepped > 0.5, "a trigger pull zooms in")
	pull.call(0.9)
	pull.call(1.0)
	check_eq(Settings.value("zoom"), stepped, "once, however long it's held")
	pull.call(0.0)
	pull.call(1.0)
	check(Settings.value("zoom") > stepped, "and again after a release")
	reset_settings()


func test_great_valley_phases_run_without_errors() -> void:
	await start_level("great_valley")
	await run_enemy_phases()


# --- Wild Trials --------------------------------------------------------------


func test_wild_trials_shows_what_it_says() -> void:
	await start_level("wild_trials")
	var ring := Vector2i(6, 8)
	var chest := Vector2i(8, 6)
	var wolf := unit_named("Fenrick")
	check_eq(b.map.terrain_key(ring), "E", "the ring is Hedge")
	check(not b.map.get_reachable(wolf, b.units()).cells.has(ring), "a human can't push through it")
	wolf.transform()
	check(b.map.get_reachable(wolf, b.units()).cells.has(ring), "a wolf can")
	wolf.revert_form()
	check(b.map.get_reachable(unit_named("Skree"), b.units()).cells.has(chest), "a flier reaches the chest")
	for pair in [["Sizzik", "Fang"], ["Grum", "Tusk"], ["Mara", "Horn"], ["Kesh", "Fang"], ["Odo", "Tusk"], ["Rhea", "Fang"]]:
		var names: Array = unit_named(pair[0]).weapons().map(func(w): return w.name)
		check(names.has(pair[1]), "%s has its %s" % pair)
	check_eq(unit_named("Bruin").weapon.name, "Fang", "a Beast fights with its natural weapon")
	check_eq(unit_named("Skree").weapon.name, "Talon", "a Gryphon too")
	for u: Unit in b.units():
		if Classes.get_data(u.unit_class).get("skills", []).has("Feral"):
			check(not u.weapon.is_empty(), "%s, a Beast, has something to fight with" % u.unit_name)
	check_eq(unit_named("Clover").weapon, {}, "a Steed has nothing to fight with")
	check_eq(MapSprites.sprite_of(unit_named("Skree")), "Gryphon", "creatures draw as their species")
	check(unit_named("Sister Ines").guest, "a guest")
	check_eq(unit_named("Tamsin").unit_class, "Beastmaster", "a Beastmaster on her bear")
	var vargas := unit_named("Vargas", Unit.Team.ENEMY)
	check_eq([vargas.unit_class, vargas.own_class(), vargas.weapon.name], ["Beast", "Swordmaster", "Fang"], "the boss starts in form")
	check(Skills.has(unit_named("Old Bear", Unit.Team.ENEMY), "Dormant"), "the sleeper reads as Dormant")
	check(b.units().any(func(u: Unit) -> bool: return u.generic and u.display_name() == "Warg"), "generic creatures go by their species")


func test_wild_trials_plays() -> void:
	await start_level("wild_trials")
	var lupa := unit_named("Lupa", Unit.Team.ENEMY)
	await run_enemy_phases()
	check(not is_instance_valid(lupa) or lupa.hp <= 0 or lupa.transformed_from != "", "the enemy Werewolf transforms as it closes in")
