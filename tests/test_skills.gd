extends "res://tests/test_base.gd"
## Skills.


# --- Skills -------------------------------------------------------------------


func test_skill_sources_and_stats() -> void:
	var lord := unit_named("Lord")
	var base_str := lord.combat_str()
	var base_lck := lord.combat_lck()
	var base_mov := lord.mov
	check(Skills.has(lord, "Adaptable"), "Humans get their racial skill")
	check(Skills.has(unit_named("Dancer"), "Dance"), "Performers get Dance from their class")
	lord.personal_skills.assign(["Luck +4"])
	lord.learned.assign(["Celerity"])
	lord.items.append(Items.make("Power Ring"))
	lord.items[0]["skills"] = ["Skill +2"]  # the equipped Cheap Sword
	var expected := [["Luck +4", "Personal"], ["Adaptable", "Race"], ["Celerity", "Learned"],
		["Skill +2", "Cheap Sword"], ["Strength +2", "Power Ring"]]
	check_eq(Skills.sources(lord), expected, "every source, in order")
	check_eq(lord.combat_str(), base_str + 2, "held ring: +2 STR")
	check_eq(lord.combat_lck(), base_lck + 4, "personal: +4 LCK")
	check_eq(lord.mov, base_mov + 1, "learned Celerity: +1 MOV")
	check_eq(lord.combat_dex(), lord.dexterity + 2, "equipped weapon: +2 DEX")
	lord.equip(1)  # the Knife: the sword's skill only works while equipped
	check_eq(lord.combat_dex(), lord.dexterity, "unequipped weapon skills stop")
	lord.items.pop_back()
	check_eq(lord.combat_str(), base_str, "dropping the ring removes its skill")
	# Racial traits now come from skills.
	check_eq(Skills.exp_multiplier(lord), 1.1, "Adaptable: +10% EXP")
	lord.set_race("Troll")
	check_eq(Skills.turn_heal(lord), 0.1, "Trolls regenerate")
	check(Skills.is_immune(lord, "Poison"), "and are immune to poison")


func test_skills_remembered_until_a_source_changes() -> void:
	var lord := unit_named("Lord")
	var first := Skills.of(lord)
	check(is_same(Skills.of(lord), first), "worked out once while nothing changes")
	lord.learned.append("Celerity")  # in place: the same array
	check(Skills.has(lord, "Celerity"), "a skill learned in place counts at once")
	lord.items[0]["skills"] = ["Skill +2"]  # the equipped weapon, edited in place
	check(Skills.has(lord, "Skill +2"), "so does a weapon's new skill")
	lord.equip(1)
	check(not Skills.has(lord, "Skill +2"), "and swapping weapons drops it")
	lord.set_race("Troll")
	check(Skills.has(lord, "Regeneration") and not Skills.has(lord, "Adaptable"), "a new race counts")
	check(Skills.natural_weapons(lord).has("Tusk"), "and its natural weapons")
	lord.statuses["Poison"] = 2
	check(Skills.has(lord, "Poison"), "a new status counts")
	lord.statuses.erase("Poison")
	check(not Skills.has(lord, "Poison"), "and its end")


func test_spells_from_levels_and_books() -> void:
	var lord := unit_named("Lord")
	lord.spells.assign(["Ember"])
	lord.spell_table = {2: "Firestorm"}
	lord.exp_points = 0
	await b.actions.gain_exp(lord, 100)
	check(lord.level == 2 and lord.spells.has("Firestorm"), "learns its level-2 spell")
	# Units created above that level already know it.
	var data := {"class": "Mage", "items": [], "spells": ["Ember"], "lv": 6, "hp": 20, "str": 1, "dex": 5,
		"agi": 5, "lck": 5, "def": 2, "learn_spells": {5: "Sleep", 7: "Stone"}}
	var u := Unit.create("Sage", Unit.Team.PLAYER, Vector2i.ZERO, data)
	check_eq(u.spells, ["Ember", "Sleep"] as Array[String], "spells up to its level, not beyond")
	u.free()
	# Item drops: the marked item goes to the player unit that defeats its holder.
	var foe := Unit.create("Holder", Unit.Team.ENEMY, Vector2i.ZERO,
		data.merged({"class": "Mage", "items": ["Potion", "Elixir"], "drops": ["Elixir"]}, true))
	check(foe.items[1].get("drops", false) and not foe.items[0].get("drops", false), "only the marked item drops")
	lord.items.assign([Items.make("Cheap Sword")])
	b.actions._killers[foe.get_instance_id()] = lord
	b.add_child(foe)
	foe.hp = 0
	var dead: Array[Unit] = [foe]
	await b.actions.remove_dead(dead)
	check(lord.items.size() == 2 and lord.items[1].name == "Elixir" and not lord.items[1].has("drops"),
		"the killer gets it, unmarked")
	# Roster "learned": skills it starts with already learned.
	data.merge({"class": "Warlock", "lv": 2, "spells": [], "learn_spells": {}, "learned": ["Blood Magic"]}, true)
	u = Unit.create("Hale", Unit.Team.PLAYER, Vector2i.ZERO, data)
	check_eq(u.learned, ["Blood Magic"] as Array[String], "starts with its roster's learned skill")
	u.free()
	# A spellbook teaches a caster its spell and is used up; a non-caster can't use one.
	var book := Items.make("Earth Spike Book")
	check(Items.can_use(lord, book), "a caster can read it")
	var fighter := unit_named("Fighter")
	check(not Items.can_use(fighter, book), "a non-caster can't")
	lord.items.assign([Items.make("Cheap Sword"), book])
	lord.equip(0)
	await open_menu_in_place(lord)
	await pick("Items")
	await pick(Items.label(book))
	await pick("Use")
	check(lord.spells.has("Earth Spike") and not lord.items.has(book), "learned, and the book is used up")
	check(lord.has_acted, "reading ends the turn")
	check(not Items.can_use(lord, Items.make("Earth Spike Book")), "a spell it knows can't be read again")


func test_scroll_learning_and_cap() -> void:
	var lord := unit_named("Lord")
	lord.learned.assign(["Luck +4", "Skill +2", "Speed +2", "Defense +2", "Magic +2"])
	lord.items.assign([Items.make("Cheap Sword"), Items.make("Vigor Scroll"), Items.make("Celerity Scroll")])
	lord.equip(0)
	# Full: it asks which to forget; "Don't learn" (or X) keeps the scroll and the turn.
	await open_menu_in_place(lord)
	await pick("Items")
	await pick("Vigor Scroll  1")
	await pick("Use")
	check_eq(b.state, b.State.CHOICE, "learning a sixth skill asks first")
	check_eq(b.ui.menu_options[-1], "Don't learn", "with an option not to")
	await press(KEY_X)
	check_eq(lord.learned.size(), 5, "nothing learned")
	check(lord.items.any(func(it): return it.name == "Vigor Scroll"), "the scroll is kept")
	check(not lord.has_acted, "and the turn isn't used")
	check_eq(b.input.menus.context, "items", "back in the items menu")
	# Forget the first one instead.
	await pick("Vigor Scroll  1")
	await pick("Use")
	await press(KEY_Z)
	check(not lord.learned.has("Luck +4"), "the picked skill is forgotten")
	check_eq(lord.learned[-1], "Strength +2", "the new one learned")
	check(not lord.items.any(func(it): return it.name == "Vigor Scroll"), "the scroll is used up")
	check(lord.has_acted, "reading it ends the turn")
	# A skill it already has can't be learned again.
	check(not Items.can_use(lord, Items.make("Vigor Scroll")), "no scroll for a skill it has")
	# Enemies that are full don't learn.
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	brig.learned.assign(["Luck +4", "Skill +2", "Speed +2", "Defense +2", "Magic +2"])
	check(not await b.actions.learn_skill(brig, "Celerity"), "a full enemy doesn't learn")


func test_level_up_learns_skills() -> void:
	var lord := unit_named("Lord")
	lord.learn_table = {2: "Celerity"}
	lord.exp_points = 0
	await b.actions.gain_exp(lord, 100)
	check_eq(lord.level, 2, "level up")
	check(lord.learned.has("Celerity"), "learns its level-2 skill")
	# Units created above level 1 already know what their tables taught.
	var data := {"class": "Swordsman", "items": ["Cheap Sword"], "lv": 6, "hp": 20, "str": 5, "dex": 5,
		"agi": 5, "lck": 5, "def": 5, "learn": {3: "Celerity", 5: "Luck +4", 7: "Speed +2"}}
	var u := Unit.create("Vet", Unit.Team.PLAYER, Vector2i.ZERO, data)
	check_eq(u.learned, ["Celerity", "Luck +4"] as Array[String], "skills up to its level, not beyond")
	u.free()


func test_skill_data_valid() -> void:
	check_eq(Skills.validate(), [] as Array[String], "skill data problems")
	# Every skill named anywhere exists.
	var named: Array = []
	for c in Classes.DATA.values():
		named.append_array(c.get("skills", []))
		named.append_array(c.get("learn", {}).values())
	for r in Races.DATA.values():
		named.append_array(r.get("skills", []))
	for it in Items.CONSUMABLES.values():
		named.append_array(it.get("skills", []))
		if it.has("skill"):
			named.append(it.skill)
	for w in Weapons.DATA.values():
		named.append_array(w.get("skills", []))
	for level in Levels.DATA.values() + Chapters.DATA.values():
		for data in level.get("players", []) + level.get("enemies", []):
			named.append_array(data.get("skills", []))
			named.append_array(data.get("learn", {}).values())
	for skill in named:
		check(Skills.DATA.has(skill), "unknown skill %s" % skill)


func test_magic_seal_and_physical_immunity() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	check(lord.can_use_magic(), "the Lord casts as usual")
	# A Seal silences everyone near it, whatever their side; Seal Ward exempts.
	var seal := _spawn_enemy(Vector2i(14, 9))
	seal.personal_skills.assign(["Magic Seal"])
	check(lord.can_use_magic(), "out of the Seal's reach")
	seal.set_cell(Vector2i(10, 6))
	check(not lord.can_use_magic() and not brig.can_use_magic(), "within it: no magic, either side")
	check(b.actions.castable_spells(lord).is_empty(), "no spells in the menu")
	check(seal.can_use_magic(), "not the seal itself")
	lord.personal_skills.assign(["Seal Ward"])
	check(lord.can_use_magic(), "Seal Ward: its magic still works")
	lord.personal_skills.clear()
	remove_unit(seal)
	check(lord.can_use_magic(), "the seal gone, magic is back")
	# Physical Immunity: weapons deal nothing, spells hurt.
	var hp := brig.hp
	brig.personal_skills.assign(["Physical Immunity"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, 0, "the forecast: no weapon damage")
	check_eq(Combat.strike(lord, brig, b.map, null, 0, "crit").dmg, 0, "not even a crit")
	check(Combat.spell_damage(lord, brig, Spells.get_spell("Earth Spike"), b.map) > 0, "spells still hurt")
	check_eq(brig.hp, hp, "nothing taken yet")
	brig.personal_skills.clear()


## Inside Skills.cached the Seal's holders are worked out once, so a Seal on a weapon
## that gets equipped in there must still count (MapMarkers tries each foe's weapons).
func test_magic_seal_inside_cached() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var plain := brig.items[0]
	var sealed := Weapons.make("Fine Axe")
	sealed["skills"] = ["Magic Seal"]
	brig.items.append(sealed)
	Skills.cached(func() -> void:
		check(lord.can_use_magic(), "cached: the Seal's axe isn't equipped")
		brig.equip(brig.items.find(sealed))
		check(not lord.can_use_magic(), "cached: equipped, it seals")
		brig.equip(brig.items.find(plain))
		check(lord.can_use_magic(), "cached: put away again"))
	check(lord.can_use_magic(), "outside, as before")
	# The same weapon by name, but with the Seal: of()'s cache must tell them apart.
	var twin := Weapons.make(plain.name)
	twin["skills"] = ["Magic Seal"]
	brig.items.append(twin)
	Skills.cached(func() -> void:
		check(lord.can_use_magic(), "cached: the plain one equipped")
		brig.equip(brig.items.find(twin))
		check(not lord.can_use_magic(), "cached: its sealed twin seals"))


func test_weapon_and_item_mechanics() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Brave: each strike comes twice, and the forecast says so.
	var plain := Combat.strike_order(brig, lord, b.map).filter(func(p): return p[0] == brig).size()
	give_weapon(brig, "Double Axe")
	check_eq(Combat.strike_order(brig, lord, b.map).filter(func(p): return p[0] == brig).size(), plain * 2, "brave: twice the strikes")
	check_eq(Combat.forecast(brig, lord, b.map).atk.strikes, plain * 2, "shown in the forecast")
	brig.items.pop_front()
	# Reaver: the triangle turns around, doubled.
	var axe := Items.make("Cheap Axe")
	check_eq(Combat._triangle_of(Items.make("Cheap Sword"), axe, 1), 1, "a sword beats an axe")
	check_eq(Combat._triangle_of(Items.make("Hooksword"), axe, 1), -2, "a reaver sword loses to it, doubled")
	check_eq(Combat._triangle_of(Items.make("Hooksword"), Items.make("Cheap Spear"), 1), 2, "and beats spears")
	# Prism Blade: a magic strike from 2 tiles, even through Physical Immunity.
	give_weapon(lord, "Prism Blade")
	brig.personal_skills.assign(["Physical Immunity"])
	check_eq(Combat.damage(lord, brig, b.map), 0, "next to it, a weapon strike")
	lord.set_cell(Vector2i(4, 6))
	var expected := maxi(0, floori(lord.combat_str() / 2.0) + 9 + Combat.triangle(lord, brig) * Combat.TRIANGLE_DMG
		- Combat.magic_defense(brig) - b.map.unit_terrain_def(brig))
	check_eq(Combat.damage(lord, brig, b.map), expected, "from 2 tiles, half STR + Mt against magic defense")
	brig.personal_skills.clear()
	lord.items.pop_front()
	lord.set_cell(Vector2i(5, 6))
	# Leech and Equinox.
	var leech := Spells.get_spell("Leech")
	for i in 50:
		var result := Combat.spell_strike(lord, brig, leech, b.map)
		if result.hit:
			check_eq(result.heal, mini(result.dmg, brig.hp), "Leech heals the caster by the damage")
			break
	var equinox := Spells.get_spell("Equinox")
	brig.hp = 15
	check_eq(Combat.spell_damage(lord, brig, equinox, b.map), 7, "Equinox: half its HP")
	check_eq(Combat.spell_crit_chance(lord, brig, equinox, b.map), 0, "and never crits")
	brig.hp = 1
	check_eq(Combat.spell_damage(lord, brig, equinox, b.map), 0, "never its last HP")
	# Holy Water: a magic defense buff.
	lord.items.append(Items.make("Holy Water"))
	var water := lord.items.size() - 1
	check(Items.can_use(lord, lord.items[water]), "Holy Water can be used")
	var res: int = Combat.mods(lord, brig, b.map, brig).res
	lord.use_item(water)
	check(lord.statuses.has("Warded") and Combat.mods(lord, brig, b.map, brig).res == res + 7, "+7 magic defense")
	# Gorget: no crits; Warding Charm: no effectiveness.
	give_weapon(brig, "Lethal Axe")
	check(Combat.crit_chance(brig, lord, b.map) > 0, "a killer axe can crit")
	lord.items.append(Items.make("Gorget"))
	check_eq(Combat.crit_chance(brig, lord, b.map), 0, "not someone holding an Gorget")
	var knight := Unit.create("Knight", Unit.Team.PLAYER, Vector2i(3, 2), {"class": "Guard", "items": ["Cheap Spear"],
		"hp": 20, "str": 5, "dex": 4, "agi": 2, "lck": 0, "def": 8})
	b.units_root.add_child(knight)
	var armorpiercer := Items.make("Estoc")
	check(Combat.is_effective(armorpiercer, knight), "an armorpiercer is effective on the heavy")
	knight.items.append(Items.make("Warding Charm"))
	check(not Combat.is_effective(armorpiercer, knight), "not with a Warding Charm")


func test_battle_modifier_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var base := Combat.forecast(lord, brig, b.map)
	var base_counter := Combat.forecast(brig, lord, b.map)
	lord.personal_skills.assign(["Death Blow"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, base.atk.dmg + 6, "Death Blow: +6 Atk when attacking")
	check_eq(Combat.forecast(brig, lord, b.map).def.dmg, base_counter.def.dmg, "but not when attacked")
	lord.personal_skills.assign(["Wrath"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.crit, base.atk.crit, "Wrath: nothing at full HP")
	lord.hp = lord.max_hp / 2
	check_eq(Combat.forecast(lord, brig, b.map).atk.crit, mini(base.atk.crit + 30, 100), "+30 Crit at half HP")
	lord.hp = lord.max_hp
	lord.personal_skills.assign(["Axebreaker"])
	var f := Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.hit, mini(base.atk.hit + 50, 100), "Axebreaker: +50 Hit against axes")
	check_eq(f.def.hit, maxi(base.def.hit - 50, 0), "and +50 Avo")
	lord.personal_skills.assign(["Steady Stance"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.dmg, maxi(base_counter.atk.dmg - 4, 0), "Steady Stance: +4 DEF when attacked")
	check_eq(Combat.forecast(lord, brig, b.map).def.dmg, base.def.dmg, "but not when attacking")
	# Triangle Adept doubles the triangle for both sides, whoever has it (sword beats axe).
	lord.personal_skills.clear()
	brig.personal_skills.assign(["Triangle Adept"])
	f = Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.triangle, 2, "Triangle Adept: the foe's advantage doubles")
	check_eq(f.atk.dmg, base.atk.dmg + 1, "+1 more Atk for the foe")
	check_eq(f.def.dmg, maxi(base.def.dmg - 1, 0), "and -1 more for its owner")
	check_eq(f.def.hit, maxi(base.def.hit - 15, 0), "-15 more Hit for its owner")
	lord.personal_skills.assign(["Triangle Adept"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.triangle, 2, "two Triangle Adepts don't stack")
	brig.personal_skills.clear()
	lord.personal_skills.clear()
	# Discipline: +10 Hit and Crit (and Avo and Crit avoid).
	lord.personal_skills.assign(["Discipline"])
	f = Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.hit, mini(base.atk.hit + 10, 100), "Discipline: +10 Hit")
	check_eq(f.def.hit, maxi(base.def.hit - 10, 0), "and +10 Avo")
	lord.personal_skills.clear()
	# Bulwark: +5 DEF against adjacent foes (the duel is at range 1).
	lord.personal_skills.assign(["Bulwark"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.dmg, maxi(base_counter.atk.dmg - 5, 0), "Bulwark: +5 DEF up close")
	lord.personal_skills.clear()


func test_strike_order_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.agility = 20  # the Lord doubles, the Brigand doesn't
	var L := [lord, brig]
	var B := [brig, lord]
	check_eq(Combat.strike_order(lord, brig, b.map), [L, B, L], "normal: attack, counter, follow-up")
	lord.personal_skills.assign(["Desperation"])
	check_eq(Combat.strike_order(lord, brig, b.map), [L, B, L], "Desperation needs half HP")
	lord.hp = 1
	check_eq(Combat.strike_order(lord, brig, b.map), [L, L, B], "Desperation: follow-up before the counter")
	lord.personal_skills.assign(["Vantage"])
	check_eq(Combat.strike_order(brig, lord, b.map), [L, B, L], "Vantage: strikes first when attacked")
	lord.hp = lord.max_hp
	lord.personal_skills.assign(["Wary Fighter"])
	check_eq(Combat.strike_order(lord, brig, b.map), [L, B], "Wary Fighter: nobody doubles")
	lord.agility = 0
	lord.personal_skills.assign(["Quick Riposte"])
	check_eq(Combat.strike_order(brig, lord, b.map), [B, L, L], "Quick Riposte: doubles when attacked at high HP")
	check(Combat.forecast(brig, lord, b.map).def.double, "and the forecast shows it")
	lord.personal_skills.assign(["Dazzle"])
	check(not Combat.can_counter(lord, brig, b.map), "Dazzle: no counter")
	check_eq(Combat.strike_order(lord, brig, b.map), [L], "so the Lord strikes alone")
	lord.personal_skills.clear()
	brig.set_cell(Vector2i(7, 6))
	brig.equip(brig.items.find(brig.items.filter(func(it): return it.name == "Cheap Axe")[0]))
	brig.items.assign([brig.weapon])  # melee only
	check(not Combat.can_counter(lord, brig, b.map), "an axe can't counter at range 2")
	brig.personal_skills.assign(["Close Counter"])
	check(Combat.can_counter(lord, brig, b.map), "Close Counter: it can")


func test_proc_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.dexterity = 100  # 100%+ activation and hit
	brig.dexterity = 100
	brig.max_hp = 99  # room for the HP the checks below give it
	var plain := Combat.damage(lord, brig, b.map)
	var def := brig.combat_def()
	lord.personal_skills.assign(["Luna"])
	var hit := Combat.strike(lord, brig, b.map)
	check_eq(hit.procs, [[lord, "Luna"]], "Luna fires")
	check_eq(hit.dmg / (3 if hit.crit else 1), plain + floori(def * 0.5), "ignoring half the foe's DEF")
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, plain, "procs aren't in the forecast")
	lord.personal_skills.assign(["Sol"])
	brig.hp = 99
	hit = Combat.strike(lord, brig, b.map)
	check_eq(hit.heal, hit.dmg, "Sol heals the damage dealt")
	# Coup de Grâce: a quarter of its crits kill outright, never a boss.
	lord.personal_skills.assign(["Coup de Grâce"])
	lord.dexterity = 400  # every hit lands and crits
	var kills := 0
	for i in 400:
		if Combat.strike(lord, brig, b.map).procs.has([lord, "Coup de Grâce"]):
			kills += 1
	check(kills > 60 and kills < 140, "a quarter of crits kill (%d of 400)" % kills)
	brig.is_boss = true
	kills = 0
	for i in 100:
		if Combat.strike(lord, brig, b.map).procs.has([lord, "Coup de Grâce"]):
			kills += 1
	check_eq(kills, 0, "bosses are immune")
	brig.is_boss = false
	lord.dexterity = 100
	lord.personal_skills.clear()
	brig.personal_skills.assign(["Pavise"])
	hit = Combat.strike(lord, brig, b.map)
	var full: int = plain * (3 if hit.crit else 1)
	check_eq(hit.procs, [[brig, "Pavise"]], "Pavise fires in melee")
	check_eq(hit.dmg, full - floori(full * 0.5), "halving the damage")
	brig.personal_skills.assign(["Miracle"])
	brig.luck = 100
	brig.hp = 2
	hit = Combat.strike(lord, brig, b.map)
	check_eq(hit.dmg, 1, "Miracle leaves 1 HP")
	brig.hp = 99
	hit = Combat.strike(lord, brig, b.map)
	check_eq(hit.procs, [], "Miracle only on a lethal blow")
	# A whole fight with a proc: popups and healing go through.
	brig.personal_skills.clear()
	brig.hp = 99
	lord.personal_skills.assign(["Sol"])
	lord.hp = 5
	await b.actions.do_combat(lord, brig)
	check(lord.hp > 5 or lord.hp <= 0, "Sol healed the Lord during the fight")


func test_after_combat_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))  # keeps the map from ending
	lord.dexterity = 100
	brig.agility = 0
	brig.luck = 0
	# Lifetaker: heal half max HP after a kill it started.
	lord.personal_skills.assign(["Lifetaker"])
	lord.hp = 3
	brig.hp = 1
	await b.actions.do_combat(lord, brig)
	check_eq(lord.hp, mini(3 + ceili(lord.max_hp * 0.5), lord.max_hp), "Lifetaker heals after the kill")
	# Galeforce: act again, once per turn.
	lord.personal_skills.assign(["Galeforce"])
	b.input.selected = lord
	await b.actions.do_combat(lord, _spawn_enemy(Vector2i(6, 6), 1))
	check(lord.refresh_pending, "Galeforce after a kill")
	b.input.finish_action()
	check(not lord.has_acted, "the Lord can act again")
	await b.actions.do_combat(lord, _spawn_enemy(Vector2i(6, 6), 1))
	check(not lord.refresh_pending, "but only once per turn")
	# Poison Strike / Savage Blow: non-lethal damage after combat.
	var target := _spawn_enemy(Vector2i(6, 6), 99)
	var bystander := _spawn_enemy(Vector2i(7, 7), 2)
	lord.personal_skills.assign(["Poison Strike", "Savage Blow"])
	lord.hp = lord.max_hp
	var before := target.hp
	await b.actions.do_combat(lord, target)
	check(target.hp <= before - ceili(99 * 0.2), "Poison Strike takes 20% of max HP after combat")
	check_eq(bystander.hp, 1, "Savage Blow hits a nearby foe, never below 1")


func test_movement_skills() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, brig])
	await process_frame
	lord.set_cell(Vector2i(5, 6))
	brig.set_cell(Vector2i(6, 6))
	check(not b.map.get_reachable(lord, b.units()).parents.has(Vector2i(6, 6)), "enemies block the way")
	lord.personal_skills.assign(["Pass"])
	var reach: Dictionary = b.map.get_reachable(lord, b.units())
	check(reach.parents.has(Vector2i(6, 6)), "Pass: through enemies")
	check(not reach.cells.has(Vector2i(6, 6)), "but not onto them")
	# Pathfinder: forests cost 1. (4, 5) is a forest.
	lord.personal_skills.clear()
	check_eq(b.map.unit_cost(lord, Vector2i(4, 5)), 2.0, "a forest costs a foot unit 2")
	lord.personal_skills.assign(["Pathfinder"])
	check_eq(b.map.unit_cost(lord, Vector2i(4, 5)), 1.0, "Pathfinder: 1")
	check_eq(b.map.unit_cost(lord, Vector2i(7, 0)), 1.0, "even rivers")
	check(b.can_stand_on(lord, Vector2i(7, 0)), "so it can be set down there")


func test_canto() -> void:
	var lord := unit_named("Lord")
	lord.personal_skills.assign(["Canto"])
	lord.hp = 5
	lord.set_cell(Vector2i(4, 2))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_RIGHT)
	await press(KEY_Z)  # move 1 tile
	await pick("Items")
	await pick("Potion  3")
	await pick("Use")
	check_eq(b.state, b.State.SELECTED, "Canto: after acting, it can move again")
	check(b.input.canto_move, "a Canto move")
	check(not lord.has_acted, "not done yet")
	var left: float = lord.mov - 1
	check(b.input.reach.cells.values().all(func(c): return c <= left + 0.001), "with the MOV it has left")
	await press(KEY_RIGHT)
	await press(KEY_Z)
	check_eq(lord.cell, Vector2i(6, 2), "it moves")
	check_eq(b.ui.menu_options, ["Wait"], "then only Wait")
	await press(KEY_X)
	check_eq(lord.cell, Vector2i(5, 2), "X takes the Canto move back")
	check(b.input.canto_move and b.state == b.State.SELECTED, "to pick it again")
	await press(KEY_RIGHT)
	await press(KEY_Z)
	await pick("Wait")
	check_eq(lord.cell, Vector2i(6, 2), "it moves")
	check(lord.has_acted and not b.input.canto_move, "and Wait ends its turn")
	# Waiting doesn't give a Canto move.
	var fighter := unit_named("Fighter")
	fighter.personal_skills.assign(["Canto"])
	b.cursor.cell = fighter.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Wait")
	check(fighter.has_acted, "Wait ends the turn")
	check_eq(b.state, b.State.IDLE, "no Canto after waiting")


func test_canto_after_keeping_the_turn() -> void:
	# Trade (like Talk) keeps the turn; X at the menu after it goes to the Canto move.
	var lord := unit_named("Lord")
	var dancer := unit_named("Dancer")
	clear_board([lord, dancer])
	lord.personal_skills.assign(["Canto"])
	lord.set_cell(Vector2i(4, 2))
	dancer.set_cell(Vector2i(5, 3))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_RIGHT)
	await press(KEY_Z)  # move 1 tile, next to the Dancer
	await pick("Trade")
	await press(KEY_Z)
	await press(KEY_Z)
	await press(KEY_Z)  # give the Cheap Sword
	await press(KEY_X)
	check(b.input.move_committed and b.state == b.State.MENU, "after trading, the unit menu")
	await press(KEY_X)
	check(b.input.canto_move and b.state == b.State.SELECTED, "X there: the Canto move")
	var left: float = lord.mov - 1
	check(b.input.reach.cells.values().all(func(c): return c <= left + 0.001), "with the MOV it has left")
	await press(KEY_RIGHT)
	await press(KEY_Z)
	check_eq(b.ui.menu_options, ["Wait"], "then only Wait")
	await pick("Wait")
	check(lord.has_acted, "and Wait ends its turn")


func test_aura_adjacency_and_growth_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var base := Combat.forecast(lord, brig, b.map)
	# Solo Fighter: +10 Hit/Avo with no ally adjacent.
	lord.personal_skills.assign(["Solo Fighter"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, mini(base.atk.hit + 10, 100), "alone: +10 Hit")
	lord.personal_skills.clear()
	# Charisma: an ally within 3 gives +10 Hit and Avo.
	var fighter := Unit.create("Ally", Unit.Team.PLAYER, Vector2i(3, 6), {"class": "Axeman", "items": ["Cheap Axe"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "skills": ["Charisma"]})
	b.units_root.add_child(fighter)
	var f := Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.hit, mini(base.atk.hit + 10, 100), "Charisma: +10 Hit to allies in range")
	check_eq(f.def.hit, maxi(base.def.hit - 10, 0), "and +10 Avo")
	fighter.set_cell(Vector2i(0, 0))
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, base.atk.hit, "out of range: nothing")
	# Anathema on an enemy: the Lord nearby loses Avo.
	brig.personal_skills.assign(["Anathema"])
	check_eq(Combat.forecast(lord, brig, b.map).def.hit, mini(base.def.hit + 10, 100), "Anathema: foes lose 10 Avo")
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, base.atk.hit, "the owner itself isn't affected")
	# Growths and EXP.
	lord.personal_skills.assign(["Aptitude", "Paragon"])
	check_eq(Skills.growth_bonus(lord, "str"), 20, "Aptitude: +20% growths")
	check(is_equal_approx(Skills.exp_multiplier(lord), 2.2), "Paragon doubles EXP (and Adaptable stacks)")
	lord.personal_skills.assign(["Renewal"])
	check(is_equal_approx(Skills.turn_heal(lord), 0.3), "Renewal: 30% each turn")


func test_steal_and_lockpick() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	# An idle ally keeps the player phase open after the Lord acts.
	b.units_root.add_child(Unit.create("Idle", Unit.Team.PLAYER, Vector2i(0, 0), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}))
	lord.set_class("Rogue")
	check(Skills.has(lord, "Lockpick") and b.actions.can_open_chest(lord), "Rogues pick locks")
	brig.items.append(Items.make("Potion"))
	lord.agility = brig.combat_agi()
	check(b.actions.steal_targets(lord).is_empty(), "no Steal without more AGI")
	lord.agility = brig.combat_agi() + 1
	lord.intelligence = brig.combat_int()
	check_eq(b.actions.stealable_items(lord, brig), [brig.items.size() - 1] as Array[int],
		"only non-weapons without more INT")
	lord.intelligence = brig.combat_int() + 1
	check_eq(b.actions.stealable_items(lord, brig).size(), brig.items.size(), "with more INT, weapons too")
	check(b.actions.stealable_items(lord, brig).has(brig.equipped_index()), "even the equipped one")
	lord.intelligence = brig.combat_int()
	var exp_before := lord.exp_points
	await open_menu_in_place(lord)
	await pick("Steal")
	check(b.ui._spell_label.text.contains("Potion"), "the forecast lists what it can take")
	await press(KEY_Z)
	check_eq(b.input.menus.context, "steal", "then pick the item")
	await press(KEY_Z)
	check(lord.items.any(func(it): return it.name == "Potion"), "stolen")
	check(not brig.items.any(func(it): return it.name == "Potion"), "and gone from the foe")
	check(lord.has_acted, "stealing ends the turn")
	check(lord.exp_points != exp_before or lord.level > 1, "and gives EXP")


func test_range_skills() -> void:
	var archer := unit_named("Archer")
	check_eq(archer.max_range, 2, "an Cheap Bow reaches 2")
	archer.personal_skills.assign(["Bow Range +1"])
	check_eq(archer.max_range, 3, "Bow Range +1: 3")
	check(archer.can_attack_at(3) and not archer.can_attack_at(4), "attacks at 3")
	check(archer.weapon_ranges().has(Vector2i(2, 3)), "and its threat range grows")
	var lord := unit_named("Lord")
	lord.personal_skills.assign(["Bow Range +1"])
	check(not lord.can_attack_at(2), "only bows")
	var mage := unit_named("Mage")
	var fire_max: int = Spells.get_spell("Ember").max_rng
	check(not Spells.reaches("Ember", fire_max + 1, mage), "Fire's normal range")
	mage.personal_skills.assign(["Spell Range +1"])
	check(Spells.reaches("Ember", fire_max + 1, mage), "Spell Range +1")


## Personal skills from the Ragefest cast (docs/ragefest_port.md), plus Flee.
func test_conditional_and_spell_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var base := Combat.forecast(lord, brig, b.map)
	var base_counter := Combat.forecast(brig, lord, b.map)
	# Pristine: +10 Hit and +15 Avo, only at full HP.
	lord.personal_skills.assign(["Pristine"])
	var f := Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.hit, mini(base.atk.hit + 10, 100), "Pristine: +10 Hit at full HP")
	check_eq(f.def.hit, maxi(base.def.hit - 15, 0), "and +15 Avo")
	lord.hp -= 1
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, base.atk.hit, "nothing once hurt")
	lord.hp = lord.max_hp
	# Lady's Man: +10 Hit and Avo with a female ally next to it.
	var ally := Unit.create("Squire", Unit.Team.PLAYER, Vector2i(5, 5), {"class": "Axeman", "items": [],
		"gender": "male", "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	b.units_root.add_child(ally)
	lord.personal_skills.assign(["Lady's Man"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, base.atk.hit, "Lady's Man: nothing next to a man")
	ally.gender = "female"
	f = Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.hit, mini(base.atk.hit + 10, 100), "+10 Hit next to a woman")
	check_eq(f.def.hit, maxi(base.def.hit - 10, 0), "and +10 Avo")
	ally.set_cell(Vector2i(3, 5))
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, base.atk.hit, "only next to it")
	# Flee: +2 MOV at half HP or less.
	lord.personal_skills.assign(["Flee"])
	var mov := lord.mov
	check_eq(Skills.stat_bonus(lord, "mov"), 0, "Flee: nothing at full HP")
	lord.hp = lord.max_hp / 2
	check_eq(lord.mov, mov + 2, "+2 MOV at half HP")
	lord.hp = lord.max_hp
	# Precognition: +20 Avo against the first foe to attack it each phase.
	lord.personal_skills.assign(["Precognition"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, maxi(base_counter.atk.hit - 20, 0),
		"Precognition: +20 Avo against the first attack")
	check_eq(Combat.forecast(lord, brig, b.map).def.hit, base.def.hit, "not when it attacks")
	lord.defense = 99  # both survive the fight
	brig.defense = 99
	brig.strength = 0
	await b.actions.do_combat(brig, lord)
	check(lord.defended_this_phase, "a fight marks it attacked")
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, base_counter.atk.hit, "so the next attack gets nothing")
	b.phases.clear_inspire(Unit.Team.PLAYER)
	lord.defended_this_phase = false  # as at the start of the next phase
	# Spellbreaker: +50 Hit and Avo against a foe attacking it with a spell, not weapons.
	var mage := Unit.create("Witch", Unit.Team.ENEMY, Vector2i(5, 7), {"class": "Mage", "items": [], "spells": ["Ember"],
		"hp": 16, "str": 1, "int": 8, "dex": 9, "agi": 5, "lck": 5, "def": 1, "mp": 10})
	b.units_root.add_child(mage)
	var fire := Spells.get_spell("Ember")
	lord.personal_skills.clear()
	var plain := Combat.spell_forecast(mage, lord, fire, b.map)
	lord.personal_skills.assign(["Spellbreaker"])
	f = Combat.spell_forecast(mage, lord, fire, b.map)
	check_eq(f.atk.hit, maxi(plain.atk.hit - 50, 0), "Spellbreaker: +50 Avo against a spell")
	check(f.can_counter, "the Lord counters the adjacent caster")
	check_eq(f.def.hit, mini(plain.def.hit + 50, 100), "with +50 Hit")
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, base_counter.atk.hit, "nothing against weapons")
	var vs_mage: int = Combat.forecast(lord, mage, b.map).atk.hit
	lord.personal_skills.clear()
	check_eq(Combat.forecast(lord, mage, b.map).atk.hit, vs_mage, "nor when it attacks a caster")


## Pragmatist, Golden Lance, Pompous, Cornered and Second Wind.
func test_foe_hp_gold_and_damage_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var base := Combat.forecast(lord, brig, b.map)
	var base_counter := Combat.forecast(brig, lord, b.map)
	# Pragmatist: +10 Hit and Crit against foes at half HP or less.
	lord.personal_skills.assign(["Pragmatist"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, base.atk.hit, "Pragmatist: nothing against a healthy foe")
	brig.hp = brig.max_hp / 2
	var f := Combat.forecast(lord, brig, b.map)
	check_eq(f.atk.hit, mini(base.atk.hit + 10, 100), "+10 Hit against a foe at half HP")
	check_eq(f.atk.crit, mini(base.atk.crit + 10, 100), "and +10 Crit")
	brig.hp = brig.max_hp
	# Golden Lance: +1 Atk per 1000 gold, up to +5.
	lord.personal_skills.assign(["Golden Lance"])
	b.gold = 999
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, base.atk.dmg, "Golden Lance: nothing under 1000 gold")
	b.gold = 3500
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, base.atk.dmg + 3, "+3 Atk with 3500 gold")
	b.gold = 99999
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, base.atk.dmg + 5, "at most +5")
	b.gold = 0
	# Pompous: +5 DEF, -10 Avo, -15 Crit avoid.
	lord.personal_skills.assign(["Pompous"])
	f = Combat.forecast(brig, lord, b.map)
	check_eq(f.atk.dmg, maxi(base_counter.atk.dmg - 5, 0), "Pompous: +5 DEF")
	check_eq(f.atk.hit, mini(base_counter.atk.hit + 10, 100), "-10 Avo")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).crit_avo, -15, "-15 Crit avoid")
	# Cornered: +5 DEF at half HP or less.
	lord.personal_skills.assign(["Cornered"])
	var def := lord.combat_def()
	check_eq(Skills.stat_bonus(lord, "def"), 0, "Cornered: nothing at full HP")
	lord.hp = lord.max_hp / 2
	check_eq(lord.combat_def(), def + 5, "+5 DEF at half HP")
	lord.hp = lord.max_hp
	# Second Wind: 1 MP per HP lost, whatever hurt it; not for paying spells in HP.
	lord.personal_skills.assign(["Second Wind"])
	lord.mp = 0
	lord.take_damage(4)
	check_eq(lord.mp, mini(4, lord.max_mp), "Second Wind: +1 MP per HP lost")
	lord.mp = 0
	lord.hp = 2
	lord.take_damage(10)
	check_eq(lord.mp, 0, "nothing for the blow that fells it")
	lord.personal_skills.clear()
	# A max HP bonus can't hinge on HP.
	check(not Skills.problems_in("Test", {"description": "x", "stats": {"hp": 5}, "if": {"hp_below": 0.5}}).is_empty(),
		"validation catches max HP depending on HP")


## Eager, Reckless Devotion and Unbreakable.
func test_turn_carry_and_sturdy_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Eager: +2 MOV on turn 1 only.
	lord.personal_skills.assign(["Eager"])
	b.turn = 1
	var mov := lord.mov
	b.turn = 2
	check_eq(lord.mov, mov - 2, "Eager: +2 MOV on turn 1, not on turn 2")
	b.turn = 1
	# Reckless Devotion: +8 STR while carrying a unit.
	lord.personal_skills.assign(["Reckless Devotion"])
	var str_alone := lord.combat_str()
	var friend := Unit.create("Friend", Unit.Team.PLAYER, Vector2i(4, 6), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	b.units_root.add_child(friend)
	lord.carrying = friend
	check_eq(lord.combat_str(), str_alone + 8, "Reckless Devotion: +8 STR while carrying")
	lord.carrying = null
	# Unbreakable: above half HP, no single blow (weapon or spell) brings it below 1 HP.
	lord.personal_skills.assign(["Unbreakable"])
	brig.strength = 99
	var hit := Combat.strike(brig, lord, b.map, null, 0, "hit")
	check_eq(hit.dmg, lord.hp - 1, "Unbreakable: a lethal blow leaves 1 HP")
	check(hit.procs.any(func(p): return p[1] == "Unbreakable"), "and shows the skill")
	lord.hp = lord.max_hp / 2
	check(Combat.strike(brig, lord, b.map, null, 0, "hit").dmg >= lord.hp, "not at half HP")
	lord.hp = lord.max_hp
	var mage := Unit.create("Witch", Unit.Team.ENEMY, Vector2i(5, 7), {"class": "Mage", "items": [], "spells": ["Ember"],
		"hp": 16, "str": 1, "int": 99, "dex": 99, "agi": 5, "lck": 5, "def": 1, "mp": 10})
	b.units_root.add_child(mage)
	lord.agility = 0
	lord.luck = 0
	check_eq(Combat.spell_strike(mage, lord, Spells.get_spell("Ember"), b.map).dmg, lord.hp - 1, "spells too")
	lord.personal_skills.clear()
	mage.free()


## Oblivious: foes' skills give them no bonuses against it; hostile auras skip it.
func test_oblivious() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var base := Combat.forecast(brig, lord, b.map)
	brig.personal_skills.assign(["Swordbreaker"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, mini(base.atk.hit + 50, 100), "Swordbreaker works on the Lord")
	lord.personal_skills.assign(["Oblivious"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, base.atk.hit, "Oblivious: not anymore")
	brig.personal_skills.assign(["Pompous"])
	check_eq(Skills.battle_mods(brig, lord, b.map, true).avo, -10, "penalties still count")
	brig.personal_skills.clear()
	# A hostile aura doesn't reach it; an ally's still does.
	var hexer := Unit.create("Hexer", Unit.Team.ENEMY, Vector2i(6, 7), {"class": "Mage", "items": [],
		"hp": 16, "str": 1, "int": 5, "dex": 5, "agi": 5, "lck": 5, "def": 1})
	hexer.personal_skills.assign(["Anathema"])
	b.units_root.add_child(hexer)
	check_eq(Skills.battle_mods(lord, brig, b.map, true).avo, 0, "Anathema skips it")
	lord.personal_skills.clear()
	check_eq(Skills.battle_mods(lord, brig, b.map, true).avo, -10, "but hits anyone else")
	var friend := Unit.create("Friend", Unit.Team.PLAYER, Vector2i(4, 6), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	friend.personal_skills.assign(["Charisma"])
	b.units_root.add_child(friend)
	lord.personal_skills.assign(["Oblivious"])
	check_eq(Skills.battle_mods(lord, brig, b.map, true).hit, 10, "an ally's Charisma still helps")


## Battle Turner and Cold Feet.
func test_battle_turner_and_cold_feet() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Battle Turner: +1 Atk and DEF per foe within 3 tiles.
	lord.personal_skills.assign(["Battle Turner"])
	check_eq(Skills.battle_mods(lord, brig, b.map, true).atk, 1, "Battle Turner: +1 Atk for one foe nearby")
	_spawn_enemy(Vector2i(5, 8))
	_spawn_enemy(Vector2i(8, 6))
	_spawn_enemy(Vector2i(10, 6))  # 5 tiles away
	var mods := Skills.battle_mods(lord, brig, b.map, true)
	check_eq(mods.atk, 3, "+3 Atk with three foes within 3 tiles")
	check_eq(mods.def, 3, "and +3 DEF")
	lord.personal_skills.clear()
	# Cold Feet: +20 Avo at half HP or less.
	var base := Combat.forecast(brig, lord, b.map)
	lord.personal_skills.assign(["Cold Feet"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, base.atk.hit, "Cold Feet: nothing at full HP")
	lord.hp = lord.max_hp / 2
	lord.personal_skills.clear()
	var hurt: int = Combat.forecast(brig, lord, b.map).atk.hit
	lord.personal_skills.assign(["Cold Feet"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, maxi(hurt - 20, 0), "+20 Avo at half HP")


## Forgettable, Getaway and Remote Casting.
func test_ai_canto_and_range_personal_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Forgettable: the AI goes for anyone else first.
	var other := Unit.create("Squire", Unit.Team.PLAYER, Vector2i(7, 6), {"class": "Axeman", "items": ["Cheap Axe"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	b.units_root.add_child(other)
	var here := {brig.cell: 0}
	var usual: Unit = EnemyAI._best_attack(brig, b, here).get("target")
	var spared: Unit = other if usual == lord else lord
	check(usual != null, "the Brigand has a target")
	usual.personal_skills.assign(["Forgettable"])
	check(EnemyAI._best_attack(brig, b, here).get("target") == spared, "Forgettable: it attacks the other one")
	spared.set_cell(Vector2i(14, 9))
	check(EnemyAI._best_attack(brig, b, here).get("target") == usual, "but goes for it with nobody else in reach")
	usual.personal_skills.clear()
	other.set_cell(Vector2i(13, 9))
	lord.set_cell(Vector2i(5, 6))
	# Getaway: Canto after Steal, Looting and opening a chest (doors: test_maps), not
	# after other actions.
	b.units_root.add_child(Unit.create("Idle", Unit.Team.PLAYER, Vector2i(0, 0), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}))
	lord.set_class("Rogue")
	lord.personal_skills.assign(["Getaway"])
	brig.items.append(Items.make("Potion"))
	lord.agility = brig.combat_agi() + 1
	await open_menu_in_place(lord)
	await pick("Steal")
	await press(KEY_Z)
	await press(KEY_Z)
	check(b.input.canto_move, "Getaway: it can move after Stealing")
	await press(KEY_X)
	b.map.objects.append({"type": "chest", "cell": Vector2i(4, 6), "item": "Potion", "state": "intact"})
	lord.set_cell(Vector2i(4, 6))
	lord.has_acted = false
	await open_menu_in_place(lord)
	await pick("Open")
	check(b.input.canto_move, "and after opening a chest")
	await press(KEY_X)
	b.map.objects.append({"type": "village", "cell": Vector2i(5, 6), "state": "intact"})
	lord.set_cell(Vector2i(5, 6))
	lord.personal_skills.assign(["Getaway", "Loot"])
	lord.has_acted = false
	await open_menu_in_place(lord)
	await pick("Loot")
	check(b.input.canto_move, "and after Looting")
	await press(KEY_X)
	lord.personal_skills.assign(["Getaway"])
	lord.has_acted = false
	await open_menu_in_place(lord)
	await pick("Wait")
	check(not b.input.canto_move and lord.has_acted, "but not after waiting")
	check(not Skills.canto_after(lord, "dance"), "nor after Dancing")
	# Remote Casting: doubles spells' max range, bonuses included.
	var mage := Unit.create("Witch", Unit.Team.PLAYER, Vector2i(0, 9), {"class": "Mage", "items": [], "spells": ["Ember"],
		"hp": 16, "str": 1, "int": 8, "dex": 5, "agi": 5, "lck": 5, "def": 1, "mp": 10})
	b.units_root.add_child(mage)
	var fire := Spells.get_spell("Ember")
	mage.personal_skills.assign(["Remote Casting"])
	check_eq(Spells.max_range(fire, mage), fire.max_rng * 2, "Remote Casting: double range")
	mage.personal_skills.assign(["Remote Casting", "Spell Range +1"])
	check_eq(Spells.max_range(fire, mage), (fire.max_rng + 1) * 2, "after the other bonuses")
	check_eq(Spells.reach_ranges("Ember", mage).y, (fire.max_rng + 1) * 2, "its threat range follows")
	var archer := Unit.create("Bowman", Unit.Team.PLAYER, Vector2i(1, 9), {"class": "Archer", "items": ["Cheap Bow"],
		"hp": 16, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 1})
	b.units_root.add_child(archer)
	archer.personal_skills.assign(["Remote Casting"])
	check_eq(archer.max_range, 2, "weapons are left alone")


## The 2026-11-19 tier 1 skills: Riposte (Fencer), Sally (Skirmisher) and Attunement
## (Shaman). Ram is in
## test_core (with Shove).
func test_new_tier1_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Riposte: +5 Hit, Crit and Avo when attacked, nothing when attacking.
	var attacking: Dictionary = Combat.forecast(lord, brig, b.map).atk
	var defending: Dictionary = Combat.forecast(brig, lord, b.map).def
	lord.personal_skills.assign(["Riposte"])
	check_eq(Combat.forecast(lord, brig, b.map).atk.hit, attacking.hit, "Riposte: nothing on its own attack")
	var now: Dictionary = Combat.forecast(brig, lord, b.map).def
	check_eq([now.hit, now.crit], [mini(defending.hit + 5, 100), mini(defending.crit + 5, 100)], "Riposte: +5 Hit and Crit when attacked")
	var foe_hit: int = Combat.forecast(brig, lord, b.map).atk.hit
	lord.personal_skills.clear()
	check_eq(foe_hit, maxi(Combat.forecast(brig, lord, b.map).atk.hit - 5, 0), "and +5 Avo (the attacker's Hit drops by 5)")
	# Sally: +10 Hit and +5 Crit when initiating, nothing when attacked.
	lord.personal_skills.assign(["Sally"])
	var sally: Dictionary = Combat.forecast(lord, brig, b.map).atk
	check_eq([sally.hit, sally.crit], [mini(attacking.hit + 10, 100), mini(attacking.crit + 5, 100)], "Sally: +10 Hit and +5 Crit when initiating")
	check_eq(Combat.forecast(brig, lord, b.map).def.hit, defending.hit, "Sally: nothing when attacked")
	lord.personal_skills.clear()
	# Attunement: tile DEF and Avo bonuses x1.5, rounded down; plains stay 0.
	var cell := Vector2i(-1, -1)
	for y in b.map.grid.size():
		for x in b.map.grid[y].length():
			var c := Vector2i(x, y)
			if cell.x < 0 and b.map.terrain_avoid(c) > 1 and b.unit_at(c) == null and b.can_stand_on(lord, c):
				cell = c
	check(cell.x >= 0, "a tile with an Avo bonus to test on")
	lord.set_cell(cell)
	var avo: int = b.map.unit_terrain_avoid(lord)
	var def: int = b.map.unit_terrain_def(lord)
	lord.personal_skills.assign(["Attunement"])
	check_eq(b.map.unit_terrain_avoid(lord), floori(avo * 1.5), "Attunement: Avo bonus x1.5")
	check_eq(b.map.unit_terrain_def(lord), floori(def * 1.5), "and DEF")
	lord.personal_skills.clear()
	# Serenity (Monk): 10% of max MP at the start of each turn.
	var before := Skills.turn_mp(lord)
	lord.personal_skills.assign(["Serenity"])
	check_eq(Skills.turn_mp(lord), before + ceili(lord.max_mp * 0.1), "Serenity: +10% max MP per turn")
	lord.personal_skills.clear()


## The 2026-11-19 tier 2 and mastery skills: Veteran, Parry, Skirmish, Quick Draw,
## Arcane Hide, Runeblow, Imbue, Flourish, Mana Plate, Hexcraft and Golden Arm.
func test_new_tier2_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Veteran: +10 Hit and +10 Crit avoid.
	var before: Dictionary = Combat.forecast(lord, brig, b.map)
	lord.personal_skills.assign(["Veteran"])
	var now: Dictionary = Combat.forecast(lord, brig, b.map)
	check_eq(now.atk.hit, mini(before.atk.hit + 10, 100), "Veteran: +10 Hit")
	check_eq(now.def.crit, maxi(before.def.crit - 10, 0), "and +10 Crit avoid (the foe's Crit drops)")
	lord.personal_skills.clear()
	# Parry: a DEX% defence proc against adjacent foes only.
	var parry: Dictionary = Skills.get_data("Parry")
	check_eq([parry.proc.on, parry.proc.rate, parry.proc.effect, parry["if"].range], ["defend", "dex", "reduce", [1, 1]],
		"Parry: DEX% to halve damage, adjacent foes only")
	# Imbue: an elemental spell lends its element to its weapon until its next turn.
	lord.personal_skills.assign(["Imbue"])
	b.actions.imbue(lord, "Ember")
	check(lord.statuses.has("Fire Blade") and Skills.weapon_elements(lord).has("fire"), "Imbue: Ember makes a Fire Blade")
	var bolt := ""
	for sp: String in Spells.DATA:
		if Spells.DATA[sp].get("element", "") == "lightning":
			bolt = sp
			break
	b.actions.imbue(lord, bolt)
	check(lord.statuses.has("Lightning Blade") and not lord.statuses.has("Fire Blade"), "a new element replaces the last")
	check_eq(Statuses.get_data("Lightning Blade").get("ends", ""), "phase_start", "until its next turn")
	lord.statuses.clear()
	lord.personal_skills.clear()
	check(Skills.get_data("Flourish").bonus_action == "flourish", "Flourish: a bonus action")
	# Mana Plate: +1 DEF per 10 MP, up to +6.
	var def := lord.combat_def()
	var max_mp_before := lord.base_max_mp
	lord.base_max_mp = 200
	lord.personal_skills.assign(["Mana Plate"])
	lord.mp = 34
	check_eq(lord.combat_def(), def + 3, "Mana Plate: +3 DEF at 34 MP")
	lord.mp = 200
	check_eq(lord.combat_def(), def + 6, "never more than +6")
	lord.mp = 0
	check_eq(lord.combat_def(), def, "nothing at 0 MP")
	lord.base_max_mp = max_mp_before
	lord.personal_skills.clear()
	# Arcane Hide: +1 magic defense per 4 DEF.
	var res := Combat.magic_defense(lord)
	lord.personal_skills.assign(["Arcane Hide"])
	check_eq(Combat.magic_defense(lord), res + floori(lord.combat_def() / 4.0), "Arcane Hide: DEF / 4 more magic defense")
	lord.personal_skills.clear()
	# Runeblow: its effect hits the lower defence (the damage formula's "lower" flag).
	brig.mp = 0
	check(Combat.damage(lord, brig, b.map, null, 0.0, false, true) >= Combat.damage(lord, brig, b.map),
		"Runeblow's strike hits the lower of DEF and magic defense")
	check(Skills.PROC_EFFECTS.has("lower_defense") and Skills.get_data("Runeblow")["if"].weapon_type == "axe",
		"Runeblow: an axe-only proc")
	# Skirmish: a 1-tile move after a ranged attack, nothing after a melee one.
	lord.personal_skills.assign(["Skirmish"])
	check(Skills.canto_after(lord, "ranged_attack") and not Skills.canto_after(lord, "attack"), "Skirmish: after ranged attacks")
	check_eq(Skills.canto_tiles(lord, "ranged_attack"), 1, "1 tile")
	lord.personal_skills.clear()
	# Quick Draw: switches only when the held weapon can't reach the attacker.
	var lord_class := lord.unit_class
	lord.set_class("Commando")
	lord.items.assign([Items.make("Cheap Spear"), Items.make("Cheap Bow")])
	lord.equip(0)
	var brig_class := brig.unit_class
	brig.set_class("Archer")
	brig.set_cell(lord.cell + Vector2i(2, 0))
	brig.items.assign([Items.make("Cheap Bow")])
	brig.equip(0)
	lord.personal_skills.assign(["Quick Draw"])
	check_eq(Combat.triangle_weapon(lord, brig, b.map).get("type", ""), "bow", "Quick Draw: the bow against an archer at range")
	brig.set_class(brig_class)
	brig.set_cell(lord.cell + Vector2i(1, 0))
	brig.items.assign([Items.make("Cheap Axe")])
	brig.equip(0)
	check(Combat.triangle_weapon(lord, brig, b.map).is_empty(), "keeps its spear when it can counter (no triangle switching)")
	lord.personal_skills.clear()
	lord.set_class(lord_class)
	lord.items.assign([Items.make("Cheap Sword")])
	lord.equip(0)
	# Arcane Aegis: an INT% chance to halve spell damage (a proc that rolls on spells).
	var mage := Unit.create("Hexer", Unit.Team.ENEMY, lord.cell + Vector2i(0, 2), {"class": "Mage", "items": [],
		"spells": ["Ember"], "hp": 30, "str": 1, "int": 20, "dex": 30, "agi": 5, "lck": 5, "def": 1, "mp": 20})
	b.units_root.add_child(mage)
	lord.mp = 0
	lord.personal_skills.assign(["Arcane Aegis"])
	lord.intelligence = 100
	var halved := 0
	for i in 20:
		var hit: Dictionary = Combat.spell_strike(mage, lord, Spells.get_spell("Ember"), b.map)
		if hit.hit and hit.procs.any(func(p): return p[1] == "Arcane Aegis"):
			halved += 1
	check(halved > 0, "Arcane Aegis: at 100 INT, spell hits get halved")
	lord.intelligence = 0
	lord.personal_skills.clear()
	mage.queue_free()
	# Hexcraft: weighted random statuses, and none against LCK 31 or more.
	var seen := {}
	for i in 300:
		seen[Statuses.random_pick()] = true
	check(seen.keys().all(func(s): return Statuses.DATA[s].get("weight", 0) > 0), "random statuses only ever have a weight")
	check(seen.has("Poison"), "the common ones come up")
	lord.personal_skills.assign(["Hexcraft"])
	brig.luck = 31
	check_eq(Combat.hexcraft_status(lord, brig), "", "Hexcraft: no chance against LCK 31")
	lord.personal_skills.clear()
	# Golden Arm: +1 Atk per 1000 gold, up to +20, player units only.
	var base_dmg: int = Combat.forecast(lord, brig, b.map).atk.dmg
	lord.personal_skills.assign(["Golden Arm"])
	b.gold = 25000
	check_eq(Combat.forecast(lord, brig, b.map).atk.dmg, base_dmg + 20, "Golden Arm: +20 Atk at most")
	var foe_dmg: int = Combat.forecast(brig, lord, b.map).atk.dmg
	brig.personal_skills.assign(["Golden Arm"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.dmg, foe_dmg, "an enemy gets nothing from the player's gold")
	brig.personal_skills.clear()
	lord.personal_skills.clear()
	b.gold = 0


func test_class_skill_effects() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	# Prayer: adjacent allies heal at the start of the phase.
	var cleric := Unit.create("Priest", Unit.Team.PLAYER, Vector2i(4, 6), {"class": "Monk", "items": [],
		"hp": 16, "str": 1, "dex": 5, "agi": 5, "lck": 5, "def": 1, "learn": {1: "Prayer"}})
	b.units_root.add_child(cleric)
	check(cleric.learned.has("Prayer"), "Prayer learned")
	lord.hp = 1
	await b.phases.heal_on_tiles(Unit.Team.PLAYER)
	check_eq(lord.hp, 1 + ceili(lord.max_hp * 0.1), "Prayer heals the adjacent Lord 10%")
	# Highlander: +15 Hit on mountains.
	var base: int = Combat.forecast(brig, lord, b.map).atk.hit
	brig.personal_skills.assign(["Highlander"])
	check_eq(Combat.forecast(brig, lord, b.map).atk.hit, base, "not on plains")
	brig.set_cell(Vector2i(3, 3))  # a mountain
	lord.set_cell(Vector2i(4, 3))
	var on_mountain: int = Combat.forecast(brig, lord, b.map).atk.hit
	brig.personal_skills.clear()
	check_eq(on_mountain, mini(Combat.forecast(brig, lord, b.map).atk.hit + 15, 100), "+15 Hit on a mountain")
	# Warding: +5 magic defense.
	var mage := Unit.create("Witch", Unit.Team.ENEMY, Vector2i(5, 4), {"class": "Mage", "items": [], "spells": ["Ember"],
		"hp": 16, "str": 1, "int": 8, "dex": 5, "agi": 5, "lck": 5, "def": 1, "mp": 10})
	b.units_root.add_child(mage)
	var fire := Spells.get_spell("Ember")
	var plain := Combat.spell_damage(mage, lord, fire, b.map)
	lord.personal_skills.assign(["Warding"])
	check_eq(Combat.spell_damage(mage, lord, fire, b.map), maxi(plain - 5, 0), "Warding: -5 spell damage")
	check(not Skills.get_data("Warding").get("no_effective", false), "Warding doesn't block effectiveness (that's Barding)")
	# Footwork: Canto only after Dancing.
	lord.personal_skills.assign(["Footwork", "Dance"])
	cleric.set_cell(Vector2i(4, 2))
	cleric.has_acted = true
	lord.set_cell(Vector2i(5, 2))
	lord.has_acted = false
	await open_menu_in_place(lord)
	await pick("Dance")
	await press(KEY_Z)
	check(b.input.canto_move, "Footwork: it can move after Dancing")
	await press(KEY_X)
	lord.has_acted = false
	await open_menu_in_place(lord)
	await pick("Wait")
	check(not b.input.canto_move and lord.has_acted, "but not after other actions")
	# Stoneborn can be scouts, but not in the Rogue line.
	check(Races.allows("Stoneborn", "Tracker"), "Stoneborn can be Trackers (scouts)")
	check(not Races.allows("Stoneborn", "Rogue"), "but not Rogues")


func test_crit_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.dexterity = 20
	var base: int = Combat.crit_chance(lord, brig, b.map)
	# Killing Machine doubles the final Crit chance.
	lord.personal_skills.assign(["Killing Machine"])
	check_eq(Combat.crit_chance(lord, brig, b.map), mini(base * 2, 100), "Killing Machine: Crit x2")
	# Spellburn: +1 Crit per missing MP, shown on the stats screen too.
	lord.personal_skills.assign(["Spellburn"])
	lord.max_mp = 20
	lord.mp = 20
	var full := Combat.base_crit(lord)
	lord.mp = 8
	check_eq(Combat.base_crit(lord), full + 12, "Spellburn: +12 Crit with 12 MP missing")
	lord.mp = lord.max_mp
	# Precision: the hit chance over 100, before the cap, becomes Crit.
	lord.personal_skills.clear()
	var margin := Combat.hit_margin(lord, brig, b.map)
	check(margin > 100, "the Lord hits the Brigand at over 100 (%d)" % margin)
	lord.personal_skills.assign(["Precision"])
	check_eq(Combat.crit_chance(lord, brig, b.map), mini(base + margin - 100, 100), "Precision: Crit + %d" % (margin - 100))
	lord.personal_skills.clear()
	lord.max_mp = 0
	lord.mp = 0


## The weapon specialists (2026-11-20): flat Crit innates, Way of the Sword, Phalanx,
## Frenzy, Rampage (and its Berserk command), Bloodwell, Martyrdom on every attack.
func test_weapon_specialist_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	for entry in [["Swordmaster", ["Crit +20", "Way of the Sword"]], ["Hoplite", ["Crit +10", "Phalanx"]],
			["Marksman", ["Bow Range +1", "Crit +5"]], ["Berserker", ["Climbing", "Crit +15", "Frenzy", "Loot"]],
			["Wizard", ["Mana Thrift", "Crit +5"]], ["Warlock", ["Hex", "Crit +10", "Bloodwell"]]]:
		check_eq(Classes.get_data(entry[0]).skills, entry[1], "%s innates" % entry[0])
	# Flat Crit.
	lord.dexterity = 20
	var base: int = Combat.crit_chance(lord, brig, b.map)
	lord.personal_skills.assign(["Crit +15"])
	check_eq(Combat.crit_chance(lord, brig, b.map), mini(base + 15, 100), "Crit +15")
	# Way of the Sword: every proc chance x1.5 (rounded down).
	lord.personal_skills.assign(["Parry", "Coup de Grâce"])
	check_eq(Skills.proc_rate(lord, "Parry"), 20, "Parry: DEX%")
	check_eq(Skills.proc_rate(lord, "Coup de Grâce"), 25, "Coup de Grâce: 25%")
	lord.personal_skills.append("Way of the Sword")
	check_eq(Skills.proc_rate(lord, "Parry"), 30, "Way of the Sword: Parry x1.5, a defensive proc too")
	check_eq(Skills.proc_rate(lord, "Coup de Grâce"), 37, "and a flat rate, rounded down")
	# Phalanx: +15 Hit and Crit avoid with an ally next to it.
	lord.personal_skills.assign(["Phalanx"])
	var alone: Dictionary = Combat.forecast(lord, brig, b.map)
	lord.personal_skills.clear()
	check_eq(alone.atk.hit, Combat.forecast(lord, brig, b.map).atk.hit, "Phalanx: nothing alone")
	var ally := Unit.create("Ally", Unit.Team.PLAYER, Vector2i(5, 7), {"class": "Footman", "items": ["Cheap Spear"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3})
	b.units_root.add_child(ally)
	var before: Dictionary = Combat.forecast(lord, brig, b.map)
	lord.personal_skills.assign(["Phalanx"])
	var now: Dictionary = Combat.forecast(lord, brig, b.map)
	check_eq(now.atk.hit, mini(before.atk.hit + 15, 100), "Phalanx: +15 Hit with an ally next to it")
	check_eq(now.def.crit, maxi(before.def.crit - 15, 0), "and +15 Crit avoid")
	lord.personal_skills.clear()
	# Frenzy: Crit x2 with a status ailment, not a buff.
	lord.personal_skills.assign(["Frenzy"])
	check_eq(Combat.crit_chance(lord, brig, b.map), base, "Frenzy: nothing without a status")
	Statuses.inflict(lord, "Flowing")
	check_eq(Combat.crit_chance(lord, brig, b.map), base, "nor with a buff")
	Statuses.inflict(lord, "Poison")
	check_eq(Combat.crit_chance(lord, brig, b.map), mini(base * 2, 100), "Crit x2 while poisoned")
	Statuses.cure(lord)
	Statuses.cure(lord, "Flowing")
	lord.personal_skills.clear()
	# Rampage: 3 less from each weapon strike, only while Berserk.
	lord.defense = 0
	var taken := Combat.damage(brig, lord, b.map)
	check(taken > 3, "the Brigand hits for more than 3 (%d)" % taken)
	lord.learned.assign(["Rampage"])
	check_eq(Combat.damage(brig, lord, b.map), taken, "Rampage: nothing while not Berserk")
	Statuses.inflict(lord, "Berserk")
	check_eq(Combat.damage(brig, lord, b.map), taken - 3, "3 less while Berserk")
	Statuses.cure(lord)
	# The Berserk command: inflicts ordinary Berserk and ends its turn.
	lord.has_acted = false
	await open_menu_in_place(lord)
	await pick("Berserk")
	check_eq(lord.statuses.get("Berserk", 0), Statuses.get_data("Berserk").duration, "Berserk, its usual duration")
	check(lord.has_acted, "the command ends its turn")
	Statuses.cure(lord)
	remove_unit(ally)
	lord.learned.clear()
	lord.has_acted = false
	b.state = Battle.State.IDLE
	await open_menu_in_place(lord)
	check(not b.ui.menu_options.has("Berserk"), "no Berserk command without Rampage")
	await press(KEY_X)
	await press(KEY_X)
	# Bloodwell: 1 MP per 5 missing HP at the start of its turn.
	var full_hp := lord.max_hp
	lord.hp = full_hp
	var mp := Skills.turn_mp(lord)
	lord.personal_skills.assign(["Bloodwell"])
	check_eq(Skills.turn_mp(lord), mp, "Bloodwell: nothing at full HP")
	lord.hp = full_hp - 12
	check_eq(Skills.turn_mp(lord), mp + 2, "12 HP missing: +2 MP")
	lord.hp = full_hp
	# Martyrdom: +50 Hit with everything at half HP or less.
	lord.personal_skills.assign(["Martyrdom"])
	var ember := Spells.get_spell("Ember")
	var hit_before := Combat.hit_margin(lord, brig, b.map)
	var spell_before := Combat.spell_hit_margin(lord, brig, ember, b.map)
	lord.hp = lord.max_hp / 2
	check_eq(Combat.hit_margin(lord, brig, b.map), hit_before + 50, "Martyrdom: +50 Hit with weapons")
	check_eq(Combat.spell_hit_margin(lord, brig, ember, b.map), spell_before + 50, "and spells without a status")
	lord.hp = full_hp
	lord.personal_skills.clear()


## Vault (the Phantom): jump over an adjacent unit of any side, ending the turn.
func test_vault() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	check(Classes.get_data("Phantom").skills.has("Vault"), "Phantoms vault")
	# Another player unit, so the phase doesn't end on its own when the Lord is done.
	var idle := Unit.create("Idle", Unit.Team.PLAYER, Vector2i(0, 0), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	b.units_root.add_child(idle)
	check(b.actions.vault_targets(lord).is_empty(), "no Vault without the skill")
	lord.personal_skills.assign(["Vault"])
	var dest: Vector2i = b.actions.vault_destination(lord, brig)
	check_eq(dest, Vector2i(7, 6), "it lands straight beyond the foe")
	check(b.actions.can_vault(lord, brig), "over a foe")
	idle.set_cell(dest)
	check(not b.actions.can_vault(lord, brig), "not onto a taken tile")
	idle.set_cell(Vector2i(5, 7))
	check(b.actions.vault_targets(lord).has(idle), "over an ally too")
	await open_menu_in_place(lord)
	await pick("Vault")
	while b.input.targeting.targets[b.input.targeting.index] != brig:
		await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(lord.cell, dest, "Vault: over the Brigand")
	check(lord.has_acted, "and its turn is over")
	# With Canto, it can still move after vaulting, like after any other action.
	lord.has_acted = false
	lord.personal_skills.assign(["Vault", "Canto"])
	await open_menu_in_place(lord)
	await pick("Vault")
	await press(KEY_Z)
	check(b.input.canto_move, "Canto still follows a Vault")
	await press(KEY_X)
	lord.personal_skills.clear()
	remove_unit(idle)


## Jump: two tiles in a straight line, over anything, ending the turn.
func test_jump() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var idle := Unit.create("Idle", Unit.Team.PLAYER, Vector2i(0, 0), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	b.units_root.add_child(idle)
	check(b.actions.jump_cells(lord).is_empty(), "no Jump without the skill")
	lord.personal_skills.assign(["Jump"])
	var cells: Array[Vector2i] = b.actions.jump_cells(lord)
	for c in cells:
		check_eq(BattleMap.distance(lord.cell, c), 2, "two tiles away")
		check(c.x == lord.cell.x or c.y == lord.cell.y, "in a straight line")
	check(cells.has(Vector2i(7, 6)), "over the Brigand next to it")
	idle.set_cell(Vector2i(7, 6))
	check(not b.actions.jump_cells(lord).has(Vector2i(7, 6)), "not onto a taken tile")
	idle.set_cell(Vector2i(0, 0))
	await open_menu_in_place(lord)
	await pick("Jump")
	while b.input.targeting.cells[b.input.targeting.index] != Vector2i(7, 6):
		await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(lord.cell, Vector2i(7, 6), "Jump: over the Brigand")
	check(lord.has_acted, "and its turn is over")
	check_eq(brig.cell, Vector2i(6, 6), "the Brigand stays put")
	lord.personal_skills.clear()
	remove_unit(idle)


## The trainee classes' skills: Underdog, and resting on Wait (Hale and Hearty,
## Meditation, Forage).
func test_trainee_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.dexterity = 0
	lord.luck = 0
	lord.personal_skills.assign(["Underdog"])
	var against_tier1: int = Combat.crit_chance(lord, brig, b.map)
	lord.personal_skills.clear()
	check_eq(Combat.crit_chance(lord, brig, b.map), against_tier1, "Underdog: nothing against a tier 1 foe")
	brig.set_class("Berserker")
	var base: int = Combat.crit_chance(lord, brig, b.map)
	lord.personal_skills.assign(["Underdog"])
	check_eq(Combat.crit_chance(lord, brig, b.map), mini(base + 40, 100), "Underdog: +40 Crit against a promoted one")
	# Cleave: +Crit equal to half the target's current HP.
	lord.personal_skills.clear()
	lord.dexterity = 20  # Crit above 0 before the bonus, so none of it is clamped away
	brig.max_hp = 30
	for foe_hp in [30, 7]:
		brig.hp = foe_hp
		base = Combat.crit_chance(lord, brig, b.map)
		lord.personal_skills.assign(["Cleave"])
		check_eq(Combat.crit_chance(lord, brig, b.map), mini(base + foe_hp / 2, 100), "Cleave: +%d Crit against %d HP" % [foe_hp / 2, foe_hp])
		lord.personal_skills.clear()
	# Waiting without acting rests.
	lord.personal_skills.assign(["Hale and Hearty", "Meditation"])
	lord.hp = 1
	lord.max_mp = 20
	lord.mp = 0
	var auto_end: bool = Settings.value("auto_end_turn")
	Settings.set_value("auto_end_turn", false)  # the Berserker would end it
	await open_menu_in_place(lord)
	await pick("Wait")
	Settings.set_value("auto_end_turn", auto_end)
	check_eq(lord.hp, 1 + ceili(lord.max_hp * 0.2), "Hale and Hearty: +20% HP on Wait")
	check_eq(lord.mp, 6, "Meditation: +30% MP on Wait")
	# Forage: an item on a forest tile, once a map.
	lord.personal_skills.assign(["Forage"])
	b.map.set_terrain(lord.cell, "F")
	lord.items.clear()
	b.actions.rest(lord)
	check_eq(lord.items.size(), 1, "Forage: found something in the forest")
	check(lord.items[0].name in ["Potion", "Antidote", "Ether"], "from its list (%s)" % lord.items[0].name)
	b.actions.rest(lord)
	check_eq(lord.items.size(), 1, "the tile is spent")
	lord.personal_skills.clear()
	lord.max_mp = 0
	lord.mp = 0


func test_spell_and_command_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Mana Thrift: spells cost half their MP, rounded up.
	var cleric := Unit.create("Cleric", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Monk", "items": [],
		"hp": 20, "str": 1, "dex": 5, "agi": 5, "lck": 5, "def": 1})
	check_eq(Spells.cost(cleric, "Heal"), 4, "Heal costs 4 MP")
	cleric.personal_skills.assign(["Mana Thrift"])
	check_eq(Spells.cost(cleric, "Heal"), 2, "Mana Thrift: 2")
	check(Spells.cost(cleric, "Restore") * 2 >= Spells.get_spell("Restore").mp, "rounded up")
	# Healer: healing spells restore twice the HP, still capped by the HP missing.
	var heal := Spells.get_spell("Heal")
	lord.hp = 1
	var plain_heal := Spells.heal_amount(cleric, heal, lord)
	cleric.learned.assign(["Healer"])
	check_eq(Spells.heal_amount(cleric, heal, lord), mini(plain_heal * 2, lord.max_hp - 1), "Healer: twice the HP")
	lord.hp = lord.max_hp - 3
	check_eq(Spells.heal_amount(cleric, heal, lord), 3, "capped by the HP missing")
	lord.hp = lord.max_hp
	cleric.free()
	# Hex: +15 Hit with spells that inflict a status.
	var sleep := Spells.get_spell("Sleep")
	var plain := Combat.spell_hit_margin(lord, brig, sleep, b.map)
	lord.personal_skills.assign(["Hex"])
	check_eq(Combat.spell_hit_margin(lord, brig, sleep, b.map), plain + 15, "Hex: +15 Hit with Sleep")
	lord.personal_skills.clear()
	# Martyrdom: +50 Hit with status spells at half HP or less.
	lord.personal_skills.assign(["Martyrdom"])
	check_eq(Combat.spell_hit_margin(lord, brig, sleep, b.map), plain, "Martyrdom: nothing at full HP")
	var full_hp := lord.hp
	lord.hp = lord.max_hp / 2
	check_eq(Combat.spell_hit_margin(lord, brig, sleep, b.map), plain + 50, "Martyrdom: +50 at half HP")
	lord.hp = full_hp
	lord.personal_skills.clear()
	check_eq(Classes.get_data("Warlock").learn[20], "Martyrdom", "Warlocks master Martyrdom at Lv 20")
	# Exorcism: effective against the undead.
	brig.personal_skills.assign(["Undead"])
	brig.set_class(brig.unit_class)
	check_eq(Combat.multiplier(lord.weapon, brig, lord), 1, "a plain sword isn't effective")
	lord.personal_skills.assign(["Exorcism"])
	check_eq(Combat.multiplier(lord.weapon, brig, lord), Combat.EFFECTIVE_MULTIPLIER, "Exorcism is")
	lord.personal_skills.clear()
	brig.personal_skills.clear()
	brig.set_class(brig.unit_class)
	# Unstoppable: immune to every status, +5 magic defense; its allies can still move it.
	var plain_res: int = Combat.mods(brig, lord, b.map, lord, true).res
	brig.personal_skills.assign(["Unstoppable"])
	check(Skills.is_immune(brig, "Sleep") and Skills.is_immune(brig, "Petrify"), "Unstoppable: immune to statuses")
	check_eq(Combat.mods(brig, lord, b.map, lord, true).res, plain_res + 5, "and +5 magic defense")
	check(brig.can_be_shoved(), "but can still be Shoved")
	brig.personal_skills.clear()
	# Deflection: crits against it deal double damage, not triple.
	var crit := Combat.strike(lord, brig, b.map, null, 0, "crit")
	brig.personal_skills.assign(["Deflection"])
	var deflected := Combat.strike(lord, brig, b.map, null, 0, "crit")
	brig.personal_skills.clear()
	check(crit.crit and deflected.crit and crit.dmg > 0, "both strikes crit, for damage")
	check_eq([crit.dmg, deflected.dmg], [crit.dmg, crit.dmg / 3 * 2], "Deflection: 2x crit damage, not 3x")
	check(Classes.get_data("Juggernaut").skills == ["Braced", "Deflection"], "the Juggernaut is Braced and Deflects")
	# Muster: Inspire reaches 2 tiles.
	var banner := Unit.create("Banner", Unit.Team.PLAYER, Vector2i(3, 6), {"class": "Flagbearer", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	b.units_root.add_child(banner)
	brig.set_cell(Vector2i(9, 9))
	lord.set_cell(Vector2i(5, 6))
	check(not b.actions.inspire_targets(banner).has(lord), "Inspire reaches adjacent allies only")
	banner.learned.assign(["Muster"])
	check(b.actions.inspire_targets(banner).has(lord), "Muster: 2 tiles")
	banner.queue_free()
	check(Classes.get_data("Flagbearer").learn[10] == "Muster" and Classes.get_data("Wizard").skills.has("Mana Thrift"),
		"Flagbearers learn Muster; Wizards have Mana Thrift")


func test_buff_statuses() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Flow: a kill gives Flowing (+20 Avo), until the start of the unit's next phase.
	lord.personal_skills.assign(["Flow"])
	lord.dexterity = 100
	brig.hp = 1
	var foe := _spawn_enemy(Vector2i(9, 9))
	var avo := Combat.avoid(lord, foe, b.map, lord)
	await b.actions.do_combat(lord, brig)
	check(lord.statuses.has("Flowing"), "Flow: a kill gives Flowing")
	check(Statuses.count_down(lord).is_empty() and lord.statuses.has("Flowing"), "it doesn't count down")
	check_eq(Statuses.end_at_phase_start(lord), ["Flowing"] as Array[String], "it ends at the start of its next phase")
	lord.personal_skills.clear()
	# Buffs: immunity doesn't block them, and cures don't remove them.
	lord.personal_skills.assign(["Unstoppable"])
	check(Statuses.inflict(lord, "Flowing"), "an Unstoppable unit still gets buffs")
	check(not Statuses.inflict(lord, "Poison"), "but no Poison")
	lord.personal_skills.clear()
	Statuses.inflict(lord, "Poison")
	Statuses.cure(lord)
	check(lord.statuses.has("Flowing") and not lord.statuses.has("Poison"), "a cure-all spares buffs")
	check_eq(Combat.avoid(lord, foe, b.map, lord), avo + 20, "Flowing: +20 Avo")
	Statuses.cure(lord, "Flowing")
	# Crowd's Favor stacks: +2 STR and AGI each.
	var str_before := lord.combat_str()
	Statuses.inflict(lord, "Crowd's Favor")
	Statuses.inflict(lord, "Crowd's Favor")
	check_eq(lord.combat_str(), str_before + 4, "Crowd's Favor x2: +4 STR")
	Statuses.end_at_phase_start(lord)
	check(lord.status_stacks.is_empty() and lord.combat_str() == str_before, "the stacks go with it")


func test_hold_the_line() -> void:
	var banner := unit_named("Flagbearer")
	var lord := unit_named("Lord")
	isolate([lord, banner])
	banner.set_cell(Vector2i(3, 6))
	lord.set_cell(Vector2i(4, 6))
	Statuses.inflict(lord, "Poison")
	Statuses.inflict(lord, "Petrify")
	banner.learned.assign(["Hold the Line"])
	await b.actions.do_inspire(banner)
	check(not lord.statuses.has("Poison"), "Hold the Line cures Poison")
	check(lord.statuses.has("Petrify"), "but not Petrify")
	check(lord.statuses.has("Unbroken") and not Statuses.inflict(lord, "Sleep"), "and makes it Unbroken")
	banner.learned.clear()
	Statuses.cure(lord, "Petrify")
	Statuses.cure(lord, "Unbroken")


func test_fury_master_at_arms_and_loot() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Fury feeds strike() a Crit bonus: with +100, every hit crits.
	lord.dexterity = 100
	var crits := 0
	for i in 20:
		if Combat.strike(lord, brig, b.map, lord, 100).crit:
			crits += 1
	check_eq(crits, 20, "a strike's Crit bonus counts")
	check_eq(Classes.get_data("Berserker").learn[20], "Rampage", "Berserkers master Rampage")
	# Master at Arms: against an axe, the Vanguard takes up its sword (sword beats axe).
	var vanguard := Unit.create("Vanguard", Unit.Team.PLAYER, Vector2i(6, 7), {"class": "Vanguard",
		"items": ["Cheap Spear", "Cheap Sword", "Cheap Axe"], "hp": 30, "str": 8, "dex": 6, "agi": 4, "lck": 2,
		"def": 8})
	b.units_root.add_child(vanguard)
	brig.set_cell(Vector2i(6, 8))
	check_eq(Combat.triangle_weapon(vanguard, brig, b.map), {}, "no switch without the skill")
	vanguard.learned.assign(["Master at Arms"])
	check_eq(Combat.triangle_weapon(vanguard, brig, b.map).get("name", ""), "Cheap Sword", "it picks the sword")
	var f := Combat.forecast(brig, vanguard, b.map)
	check_eq(f.def.get("weapon", ""), "Cheap Sword", "the attacker's forecast shows the switch")
	check_eq(vanguard.weapon.name, "Cheap Spear", "but forecasting doesn't switch it")
	check_eq(f.def.triangle, 2, "and the sword's advantage, doubled by Triangle Adept")
	vanguard.queue_free()
	# Loot: a player's Loot ruins a village for gold.
	var village := {"type": "village", "cell": lord.cell, "state": "intact", "gold": 1000}
	b.map.objects.append(village)
	check(not b.actions.can_loot(lord), "a Lord can't loot")
	lord.personal_skills.assign(["Loot"])
	var gold: int = b.gold
	await b.actions.do_loot(lord)
	check_eq(village.state, "looted", "Loot ruins the village")
	check_eq(b.gold, gold + BattleActions.LOOT_GOLD, "for its loot gold, not its visit reward")
	b.map.objects.erase(village)
	lord.personal_skills.clear()
	for looter in ["Brute", "Corsair", "Swashbuckler", "Mariner", "Berserker", "Gladiator"]:
		check(Classes.get_data(looter).skills.has("Loot"), "%s: Loot" % looter)
	check_eq(Classes.get_data("Mariner").learn[20], "Harpoon", "Mariners master Harpoon")
	# Boarder: +20 Hit against a foe that gets DEF or Avo from its tile.
	var open_hit := Combat.hit_margin(lord, brig, b.map)
	lord.personal_skills.assign(["Boarder"])
	check_eq(Combat.hit_margin(lord, brig, b.map), open_hit, "Boarder: nothing against a foe in the open")
	b.map.set_terrain(brig.cell, "F")
	check_eq(Combat.hit_margin(lord, brig, b.map), open_hit - b.map.terrain_avoid(brig.cell) + 20,
		"+20 Hit against one in a forest")
	b.map.set_terrain(brig.cell, ".")
	lord.personal_skills.assign(["Harpoon"])
	lord.items.push_front(Items.make("Cheap Spear"))
	lord.set_class("Hoplite")
	check_eq(lord.max_range, 2, "Harpoon: an Cheap Spear reaches 2 tiles")
	lord.personal_skills.clear()


func test_bonus_actions() -> void:
	# Encore: once per turn, after Dancing, the Performer can Dance again.
	var dancer := unit_named("Dancer")
	var knight := unit_named("Knight")
	var cleric := unit_named("Cleric")
	clear_board([dancer, knight, cleric])
	dancer.set_cell(Vector2i(3, 6))
	knight.set_cell(Vector2i(4, 6))
	cleric.set_cell(Vector2i(2, 6))
	knight.has_acted = true
	cleric.has_acted = true
	dancer.learned.assign(["Encore"])
	b.cursor.cell = dancer.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Dance")
	await press(KEY_Z)
	check_eq(b.ui.menu_options, ["Dance", "Wait"] as Array[String], "Encore: the menu comes back with Dance")
	check(not dancer.has_acted, "the dancer's turn isn't over yet")
	await pick("Dance")
	await press(KEY_Z)
	check(not knight.has_acted and not cleric.has_acted, "both allies refreshed")
	check(dancer.has_acted, "then the turn ends: once per turn")
	dancer.learned.clear()
	check(Classes.get_data("Performer").learn[20] == "Encore" and Classes.get_data("Wizard").learn[20] == "Double Cast",
		"Performers master Encore, Wizards Double Cast")
	# Flourish: after casting it can attack, after attacking it can cast; once per turn.
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	if brig == null:
		brig = _spawn_enemy(Vector2i(2, 7))
	brig.set_cell(Vector2i(2, 7))
	cleric.has_acted = false
	cleric.learned.assign(["Flourish"])
	cleric.mp = cleric.max_mp
	knight.hp = 1
	knight.set_cell(Vector2i(2, 5))
	check(b.actions.can_attack_any(cleric), "the caster can attack the foe next to it")
	b.input.selected = cleric
	b.input.last_action = "spell"
	check(b.input._offer_bonus_action(), "Flourish: after casting, a bonus action")
	check_eq(b.ui.menu_options, ["Attack", "Wait"] as Array[String], "an attack")
	check(not b.input._offer_bonus_action(), "once per turn")
	cleric.bonus_used = false
	b.input.last_action = "attack"
	check(b.input._offer_bonus_action(), "after attacking, a bonus action too")
	check_eq(b.ui.menu_options, ["Magic", "Wait"] as Array[String], "a spell")
	cleric.bonus_used = false
	cleric.bonus_only = ""
	cleric.learned.clear()
	b.ui.hide_menu()
	check(Classes.get_data("Spellsword").learn[20] == "Flourish", "Spellswords master Flourish")



func test_leverage() -> void:
	# Leverage (Lancer, Lv 10): after a movement command, the unit can still attack.
	check_eq(Classes.get_data("Lancer").learn[10], "Leverage", "Lancers learn Leverage")
	check(BattleActions.command_is("shove", "movement") and BattleActions.command_is("rescue", "movement")
		and BattleActions.command_is("jump", "movement") and not BattleActions.command_is("dance", "movement")
		and not BattleActions.command_is("attack", "movement"), "movement commands are tagged as such")
	var lord := unit_named("Lord")
	var fighter := unit_named("Fighter")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, fighter, brig])
	await process_frame
	lord.set_cell(Vector2i(4, 6))
	fighter.set_cell(Vector2i(5, 6))
	brig.set_cell(Vector2i(4, 7))
	# Too tough to fall to a crit (HP is capped at max HP): the test reads it after.
	brig.max_hp = 80
	brig.hp = 80
	lord.learned.assign(["Leverage"])
	lord.bonus_used = true  # another bonus action this turn doesn't use Leverage up
	await open_menu_in_place(lord)
	await pick("Shove")
	await press(KEY_Z)
	check_eq(fighter.cell, Vector2i(6, 6), "the ally is shoved")
	check(not lord.has_acted, "Leverage: the turn goes on")
	check_eq(b.ui.menu_options, ["Attack", "Wait"] as Array[String], "with an attack")
	var hp := brig.hp
	await pick("Attack")
	await press(KEY_Z)  # the weapon
	await press(KEY_Z)  # the target
	for i in 600:
		if lord.has_acted or b.state == b.State.GAME_OVER:
			break
		await process_frame
	check(brig.hp < hp or lord.hp < lord.max_hp, "the attack is fought")
	check(lord.has_acted, "and then the turn ends")
	# Without a foe in reach, the movement command ends the turn as usual.
	lord.has_acted = false
	b.input.selected = lord
	b.input.last_action = "shove"
	brig.set_cell(Vector2i(9, 9))
	check(not b.input._offer_bonus_action(), "no attack to offer, no bonus action")
	b.input.last_action = "dance"
	brig.set_cell(Vector2i(4, 7))
	check(not b.input._offer_bonus_action(), "not after other commands")
	b.input.last_action = ""
	b.input.selected = null

func test_blood_magic() -> void:
	# Short on MP, a Blood Magic caster pays the rest in HP, but never its last HP.
	var cleric := unit_named("Cleric")
	check_eq(Classes.get_data("Occultist").learn[10], "Blood Magic", "Occultists learn Blood Magic at Lv 10")
	cleric.mp = 1
	cleric.hp = 10
	check(not Spells.can_afford(cleric, "Heal"), "without it, 1 MP can't pay for Heal (4)")
	cleric.personal_skills.assign(["Blood Magic"])
	check(Spells.can_afford(cleric, "Heal"), "with it, it can")
	cleric.spend_mp(4)
	check_eq([cleric.mp, cleric.hp], [0, 7], "1 MP and 3 HP")
	cleric.hp = 4
	check(not Spells.can_afford(cleric, "Heal"), "4 MP short with 4 HP left: too dear")
	cleric.personal_skills.clear()


func test_max_hp_weight_and_crit_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Max HP +5 raises max HP on top of the base; losing it caps current HP.
	var base := lord.max_hp
	lord.items.append(Items.make("Potion"))
	lord.learned.assign(["Max HP +5"])
	check_eq(lord.max_hp, base + 5, "Max HP +5")
	check_eq(lord.base_max_hp, base, "the base is untouched")
	lord.hp = lord.max_hp
	lord.learned.clear()
	check_eq(lord.hp, base, "HP never above max HP")
	# Level-ups and saves work on the base value.
	lord.learned.assign(["Max HP +5"])
	var copy := SaveGame.unit_from_dict(SaveGame.unit_to_dict(lord))
	check_eq(copy.max_hp, base + 5, "saved and restored with the bonus on top")
	check_eq(copy.base_max_hp, base, "and the same base")
	copy.free()
	# Brawn: weapons weigh 5 less.
	brig.items.assign([Items.make("Fine Axe")])
	brig.equip(0)
	brig.strength = 0
	var slow := Combat.attack_speed(brig)
	brig.personal_skills.assign(["Brawn"])
	check_eq(Combat.attack_speed(brig), mini(slow + 5, brig.combat_agi()), "Brawn: 5 less weight burden")
	# Impale: crit against mounted foes.
	brig.personal_skills.clear()
	lord.personal_skills.assign(["Impale"])
	brig.set_class("Jouster")
	brig.items.assign([Items.make("Cheap Spear")])
	brig.equip(0)
	var vs_horse: int = Combat.forecast(lord, brig, b.map).atk.crit
	lord.personal_skills.clear()
	check_eq(vs_horse, mini(Combat.forecast(lord, brig, b.map).atk.crit + 25, 100), "Impale: +25 Crit vs horses")
	# Class data: Chaplains pray, Monks learn Max MP +5.
	check_eq(Classes.get_data("Chaplain").learn[20], "Prayer", "Chaplain masters Prayer at Lv 20")
	# Lv 20 masteries.
	for mastery in [["Hoplite", "Discipline"], ["Huntsman", "Big Game"], ["Paviser", "Mantlet"],
			["Swashbuckler", "Celerity"], ["Phantom", "Pathfinder"]]:
		check_eq(Classes.get_data(mastery[0]).learn[20], mastery[1], "%s masters %s" % mastery)
	check(not Classes.get_data("Rogue").skills.has("Forester"), "the Tracker owns forests, not the Rogue")
	check_eq(Classes.get_data("Warder").learn[10], "Max MP +5", "Warder Lv 10: Max MP +5 (the Monk's until 2026-11-19)")
	check_eq(Classes.get_data("Monk").learn[10], "Serenity", "Monk Lv 10: Serenity")
	check(Classes.get_data("Vanguard").skills.has("Triangle Adept"), "Vanguard: Triangle Adept")


func test_mounted_class_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var lord_class := lord.unit_class
	for entry in [["Jouster", 10, "Charge"], ["Gallant", 10, "Dressage"], ["Charger", 10, "Battering"],
			["Outrider", 10, "Rough Rider"], ["Wayfarer", 10, "Luck +4"], ["Flier", 10, "Aloft"],
			["Pilgrim", 10, "Mirage"], ["Drakerider", 10, "Low Profile"], ["Chevalier", 20, "Gallop"],
			["Hussar", 20, "Full Tilt"], ["Cataphract", 20, "Barding"], ["Ravager", 20, "Cutthroat"],
			["Paladin", 20, "Holy Strike"], ["Spellknight", 20, "Duality"], ["Sagittary", 20, "Longshot"],
			["Harbinger", 20, "Lifetaker"]]:
		check_eq(Classes.get_data(entry[0]).learn.get(entry[1], ""), entry[2], "%s: Lv %d %s" % entry)
	for entry in [["Chevalier", "Escort"], ["Hussar", "Forced March"], ["Cataphract", "Brace"], ["Ravager", "Loot"],
			["Paladin", "Shared Blessing"], ["Spellknight", "Syphon"], ["Sagittary", "Far Shot"], ["Harbinger", "Dread"]]:
		check(Classes.get_data(entry[0]).skills.has(entry[1]), "%s: %s" % entry)
	# Dressage: indoor tiles cost a horse 1 (1.5 without); on foot, still 1.
	var floor_cell := Vector2i(5, 4)
	b.map.set_terrain(floor_cell, "_")
	ride(lord, "Rouncey", "Swordsman")
	check_eq(b.map.unit_cost(lord, floor_cell), 1.5, "a floor costs a horse 1.5")
	lord.learned.assign(["Dressage"])
	check_eq(b.map.unit_cost(lord, floor_cell), 1.0, "Dressage: 1")
	lord.dismount()
	check_eq(b.map.unit_cost(lord, floor_cell), 1.0, "on foot, nothing changes")
	b.map.set_terrain(floor_cell, ".")
	# Rough Rider: 0.9 on rough ground, stacking with other terrain skills.
	ride(lord, "Rouncey", "Swordsman")
	lord.learned.assign(["Rough Rider"])
	check_eq(b.map.unit_cost(lord, Vector2i(4, 5)), 3.6, "Rough Rider: a forest costs a horse 3.6")
	lord.learned.assign(["Rough Rider", "Forester"])
	check_eq(b.map.unit_cost(lord, Vector2i(4, 5)), 2.7, "and stacks with Forester")
	lord.learned.clear()
	lord.dismount()
	lord.set_class(lord_class)
	# Charge and Full Tilt: per tile moved this phase; a new phase starts at 0.
	lord.learned.assign(["Charge", "Full Tilt"])
	lord.tiles_moved = 4
	var mods := Skills.battle_mods(lord, brig, b.map, true)
	check(mods.hit == 12 and mods.crit == 8, "Charge +3 Hit, Full Tilt +2 Crit per tile")
	await lord.move_along([lord.cell, lord.cell + Vector2i(0, 1)] as Array[Vector2i])
	check_eq(lord.tiles_moved, 5, "moving counts its tiles")
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check_eq(lord.tiles_moved, 0, "a new phase starts the count again")
	lord.hp = lord.max_hp
	brig.hp = brig.max_hp
	lord.set_cell(Vector2i(5, 6))
	brig.set_cell(Vector2i(6, 6))
	lord.learned.clear()
	# Battering: weapon might x3 against breakable tiles.
	var plain_tile: int = b.actions.tile_damage(lord, Vector2i(-1, -1))
	lord.learned.assign(["Battering"])
	check_eq(b.actions.tile_damage(lord, Vector2i(-1, -1)), plain_tile + Weapons.mt(lord.weapon) * 2, "Battering: triple might on tiles")
	lord.learned.clear()
	# Aloft, Mirage, Low Profile: Avo where they apply.
	lord.learned.assign(["Aloft", "Mirage", "Low Profile"])
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 0, "no Avo on plains, against an axe")
	b.map.set_terrain(lord.cell, "S")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 15, "Mirage: +15 on sand")
	b.map.set_terrain(lord.cell, "L")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 15, "Aloft: +15 over a lake")
	b.map.set_terrain(lord.cell, "O")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 15, "and over the abyss")
	b.map.set_terrain(lord.cell, ".")
	brig.set_class("Archer")
	give_weapon(brig, "Cheap Bow")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 15, "Low Profile: +15 against a bow")
	brig.set_class("Brute")
	give_weapon(brig, "Cheap Axe")
	lord.learned.clear()
	# Escort: no rescue penalty.
	var dex := lord.combat_dex()
	lord.carrying = brig
	check_eq(lord.combat_dex(), floori(dex / 2.0), "carrying halves DEX")
	lord.learned.assign(["Escort"])
	check_eq(lord.combat_dex(), dex, "Escort: not with it")
	lord.carrying = null
	lord.learned.clear()
	# Brace: +4 DEF against mounted foes.
	lord.learned.assign(["Brace"])
	check_eq(Skills.battle_mods(lord, brig, b.map, false).def, 0, "Brace: nothing against a foot foe")
	ride(brig, "Rouncey", "Brute")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).def, 4, "+4 DEF against a mounted one")
	brig.dismount()
	brig.set_class("Brute")
	lord.learned.clear()
	# Cutthroat: +20 Crit only when the foe can't strike back.
	lord.learned.assign(["Cutthroat"])
	check_eq(Skills.battle_mods(lord, brig, b.map, true).crit, 0, "Cutthroat: nothing when it can counter")
	var kept := brig.items.duplicate()
	brig.items.clear()
	check_eq(Skills.battle_mods(lord, brig, b.map, true).crit, 20, "+20 Crit against an unarmed foe")
	check_eq(Skills.battle_mods(lord, brig, b.map, false).crit, 0, "never when it's the one attacked")
	brig.items = kept
	lord.learned.clear()
	# Dread: foes fighting it get -10 Hit, Crit and Crit avoid; Oblivious ones don't.
	lord.learned.assign(["Dread"])
	var weighed := Skills.battle_mods(brig, lord, b.map, true)
	check(weighed.hit == -10 and weighed.crit == -10 and weighed.crit_avo == -10, "Dread: -10 Hit, Crit and Crit avoid")
	brig.personal_skills.assign(["Oblivious"])
	check_eq(Skills.battle_mods(brig, lord, b.map, true).hit, 0, "not on an Oblivious foe")
	brig.personal_skills.clear()
	lord.learned.clear()
	# Holy Strike: the lower of DEF and magic defense (current MP).
	brig.defense = 10
	brig.mp = 0
	var plain_dmg := Combat.damage(lord, brig, b.map)
	lord.learned.assign(["Holy Strike"])
	check_eq(Combat.damage(lord, brig, b.map), plain_dmg + brig.combat_def(), "Holy Strike: against 0 magic defense")
	lord.learned.clear()
	brig.defense = 3
	# Duality: on a proc, weapon strikes add half INT, spells half STR.
	lord.intelligence = 10
	lord.strength = 8
	lord.dexterity = 100
	brig.personal_skills.assign(["Crit Ward"])
	lord.learned.assign(["Duality"])
	var weapon_strike := Combat.strike(lord, brig, b.map)
	check_eq(weapon_strike.dmg, Combat.damage(lord, brig, b.map) + 5, "Duality: a weapon strike adds half its INT")
	lord.spells.assign(["Ember"])
	var fire := Spells.get_spell("Ember")
	var spell_strike := Combat.spell_strike(lord, brig, fire, b.map)
	check(spell_strike.hit, "the spell lands")
	check_eq(spell_strike.dmg, Combat.spell_damage(lord, brig, fire, b.map) + 4, "a spell adds half its STR")
	lord.spells.clear()
	lord.learned.clear()
	brig.personal_skills.clear()
	# Longshot: +1 max range for ranged attacks on its own phase, not on the foe's.
	lord.learned.assign(["Longshot"])
	give_weapon(lord, "Cheap Knife")
	check_eq(lord.max_range, 3, "Longshot: a Knife reaches 3 on its phase")
	b.phases.phase_side = Unit.Team.ENEMY
	check_eq(lord.max_range, 2, "but counters at 2")
	check_eq(Skills.as_own_phase(lord, func() -> int: return lord.max_range), 3, "its threat shows 3")
	b.phases.phase_side = Unit.Team.PLAYER
	give_weapon(lord, "Cheap Sword")
	check_eq(lord.max_range, 1, "nothing for a melee weapon")
	lord.learned.clear()
	# Lifetaker: on either phase now.
	lord.learned.assign(["Lifetaker"])
	check(not Skills.after_combat(lord, brig, b.map, false, true).is_empty(), "Lifetaker: also defending")
	lord.learned.clear()
	# Forced March: Waiting gives +2 MOV until the end of its next turn.
	lord.learned.assign(["Forced March"])
	var mov := lord.mov
	b.actions.rest(lord)
	check(lord.statuses.has("Marching") and lord.mov == mov + 2, "Forced March: +2 MOV")
	lord.learned.clear()
	lord.statuses.erase("Marching")
	# Syphon: 1 MP per 2 damage its weapon dealt in the fight.
	lord.base_max_mp = 20
	lord.mp = 0
	brig.base_max_hp = 99
	brig.hp = 99
	lord.learned.assign(["Syphon"])
	await b.actions.do_combat(lord, brig)
	check(brig.hp < 99, "the Lord hits")
	check_eq(lord.mp, mini(floori((99 - brig.hp) / 2.0), 20), "Syphon: MP for half the damage dealt")
	lord.learned.clear()


func test_shared_blessing_and_gallop() -> void:
	var lord := unit_named("Lord")
	var cleric := Unit.create("Cleric", Unit.Team.PLAYER, Vector2i(4, 3), {"class": "Monk", "items": [],
		"spells": ["Heal"], "hp": 20, "str": 1, "int": 5, "dex": 5, "agi": 5, "lck": 5, "def": 1, "mp": 20})
	b.units_root.add_child(cleric)
	clear_board([lord, cleric])
	lord.set_cell(Vector2i(4, 2))
	lord.hp = 1
	cleric.hp = 10
	cleric.personal_skills.assign(["Shared Blessing"])
	var amount := Spells.heal_amount(cleric, Spells.get_spell("Heal"), lord)
	await b.actions.cast_heal(cleric, lord, "Heal")
	check_eq(lord.hp, 1 + amount, "the ally is healed")
	check_eq(cleric.hp, mini(10 + amount, cleric.max_hp), "Shared Blessing: and the caster as much")
	cleric.queue_free()
	# Gallop: the Canto move has its full MOV.
	lord.hp = 5
	lord.personal_skills.assign(["Canto", "Gallop"])
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_RIGHT)
	await press(KEY_Z)  # move 1 tile
	await pick("Items")
	await pick("Potion  3")
	await pick("Use")
	check(b.input.canto_move, "a Canto move")
	check_eq(b.input.move_budget, float(lord.mov), "Gallop: with its full MOV")


func test_other_mounted_family_skills() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	for entry in [["Packrunner", 10, "Pack Hunter"], ["Alpha", 20, "Feast"], ["Whitewing", 20, "Skydance"],
			["Skysinger", 20, "Heavenly Casting"], ["Dragoon", 20, "Rend"], ["Scaleknight", 20, "Tail Slam"],
			["Magus", 20, "Mana Burn"], ["Faris", 20, "Divine Protection"], ["Stormer", 20, "Raking Talons"],
			["Reaper", 20, "Death's Toll"]]:
		check_eq(Classes.get_data(entry[0]).learn.get(entry[1], ""), entry[2], "%s: Lv %d %s" % entry)
	for entry in [["Alpha", "Pragmatist"], ["Whitewing", "From Above"], ["Skysinger", "Skysong"],
			["Dragoon", "Wyrmbane"], ["Scaleknight", "Ironscale"], ["Magus", "Mana Flow"], ["Faris", "Sacred Blade"],
			["Stormer", "Dogfighter"], ["Reaper", "Reap"]]:
		check(Classes.get_data(entry[0]).skills.has(entry[1]), "%s: %s" % entry)
	# Pack Hunter: +10 Hit and Avo with an ally next to it.
	lord.learned.assign(["Pack Hunter"])
	check_eq(Skills.battle_mods(lord, brig, b.map, true).hit, 0, "Pack Hunter: nothing alone")
	var ally := Unit.create("Ally", Unit.Team.PLAYER, lord.cell + Vector2i(0, 1), {"class": "Footman",
		"items": ["Cheap Spear"], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3})
	b.units_root.add_child(ally)
	var mods := Skills.battle_mods(lord, brig, b.map, true)
	check(mods.hit == 10 and mods.avo == 10, "+10 Hit and Avo with an ally next to it")
	ally.queue_free()
	await process_frame
	lord.learned.clear()
	# From Above: no terrain DEF or Avo for its target.
	b.map.set_terrain(brig.cell, "F")
	var covered_dmg := Combat.damage(lord, brig, b.map)
	var covered_hit := Combat.hit_margin(lord, brig, b.map)
	lord.learned.assign(["From Above"])
	check_eq(Combat.damage(lord, brig, b.map), covered_dmg + b.map.terrain_def(brig.cell), "From Above: no forest DEF")
	check_eq(Combat.hit_margin(lord, brig, b.map), covered_hit + b.map.terrain_avoid(brig.cell), "nor forest Avo")
	var fire := Spells.get_spell("Ember")
	lord.learned.clear()
	var spell_covered := Combat.spell_damage(lord, brig, fire, b.map)
	lord.learned.assign(["From Above"])
	check_eq(Combat.spell_damage(lord, brig, fire, b.map), spell_covered + b.map.terrain_def(brig.cell), "spells too")
	b.map.set_terrain(brig.cell, ".")
	lord.learned.clear()
	# Skydance: +30 Avo against foes with less AGI.
	lord.learned.assign(["Skydance"])
	lord.agility = 10
	brig.agility = 15
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 0, "Skydance: nothing against a faster foe")
	brig.agility = 2
	check_eq(Skills.battle_mods(lord, brig, b.map, false).avo, 30, "+30 Avo against a slower one")
	lord.learned.clear()
	# Heavenly Casting: no counters to its spells, but its weapon attacks are countered.
	lord.learned.assign(["Heavenly Casting"])
	check(Combat.can_counter(lord, brig, b.map), "Heavenly Casting: weapon attacks are countered")
	check(not Combat.can_counter(lord, brig, b.map, true), "spells aren't")
	check(not Combat.spell_forecast(lord, brig, fire, b.map).can_counter, "and the forecast says so")
	lord.learned.clear()
	# Rend and Ironscale.
	brig.defense = 8
	var plain := Combat.damage(lord, brig, b.map)
	lord.learned.assign(["Rend"])
	check_eq(Combat.damage(lord, brig, b.map), plain + 2, "Rend: a quarter of 8 DEF ignored")
	lord.learned.clear()
	brig.personal_skills.assign(["Ironscale"])
	check_eq(Combat.damage(lord, brig, b.map), maxi(plain - 2, 0), "Ironscale: 2 less from a weapon strike")
	brig.personal_skills.clear()
	brig.defense = 3
	# Tail Slam: DEF% chance to add half its DEF.
	lord.defense = 100
	lord.dexterity = 100
	brig.personal_skills.assign(["Crit Ward"])
	lord.learned.assign(["Tail Slam"])
	check_eq(Combat.strike(lord, brig, b.map).dmg, Combat.damage(lord, brig, b.map) + 50, "Tail Slam: + half its DEF")
	lord.learned.clear()
	lord.defense = 5
	# Divine Protection: LCK% chance to take nothing from a weapon strike.
	lord.luck = 100
	lord.learned.assign(["Divine Protection"])
	var guarded := Combat.strike(brig, lord, b.map)
	check(not guarded.hit or guarded.dmg == 0, "Divine Protection: no damage")
	lord.learned.clear()
	# Death's Toll: DEX/4% chance to kill outright.
	lord.dexterity = 400
	lord.learned.assign(["Death's Toll"])
	check_eq(Combat.strike(lord, brig, b.map).dmg, brig.hp, "Death's Toll: the hit kills")
	brig.is_boss = true
	check(Combat.strike(lord, brig, b.map).dmg < brig.hp, "but not a boss")
	brig.is_boss = false
	lord.learned.clear()
	lord.dexterity = 100
	brig.personal_skills.clear()
	# Feast: DEX% chance to heal by the damage dealt.
	lord.learned.assign(["Feast"])
	lord.hp = 1
	var feast := Combat.strike(lord, brig, b.map)
	check(feast.heal > 0, "Feast: heals on a hit")
	lord.hp = lord.max_hp
	lord.learned.clear()
	# Sacred Blade: its weapon counts as Light, so the undead are weak to it.
	brig.tags.append("undead")
	check(not Combat.is_weak(brig, lord.weapon, lord), "a plain sword: no weakness")
	lord.learned.assign(["Sacred Blade"])
	check(Combat.is_weak(brig, lord.weapon, lord), "Sacred Blade: the undead are weak to it")
	check_eq(Combat.multiplier(lord.weapon, brig, lord), Combat.WEAK_MULTIPLIER, "might x2")
	brig.tags.erase("undead")
	lord.learned.clear()
	# Dogfighter and Reap.
	lord.learned.assign(["Dogfighter", "Reap"])
	check_eq(Skills.battle_mods(lord, brig, b.map, true).hit, 0, "Dogfighter: nothing against a ground foe")
	brig.tags.append("flying")
	check_eq(Skills.battle_mods(lord, brig, b.map, true).hit, 15, "+15 Hit against a flier")
	brig.tags.erase("flying")
	brig.hp = floori(brig.max_hp / 2.0)
	check_eq(Skills.battle_mods(lord, brig, b.map, true).crit, 15, "Reap: +15 Crit at half HP")
	brig.hp = brig.max_hp
	lord.learned.clear()
	# Raking Talons: when it attacks and doesn't double, each strike hits twice.
	lord.agility = 0
	brig.agility = 0
	brig.strength = 20  # no weight burden, so nobody doubles
	lord.strength = 20
	lord.learned.assign(["Raking Talons"])
	var order := Combat.strike_order(lord, brig, b.map)
	check_eq(order.filter(func(p): return p[0] == lord).size(), 2, "Raking Talons: two hits on one strike")
	check(Combat.forecast(lord, brig, b.map).atk.brave, "the forecast shows it")
	check_eq(Combat.strike_order(brig, lord, b.map).filter(func(p): return p[0] == lord).size(), 1,
		"not when it's the one attacked")
	lord.agility = 30
	check_eq(Combat.strike_order(lord, brig, b.map).filter(func(p): return p[0] == lord).size(), 2,
		"nor when it doubles (two strikes, once each)")
	lord.learned.clear()
	# Mana Burn: MP from the target for half the damage dealt.
	lord.base_max_mp = 20
	lord.mp = 0
	brig.base_max_mp = 20
	brig.mp = 20
	brig.base_max_hp = 99
	brig.hp = 99
	lord.learned.assign(["Mana Burn"])
	var dealt: Array[Unit] = []
	var burn_hit := {"hit": true, "crit": false, "dmg": 10, "heal": 0, "procs": []}
	b.actions._apply_strike(lord, brig, burn_hit, dealt)
	check(lord.mp == 5 and brig.mp == 15, "Mana Burn: 5 MP from a 10-damage hit")
	lord.learned.clear()


func test_skysong() -> void:
	var lord := unit_named("Lord")
	lord.personal_skills.assign(["Skysong"])
	lord.intelligence = 4
	lord.hp = 1
	await b.phases.heal_on_tiles(Unit.Team.PLAYER)
	check_eq(lord.hp, 1 + lord.combat_int() + ceili(lord.max_hp * b.map.terrain_heal(lord.cell)),
		"Skysong: HP equal to its INT at the start of its phase")
	lord.personal_skills.clear()
