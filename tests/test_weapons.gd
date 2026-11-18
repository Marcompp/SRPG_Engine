extends "res://tests/test_base.gd"
## Weapon traits earned through kills (WeaponTraits).


func test_trait_data() -> void:
	check_eq(WeaponTraits.validate(), [] as Array[String], "every trait is a skill")
	check_eq(Skills.validate(), [] as Array[String], "skill data problems")


func test_kill_history() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	brig.tags.assign(["heavy"])
	lord.hp = 3
	var sword: Dictionary = lord.weapon
	WeaponTraits.record_kill(sword, lord, brig, {"crit": true, "counter": true}, true)
	var h: Dictionary = sword.history
	for key in ["tag:heavy", "vs:axe", "crit", "counter", "low_hp", "alone"]:
		check_eq(h.get(key, 0), 1, "history notes " + key)
	check(not h.has("initiated") and not h.has("ranged") and not h.has("afflicted"), "and nothing that didn't happen")
	check_eq(sword.kills, 1, "counts the kill")


func test_history_weights_the_roll() -> void:
	var history := {"tag:heavy": 49}
	var counts := {}
	for i in 300:
		var t := WeaponTraits.roll(history)
		counts[t] = counts.get(t, 0) + 1
	check(counts.get("Armorbane", 0) > 150, "a weapon that killed armor mostly rolls Armorbane (%s)" % [counts])
	check(counts.size() > 1, "but not always")


func test_trait_at_fifty_kills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.dexterity = 60
	brig.agility = 0
	brig.luck = 0
	brig.hp = 1
	lord.weapon["kills"] = WeaponTraits.KILLS_FOR_TRAIT - 1
	lord.weapon["history"] = {"tag:heavy": 49}
	check(Glossary.item(lord.weapon).contains("a trait at 50"), "the description counts toward it")
	await b.actions.do_combat(lord, brig)
	var earned: String = lord.weapon.get("trait", "")
	check(earned != "", "the 50th kill earns a trait")
	check(lord.weapon.skills.has(earned) and Skills.of(lord).has(earned), "a skill while equipped")
	check(lord.biography.any(func(e): return Text.render(e).begins_with("Their Cheap Sword earned ")), "in the biography")
	var copy := SaveGame.unit_from_dict(SaveGame.unit_to_dict(lord))
	check_eq(copy.weapon.get("trait", ""), earned, "kept with the weapon")
	copy.free()
	var foe := _spawn_enemy(Vector2i(5, 7), 1)
	foe.agility = 0
	await b.actions.do_combat(lord, foe)
	check_eq(lord.weapon.skills.size(), 1, "only once")


func test_mys_adds_to_int() -> void:
	var stats := {"hp": 30, "str": 2, "int": 6, "dex": 5, "agi": 5, "lck": 0, "def": 2, "mov": 5}
	var mage := Unit.create("Mage", Unit.Team.PLAYER, Vector2i(2, 2), stats.merged({"class": "Mage",
		"items": ["Quarterstaff"], "spells": ["Ember", "Heal"]}))
	var foe := Unit.create("Foe", Unit.Team.ENEMY, Vector2i(3, 2), stats.merged({"class": "Footman",
		"items": ["Cheap Spear"]}))
	isolate([])
	for u in [mage, foe]:
		b.units_root.add_child(u)
	var int_before := mage.combat_int()
	var fire := Spells.get_spell("Ember")
	var dmg_before := Combat.spell_damage(mage, foe, fire, b.map)
	foe.hp = 1
	var heal_before := Spells.heal_amount(mage, Spells.get_spell("Heal"), foe)
	mage.weapon["mys"] = 3
	check_eq(mage.combat_int(), int_before + 3, "an equipped weapon's Mys adds to INT")
	check_eq(Combat.spell_damage(mage, foe, fire, b.map), dmg_before + 3, "so to spell damage")
	check_eq(Spells.heal_amount(mage, Spells.get_spell("Heal"), foe), heal_before + 3, "and to healing")
	check(Glossary.item(mage.weapon).contains("Mys 3"), "its help says so")
	mage.weapon.uses = 0
	check_eq(mage.combat_int(), int_before + 1, "a broken weapon's Mys is halved")
	var staff := mage.weapon
	staff.uses = 40
	mage.items.clear()
	mage.items.append(Items.make("Potion"))
	mage.items.append(staff)
	check_eq(mage.combat_int(), int_before + 3, "a carried weapon the unit can wield is equipped (first weapon)")
	mage.items.erase(staff)
	check_eq(mage.combat_int(), int_before, "unarmed: no Mys")


func _fang(u: Unit) -> Dictionary:
	u.personal_skills.assign(["Fang"])
	return Weapons.natural("Fang")


func test_natural_weapon_sits_next_to_items() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var slots := lord.items.size()
	var fang := _fang(lord)
	check_eq(lord.weapon.name, "Cheap Sword", "what it carries stays the default")
	check(lord.weapons().has(fang), "offered next to it")
	check_eq(lord.items.size(), slots, "without taking a slot")
	lord.wield(fang)
	check_eq(lord.weapon.name, "Fang", "chosen")
	check_eq(lord.equipped_index(), -1, "no item is marked equipped")
	check_eq(lord.equipped_row(), slots, "its row is")
	check(not lord.use_weapon() and not lord.weapon.has("uses"), "no uses to lose")
	lord.equip(0)
	check_eq(lord.weapon.name, "Cheap Sword", "equipping an item goes back to it")
	lord.wield(fang)
	lord.personal_skills.clear()
	check_eq(lord.weapon.name, "Cheap Sword", "losing the skill loses the weapon")


func test_natural_weapon_fights() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.wield(_fang(lord))
	var f := Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.triangle, 0, "outside the triangle")
	check_eq(Combat.base_attack(lord), lord.combat_str() + 4, "STR + Mt")
	check_eq(Combat.base_crit(lord), 15 + int(lord.combat_dex() * 0.5), "with its own Crit")
	Statuses.inflict(lord, "Silence")
	check(Combat.can_counter(brig, lord, b.map), "Silence doesn't stop it")
	lord.items.clear()
	lord.natural_held = ""
	check_eq(lord.weapon.name, "Fang", "with nothing else it's what the unit fights with")
	var bow := Unit.create("Archer", Unit.Team.PLAYER, Vector2i(5, 7), {"class": "Archer", "items": ["Cheap Bow"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "mov": 5})
	b.units_root.add_child(bow)
	brig.set_cell(Vector2i(5, 8))
	var fang := _fang(bow)
	check(not Combat.can_counter(brig, bow, b.map), "a held bow still can't counter adjacent foes")
	bow.wield(fang)
	check(Combat.can_counter(brig, bow, b.map), "the natural weapon can, once equipped")
	brig.set_cell(Vector2i(5, 9))
	check(not Combat.can_counter(brig, bow, b.map), "but it can't strike back at range")
	bow.queue_free()


func test_master_at_arms_takes_up_natural_weapon() -> void:
	var pair := await _duel()
	var brig: Unit = pair[1]
	var spearman := Unit.create("Spearman", Unit.Team.PLAYER, Vector2i(6, 7), {"class": "Vanguard",
		"items": ["Cheap Spear"], "hp": 30, "str": 8, "dex": 6, "agi": 4, "lck": 2, "def": 8, "mov": 4})
	b.units_root.add_child(spearman)
	brig.set_cell(Vector2i(6, 8))
	spearman.learned.assign(["Master at Arms"])
	spearman.personal_skills.assign(["Fang"])
	check_eq(Combat.triangle_weapon(spearman, brig, b.map).get("name", ""), "Fang", "neutral beats losing to an axe")
	var f := Combat.forecast(brig, spearman, b.map)
	check_eq(f.def.get("weapon", ""), "Fang", "the forecast shows the switch")
	check_eq(spearman.weapon.name, "Cheap Spear", "but forecasting doesn't switch it")
	spearman.queue_free()


func test_natural_weapon_earns_no_trait() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.dexterity = 60
	brig.agility = 0
	brig.luck = 0
	brig.hp = 1
	lord.wield(_fang(lord))
	await b.actions.do_combat(lord, brig)
	check(not Weapons.natural("Fang").has("kills"), "nothing recorded on it")


func test_who_has_natural_weapons() -> void:
	check_eq(Skills.validate(), [] as Array[String], "skill data problems")
	for pair in [["Lizal", "Fang"], ["Troll", "Tusk"], ["Minotaur", "Horn"]]:
		check(Races.get_data(pair[0]).skills.has(pair[1]), "%s: %s" % pair)
	for pair in [["Drake", "Fang"], ["Warg", "Fang"], ["Bear", "Fang"], ["Elephant", "Tusk"], ["Gryphon", "Talon"], ["Hippogryph", "Talon"]]:
		check(Mounts.species_data(pair[0]).skills.has(pair[1]), "%s: %s" % pair)
	check(Glossary.item(Weapons.natural("Claw")).contains("never breaks"), "the description says so")
	check(not ClassDatabase.weapon_types().has("natural"), "classes can't be given the type")
	check(ClassIcon.for_item(Weapons.natural("Claw")).size() == 7, "it has an icon")


func test_natural_weapon_in_the_items_menu() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.items.assign([Items.make("Cheap Sword")])
	lord.personal_skills.assign(["Fang"])
	await open_menu_in_place(lord)
	await pick("Items")
	check_eq(b.ui.menu_options, ["Cheap Sword  46  (E)", "Fang"] as Array[String], "listed after the items")
	await pick("Fang")
	check_eq(b.ui.menu_options, ["Equip"] as Array[String], "it can be equipped, not discarded")
	await pick("Equip")
	check_eq(lord.weapon.name, "Fang", "equipped")
	check_eq(b.input.menus.context, "items", "back in the items menu")
	check_eq(b.ui.menu_options, ["Cheap Sword  46", "Fang  (E)"] as Array[String], "the mark moved to it")
	check_eq(b.ui.menu_index, 1, "on the weapon just equipped")
	check(not lord.has_acted, "equipping doesn't end the turn")


func test_natural_weapon_only_unit_attacks() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	brig.set_cell(lord.cell + Vector2i.RIGHT)
	lord.items.clear()
	lord.personal_skills.assign(["Fang"])
	lord.dexterity = 60
	var hp := brig.hp
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	check(b.ui.menu_options.has("Attack"), "it can attack with nothing in its inventory")
	check(not b.ui.menu_options.has("Items"), "and has nothing to switch between")
	await b.actions.do_combat(lord, brig)
	check(brig.hp < hp, "and the blow lands")
	check_eq(lord.weapon.name, "Fang", "still there afterwards")


func test_ai_weighs_natural_weapons() -> void:
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var knight := unit_named("Knight")
	isolate([brig, knight])
	brig.items.clear()
	brig.personal_skills.assign(["Horn"])
	brig.set_cell(Vector2i(5, 2))
	knight.set_cell(Vector2i(6, 2))
	var plan: Dictionary = EnemyAI._best_attack(brig, b, {brig.cell: 0})
	check_eq(plan.get("weapon", {}).get("name", ""), "Horn", "a unit with only a natural weapon attacks with it")
	check_eq(EnemyAI._best_tile_tool(brig, b.map).weapon.get("name", ""), "Horn", "and can break tiles with it")



func _creature(species: String, extra := {}) -> Unit:
	return Unit.create(species, Unit.Team.ENEMY, Vector2i(5, 7), {"class": "Beast", "race": species, "hp": 20, "str": 5,
		"dex": 5, "agi": 5, "lck": 5, "def": 5, "mov": 6}.merged(extra, true))


func test_a_species_as_a_race() -> void:
	check(Races.is_species("Warg") and not Races.is_species("Lizal"), "species are told from races")
	check(not Races.DATA.has("Warg"), "and kept out of the races' table")
	var warg := _creature("Warg")
	check(Skills.has(warg, "Fang") and Skills.has(warg, "Forester"), "its family's skills")
	check_eq(warg.weapon.name, "Fang", "fights with its natural weapon")
	check_eq(warg.weapon_types, [] as Array[String], "wields nothing")
	check_eq(MapSprites.sprite_of(warg), "Beast", "drawn as its family's steed")
	check(warg.colors.has("fur") and warg.colors.skin == "", "colored as a steed")
	if warg.colors.get("eye", "") != "":
		check_eq(MapSprites.look_for(warg).get("steed_eye", ""), warg.colors.eye, "its eye color reaches the sprite")
	var back := SaveGame.unit_from_dict(SaveGame.unit_to_dict(warg))
	check_eq(back.race, "Warg", "saved")
	check_eq(back.colors.get("fur"), warg.colors.get("fur"), "with its colors")
	check(Glossary.race(warg).begins_with("Warg: "), "named in the glossary")
	back.free()
	warg.free()
	var gryphon := _creature("Gryphon")
	check_eq(gryphon.move_type, "flying", "moves as its species")
	check(gryphon.tags.has("flying"), "and counts as it")
	check_eq(MapSprites.sprite_of(gryphon), "Gryphon", "its own cell")
	gryphon.free()
	var wild := _creature("Bear", {"generic": true})
	check_eq(wild.display_name(), "Bear", "a generic one goes by its species")
	check_eq(wild.given_name, "", "and has no name of its own to hide")
	wild.free()
	var horse := _creature("Rouncey", {"class": "Steed"})
	check(horse.weapon.is_empty(), "a Steed with no natural weapon can't attack")
	check_eq(MapSprites.sprite_of(horse), "Horse", "and draws as its family")
	horse.free()
	var person := _creature("Dragon", {"class": "Swordsman"})
	check_eq(MapSprites.sprite_of(person), "Swordsman", "other classes keep their own sprite")
	person.free()
	var transformed := _creature("Dragon")
	check_eq(MapSprites.sprite_of(transformed), "", "a real race as a Beast is a token until it's drawn")
	transformed.free()


func test_feral_adds_to_natural_weapons() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.items.clear()
	lord.personal_skills.assign(["Fang"])
	var base: int = Combat.forecast(lord, brig, b.map).atk.dmg
	lord.personal_skills.assign(["Fang", "Feral"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, base + 3, "+3 with a natural weapon")
	lord.personal_skills.clear()
	give_weapon(lord, "Cheap Sword")
	var with_sword: int = Combat.forecast(lord, brig, b.map).atk.dmg
	lord.personal_skills.assign(["Feral"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, with_sword, "nothing with a carried weapon")


func test_creature_on_the_map() -> void:
	var lord := unit_named("Lord")
	var warg := _creature("Warg")
	clear_board([lord])
	b.units_root.add_child(warg)
	await process_frame
	warg.set_cell(lord.cell + Vector2i.RIGHT)
	var plan: Dictionary = EnemyAI._best_attack(warg, b, {warg.cell: 0})
	check_eq(plan.get("weapon", {}).get("name", ""), "Fang", "the AI attacks with it")
	await b.actions.do_combat(warg, lord)
	check_eq(warg.weapon.name, "Fang", "fights a whole exchange")
	var screen: StatusScreen = b.ui.status_screen
	b.cursor.cell = warg.cell
	await press(KEY_D)
	check(_texts(screen).has("Beast") and _texts(screen).has("Warg"), "the status screen shows class and species")
	await press(KEY_X)
	warg.queue_free()
