extends Control
## Ramp painter (dev tool): turns a free-colored draft sprite into key colors (RampPainting;
## design: docs/map_sprites.md). Put drafts in art/map_sprites/drafts/ (any .ase, any
## colors, any layers; the first frame is used). Pick a role on the left and paint areas
## of the draft as it; each role's draft colors map onto its shades by brightness, or
## stretched over the ramp, or spread evenly (M), and any color can be sent to another shade: click it in the list
## under the roles, then click the shade. Enter (twice) writes <draft>_keyed.ase, indexed in
## the sprite sheets' palette, to copy into a sheet. The painting is saved as you go
## (<draft>.roles.json) and the draft reloads when it's saved again. Run from the project
## folder:
##   godot --path . res://tools/ramp_painter.tscn
## Beside the canvas, the draft as drawn (O hides it), the same size, so what each area
## is meant to be stays in view; the pixel under the cursor is outlined on both, and either
## can be painted on.
## Mouse: left paints, right unpaints. Keys: Up/Down role, B brush, F fill (touching
## pixels of the same color), G every pixel of that color, [ ] brush size, A all layers at
## once, S only the selected layer, Tab view (draft, roles, result), 1-5 side colors,
## M brightness/fit/spread, R reset the role's overrides, Ctrl+Z undo, +/- zoom,
## Page Up/Down other drafts, Enter (twice) write.

const COLORS: Array[String] = ["blue", "red", "green", "purple", "yellow"]
const VIEWS: Array[String] = ["draft", "roles", "result"]
const TOOLS := {KEY_B: "brush", KEY_F: "fill", KEY_G: "color"}
const TOP := 56
const PAD := 12
const LEFT_WIDTH := 310
const RIGHT_WIDTH := 200
const ROW := 20
const MINI := 9
const CONFIRM_TIME := 3.0
const POLL := 0.5
const BG := Color("24242c")
const UNPAINTED := Color(1, 0, 1)

var drafts: Array = []
var draft_index := 0
var painting: RampPainting
var role := 0
var layer := 0
var all_layers := false
var solo := false
## Whether the draft as drawn shows beside the canvas.
var show_original := true
var tool := "brush"
var radius := 0
var view := "roles"
var color := "blue"
var zoom := 0
## The draft color picked in the mapping list, waiting for a shade to go to.
var picked_source := ""
var _history := []
var _status := ""
var _write_asked := -INF
var _poll := 0.0
var _draft_time := 0
var _texture: ImageTexture
var _original: ImageTexture
var _dirty := true
## Worked out when the painting changes (not every frame): pixels painted per role, the
## selected role's draft colors and their shades, and each layer's unpainted pixels.
var _role_counts := {}
var _sources := {}
var _mapping := {}
var _unkeyed := {}
var _painting_stroke := false
var _role_rows := {}
var _layer_rows := {}
var _source_rows := {}
var _shade_boxes := {}


func _ready() -> void:
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.title = "Ramp painter"
	if not Engine.is_embedded_in_editor():
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen).size
		window.size = Vector2i(1280, 840).min(usable - Vector2i(40, 80))
		window.move_to_center()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RampPainting.DRAFT_DIR))
	_open_draft()


## The drafts in the folder (not the _keyed results).
func _list_drafts() -> Array:
	var files := Array(DirAccess.get_files_at(RampPainting.DRAFT_DIR)).filter(func(f: String) -> bool:
		return f.ends_with(".ase") and not f.ends_with("_keyed.ase"))
	files.sort()
	return files


func _open_draft() -> void:
	drafts = _list_drafts()
	painting = null
	_history.clear()
	if drafts.is_empty():
		_status = "No drafts yet: save a draft .ase in art/map_sprites/drafts/ (any colors, any layers)."
		return
	draft_index = clampi(draft_index, 0, drafts.size() - 1)
	var path: String = RampPainting.DRAFT_DIR + drafts[draft_index]
	painting = RampPainting.open(path)
	_draft_time = FileAccess.get_modified_time(path)
	if not painting.error.is_empty():
		_status = "%s: %s" % [drafts[draft_index], painting.error]
		painting = null
		return
	layer = clampi(layer, 0, painting.layer_names.size() - 1)
	zoom = 0
	_dirty = true
	_status = "%s: paint the draft's areas as roles." % drafts[draft_index]


func _process(delta: float) -> void:
	_poll += delta
	if _poll >= POLL and painting:
		_poll = 0.0
		var time := FileAccess.get_modified_time(painting.draft_path)
		if time != _draft_time:
			_draft_time = time
			painting.reload_draft()
			_dirty = true
			_status = "Reloaded %s." % drafts[draft_index]
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.is_echo():
		return
	if event.keycode == KEY_PAGEUP or event.keycode == KEY_PAGEDOWN:
		draft_index += 1 if event.keycode == KEY_PAGEDOWN else -1
		draft_index = posmod(draft_index, maxi(_list_drafts().size(), 1))
		_open_draft()
		return
	if painting == null:
		return
	match event.keycode:
		KEY_UP, KEY_DOWN:
			role = posmod(role + (1 if event.keycode == KEY_DOWN else -1), painting.role_names.size())
			picked_source = ""
			_dirty = true
		KEY_B, KEY_F, KEY_G: tool = TOOLS[event.keycode]
		KEY_BRACKETLEFT: radius = maxi(radius - 1, 0)
		KEY_BRACKETRIGHT: radius = mini(radius + 1, 4)
		KEY_A: all_layers = not all_layers
		KEY_O: show_original = not show_original
		KEY_S:
			solo = not solo
			_dirty = true
		KEY_TAB:
			view = VIEWS[(VIEWS.find(view) + (-1 if event.shift_pressed else 1) + VIEWS.size()) % VIEWS.size()]
			_dirty = true
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			color = COLORS[event.keycode - KEY_1]
			_dirty = true
		KEY_M:
			var setting: Dictionary = painting.settings.get_or_add(_role_name(), {})
			var modes := RampPainting.MODES
			setting.mode = modes[(modes.find(setting.get("mode", "brightness")) + 1) % modes.size()]
			_changed("%s: %s." % [_role_name(), setting.mode])
		KEY_R:
			painting.settings.get_or_add(_role_name(), {}).erase("overrides")
			_changed("%s: overrides reset." % _role_name())
		KEY_Z:
			if event.ctrl_pressed and not _history.is_empty():
				painting.painted.assign(_history.pop_back())
				_changed("Undone.")
		KEY_EQUAL, KEY_KP_ADD: zoom = mini(_zoom() + 1, 24)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom = maxi(_zoom() - 1, 1)
		KEY_ENTER, KEY_KP_ENTER: _ask_write()


func _role_name() -> String:
	return painting.role_names[role]


## After a change to the painting: save it and redraw.
func _changed(status := "") -> void:
	painting.save_roles()
	_dirty = true
	if status != "":
		_status = status


func _gui_input(event: InputEvent) -> void:
	if painting == null:
		return
	if event is InputEventMouseButton:
		if not event.pressed:
			if _painting_stroke:
				_painting_stroke = false
				_changed()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampi(_zoom() + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 1, 24)
			return
		if _click_panels(event):
			return
		var at := _canvas_cell(event.position)
		if at.x < 0:
			return
		_history.append(painting.painted.map(func(a: PackedInt32Array) -> PackedInt32Array: return a.duplicate()))
		if _history.size() > 40:
			_history.pop_front()
		var paint_role := role if event.button_index == MOUSE_BUTTON_LEFT else -1
		if tool == "brush":
			_painting_stroke = true
			painting.brush(_layers(), at, paint_role, radius)
			_dirty = true
		else:
			painting.fill(_layers(), at, paint_role, tool == "fill")
			_changed()
	elif event is InputEventMouseMotion and _painting_stroke:
		var at := _canvas_cell(event.position)
		if at.x >= 0:
			painting.brush(_layers(), at, role if event.button_mask & MOUSE_BUTTON_MASK_LEFT else -1, radius)
			_dirty = true


## Clicks on the role list, the mapping list, the ramp's shades or the layer list. True if
## it hit one.
func _click_panels(event: InputEventMouseButton) -> bool:
	if event.button_index != MOUSE_BUTTON_LEFT:
		return false
	for i: int in _role_rows:
		if _role_rows[i].has_point(event.position):
			role = i
			picked_source = ""
			_dirty = true
			return true
	for hex: String in _source_rows:
		if _source_rows[hex].has_point(event.position):
			picked_source = "" if picked_source == hex else hex
			return true
	for shade: int in _shade_boxes:
		if _shade_boxes[shade].has_point(event.position):
			if picked_source != "":
				var setting: Dictionary = painting.settings.get_or_add(_role_name(), {})
				setting.get_or_add("overrides", {})[picked_source] = shade
				_changed("#%s becomes %s %d." % [picked_source, _role_name(), shade])
				picked_source = ""
			return true
	for i: int in _layer_rows:
		if _layer_rows[i].has_point(event.position):
			layer = i
			_dirty = true
			return true
	return false


## The layers painting reaches: the selected one, or all of them.
func _layers() -> Array:
	return range(painting.layer_names.size()) if all_layers else [layer]


## The space between the panels, for the canvas (and the original beside it).
func _work_area() -> Rect2:
	var left := PAD * 2 + LEFT_WIDTH
	return Rect2(left, TOP + PAD, size.x - left - RIGHT_WIDTH - PAD * 2, size.y - TOP - PAD * 2 - 14)


## Whether the original shows: asked for, and the canvas isn't showing the draft anyway.
func _original_shown() -> bool:
	return show_original and view != "draft"


func _canvas_rect() -> Rect2:
	var area := _work_area()
	if _original_shown():
		area.size.x = (area.size.x - PAD) / 2.0
	return area


## Where the original goes: right of the canvas, the same size.
func _original_rect() -> Rect2:
	var canvas := _canvas_rect()
	return Rect2(canvas.position + Vector2(Vector2(painting.size).x * _zoom() + PAD, 0), canvas.size)


func _zoom() -> int:
	var area := _canvas_rect().size
	var fit := clampi(int(minf(area.x / painting.size.x, area.y / painting.size.y)), 1, 24)
	return zoom if zoom > 0 else fit


## The draft pixel under `pos` on the canvas or the original, or (-1, -1).
func _canvas_cell(pos: Vector2) -> Vector2i:
	var origins := [_canvas_rect().position]
	if _original_shown():
		origins.append(_original_rect().position)
	for origin: Vector2 in origins:
		var at := Vector2i(((pos - origin) / _zoom()).floor())
		if at.x >= 0 and at.y >= 0 and at.x < painting.size.x and at.y < painting.size.y:
			return at
	return Vector2i(-1, -1)


## A role's highlight in the roles view (and its dot in the list): hues spread around
## the wheel, so neighbors in the list look different.
func _role_color(r: int) -> Color:
	return Color.from_hsv(fmod(r * 0.618034, 1.0), 0.7, 1.0)


## Redoes the canvas and what the panels show, after a change.
func _refresh() -> void:
	_texture = ImageTexture.create_from_image(_compose(view))
	_original = ImageTexture.create_from_image(_compose("draft"))
	_role_counts.clear()
	for l in painting.painted.size():
		for r in painting.painted[l]:
			if r >= 0:
				_role_counts[r] = _role_counts.get(r, 0) + 1
	_sources = painting.sources(role)
	_mapping = painting.mapping(role)
	_unkeyed.clear()
	for l in painting.layer_names.size():
		_unkeyed[l] = painting.keyed(l).unkeyed


## The canvas image for `shown_view` (draft, roles or result).
func _compose(shown_view: String) -> Image:
	var s := painting.size
	var image := Image.create_empty(s.x, s.y, false, Image.FORMAT_RGBA8)
	var shown := [layer] if solo else range(painting.layer_names.size())
	var paint := MapSprites.paint_table({"faction": color})
	for l: int in shown:
		var src: Image = painting.images[l]
		if shown_view == "result":
			src = painting.keyed(l).image
		for y in s.y:
			for x in s.x:
				var c := src.get_pixel(x, y)
				if c.a8 == 0:
					continue
				match shown_view:
					"draft":
						image.set_pixel(x, y, c)
					"result":
						image.set_pixel(x, y, paint.get(c.to_rgba32(), c))
					"roles":
						var r := painting.role_at(l, Vector2i(x, y))
						var v := c.get_luminance()
						var base := Color(v, v, v)
						image.set_pixel(x, y, base.lerp(_role_color(r), 0.65) if r >= 0 else base.lerp(UNPAINTED, 0.9).darkened(0.3))
	return image


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(PAD, 22), _status, HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2, 15,
		Color.TOMATO if _status.begins_with("Failed") or _status.contains("aren't") else Color.WHITE)
	draw_string(font, Vector2(PAD, 44), "left: paint  right: unpaint   Up/Down: role   B/F/G: brush/fill/color   [ ]: size   A: all layers   S: solo   O: original   Tab: view   1-5: side   M: mode   R: reset   Ctrl+Z   +/-   PgUp/PgDn: draft   Enter (twice): write",
		HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2, 12, Color(1, 1, 1, 0.55))
	if painting == null:
		return
	if _dirty:
		_dirty = false
		_refresh()
	var canvas := _canvas_rect()
	var z := _zoom()
	var drawn := Vector2(painting.size) * z
	draw_rect(Rect2(canvas.position, drawn), Color(1, 1, 1, 0.04))
	draw_texture_rect(_texture, Rect2(canvas.position, drawn), false)
	var origins := [canvas.position]
	if _original_shown():
		var original := _original_rect()
		draw_rect(Rect2(original.position, drawn), Color(1, 1, 1, 0.04))
		draw_texture_rect(_original, Rect2(original.position, drawn), false)
		draw_string(font, original.position + Vector2(0, drawn.y + 14), "as drawn (O hides)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.5))
		origins.append(original.position)
	# The pixel under the cursor (and the brush around it), on both.
	var at := _canvas_cell(get_local_mouse_position())
	if at.x >= 0:
		var reach := radius if tool == "brush" else 0
		for origin: Vector2 in origins:
			draw_rect(Rect2(origin + Vector2(at - Vector2i.ONE * reach) * z, Vector2.ONE * (reach * 2 + 1) * z), Color.WHITE, false, 1.0)
	_draw_roles(font)
	_draw_mapping(font)
	_draw_layers(font, canvas)


## Every role: its name, its shades, and how many pixels are painted as it.
func _draw_roles(font: Font) -> void:
	_role_rows.clear()
	var counts := _role_counts
	var y := TOP + PAD
	for i in painting.role_names.size():
		var rect := Rect2(PAD, y, LEFT_WIDTH, ROW)
		_role_rows[i] = rect
		if i == role:
			draw_rect(rect, Color(1, 1, 1, 0.08))
		draw_rect(Rect2(PAD + 4, y + 6, 8, 8), _role_color(i))
		draw_string(font, Vector2(PAD + 18, y + 14), painting.role_names[i], HORIZONTAL_ALIGNMENT_LEFT, 100, 13,
			Color.GOLD if i == role else Color.WHITE)
		var keys: Array = MapSprites.ROLES[painting.role_names[i]]["keys"]
		for shade in keys.size():
			draw_rect(Rect2(PAD + 120 + shade * (MINI + 2), y + 5, MINI, MINI), Color(keys[shade]))
		if counts.has(i):
			draw_string(font, Vector2(PAD + 250, y + 14), "%d" % counts[i], HORIZONTAL_ALIGNMENT_RIGHT, 55, 11, Color(1, 1, 1, 0.6))
		y += ROW


## The selected role's shades, then each draft color painted as it, darkest first, and the
## shade it becomes (gold: picked; * set by hand).
func _draw_mapping(font: Font) -> void:
	_source_rows.clear()
	_shade_boxes.clear()
	var name := _role_name()
	var keys: Array = MapSprites.ROLES[name]["keys"]
	var setting: Dictionary = painting.settings.get(name, {})
	var y := TOP + PAD + painting.role_names.size() * ROW + 14
	draw_string(font, Vector2(PAD, y + 12), "%s: %s" % [name, setting.get("mode", "brightness")], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.GOLD)
	y += 20
	for shade in keys.size():
		var box := Rect2(PAD + shade * 26, y, 22, 22)
		_shade_boxes[shade] = box
		draw_rect(box, Color(keys[shade]))
		draw_string(font, box.position + Vector2(6, 34), str(shade), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.6))
	y += 42
	var sources := _sources
	var mapping := _mapping
	var overrides: Dictionary = setting.get("overrides", {})
	for hex: String in sources:
		if y > size.y - 24:
			break
		var rect := Rect2(PAD, y, LEFT_WIDTH, 18)
		_source_rows[hex] = rect
		if hex == picked_source:
			draw_rect(rect, Color(1, 0.85, 0.3, 0.25))
		draw_rect(Rect2(PAD + 4, y + 2, 14, 14), Color(hex))
		draw_string(font, Vector2(PAD + 24, y + 13), "#%s  %d px" % [hex, sources[hex]], HORIZONTAL_ALIGNMENT_LEFT, 130, 11)
		draw_string(font, Vector2(PAD + 160, y + 13), "→ %d%s" % [mapping[hex], " *" if overrides.has(hex) else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_rect(Rect2(PAD + 210, y + 2, 14, 14), Color(keys[mapping[hex]]))
		y += 19


## The draft's layers (click to paint on one), the tool, and the drafts.
func _draw_layers(font: Font, canvas: Rect2) -> void:
	_layer_rows.clear()
	var x := size.x - RIGHT_WIDTH - PAD
	var y := TOP + PAD
	draw_string(font, Vector2(x, y + 12), "view: %s   side: %s" % [view, color], HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH, 13)
	y += 20
	draw_string(font, Vector2(x, y + 12), "tool: %s%s" % [tool, " (size %d)" % (radius * 2 + 1) if tool == "brush" else ""], HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH, 13)
	y += 28
	draw_string(font, Vector2(x, y + 12), "layers%s%s" % ["  (ALL)" if all_layers else "", "  (SOLO)" if solo else ""], HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH, 13, Color.GOLD)
	y += 18
	var any_odd := false
	for i in range(painting.layer_names.size() - 1, -1, -1):
		var rect := Rect2(x, y, RIGHT_WIDTH, ROW)
		_layer_rows[i] = rect
		if i == layer or all_layers:
			draw_rect(rect, Color(1, 1, 1, 0.08))
		var unpainted: int = _unkeyed.get(i, 0)
		var odd := not MapSprites.LAYERS.has(painting.layer_names[i]) and painting.layer_names[i] != MapSprites.SHADOW_LAYER
		any_odd = any_odd or odd
		draw_string(font, Vector2(x + 6, y + 14), painting.layer_names[i] + (" *" if odd else ""),
			HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH - 50, 13, Color.GOLD if i == layer else Color.WHITE)
		if unpainted > 0:
			draw_string(font, Vector2(x + RIGHT_WIDTH - 50, y + 14), "%d left" % unpainted, HORIZONTAL_ALIGNMENT_RIGHT, 46, 11, Color.TOMATO)
		y += ROW
	if any_odd:
		draw_string(font, Vector2(x, y + 12), "* not named like a sheet layer", HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH, 11, Color(1, 1, 1, 0.5))
		y += 16
	y += 16
	draw_string(font, Vector2(x, y + 12), "drafts (PgUp/PgDn)", HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH, 13, Color.GOLD)
	y += 18
	for i in drafts.size():
		draw_string(font, Vector2(x + 6, y + 13), drafts[i], HORIZONTAL_ALIGNMENT_LEFT, RIGHT_WIDTH - 6, 12, Color.GOLD if i == draft_index else Color(1, 1, 1, 0.7))
		y += 17
	# Under the cursor.
	var at := _canvas_cell(get_local_mouse_position())
	if at.x >= 0:
		var c := painting.color_at(layer, at)
		var r := painting.role_at(layer, at)
		draw_string(font, Vector2(canvas.position.x, size.y - 6), "(%d, %d)  %s: %s  %s" % [at.x, at.y, painting.layer_names[layer],
			"#" + c.to_html(false) if c.a8 != 0 else "empty", painting.role_names[r] if r >= 0 else ("unpainted" if c.a8 != 0 else "")],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))


## The first Enter asks; a second within CONFIRM_TIME writes <draft>_keyed.ase.
func _ask_write() -> void:
	var out := painting.draft_path.get_basename() + "_keyed.ase"
	var now := Time.get_ticks_msec() / 1000.0
	if now - _write_asked > CONFIRM_TIME:
		_write_asked = now
		_status = "Press Enter again to write %s%s." % [out.get_file(), " (the old one is backed up)" if FileAccess.file_exists(out) else ""]
		return
	_write_asked = -INF
	if FileAccess.file_exists(out):
		var backup := MapSpriteBaker.backup_path(out)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MapSpriteBaker.BACKUP_DIR))
		DirAccess.copy_absolute(ProjectSettings.globalize_path(out), ProjectSettings.globalize_path(backup))
	var sheets := MapSpriteExporter.sheet_files()
	var template: String = MapSpriteExporter.ART_DIR + ("tier1.ase" if sheets.has("tier1.ase") else sheets[0])
	var problem := painting.write_keyed(out, template)
	_status = "Failed: " + problem if problem != "" else "Wrote %s: copy its layers into a sheet cell." % out.get_file()
