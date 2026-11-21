extends "res://tests/test_base.gd"
## The database editor's groundwork (tools/cfg_document.gd, tools/class_database.gd):
## editing data files without losing their comments, the class checks, and renaming
## a class everywhere (as dry runs: tests never write the data).


func test_documents_keep_their_text() -> void:
	for path in ClassDatabase.files("res://data/", ["cfg"]):
		var source := FileAccess.get_file_as_string(path)
		var doc := CfgDocument.new()
		doc.parse(source)
		check(doc.text() == source or doc.text() == source + doc.newline, "%s reads and writes back as it was" % path)
	var doc := CfgDocument.new()
	doc.parse("; top\n\n; Group\n[A]\n; about x\nx=[1, 2]\ny={10: \"S\"}\n\n[B]\nz=\"b\"\n")
	check_eq(doc.values("A"), {"x": [1, 2], "y": {10: "S"}}, "values as GDScript")
	doc.set_value("A", "x", [1, 2])
	doc.set_value("A", "y", {10: "S", 20: "T"})
	doc.set_value("B", "w", 1.5)
	doc.set_value("B", "z", null)
	check_eq(doc.text(), "; top\n\n; Group\n[A]\n; about x\nx=[1, 2]\ny={10: \"S\", 20: \"T\"}\n\n[B]\nw=1.5\n",
		"changed keys on one line, comments kept, removed keys gone")
	doc.add_section("C", "A")
	doc.move_section("C", -1)
	check_eq(doc.section_names(), ["C", "A", "B"] as Array[String], "add after, move up")
	check(doc.text().begins_with("; top\n\n; Group\n[C]\n\n[A]"), "the group comment stays on top")
	doc.remove_section("C")
	check(doc.text().begins_with("; top\n\n; Group\n[A]"), "and passes on when its section goes")


func test_class_table_checks_out() -> void:
	var db := ClassDatabase.new()
	check_eq(db.problems(), [] as Array[String], "the shipped classes have no problems")
	check_eq(db.ids(), Array(Classes.DATA.keys()), "in file order")
	db.set_field("Swordsman", "promotes_to", ["Chevalier", "Nobody"])
	db.set_field("Gallant", "weapons", ["spear"])
	db.set_field("Swordsman", "skills", ["Not A Skill"])
	var found := "\n".join(db.problems())
	for expected in ["promotes to Chevalier, which isn't a promoted foot class", "unknown class Nobody",
			"Horse line: sword riders become Gallant, which can't wield sword", "unknown skill Not A Skill"]:
		check(found.contains(expected), "flags: " + expected)
	check(db.dirty, "unsaved changes")
	db.set_field("Swordsman", "skills", [])
	check(not db.get_entry("Swordsman").has("skills"), "an empty value removes the field")
	check(db.name_problem("Guard") != "" and db.name_problem("A/B") != "" and db.name_problem("Pikeman") == "", "names")
	check(db.is_mounted("Gallant") and db.is_mounted("Chevalier") and not db.is_mounted("Swordsman"),
		"mounted classes come from the mount lines")
	check("\n".join(db.references("Gallant")).contains("sword riders of Horse"), "Gallant is used by the Horse line")
	check("\n".join(db.references("Mariner")).contains("Chevalier dismounts to it"), "and the Mariner by unhorsed Chevaliers")
	check_eq(db.delete("Gallant"), db.references("Gallant"), "and can't be deleted while it is")


func test_rename_is_exact() -> void:
	var db := ClassDatabase.new()
	var result := db.rename("Wayfarer", "Nomad", true)
	check_eq(result.errors, [], "no errors")
	var texts: Dictionary = result.texts
	check_eq(texts.keys().map(func(p: String) -> String: return p.get_file()).filter(func(f: String) -> bool:
		return f != "renames.cfg"), ["map_sprites.cfg", "mount_families.cfg", "classes.cfg"], "only the files that use the class")
	check(texts["res://data/mount_families.cfg"].contains("\"staff\": \"Nomad\"}"), "the Horse line")
	var classes := CfgDocument.new()
	classes.parse(texts[ClassDatabase.CLASSES_FILE])
	check(classes.has_section("Nomad") and not classes.has_section("Wayfarer"), "the class is renamed")
	check_eq(classes.section_names().find("Nomad"), Classes.DATA.keys().find("Wayfarer"), "in its place")
	var before := FileAccess.get_file_as_string(ClassDatabase.CLASSES_FILE).split("
")
	var after: PackedStringArray = texts[ClassDatabase.CLASSES_FILE].split("
")
	var changed := []
	for i in mini(before.size(), after.size()):
		if before[i] != after[i]:
			changed.append(after[i])
	check_eq(changed, ["[Nomad]"],
		"nothing else in classes.cfg changes")
	check(texts[ClassDatabase.SPRITES_FILE].contains("\"Nomad\": [4, 0]"), "its sprite")
	var renames: Dictionary = ClassDatabase.parsed(texts[ClassDatabase.RENAMES_FILE]).classes
	check(renames.get("Wayfarer") == "Nomad" and not renames.has("Nomad"),
		"saves follow, and an old name that's a class again stops being renamed")
	check(not db.dirty and db.doc.has_section("Wayfarer"), "a dry run changes nothing")
	# Rosters: classes change, unit names don't.
	result = db.rename("Brute", "Bandit", true)
	renames = ClassDatabase.parsed(result.texts[ClassDatabase.RENAMES_FILE]).classes
	check(renames.get("Brigand") == "Bandit" and renames.get("Thug") == "Bandit", "older renames lead to the new name")
	var frozen: String = result.texts["res://data/levels/frozen_pass.cfg"]
	check(frozen.contains("\"name\": \"Raider\", \"cell\": Vector2i(3, 0), \"class\": \"Bandit\""), "roster classes")
	check(result.texts.has(ClassDatabase.BONUSES_FILE) == CfgDocument.open(ClassDatabase.BONUSES_FILE).has_section("Brute"),
		"promotion bonuses when it has one")
	var roster := {"players": [{"name": "Raider", "class": "Brigand", "mount": {"species": "Horse", "class": "Brigand"}},
		{"base_class": "Brigand", "mounts": {"Horse": "Brigand"}}]}
	check_eq(ClassDatabase._renamed_refs(roster, "Brigand", "Bandit"), {"players": [{"name": "Raider", "class": "Bandit",
		"mount": {"species": "Horse", "class": "Bandit"}}, {"base_class": "Bandit", "mounts": {"Horse": "Bandit"}}]},
		"every roster key that names a class")
	# Races that can't take it.
	result = db.rename("Phantom", "Shade", true)
	check(result.texts.has(ClassDatabase.RACES_FILE), "races.cfg's bans")
	var races := ClassDatabase.parsed(result.texts[ClassDatabase.RACES_FILE])
	check(races.Stoneborn.banned.has("Shade") and not races.Stoneborn.banned.has("Phantom"), "the ban follows the class")
	check(db.references("Phantom").has("races.cfg: Stoneborn can't take it"), "and counts as a use of it")
	check(db.rename("Wayfarer", "Guard", true).errors.size() == 1 and db.rename("Nobody", "X", true).errors.size() == 1,
		"no rename onto a class or from a missing one")


func test_renamed_classes_load() -> void:
	var lord := unit_named("Lord")
	var data := SaveGame.unit_to_dict(lord)
	var renamed: Dictionary = Classes.RENAMED
	if renamed.is_empty():
		return
	var old: String = renamed.keys()[0]
	data.unit_class = old
	data.base_class = old
	var u := SaveGame.unit_from_dict(data)
	check_eq(u.unit_class, Classes.current_id(old), "a save from before a rename loads the new class")
	u.free()


func test_renamed_items_spells_and_skills_load() -> void:
	var lord := unit_named("Lord")
	var data := SaveGame.unit_to_dict(lord)
	# A save from before the 2026-11-03 renames: its items are full copies, old stats too.
	var old_sword := Items.make("Cheap Sword")
	old_sword.name = "Iron Sword"
	old_sword.uses = 7
	old_sword.mt = 1
	data.items = [old_sword, {"name": "Chest Key", "kind": "key", "uses": 1}, Items.make("Silver Sword")]
	data.spells = ["Fire", "Heal"]
	data.personal_skills = ["Lethality"]
	data.learn_table = {20: "Lethality"}
	data.spell_table = {5: "Thunder"}
	var u := SaveGame.unit_from_dict(data)
	check_eq(u.items.map(func(it): return it.name), ["Cheap Sword", "Small Key", "Silver Sword"], "items take their new names")
	check(u.items[0].uses == 7 and u.items[0].mt == Weapons.DATA["Cheap Sword"].mt, "made again from the data, uses kept")
	check_eq(u.spells, ["Ember", "Heal"] as Array[String], "spells too")
	check_eq(u.personal_skills, ["Coup de Grâce"] as Array[String], "and skills")
	check(u.learn_table[20] == "Coup de Grâce" and u.spell_table[5] == "Spark", "and the level-up tables")
	u.free()
	var objects := [{"type": "chest", "item": "Killing Edge"}, {"type": "shop", "stock": ["Antitoxin", "Potion"]},
		{"type": "shop", "stock": [{"item": "Antitoxin", "count": 0}]}]
	SaveGame.migrate_objects(objects)
	check(objects[0].item == "Lethal Sword" and objects[1].stock == ["Antidote", "Potion"], "chests and shops in a suspend")
	check_eq(objects[2].stock, [{"item": "Antidote", "count": 0}], "limited stock too, with what's left")


func test_mount_tables() -> void:
	var db := MountDatabase.new()
	check_eq(db.problems(), [] as Array[String], "the shipped mounts have no problems")
	check_eq(db.merged(), Mounts.SPECIES, "merged as the game loads them")
	check_eq(db.species_of("Beast"), ["Bear", "Warg"] as Array[String], "a family's variants")
	check_eq(db.family_of("Pegasus"), "Pegasus", "a plain variant's family is the one named like it")
	db.set_field(false, "Warg", "mov", 8)
	check_eq(db.merged().Warg.mov, 8, "a variant's change shows in the preview")
	db.set_field(false, "Warg", "mov", null)
	check_eq(db.merged().Warg.mov, db.get_family("Beast").mov, "and clearing it inherits again")
	db.set_field(false, "Warg", "tags", ["-horse"])
	db.set_field(false, "Warg", "colors", {"fur": ["plaid"]})
	var found := "\n".join(db.problems())
	check(found.contains("removes horse, which Beast doesn't have") and found.contains("no fur ramp called plaid"), "flags bad changes")
	check(db.references("Beast", true).size() == 2 and not db.delete("Beast", true).is_empty(), "a family with species stays")


func test_mount_renames() -> void:
	var db := MountDatabase.new()
	var result := db.rename("Pegasus", "Skyhorse", false, true)
	check_eq(result.errors, [], "renaming a species: no errors")
	var texts: Dictionary = result.texts
	check(texts[MountDatabase.SPECIES_FILE].contains("[Skyhorse]\nfamily=\"Pegasus\""), "the plain variant now names its family")
	var castle: String = texts.get("res://data/levels/castle_keep.cfg", "")
	check(castle.contains("\"species\": \"Skyhorse\"") and castle.contains("\"name\": \"Pegasus\""),
		"rosters ride it under its new name; a unit named Pegasus keeps its name")
	check(ClassDatabase.parsed(texts[ClassDatabase.RENAMES_FILE]).species == {"Horse": "Rouncey", "Pegasus": "Skyhorse"}, "saves follow")
	check(db.species.has_section("Pegasus") and not db.dirty, "a dry run changes nothing")
	result = db.rename("Gryphon", "Griffin", true, true)
	check_eq(result.errors, [], "renaming a family: no errors")
	var sp := ClassDatabase.parsed(result.texts[MountDatabase.SPECIES_FILE])
	check(sp.Gryphon.family == "Griffin" and sp.Hippogryph.family == "Griffin", "its variants follow")
	check(ClassDatabase.parsed(result.texts[MountDatabase.FAMILIES_FILE]).has("Griffin"), "the family is renamed")
	check_eq(MountDatabase._renamed({"mounts": {"Gryphon": "Stormer"}}, "Gryphon", "Griffin", true),
		{"mounts": {"Griffin": "Stormer"}}, "roster pairings follow a family")
	check_eq(Mounts._current("Old", {"New": {}}, {"Old": "New"}), "New", "saved mounts take the new name")


func test_mount_editor_tab() -> void:
	var tab := MountEditorTab.new()
	root.add_child(tab)
	await process_frame
	tab._select("Warg", false)
	tab._set_value("mov", 9)
	await process_frame
	check(tab.db.dirty and tab.db.merged().Warg.mov == 9, "a field edit changes the preview")
	check(tab._result.text.contains("MOV 9"), "the Result panel shows the merged variant")
	tab._set_value("riders.tier", "promoted")
	await process_frame
	check_eq(tab.db.get_species("Warg").riders, {"tier": "promoted"}, "a rider rule is set on its own")
	check_eq(MountEditorTab._parse("str: 2, agi: x", "stats"), "!agi needs a whole number.", "bad input is refused")
	tab.queue_free()
