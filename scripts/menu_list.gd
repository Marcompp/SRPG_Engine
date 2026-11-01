class_name MenuList
extends Panel
## A panel of choices in the Gilded Night look (docs/ui_theme.md): the selected row
## carries the band and diamond, each row can show a detail on its right, and rows
## that can't be picked are dimmed. Shows up to `max_rows` at once, scrolling to keep
## the selection in view; the panel grows downwards to fit fewer. Used by MenuScreen.

const ROW_H := 44.0
## Space above the first row and below the last.
const PAD := 26.0

var index := 0
var max_rows: int
## The entries shown: [{"label", "detail" (optional), "enabled" (optional, default true)}].
var entries: Array = []
var _rows: Array[Label] = []
var _details: Array[Label] = []
var _cursor: Panel


func _init(width: float, rows: int) -> void:
	max_rows = rows
	size = Vector2(width, PAD * 2 + rows * ROW_H)
	_cursor = Panel.new()
	_cursor.theme_type_variation = &"SelectedRow"
	_cursor.size = Vector2(width - 24, ROW_H)
	_cursor.position.x = 12
	add_child(_cursor)
	var diamond := DiamondCursor.new()
	diamond.position = Vector2(26, ROW_H / 2.0)
	_cursor.add_child(diamond)
	for i in rows:
		var row := Label.new()
		row.position = Vector2(52, PAD + i * ROW_H)
		row.size = Vector2(width - 80, ROW_H)
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.clip_text = true
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(row)
		_rows.append(row)
		var detail := Label.new()
		detail.theme_type_variation = &"SubLabel"
		detail.position = row.position
		detail.size = row.size
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(detail)
		_details.append(detail)


## Shows `new_entries`, keeping the selection on the same row where it can.
func set_entries(new_entries: Array) -> void:
	entries = new_entries
	index = clampi(index, 0, maxi(0, entries.size() - 1))
	size.y = PAD * 2 + mini(max_rows, entries.size()) * ROW_H
	refresh()


func move(step: int) -> void:
	if not entries.is_empty():
		index = wrapi(index + step, 0, entries.size())
		refresh()


func selected() -> Dictionary:
	return entries[index] if index < entries.size() else {}


func refresh() -> void:
	var first := clampi(index - max_rows / 2, 0, maxi(0, entries.size() - max_rows))
	_cursor.visible = not entries.is_empty()
	for r in max_rows:
		var i := first + r
		var shown := i < entries.size()
		_rows[r].visible = shown
		_details[r].visible = shown
		if not shown:
			continue
		var entry: Dictionary = entries[i]
		_rows[r].text = entry.label
		_details[r].text = entry.get("detail", "")
		var color := UiTheme.GOLD_BRIGHT if i == index else UiTheme.TEXT
		_rows[r].add_theme_color_override("font_color", color if entry.get("enabled", true) else UiTheme.DIM)
		# The label trims short of the detail.
		_rows[r].size.x = size.x - 80 - (_details[r].get_minimum_size().x + 16 if _details[r].text != "" else 0)
		if i == index:
			_cursor.position.y = _rows[r].position.y
