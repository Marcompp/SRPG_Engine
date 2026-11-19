class_name ShopWindow
extends Control
## The shop and ranch screens on the map (BattleShop and BattleRanch decide what the
## keys do), laid out like the prep screen's Shop: the keeper's strip and the funds on
## top, the stock (Buy), the unit's items (Sell) or the steeds on the left, and on the
## right the shopper's items with where a purchase goes, or the steed's record. C
## switches the right side to how the highlighted weapon or steed compares with what
## the unit has (PrepUi.compare, PrepUi.mount_compare). Over the map, dimmed. Laid out
## in SIZE units on the HD frame, rebuilt on every change.

const SIZE := Vector2(1280, 720)
const STRIP := Rect2(40, 66, 876, 80)
const GOLD := Rect2(940, 66, 300, 80)
const LIST := Rect2(40, 166, 720, 480)
const SIDE := Rect2(784, 166, 456, 480)
const ROW := 44.0
## The shopper's item slots.
const SLOT := 36.0
const TABS: Array[String] = ["Buy", "Sell"]  # i18n

var _view: Control


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	add_child(UiLayer.backdrop(Color(0.02, 0.03, 0.1, 0.62)))
	_view = Control.new()
	_view.size = SIZE
	_view.position = (UiLayer.FRAME - SIZE) / 2.0
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)


func close() -> void:
	visible = false


## The top row, emptying the view first: the keeper's strip (`news` of what just
## happened, else `line`) and the funds, with what they'd be after `change`.
func _top(keeper: Dictionary, line: String, news: String, gold: int, change: int) -> void:
	for c in _view.get_children():
		c.free()
	visible = true
	PrepUi.shop_strip(_view, STRIP, keeper, news if news != "" else line, news != "")
	PrepUi.gold_box(_view, GOLD, gold, change)


## The line under the list: what leaving does to `u`'s turn, `before` it buys anything
## and `after` (`used`).
func _turn_note(u: Unit, used: bool, before: String, after: String) -> void:
	PrepUi.rule(_view, Vector2(LIST.position.x + 14, LIST.end.y - 62), LIST.size.x - 28, 0.3)
	var say := TranslationServer.translate
	var text: String = say.call(after if used else before)
	PrepUi.label(_view, text.format({"unit": u.display_name()}), Vector2(LIST.position.x + 30, LIST.end.y - 46), &"SubLabel", 19)


func _hints(hints: Array) -> void:
	var x := LIST.position.x
	for h: Array in hints:
		x += PrepUi.key_hint(_view, h[0], TranslationServer.translate(h[1]), Vector2(x, 670))


## `u` shopping at `shop` (a map object): `tab` 0 Buy / 1 Sell, row `index`; `news` (what
## just happened, else the keeper speaks); `used`: it bought or sold this visit;
## `comparing`: C, the highlighted weapon against the one `u` holds.
func show_shop(u: Unit, shop: Dictionary, tab: int, index: int, news: String, used: bool, gold: int,
		comparing := false) -> void:
	var say := TranslationServer.translate
	var stock: Array = shop.stock
	var rows := stock.size() if tab == 0 else u.items.size()
	var it: Dictionary = {}
	if index < rows:
		it = Items.make(stock[index].item) if tab == 0 else u.items[index]
	var change := 0
	if not it.is_empty():
		change = -Shop.buy_price(it.name, u) if tab == 0 else Items.sell_price(it)
	var keeper: Dictionary = shop.get("keeper", {})
	_top(keeper, Shop.keeper_line(keeper, ["buy", "sell"][tab]), news, gold, change)

	PrepUi.panel(_view, LIST)
	_tabs(tab)
	var rect := Rect2(LIST.position.x + 56, LIST.position.y + 100, LIST.size.x - 82, ROW * 7)
	PrepUi.label(_view, say.call("Item"), Vector2(rect.position.x + 44, LIST.position.y + 68), &"CaptionLabel")
	PrepUi.label_right(_view, say.call("Price" if tab == 0 else "Pays"), rect.end.x, LIST.position.y + 68, &"CaptionLabel")
	if tab == 0:
		PrepUi.label_right(_view, say.call("Left"), rect.position.x + 520, LIST.position.y + 68, &"CaptionLabel")
	if rows == 0:
		PrepUi.label(_view, say.call("Nothing for sale.") if tab == 0 else say.call("{unit} carries nothing.").format(
			{"unit": u.display_name()}), rect.position + Vector2(44, 8), &"SubLabel")
	var first := clampi(index - 3, 0, maxi(0, rows - 7))
	for i in range(first, mini(rows, first + 7)):
		var r := Rect2(rect.position.x, rect.position.y + (i - first) * ROW, rect.size.x, ROW)
		if i == index:
			PrepUi.band(_view, Rect2(r.position.x - 30, r.position.y, r.size.x + 44, ROW))
		if tab == 0:
			_stock_row(stock[i], r, gold, u)
		else:
			_sell_row(u.items[i], r)
	_turn_note(u, used, "Buying or selling ends {unit}'s turn.", "{unit} has shopped: leaving ends the turn.")  # i18n

	PrepUi.panel(_view, SIDE)
	var hints := [["←→", "Buy / Sell"]]
	if tab == 0:
		_shopper(u, it, stock[index] if index < rows else {}, comparing)
		if Items.is_weapon(it) and u.can_wield(it):
			hints.append(["C", "Details" if comparing else "Compare"])
	elif not it.is_empty():
		var y := PrepUi.item_detail(_view, it, SIDE, "", u)
		if Shop.last_weapon(u, index):
			_warn(say.call("It's {unit}'s only weapon.").format({"unit": u.display_name()}), y + 12)
	_hints(hints + [["Z", TABS[tab]], ["X", "Leave"]])  # i18n


func _tabs(tab: int) -> void:
	var tx := LIST.position.x + 24
	for t in TABS.size():
		var l := PrepUi.label(_view, TranslationServer.translate(TABS[t]), Vector2(tx + 20, LIST.position.y + 18), &"TitleLabel", 21)
		var w := l.get_combined_minimum_size().x + 40
		if t == tab:
			var back := PrepUi.box(_view, Rect2(tx, LIST.position.y + 10, w, 46), Color(UiTheme.GOLD, 0.18))
			PrepUi.box(_view, Rect2(tx, LIST.position.y + 54, w, 2), UiTheme.GOLD_PALE)
			_view.move_child(back, l.get_index())
		else:
			l.add_theme_color_override("font_color", UiTheme.DIM)
		tx += w + 6
	PrepUi.rule(_view, Vector2(LIST.position.x + 14, LIST.position.y + 56), LIST.size.x - 28, 0.4)


## A stock row: the item, how many are left (when limited) and its price, greyed when
## it can't be had.
func _stock_row(entry: Dictionary, r: Rect2, gold: int, u: Unit) -> void:
	var item := Items.make(entry.item)
	var faded := Shop.buy_problem(entry, gold, u) != "" or (not Campaign.active and u.items.size() >= Unit.MAX_ITEMS)
	PrepUi.item_row(_view, item, Rect2(r.position.x, r.position.y, 420, r.size.y), "", faded)
	var left := Shop.left(entry)
	if left >= 0:
		var l := PrepUi.label_right(_view, str(left) if left > 0 else TranslationServer.translate("sold out"),
			r.position.x + 520, r.position.y + 6, &"SubLabel", 19)
		if left == 0:
			l.add_theme_color_override("font_color", PrepUi.FADED)
	# Bargain's price (Shop.buy_price), shown as such.
	var price := Shop.buy_price(entry.item, u)
	var p := PrepUi.label_right(_view, PrepUi.thousands(price), r.end.x, r.position.y + 6, &"", 20)
	p.add_theme_color_override("font_color", PrepUi.FADED if faded else
		(PrepUi.GOOD if price < Items.cost(entry.item) else UiTheme.GOLD_BRIGHT))


func _sell_row(item: Dictionary, r: Rect2) -> void:
	var price := Items.sell_price(item)
	PrepUi.item_row(_view, item, Rect2(r.position.x, r.position.y, 420, r.size.y), PrepUi.wear_note(item), price <= 0)
	var p := PrepUi.label_right(_view, PrepUi.thousands(price) if price > 0 else "—", r.end.x, r.position.y + 6, &"", 20)
	p.add_theme_color_override("font_color", PrepUi.FADED if price <= 0 else UiTheme.GOLD_BRIGHT)


## Buy's side panel: the shopper's items, the highlighted `it` shown where it would go,
## and under them what it is, or (`comparing`) how it compares with what the unit holds.
func _shopper(u: Unit, it: Dictionary, entry: Dictionary, comparing: bool) -> void:
	var say := TranslationServer.translate
	PrepUi.unit_head(_view, u, SIDE)
	var x := SIDE.position.x + 26
	var w := SIDE.size.x - 52
	var y := SIDE.position.y + 84
	var to_convoy := Campaign.active and (u.items.size() >= Unit.MAX_ITEMS or Factions.is_teal(u))
	var buyable := not it.is_empty() and not Shop.sold_out(entry)
	y = PrepUi.inventory(_view, u, Vector2(x, y), w, SLOT, it if buyable and not to_convoy else {}) + 4
	if buyable and to_convoy:
		var note: String = say.call("A guest's purchases go to the convoy.") if Factions.is_teal(u) \
			else say.call("{unit} is full: it goes to the convoy.").format({"unit": u.display_name()})
		PrepUi.label(_view, note, Vector2(x, y), &"SubLabel", 17)
	elif buyable and not Campaign.active and u.items.size() >= Unit.MAX_ITEMS:
		PrepUi.label(_view, say.call("No room."), Vector2(x, y), &"", 17).add_theme_color_override("font_color", PrepUi.WARN)
	y += 24
	if it.is_empty():
		return
	PrepUi.rule(_view, Vector2(x, y), w, 0.3)
	y += 8
	if Items.is_weapon(it):
		var held := Shop.compare_with(u, it) if u.can_wield(it) else {}
		if comparing and not held.is_empty():
			PrepUi.compare(_view, it, held, Vector2(x, y), w)
			return
		var can := u.can_wield(it)
		PrepUi.label(_view, it.name, Vector2(x, y), &"TitleLabel", 20)
		var text: String = say.call("{unit} has no weapon to compare.") if comparing and can \
			else say.call("{unit} can use it.") if can else say.call("{unit} can't use {type}s.")
		PrepUi.label_right(_view, text.format({"unit": u.display_name(), "type": say.call(str(it.type))}), x + w, y + 4, &"", 16) \
			.add_theme_color_override("font_color", PrepUi.GOOD if can else PrepUi.WARN)
		PrepUi.weapon_cells(_view, it, Vector2(x, y + 32), w)
		var notes := Glossary.weapon_notes(it)
		if notes != "":
			PrepUi.wrapped(_view, notes, Vector2(x, y + 98), w, &"", 17)
	else:
		PrepUi.label(_view, it.name, Vector2(x, y), &"TitleLabel", 20)
		PrepUi.wrapped(_view, Glossary.item(it), Vector2(x, y + 32), w, &"", 18)


## `u` at `ranch` (a map object). `step` "list": the steeds, row `index`; "how" or
## "class": buying `offer`, choosing among `rows` ([text, what it does, why it can't or
## ""]). `comparing`: C, the steed against the mount `u` rides.
func show_ranch(u: Unit, ranch: Dictionary, step: String, index: int, offer: Dictionary, rows: Array, news: String,
		used: bool, gold: int, comparing := false) -> void:
	var say := TranslationServer.translate
	var stock: Array = ranch.stock
	var shown: Dictionary = offer if step != "list" else (stock[index] if index < stock.size() else {})
	var keeper: Dictionary = ranch.get("keeper", {})
	_top(keeper, Ranch.keeper_line(keeper), news, gold, 0 if shown.is_empty() else -int(shown.price))

	PrepUi.panel(_view, LIST)
	var rect := Rect2(LIST.position.x + 56, LIST.position.y + 72, LIST.size.x - 82, LIST.size.y - 150)
	if step == "list":
		PrepUi.label(_view, say.call("Steeds for sale"), LIST.position + Vector2(30, 16), &"TitleLabel", 21)
		PrepUi.label_right(_view, say.call("for %s") % u.display_name(), LIST.end.x - 30, LIST.position.y + 22, &"SubLabel", 17)
		if stock.is_empty():
			PrepUi.label(_view, say.call("Sold out."), rect.position + Vector2(0, 8), &"SubLabel")
		for i in mini(stock.size(), int(rect.size.y / 52)):
			var r := Rect2(rect.position.x, rect.position.y + i * 52, rect.size.x, 52)
			if i == index:
				PrepUi.band(_view, Rect2(r.position.x - 30, r.position.y, r.size.x + 44, 52))
			_steed_row(stock[i], r, gold)
	else:
		PrepUi.label(_view, say.call("Buy {mount} for {price}?").format({"mount": offer.mount.name,
			"price": PrepUi.thousands(offer.price)}), LIST.position + Vector2(30, 16), &"TitleLabel", 21)
		PrepUi.label_right(_view, say.call("Ride as" if step == "class" else "Ride or stable"), LIST.end.x - 30,
			LIST.position.y + 22, &"CaptionLabel")
		for i in rows.size():
			var r := Rect2(rect.position.x, rect.position.y + i * 70, rect.size.x, 70)
			if i == index:
				PrepUi.band(_view, Rect2(r.position.x - 30, r.position.y, r.size.x + 44, 70))
			var why: String = rows[i][2]
			var l := PrepUi.label(_view, say.call(rows[i][0]), Vector2(r.position.x, r.position.y + 6), &"", 22)
			var sub := PrepUi.label(_view, why if why != "" else rows[i][1], Vector2(r.position.x, r.position.y + 36), &"SubLabel", 17)
			if why != "":
				l.add_theme_color_override("font_color", PrepUi.FADED)
				sub.add_theme_color_override("font_color", Color(PrepUi.WARN, 0.8))
	PrepUi.rule(_view, Vector2(LIST.position.x + 14, LIST.position.y + 56), LIST.size.x - 28, 0.4)
	_turn_note(u, used, "Buying ends {unit}'s turn; a steed with Canto can still use the MOV left.",  # i18n
		"{unit} has bought: leaving ends the turn.")

	PrepUi.panel(_view, SIDE)
	if not shown.is_empty():
		if comparing:
			_steed_compare(u, shown)
		else:
			PrepUi.mount_card(_view, shown.mount, SIDE, shown.price, gold, Ranch.ride_problem(u, shown.mount))
	var hints := [["C", "Record" if comparing else "Compare"]] if not shown.is_empty() else []
	_hints(hints + [["Z", "Buy" if step == "list" else "Choose"], ["X", "Leave" if step == "list" else "Back"]])  # i18n


## A steed for sale: its name, species and level, and price (greyed when it's too dear).
func _steed_row(offer: Dictionary, r: Rect2, gold: int) -> void:
	var m: Dictionary = offer.mount
	var dear: bool = offer.price > gold
	var labels := [
		PrepUi.label(_view, m.name, Vector2(r.position.x, r.position.y + 8), &"NameLabel", 21),
		PrepUi.label(_view, "%s · %s" % [TranslationServer.translate(m.species), TranslationServer.translate("Lv %d") % m.level],
			Vector2(r.position.x + 220, r.position.y + 12), &"SubLabel", 18),
		PrepUi.label_right(_view, PrepUi.thousands(offer.price), r.end.x, r.position.y + 10, &"", 20)]
	labels[2].add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	if dear:
		for l: Label in labels:
			l.add_theme_color_override("font_color", PrepUi.FADED)


## C at a ranch: the steed against the mount `u` rides now.
func _steed_compare(u: Unit, offer: Dictionary) -> void:
	var say := TranslationServer.translate
	var m: Dictionary = offer.mount
	var x := SIDE.position.x + 26
	var w := SIDE.size.x - 52
	var y := SIDE.position.y + 20
	PrepUi.label(_view, m.name, Vector2(x, y), &"NameLabel", 26)
	PrepUi.label_right(_view, "%s, %s · %s" % [say.call(m.species), say.call(m.gender), say.call("Lv %d") % m.level], x + w, y + 8,
		&"SubLabel", 17)
	y += 52
	PrepUi.token(_view, u, Rect2(x, y, 30, 30))
	PrepUi.label(_view, u.display_name(), Vector2(x + 40, y), &"NameLabel", 20)
	if u.mount.is_empty():
		PrepUi.label_right(_view, say.call("on foot now"), x + w, y + 4, &"SubLabel", 17)
		PrepUi.wrapped(_view, say.call("{unit} rides nothing to compare with. C: the record.").format({"unit": u.display_name()}),
			Vector2(x, y + 50), w, &"", 18)
		return
	PrepUi.label_right(_view, say.call("rides {mount}, {species} Lv {lv}").format({"mount": u.mount.name,
		"species": say.call(u.mount.species), "lv": u.mount.level}), x + w, y + 4, &"SubLabel", 17)
	PrepUi.mount_compare(_view, m, u.mount, Vector2(x, y + 50), w)


func _warn(text: String, y: float) -> void:
	var strip := Rect2(SIDE.position.x + 22, y, SIDE.size.x - 44, 36)
	PrepUi.box(_view, strip, Color(PrepUi.WARN, 0.12), Color(PrepUi.WARN, 0.5))
	PrepUi.label(_view, text, strip.position + Vector2(12, 4), &"", 18).add_theme_color_override("font_color", PrepUi.WARN)
