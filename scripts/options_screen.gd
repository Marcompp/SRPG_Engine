class_name OptionsScreen
extends Control
## Options menu (see Settings), in the Gilded Night look (docs/ui_theme.md): the
## options sorted into tabs (Settings.TABS), flipped with Q/E (the triggers on a pad);
## Up/Down picks a row, Left/Right changes it, Z or X closes and saves. Used by both the
## battle and the level select. Laid out in the frame of a UiLayer (960x640 units).

const DIM := UiTheme.DIM
const SELECTED := UiTheme.GOLD_BRIGHT
## Rows shown at once; the list scrolls to keep the selection in view.
const ROWS := 7
const PANEL_RECT := Rect2(150, 48, 660, 544)
## The tab row's top, the first row's top, and the row height, inside the panel.
const TABS_TOP := 84.0
const TOP := 150.0
const ROW_H := 50.0

## The dark veil behind the screen: see-through over the battle map, opaque over a busy
## screen (the level select sets 1). Set before the screen enters the tree.
var veil_alpha := 0.9
var tab := 0
## The selected row, within the tab.
var index := 0
var _tabs: Array[Label] = []
var _names: Array[Label] = []
var _values: Array[Label] = []
var _cursor: Panel
var _hint: Label
## Tab actions held down (see _input).
var _held := {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = UiLayer.FRAME
	add_child(UiLayer.backdrop(Color(6 / 255.0, 7 / 255.0, 20 / 255.0, veil_alpha)))
	var panel := Panel.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	add_child(panel)
	var title := Label.new()
	title.text = tr("Options")
	title.theme_type_variation = &"NameLabel"
	title.size = Vector2(PANEL_RECT.size.x, 0)
	title.position = Vector2(0, 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(UiTheme.GOLD, 0.3)
	rule.position = Vector2(40, TOP - 18)
	rule.size = Vector2(PANEL_RECT.size.x - 80, 1)
	panel.add_child(rule)
	for id in Settings.TABS:
		var tab_label := Label.new()
		tab_label.text = tr(id)
		tab_label.theme_type_variation = &"CaptionLabel"
		tab_label.add_theme_font_size_override("font_size", 18)
		tab_label.position.y = TABS_TOP
		panel.add_child(tab_label)
		_tabs.append(tab_label)
	_cursor = Panel.new()
	_cursor.theme_type_variation = &"SelectedRow"
	_cursor.size = Vector2(PANEL_RECT.size.x - 24, ROW_H)
	_cursor.position.x = 12
	panel.add_child(_cursor)
	var diamond := DiamondCursor.new()
	diamond.position = Vector2(26, ROW_H / 2.0)
	_cursor.add_child(diamond)
	for i in ROWS:
		var y := TOP + i * ROW_H
		var name_label := Label.new()
		name_label.position = Vector2(52, y)
		name_label.size = Vector2(320, ROW_H)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(name_label)
		_names.append(name_label)
		var value := Label.new()
		value.position = Vector2(PANEL_RECT.size.x - 40 - 240, y)
		value.size = Vector2(240, ROW_H)
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		panel.add_child(value)
		_values.append(value)
	_hint = Label.new()
	_hint.text = tr("Q/E: tab  Up/Down: choose  Left/Right: change  Z/X: close")
	_hint.theme_type_variation = &"SubLabel"
	_hint.size = Vector2(UiLayer.FRAME.x, 0)
	_hint.position = Vector2(0, PANEL_RECT.end.y + 10)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)


## Q/E flip tabs here, before the battle camera can take them for zooming.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	for action in ["zoom_out", "zoom_in"]:
		if event.is_action_pressed(action):
			# Triggers send a stream of axis events while pulled: one step per pull.
			if not _held.get(action, false):
				change_tab(1 if action == "zoom_in" else -1)
			_held[action] = true
			get_viewport().set_input_as_handled()
		elif event.is_action_released(action):
			_held[action] = false


func open() -> void:
	tab = 0
	index = 0
	visible = true
	UiTheme.appear(self, false)
	_render()


func close() -> void:
	Settings.save()
	visible = false
	Sound.play("cancel")


## The current tab's options, in order.
func rows() -> Array:
	return Settings.OPTIONS.filter(func(o: Dictionary) -> bool: return o.tab == Settings.TABS[tab])


func change_tab(step: int) -> void:
	tab = wrapi(tab + step, 0, Settings.TABS.size())
	index = 0
	Sound.play("cursor")
	_render()


func move(step: int) -> void:
	index = wrapi(index + step, 0, rows().size())
	Sound.play("cursor")
	_render()


func change(step: int) -> void:
	var option: Dictionary = rows()[index]
	var i := wrapi(Settings.choice_index(option) + step, 0, option.choices.size())
	Settings.set_value(option.key, option.choices[i][0])
	Sound.apply_volumes()
	Sound.play("cursor")  # also a sample of the new effects volume
	_render()


## The current value of each visible row, as shown (for tests and debugging).
func rows_text() -> Array[String]:
	var shown: Array[String] = []
	for i in ROWS:
		if _names[i].visible:
			shown.append("%s: %s" % [_names[i].text, _values[i].text])
	return shown


func _render() -> void:
	# The tabs, centered in a row; the current one gold and underlined.
	var widths := 0.0
	for i in _tabs.size():
		var current := i == tab
		_tabs[i].add_theme_color_override("font_color", SELECTED if current else DIM)
		if current:
			_tabs[i].add_theme_stylebox_override("normal", UiTheme.tab_underline())
		else:
			_tabs[i].remove_theme_stylebox_override("normal")
		_tabs[i].reset_size()
		widths += _tabs[i].get_combined_minimum_size().x
	const TAB_GAP := 40.0
	var x := (PANEL_RECT.size.x - widths - TAB_GAP * (_tabs.size() - 1)) / 2.0
	for label in _tabs:
		label.position.x = x
		x += label.get_combined_minimum_size().x + TAB_GAP

	var options := rows()
	var first := clampi(index - ROWS / 2, 0, maxi(0, options.size() - ROWS))
	for r in ROWS:
		var i := first + r
		var shown := i < options.size()
		_names[r].visible = shown
		_values[r].visible = shown
		if not shown:
			continue
		var option: Dictionary = options[i]
		var text: String = option.choices[Settings.choice_index(option)][1]
		var selected := i == index
		_names[r].text = tr(option.label)
		_names[r].add_theme_color_override("font_color", SELECTED if selected else UiTheme.TEXT)
		# The selected row shows arrows: Left/Right changes it.
		_values[r].text = ("‹  %s  ›" if selected else "%s") % tr(text)
		_values[r].add_theme_color_override("font_color", SELECTED if selected else DIM)
		if selected:
			_cursor.position.y = TOP + r * ROW_H
