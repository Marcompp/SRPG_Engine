extends "res://tests/test_base.gd"
## Mounts: species, mounted classes and their families, the stat formula, rider rules,
## mount EXP, Loyal, the stable, promotion and branches, and old saves.


func test_mounted_classes_and_stats() -> void:
	var lord := unit_named("Lord")  # a Swordsman
	var base_hp := lord.max_hp
	lord.strength = 9
	var horse := Mounts.generate("Rouncey", 1, {"name": "Bayard"})
	lord.mount_up(horse)
	check_eq(lord.unit_class, "Gallant", "a Swordsman on a horse is an Gallant")
	check_eq(lord.foot_class(), "Swordsman", "and remembers its foot class")
	check(lord.is_mounted() and lord.move_type == "horse", "rides as a horse")
	check(lord.tags.has("horse"), "and counts as one (Pikes)")
	check_eq(lord.mov, 7, "MOV comes from the mount")
	check_eq(lord.combat_str(), 4 + horse.stats.str, "STR: rider 9 / 2 + mount")
	check_eq(lord.max_hp, base_hp, "HP stays the rider's own")
	check(Skills.has(lord, "Canto"), "mounted classes have Canto")
	var back := lord.dismount()
	check_eq(back.name, "Bayard", "dismounting hands back the mount")
	check(lord.unit_class == "Swordsman" and lord.mov == 5 and lord.combat_str() == 9, "back on foot")
	# Pegasi: their own class line, flying, female spear users only.
	var knight := unit_named("Fighter")  # an Axeman
	ride(knight, "Pegasus", "Footman")
	check_eq(knight.unit_class, "Flier", "a Footman on a pegasus is a Flier")
	check(knight.move_type == "flying" and knight.tags.has("flying") and not knight.tags.has("horse"),
		"the species decides movement and tags")
	ride(knight, "Rouncey", "Footman")
	check_eq(knight.unit_class, "Jouster", "and on a horse, a Jouster")
	# Innate skills: the mounted class's, not the foot class's (a mounted Swordsmaster
	# is a Chevalier, without the Swordsmaster's Crit).
	var rogue := unit_named("Archer")
	rogue.set_class("Rogue")
	rogue.mount_up(Mounts.generate("Rouncey", 1, {"skills": ["Loyal"]}))
	check(not Skills.has(rogue, "Steal") and not Skills.has(rogue, "Lockpick"), "a mounted Rogue doesn't steal")
	check(Skills.has(rogue, "Canto") and Skills.has(rogue, "Loyal"), "the mounted class's and the mount's skills count")
	rogue.dismount()
	check(Skills.has(rogue, "Steal"), "back on foot, it steals again")
	var tracker := Unit.create("Tracker", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Tracker", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "mov": 5})
	tracker.mount_up(Mounts.generate("Rouncey", 1))
	check(not Skills.has(tracker, "Forester"), "and a mounted Tracker isn't a Forester")
	tracker.free()


func test_status_screen_mount_page() -> void:
	var lord := unit_named("Lord")
	var screen: StatusScreen = b.ui.status_screen
	b.ui.show_status(lord)
	check(not screen.pages().has("Mount"), "no Mount page on foot")
	b.ui.hide_status()
	lord.mount_up(Mounts.generate("Rouncey", 3, {"name": "Bayard", "skills": ["Loyal"]}))
	b.ui.show_status(lord)
	check_eq(screen.pages(), ["Stats", "Items", "Skills", "Mount", "Bio", "Map"] as Array[String], "riders get a Mount page")
	screen.page = screen.pages().find("Mount")
	screen.change_page(0)
	var texts := _texts(screen)
	for expected in ["Bayard", "Lv 3", str(lord.mount.stats.agi), "Loyal"]:
		check(texts.has(expected), "Mount page shows '%s'" % expected)
	check(texts.has("H"), "a framed space for the mount's picture (the species' initial for now)")
	# Up/Down to a unit on foot falls back to a page it has; back to a rider keeps Mount.
	var archer := unit_named("Archer")
	screen.show_unit(archer)
	check(screen.page < screen.page_count(), "a unit on foot lands on a page it has")
	screen.page = 3
	screen.show_unit(lord)
	check_eq(screen.pages()[screen.page], "Bio", "the page is kept by name, not index")
	b.ui.hide_status()
	# Enemies: no Bio, but Mount when riding.
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	ride(brig, "Rouncey", "Axeman")
	b.ui.show_status(brig)
	check_eq(screen.pages(), ["Stats", "Items", "Skills", "Mount", "Map"] as Array[String], "mounted enemy pages")
	b.ui.hide_status()


func test_who_can_ride() -> void:
	check(Mounts.ride_problem({"class": "Guard", "race": "Human", "gender": "male"}, "Rouncey") != "", "heavy armor can't ride")
	check(Mounts.ride_problem({"class": "Swordsman", "race": "Human", "gender": "female"}, "Pegasus") != "", "pegasi take spear users only")
	check(Mounts.ride_problem({"class": "Footman", "race": "Human", "gender": "female"}, "Drake") != "", "drakes take axe users only")
	check(Mounts.ride_problem({"class": "Galley", "race": "Human", "gender": "male"}, "Rouncey") != "", "ships don't ride")
	check(Mounts.ride_problem({"class": "Footman", "race": "Ghost", "gender": "male"}, "Rouncey") != "", "spirits don't ride")
	check(Mounts.ride_problem({"class": "Footman", "race": "Centaur", "gender": "male"}, "Rouncey") != "", "Centaurs don't ride")
	check(Mounts.ride_problem({"class": "Footman", "race": "Naga", "gender": "male"}, "Rouncey") != "", "races banned from mounted classes")
	var why := Mounts.ride_problem({"class": "Footman", "race": "Human", "gender": "male"}, "Pegasus")
	check(why.contains("female"), "pegasi say why they refuse: %s" % why)
	check_eq(Mounts.ride_problem({"class": "Footman", "race": "Human", "gender": "female"}, "Pegasus"), "", "a female Footman can")
	check_eq(Mounts.ride_problem({"class": "Mage", "race": "Elf", "gender": "male"}, "Rouncey"), "", "casters can ride")
	check(Mounts.ride_problem({"class": "Farmhand", "race": "Human", "gender": "female"}, "Pegasus") != "", "trainees ride nothing")
	# Class lines: every line names a mounted class; mounted classes promote into
	# mounted classes; a tier 1 target is tier 1 unless the line is for promoted riders.
	for species: String in Mounts.SPECIES:
		for weapon: String in Mounts.species_data(species).line:
			var target: String = Mounts.species_data(species).line[weapon]
			check(Classes.DATA.has(target) and Classes.get_data(target).weapons.has(weapon),
				"%s: %s riders become %s, which wields it" % [species, weapon, target])
	for id: String in Classes.DATA:
		for p: String in Classes.promotions(id):
			if Classes.is_trainee(id):
				check(not Classes.get_data(p).get("promoted", false) and not Classes.is_mounted(p),
					"%s -> %s: a trainee promotes into tier 1 on foot" % [id, p])
			else:
				check(Classes.get_data(p).get("promoted", false) and Classes.is_mounted(p) == Classes.is_mounted(id),
					"%s -> %s: a promoted class, mounted like it" % [id, p])


func test_families_and_variants() -> void:
	var hippogryph := Mounts.species_data("Hippogryph")
	check_eq(hippogryph.family, "Gryphon", "a variant names its family")
	check_eq(hippogryph.tags, ["flying", "beast", "horse"], "its tags add to the family's")
	check_eq(hippogryph.base.str, Mounts.species_data("Gryphon").base.str - 1, "its stats adjust the family's")
	check_eq(hippogryph.line, Mounts.FAMILIES.Gryphon.line, "the rest is inherited")
	check(Array(Mounts.species_data("Rouncey").skills).has("Canto"), "Canto comes from the family")
	check(not Array(Mounts.species_data("Warg").get("skills", [])).has("Canto"), "Beasts have none")
	check_eq(Mounts.species_data("Pegasus").riders.refuse_tags, Mounts.DEFAULT_REFUSED, "default refused tags")
	check(Mounts.species_data("Bear").riders.tier == "promoted" and Mounts.species_data("Bear").riders.refuse_tags.size() > 0,
		"a variant's rider rules merge per rule")
	# Gender: 50/50 unless the species says otherwise.
	var genders := {}
	for i in 60:
		genders[Mounts.generate("Rouncey").gender] = true
	check(genders.has("male") and genders.has("female") and genders.size() == 2, "horses are male or female")
	check_eq(Races.pick_gender({"none": 1}), "none", "a ratio with one gender always gives it")


func test_horse_breeds() -> void:
	var breeds := Mounts.SPECIES.keys().filter(func(s: String) -> bool: return Mounts.family(s) == "Horse")
	check_eq(breeds.size(), 14, "fourteen horse breeds")
	check(not Mounts.SPECIES.has("Horse") and Mounts.family_species("Horse") == "Rouncey",
		"no breed is just \"Horse\": the Rouncey stands for the family")
	var rouncey := Mounts.species_data("Rouncey")
	check_eq([rouncey.base, rouncey.growths], [Mounts.FAMILIES.Horse.base, Mounts.FAMILIES.Horse.growths],
		"the Rouncey is the family as it is")
	for breed: String in breeds:
		var data := Mounts.species_data(breed)
		check_eq([data.line, data.move, data.mov, data.skills], [rouncey.line, rouncey.move, rouncey.mov, rouncey.skills],
			breed + ": same classes, movement and skills as any horse")
		check_eq(Mounts.cap(breed, "lck"), Mounts.cap("Rouncey", "lck"), breed + ": the same LCK cap")
		for s in Mounts.STATS + Mounts.POOLS:
			check(data.base[s] >= 0, "%s: no negative base %s" % [breed, s])
	check(Mounts.species_data("Destrier").base.str > rouncey.base.str, "Destriers start stronger")
	check_eq([Mounts.cap("Donkey", "int"), Mounts.cap("Zebra", "int"), Mounts.cap("Zonkey", "int"), Mounts.cap("Mule", "int"),
		Mounts.cap("Zorse", "int")], [5, 6, 6, 8, 8], "donkeys, zebras and their crosses are hardly magical")
	var hp: Array = breeds.map(func(s: String) -> int: return Mounts.species_data(s).base.hp)
	check_eq(Mounts.species_data("Donkey").base.hp, hp.max(), "the donkey has the most HP")
	for i in 20:
		check_eq(Mounts.generate("Gelding").gender, "male", "geldings are male")
	check(Ranch.price(Mounts.generate("Donkey")) < Ranch.price(Mounts.generate("Rouncey"))
		and Ranch.price(Mounts.generate("Rouncey")) < Ranch.price(Mounts.generate("Destrier")), "priced by breed")


func test_mount_hp_and_mp() -> void:
	var neutral := {"aptitude": {}, "talent": 0, "potential": 0}
	var horse := Mounts.generate("Rouncey", 1, {"traits": neutral})
	check_eq([horse.stats.hp, horse.stats.mp], [20, 0], "a steed's own HP and MP")
	check_eq(Mounts.cap("Rouncey", "hp"), Classes.DEFAULT_CAPS.hp, "capped as units are")
	var lord := unit_named("Lord")
	var hp := lord.max_hp
	lord.mount_up(Mounts.generate("Donkey", 5))
	check_eq(lord.max_hp, hp, "they don't add to the rider's")
	lord.dismount()
	horse.growths.hp = 100
	horse.growths.mp = 0
	Mounts.gain_exp(horse, Mounts.EXP_PER_LEVEL)
	check_eq([horse.stats.hp, horse.stats.mp], [21, 0], "they grow on level-ups")
	var old := {"species": "Horse", "level": 3, "stats": {"str": 2}, "growths": {"str": 40}, "colors": {}}
	SaveGame.migrate_mount(old)
	check_eq([old.species, old.stats.hp, old.growths.hp], ["Rouncey", Mounts.average_stat("Rouncey", "hp", 3), 60],
		"an old Horse is a Rouncey, with its average HP for its level")
	check_eq(old.traits, neutral, "and unremarkable traits")


func test_individual_steeds() -> void:
	seed(7)
	var neutral := {"aptitude": {}, "talent": 0, "potential": 0}
	var plain := Mounts.generate("Rouncey", 1, {"traits": neutral})
	check_eq([plain.stats.str, plain.growths.str], [2, 40], "neutral traits: the breed's own values")
	# Aptitude: +/-1 base and +/-5 growth a point; HP, MP and LCK count double.
	var gifted := {"aptitude": {"str": 2, "lck": 1, "hp": -1}}
	var m := Mounts.generate("Rouncey", 1, {"traits": gifted})
	check_eq([m.stats.str, m.growths.str], [4, 50], "a gifted stat")
	check_eq([m.stats.lck, m.growths.lck], [3, 40], "LCK counts double")
	check_eq([m.stats.hp, m.growths.hp], [18, 50], "and so does HP")
	# Talent: every base, at +/-2 only. Potential: every growth, 5 a point. Apart.
	var gifted_now := Mounts.generate("Rouncey", 1, {"traits": {"talent": 2}})
	check_eq([gifted_now.stats.str, gifted_now.growths.str, gifted_now.stats.hp], [3, 40, 22], "talent: bases only")
	var a_bit := Mounts.generate("Rouncey", 1, {"traits": {"talent": 1}})
	check_eq(a_bit.stats.str, 2, "a little talent changes nothing")
	var promising := Mounts.generate("Rouncey", 1, {"traits": {"potential": -1}})
	check_eq([promising.stats.str, promising.growths.str, promising.growths.hp], [2, 35, 50], "potential: growths only")
	# Floors: a 0 base stays 0, a 0 growth only rises (by half), nothing else under 1.
	var magic := Mounts.generate("Donkey", 1, {"traits": {"aptitude": {"int": 2, "mp": 2}}})
	check_eq([magic.stats.int, magic.growths.int, magic.stats.mp, magic.growths.mp], [0, 5, 0, 10],
		"a donkey's zero INT and MP: bases stay, growths rise by half")
	var dull := Mounts.generate("Donkey", 1, {"traits": {"aptitude": {"int": -2, "dex": -2, "lck": -2}, "talent": 2, "potential": -2}})
	check_eq([dull.growths.int, dull.stats.dex, dull.growths.dex, dull.stats.lck], [0, 0, 1, 1],
		"and never fall below 0; nothing else below 1")
	var strong := Mounts.generate("Zebra", 1, {"traits": {"aptitude": {"str": 2}, "talent": 2}})
	check_eq(strong.stats.str, 8, "a strong early bloomer")
	Campaign.overrides = {"mount_cap": 5}
	strong = Mounts.generate("Zebra", 1, {"traits": strong.traits})
	check_eq(strong.stats.str, 7, "bases within the caps")
	Campaign.overrides = {}
	# Rolled traits and levels: individuals.
	var traits := Mounts.roll_traits()
	check(traits.aptitude.keys().size() == 8 and traits.aptitude.values().all(func(v): return v >= -2 and v <= 2),
		"an aptitude per stat, -2 to +2")
	var looks := {}
	var zeros := 0
	for i in 90:
		var t := Mounts.roll_traits()
		zeros += t.aptitude.values().count(0)
		looks[str(Mounts.generate("Rouncey", 5, {"traits": neutral}).stats)] = true
	check(zeros > 90 * 8 / 4 and zeros < 90 * 8 / 2, "average is the most common (about a third)")
	check(looks.size() > 10, "each level is rolled, so same-trait steeds differ")
	check_eq(Mounts.generate("Rouncey", 5, {"stats": {"str": 9}}).stats.str, 9, "a roster's stats are kept")
	# Personality.
	check_eq(Mounts.personality({"traits": {"aptitude": {"dex": -2, "agi": 1, "str": 1, "def": 1}, "talent": -1, "potential": 2}}),
		"Late bloomer, very stubborn, aggressive", "the grade, then the strongest aptitudes")
	check_eq(Mounts.personality({"traits": {"aptitude": {"mp": -2, "agi": 1}, "talent": 1, "potential": 0}}), "Energetic",
		"words only where there are any: a little talent alone isn't a grade")
	check_eq(Mounts.personality({"traits": {"talent": 1, "potential": 1}}), "Prodigy", "but a little of both is")
	check_eq(Mounts.personality({"traits": {"talent": 2, "potential": -1}}), "Early bloomer", "talent over potential")
	check_eq(Mounts.personality({"traits": {"talent": 0, "potential": -2}}), "Set in its ways", "no potential")
	check_eq(Mounts.personality({"traits": neutral}), "", "an unremarkable steed")


func test_mount_exp_shows() -> void:
	var lord: Unit = (await _duel())[0]
	lord.mount_up(Mounts.generate("Rouncey", 1, {"name": "Bayard"}))
	lord.exp_points = 10
	lord.mount.exp = 90
	var stats: Dictionary = lord.mount.stats.duplicate()
	var done := [false]
	var run := func():
		await b.actions.gain_exp(lord, 20, 30)
		done[0] = true
	run.call()  # shows the bars before its first wait
	check(b.ui._exp.visible and b.ui._mount_exp_bar.is_visible_in_tree(), "the mount's EXP bar shows under the rider's")
	check_eq((b.ui._mount_exp_row[0] as Label).text, "Bayard", "with its name")
	while not b.ui._level_up.visible:
		await process_frame
	check_eq(b.ui._level_title.text, "Bayard  Level Up!  Lv 2", "the mount gets a level-up window")
	check(not b.ui._level_rows.hp[0].visible and not b.ui._level_rows.mp[0].visible, "without HP or MP")
	check_eq(b.ui._level_rows.str[1].text, str(stats.str), "showing its stats from before")
	while b.ui._level_up.visible:
		await process_frame
	while not done[0]:
		await process_frame
	check_eq([lord.mount.level, lord.mount.exp], [2, 20], "the mount earned its EXP")
	check(lord.exp_points > 10, "and so did the rider")
	check(not b.ui._exp.visible, "the EXP window closes when it's done")
	# A capped rider shows only the mount's bar.
	lord.level = Experience.LEVEL_CAP
	b.ui.show_exp(lord)
	check(not b.ui._exp_bar.visible and b.ui._mount_exp_bar.visible, "a capped rider: only the mount's bar")
	b.ui.hide_exp()
	# The rider's own window still shows HP and MP.
	b.ui.show_level_up(lord, {"hp": 1, "mp": 1, "str": 1, "int": 1, "dex": 1, "lck": 1, "agi": 1, "def": 1}, {})
	check(b.ui._level_rows.hp[0].visible, "the rider's window has HP again")
	while b.ui._level_up.visible:
		await process_frame


func test_mount_exp_and_loyal() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	lord.mount_up(Mounts.generate("Rouncey", 1, {"name": "Bayard", "skills": ["Loyal"]}))
	lord.mount.exp = 90
	await b.actions.gain_exp(lord, 30, 15)
	check_eq(lord.mount.level, 2, "the mount levels up from its own EXP")
	check_eq(lord.mount.exp, 5, "leftover mount EXP")
	# Mount EXP is worked out on its own: a young horse under a veteran gains a lot,
	# the veteran little.
	var foe := _spawn_enemy(Vector2i(14, 8))
	foe.level = 10
	lord.level = 18
	var young := Mounts.generate("Rouncey", 1)
	check(Experience.mount_combat_exp(young, foe, true, true) > Experience.combat_exp(lord, foe, true, true) * 5,
		"the Lv 1 horse gains far more than its Lv 18 rider")
	var old := Mounts.generate("Rouncey", 10)
	check(Experience.mount_combat_exp(old, foe, true, true) < Experience.mount_combat_exp(young, foe, true, true),
		"and an old mount less than a young one")
	lord.level = 1
	# Loyal: the mount takes the fatal blow.
	var dealt: Array[Unit] = []
	lord.hp = 5
	b.actions._apply_strike(brig, lord, {"hit": true, "crit": false, "dmg": 50}, dealt)
	check_eq(lord.hp, 1, "the rider survives at 1 HP")
	check(lord.mount.is_empty() and lord.unit_class == "Swordsman", "on foot")
	check(Text.render(lord.biography[-1]).begins_with("Lost Bayard"), "biography entry")
	b.actions._apply_strike(brig, lord, {"hit": true, "crit": false, "dmg": 50}, dealt)
	check(lord.hp <= 0, "only once: no mount left to save it")
	# Enemy mounts from rosters scale with the rider's level.
	var nomad := Unit.create("Outrider", Unit.Team.ENEMY, Vector2i.ZERO, {"class": "Archer", "items": ["Cheap Bow"],
		"lv": 8, "hp": 20, "str": 6, "dex": 6, "agi": 6, "lck": 2, "def": 4, "mov": 5, "mount": {"species": "Rouncey"}})
	check_eq(nomad.mount.level, 4, "level 8 rider, level 4 horse")
	check_eq(nomad.unit_class, "Outrider", "an Archer on a horse is a Outrider")
	nomad.free()


func test_inseparable() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	lord.mount_up(Mounts.generate("Rouncey", 1, {"name": "Bayard", "skills": ["Loyal"]}))
	check(Skills.has(lord, "Loyal") and Skills.excluded(lord, "Inseparable"), "Loyal: Inseparable can't be given")
	lord.personal_skills.append("Inseparable")
	check(Skills.has(lord, "Inseparable") and not Skills.has(lord, "Loyal"), "with both, Inseparable switches Loyal off")
	check(not Skills.sources(lord).any(func(p: Array) -> bool: return p[0] == "Loyal"), "and the status screen leaves it out")
	check(Skills.excluded(["Inseparable"], "Loyal") and not Skills.excluded(["Canto"], "Loyal"), "a mount's skills, both ways")
	lord.mount.skills.clear()
	check(not await b.actions.learn_skill(lord, "Loyal") and not lord.learned.has("Loyal"), "not learned beside Inseparable")
	lord.mount.skills.append("Loyal")
	var dealt: Array[Unit] = []
	lord.hp = 5
	b.actions._apply_strike(brig, lord, {"hit": true, "crit": false, "dmg": 50}, dealt)
	check(lord.hp <= 0, "no Loyal save: they fall together")
	# The stable keeps them together.
	await start_chapter(0)
	Campaign.army_unit("Rider").personal_skills.append("Inseparable")
	check(Campaign.inseparable("Rider"), "the Rider is bound to its horse")
	check(Campaign.dismount_problem("Rider").contains("inseparable"), "it can't get off")
	check(Campaign.ride_problem("Rider", Mounts.generate("Rouncey", 1)) != "", "or switch mounts")
	check(not Campaign.inseparable("Fighter"), "a unit on foot isn't")


func test_stable_and_mounted_promotion() -> void:
	await start_chapter(0)
	var rider := Campaign.army_unit("Rider")
	check_eq(rider.unit_class, "Gallant", "the Rider rides into the campaign")
	check_eq(Campaign.all_mounts().size(), 1, "the stable lists its horse")
	var horse: Dictionary = rider.mount
	Campaign.unassign_mount("Rider")
	check_eq(Campaign.army_unit("Rider").unit_class, "Swordsman", "unassigned: back on foot")
	check_eq(Campaign.stable, [horse], "the horse waits in the stable")
	check_eq(Campaign.ride_problem("Fighter", horse), "", "the Fighter can take it")
	Campaign.assign_mount("Fighter", horse)
	check_eq(Campaign.army_unit("Fighter").unit_class, "Charger", "an Axeman on a horse is an Charger")
	check(Campaign.stable.is_empty(), "out of the stable")
	# A mounted unit promotes along its mounted class's tree.
	var fighter := Campaign.army_unit("Fighter")
	fighter.level = Campaign.rule("promotion_levels").tier1
	check(Campaign.can_promote(fighter), "can promote")
	check_eq(Campaign.promotion_options(fighter), ["Cataphract", "Ravager", "Harbinger"], "the Charger's promotions")
	Campaign.promote("Fighter", "Cataphract")
	fighter = Campaign.army_unit("Fighter")
	check_eq(fighter.unit_class, "Cataphract", "promoted while mounted")
	check(fighter.tags.has("horse") and fighter.tags.has("heavy"), "a Cataphract counts as a horse and as heavy")
	check_eq(fighter.branches, {"Horse": "Cataphract"}, "its foot class isn't picked yet")
	check_eq(Campaign.dismount_options("Fighter"), ["Berserker", "Huntsman"], "on foot it would be the Axeman's promotions")
	Campaign.unassign_mount("Fighter")
	check_eq(Campaign.army_unit("Fighter").unit_class, "Berserker", "the only one: no need to ask")
	check(not Campaign.can_promote(Campaign.army_unit("Fighter")), "promoted once, in both configurations")
	# The prep screen has a Stable.
	Campaign.save()
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	check(prep.MENU.has("Stable"), "prep has a Stable")
	prep._enter("stable")
	check_eq(prep._row_count(), 1, "one mount")
	prep.queue_free()


func test_promotion_rules() -> void:
	await start_chapter(0)
	var horse: Dictionary = Campaign.army_unit("Rider").mount
	# Awakening: changing class takes the level back to 1, and needs Lv 10.
	Campaign.overrides = {"promotion": "awakening"}
	Campaign.army_unit("Rider").level = 9
	check(Campaign.dismount_problem("Rider") != "", "awakening: Lv 9 can't get off and change class")
	Campaign.army_unit("Rider").level = 12
	Campaign.unassign_mount("Rider")
	check_eq(Campaign.army_unit("Rider").level, 1, "a new class from Lv 1")
	check(Campaign.ride_problem("Rider", horse) != "", "and too low to ride again")
	check_eq(Campaign.ride_problem("Rider", horse, true), "", "unless a story puts it on")
	# Per-class levels: each class keeps its own.
	Campaign.overrides = {"promotion": "per_class"}
	Campaign.army_unit("Rider").merge({"level": 7, "exp_points": 30}, true)
	Campaign.assign_mount("Rider", horse)
	check_eq(Campaign.army_unit("Rider").level, 1, "per class: Lv 1 as a new Gallant")
	Campaign.army_unit("Rider").level = 4
	Campaign.unassign_mount("Rider")
	check_eq([Campaign.army_unit("Rider").level, Campaign.army_unit("Rider").exp_points], [7, 30],
		"back on foot: the Swordsman's Lv 7 and EXP")
	Campaign.assign_mount("Rider", horse)
	check_eq(Campaign.army_unit("Rider").level, 4, "and the Gallant's Lv 4 on the horse")
	# Reset: promoting takes the level back to 1, riding doesn't.
	Campaign.overrides = {"promotion": "reset"}
	Campaign.unassign_mount("Rider")
	check_eq(Campaign.army_unit("Rider").level, 4, "reset: getting off keeps the level")
	Campaign.army_unit("Fighter").level = Campaign.rule("promotion_levels").tier1
	Campaign.promote("Fighter", "Berserker")
	var fighter := SaveGame.unit_from_dict(Campaign.army_unit("Fighter"))
	check_eq(fighter.level, 1, "a promoted unit starts at Lv 1")
	check_eq(fighter.internal_level(), 1 + 2 * Experience.LEVEL_CAP, "and counts the trainee and tier 1 caps for EXP")
	fighter.free()
	Campaign.overrides = {}


func test_mount_rules_and_held_stats() -> void:
	await start_chapter(0)
	# Mounts' level cap: 10 when riders keep their level, 20 when they level for longer.
	check_eq(Mounts.level_cap(), Mounts.LEVEL_CAP, "keep: mounts cap at Lv 10")
	Campaign.overrides = {"promotion": "reset"}
	check_eq(Mounts.level_cap(), 2 * Mounts.LEVEL_CAP, "reset: Lv 20")
	Campaign.overrides = {"stat_caps": "class"}
	check_eq([Mounts.cap("Rouncey", "agi"), Campaign.GBA_MOUNT_CAP], [12, 12], "class caps: mounts cap at 12")
	Campaign.overrides = {"mount_level_cap": 15, "mount_cap": 11}
	check_eq([Mounts.level_cap(), Mounts.cap("Rouncey", "agi")], [15, 11], "the campaign's mount level and stat caps")
	Campaign.overrides = {}
	# A variant's cap change moves a family cap, or else the campaign's.
	var merged := Mounts.merge({"Fam": {"caps": {"def": 12}}}, {"Var": {"family": "Fam", "cap_change": {"def": 1, "agi": 2}}})
	check_eq([merged.Var.caps, merged.Var.cap_change], [{"def": 13}, {"agi": 2}], "cap changes, by what they change")
	# Roster mounts default to half their rider's level.
	var lord := unit_named("Lord")
	lord.level = 10
	check_eq(Mounts.default_level(lord), 5, "half the rider's level")
	# Stats above a new class's caps are held, and come back in a class with room.
	Campaign.overrides = {"stat_caps": "class"}
	lord.set_class("Swordmaster")
	lord.agility = 30
	lord.set_class("Juggernaut")
	lord.class_changed("Swordmaster", false)
	check_eq([lord.agility, lord.held_stats.get("agi", 0)], [23, 7], "a Juggernaut holds AGI past its cap of 23")
	lord.set_class("Swordmaster")
	lord.class_changed("Juggernaut", false)
	check_eq([lord.agility, lord.held_stats.has("agi")], [30, false], "and gets it all back as a Swordmaster")
	Campaign.overrides = {}


func test_family_lines() -> void:
	check_eq(Mounts.ride_problem({"class": "Axeman", "race": "Human", "gender": "male"}, "Drake"), "", "axe users ride drakes...")
	check(Mounts.ride_problem({"class": "Footman", "race": "Human", "gender": "male"}, "Drake") != "", "...others don't")
	check(Mounts.ride_problem({"class": "Archer", "race": "Human", "gender": "male"}, "Elephant") != "", "elephants take promoted riders only")
	var rider := unit_named("Fighter")  # an Axeman
	ride(rider, "Drake", "Axeman")
	check_eq(rider.unit_class, "Drakerider", "an Axeman on a drake is a Drakerider")
	check_eq(Classes.promotions("Drakerider"), ["Dragoon", "Scaleknight"], "with its own promotions")
	# Wargs and bears are one family (Beast).
	ride(rider, "Warg", "Archer")
	check(rider.unit_class == "Packrunner" and Skills.has(rider, "Forester"), "a Packrunner")
	check(not Skills.has(rider, "Canto"), "Beasts don't Canto")
	check(rider.tags.has("beast"), "and count as beasts")
	check_eq(Combat.TAG_TRAITS.beast, {"weak": ["fire"], "resist": ["ice"]}, "weak to Fire, resistant to Ice")
	check_eq(Mounts.family("Hippogryph"), "Gryphon", "a hippogryph is a gryphon...")
	check(Array(Mounts.species_data("Hippogryph").tags).has("horse"), "...and a horse (Pikes)")
	# Promoted-only families: a promoted foot class pairs directly.
	var assassin := unit_named("Archer")
	assassin.set_class("Rogue")
	assassin.promote("Assassin")
	check_eq(assassin.mount_options("Gryphon"), ["Stormer"], "an Assassin rides a gryphon as a Stormer")
	check_eq(assassin.mount_options("Bear"), ["Beastmaster"], "and a bear as a Beastmaster")
	assassin.mount_up(Mounts.generate("Elephant"))
	check(assassin.unit_class == "Mahout" and assassin.tags.has("heavy"), "and an elephant as a heavy Mahout")
	var marksman := unit_named("Lord")
	marksman.set_class("Archer")
	marksman.promote("Marksman")
	check_eq(marksman.mount_options("Warg"), ["Alpha", "Beastmaster"], "a Marksman on a warg picks from the Packrunner's line")
	check_eq(marksman.mount_options("Bear"), ["Beastmaster"], "but bears give no Alphas")
	# Camels: staff users, fast on sand and dunes.
	check_eq(Mounts.ride_problem({"class": "Monk", "race": "Human", "gender": "male"}, "Camel"), "", "staff users ride camels...")
	check(Mounts.ride_problem({"class": "Swordsman", "race": "Human", "gender": "male"}, "Camel") != "", "...others don't")
	var pilgrim := unit_named("Lord")
	pilgrim.set_class("Mage")
	pilgrim.mount_up(Mounts.generate("Camel"))
	check(pilgrim.unit_class == "Pilgrim" and pilgrim.move_type == "camel", "a Mage on a camel is a Pilgrim")
	check_eq(Classes.promotions("Pilgrim"), ["Magus", "Faris"], "with its own promotions")
	check(BattleMap.TERRAIN["D"].cost.camel < BattleMap.TERRAIN["D"].cost["*"]
		and BattleMap.TERRAIN["S"].cost.camel < BattleMap.TERRAIN["S"].cost.drake, "camels outpace foot and drakes in the desert")


func test_prep_asks_for_a_branch() -> void:
	await start_chapter(0)
	var i := Campaign.army.find(Campaign.army_unit("Fighter"))
	var u := SaveGame.unit_from_dict(Campaign.army[i])
	u.gender = "female"
	u.set_class("Footman")
	u.promote("Hoplite")
	Campaign.army[i] = SaveGame.unit_to_dict(u)
	u.free()
	var pegasus := Mounts.generate("Pegasus", 1, {"name": "Gale"})
	Campaign.stable.append(pegasus)
	Campaign.save()
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	prep._enter("stable")
	prep.index = Campaign.all_mounts().size() - 1
	prep._accept()
	prep.index = prep._army_names().find("Fighter")
	prep._accept()
	check_eq(prep.mode, "stable_class", "a promoted Hoplite picks its pegasus class first")
	check_eq(prep._switch_options(), ["Whitewing", "Skysinger"], "among the Flier's promotions")
	prep._render()
	prep.index = 1
	prep._accept()
	check_eq(Campaign.army_unit("Fighter").unit_class, "Skysinger", "rides as the one picked")
	check_eq(prep.mode, "stable", "back to the stable")
	prep.queue_free()


func test_promoted_units_pick_branches() -> void:
	var lancer := unit_named("Fighter")
	lancer.gender = "female"
	lancer.set_class("Footman")
	lancer.promote("Hoplite")
	check_eq([lancer.base_class, lancer.branches], ["Footman", {"foot": "Hoplite"}], "promoted on foot")
	check_eq(lancer.mount_options("Pegasus"), ["Whitewing", "Skysinger"], "the Flier's promotions to pick from")
	check_eq(lancer.mount_options("Rouncey"), ["Chevalier", "Paladin", "Hussar"], "and the Jouster's")
	lancer.mount_up(Mounts.generate("Pegasus"), "Skysinger")
	check_eq(lancer.unit_class, "Skysinger", "picked on mounting")
	check(lancer.weapon_types.has("staff") and lancer.weapon_types.has("spear"), "with its weapons")
	lancer.dismount()
	lancer.mount_up(Mounts.generate("Pegasus"))
	check_eq(lancer.unit_class, "Skysinger", "and kept for good")
	check_eq(lancer.foot_class(), "Hoplite", "getting off goes back to the Hoplite")
	check(lancer.promotion_options().is_empty(), "no second promotion")
	# Specials don't promote, mounted or not; a roster can pair a unit its own way.
	var dancer := unit_named("Archer")
	dancer.set_class("Performer")
	dancer.mount_up(Mounts.generate("Rouncey"))
	check(dancer.promotion_options().is_empty(), "a mounted Performer doesn't promote")
	var odd := Unit.create("Odd", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Hoplite", "mounts": {"Horse": "Outrider"},
		"items": [], "lv": 5, "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "mov": 5,
		"mount": {"species": "Rouncey"}})
	check_eq([odd.base_class, odd.unit_class], ["Footman", "Hussar"], "a pre-promote rides its own pairing's promotion")
	odd.free()


func test_old_saves_get_mounts() -> void:
	var lord := unit_named("Lord")
	var data := SaveGame.unit_to_dict(lord)
	data.unit_class = "Flier"
	data.mount = {}
	data.foot_class = ""
	data.gender = "male"
	data.strength = 7
	data.erase("base_class")
	var u := SaveGame.unit_from_dict(data)
	check_eq(u.unit_class, "Flier", "an old Flier is a Footman...")
	check_eq(u.mount.species, "Pegasus", "...on a pegasus")
	check_eq(u.gender, "female", "pegasus riders are female")
	check_eq(u.combat_str(), 7, "effective STR kept")
	u.free()
	# Saves from before branches: rebuilt from the foot class.
	data = SaveGame.unit_to_dict(lord)
	for key in ["base_class", "branches", "mount_classes"]:
		data.erase(key)
	data.unit_class = "Gendarme"
	data.foot_class = "Swordsmaster"
	data.mount = Mounts.generate("Rouncey")
	u = SaveGame.unit_from_dict(data)
	check_eq([u.base_class, u.branches, u.unit_class], ["Swordsman", {"foot": "Swordmaster", "Horse": "Chevalier"}, "Chevalier"],
		"an old mounted Swordmaster")
	u.free()
	data.unit_class = "Cavalry"
	data.foot_class = "Swordsman"
	data.mount = Mounts.generate("Pegasus")
	u = SaveGame.unit_from_dict(data)
	check(u.mount.is_empty() and u.unit_class == "Swordsman" and u.has_meta("lost_mount"),
		"a pegasus a Swordsman can't ride any more is handed back")
	u.free()


func test_loyal_steeds_map() -> void:
	await start_level("loyal_steeds")
	var rider := unit_named("Rider")
	var lancer := unit_named("Lancer", Unit.Team.ENEMY)
	check(Skills.has(rider, "Loyal") and Skills.has(unit_named("Pegasus"), "Loyal"), "Loyal mounts on your side")
	check(Skills.has(lancer, "Loyal"), "and on the enemy's")
	# A Loyal enemy survives a fatal blow on foot.
	var dealt: Array[Unit] = []
	b.actions._apply_strike(rider, lancer, {"hit": true, "crit": false, "dmg": 99}, dealt)
	check(lancer.hp == 1 and lancer.mount.is_empty() and lancer.unit_class == "Footman", "the Lancer fights on, on foot")
	# A level 20 rider's mount still earns EXP.
	var veteran := unit_named("Veteran")
	check_eq(veteran.level, Experience.LEVEL_CAP, "a capped rider")
	check(b.actions.earns_exp(veteran), "still earns EXP for its mount")
	await b.actions.gain_exp(veteran, 1, 40)
	check_eq(veteran.exp_points, 0, "the rider gains nothing")
	check_eq(veteran.mount.exp, 40, "the horse gains its own EXP")
	veteran.mount.exp = 95
	await b.actions.gain_exp(veteran, 1, 40)
	check_eq(veteran.mount.level, 2, "and levels up")
	await run_enemy_phases()
