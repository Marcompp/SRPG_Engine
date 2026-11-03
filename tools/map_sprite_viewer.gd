extends Control
## Map sprite viewer (dev tool): every exported map sprite, animated as on the map, and
## the selected one up close with its frames. It watches art/map_sprites/ and
## data/map_sprites.cfg and exports again as soon as they change, so keep it open
## while drawing (or while tuning the animations' data). Run from the project folder:
##   godot --path . res://tools/map_sprite_viewer.tscn
## Tab (Shift+Tab back) picks the animation shown: idle, selected, walk_down... A sprite
## that has drawn it is shown up close twice: as drawn, and the data version on its first
## frame, to compare. Click a sprite to select it; the mouse wheel (or Page Up/Down,
## Home) scrolls the grid. Keys: 1-5 side colors, A acted (greyed), D data version on
## every sprite, Space pause, Left/Right step a frame (pauses), +/- zoom, E export now,
## B (twice) bake the selected sprite's data version of the animation into its sheet as
## frames to draw over (see MapSpriteBaker; the sheet is backed up first).
## S marks seams (MapSpriteSeams): pixels that open between layers as they move, in red,
## and the last fill's in cyan. F (twice) fills the selected sprite's in its sheet,
## Shift+F (twice) every sprite's on that sheet (backed up first).
## Colors: L gives every sprite a rolled look, as units get (its own skin, hair, eyes and
## wings from a race's pools, its mount's from the species', a random weapon's), or back
## to the art's own colors; R rolls again; G picks the race (any: each sprite its own),
## which also turns on its race variant (Wings@fairy) unless V picked one.
## V (Shift+V back) cycles the variants (data/map_sprites.cfg [variants]: unarmed, male...)
## on every sprite, and every combination of them.
## Heads: H (Shift+H back) puts one sprite's head on every sprite, lined up by their necks
## (each sprite's own, then each in turn); the grid marks with "?" the sprites whose necks
## were guessed (covered by a helmet or hood), and the close-up shows the selected one's
## neck. Alt+arrows move it; W writes the moved ones to data/map_sprites.cfg [heads].

const COLORS: Array[String] = ["blue", "red", "green", "purple", "yellow"]
## The close-up panel's share of the width (within PANEL_MIN..PANEL_MAX); the grid gets the rest.
const PANEL_SHARE := 0.4
const PANEL_MIN := 260.0
const PANEL_MAX := 560.0
## The keys' legend under the status line (wrapped to the window: see _top()).
const HELP: Array[String] = ["click: select", "wheel: scroll", "Tab: animation", "1-5: side", "A: acted", "D: data",
	"Space: pause", "Left/Right: frame", "+/-: zoom", "E: export", "B: bake", "S: seams", "F: fill seams", "L: looks",
	"R: reroll", "G: race", "V: variant", "H: head", "Alt+arrows: neck", "W: write necks"]
const HELP_SIZE := 13
const HELP_LINE := 16
const PAD := 12
const LABEL := 20
const BIG_ZOOM := 8
const POLL := 0.5
const SCROLL_STEP := 60.0
## Seconds to press B again to confirm a bake.
const CONFIRM_TIME := 3.0
const BG := Color("24242c")
const GRASS := Color("5f9a3c")
const GRID_LINE := Color(0, 0, 0, 0.25)

var zoom := 3
var color := "blue"
var acted := false
var data := false
## The animation shown (MapSprites.ANIMATION_LIST).
var anim := "idle"
## The variants shown on every sprite (one of MapSprites.variant_sets()).
var variants: Array = []
var paused := false
var selected := "Footman"
## Rolled looks (L): {sprite: look colors}, from `race` ("" for any).
var looks := false
var race := ""
var _looks := {}
## The step shown while paused (each sprite shows it modulo its own frame count).
var _frame := 0
var _status := ""
var _errors: Array[String] = []
var _poll := 0.0
## How far the grid is scrolled down, and how tall it is (clamps the scroll).
var _scroll := 0.0
var _grid_height := 0.0
## When B was last pressed (a second press within CONFIRM_TIME bakes).
var _bake_asked := -INF
## Seams marked (S); each shown strip's seams (MapSpriteSeams.holes), by its body texture;
## the holes the last fill closed; how many seams the grid shows ([pixels, sprites]).
var seams := false
var _holes := {}
var _filled := []
var _seam_count := [0, 0]
## When F was last pressed, and whether for the whole sheet (a second press fills).
var _fill_asked := -INF
var _fill_sheet := false
## Where each sprite was drawn in the grid, for clicks.
var _slots := {}
## The sprite whose head every sprite wears (H; "" for their own), and the necks
## moved with Alt+arrows and not written yet ({sprite: Vector2i}).
var head := ""
var _moved_necks := {}


func _ready() -> void:
	# A desktop tool, not the 480x320 game screen.
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.title = "Map sprite viewer"
	# Run from the editor, the game view is embedded and the editor sizes it; on its own,
	# the window gets roomier, within the screen.
	if not Engine.is_embedded_in_editor():
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen).size
		window.size = Vector2i(1280, 840).min(usable - Vector2i(40, 80))
		window.move_to_center()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_export()


func _process(delta: float) -> void:
	_poll += delta
	if _poll >= POLL:
		_poll = 0.0
		if MapSpriteExporter.stale():
			_export()
	queue_redraw()


func _export() -> void:
	_errors = MapSpriteExporter.run()
	_holes.clear()
	_status = "Export failed at %s:" % Time.get_time_string_from_system() if not _errors.is_empty() \
		else "Exported %d sprites at %s" % [MapSprites.SPRITES.size(), Time.get_time_string_from_system()]
	if not MapSprites.SPRITES.has(selected) and not MapSprites.SPRITES.is_empty():
		selected = MapSprites.SPRITES.keys()[0]
	# Moves not written yet stay on screen.
	for name: String in _moved_necks:
		if MapSprites.SPRITES.get(name, {}).has("head"):
			MapSprites.move_neck(name, _moved_necks[name])


## The sprites with heads, in grid order.
func _heads() -> Array:
	return MapSprites.SPRITES.keys().filter(func(n: String) -> bool: return MapSprites.SPRITES[n].has("head"))


## Moves the selected sprite's neck by `by` (Alt+arrows).
func _move_neck(by: Vector2i) -> void:
	if not MapSprites.SPRITES.get(selected, {}).has("head"):
		return
	_moved_necks[selected] = MapSprites.SPRITES[selected].head.neck + by
	MapSprites.move_neck(selected, _moved_necks[selected])
	_status = "%s's neck at %s: W writes it" % [selected, _moved_necks[selected]]


## Writes the moved necks to data/map_sprites.cfg [heads] (W); the export that
## follows marks them as given, not guessed.
func _write_necks() -> void:
	if _moved_necks.is_empty():
		_status = "No necks moved (Alt+arrows) to write"
		return
	var doc := CfgDocument.open(MapSpriteExporter.DATA_FILE)
	var necks: Dictionary = doc.get_value("heads", "neck", {}).duplicate()
	necks.merge(_moved_necks, true)
	doc.set_value("heads", "neck", necks)
	var err := doc.save()
	_status = "Wrote %d sprites' necks to %s" % [_moved_necks.size(), MapSpriteExporter.DATA_FILE.get_file()] if err == OK \
		else "Couldn't write %s (error %d)" % [MapSpriteExporter.DATA_FILE.get_file(), err]
	if err == OK:
		_moved_necks.clear()


func _unhandled_key_input(event: InputEvent) -> void:
	# Held keys repeat: ignore that (a held B would bake over and over).
	if not event.pressed or event.is_echo():
		return
	if event.alt_pressed and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		_move_neck({KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}[event.keycode])
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: color = COLORS[event.keycode - KEY_1]
		KEY_A: acted = not acted
		KEY_D: data = not data
		KEY_TAB:
			var list := MapSprites.ANIMATION_LIST
			anim = list[(list.find(anim) + (-1 if event.shift_pressed else 1) + list.size()) % list.size()]
			_frame = 0
		KEY_SPACE: paused = not paused
		KEY_LEFT, KEY_RIGHT:
			if MapSprites.SPRITES.has(selected):
				paused = true
				_frame = maxi(0, _frame + (1 if event.keycode == KEY_RIGHT else -1))
		KEY_EQUAL, KEY_KP_ADD: zoom = mini(zoom + 1, 6)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom = maxi(zoom - 1, 1)
		KEY_E: _export()
		KEY_L:
			looks = not looks
			_roll_looks()
		KEY_R: _roll_looks()
		KEY_G:
			var races: Array = [""] + Races.DATA.keys()
			race = races[(races.find(race) + (-1 if event.shift_pressed else 1) + races.size()) % races.size()]
			_roll_looks()
		KEY_B: _ask_bake()
		KEY_S: seams = not seams
		KEY_F: _ask_fill(event.shift_pressed)
		KEY_H:
			var heads: Array = [""] + _heads()
			head = heads[(heads.find(head) + (-1 if event.shift_pressed else 1) + heads.size()) % heads.size()]
		KEY_W: _write_necks()
		KEY_V:
			var sets := MapSprites.variant_sets()
			variants = sets[(sets.find(variants) + (-1 if event.shift_pressed else 1) + sets.size()) % sets.size()]
		KEY_PAGEUP: _scroll_by(-(size.y - _top()) * 0.8)
		KEY_PAGEDOWN: _scroll_by((size.y - _top()) * 0.8)
		KEY_HOME: _scroll = 0.0


func _scroll_by(amount: float) -> void:
	_scroll = clampf(_scroll + amount, 0.0, maxf(0.0, _grid_height - (size.y - _top() - PAD)))


## The first B asks; a second one within CONFIRM_TIME writes the data version of the
## selected sprite's animation into its sheet.
func _ask_bake() -> void:
	if not MapSprites.SPRITES.has(selected):
		return
	var file: String = MapSprites.SPRITES[selected].sheet + ".ase"
	var now := Time.get_ticks_msec() / 1000.0
	if now - _bake_asked > CONFIRM_TIME:
		_bake_asked = now
		_status = "Press B again to write %s's data %s into %s (backed up first; close or reload it in the art program)" % [selected, anim, file]
		return
	_bake_asked = -INF
	var result := MapSpriteBaker.bake(MapSpriteExporter.ART_DIR + file, selected, anim)
	if result.has("error"):
		_status = "Bake failed: " + result.error
		return
	_export()
	_status = "Baked %s's %s into %s (backup: %s). Reload the sheet in the art program before editing." % [selected, anim, file, result.backup.get_file()]


## The first F asks; a second one within CONFIRM_TIME fills the seams of the selected
## sprite (`whole_sheet`: of every sprite on its sheet).
func _ask_fill(whole_sheet: bool) -> void:
	if not MapSprites.SPRITES.has(selected):
		return
	var file: String = MapSprites.SPRITES[selected].sheet + ".ase"
	var who := "every sprite on %s" % file if whole_sheet else selected
	var now := Time.get_ticks_msec() / 1000.0
	if now - _fill_asked > CONFIRM_TIME or whole_sheet != _fill_sheet:
		_fill_asked = now
		_fill_sheet = whole_sheet
		_status = "Press %s again to fill the seams of %s in %s (backed up first; close or reload it in the art program)" % [
			"Shift+F" if whole_sheet else "F", who, file]
		return
	_fill_asked = -INF
	var result := MapSpriteSeams.fill(MapSpriteExporter.ART_DIR + file, [] if whole_sheet else [selected])
	if result.has("error"):
		_status = "Fill failed: " + result.error
		return
	_filled = result.filled
	seams = true
	if result.pixels == 0:
		_status = "Nothing to fill for %s (%d seams left to draw by hand)" % [who, result.left]
		return
	_export()
	_status = "Filled %d seams of %s with %d pixels (%d left to draw by hand; backup: %s). Reload the sheet in the art program before editing." % [
		result.filled.size(), who, result.pixels, result.left, result.backup.get_file()]


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: _scroll_by(-SCROLL_STEP)
		MOUSE_BUTTON_WHEEL_DOWN: _scroll_by(SCROLL_STEP)
		MOUSE_BUTTON_LEFT:
			if event.position.y < _top():
				return
			for name: String in _slots:
				if _slots[name].has_point(event.position):
					selected = name


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font := ThemeDB.fallback_font
	if not _errors.is_empty():
		for i in _errors.size():
			draw_string(font, Vector2(PAD, _top() + 24 + i * 18), _errors[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.TOMATO)
	else:
		_draw_grid()
		# The close-up panel and the header stay put over the scrolled grid.
		draw_rect(Rect2(_grid_width() + PAD, 0, size.x - _grid_width() - PAD, size.y), BG)
		_draw_selected()
	draw_rect(Rect2(0, 0, size.x, _top()), BG)
	draw_string(font, Vector2(PAD, 22), "%s   %s%s   side: %s%s%s   zoom %dx%s%s" % [_status, anim,
		"   " + "+".join(variants).to_upper() if not variants.is_empty() else "", color,
		"   ACTED" if acted else "", "   DATA" if data else "", zoom, "   PAUSED" if paused else "",
		"   looks: %s" % (race if race != "" else "any race") if looks else ""] + ("   head: " + head if head != "" else ""),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.TOMATO if not _errors.is_empty() or _status.begins_with("Bake failed") or _status.begins_with("Fill failed") else Color.WHITE)
	if seams:
		var text := "SEAMS: %d px in %d sprites" % _seam_count
		draw_string(font, Vector2(size.x - PAD - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 22), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.TOMATO if _seam_count[0] > 0 else Color.PALE_GREEN)
	var lines := _help_lines(font)
	for i in lines.size():
		draw_string(font, Vector2(PAD, 40 + i * HELP_LINE), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, HELP_SIZE, Color(1, 1, 1, 0.5))


## The keys' legend, wrapped to the window's width.
func _help_lines(font: Font) -> Array[String]:
	var lines: Array[String] = [""]
	for item in HELP:
		var line := item if lines[-1] == "" else lines[-1] + "   " + item
		if lines[-1] != "" and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, HELP_SIZE).x > size.x - PAD * 2:
			lines.append(item)
		else:
			lines[-1] = line
	return lines


## The header's height: the status line and the legend's lines.
func _top() -> float:
	return 48 + (_help_lines(ThemeDB.fallback_font).size() - 1) * HELP_LINE


## Where the grid ends and the close-up panel starts.
func _grid_width() -> float:
	return size.x - clampf(size.x * PANEL_SHARE, PANEL_MIN, PANEL_MAX) - PAD


## Every sprite, in rows that wrap at _grid_width(), scrolled by _scroll.
func _draw_grid() -> void:
	var font := ThemeDB.fallback_font
	_slots.clear()
	_seam_count = [0, 0]
	_scroll_by(0.0)
	var at := Vector2(PAD, _top() + PAD - _scroll)
	var row_height := 0.0
	for name: String in MapSprites.SPRITES:
		var s := _frames(name, data)
		var box := Vector2(s.cell, s.cell) * zoom
		if at.x + box.x > _grid_width() and at.x > PAD:
			at = Vector2(PAD, at.y + row_height + PAD)
			row_height = 0.0
		_draw_sprite(s, _frame_of(s), at, zoom, name)
		if seams:
			var count := 0
			for frame: int in _holes_of(s):
				count += _holes_of(s)[frame].size()
			_seam_count = [_seam_count[0] + count, _seam_count[1] + (1 if count > 0 else 0)]
		_slots[name] = Rect2(at, box + Vector2(0, LABEL))
		if name == selected:
			draw_rect(Rect2(at - Vector2.ONE * 2, box + Vector2.ONE * 4), Color.GOLD, false, 2.0)
		draw_string(font, at + Vector2(0, box.y + 15), name + _neck_mark(name), HORIZONTAL_ALIGNMENT_LEFT, box.x, 13)
		at.x += box.x + PAD
		row_height = maxf(row_height, box.y + LABEL)
	_grid_height = at.y + row_height + _scroll - _top()


## The selected sprite up close (drawn and data idle side by side, if it has frames of
## its own), each with its frames below (the current one outlined).
func _draw_selected() -> void:
	if not MapSprites.SPRITES.has(selected):
		return
	var versions := [_frames(selected, data)]
	var titles := ["%s, data" % anim if MapSprites.uses_data(selected, anim, data) else "%s, drawn" % anim]
	if not MapSprites.uses_data(selected, anim, data):
		versions.append(_frames(selected, true))
		titles.append("%s, data" % anim)
	var left := _grid_width() + PAD * 2
	var width := (size.x - left - PAD * versions.size()) / versions.size()
	var font := ThemeDB.fallback_font
	for v in versions.size():
		var s: Dictionary = versions[v]
		var cell: int = s.cell
		var n: int = s.durations.size()
		var x := left + v * (width + PAD)
		var big := clampi(int(width / cell), 1, BIG_ZOOM)
		var frame := _frame_of(s)
		var neck := Vector2i(-1, -1)
		var head_info: Dictionary = MapSprites.SPRITES[selected].get("head", {})
		if v == 0 and not head_info.is_empty():
			neck = head_info.neck + Vector2i(0, MapSprites.head_dy(selected, anim, data)[frame])
		_draw_sprite(s, frame, Vector2(x, _top() + PAD), big, selected if v == 0 else "", neck)
		var y: float = _top() + PAD * 2 + cell * big
		draw_string(font, Vector2(x, y + 4), "%s, %s" % [selected, titles[v]], HORIZONTAL_ALIGNMENT_LEFT, width, 15)
		var neck_text := ""
		if v == 0 and not head_info.is_empty():
			neck_text = "   neck %s%s" % [head_info.neck, " (moved: W writes)" if _moved_necks.has(selected)
				else " (guessed: Alt+arrows to fix)" if head_info.get("guessed", false) else ""]
		draw_string(font, Vector2(x, y + 22), "frame %d/%d (%d ms)%s" % [frame + 1, n, s.durations[frame], neck_text],
			HORIZONTAL_ALIGNMENT_LEFT, width, 13, Color(1, 1, 1, 0.7))
		if looks and v == 0:
			var lines := _look_text(_looks.get(selected, {}))
			for i in lines.size():
				draw_string(font, Vector2(x, size.y - PAD - (lines.size() - 1 - i) * 16), lines[i],
					HORIZONTAL_ALIGNMENT_LEFT, size.x - x - PAD, 13, Color(1, 1, 1, 0.7))
		var small := maxi(1, mini(3, int(width / (cell * n + 6 * n))))
		var columns := maxi(1, int(width / (cell * small + 6)))
		for i in n:
			var at := Vector2(x + (i % columns) * (cell * small + 6), y + 34 + (i / columns) * (cell * small + 6))
			_draw_sprite(s, i, at, small, selected if v == 0 else "")
			if i == frame:
				draw_rect(Rect2(at - Vector2.ONE * 2, Vector2(cell, cell) * small + Vector2.ONE * 4), Color.GOLD, false, 2.0)


func _frames(name: String, data_version: bool) -> Dictionary:
	var look: Dictionary = _looks.get(name, {}) if looks else {}
	look = look.merged({"faction": color})
	var shown := variants.duplicate()
	var race_variant: String = look.get("race", "").to_lower()
	if MapSprites.VARIANTS.has(race_variant) and not variants.any(func(v: String) -> bool:
			return MapSprites.VARIANTS[v].get("group", "") == "race"):
		shown.append(race_variant)
	if not shown.is_empty():
		look["variants"] = shown
	if head != "":
		look["head"] = head
	return MapSprites.frames(name, look, anim, data_version)


## " ?" after a sprite's name in the grid if its neck was guessed (and not moved since),
## "*" if moved and not written.
func _neck_mark(name: String) -> String:
	if _moved_necks.has(name):
		return " *"
	return " ?" if MapSprites.SPRITES[name].get("head", {}).get("guessed", false) else ""


## A look for every sprite, as a unit of `race` (any, if "") would roll it: its colors,
## its mount's (the species in a "Class/Species" name, a steed's own, else its family's) and a random
## weapon's.
func _roll_looks() -> void:
	_looks.clear()
	var weapons := Weapons.DATA.keys().filter(func(w: String) -> bool: return Weapons.DATA[w].has("colors"))
	for name: String in MapSprites.SPRITES:
		var r: String = race if race != "" else Races.DATA.keys().pick_random()
		var look := Races.roll_colors(r)
		var family: String = Mounts.class_family(name) if Mounts.class_family(name) != "" else "Horse"
		var species := Mounts.family_species(family)
		if name.contains("/"):
			species = name.get_slice("/", 1)
		elif Mounts.SPECIES.has(name):
			species = name
		elif Mounts.FAMILIES.has(name):
			species = Mounts.family_species(name)
		var steed := Mounts.roll_colors(species)
		look.merge({"fur": steed.fur, "mane": steed.mane, "steed_eye": steed.eye, "hoof": steed.hoof})
		if not weapons.is_empty():
			var w: String = weapons.pick_random()
			look.merge(Weapons.DATA[w].colors)
			look["weapon"] = w
		look["race"] = r
		_looks[name] = look


## The selected sprite's look, a line per source.
func _look_text(look: Dictionary) -> Array[String]:
	if look.is_empty():
		return []
	var eyes: String = look.eye_l if look.eye_l == look.eye_r else "%s / %s" % [look.eye_l, look.eye_r]
	var wings: String = ", %s wings" % look.wings if look.get("wings", "") != "" else ""
	return ["%s: %s skin, %s hair, %s eyes%s" % [look.race, look.skin, look.hair, eyes, wings],
		"steed: %s fur, %s mane, %s eyes" % [look.fur, look.mane, look.steed_eye],
		"%s: %s shaft, %s edge" % [look.get("weapon", "no weapon"), look.get("shaft", ""), look.get("edge", "")]]


## The frame a sprite shows now: still when acted, the stepped frame when paused.
func _frame_of(s: Dictionary) -> int:
	if acted:
		return 0
	if paused:
		return _frame % s.durations.size()
	return MapSprites.frame_at(s.durations, Time.get_ticks_msec())


## A strip's seams (MapSpriteSeams.holes), worked out once per strip.
func _holes_of(s: Dictionary) -> Dictionary:
	if not _holes.has(s.body):
		_holes[s.body] = MapSpriteSeams.holes(s.body.get_image(), s.cell)
	return _holes[s.body]


## A sprite as the map draws it: on a tile of grass, with its shadow, `px` screen pixels
## per pixel; with its seams marked (S), and where the last fill closed some (`name`'s;
## none for "", as for the data version shown beside a drawn one to compare); with its neck
## outlined, if `neck` is in the cell.
func _draw_sprite(s: Dictionary, frame: int, at: Vector2, px: int, name := "", neck := Vector2i(-1, -1)) -> void:
	var cell: int = s.cell
	var tile := BattleMap.TILE
	draw_rect(Rect2(at, Vector2(cell, cell) * px), Color(BG.lightened(0.08)))
	var tile_at := at + Vector2(s.tile) * px
	draw_rect(Rect2(tile_at, Vector2(tile, tile) * px), GRASS)
	draw_rect(Rect2(tile_at, Vector2(tile, tile) * px), GRID_LINE, false, 1.0)
	var src := Rect2(frame * cell, 0, cell, cell)
	var dst := Rect2(at, Vector2(cell, cell) * px)
	# Mirrored like the side's units on the map.
	MapSprites.mirror_on_tile(self, MapSprites.mirror(s, anim, Factions.ALIASES[color]), tile_at.x, tile * px)
	if s.shadow:
		draw_texture_rect_region(s.shadow, dst, src, Color(1, 1, 1, MapSprites.SHADOW_ALPHA))
	draw_texture_rect_region(s.acted if acted else s.body, dst, src)
	if seams and name != "":
		# Filled ones outlined, so their color shows (too small to outline: not marked);
		# only on the version the game plays, which is the one filled.
		if px >= 4 and MapSprites.uses_data(name, anim, data) == MapSprites.uses_data(name, anim):
			for hole: Dictionary in _filled:
				if hole.sprite == name and hole.anim == anim and hole.step == frame:
					draw_rect(Rect2(at + Vector2(hole.pos) * px, Vector2(px, px)), Color.CYAN, false, 1.0)
		for pos: Vector2i in _holes_of(s).get(frame, []):
			draw_rect(Rect2(at + Vector2(pos) * px, Vector2(px, px)), Color.RED)
	if neck.x >= 0:
		draw_rect(Rect2(at + Vector2(neck) * px, Vector2(px, px)), Color.MAGENTA, false, 1.0)
	draw_set_transform(Vector2.ZERO)
