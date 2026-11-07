class_name BattleMenus
extends RefCounted
## The command menus (part of BattleInput, as `input.menus`): the map menu, the
## unit menu and the menus it opens (weapons, magic, items and each item's submenu,
## repair, steal, unload, rewind), and the confirmation prompts. Picking an entry opens the next menu,
## starts targeting (input.targeting) or runs the action (BattleActions).

var input: BattleInput
var battle: Battle:
	get: return input.battle
var selected: Unit:
	get: return input.selected

## Which menu is open ("map", "unit", "attack", "items"...): decides what accept and cancel do.
var context := ""
## Inventory indices behind each entry of the attack weapon menu.
var weapon_choices: Array[int] = []
## Spell names behind each entry of the magic menu.
var spell_choices: Array[String] = []
## Repair Kit: its inventory index, and the weapon indices behind the Repair menu's entries.
var repair_kit := -1
var repair_choices: Array[int] = []
## Steal: the foe picked, and the item indices behind the Steal menu's entries.
var steal_target: Unit
var steal_choices: Array[int] = []
## Items menu: the inventory index of the item whose submenu is open.
var item_index := -1
## Passengers behind the Unload menu's entries.
var passenger_choices: Array[Unit] = []
## Shop on the map: the item names behind the Buy menu's entries, and whether the
## unit bought or sold anything this visit (then leaving ends its turn).
var shop_stock: Array = []
var shop_used := false
## A ranch here: its offers (see Ranch), and the one being bought.
var ranch_stock: Array = []
var ranch_offer := {}


func _init(owner: BattleInput) -> void:
	input = owner


## `disabled`: entries shown greyed out, which can't be picked (index -> why).
func open(menu: String, options: Array[String], title := "", disabled := {}) -> void:
	# Leaving a menu that showed ranges for one that doesn't: the map clears.
	if RANGE_MENUS.has(context) and not RANGE_MENUS.has(menu):
		battle.map.clear_ranges()
	context = menu
	battle.ui.menu_highlight = _preview_range if RANGE_MENUS.has(menu) and selected else Callable()
	var at := selected.cell if selected else battle.cursor.cell
	if menu not in ["items", "item", "discard"]:
		battle.ui.hide_items()
	# The rewind menu previews each turn's board.
	battle.ui.menu_board = _rewind_board if menu == "rewind" else Callable()
	# A ranch previews the highlighted steed, and the one being bought after that.
	battle.ui.menu_steed = _steed_preview if menu in ["ranch", "ranch_how", "ranch_class"] else Callable()
	battle.ui.show_menu(options, at, title, disabled)
	# The items: the Items list in place of the menu, kept up (on that item) while
	# the item's commands are open.
	if menu == "items":
		battle.ui.show_items(selected, at)
	elif menu in ["item", "discard"]:
		battle.ui.show_items(selected, at, item_index)
	battle.state = Battle.State.MENU


## Menus that show the highlighted action's range on the map (show_action_ranges).
const RANGE_MENUS: Array[String] = ["unit", "attack", "break", "magic"]


## The highlighted entry's range, as GBA Fire Emblem shows it: Attack and Break the
## unit's weapons, Magic its spells, a racial attack its own; in the weapon and spell
## lists, the highlighted one's. Other entries show none.
func _preview_range(index: int) -> void:
	var ranges := {}
	match context:
		"unit":
			var option: String = battle.ui.menu_options[index]
			if option in ["Attack", "Break"]:
				ranges = {"attack": selected.weapon_ranges()}
			elif option == "Magic":
				ranges = input.spell_reach(selected, battle.actions.castable_spells(selected))
			elif Skills.abilities(selected).has(option):
				ranges = input.spell_reach(selected, [option])
		"attack", "break":
			ranges = input.weapon_reach(selected, selected.items[weapon_choices[index]])
		"magic":
			ranges = input.spell_reach(selected, [spell_choices[index]])
	if ranges.is_empty():
		battle.map.clear_ranges()
	else:
		input.show_action_ranges(selected, ranges)


func open_unit_menu() -> void:
	var options: Array[String] = []
	if selected.bonus_only != "":
		options.assign([selected.bonus_only, "Wait"])  # i18n
		open("unit", options)
		return
	var objective := Objectives.of(Levels.get_level(Levels.selected))
	if Objectives.can_seize(objective, selected):
		options.append("Seize")  # i18n
	if Objectives.can_escape(objective, selected):
		options.append("Escape")  # i18n
	var here := battle.map.object_at(selected.cell)
	if here.get("type", "") == "village" and here.state == "intact":
		options.append("Visit")  # i18n
		if battle.actions.can_loot(selected):
			options.append("Loot")  # i18n
	if here.get("type", "") == "chest" and here.state == "intact" \
			and (battle.actions.can_open_chest(selected) or battle.actions.can_loot(selected)):
		options.append("Open")  # i18n
	if here.get("type", "") == "shop":
		options.append("Shop")  # i18n
	if here.get("type", "") == "ranch" and not here.stock.is_empty():
		options.append("Ranch")  # i18n
	if not battle.actions.adjacent_doors(selected).is_empty() and battle.actions.can_open_chest(selected):
		options.append("Open Door")  # i18n
	if battle.actions.can_attack_any(selected):
		options.append("Attack")  # i18n
	if not battle.actions.breakable_in_reach(selected).is_empty():
		options.append("Break")  # i18n
	if not battle.actions.castable_spells(selected).is_empty():
		options.append("Magic")  # i18n
	for ability in Skills.abilities(selected):
		if selected.can_use_magic() and Spells.has_targets(selected, ability, battle.units(), battle.map):
			options.append(ability)
	if not battle.actions.dance_targets(selected).is_empty():
		options.append("Dance")  # i18n
	if not battle.actions.inspire_targets(selected).is_empty():
		options.append("Inspire")  # i18n
	if not battle.actions.steal_targets(selected).is_empty():
		options.append("Steal")  # i18n
	if not battle.events.talk_targets(selected).is_empty():
		options.append("Talk")  # i18n
	if not battle.actions.trade_partners(selected).is_empty():
		options.append("Trade")  # i18n
	if not battle.actions.shove_targets(selected).is_empty():
		options.append("Shove")  # i18n
	if not battle.actions.drag_back_targets(selected).is_empty():
		options.append("Drag Back")  # i18n
	if not battle.actions.rescue_targets(selected).is_empty():
		options.append("Rescue")  # i18n
	if not battle.actions.drop_cells_for(selected).is_empty():
		options.append("Drop")  # i18n
	if not battle.actions.give_targets(selected).is_empty():
		options.append("Give")  # i18n
	if not battle.actions.take_targets(selected).is_empty():
		options.append("Take")  # i18n
	if not battle.actions.board_targets(selected).is_empty():
		options.append("Board")  # i18n
	if not battle.actions.unloadable(selected).is_empty():
		options.append("Unload")  # i18n
	if not selected.items.is_empty():
		options.append("Items")  # i18n
	options.append("Wait")  # i18n
	open("unit", options)


## After a Canto move: only Wait, and X takes the move back.
func open_canto_menu() -> void:
	var options: Array[String] = ["Wait"]  # i18n
	open("canto", options)


## Weapon choice for Attack: only weapons that can reach an enemy are listed.
func open_attack_menu() -> void:
	var options: Array[String] = []
	weapon_choices = []
	for i in selected.items.size():
		if selected.can_wield(selected.items[i]) and not battle.actions.enemies_in_range(selected, selected.items[i]).is_empty():
			options.append(Items.label(selected.items[i]))
			weapon_choices.append(i)
	open("attack", options)


## Break: pick a weapon that reaches a breakable tile, then the tile.
func open_break_menu() -> void:
	var options: Array[String] = []
	weapon_choices = []
	for i in selected.items.size():
		var it := selected.items[i]
		if Items.is_weapon(it) and selected.can_wield(it) and not battle.actions.breakable_cells(selected, it).is_empty():
			options.append(Items.label(it))
			weapon_choices.append(i)
	open("break", options)


func open_magic_menu() -> void:
	spell_choices = battle.actions.castable_spells(selected)
	var options: Array[String] = []
	for s in spell_choices:
		options.append("%s  %dMP" % [s, Spells.cost(selected, s)])
	open("magic", options)


## Inventory view: picking an item opens its submenu (open_item_menu). Weapons the
## unit's class can't wield are marked (x). `index` is the entry to start on.
func open_items_menu(index := 0) -> void:
	var options: Array[String] = []
	var equipped := selected.equipped_index()
	for i in selected.items.size():
		var item := selected.items[i]
		var mark := ""
		if i == equipped:
			mark = "  " + tr("(E)")
		elif Items.is_weapon(item) and not selected.can_wield(item):
			mark = "  " + tr("(x)")
		options.append(Items.label(item) + mark)
	open("items", options)
	battle.ui.menu_select(clampi(index, 0, options.size() - 1))


## What can be done with the item at `index`, GBA-style: only what applies is listed.
## Equipping doesn't end the turn; using does; discarding commits the move.
func open_item_menu(index: int) -> void:
	item_index = index
	var item := selected.items[index]
	var options: Array[String] = []
	if selected.can_wield(item) and index != selected.equipped_index():
		options.append("Equip")  # i18n
	var disabled := {}
	if not Items.is_weapon(item) and Items.can_use(selected, item):
		options.append("Use")  # i18n
		# A scroll whose skill can't go with one the unit has (Inseparable and Loyal).
		if item.get("kind", "") == "scroll" and Skills.excluded(selected, item.skill):
			disabled[options.size() - 1] = tr("Can't be learned alongside a skill it has")
	options.append("Discard")  # i18n
	open("item", options, "", disabled)  # the Items list keeps the item highlighted above


func _confirm_discard() -> void:
	var options: Array[String] = ["Cancel", "Discard"]  # i18n
	open("discard", options, tr("Discard {item}?").format({"item": Items.label(selected.items[item_index])}))


## Map menu > Rewind: pick an earlier turn start (this turn's included), newest first.
func open_rewind_menu() -> void:
	var options: Array[String] = []
	for i in range(battle.turn_history.size() - 1, -1, -1):
		options.append(tr("Turn %d") % battle.turn_history[i].turn)
	var uses := tr("unlimited") if battle.rewinds_left < 0 else tr("%d left") % battle.rewinds_left
	# This turn's start, while nothing has happened yet, would only spend a use.
	var disabled := {0: tr("Nothing to undo this turn yet")} if battle.phases.turn_untouched() else {}
	open("rewind", options, tr("Rewind to the start of ({uses}):").format({"uses": uses}), disabled)
	if not disabled.is_empty() and options.size() > 1:
		battle.ui.menu_select(1)


## Rewind entry `index` (newest turn first): its caption and the board at its start.
func _rewind_board(index: int) -> Array:
	var snapshot: Dictionary = battle.turn_history[battle.turn_history.size() - 1 - index]
	var caption: String = battle.ui.menu_disabled.get(index, tr("Turn %d, at its start") % snapshot.turn)
	return [caption, Minimap.board_from_save(snapshot)]


## Which weapon the Repair Kit at `kit` should restore.
func open_repair_menu(kit: int) -> void:
	repair_kit = kit
	repair_choices = battle.actions.repairable_weapons(selected)
	var options: Array[String] = []
	for i in repair_choices:
		var w := selected.items[i]
		options.append("%s  %d/%d" % [w.name, w.uses, Weapons.max_uses(w)])
	open("repair", options, tr("Repair which weapon?"))


## Which item to take from `foe`.
func open_steal_menu(foe: Unit) -> void:
	steal_target = foe
	steal_choices = battle.actions.stealable_items(foe)
	var options: Array[String] = []
	for i in steal_choices:
		options.append(Items.label(foe.items[i]))
	if foe.gold > 0:
		steal_choices.append(-1)
		options.append(tr("%d gold") % foe.gold)
	battle.map.clear_ranges()
	battle.cursor.cell = selected.cell
	open("steal", options, tr("Steal from {unit}").format({"unit": foe.unit_name}))


## Picks which passenger to unload (skipped when there's only one).
func open_unload_menu() -> void:
	passenger_choices = battle.actions.unloadable(selected)
	if passenger_choices.size() == 1:
		input.targeting.start_unload(passenger_choices[0])
		return
	var options: Array[String] = []
	for p in passenger_choices:
		options.append(p.unit_name)
	open("unload", options)


func accept() -> void:
	var targeting := input.targeting
	match context:
		"end_turn":
			if battle.ui.menu_choice() == "End Turn":
				battle.phases.end_player_phase()
			else:
				input.browse()
		"restart":
			match battle.ui.menu_choice():
				"Restart":
					input.get_tree().reload_current_scene()
				"Back to Prep":
					# As after a loss: the army as it was before the chapter.
					battle.phases.discard_suspend()
					Campaign.load_save()
					input.get_tree().change_scene_to_file(BattlePhases.PREP_SCENE)
				_:
					input.browse()
		"quit":
			if battle.ui.menu_choice() == "Quit":
				var scene := MenuScreen.CAMPAIGN_SCENE if Campaign.active else MenuScreen.LEVEL_SELECT_SCENE
				Campaign.active = false
				input.get_tree().change_scene_to_file(scene)
			else:
				input.browse()
		"map":
			match battle.ui.menu_choice():
				"End Turn":
					input.confirm_end_turn()
				"Units":
					input.open_unit_list()
				"Objective":
					input.open_objective()
				"Options":
					battle.state = Battle.State.OPTIONS
					battle.ui.options_screen.open()
				"Rewind":
					open_rewind_menu()
				"Suspend":
					battle.phases.suspend()
				"Restart":
					var options: Array[String] = ["Cancel", "Restart"]  # i18n
					var ask := tr("Restart this map?")
					if Campaign.active and not Campaign.skips_prep():
						# Or back to the prep screen, to change who fights and what they carry.
						options.append("Back to Prep")  # i18n
						ask = tr("Restart this map from turn 1, or go back to the preparations?")
					open("restart", options, ask)
				"Quit":
					var options: Array[String] = ["Cancel", "Quit"]  # i18n
					var note := tr("You can resume from the start of this turn.") if Settings.value("auto_save") \
						else tr("Progress on this map is lost.")
					var question := tr("Quit to the campaign menu?") if Campaign.active else tr("Quit to the level select?")
					open("quit", options, question + "\n" + note)
		"formation":
			match battle.ui.menu_choice():
				"Fight!":
					input.formation.end()
					battle.begin()
				"Units":
					input.open_unit_list()
				"Objective":
					input.open_objective()
				"Options":
					battle.state = Battle.State.OPTIONS
					battle.ui.options_screen.open()
				"Back to Prep":
					input.formation.leave()
		"unit":
			match battle.ui.menu_choice():
				"Seize":
					_act(battle.actions.do_seize.bind(selected))
				"Escape":
					_act(battle.actions.do_escape.bind(selected))
				"Visit":
					_act(battle.actions.do_visit.bind(selected))
				"Loot":
					_act(battle.actions.do_loot.bind(selected))
				"Open":
					input.last_action = "open"
					_act(battle.actions.do_open.bind(selected))
				"Shop":
					shop_used = false
					open_shop_menu()
				"Ranch":
					shop_used = false
					open_ranch()
				"Attack":
					open_attack_menu()
				"Break":
					open_break_menu()
				"Open Door":
					targeting.start_cells("door", battle.actions.adjacent_doors(selected))
				"Magic":
					open_magic_menu()
				"Dance":
					targeting.start_units("dance", battle.actions.dance_targets(selected))
				"Inspire":
					targeting.start_units("inspire", [selected])
				"Board":
					targeting.start_units("board", battle.actions.board_targets(selected))
				"Unload":
					open_unload_menu()
				"Trade":
					targeting.start_units("trade", battle.actions.trade_partners(selected))
				"Steal":
					targeting.start_units("steal", battle.actions.steal_targets(selected))
				"Talk":
					targeting.start_units("talk", battle.events.talk_targets(selected))
				"Shove":
					targeting.start_units("shove", battle.actions.shove_targets(selected))
				"Drag Back":
					targeting.start_units("drag_back", battle.actions.drag_back_targets(selected))
				"Rescue":
					targeting.start_units("rescue", battle.actions.rescue_targets(selected))
				"Drop":
					targeting.start_cells("drop", battle.actions.drop_cells_for(selected))
				"Give":
					targeting.start_units("give", battle.actions.give_targets(selected))
				"Take":
					targeting.start_units("take", battle.actions.take_targets(selected))
				"Items":
					open_items_menu()
				"Wait":
					# Waiting without having acted is resting (Skills "rest").
					if input.last_action == "" and selected.bonus_only == "":
						battle.actions.rest(selected)
					input.finish_action(true)
				var choice:
					if Skills.abilities(selected).has(choice):
						targeting.start_ability(choice)
		"canto":
			input.finish_action(true)
		"shop":
			if battle.ui.menu_choice() == "Buy":
				open_shop_buy()
			else:
				open_shop_sell()
		"shop_buy":
			_buy(shop_stock[battle.ui.menu_index])
		"shop_sell":
			_sell(battle.ui.menu_index)
		"ranch":
			ranch_offer = ranch_stock[battle.ui.menu_index]
			_open_ranch_how()
		"ranch_how":
			if battle.ui.menu_index == 1:
				_buy_steed()
			else:
				var options: Array[String] = []
				options.assign(selected.mount_options(ranch_offer.mount.species))
				if options.size() > 1:
					open("ranch_class", options, tr("Ride as:"))
				else:
					_buy_steed(options[0])
		"ranch_class":
			_buy_steed(battle.ui.menu_choice())
		"attack":
			selected.equip(weapon_choices[battle.ui.menu_index])
			targeting.start_units("attack", battle.actions.enemies_in_range(selected, selected.weapon))
		"break":
			selected.equip(weapon_choices[battle.ui.menu_index])
			targeting.start_cells("break", battle.actions.breakable_cells(selected, selected.weapon))
		"magic":
			targeting.start_spell(spell_choices[battle.ui.menu_index])
		"unload":
			targeting.start_unload(passenger_choices[battle.ui.menu_index])
		"steal":
			input.last_action = "steal"
			_act(battle.actions.do_steal.bind(selected, steal_target, steal_choices[battle.ui.menu_index]))
		"repair":
			_act(battle.actions.repair_weapon.bind(selected, repair_kit, repair_choices[battle.ui.menu_index]))
		"rewind":
			# Newest turn first.
			battle.phases.rewind_to(battle.turn_history.size() - 1 - battle.ui.menu_index)
		"items":
			open_item_menu(battle.ui.menu_index)
		"item":
			var item := selected.items[item_index]
			match battle.ui.menu_choice():
				"Equip":
					selected.equip(item_index)
					open_items_menu(selected.items.find(item))
				"Use":
					if item.get("kind", "") in ["scroll", "spellbook"]:
						_read_scroll(item_index)
					elif item.get("kind", "") == "repair":
						open_repair_menu(item_index)
					else:
						_act(_use_item.bind(item_index))
				"Discard":
					_confirm_discard()
		"discard":
			if battle.ui.menu_choice() == "Discard":
				var item := selected.items[item_index]
				selected.items.remove_at(item_index)
				selected.popup(tr("Discarded {item}").format({"item": item.name}), Color.LIGHT_GRAY)
				# Like trading, discarding can't be taken back, so the move can't either.
				input.move_committed = true
				if selected.items.is_empty():
					open_unit_menu()
				else:
					open_items_menu(item_index)
			else:
				open_item_menu(item_index)


func cancel() -> void:
	match context:
		"map", "end_turn", "restart", "quit", "rewind", "formation":
			input.browse()
		"unit":
			if input.move_committed:
				# Trading commits the move, as in GBA FE (and so do Talk and unloading a
				# ship). With Canto, backing out goes straight to the Canto move.
				if not input.start_canto():
					open_unit_menu()
				return
			input.undo_move()
		"canto":
			if input.move_committed:
				open_canto_menu()
				return
			input.undo_move()
		"attack", "magic", "items", "unload", "break":
			open_unit_menu()
		"item":
			open_items_menu(item_index)
		"discard":
			open_item_menu(item_index)
		"shop":
			# Buying or selling ends the turn; just looking doesn't.
			if shop_used:
				input.finish_action()
			else:
				open_unit_menu()
		"shop_buy", "shop_sell":
			open_shop_menu()
		"ranch":
			# As in a shop: buying ends the turn, just looking doesn't.
			if shop_used:
				input.finish_action()
			else:
				open_unit_menu()
		"ranch_how":
			open_ranch(ranch_stock.find(ranch_offer))
		"ranch_class":
			_open_ranch_how()
		"steal":
			input.targeting.start_units("steal", battle.actions.steal_targets(selected))
		"repair":
			open_item_menu(repair_kit)


# --- Ranch on the map (see Ranch) -----------------------------------------------

## The steeds for sale, each previewed beside the list; `at`: the entry to start on.
## With none left (the last was just bought), the unit's turn is over.
func open_ranch(at := 0) -> void:
	ranch_stock = battle.map.object_at(selected.cell).stock
	if ranch_stock.is_empty():
		input.finish_action()
		return
	var options: Array[String] = []
	var disabled := {}
	for i in ranch_stock.size():
		options.append(Ranch.label(ranch_stock[i]))
		if ranch_stock[i].price > battle.gold:
			disabled[i] = tr("Not enough gold")
	open("ranch", options, tr("Ranch  Gold %d") % battle.gold, disabled)
	battle.ui.menu_select(at)


## Whether the steed being bought goes under this unit or to the stable.
func _open_ranch_how() -> void:
	var options: Array[String] = ["Ride", "Send to Stable"]  # i18n
	var disabled := {}
	var cant_ride := Ranch.ride_problem(selected, ranch_offer.mount)
	if cant_ride != "":
		disabled[0] = cant_ride
	if Ranch.stable_problem() != "":
		disabled[1] = Ranch.stable_problem()
	open("ranch_how", options, tr("Buy {mount}?").format({"mount": ranch_offer.mount.name}), disabled)
	if disabled.has(0) and not disabled.has(1):
		battle.ui.menu_select(1)


## The offer the preview shows: the one being bought, else the highlighted one.
func _steed_preview(index: int) -> Dictionary:
	return ranch_stock[index] if context == "ranch" else ranch_offer


## `pick`: the class to ride as; "" sends it to the stable.
func _buy_steed(pick := "") -> void:
	var m: Dictionary = ranch_offer.mount
	battle.actions.buy_steed(selected, ranch_offer, pick)
	var text := tr("{unit} rides {mount}") if pick != "" else tr("{mount} to stable")
	selected.popup(text.format({"unit": selected.unit_name, "mount": m.name}), Color.GOLD)
	shop_used = true
	input.move_committed = true
	open_ranch()


# --- Shop on the map (see Shop) -------------------------------------------------

func open_shop_menu() -> void:
	var options: Array[String] = ["Buy", "Sell"]  # i18n
	open("shop", options, tr("Shop  Gold %d") % battle.gold)


func open_shop_buy() -> void:
	shop_stock = battle.map.object_at(selected.cell).get("stock", [])
	var options: Array[String] = []
	for item_name: String in shop_stock:
		options.append(Shop.buy_label(item_name, battle.gold))
	if options.is_empty():
		open_shop_menu()
		return
	open("shop_buy", options, tr("Buy  Gold %d") % battle.gold)


func open_shop_sell() -> void:
	var options: Array[String] = []
	for item in selected.items:
		options.append(Shop.sell_label(item))
	if options.is_empty():
		open_shop_menu()
		return
	open("shop_sell", options, tr("Sell  Gold %d") % battle.gold)


## Into the unit's inventory, or the campaign's convoy when it's full.
func _buy(item_name: String) -> void:
	var full := selected.items.size() >= Unit.MAX_ITEMS
	if not Shop.can_afford(item_name, battle.gold):
		selected.popup(tr("Not enough gold"), Color.LIGHT_GRAY)
	elif full and not Campaign.active:
		selected.popup(tr("No room"), Color.LIGHT_GRAY)
	else:
		battle.gold -= Items.cost(item_name)
		selected.popup(battle.actions.give_item(selected, item_name), Color.GOLD)
		shop_used = true
		input.move_committed = true
	open_shop_buy()


func _sell(index: int) -> void:
	var price := Items.sell_price(selected.items[index])
	if price <= 0:
		selected.popup(tr("Can't sell"), Color.LIGHT_GRAY)
	else:
		battle.gold += price
		selected.items.remove_at(index)
		selected.popup(tr("+%d gold") % price, Color.GOLD)
		shop_used = true
		input.move_committed = true
	open_shop_sell()


## A scroll or spellbook is used up (and ends the turn) only if its skill or spell
## was learned.
func _read_scroll(index: int) -> void:
	battle.state = Battle.State.BUSY
	var scroll := selected.items[index]
	var learned := false
	if scroll.kind == "spellbook":
		learned = await battle.actions.learn_spell(selected, scroll.spell)
	else:
		learned = await battle.actions.learn_skill(selected, scroll.skill)
	if learned:
		selected.items.erase(scroll)
		await input.get_tree().create_timer(0.3).timeout
		input.finish_action()
	else:
		open_items_menu(index)


## Runs an action that ends the selected unit's turn.
func _act(action: Callable) -> void:
	battle.state = Battle.State.BUSY
	await action.call()
	input.finish_action()


func _use_item(index: int) -> void:
	selected.use_item(index)
	await input.get_tree().create_timer(0.5).timeout
