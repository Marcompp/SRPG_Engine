class_name ItemWindow
extends Control
## The battle's inventory windows, built from the prep screen's pieces (PrepUi): the
## Items list (a unit's items with icons, uses and the equipped mark, and the
## highlighted one's details below) and the Trade window (two units' items side by
## side). BattleUI shows them; the menus and BattleTrade still decide what the keys do.
## Laid out in HD units, rebuilt on every change.

const WIDTH := 520.0
const ROW := 46.0
const HEAD := 76.0
const TRADE_WIDTH := 500.0

## Where the Items list was drawn (the item's command menu goes under it).
var list_rect := Rect2()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


## `u`'s items in a window on the right of the screen (`right`) or the left, row
## `highlight` selected, and that item's details below (unless `details` is false: its
## command menu goes there). `screen`: the HD screen size.
func show_items(u: Unit, highlight: int, right: bool, screen: Vector2, details := true) -> void:
	_clear()
	visible = true
	var x := screen.x - BattleUI.MARGIN - WIDTH if right else float(BattleUI.MARGIN)
	var list := Rect2(x, BattleUI.MARGIN, WIDTH, HEAD + Unit.MAX_ITEMS * ROW + 20)
	list_rect = list
	PrepUi.panel(self, list)
	PrepUi.unit_head(self, u, list, HEAD)
	var equipped := u.equipped_index()
	for i in Unit.MAX_ITEMS:
		var r := Rect2(list.position.x + 56, list.position.y + HEAD + 8 + i * ROW, WIDTH - 82, ROW)
		if i == highlight:
			PrepUi.band(self, Rect2(r.position.x - 46, r.position.y, r.size.x + 60, ROW))
		var it: Dictionary = u.items[i] if i < u.items.size() else {}
		var note: String = TranslationServer.translate("E") if i == equipped else PrepUi.wear_note(it)
		PrepUi.item_row(self, it, r, note, not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))
	if not details or highlight < 0 or highlight >= u.items.size():
		return
	# The details: measured once built, then the panel is sized to fit behind them.
	var detail := Rect2(x, list.end.y + 12, WIDTH, 0)
	var back := PrepUi.panel(self, detail)
	var bottom := PrepUi.item_detail(self, u.items[highlight], detail, "", u)
	back.size.y = bottom - detail.position.y + 24


## Trade: `left`'s and `right`'s items side by side, centered at the bottom of the
## screen. `cursor`/`held`: x = side (0 left, 1 right), y = slot; held (-1, -1) when
## nothing is picked up. The held item stays outlined where it was; a strip warns when
## the side it would go to can't use the weapon.
func show_trade(left: Unit, right: Unit, cursor: Vector2i, held: Vector2i, screen: Vector2) -> void:
	_clear()
	visible = true
	var sides: Array[Unit] = [left, right]
	var height := HEAD + Unit.MAX_ITEMS * ROW + 70
	var gap := 40.0
	var x0 := (screen.x - 2 * TRADE_WIDTH - gap) / 2.0
	var y := screen.y - BattleUI.MARGIN - height
	var arrow := PrepUi.label(self, "⇄", Vector2(x0 + TRADE_WIDTH, y + height / 2.0 - 24), &"TitleLabel", 30)
	arrow.size.x = gap
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for side in 2:
		var u := sides[side]
		var panel := Rect2(x0 + side * (TRADE_WIDTH + gap), y, TRADE_WIDTH, height)
		PrepUi.panel(self, panel)
		PrepUi.unit_head(self, u, panel, HEAD)
		for i in Unit.MAX_ITEMS:
			var r := Rect2(panel.position.x + 56, panel.position.y + HEAD + 8 + i * ROW, TRADE_WIDTH - 82, ROW)
			if cursor == Vector2i(side, i):
				PrepUi.band(self, Rect2(r.position.x - 46, r.position.y, r.size.x + 60, ROW))
			var it: Dictionary = u.items[i] if i < u.items.size() else {}
			var is_held := held == Vector2i(side, i)
			if is_held:
				PrepUi.box(self, Rect2(r.position.x - 24, r.position.y + 3, r.size.x + 32, r.size.y - 6), Color.TRANSPARENT,
					Color(UiTheme.GOLD_PALE, 0.7))
			var note: String = TranslationServer.translate("held") if is_held \
				else (TranslationServer.translate("E") if i == u.equipped_index() else PrepUi.wear_note(it))
			PrepUi.item_row(self, it, r, note, is_held or not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))
		if held.x >= 0 and held.x != side:
			var it: Dictionary = sides[held.x].items[held.y]
			if Items.is_weapon(it) and not u.can_wield(it):
				var strip := Rect2(panel.position.x + 22, panel.end.y - 50, panel.size.x - 44, 36)
				PrepUi.box(self, strip, Color(PrepUi.WARN, 0.12), Color(PrepUi.WARN, 0.5))
				var warn := PrepUi.label(self, TranslationServer.translate("{unit} can't use {type}s.").format(
					{"unit": u.display_name(), "type": TranslationServer.translate(str(it.type))}), strip.position + Vector2(12, 4), &"", 18)
				warn.add_theme_color_override("font_color", PrepUi.WARN)


## The convoy on the map (BattleConvoy), laid out like Trade: `u`'s items on the left,
## the convoy on the right (scrolling to keep the cursor in view, with how many it
## holds). `column`: 0 the unit's side, 1 the convoy's; `index` the row; `news` (the
## last move's outcome) in a strip under them.
func show_convoy(u: Unit, convoy: Array, column: int, index: int, news: String, screen: Vector2) -> void:
	_clear()
	visible = true
	var height := HEAD + Unit.MAX_ITEMS * ROW + 70
	var gap := 40.0
	var x0 := (screen.x - 2 * TRADE_WIDTH - gap) / 2.0
	var y := screen.y - BattleUI.MARGIN - height
	var arrow := PrepUi.label(self, "⇄", Vector2(x0 + TRADE_WIDTH, y + height / 2.0 - 24), &"TitleLabel", 30)
	arrow.size.x = gap
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The unit.
	var left := Rect2(x0, y, TRADE_WIDTH, height)
	PrepUi.panel(self, left)
	PrepUi.unit_head(self, u, left, HEAD)
	for i in Unit.MAX_ITEMS:
		var r := Rect2(left.position.x + 56, left.position.y + HEAD + 8 + i * ROW, TRADE_WIDTH - 82, ROW)
		if column == 0 and i == index:
			PrepUi.band(self, Rect2(r.position.x - 46, r.position.y, r.size.x + 60, ROW))
		var it: Dictionary = u.items[i] if i < u.items.size() else {}
		var note: String = TranslationServer.translate("E") if i == u.equipped_index() else PrepUi.wear_note(it)
		PrepUi.item_row(self, it, r, note, not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))
	# The convoy: a window of rows around the cursor.
	var right := Rect2(x0 + TRADE_WIDTH + gap, y, TRADE_WIDTH, height)
	PrepUi.panel(self, right)
	PrepUi.label(self, TranslationServer.translate("Convoy ({n})").format({"n": convoy.size()}),
		right.position + Vector2(28, 22), &"TitleLabel", 26)
	var shown := Unit.MAX_ITEMS
	var first := clampi((index if column == 1 else 0) - shown / 2, 0, maxi(0, convoy.size() - shown))
	for i in shown:
		var row := first + i
		var r := Rect2(right.position.x + 56, right.position.y + HEAD + 8 + i * ROW, TRADE_WIDTH - 82, ROW)
		if column == 1 and row == index:
			PrepUi.band(self, Rect2(r.position.x - 46, r.position.y, r.size.x + 60, ROW))
		var it: Dictionary = convoy[row] if row < convoy.size() else {}
		PrepUi.item_row(self, it, r, PrepUi.wear_note(it), not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))
	if convoy.is_empty():
		PrepUi.label(self, TranslationServer.translate("(empty)"), right.position + Vector2(56, HEAD + 14), &"SubLabel", 20)
	if first > 0:
		PrepUi.label(self, "▲", Vector2(right.end.x - 40, right.position.y + HEAD - 18), &"SubLabel", 18)
	if first + shown < convoy.size():
		PrepUi.label(self, "▼", Vector2(right.end.x - 40, right.end.y - 70), &"SubLabel", 18)
	if news != "":
		var strip := Rect2(left.position.x + 22, left.end.y - 50, left.size.x - 44, 36)
		PrepUi.box(self, strip, Color(UiTheme.GOLD, 0.10), Color(UiTheme.GOLD, 0.4))
		PrepUi.label(self, news, strip.position + Vector2(12, 4), &"", 18)


func close() -> void:
	_clear()
	visible = false
