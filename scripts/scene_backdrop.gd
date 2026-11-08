class_name SceneBackdrop
extends Control
## What event scenes put over the map (docs/events.md, Presentation): a background
## (an image under art/backgrounds/, @background) and a fade to black (@fade), both
## under the dialogue box. Full-screen on BattleUI's HD layer.

const DIR := "res://art/backgrounds/"

## The background shown ("" for none).
var background := ""
var _color: ColorRect
var _image: TextureRect
## Names a background that has no image yet (a placeholder until the art exists).
var _label: Label
var _fade: ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_color = ColorRect.new()
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_label = Label.new()
	_label.theme_type_variation = &"SubLabel"
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	for c: Control in [_color, _image, _label, _fade]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c != _label:
			c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	show_background("")


## Shows the background `bg_name` over the map ("" hides it). One with no image under
## DIR is a plain color with its name in a corner; "black" is plain black (what intro
## and outro scenes start on).
func show_background(bg_name: String) -> void:
	background = bg_name
	var path := DIR + bg_name + ".png"
	var has_image := bg_name != "" and ResourceLoader.exists(path)
	_image.texture = load(path) if has_image else null
	_image.visible = has_image
	_color.visible = bg_name != ""
	_color.color = Color.BLACK if bg_name == "black" else Color.from_hsv(float(bg_name.hash() % 360) / 360.0, 0.35, 0.18)
	_label.visible = bg_name != "" and bg_name != "black" and not has_image
	_label.text = bg_name


## Fades the screen to black (`out`) or back, over `seconds` (0: at once).
func fade(out: bool, seconds := 0.5) -> void:
	var to := 1.0 if out else 0.0
	if seconds <= 0.0:
		_fade.color.a = to
		return
	await create_tween().tween_property(_fade, "color:a", to, seconds).finished


## How black the screen is (0 to 1).
func fade_amount() -> float:
	return _fade.color.a
