class_name MapSprites
extends RefCounted
## Units' animated sprites on the map (design: docs/map_sprites.md). They're drawn in
## layers, in key colors (data/map_sprites.cfg [roles]), in art/map_sprites/*.ase, with
## each animation (idle, selected, walk_down...) a frame tag; tools/map_sprite_exporter.gd
## exports them to map_sprites/. A unit's sprite is its layers stacked back to front and
## painted from its ramps (its side's faction colors; its own, its mount's and its
## weapon's color names: see look_for), made once per look and animation and cached. An animation a sprite hasn't drawn yet (its frames all the same
## pose) comes from its data/map_sprites.cfg section: that pose, each layer moved by its
## own offsets. A look's variants (unarmed, male...) hide layers and swap in the sheet's
## "Layer@variant" layers, and its "head" puts another sprite's head on it, lined up by
## their necks (see worn_head).
##
## Running from the editor (not headless), a stale export is redone on startup, so art
## saved in the art program shows up on the next run.

const DIR := "res://map_sprites/"
## The layer a look's "head" replaces.
const HEAD_LAYER := "Head"
## The layer whose versions (Legs@naga) stand the body on the ground (see ground_drop).
const LEGS_LAYER := "Legs"
## How opaque the shadow layer is drawn.
const SHADOW_ALPHA := 0.7
## How opaque the other layers are while a look's "focus" shows one (the viewer's).
const FOCUS_FADE := 0.3
## A mounted class's own sprite rides its family's species (Mounts.family_species);
## another species of the family can have its own, "Class/Species".
## Sides whose idle sprites are mirrored. The art faces left; the player's units face
## right, toward the enemy.
const MIRRORED: Array[Unit.Team] = [Unit.Team.PLAYER]

## Body layers, back to front, and the shadow's layer (data/map_sprites.cfg [layers]).
static var LAYERS: Array[String]
static var SHADOW_LAYER := ""
## How some move types look: {move type: {"alpha"}} (data/map_sprites.cfg [moves]).
static var MOVES: Dictionary
## The move types with a look of their own (a hover in some animation, or [moves]):
## a unit's look names its move only then (look_for's "move").
static var LOOK_MOVES: Array[String]
static var ROLES: Dictionary
static var RAMPS: Dictionary
static var SHEETS: Dictionary
## States that change a sprite's layers: {name: {"hide": [layers]}} (data/map_sprites.cfg
## [variants]). A "Layer@variant" layer replaces Layer while the variant is on;
## "Layer@a@b" while both are.
static var VARIANTS: Dictionary
## The animations, in order, and each one's data version and mirroring:
## {name: {"durations": ms per step, layer: pixels down per step, "mirror", "mirror_of"}}.
static var ANIMATION_LIST: Array[String]
static var ANIMATIONS: Dictionary
## Sprites' own data offsets, over their animations' (data/map_sprites.cfg
## [sprite_offsets]): {sprite: {animation: {layer: pixels down per step}}}. The viewer
## edits it in place to preview (set_offsets).
static var SPRITE_OFFSETS: Dictionary
## Exported sprites: {name: {"sheet", "cell", "tile", "layers": {layer: file},
## "animations": {name: {"frames", "durations"} or {"pose"}}, "head": {"neck", "dy",
## "guessed"} if it has one, "ground": {legs version: pixels down} if any needs one}}
## (see the exporter).
static var SPRITES: Dictionary
## The portrait pieces each sprite's head stands for: {sprite: {slot: [variants]}}
## (data/map_sprites.cfg [heads] portrait).
static var HEAD_PIECES: Dictionary
## Portrait slots whose pieces pick a map head (head_for_parts), first to last.
const HEAD_SLOTS: Array[String] = ["hat", "headband", "mask", "hair"]
## Of those, the headgear: a head with portrait pieces leaves the ones it doesn't list
## empty (a Swordsman's headband rolls no helm over it). Hair rolls as usual.
const HEADGEAR_SLOTS: Array[String] = ["hat", "headband", "mask"]

## Key color (as an int) -> [role, shade].
static var _key_of := {}
## Exported file -> Image, loaded once.
static var _images := {}
## "name|look|animation|data" -> frames() result.
static var _frames := {}
## Exported file -> the key colors (as ints) it has, so _painted's cache only tells
## apart looks that paint it differently.
static var _keys_in := {}
## "file|frames|offsets|its colors" -> a layer's frames, painted (see _painted).
static var _painted_strips := {}


static func _static_init() -> void:
	reload()
	if OS.has_feature("editor") and DisplayServer.get_name() != "headless" and MapSpriteExporter.stale():
		for e in MapSpriteExporter.run():
			push_error("map sprites: " + e)


## Reads the data and the exported sprites again (the exporter calls it).
static func reload() -> void:
	var layers := GameData.section("map_sprites", "layers")
	LAYERS = GameData.strings("map_sprites", "layers", "order")
	SHADOW_LAYER = layers.get("shadow", "")
	ROLES = GameData.section("map_sprites", "roles")
	RAMPS = GameData.entries("map_sprite_ramps")
	SHEETS = GameData.section("map_sprites", "sheets")
	VARIANTS = GameData.section("map_sprites", "variants")
	HEAD_PIECES = GameData.section("map_sprites", "heads").get("portrait", {})
	ANIMATION_LIST = GameData.strings("map_sprites", "animations", "list")
	ANIMATIONS = {}
	for anim in ANIMATION_LIST:
		ANIMATIONS[anim] = GameData.section("map_sprites", anim)
	MOVES = GameData.section("map_sprites", "moves")
	LOOK_MOVES.clear()
	for move in BattleMap.MOVE_TYPES:
		if MOVES.has(move) or ANIMATIONS.values().any(func(a: Dictionary) -> bool: return a.has(move)):
			LOOK_MOVES.append(move)
	SPRITE_OFFSETS = GameData.section("map_sprites", "sprite_offsets").duplicate(true)
	_key_of.clear()
	for role: String in ROLES:
		var keys: Array = ROLES[role]["keys"]
		for shade in keys.size():
			_key_of[Color(keys[shade]).to_rgba32()] = [role, shade]
	_images.clear()
	_frames.clear()
	_keys_in.clear()
	_painted_strips.clear()
	SPRITES = {}
	var index := ConfigFile.new()
	if index.load(DIR + "index.cfg") == OK and index.has_section("sprites"):
		for name in index.get_section_keys("sprites"):
			SPRITES[name] = index.get_value("sprites", name)


## [role, shade] for a key color, or [] if it isn't one.
static func key(color: Color) -> Array:
	return _key_of.get(Color(color, 1.0).to_rgba32(), [])


## The sprite for a class (riding `species`, if mounted), or "" if it has none yet.
static func sprite_name(class_id: String, species := "") -> String:
	if species != "" and SPRITES.has(class_id + "/" + species):
		return class_id + "/" + species
	if SPRITES.has(class_id):
		return class_id
	return ""


## A unit's sprite: a creature class's is its species' on the steeds sheet, whatever the
## class; any other's is its class's. "" if it has none yet.
static func sprite_of(unit: Unit) -> String:
	if Classes.is_creature(unit.unit_class):
		return steed_name(unit.race) if Races.is_species(unit.race) else ""
	return sprite_name(unit.unit_class, unit.mount.get("species", ""))


## A unit's look: which ramp each role is painted from, by its "set_by" key: "faction"
## (its side's color, or teal for a guest), its colors (skin, hair, eye_l, eye_r, wings), its mount's (fur,
## mane, steed_eye) and its equipped weapon's (shaft, edge). Keys it has no color for are
## left out, so their roles keep the art's own colors. "variants": the ones it's in, in
## [variants] order (unarmed: no equipped weapon, or a natural one; its weapon's type, its gender and its
## race, lowercase, if those are ones). "move": its move type, if it's one with a look
## of its own (LOOK_MOVES: it hovers, see _hovered(); [moves]).
static func look_for(unit: Unit) -> Dictionary:
	var look := {}
	if LOOK_MOVES.has(unit.move_type):
		look["move"] = unit.move_type
	var on := [unit.weapon.get("type"), unit.gender, unit.race.to_lower()]
	var variants := VARIANTS.keys().filter(func(v: String) -> bool:
		return v == "unarmed" and (unit.weapon.is_empty() or Weapons.is_natural(unit.weapon)) or on.has(v))
	if not variants.is_empty():
		look["variants"] = variants
	look["faction"] = Factions.ramp_key(unit)
	if unit.head != "":
		look["head"] = unit.head
	var steed: Dictionary = {"colors": unit.colors} if Races.is_species(unit.race) else unit.mount
	var colors: Dictionary = unit.colors.merged(_steed_colors(steed)).merged(Weapons.colors(unit.weapon))
	for key: String in colors:
		if colors[key] != "":
			look[key] = colors[key]
	return look


## A mount's own sprite (no rider: the Stable), for `species`: its species' cell on the
## steeds sheet, else its family's; "" if neither is drawn.
static func steed_name(species: String) -> String:
	if SPRITES.has(species):
		return species
	var family := Mounts.family(species)
	return family if SPRITES.has(family) else ""


## A mount record's look on its own (see look_for): `team`'s faction for the tack, the
## mount's colors, and its species' move as look_for has it (a flying one hovers).
static func steed_look(mount: Dictionary, team: Unit.Team) -> Dictionary:
	var look := {}
	var move: String = Mounts.species_data(mount.species).get("move", "")
	if LOOK_MOVES.has(move):
		look["move"] = move
	look["faction"] = Factions.ramp_key_of(team)
	var colors := _steed_colors(mount)
	for key: String in colors:
		if colors[key] != "":
			look[key] = colors[key]
	return look


## A mount record's colors by look key ("" where it has none).
static func _steed_colors(mount: Dictionary) -> Dictionary:
	var steed: Dictionary = mount.get("colors", {})
	return {"fur": steed.get("fur", ""), "mane": steed.get("mane", ""), "steed_eye": steed.get("eye", ""),
		"hoof": steed.get("hoof", "")}


## The layer a "Layer@variant" layer stands in for ("Arms@unarmed": "Arms").
static func base_layer(layer: String) -> String:
	return layer.get_slice("@", 0)


## The variants a "Layer@a@b" layer is for (["a", "b"]; none for a plain layer).
static func layer_variants(layer: String) -> PackedStringArray:
	return layer.split("@").slice(1)


## Why a sheet layer's name can't be exported, or "" if it can: a layer of [layers]
## (or the shadow), then any variants of [variants], each after an "@".
static func layer_error(layer: String) -> String:
	var base := base_layer(layer)
	if not LAYERS.has(base) and base != SHADOW_LAYER:
		return "layer \"%s\" isn't in data/map_sprites.cfg [layers] (start it with _ to skip it)" % base
	var seen := {}
	for v in layer_variants(layer):
		if not VARIANTS.has(v):
			return "layer \"%s\": \"%s\" isn't in data/map_sprites.cfg [variants]" % [layer, v]
		if seen.has(v):
			return "layer \"%s\": \"%s\" twice" % [layer, v]
		seen[v] = true
	return ""


## The exported file a sprite draws `layer` from in `variants`: of its versions whose
## variants are all on, the one naming the most (on a tie, the earliest in [variants]
## order), else its own; "" if it has none or a variant hides it.
static func layer_file(name: String, layer: String, variants: Array) -> String:
	var layers: Dictionary = SPRITES[name].layers
	return layers.get(layer_version(layers.keys(), layer, variants), "")


## Which of a sprite's layer `names` ("Arms", "Arms@unarmed"...) it draws `layer` from in
## `variants` (see layer_file()), or "" if it has none or a variant hides it.
static func layer_version(names: Array, layer: String, variants: Array) -> String:
	for v: String in variants:
		if VARIANTS.get(v, {}).get("hide", []).has(layer):
			return ""
	var order := VARIANTS.keys()
	var best := layer
	var best_rank := []
	for key: String in names:
		if base_layer(key) != layer or key == layer:
			continue
		var own := Array(layer_variants(key))
		if not own.all(func(v: String) -> bool: return variants.has(v)):
			continue
		var rank := own.map(func(v: String) -> int: return order.find(v))
		rank.sort()
		if best_rank.is_empty() or _outranks(rank, best_rank):
			best = key
			best_rank = rank
	return best if names.has(best) else ""


## Every combination of the variants, at most one per group, in [variants] order: none,
## then one at a time, two at a time...
static func variant_sets() -> Array:
	var all := VARIANTS.keys()
	var sets := []
	for count in all.size() + 1:
		for mask in 1 << all.size():
			var set := []
			var groups := {}
			for i in all.size():
				if mask & (1 << i):
					set.append(all[i])
					groups[VARIANTS[all[i]].get("group", all[i])] = true
			if set.size() == count and groups.size() == count:
				sets.append(set)
	return sets


## Whether a layer version for variants `a` (their [variants] indices, sorted) beats one
## for `b`: more variants, or as many and earlier ones.
static func _outranks(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return a.size() > b.size()
	for i in a.size():
		if a[i] != b[i]:
			return a[i] < b[i]
	return false


## How a sprite plays `anim`: {"entry" (its exported animation to take pixels from),
## "data" (the section whose data version applies), "flip" (mirrored, as a stand-in)}.
## An animation the sprite's sheet has no tag for stands in with its mirror_of (walk_right:
## walk_side, flipped), or else the idle's first frame and the animation's own data.
static func resolve(name: String, anim: String) -> Dictionary:
	var anims: Dictionary = SPRITES[name].animations
	if anims.has(anim):
		return {"entry": anims[anim], "data": anim, "flip": false}
	var of: String = ANIMATIONS.get(anim, {}).get("mirror_of", "")
	if of != "":
		var r := resolve(name, of)
		r.flip = not r.flip
		return r
	var base: Dictionary = anims.get("idle", anims.values()[0])
	return {"entry": {"pose": base.frames[0] if base.has("frames") else base.pose}, "data": anim, "flip": false}


## Whether a sprite plays `anim` from the data (not drawn yet, or `data` to try the data
## version on one drawn with frames: its first frame moves instead).
static func uses_data(name: String, anim := "idle", data := false) -> bool:
	return data or not resolve(name, anim).entry.has("frames")


## A sprite's `anim` painted for `look`: {"body", "acted" (greyed), "flash" (white),
## "shadow" (or null): ImageTextures with the frames side by side; "cell" (frame size),
## "tile" (where the map tile is in a frame), "durations" (ms per frame), "flip" (drawn
## mirrored as a stand-in; see mirror())}. `data` forces the data version. Cached.
static func frames(name: String, look: Dictionary, anim := "idle", data := false) -> Dictionary:
	var k := "%s|%s|%s|%s" % [name, var_to_str(look), anim, uses_data(name, anim, data)]
	if _frames.has(k):
		return _frames[k]
	var info: Dictionary = SPRITES[name]
	var plan := _flown(name, _plan(name, anim, data), look, anim)
	var body := compose(name, look, anim, data)
	# A see-through move type ([moves] alpha: spirits) fades the body as a whole, so its
	# layers don't show through each other.
	var alpha: float = MOVES.get(look.get("move", ""), {}).get("alpha", 1.0)
	var acted := body.duplicate() as Image
	var used := body.get_used_rect()
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var c := body.get_pixel(x, y)
			if c.a8 == 0:
				continue
			if alpha < 1.0:
				c.a *= alpha
				body.set_pixel(x, y, c)
			var v := c.get_luminance()
			acted.set_pixel(x, y, Color(v * 0.85, v * 0.85, v * 0.95, c.a))
	# White wherever the body is (the body is the mask).
	var flash := Image.create_empty(body.get_width(), body.get_height(), false, Image.FORMAT_RGBA8)
	var white := Image.create_empty(body.get_width(), body.get_height(), false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	flash.blit_rect_mask(white, body, Rect2i(Vector2i.ZERO, body.get_size()), Vector2i.ZERO)
	var shadow_file := layer_file(name, SHADOW_LAYER, look.get("variants", []))
	var result := {
		"body": ImageTexture.create_from_image(body),
		"acted": ImageTexture.create_from_image(acted),
		"flash": ImageTexture.create_from_image(flash),
		"shadow": ImageTexture.create_from_image(_layer_frames(shadow_file, info.cell, plan.frames, []))
			if shadow_file != "" else null,
		"cell": info.cell,
		"tile": info.tile,
		"durations": plan.durations,
		"flip": plan.flip,
	}
	_frames[k] = result
	return result


## The sprite's body layers stacked and painted for `look` (frames side by side), as
## its variants say (layer_file()).
static func compose(name: String, look: Dictionary, anim := "idle", data := false) -> Image:
	var info: Dictionary = SPRITES[name]
	var plan := _flown(name, _plan(name, anim, data), look, anim)
	var paint := paint_table(look)
	var variants: Array = look.get("variants", [])
	var worn := worn_head(name, look)
	var focus: String = look.get("focus", "")
	var image := Image.create_empty(info.cell * plan.frames.size(), info.cell, false, Image.FORMAT_RGBA8)
	var focused: Image = null
	var lifted: Array = plan.lift
	for layer in LAYERS:
		var file := layer_file(name, layer, variants)
		if file == "":
			continue
		var src: Image
		if layer == HEAD_LAYER and worn != "":
			# The worn head's first frame, its neck on this one's, bobbing as this one's does.
			var worn_file := layer_file(worn, HEAD_LAYER, variants)
			if worn_file == "":
				continue
			var still := []
			still.resize(plan.frames.size())
			still.fill(0)
			src = _painted(worn_file, info.cell, still, _plus(_steps(head_dy(name, anim, data), plan.of), lifted), paint,
				info.head.neck - SPRITES[worn].head.neck)
		else:
			src = _painted(file, info.cell, plan.frames, _plus(_steps(plan.offsets.get(layer, []), plan.of), lifted), paint)
		if layer == focus:
			focused = src
			continue
		# Its pixels over the layers below, where it has any (the mask is itself).
		image.blit_rect_mask(src, src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	if focus != "":
		# The viewer showing one layer: the others faint, it whole on top.
		var used := image.get_used_rect()
		for y in range(used.position.y, used.end.y):
			for x in range(used.position.x, used.end.x):
				var c := image.get_pixel(x, y)
				if c.a8 != 0:
					image.set_pixel(x, y, Color(c, c.a * FOCUS_FADE))
		if focused != null:
			image.blend_rect(focused, Rect2i(Vector2i.ZERO, focused.get_size()), Vector2i.ZERO)
	return image


## `plan` (_plan) of sprite `name` as `look` plays it, with "of" (each step's step in
## `plan`) and "lift" (pixels down per step for every body layer, over their own offsets;
## [] for none; the shadow stays put): its hover (_hovered), plus how far its legs version
## puts the body down to stand on the ground (ground_drop).
static func _flown(name: String, plan: Dictionary, look: Dictionary, anim: String) -> Dictionary:
	var result := _hovered(plan, look, anim)
	var drop := ground_drop(name, look.get("variants", []))
	if drop != 0:
		var lift: Array = result.lift
		result.lift = range(result.frames.size()).map(func(i: int) -> int:
			return drop + (lift[i] if i < lift.size() else 0))
	return result


## How far down a sprite's body goes in `variants` so its legs version stands where its
## plain legs do (index.cfg "ground"; a naga's tail ends higher than feet): 0 for its plain
## legs, or a version drawn to the same ground.
static func ground_drop(name: String, variants: Array) -> int:
	var ground: Dictionary = SPRITES[name].get("ground", {})
	if ground.is_empty():
		return 0
	return ground.get(layer_version(SPRITES[name].layers.keys(), LEGS_LAYER, variants), 0)


## `plan` with "of" and "lift" (see _flown) for its hover: a look whose "move" the
## animation has offsets for hovers, by those, one per step, or on their own clock if it
## gives "<move>_durations" (summing to the loop): then the steps split wherever either
## changes.
static func _hovered(plan: Dictionary, look: Dictionary, anim: String) -> Dictionary:
	var result := plan.duplicate()
	result.of = range(plan.frames.size())
	result.lift = []
	var section: Dictionary = ANIMATIONS.get(anim, {})
	var move: String = look.get("move", "")
	var lift: Array = section.get(move, []) if move != "" else []
	if lift.is_empty():
		return result
	var timing: Array = section.get(move + "_durations", [])
	if timing.is_empty():
		if lift.size() == plan.frames.size():
			result.lift = lift
		return result
	var total: int = plan.durations.reduce(func(a: int, d: int) -> int: return a + d, 0)
	if timing.size() != lift.size() or timing.reduce(func(a: int, d: int) -> int: return a + d, 0) != total:
		return result
	# Where either timeline moves on, in order.
	var cuts := {}
	for durations: Array in [plan.durations, timing]:
		var t := 0
		for d: int in durations:
			t += d
			cuts[t] = true
	var ends := cuts.keys()
	ends.sort()
	var frames := []
	var durations := []
	var of := []
	var lifted := []
	var start := 0
	for end: int in ends:
		var step := frame_at(plan.durations, start)
		frames.append(plan.frames[step])
		of.append(step)
		durations.append(end - start)
		lifted.append(lift[frame_at(timing, start)])
		start = end
	result.frames = frames
	result.durations = durations
	result.of = of
	result.lift = lifted
	return result


## `offsets` (one per step of a plan) for the steps `of` names (_flown's "of").
static func _steps(offsets: Array, of: Array) -> Array:
	if offsets.is_empty() or of.size() == offsets.size() and of == range(of.size()):
		return offsets
	return of.map(func(i: int) -> int: return offsets[i] if i < offsets.size() else 0)


## Two lists of offsets added step by step (a missing step is 0).
static func _plus(a: Array, b: Array) -> Array:
	if b.is_empty():
		return a
	if a.is_empty():
		return b
	var sum := []
	for i in maxi(a.size(), b.size()):
		sum.append((a[i] if i < a.size() else 0) + (b[i] if i < b.size() else 0))
	return sum


## The sprite whose head `name` wears in `look` (its "head": a sprite's name), or "" for
## its own: when it's not set, is `name` itself, or either has no head data (or their
## cells differ).
static func worn_head(name: String, look: Dictionary) -> String:
	var head: String = look.get("head", "")
	if head == "" or head == name or not SPRITES.has(head) or not SPRITES[head].has("head") \
			or not SPRITES[name].has("head") or SPRITES[head].cell != SPRITES[name].cell:
		return ""
	return head


## The map head a unit starts with, kept in every class (Unit.head): `portrait`'s
## (head_for_parts) if one is given (a preset or a recipe), else its first class's own
## sprite (riding `species`, if mounted), whose pieces a rolled portrait then wears.
static func starting_head(portrait: Variant, class_id: String, species := "") -> String:
	var from_portrait := head_for_parts(Portraits.parts_of(portrait)) if portrait != null else ""
	return from_portrait if from_portrait != "" else sprite_name(class_id, species)


## The portrait pieces `sprite`'s head stands for ([heads] portrait): its own, else (a
## "Class/Species" sprite) its class's; {} for none.
static func head_pieces(sprite: String) -> Dictionary:
	return HEAD_PIECES.get(sprite, HEAD_PIECES.get(sprite.get_slice("/", 0), {}))


## What a portrait rolled for `sprite`'s head picks from, by slot (Portraits.for_unit's
## head_pieces): the head's pieces, and nothing in the headgear slots it doesn't list.
## {} for a head with no pieces (its portrait rolls as usual).
static func head_pools(sprite: String) -> Dictionary:
	var pieces := head_pieces(sprite)
	if pieces.is_empty():
		return {}
	var pools := pieces.duplicate()
	for slot in HEADGEAR_SLOTS:
		if not pools.has(slot):
			pools[slot] = [""]
	return pools


## The sprite whose head goes with a portrait's `parts`, among those in [heads] portrait
## listing one of its pieces (HEAD_SLOTS) that have a head: one whose every listed slot
## the portrait matches beats one it only partly matches (a plumed hat with a mask is the
## Phantom's head, without one the Marksman's), then the one matching more pieces; ties go
## to the first listing its hat, else its headband, else its mask, else its hair. ""
## for none.
static func head_for_parts(parts: Dictionary) -> String:
	var best := ""
	var best_score := Vector2i(-1, -1)
	for slot in HEAD_SLOTS:
		var variant: String = parts.get(slot, "")
		if variant == "":
			continue
		for sprite: String in HEAD_PIECES:
			var pieces: Dictionary = HEAD_PIECES[sprite]
			if not pieces.get(slot, []).has(variant) or not SPRITES.get(sprite, {}).has("head"):
				continue
			var matched := 0
			var all_match := true
			for s in HEAD_SLOTS:
				if not pieces.has(s):
					continue
				if pieces[s].has(parts.get(s, "")):
					matched += 1
				else:
					all_match = false
			var score := Vector2i(1 if all_match else 0, matched)
			if score > best_score:
				best = sprite
				best_score = score
	return best


## Mistakes in [heads] portrait: sprites without a head, or slots and variants the
## portraits don't have.
static func head_piece_problems() -> Array[String]:
	var problems: Array[String] = []
	for sprite: String in HEAD_PIECES:
		if not SPRITES.get(sprite, {}).has("head"):
			problems.append("[heads] portrait: %s has no exported head" % sprite)
		for slot: String in HEAD_PIECES[sprite]:
			if not Portraits.recipe_slots().has(slot):
				problems.append("[heads] portrait %s: %s isn't a portrait slot" % [sprite, slot])
				continue
			for v: String in HEAD_PIECES[sprite][slot]:
				if not Portraits.PARTS.get(slot, {}).has(v):
					problems.append("[heads] portrait %s: %s has no variant \"%s\"" % [sprite, slot, v])
	return problems


## How far down a sprite's head is at each step of `anim` (as frames() plays it), from
## where it is on the first exported frame: its drawn frames' own shifts, plus the data
## version's Head offsets.
static func head_dy(name: String, anim := "idle", data := false) -> Array:
	var plan := _plan(name, anim, data)
	var drawn: Array = SPRITES[name].get("head", {}).get("dy", [])
	var moved: Array = plan.offsets.get(HEAD_LAYER, [])
	var result := []
	for step in plan.frames.size():
		var f: int = plan.frames[step]
		result.append((drawn[f] if f < drawn.size() else 0) + (moved[step] if step < moved.size() else 0))
	return result


## A sprite's data version of `anim`: the animation's section, with the sprite's own
## offsets ([sprite_offsets]) over it, layer by layer.
static func data_offsets(name: String, anim: String) -> Dictionary:
	var section: Dictionary = ANIMATIONS.get(anim, {})
	var own: Dictionary = SPRITE_OFFSETS.get(name, {}).get(anim, {})
	return section if own.is_empty() else section.merged(own, true)


## Sets a sprite's own offsets for a layer of `anim` (null: back to the animation's), as
## the viewer previews an edit (exports take them from data/map_sprites.cfg
## [sprite_offsets]), dropping the frames made with the old ones.
static func set_offsets(name: String, anim: String, layer: String, offsets: Variant) -> void:
	var anims: Dictionary = SPRITE_OFFSETS.get_or_add(name, {})
	var own: Dictionary = anims.get_or_add(anim, {})
	if offsets == null:
		own.erase(layer)
	else:
		own[layer] = offsets
	if own.is_empty():
		anims.erase(anim)
	if anims.is_empty():
		SPRITE_OFFSETS.erase(name)
	_frames.clear()


## Mistakes in [sprite_offsets]: sprites not in `sprites`, animations without a data
## version of their own, layers that aren't body layers, offsets not one per step.
static func offset_problems(sprites: Array) -> Array[String]:
	var problems: Array[String] = []
	for sprite: String in SPRITE_OFFSETS:
		var where := "data/map_sprites.cfg [sprite_offsets] " + sprite
		if not sprites.has(sprite):
			problems.append(where + ": no such sprite")
		var anims: Variant = SPRITE_OFFSETS[sprite]
		if not anims is Dictionary:
			problems.append(where + ": not {animation: {layer: offsets}}")
			continue
		for anim: String in anims:
			var section: Dictionary = ANIMATIONS.get(anim, {})
			if section.is_empty() or section.has("mirror_of"):
				problems.append("%s: %s has no data version of its own" % [where, anim])
				continue
			var steps: int = section.get("durations", []).size()
			for layer: String in anims[anim]:
				var offsets: Variant = anims[anim][layer]
				if not LAYERS.has(layer):
					problems.append("%s, %s: %s isn't a body layer" % [where, anim, layer])
				elif not offsets is Array or offsets.size() != steps:
					problems.append("%s, %s, %s: needs %d offsets, one per step" % [where, anim, layer, steps])
	return problems


## Moves a sprite's head's neck (the viewer previewing a fix; exports take it from
## data/map_sprites.cfg [heads]), dropping the frames made with the old ones.
static func move_neck(name: String, neck: Vector2i) -> void:
	SPRITES[name].head.neck = neck
	_frames.clear()


## A layer's `frames` (_layer_frames) painted from `paint`, cached by the colors this
## layer has: looks that only differ in colors it doesn't use (a generic's skin, for its
## legs) share it, so new units seldom paint pixel by pixel.
static func _painted(file: String, cell: int, frames: Array, offsets: Array, paint: Dictionary, shift := Vector2i.ZERO) -> Image:
	if not _keys_in.has(file):
		_keys_in[file] = _keys_of(_image(file))
	var colors := []
	for k: int in _keys_in[file]:
		colors.append(paint.get(k))
	var cache_key := "%s|%s|%s|%s|%s" % [file, frames, offsets, colors, shift]
	if _painted_strips.has(cache_key):
		return _painted_strips[cache_key]
	var strip := _layer_frames(file, cell, frames, offsets, shift)
	var used := strip.get_used_rect()
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var c := strip.get_pixel(x, y)
			if c.a8 != 0 and paint.has(c.to_rgba32()):
				strip.set_pixel(x, y, paint[c.to_rgba32()])
	_painted_strips[cache_key] = strip
	return strip


## The key colors (as ints) in `image`, each once, in the order first met.
static func _keys_of(image: Image) -> Array:
	var found := {}
	var used := image.get_used_rect()
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var c := image.get_pixel(x, y)
			if c.a8 != 0 and _key_of.has(c.to_rgba32()):
				found[c.to_rgba32()] = true
	return found.keys()


## How `look` repaints key colors: {key color (as an int): Color}; keys not in it keep
## their color. `merges` ({role: {shade: shade it goes into}}, see RampMerger) previews
## merged shades: a merged shade paints as the one it goes into.
static func paint_table(look: Dictionary, merges := {}) -> Dictionary:
	var paint := {}
	for role: String in ROLES:
		var r: Dictionary = ROLES[role]
		var ramp: Array = RAMPS.get(role, {}).get(look.get(r.get("set_by", ""), ""), [])
		var painted: bool = not r.get("fixed", false) and not ramp.is_empty()
		var merged: Dictionary = merges.get(role, {})
		if not painted and merged.is_empty():
			continue
		var keys: Array = r["keys"]
		for shade in keys.size():
			var to: int = merged.get(shade, shade)
			paint[Color(keys[shade]).to_rgba32()] = Color(ramp[mini(to, ramp.size() - 1)]) if painted else Color(keys[to])
	return paint


## Whether a unit of `team` shows `sprite` (a frames() result for `anim`) mirrored: the
## animation's own rule (mirror="side": the MIRRORED sides face right), flipped again if
## it's a mirrored stand-in (walk_right from walk_side). `faces`: the way the unit last
## turned (Unit.faces: 1 right, -1 left), or 0 for its team's way.
static func mirror(sprite: Dictionary, anim: String, team: Unit.Team, faces := 0) -> bool:
	var right := mirrored(team) if faces == 0 else faces > 0
	var turned: bool = ANIMATIONS.get(anim, {}).get("mirror", "") == "side" and right
	return turned != sprite.flip


## Whether `team`'s sprites are drawn mirrored (see MIRRORED).
static func mirrored(team: Unit.Team) -> bool:
	return MIRRORED.has(team)


## Mirrors what `canvas` draws next around the middle of the map tile it's drawn on
## (left edge and width on the canvas), if `mirror`, so the sprite stays on its tile.
## Reset the transform after drawing.
static func mirror_on_tile(canvas: CanvasItem, mirror: bool, tile_left := 0.0, tile_width := float(BattleMap.TILE)) -> void:
	if mirror:
		canvas.draw_set_transform(Vector2(2.0 * tile_left + tile_width, 0), 0.0, Vector2(-1, 1))
	else:
		canvas.draw_set_transform(Vector2.ZERO)


## The frame showing `msec` into the loop (the wall clock keeps every unit in step).
static func frame_at(durations: Array, msec: int) -> int:
	var total := 0
	for d: int in durations:
		total += maxi(d, 1)
	var t := msec % maxi(total, 1)
	for i in durations.size():
		t -= maxi(durations[i], 1)
		if t < 0:
			return i
	return 0


## Which exported frames make `anim`, with the offsets and durations: {"frames"
## (indices into the exported files), "offsets" ({layer: pixels down per step}, for the
## data version), "durations", "flip"}.
static func _plan(name: String, anim: String, data: bool) -> Dictionary:
	var r := resolve(name, anim)
	var entry: Dictionary = r.entry
	if entry.has("frames") and not data:
		return {"frames": entry.frames, "offsets": {}, "durations": entry.durations, "flip": r.flip}
	var section := data_offsets(name, r.data)
	var durations: Array = section.get("durations", [0])
	var pose: int = entry.frames[0] if entry.has("frames") else entry.pose
	var frames := []
	frames.resize(durations.size())
	frames.fill(pose)
	return {"frames": frames, "offsets": section, "durations": durations, "flip": r.flip}


## A layer's `frames` (indices into its exported file) side by side, each moved down by
## that step's `offsets` (up if negative; none: it stays put), and all by `shift`.
static func _layer_frames(file: String, cell: int, frames: Array, offsets: Array, shift := Vector2i.ZERO) -> Image:
	var src := _image(file)
	var strip := Image.create_empty(cell * frames.size(), cell, false, Image.FORMAT_RGBA8)
	for step in frames.size():
		var move := shift + Vector2i(0, offsets[step] if step < offsets.size() else 0)
		var from: int = frames[step]
		# Cut so nothing spills into the next frame.
		strip.blit_rect(src, Rect2i(from * cell + maxi(-move.x, 0), maxi(-move.y, 0), cell - absi(move.x), cell - absi(move.y)),
			Vector2i(step * cell + maxi(move.x, 0), maxi(move.y, 0)))
	return strip


static func _image(file: String) -> Image:
	if _images.has(file):
		return _images[file]
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + file)) != OK:
		push_error("can't read map sprite " + file)
		image = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	image.convert(Image.FORMAT_RGBA8)
	_images[file] = image
	return image
