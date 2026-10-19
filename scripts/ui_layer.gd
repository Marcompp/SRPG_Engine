class_name UiLayer
extends CanvasLayer
## A layer for HD UI (docs/ui_theme.md): scaled by 0.5 over the game, so its children
## are laid out in HD units, two per game pixel (1280x720 over the 640x360 game; more
## when the window's shape makes the viewport expand). canvas_items stretch draws 2D at
## window resolution, so at the 2x window one unit is one screen pixel.
##
## `root` covers the screen whatever its size: HUD windows anchor to it. Full-screen
## menus are laid out in FRAME units and go in `frame`, centered on the screen, with a
## backdrop() to cover the rest.

## The box full-screen menus are laid out in.
const FRAME := Vector2(960, 640)
## HD units per game pixel.
const UNITS := 2.0
## How far a backdrop reaches past its frame on each side: enough for any window shape.
const BLEED := 1600.0

var root: Control
var frame: Control


func _init(layer_index := 1) -> void:
	layer = layer_index
	scale = Vector2.ONE / UNITS
	root = Control.new()
	root.name = "Root"
	# Sized explicitly (and on every resize): a full-rect preset would size it to the
	# game's viewport, in game pixels.
	root.size = Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height")) * UNITS
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.hd()
	# The project filters textures with nearest for the pixel art; text scaled by a
	# window that isn't exactly 2x (smaller, fullscreen) needs smooth filtering.
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	frame = Control.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -FRAME.x / 2.0
	frame.offset_top = -FRAME.y / 2.0
	frame.offset_right = FRAME.x / 2.0
	frame.offset_bottom = FRAME.y / 2.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	root.size = get_viewport().get_visible_rect().size * UNITS


## A point in game pixels in this layer's units.
static func from_game(point: Vector2) -> Vector2:
	return point * UNITS


## A full-screen backdrop for a screen laid out in the frame: add it to the screen first.
static func backdrop(color: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = color
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = -BLEED
	bg.offset_top = -BLEED
	bg.offset_right = BLEED
	bg.offset_bottom = BLEED
	return bg
