extends Control
## Battle preparations for the next campaign chapter (see Campaign):
##   Pick Units: who deploys (the Lord always does; up to the chapter's slots; not
##               the wounded resting this chapter, see Campaign.resting).
##   Items:      move items between a unit and the convoy.
##   Trade:      pick two units, then swap items between them as in a battle's Trade:
##               Z picks an item up, Z on the other side swaps it or hands it over, Z on
##               the same side swaps it within that unit's items (on itself: puts it back).
##   Shop:       buy into the convoy (left: the chapter's stock, see Shop) and sell
##               from it (right) for gold (docs/economy.md).
##   Repair:     restore any worn weapon in the army or convoy to full uses, for the
##               price of the uses it restores (Items.repair_cost).
##   Stable:     every mount: Z on a ridden one takes its rider off; Z on a free one
##               picks a rider (riding reclasses the unit; see Mounts). D: rename. A
##               promoted unit switching for the first time picks its class for the
##               other configuration then, for good (see Classes).
##   Promote:    units at Classes.PROMOTION_LEVEL+ change into a promoted class.
##   Status:     the status screen for any army unit.
##   Check Map:  the chapter's map, to look around and swap the deployed units'
##               starting cells (see BattleFormation.start); Fight! from there too.
##   Fight!:     start the chapter.
## Up/Down: choose. Z: confirm. X: back. D: info (the status screen for a unit, help
## for an item; on the status screen, its detail mode). Long lists scroll. Changes
## are saved to the campaign at once.
## Drawn on an HD layer in the Gilded Night look (docs/ui_theme.md), in the frame of a
## UiLayer (960x640 units): each list column is a gilded panel, the highlighted row has
## the gold band and diamond.

const BATTLE_SCENE := "res://scenes/main.tscn"
const LEVEL_SELECT_SCENE := "res://scenes/level_select.tscn"
const DIM := UiTheme.DIM
## The two list panels (the left one takes the full width when the right one is empty),
## and where their text starts inside them.
const LEFT_PANEL := Rect2(28, 128, 440, 430)
const RIGHT_PANEL := Rect2(492, 128, 440, 430)
const FULL_PANEL := Rect2(28, 128, 904, 430)
const TEXT_INSET := 62.0
## The lists sit between here and the panels' bottom; the hint goes under them.
const LIST_TOP := 152.0
const HINT_TOP := 540.0
## Entries are ids, translated where shown.
const MENU: Array[String] = ["Pick Units", "Items", "Trade", "Shop", "Repair", "Stable", "Promote", "Status", "Check Map", "Fight!",  # i18n
	"Level Select"]

## "menu", "pick", "items_unit", "items", "trade_unit", "trade_partner", "trade", "shop", "repair",
## "stable", "stable_rider", "stable_class", "promote_unit", "promote_class", "status_unit", "status"
var mode := "menu"
var index := 0
## Items mode: 0 = the unit's inventory, 1 = the convoy. Trade: 0 = current_unit, 1 = the partner.
var column := 0
var current_unit := ""
## Trade: the second unit, and the picked-up item's (column, row), or (-1, -1) when none.
var trade_partner := ""
var held := Vector2i(-1, -1)
var picked: Array = []
var message := ""

var _hd: UiLayer
var _title: Label
var _objective: Label
var _left_panel: Panel
var _right_panel: Panel
var _left: Label
var _right: Label
## The gold band (with the diamond) on each column's highlighted row.
var _cursors: Array[Panel] = []
## Each column's highlighted row among its shown lines (-1: none), as last rendered.
var _selected_rows: Array[int] = [-1, -1]
var _hint: Label
var _status: StatusScreen
var _status_unit: Unit
## Where X on the status screen goes back to.
var _status_return := "status_unit"
## Item help (D on an item); any key closes it.
var _help: PanelContainer
var _help_label: Label
## Stable: the mount being given a rider ({} in stable_class: getting off it), and the
## name editor.
var _mount: Dictionary = {}
var _rename: LineEdit


func _ready() -> void:
	Text.manual(self)  # the code translates what it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hd = UiLayer.new(1)
	add_child(_hd)
	_hd.frame.add_child(UiLayer.backdrop(Color(8 / 255.0, 9 / 255.0, 26 / 255.0)))
	_title = _label(Vector2(40, 26), &"NameLabel")
	_title.add_theme_font_size_override("font_size", 34)
	_objective = _label(Vector2(42, 76), &"SubLabel")
	_left_panel = Panel.new()
	_right_panel = Panel.new()
	for panel in [_left_panel, _right_panel]:
		_hd.frame.add_child(panel)
		var band := Panel.new()
		band.theme_type_variation = &"SelectedRow"
		band.visible = false
		_hd.frame.add_child(band)
		var diamond := DiamondCursor.new()
		band.add_child(diamond)
		_cursors.append(band)
	_left = _label(Vector2.ZERO)
	_right = _label(Vector2.ZERO)
	for column_label in [_left, _right]:
		column_label.clip_text = true
		column_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint = _label(Vector2(40, HINT_TOP + 28), &"SubLabel")
	_hint.size = Vector2(UiLayer.FRAME.x - 80, 0)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_label = Label.new()
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_label.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	_help_label.custom_minimum_size.x = FULL_PANEL.size.x - 40
	_help = PanelContainer.new()
	var box: GildedStyleBox = UiTheme.hd().get_stylebox("panel", "PanelContainer").duplicate()
	box.fill_top = Color(UiTheme.NAVY_TOP, 1.0)  # opaque: the list behind shouldn't show through
	box.fill_bottom = Color(UiTheme.NAVY_BOTTOM, 1.0)
	_help.add_theme_stylebox_override("panel", box)
	_help.visible = false
	_help.add_child(_help_label)
	_hd.frame.add_child(_help)
	_rename = LineEdit.new()
	_rename.visible = false
	_rename.position = Vector2(300, 470)
	_rename.size = Vector2(360, 48)
	_rename.max_length = 16
	var field := StyleBoxFlat.new()
	field.bg_color = Color(UiTheme.NAVY_BOTTOM, 1.0)
	field.border_color = UiTheme.GOLD
	field.set_border_width_all(1)
	field.set_content_margin_all(10)
	_rename.add_theme_stylebox_override("normal", field)
	_rename.add_theme_stylebox_override("focus", field)
	_rename.add_theme_color_override("caret_color", UiTheme.GOLD_BRIGHT)
	_rename.text_submitted.connect(_finish_rename)
	_hd.frame.add_child(_rename)
	_status = StatusScreen.new()
	_status.veil_alpha = 1.0
	_hd.frame.add_child(_status)

	if not Campaign.load_save():
		Campaign.start_new()
	Campaign.active = true
	picked = _kept_picks()
	_render()
	Sound.music("prep")


func _label(pos: Vector2, variation := &"") -> Label:
	var label := Label.new()
	label.position = pos
	label.theme_type_variation = variation
	_hd.frame.add_child(label)
	return label


# --- Input --------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var up := event.is_action_pressed("ui_up", true)
	var down := event.is_action_pressed("ui_down", true)
	var left := event.is_action_pressed("ui_left", true)
	var right := event.is_action_pressed("ui_right", true)
	var accept := event.is_action_pressed("confirm")
	var cancel := event.is_action_pressed("cancel")
	var info := event.is_action_pressed("unit_info")
	if _rename.visible:
		if cancel:
			_rename.visible = false
			_render()
			get_viewport().set_input_as_handled()
		return
	if not (up or down or left or right or accept or cancel or info):
		return
	get_viewport().set_input_as_handled()
	if _help.visible:
		_help.visible = false
		Sound.play("cancel")
		_render()
		return
	if info and mode == "stable" and index < Campaign.all_mounts().size():
		_start_rename(Campaign.all_mounts()[index].mount)
		return
	Sound.play("confirm" if accept or info else "cancel" if cancel else "cursor")
	message = ""
	if mode == "status":
		# Detail mode: arrows move the highlight, D or X go back to browsing.
		if _status.detail:
			if up or down or left or right:
				_status.move_detail(Vector2i(int(right) - int(left), int(down) - int(up)))
			elif info or cancel:
				_status.exit_detail()
		elif info:
			_status.enter_detail()
		elif up or down:
			var names := _army_names()
			var i := wrapi(names.find(current_unit) + (1 if down else -1), 0, names.size())
			_show_status(names[i])
		elif left or right:
			_status.change_page(1 if right else -1)
		elif cancel:
			_status.close()
			_status_unit.free()
			_status_unit = null
			mode = _status_return
			index = maxi(0, _list_units().find(current_unit))
		_render()
		return
	if info:
		_info()
		_render()
		return
	if up or down:
		index = wrapi(index + (1 if down else -1), 0, maxi(1, _row_count()))
	elif (left or right) and mode in ["items", "shop"]:
		column = 1 - column
		index = 0
	elif (left or right) and mode == "trade":
		if held.x >= 0 or not _trade_items(1 - column).is_empty():
			column = 1 - column
			index = mini(index, _row_count() - 1)
	elif accept:
		_accept()
	elif cancel:
		_back()
	_render()


func _accept() -> void:
	match mode:
		"menu":
			match MENU[index]:
				"Pick Units":
					_enter("pick")
				"Items":
					_enter("items_unit")
				"Trade":
					_enter("trade_unit")
				"Shop":
					column = 0
					_enter("shop")
				"Repair":
					_enter("repair")
				"Stable":
					_enter("stable")
				"Promote":
					_enter("promote_unit")
				"Status":
					_enter("status_unit")
				"Check Map":
					_go_to_map(true)
				"Fight!":
					_go_to_map(false)
				"Level Select":
					Campaign.active = false
					get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)
		"pick":
			_toggle_pick(_army_names()[index])
		"items_unit":
			current_unit = _army_names()[index]
			column = 0
			_enter("items")
		"items":
			_move_item()
		"trade_unit":
			current_unit = _army_names()[index]
			_enter("trade_partner")
		"trade_partner":
			trade_partner = _trade_partners()[index]
			held = Vector2i(-1, -1)
			_enter("trade")
			column = 0 if not _trade_items(0).is_empty() else 1
		"trade":
			_trade()
		"shop":
			_shop()
		"repair":
			_repair()
		"stable":
			var mounts := Campaign.all_mounts()
			if index < mounts.size():
				if mounts[index].rider != "":
					current_unit = mounts[index].rider
					_mount = {}
					if Campaign.dismount_options(current_unit).size() > 1:
						_enter("stable_class")
					else:
						_switch("")
				else:
					_mount = mounts[index].mount
					_enter("stable_rider")
		"stable_rider":
			var names := _army_names()
			var problem := Campaign.ride_problem(names[index], _mount)
			if problem != "":
				message = problem
			else:
				current_unit = names[index]
				if Campaign.mount_options(current_unit, _mount).size() > 1:
					_enter("stable_class")
				else:
					_switch("")
		"stable_class":
			_switch(_switch_options()[index])
		"promote_unit":
			var eligible := _promotable()
			if not eligible.is_empty():
				current_unit = eligible[index]
				_enter("promote_class")
		"promote_class":
			var options := Campaign.promotion_options(Campaign.army_unit(current_unit))
			var gains := Campaign.promote(current_unit, options[index])
			Campaign.save()
			message = tr("{unit} is now a {class}!").format({"unit": current_unit, "class": options[index]}) + " " + _gains_text(gains)
			_enter("promote_unit")
		"status_unit":
			_show_status(_army_names()[index])


## D: the status screen for a highlighted unit, help for a highlighted item.
func _info() -> void:
	var units := _list_units()
	if index < units.size():
		_show_status(units[index])
		return
	var it := _highlighted_item()
	if not it.is_empty():
		_help_label.text = Glossary.item(it)
		_help.reset_size()
		_help.position = Vector2(FULL_PANEL.position.x, UiLayer.FRAME.y - 28 - _help.get_combined_minimum_size().y)
		_help.visible = true


## The units listed in this mode, in row order (empty where the rows aren't units).
func _list_units() -> Array:
	match mode:
		"pick", "items_unit", "status_unit", "stable_rider", "trade_unit":
			return _army_names()
		"trade_partner":
			return _trade_partners()
		"promote_unit":
			return _promotable()
	return []


## The item on the highlighted row, or {} where the rows aren't items.
func _highlighted_item() -> Dictionary:
	var list := []
	match mode:
		"items":
			list = Campaign.army_unit(current_unit).items if column == 0 else Campaign.convoy
		"trade":
			list = _trade_items(column)
		"shop":
			if column == 0:
				var stock := Shop.stock_for(Campaign.chapter_data())
				return Items.make(stock[index]) if index < stock.size() else {}
			list = Campaign.convoy
		"repair":
			list = _repairables().map(func(r): return r[1])
	return list[index] if index < list.size() else {}


func _back() -> void:
	match mode:
		"items":
			_enter("items_unit")
		"trade_partner":
			_enter("trade_unit")
			index = maxi(0, _army_names().find(current_unit))
		"trade":
			if held.x >= 0:
				# Put the held item back down first.
				column = held.x
				index = held.y
				held = Vector2i(-1, -1)
				return
			_enter("trade_partner")
			index = maxi(0, _trade_partners().find(trade_partner))
		"promote_class":
			_enter("promote_unit")
		"stable_rider":
			_enter("stable")
		"stable_class":
			_enter("stable" if _mount.is_empty() else "stable_rider")
		_:
			_enter("menu")


func _enter(new_mode: String) -> void:
	mode = new_mode
	index = 0


# --- Actions -------------------------------------------------------------------------

func _toggle_pick(unit_name: String) -> void:
	var d := Campaign.army_unit(unit_name)
	var slots: int = Campaign.chapter_data().deploy.size()
	if picked.has(unit_name):
		if d.is_lord:
			message = tr("Your Lord must fight.")
		else:
			picked.erase(unit_name)
	elif Campaign.resting.has(unit_name):
		message = tr("{unit} is still recovering.").format({"unit": unit_name})
	elif picked.size() >= slots:
		message = tr("Only %d units can deploy.") % slots
	else:
		picked.append(unit_name)


func _move_item() -> void:
	var d := Campaign.army_unit(current_unit)
	if column == 0 and index < d.items.size():
		Campaign.store_item(current_unit, index)
	elif column == 1 and index < Campaign.convoy.size():
		if not Campaign.take_item(current_unit, index):
			message = tr("{unit} can't carry more.").format({"unit": current_unit})
	Campaign.save()
	index = clampi(index, 0, maxi(0, _row_count() - 1))


## Trade: everyone in the army but the unit already picked.
func _trade_partners() -> Array:
	return _army_names().filter(func(n): return n != current_unit)


## Trade: the items of column `c`'s unit (0: current_unit, 1: the partner).
func _trade_items(c: int) -> Array:
	return Campaign.army_unit(current_unit if c == 0 else trade_partner).items


## Z in Trade: picks up the highlighted item and jumps to the other column, or puts the
## held one down: on an item, the two swap; on the empty slot after the last item, it's
## handed over.
func _trade() -> void:
	if held.x < 0:
		if index >= _trade_items(column).size():
			return
		held = Vector2i(column, index)
		column = 1 - column
		index = mini(index, _row_count() - 1)
		return
	if Vector2i(column, index) == held:
		held = Vector2i(-1, -1)
		return
	var from := _trade_items(held.x)
	var to := _trade_items(column)
	var item: Dictionary = from[held.y]
	if index < to.size():
		from[held.y] = to[index]
		to[index] = item
	else:
		from.remove_at(held.y)
		to.append(item)
	held = Vector2i(-1, -1)
	Campaign.save()
	# Stay on this side if it still has items, otherwise hop back.
	if _trade_items(column).is_empty():
		column = 1 - column
	index = clampi(index, 0, maxi(0, _row_count() - 1))


func _start_rename(mount: Dictionary) -> void:
	_mount = mount
	_rename.text = mount.name
	_rename.visible = true
	_rename.grab_focus()
	_rename.select_all()


func _finish_rename(new_name: String) -> void:
	if new_name.strip_edges() != "":
		_mount.name = new_name.strip_edges()
		Campaign.save()
	_rename.visible = false
	_render()


## Worn weapons in the army and convoy: [[owner name or "Convoy", item]].
func _repairables() -> Array:
	var result := []
	for d in Campaign.army:
		for it in d.items:
			if Items.is_weapon(it) and it.uses < Weapons.max_uses(it):
				result.append([d.unit_name, it])
	for it in Campaign.convoy:
		if Items.is_weapon(it) and it.uses < Weapons.max_uses(it):
			result.append(["Convoy", it])
	return result


## Buys the highlighted stock item into the convoy (left), or sells the highlighted
## convoy item (right).
func _shop() -> void:
	if column == 0:
		var stock := Shop.stock_for(Campaign.chapter_data())
		if index >= stock.size():
			return
		var item_name: String = stock[index]
		if not Shop.can_afford(item_name, Campaign.gold):
			message = tr("Not enough gold for {item}.").format({"item": item_name})
			return
		Campaign.gold -= Items.cost(item_name)
		Campaign.convoy.append(Items.make(item_name))
		message = tr("Bought {item}: it's in the convoy.").format({"item": item_name})
	else:
		if index >= Campaign.convoy.size():
			return
		var item: Dictionary = Campaign.convoy[index]
		var price := Items.sell_price(item)
		if price <= 0:
			message = tr("{item} can't be sold.").format({"item": item.name})
			return
		Campaign.gold += price
		Campaign.convoy.remove_at(index)
		message = tr("Sold {item} for {price} gold.").format({"item": item.name, "price": price})
		index = clampi(index, 0, maxi(0, Campaign.convoy.size() - 1))
	Campaign.save()


func _repair() -> void:
	var list := _repairables()
	if index >= list.size():
		return
	var it: Dictionary = list[index][1]
	var price := Items.repair_cost(it)
	if price > Campaign.gold:
		message = tr("Not enough gold: {item} costs {price} to repair.").format({"item": it.name, "price": price})
		return
	Campaign.gold -= price
	it.uses = Weapons.max_uses(it)
	Campaign.save()
	message = tr("{owner}'s {item} repaired for {price} gold.").format({"owner": tr(list[index][0]), "item": it.name,
		"price": price})
	index = clampi(index, 0, maxi(0, _row_count() - 1))


## The picks made before Check Map (or a lost try at this chapter), if they still
## fit the army; otherwise the default deployment.
func _kept_picks() -> Array:
	var slots: int = Campaign.chapter_data().deploy.size()
	var kept := Campaign.deployed.filter(func(n): return not Campaign.army_unit(n).is_empty() and not Campaign.resting.has(n))
	var has_lord := Campaign.army.all(func(d): return not d.is_lord or kept.has(d.unit_name))
	if kept.is_empty() or kept.size() > slots or not has_lord:
		Campaign.placement = {}
		return Campaign.default_deployment()
	return kept


## Starts the chapter, or with `check_map`, shows its map first (Check Map).
func _go_to_map(check_map: bool) -> void:
	# Keep the army's order (Lord first, as default_deployment does).
	var order := Campaign.default_deployment()
	var names := []
	for unit_name in _army_names():
		if picked.has(unit_name) and Campaign.army_unit(unit_name).is_lord:
			names.append(unit_name)
	for unit_name in _army_names():
		if picked.has(unit_name) and not names.has(unit_name):
			names.append(unit_name)
	Campaign.deployed = names if not names.is_empty() else order
	Campaign.checking_map = check_map
	Campaign.active = true
	Levels.selected = Campaign.chapter_id()
	Levels.resume = false
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _show_status(unit_name: String) -> void:
	if _status_unit:
		_status_unit.free()
	current_unit = unit_name
	_status_unit = SaveGame.unit_from_dict(Campaign.army_unit(unit_name))
	_status.show_unit(_status_unit)
	if mode != "status":
		_status_return = mode
	mode = "status"


# --- Lists and rendering -----------------------------------------------------------------

func _army_names() -> Array:
	return Campaign.army.map(func(d): return d.unit_name)


## Stable: what current_unit can become getting on _mount (or off its own, when _mount is {}).
func _switch_options() -> Array:
	return Campaign.dismount_options(current_unit) if _mount.is_empty() else Campaign.mount_options(current_unit, _mount)


## Stable: puts current_unit on _mount, or takes it off its own (_mount is {}), as
## `pick` (see Campaign.assign_mount).
func _switch(pick: String) -> void:
	if _mount.is_empty():
		var mount: Dictionary = Campaign.army_unit(current_unit).mount
		Campaign.unassign_mount(current_unit, pick)
		message = tr("{mount} is back in the stable.").format({"mount": mount.name})
	else:
		Campaign.assign_mount(current_unit, _mount, pick)
		message = tr("{unit} now rides {mount}.").format({"unit": current_unit, "mount": _mount.name})
	Campaign.save()
	if pick != "":
		message = tr("{unit} is now a {class}!").format({"unit": current_unit, "class": pick})
	_enter("stable")


func _promotable() -> Array:
	return Campaign.army.filter(func(d): return Campaign.can_promote(d)).map(func(d): return d.unit_name)


func _row_count() -> int:
	match mode:
		"menu":
			return MENU.size()
		"pick", "items_unit", "status_unit", "trade_unit":
			return Campaign.army.size()
		"trade_partner":
			return _trade_partners().size()
		"trade":
			# Plus the empty slot an item held from the other side can go to.
			var count := _trade_items(column).size()
			return count + 1 if held.x >= 0 and held.x != column and count < Unit.MAX_ITEMS else count
		"items":
			return Campaign.army_unit(current_unit).items.size() if column == 0 else Campaign.convoy.size()
		"shop":
			return Shop.stock_for(Campaign.chapter_data()).size() if column == 0 else Campaign.convoy.size()
		"repair":
			return _repairables().size()
		"stable":
			return Campaign.all_mounts().size()
		"stable_rider":
			return Campaign.army.size()
		"stable_class":
			return _switch_options().size()
		"promote_unit":
			return _promotable().size()
		"promote_class":
			return Campaign.promotion_options(Campaign.army_unit(current_unit)).size()
	return 0


func _gains_text(gains: Dictionary) -> String:
	var parts := []
	for key in gains:
		if gains[key] > 0:
			parts.append("%s+%d" % [tr(Experience.STAT_LABELS[key]), gains[key]])
	return " ".join(parts)


func _render() -> void:
	var chapter := Campaign.chapter_data()
	_title.text = tr(chapter.name)
	_objective.text = tr("Victory: {text}").format({"text": Objectives.victory_text(Objectives.of(chapter))})
	var lines: Array[String] = []
	var side: Array[String] = []
	# Lines at the top of a column that stay put while its rows scroll.
	var left_head := 1 if mode in ["items", "trade_partner", "trade", "shop", "repair", "stable_rider", "stable_class", "promote_class"] else 0
	var side_head := 1 if mode in ["items", "trade_unit", "trade_partner", "trade", "shop"] else 0
	match mode:
		"menu":
			for i in MENU.size():
				lines.append(tr(MENU[i]))
			side.append(tr("Gold %d") % Campaign.gold)
			side.append(tr("Deployed %d/%d") % [picked.size(), chapter.deploy.size()])
			for unit_name in picked:
				side.append("  " + unit_name)
			if not Campaign.fallen.is_empty():
				side.append(tr("Fallen: %s") % ", ".join(Campaign.fallen.map(func(f): return f.unit.unit_name)))
			if not Campaign.resting.is_empty():
				side.append(tr("Recovering: %s") % ", ".join(Campaign.resting))
		"pick":
			var names := _army_names()
			for i in names.size():
				# deployed / benched / sitting out (wounded)
				var mark := "◆" if picked.has(names[i]) else ("×" if Campaign.resting.has(names[i]) else "◇")
				lines.append("%s  %s" % [mark, names[i]])
			var d := Campaign.army_unit(names[index])
			side.append(tr("%s  Lv %d") % [d.unit_class, d.level])
			if Campaign.resting.has(names[index]):
				side.append(tr("Recovering: sits out this chapter"))
			side.append(tr("Deployed %d/%d") % [picked.size(), chapter.deploy.size()])
		"items_unit", "status_unit":
			var names := _army_names()
			for i in names.size():
				var d := Campaign.army_unit(names[i])
				lines.append(tr("%s  Lv %d") % [names[i], d.level])
			side.append(tr("Convoy: %d items") % Campaign.convoy.size())
		"items":
			var d := Campaign.army_unit(current_unit)
			lines.append(current_unit)
			for i in d.items.size():
				lines.append(Items.label(d.items[i], " "))
			side.append(tr("Convoy"))
			for i in Campaign.convoy.size():
				side.append(Items.label(Campaign.convoy[i], " "))
			if Campaign.convoy.is_empty():
				side.append(tr("(empty)"))
		"trade_unit", "trade_partner":
			var names := _army_names() if mode == "trade_unit" else _trade_partners()
			if mode == "trade_partner":
				lines.append(tr("Trade with whom? ({unit})").format({"unit": current_unit}))
			for i in names.size():
				lines.append(tr("%s  Lv %d") % [names[i], Campaign.army_unit(names[i]).level])
			# The highlighted unit's items.
			if index < names.size():
				var items: Array = Campaign.army_unit(names[index]).items
				side.append(names[index])
				for it in items:
					side.append(Items.label(it, " "))
				if items.is_empty():
					side.append(tr("(empty)"))
		"trade":
			for c in 2:
				var column_lines := lines if c == 0 else side
				column_lines.append(current_unit if c == 0 else trade_partner)
				var items := _trade_items(c)
				for i in items.size():
					# ◆ marks the item picked up.
					column_lines.append(("◆ " if held == Vector2i(c, i) else "") + Items.label(items[i], " "))
				if held.x >= 0 and held.x != c and items.size() < Unit.MAX_ITEMS:
					column_lines.append("—")  # the empty slot it can be handed to
				elif items.is_empty():
					column_lines.append(tr("(empty)"))
		"shop":
			var stock := Shop.stock_for(Campaign.chapter_data())
			lines.append(tr("Buy  Gold %d") % Campaign.gold)
			for i in stock.size():
				lines.append(Shop.buy_label(stock[i], Campaign.gold))
			side.append(tr("Sell (convoy)"))
			for i in Campaign.convoy.size():
				side.append(Shop.sell_label(Campaign.convoy[i]))
			if Campaign.convoy.is_empty():
				side.append(tr("(empty)"))
		"repair":
			var list := _repairables()
			lines.append(tr("Gold %d") % Campaign.gold)
			if list.is_empty():
				lines.append(tr("Every weapon is in good repair."))
			for i in list.size():
				var it: Dictionary = list[i][1]
				lines.append("%s: %s  %s/%d  %dG" % [tr(list[i][0]), it.name,
					tr("broken") if Weapons.is_broken(it) else str(it.uses), Weapons.max_uses(it), Items.repair_cost(it)])
		"stable":
			var mounts := Campaign.all_mounts()
			if mounts.is_empty():
				lines.append(tr("No mounts yet."))
			for i in mounts.size():
				var m: Dictionary = mounts[i].mount
				lines.append(tr("%s  %s Lv %d") % [m.name, m.species, m.level])
			if index < mounts.size():
				var m: Dictionary = mounts[index].mount
				side.append(tr("Rider: %s") % (mounts[index].rider if mounts[index].rider != "" else tr("none")))
				side.append("%s, %s" % [m.species, m.gender])
				for s in Mounts.STATS:
					side.append("%s %d" % [tr(Experience.STAT_LABELS[s]), m.stats[s]])
				side.append(", ".join(m.get("skills", [])))
		"stable_rider":
			var names := _army_names()
			lines.append(tr("Who rides {mount}?").format({"mount": _mount.name}))
			for i in names.size():
				var d := Campaign.army_unit(names[i])
				# × marks those the mount refuses (Z on one says why).
				var mark := "◇" if Campaign.ride_problem(names[i], _mount) == "" else "×"
				lines.append("%s  %s  %s" % [mark, names[i], d.unit_class])
		"stable_class":
			var options := _switch_options()
			lines.append(tr("{unit} on foot becomes:").format({"unit": current_unit}) if _mount.is_empty()
				else tr("{unit} riding {mount} becomes:").format({"unit": current_unit, "mount": _mount.name}))
			for option: String in options:
				lines.append(option)
			var data := Classes.get_data(options[index])
			side.append(tr("Weapons: %s") % ", ".join(data.weapons.map(func(w): return str(w).capitalize())))
			side.append(tr("A promoted unit picks this once, for good."))
		"promote_unit":
			var eligible := _promotable()
			if eligible.is_empty():
				lines.append(tr("No unit has reached Lv %d.") % Classes.PROMOTION_LEVEL)
			for i in eligible.size():
				var d := Campaign.army_unit(eligible[i])
				lines.append(tr("%s  %s Lv %d") % [eligible[i], d.unit_class, d.level])
		"promote_class":
			var options := Campaign.promotion_options(Campaign.army_unit(current_unit))
			lines.append(tr("Promote {unit} to:").format({"unit": current_unit}))
			for i in options.size():
				lines.append(options[i])
			var bonus := Classes.promotion_bonus(options[index])
			side.append(_gains_text(bonus))
	var side_active := mode in ["items", "trade", "shop"] and column == 1
	var has_rows := _row_count() > 0
	var full := side.is_empty()
	_right_panel.visible = not full
	_right.visible = not full
	_layout_column(0, FULL_PANEL if full else LEFT_PANEL, lines, left_head, index if has_rows and not side_active else -1)
	_layout_column(1, RIGHT_PANEL, side, side_head, index if has_rows and side_active else -1)
	var hints := {  # i18n
		"menu": "Up/Down: choose  Z: select",
		"pick": "Z: deploy / bench  D: info  X: back",
		"items_unit": "Z: select  D: info  X: back",
		"status_unit": "Z: select  D: info  X: back",
		"promote_unit": "Z: select  D: info  X: back",
		"items": "Z: move item  Left/Right: unit/convoy  D: info  X: back",
		"trade_unit": "Z: select  D: info  X: back",
		"trade_partner": "Z: trade with  D: info  X: back",
		"trade": "Z: pick up / swap  Left/Right: other unit  D: info  X: back",
		"shop": "Z: buy / sell  Left/Right: buy/sell  D: info  X: back",
		"repair": "Z: repair  D: info  X: back",
		"stable": "Z: assign / unassign  D: rename  X: back",
		"stable_rider": "Z: ride  D: info  X: back",
		"stable_class": "Z: pick  X: back",
	}
	_hint.text = message if message != "" else tr(hints.get(mode, "Z: select  X: back"))
	# The status screen has its own hint; item help covers it.
	_hint.visible = mode != "status" and not _help.visible


## Places column `c` (0 left, 1 right) in `rect` and shows the `lines` that fit, with
## the gold band on row `selected` (-1: none; see _fit).
func _layout_column(c: int, rect: Rect2, lines: Array[String], head: int, selected: int) -> void:
	var panel: Panel = [_left_panel, _right_panel][c]
	var label: Label = [_left, _right][c]
	panel.position = rect.position
	panel.size = rect.size
	label.position = Vector2(rect.position.x + TEXT_INSET, LIST_TOP)
	label.size = Vector2(rect.size.x - TEXT_INSET - 24, HINT_TOP - LIST_TOP)
	label.text = "\n".join(_fit(lines, head, selected))
	_selected_rows[c] = _fit_selected
	var band := _cursors[c]
	band.visible = _fit_selected >= 0 and label.visible
	if band.visible:
		var h := label.get_line_height()
		band.position = Vector2(rect.position.x + 12, LIST_TOP + _fit_selected * h)
		band.size = Vector2(rect.size.x - 24, h)
		band.get_child(0).position = Vector2(26, h / 2.0)


## Row `selected` among the lines _fit last returned (-1: none).
var _fit_selected := -1


## The rows of a column that fit above the hint, scrolled to keep row `selected`
## (-1: none) in view; the first `head` lines (titles) always show. "..." stands
## in for rows hidden above or below.
func _fit(lines: Array[String], head: int, selected: int) -> Array[String]:
	var rows := int((HINT_TOP - LIST_TOP) / _left.get_line_height()) - head
	_fit_selected = head + selected if selected >= 0 else -1
	if lines.size() - head <= rows:
		return lines
	var body := lines.slice(head)
	var first := clampi(selected - rows / 2, 0, body.size() - rows)
	var shown := body.slice(first, first + rows)
	if selected >= 0:
		_fit_selected = head + selected - first
	if first > 0:
		shown[0] = "..."
	if first + rows < body.size():
		shown[-1] = "..."
	var result: Array[String] = []
	result.assign(lines.slice(0, head) + shown)
	return result

