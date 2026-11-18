class_name UnitGrid
extends Control
## The prep screen's army grid (Pick Units, and every menu that picks a unit): a card
## per unit in COLUMNS columns, with its map token, name, class and level, and what the
## menu says about it. Bright cards are the ones the menu is about (deploying, can
## promote); dim ones aren't. Rows scroll to keep the selected card in view.
##
## Each entry: {"unit": Unit, "bright": bool, "tag": String, "tag_color": Color,
## "line": String (under the name; default class and level), "pips": int (items
## carried, shown as Unit.MAX_ITEMS small diamonds; -1 hides them)}.

const COLUMNS := 2
const CARD_H := 84.0
const GAP := Vector2(14, 8)

var entries: Array = []
var selected := 0
## The first row shown.
var _top_row := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func rows_shown() -> int:
	return maxi(1, int((size.y + GAP.y) / (CARD_H + GAP.y)))


## Card `i` of `count` moved by `step` (Up/Down: a row, Left/Right: a card), wrapped.
static func moved(i: int, count: int, step: Vector2i) -> int:
	if count <= 0:
		return 0
	if step.x != 0:
		return wrapi(i + step.x, 0, count)
	var rows := ceili(count / float(COLUMNS))
	var row := wrapi(floori(i / float(COLUMNS)) + step.y, 0, rows)
	return mini(row * COLUMNS + i % COLUMNS, count - 1)


func refresh() -> void:
	for c in get_children():
		c.free()
	var shown := rows_shown()
	var row := floori(selected / float(COLUMNS))
	_top_row = clampi(_top_row, row - shown + 1, row)
	_top_row = clampi(_top_row, 0, maxi(0, ceili(entries.size() / float(COLUMNS)) - shown))
	var card_w := (size.x - GAP.x * (COLUMNS - 1)) / COLUMNS
	for i in entries.size():
		var r := floori(i / float(COLUMNS)) - _top_row
		if r < 0 or r >= shown:
			continue
		var pos := Vector2((i % COLUMNS) * (card_w + GAP.x), r * (CARD_H + GAP.y))
		_card(entries[i], Rect2(pos, Vector2(card_w, CARD_H)), i == selected)
	if _top_row > 0:
		_arrow(Vector2(size.x / 2.0, -14), true)
	if (_top_row + shown) * COLUMNS < entries.size():
		_arrow(Vector2(size.x / 2.0, size.y + 4), false)


func _card(e: Dictionary, rect: Rect2, is_selected: bool) -> void:
	var u: Unit = e.unit
	var bright: bool = e.get("bright", true)
	if is_selected:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiTheme.GOLD, 0.22)
		sb.border_color = UiTheme.GOLD
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.shadow_color = Color(UiTheme.GOLD_PALE, 0.25)
		sb.shadow_size = 8
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", sb)
		p.position = rect.position
		p.size = rect.size
		p.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(p)
	else:
		PrepUi.box(self, rect, Color(1, 1, 1, 0.03 if bright else 0.0))
	var card := Control.new()
	card.position = rect.position
	card.size = rect.size
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.modulate = Color.WHITE if bright or is_selected else Color(1, 1, 1, 0.5)
	add_child(card)
	PrepUi.token(card, u, Rect2(14, 10, 64, 64), not bright)
	var name_label := PrepUi.label(card, u.display_name(), Vector2(92, 12), &"NameLabel", 21)
	if not bright:
		name_label.add_theme_color_override("font_color", UiTheme.TEXT)
	var line: String = e.get("line", "%s · %s" % [tr(u.unit_class), tr("Lv %d") % u.level])
	PrepUi.label(card, line, Vector2(92, 44), &"SubLabel", 17)
	var right := rect.size.x - 14
	if e.get("pips", -1) >= 0:
		for k in Unit.MAX_ITEMS:
			var pip := _pip(k < e.pips)
			pip.position = Vector2(right - (Unit.MAX_ITEMS - k) * 13 + 2, rect.size.y - 22)
			card.add_child(pip)
	if e.get("tag", "") != "":
		PrepUi.tag(card, e.tag, right, 26, e.get("tag_color", UiTheme.GOLD_BRIGHT))


## A small diamond: filled for a carried item, outlined for a free slot.
func _pip(filled: bool) -> Control:
	var d := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.GOLD if filled else Color.TRANSPARENT
	sb.border_color = UiTheme.GOLD
	sb.set_border_width_all(1)
	d.add_theme_stylebox_override("panel", sb)
	d.size = Vector2(8, 8)
	d.rotation = PI / 4
	d.mouse_filter = MOUSE_FILTER_IGNORE
	return d


## A small gold triangle: more cards above (up) or below.
func _arrow(at: Vector2, up: bool) -> void:
	var tri := Polygon2D.new()
	var s := 8.0
	tri.polygon = PackedVector2Array([Vector2(-s, 0), Vector2(s, 0), Vector2(0, -s if up else s)])
	tri.position = at + Vector2(0, s if up else 0.0)
	tri.color = UiTheme.GOLD
	add_child(tri)
