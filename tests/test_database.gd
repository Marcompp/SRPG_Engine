extends "res://tests/test_base.gd"
## The database editor's groundwork (tools/cfg_document.gd, tools/class_database.gd):
## editing data files without losing their comments, the class checks, and renaming
## a class everywhere (as dry runs: tests never write the data).


func test_documents_keep_their_text() -> void:
	for path in ClassDatabase._files("res://data/", ["cfg"]):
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
	db.set_field("Swordsman", "promotes_to", ["Gendarme", "Nobody"])
	db.set_field("Equestrian", "weapons", ["spear"])
	db.set_field("Swordsman", "skills", ["Not A Skill"])
	var found := "\n".join(db.problems())
	for expected in ["promotes to Gendarme, which isn't a promoted foot class", "unknown class Nobody",
			"Horse line: sword riders become Equestrian, which can't wield sword", "unknown skill Not A Skill"]:
		check(found.contains(expected), "flags: " + expected)
	check(db.dirty, "unsaved changes")
	db.set_field("Swordsman", "skills", [])
	check(not db.get_entry("Swordsman").has("skills"), "an empty value removes the field")
	check(db.name_problem("Guard") != "" and db.name_problem("A/B") != "" and db.name_problem("Fencer") == "", "names")
	check(db.is_mounted("Equestrian") and db.is_mounted("Gendarme") and not db.is_mounted("Swordsman"),
		"mounted classes come from the mount lines")
	check("\n".join(db.references("Equestrian")).contains("sword riders of Horse"), "Equestrian is used by the Horse line")
	check_eq(db.delete("Equestrian"), db.references("Equestrian"), "and can't be deleted while it is")


func test_rename_is_exact() -> void:
	var db := ClassDatabase.new()
	var result := db.rename("Wayfarer", "Pilgrim", true)
	check_eq(result.errors, [], "no errors")
	var texts: Dictionary = result.texts
	check_eq(texts.keys().map(func(p: String) -> String: return p.get_file()).filter(func(f: String) -> bool:
		return f != "renames.cfg"), ["map_sprites.cfg", "mount_families.cfg", "classes.cfg"], "only the files that use the class")
	check(texts["res://data/mount_families.cfg"].contains("\"staff\": \"Pilgrim\"}"), "the Horse line")
	var classes := CfgDocument.new()
	classes.parse(texts[ClassDatabase.CLASSES_FILE])
	check(classes.has_section("Pilgrim") and not classes.has_section("Wayfarer"), "the class is renamed")
	check_eq(classes.section_names().find("Pilgrim"), Classes.DATA.keys().find("Wayfarer"), "in its place")
	var before := FileAccess.get_file_as_string(ClassDatabase.CLASSES_FILE).split("
")
	var after: PackedStringArray = texts[ClassDatabase.CLASSES_FILE].split("
")
	var changed := []
	for i in mini(before.size(), after.size()):
		if before[i] != after[i]:
			changed.append(after[i])
	check_eq(changed, ["[Pilgrim]"],
		"nothing else in classes.cfg changes")
	check(texts[ClassDatabase.SPRITES_FILE].contains("\"Pilgrim\": [4, 3]"), "its sprite")
	var renames: Dictionary = ClassDatabase._parsed(texts[ClassDatabase.RENAMES_FILE]).classes
	check(renames.get("Wayfarer") == "Pilgrim" and renames.get("Battlemage") == "Pilgrim" and not renames.has("Pilgrim"),
		"saves follow, older renames lead to the new name, and an old name that's a class again stops being renamed")
	check(not db.dirty and db.doc.has_section("Wayfarer"), "a dry run changes nothing")
	# Rosters: classes change, unit names don't.
	result = db.rename("Thug", "Bandit", true)
	var frozen: String = result.texts["res://data/levels/frozen_pass.cfg"]
	check(frozen.contains("\"name\": \"Raider\", \"cell\": Vector2i(3, 0), \"class\": \"Bandit\""), "roster classes")
	check(result.texts.has(ClassDatabase.BONUSES_FILE) == CfgDocument.open(ClassDatabase.BONUSES_FILE).has_section("Thug"),
		"promotion bonuses when it has one")
	var roster := {"players": [{"name": "Raider", "class": "Brigand", "mount": {"species": "Horse", "class": "Brigand"}},
		{"base_class": "Brigand", "mounts": {"Horse": "Brigand"}}]}
	check_eq(ClassDatabase._renamed_refs(roster, "Brigand", "Bandit"), {"players": [{"name": "Raider", "class": "Bandit",
		"mount": {"species": "Horse", "class": "Bandit"}}, {"base_class": "Bandit", "mounts": {"Horse": "Bandit"}}]},
		"every roster key that names a class")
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
