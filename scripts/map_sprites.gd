class_name MapSprites
extends RefCounted
## Units' animated sprites on the map (design: docs/map_sprites.md). They're drawn in
## layers, in key colors (data/map_sprites.cfg [roles]), in art/map_sprites/*.ase;
## tools/map_sprite_exporter.gd exports them to map_sprites/. A unit's sprite is its
## layers stacked back to front and painted from its ramps (for now, its side's
## faction colors), made once per look and cached. A sprite drawn as a single pose
## gets its idle animation from IDLE: each layer moved by its own offsets.
##
## Running from the editor (not headless), a stale export is redone on startup, so art
## saved in the art program shows up on the next run.

const DIR := "res://map_sprites/"
## How opaque the shadow layer is drawn.
const SHADOW_ALPHA := 0.7
## The species a mounted class's own sprite rides (others are "Class/Species").
const DEFAULT_SPECIES := "Horse"
## Sides whose idle sprites are mirrored. The art faces left; the player's units face
## right, toward the enemy.
const MIRRORED: Array[Unit.Team] = [Unit.Team.PLAYER]

## Body layers, back to front, and the shadow's layer (data/map_sprites.cfg [layers]).
static var LAYERS: Array[String]
static var SHADOW_LAYER := ""
static var ROLES: Dictionary
static var RAMPS: Dictionary
static var SHEETS: Dictionary
## The idle for single poses: {"durations": ms per step, layer: pixels down per step}.
static var IDLE: Dictionary
## Exported sprites: {name: {"sheet", "cell", "tile", "durations", "layers": {layer: file}}}.
static var SPRITES: Dictionary

## Key color (as an int) -> [role, shade].
static var _key_of := {}
## Exported file -> Image, loaded once.
static var _images := {}
## "name|look" -> frames() result.
static var _frames := {}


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
	IDLE = GameData.section("map_sprites", "idle")
	_key_of.clear()
	for role: String in ROLES:
		var keys: Array = ROLES[role]["keys"]
		for shade in keys.size():
			_key_of[Color(keys[shade]).to_rgba32()] = [role, shade]
	_images.clear()
	_frames.clear()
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
	if (species == "" or species == DEFAULT_SPECIES) and SPRITES.has(class_id):
		return class_id
	return ""


## A unit's look: which ramp each kind of role ("set_by") is painted from.
static func look_for(unit: Unit) -> Dictionary:
	var color := ""
	for alias: String in Factions.ALIASES:
		if Factions.ALIASES[alias] == unit.team:
			color = alias
	return {"faction": color}


## Whether a sprite plays the IDLE offsets (a single pose, or `data_idle` to try them on
## one drawn with frames: its first frame moves instead).
static func uses_idle(name: String, data_idle := false) -> bool:
	return data_idle or SPRITES[name].durations.is_empty()


## A sprite painted for `look`: {"body", "acted" (greyed), "flash" (white), "shadow"
## (or null): ImageTextures with the frames side by side; "cell" (frame size), "tile"
## (where the map tile is in a frame), "durations" (ms per frame)}. Cached.
static func frames(name: String, look: Dictionary, data_idle := false) -> Dictionary:
	var k := "%s|%s|%s" % [name, var_to_str(look), uses_idle(name, data_idle)]
	if _frames.has(k):
		return _frames[k]
	var info: Dictionary = SPRITES[name]
	var idle := uses_idle(name, data_idle)
	var body := compose(name, look, data_idle)
	var acted := body.duplicate() as Image
	var flash := body.duplicate() as Image
	for y in body.get_height():
		for x in body.get_width():
			var c := body.get_pixel(x, y)
			if c.a8 == 0:
				continue
			var v := c.get_luminance()
			acted.set_pixel(x, y, Color(v * 0.85, v * 0.85, v * 0.95))
			flash.set_pixel(x, y, Color.WHITE)
	var shadow_file: String = info.layers.get(SHADOW_LAYER, "")
	var durations: Array = IDLE.get("durations", [0]) if idle else info.durations
	var result := {
		"body": ImageTexture.create_from_image(body),
		"acted": ImageTexture.create_from_image(acted),
		"flash": ImageTexture.create_from_image(flash),
		"shadow": ImageTexture.create_from_image(_layer_frames(shadow_file, info.cell, durations.size(), [], idle))
			if shadow_file != "" else null,
		"cell": info.cell,
		"tile": info.tile,
		"durations": durations,
	}
	_frames[k] = result
	return result


## The sprite's body layers stacked and painted for `look` (frames side by side).
static func compose(name: String, look: Dictionary, data_idle := false) -> Image:
	var info: Dictionary = SPRITES[name]
	var idle := uses_idle(name, data_idle)
	var count: int = IDLE.get("durations", [0]).size() if idle else info.durations.size()
	var paint := {}  # key color (int) -> Color
	for role: String in ROLES:
		var r: Dictionary = ROLES[role]
		var ramp: Array = RAMPS.get(role, {}).get(look.get(r.get("set_by", ""), ""), [])
		if r.get("fixed", false) or ramp.is_empty():
			continue
		var keys: Array = r["keys"]
		for shade in keys.size():
			paint[Color(keys[shade]).to_rgba32()] = Color(ramp[mini(shade, ramp.size() - 1)])
	var image := Image.create_empty(info.cell * count, info.cell, false, Image.FORMAT_RGBA8)
	for layer in LAYERS:
		if not info.layers.has(layer):
			continue
		var src := _layer_frames(info.layers[layer], info.cell, count, IDLE.get(layer, []), idle)
		for y in src.get_height():
			for x in src.get_width():
				var c := src.get_pixel(x, y)
				if c.a8 != 0:
					image.set_pixel(x, y, paint.get(c.to_rgba32(), c))
	return image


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


## A layer's frames: as exported, or (`idle`) its first frame `count` times, each moved
## down by that step's `offsets` (up if negative; none: it stays put).
static func _layer_frames(file: String, cell: int, count: int, offsets: Array, idle: bool) -> Image:
	var src := _image(file)
	if not idle:
		return src
	var strip := Image.create_empty(cell * count, cell, false, Image.FORMAT_RGBA8)
	for step in count:
		var down: int = offsets[step] if step < offsets.size() else 0
		strip.blit_rect(src, Rect2i(0, maxi(-down, 0), cell, cell - absi(down)), Vector2i(step * cell, maxi(down, 0)))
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
