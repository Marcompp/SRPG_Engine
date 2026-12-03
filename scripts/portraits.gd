class_name Portraits
extends RefCounted
## Portraits put together from layered parts and painted from color ramps (design:
## docs/portraits.md). Parts are drawn in key colors (data/portraits.cfg [roles]) in
## art/portraits/components/ (<slot>.ase, <slot>/*.ase); tools/portrait_exporter.gd exports them to
## portraits/parts/. Every pixel is composed as a (role, shade) pair and colored at the
## end, so shadows and recolors work with any ramps. data/portrait_rules.cfg says
## which parts go together, who wears them, and how one moves or restacks another.
##
## A recipe says which parts, ramps and offsets make a portrait (all keys optional):
##   {"parts": {"hair": "spiky", "hat": ""},   ; "" leaves an optional slot empty
##    "ramps": {"skin": "tan", "iris": "brown", "iris_r": "green"},
##    "offsets": {"eyes": {"x": 0, "y": -1, "spacing": 1}}}
## A slot it doesn't name gets its first variant, or stays empty if it's optional.
## Display slots (generic_eyes) aren't picked by recipes: a generic's portrait shows
## them instead of the eyes and brows it still has, for when it's recruited.
## Named characters' recipes are in data/portrait_presets.cfg (made with
## tools/portrait_editor.tscn).

const PARTS_DIR := "res://portraits/parts/"
const BAKED_DIR := "res://portraits/baked/"
## A pixel packs role * MAX_SHADES + shade; each role has as many shades as keys.
const MAX_SHADES := 16
## Pieces on one side: their sided roles (iris -> iris_l) and spacing apply.
const SIDES := {"left": "_l", "right": "_r"}
## Pieces that change what's under them instead of adding pixels: darker, lighter,
## (a mask) where the slots it cuts can't be, or (a dye) skin recolored to the role
## each of its pixels is drawn in, shading kept.
const EFFECTS: Array[String] = ["shadow", "light", "mask", "dye"]
const GENDERS: Array[String] = ["male", "female"]
## Rule fields portrait_rules.cfg can use (its header explains them).
const RULE_FIELDS: Array[String] = ["gender", "tags", "excludes", "requires", "hides", "shows", "restack", "moves", "masked_by", "offsets", "roll"]
const OFFSET_AXES: Array[String] = ["x", "y", "spacing"]
## What an outfit's "when" can match a unit's class by (portraits.cfg [outfits]).
const OUTFIT_WHEN: Array[String] = ["trainee", "move", "tags", "weapons"]

static var STACK: Array[String]
static var OPTIONAL: Array[String]
static var DISPLAY: Array[String]
static var ROLES: Dictionary
static var SLOTS: Dictionary
## The ramp families in portrait_ramps.cfg (4 colors each), as written.
static var RAMPS: Dictionary
static var PRESETS: Dictionary
## {slot: {variant: rule}} from portrait_rules.cfg.
static var RULES: Dictionary
## What units roll by class (portraits.cfg [outfits]) and the colors their clothes
## come in, by side ([outfit_colors]).
static var OUTFITS: Dictionary
static var OUTFIT_COLORS: Dictionary
## The canvas every part is placed on (the art's size).
static var SIZE := Vector2i(112, 98)
## Exported parts: {slot: {variant: {piece: {"file", "pos"}}}}; the plain piece is "main".
static var PARTS: Dictionary
## Which art file each exported variant is from: {slot: {variant: "hoods.ase"}}.
static var FILES: Dictionary

## Role names, sided ones included (iris, iris_l, iris_r...); a pixel stores an index.
static var _role_names: Array[String] = []
static var _role_index := {}
## Per role index: its base role's shade count, and whether it's fixed.
static var _shades := PackedInt32Array()
static var _fixed: Array[bool] = []
## Key color (as an int) -> [base role index, shade].
static var _key_of := {}
## Base role -> {ramp name: Array of Colors}, its own keys first.
static var _ramps := {}
## Per skin shade, its lightness among the skin keys (0 darkest .. 1 lightest): where
## a dye places it on another role's shades.
static var _skin_lightness: Array[float] = []
## Part file -> PackedInt32Array of (x, y, role index * MAX_SHADES + shade) triples
## (-1 for a color that isn't a key, which only effect pieces have).
static var _pixels := {}
static var _textures := {}


static func _static_init() -> void:
	reload()


## Reads the data and the exported parts again (the editor calls it after an export).
static func reload() -> void:
	STACK = GameData.strings("portraits", "stack", "order")
	OPTIONAL = GameData.strings("portraits", "stack", "optional")
	DISPLAY = GameData.strings("portraits", "stack", "display")
	ROLES = GameData.section("portraits", "roles")
	SLOTS = GameData.section("portraits", "slots")
	RAMPS = GameData.entries("portrait_ramps")
	PRESETS = GameData.entries("portrait_presets")
	RULES = GameData.entries("portrait_rules")
	OUTFITS = GameData.section("portraits", "outfits")
	OUTFIT_COLORS = GameData.section("portraits", "outfit_colors")
	_role_names.clear()
	_role_index.clear()
	_shades.clear()
	_fixed.clear()
	_key_of.clear()
	_ramps.clear()
	for role: String in ROLES:
		var names := [role]
		if ROLES[role].get("sides", false):
			names.append_array(SIDES.values().map(func(suffix): return role + suffix))
		for n: String in names:
			_role_index[n] = _role_names.size()
			_role_names.append(n)
			_shades.append(ROLES[role]["keys"].size())
			_fixed.append(ROLES[role].get("fixed", false))
		var keys: Array = ROLES[role]["keys"]
		for shade in keys.size():
			_key_of[Color(keys[shade]).to_rgba32()] = [_role_index[role], shade]
		if not ROLES[role].get("fixed", false):
			_ramps[role] = _role_ramps(role)
	_skin_lightness.clear()
	if ROLES.has("skin"):
		var lightness: Array = ROLES.skin["keys"].map(func(h): return _lab(Color(h)).x)
		var lo: float = lightness.min()
		var hi: float = lightness.max()
		for l: float in lightness:
			_skin_lightness.append((l - lo) / (hi - lo) if hi > lo else 0.0)
	PARTS = {}
	FILES = {}
	var index := ConfigFile.new()
	if index.load(PARTS_DIR + "index.cfg") == OK:
		SIZE = index.get_value("canvas", "size", SIZE)
		for path: String in index.get_section_keys("files") if index.has_section("files") else []:
			var slot := path.get_slice("/", 0).get_basename()
			for variant: String in index.get_value("files", path):
				FILES.get_or_add(slot, {})[variant] = path.get_file()
		for slot in index.get_sections():
			if not slot in ["canvas", "files"]:
				PARTS[slot] = {}
				for variant in index.get_section_keys(slot):
					PARTS[slot][variant] = index.get_value(slot, variant)
	_pixels.clear()
	_textures.clear()


## The slots portraits are made of, back to front, without pieces ("hair:back" -> "hair").
static func slots() -> Array[String]:
	var result: Array[String] = []
	for entry in STACK:
		var slot := entry.get_slice(":", 0)
		if not result.has(slot):
			result.append(slot)
	return result


## The slots a recipe picks (all but the display ones).
static func recipe_slots() -> Array[String]:
	return slots().filter(func(slot): return not DISPLAY.has(slot))


## [role, shade] for a key color, or [] if it isn't one.
static func key(color: Color) -> Array:
	var k: Array = _key_of.get(color.to_rgba32(), [])
	return [] if k.is_empty() else [_role_names[k[0]], k[1]]


## The role a compose_layers() "role" index stands for (iris_l...), or "".
static func role_name(index: int) -> String:
	return _role_names[index] if index >= 0 and index < _role_names.size() else ""


## How many shades a role (sided or not) has.
static func shades(role: String) -> int:
	return ROLES[base_role(role)]["keys"].size()


## The family a role (sided or not) paints from.
static func family(role: String) -> String:
	var base := base_role(role)
	return ROLES[base].get("family", base)


static func base_role(role: String) -> String:
	for suffix: String in SIDES.values():
		if role.ends_with(suffix) and ROLES.has(role.trim_suffix(suffix)):
			return role.trim_suffix(suffix)
	return role


## The ramps a role can be painted with: its own keys (named its "default") first.
static func ramp_names(role: String) -> Array:
	return _ramps.get(base_role(role), {}).keys()


## A ramp's colors as long as the role has shades, darkest first.
static func ramp_colors(role: String, ramp: String) -> Array:
	var ramps: Dictionary = _ramps.get(base_role(role), {})
	return ramps.get(ramp, ramps.values().front() if not ramps.is_empty() else [])


## The ramp a recipe paints `role` with: its own pick, else the shared role's (for
## sided roles), else the role's own keys.
static func ramp_name(recipe: Dictionary, role: String) -> String:
	var of: String = ROLES.get(base_role(role), {}).get("ramp_of", "")
	if of != "":
		return ramp_name(recipe, of)
	var ramps: Dictionary = recipe.get("ramps", {})
	var names := ramp_names(role)
	for r in [role, base_role(role)]:
		if names.has(ramps.get(r, "")):
			return ramps[r]
	return names.front() if not names.is_empty() else ""


## The variant a recipe uses in `slot` ("" for none).
static func variant(recipe: Dictionary, slot: String) -> String:
	var variants: Dictionary = PARTS.get(slot, {})
	var picked: String = recipe.get("parts", {}).get(slot, "" if OPTIONAL.has(slot) else "?")
	if variants.has(picked) or (picked == "" and OPTIONAL.has(slot)):
		return picked
	return "" if variants.is_empty() else variants.keys().front()


## A variant's name for people: "plumed_helm" -> "Plumed Helm".
static func label(variant_id: String) -> String:
	return variant_id.capitalize()


## A variant's rule from portrait_rules.cfg ({} if it has none): its own fields, over
## its art file's ("hoods.ase").
static func rule(slot: String, variant_id: String) -> Dictionary:
	var rules: Dictionary = RULES.get(slot, {})
	var own: Dictionary = rules.get(variant_id, {})
	var file: String = FILES.get(slot, {}).get(variant_id, "")
	return rules[file].merged(own, true) if rules.has(file) else own


## "male", "female" or "both".
static func gender(slot: String, variant_id: String) -> String:
	return rule(slot, variant_id).get("gender", "both")


## Whether a variant can be worn by `sex` ("" for anyone; an empty slot always fits).
static func fits(slot: String, variant_id: String, sex: String) -> bool:
	return sex == "" or variant_id == "" or gender(slot, variant_id) in ["both", sex]


## Whether the variant in `slot` is `name` or carries it as a tag; "" means empty.
static func matches(slot: String, variant_id: String, name: String) -> bool:
	if name == "":
		return variant_id == ""
	return variant_id != "" and (variant_id == name or rule(slot, variant_id).get("tags", []).has(name))


## Why these parts ({slot: variant}) can't go together, by their excludes and requires.
static func clashes(parts: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for slot: String in parts:
		var v: String = parts[slot]
		if v == "":
			continue
		var r := rule(slot, v)
		for other: String in r.get("excludes", {}):
			var o: String = parts.get(other, "")
			if r.excludes[other].any(func(n): return matches(other, o, n)):
				result.append("%s/%s can't go with %s" % [slot, v, "no " + other if o == "" else other + "/" + o])
		for other: String in r.get("requires", {}):
			var o: String = parts.get(other, "")
			if not r.requires[other].any(func(n): return matches(other, o, n)):
				result.append("%s/%s needs %s: %s" % [slot, v, other, " or ".join(r.requires[other].map(func(n): return n if n != "" else "none"))])
	return result


## Why two parts can't go together, by their rules about each other alone (not what
## either needs in other slots). `a` or `b` can be "" (an empty slot).
static func pair_clashes(slot_a: String, a: String, slot_b: String, b: String) -> Array[String]:
	var result: Array[String] = []
	for side in [[slot_a, a, slot_b, b], [slot_b, b, slot_a, a]]:
		var slot: String = side[0]
		var v: String = side[1]
		var other: String = side[2]
		var o: String = side[3]
		if v == "":
			continue
		var r := rule(slot, v)
		if r.get("excludes", {}).get(other, []).any(func(n): return matches(other, o, n)):
			result.append("%s/%s can't go with %s" % [slot, v, "no " + other if o == "" else other + "/" + o])
		if r.get("requires", {}).has(other) and not r.requires[other].any(func(n): return matches(other, o, n)):
			result.append("%s/%s needs %s: %s" % [slot, v, other, " or ".join(r.requires[other].map(func(n): return n if n != "" else "none"))])
	return result


## What's drawn: {"parts": {slot: variant}, "hidden": {slot or "slot:piece": "slot/variant"
## that hid it}}. A generic shows its display slots instead of its eyes and brows; a
## part's "hides" (and its slot's, less what its "shows" keeps) leaves slots or pieces
## out. A hidden piece is only listed when the part it's from has it.
static func worn(recipe: Dictionary, generic := false) -> Dictionary:
	var parts := {}
	for slot in slots():
		parts[slot] = "" if DISPLAY.has(slot) else variant(recipe, slot)
	if generic:
		parts["eyes"] = ""
		parts["brows"] = ""
		for slot in DISPLAY:
			parts[slot] = variant(recipe, slot)
	var hidden := {}
	var hidden_pieces := {}
	for slot: String in parts:
		if parts[slot] != "":
			for h: String in hides(slot, parts[slot]):
				(hidden_pieces if h.contains(":") else hidden)[h] = "%s/%s" % [slot, parts[slot]]
	for h: String in hidden:
		parts[h] = ""
	for h: String in hidden_pieces:
		var slot := h.get_slice(":", 0)
		if parts.get(slot, "") != "" and not _hidden_piece_names(h).filter(func(p): return PARTS[slot][parts[slot]].has(p)).is_empty():
			hidden[h] = hidden_pieces[h]
	return {"parts": parts, "hidden": hidden}


## What a part leaves out while it's worn: its slot's "hides" in [slots], less what its
## rule "shows", then its rule's own "hides". Slots, or "slot:piece" for one piece.
static func hides(slot: String, variant_id: String) -> Array:
	var r := rule(slot, variant_id)
	var shows: Array = r.get("shows", [])
	var result: Array = SLOTS.get(slot, {}).get("hides", []).filter(func(h): return not shows.has(h))
	for h in r.get("hides", []):
		if not result.has(h):
			result.append(h)
	return result


## The pieces a "slot:piece" hide leaves out: "slot:main" its main and side pieces.
static func _hidden_piece_names(target: String) -> Array:
	var piece := target.get_slice(":", 1)
	return ["main", "left", "right"] if piece == "main" else [piece]


## The stack with the worn parts' "restack" rules applied.
static func stack_for(parts: Dictionary) -> Array[String]:
	var stack: Array[String] = STACK.duplicate()
	for slot: String in parts:
		if parts[slot] == "":
			continue
		var restack: Dictionary = rule(slot, parts[slot]).get("restack", {})
		for target: String in restack:
			var how: PackedStringArray = str(restack[target]).split(" ")
			var t := _entry(target)
			var anchor := _entry(how[1]) if how.size() == 2 else ""
			if t == anchor or not stack.has(t) or not stack.has(anchor) or not how[0] in ["after", "before"]:
				continue
			stack.erase(t)
			stack.insert(stack.find(anchor) + (1 if how[0] == "after" else 0), t)
	return stack


## {stack entry: [stack entries]}: the worn parts' "masked_by" rules, merged. An
## entry's pixels are hidden where the listed entries draw, wherever those sit.
static func masked_by_for(parts: Dictionary) -> Dictionary:
	var result := {}
	for slot: String in parts:
		if parts[slot] == "":
			continue
		var masked: Dictionary = rule(slot, parts[slot]).get("masked_by", {})
		for target: String in masked:
			var by: Array = result.get(_entry(target), [])
			for m in masked[target]:
				if not by.has(_entry(m)):
					by.append(_entry(m))
			result[_entry(target)] = by
	return result


## {"slot" or "slot:piece": Vector2i}: the worn parts' "moves", added up.
static func moves_for(parts: Dictionary) -> Dictionary:
	var result := {}
	for slot: String in parts:
		if parts[slot] == "":
			continue
		var moves: Dictionary = rule(slot, parts[slot]).get("moves", {})
		for target: String in moves:
			result[target] = result.get(target, Vector2i.ZERO) + Vector2i(moves[target][0], moves[target][1])
	return result


## How far a piece moves: its slot's offset and rule moves plus those of the slots it
## follows, plus moves of that piece alone; spacing moves right pieces right (the left
## ones stay, so the left eye keeps its place).
static func offset(recipe: Dictionary, slot: String, piece: String, moves := {}) -> Vector2i:
	var total: Vector2i = moves.get(slot + ":" + piece, Vector2i.ZERO)
	var spacing := 0
	var seen := {}
	while slot != "" and not seen.has(slot):
		seen[slot] = true
		var o: Dictionary = recipe.get("offsets", {}).get(slot, {})
		total += Vector2i(o.get("x", 0), o.get("y", 0)) + moves.get(slot, Vector2i.ZERO)
		spacing += o.get("spacing", 0)
		slot = SLOTS.get(slot, {}).get("follows", "")
	if piece == "right":
		total.x += spacing
	return total


## A recipe with every slot's first variant that fits `sex`, leaving out optional slots
## a random portrait usually leaves empty (hats, capes...), and the default ramps.
static func default_recipe(sex := "") -> Dictionary:
	var parts := {}
	for slot in recipe_slots():
		var options: Array = PARTS.get(slot, {}).keys().filter(func(v): return fits(slot, v, sex))
		if OPTIONAL.has(slot) and SLOTS.get(slot, {}).get("chance", 0.5) < 0.5:
			parts[slot] = ""
		elif not options.is_empty():
			parts[slot] = options.front()
	return {"parts": parts, "ramps": {}, "offsets": {}}


## A random recipe for `sex` ("" for either). `pools` narrows the ramp picks, by role
## or family: {"skin": ["tan", "brown"], "cloth": ["red"]}. `part_pools` narrows the
## part picks by slot (an outfit's "parts": "" leaves an optional slot empty, and a
## variant listed twice is twice as likely); a slot with nothing in it that fits `sex`
## rolls as usual. Parts that clash or have "roll": false are never picked.
static func random_recipe(rng: RandomNumberGenerator, pools := {}, sex := "", part_pools := {}) -> Dictionary:
	var parts := {}
	for _attempt in 50:
		parts = {}
		for slot in recipe_slots():
			var all: Array = PARTS.get(slot, {}).keys().filter(func(v): return rule(slot, v).get("roll", true))
			var options: Array = all.filter(func(v): return fits(slot, v, sex))
			var listed: Array = part_pools.get(slot, []).filter(func(v): return options.has(v) or (v == "" and OPTIONAL.has(slot)))
			if not listed.is_empty():
				parts[slot] = listed[rng.randi() % listed.size()]
			elif OPTIONAL.has(slot):
				parts[slot] = options[rng.randi() % options.size()] \
					if not options.is_empty() and rng.randf() < SLOTS.get(slot, {}).get("chance", 0.5) else ""
			elif not (options if not options.is_empty() else all).is_empty():
				var pick: Array = options if not options.is_empty() else all
				parts[slot] = pick[rng.randi() % pick.size()]
		if clashes(parts).is_empty():
			break
	var ramps := {}
	for role: String in ROLES:
		if ROLES[role].get("fixed", false) or ROLES[role].has("ramp_of") or not (ROLES[role].get("roll", true) or pools.has(role)):
			continue
		var options: Array = pools.get(role, pools.get(family(role), ramp_names(role)))
		options = options.filter(func(r): return ramp_names(role).has(r))
		if not options.is_empty():
			ramps[role] = options[rng.randi() % options.size()]
	# [slots] order first (as rolls always went, so seeded faces stay the same), then
	# slots only a variant's rule moves.
	var order: Array = SLOTS.keys()
	order.append_array(parts.keys().filter(func(s): return not SLOTS.has(s)))
	var offsets := {}
	var ranges := {}
	for slot: String in order:
		if not parts.has(slot):
			continue
		var o := {}
		ranges[slot] = offset_ranges(slot, parts[slot])
		for axis: String in ranges[slot]:
			o[axis] = rng.randi_range(ranges[slot][axis][0], ranges[slot][axis][1])
		if not o.is_empty():
			offsets[slot] = o
	# A slot that broke a gap picks again, within both its range and the gap.
	for slot: String in order:
		for other: String in SLOTS.get(slot, {}).get("gap", {}):
			for axis: String in SLOTS[slot].gap[other]:
				var mine: int = offsets.get(slot, {}).get(axis, 0)
				var theirs: int = offsets.get(other, {}).get(axis, 0)
				var gap: Array = SLOTS[slot].gap[other][axis]
				if mine - theirs >= gap[0] and mine - theirs <= gap[1]:
					continue
				var own: Array = ranges.get(slot, {}).get(axis, [0, 0])
				var lo: int = maxi(own[0], theirs + gap[0])
				var hi: int = mini(own[1], theirs + gap[1])
				offsets.get_or_add(slot, {})[axis] = rng.randi_range(lo, hi) if lo <= hi else clampi(theirs + gap[0], own[0], own[1])
	return {"parts": parts, "ramps": ramps, "offsets": offsets}


## Why a recipe's offsets break the [slots] gaps, if they do.
static func gap_problems(recipe: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var offsets: Dictionary = recipe.get("offsets", {})
	for slot: String in SLOTS:
		for other: String in SLOTS[slot].get("gap", {}):
			for axis: String in SLOTS[slot].gap[other]:
				var gap: Array = SLOTS[slot].gap[other][axis]
				var d: int = offsets.get(slot, {}).get(axis, 0) - offsets.get(other, {}).get(axis, 0)
				if d < gap[0] or d > gap[1]:
					result.append("%s %s is %+d from the %s's (keep it %d to %d)" % [slot, axis, d, other, gap[0], gap[1]])
	return result


## The ranges a random roll picks `variant_id`'s offsets from: {axis: [min, max]}. Its
## rule's "offsets" give them, axis by axis, over its slot's ([slots] x, y, spacing);
## an axis neither gives doesn't move.
static func offset_ranges(slot: String, variant_id: String) -> Dictionary:
	var result := {}
	var own: Dictionary = rule(slot, variant_id).get("offsets", {}) if variant_id != "" else {}
	for axis in OFFSET_AXES:
		var range_: Array = own.get(axis, SLOTS.get(slot, {}).get(axis, []))
		if range_.size() == 2:
			result[axis] = range_
	return result


## The portrait a recipe makes. `shadows` false leaves out shadow pieces (to compare);
## `generic` shows the display slots instead of the eyes and brows.
static func compose(recipe: Dictionary, shadows := true, generic := false) -> Image:
	return compose_layers(recipe, shadows, generic).image


## compose() with what's under each pixel, for tools: {"image", "role" and "shade"
## (per pixel, role -1 for none), "owner" (per pixel, "slot/variant:piece"),
## "hidden" (worn()'s), "clashes"}.
static func compose_layers(recipe: Dictionary, shadows := true, generic := false) -> Dictionary:
	var w := SIZE.x
	var n := SIZE.x * SIZE.y
	var role := PackedInt32Array()
	role.resize(n)
	role.fill(-1)
	var shade := PackedInt32Array()
	shade.resize(n)
	var owner := PackedStringArray()
	owner.resize(n)
	var worn_ := worn(recipe, generic)
	var parts: Dictionary = worn_.parts
	var moves := moves_for(parts)
	var skin_shades := shades("skin")
	# Pieces left out by a "slot:piece" hide: {slot: [piece names]}.
	var skip := {}
	for h: String in worn_.hidden:
		if h.contains(":"):
			skip.get_or_add(h.get_slice(":", 0), []).append_array(_hidden_piece_names(h))

	# Where each slot can't be: the mask pieces of the parts that cut it. A part with
	# no "mask" piece cuts where it dyes, else everywhere; other mask pieces (a
	# collar's) cut nothing when the part doesn't have them.
	var cuts := {}
	for slot: String in parts:
		if parts[slot] == "":
			continue
		var pieces: Dictionary = PARTS[slot][parts[slot]]
		var targets := mask_targets(slot)
		for mask_piece: String in targets:
			var by := mask_piece
			if not pieces.has(mask_piece):
				if mask_piece != "mask":
					continue
				by = "dye" if pieces.has("dye") else ""
			var cut := PackedByteArray()
			cut.resize(n)
			if by == "":
				cut.fill(1)
			else:
				var origin: Vector2i = pieces[by].pos + offset(recipe, slot, by, moves)
				var px := _part_pixels(pieces[by].file)
				for i in range(0, px.size(), 3):
					var x := origin.x + px[i]
					var y := origin.y + px[i + 1]
					if x >= 0 and y >= 0 and x < w and y < SIZE.y:
						cut[y * w + x] = 1
			for target: String in targets[mask_piece]:
				var merged: PackedByteArray = cuts.get(target, cut)
				if cuts.has(target):
					for i in n:
						merged[i] |= cut[i]
				cuts[target] = merged

	# Where a stack entry is masked_by others: the pixels those draw.
	var under := {}
	var masked_by := masked_by_for(parts)
	for target: String in masked_by:
		var hide := PackedByteArray()
		hide.resize(n)
		for by: String in masked_by[target]:
			var slot := by.get_slice(":", 0)
			var v: String = parts.get(slot, "")
			if v == "":
				continue
			var pieces: Dictionary = PARTS[slot][v]
			var cut: PackedByteArray = cuts.get(slot, PackedByteArray())
			for piece: String in _entry_pieces(by, pieces).filter(func(p): return not skip.get(slot, []).has(p)):
				var origin: Vector2i = pieces[piece].pos + offset(recipe, slot, piece, moves)
				var px := _part_pixels(pieces[piece].file)
				for i in range(0, px.size(), 3):
					var x := origin.x + px[i]
					var y := origin.y + px[i + 1]
					if x >= 0 and y >= 0 and x < w and y < SIZE.y and px[i + 2] >= 0 							and (cut.is_empty() or not cut[y * w + x]):
						hide[y * w + x] = 1
		under[target] = hide

	for entry in stack_for(parts):
		var slot := entry.get_slice(":", 0)
		var v: String = parts.get(slot, "")
		if v == "":
			continue
		var pieces: Dictionary = PARTS[slot][v]
		var at_piece := entry.get_slice(":", 1) if entry.contains(":") else "main"
		var skipped: Array = skip.get(slot, [])
		var names := _entry_pieces(entry, pieces).filter(func(p): return not skipped.has(p))
		# A hidden frontmost piece still places the part's dye and shading, so they land
		# where they would have.
		if names.is_empty() and at_piece != _top_piece(pieces):
			continue
		var cut: PackedByteArray = cuts.get(slot, PackedByteArray())
		var hide: PackedByteArray = under.get(entry, PackedByteArray())
		# Dyes, then shadows and lights, land just before the part's frontmost piece.
		# A dye turns the skin under it into its pixel's role, each shade placed by its
		# lightness among the skin keys. A shading pixel is a skin key: the darker, the
		# stronger, scaled to the ramp it lands on.
		if at_piece == _top_piece(pieces) and pieces.has("dye") and not skipped.has("dye"):
			var origin: Vector2i = pieces.dye.pos + offset(recipe, slot, "dye", moves)
			var px := _part_pixels(pieces.dye.file)
			var skin: int = _role_index["skin"]
			for i in range(0, px.size(), 3):
				var x := origin.x + px[i]
				var y := origin.y + px[i + 1]
				if x < 0 or y < 0 or x >= w or y >= SIZE.y or px[i + 2] < 0:
					continue
				var at := y * w + x
				if role[at] != skin:
					continue
				var r := px[i + 2] / MAX_SHADES
				role[at] = r
				shade[at] = roundi(_skin_lightness[shade[at]] * (_shades[r] - 1))
		if at_piece == _top_piece(pieces):
			for effect in ["shadow", "light"]:
				if not pieces.has(effect) or skipped.has(effect) or (effect == "shadow" and not shadows):
					continue
				var origin: Vector2i = pieces[effect].pos + offset(recipe, slot, effect, moves)
				var px := _part_pixels(pieces[effect].file)
				for i in range(0, px.size(), 3):
					var x := origin.x + px[i]
					var y := origin.y + px[i + 1]
					if x < 0 or y < 0 or x >= w or y >= SIZE.y or px[i + 2] < 0:
						continue
					var at := y * w + x
					if role[at] < 0 or _fixed[role[at]] or (not cut.is_empty() and cut[at]):
						continue
					if _role_names[px[i + 2] / MAX_SHADES] != "skin":
						continue
					var strength := skin_shades - 1 - px[i + 2] % MAX_SHADES
					var step := roundi(float(strength) * _shades[role[at]] / skin_shades)
					shade[at] = clampi(shade[at] + (-step if effect == "shadow" else step), 0, _shades[role[at]] - 1)
		for piece: String in names:
			var origin: Vector2i = pieces[piece].pos + offset(recipe, slot, piece, moves)
			var px := _part_pixels(pieces[piece].file)
			var what := "%s/%s%s" % [slot, v, "" if piece == "main" else ":" + piece]
			for i in range(0, px.size(), 3):
				var x := origin.x + px[i]
				var y := origin.y + px[i + 1]
				if x < 0 or y < 0 or x >= w or y >= SIZE.y or px[i + 2] < 0:
					continue
				var at := y * w + x
				if (not cut.is_empty() and cut[at]) or (not hide.is_empty() and hide[at]):
					continue
				var r := px[i + 2] / MAX_SHADES
				if SIDES.has(piece):
					r = _role_index.get(_role_names[r] + SIDES[piece], r)
				role[at] = r
				shade[at] = px[i + 2] % MAX_SHADES
				owner[at] = what

	var colors := []
	for r in _role_names.size():
		var base := base_role(_role_names[r])
		var hexes: Array = ROLES[base]["keys"] if _fixed[r] else ramp_colors(base, ramp_name(recipe, _role_names[r]))
		colors.append(hexes.map(func(h): return h if h is Color else Color(h)))
	var image := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for at in n:
		if role[at] >= 0:
			var c: Array = colors[role[at]]
			image.set_pixel(at % w, at / w, c[mini(shade[at], c.size() - 1)])
	return {"image": image, "role": role, "shade": shade, "owner": owner, "hidden": worn_.hidden,
		"clashes": clashes(parts) + gap_problems(recipe)}


## compose() as a texture, cached by recipe.
static func texture(recipe: Dictionary, generic := false) -> ImageTexture:
	var k := var_to_str([recipe, generic])
	if not _textures.has(k):
		_textures[k] = ImageTexture.create_from_image(compose(recipe, true, generic))
	return _textures[k]


## A unit's portrait (Unit.portrait), {} for none: `given` is the roster's "portrait"
## (a preset's name, a recipe, or null to roll one). Units of races without parts
## ([units] races) get none. A roll is for the unit's gender and keeps its colors;
## `seed_name` (a named unit's name) makes it the same in every map, "" rolls anew.
## Its parts come from its class's outfit (outfit_for()), with `head_pieces` (its map
## head's: MapSprites.head_pools) over those slots, and its clothes' colors from a set
## its side (a Factions.KEYS value) can wear.
static func for_unit(given: Variant, race: String, sex: String, colors: Dictionary, seed_name := "",
		unit_class := "", side := "", head_pieces := {}) -> Dictionary:
	if given is String:
		assert(PRESETS.has(given), "no portrait preset \"%s\"" % given)
		return {"preset": given}
	var unit_data := GameData.section("portraits", "units")
	if given == null and not unit_data.get("races", []).has(race):
		return {}
	var recipe: Dictionary
	if given is Dictionary:
		recipe = given.duplicate(true)
	else:
		var rng := RandomNumberGenerator.new()
		if seed_name == "":
			rng.randomize()
		else:
			rng.seed = hash(seed_name + "/" + race)
		var pools := {}
		var sets := outfit_colors_for(side)
		if not sets.is_empty():
			var colors_set: Dictionary = OUTFIT_COLORS[sets[rng.randi() % sets.size()]]
			for role: String in colors_set:
				if role != "sides":
					pools[role] = colors_set[role] if colors_set[role] is Array else [colors_set[role]]
		var outfit: Dictionary = OUTFITS.get(outfit_for(unit_class), {})
		recipe = random_recipe(rng, pools, sex if GENDERS.has(sex) else "", outfit.get("parts", {}).merged(head_pieces, true))
	var ramps: Dictionary = recipe.get_or_add("ramps", {})
	var by_color: Dictionary = unit_data.get("colors", {})
	for key: String in by_color:
		var role: String = by_color[key]
		if colors.get(key, "") != "" and ramp_names(role).has(colors[key]) and (given == null or not ramps.has(role)):
			ramps[role] = colors[key]
	if ramps.has("iris_l"):
		ramps["iris"] = ramps.iris_l
	return recipe


## The parts of a portrait as for_unit() takes or gives it: a preset's name, a recipe,
## or {"preset": name}. {} for anything else.
static func parts_of(portrait: Variant) -> Dictionary:
	if portrait is String:
		return PRESETS.get(portrait, {}).get("parts", {})
	if portrait is Dictionary:
		return PRESETS.get(portrait.preset, {}).get("parts", {}) if portrait.has("preset") else portrait.get("parts", {})
	return {}


## The outfit ([outfits]) a class rolls its portrait from: the first whose "when"
## matches it (any of its fields), or "" for none (anything goes).
static func outfit_for(unit_class: String) -> String:
	var c: Dictionary = Classes.DATA.get(unit_class, {})
	for id: String in OUTFITS:
		var when: Dictionary = OUTFITS[id].get("when", {})
		if when.is_empty() or (when.has("trainee") and c.get("trainee", false) == when.trainee) \
				or when.get("move", []).has(c.get("move", "")) \
				or when.get("tags", []).any(func(t): return c.get("tags", []).has(t)) \
				or when.get("weapons", []).any(func(w): return c.get("weapons", []).has(w)):
			return id
	return ""


## The clothes' color sets ([outfit_colors]) `side` can roll: those without "sides" or
## naming it.
static func outfit_colors_for(side: String) -> Array:
	return OUTFIT_COLORS.keys().filter(func(id): return not OUTFIT_COLORS[id].has("sides") or OUTFIT_COLORS[id].sides.has(side))


## The texture a unit's portrait (for_unit()'s) shows, or null for none.
static func unit_texture(portrait: Dictionary, generic := false) -> Texture2D:
	if portrait.is_empty():
		return null
	if portrait.has("preset"):
		var k: String = "preset/" + portrait.preset
		if not _textures.has(k):
			_textures[k] = ImageTexture.create_from_image(preset_image(portrait.preset))
		return _textures[k]
	return texture(portrait, generic)


## A named character's portrait: its baked PNG if it has one, else its recipe.
static func preset_image(name: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(baked_path(name))
	if not bytes.is_empty():
		var image := Image.new()
		if image.load_png_from_buffer(bytes) == OK:
			return image
	return compose(PRESETS.get(name, {}))


static func baked_path(name: String) -> String:
	return BAKED_DIR + name.validate_filename() + ".png"


## Mistakes in portrait_rules.cfg: unknown slots, variants, tags, fields or layers.
static func rule_problems() -> Array[String]:
	var problems: Array[String] = []
	for id: String in OUTFITS:
		var where := "[outfits] " + id
		for field: String in OUTFITS[id].get("when", {}):
			if not OUTFIT_WHEN.has(field):
				problems.append("%s: when %s isn't one of %s" % [where, field, OUTFIT_WHEN])
		for slot: String in OUTFITS[id].get("parts", {}):
			if not recipe_slots().has(slot):
				problems.append("%s: %s isn't a slot" % [where, slot])
				continue
			for v: String in OUTFITS[id].parts[slot]:
				if not PARTS.get(slot, {}).has(v) and not (v == "" and OPTIONAL.has(slot)):
					problems.append("%s: %s has no variant \"%s\"" % [where, slot, v])
	for slot: String in SLOTS:
		for other in SLOTS[slot].get("hides", []):
			if not other is String or not _hide_target_ok(other):
				problems.append("[slots] %s: hides %s, not a slot or slot:piece" % [slot, other])
		var masks = SLOTS[slot].get("masks", [])
		if not (masks is Array or masks is Dictionary):
			problems.append("[slots] %s: masks should be [slots] or {mask piece: [slots]}" % slot)
		else:
			var targets := mask_targets(slot)
			for piece in targets:
				if SIDES.has(piece) or (EFFECTS.has(piece) and piece != "mask") or STACK.has("%s:%s" % [slot, piece]) or piece == "main":
					problems.append("[slots] %s: masks %s, a piece that's drawn or shades" % [slot, piece])
				if not targets[piece] is Array or not targets[piece].all(func(t): return t is String and slots().has(t)):
					problems.append("[slots] %s: masks %s should list slots" % [slot, piece])
		var gaps = SLOTS[slot].get("gap", {})
		if not gaps is Dictionary:
			problems.append("[slots] %s: gap should be {slot: {axis: [min, max]}}" % slot)
			continue
		for other: String in gaps:
			if not recipe_slots().has(other) or other == slot:
				problems.append("[slots] %s: gap names %s, not another slot" % [slot, other])
				continue
			if not gaps[other] is Dictionary:
				problems.append("[slots] %s: gap %s should be {axis: [min, max]}" % [slot, other])
				continue
			for axis in gaps[other]:
				var range_ = gaps[other][axis]
				if not OFFSET_AXES.has(axis) or not (range_ is Array and range_.size() == 2
						and range_.all(func(v): return v is int or v is float) and range_[0] <= range_[1]):
					problems.append("[slots] %s: gap %s %s should be one of %s: [min, max]" % [slot, other, axis, OFFSET_AXES])
	for id: String in OUTFIT_COLORS:
		var where := "[outfit_colors] " + id
		for role: String in OUTFIT_COLORS[id]:
			if role == "sides":
				for side: String in OUTFIT_COLORS[id].sides:
					if not Factions.KEYS.values().has(side):
						problems.append("%s: no side \"%s\"" % [where, side])
				continue
			if not _ramps.has(role):
				problems.append("%s: %s isn't a role with ramps" % [where, role])
				continue
			if ROLES[role].has("ramp_of"):
				problems.append("%s: %s takes %s's ramp" % [where, role, ROLES[role].ramp_of])
				continue
			var names: Array = OUTFIT_COLORS[id][role] if OUTFIT_COLORS[id][role] is Array else [OUTFIT_COLORS[id][role]]
			for n: String in names:
				if not ramp_names(role).has(n):
					problems.append("%s: %s has no ramp \"%s\"" % [where, role, n])
	for slot: String in RULES:
		if not PARTS.has(slot):
			problems.append("[%s] isn't a slot with parts" % slot)
			continue
		for v: String in RULES[slot]:
			var where := "[%s] %s" % [slot, v]
			var r = RULES[slot][v]
			if v.ends_with(".ase"):
				if not FILES.get(slot, {}).values().has(v):
					problems.append("%s: no such file with %s parts" % [where, slot])
			elif not PARTS[slot].has(v):
				problems.append("%s: no such variant" % where)
			if not r is Dictionary:
				problems.append(where + ": a rule is a {...}")
				continue
			for field: String in r:
				if not RULE_FIELDS.has(field):
					problems.append("%s: unknown field \"%s\"" % [where, field])
			if not r.get("gender", "both") in ["male", "female", "both"]:
				problems.append(where + ": gender is male, female or both")
			for field in ["excludes", "requires"]:
				for other: String in r.get(field, {}):
					if not PARTS.has(other):
						problems.append("%s: %s names %s, not a slot" % [where, field, other])
						continue
					for name: String in r[field][other]:
						if name != "" and not PARTS[other].has(name) \
								and not PARTS[other].keys().any(func(o): return rule(other, o).get("tags", []).has(name)):
							problems.append("%s: %s %s has no variant or tag \"%s\"" % [where, field, other, name])
			for field in ["hides", "shows"]:
				for other: String in r.get(field, []):
					if not _hide_target_ok(other):
						problems.append("%s: %s %s, not a slot or slot:piece" % [where, field, other])
			for target: String in r.get("restack", {}):
				var how := str(r.restack[target]).split(" ")
				if not STACK.has(_entry(target)) or how.size() != 2 or not how[0] in ["after", "before"] or not STACK.has(_entry(how[1])):
					problems.append("%s: restack %s: \"%s\" should be \"after|before slot:piece\" in the stack" % [where, target, r.restack[target]])
			var masked = r.get("masked_by", {})
			if not masked is Dictionary:
				problems.append("%s: masked_by should be {\"slot:piece\": [slots or slot:pieces]}" % where)
			else:
				for target: String in masked:
					if not STACK.has(_entry(target)):
						problems.append("%s: masked_by %s, not a slot:piece in the stack" % [where, target])
					if not masked[target] is Array or masked[target].is_empty() 							or not masked[target].all(func(m): return m is String and STACK.has(_entry(m)) and _entry(m) != _entry(target)):
						problems.append("%s: masked_by %s should list other slot:pieces in the stack" % [where, target])
			for target: String in r.get("moves", {}):
				var d = r.moves[target]
				if not slots().has(target) and not STACK.has(_entry(target)) and not (target.contains(":") and slots().has(target.get_slice(":", 0))):
					problems.append("%s: moves %s, not a slot or slot:piece" % [where, target])
				if not (d is Array and d.size() == 2 and d.all(func(v): return v is int or v is float)):
					problems.append("%s: moves %s should be [x, y]" % [where, target])
			var offsets = r.get("offsets", {})
			if not offsets is Dictionary:
				problems.append("%s: offsets should be {axis: [min, max]}" % where)
				continue
			for axis in offsets:
				var range_ = offsets[axis]
				if not OFFSET_AXES.has(axis) or not (range_ is Array and range_.size() == 2
						and range_.all(func(v): return v is int or v is float) and range_[0] <= range_[1]):
					problems.append("%s: offsets %s should be one of %s: [min, max]" % [where, axis, OFFSET_AXES])
	return problems


## {mask piece: [slots it cuts]} from a slot's [slots] "masks": a list is the "mask"
## piece's ({"hair", ...} under a hat), a dictionary names its pieces (a collar's).
static func mask_targets(slot: String) -> Dictionary:
	var masks = SLOTS.get(slot, {}).get("masks", {})
	return {"mask": masks} if masks is Array else masks


## Whether `piece` is one of `slot`'s mask pieces (any color, never drawn).
static func is_mask_piece(slot: String, piece: String) -> bool:
	return piece == "mask" or mask_targets(slot).has(piece)


## Whether a "hides" or "shows" entry names a slot, or a piece of one: "main", a
## side, an effect, a mask piece or one the stack places ("hair:front").
static func _hide_target_ok(target: String) -> bool:
	var slot := target.get_slice(":", 0)
	if not slots().has(slot):
		return false
	if not target.contains(":"):
		return true
	var piece := target.get_slice(":", 1)
	return piece == "main" or SIDES.has(piece) or EFFECTS.has(piece) or is_mask_piece(slot, piece) or STACK.has(target)


## "ears" -> "ears" (its main piece), "hair:front" -> "hair:front": how STACK names it.
static func _entry(target: String) -> String:
	return target.trim_suffix(":main")


## The pieces a stack entry draws: "slot" its main and side pieces, "slot:piece" that one.
static func _entry_pieces(entry: String, pieces: Dictionary) -> Array:
	var at_piece := entry.get_slice(":", 1) if entry.contains(":") else "main"
	return (["main", "left", "right"] if at_piece == "main" else [at_piece]).filter(func(p): return pieces.has(p))


## The piece shadows land before: front, else main (or a side), else back.
static func _top_piece(pieces: Dictionary) -> String:
	if pieces.has("front"):
		return "front"
	if pieces.has("main") or pieces.has("left") or pieces.has("right"):
		return "main"
	return "back" if pieces.has("back") else ""


## A part's pixels as (x, y, role index * MAX_SHADES + shade) triples, loaded once.
static func _part_pixels(file: String) -> PackedInt32Array:
	if _pixels.has(file):
		return _pixels[file]
	var px := PackedInt32Array()
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(PARTS_DIR + file)) != OK:
		push_error("can't read portrait part " + file)
	else:
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a8 == 0:
					continue
				# Masks can be any color; shading pieces are skin keys.
				var k: Array = _key_of.get(Color(c, 1.0).to_rgba32(), [])
				px.append_array([x, y, -1 if k.is_empty() else k[0] * MAX_SHADES + k[1]])
	_pixels[file] = px
	return px


## A role's ramps: its keys under its "default" name, then its family's, stretched to
## its shade count with the keys' lightness spacing (from "ramp_from" up).
static func _role_ramps(role: String) -> Dictionary:
	var keys: Array = ROLES[role]["keys"].map(func(h): return Color(h))
	if ROLES[role].has("ramp_of"):
		return _extended_ramps(keys, ROLES[role].ramp_of)
	var result := {ROLES[role].get("default", role): keys}
	var low: float = ROLES[role].get("ramp_from", 0.0)
	var lightness: Array = keys.map(func(c): return _lab(c).x)
	var lo: float = lightness.min()
	var hi: float = lightness.max()
	for name: String in RAMPS.get(family(role), {}):
		if result.has(name):
			continue
		var anchors: Array = RAMPS[family(role)][name].map(func(h): return _lab(Color(h)))
		var ramp := []
		for l: float in lightness:
			var t := low + (1.0 - low) * (l - lo) / (hi - lo if hi > lo else 1.0)
			var pos := t * (anchors.size() - 1)
			var i := mini(int(pos), anchors.size() - 2)
			ramp.append(_from_lab(anchors[i].lerp(anchors[i + 1], pos - i)))
		result[name] = ramp
	return result


## The lightest an extended shade gets (CIE L), short of white.
const EXTENDED_CAP := 97.0


## A "ramp_of" role's ramps: one per ramp of the role it extends (`of`), each key
## placed by its lightness against `of`'s keys. Within their range it blends `of`'s
## shades. Past its lightest, it lightens that shade (keeping its hue) by the keys'
## spacing, scaled to the ramp's own spread; a ramp too light to fit them spreads them
## between the highest shade within range and just short of white instead, so they
## stay apart.
static func _extended_ramps(keys: Array, of: String) -> Dictionary:
	var own: Array = keys.map(func(c): return _lab(c).x)
	var base: Array = ROLES[of]["keys"].map(func(h): return _lab(Color(h)).x)
	var top: float = base.back()
	var key_spread: float = maxf(top - base.front(), 0.001)
	var result := {}
	var ramps := _role_ramps(of)
	for name: String in ramps:
		var colors: Array = ramps[name].map(func(c): return _lab(c))
		var last: Vector3 = colors.back()
		var labs := []
		var floor_ := -1  # the highest shade within range
		for k in own.size():
			var l: float = own[k]
			if l >= top:
				var lightness: float = last.x + (l - top) * (last.x - colors.front().x) / key_spread
				labs.append(Vector3(lightness, last.y, last.z))
				continue
			floor_ = k
			var i := 0
			while i < base.size() - 2 and l > base[i + 1]:
				i += 1
			var span: float = base[i + 1] - base[i]
			labs.append(colors[i].lerp(colors[i + 1], clampf((l - base[i]) / span if span != 0.0 else 0.0, 0.0, 1.0)))
		if not labs.is_empty() and labs.back().x > EXTENDED_CAP:
			var from: float = labs[floor_].x if floor_ >= 0 else last.x
			var key_from: float = own[floor_] if floor_ >= 0 else top
			for k in range(floor_ + 1, labs.size()):
				var t: float = (own[k] - key_from) / maxf(own.back() - key_from, 0.001)
				labs[k].x = from + (EXTENDED_CAP - from) * t
		result[name] = labs.map(func(lab): return _from_lab(lab))
	return result


const _WHITE := Vector3(0.9505, 1.0, 1.089)


## CIE Lab (L 0..100), for stretching ramps evenly in lightness.
static func _lab(c: Color) -> Vector3:
	var v := Vector3(c.r, c.g, c.b)
	for i in 3:
		v[i] = pow((v[i] + 0.055) / 1.055, 2.4) if v[i] > 0.04045 else v[i] / 12.92
	var xyz := Vector3(0.4124 * v[0] + 0.3576 * v[1] + 0.1805 * v[2], 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2],
		0.0193 * v[0] + 0.1192 * v[1] + 0.9505 * v[2]) / _WHITE
	var f := Vector3()
	for i in 3:
		f[i] = pow(xyz[i], 1.0 / 3.0) if xyz[i] > 0.008856 else 7.787 * xyz[i] + 16.0 / 116.0
	return Vector3(116.0 * f.y - 16.0, 500.0 * (f.x - f.y), 200.0 * (f.y - f.z))


static func _from_lab(lab: Vector3) -> Color:
	var fy := (lab.x + 16.0) / 116.0
	var f := Vector3(fy + lab.y / 500.0, fy, fy - lab.z / 200.0)
	var xyz := Vector3()
	for i in 3:
		xyz[i] = (pow(f[i], 3.0) if pow(f[i], 3.0) > 0.008856 else (f[i] - 16.0 / 116.0) / 7.787) * _WHITE[i]
	var rgb := Vector3(3.2406 * xyz.x - 1.5372 * xyz.y - 0.4986 * xyz.z, -0.9689 * xyz.x + 1.8758 * xyz.y + 0.0415 * xyz.z,
		0.0557 * xyz.x - 0.2040 * xyz.y + 1.0570 * xyz.z)
	for i in 3:
		var x := clampf(rgb[i], 0.0, 1.0)
		rgb[i] = 1.055 * pow(x, 1.0 / 2.4) - 0.055 if x > 0.0031308 else 12.92 * x
	return Color8(roundi(rgb.x * 255), roundi(rgb.y * 255), roundi(rgb.z * 255))
