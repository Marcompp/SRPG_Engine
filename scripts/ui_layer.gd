class_name UiLayer
extends CanvasLayer
## A layer for HD UI (docs/ui_theme.md): scaled by 0.5 over the 480x320 game, so its
## children are laid out in 960x640 units. canvas_items stretch draws 2D at window
## resolution, so at the 2x window one unit is one screen pixel. Add screens to `root`.

const SIZE := Vector2(960, 640)
## HD units per game pixel.
const UNITS := 2.0

var root: Control


func _init(layer_index := 1) -> void:
	layer = layer_index
	scale = Vector2.ONE / UNITS
	root = Control.new()
	root.name = "Root"
	# Sized explicitly: a full-rect preset would size it to the 480x320 viewport.
	root.size = SIZE
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.hd()
	# The project filters textures with nearest for the pixel art; text scaled by a
	# window that isn't exactly 2x (smaller, fullscreen) needs smooth filtering.
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)


## A point in game pixels (480x320) in this layer's units.
static func from_game(point: Vector2) -> Vector2:
	return point * UNITS
