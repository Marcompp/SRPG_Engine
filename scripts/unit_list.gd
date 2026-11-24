class_name UnitListScreen
extends Control
## The units on the map as a ledger, one side at a time, in the Gilded Night look
## (docs/ui_theme.md), laid out at 1280x720 units centered on UiLayer's frame like the
## status screen. Each row has the unit's idle map sprite, name, class, level and HP;
## the page decides the other columns (Stats, Combat, Items, Skills). Player units
## are blue, guests teal, enemies red, other sides their faction's color; player units
## that already acted are dimmed.
## Up/Down: row (scrolls). Left/Right: sort column. Q/E: page. A: side. Z: put the
## cursor on the unit. D: its status screen. X: close. (Input is routed here by Battle.)

const PLAYER_TEXT := Color8(165, 195, 255)
const GUEST_TEXT := Color8(143, 224, 214)
const ENEMY_TEXT := Color8(240, 150, 135)
const ACTED_TEXT := Color8(133, 131, 154)
const EMPTY_TEXT := Color8(92, 90, 114)  # a 0 in a stat the unit doesn't use
const CAPPED := Color8(130, 235, 120)  # a stat at its cap, as on the status screen
const HURT_FROM := Color8(199, 102, 62)
const HURT_TO := Color8(232, 180, 90)
const SIZE := Vector2(1280, 720)
const PANEL_RECT := Rect2(40, 76, 1200, 580)
## Inside the panel: the column headers' and the first row's tops.
const HEADER_Y := 68.0
const TOP := 104.0
const ROW_H := 44.0
const VISIBLE_ROWS := 10
const SPRITE_SIZE := 32.0
## Teams on each side tab; a tab shows only when it has units, All when two or more do.
const SIDES := [  # i18n
	{"title": "Army", "teams": [Unit.Team.PLAYER]},
	{"title": "Allies", "teams": [Unit.Team.ALLY]},
	{"title": "Enemies", "teams": [Unit.Team.ENEMY]},
	{"title": "Others", "teams": [Unit.Team.OTHER, Unit.Team.NEUTRAL]},
	{"title": "All", "teams": []},
]
const PAGES: Array[String] = ["Stats", "Combat", "Items", "Skills"]  # i18n
## Columns on every page. x is inside the panel; w is the width text is cut to
## (0: centered on x + w / 2 is used for numbers, see _cell()).
const FIXED := [
	{"title": "Name", "key": "name", "x": 86.0, "w": 162.0},  # i18n
	{"title": "Class", "key": "class", "x": 252.0, "w": 144.0},  # i18n
	{"title": "Lv", "key": "lv", "x": 398.0, "w": 44.0, "center": true},  # i18n
	{"title": "HP", "key": "hp", "x": 458.0, "w": 150.0},  # i18n
]
## Each page's own columns, after FIXED.
const PAGE_COLUMNS := {
	"Stats": [
		{"title": "STR", "key": "str", "x": 640.0, "w": 66.0, "center": true},  # i18n
		{"title": "INT", "key": "int", "x": 706.0, "w": 66.0, "center": true},  # i18n
		{"title": "DEX", "key": "dex", "x": 772.0, "w": 66.0, "center": true},  # i18n
		{"title": "AGI", "key": "agi", "x": 838.0, "w": 66.0, "center": true},  # i18n
		{"title": "LCK", "key": "lck", "x": 904.0, "w": 66.0, "center": true},  # i18n
		{"title": "DEF", "key": "def", "x": 970.0, "w": 66.0, "center": true},  # i18n
		{"title": "MOV", "key": "mov", "x": 1036.0, "w": 66.0, "center": true},  # i18n
	],
	"Combat": [
		{"title": "Equipped", "key": "weapon", "x": 640.0, "w": 210.0},  # i18n
		{"title": "Rng", "key": "rng", "x": 856.0, "w": 60.0, "center": true},  # i18n
		{"title": "Atk", "key": "atk", "x": 916.0, "w": 62.0, "center": true},  # i18n
		{"title": "Hit", "key": "hit", "x": 978.0, "w": 62.0, "center": true},  # i18n
		{"title": "Avo", "key": "avo", "x": 1040.0, "w": 62.0, "center": true},  # i18n
		{"title": "Crit", "key": "crit", "x": 1102.0, "w": 62.0, "center": true},  # i18n
	],
	"Items": [
		{"title": "Equipped", "key": "weapon", "x": 640.0, "w": 210.0},  # i18n
		{"title": "Uses", "key": "uses", "x": 856.0, "w": 70.0, "center": true},  # i18n
		{"title": "Carried", "key": "items", "x": 940.0, "w": 230.0},  # i18n
	],
	"Skills": [
		{"title": "Skills", "key": "skills", "x": 640.0, "w": 380.0},  # i18n
		{"title": "Status", "key": "status", "x": 1030.0, "w": 140.0},  # i18n
	],
}
## Sorted A-Z; every other key sorts high to low.
const TEXT_KEYS := ["name", "class", "weapon", "items", "skills", "status"]

## Every unit the list was opened with, and the current side's, in sorted order.
var all_units: Array[Unit] = []
var units: Array[Unit] = []
var index := 0
var page := 0
var side := 0
var sort_key := "name"
var _scroll := 0
var _header: Label
var _turn: Label
var _side_tabs: Control
var _page_tabs: Control
var _counts: Label
var _panel: Panel
var _heads: Control
var _rows: Control
var _cursor: Panel
var _diamond: DiamondCursor
var _footer: Label
var _position: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	position = (UiLayer.FRAME - SIZE) / 2.0
	add_child(UiLayer.backdrop(Color(6 / 255.0, 7 / 255.0, 20 / 255.0, 0.9)))
	_header = _make_label(self, tr("Units"), Vector2(40, 22), &"NameLabel")
	_turn = _make_label(self, "", Vector2(160, 30), &"SubLabel")
	_side_tabs = Control.new()
	add_child(_side_tabs)
	_panel = Panel.new()
	_panel.position = PANEL_RECT.position
	_panel.size = PANEL_RECT.size
	add_child(_panel)
	_page_tabs = Control.new()
	_panel.add_child(_page_tabs)
	_counts = _make_label(_panel, "", Vector2(0, 18), &"SubLabel")
	var rule := ColorRect.new()
	rule.color = Color(UiTheme.GOLD, 0.3)
	rule.position = Vector2(28, 58)
	rule.size = Vector2(PANEL_RECT.size.x - 56, 1)
	_panel.add_child(rule)
	_cursor = Panel.new()
	_cursor.theme_type_variation = &"SelectedRow"
	_cursor.size = Vector2(PANEL_RECT.size.x - 24, ROW_H)
	_cursor.position.x = 12
	_panel.add_child(_cursor)
	_diamond = DiamondCursor.new()
	_diamond.position = Vector2(20, ROW_H / 2.0)
	_cursor.add_child(_diamond)
	_heads = Control.new()
	_panel.add_child(_heads)
	_rows = Control.new()
	_panel.add_child(_rows)
	_position = _make_label(_panel, "", Vector2(0, PANEL_RECT.size.y - 40), &"SubLabel")
	_footer = _make_label(self, "", Vector2(PANEL_RECT.position.x + 8, PANEL_RECT.end.y + 14), &"SubLabel")


## `title`: the line beside the screen's name (the map and turn).
func open(list: Array[Unit], title := "") -> void:
	all_units = list.duplicate()
	_turn.text = title
	_turn.position.x = _header.position.x + _header.get_combined_minimum_size().x + 24
	var sides := shown_sides()
	side = sides[0] if not sides.is_empty() else 0
	index = 0
	_scroll = 0
	_fill_side()
	visible = true
	UiTheme.appear(self, false)
	_render()


func close() -> void:
	visible = false


func selected_unit() -> Unit:
	return units[index] if not units.is_empty() else null


func move(step: int) -> void:
	if units.is_empty():
		return
	index = wrapi(index + step, 0, units.size())
	_render()


## Moves the selection to `u` (e.g. the unit the stats screen was flipped to), on its
## side's tab if the current one doesn't list it.
func select_unit(u: Unit) -> void:
	if not all_units.has(u):
		return
	if not units.has(u):
		side = _side_of(u)
		_fill_side()
	index = units.find(u)
	_render()


## Left/Right steps through the page's columns (the fixed ones first) to sort by; the
## selection follows its unit.
func change_sort(step: int) -> void:
	var keys: Array = columns().map(func(c: Dictionary) -> String: return c.key)
	var at := keys.find(sort_key)
	sort_key = keys[wrapi(at + step, 0, keys.size())] if at >= 0 else keys[0 if step > 0 else keys.size() - 1]
	_resort()


## Q/E: the next page of columns. The sort stays, even on a column the page doesn't show.
func change_page(step: int) -> void:
	page = wrapi(page + step, 0, PAGES.size())
	_render()


## A: the next side that has units.
func change_side(step: int) -> void:
	var sides := shown_sides()
	if sides.size() < 2:
		return
	side = sides[wrapi(sides.find(side) + step, 0, sides.size())]
	index = 0
	_scroll = 0
	_fill_side()
	_render()


## Indexes into SIDES of the tabs shown: the ones with units, and All when two or more are.
func shown_sides() -> Array[int]:
	var result: Array[int] = []
	for i in SIDES.size() - 1:
		if all_units.any(func(u: Unit) -> bool: return u.team in SIDES[i].teams):
			result.append(i)
	if result.size() > 1:
		result.append(SIDES.size() - 1)
	return result


func columns() -> Array:
	return FIXED + PAGE_COLUMNS[PAGES[page]]


func _side_of(u: Unit) -> int:
	for i in SIDES.size() - 1:
		if u.team in SIDES[i].teams:
			return i
	return SIDES.size() - 1


func _on_side(u: Unit) -> bool:
	var teams: Array = SIDES[side].teams
	return teams.is_empty() or u.team in teams


func _fill_side() -> void:
	units.assign(all_units.filter(_on_side))
	_sort()


func _resort() -> void:
	var keep := selected_unit()
	_sort()
	index = maxi(0, units.find(keep))
	_render()


func _sort() -> void:
	var order := {}
	for i in all_units.size():
		order[all_units[i]] = i
	var text_sort := sort_key in TEXT_KEYS
	units.sort_custom(func(a: Unit, b: Unit) -> bool:
		var va = _value(a, sort_key)
		var vb = _value(b, sort_key)
		if va != vb:
			return va < vb if text_sort else va > vb
		return order[a] < order[b])  # stable: ties keep the map's order


## What `key`'s column sorts by; _text() is what it shows.
func _value(u: Unit, key: String) -> Variant:
	var armed := not u.weapon.is_empty()
	match key:
		"name": return u.display_name()
		"class": return u.unit_class
		"lv": return u.level
		"hp": return u.hp
		"str", "int", "dex", "agi", "lck", "def": return u.get(Experience.STATS[key])
		"mov": return u.mov
		"weapon": return u.weapon.name if armed else "~"  # unarmed last
		"rng": return u.max_range if armed else -1
		"atk": return Combat.base_attack(u) if armed else -1
		"hit": return Combat.base_hit(u) if armed else -1
		"avo": return Combat.base_avoid(u)
		"crit": return Combat.base_crit(u) if armed else -1
		"uses": return u.weapon.uses if armed and not Weapons.is_natural(u.weapon) else -1
		"items": return _carried(u)
		"skills": return _skills(u)
		"status": return _statuses(u) if not u.statuses.is_empty() else "~"
	return 0


func _text(u: Unit, key: String) -> String:
	var armed := not u.weapon.is_empty()
	match key:
		"hp": return "%d/%d" % [u.hp, u.max_hp]
		"mov": return u.mov_text()
		"weapon": return u.weapon.name if armed else tr("Unarmed")
		"rng":
			if not armed:
				return "--"
			return str(u.min_range) if u.min_range == u.max_range else "%d-%d" % [u.min_range, u.max_range]
		"atk", "hit", "crit", "uses":
			var v: int = _value(u, key)
			return str(v) if v >= 0 else "--"
		"skills", "items":
			var s: String = _value(u, key)
			return s if s != "" else "--"
		"status": return _statuses(u) if not u.statuses.is_empty() else ""
	return str(_value(u, key))


## Everything it carries but the equipped weapon, in inventory order.
func _carried(u: Unit) -> String:
	var names: Array[String] = []
	for item in u.items:
		if not is_same(item, u.weapon):
			names.append(str(item.name))
	return ", ".join(names)


func _skills(u: Unit) -> String:
	var names: Array[String] = []
	for pair in Skills.visible_sources(u):
		if not names.has(pair[0]):
			names.append(tr(pair[0]))
	return " · ".join(names)


func _statuses(u: Unit) -> String:
	var names: Array[String] = []
	for s: String in u.statuses:
		names.append(tr(s))
	return ", ".join(names)


func _name_color(u: Unit) -> Color:
	if u.team == Unit.Team.PLAYER and u.has_acted:
		return ACTED_TEXT
	if u.team == Unit.Team.ENEMY:
		return ENEMY_TEXT
	if u.team == Unit.Team.PLAYER:
		return GUEST_TEXT if u.guest else PLAYER_TEXT
	return Factions.color_of(u).lightened(0.4)


func _render() -> void:
	_render_tabs()
	for parent in [_heads, _rows]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var cols := columns()
	for c in cols:
		var on: bool = c.key == sort_key
		var head := _make_label(_heads, tr(c.title), Vector2(c.x, HEADER_Y), &"CaptionLabel")
		head.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if on else UiTheme.CAPTION)
		if c.get("center", false):
			head.custom_minimum_size.x = c.w
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if on:
			head.add_theme_stylebox_override("normal", UiTheme.tab_underline())
	# Keep the selected row on screen.
	if index < _scroll:
		_scroll = index
	elif index >= _scroll + VISIBLE_ROWS:
		_scroll = index - VISIBLE_ROWS + 1
	for row in range(_scroll, mini(_scroll + VISIBLE_ROWS, units.size())):
		_render_row(units[row], TOP + (row - _scroll) * ROW_H, cols)
	_cursor.visible = not units.is_empty()
	_cursor.position.y = TOP + (index - _scroll) * ROW_H
	_position.text = "%d / %d" % [index + 1, units.size()] if not units.is_empty() else tr("No units")
	_position.position.x = PANEL_RECT.size.x - 32 - _position.get_combined_minimum_size().x
	var keys := tr("Up/Down: unit   Left/Right: sort   Q/E: page")
	if shown_sides().size() > 1:
		keys += "   " + tr("A: side")
	_footer.text = keys + "   " + tr("Z: go to   D: info   X: close")


func _render_row(u: Unit, y: float, cols: Array) -> void:
	var acted := u.team == Unit.Team.PLAYER and u.has_acted
	var text_color := ACTED_TEXT if acted else UiTheme.TEXT
	_render_sprite(u, Vector2(58, y + ROW_H / 2.0 - 3))
	for c in cols:
		var key: String = c.key
		if key == "hp":
			_render_hp(u, Vector2(c.x, y), c.w, text_color)
			continue
		var label := _make_label(_rows, _text(u, key), Vector2(c.x, y + 4), &"SubLabel")
		var color := text_color
		if key == "name":
			color = _name_color(u)
			label.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL + 2)
			label.position.y -= 1
		elif key in Experience.STATS and key != "mov" and not acted:
			if u.is_capped(key):
				color = CAPPED
			elif _value(u, key) == 0:
				color = EMPTY_TEXT
		elif key in ["class", "status", "items"] and not acted:
			color = UiTheme.DIM if key != "class" else UiTheme.TEXT
		label.add_theme_color_override("font_color", color)
		if c.get("center", false):
			label.custom_minimum_size.x = c.w
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			_fit(label, c.w - 8)


## "cur/max" then a bar, low HP in orange.
func _render_hp(u: Unit, pos: Vector2, width: float, color: Color) -> void:
	var numbers := _make_label(_rows, "%d/%d" % [u.hp, u.max_hp], pos + Vector2(0, 4), &"SubLabel")
	numbers.add_theme_color_override("font_color", color)
	var bar := GildedBar.new()
	bar.position = pos + Vector2(70, ROW_H / 2.0 - 4)
	bar.size = Vector2(width - 70, 8)
	bar.ratio = float(u.hp) / maxi(u.max_hp, 1)
	if bar.ratio < 0.5:
		bar.fill_from = HURT_FROM
		bar.fill_to = HURT_TO
	bar.glow = false
	if u.team == Unit.Team.PLAYER and u.has_acted:
		bar.modulate.a = 0.6
	_rows.add_child(bar)


## The idle map sprite, centered on `center`, 1 unit per sprite pixel.
func _render_sprite(u: Unit, center: Vector2) -> void:
	var sprite_name := MapSprites.sprite_of(u)
	if sprite_name == "":
		return
	var view := StatusScreen.MapSpriteView.new()
	view.sprite = MapSprites.frames(sprite_name, MapSprites.look_for(u), "idle")
	view.mirrored = MapSprites.mirror(view.sprite, "idle", u.team)
	var cell: float = view.sprite.cell * SPRITE_SIZE / 32.0
	view.size = Vector2.ONE * cell
	view.position = center - view.size / 2.0
	if u.team == Unit.Team.PLAYER and u.has_acted:
		view.modulate = Color(0.6, 0.6, 0.7)
	_rows.add_child(view)


## The side tabs over the panel (with their unit counts), the page tabs inside it, and
## the ready / done counts on the Army tab.
func _render_tabs() -> void:
	for parent in [_side_tabs, _page_tabs]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var sides := shown_sides()
	var x := SIZE.x - 40
	for i in range(sides.size() - 1, -1, -1):
		var s: int = sides[i]
		var count := all_units.size() if SIDES[s].teams.is_empty() \
			else all_units.filter(func(u: Unit) -> bool: return u.team in SIDES[s].teams).size()
		var tab := _tab(_side_tabs, "%s  %d" % [tr(SIDES[s].title), count], s == side)
		x -= tab.get_combined_minimum_size().x
		tab.position = Vector2(x, 34)
		x -= 36
	x = 32.0
	for i in PAGES.size():
		var tab := _tab(_page_tabs, tr(PAGES[i]), i == page)
		tab.position = Vector2(x, 18)
		x += tab.get_combined_minimum_size().x + 40
	var hint := _make_label(_page_tabs, tr("Q / E"), Vector2(x - 8, 22), &"CaptionLabel")
	hint.add_theme_color_override("font_color", UiTheme.DIM)
	var parts: Array[String] = []
	if SIDES[side].teams == [Unit.Team.PLAYER]:
		var done := units.filter(func(u: Unit) -> bool: return u.has_acted).size()
		parts.append(tr("%d ready") % (units.size() - done))
		parts.append(tr("%d done") % done)
	var sorted_by := sort_key
	for c in FIXED + PAGE_COLUMNS.values().reduce(func(a: Array, b: Array) -> Array: return a + b, []):
		if c.key == sort_key:
			sorted_by = tr(c.title)
			break
	parts.append(tr("Sorted by %s") % sorted_by)
	_counts.text = "   ·   ".join(parts)
	_counts.position.x = PANEL_RECT.size.x - 32 - _counts.get_combined_minimum_size().x


func _tab(parent: Control, text: String, on: bool) -> Label:
	var tab := _make_label(parent, text, Vector2.ZERO, &"CaptionLabel")
	tab.add_theme_font_size_override("font_size", 18)
	tab.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if on else UiTheme.CAPTION)
	if on:
		tab.add_theme_stylebox_override("normal", UiTheme.tab_underline())
	return tab


## Shortens a label's text (ending in ".") until it fits in `width` units.
func _fit(label: Label, width: float) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return
	var text := label.text
	while text.length() > 1 and font.get_string_size(text + ".", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		text = text.left(text.length() - 1)
	label.text = text + "."


func _make_label(parent: Node, text: String, pos: Vector2, variation := &"") -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	if variation != &"":
		label.theme_type_variation = variation
	parent.add_child(label)
	return label
