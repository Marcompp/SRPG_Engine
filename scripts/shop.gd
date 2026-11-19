class_name Shop
extends RefCounted
## Buying and selling (design: docs/economy.md), shared by the prep screen's Shop
## (buys for the convoy or a unit, sells from either) and shop objects on maps (a unit
## standing on one buys into and sells from its own inventory: BattleShop). Prices:
## Items.PRICES.
##
## A stock lists entries: an item name (no limit), or {"item": name, "count": how many
## there are}. entries() copies a stock into {"item", "count"?} records, which count
## down as they sell; a sold-out one stays listed and doesn't come back.
##
## A shop can have a keeper (a map shop's "keeper", a chapter's "shop_keeper"):
## {"name", "buy", "sell", "repair"}, the lines it says on each tab (DEFAULT_LINES for
## the ones it leaves out). Portraits are placeholders until units have portraits.

## What the prep screen's Shop sells when a chapter has no "shop" list.
static var DEFAULT_STOCK := GameData.strings("economy", "shop", "default_stock")
## What a shop says on each tab when its keeper doesn't say otherwise.
const DEFAULT_LINES := {  # i18n
	"buy": "What'll it be?",
	"sell": "Selling? Let's see what you've got.",
	"repair": "Worn blades, dented axes: I'll fix them up.",
}


## The prep screen's stock for a chapter (Chapters.DATA entry), as written.
static func stock_for(chapter: Dictionary) -> Array:
	return chapter.get("shop", DEFAULT_STOCK)


## A stock as records of its own ({"item"}, plus "count" when limited), safe to sell from.
static func entries(stock: Array) -> Array:
	return stock.map(func(e: Variant) -> Dictionary:
		return {"item": e} if e is String else (e as Dictionary).duplicate())


## The item an entry sells (a name, or an entry record).
static func item_of(entry: Variant) -> String:
	return entry if entry is String else entry.item


## How many an entry has left; -1: no limit.
static func left(entry: Dictionary) -> int:
	return int(entry.get("count", -1))


static func sold_out(entry: Dictionary) -> bool:
	return left(entry) == 0


## One sold: a limited entry counts down.
static func take(entry: Dictionary) -> void:
	if left(entry) > 0:
		entry.count -= 1


## What `buyer` pays for `item_name`: its price, less the buyer's discount (Bargain:
## Skills "buy_discount", in shops on the map). No buyer (the prep screen): the price.
static func buy_price(item_name: String, buyer: Unit = null) -> int:
	var price := Items.cost(item_name)
	if buyer == null:
		return price
	return price - price * clampi(Skills.highest(buyer, "buy_discount", 0), 0, 100) / 100


static func can_afford(item_name: String, gold: int, buyer: Unit = null) -> bool:
	return Items.cost(item_name) > 0 and buy_price(item_name, buyer) <= gold


## Why an entry can't be bought with `gold` (by `buyer`, see buy_price), or "".
static func buy_problem(entry: Dictionary, gold: int, buyer: Unit = null) -> String:
	if sold_out(entry):
		return TranslationServer.translate("{item} is sold out.").format({"item": entry.item})
	if not can_afford(entry.item, gold, buyer):
		return TranslationServer.translate("Not enough gold for {item}.").format({"item": entry.item})
	return ""


## What `keeper` ({} for none) says on `tab` ("buy", "sell" or "repair").
static func keeper_line(keeper: Dictionary, tab: String) -> String:
	return TranslationServer.translate(keeper.get(tab, DEFAULT_LINES[tab]))


## The weapon `u` would set `w` beside: its equipped one if it's the same type, else
## its first usable one of that type, else its equipped one; {} if it holds none.
static func compare_with(u: Unit, w: Dictionary) -> Dictionary:
	var equipped := u.equipped_index()
	if equipped >= 0 and u.items[equipped].type == w.type:
		return u.items[equipped]
	for it: Dictionary in u.items:
		if Items.is_weapon(it) and it.type == w.type and u.can_wield(it):
			return it
	return u.items[equipped] if equipped >= 0 else {}


## Whether selling `u`'s item `index` leaves it with no weapon it can use (when it had one).
static func last_weapon(u: Unit, index: int) -> bool:
	if not u.can_wield(u.items[index]):
		return false
	for i in u.items.size():
		if i != index and u.can_wield(u.items[i]):
			return false
	return true
