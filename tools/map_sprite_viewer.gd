extends Control
## Map sprite viewer (dev tool): every exported map sprite, animated as on the map, and
## the selected one up close with its frames. It watches art/map_sprites/ and
## data/map_sprites.cfg and exports again as soon as they change, so keep it open
## while drawing (or while tuning the animations' data). Run from the project folder:
##   godot --path . res://tools/map_sprite_viewer.tscn
## Tab (Shift+Tab back) picks the animation shown: idle, selected, walk_down... A sprite
## that has drawn it is shown up close twice: as drawn, and the data version on its first
## frame, to compare. Click a sprite to select it; the mouse wheel (or Page Up/Down,
## Home) scrolls the grid, or the close-up when the mouse is over it. Keys: 1-5 side colors, A acted (greyed), D data version on
## every sprite, Space pause, Left/Right step a frame (pauses), +/- zoom, E export now,
## B (twice) bake the selected sprite's data version of the animation into its sheet as
## frames to draw over (see MapSpriteBaker; the sheet is backed up first): only the
## focused layer, if one is; Shift+B from the idle's first frame. C (twice) clears the
## sprite's frames under the animation's tag, so it plays the data version again. U
## (twice) undoes the last bake, clear or fill, while the sheet is as it left it.
## Offsets: the close-up's table is the selected sprite's data version, a row per layer
## and a column per step. Click a step to move that layer down a pixel there (right-click:
## up); x puts the row back on the animation's; click a layer's name to focus it (the
## others faint; B bakes only it). W writes the edits to data/map_sprites.cfg
## [sprite_offsets], with the necks.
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
## neck. Alt+arrows move it; W writes the moved ones to data/map_sprites.cfg [heads] (and the
## offsets edited).

const COLORS: Array[String] = ["blue", "red", "green", "purple", "yellow"]
## The close-up panel's share of the width (within PANEL_MIN..PANEL_MAX); the grid gets the rest.
const PANEL_SHARE := 0.4
const PANEL_MIN := 260.0
const PANEL_MAX := 560.0
## The keys' legend under the status line (wrapped to the window: see _top()).
const HELP: Array[String] = ["click: select", "wheel: scroll", "Tab: animation", "1-5: side", "A: acted", "D: data",
	"Space: pause", "Left/Right: frame", "+/-: zoom", "E: export", "B: bake (Shift: from idle)", "C: clear tag", "U: undo write", "S: seams", "F: fill seams", "L: looks",
	"R: reroll", "G: race", "V: variant", "H: head", "Alt+arrows: neck", "click offsets: +1 (right: -1)", "click layer: focus", "W: write necks/offsets"]
const HELP_SIZE := 13
const HELP_LINE := 16
const PAD := 12
const LABEL := 20
const BIG_ZOOM := 8
const POLL := 0.5
const SCROLL_STEP := 60.0
## Seconds to press a key again to confirm a write (B, C, F, U).
const CONFIRM_TIME := 3.0
## The offset table's sizes.
const TABLE_NAME := 76.0
const TABLE_CELL := 30.0
const TABLE_ROW := 18.0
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
## The same for the close-up panel, for windows too short for its offset table.
var _panel_scroll := 0.0
var _panel_height := 0.0
## The write asked for (its key, as "B" or "Shift+F") and when: a second press within
## CONFIRM_TIME does it.
var _asked := ""
var _asked_at := -INF
## The sheet writes U can undo, last last: [{"path", "backup", "md5" (as written), "what"}].
var _writes := []
## The selected sprite's layer focused in the close-up and baked alone ("" for none).
var focus := ""
## Offsets edited and not written yet: {sprite: {animation: {layer: offsets, or null for
## the animation's}}}; the offset table's clickable parts, from the last draw.
var _offset_edits := {}
var _offset_hits := []
## Seams marked (S); each shown strip's seams (MapSpriteSeams.holes), by its body texture;
## the holes the last fill closed; how many seams the grid shows ([pixels, sprites]).
var seams := false
var _holes := {}
var _filled := []
var _seam_count := [0, 0]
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
	for name: String in _offset_edits:
		for a: String in _offset_edits[name]:
			for layer: String in _offset_edits[name][a]:
				MapSprites.set_offsets(name, a, layer, _offset_edits[name][a][layer])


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


## Writes the moved necks to data/map_sprites.cfg [heads] and the edited offsets to
## [sprite_offsets] (W); the export that follows marks the necks as given, not guessed.
func _write_edits() -> void:
	if _moved_necks.is_empty() and _offset_edits.is_empty():
		_status = "No necks moved (Alt+arrows) or offsets edited to write"
		return
	var doc := CfgDocument.open(MapSpriteExporter.DATA_FILE)
	if not _moved_necks.is_empty():
		var necks: Dictionary = doc.get_value("heads", "neck", {}).duplicate()
		necks.merge(_moved_necks, true)
		doc.set_value("heads", "neck", necks)
	if not _offset_edits.is_empty() and not doc.has_section("sprite_offsets"):
		doc.add_section("sprite_offsets", "walk_right")
	for name: String in _offset_edits:
		# What the viewer shows is what's written: the sprite's own offsets as they are now.
		var own: Variant = MapSprites.SPRITE_OFFSETS.get(name)
		doc.set_value("sprite_offsets", name, own.duplicate(true) if own != null else null)
	var err := doc.save()
	var what := []
	if not _moved_necks.is_empty():
		what.append("%d sprites' necks" % _moved_necks.size())
	if not _offset_edits.is_empty():
		what.append("%d sprites' offsets" % _offset_edits.size())
	_status = "Wrote %s to %s" % [" and ".join(what), MapSpriteExporter.DATA_FILE.get_file()] if err == OK \
		else "Couldn't write %s (error %d)" % [MapSpriteExporter.DATA_FILE.get_file(), err]
	if err == OK:
		_moved_necks.clear()
		_offset_edits.clear()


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
		KEY_B: _ask_bake(event.shift_pressed)
		KEY_C: _ask_clear()
		KEY_U: _ask_undo()
		KEY_S: seams = not seams
		KEY_F: _ask_fill(event.shift_pressed)
		KEY_H:
			var heads: Array = [""] + _heads()
			head = heads[(heads.find(head) + (-1 if event.shift_pressed else 1) + heads.size()) % heads.size()]
		KEY_W: _write_edits()
		KEY_V:
			var sets := MapSprites.variant_sets()
			variants = sets[(sets.find(variants) + (-1 if event.shift_pressed else 1) + sets.size()) % sets.size()]
		KEY_PAGEUP: _scroll_by(-(size.y - _top()) * 0.8, _over_panel(get_local_mouse_position()))
		KEY_PAGEDOWN: _scroll_by((size.y - _top()) * 0.8, _over_panel(get_local_mouse_position()))
		KEY_HOME:
			if _over_panel(get_local_mouse_position()):
				_panel_scroll = 0.0
			else:
				_scroll = 0.0


## Scrolls the grid, or the close-up panel (`panel`), clamped to its height.
func _scroll_by(amount: float, panel := false) -> void:
	var view := size.y - _top() - PAD
	if panel:
		_panel_scroll = clampf(_panel_scroll + amount, 0.0, maxf(0.0, _panel_height - view))
	else:
		_scroll = clampf(_scroll + amount, 0.0, maxf(0.0, _grid_height - view))


func _over_panel(at: Vector2) -> bool:
	return at.x > _grid_width() + PAD


## Whether `key` was pressed a second time within CONFIRM_TIME; if not, asks (`prompt`
## in the status line).
func _confirm(key: String, prompt: String) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if _asked != key or now - _asked_at > CONFIRM_TIME:
		_asked = key
		_asked_at = now
		_status = "Press %s again to %s" % [key, prompt]
		return false
	_asked = ""
	return true


## Remembers a write U can undo, after it's done.
func _wrote(path: String, backup: String, what: String) -> void:
	_writes.append({"path": path, "backup": backup, "md5": FileAccess.get_md5(path), "what": what})


## The selected sprite's sheet, as a path.
func _sheet_path() -> String:
	return MapSpriteExporter.ART_DIR + MapSprites.SPRITES[selected].sheet + ".ase"


## The first B asks; a second one within CONFIRM_TIME writes the data version of the
## selected sprite's animation into its sheet: only the focused layer, if one is;
## `from_idle` (Shift): each layer from the idle's first frame.
func _ask_bake(from_idle: bool) -> void:
	if not MapSprites.SPRITES.has(selected):
		return
	var path := _sheet_path()
	var what := "%s's data %s%s%s" % [selected, anim, " (%s only)" % focus if focus != "" else "",
		" from the idle" if from_idle else ""]
	if not _confirm("Shift+B" if from_idle else "B", "write %s into %s (backed up first; close or reload it in the art program)" % [
			what, path.get_file()]):
		return
	var result := MapSpriteBaker.bake(path, selected, anim, MapSpriteBaker.BACKUP_DIR, [focus] if focus != "" else [], from_idle)
	if result.has("error"):
		_status = "Bake failed: " + result.error
		return
	_wrote(path, result.backup, "the bake of " + what)
	_export()
	_status = "Baked %s into %s (backup: %s; U undoes). Reload the sheet in the art program before editing." % [
		what, path.get_file(), result.backup.get_file()]


## The first C asks; a second one empties the selected sprite's cell under the
## animation's tag, so it plays the data version again.
func _ask_clear() -> void:
	if not MapSprites.SPRITES.has(selected):
		return
	var path := _sheet_path()
	if not _confirm("C", "clear %s's %s frames in %s, back to the data version (backed up first)" % [selected, anim, path.get_file()]):
		return
	var result := MapSpriteBaker.clear(path, selected, anim)
	if result.has("error"):
		_status = "Clear failed: " + result.error
		return
	_wrote(path, result.backup, "the clearing of %s's %s" % [selected, anim])
	_export()
	_status = "Cleared %s's %s in %s (backup: %s; U undoes). Reload the sheet in the art program before editing." % [
		selected, anim, path.get_file(), result.backup.get_file()]


## The first U asks; a second one puts the last write's sheet back as it was, unless
## it changed since.
func _ask_undo() -> void:
	if _writes.is_empty():
		_status = "Nothing to undo (bakes, clears and fills since the viewer opened)"
		return
	var last: Dictionary = _writes[-1]
	if not _confirm("U", "undo %s in %s" % [last.what, last.path.get_file()]):
		return
	var result := MapSpriteBaker.restore(last.path, last.backup, last.md5)
	if result.has("error"):
		_status = "Undo failed: " + result.error
		return
	_writes.pop_back()
	_export()
	_status = "Undid %s: %s is back from %s. Reload it in the art program before editing." % [
		last.what, last.path.get_file(), last.backup.get_file()]


## The first F asks; a second one within CONFIRM_TIME fills the seams of the selected
## sprite (`whole_sheet`: of every sprite on its sheet).
func _ask_fill(whole_sheet: bool) -> void:
	if not MapSprites.SPRITES.has(selected):
		return
	var path := _sheet_path()
	var file := path.get_file()
	var who := "every sprite on %s" % file if whole_sheet else selected
	if not _confirm("Shift+F" if whole_sheet else "F", "fill the seams of %s in %s (backed up first; close or reload it in the art program)" % [
			who, file]):
		return
	var result := MapSpriteSeams.fill(path, [] if whole_sheet else [selected])
	if result.has("error"):
		_status = "Fill failed: " + result.error
		return
	_filled = result.filled
	seams = true
	if result.pixels == 0:
		_status = "Nothing to fill for %s (%d seams left to draw by hand)" % [who, result.left]
		return
	_wrote(path, result.backup, "the seam fill of " + who)
	_export()
	_status = "Filled %d seams of %s with %d pixels (%d left to draw by hand; backup: %s; U undoes). Reload the sheet in the art program before editing." % [
		result.filled.size(), who, result.pixels, result.left, result.backup.get_file()]


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: _scroll_by(-SCROLL_STEP, _over_panel(event.position))
		MOUSE_BUTTON_WHEEL_DOWN: _scroll_by(SCROLL_STEP, _over_panel(event.position))
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			if event.position.y < _top():
				return
			for hit: Dictionary in _offset_hits:
				if hit.rect.has_point(event.position):
					_click_offsets(hit, event.button_index == MOUSE_BUTTON_RIGHT)
					return
			if event.button_index != MOUSE_BUTTON_LEFT:
				return
			for name: String in _slots:
				if _slots[name].has_point(event.position):
					if name != selected:
						focus = ""
					selected = name


## A click on the offset table: a step's cell moves the layer a pixel down there (`up`:
## up), "x" puts the row back on the animation's, a layer's name focuses it.
func _click_offsets(hit: Dictionary, up: bool) -> void:
	var layer: String = hit.layer
	if hit.kind == "name":
		if not up:
			focus = "" if focus == layer else layer
		return
	var data_anim: String = MapSprites.resolve(selected, anim).data
	var offsets: Variant = null
	if hit.kind == "step":
		offsets = _offsets_of(selected, data_anim, layer)
		offsets[hit.step] += -1 if up else 1
		# Back on the animation's: no override.
		if offsets == _offsets_of("", data_anim, layer):
			offsets = null
	_offset_edits.get_or_add(selected, {}).get_or_add(data_anim, {})[layer] = offsets
	MapSprites.set_offsets(selected, data_anim, layer, offsets)
	_status = "%s's %s %s: %s (W writes)" % [selected, data_anim, layer,
		offsets if offsets != null else "the animation's"]


## A layer's offsets in a sprite's data version of `data_anim` ("": the animation's own),
## one per step (0 where the data has none).
func _offsets_of(name: String, data_anim: String, layer: String) -> Array:
	var section := MapSprites.data_offsets(name, data_anim)
	var given: Array = section.get(layer, [])
	var result := []
	for i in section.get("durations", []).size():
		result.append(int(given[i]) if i < given.size() else 0)
	return result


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
	var versions := [_frames(selected, data, true)]
	var titles := ["%s, data" % anim if MapSprites.uses_data(selected, anim, data) else "%s, drawn" % anim]
	if not MapSprites.uses_data(selected, anim, data):
		versions.append(_frames(selected, true, true))
		titles.append("%s, data" % anim)
	var left := _grid_width() + PAD * 2
	var width := (size.x - left - PAD * versions.size()) / versions.size()
	var font := ThemeDB.fallback_font
	_scroll_by(0.0, true)
	var top := _top() - _panel_scroll
	var bottom := 0.0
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
		_draw_sprite(s, frame, Vector2(x, top + PAD), big, selected if v == 0 else "", neck)
		var y: float = top + PAD * 2 + cell * big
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
		bottom = maxf(bottom, y + 34 + ceili(float(n) / columns) * (cell * small + 6))
	bottom = _draw_offsets(Vector2(left, bottom + PAD), versions[-1])
	_panel_height = bottom + _panel_scroll - _top()


## The selected sprite's data version as a table (see the top): a row per layer it
## draws, a column per step, the current one lit; `s` is the data version's frames.
## Returns where it ends (`at.y` if there's no table).
func _draw_offsets(at: Vector2, s: Dictionary) -> float:
	_offset_hits.clear()
	var font := ThemeDB.fallback_font
	var data_anim: String = MapSprites.resolve(selected, anim).data
	var steps: int = MapSprites.data_offsets(selected, data_anim).get("durations", []).size()
	if steps == 0:
		return at.y
	var edits: Dictionary = _offset_edits.get(selected, {}).get(data_anim, {})
	var own: Dictionary = MapSprites.SPRITE_OFFSETS.get(selected, {}).get(data_anim, {})
	draw_string(font, at + Vector2(0, 13), "%s offsets (px down per step)%s" % [data_anim,
		"   unwritten: W writes" if not edits.is_empty() else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.7))
	var y := at.y + TABLE_ROW + 4
	var step_now := _frame_of(s)
	for i in steps:
		var x := at.x + TABLE_NAME + i * TABLE_CELL
		draw_string(font, Vector2(x, y + 13), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, TABLE_CELL, 12,
			Color.GOLD if i == step_now else Color(1, 1, 1, 0.5))
	var layers := []
	for layer: String in MapSprites.SPRITES[selected].layers:
		var base := MapSprites.base_layer(layer)
		if MapSprites.LAYERS.has(base) and not layers.has(base):
			layers.append(base)
	layers.sort_custom(func(a: String, b: String) -> bool: return MapSprites.LAYERS.find(a) < MapSprites.LAYERS.find(b))
	for layer: String in layers:
		y += TABLE_ROW
		var name_rect := Rect2(at.x, y, TABLE_NAME - 4, TABLE_ROW - 2)
		if layer == focus:
			draw_rect(name_rect, Color(Color.GOLD, 0.25))
		var mark := " *" if edits.has(layer) else ""
		draw_string(font, Vector2(at.x + 3, y + 13), layer + mark, HORIZONTAL_ALIGNMENT_LEFT, TABLE_NAME - 6, 13,
			Color.GOLD if own.has(layer) else Color.WHITE)
		_offset_hits.append({"rect": name_rect, "kind": "name", "layer": layer})
		var offsets := _offsets_of(selected, data_anim, layer)
		for i in steps:
			var cell := Rect2(at.x + TABLE_NAME + i * TABLE_CELL, y, TABLE_CELL - 2, TABLE_ROW - 2)
			draw_rect(cell, Color(1, 1, 1, 0.14 if i == step_now else 0.06))
			var o: int = offsets[i]
			draw_string(font, cell.position + Vector2(0, 13), str(o) if o != 0 else "·", HORIZONTAL_ALIGNMENT_CENTER,
				cell.size.x, 13, Color.WHITE if o != 0 else Color(1, 1, 1, 0.35))
			_offset_hits.append({"rect": cell, "kind": "step", "layer": layer, "step": i})
		if own.has(layer):
			var reset := Rect2(at.x + TABLE_NAME + steps * TABLE_CELL + 2, y, TABLE_ROW, TABLE_ROW - 2)
			draw_string(font, reset.position + Vector2(0, 13), "x", HORIZONTAL_ALIGNMENT_CENTER, reset.size.x, 13, Color.TOMATO)
			_offset_hits.append({"rect": reset, "kind": "reset", "layer": layer})
	return y + TABLE_ROW


## A sprite's frames as the viewer shows them; `focused`: with the focused layer lit
## (not while seams are marked, which read the frames' pixels).
func _frames(name: String, data_version: bool, focused := false) -> Dictionary:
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
	if focused and focus != "" and not seams:
		look["focus"] = focus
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
