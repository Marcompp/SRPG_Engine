class_name Ranch
extends RefCounted
## Shops that sell steeds (design: docs/economy.md): ranch objects on maps, and the prep
## screen's Ranch. Each steed is a unique mount record, so a stock is rolled once and
## then kept: an offer is {"mount": a Mounts.generate record, "price": gold}.
##
## A stock's spec (a map object, a chapter's or a campaign's "ranch") takes either or
## both of:
##   mounts:  steeds set by hand: "species", "level", "price" (default: Ranch.price) and
##            anything else Mounts.generate takes ("name", "gender", "skills"...).
##   random:  steeds rolled from {"species": [picked from, repeat one for weight],
##            "levels": [lowest, highest], "count": a number or [fewest, most]}.

## What a ranch's keeper says when it doesn't say otherwise (a keeper's "buy" line, see
## Shop).
const DEFAULT_LINE := "Looking for a steed?"  # i18n

## Gold for a level 1 steed, by species, else its family, else DEFAULT_PRICE.
static var PRICES := GameData.section("economy", "mount_prices")
const DEFAULT_PRICE := 3000
## Each level past the first adds this share of the level 1 price.
const PRICE_PER_LEVEL := 0.25


## What a steed costs at its level, rounded to 10 gold.
static func price(mount: Dictionary) -> int:
	var base: int = PRICES.get(mount.species, PRICES.get(Mounts.family(mount.species), DEFAULT_PRICE))
	return snappedi(base * (1.0 + PRICE_PER_LEVEL * (mount.level - 1)), 10)


## A new stock (offers) from a spec: every steed in it is decided now.
static func roll(spec: Dictionary) -> Array:
	var stock := []
	for entry: Dictionary in spec.get("mounts", []):
		stock.append(_offer(Mounts.generate(entry.species, entry.get("level", 1), entry), entry.get("price", -1)))
	var random: Dictionary = spec.get("random", {})
	if not random.is_empty():
		var count: Variant = random.get("count", 1)
		var levels: Array = random.get("levels", [1, 1])
		for i in randi_range(count[0], count[1]) if count is Array else int(count):
			stock.append(_offer(Mounts.generate(random.species.pick_random(), randi_range(levels[0], levels[1]))))
	return stock


static func _offer(mount: Dictionary, set_price := -1) -> Dictionary:
	return {"mount": mount, "price": set_price if set_price >= 0 else price(mount)}


## "Clover  Pegasus Lv 2  1500G".
static func label(offer: Dictionary) -> String:
	var m: Dictionary = offer.mount
	return "%s  %s %s  %dG" % [m.name, TranslationServer.translate(m.species),
		TranslationServer.translate("Lv %d") % m.level, offer.price]


## What `keeper` ({} for none) says over the steeds.
static func keeper_line(keeper: Dictionary) -> String:
	return TranslationServer.translate(keeper.get("buy", DEFAULT_LINE))


## Why `u` can't ride `mount` off the map's ranch, or "". A guest leaves with the map, so
## it can't keep one; with no campaign there's no stable for the mount `u` rides now.
static func ride_problem(u: Unit, mount: Dictionary) -> String:
	if Factions.is_teal(u):
		return TranslationServer.translate("A guest can't keep a steed.")
	if not Campaign.active and not u.mount.is_empty():
		return TranslationServer.translate("There's no stable here for {mount}.").format({"mount": u.mount.name})
	return Campaign.unit_ride_problem(u, mount)


## Why a steed bought on the map can't go to the stable, or "".
static func stable_problem() -> String:
	return "" if Campaign.active else TranslationServer.translate("There's no stable here.")
