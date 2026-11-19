class_name BattleShop
extends RefCounted
## A shop on the map (part of BattleInput, as `input.shop`), for the unit standing on
## it: Buy (into its inventory, or the convoy when that's full or it's a guest; at its
## Bargain price, Shop.buy_price) and Sell
## (from its inventory), on one screen with its items always in view (ShopWindow).
## Buying or selling ends its turn once it leaves; just looking doesn't. What sells
## out stays sold out (the stock lives on the map object, saved with the battle). C: a
## weapon's details, or how it compares with the one the unit holds.

var input: BattleInput
## 0 = Buy, 1 = Sell.
var tab := 0
var index := 0
## What the strip says after a purchase or sale ("": the keeper's line).
var news := ""
## Whether the unit bought or sold anything this visit.
var used := false
var comparing := false

var _shop: Dictionary


func _init(owner: BattleInput) -> void:
	input = owner


func open() -> void:
	_shop = input.battle.map.object_at(input.selected.cell)
	tab = 0
	index = 0
	news = ""
	used = false
	input.battle.ui.hide_info()
	input.battle.state = Battle.State.SHOP
	_refresh()


func _rows() -> int:
	return _shop.stock.size() if tab == 0 else input.selected.items.size()


func move(dir: Vector2i) -> void:
	if dir.x != 0:
		tab = 1 - tab
		index = 0
		news = ""
	elif _rows() > 0:
		index = wrapi(index + dir.y, 0, _rows())
	_refresh()


## C: details, or the comparison.
func toggle() -> void:
	comparing = not comparing
	_refresh()


## Whether confirm buys or sells the highlighted row (for its sound).
func can_accept() -> bool:
	if index >= _rows():
		return false
	if tab == 1:
		return Items.sell_price(input.selected.items[index]) > 0
	return Shop.buy_problem(_shop.stock[index], input.battle.gold, input.selected) == "" and no_room() == ""


## Why a purchase can't be carried away, or "": with no campaign there's no convoy for
## what doesn't fit.
func no_room() -> String:
	if not Campaign.active and input.selected.items.size() >= Unit.MAX_ITEMS:
		return TranslationServer.translate("No room: {unit} carries {n} items.").format(
			{"unit": input.selected.display_name(), "n": Unit.MAX_ITEMS})
	return ""


func accept() -> void:
	if index >= _rows():
		return
	var u := input.selected
	var battle := input.battle
	if tab == 0:
		var entry: Dictionary = _shop.stock[index]
		var why := Shop.buy_problem(entry, battle.gold, u)
		if why == "":
			why = no_room()
		if why != "":
			news = why
		else:
			battle.gold -= Shop.buy_price(entry.item, u)
			Shop.take(entry)
			news = battle.actions.give_item(u, entry.item)
			_bought()
	else:
		var item: Dictionary = u.items[index]
		var price := Items.sell_price(item)
		if price <= 0:
			news = TranslationServer.translate("{item} can't be sold.").format({"item": item.name})
		else:
			Sound.play("item")
			battle.gold += price
			u.items.remove_at(index)
			index = clampi(index, 0, maxi(0, u.items.size() - 1))
			news = TranslationServer.translate("Sold {item} for {price} gold.").format({"item": item.name, "price": price})
			_bought()
	_refresh()


func _bought() -> void:
	used = true
	input.move_committed = true


func cancel() -> void:
	input.battle.ui.hide_shop()
	if used:
		input.finish_action()
	else:
		input.menus.open_unit_menu()


func _refresh() -> void:
	input.battle.ui.show_shop(input.selected, _shop, tab, index, news, used, comparing)
