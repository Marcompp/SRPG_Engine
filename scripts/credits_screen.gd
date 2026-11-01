class_name CreditsScreen
extends Control
## The title screen's Credits (data/credits.cfg): each heading with its lines, in a
## panel that scrolls with Up/Down when they don't fit; Z or X closes. Laid out in the
## frame of a UiLayer (960x640 units), over an opaque veil.

const PANEL_RECT := Rect2(150, 48, 660, 544)
## The text's area inside the panel.
const TEXT_TOP := 100.0
const TEXT_BOTTOM := 30.0
const SCROLL_STEP := 40.0

var _view: Control
var _text: VBoxContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = UiLayer.FRAME
	add_child(UiLayer.backdrop(Color(6 / 255.0, 7 / 255.0, 20 / 255.0)))
	var panel := Panel.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	add_child(panel)
	var title := Label.new()
	title.text = tr("Credits")
	title.theme_type_variation = &"NameLabel"
	title.size = Vector2(PANEL_RECT.size.x, 0)
	title.position = Vector2(0, 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)
	_view = Control.new()
	_view.clip_contents = true
	_view.position = Vector2(40, TEXT_TOP)
	_view.size = Vector2(PANEL_RECT.size.x - 80, PANEL_RECT.size.y - TEXT_TOP - TEXT_BOTTOM)
	panel.add_child(_view)
	var hint := Label.new()
	hint.text = tr("Up/Down: scroll   Z: close")
	hint.theme_type_variation = &"SubLabel"
	hint.size = Vector2(UiLayer.FRAME.x, 0)
	hint.position = Vector2(0, UiLayer.FRAME.y - 46)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	_text = VBoxContainer.new()
	_text.size.x = _view.size.x
	_text.add_theme_constant_override("separation", 4)
	_view.add_child(_text)
	var credits := GameData.entries("credits")
	for heading: String in credits:
		if _text.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size.y = 18
			_text.add_child(gap)
		var label := Label.new()
		label.text = tr(heading)
		label.theme_type_variation = &"CaptionLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text.add_child(label)
		for line: String in credits[heading].get("lines", []):
			var row := Label.new()
			row.text = line
			row.theme_type_variation = &"SubLabel"
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_text.add_child(row)


func open() -> void:
	_text.position.y = 0
	visible = true
	UiTheme.appear(self, false)


func close() -> void:
	visible = false
	Sound.play("cancel")


func scroll(step: int) -> void:
	var lowest := minf(0.0, _view.size.y - _text.get_combined_minimum_size().y)
	_text.position.y = clampf(_text.position.y - step * SCROLL_STEP, lowest, 0.0)
