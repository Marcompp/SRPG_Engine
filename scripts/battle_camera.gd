class_name BattleCamera
extends Camera2D
## The battle view: a screen-sized window onto maps that can be bigger than the
## screen. Like GBA Fire Emblem, it scrolls to keep its focus (the cursor, or a
## moving unit) at least MARGIN tiles from the screen edge, and never shows past
## the map's edges. Maps that fit on one screen don't scroll; on an axis where the
## map is smaller than the screen, it sits in the middle.

## Tiles kept between the focus and the screen edge.
const MARGIN := 2
## Scroll speed in pixels per second (scaled by game speed, like everything else).
const SPEED := 1200.0

## Top-left cell of the view the camera is heading for (scrolling works in whole
## cells; the screen may show a part of one more row or column past `view`).
var origin := Vector2i.ZERO
## Whole tiles on screen (20 x 11 at 640 x 360; more on a wider or taller window,
## where the viewport expands).
var view: Vector2i:
	get:
		return Vector2i((screen_size() / BattleMap.TILE).floor())
var _map_size := Vector2i(15, 10)
## Screen shake strength in pixels, decaying to 0 (see shake()). Uses `offset`, so
## it never disturbs the scroll position.
var _shake := 0.0


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT


## The screen in game pixels.
func screen_size() -> Vector2:
	return get_viewport_rect().size


## Call once the map is loaded, then snap() to where the view should start.
func setup(cols: int, rows: int) -> void:
	_map_size = Vector2i(cols, rows)
	origin = _clamped(origin)


## Scrolls (if needed) so `cell` is at least MARGIN tiles inside the view.
func follow(cell: Vector2i) -> void:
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


## Jumps to show `cell` without scrolling (map start, resume).
func snap(cell: Vector2i) -> void:
	follow(cell)
	position = target()


## Where `cell`'s top-left corner is on screen, in game pixels, once the camera
## settles (for placing UI away from the cursor).
func screen_point(cell: Vector2i) -> Vector2:
	return Vector2(cell * BattleMap.TILE) - target()


## Where `cell` is on screen, in whole tiles.
func screen_cell(cell: Vector2i) -> Vector2i:
	return Vector2i((screen_point(cell) / BattleMap.TILE).floor())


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
	position = position.move_toward(target(), SPEED * delta)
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
			t[axis] = minf(t[axis], map_px[axis] - screen[axis])
	return t


func _clamped(o: Vector2i) -> Vector2i:
	var v := view
	return Vector2i(clampi(o.x, 0, maxi(0, _map_size.x - v.x)), clampi(o.y, 0, maxi(0, _map_size.y - v.y)))
