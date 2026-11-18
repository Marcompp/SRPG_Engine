class_name BattleRanch
extends RefCounted
## A ranch on the map (part of BattleInput, as `input.ranch`), for the unit standing on
## it: the steeds for sale (see Ranch) on the shop's screen (ShopWindow.show_ranch).
## Z on one asks Ride (the unit's mount from now on, as the class it picks when there's
## a choice) or Send to Stable; C shows a steed against the mount the unit rides.
## Buying ends its turn once it leaves (a steed with Canto can still use the MOV left);
## just looking doesn't.

var input: BattleInput
## "list", "how" (Ride / Send to Stable) or "class" (which class to ride as).
var step := "list"
var index := 0
## The offer being bought (in "how" and "class").
var offer := {}
## What the strip says after a purchase ("": the keeper's line).
var news := ""
var used := false
var comparing := false

var _ranch: Dictionary
## "class": the classes to ride as.
var _classes: Array = []


func _init(owner: BattleInput) -> void:
	input = owner


func open() -> void:
	_ranch = input.battle.map.object_at(input.selected.cell)
	step = "list"
	index = 0
	news = ""
	used = false
	input.battle.ui.hide_info()
	input.battle.state = Battle.State.RANCH
	_refresh()


## The rows of "how" or "class": [text, what it does, why it can't or ""].
func _rows() -> Array:
	var say := TranslationServer.translate
	var u := input.selected
	if step == "how":
		var rides: String = say.call(" {mount} goes to the stable.").format({"mount": u.mount.name}) if not u.mount.is_empty() else ""
		return [["Ride", say.call("{unit} gets on {mount} now.").format({"unit": u.display_name(), "mount": offer.mount.name}) + rides,
				Ranch.ride_problem(u, offer.mount)],
			["Send to Stable", say.call("{mount} waits at the stable until the chapter is won.").format({"mount": offer.mount.name}),
				Ranch.stable_problem()]]  # i18n
	if step == "class":
		return _classes.map(func(c: String) -> Array: return [c, say.call("{unit} rides as a {class}.").format(
			{"unit": u.display_name(), "class": say.call(c)}), ""])
	return []


func _count() -> int:
	return _ranch.stock.size() if step == "list" else _rows().size()


func move(dir: Vector2i) -> void:
	if dir.y != 0 and _count() > 0:
		index = wrapi(index + dir.y, 0, _count())
	_refresh()


## C: the record, or the steed against the unit's mount.
func toggle() -> void:
	comparing = not comparing
	_refresh()


## Whether confirm does something on the highlighted row (for its sound).
func can_accept() -> bool:
	if index >= _count():
		return false
	if step == "list":
		return _ranch.stock[index].price <= input.battle.gold
	return _rows()[index][2] == ""


func accept() -> void:
	if index >= _count():
		return
	match step:
		"list":
			var picked: Dictionary = _ranch.stock[index]
			if picked.price > input.battle.gold:
				news = TranslationServer.translate("Not enough gold for {mount}.").format({"mount": picked.mount.name})
			else:
				offer = picked
				step = "how"
				var rows := _rows()
				# Start on what can be done.
				index = 1 if rows[0][2] != "" and rows[1][2] == "" else 0
		"how":
			var why: String = _rows()[index][2]
			if why != "":
				news = why
			elif index == 1:
				_buy("")
			else:
				_classes = input.selected.mount_options(offer.mount.species)
				if _classes.size() > 1:
					step = "class"
					index = 0
				else:
					_buy(_classes[0])
		"class":
			_buy(_classes[index])
	_refresh()


## `pick`: the class to ride as; "" sends the steed to the stable.
func _buy(pick: String) -> void:
	var m: Dictionary = offer.mount
	var u := input.selected
	input.battle.actions.buy_steed(u, offer, pick)
	var text: String = TranslationServer.translate("{unit} rides {mount}.") if pick != "" \
		else TranslationServer.translate("{mount} goes to the stable.")
	news = text.format({"unit": u.display_name(), "mount": m.name})
	used = true
	input.move_committed = true
	step = "list"
	index = clampi(_ranch.stock.find(offer), 0, maxi(0, _ranch.stock.size() - 1))
	offer = {}


func cancel() -> void:
	match step:
		"class":
			step = "how"
			index = 0
			_refresh()
		"how":
			step = "list"
			index = maxi(0, _ranch.stock.find(offer))
			offer = {}
			_refresh()
		_:
			input.battle.ui.hide_shop()
			if used:
				input.finish_action()
			else:
				input.menus.open_unit_menu()


func _refresh() -> void:
	input.battle.ui.show_ranch(input.selected, _ranch, step, index, offer, _rows(), news, used, comparing)
