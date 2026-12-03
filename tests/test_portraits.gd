extends "res://tests/test_base.gd"
## Portraits (Portraits, tools/portrait_exporter.gd, data/portraits.cfg,
## data/portrait_rules.cfg): the data, the exported parts against the art, and composing
## (recolors, sides, offsets, shadows, masks, rules, generics).


func test_portrait_data() -> void:
	var seen := {}
	for role: String in Portraits.ROLES:
		var r: Dictionary = Portraits.ROLES[role]
		var keys: Array = r["keys"]
		check(keys.size() >= 2 and keys.size() <= Portraits.MAX_SHADES, "%s: 2 to %d shades" % [role, Portraits.MAX_SHADES])
		for k: String in keys:
			check(not seen.has(k), "%s: key %s is also %s's" % [role, k, seen.get(k)])
			seen[k] = role
		if r.has("ramp_of"):
			check(Portraits.ROLES.has(r.ramp_of) and not Portraits.ROLES[r.ramp_of].has("ramp_of"), "%s: takes the ramp of a role with its own" % role)
		elif not r.get("fixed", false):
			check(Portraits.RAMPS.has(Portraits.family(role)), "%s: family %s exists" % [role, Portraits.family(role)])
			check_eq(Portraits.ramp_names(role).front(), r.get("default", role), "%s: its own keys come first" % role)
			for ramp: String in Portraits.ramp_names(role):
				check_eq(Portraits.ramp_colors(role, ramp).size(), keys.size(), "%s/%s: stretched to its shades" % [role, ramp])
	for fam: String in Portraits.RAMPS:
		for ramp: String in Portraits.RAMPS[fam]:
			for c: String in Portraits.RAMPS[fam][ramp]:
				check(Color.html_is_valid(c), "%s/%s: %s is a color" % [fam, ramp, c])
	for slot: String in Portraits.SLOTS:
		check(Portraits.slots().has(slot), "[slots] %s is in the stack" % slot)
		var follows: String = Portraits.SLOTS[slot].get("follows", "")
		check(follows == "" or Portraits.slots().has(follows), "%s follows a slot" % slot)
		var targets := Portraits.mask_targets(slot)
		for piece: String in targets:
			for target: String in targets[piece]:
				check(Portraits.slots().has(target), "%s:%s masks a slot" % [slot, piece])
	for slot in Portraits.DISPLAY + Portraits.OPTIONAL:
		check(Portraits.slots().has(slot), "%s is in the stack" % slot)
	check_eq(Portraits.rule_problems(), [] as Array[String], "portrait_rules.cfg names real parts and fields")
	for name: String in Portraits.PRESETS:
		_check_recipe(Portraits.PRESETS[name], name)


func _check_recipe(recipe: Dictionary, what: String) -> void:
	for slot: String in recipe.get("parts", {}):
		var v: String = recipe.parts[slot]
		check(Portraits.PARTS.get(slot, {}).has(v) or (v == "" and Portraits.OPTIONAL.has(slot)),
			"%s: part %s/%s exists" % [what, slot, v])
	for role: String in recipe.get("ramps", {}):
		check(Portraits.ROLES.has(Portraits.base_role(role)), "%s: role %s exists" % [what, role])
		if Portraits.ROLES.has(Portraits.base_role(role)):
			check(Portraits.ramp_names(role).has(recipe.ramps[role]), "%s: ramp %s exists" % [what, recipe.ramps[role]])
	for slot: String in recipe.get("offsets", {}):
		check(Portraits.slots().has(slot), "%s: offset slot %s exists" % [what, slot])


func test_portrait_parts_match_the_art() -> void:
	# The exported parts are up to date with art/portraits/components/ (export again if not).
	var files := PortraitExporter.art_files()
	check(not files.is_empty(), "there's portrait art")
	for entry: Dictionary in files:
		var file: String = entry.file
		var slot: String = entry.slot
		check(Portraits.slots().has(slot), file + " is named after a slot, or in a slot's folder")
		var ase := AseFile.open(PortraitExporter.ART_DIR + file)
		check_eq(ase.error, "", file + " reads")
		check_eq(ase.size, Portraits.SIZE, file + ": the canvas is the portrait size")
		for layer in ase.layers:
			if layer.group or layer.name.begins_with("_") or not layer.cels.has(0):
				continue
			var name := PortraitExporter.parse_name(layer.name, slot)
			check(not name.has("error"), "%s: %s: %s" % [file, layer.name, name.get("error", "")])
			if name.has("error"):
				continue
			check_eq(PortraitExporter.check_pixels(layer.cels[0].image, name.piece, slot), [] as Array[String],
				"%s: %s: only key colors" % [file, layer.name])
			var part: Dictionary = Portraits.PARTS.get(slot, {}).get(name.variant, {}).get(name.piece, {})
			check(not part.is_empty(), "%s: %s is exported" % [file, layer.name])
			if part.is_empty():
				continue
			var exported := Image.new()
			exported.load_png_from_buffer(FileAccess.get_file_as_bytes(Portraits.PARTS_DIR + part.file))
			var image: Image = layer.cels[0].image
			var used := image.get_used_rect()
			check_eq(part.pos, layer.cels[0].pos + used.position, "%s: exported in place" % layer.name)
			exported.convert(Image.FORMAT_RGBA8)
			check(image.get_region(used).get_data() == exported.get_data(), "%s: the exported pixels are the art's" % layer.name)


func test_portrait_art_files() -> void:
	# <slot>.ase files and <slot>/ folders' files; "_" folders are skipped.
	var files := PortraitExporter.art_files()
	var top := Array(DirAccess.get_files_at(PortraitExporter.ART_DIR)).filter(func(f: String) -> bool: return f.ends_with(".ase"))
	for f: String in top:
		check(files.has({"file": f, "slot": f.get_basename()}), f + " is listed for its slot")
	for entry: Dictionary in files:
		var folder: String = entry.file.get_base_dir()
		check(folder == "" or entry.slot == folder, entry.file + ": a folder's files are its slot's")
		check(not folder.begins_with("_"), entry.file + ": \"_\" folders are skipped")


func test_portrait_exporter_checks() -> void:
	var skin: Array = Portraits.ROLES.skin["keys"]
	var image := Image.create_empty(3, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color(skin[9]))
	check_eq(PortraitExporter.check_pixels(image), [] as Array[String], "key colors pass")
	var near := Color(skin[9])
	near.r8 -= 1
	image.set_pixel(1, 0, near)
	image.set_pixel(2, 0, Color(Color(skin[9]), 0.5))
	check_eq(PortraitExporter.check_pixels(image).size(), 2, "a near-miss color and a semi-transparent pixel fail")
	image.set_pixel(1, 0, Color.BLACK)
	image.set_pixel(2, 0, Color.BLACK)
	check_eq(PortraitExporter.check_pixels(image, "mask"), [] as Array[String], "masks take any opaque color")
	image.set_pixel(1, 0, Color(Portraits.ROLES.hair["keys"][0]))
	image.set_pixel(2, 0, Color(skin[2]))
	check_eq(PortraitExporter.check_pixels(image, "shadow").size(), 1, "shadows take skin keys only")
	image.set_pixel(0, 0, Color(Portraits.ROLES.cloth1["keys"][0]))
	check_eq(PortraitExporter.check_pixels(image, "dye").size(), 1, "dyes take keys but skin's")
	image.set_pixel(2, 0, Color(Portraits.ROLES.outline_hot["keys"][0]))
	check_eq(PortraitExporter.check_pixels(image, "dye").size(), 1, "and not the outlines'")
	check_eq(PortraitExporter.parse_name("Plumed Helm:shadow", "hat"), {"variant": "plumed_helm", "piece": "shadow"}, "a piece")
	check_eq(PortraitExporter.parse_name("Spiky:back", "hair").piece, "back", "a stacked piece")
	check_eq(PortraitExporter.parse_name("Keen:left", "eyes").piece, "left", "a side")
	check_eq(PortraitExporter.parse_name("Long", "nose"), {"variant": "long", "piece": "main"}, "no piece")
	for bad in ["Long:sideways", "Long:back", "Two  Spaces", "Long:Shadow", "nose/long"]:
		check(PortraitExporter.parse_name(bad, "nose").has("error"), "\"%s\" is refused" % bad)


func test_portrait_recolor() -> void:
	var base := Portraits.default_recipe()
	var image := Portraits.compose(base)
	check_eq(image.get_size(), Portraits.SIZE, "the portrait size")
	check(_colors(image).has(Color(Portraits.ROLES.skin["keys"][9])), "unpicked, a role is painted in its own keys")
	var tan := base.duplicate(true)
	tan.ramps = {"skin": "tan"}
	var colors := _colors(Portraits.compose(tan))
	check(colors.has(Portraits.ramp_colors("skin", "tan")[9]), "tan skin is painted")
	check(not colors.has(Color(Portraits.ROLES.skin["keys"][9])), "...instead of the keys")
	# Each eye can have its own colors; unpicked, they follow the shared role.
	var odd := base.duplicate(true)
	odd.ramps = {"iris": "red", "iris_r": "green"}
	colors = _colors(Portraits.compose(odd))
	check(colors.has(Portraits.ramp_colors("iris", "red")[2]) and colors.has(Portraits.ramp_colors("iris", "green")[2]), "one red eye, one green")
	odd.ramps = {"iris": "red"}
	check(not _colors(Portraits.compose(odd)).has(Portraits.ramp_colors("iris", "green")[2]), "both red when only iris is picked")


func test_portrait_offsets() -> void:
	var r := _bare()
	var before := _owned(r, "eyes/")
	r.offsets = {"eyes": {"y": -2}}
	check_eq(_owned(r, "eyes/"), Rect2i(before.position + Vector2i(0, -2), before.size), "eyes up 2")
	r.offsets = {"eyes": {"spacing": 1}}
	check_eq(_owned(r, "eyes/"), before.grow_individual(0, 0, 1, 0), "the right eye 1 farther, the left stays")
	r.offsets = {"eyes": {"y": -1, "spacing": 2}, "brows": {"x": 1}}
	check_eq(Portraits.offset(r, "brows", "left"), Vector2i(1, -1), "brows follow their eye")
	check_eq(Portraits.offset(r, "brows", "right"), Vector2i(3, -1), "...on both sides")
	check_eq(Portraits.offset(r, "generic_eyes", "main"), Vector2i.ZERO, "generic eyes stay put")


func test_portrait_shadows() -> void:
	# A shadow darkens what's under it within its own ramp, by how dark its skin key is,
	# scaled to that ramp's length.
	var r := Portraits.default_recipe()
	var lit := Portraits.compose_layers(r, false)
	var shaded := Portraits.compose_layers(r)
	var changed := 0
	for at in lit.role.size():
		if lit.shade[at] != shaded.shade[at]:
			changed += 1
			check(shaded.role[at] == lit.role[at] and shaded.shade[at] < lit.shade[at], "pixel %d: darker in its own ramp" % at)
	check(changed > 0, "the hair casts a shadow")
	# Its strength: jaw/sharp's shadow, on the skin under it.
	var sharp: Dictionary = Portraits.PARTS.jaw.sharp
	check(sharp.has("shadow"), "jaw/sharp has a shadow")


func test_portrait_masks() -> void:
	var r := _bare()
	r.parts.hair = "spiky"
	var bare := _count(Portraits.compose_layers(r).owner, "hair/")
	r.parts.hat = "wizard_hat"
	var hatted := Portraits.compose_layers(r)
	var mask: Dictionary = Portraits.PARTS.hat.wizard_hat.mask
	for at in hatted.owner.size():
		if hatted.owner[at].begins_with("hair/"):
			var p: Vector2i = Vector2i(at % Portraits.SIZE.x, at / Portraits.SIZE.x) - mask.pos
			check(not _mask_has(mask.file, p), "no hair at %s under the hat's mask" % p)
	var left := _count(hatted.owner, "hair/")
	check(left > 0 and left < bare, "the hat cuts some hair (%d of %d left)" % [left, bare])
	# A hat with no mask piece hides the hair entirely.
	var saved: Dictionary = Portraits.PARTS.hat.wizard_hat
	var no_mask := saved.duplicate()
	no_mask.erase("mask")
	Portraits.PARTS.hat.wizard_hat = no_mask
	check(not Portraits.compose_layers(r).owner.has("hair/spiky:front"), "no mask: no hair")
	Portraits.PARTS.hat.wizard_hat = saved


func test_portrait_hats_hide_hair() -> void:
	# A hat hides the hair's front (the locks it cuts); its main piece (bangs, the hair
	# hugging the skull) and back stay, trimmed by the hat's mask.
	var r := _bare()
	r.parts.hair = "spiky"
	r.parts.hat = "beret"
	var layers := Portraits.compose_layers(r)
	check(not Array(layers.owner).any(func(o): return o == "hair/spiky:front"), "no bangs under a hat")
	check(Array(layers.owner).any(func(o): return o == "hair/spiky:back"), "...the back stays")
	check_eq(layers.hidden.get("hair:front"), "hat/beret", "...and the editor says who hid the front")
	check(not layers.hidden.has("hair:main"), "the main piece isn't hidden")
	r.parts.hair = "short"
	check(Array(Portraits.compose_layers(r).owner).any(func(o): return o == "hair/short"), "a main piece stays, under the mask")
	# Its shadow still lands where the front would have been (late in the stack, so on
	# the face's features too), wherever the hat doesn't cover it.
	r.parts.hair = "spiky"
	var with_hair := Portraits.compose_layers(r)
	r.parts.hair = ""
	var without := Portraits.compose_layers(r)
	r.parts.hair = "spiky"
	var darker := 0
	for at in with_hair.owner.size():
		var same_part: bool = with_hair.owner[at] == without.owner[at]
		if not with_hair.owner[at].begins_with("hair/") and same_part and with_hair.shade[at] < without.shade[at]:
			darker += 1
	check(darker > 0, "the hair's shadow still falls on the face under a hat (%d pixels)" % darker)
	# A circlet "shows" the front: its rule keeps the bangs.
	r.parts.hat = "circlet"
	check(Array(Portraits.compose_layers(r).owner).any(func(o): return o == "hair/spiky:front"), "a circlet keeps the bangs")
	check_eq(Portraits.hides("hat", "circlet"), [], "...it hides nothing")
	r.parts.hat = "wizard_hat"
	check(Array(Portraits.compose_layers(r).owner).any(func(o): return o == "hair/spiky:front"), "so does a brimmed hat")
	check_eq(Portraits.hides("hat", "helm"), ["hair:front", "ears", "earring"], "a helm: the slot's, then its own")


func test_portrait_collar_mask() -> void:
	# A clothes "collar" piece cuts hair, beards, hats and earrings, wherever they sit
	# in the stack; clothes without one cut nothing.
	var r := _bare()
	r.parts.hair = "long"
	var before := Portraits.compose_layers(r)
	var hair_at := Array(before.owner).find("hair/long:front")
	check(hair_at >= 0, "long hair has a front")
	var saved: Dictionary = Portraits.PARTS.clothes[r.parts.clothes]
	check_eq(Portraits.compose_layers(r).owner, before.owner, "no collar piece: nothing cut")
	var with_collar := saved.duplicate()
	var p := Vector2i(hair_at % Portraits.SIZE.x, hair_at / Portraits.SIZE.x)
	with_collar["collar"] = {"file": "test/collar", "pos": p}
	Portraits._pixels["test/collar"] = PackedInt32Array([0, 0, -1])
	Portraits.PARTS.clothes[r.parts.clothes] = with_collar
	var after := Portraits.compose_layers(r)
	Portraits.PARTS.clothes[r.parts.clothes] = saved
	Portraits._pixels.erase("test/collar")
	check(not after.owner[hair_at].begins_with("hair/"), "no hair under the collar (%s)" % after.owner[hair_at])
	for at in after.owner.size():
		if at != hair_at:
			check_eq(after.owner[at], before.owner[at], "only the collar's pixel changes (%d)" % at)
			if after.owner[at] != before.owner[at]:
				break
	check(Portraits.is_mask_piece("clothes", "collar") and not Portraits.is_mask_piece("hat", "collar"), "collar is clothes' mask piece")
	check(not PortraitExporter.parse_name("Robe:collar", "clothes").has("error"), "the exporter takes Robe:collar")
	check(PortraitExporter.parse_name("Helm:collar", "hat").has("error"), "...but not on a hat")
	var image := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color("ff00ff"))
	check_eq(PortraitExporter.check_pixels(image, "collar", "clothes"), [] as Array[String], "a collar takes any color")
	check_eq(PortraitExporter.check_pixels(image, "collar", "hat").size(), 1, "...a hat's collar isn't a mask")


func test_portrait_dye() -> void:
	# A mask's dye turns the skin under it (nose and jaw included) into the role it's
	# drawn in, keeping each shade's lightness; outlines stay, the mouth is cut away,
	# and what's stacked above the mask (the ears) keeps its skin.
	var r := _bare()
	var before := Portraits.compose_layers(r)
	var w := Portraits.SIZE.x
	var top := 50
	var cloth: int = Portraits._role_index["cloth1"]
	var dye := PackedInt32Array()
	for y in range(top, Portraits.SIZE.y):
		for x in w:
			dye.append_array([x, y, cloth * Portraits.MAX_SHADES + 2])
	Portraits._pixels["test/dye"] = dye
	Portraits._pixels["test/main"] = PackedInt32Array([0, 0, cloth * Portraits.MAX_SHADES])
	var saved: Dictionary = Portraits.PARTS.get("mask", {})
	Portraits.PARTS["mask"] = {"test": {"main": {"file": "test/main", "pos": Vector2i.ZERO},
		"dye": {"file": "test/dye", "pos": Vector2i.ZERO}}}
	r.parts["mask"] = "test"
	var after := Portraits.compose_layers(r)
	Portraits.PARTS["mask"] = saved
	Portraits._pixels.erase("test/dye")
	Portraits._pixels.erase("test/main")
	var skin: int = Portraits._role_index["skin"]
	var dyed := 0
	var kept_outline := 0
	for at in range(top * w, after.role.size()):
		var o: String = after.owner[at]
		check(not o.begins_with("mouth/"), "no mouth under the dye at %d" % at)
		if o.begins_with("ears/"):
			check_eq(after.role[at], before.role[at], "the ears are above the mask at %d" % at)
			continue
		check(after.role[at] != skin, "no skin left under the dye at %d (%s)" % [at, o])
		if before.role[at] == skin and not before.owner[at].begins_with("mouth/"):
			dyed += 1
			check_eq(after.role[at], cloth, "dyed cloth1 at %d" % at)
			check_eq(after.shade[at], roundi(Portraits._skin_lightness[before.shade[at]] * (Portraits.shades("cloth1") - 1)),
				"shade %d keeps its lightness at %d" % [before.shade[at], at])
		elif before.role[at] >= 0 and Portraits.ROLES.get(Portraits.role_name(before.role[at]), {}).get("fixed", false) 				and not before.owner[at].begins_with("mouth/"):
			kept_outline += 1
			check_eq(after.role[at], before.role[at], "the outline stays at %d" % at)
	check(dyed > 0 and kept_outline > 0, "some skin dyed (%d) and outlines kept (%d)" % [dyed, kept_outline])
	for at in range(1, top * w):
		check_eq(after.role[at], before.role[at], "nothing changes above the dye at %d" % at)


func test_portrait_masked_by() -> void:
	# Heavy armor's main piece sits above the head in the stack, but the head masks it.
	var r := _bare()
	r.parts.clothes = "heavy"
	var saved: Dictionary = Portraits.RULES
	var rules: Dictionary = saved.duplicate(true)
	rules.clothes.erase("heavy")
	Portraits.RULES = rules
	var over: PackedStringArray = Portraits.compose_layers(r).owner
	Portraits.RULES = saved
	var masked: PackedStringArray = Portraits.compose_layers(r).owner
	var head := r.duplicate(true)
	head.parts.clothes = ""
	var face: PackedStringArray = Portraits.compose_layers(head).owner
	var covered := 0
	for at in masked.size():
		if face[at].begins_with("head/"):
			check(masked[at] != "clothes/heavy", "no armor on the head at %d" % at)
			if over[at] == "clothes/heavy":
				covered += 1
	check(covered > 0, "without the rule, the armor covers some of the head (%d px)" % covered)
	check(Portraits.masked_by_for({"clothes": "heavy"}) == {"clothes": ["head"]}, "the rule is read")


func test_portrait_rules() -> void:
	var saved := Portraits.RULES
	# A jaw that moves the mouth (real data: jaw/soft moves it -1, -1).
	var r := _bare()
	r.parts.jaw = "sharp"
	var mouth := _owned(r, "mouth/")
	r.parts.jaw = "soft"
	check_eq(_owned(r, "mouth/").position, mouth.position + Vector2i(-1, -1), "jaw/soft moves the mouth")
	# Helms hide the ears and earrings.
	r.parts.hat = "helm"
	r.parts.earring = "drop"
	var layers := Portraits.compose_layers(r)
	check(not Array(layers.owner).any(func(o): return o.begins_with("ears/") or o.begins_with("earring/")), "a helm hides ears and earrings")
	check_eq(layers.hidden.get("ears"), "hat/helm", "...and says who hid them")
	# A file's rule: every hood (hat/hoods.ase) hangs its back behind the cape's and
	# drapes its front over a high collar.
	for hood: String in Portraits.FILES.hat.keys().filter(func(v): return Portraits.FILES.hat[v] == "hoods.ase"):
		check_eq(Portraits.rule("hat", hood).get("restack"), {"hat:back": "before cape:back", "hat": "after clothes:front"},
			hood + " takes hoods.ase's rule")
		var stack := Portraits.stack_for({"hat": hood, "clothes": "heavy"})
		check(stack.find(Portraits._entry("hat")) > stack.find(Portraits._entry("clothes:front")), hood + " is over the collar")
	var helmed := Portraits.stack_for({"hat": "helm", "clothes": "heavy"})
	check(helmed.find(Portraits._entry("hat")) < helmed.find(Portraits._entry("clothes:front")), "...a helm is under it")
	check(not Portraits.rule("hat", "helm").has("restack"), "...helms don't")
	# Restacking, excludes, requires, tags and roll, on made-up rules.
	Portraits.RULES = {
		"hair": {"spiky": {"tags": ["pointy"], "restack": {"ears": "before head"}}},
		"hat": {"wizard_hat": {"excludes": {"hair": ["pointy"]}}},
		"clothes": {"robe": {"requires": {"cape": [""]}}, "wrap": {"gender": "female"}},
		"nose": {"curved_shine": {"roll": false}}}
	check_eq(Portraits.rule_problems(), [] as Array[String], "the made-up rules are valid")
	# A variant's own fields beat its file's.
	Portraits.RULES = {"hat": {"hoods.ase": {"hides": ["ears"], "roll": false}, "hood": {"hides": []}}}
	check_eq(Portraits.rule("hat", "hood"), {"hides": [], "roll": false}, "a variant's own fields win over its file's")
	check_eq(Portraits.rule("hat", "low_hood").get("hides"), ["ears"], "...the file's fill in for the rest")
	Portraits.RULES = {
		"hair": {"spiky": {"tags": ["pointy"], "restack": {"ears": "before head"}}},
		"hat": {"wizard_hat": {"excludes": {"hair": ["pointy"]}}},
		"clothes": {"robe": {"requires": {"cape": [""]}}, "wrap": {"gender": "female"}},
		"nose": {"curved_shine": {"roll": false}}}
	var stack := Portraits.stack_for({"hair": "spiky"})
	check(stack.find("ears") < stack.find("head"), "hair/spiky puts the ears behind the head")
	check_eq(Portraits.clashes({"hair": "spiky", "hat": "wizard_hat"}).size(), 1, "a hat excludes pointy hair (a tag)")
	check_eq(Portraits.clashes({"hair": "bob", "hat": "wizard_hat"}), [] as Array[String], "...not other hair")
	check_eq(Portraits.clashes({"clothes": "robe", "cape": "cloak"}).size(), 1, "the robe needs no cape")
	check_eq(Portraits.clashes({"clothes": "robe", "cape": ""}), [] as Array[String], "...and is fine without")
	check(not Portraits.fits("clothes", "wrap", "male") and Portraits.fits("clothes", "wrap", "female"), "wrap is female only")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 60:
		var sex := Portraits.GENDERS[i % 2]
		var roll := Portraits.random_recipe(rng, {}, sex)
		check_eq(Portraits.clashes(roll.parts), [] as Array[String], "roll %d: no clashes" % i)
		check(roll.parts.nose != "curved_shine", "roll %d: never a roll: false part" % i)
		for slot: String in roll.parts:
			check(Portraits.fits(slot, roll.parts[slot], sex), "roll %d: %s/%s fits a %s" % [i, slot, roll.parts[slot], sex])
	# Rolls move parts within their slot's ranges, keeping the gaps (the mouth never
	# more than 1 from the nose: real data).
	Portraits.RULES = {}
	var saw_gap_edge := false
	for i in 200:
		var roll := Portraits.random_recipe(rng)
		for slot: String in roll.offsets:
			var ranges := Portraits.offset_ranges(slot, roll.parts[slot])
			for axis: String in roll.offsets[slot]:
				var v: int = roll.offsets[slot][axis]
				check(ranges.has(axis) and v >= ranges[axis][0] and v <= ranges[axis][1], "roll %d: %s %s within its range" % [i, slot, axis])
		check_eq(Portraits.gap_problems(roll), [] as Array[String], "roll %d: keeps the gaps" % i)
		var d: int = roll.offsets.get("mouth", {}).get("y", 0) - roll.offsets.get("nose", {}).get("y", 0)
		saw_gap_edge = saw_gap_edge or absi(d) == 1
	check(saw_gap_edge, "...though they reach its edges")
	check_eq(Portraits.gap_problems({"offsets": {"nose": {"y": 1}, "mouth": {"y": -1}}}).size(), 1, "nose down, mouth up breaks it")
	check_eq(Portraits.gap_problems({"offsets": {"nose": {"y": -1}, "mouth": {"y": 1}}}).size(), 1, "...so does nose up, mouth down")
	check_eq(Portraits.gap_problems({"offsets": {"nose": {"y": 1}, "mouth": {"y": 1}}}), [] as Array[String], "...not both down")
	check(not Portraits.compose_layers({"offsets": {"nose": {"y": 1}, "mouth": {"y": -1}}}).clashes.is_empty(), "the editor's clashes say so")
	check_eq(Portraits.offset({"offsets": {"nose": {"y": 1}}}, "facial_hair", "main"), Vector2i(0, 1), "moustaches follow the nose")
	# A variant's "offsets" gives its own ranges, axis by axis, over its slot's.
	Portraits.RULES = {"eyes": {"keen": {"offsets": {"y": [0, 0], "spacing": [2, 2]}}}}
	check_eq(Portraits.rule_problems(), [] as Array[String], "an offsets rule is valid")
	check_eq(Portraits.offset_ranges("eyes", "keen"), {"y": [0, 0], "spacing": [2, 2]}, "keen's eyes have their own ranges")
	check_eq(Portraits.offset_ranges("eyes", "stern"), Portraits.offset_ranges("eyes", ""), "...stern's are the slot's")
	for i in 20:
		var roll := Portraits.random_recipe(rng, {}, "", {"eyes": ["keen"]})
		check(roll.offsets.eyes.y == 0 and roll.offsets.eyes.spacing == 2, "roll %d: keen's eyes within their own ranges" % i)
	var bad := {"hat": {"nope": {}, "nope.ase": {}, "helm": {"colour": 1, "gender": "men", "hides": ["ear"], "moves": {"mouth": [1]},
		"excludes": {"hair": ["curly"]}, "restack": {"ears": "above hair"}, "offsets": {"z": [0, 1], "y": [1, -1]},
		"masked_by": {"wings": ["head"], "hair": ["hair"]}}}, "wings": {}}
	Portraits.RULES = bad
	check_eq(Portraits.rule_problems().size(), 13, "mistakes in the rules are found")
	Portraits.RULES = saved


func test_portrait_generic() -> void:
	var r := Portraits.default_recipe()
	var named := Portraits.compose_layers(r)
	var generic := Portraits.compose_layers(r, true, true)
	check(Array(named.owner).any(func(o): return o.begins_with("eyes/")), "a named portrait shows its eyes")
	check(not Array(generic.owner).any(func(o): return o.begins_with("eyes/") or o.begins_with("brows/")), "a generic's doesn't")
	check(Array(generic.owner).any(func(o): return o.begins_with("generic_eyes/")), "...it shows the generic eyes")
	check(not Portraits.recipe_slots().has("generic_eyes"), "recipes don't pick generic eyes")
	check_eq(Portraits.random_recipe(RandomNumberGenerator.new()).parts.has("generic_eyes"), false, "...nor do rolls")


func test_portrait_random() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var first := Portraits.random_recipe(rng)
	rng.seed = 42
	check_eq(Portraits.random_recipe(rng), first, "the same seed makes the same portrait")
	for i in 20:
		var r := Portraits.random_recipe(rng, {"skin": ["dark"]})
		_check_recipe(r, "random %d" % i)
		check_eq(r.ramps.skin, "dark", "pools narrow the picks")
	check_eq(Portraits.compose(first).get_size(), Portraits.SIZE, "and it composes")
	for name: String in Portraits.PRESETS:
		check_eq(Portraits.preset_image(name).get_size(), Portraits.SIZE, name + "'s portrait")


func test_portrait_outfits() -> void:
	check_eq(Portraits.rule_problems(), [] as Array[String], "outfits and color sets name real parts, ramps and sides")
	check_eq(Portraits.outfit_for("Guard"), "armored", "a class gets the first outfit that matches it")
	check_eq(Portraits.outfit_for("Lady"), "civilian", "...trainees before staff users")
	check_eq(Portraits.outfit_for("Mage"), "robed", "...by its weapons")
	check_eq(Portraits.outfit_for("Gallant"), "mounted", "...by its move type")
	var colors := {"skin": "tan", "hair": "black", "eye_l": "green", "eye_r": "brown"}
	for i in 30:
		var r := Portraits.for_unit(null, "Human", "male" if i % 2 else "female", colors, "", "Guard", "enemy")
		var outfit: Array = Portraits.OUTFITS.armored.parts.clothes
		check(outfit.has(r.parts.clothes), "an armored class rolls its outfit's clothes (%s)" % r.parts.clothes)
		check(Portraits.outfit_colors_for("enemy").any(func(id): return Portraits.OUTFIT_COLORS[id].cloth1 == r.ramps.cloth1),
			"an enemy's clothes come in an enemy color set (%s)" % r.ramps.cloth1)
		check(not r.ramps.has("sclera"), "the sclera keeps its default")
	var rng := RandomNumberGenerator.new()
	check(Portraits.random_recipe(rng, {}, "male", {"clothes": ["wrap"]}).parts.clothes != "wrap",
		"a pool with nothing the gender can wear rolls as usual")
	check_eq(Portraits.random_recipe(rng, {}, "", {"hat": [""]}).parts.hat, "", "\"\" in a pool leaves the slot empty")


func test_unit_portraits() -> void:
	var colors := {"skin": "tan", "hair": "black", "eye_l": "green", "eye_r": "brown"}
	var iris := Portraits.for_unit(null, "Human", "female", colors, "Iris", "Footman", "player")
	check_eq(iris.ramps.skin, "tan", "a rolled portrait keeps the unit's skin")
	check_eq([iris.ramps.hair, iris.ramps.iris_l, iris.ramps.iris_r], ["black", "green", "brown"], "...hair and each eye")
	for slot: String in iris.parts:
		check(Portraits.fits(slot, iris.parts[slot], "female"), "%s/%s fits her" % [slot, iris.parts[slot]])
	check_eq(Portraits.for_unit(null, "Human", "female", colors, "Iris", "Footman", "player"), iris, "a named unit rolls the same face every time")
	check_eq(Portraits.for_unit(null, "Lizal", "male", colors), {}, "races without parts get none")
	check_eq(Portraits.for_unit("Brother Aldo", "Lizal", "male", colors), {"preset": "Brother Aldo"}, "a roster can name a preset")
	check_eq(Vector2i(Portraits.unit_texture({"preset": "Brother Aldo"}).get_size()), Portraits.SIZE, "...which shows")
	var given := Portraits.for_unit({"parts": {"hair": "bob"}, "ramps": {"skin": "pale"}}, "Human", "male", colors)
	check_eq([given.parts.hair, given.ramps.skin, given.ramps.hair], ["bob", "pale", "black"], "a roster recipe keeps its picks; colors fill the rest")
	check(Portraits.unit_texture({}) == null, "no portrait, no texture")
	# A unit rolls one (generics show the generic eyes), and old saves get one.
	var u := Unit.create("Iris", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Footman", "race": "Human", "gender": "female",
		"colors": colors, "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	check_eq(u.portrait, Portraits.for_unit(null, "Human", "female", colors, "Iris", "Footman", "player", MapSprites.head_pools("Footman")),
		"Unit.create rolls it from its name, gender, colors, class, side and map head")
	check(u.portrait_texture() != null, "...and shows it")
	u.generic = true
	check(u.portrait_texture() != Portraits.unit_texture(u.portrait), "a generic's shows the generic eyes")
	var data := SaveGame.unit_to_dict(u)
	data.erase("portrait")
	var old := SaveGame.unit_from_dict(data)
	check(not old.portrait.is_empty(), "a unit from before portraits rolls one")
	u.free()
	old.free()


## The default recipe with nothing over the face: no hair, hat or facial hair.
func _bare() -> Dictionary:
	var r := Portraits.default_recipe()
	r.parts.merge({"hair": "", "hat": "", "facial_hair": "", "earring": "", "cape": ""}, true)
	return r


## The rectangle of the pixels a slot's parts draw ("eyes/").
func _owned(recipe: Dictionary, prefix: String) -> Rect2i:
	var layers := Portraits.compose_layers(recipe)
	var rect := Rect2i()
	for at in layers.owner.size():
		if layers.owner[at].begins_with(prefix):
			var p := Vector2i(at % Portraits.SIZE.x, at / Portraits.SIZE.x)
			rect = Rect2i(p, Vector2i.ONE) if rect.size == Vector2i.ZERO else rect.merge(Rect2i(p, Vector2i.ONE))
	return rect


func _count(owner: PackedStringArray, prefix: String) -> int:
	return Array(owner).filter(func(o): return o.begins_with(prefix)).size()


func _mask_has(file: String, p: Vector2i) -> bool:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(Portraits.PARTS_DIR + file))
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(p) and image.get_pixel(p.x, p.y).a8 > 0


func _colors(image: Image) -> Dictionary:
	var result := {}
	for y in image.get_height():
		for x in image.get_width():
			result[image.get_pixel(x, y)] = true
	return result


func test_portrait_highlight_follows_armor() -> void:
	check_eq(Portraits.ramp_names("highlight"), Portraits.ramp_names("armor1"), "highlight has armor1's ramps")
	for ramp: String in Portraits.ramp_names("armor1"):
		var r := {"ramps": {"armor1": ramp, "highlight": "gold"}}
		check_eq(Portraits.ramp_name(r, "highlight"), ramp, "highlight takes armor1's %s, never its own pick" % ramp)
		var colors: Array = Portraits.ramp_colors("highlight", ramp)
		check_eq(colors.size(), Portraits.shades("highlight"), "...with its own shade count (%s)" % ramp)
		var lightness: Array = colors.map(func(c): return Portraits._lab(c).x)
		for i in lightness.size() - 1:
			check(lightness[i] <= lightness[i + 1] + 0.5, "...darkest first (%s %d)" % [ramp, i])
		var armor: Array = Portraits.ramp_colors("armor1", ramp)
		check(lightness.back() >= Portraits._lab(armor.back()).x - 0.5, "...and its lightest is at least armor's (%s)" % ramp)
	# On armor1's own keys, highlight's keys keep their lightness.
	var keys: Array = Portraits.ROLES.highlight["keys"].map(func(h): return Portraits._lab(Color(h)).x)
	var steel: Array = Portraits.ramp_colors("highlight", Portraits.ramp_names("armor1").front())
	for i in keys.size():
		check(absf(Portraits._lab(steel[i]).x - keys[i]) < 3.0, "on steel, highlight %d keeps its key's lightness" % i)
	var rng := RandomNumberGenerator.new()
	check(not Portraits.random_recipe(rng).ramps.has("highlight"), "rolls don't pick it")


func test_portrait_combinations() -> void:
	var saved := Portraits.RULES
	Portraits.RULES = {
		"hair": {"bob": {"excludes": {"hat": ["helm", ""]}}, "spiky": {"requires": {"hat": ["kettle"]}}},
		"hat": {"helms.ase": {"tags": ["cheek_guards"], "excludes": {"earring": ["drop"]}}, "kettle": {"excludes": {"hair": ["swept"]}}}}
	# Only the pair's rules about each other count.
	check_eq(Portraits.pair_clashes("hair", "bob", "hat", "helm").size(), 1, "bob excludes the helm")
	check_eq(Portraits.pair_clashes("hat", "helm", "hair", "bob").size(), 1, "...either way round")
	check_eq(Portraits.pair_clashes("hair", "bob", "hat", "").size(), 1, "...and no hat at all")
	check_eq(Portraits.pair_clashes("hair", "bob", "hat", "kettle"), [] as Array[String], "...not the kettle")
	check_eq(Portraits.pair_clashes("hair", "spiky", "ears", "small"), [] as Array[String], "what it needs in another slot doesn't count")
	check_eq(Portraits.pair_clashes("hair", "spiky", "hat", "helm").size(), 1, "...what it needs in this one does")
	# Where a veto comes from decides what a click does.
	check_eq(PortraitCombos.veto_source("hair", "bob", "hat", "helm"), "mine", "bob's own line vetoes the helm")
	check_eq(PortraitCombos.veto_source("hair", "swept", "hat", "kettle"), "theirs", "the kettle's line vetoes swept")
	check_eq(PortraitCombos.veto_source("hair", "spiky", "hat", "helm"), "elsewhere", "a requires isn't one click")
	check_eq(PortraitCombos.veto_source("earring", "drop", "hat", "helm"), "elsewhere", "...nor is a file's rule")
	check_eq(PortraitCombos.veto_source("hair", "short", "hat", "helm"), "", "short and the helm are allowed")
	# Writing: comments and file rules stay; a variant's first excludes start from its file's.
	var doc := CfgDocument.new()
	doc.parse("; top\n[hat]\n; every helm\nhelms.ase={\"tags\": [\"cheek_guards\"], \"excludes\": {\"earring\": [\"drop\"]}}\n; the kettle\nkettle={\"excludes\": {\"hair\": [\"swept\"]}}\n")
	PortraitCombos.set_exclude(doc, "hat", "helm", "hair", "short", true)
	check_eq(doc.values("hat").get("helm"), {"excludes": {"earring": ["drop"], "hair": ["short"]}}, "a helm's first veto keeps its file's excludes")
	check_eq(doc.values("hat").get("helms.ase"), {"tags": ["cheek_guards"], "excludes": {"earring": ["drop"]}}, "...and the file's line is read and kept")
	PortraitCombos.set_exclude(doc, "hat", "kettle", "hair", "swept", false)
	check(doc.text().contains("; the kettle\nkettle={}"), "allowing the last veto keeps a commented line, emptied")
	PortraitCombos.set_exclude(doc, "hat", "helm", "hair", "short", false)
	check_eq(doc.values("hat").get("helm"), {"excludes": {"earring": ["drop"]}}, "allowing it again")
	PortraitCombos.set_exclude(doc, "ears", "small", "hat", "", true)
	check_eq(doc.values("ears").get("small"), {"excludes": {"hat": [""]}}, "a new section for a slot without rules; (none) can be vetoed")
	PortraitCombos.set_exclude(doc, "ears", "small", "hat", "", false)
	check(not doc.values("ears").has("small"), "an uncommented line left empty goes")
	check(doc.text().begins_with("; top\n[hat]\n; every helm\nhelms.ase="), "comments are kept")
	Portraits.RULES = saved
