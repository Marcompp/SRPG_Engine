class_name MenuScreen
extends Control
## Base of the out-of-battle menus (TitleScreen, CampaignSelect, LevelSelect): a
## heading, a MenuList of `choices` with the selected one's description under it, a
## key hint, and a confirmation box (ask). Up/Down picks, Z chooses (_choose), X goes
## back (_back). Drawn on an HD layer in the Gilded Night look (docs/ui_theme.md), in
## the frame of a UiLayer (960x640 units). Subclasses set the layout in _init, fill
## `choices` in _build_choices and may add to `screen` in _build.

const TITLE_SCENE := "res://scenes/title.tscn"
const CAMPAIGN_SCENE := "res://scenes/campaign_select.tscn"
const LEVEL_SELECT_SCENE := "res://scenes/level_select.tscn"
const BATTLE_SCENE := "res://scenes/main.tscn"
const PREP_SCENE := "res://scenes/prep.tscn"

## [{"label", "description", optional "detail" and "enabled" (see MenuList), and
## whatever the subclass needs to act on it}], in display order.
var choices: Array = []
## The selected entry of `choices`.
var index: int:
	get:
		return list.index
	set(value):
		list.index = value
## Layout, set in _init: the list's width, rows shown at once and top edge.
var list_width := 660.0
var list_rows := 7
var list_top := 112.0
var heading_text := ""

## The UiLayer frame everything is drawn in.
var screen: Control
var list: MenuList
var heading: Label
var description: Label
var hint: Label
var _confirm_box: Control
var _confirm_panel: Panel
var _confirm_list: MenuList
var _confirm_question: Label
var _on_confirm: Callable


func _ready() -> void:
	Text.manual(self)  # the code translates what it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hd := UiLayer.new(1)
	add_child(hd)
	screen = hd.frame
	screen.add_child(UiLayer.backdrop(Color(8 / 255.0, 9 / 255.0, 26 / 255.0)))
	heading = Label.new()
	heading.text = heading_text
	heading.add_theme_font_override("font", UiTheme.display(700, 6))
	heading.add_theme_font_size_override("font_size", 44)
	heading.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	heading.size = Vector2(UiLayer.FRAME.x, 0)
	heading.position = Vector2(0, 40)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(heading)
	list = MenuList.new(list_width, list_rows)
	list.position = Vector2((UiLayer.FRAME.x - list_width) / 2.0, list_top)
	screen.add_child(list)
	description = Label.new()
	description.theme_type_variation = &"SubLabel"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.position.x = list.position.x + 20
	description.size = Vector2(list_width - 40, 0)
	screen.add_child(description)
	hint = Label.new()
	hint.theme_type_variation = &"SubLabel"
	hint.size = Vector2(UiLayer.FRAME.x, 0)
	hint.position = Vector2(0, UiLayer.FRAME.y - 46)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.add_child(hint)
	_build()
	_build_confirm()
	_build_choices()
	refresh()
	Sound.music("title")


## Adds the subclass's own nodes to `screen` (drawn over the list).
func _build() -> void:
	pass


## Fills `choices` and sets `index`.
func _build_choices() -> void:
	pass


## Z on an entry that can be picked.
func _choose(_choice: Dictionary) -> void:
	pass


## X.
func _back() -> void:
	pass


## The key hint under everything.
func _hint_text() -> String:
	return tr("Up/Down: choose   Z: confirm   X: back")


## Input for the subclass's overlays (options, credits); true when it took the event.
func _overlay_input(_event: InputEvent) -> bool:
	return false


func refresh() -> void:
	list.set_entries(choices)
	description.position.y = list.position.y + list.size.y + 20
	description.text = list.selected().get("description", "")
	hint.text = _hint_text()


## Asks `question` (translated), offering `options` (ids, translated where shown) with
## the first selected; picking one calls on_pick with it, X picks the first.
func ask(question: String, options: Array[String], on_pick: Callable) -> void:
	_confirm_question.text = question
	var entries := []
	for option in options:
		entries.append({"label": tr(option), "id": option})
	_confirm_list.index = 0
	_confirm_list.set_entries(entries)
	_confirm_list.position.y = _confirm_question.position.y + _confirm_question.get_minimum_size().y + 4
	_confirm_panel.size.y = _confirm_list.position.y + _confirm_list.size.y + 16
	_confirm_panel.position.y = (UiLayer.FRAME.y - _confirm_panel.size.y) / 2.0
	_on_confirm = on_pick
	_confirm_box.visible = true
	UiTheme.appear(_confirm_panel)


func is_asking() -> bool:
	return _confirm_box.visible


## The confirmation: a veil over the screen and a panel with the question and a
## frameless list of answers.
func _build_confirm() -> void:
	_confirm_box = Control.new()
	_confirm_box.visible = false
	_confirm_box.size = UiLayer.FRAME
	screen.add_child(_confirm_box)
	_confirm_box.add_child(UiLayer.backdrop(Color(6 / 255.0, 7 / 255.0, 20 / 255.0, 0.7)))
	_confirm_panel = Panel.new()
	_confirm_panel.size.x = 480
	_confirm_panel.position.x = (UiLayer.FRAME.x - _confirm_panel.size.x) / 2.0
	_confirm_box.add_child(_confirm_panel)
	_confirm_question = Label.new()
	_confirm_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_question.position = Vector2(30, 30)
	_confirm_question.size = Vector2(_confirm_panel.size.x - 60, 0)
	_confirm_panel.add_child(_confirm_question)
	_confirm_list = MenuList.new(280, 3)
	_confirm_list.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_confirm_list.position = Vector2((_confirm_panel.size.x - 280) / 2.0, 80)
	_confirm_panel.add_child(_confirm_list)


func _answer(option: String) -> void:
	_confirm_box.visible = false
	_on_confirm.call(option)


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_box.visible:
		if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
			_confirm_list.move(-1 if event.is_action_pressed("ui_up", true) else 1)
			Sound.play("cursor")
		elif event.is_action_pressed("confirm"):
			Sound.play("confirm")
			_answer(_confirm_list.selected().id)
		elif event.is_action_pressed("cancel"):
			Sound.play("cancel")
			_answer(_confirm_list.entries[0].id)
		return
	if _overlay_input(event):
		return
	if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		list.move(-1 if event.is_action_pressed("ui_up", true) else 1)
		Sound.play("cursor")
		refresh()
	elif event.is_action_pressed("confirm"):
		if not list.selected().get("enabled", true):
			Sound.play("invalid")
			return
		Sound.play("confirm")
		_choose(list.selected())
	elif event.is_action_pressed("cancel"):
		_back()
