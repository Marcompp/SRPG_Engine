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
