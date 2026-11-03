class_name GildedBar
extends Control
## A Gilded Night meter (HP, MP, stats): a dark track with a thin gold outline and a
## gradient fill that can glow. Sized by its layout; 8 units tall by default. A `change`
## (a stat's bonus or penalty) shows as a green segment past the fill, or a red one cut
## from its end. With `max_ratio` over 1 (a stat past its cap), the fill and the bonus
## run on past the track's end, which keeps marking the cap; whatever goes past
## max_ratio fades out there.

## How full the bar is: 0 to 1, or up to max_ratio.
@export var ratio := 1.0:
	set(v):
		ratio = clampf(v, 0.0, max_ratio)
		queue_redraw()
## How far past the track the fill and a bonus may draw, in track lengths (1: not past
## its end).
@export var max_ratio := 1.0:
	set(v):
		max_ratio = maxf(1.0, v)
		ratio = ratio
		queue_redraw()
@export var fill_from := UiTheme.HP_FROM:
	set(v):
		fill_from = v
		queue_redraw()
@export var fill_to := UiTheme.HP_TO:
	set(v):
		fill_to = v
		queue_redraw()
@export var glow := true
## A bonus (positive) or penalty (negative) on top of `ratio`, in the same units.
@export var change := 0.0:
	set(v):
		change = v
		queue_redraw()
## Fills from the right instead (the defender's side of the forecast).
@export var mirrored := false:
	set(v):
		mirrored = v
		queue_redraw()
@export var raised_color := Color8(96, 205, 150)
@export var lowered_color := Color8(235, 120, 105)
## Whatever would reach past max_ratio: drawn up to it, fading out over this many
## units at the end.
const FADE := 24.0


func _init() -> void:
	custom_minimum_size = Vector2(40, 8)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if mirrored:
		draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0, 0, 0, 0.55))
	var fades := maxf(ratio, ratio + change) > max_ratio
	if ratio > 0.0:
		var fill := Rect2(Vector2.ZERO, Vector2(size.x * ratio, size.y))
		if glow:
			for i in 3:
				draw_rect(fill.grow(1 + i * 2), Color(fill_to, 0.07))
		var tip := fill_from.lerp(fill_to, minf(ratio, 1.0))
		_span(0.0, fill.end.x, fill_from, tip, fades and change <= 0.0)
	# The bonus runs on from the fill; the penalty is the part of the fill it takes away.
	var from := clampf(minf(ratio, ratio + change), 0.0, max_ratio)
	var to := clampf(maxf(ratio, ratio + change), 0.0, max_ratio)
	if to > from:
		var c := raised_color if change > 0 else lowered_color
		_span(size.x * from, size.x * to, c, c, fades and change > 0.0)
	# The outline: always the track, so it marks the cap.
	draw_rect(r.grow(0.5), Color(UiTheme.GOLD, 0.65), false, 1.0)


## A horizontal gradient from `x0` to `x1`; with `fade`, its last FADE units fade out.
func _span(x0: float, x1: float, c0: Color, c1: Color, fade: bool) -> void:
	var h := size.y
	var cut := maxf(x0, x1 - FADE) if fade else x1
	var mid := c0.lerp(c1, (cut - x0) / maxf(x1 - x0, 0.001))
	draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(cut, 0), Vector2(cut, h), Vector2(x0, h)]),
		PackedColorArray([c0, mid, mid, c0]))
	if fade and cut < x1:
		draw_polygon(PackedVector2Array([Vector2(cut, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(cut, h)]),
			PackedColorArray([mid, Color(c1, 0.0), Color(c1, 0.0), mid]))
