class_name BattleConvoy
extends RefCounted
## The convoy on the map (part of BattleInput, as `input.convoy`), for a unit with
## Inventory or next to one (BattleActions.can_use_convoy). Works like the prep screen's
## Convoy: the unit's items on the left, the convoy on the right; confirm on an item of
## the unit's puts it in the convoy, on one of the convoy's takes it (if the unit has
## room). Like Trade, it doesn't use up the unit's action (it commits its move).

var input: BattleInput
## 0 = the unit's items, 1 = the convoy.
var column := 0
var index := 0
## What the strip says after the last move ("": nothing yet).
var news := ""


func _init(owner: BattleInput) -> void:
	input = owner


func open() -> void:
	column = 0 if not input.selected.items.is_empty() else 1
	index = 0
	news = ""
	input.battle.state = Battle.State.CONVOY
	_refresh()


func _list(side: int) -> Array:
	return input.selected.items if side == 0 else Campaign.convoy


func move(dir: Vector2i) -> void:
	if dir.x != 0:
		var other := 1 - column
		if not _list(other).is_empty():
			column = other
			index = mini(index, _list(column).size() - 1)
	elif not _list(column).is_empty():
		index = wrapi(index + dir.y, 0, _list(column).size())
	_refresh()


## Whether confirm moves the highlighted item (for its sound).
func can_accept() -> bool:
	if index >= _list(column).size():
		return false
	return column == 0 or input.selected.items.size() < Unit.MAX_ITEMS


func accept() -> void:
	var u := input.selected
	var list := _list(column)
	if index >= list.size():
		return
	var item: Dictionary = list[index]
	if column == 0:
		u.items.remove_at(index)
		Campaign.convoy.append(item)
		news = TranslationServer.translate("{item} is in the convoy.").format({"item": item.name})
	elif u.items.size() >= Unit.MAX_ITEMS:
		news = TranslationServer.translate("{unit} can't carry more.").format({"unit": u.display_name()})
		_refresh()
		return
	else:
		Campaign.convoy.remove_at(index)
		u.items.append(item)
		news = TranslationServer.translate("{unit} took {item}.").format({"unit": u.display_name(), "item": item.name})
	Sound.play("item")
	input.move_committed = true
	u.queue_redraw()
	if _list(column).is_empty():
		column = 1 - column
	index = clampi(index, 0, maxi(0, _list(column).size() - 1))
	_refresh()


func cancel() -> void:
	input.battle.ui.hide_trade()
	input.selected.queue_redraw()
	input.menus.open_unit_menu()


func _refresh() -> void:
	input.battle.ui.show_convoy(input.selected, Campaign.convoy, column, index, news)
