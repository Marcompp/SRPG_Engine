class_name BattleCamera
extends Camera2D
## The battle view: a screen-sized window onto maps that can be bigger than the
## screen. Like GBA Fire Emblem, it scrolls to keep its focus (the cursor, or a
## moving unit) at least MARGIN tiles from the screen edge, and never shows past
## the map's edges. Maps that fit on one screen don't scroll; on an axis where the
## map is smaller than the screen, it sits in the middle.
##
## The player can zoom in and out (Q/E, the mouse wheel or the triggers) through the
## Zoom option's levels. canvas_items stretch draws at window resolution, a whole
## number of screen pixels per game pixel, so each level is rounded to the nearest
## zoom that keeps that true and the pixel art crisp: all exact at the 2x window, but
## 50% shows as 67% at 3x (1080p) and as 100% at 1x.

## Tiles kept between the focus and the screen edge.
const MARGIN := 2
## Scrolling (pixels per second, scaled by game speed like everything else): EASE
## times the distance left, between MIN_SPEED (fast enough to keep up with a held
## cursor) and SPEED. So a long jump (a new phase, the next enemy) pans across and
## slows as it arrives, instead of seeming to teleport.
const SPEED := 900.0
const MIN_SPEED := 420.0
const EASE := 6.0

## Top-left cell of the view the camera is heading for (scrolling works in whole
## cells; the screen may show a part of one more row or column past `view`).
var origin := Vector2i.ZERO
## Whole tiles on screen (20 x 11 at 640 x 360 and 100% zoom; more on a wider or
## taller window, where the viewport expands, or zoomed out).
var view: Vector2i:
	get:
		return Vector2i((screen_size() / BattleMap.TILE).floor())
var _map_size := Vector2i(15, 10)
## Screen shake strength in pixels, decaying to 0 (see shake()). Uses `offset`, so
## it never disturbs the scroll position.
var _shake := 0.0
## The cell last followed, which zooming keeps in place on the screen.
var _focus := Vector2i.ZERO
## Zoom actions held down. The triggers send a stream of axis events that all count
## as pressed past the deadzone, so a pull steps only once, until it's released.
var _held := {}
## Scenes: rows it may scroll past the map's bottom edge, so a speaker on the last
## rows can show above the dialogue box (see show_above; end_scene puts it back).
var _overscroll := 0


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	zoom = Vector2.ONE * _crisp(Settings.value("zoom"))


func _unhandled_input(event: InputEvent) -> void:
	for action in ["zoom_in", "zoom_out"]:
		if event.is_action_pressed(action):
			if not _held.get(action, false):
				step_zoom(1 if action == "zoom_in" else -1)
			_held[action] = true
		elif event.is_action_released(action):
			_held[action] = false


## The screen in map pixels (game pixels over the zoom).
func screen_size() -> Vector2:
	return get_viewport_rect().size / zoom


## Moves to the next Zoom level in (dir 1) or out (-1), skipping levels that look the
## same as the current one at this window size, and saves it. _process applies it.
func step_zoom(dir: int) -> void:
	var levels: Array = Settings.option_for("zoom").choices.map(func(c): return c[0])
	var i := levels.find(Settings.value("zoom")) + dir
	while i >= 0 and i < levels.size() and is_equal_approx(_crisp(levels[i]), zoom.x):
		i += dir
	if i < 0 or i >= levels.size():
		return
	Settings.set_value("zoom", levels[i])
	Settings.save()
	Sound.play("cursor")


## Call once the map is loaded, then snap() to where the view should start.
func setup(cols: int, rows: int) -> void:
	_map_size = Vector2i(cols, rows)
	origin = _clamped(origin)


## Scrolls (if needed) so `cell` is at least MARGIN tiles inside the view.
func follow(cell: Vector2i) -> void:
	_focus = cell
	var o := origin
	var v := view
	if cell.x < o.x + MARGIN:
		o.x = cell.x - MARGIN
	elif cell.x > o.x + v.x - 1 - MARGIN:
		o.x = cell.x - v.x + 1 + MARGIN
	if cell.y < o.y + MARGIN:
		o.y = cell.y - MARGIN
	elif cell.y > o.y + v.y - 1 - MARGIN:
		o.y = cell.y - v.y + 1 + MARGIN
	origin = _clamped(o)


## Scenes: keeps `cell` on screen and above `bottom` (in viewport pixels; the dialogue
## box and portraits cover what's below), centered in that room when it has to scroll.
## follow() leaves it there while the focus stays put.
func show_above(cell: Vector2i, bottom: float) -> void:
	_focus = cell
	var o := origin
	var v := view
	var rows := maxi(3, int(bottom / zoom.y / BattleMap.TILE))
	_overscroll = maxi(0, v.y - rows + 1)  # +1: the screen is rarely a whole number of rows
	if cell.x < o.x + MARGIN or cell.x > o.x + v.x - 1 - MARGIN:
		o.x = cell.x - v.x / 2
	if cell.y < o.y + MARGIN or cell.y > o.y + rows - 2:
		o.y = cell.y - rows / 2
	origin = _clamped(o)


## After a scene: back inside the map's edges (it pans there).
func end_scene() -> void:
	_overscroll = 0
	origin = _clamped(origin)


## Jumps to show `cell` without scrolling (map start, resume).
func snap(cell: Vector2i) -> void:
	follow(cell)
	position = target()


## Where `cell`'s top-left corner is on screen, in game pixels, once the camera
## settles (for placing UI away from the cursor).
func screen_point(cell: Vector2i) -> Vector2:
	return (Vector2(cell * BattleMap.TILE) - target()) * zoom


## Where `cell` is on screen, in whole (zoomed) tiles from the top-left.
func screen_cell(cell: Vector2i) -> Vector2i:
	return Vector2i((screen_point(cell) / zoom / BattleMap.TILE).floor())


func is_settled() -> bool:
	return position.is_equal_approx(target())


## Waits until the scroll in progress is done.
func settle() -> void:
	while not is_settled():
		await get_tree().process_frame


## Shakes the view for impact (crits, kills). Stronger shakes override weaker ones.
func shake(strength := 4.0) -> void:
	_shake = maxf(_shake, strength)


func _process(delta: float) -> void:
	# Checked every frame: the Options screen and window resizes change it too.
	var z := _crisp(Settings.value("zoom"))
	if not is_equal_approx(z, zoom.x):
		_set_zoom(z)
	var to := target()
	var speed := clampf(position.distance_to(to) * EASE, MIN_SPEED, SPEED)
	position = position.move_toward(to, speed * delta)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 24.0)
		offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * _shake
		offset = offset.round()
	elif offset != Vector2.ZERO:
		offset = Vector2.ZERO


## The screen's top-left corner on the map, in pixels, that the camera is heading for:
## `origin`, kept from showing past the map's far edges (the screen isn't always a
## whole number of tiles), or centering the map on an axis where it's smaller.
func target() -> Vector2:
	var screen := screen_size()
	var map_px := Vector2(_map_size * BattleMap.TILE)
	var t := Vector2(origin * BattleMap.TILE)
	for axis in 2:
		if map_px[axis] <= screen[axis]:
			t[axis] = -floorf((screen[axis] - map_px[axis]) / 2.0)
		else:
			var past := _overscroll * BattleMap.TILE if axis == 1 else 0
			t[axis] = minf(t[axis], map_px[axis] - screen[axis] + past)
	return t


## Zooms to `z`, keeping the focus cell where it was on the screen (as far as the
## margin and the map's edges allow), and jumps there.
func _set_zoom(z: float) -> void:
	var at := screen_point(_focus)
	zoom = Vector2.ONE * z
	var corner := Vector2(_focus * BattleMap.TILE) - at / z
	origin = _clamped(Vector2i((corner / BattleMap.TILE).round()))
	snap(_focus)


## Screen pixels per game pixel: canvas_items stretch scales 2D by a whole number
## (2 at the 1280x720 window).
func _stretch() -> float:
	return maxf(1.0, roundf(get_window().size.x / get_viewport_rect().size.x))


## The zoom nearest `level` that draws each map pixel as a whole number of screen
## pixels (never below one).
func _crisp(level: float) -> float:
	var s := _stretch()
	return maxf(1.0, roundf(level * s)) / s


func _clamped(o: Vector2i) -> Vector2i:
	var v := view
	return Vector2i(clampi(o.x, 0, maxi(0, _map_size.x - v.x)), clampi(o.y, 0, maxi(0, _map_size.y - v.y + _overscroll)))
