extends "res://tests/test_base.gd"
## Gold: prices, funds, income, repair costs (docs/economy.md).


func test_prices() -> void:
	var sword := Items.make("Cheap Sword")
	check_eq(Items.value(sword), 460, "a fresh item is worth its price")
	check_eq(Items.sell_price(sword), 230, "and sells for half")
	sword.uses = 23
	check_eq(Items.value(sword), 230, "a worn one by its uses left")
	check_eq(Items.repair_cost(sword), 230, "repairing pays for the missing uses")
	sword.uses = 0
	check_eq(Items.sell_price(sword), 0, "a broken weapon sells for nothing")
	check_eq(Items.value(Items.make("Power Ring")), 2500, "items that never run out keep their price")
	for name in Weapons.DATA.keys() + Items.CONSUMABLES.keys():
		if Weapons.DATA.has(name) and Weapons.is_natural(Weapons.DATA[name]):
			check_eq(Items.cost(name), 0, "%s is never for sale" % name)
		else:
			check(Items.cost(name) > 0, "%s has a price" % name)


func test_funds_and_income() -> void:
	check_eq(b.gold, 0, "a test map with no gold starts at 0")
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	lord.dexterity = 60
	brig.agility = 0
	brig.luck = 0
	brig.hp = 1
	brig.gold = 500
	await b.actions.do_combat(lord, brig)
	check_eq(b.gold, 500, "defeating a unit takes the gold it carried")
	# Steal can take it instead.
	var thief := _spawn_enemy(Vector2i(6, 7))
	thief.gold = 300
	lord.set_cell(Vector2i(5, 7))
	lord.personal_skills.assign(["Steal"])
	lord.agility = 30
	check(b.actions.steal_targets(lord).has(thief), "a foe with only gold can be stolen from")
	await b.actions.do_steal(lord, thief, -1)
	check_eq(b.gold, 800, "stealing its gold")
	check_eq(thief.gold, 0, "(it's gone)")
	# Green allies don't fill your purse.
	var ally := Unit.create("Ally", Unit.Team.ALLY, Vector2i(9, 9), {"class": "Brute", "items": ["Cheap Axe"],
		"hp": 30, "str": 9, "dex": 60, "agi": 3, "lck": 0, "def": 3, "mov": 5})
	b.units_root.add_child(ally)
	thief.set_cell(Vector2i(9, 8))
	thief.hp = 1
	thief.gold = 200
	await b.actions.do_combat(ally, thief)
	check_eq(b.gold, 800, "a green ally's kill brings no gold")
	# Saved with the battle.
	var data := SaveGame.capture(b)
	b.gold = 0
	SaveGame.restore(b, data)
	check_eq(b.gold, 800, "funds come back with a save")


func test_village_and_chest_gold() -> void:
	await start_chapter(0)
	check_eq(b.gold, Campaign.START_GOLD, "a campaign battle starts from the campaign's funds")
	var village: Dictionary = b.map.object_at(Vector2i(5, 0))
	village.gold = 250
	var lord := unit_named("Lord")
	lord.set_cell(Vector2i(5, 0))
	await b.actions.do_visit(lord)
	check_eq(b.gold, Campaign.START_GOLD + 250, "a village's gold")
	# Winning the chapter keeps the funds (plus the chapter's reward).
	b.gold = 1234
	Campaign.finish_chapter(b)
	check_eq(Campaign.gold, 1234 + Chapters.DATA[Chapters.ORDER[0]].get("reward", 0), "carried to the next chapter")
	check(Campaign.load_save() and Campaign.gold == 1234 + Chapters.DATA[Chapters.ORDER[0]].get("reward", 0),
		"and saved")


func test_repair_costs_gold() -> void:
	await start_chapter(1)
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	var lord := Campaign.army_unit("Lord")
	var sword: Dictionary = lord.items[0]
	sword.uses = 23
	var price := Items.repair_cost(sword)
	Campaign.gold = price - 1
	prep._enter("repair")
	prep.index = 0
	prep._repair()
	check(sword.uses == 23 and Campaign.gold == price - 1, "not enough gold: no repair")
	Campaign.gold = price + 10
	prep._repair()
	check_eq(sword.uses, Weapons.max_uses(sword), "repaired")
	check_eq(Campaign.gold, 10, "for the price of its missing uses")
	prep.queue_free()


func test_prep_shop() -> void:
	await start_chapter(1)
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	check(prep.MENU.has("Shop"), "prep has a Shop")
	Campaign.gold = 500
	Campaign.convoy.clear()
	prep.column = 0
	prep._enter("shop")
	var stock := Campaign.shop_offers()
	prep.index = stock.map(func(e): return e.item).find("Cheap Sword")
	prep._shop()
	check_eq(prep.mode, "shop_who", "Z asks who gets it")
	check_eq(prep._recipients()[prep.index], "", "the convoy first")
	prep._buy_for()
	check_eq(Campaign.gold, 40, "buying costs its price")
	check(Campaign.convoy.size() == 1 and Campaign.convoy[0].name == "Cheap Sword", "into the convoy")
	check_eq(prep.mode, "shop", "back on the stock")
	prep._shop()
	check(prep.mode == "shop" and Campaign.convoy.size() == 1, "not without the gold")
	prep.column = 1
	prep.index = 0
	prep._shop()
	check_eq(Campaign.gold, 270, "selling pays half")
	check(Campaign.convoy.is_empty(), "and takes it from the convoy")
	Campaign.convoy.append({"name": "Old Letter", "kind": "key"})
	prep._shop()
	check_eq(Campaign.convoy.size(), 1, "items with no price can't be sold")
	check(Campaign.load_save() and Campaign.gold == 270, "saved at once")
	prep.queue_free()


func _shop_at(cell: Vector2i, stock: Array, keeper := {}) -> void:
	var objects: Array = b.map.objects.duplicate()
	objects.append({"type": "shop", "cell": cell, "stock": stock, "keeper": keeper})
	b.map.load_objects(objects, Objectives.of(Levels.get_level(Levels.selected)))


func test_map_shop() -> void:
	var lord := unit_named("Lord")
	var shop_cell := Vector2i(4, 2)
	_shop_at(shop_cell, ["Potion", "Masterwork Sword"])
	check(not b.map.lootable_objects().any(func(o): return o.type == "shop"), "enemies don't loot shops")
	b.gold = 500
	lord.set_cell(shop_cell)
	lord.items.assign([Items.make("Cheap Sword")])
	# Just looking doesn't use up the turn.
	await open_menu_in_place(lord)
	await pick("Shop")
	check_eq(b.state, Battle.State.SHOP, "the shop screen opens")
	check(b.ui.shop_window.visible, "over the map")
	b.input.shop.index = 1
	check(not b.input.shop.can_accept(), "what you can't afford can't be bought")
	await press(KEY_Z)
	check_eq(b.gold, 500, "and isn't")
	await press(KEY_X)
	check_eq(b.input.menus.context, "unit", "leaving without buying: back to the unit menu")
	check(not b.ui.shop_window.visible, "the screen closes")
	# Buying, then selling.
	await pick("Shop")
	await press(KEY_Z)
	check_eq(b.gold, 200, "bought")
	check(lord.items.any(func(it): return it.name == "Potion"), "into the unit's inventory")
	b.input.shop.index = 1
	b.input.shop._refresh()
	check(_window_texts().has("Masterwork Sword") and not _window_texts().has("vs Cheap Sword"), "a weapon's details")
	await press(KEY_C)
	check(_window_texts().has("vs Cheap Sword"), "C: against the sword it holds")
	await press(KEY_RIGHT)
	check_eq(b.input.shop.tab, 1, "Right: Sell")
	await press(KEY_Z)
	check_eq(b.gold, 430, "sold")
	check(not lord.items.any(func(it): return it.name == "Cheap Sword"), "out of its inventory")
	await press(KEY_X)
	check(lord.has_acted, "shopping ends the turn")


## Bargain (the Merchant's): 25% off in shops on the map, not in prep, not when selling.
func test_map_shop_bargain() -> void:
	var lord := unit_named("Lord")
	var shop_cell := Vector2i(4, 2)
	_shop_at(shop_cell, ["Potion"])
	b.gold = 1000
	lord.set_class("Merchant")
	lord.set_cell(shop_cell)
	lord.items.assign([Items.make("Cheap Sword")])
	var price := Items.cost("Potion")
	check(Skills.has(lord, "Bargain"), "a Merchant has Bargain")
	check_eq(Shop.buy_price("Potion", lord), price - price * 25 / 100, "it pays 25% less")
	check_eq(Shop.buy_price("Potion"), price, "the prep screen (no buyer) pays full price")
	await open_menu_in_place(lord)
	await pick("Shop")
	await press(KEY_Z)
	check_eq(b.gold, 1000 - Shop.buy_price("Potion", lord), "charged the Bargain price")
	await press(KEY_RIGHT)
	var sword: Dictionary = lord.items[0]
	await press(KEY_Z)
	check_eq(b.gold, 1000 - Shop.buy_price("Potion", lord) + Items.sell_price(sword), "selling pays as usual")
	await press(KEY_X)


## Inventory (the Merchant's): it and the army units next to it get Convoy on the map,
## which moves items between the unit and the convoy like the prep screen's Convoy.
func test_map_convoy() -> void:
	var players: Array = b.units_of(Unit.Team.PLAYER)
	var merchant: Unit = players[0]
	var ally: Unit = players[1]
	isolate([merchant, ally])
	merchant.set_class("Merchant")
	merchant.set_cell(Vector2i(3, 3))
	ally.set_cell(Vector2i(6, 6))
	var convoy_before := Campaign.convoy.duplicate()
	Campaign.active = true
	Campaign.convoy = [Items.make("Potion")]
	check(b.actions.can_use_convoy(merchant), "a Merchant can use the convoy")
	check(not b.actions.can_use_convoy(ally), "an ally far from it can't")
	ally.set_cell(Vector2i(4, 3))
	check(b.actions.can_use_convoy(ally), "one next to it can")
	ally.guest = true
	check(not b.actions.can_use_convoy(ally), "a guest can't")
	ally.guest = false
	Campaign.active = false
	check(not b.actions.can_use_convoy(merchant), "no convoy outside a campaign")
	Campaign.active = true
	ally.items.assign([Items.make("Cheap Sword")])
	await open_menu_in_place(ally)
	await pick("Convoy")
	check_eq(b.state, Battle.State.CONVOY, "the convoy screen opens")
	await press(KEY_Z)
	check(ally.items.is_empty() and Campaign.convoy.size() == 2, "its item goes into the convoy")
	check_eq(b.input.convoy.column, 1, "nothing left to give: the cursor moves to the convoy")
	await press(KEY_Z)
	check(ally.items.size() == 1 and Campaign.convoy.size() == 1, "and takes one back")
	await press(KEY_X)
	check_eq(b.input.menus.context, "unit", "back to the unit menu")
	check(not ally.has_acted, "using the convoy doesn't end the turn")
	b.ui.hide_menu()
	Campaign.active = false
	Campaign.convoy = convoy_before


func test_map_shop_limited_stock() -> void:
	var lord := unit_named("Lord")
	var shop_cell := Vector2i(4, 2)
	var level_objects: Array = Levels.get_level(Levels.selected).get("objects", [])
	_shop_at(shop_cell, [{"item": "Potion", "count": 1}, "Antidote"], {"name": "Hessa", "buy": "Hello, dear."})
	b.gold = 5000
	lord.set_cell(shop_cell)
	lord.items.assign([Items.make("Cheap Sword")])
	await open_menu_in_place(lord)
	await pick("Shop")
	var shop: Dictionary = b.map.object_at(shop_cell)
	await press(KEY_Z)
	check_eq(Shop.left(shop.stock[0]), 0, "a limited item counts down")
	check_eq(b.gold, 4700, "bought")
	await press(KEY_Z)
	check_eq(b.gold, 4700, "sold out: not again")
	check(b.input.shop.news.contains("sold out"), "the shop says so")
	check_eq(Shop.left(shop.stock[1]), -1, "an item with no count never runs out")
	check_eq(Levels.get_level(Levels.selected).get("objects", []), level_objects, "the level's own stock is untouched")
	var saved := SaveGame.capture(b, false)
	var stock: Array = saved.objects.filter(func(o): return o.get("type", "") == "shop")[0].stock
	check_eq(Shop.left(stock[0]), 0, "sold out in a suspend too")
	await press(KEY_X)


func test_shop_rules() -> void:
	check_eq(Shop.entries(["Potion", {"item": "Ether", "count": 2}]), [{"item": "Potion"}, {"item": "Ether", "count": 2}],
		"a stock as entries")
	var entry := {"item": "Ether", "count": 1}
	check_eq(Shop.buy_problem(entry, 0), "Not enough gold for Ether.", "too dear")
	Shop.take(entry)
	check(Shop.sold_out(entry) and Shop.buy_problem(entry, 9999) == "Ether is sold out.", "sold out")
	check_eq(Shop.keeper_line({}, "buy"), "What'll it be?", "a shop with no keeper")
	check_eq(Shop.keeper_line({"name": "Hessa", "buy": "Hello, dear."}, "buy"), "Hello, dear.", "a keeper's own line")
	check_eq(Shop.keeper_line({"name": "Hessa"}, "sell"), Shop.DEFAULT_LINES.sell, "and the default for the rest")
	var lord := unit_named("Lord")
	lord.items.assign([Items.make("Potion"), Items.make("Cheap Sword")])
	check_eq(Shop.compare_with(lord, Items.make("Masterwork Sword")).name, "Cheap Sword", "a sword beside the sword it holds")
	check(Shop.last_weapon(lord, 1), "selling its only sword leaves it unarmed")
	check(not Shop.last_weapon(lord, 0), "selling a Potion doesn't")
	lord.items.append(Items.make("Cheap Sword"))
	check(not Shop.last_weapon(lord, 1), "with a spare, it isn't its last")


func test_prep_shop_for_units() -> void:
	await start_chapter(1)
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	Campaign.gold = 5000
	Campaign.shop_stock = Shop.entries(["Cheap Sword", {"item": "Potion", "count": 1}])
	Campaign.shop_chapter = Campaign.chapter
	var lord_data := Campaign.army_unit("Lord")
	lord_data.items = [Items.make("Cheap Sword")]
	prep.column = 0
	prep._enter("shop")
	prep.index = 1
	prep._shop()
	prep.index = prep._recipients().find("Lord")
	prep._buy_for()
	check_eq(lord_data.items.map(func(it): return it.name), ["Cheap Sword", "Potion"], "bought for a unit")
	check_eq(Shop.left(Campaign.shop_offers()[1]), 0, "the last one")
	check_eq(prep.shop_for, "Lord", "the next purchase asks starting on the same unit")
	prep.index = 1
	prep._shop()
	check(prep.mode == "shop" and prep.message.contains("sold out"), "sold out")
	check(Campaign.load_save() and Shop.left(Campaign.shop_offers()[1]) == 0, "and saved so")
	lord_data = Campaign.army_unit("Lord")
	# Weapons: compared with a user's, Q/E for the next user.
	prep.index = 0
	prep._render()
	check(prep._users(prep._highlighted_item()).has("Lord"), "the Lord can use the sword")
	check_eq(prep._compared(prep._users(prep._highlighted_item())), prep._users(prep._highlighted_item())[0], "compared with the first user")
	# Selling from a unit.
	prep.column = 1
	prep._cycle_shop(1)
	check_eq(prep.sell_from, prep._army_names()[0], "Q/E: sell from a unit")
	prep.sell_from = "Lord"
	prep.index = 1
	prep._shop()
	check_eq(lord_data.items.map(func(it): return it.name), ["Cheap Sword"], "sold from the unit")
	prep.index = 0
	prep._render()
	check(Shop.last_weapon(prep._unit("Lord"), 0), "its last weapon is flagged")
	# A full unit can't take another.
	lord_data.items = [Items.make("Potion"), Items.make("Potion"), Items.make("Potion"), Items.make("Potion"), Items.make("Potion")]
	prep.column = 0
	prep.index = 0
	prep._render()
	prep._shop()
	prep.index = prep._recipients().find("Lord")
	var gold := Campaign.gold
	prep._buy_for()
	check(Campaign.gold == gold and prep.mode == "shop_who", "no room: no sale")
	prep._back()
	check_eq(prep.mode, "shop", "X: back to the stock")
	prep.queue_free()


func test_campaign_economy_data() -> void:
	for id in Chapters.ORDER:
		var ch: Dictionary = Chapters.DATA[id]
		check(ch.get("reward", 0) > 0, "%s has a reward" % id)
		for entry: Variant in Shop.stock_for(ch):
			check(Items.cost(Shop.item_of(entry)) > 0, "%s's shop: %s has a price" % [id, Shop.item_of(entry)])
		for o: Dictionary in ch.get("objects", []):
			if o.get("type", "") == "shop":
				for entry: Variant in o.get("stock", []):
					check(Items.cost(Shop.item_of(entry)) > 0, "%s's map shop: %s has a price" % [id, Shop.item_of(entry)])
	await start_chapter(2)
	var lord := unit_named("Lord")
	lord.set_cell(Vector2i(6, 7))
	await open_menu_in_place(lord)
	check(b.ui.menu_options.has("Shop"), "chapter 3 has a shop on the map")
	check_eq(unit_named("Bandit King", Unit.Team.ENEMY).gold, 2500, "and a Bandit King worth robbing")


# --- Ranches: shops that sell steeds ----------------------------------------------

func test_ranch_prices_and_stock() -> void:
	check_eq(Ranch.price(Mounts.generate("Rouncey", 1)), 1500, "a level 1 horse")
	check_eq(Ranch.price(Mounts.generate("Rouncey", 3)), 2250, "each level adds a quarter")
	check_eq(Ranch.price(Mounts.generate("Warg", 1)), 3000, "a variant unlisted goes by its family")
	var stock := Ranch.roll({"mounts": [{"species": "Pegasus", "name": "Clover", "level": 2, "price": 99, "skills": ["Loyal"]}],
		"random": {"species": ["Camel"], "levels": [2, 3], "count": 2}})
	check_eq(stock.size(), 3, "set by hand, and rolled")
	check_eq(stock[0].mount.name, "Clover", "a steed set by hand")
	check_eq(stock[0].price, 99, "its own price")
	check_eq(stock[0].mount.skills, ["Loyal"], "its own skills")
	check(stock[1].mount.species == "Camel" and stock[1].mount.level >= 2 and stock[1].mount.level <= 3, "rolled by the criteria")
	check_eq(Mounts.skills_of(stock[0].mount), ["Loyal", "Canto"], "a steed's skills include its species'")
	check_eq(Mounts.skills_of(Mounts.generate("Warg", 1, {"skills": ["Forester"]})), ["Forester", "Drag Back", "Fang"], "without repeats")
	check_eq(Ranch.roll({"random": {"species": ["Rouncey"], "count": [1, 1]}}).size(), 1, "a count can be a range")


## The texts on the map's shop/ranch screen.
func _window_texts() -> Array:
	return b.ui.shop_window.find_children("*", "Label", true, false).map(func(c): return str(c.text))


func _ranch_at(cell: Vector2i, spec: Dictionary) -> void:
	var objects: Array = b.map.objects.duplicate()
	objects.append(spec.merged({"type": "ranch", "cell": cell}))
	b.map.load_objects(objects, Objectives.of(Levels.get_level(Levels.selected)))


func test_map_ranch_preview_and_stable() -> void:
	Campaign.select("princess")
	await start_chapter(1)
	var lord := unit_named("Rosalind")
	var cell := lord.cell
	_ranch_at(cell, {"mounts": [{"species": "Pegasus", "name": "Clover", "gender": "female", "level": 2},
		{"species": "Rouncey", "name": "Dobbin", "gender": "male", "level": 9}], "keeper": {"name": "Bram", "buy": "They bite."}})
	check(not b.map.lootable_objects().any(func(o): return o.type == "ranch"), "enemies don't loot ranches")
	var offers: Array = b.map.object_at(cell).stock
	b.gold = offers[0].price
	await open_menu_in_place(lord)
	await pick("Ranch")
	check_eq(b.state, Battle.State.RANCH, "the ranch screen opens")
	var shown := _window_texts()
	for wanted: String in ["Bram", "They bite.", "Clover", "Dobbin", "Pegasus, female · Lv 2", str(int(offers[0].mount.stats.agi)), "MOV",
			"Skills"]:
		check(shown.has(wanted), "the screen shows %s" % wanted)
	check(shown.any(func(t): return t.begins_with("Canto: ")), "and the species' skills")
	b.input.ranch.index = 1
	check(not b.input.ranch.can_accept(), "a steed too dear can't be bought")
	# Backing out costs nothing.
	b.input.ranch.index = 0
	await press(KEY_Z)
	check_eq(b.input.ranch.step, "how", "it asks where the steed goes")
	await press(KEY_X)
	await press(KEY_X)
	check_eq(b.input.menus.context, "unit", "just looking: back to the unit menu")
	check(not b.ui.shop_window.visible, "the screen closes")
	check_eq(offers.size(), 2, "nothing bought")
	# To the stable, which gets it when the chapter is won, not before.
	await pick("Ranch")
	await press(KEY_Z)
	b.input.ranch.index = 1
	var stable_before := Campaign.stable.size()
	await press(KEY_Z)
	check_eq(b.gold, 0, "paid")
	check_eq(offers.size(), 1, "one of a kind: gone from the stock")
	check_eq(Campaign.stable.size(), stable_before, "not in the stable yet")
	check_eq(b.stable_arrivals.size(), 1, "on its way")
	check(_window_texts().has("Clover goes to the stable."), "the strip says so")
	# A suspend keeps it, and the sold steed stays sold.
	var data: Dictionary = SaveGame.capture(b, false)
	check_eq(data.stable_arrivals[0].name, "Clover", "saved with the battle")
	check_eq(data.objects.filter(func(o): return o.type == "ranch")[0].stock.size(), 1, "and so is the stock")
	b.stable_arrivals.clear()
	b.stable_arrivals.assign(data.stable_arrivals)
	await press(KEY_X)
	check(lord.has_acted, "buying ends the turn")
	b.battle_result = "victory"
	Campaign.finish_chapter(b)
	check(Campaign.stable.any(func(m): return m.name == "Clover"), "the stable has it after the chapter")
	Levels.selected = "river_crossing"

func test_map_ranch_ride() -> void:
	Campaign.select("princess")
	await start_chapter(1)
	var rider := Unit.create("Buyer", Unit.Team.PLAYER, Vector2i(1, 1), {"class": "Swordsman", "gender": "male",
		"items": ["Cheap Sword"], "hp": 20, "str": 6, "dex": 6, "agi": 6, "lck": 0, "def": 3, "mov": 5})
	b.units_root.add_child(rider)
	_ranch_at(rider.cell, {"mounts": [{"species": "Rouncey", "name": "Dobbin", "gender": "male", "level": 1},
		{"species": "Rouncey", "name": "Bess", "gender": "female", "level": 1},
		{"species": "Pegasus", "name": "Clover", "gender": "female", "level": 1}]})
	var offers: Array = b.map.object_at(rider.cell).stock
	b.gold = 10000
	var ranch: BattleRanch = b.input.ranch
	check(Ranch.ride_problem(rider, offers[2].mount) != "", "a pegasus refuses him")
	await open_menu_in_place(rider)
	await pick("Ranch")
	ranch.index = 2
	ranch._refresh()
	check(_window_texts().has(Ranch.ride_problem(rider, offers[2].mount)), "the record says why he can't ride it")
	await press(KEY_Z)
	check_eq(ranch.step, "how", "Clover: where does it go?")
	check(ranch._rows()[0][2] != "" and ranch.index == 1, "Ride greyed: it starts on the stable")
	check_eq(ranch._rows()[0][2], Ranch.ride_problem(rider, offers[2].mount), "and knows why")
	await press(KEY_X)
	check(ranch.step == "list" and ranch.index == 2, "X: back on the same steed")
	# Riding.
	ranch.index = 0
	await press(KEY_Z)
	await press(KEY_Z)
	check_eq(rider.mount.name, "Dobbin", "bought and ridden")
	check(_window_texts().has("Buyer rides Dobbin."), "the strip says so")
	# C: the next steed against the one he rides.
	ranch.index = 0
	await press(KEY_C)
	var shown := _window_texts()
	check(shown.has("vs Dobbin") and shown.has("Rides"), "C compares Bess with Dobbin")
	await press(KEY_C)
	check(_window_texts().has("Skills"), "C again: the record")
	await press(KEY_X)
	check(not rider.has_acted, "its new steed's Canto offers the MOV it has left")
	b.input.finish_action(true)
	check(rider.has_acted, "and then its turn is over")
	rider.mount = {}
	rider.set_class("Swordsman")
	offers = b.map.object_at(rider.cell).stock
	offers.push_front({"mount": Mounts.generate("Rouncey", 1, {"name": "Dobbin"}), "price": 1500})
	b.actions.buy_steed(rider, offers[0], rider.mount_options("Rouncey")[0])
	check_eq(rider.mount.name, "Dobbin", "rides what it bought")
	check_eq(rider.unit_class, "Gallant", "as the mounted class")
	check(rider.tags.has("horse"), "with the horse's tags")
	check(b.stable_arrivals.is_empty(), "nothing for the stable")
	b.actions.buy_steed(rider, offers[0], rider.mount_options("Rouncey")[0])
	check_eq(rider.mount.name, "Bess", "a second purchase swaps it")
	check_eq(b.stable_arrivals.map(func(m): return m.name), ["Dobbin"], "and the old one goes to the stable")
	check(Skills.of(rider).has("Canto"), "the steed's skills apply")
	Levels.selected = "river_crossing"

func test_map_ranch_guest_and_no_campaign() -> void:
	var cell := Vector2i(2, 2)
	var u := Unit.create("Visitor", Unit.Team.PLAYER, cell, {"class": "Swordsman", "gender": "male", "items": ["Cheap Sword"],
		"hp": 20, "str": 6, "dex": 6, "agi": 6, "lck": 0, "def": 3, "mov": 5})
	b.units_root.add_child(u)
	var horse := Mounts.generate("Rouncey", 1)
	check(not Campaign.active, "a test map has no stable")
	check(Ranch.stable_problem() != "", "so a steed can't be sent there")
	check_eq(Ranch.ride_problem(u, horse), "", "but it can be ridden")
	u.mount_up(Mounts.generate("Rouncey", 1))
	check(Ranch.ride_problem(u, horse) != "", "unless that would lose the mount it rides")
	u.dismount()
	u.guest = true
	check(Ranch.ride_problem(u, horse) != "", "a guest can't keep a steed")


func test_prep_ranch() -> void:
	Campaign.select("princess")
	await start_chapter(5)
	check(Campaign.ranch_offers().is_empty(), "no Ranch before Brightwater")
	await start_chapter(6)
	var stocked: Dictionary = b.map.objects.filter(func(o): return o.type == "ranch")[0]
	check_eq(stocked.stock.map(func(o): return o.mount.species), ["Pegasus", "Cob", "Courser", "Destrier", "Donkey"],
		"Brightwater sells on the map: a pegasus and four steeds")
	var prep: Control = load("res://scenes/prep.tscn").instantiate()
	root.add_child(prep)
	await process_frame
	check(prep.MENU.has("Ranch"), "prep has a Ranch")
	var first: Array = Campaign.ranch_offers()
	check(first.size() >= 1 and first.size() <= 2, "a horse or two")
	check(first.all(func(o): return o.mount.species == "Rouncey" and o.mount.level == 1), "level 1 horses")
	check_eq(Campaign.ranch_offers(), first, "the same steeds every time it's asked")
	check(Campaign.load_save() and Campaign.ranch_stock == first, "and they're saved, so reloading can't reroll them")
	first = Campaign.ranch_offers()
	var offer: Dictionary = first[0]
	var count := first.size()
	Campaign.gold = offer.price - 1
	prep._enter("ranch")
	prep._render()
	var shown: Array = prep._view.find_children("*", "Label", true, false).map(func(c): return str(c.text))
	for wanted: String in [offer.mount.name, "MOV", "Skills", "%sG" % PrepUi.thousands(offer.price)]:
		check(shown.has(wanted), "the Ranch shows %s" % wanted)
	prep._pick_steed()
	check(prep.mode == "ranch" and Campaign.ranch_stock.size() == count, "not without the gold")
	Campaign.gold = offer.price
	var stable_before := Campaign.stable.size()
	prep.index = 0
	prep._pick_steed()
	check_eq(prep.mode, "ranch_who", "Z asks who rides it")
	check_eq(prep._ranch_riders()[0], "", "the stable first")
	prep._back()
	check(prep.mode == "ranch" and Campaign.gold == offer.price, "X: nothing bought")
	prep._pick_steed()
	prep._buy_steed()
	check_eq(Campaign.gold, 0, "paid")
	check_eq(Campaign.ranch_stock.size(), count - 1, "one of a kind")
	check_eq(Campaign.stable.size(), stable_before + 1, "in the stable")
	check_eq(prep.mode, "ranch", "back at the Ranch")
	# For a rider: a steed someone can ride, compared (C) with what it rides.
	Campaign.ranch_stock.append({"mount": Mounts.generate("Rouncey", 1, {"name": "Trot"}), "price": 10})
	Campaign.gold = 10
	prep.index = Campaign.ranch_stock.size() - 1
	prep._pick_steed()
	var riders: Array = prep._ranch_riders()
	var able: Array = riders.filter(func(n: String) -> bool: return n != "" and Campaign.ride_problem(n, Campaign.ranch_stock[-1].mount) == "")
	check(not able.is_empty(), "someone can ride a horse")
	prep.index = riders.find(able[0])
	prep.comparing = true
	prep._render()
	check(prep._view.find_children("*", "Label", true, false).any(func(c): return str(c.text) in ["on foot now", "Rides"]),
		"C: against what that unit rides")
	prep._buy_steed()
	if prep.mode == "stable_class":
		prep._accept()
	check_eq(Campaign.army_unit(able[0]).mount.get("name", ""), "Trot", "bought and ridden")
	check_eq(prep.mode, "ranch", "back at the Ranch")
	# On to a new chapter's stock: a chapter's "ranch" lasts.
	Campaign.chapter += 1
	var sold: Array = Campaign.ranch_stock.duplicate()
	var next: Array = Campaign.ranch_offers()
	check_eq(Campaign.ranch_chapter, Campaign.chapter, "rolled for that chapter")
	check(next.size() >= 1 and not next.any(func(o): return sold.has(o)), "with new steeds")
	prep.queue_free()
	Levels.selected = "river_crossing"


func test_map_ranch_survives_a_suspend() -> void:
	var u := Unit.create("Buyer", Unit.Team.PLAYER, Vector2i(1, 1), {"class": "Swordsman", "gender": "male",
		"items": ["Cheap Sword"], "hp": 20, "str": 6, "dex": 6, "agi": 6, "lck": 0, "def": 3, "mov": 5})
	b.units_root.add_child(u)
	_ranch_at(u.cell, {"mounts": [{"species": "Rouncey", "name": "Dobbin", "level": 2}, {"species": "Rouncey", "name": "Bess", "level": 1},
		{"species": "Camel", "name": "Sable", "level": 1}], "random": {"species": ["Rouncey"], "count": 1}})
	var rolled: String = b.map.object_at(u.cell).stock[3].mount.name
	b.gold = 9000
	var stock: Array = b.map.object_at(u.cell).stock
	var paid: int = stock[0].price + stock[1].price
	b.actions.buy_steed(u, stock[0], u.mount_options("Rouncey")[0])
	b.actions.buy_steed(u, stock[0])
	check_eq(b.stable_arrivals.size(), 1, "one on its way to the stable")
	var before := SaveGame.capture(b)
	SaveGame.write_suspend(b)
	Levels.resume = true
	b.queue_free()
	await process_frame
	await _fresh_battle()
	check_eq(var_to_str(SaveGame.capture(b)), var_to_str(before), "resumed battle captures identically")
	check_eq(b.gold, 9000 - paid, "the gold stays spent")
	var back := unit_named("Buyer")
	check_eq(back.mount.name, "Dobbin", "the ridden steed came along")
	check_eq(b.stable_arrivals[0].name, "Bess", "the steed for the stable is still on its way")
	var left: Array = b.map.object_at(back.cell).stock
	check_eq(left.size(), 2, "sold steeds stay sold")
	check_eq(left[1].mount.name, rolled, "the rolled steed isn't rerolled")
	SaveGame.delete_suspend()
