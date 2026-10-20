extends Control
## Ramp tool (dev tool): merges shades of the map sprites' ramps (RampMerger; design:
## docs/map_sprites.md). Pick a role on the left; its shades show with how many pixels
## of the sheets use each. Click a shade, then the shade to merge it into; click a merged
## shade to unmerge it. Every sprite previews the merges (hold Space to see them without).
## Enter (twice) applies them all: the sheets and data are backed up, then rewritten, and
## the sprites exported again. Run from the project folder:
##   godot --path . res://tools/ramp_tool.tscn
## Keys: Up/Down role, 1-5 side colors, Space (held) without the merges, Esc drop the
## picked shade, Backspace undo the last merge, Delete undo every merge, +/- (or
## Ctrl+wheel) zoom the previews, the mouse wheel (or Page Up/Down, Home) scroll them.
## Left/Right step every preview through its sheet's frames (all the animations, in sheet
## order), back to the first idle frame past either end.
## H highlights the selected role's pixels on the previews (everything else greyed, the
## shadow layer opaque, sprites using it framed); right-click a shade to highlight only
## it (again to go back to the whole role).

const COLORS: Array[String] = ["blue", "red", "green", "purple", "yellow"]
const TOP := 52
const PAD := 12
const LIST_WIDTH := 330
const ROW := 22
const MINI := 10
const BIG := 44
const CONFIRM_TIME := 3.0
const BG := Color("24242c")
const GRASS := Color("5f9a3c")

var color := "blue"
var zoom := 2
const MAX_ZOOM := 8
const SCROLL_STEP := 60.0
## How far the previews are scrolled down, and how tall they are (clamps the scroll).
var _scroll := 0.0
var _previews_height := 0.0
var role_index := 0
## Pending merges: {role: {shade: shade it goes into}}, and the order they were made in.
var merges := {}
var history := []
var picked := -1
var _usage := {}
var _status := ""
var _apply_asked := -INF
var _show_original := false
## Whether the previews highlight the selected role (H), and the one shade of it they
## highlight instead (right-click), or -1.
var highlight := false
var highlight_shade := -1
## The frame the previews show (Left/Right), or -1 for each sprite's first idle frame,
## and the most frames any sprite has.
var frame := -1
var _frame_count := 1
## Click targets: role rows and the selected role's shades.
var _role_rows := {}
var _shade_boxes := {}
## Preview textures by sprite, and what they were made for.
var _previews := {}
var _previews_for := ""
## The part of a cell the previews show: what any sprite or its tile covers.
var _crop := Rect2i()


func _ready() -> void:
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.title = "Ramp tool"
	if not Engine.is_embedded_in_editor():
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen).size
		window.size = Vector2i(1280, 840).min(usable - Vector2i(40, 80))
		window.move_to_center()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if MapSpriteExporter.stale():
		MapSpriteExporter.run()
	_usage = RampMerger.usage()
	_status = "Pick a shade, then the shade to merge it into."


func _process(_delta: float) -> void:
	var original := Input.is_key_pressed(KEY_SPACE)
	if original != _show_original:
		_show_original = original
	queue_redraw()


func roles() -> Array:
	return MapSprites.ROLES.keys()


func role() -> String:
	return roles()[role_index]


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.is_echo():
		return
	match event.keycode:
		KEY_UP, KEY_DOWN:
			role_index = (role_index + (1 if event.keycode == KEY_DOWN else -1) + roles().size()) % roles().size()
			picked = -1
			highlight_shade = -1
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: color = COLORS[event.keycode - KEY_1]
		KEY_H: highlight = not highlight
		KEY_LEFT, KEY_RIGHT:
			# -1 (first idle) sits between the last frame and frame 0.
			frame = posmod(frame + 1 + (1 if event.keycode == KEY_RIGHT else -1), _frame_count + 1) - 1
		KEY_ESCAPE: picked = -1
		KEY_BACKSPACE:
			if not history.is_empty():
				var last: Array = history.pop_back()
				merges[last[0]].erase(last[1])
				_status = "Undid %s %d." % [last[0], last[1]]
		KEY_DELETE:
			merges.clear()
			history.clear()
			_status = "Undid every merge."
		KEY_ENTER, KEY_KP_ENTER: _ask_apply()
		KEY_EQUAL, KEY_KP_ADD: zoom = mini(zoom + 1, MAX_ZOOM)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom = maxi(zoom - 1, 1)
		KEY_PAGEUP: _scroll_by(-(size.y - _previews_top()) * 0.8)
		KEY_PAGEDOWN: _scroll_by((size.y - _previews_top()) * 0.8)
		KEY_HOME: _scroll = 0.0


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
		if event.ctrl_pressed:
			zoom = clampi(zoom + (1 if up else -1), 1, MAX_ZOOM)
		else:
			_scroll_by(-SCROLL_STEP if up else SCROLL_STEP)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		for shade: int in _shade_boxes:
			if _shade_boxes[shade].has_point(event.position):
				highlight_shade = -1 if highlight_shade == shade else shade
				highlight = true
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	for i: int in _role_rows:
		if _role_rows[i].has_point(event.position):
			role_index = i
			picked = -1
			highlight_shade = -1
			return
	for shade: int in _shade_boxes:
		if _shade_boxes[shade].has_point(event.position):
			_click_shade(shade)
			return


func _click_shade(shade: int) -> void:
	var mine: Dictionary = merges.get_or_add(role(), {})
	if picked < 0:
		if mine.has(shade):
			mine.erase(shade)
			history.erase([role(), shade])
			_status = "Unmerged %s %d." % [role(), shade]
		else:
			picked = shade
			_status = "Merge %s %d into which shade?" % [role(), shade]
		return
	if shade == picked:
		picked = -1
		return
	var trial := merges.duplicate(true)
	trial[role()][picked] = shade
	var resolved := RampMerger.resolve(trial)
	if resolved.has("error"):
		_status = resolved.error
		picked = -1
		return
	mine[picked] = shade
	history.append([role(), picked])
	_status = "%s %d goes into %d." % [role(), picked, shade]
	picked = -1


## The first Enter asks; a second within CONFIRM_TIME applies every merge.
func _ask_apply() -> void:
	var resolved := RampMerger.resolve(_pending())
	if resolved.has("error"):
		_status = resolved.error
		return
	var count := 0
	for r: String in resolved:
		count += resolved[r].size()
	if count == 0:
		_status = "No merges to apply."
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _apply_asked > CONFIRM_TIME:
		_apply_asked = now
		_status = "Press Enter again to merge %d shades (the sheets and data are backed up first; close or reload the sheets in the art program)." % count
		return
	_apply_asked = -INF
	var result := RampMerger.apply(resolved)
	if result.has("error"):
		_status = "Failed: " + result.error
		return
	var errors := MapSpriteExporter.run()
	merges.clear()
	history.clear()
	_usage = RampMerger.usage()
	_previews_for = ""
	_status = "Merged %d shades; backups in art/map_sprites/backups/.%s Reload the sheets in the art program." % [count,
		"" if errors.is_empty() else " Export failed: " + errors[0]]


## The merges with empty roles left out.
func _pending() -> Dictionary:
	var result := {}
	for r: String in merges:
		if not merges[r].is_empty():
			result[r] = merges[r]
	return result


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font := ThemeDB.fallback_font
	var resolved := RampMerger.resolve(_pending())
	if resolved.has("error"):
		resolved = {}
	_draw_previews(resolved)
	_draw_roles(font, resolved)
	_draw_shades(font, resolved)
	draw_string(font, Vector2(PAD, 22), _status, HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2, 15,
		Color.TOMATO if _status.begins_with("Failed") else Color.WHITE)
	draw_string(font, Vector2(PAD, 42), "side: %s   %s%s%s     click: pick / merge / unmerge   right-click: highlight shade   H: highlight role   Left/Right: frame   Up/Down: role   1-5: side   Space (hold): without merges   Esc   Backspace: undo   Delete: undo all   +/- or Ctrl+wheel: zoom   wheel: scroll   Enter (twice): apply" % [
		color, "first idle frame" if frame < 0 else "frame %d/%d" % [frame, _frame_count - 1],
		"   (WITHOUT MERGES)" if _show_original else "", _highlight_label()],
		HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2, 12, Color(1, 1, 1, 0.55))


## Every role: its name, then its shades (a merged one shows the one it goes into, small).
func _draw_roles(font: Font, resolved: Dictionary) -> void:
	_role_rows.clear()
	var y := TOP + PAD
	for i in roles().size():
		var r: String = roles()[i]
		var rect := Rect2(PAD, y, LIST_WIDTH, ROW)
		_role_rows[i] = rect
		if i == role_index:
			draw_rect(rect, Color(1, 1, 1, 0.08))
		var merged: Dictionary = resolved.get(r, {})
		draw_string(font, Vector2(PAD + 6, y + 15), "%s%s" % [r, " (-%d)" % merged.size() if not merged.is_empty() else ""],
			HORIZONTAL_ALIGNMENT_LEFT, 130, 13, Color.GOLD if i == role_index else Color.WHITE)
		var keys: Array = MapSprites.ROLES[r]["keys"]
		for shade in keys.size():
			var at := Vector2(PAD + 140 + shade * (MINI + 2), y + 6)
			if merged.has(shade):
				draw_rect(Rect2(at + Vector2(2, 2), Vector2(MINI - 4, MINI - 4)), Color(keys[merged[shade]]))
			else:
				draw_rect(Rect2(at, Vector2(MINI, MINI)), Color(keys[shade]))
		y += ROW


## The selected role's shades, big: number, pixels using it, and where it merges.
func _draw_shades(font: Font, resolved: Dictionary) -> void:
	_shade_boxes.clear()
	var r := role()
	var keys: Array = MapSprites.ROLES[r]["keys"]
	var merged: Dictionary = resolved.get(r, {})
	var left := PAD * 3 + LIST_WIDTH
	var y := TOP + PAD
	draw_string(font, Vector2(left, y + 14), "%s%s" % [r, "   (set by %s)" % MapSprites.ROLES[r].set_by if MapSprites.ROLES[r].has("set_by") else ""],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.GOLD)
	y += 24
	var step := BIG + 14
	for shade in keys.size():
		var at := Vector2(left + shade * step, y)
		var box := Rect2(at, Vector2(BIG, BIG))
		_shade_boxes[shade] = box
		draw_rect(box, Color(keys[shade]))
		if merged.has(shade):
			draw_rect(Rect2(at + Vector2(BIG * 0.5, BIG * 0.5), Vector2(BIG * 0.5, BIG * 0.5)), Color(keys[merged[shade]]))
			draw_rect(box, Color(0, 0, 0, 0.35))
		draw_rect(box, Color.GOLD if shade == picked else Color(1, 1, 1, 0.25), false, 3.0 if shade == picked else 1.0)
		if highlight and shade == highlight_shade:
			draw_rect(box.grow(4), Color.AQUA, false, 2.0)
		draw_string(font, at + Vector2(0, BIG + 14), "%d%s" % [shade, " → %d" % merged[shade] if merged.has(shade) else ""],
			HORIZONTAL_ALIGNMENT_LEFT, step, 13)
		draw_string(font, at + Vector2(0, BIG + 28), "%d px" % _usage.get(String(keys[shade]).to_lower(), 0),
			HORIZONTAL_ALIGNMENT_LEFT, step, 11, Color(1, 1, 1, 0.6))


func _scroll_by(amount: float) -> void:
	_scroll = clampf(_scroll + amount, 0.0, maxf(0.0, _previews_height - (size.y - _previews_top() - PAD)))


## Where the previews start, under the selected role's shades.
func _previews_top() -> float:
	return TOP + PAD + 24 + BIG + 50


## "HIGHLIGHT: <role> [shade]" when highlighting, for the header.
func _highlight_label() -> String:
	if not highlight:
		return ""
	return "   HIGHLIGHT: %s%s" % [role(), " %d" % highlight_shade if highlight_shade >= 0 else ""]


## The key colors (as RGBA32) the previews highlight: the selected role's, or the one
## right-clicked shade's. Empty when not highlighting.
func _highlighted() -> Dictionary:
	var result := {}
	if not highlight:
		return result
	var keys: Array = MapSprites.ROLES[role()]["keys"]
	for shade in keys.size():
		if highlight_shade < 0 or shade == highlight_shade:
			result[Color(keys[shade]).to_rgba32()] = true
	return result


## Every sprite's frame (Left/Right; its first idle frame at first), painted with the
## merges (or without, Space held), in rows that scroll under the shades. Highlighting,
## only the highlighted key colors keep their paint; a sprite with any of them is outlined.
func _draw_previews(resolved: Dictionary) -> void:
	var preview_merges := {} if _show_original else resolved
	var lit := _highlighted()
	var made_for := "%s|%s|%s|%d" % [color, var_to_str(preview_merges), var_to_str(lit.keys()), frame]
	if made_for != _previews_for:
		_previews_for = made_for
		_previews.clear()
		_frame_count = 1
		var paint := MapSprites.paint_table({"faction": color}, preview_merges)
		_crop = Rect2i()
		for name: String in MapSprites.SPRITES:
			var p := _preview(name, paint, lit)
			_frame_count = maxi(_frame_count, p.frames)
			_previews[name] = p
			for used: Rect2i in [p.body.get_image().get_used_rect(), Rect2i(p.tile, Vector2i.ONE * BattleMap.TILE)]:
				_crop = used if not _crop.has_area() else _crop.merge(used)
	var left := PAD * 3 + LIST_WIDTH
	_scroll_by(0.0)
	var at := Vector2(left, _previews_top() - _scroll)
	var row_height := 0.0
	for name: String in _previews:
		var p: Dictionary = _previews[name]
		var box := Vector2(_crop.size) * zoom
		if at.x + box.x > size.x - PAD and at.x > left:
			at = Vector2(left, at.y + row_height + 6)
			row_height = 0.0
		row_height = maxf(row_height, box.y)
		draw_rect(Rect2(at + Vector2(p.tile - _crop.position) * zoom, Vector2.ONE * BattleMap.TILE * zoom), GRASS)
		if p.shadow:
			draw_texture_rect_region(p.shadow, Rect2(at, box), Rect2(_crop), Color(1, 1, 1, 1.0 if highlight else MapSprites.SHADOW_ALPHA))
		draw_texture_rect_region(p.body, Rect2(at, box), Rect2(_crop))
		if p.hits > 0:
			draw_rect(Rect2(at, box).grow(2), Color.AQUA, false, 2.0)
		at.x += box.x + 6
	_previews_height = at.y + row_height + _scroll - _previews_top()
	# The header and the shades stay put over the scrolled previews.
	draw_rect(Rect2(left, 0, size.x - left, _previews_top() - 6), BG)


## A sprite's frame (`frame`, or its first idle one) painted with `paint`: {"body",
## "shadow", "cell", "tile", "hits", "frames"}. With `lit` key colors (RGBA32), every
## other pixel is greyed, and "hits" counts the lit ones (body and shadow). A frame past
## the sprite's last is left empty; "frames" is how many it has.
func _preview(name: String, paint: Dictionary, lit := {}) -> Dictionary:
	var info: Dictionary = MapSprites.SPRITES[name]
	var cell: int = info.cell
	var shown := frame
	if shown < 0:
		var idle: Dictionary = MapSprites.resolve(name, "idle").entry
		shown = idle.frames[0] if idle.has("frames") else idle.pose
	var frames := 1
	var hits := 0
	var body := Image.create_empty(cell, cell, false, Image.FORMAT_RGBA8)
	for layer in MapSprites.LAYERS:
		if not info.layers.has(layer):
			continue
		var src := MapSprites._image(info.layers[layer])
		frames = maxi(frames, src.get_width() / cell)
		if (shown + 1) * cell > src.get_width():
			continue
		for y in cell:
			for x in cell:
				var c := src.get_pixel(shown * cell + x, y)
				if c.a8 == 0:
					continue
				var key := c.to_rgba32()
				if lit.is_empty() or lit.has(key):
					hits += int(not lit.is_empty())
					body.set_pixel(x, y, paint.get(key, c))
				else:
					body.set_pixel(x, y, _greyed(paint.get(key, c)))
	var shadow_file: String = info.layers.get(MapSprites.SHADOW_LAYER, "")
	var shadow: ImageTexture = null
	var shadow_src: Image = MapSprites._image(shadow_file) if shadow_file != "" else null
	if shadow_src and (shown + 1) * cell <= shadow_src.get_width():
		var image := shadow_src.get_region(Rect2i(shown * cell, 0, cell, cell))
		if not lit.is_empty():
			for y in cell:
				for x in cell:
					var c := image.get_pixel(x, y)
					if c.a8 == 0:
						continue
					if lit.has(c.to_rgba32()):
						hits += 1
					else:
						image.set_pixel(x, y, _greyed(c))
		shadow = ImageTexture.create_from_image(image)
	return {"body": ImageTexture.create_from_image(body), "shadow": shadow, "cell": cell, "tile": info.tile, "hits": hits, "frames": frames}


## A pixel that isn't highlighted: a pale grey of its brightness, so the shapes still read
## and dark highlighted pixels (shadows, outlines) stand out as well as light ones.
static func _greyed(c: Color) -> Color:
	var v := lerpf(0.6, 0.85, c.get_luminance())
	return Color(v, v, v)
