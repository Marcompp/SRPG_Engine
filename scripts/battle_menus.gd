class_name BattleMenus
extends RefCounted
## The command menus (part of BattleInput, as `input.menus`): the map menu, the
## unit menu and the menus it opens (weapons, magic, items and each item's submenu,
## repair, steal, ride, unload, rewind), and the confirmation prompts. Picking an entry opens the next menu,
## starts targeting (input.targeting) or runs the action (BattleActions).

var input: BattleInput
var battle: Battle:
	get: return input.battle
var selected: Unit:
	get: return input.selected

## Which menu is open ("map", "unit", "attack", "items"...): decides what accept and cancel do.
var context := ""
## Inventory indices behind each entry of the attack weapon menu.
var weapon_choices: Array[Dictionary] = []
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
## Ride: the mount picked, and the classes behind the Ride menu's entries.
var ride_target: Unit
var ride_choices: Array = []
## Passengers behind the Unload menu's entries.
var passenger_choices: Array[Unit] = []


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
			ranges = input.weapon_reach(selected, weapon_choices[index])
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
	# A creature (Beast, Steed) can't Visit, Talk or Soothe: shown greyed out.
	var disabled := {}
	var creature := Classes.is_creature(selected.unit_class)
	var unable := func() -> void:
		if creature:
			disabled[options.size() - 1] = tr("A creature can't do that")
	var objective := Objectives.of(Levels.get_level(Levels.selected))
	if Objectives.can_seize(objective, selected):
		options.append("Seize")  # i18n
	if Objectives.can_escape(objective, selected):
		options.append("Escape")  # i18n
	var here := battle.map.object_at(selected.cell)
	if here.get("type", "") == "village" and here.state == "intact":
		options.append("Visit")  # i18n
		unable.call()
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
		if selected.can_use_magic() and Spells.has_targets(selected, ability, battle.targets(), battle.map):
			options.append(ability)
	if not battle.actions.dance_targets(selected).is_empty():
		options.append("Dance")  # i18n
	if not battle.actions.inspire_targets(selected).is_empty():
		options.append("Inspire")  # i18n
	if Skills.commands(selected).has("berserk"):
		options.append("Berserk")  # i18n
		if Skills.is_immune(selected, "Berserk"):
			disabled[options.size() - 1] = tr("It can't go berserk now")
	if not battle.actions.steal_targets(selected).is_empty():
		options.append("Steal")  # i18n
	if not battle.events.talk_targets(selected).is_empty():
		options.append("Talk")  # i18n
		unable.call()
	if not battle.actions.trade_partners(selected).is_empty():
		options.append("Trade")  # i18n
	if battle.actions.can_use_convoy(selected):
		options.append("Convoy")  # i18n
	if not battle.actions.shove_targets(selected).is_empty():
		options.append("Shove")  # i18n
	if not battle.actions.drag_back_targets(selected).is_empty():
		options.append("Drag Back")  # i18n
	if not battle.actions.vault_targets(selected).is_empty():
		options.append("Vault")  # i18n
	if not battle.actions.jump_cells(selected).is_empty():
		options.append("Jump")  # i18n
	if not battle.actions.soothe_targets(selected).is_empty():
		options.append("Soothe")  # i18n
		unable.call()
	if not battle.actions.tame_candidates(selected).is_empty():
		options.append("Tame")  # i18n
		if battle.actions.tame_targets(selected).is_empty():
			disabled[options.size() - 1] = tr("Wear it down to half HP first")
	var steeds := battle.actions.ride_candidates(selected)
	if not steeds.is_empty():
		options.append("Ride")  # i18n
		if battle.actions.ride_targets(selected).is_empty():
			disabled[options.size() - 1] = battle.actions.ride_problem(selected, steeds[0])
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
	if selected.can_transform():
		options.append("Transform")  # i18n
	if not selected.items.is_empty() or selected.natural_weapons().size() > 1:
		options.append("Items")  # i18n
	options.append("Wait")  # i18n
	open("unit", options, "", disabled)


## After a Canto move: only Wait, and X takes the move back.
func open_canto_menu() -> void:
	var options: Array[String] = ["Wait"]  # i18n
	open("canto", options)


## Weapon choice for Attack: only weapons that can reach an enemy are listed.
func open_attack_menu() -> void:
	var options: Array[String] = []
	weapon_choices = []
	for w in selected.weapons():
		if not battle.actions.enemies_in_range(selected, w).is_empty():
			options.append(Items.label(w))
			weapon_choices.append(w)
	open("attack", options)


## Break: pick a weapon that reaches a breakable tile, then the tile.
func open_break_menu() -> void:
	var options: Array[String] = []
	weapon_choices = []
	for w in selected.weapons():
		if not battle.actions.breakable_cells(selected, w).is_empty():
			options.append(Items.label(w))
			weapon_choices.append(w)
	open("break", options)


func open_magic_menu() -> void:
	spell_choices = battle.actions.castable_spells(selected)
	var options: Array[String] = []
	for s in spell_choices:
		options.append("%s  %dMP" % [s, Spells.cost(selected, s)])
	open("magic", options)


## Inventory view: picking an item opens its submenu (open_item_menu). Weapons the
## unit's class can't wield are marked (x); natural weapons follow the items. `index`
## is the entry to start on.
func open_items_menu(index := 0) -> void:
	var options: Array[String] = []
	var disabled := {}
	var equipped := selected.equipped_row()
	var rows := selected.item_rows()
	for i in rows.size():
		var item := rows[i]
		var mark := ""
		if i == equipped:
			mark = "  " + tr("(E)")
			if Weapons.is_natural(item):
				disabled[i] = tr("Part of its body: already in use")
		elif Items.is_weapon(item) and not selected.can_wield(item):
			mark = "  " + tr("(x)")
		options.append(Items.label(item) + mark)
	open("items", options, "", disabled)
	battle.ui.menu_select(clampi(index, 0, options.size() - 1))


## What can be done with the item at `index`, GBA-style: only what applies is listed.
## Equipping doesn't end the turn; using does; discarding commits the move.
func open_item_menu(index: int) -> void:
	item_index = index
	var item := selected.item_rows()[index]
	var options: Array[String] = []
	if selected.can_wield(item) and index != selected.equipped_row():
		options.append("Equip")  # i18n
	var disabled := {}
	if not Items.is_weapon(item) and Items.can_use(selected, item):
		options.append("Use")  # i18n
		# A scroll whose skill can't go with one the unit has (Inseparable and Loyal).
		if item.get("kind", "") == "scroll" and Skills.excluded(selected, item.skill):
			disabled[options.size() - 1] = tr("Can't be learned alongside a skill it has")
	if not Weapons.is_natural(item):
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
	steal_choices = battle.actions.stealable_items(selected, foe)
	var options: Array[String] = []
	for i in steal_choices:
		options.append(Items.label(foe.items[i]))
	if foe.gold > 0:
		steal_choices.append(-1)
		options.append(tr("%d gold") % foe.gold)
	battle.map.clear_ranges()
	battle.cursor.cell = selected.cell
	open("steal", options, tr("Steal from {unit}").format({"unit": foe.display_name()}))


## Ride: which class to ride `steed` as, when there's a choice (else it rides at once).
func open_ride_menu(steed: Unit) -> void:
	ride_target = steed
	ride_choices = selected.mount_options(steed.steed_record.species)
	if ride_choices.size() == 1:
		input.last_action = "ride"
		_act(battle.actions.do_ride.bind(selected, steed, ride_choices[0]))
		return
	var options: Array[String] = []
	options.assign(ride_choices)
	battle.map.clear_ranges()
	battle.cursor.cell = selected.cell
	open("ride", options, tr("Ride {unit} as").format({"unit": steed.display_name()}))


## Picks which passenger to unload (skipped when there's only one).
func open_unload_menu() -> void:
	passenger_choices = battle.actions.unloadable(selected)
	if passenger_choices.size() == 1:
		input.targeting.start_unload(passenger_choices[0])
		return
	var options: Array[String] = []
	for p in passenger_choices:
		options.append(p.display_name())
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
					input.last_action = "loot"
					_act(battle.actions.do_loot.bind(selected))
				"Open":
					input.last_action = "open"
					_act(battle.actions.do_open.bind(selected))
				"Shop":
					input.shop.open()
				"Ranch":
					input.ranch.open()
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
				"Transform":
					_act(battle.actions.do_transform.bind(selected))
				"Berserk":
					# Rampage: its turn ends here, no Canto; the AI takes over from its next phase.
					battle.state = Battle.State.BUSY
					await battle.actions.do_berserk(selected)
					input.finish_action(true)
				"Board":
					targeting.start_units("board", battle.actions.board_targets(selected))
				"Unload":
					open_unload_menu()
				"Trade":
					targeting.start_units("trade", battle.actions.trade_partners(selected))
				"Convoy":
					input.convoy.open()
				"Steal":
					targeting.start_units("steal", battle.actions.steal_targets(selected))
				"Talk":
					targeting.start_units("talk", battle.events.talk_targets(selected))
				"Shove":
					targeting.start_units("shove", battle.actions.shove_targets(selected))
				"Drag Back":
					targeting.start_units("drag_back", battle.actions.drag_back_targets(selected))
				"Vault":
					targeting.start_units("vault", battle.actions.vault_targets(selected))
				"Jump":
					targeting.start_cells("jump", battle.actions.jump_cells(selected))
				"Soothe":
					targeting.start_units("soothe", battle.actions.soothe_targets(selected))
				"Tame":
					targeting.start_units("tame", battle.actions.tame_targets(selected))
				"Ride":
					targeting.start_units("ride", battle.actions.ride_targets(selected))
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
		"attack":
			selected.wield(weapon_choices[battle.ui.menu_index])
			targeting.start_units("attack", battle.actions.enemies_in_range(selected, selected.weapon))
		"break":
			selected.wield(weapon_choices[battle.ui.menu_index])
			targeting.start_cells("break", battle.actions.breakable_cells(selected, selected.weapon))
		"magic":
			targeting.start_spell(spell_choices[battle.ui.menu_index])
		"unload":
			targeting.start_unload(passenger_choices[battle.ui.menu_index])
		"steal":
			input.last_action = "steal"
			_act(battle.actions.do_steal.bind(selected, steal_target, steal_choices[battle.ui.menu_index]))
		"ride":
			input.last_action = "ride"
			_act(battle.actions.do_ride.bind(selected, ride_target, ride_choices[battle.ui.menu_index]))
		"repair":
			_act(battle.actions.repair_weapon.bind(selected, repair_kit, repair_choices[battle.ui.menu_index]))
		"rewind":
			# Newest turn first.
			battle.phases.rewind_to(battle.turn_history.size() - 1 - battle.ui.menu_index)
		"items":
			open_item_menu(battle.ui.menu_index)
		"item":
			var item := selected.item_rows()[item_index]
			match battle.ui.menu_choice():
				"Equip":
					selected.wield(item)
					open_items_menu(selected.item_rows().find(item))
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
		"steal":
			input.targeting.start_units("steal", battle.actions.steal_targets(selected))
		"ride":
			input.targeting.preferred = ride_target
			input.targeting.start_units("ride", battle.actions.ride_targets(selected))
		"repair":
			open_item_menu(repair_kit)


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
