class_name SituationScreen
extends Control
## Map menu > Situation (docs/situation_screen.md): the map as it stands beside the
## victory and defeat conditions and every side's units, in the Gilded Night look.
## Laid out in SIZE units (the 16:9 screen), centered on the frame of a UiLayer.
##
## The "Ledger Column" layout: a header plate across the top (chapter and title, then
## the page tabs and the turn at the right), a fixed column at the left (victory and its progress, defeat, units)
## and the map filling the rest, its cells as large as fit whatever its shape. No
## legend: the unit counts are the map's color key, the goal's marker leads its text,
## and plates on the map window's border hold the gold and the village key.
##
## Forces, the second page: a ledger of the sides (affiliation, Leader, units, stance
## toward the player) and, with three sides or more, who attacks whom, beside a
## narrower map.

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
## Between the header's tabs, and around them.
const TAB_GAP := 32.0
const TURN_GAP := 48.0
## More sides than this: the unit counts go in two columns.
const UNIT_ROWS_MAX := 3
const UNIT_COLUMN_GAP := 28.0
## The Forces page's ledger and its map.
const LEDGER := Rect2(40, 124, 700, 556)
const FORCES_MAP := Rect2(760, 124, 480, 556)
const LEDGER_PAD := Vector2(28, 22)
const LEDGER_ROW := 46.0
## Where the ledger's columns start inside it: side, Leader, units (its right edge),
## stance.
const LEDGER_COLUMNS := [0.0, 236.0, 470.0, 500.0]
## The attack grid's cells and where its columns start.
const GRID_CELL := Vector2(40, 24)
const GRID_LEFT := 150.0
## A side's stance toward the player, translated where shown.
const STANCES: Array[String] = ["You", "Hostile", "Allied", "Not hostile"]  # i18n
const STANCE_COLORS := {"Hostile": PrepUi.WARN, "Allied": PrepUi.GOOD, "Not hostile": UiTheme.DIM}
## Page ids, translated where shown.
const PAGES: Array[String] = ["Situation", "Forces"]  # i18n

## What the screen shows (see show_info): {"chapter", "title", "turn", "turn_limit"
## (0: none), "victory", "goal_marker" (a Minimap marker key, or ""), "progress",
## "defeat": [lines], "sides": [BattleInput.side_rows], "gold", "board"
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
			_render_map(MAP)
		"Forces":
			_render_ledger()
			_render_map(FORCES_MAP)
	PrepUi.label(_content, tr("Left/Right: page   Z/X: close"), Vector2(HEADER.position.x, MAP.end.y + 8),
		&"SubLabel", 17)


func _render_header() -> void:
	PrepUi.panel(_content, HEADER)
	var mid := HEADER.position.y + HEADER.size.y / 2.0
	var x := HEADER.position.x + 30
	if info.get("chapter", "") != "":
		var chapter := PrepUi.label(_content, info.chapter, Vector2(x, mid - 10), &"CaptionLabel", 18)
		x += chapter.get_combined_minimum_size().x + 16
	var title := PrepUi.label(_content, info.get("title", ""), Vector2(x, mid - 22), &"NameLabel", 30)
	# The turn at the right: "TURN 9", or "TURN 9 / 24" with a limit.
	var right := HEADER.end.x - 30
	var turn_limit: int = info.get("turn_limit", 0)
	if turn_limit > 0:
		var of := PrepUi.label_right(_content, " / %d" % turn_limit, right, mid - 13, &"TitleLabel", 22)
		of.add_theme_color_override("font_color", UiTheme.DIM)
		right -= _text_width(of)
	var number := PrepUi.label_right(_content, str(info.get("turn", 1)), right, mid - 24, &"NameLabel", 38)
	right -= _text_width(number) + 12
	var turn := PrepUi.label_right(_content, tr("Turn"), right, mid - 10, &"CaptionLabel", 18)
	right -= _text_width(turn) + TURN_GAP
	# The tabs before it, the current one underlined.
	var tabs: Array[Label] = []
	var width := 0.0
	for i in PAGES.size():
		var tab := PrepUi.label(_content, tr(PAGES[i]), Vector2.ZERO, &"CaptionLabel", 18)
		tab.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if i == page else UiTheme.DIM)
		if i == page:
			tab.add_theme_stylebox_override("normal", UiTheme.tab_underline())
		tabs.append(tab)
		width += tab.get_combined_minimum_size().x
	var tx := right - width - TAB_GAP * (tabs.size() - 1)
	for tab in tabs:
		tab.position = Vector2(tx, mid - 12)
		tx += tab.get_combined_minimum_size().x + TAB_GAP
	# A long title gets smaller to end before them.
	var room := tabs[0].position.x - TURN_GAP - x
	var title_size := 30
	while title_size > 16 and _text_width(title) > room:
		title_size -= 2
		title.add_theme_font_size_override("font_size", title_size)
	title.position.y = mid - title.get_combined_minimum_size().y / 2.0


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
		var side: Dictionary = sides[i]
		_marker(side.key, Rect2(at + Vector2(-3, 2), Vector2(24, 24)))
		PrepUi.label(_content, side.name, at + Vector2(28, -2), &"", 20)
		PrepUi.label_right(_content, str(side.units), at.x + column_width, at.y - 5, &"TitleLabel", 24)


## The sides as ledger rows, then who attacks whom when there are three or more.
func _render_ledger() -> void:
	PrepUi.panel(_content, LEDGER)
	var origin := LEDGER.position + LEDGER_PAD
	var width := LEDGER.size.x - LEDGER_PAD.x * 2
	var heads := ["Side", "Leader", "Units", "Toward you"]  # i18n
	for i in heads.size():
		if i == 2:
			PrepUi.label_right(_content, tr(heads[i]), origin.x + LEDGER_COLUMNS[i], origin.y, &"CaptionLabel", 14)
		else:
			PrepUi.label(_content, tr(heads[i]), origin + Vector2(LEDGER_COLUMNS[i], 0), &"CaptionLabel", 14)
	var y := origin.y + 30
	var sides: Array = info.get("sides", [])
	for side: Dictionary in sides:
		PrepUi.rule(_content, Vector2(origin.x, y), width, 0.18)
		var mid := y + LEDGER_ROW / 2.0
		_marker(side.key, Rect2(origin.x - 3, mid - 12, 24, 24))
		var has_affiliation: bool = side.affiliation != ""
		PrepUi.label(_content, side.name, Vector2(origin.x + 28, mid - (24 if has_affiliation else 14)), &"TitleLabel", 20)
		if has_affiliation:
			var aff := PrepUi.label(_content, side.affiliation, Vector2(origin.x + 28, mid - 1), &"SubLabel", 16)
			aff.add_theme_font_override("font", UiTheme.body(true))
		if side.leader != "":
			PrepUi.label(_content, side.leader, Vector2(origin.x + LEDGER_COLUMNS[1], mid - 15), &"", 21)
		else:
			var none := PrepUi.label(_content, tr("none"), Vector2(origin.x + LEDGER_COLUMNS[1], mid - 13), &"SubLabel", 18)
			none.add_theme_font_override("font", UiTheme.body(true))
		PrepUi.label_right(_content, str(side.units), origin.x + LEDGER_COLUMNS[2], mid - 17, &"TitleLabel", 24)
		var stance := PrepUi.label(_content, tr(side.stance), Vector2(origin.x + LEDGER_COLUMNS[3], mid - 14), &"", 20)
		stance.add_theme_color_override("font_color", STANCE_COLORS.get(side.stance, UiTheme.TEXT))
		y += LEDGER_ROW
	PrepUi.rule(_content, Vector2(origin.x, y), width, 0.18)
	if sides.size() >= 3:
		_render_attack_grid(sides, Vector2(origin.x, y + 26))


## Rows attack columns: a red cross where the row's side is hostile to the column's.
func _render_attack_grid(sides: Array, at: Vector2) -> void:
	PrepUi.label(_content, tr("Who attacks whom"), at, &"CaptionLabel", 14)
	var top := at.y + 28
	for j in sides.size():
		_marker(sides[j].key, Rect2(at.x + GRID_LEFT + j * GRID_CELL.x + (GRID_CELL.x - 20) / 2.0, top, 20, 20))
	for i in sides.size():
		var row_y := top + (i + 1) * GRID_CELL.y
		_marker(sides[i].key, Rect2(at.x - 2, row_y + 2, 20, 20))
		PrepUi.label(_content, sides[i].name, Vector2(at.x + 24, row_y - 1), &"", 18)
		for j in sides.size():
			var cell := Rect2(at.x + GRID_LEFT + j * GRID_CELL.x, row_y, GRID_CELL.x - 2, GRID_CELL.y - 2)
			if i == j:
				PrepUi.box(_content, cell, Color(UiTheme.GOLD, 0.06))
				continue
			var mark := _Cross.new()
			mark.on = sides[i].attacks.has(sides[j].key)
			mark.position = cell.position
			mark.size = cell.size
			_content.add_child(mark)
	var arrow := PrepUi.label(_content, tr("attacks →"), Vector2(at.x + 24, top), &"CaptionLabel", 12)
	arrow.add_theme_color_override("font_color", UiTheme.DIM)


## A cell of the attack grid: a red cross (attacks), else a faint dot.
class _Cross extends Control:
	var on := false

	func _draw() -> void:
		var c := size / 2.0
		if on:
			var d := minf(size.x, size.y) * 0.26
			draw_line(c - Vector2(d, d), c + Vector2(d, d), PrepUi.WARN, 3.0)
			draw_line(c + Vector2(-d, d), c + Vector2(d, -d), PrepUi.WARN, 3.0)
		else:
			draw_circle(c, 2.0, Color(UiTheme.DIM, 0.5))


## The map as it stands in `rect`, the gold on a plate over the top border and the
## village key on one over the bottom.
func _render_map(rect: Rect2) -> void:
	PrepUi.panel(_content, rect)
	_map = Minimap.new()
	_map.position = rect.position + MAP_PAD
	_map.size = rect.size - MAP_PAD * 2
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
	plate.position = Vector2(rect.end.x - 26 - plate.size.x, rect.position.y - plate.size.y / 2.0)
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
		villages.position = Vector2(rect.position.x + 26, rect.end.y - villages.size.y / 2.0)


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
