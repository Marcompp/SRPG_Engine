class_name SituationScreen
extends Control
## Map menu > Situation (docs/situation_screen.md): the map as it stands beside the
## victory and defeat conditions and every side's units, in the Gilded Night look.
## Laid out in SIZE units (the 16:9 screen), centered on the frame of a UiLayer.
##
## The "Ledger Column" layout: a header plate across the top (chapter, title, page
## tabs, turn), a fixed column at the left (victory and its progress, defeat, units)
## and the map filling the rest, its cells as large as fit whatever its shape. No
## legend: the unit counts are the map's color key, the goal's marker leads its text,
## and plates on the map window's border hold the gold and the village key.

const SIZE := Vector2(1280, 720)
const HEADER := Rect2(40, 26, 1200, 80)
const COLUMN := Rect2(40, 124, 410, 556)
const MAP := Rect2(470, 124, 770, 556)
## Room between the map window's border and the map: more above and below, where the
## plates sit on the border.
const MAP_PAD := Vector2(26, 38)
## Inside the left column.
const COLUMN_PAD := Vector2(26, 24)
const DEFEAT_COLOR := Color8(216, 208, 188)
const UNIT_ROW := 32.0
## More sides than this: the unit counts go in two columns.
const UNIT_ROWS_MAX := 3
const UNIT_COLUMN_GAP := 28.0
## Page ids, translated where shown.
const PAGES: Array[String] = ["Situation"]  # i18n

## What the screen shows (see show_info): {"chapter", "title", "turn", "turn_limit"
## (0: none), "victory", "goal_marker" (a Minimap marker key, or ""), "progress",
## "defeat": [lines], "sides": [[marker key, name, count]], "gold", "board"
## (Minimap.board_of, with "cursor")}.
var info: Dictionary
var page := 0

var _content: Control
var _map: Minimap


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	position = (UiLayer.FRAME - SIZE) / 2.0
	add_child(UiLayer.backdrop(Color(6 / 255.0, 7 / 255.0, 20 / 255.0, 0.92)))
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)


# --- Public API -----------------------------------------------------------------

func show_info(data: Dictionary) -> void:
	info = data
	_render()
	if not visible:
		visible = true
		UiTheme.appear(self, false)


func close() -> void:
	visible = false
	page = 0


func change_page(step: int) -> void:
	page = posmod(page + step, PAGES.size())
	_render()


## The goal's marker on the map, to lead its text: the boss's ring, the objective's
## tiles, or an enemy for a rout.
static func goal_marker(obj: Dictionary) -> String:
	match obj.type:
		"boss":
			return "boss"
		"seize", "defend", "escape":
			return "marked"
		"rout":
			return "enemy"
	return ""


## The header's chapter and title from a level's name: "Chapter 5: The Haunted Manor"
## splits at the colon; a name without one is all title.
static func split_name(level_name: String) -> Array[String]:
	var at := level_name.find(": ")
	if at < 0:
		return ["", level_name]
	return [level_name.substr(0, at), level_name.substr(at + 2)]


# --- Rendering ------------------------------------------------------------------

func _render() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_render_header()
	match PAGES[page]:
		"Situation":
			_render_column()
			_render_map()
	PrepUi.label(_content, tr("Z/X: close"), Vector2(HEADER.position.x, MAP.end.y + 8), &"SubLabel", 17)


func _render_header() -> void:
	PrepUi.panel(_content, HEADER)
	var mid := HEADER.position.y + HEADER.size.y / 2.0
	var x := HEADER.position.x + 30
	if info.get("chapter", "") != "":
		var chapter := PrepUi.label(_content, info.chapter, Vector2(x, mid - 10), &"CaptionLabel", 18)
		x += chapter.get_combined_minimum_size().x + 16
	var title := PrepUi.label(_content, info.get("title", ""), Vector2(x, mid - 22), &"NameLabel", 30)
	# The tabs, centered (one page: just its name).
	var tabs: Array[Label] = []
	var width := 0.0
	for i in PAGES.size():
		var tab := PrepUi.label(_content, tr(PAGES[i]), Vector2.ZERO, &"CaptionLabel", 18)
		tab.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if i == page else UiTheme.DIM)
		if i == page and PAGES.size() > 1:
			tab.add_theme_stylebox_override("normal", UiTheme.tab_underline())
		tabs.append(tab)
		width += tab.get_combined_minimum_size().x
	const TAB_GAP := 36.0
	var tx := HEADER.get_center().x - (width + TAB_GAP * (tabs.size() - 1)) / 2.0
	# A long title gets smaller to end before them.
	var room := tx - 28 - x
	var title_size := 30
	while title_size > 18 and _text_width(title) > room:
		title_size -= 2
		title.add_theme_font_size_override("font_size", title_size)
	title.position.y = mid - title.get_combined_minimum_size().y / 2.0
	for tab in tabs:
		tab.position = Vector2(tx, mid - 12)
		tx += tab.get_combined_minimum_size().x + TAB_GAP
	# The turn at the right: "TURN 9", or "TURN 9 / 24" with a limit.
	var right := HEADER.end.x - 30
	var turn_limit: int = info.get("turn_limit", 0)
	if turn_limit > 0:
		var of := PrepUi.label_right(_content, " / %d" % turn_limit, right, mid - 13, &"TitleLabel", 22)
		of.add_theme_color_override("font_color", UiTheme.DIM)
		right -= _text_width(of)
	var number := PrepUi.label_right(_content, str(info.get("turn", 1)), right, mid - 24, &"NameLabel", 38)
	right -= _text_width(number) + 12
	PrepUi.label_right(_content, tr("Turn"), right, mid - 10, &"CaptionLabel", 18)


## Victory and its progress at the top, then defeat; the units at the bottom.
func _render_column() -> void:
	PrepUi.panel(_content, COLUMN)
	var x := COLUMN.position.x + COLUMN_PAD.x
	var width := COLUMN.size.x - COLUMN_PAD.x * 2
	var y := COLUMN.position.y + COLUMN_PAD.y
	PrepUi.label(_content, tr("Victory"), Vector2(x, y), &"CaptionLabel")
	y += 30
	var marker: String = info.get("goal_marker", "")
	var indent := 0.0
	if marker != "":
		_marker(marker, Rect2(x, y + 8, 18, 18))
		indent = 28.0
	var victory := PrepUi.wrapped(_content, info.get("victory", ""), Vector2(x + indent, y), width - indent, &"", 26)
	y += PrepUi.text_height(victory) + 4
	if info.get("progress", "") != "":
		var progress := PrepUi.label(_content, info.progress, Vector2(x + indent, y), &"TitleLabel", 20)
		progress.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		y += 30
	y += 14
	PrepUi.rule(_content, Vector2(x, y), width)
	y += 16
	var defeat_caption := PrepUi.label(_content, tr("Defeat"), Vector2(x, y), &"CaptionLabel", 14)
	defeat_caption.add_theme_color_override("font_color", UiTheme.DIM)
	y += 26
	for line: String in info.get("defeat", []):
		var l := PrepUi.wrapped(_content, line + ".", Vector2(x, y), width, &"", 19)
		l.add_theme_color_override("font_color", DEFEAT_COLOR)
		y += PrepUi.text_height(l) + 4
	# The units, from the bottom up: in two columns when there are many sides.
	var sides: Array = info.get("sides", [])
	var columns := 2 if sides.size() > UNIT_ROWS_MAX else 1
	var rows := ceili(sides.size() / float(columns))
	var column_width := (width - UNIT_COLUMN_GAP * (columns - 1)) / columns
	var top := COLUMN.end.y - COLUMN_PAD.y - rows * UNIT_ROW
	PrepUi.rule(_content, Vector2(x, top - 14), width)
	for i in sides.size():
		var at := Vector2(x + (i / rows) * (column_width + UNIT_COLUMN_GAP), top + (i % rows) * UNIT_ROW)
		var side: Array = sides[i]
		_marker(side[0], Rect2(at + Vector2(-3, 2), Vector2(24, 24)))
		PrepUi.label(_content, side[1], at + Vector2(28, -2), &"", 20)
		PrepUi.label_right(_content, str(side[2]), at.x + column_width, at.y - 5, &"TitleLabel", 24)


## The map as it stands in its window, the gold on a plate over the top border and the
## village key on one over the bottom.
func _render_map() -> void:
	PrepUi.panel(_content, MAP)
	_map = Minimap.new()
	_map.position = MAP.position + MAP_PAD
	_map.size = MAP.size - MAP_PAD * 2
	_map.level = Levels.get_level(Levels.selected)
	_map.board = info.get("board", {})
	_content.add_child(_map)
	var gold := HBoxContainer.new()
	gold.add_theme_constant_override("separation", 14)
	var caption := Label.new()
	caption.text = tr("Gold")
	caption.theme_type_variation = &"CaptionLabel"
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold.add_child(caption)
	var amount := Label.new()
	amount.text = PrepUi.thousands(info.get("gold", 0))
	amount.theme_type_variation = &"TitleLabel"
	gold.add_child(amount)
	var plate := _plate(gold)
	plate.position = Vector2(MAP.end.x - 26 - plate.size.x, MAP.position.y - plate.size.y / 2.0)
	if _map.legend().any(func(row: Array) -> bool: return row[0] == "village"):
		var key := HBoxContainer.new()
		key.add_theme_constant_override("separation", 10)
		var mark := Minimap._Marker.new()
		mark.key = "village"
		mark.custom_minimum_size = Vector2(18, 18)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_child(mark)
		var word := Label.new()
		word.text = tr(Minimap.LEGEND.village)
		word.add_theme_font_size_override("font_size", 18)
		key.add_child(word)
		var villages := _plate(key)
		villages.position = Vector2(MAP.position.x + 26, MAP.end.y - villages.size.y / 2.0)


## A name-plate panel around `content`, sized to it.
func _plate(content: Control) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.theme_type_variation = &"PlatePanel"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(content)
	_content.add_child(plate)
	plate.size = plate.get_combined_minimum_size()
	return plate


func _marker(key: String, rect: Rect2) -> void:
	var m := Minimap._Marker.new()
	m.key = key
	m.position = rect.position
	m.size = rect.size
	_content.add_child(m)


func _text_width(l: Label) -> float:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		l.get_theme_font_size("font_size")).x
