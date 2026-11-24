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
	var corsair := unit_named("Archer")
	corsair.set_class("Corsair")
	corsair.mount_up(Mounts.generate("Rouncey", 1, {"skills": ["Loyal"]}))
	check(not Skills.has(corsair, "Loot") and not Skills.has(corsair, "Swimming"), "a mounted Corsair doesn't loot")
	check(Skills.has(corsair, "Canto") and Skills.has(corsair, "Loyal"), "the mounted class's and the mount's skills count")
	corsair.dismount()
	check(Skills.has(corsair, "Loot"), "back on foot, it loots again")
	var tracker := Unit.create("Tracker", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Tracker", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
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
	# Special classes ("rides": false) ride nothing, whatever the species.
	for c: String in ["Performer", "Flagbearer", "Rogue", "Assassin", "Phantom"]:
		check(not Classes.get_data(c).get("rides", true), "%s is marked as not riding" % c)
		for sp: String in Mounts.SPECIES:
			check(Classes.mount_options(c, {}, {}, sp).is_empty(), "%s can't ride a %s" % [c, sp])
		check_eq(Mounts.ride_problem({"class": c, "race": "Human", "gender": "female"}, "Rouncey"),
			"A %s doesn't ride." % c, "%s: prep says why" % c)
	check(Classes.mount_options("Rogue", {"foot": "Phantom"}, {}, "Rouncey").is_empty(), "nor once promoted")
	check(not Classes.rides("Swordsman", {"foot": "Phantom"}), "a promoted foot class that doesn't ride stops it too")
	check(Classes.rides("Swordsman", {"foot": "Swashbuckler"}), "others still ride")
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
	check(not Array(Mounts.species_data("Drake").get("skills", [])).has("Canto"), "nor do Drakes")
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
		"lv": 8, "hp": 20, "str": 6, "dex": 6, "agi": 6, "lck": 2, "def": 4, "mount": {"species": "Rouncey"}})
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
	check_eq(Campaign.dismount_options("Fighter"), Classes.offered_promotions("Axeman"), "on foot it would be the Axeman's promotions")
	Campaign.unassign_mount("Fighter")
	check_eq(Campaign.army_unit("Fighter").unit_class, Classes.offered_promotions("Axeman")[0], "unassigned: the first one")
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
	check_eq([Mounts.cap("Rouncey", "agi"), Campaign.GBA_MOUNT_CAP], [15, 15], "class caps: mounts cap at 15")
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
	var swashbuckler := unit_named("Archer")
	swashbuckler.set_class("Corsair")
	swashbuckler.promote("Swashbuckler")
	check_eq(swashbuckler.mount_options("Gryphon"), ["Stormer"], "a Swashbuckler rides a gryphon as a Stormer")
	var bowman := unit_named("Archer")
	bowman.set_class("Archer")
	bowman.promote("Marksman")
	check_eq(bowman.mount_options("Bear"), ["Beastmaster"], "a Marksman a bear as a Beastmaster")
	bowman.mount_up(Mounts.generate("Elephant"))
	check(bowman.unit_class == "Mahout" and bowman.tags.has("heavy"), "and an elephant as a heavy Mahout")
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
	check(dancer.promotion_options().is_empty() and dancer.mount_options("Rouncey").is_empty(),
		"a Performer neither promotes nor rides")
	var odd := Unit.create("Odd", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Hoplite", "mounts": {"Horse": "Outrider"},
		"items": [], "lv": 5, "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5,
		"mount": {"species": "Rouncey"}})
	check_eq([odd.base_class, odd.unit_class], ["Footman", "Hussar"], "a pre-promote rides its own pairing's promotion")
	odd.free()


func test_unhorsed_riders_take_the_closest_foot_class() -> void:
	# Promoted while mounted, so no foot branch: unhorsed, it becomes its mounted
	# class's dismounts_to, outside its own tree, and keeps its base class.
	var lord := unit_named("Lord")  # a Swordsman
	lord.mount_up(Mounts.generate("Rouncey"))
	lord.promote("Chevalier")
	lord.dismount("", true)
	check_eq([lord.unit_class, lord.base_class, lord.branches.foot], ["Mariner", "Swordsman", "Mariner"],
		"an unhorsed Chevalier from a Swordsman is a Mariner")
	lord.mount_up(Mounts.generate("Rouncey"))
	check_eq([lord.unit_class, lord.foot_class()], ["Chevalier", "Mariner"], "for good, and still rides")
	lord.dismount("", true)
	check_eq(lord.unit_class, "Mariner", "a foot branch it has stays")
	# Dismounting in prep picks as before; a foot branch picked on foot is kept.
	var knight := unit_named("Fighter")
	knight.set_class("Footman")
	knight.mount_up(Mounts.generate("Rouncey"))
	knight.promote("Chevalier")
	var second: String = knight.foot_options()[1]
	knight.dismount(second)
	check_eq(knight.unit_class, second, "dismounting by choice picks among its own")
	var archer := unit_named("Archer")
	archer.set_class("Archer")
	archer.promote("Marksman")
	archer.mount_up(Mounts.generate("Rouncey"))
	archer.dismount("", true)
	check_eq(archer.unit_class, "Marksman", "promoted on foot: back to its own")
	# Tier 1: its foot class is its base class.
	var rookie := Unit.create("Rookie", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Swordsman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	rookie.mount_up(Mounts.generate("Rouncey"))
	rookie.dismount("", true)
	check_eq(rookie.unit_class, "Swordsman", "a tier 1 rider goes back to its base class")
	rookie.free()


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


func test_tilting_yard_map() -> void:
	await start_level("tilting_yard")
	var lord := unit_named("Lord")
	check(Skills.has(lord, "Unhorse") and Skills.has(unit_named("Tilter", Unit.Team.ENEMY), "Unhorse"),
		"a Jousting Lance on each side")
	check(b.actions.loyal(unit_named("Knight")) and b.actions.loyal(unit_named("Captain", Unit.Team.ENEMY)),
		"Last Resort on each side")
	check(b.actions.outlives_rider(unit_named("Pegasus")) and b.actions.outlives_rider(unit_named("Warg Rider", Unit.Team.ENEMY)),
		"Free Spirit on each side")
	check(b.actions.outlives_rider(unit_named("Courier", Unit.Team.ALLY))
		and b.actions.outlives_rider(unit_named("Outrider", Unit.Team.ENEMY)), "Farewell on the ally and an enemy")
	check(lord.mount.is_empty() and unit_named("Squire").mount.is_empty(), "two riders-to-be on foot")
	var tamsin := unit_named("Tamsin")
	check(tamsin.unit_class == "Beastmaster" and Skills.has(tamsin, "Beast Tamer"), "a Beastmaster, with Beast Tamer")
	# The Lord unhorses a Lancer, and the Squire catches its horse.
	var cell := Vector2i(10, 6)
	var lancer: Unit = b.unit_at(cell)  # generic: a random name
	check(lancer != null and not lancer.mount.is_empty(), "a mounted Lancer")
	lord.set_cell(cell + Vector2i(-1, 0))
	await b.actions.do_combat(lord, lancer, [[lord, "hit", 99]])
	var horse: Unit = b.unit_at(cell)
	check(horse != null and Statuses.is_spooked(horse) and horse.unit_class == "Steed", "its horse stays, Spooked")
	var squire := unit_named("Squire")
	squire.set_cell(cell + Vector2i(0, 1))
	check(b.actions.tame_targets(squire).has(horse), "the Squire can Tame it")
	await b.actions.do_tame(squire, horse)
	check(b.actions.ride_targets(squire).has(horse), "and Ride it")
	await run_enemy_phases()


func test_loyal_ends_the_fight() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.mount_up(Mounts.generate("Rouncey", 1, {"name": "Bayard", "skills": ["Loyal"]}))
	var ally := _spawn_ally(Vector2i(5, 7))
	await b.actions.do_rescue(lord, ally)
	var brig_hp := brig.hp
	await b.actions.do_combat(brig, lord, [[brig, "hit", 99], [lord, "hit", 5]])
	check(lord.hp == 1 and lord.mount.is_empty(), "the mount fell for its rider")
	check_eq(brig.hp, brig_hp, "and the fight ended there: no counter")
	check(lord.carrying == null and ally.carried_by == null and ally.visible, "a rider on foot sets its passenger down")
	check(BattleMap.distance(ally.cell, lord.cell) == 1 and b.unit_at(ally.cell) == ally, "next to it")
	check(lord.biography.any(func(e): return Text.render(e).begins_with("Lost Bayard")), "the biography mourns it")
	# Last Resort, the rider's: the same, by sacrificing a mount that has no Loyal.
	var rider := _spawn_ally(Vector2i(6, 5), "Rider")
	rider.personal_skills.append("Last Resort")
	rider.mount_up(Mounts.generate("Rouncey", 1, {"name": "Comet"}))
	check(b.actions.loyal(rider), "Last Resort")
	await b.actions.do_combat(brig, rider, [[brig, "hit", 99]])
	check(rider.hp == 1 and rider.mount.is_empty(), "the rider sacrificed its mount")
	check(rider.biography.any(func(e): return Text.render(e).begins_with("Sacrificed Comet")), "and the biography says so")
	# Inseparable switches it off too.
	var bound := _spawn_ally(Vector2i(4, 5), "Bound")
	bound.personal_skills.append_array(["Inseparable", "Last Resort"])
	bound.mount_up(Mounts.generate("Rouncey", 1))
	check(not b.actions.loyal(bound), "Inseparable: no Last Resort")


func test_unhorse() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.is_lord = false  # so its fall doesn't end the map
	lord.mount_up(Mounts.generate("Rouncey", 2, {"name": "Bayard"}))
	var ally := _spawn_ally(Vector2i(5, 7))
	await b.actions.do_rescue(lord, ally)
	var cell := lord.cell
	await b.actions.do_combat(brig, lord, [[brig, "hit", 99]])
	check(lord.hp <= 0, "without Unhorse, they fall together")
	check(b.unit_at(cell) == ally, "and nothing is left but the passenger, set down")
	# The Jousting Lance unhorses: the rider falls, the mount stays.
	ally.set_cell(Vector2i(5, 7))
	var rider := _spawn_ally(cell, "Rider")
	rider.mount_up(Mounts.generate("Rouncey", 2, {"name": "Bayard"}))
	await b.actions.do_rescue(rider, ally)
	remove_unit(brig)
	var jouster := Unit.create("Jouster", Unit.Team.ENEMY, Vector2i(6, 6), {"class": "Footman", "items": ["Jousting Lance"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3})
	b.units_root.add_child(jouster)
	brig = jouster
	check(Skills.has(brig, "Unhorse"), "the lance grants Unhorse")
	await b.actions.do_combat(brig, rider, [[brig, "hit", 99]])
	var steed: Unit = b.unit_at(cell)
	check(steed != null and steed.unit_name == "Bayard", "the mount stays on the tile")
	check_eq([steed.unit_class, steed.race, steed.team], ["Steed", "Rouncey", Unit.Team.PLAYER], "a Steed of the rider's side")
	check(Statuses.is_spooked(steed) and steed.steed_record.name == "Bayard", "Spooked, with its record")
	check(steed.carrying == ally and ally.carried_by == steed, "carrying the rider's passenger")
	var death: Dictionary = b.campaign_deaths[-1]
	check(death.name == "Rider" and death.unit.mount.is_empty(), "the rider's record fell without the mount")
	# Inseparable riders fall with their mount.
	var bound := _spawn_ally(Vector2i(6, 5), "Bound")
	bound.mount_up(Mounts.generate("Rouncey", 2))
	check(b.actions.unhorses(brig, bound), "a rider can be unhorsed")
	bound.personal_skills.append("Inseparable")
	check(not b.actions.unhorses(brig, bound), "Inseparable: no Unhorse")
	check(not b.actions.unhorses(brig, ally), "and none for a unit on foot")


func test_mounts_that_outlive_their_riders() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.is_lord = false
	# Free Spirit, the mount's: it lives on whoever strikes the rider down.
	lord.mount_up(Mounts.generate("Rouncey", 2, {"name": "Bayard", "skills": ["Free Spirit"]}))
	check(b.actions.outlives_rider(lord), "Free Spirit")
	var cell := lord.cell
	await b.actions.do_combat(brig, lord, [[brig, "hit", 99]])
	var steed: Unit = b.unit_at(cell)
	check(steed != null and steed.unit_name == "Bayard" and Statuses.is_spooked(steed), "the mount stays, Spooked")
	check(b.campaign_deaths[-1].unit.mount.is_empty(), "the rider fell without it")
	remove_unit(steed)
	# Farewell, the rider's: the same.
	var rider := _spawn_ally(Vector2i(6, 5), "Rider")
	rider.personal_skills.append("Farewell")
	rider.mount_up(Mounts.generate("Rouncey", 2, {"name": "Comet"}))
	check(b.actions.outlives_rider(rider), "Farewell")
	rider.hp = 0
	var dead: Array[Unit] = [rider]
	await b.actions.remove_dead(dead)
	var comet: Unit = b.unit_at(Vector2i(6, 5))
	check(comet != null and comet.unit_name == "Comet", "Farewell: its mount lives on")
	remove_unit(comet)
	# Poison harms the rider alone: with no skill at all, the mount lives on...
	var sick := _spawn_ally(Vector2i(6, 5), "Sick")
	sick.mount_up(Mounts.generate("Rouncey", 2, {"name": "Dapple"}))
	check(not b.actions.outlives_rider(sick), "no skill")
	Statuses.inflict(sick, "Poison")
	sick.hp = 1
	await b.phases.tick_statuses(Unit.Team.PLAYER)
	var dapple: Unit = b.unit_at(Vector2i(6, 5))
	check(dapple != null and dapple.unit_name == "Dapple", "a poisoned rider's mount lives on")
	remove_unit(dapple)
	# ...but Inseparable riders still take theirs with them.
	var bound_sick := _spawn_ally(Vector2i(6, 5), "Bound Sick")
	bound_sick.personal_skills.append("Inseparable")
	bound_sick.mount_up(Mounts.generate("Rouncey", 2))
	Statuses.inflict(bound_sick, "Poison")
	bound_sick.hp = 1
	await b.phases.tick_statuses(Unit.Team.PLAYER)
	check(b.unit_at(Vector2i(6, 5)) == null, "Inseparable: poison takes both")
	# Not under Loyal or Inseparable.
	var loyal := _spawn_ally(Vector2i(6, 5), "Loyal")
	loyal.mount_up(Mounts.generate("Rouncey", 2, {"skills": ["Free Spirit", "Loyal"]}))
	check(not b.actions.outlives_rider(loyal), "Loyal takes the blow instead")
	var bound := _spawn_ally(Vector2i(4, 5), "Bound")
	bound.personal_skills.append_array(["Inseparable", "Farewell"])
	bound.mount_up(Mounts.generate("Rouncey", 2))
	check(not b.actions.outlives_rider(bound), "Inseparable: they fall together")
	check(not b.actions.outlives_rider(brig), "and nothing for a unit on foot")


func test_riderless_mounts() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	# Which class a mount without its rider is in.
	check_eq(Mounts.riderless_class("Rouncey"), "Steed", "a horse can't fight")
	check_eq([Mounts.riderless_class("Warg"), Mounts.riderless_class("Drake"), Mounts.riderless_class("Elephant")],
		["Beast", "Beast", "Beast"], "a species with a natural weapon is a Beast")
	check_eq(Mounts.riderless_class("Pegasus"), "Steed", "pegasi are Steeds")
	# Tame: anyone may calm an enemy's Steed; it joins their side, ready to act.
	var horse: Unit = b.actions.free_mount(Mounts.generate("Rouncey", 3, {"name": "Comet"}), Unit.Team.ENEMY, Vector2i(5, 5))
	check(horse.has_acted == false, "freed on another side's phase, it acts on its own")
	check_eq(horse.level, 3, "at its record's level")
	check(not b.actions.soothe_targets(lord).has(horse), "an enemy's mount isn't Soothed")
	check(b.actions.tame_targets(lord).has(horse), "but the Lord can Tame it")
	await b.actions.do_tame(lord, horse)
	check(not Statuses.is_spooked(horse) and horse.team == Unit.Team.PLAYER, "calmed, on the Lord's side")
	check(not horse.has_acted, "and it can act right away")
	check(b.actions.tame_targets(lord).is_empty(), "nothing left to Tame")
	# Soothe: one of your own calms down, on your side, and acts this phase.
	var own: Unit = b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.PLAYER, Vector2i(4, 6))
	check(own.has_acted, "freed on its side's phase: it waits")
	check(b.actions.soothe_targets(lord).has(own) and not b.actions.tame_targets(lord).has(own),
		"your own mount is Soothed, not Tamed")
	await b.actions.do_soothe(lord, own)
	check(not Statuses.is_spooked(own) and own.team == Unit.Team.PLAYER and not own.has_acted, "calmed, ready to act")
	remove_unit(own)
	# An ally's stays the ally's.
	var green: Unit = b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.ALLY, Vector2i(4, 6))
	check(b.actions.soothe_targets(lord).has(green), "an ally's mount can be Soothed")
	await b.actions.do_soothe(lord, green)
	check_eq(green.team, Unit.Team.ALLY, "and stays on its side")
	remove_unit(green)
	# An enemy's Beast can't be approached; one of your own can.
	var warg: Unit = b.actions.free_mount(Mounts.generate("Warg"), Unit.Team.ENEMY, Vector2i(4, 6))
	check_eq(warg.unit_class, "Beast", "a Warg is a Beast")
	check(not warg.weapon.is_empty(), "with its Fang")
	check(not b.actions.can_approach(lord, warg), "an enemy's Beast: no")
	warg.team = Unit.Team.PLAYER
	check(b.actions.can_approach(lord, warg), "your own: yes")
	check(not b.actions.can_approach(horse, warg), "mounts don't approach mounts")
	remove_unit(warg)
	# Ride: the Lord gets on the horse where it stands.
	var record: Dictionary = horse.steed_record
	var at: Vector2i = horse.cell
	check(b.actions.ride_targets(lord).has(horse), "a Swordsman can ride a horse")
	await b.actions.do_ride(lord, horse)
	check(lord.mount == record and lord.cell == at, "riding it, on its tile")
	check_eq(lord.unit_class, "Gallant", "as a Gallant")
	check(not is_instance_valid(horse) or not horse.is_inside_tree(), "the riderless unit is gone")
	# A riderless mount earns EXP as a mount: its record levels, and the unit with it.
	var loose: Unit = b.actions.free_mount(Mounts.generate("Pegasus"), Unit.Team.PLAYER, Vector2i(6, 7))
	var pegasus: Dictionary = loose.steed_record
	check(b.actions.gains_exp(loose), "riderless mounts gain EXP")
	pegasus.growths.agi = 100
	pegasus.exp = 90
	var agi_before: int = loose.agility
	await b.actions.gain_exp(loose, 30, 15)
	check_eq(loose.exp_points, 0, "none of it as a unit")
	check_eq([pegasus.level, pegasus.exp], [2, 5], "its record levels up")
	check_eq([loose.level, loose.agility], [2, agi_before + 1], "the unit takes on the gains")
	check_eq(loose.agility, pegasus.stats.agi, "and stays in step with its record")
	# A Spooked mount doesn't hold up a rout.
	remove_unit(brig)
	b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.ENEMY, Vector2i(8, 6))
	check_eq(Objectives.result(b), "victory", "a rout leaves Spooked mounts behind")


func test_spooked_mounts_bolt() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	isolate([lord])
	await process_frame
	var horse: Unit = b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.ENEMY, Vector2i(1, 1))
	# An edge cell it can stand on, and one next to it inside the map.
	var exit := Vector2i(-1, -1)
	for x in range(1, b.map.cols - 1):
		var c := Vector2i(x, 0)
		var inside := Vector2i(x, 1)
		if b.can_stand_on(horse, c) and b.can_stand_on(horse, inside) and b.unit_at(c) == null and b.unit_at(inside) == null:
			exit = c
			break
	check(exit.x >= 0, "the map has an edge a horse can reach")
	horse.set_cell(exit + Vector2i(0, 1))
	var rider := _spawn_ally(Vector2i(10, 8))
	horse.carrying = rider
	rider.carried_by = horse
	rider.visible = false
	await EnemyAI.take_turn(horse, b)
	check(not horse.is_inside_tree(), "it bolted off the map")
	check(rider.carried_by == null and b.unit_at(rider.cell) == rider, "setting its passenger down first")
	# The player's own wait for the end of the player phase, so they can be Soothed.
	var mine: Unit = b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.PLAYER, exit)
	check(mine.has_acted, "freed on its side's phase: it waits")
	await b.phases.run_spooked()
	check(not mine.is_inside_tree(), "at the end of the phase, it bolts")


func test_riderless_mounts_go_to_the_stable() -> void:
	await start_chapter(0)
	var lord := unit_named("Lord")
	var mine: Unit = b.actions.free_mount(Mounts.generate("Rouncey", 1, {"name": "Comet"}), Unit.Team.PLAYER, lord.cell + Vector2i(0, 1))
	var theirs: Unit = b.actions.free_mount(Mounts.generate("Rouncey", 1, {"name": "Dusk"}), Unit.Team.ENEMY, lord.cell + Vector2i(1, 1))
	check(mine and theirs, "two loose horses")
	mine.items.append(Items.make("Potion"))
	theirs.items.append(Items.make("Antidote"))
	# Ridden by one of yours: what it carried goes to the convoy.
	var packhorse: Unit = b.actions.free_mount(Mounts.generate("Rouncey", 1, {"name": "Pack"}), Unit.Team.PLAYER, lord.cell + Vector2i(-1, 0))
	packhorse.items.append(Items.make("Potion"))
	var rider := _spawn_ally(lord.cell + Vector2i(-1, 1), "Rider")
	await b.actions.do_ride(rider, packhorse)
	check_eq(Campaign.convoy.size(), 1, "riding it sends its items to the convoy")
	check(rider.items.size() == 1, "not to the rider")
	Campaign.convoy.clear()
	Campaign.finish_chapter(b)
	check_eq(Campaign.stable.map(func(m: Dictionary) -> String: return m.name), ["Comet"], "yours goes to the stable")
	check(Campaign.army_unit("Comet").is_empty(), "not into the army")
	check_eq(Campaign.convoy.map(func(i: Dictionary) -> String: return i.name), ["Potion"], "and its items to the convoy")


func test_creatures_cant_soothe() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	remove_unit(pair[1])
	b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.PLAYER, lord.cell + Vector2i(1, 0))
	var wolf := Unit.create("Wolf", Unit.Team.PLAYER, lord.cell + Vector2i(1, 1), {"class": "Beast", "race": "Warg",
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3})
	b.units_root.add_child(wolf)
	await open_menu_in_place(wolf)
	var at: int = b.ui.menu_options.find("Soothe")
	check(at >= 0 and b.ui.menu_disabled.has(at), "a Beast sees Soothe greyed out")
	await press(KEY_X)
	await press(KEY_X)
	await open_menu_in_place(lord)
	at = b.ui.menu_options.find("Soothe")
	check(at >= 0 and not b.ui.menu_disabled.has(at), "a person can Soothe")


func test_beast_tamer() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	remove_unit(pair[1])
	var warg: Unit = b.actions.free_mount(Mounts.generate("Warg"), Unit.Team.ENEMY, lord.cell + Vector2i(1, 0))
	check(not b.actions.soothe_targets(lord).has(warg), "an enemy's Beast can't be Soothed")
	check(b.actions.tame_candidates(lord).is_empty(), "nor Tamed without Beast Tamer")
	lord.personal_skills.append("Beast Tamer")
	check(b.actions.tame_targets(lord).has(warg), "a Beast Tamer Tames a Spooked one at any HP")
	check(not b.actions.ride_targets(lord).has(warg), "nor ridden before it's tamed")
	var record: Dictionary = warg.steed_record
	await b.actions.do_tame(lord, warg)
	check(warg.team == Unit.Team.PLAYER and not Statuses.is_spooked(warg), "tamed, on its side")
	check(warg.steed_record == record, "keeping its record")
	# A Beast Tamer still Soothes its own side's.
	var own: Unit = b.actions.free_mount(Mounts.generate("Warg"), Unit.Team.PLAYER, lord.cell + Vector2i(-1, 0))
	check(b.actions.soothe_targets(lord).has(own), "a Beast Tamer Soothes too")
	check(Classes.get_data("Beastmaster").skills.has("Beast Tamer"), "the Beastmaster's innate skill")


func test_tame_sets_passengers_down() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	remove_unit(pair[1])
	var horse: Unit = b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.ENEMY, lord.cell + Vector2i(1, 0))
	var foe := _spawn_enemy(Vector2i(9, 9))
	horse.carrying = foe
	foe.carried_by = horse
	foe.visible = false
	await b.actions.do_tame(lord, horse)
	check(horse.carrying == null and foe.carried_by == null, "the enemy it carried isn't the tamer's")
	check(b.unit_at(foe.cell) == foe and BattleMap.distance(foe.cell, horse.cell) == 1, "set down next to it")
	check_eq(foe.team, Unit.Team.ENEMY, "still an enemy")


func test_ride_picks_a_class() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	remove_unit(pair[1])
	# Ride shows greyed out when no mount next to it will take the unit.
	var naga := Unit.create("Naga", Unit.Team.PLAYER, lord.cell + Vector2i(-2, 0), {"class": "Swordsman", "race": "Naga",
		"items": ["Cheap Sword"], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3})
	b.units_root.add_child(naga)
	b.actions.free_mount(Mounts.generate("Rouncey"), Unit.Team.PLAYER, naga.cell + Vector2i(0, 1))
	await open_menu_in_place(naga)
	var at: int = b.ui.menu_options.find("Ride")
	check(at >= 0 and b.ui.menu_disabled.has(at), "Ride greyed out for a Naga")
	check(str(b.ui.menu_disabled.get(at, "")).contains("Naga"), "saying why")
	await press(KEY_X)
	await press(KEY_X)
	var lancer := _spawn_ally(lord.cell + Vector2i(0, 2), "Lancer")
	lancer.gender = "female"
	lancer.set_class("Footman")
	lancer.promote("Hoplite")
	b.actions.free_mount(Mounts.generate("Rouncey", 1, {"name": "Comet"}), Unit.Team.PLAYER, lancer.cell + Vector2i(1, 0))
	await open_menu_in_place(lancer)
	await pick("Ride")
	check_eq(b.state, Battle.State.TARGETING, "picking the mount")
	await press(KEY_Z)
	check_eq(b.ui.menu_options, ["Chevalier", "Paladin", "Hussar"], "then the class, from the Jouster's promotions")
	await pick("Paladin")
	check_eq(lancer.unit_class, "Paladin", "rides as the one picked")
	check_eq(lancer.mount.name, "Comet", "on Comet")


func test_tame() -> void:
	await start_level("wild_trials")
	var tamsin := unit_named("Tamsin")
	var bear := unit_named("Old Bear", Unit.Team.ENEMY)
	var werewolf := unit_named("Lupa", Unit.Team.ENEMY)
	isolate([tamsin, bear, werewolf])
	await process_frame
	tamsin.set_cell(Vector2i(10, 10))
	bear.set_cell(Vector2i(11, 10))
	werewolf.set_cell(Vector2i(10, 9))
	werewolf.transform()
	werewolf.hp = 1
	check(not b.actions.tame_targets(tamsin).has(bear), "not at full HP")
	check(b.actions.tame_candidates(tamsin).has(bear), "though a candidate")
	await open_menu_in_place(tamsin)
	var at: int = b.ui.menu_options.find("Tame")
	check(at >= 0 and b.ui.menu_disabled.has(at), "Tame shows greyed out")
	await press(KEY_X)
	await press(KEY_X)
	bear.hp = bear.max_hp / 2
	check(b.actions.tame_targets(tamsin).has(bear), "worn down to half: a Beast Tamer can Tame it")
	check(not b.actions.tame_targets(tamsin).has(werewolf), "never a transformed shapeshifter")
	check(b.actions.tame_targets(unit_named("Tamsin")).size() == 1 and b.actions.tame_targets(werewolf).is_empty(),
		"only Beast Tamers Tame")
	var level := bear.level
	await b.actions.do_tame(tamsin, bear)
	check(bear.team == Unit.Team.PLAYER and not bear.has_acted, "the bear joins her side, ready to act")
	var record: Dictionary = bear.steed_record
	check_eq([record.name, record.species, record.level], ["Old Bear", "Bear", level], "a mount record of its own")
	check(record.stats.str <= Mounts.cap("Bear", "str"), "within a mount's caps")
	check(b.actions.gains_exp(bear), "it earns mount EXP now")


## A player unit on `cell` that can ride (a Swordsman), not a Lord.
func _spawn_ally(cell: Vector2i, unit_name := "Ally") -> Unit:
	var u := Unit.create(unit_name, Unit.Team.PLAYER, cell, {"class": "Swordsman", "items": ["Cheap Sword"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 0, "def": 3})
	b.units_root.add_child(u)
	return u
