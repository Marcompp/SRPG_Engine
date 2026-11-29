extends Control
## Battle preparations for the next campaign chapter (see Campaign), laid out like GBA
## Fire Emblem's (mockups: docs/prep_screen.md):
##   Pick Units: who deploys (the Lord always does; up to the chapter's slots; not
##               those away this chapter: Campaign.away).
##   Items:      the same unit grid, each card showing how full its bag is; the side
##               panel shows the highlighted unit's items. Z opens its commands:
##                 Trade:    pick a partner, then swap items between them as in a
##                           battle's Trade: Z picks an item up, Z on the other side
##                           swaps it or hands it over, Z on the same side swaps it
##                           within that unit's items (on itself: puts it back).
##                 Convoy:   move items between the unit and the convoy.
##                 List:     every item in the army and convoy by type, with who holds
##                           it; Z takes it for the unit (its own: into the convoy).
##                           F: find by name.
##                 Give All: everything the unit carries into the convoy.
##   Shop:       tabs Buy (the chapter's stock, see Shop; Z asks who gets it: the
##               convoy or a unit with room; Q/E: which unit a weapon is compared
##               with), Sell (from the convoy or a unit, Q/E; docs/economy.md) and
##               Repair (any worn weapon in the army or convoy, for the price of the uses
##               it restores: Items.repair_cost). The chapter's "shop_keeper" runs it.
##               C: a weapon's details, or how it compares.
##   Ranch:      steeds for sale (see Ranch); Z asks who rides it: the stable, or a
##               unit that can (riding reclasses it, a class choice when there are
##               several); C there: the steed against the mount that unit rides now.
##   Stable:     every mount: Z on a ridden one takes its rider off; Z on a free one
##               picks a rider (riding reclasses the unit; see Mounts). D: rename. A
##               promoted unit switching for the first time picks its class for the
##               other configuration then, for good (see Classes).
##   Promote:    units at their promotion level (Classes.promotion_level) change class:
##               tier 1 into a promoted one, trainees into tier 1 (or skip to tier 2).
##   Status:     the status screen for any army unit.
##   Check Map:  the chapter's map, to look around and swap the deployed units'
##               starting cells (see BattleFormation.start); Fight! from there too.
##   Fight!:     start the chapter.
## The menu shows the objective and a Minimap of the chapter. Arrows: choose (Left/Right
## also move across the grid, and switch tabs and columns). Z: confirm. X: back. D:
## info (the status screen for a unit, help for an item; on the status screen, its
## detail mode). Long lists scroll. Changes are saved to the campaign at once.
## Drawn on an HD layer in the Gilded Night look (docs/ui_theme.md), in SIZE units (the
## 16:9 screen) centered on the frame of a UiLayer; built from PrepUi and UnitGrid.

const BATTLE_SCENE := "res://scenes/main.tscn"
const SIZE := Vector2(1280, 720)
## Entries are ids, translated where shown.
const MENU: Array[String] = ["Pick Units", "Items", "Shop", "Ranch", "Stable", "Promote", "Status", "Check Map", "Fight!",  # i18n
	"Quit"]
## What each menu entry is for (the footer).
const MENU_HELP := {  # i18n
	"Pick Units": "Choose who fights. {lord} always deploys.",  # (PICK_HELP_NO_LORD without one)
	"Items": "Trade, use the convoy, and find any item in the army.",
	"Shop": "Buy, sell and repair.",
	"Ranch": "Buy a steed.",
	"Stable": "Choose who rides which mount.",
	"Promote": "Units at Lv {lv} can change into a stronger class.",
	"Status": "Every unit's full details.",
	"Check Map": "Look over the map and change where units start.",
	"Fight!": "Start the chapter.",
	"Quit": "Leave for the campaign menu.",
}
## Pick Units' help for an army with no Lord (Objectives.has_lord).
const PICK_HELP_NO_LORD := "Choose who fights."  # i18n

const ITEM_COMMANDS: Array[String] = ["Trade", "Convoy", "List", "Give All"]  # i18n
const ITEM_COMMAND_HELP := {  # i18n
	"Trade": "Swap items with another unit.",
	"Convoy": "Give items to the convoy, or take them.",
	"List": "Every item in the army, by type.",
	"Give All": "Everything this unit carries, into the convoy.",
}
const SHOP_TABS: Array[String] = ["Buy", "Sell", "Repair"]  # i18n
## The List's tabs: every item, a weapon type, consumables and rings; [id, icon, name].
const LIST_TABS := [["all", "all", "All"], ["sword", "sword", "Swords"], ["spear", "spear", "Spears"],  # i18n
	["axe", "axe", "Axes"], ["bow", "bow", "Bows"], ["staff", "heal", "Staves"], ["items", "potion", "Items"],
	["rings", "ring", "Rings"]]
## The modes that pick a unit from the grid.
const GRID_MODES: Array[String] = ["pick", "items_unit", "items_cmd", "trade_partner", "status_unit", "stable_rider",
	"promote_unit"]
const GRID_PANEL := Rect2(40, 96, 720, 560)
const SIDE_PANEL := Rect2(784, 96, 456, 560)
const FOOTER_Y := 676.0
## Rows of the List, the Convoy and the Shop.
const LIST_ROW := 44.0
## The convoy in the List's "Held by" column.
const CONVOY_CHIP := Color8(160, 112, 60)
const CONVOY_TEXT := Color8(226, 196, 138)

## "menu", "pick", "items_unit", "items_cmd", "items" (Convoy), "list", "trade_partner",
## "trade", "shop", "shop_who", "repair", "ranch", "ranch_who", "stable", "stable_rider", "stable_class", "promote_unit",
## "promote_class", "status_unit", "status"
var mode := "menu"
var index := 0
## Convoy: 0 = the unit's inventory, 1 = the convoy. Trade: 0 = current_unit, 1 = the
## partner. Shop: 0 = Buy, 1 = Sell (Repair is its own mode).
var column := 0
var current_unit := ""
## Shop: the unit Buy compares a weapon with (Q/E), where Sell sells from ("": the
## convoy, else a unit; Q/E), who the last purchase went to ("": the convoy), and the
## stock row "shop_who" (or the Ranch's "ranch_who") is buying.
var compare_unit := ""
var sell_from := ""
var shop_for := ""
var _buying := -1
## Shop and Ranch: C shows the comparison in place of the details.
var comparing := false
## Trade: the second unit, and the picked-up item's (column, row), or (-1, -1) when none.
var trade_partner := ""
var held := Vector2i(-1, -1)
var picked: Array = []
var message := ""
## The List: its tab (LIST_TABS), and the name being searched for ("": none).
var list_tab := 0
var find_text := ""
## Each list column's shown rows as (first, end), as last rendered.
var shown_rows: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]

var _hd: UiLayer
var _screen: Control
## Rebuilt on every render.
var _view: Control
var _status: StatusScreen
var _status_unit: Unit
## Where the Stable's rider choice goes when it's done: "stable", or "ranch" after a buy.
var _ride_return := "stable"
## Where X on the status screen goes back to.
var _status_return := "status_unit"
## Item help (D on an item); any key closes it.
var _help: PanelContainer
var _help_label: Label
## Stable: the mount being given a rider ({} in stable_class: getting off it), and the
## name editor.
var _mount: Dictionary = {}
var _rename: LineEdit
## The List's search box.
var _find: LineEdit
## The army as Units, for the cards and panels: {name: Unit}, rebuilt on every render.
var _units := {}


func _ready() -> void:
	# A chapter's intro plays first, once (in the battle scene, which comes back here).
	if Campaign.intro_pending():
		Campaign.playing_intro = true
		Campaign.active = true
		Levels.selected = Campaign.chapter_id()
		Levels.resume = false
		get_tree().change_scene_to_file.call_deferred(BATTLE_SCENE)
		return
	# A chapter without a prep screen starts at once.
	if Campaign.skips_prep():
		Campaign.deploy_without_prep()
		get_tree().change_scene_to_file.call_deferred(BATTLE_SCENE)
		return
	Text.manual(self)  # the code translates what it shows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hd = UiLayer.new(1)
	add_child(_hd)
	_hd.frame.add_child(UiLayer.backdrop(Color(8 / 255.0, 9 / 255.0, 26 / 255.0)))
	_screen = Control.new()
	_screen.size = SIZE
	_screen.position = (UiLayer.FRAME - SIZE) / 2.0
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hd.frame.add_child(_screen)
	_view = Control.new()
	_view.size = SIZE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_view)
	_help_label = Label.new()
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_label.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	_help_label.custom_minimum_size.x = SIZE.x - 120
	_help = PanelContainer.new()
	var box: GildedStyleBox = UiTheme.hd().get_stylebox("panel", "PanelContainer").duplicate()
	box.fill_top = Color(UiTheme.NAVY_TOP, 1.0)  # opaque: the list behind shouldn't show through
	box.fill_bottom = Color(UiTheme.NAVY_BOTTOM, 1.0)
	_help.add_theme_stylebox_override("panel", box)
	_help.visible = false
	_help.add_child(_help_label)
	_screen.add_child(_help)
	_rename = _line_edit(Rect2(460, 520, 360, 48), 16)
	_rename.text_submitted.connect(_finish_rename)
	_find = _line_edit(Rect2(1012, 26, 220, 40), 24)
	_find.placeholder_text = tr("type a name")
	_find.text_changed.connect(_on_find_changed)
	_find.text_submitted.connect(func(_t): _close_find())
	_status = StatusScreen.new()
	_status.veil_alpha = 1.0
	_hd.frame.add_child(_status)

	if not Campaign.load_save():
		Campaign.start_new()
	Campaign.active = true
	picked = _kept_picks()
	_render()
	Sound.music("prep")


func _exit_tree() -> void:
	_free_units()


func _line_edit(rect: Rect2, max_length: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.visible = false
	edit.position = rect.position
	edit.size = rect.size
	edit.max_length = max_length
	var field := StyleBoxFlat.new()
	field.bg_color = Color(UiTheme.NAVY_BOTTOM, 1.0)
	field.border_color = UiTheme.GOLD
	field.set_border_width_all(1)
	field.set_content_margin_all(8)
	edit.add_theme_stylebox_override("normal", field)
	edit.add_theme_stylebox_override("focus", field)
	edit.add_theme_color_override("caret_color", UiTheme.GOLD_BRIGHT)
	_screen.add_child(edit)
	return edit


# --- Input --------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var up := event.is_action_pressed("ui_up", true)
	var down := event.is_action_pressed("ui_down", true)
	var left := event.is_action_pressed("ui_left", true)
	var right := event.is_action_pressed("ui_right", true)
	var accept := event.is_action_pressed("confirm")
	var cancel := event.is_action_pressed("cancel")
	var info := event.is_action_pressed("unit_info")
	# Q/E in the Shop: the next unit to compare with, or to sell from.
	var cycle := 0
	if mode == "shop":
		cycle = int(event.is_action_pressed("zoom_in")) - int(event.is_action_pressed("zoom_out"))
	# C: details or comparison.
	var toggle: bool = mode in ["shop", "ranch_who"] and event.is_action_pressed("danger_zone")
	if _rename.visible:
		if cancel:
			_rename.visible = false
			_render()
			get_viewport().set_input_as_handled()
		return
	if _find.visible:
		if cancel or accept or up or down:
			_close_find()
			get_viewport().set_input_as_handled()
		return
	var find: bool = mode == "list" and event is InputEventKey and event.pressed and not event.echo \
		and (event as InputEventKey).physical_keycode == KEY_F
	if not (up or down or left or right or accept or cancel or info or find or cycle != 0 or toggle):
		return
	get_viewport().set_input_as_handled()
	if _help.visible:
		_help.visible = false
		Sound.play("cancel")
		_render()
		return
	if find:
		_open_find()
		return
	if info and mode == "stable" and index < Campaign.all_mounts().size():
		_start_rename(Campaign.all_mounts()[index].mount)
		return
	# A greyed-out option plays only "invalid" (in _accept), not "confirm" first.
	if not (accept and _unavailable() != ""):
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
	if cycle != 0:
		_cycle_shop(cycle)
		_render()
		return
	if toggle:
		comparing = not comparing
		_render()
		return
	if up or down or left or right:
		_move(Vector2i(int(right) - int(left), int(down) - int(up)))
	elif accept:
		_accept()
	elif cancel:
		_back()
	_render()


## Arrows: Up/Down move through rows; Left/Right move across the grid, between
## columns (Convoy, Trade) or tabs (Shop, List).
func _move(step: Vector2i) -> void:
	if mode in GRID_MODES and mode != "items_cmd":
		index = UnitGrid.moved(index, _row_count(), step)
		return
	if step.y != 0:
		index = wrapi(index + step.y, 0, maxi(1, _row_count()))
		return
	match mode:
		"items":
			column = 1 - column
			index = mini(index, maxi(0, _row_count() - 1))
		"trade":
			if held.x >= 0 or not _trade_items(1 - column).is_empty():
				column = 1 - column
				index = mini(index, _row_count() - 1)
		"shop", "repair":
			var tab := wrapi((2 if mode == "repair" else column) + step.x, 0, SHOP_TABS.size())
			mode = "repair" if tab == 2 else "shop"
			column = tab if tab < 2 else 0
			index = 0
		"list":
			list_tab = wrapi(list_tab + step.x, 0, LIST_TABS.size())
			index = 0


func _accept() -> void:
	var why := _unavailable()
	if why != "":
		message = why
		Sound.play("invalid")
		return
	match mode:
		"menu":
			match MENU[index]:
				"Pick Units":
					_enter("pick")
				"Items":
					_enter("items_unit")
				"Shop":
					column = 0
					sell_from = ""
					_enter("shop")
				"Ranch":
					_enter("ranch")
				"Stable":
					_ride_return = "stable"
					_enter("stable")
				"Promote":
					_enter("promote_unit")
				"Status":
					_enter("status_unit")
				"Check Map":
					_go_to_map(true)
				"Fight!":
					_go_to_map(false)
				"Quit":
					Campaign.active = false
					get_tree().change_scene_to_file(MenuScreen.CAMPAIGN_SCENE)
		"pick":
			_toggle_pick(_army_names()[index])
		"items_unit":
			current_unit = _army_names()[index]
			_enter("items_cmd")
		"items_cmd":
			match ITEM_COMMANDS[index]:
				"Trade":
					_enter("trade_partner")
				"Convoy":
					column = 0
					_enter("items")
				"List":
					list_tab = 0
					find_text = ""
					_enter("list")
				"Give All":
					_give_all()
		"items":
			_move_item()
		"list":
			_take_listed()
		"trade_partner":
			trade_partner = _trade_partners()[index]
			held = Vector2i(-1, -1)
			_enter("trade")
			column = 0 if not _trade_items(0).is_empty() else 1
		"trade":
			_trade()
		"shop":
			_shop()
		"shop_who":
			_buy_for()
		"repair":
			_repair()
		"ranch":
			_pick_steed()
		"ranch_who":
			_buy_steed()
		"stable":
			var mounts := Campaign.all_mounts()
			if index < mounts.size():
				if mounts[index].rider != "":
					var problem := Campaign.dismount_problem(mounts[index].rider)
					if problem != "":
						message = problem
						return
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
			var unit_name: String = _army_names()[index]
			if Campaign.can_promote(Campaign.army_unit(unit_name)):
				current_unit = unit_name
				_enter("promote_class")
			else:
				message = tr("{unit} can promote at Lv {lv}.").format({"unit": Campaign.shown_name(unit_name),
					"lv": Classes.first_promotion_level(Campaign.army_unit(unit_name).unit_class)})
		"promote_class":
			var options := Campaign.promotion_options(Campaign.army_unit(current_unit))
			var gains := Campaign.promote(current_unit, options[index])
			Campaign.save()
			message = tr("{unit} is now a {class}!").format({"unit": current_unit, "class": options[index]}) + " " + _gains_text(gains)
			_enter("promote_unit")
			index = maxi(0, _army_names().find(current_unit))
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
		_help.position = Vector2(60, FOOTER_Y - 16 - _help.get_combined_minimum_size().y)
		_help.visible = true


## The units listed in this mode, in row order (empty where the rows aren't units).
func _list_units() -> Array:
	match mode:
		"pick", "items_unit", "status_unit", "stable_rider", "promote_unit":
			return _army_names()
		"trade_partner":
			return _trade_partners()
	return []


## The item on the highlighted row, or {} where the rows aren't items.
func _highlighted_item() -> Dictionary:
	var list := []
	match mode:
		"items":
			list = Campaign.army_unit(current_unit).items if column == 0 else Campaign.convoy
		"list":
			list = _list_rows().map(func(r): return r.item)
		"trade":
			list = _trade_items(column)
		"shop":
			if column == 0:
				var stock := Campaign.shop_offers()
				return Items.make(stock[index].item) if index < stock.size() else {}
			list = _sell_list()
		"shop_who":
			return Items.make(Campaign.shop_offers()[_buying].item)
		"repair":
			list = _repairables().map(func(r): return r[1])
	return list[index] if index < list.size() else {}


func _back() -> void:
	match mode:
		"items_cmd":
			_enter("items_unit")
			index = maxi(0, _army_names().find(current_unit))
		"items", "list", "trade_partner":
			var command: String = {"items": "Convoy", "list": "List", "trade_partner": "Trade"}[mode]
			_enter("items_cmd")
			index = ITEM_COMMANDS.find(command)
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
			index = maxi(0, _army_names().find(current_unit))
		"shop_who":
			mode = "shop"
			index = _buying
			_buying = -1
		"ranch_who":
			mode = "ranch"
			index = _buying
			_buying = -1
		"stable_rider":
			_enter(_ride_return)
		"stable_class":
			if _ride_return == "ranch":
				# Bought already: no rider after all.
				message = tr("{mount} waits in the stable.").format({"mount": _mount.name})
				_enter("ranch")
			else:
				_enter("stable" if _mount.is_empty() else "stable_rider")
		_:
			var from := mode
			if from == "pick":
				Campaign.put_first(picked)
			_enter("menu")
			index = maxi(0, MENU.find({"pick": "Pick Units", "items_unit": "Items", "shop": "Shop", "repair": "Shop",
				"ranch": "Ranch", "stable": "Stable", "promote_unit": "Promote", "status_unit": "Status"}.get(from, "")))


func _enter(new_mode: String) -> void:
	mode = new_mode
	index = 0


# --- Actions -------------------------------------------------------------------------

func _toggle_pick(unit_name: String) -> void:
	var d := Campaign.army_unit(unit_name)
	var slots: int = Campaign.chapter_data().deploy.size()
	if picked.has(unit_name):
		if d.is_lord:
			message = tr("Your Leader must fight.")
			Sound.play("invalid")
		else:
			picked.erase(unit_name)
	elif Campaign.away(unit_name) != "":
		message = tr("{unit} is still recovering.").format({"unit": Campaign.shown_name(unit_name)}) if Campaign.away(unit_name) == "wounded" \
			else tr("{unit} is away this chapter.").format({"unit": Campaign.shown_name(unit_name)})
		Sound.play("invalid")
	elif picked.size() >= slots:
		message = tr("Only %d units can deploy.") % slots
		Sound.play("invalid")
	else:
		picked.append(unit_name)


func _move_item() -> void:
	var d := Campaign.army_unit(current_unit)
	if column == 0 and index < d.items.size():
		message = tr("{item} is in the convoy.").format({"item": d.items[index].name})
		Campaign.store_item(current_unit, index)
	elif column == 1 and index < Campaign.convoy.size():
		var item_name: String = Campaign.convoy[index].name
		if Campaign.take_item(current_unit, index):
			message = tr("{unit} took {item}.").format({"unit": current_unit, "item": item_name})
		else:
			message = tr("{unit} can't carry more.").format({"unit": current_unit})
			Sound.play("invalid")
	Campaign.save()
	index = clampi(index, 0, maxi(0, _row_count() - 1))


## Give All: everything current_unit carries goes into the convoy.
func _give_all() -> void:
	var d := Campaign.army_unit(current_unit)
	var count: int = d.items.size()
	while not d.items.is_empty():
		Campaign.store_item(current_unit, 0)
	Campaign.save()
	message = tr("{unit} gave {count} items to the convoy.").format({"unit": current_unit, "count": count})


## The List's rows: {"item", "owner" (a unit's name, "" for the convoy), "slot" (its
## index there)}: current_unit's items, then the convoy's, then everyone else's, in
## the tab's category (every one while searching), matching the search.
func _list_rows() -> Array:
	var rows := []
	var owners: Array = [current_unit, ""]
	for n in _army_names():
		if n != current_unit:
			owners.append(n)
	var tab: String = "all" if find_text != "" else LIST_TABS[list_tab][0]
	for owner: String in owners:
		var items: Array = Campaign.convoy if owner == "" else Campaign.army_unit(owner).items
		for i in items.size():
			var it: Dictionary = items[i]
			if tab != "all" and _category(it) != tab:
				continue
			if find_text != "" and not tr(it.name).to_lower().contains(find_text.to_lower()):
				continue
			rows.append({"item": it, "owner": owner, "slot": i})
	return rows


## The List tab an item goes under: its weapon type, "rings", or "items".
static func _category(item: Dictionary) -> String:
	if Items.is_weapon(item):
		return item.type
	return "rings" if item.get("kind", "") == "ring" else "items"


## Z in the List: takes the highlighted item for current_unit (from the convoy or
## another unit), or puts one of its own into the convoy.
func _take_listed() -> void:
	var rows := _list_rows()
	if index >= rows.size():
		return
	var row: Dictionary = rows[index]
	var item_name: String = row.item.name
	var d := Campaign.army_unit(current_unit)
	if row.owner == current_unit:
		Campaign.store_item(current_unit, row.slot)
		message = tr("{item} is in the convoy.").format({"item": item_name})
	elif d.items.size() >= Unit.MAX_ITEMS:
		message = tr("{unit} can't carry more.").format({"unit": current_unit})
		Sound.play("invalid")
		return
	elif row.owner == "":
		Campaign.take_item(current_unit, row.slot)
		message = tr("{unit} took {item}.").format({"unit": current_unit, "item": item_name})
	else:
		var from: Array = Campaign.army_unit(row.owner).items
		d.items.append(from[row.slot])
		from.remove_at(row.slot)
		message = tr("{unit} took {item} from {owner}.").format({"unit": current_unit, "item": item_name, "owner": row.owner})
	Campaign.save()
	index = clampi(index, 0, maxi(0, _row_count() - 1))


func _open_find() -> void:
	_find.text = find_text
	_find.visible = true
	_find.grab_focus()
	_find.caret_column = _find.text.length()
	_render()


func _close_find() -> void:
	_find.visible = false
	_find.release_focus()
	_render()


func _on_find_changed(text: String) -> void:
	find_text = text.strip_edges()
	index = 0
	_render()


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
		# The other side's first empty slot (the same row when that side is full).
		var count := _trade_items(column).size()
		index = count if count < Unit.MAX_ITEMS else index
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


## Buy: asks who gets the highlighted stock item ("shop_who"), if it can be had. Sell:
## sells the highlighted item of the convoy or sell_from's for gold.
func _shop() -> void:
	if column == 0:
		var stock := Campaign.shop_offers()
		if index >= stock.size():
			return
		var why := Shop.buy_problem(stock[index], Campaign.gold)
		if why != "":
			message = why
			Sound.play("invalid")
			return
		_buying = index
		mode = "shop_who"
		index = maxi(0, _recipients().find(shop_for))
		return
	var list := _sell_list()
	if index >= list.size():
		return
	var item: Dictionary = list[index]
	var price := Items.sell_price(item)
	if price <= 0:
		message = tr("{item} can't be sold.").format({"item": item.name})
		Sound.play("invalid")
		return
	Campaign.gold += price
	list.remove_at(index)
	message = tr("Sold {item} for {price} gold.").format({"item": item.name, "price": price})
	index = clampi(index, 0, maxi(0, list.size() - 1))
	Campaign.save()


## Buys the item "shop_who" is buying for the highlighted recipient: the convoy, or a
## unit with room.
func _buy_for() -> void:
	var entry: Dictionary = Campaign.shop_offers()[_buying]
	var who: String = _recipients()[index]
	if who != "" and Campaign.army_unit(who).items.size() >= Unit.MAX_ITEMS:
		message = tr("{unit} can't carry any more.").format({"unit": who})
		Sound.play("invalid")
		return
	Campaign.gold -= Items.cost(entry.item)
	Shop.take(entry)
	if who == "":
		Campaign.convoy.append(Items.make(entry.item))
		message = tr("Bought {item}: it's in the convoy.").format({"item": entry.item})
	else:
		Campaign.army_unit(who).items.append(Items.make(entry.item))
		message = tr("Bought {item} for {unit}.").format({"item": entry.item, "unit": who})
	shop_for = who
	mode = "shop"
	index = _buying
	_buying = -1
	Campaign.save()


## Q/E in the Shop: Buy's next unit to compare a weapon with, Sell's next place to sell
## from.
func _cycle_shop(step: int) -> void:
	if column == 0:
		var users := _users(_highlighted_item())
		if comparing and users.size() > 1:
			compare_unit = users[wrapi(users.find(_compared(users)) + step, 0, users.size())]
	else:
		var sources := [""] + _army_names()
		sell_from = sources[wrapi(sources.find(sell_from) + step, 0, sources.size())]
		index = 0


## What Sell lists: the convoy, or sell_from's items.
func _sell_list() -> Array:
	return Campaign.convoy if sell_from == "" else Campaign.army_unit(sell_from).items


## The army units who can use weapon `it`, in army order (nobody, for other items).
func _users(it: Dictionary) -> Array:
	if it.is_empty() or not Items.is_weapon(it):
		return []
	return _army_names().filter(func(n: String) -> bool: return _unit(n).can_wield(it))


## Who Buy compares with: compare_unit when it's one of `users`, else the first.
func _compared(users: Array) -> String:
	return compare_unit if users.has(compare_unit) else users[0] if not users.is_empty() else ""


## Who can get the item being bought: the convoy (""), then the units who can use it,
## then everyone else.
func _recipients() -> Array:
	var users := _users(Items.make(Campaign.shop_offers()[_buying].item))
	return [""] + users + _army_names().filter(func(n: String) -> bool: return not users.has(n))


## Ranch: asks who rides the highlighted steed ("ranch_who"), if the gold is there.
func _pick_steed() -> void:
	var stock := Campaign.ranch_offers()
	if index >= stock.size():
		return
	if stock[index].price > Campaign.gold:
		message = tr("Not enough gold for {mount}.").format({"mount": stock[index].mount.name})
		Sound.play("invalid")
		return
	_buying = index
	mode = "ranch_who"
	index = 0


## Buys the steed "ranch_who" is buying into the stable, then puts the highlighted unit
## on it (asking its class when there's a choice); the stable row leaves it there.
func _buy_steed() -> void:
	var offer: Dictionary = Campaign.ranch_offers()[_buying]
	var who: String = _ranch_riders()[index]
	if who != "":
		var problem := Campaign.ride_problem(who, offer.mount)
		if problem != "":
			message = problem
			Sound.play("invalid")
			return
	_mount = Campaign.buy_steed(offer)
	_buying = -1
	if who == "":
		message = tr("{mount} is in the stable.").format({"mount": _mount.name})
		_enter("ranch")
		return
	current_unit = who
	_ride_return = "ranch"
	if Campaign.mount_options(who, _mount).size() > 1:
		_enter("stable_class")
	else:
		_switch("")


## Who can get the steed being bought: the stable (""), then the units that can ride it,
## then everyone else.
func _ranch_riders() -> Array:
	var m: Dictionary = Campaign.ranch_offers()[_buying].mount
	var names := _army_names()
	var able := names.filter(func(n: String) -> bool: return Campaign.ride_problem(n, m) == "")
	return [""] + able + names.filter(func(n: String) -> bool: return not able.has(n))


func _repair() -> void:
	var list := _repairables()
	if index >= list.size():
		return
	var it: Dictionary = list[index][1]
	var price := Items.repair_cost(it)
	if price > Campaign.gold:
		message = tr("Not enough gold: {item} costs {price} to repair.").format({"item": it.name, "price": price})
		Sound.play("invalid")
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
	var kept := Campaign.deployed.filter(func(n): return not Campaign.army_unit(n).is_empty() and Campaign.away(n) == "")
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


# --- Lists -----------------------------------------------------------------------------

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
	_enter(_ride_return)


## Why the highlighted menu entry or item command can't be used now ("" if it can):
## those are greyed out, and Z on one says why.
func _unavailable(i := index) -> String:
	match mode:
		"menu":
			match MENU[i]:
				"Ranch":
					if Campaign.ranch_offers().is_empty():
						return tr("No steeds for sale.")
				"Stable":
					if Campaign.all_mounts().is_empty():
						return tr("The army has no mounts.")
				"Promote":
					if _promotable().is_empty():
						return tr("Nobody is ready to promote (Lv %d).") % Campaign.rule("promotion_levels").tier1
		"items_cmd":
			var carries: bool = not Campaign.army_unit(current_unit).items.is_empty()
			match ITEM_COMMANDS[i]:
				"Trade":
					if _trade_partners().is_empty():
						return tr("There's nobody to trade with.")
				"Convoy":
					if not carries and Campaign.convoy.is_empty():
						return tr("{unit} carries nothing, and the convoy is empty.").format({"unit": current_unit})
				"List":
					if Campaign.convoy.is_empty() and Campaign.army.all(func(d): return d.items.is_empty()):
						return tr("The army has no items.")
				"Give All":
					if not carries:
						return tr("{unit} carries nothing.").format({"unit": current_unit})
	return ""


func _promotable() -> Array:
	return Campaign.army.filter(func(d): return Campaign.can_promote(d)).map(func(d): return d.unit_name)


func _row_count() -> int:
	match mode:
		"menu":
			return MENU.size()
		"pick", "items_unit", "status_unit", "promote_unit", "stable_rider":
			return Campaign.army.size()
		"items_cmd":
			return ITEM_COMMANDS.size()
		"trade_partner":
			return _trade_partners().size()
		"trade":
			# Plus the empty slot an item held from the other side can go to.
			var count := _trade_items(column).size()
			return count + 1 if held.x >= 0 and held.x != column and count < Unit.MAX_ITEMS else count
		"items":
			return Campaign.army_unit(current_unit).items.size() if column == 0 else Campaign.convoy.size()
		"list":
			return _list_rows().size()
		"shop":
			return Campaign.shop_offers().size() if column == 0 else _sell_list().size()
		"shop_who":
			return _recipients().size()
		"repair":
			return _repairables().size()
		"ranch":
			return Campaign.ranch_offers().size()
		"ranch_who":
			return _ranch_riders().size()
		"stable":
			return Campaign.all_mounts().size()
		"stable_class":
			return _switch_options().size()
		"promote_class":
			return Campaign.promotion_options(Campaign.army_unit(current_unit)).size()
	return 0


func _gains_text(gains: Dictionary) -> String:
	var parts := []
	for key in gains:
		if gains[key] > 0:
			parts.append("%s+%d" % [tr(Experience.STAT_LABELS[key]), gains[key]])
	return " ".join(parts)


## How many of `item_name` the army and convoy have.
func _owned(item_name: String) -> int:
	var n := Campaign.convoy.filter(func(it): return it.name == item_name).size()
	for d in Campaign.army:
		n += d.items.filter(func(it): return it.name == item_name).size()
	return n


# --- Rendering -------------------------------------------------------------------------

func _free_units() -> void:
	for u: Unit in _units.values():
		u.free()
	_units = {}


func _unit(unit_name: String) -> Unit:
	return _units.get(unit_name)


func _render() -> void:
	_free_units()
	for d in Campaign.army:
		_units[d.unit_name] = SaveGame.unit_from_dict(d)
	for c in _view.get_children():
		c.free()
	_view.visible = mode != "status"
	_find.visible = _find.visible and mode == "list"
	if mode == "status":
		return
	var chapter := Campaign.chapter_data()
	var titles := {  # i18n
		"menu": "Battle Preparations", "pick": "Pick Units", "items_unit": "Items", "items_cmd": "Items",
		"items": "Convoy", "list": "List", "trade_partner": "Trade", "trade": "Trade", "shop": "Shop", "shop_who": "Shop",
		"repair": "Shop", "ranch": "Ranch", "ranch_who": "Ranch", "stable": "Stable", "stable_rider": "Stable", "stable_class": "Stable",
		"promote_unit": "Promote", "promote_class": "Promote", "status_unit": "Status",
	}
	var title := PrepUi.label(_view, tr(titles.get(mode, "")), Vector2(40, 22), &"NameLabel", 34)
	# Beside it: the chapter, or whose items these are.
	var subtitle: String = tr(chapter.name)
	if mode in ["items", "list", "trade"]:
		subtitle = tr("for %s") % current_unit if mode == "list" else ""
	PrepUi.label(_view, subtitle, Vector2(60 + title.get_combined_minimum_size().x, 38), &"CaptionLabel")
	match mode:
		"menu":
			_render_menu(chapter)
		"pick", "items_unit", "items_cmd", "trade_partner", "status_unit", "stable_rider", "promote_unit":
			_render_grid_mode(chapter)
		"items":
			_render_convoy()
		"list":
			_render_list()
		"trade":
			_render_trade()
		"shop", "shop_who", "repair":
			_render_shop()
		"ranch", "ranch_who":
			_render_ranch()
		"stable":
			_render_stable()
		"stable_class", "promote_class":
			_render_class_choice()
	_render_footer()


func _render_footer() -> void:
	var text := message
	if text == "":
		text = _unavailable()
		if text == "":
			match mode:
				"menu":
					var help: String = PICK_HELP_NO_LORD if MENU[index] == "Pick Units" and _lord_name() == "" \
						else MENU_HELP[MENU[index]]
					text = tr(help).format({"lord": _lord_name(), "lv": Campaign.rule("promotion_levels").tier1})
				"items_cmd":
					text = tr(ITEM_COMMAND_HELP[ITEM_COMMANDS[index]])
	var foot := PrepUi.label(_view, text, Vector2(40, FOOTER_Y), &"SubLabel", 19)
	# Gold marks what just happened; why an option is greyed out stays plain, as on hover.
	if message != "" and message != _unavailable():
		foot.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	# The key hints in a row, then moved so the last one ends at the margin.
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(row)
	var x := 0.0
	for h: Array in _hints():
		x += PrepUi.key_hint(row, h[0], tr(h[1]), Vector2(x, 0))
	row.position = Vector2(SIZE.x - 40 - x + 24, FOOTER_Y)
	_help.visible = _help.visible and mode != "status"


## [[key, what it does]] for the footer.
func _hints() -> Array:
	match mode:
		"menu":
			return [["Z", "Select"]]
		"pick":
			return [["Z", "Deploy / Bench"], ["D", "Status"], ["X", "Back"]]
		"items_unit", "trade_partner", "status_unit", "stable_rider", "promote_unit":
			return [["Z", "Choose"], ["D", "Status"], ["X", "Back"]]
		"items":
			return [["Z", "Move"], ["←→", "Unit / Convoy"], ["D", "Help"], ["X", "Back"]]
		"list":
			return [["←→", "Type"], ["Z", "Take" if index >= _list_rows().size() or _list_rows()[index].owner != current_unit else "Store"],
				["F", "Find"], ["D", "Help"], ["X", "Back"]]
		"trade":
			return [["Z", "Pick up" if held.x < 0 else "Swap / Give"], ["←→", "Side"], ["D", "Help"],
				["X", "Back" if held.x < 0 else "Put back"]]
		"shop", "repair":
			var hints := [["←→", "Buy / Sell / Repair"]]
			var users := _users(_highlighted_item()) if mode == "shop" and column == 0 else []
			if mode == "shop" and column == 1:
				hints.append(["Q/E", "From"])
			elif not users.is_empty():
				hints.append(["C", "Details" if comparing else "Compare"])
				if comparing and users.size() > 1:
					hints.append(["Q/E", "Who"])
			return hints + [["Z", SHOP_TABS[2 if mode == "repair" else column]], ["D", "Help"], ["X", "Leave"]]
		"shop_who":
			return [["Z", "Buy"], ["D", "Help"], ["X", "Back"]]
		"ranch":
			return [["Z", "Buy"], ["X", "Leave"]]
		"ranch_who":
			return [["C", "Record" if comparing else "Compare"], ["Z", "Buy"], ["X", "Back"]]
		"stable":
			return [["Z", "Assign / Unassign"], ["D", "Rename"], ["X", "Back"]]
	return [["Z", "Choose"], ["X", "Back"]]


func _lord_name() -> String:
	for d in Campaign.army:
		if d.is_lord:
			return d.unit_name
	return ""


## A list's rows in `rect`, scrolled to keep `selected` (-1: none) in view; `row(i,
## rect)` draws row i. Records the shown range in shown_rows[c].
func _list(c: int, rect: Rect2, count: int, selected: int, row: Callable, row_h := LIST_ROW) -> void:
	var fits := maxi(1, int(rect.size.y / row_h))
	var first := 0
	if count > fits and selected >= 0:
		first = clampi(selected - fits / 2, 0, count - fits)
	var end := mini(count, first + fits)
	shown_rows[c] = Vector2i(first, end)
	for i in range(first, end):
		var r := Rect2(rect.position.x, rect.position.y + (i - first) * row_h, rect.size.x, row_h)
		if i == selected:
			PrepUi.band(_view, Rect2(r.position.x - 30, r.position.y, r.size.x + 44, row_h))
		row.call(i, r)
	if first > 0:
		PrepUi.label(_view, "▲", Vector2(rect.position.x - 50, rect.position.y - 4), &"CaptionLabel")
	if end < count:
		PrepUi.label(_view, "▼", Vector2(rect.position.x - 50, rect.position.y + (end - first - 1) * row_h + row_h - 20), &"CaptionLabel")


# --- The menu --------------------------------------------------------------------------

func _render_menu(chapter: Dictionary) -> void:
	var nav := Rect2(40, 96, 300, 560)
	PrepUi.panel(_view, nav)
	var promotable := _promotable().size()
	var badges := {
		"Pick Units": "%d/%d" % [picked.size(), chapter.deploy.size()],
		"Stable": str(Campaign.all_mounts().size()) if not Campaign.all_mounts().is_empty() else "",
		"Promote": tr("%d ready") % promotable if promotable > 0 else "",
	}
	for i in MENU.size():
		var y := nav.position.y + 22 + i * 52 + (10 if i >= MENU.find("Check Map") else 0)
		if i == MENU.find("Check Map"):
			PrepUi.rule(_view, Vector2(nav.position.x + 28, y - 8), nav.size.x - 56)
		if i == index:
			PrepUi.band(_view, Rect2(nav.position.x + 10, y, nav.size.x - 20, 46))
		var l := PrepUi.label(_view, tr(MENU[i]), Vector2(nav.position.x + 46, y + 4), &"TitleLabel", 23)
		if _unavailable(i) != "":
			l.add_theme_color_override("font_color", PrepUi.FADED)
		elif i != index:
			l.add_theme_color_override("font_color", UiTheme.TEXT)
		if badges.get(MENU[i], "") != "":
			PrepUi.label_right(_view, badges[MENU[i]], nav.end.x - 28, y + 8, &"SubLabel", 18)

	var info := Rect2(372, 96, 868, 420)
	PrepUi.panel(_view, info)
	var x := info.position.x + 30
	var obj := Objectives.of(chapter)
	PrepUi.label(_view, tr("Victory"), Vector2(x, info.position.y + 22), &"CaptionLabel")
	# The objective's text can wrap: each line goes below the last, and the map takes
	# what room is left.
	var victory := PrepUi.wrapped(_view, Objectives.victory_text(obj), Vector2(x, info.position.y + 42), info.size.x - 60, &"", 24)
	var defeat := PrepUi.wrapped(_view, tr("Defeat: {text}").format({"text": Objectives.defeat_text(obj, Objectives.has_lord(chapter))}),
		Vector2(x, victory.position.y + PrepUi.text_height(victory) + 4), info.size.x - 60, &"SubLabel", 19)
	var preview := Minimap.new()
	preview.position = Vector2(x, defeat.position.y + PrepUi.text_height(defeat) + 14)
	preview.size = Vector2(560, info.end.y - 24 - preview.position.y)
	preview.level = chapter
	_view.add_child(preview)
	preview.add_legend(_view, Vector2(x + 590, preview.position.y + 4))

	var enemies: int = chapter.get("enemies", []).size()
	var later := 0
	for r: Dictionary in chapter.get("reinforcements", []):
		later += r.units.size()
	var tiles := [
		["Deployed", str(picked.size()), "/ %d" % chapter.deploy.size()],
		["Gold", PrepUi.thousands(Campaign.gold), ""],
		["Enemies", str(enemies), tr("+%d later") % later if later > 0 else ""],
		["Convoy", str(Campaign.convoy.size()), tr("items")],
	]
	var tile_w := (868.0 - 3 * 16) / 4
	for i in tiles.size():
		var r := Rect2(372 + i * (tile_w + 16), 536, tile_w, 120)
		PrepUi.panel(_view, r)
		PrepUi.label(_view, tr(tiles[i][0]), r.position + Vector2(22, 20), &"CaptionLabel")
		var v := PrepUi.label(_view, tiles[i][1], r.position + Vector2(22, 44), &"NameLabel", 34)
		if tiles[i][2] != "":
			PrepUi.label(_view, tiles[i][2], r.position + Vector2(30 + v.get_combined_minimum_size().x, 58), &"SubLabel", 18)


# --- The unit grid (Pick Units and every menu that picks a unit) -------------------------

func _render_grid_mode(chapter: Dictionary) -> void:
	PrepUi.panel(_view, GRID_PANEL)
	var names := _trade_partners() if mode == "trade_partner" else _army_names()
	var grid := UnitGrid.new()
	grid.position = GRID_PANEL.position + Vector2(24, 26)
	grid.size = GRID_PANEL.size - Vector2(48, 52)
	var selected := index if mode != "items_cmd" else maxi(0, names.find(current_unit))
	grid.selected = selected
	for n: String in names:
		grid.entries.append(_grid_entry(n))
	_view.add_child(grid)
	grid.refresh()
	if names.is_empty():
		return
	var shown: String = names[clampi(selected, 0, names.size() - 1)]
	match mode:
		"pick":
			var counter := Rect2(940, 22, 300, 54)
			PrepUi.panel(_view, counter)
			PrepUi.label(_view, tr("Deploying"), counter.position + Vector2(22, 18), &"CaptionLabel")
			PrepUi.label_right(_view, tr("%d of %d") % [picked.size(), chapter.deploy.size()], counter.end.x - 22,
				counter.position.y + 10, &"TitleLabel", 26)
			_render_unit_detail(_unit(shown))
		"items_unit", "items_cmd", "trade_partner":
			_render_inventory(_unit(shown))
		"stable_rider":
			_render_unit_detail(_unit(shown), Campaign.ride_problem(shown, _mount))
		_:
			_render_unit_detail(_unit(shown))


## A unit's card in this mode's grid (see UnitGrid).
func _grid_entry(unit_name: String) -> Dictionary:
	var u := _unit(unit_name)
	var d := Campaign.army_unit(unit_name)
	var e := {"unit": u, "bright": true}
	match mode:
		"pick":
			e.bright = picked.has(unit_name)
			if d.is_lord:
				e.tag = tr("Leader")
			elif Campaign.away(unit_name) != "":
				e.tag = tr("Recovering") if Campaign.away(unit_name) == "wounded" else tr("Away")
				e.tag_color = PrepUi.WARN
		"items_unit", "items_cmd", "trade_partner":
			e.pips = d.items.size()
		"stable_rider":
			e.bright = Campaign.ride_problem(unit_name, _mount) == ""
			if not d.mount.is_empty():
				e.tag = tr("Rides %s") % d.mount.name
		"promote_unit":
			e.bright = Campaign.can_promote(d)
			if e.bright:
				e.tag = tr("Ready")
				e.tag_color = PrepUi.GOOD
	return e


## The side panel for a unit: portrait, name, class and race, level, what this menu
## says about it, HP, stats and items. `problem`: why it can't (the Stable's rider).
func _render_unit_detail(u: Unit, problem := "") -> void:
	PrepUi.panel(_view, SIDE_PANEL)
	var x := SIDE_PANEL.position.x + 26
	var top := SIDE_PANEL.position.y + 24
	var w := SIDE_PANEL.size.x - 52
	PrepUi.portrait(_view, u, Rect2(x, top, 144, 120))
	var tx := x + 162
	PrepUi.label(_view, u.display_name(), Vector2(tx, top), &"NameLabel", 28)
	PrepUi.label(_view, "%s · %s" % [tr(u.unit_class), tr(u.race)], Vector2(tx, top + 40), &"", 20)
	PrepUi.label(_view, tr("Lv %d") % u.level + "   " + tr("Exp %d") % u.exp_points, Vector2(tx, top + 68), &"SubLabel", 18)
	var state := ""
	var state_color := UiTheme.DIM
	if problem != "":
		state = problem
		state_color = PrepUi.WARN
	elif mode == "pick":
		if Campaign.away(u.unit_name) != "":
			state = tr("Recovering: sits out this chapter") if Campaign.away(u.unit_name) == "wounded" \
				else tr("Away this chapter")
			state_color = PrepUi.WARN
		elif picked.has(u.unit_name):
			state = tr("Deploying")
			state_color = PrepUi.GOOD
		else:
			state = tr("Staying behind")
	elif mode == "promote_unit":
		var d := Campaign.army_unit(u.unit_name)
		if Campaign.can_promote(d):
			state = tr("Can become: %s") % ", ".join(Campaign.promotion_options(d).map(func(c): return tr(c)))
			state_color = PrepUi.GOOD
		else:
			state = tr("Promotes at Lv %d") % Classes.first_promotion_level(d.unit_class)
	if state != "":
		var s := PrepUi.wrapped(_view, state, Vector2(tx, top + 94), w - 162, &"", 17)
		s.add_theme_color_override("font_color", state_color)
	PrepUi.hp_bar(_view, u, Vector2(x, top + 140), w)
	var stats := [["str", u.strength], ["int", u.intelligence], ["dex", u.dexterity], ["agi", u.agility],
		["lck", u.luck], ["def", u.defense], ["mov", u.mov_text()], ["mp", u.max_mp]]
	var col_w := (w - 26) / 2.0
	for i in stats.size():
		var sx := x + (i % 2) * (col_w + 26)
		var sy := top + 180 + floori(i / 2.0) * 32
		var cap: String = "Mov" if stats[i][0] == "mov" else Experience.STAT_LABELS[stats[i][0]]
		PrepUi.label(_view, tr(cap), Vector2(sx, sy + 6), &"CaptionLabel", 14)
		PrepUi.label_right(_view, str(stats[i][1]), sx + col_w, sy, &"", 20)
		PrepUi.rule(_view, Vector2(sx, sy + 30), col_w, 0.15)
	PrepUi.label(_view, tr("Items"), Vector2(x, top + 318), &"CaptionLabel")
	var equipped := u.equipped_index()
	for i in Unit.MAX_ITEMS:
		var it: Dictionary = u.items[i] if i < u.items.size() else {}
		PrepUi.item_row(_view, it, Rect2(x, top + 340 + i * 38, w, 38), tr("E") if i == equipped else "",
			not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))


## The side panel for Items: the unit's inventory, and below it the equipped weapon's
## numbers, or (once picked) the item commands.
func _render_inventory(u: Unit) -> void:
	PrepUi.panel(_view, SIDE_PANEL)
	var x := SIDE_PANEL.position.x + 26
	var top := SIDE_PANEL.position.y + 22
	var w := SIDE_PANEL.size.x - 52
	PrepUi.portrait(_view, u, Rect2(x, top, 96, 80))
	PrepUi.label(_view, u.display_name(), Vector2(x + 112, top + 2), &"NameLabel", 26)
	PrepUi.label(_view, "%s · %s" % [tr(u.unit_class), tr("Lv %d") % u.level], Vector2(x + 112, top + 40), &"SubLabel", 18)
	PrepUi.label(_view, tr("Carrying"), Vector2(x + w - 90, top + 4), &"CaptionLabel", 13)
	PrepUi.label_right(_view, "%d / %d" % [u.items.size(), Unit.MAX_ITEMS], x + w, top + 24, &"TitleLabel", 24)
	var rows_top := top + 100
	PrepUi.rule(_view, Vector2(x, rows_top), w, 0.25)
	var equipped := u.equipped_index()
	for i in Unit.MAX_ITEMS:
		var it: Dictionary = u.items[i] if i < u.items.size() else {}
		PrepUi.item_row(_view, it, Rect2(x + 10, rows_top + 4 + i * 44, w - 20, 44), tr("E") if i == equipped else PrepUi.wear_note(it),
			not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))
	var bottom := rows_top + 4 + Unit.MAX_ITEMS * 44 + 14
	if mode == "items_cmd":
		PrepUi.rule(_view, Vector2(x, bottom - 6), w, 0.25)
		for i in ITEM_COMMANDS.size():
			var y := bottom + 4 + i * 46
			if i == index:
				PrepUi.band(_view, Rect2(x - 10, y, w + 20, 44))
			var l := PrepUi.label(_view, tr(ITEM_COMMANDS[i]), Vector2(x + 30, y + 6), &"TitleLabel", 21)
			if _unavailable(i) != "":
				l.add_theme_color_override("font_color", PrepUi.FADED)
			elif i != index:
				l.add_theme_color_override("font_color", UiTheme.TEXT)
	elif equipped >= 0:
		PrepUi.weapon_cells(_view, u.items[equipped], Vector2(x, bottom + 4), w)
		PrepUi.label(_view, tr("Equipped: %s") % u.items[equipped].name, Vector2(x, bottom + 76), &"SubLabel", 18)


# --- Convoy, List, Trade -------------------------------------------------------------------

func _render_convoy() -> void:
	var u := _unit(current_unit)
	var left := Rect2(40, 96, 560, 560)
	var right := Rect2(624, 96, 616, 560)
	PrepUi.panel(_view, left)
	PrepUi.panel(_view, right)
	PrepUi.portrait(_view, u, Rect2(left.position.x + 26, left.position.y + 22, 96, 80))
	PrepUi.label(_view, current_unit, left.position + Vector2(138, 24), &"NameLabel", 26)
	PrepUi.label(_view, "%s · %d / %d" % [tr(u.unit_class), u.items.size(), Unit.MAX_ITEMS], left.position + Vector2(138, 62), &"SubLabel", 18)
	var rows := Rect2(left.position.x + 56, left.position.y + 130, left.size.x - 82, Unit.MAX_ITEMS * LIST_ROW)
	PrepUi.rule(_view, rows.position - Vector2(30, 6), rows.size.x + 30, 0.25)
	var items: Array = Campaign.army_unit(current_unit).items
	_list(0, rows, Unit.MAX_ITEMS, index if column == 0 else -1, _inventory_row.bind(items, u))
	PrepUi.label(_view, tr("Convoy"), right.position + Vector2(30, 24), &"TitleLabel", 26)
	PrepUi.label_right(_view, tr("%d items") % Campaign.convoy.size(), right.end.x - 30, right.position.y + 30, &"SubLabel", 19)
	var crows := Rect2(right.position.x + 56, right.position.y + 80, right.size.x - 82, 460)
	PrepUi.rule(_view, crows.position - Vector2(30, 6), crows.size.x + 30, 0.25)
	if Campaign.convoy.is_empty():
		PrepUi.label(_view, tr("(empty)"), crows.position + Vector2(44, 8), &"SubLabel")
	_list(1, crows, Campaign.convoy.size(), index if column == 1 else -1, _inventory_row.bind(Campaign.convoy, u))


## Row i of `items` (an empty slot past its end), greyed when `u` can't use it.
func _inventory_row(i: int, r: Rect2, items: Array, u: Unit) -> void:
	var it: Dictionary = items[i] if i < items.size() else {}
	PrepUi.item_row(_view, it, r, PrepUi.wear_note(it), not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))


func _render_list() -> void:
	var u := _unit(current_unit)
	var panel := Rect2(40, 96, 800, 560)
	PrepUi.panel(_view, panel)
	# Find: the search box, or what's being searched for.
	var find_box := Rect2(940, 22, 300, 52)
	PrepUi.panel(_view, find_box)
	PrepUi.label(_view, tr("Find"), find_box.position + Vector2(20, 17), &"CaptionLabel")
	if not _find.visible:
		var shown := PrepUi.label(_view, find_text if find_text != "" else tr("F to search"), find_box.position + Vector2(76, 10), &"", 20)
		if find_text == "":
			shown.add_theme_color_override("font_color", PrepUi.FADED)
	# Tabs: an icon and how many items each has (dimmed while searching).
	var counts := {}
	var saved_find := find_text
	find_text = ""
	var saved_tab := list_tab
	for t in LIST_TABS.size():
		list_tab = t
		counts[t] = _list_rows().size()
	list_tab = saved_tab
	find_text = saved_find
	var tx := panel.position.x + 24
	for t in LIST_TABS.size():
		var active := t == list_tab and find_text == ""
		var w := 88.0
		if active:
			PrepUi.box(_view, Rect2(tx, panel.position.y + 10, w, 52), Color(UiTheme.GOLD, 0.18))
			PrepUi.box(_view, Rect2(tx, panel.position.y + 60, w, 2), UiTheme.GOLD_PALE)
		var tint := UiTheme.GOLD_BRIGHT if active else UiTheme.DIM
		PrepUi.icon(_view, ClassIcon.ICONS[LIST_TABS[t][1]].pixels, Vector2(tx + 16, panel.position.y + 25), PrepUi.ICON, tint)
		var c := PrepUi.label(_view, str(counts[t]), Vector2(tx + 44, panel.position.y + 22), &"", 18)
		c.add_theme_color_override("font_color", tint)
		tx += w + 4
	PrepUi.rule(_view, Vector2(panel.position.x + 14, panel.position.y + 62), panel.size.x - 28, 0.4)
	var heading: String = tr("Results for \"%s\"") % find_text if find_text != "" else tr(LIST_TABS[list_tab][2])
	PrepUi.label(_view, heading, Vector2(panel.position.x + 30, panel.position.y + 76), &"CaptionLabel")
	PrepUi.label(_view, tr("Uses"), Vector2(panel.position.x + 470, panel.position.y + 76), &"CaptionLabel")
	PrepUi.label(_view, tr("Held by"), Vector2(panel.position.x + 570, panel.position.y + 76), &"CaptionLabel")
	var rows := _list_rows()
	var rect := Rect2(panel.position.x + 56, panel.position.y + 104, panel.size.x - 82, 440)
	if rows.is_empty():
		PrepUi.label(_view, tr("Nothing here."), rect.position + Vector2(44, 8), &"SubLabel")
	_list(0, rect, rows.size(), index, _list_row.bind(rows, u))
	# The highlighted item.
	var side := Rect2(864, 96, 376, 560)
	PrepUi.panel(_view, side)
	if index < rows.size():
		_render_item_detail(rows[index].item, side, tr("in the convoy") if rows[index].owner == "" else tr("held by %s") % rows[index].owner, u)


## Row i of the List: the item and its uses (the unit's own tinted), then who holds it.
func _list_row(i: int, r: Rect2, rows: Array, u: Unit) -> void:
	var row: Dictionary = rows[i]
	var it: Dictionary = row.item
	if row.owner == current_unit:
		PrepUi.box(_view, Rect2(r.position.x - 30, r.position.y + 2, r.size.x + 44, r.size.y - 4), Color(0.5, 0.7, 1.0, 0.08))
	PrepUi.item_row(_view, it, Rect2(r.position.x, r.position.y, 460, r.size.y), PrepUi.wear_note(it),
		Items.is_weapon(it) and not u.can_wield(it))
	var owner_x := r.position.x + 490
	if row.owner == "":
		PrepUi.box(_view, Rect2(owner_x + 4, r.position.y + 11, 22, 22), CONVOY_CHIP)
	else:
		PrepUi.token(_view, _unit(row.owner), Rect2(owner_x, r.position.y + 7, 30, 30))
	var h := PrepUi.label(_view, tr("Convoy") if row.owner == "" else row.owner, Vector2(owner_x + 40, r.position.y + 6), &"", 20)
	if row.owner == "":
		h.add_theme_color_override("font_color", CONVOY_TEXT)


## An item's panel: icon, name, where it is, its numbers and help, and whether `u`
## (if any) can use it.
func _render_item_detail(it: Dictionary, rect: Rect2, where: String, u: Unit = null) -> void:
	PrepUi.item_detail(_view, it, rect, where, u)


func _render_trade() -> void:
	var sides := [current_unit, trade_partner]
	var arrow := PrepUi.label(_view, "⇄", Vector2(0, 420), &"TitleLabel", 34)
	arrow.size.x = SIZE.x
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for c in 2:
		var u := _unit(sides[c])
		var panel := Rect2(80 + c * 600, 250, 520, 390)
		PrepUi.portrait(_view, u, Rect2(panel.position.x + (40 if c == 0 else panel.size.x - 240), 70, 200, 166))
		PrepUi.panel(_view, panel)
		PrepUi.label(_view, u.display_name(), panel.position + Vector2(28, 20), &"NameLabel", 26)
		PrepUi.label_right(_view, "%s · %d / %d" % [tr(u.unit_class), u.items.size(), Unit.MAX_ITEMS], panel.end.x - 28,
			panel.position.y + 26, &"SubLabel", 17)
		var items := _trade_items(c)
		var rows := Rect2(panel.position.x + 56, panel.position.y + 70, panel.size.x - 82, Unit.MAX_ITEMS * 52)
		PrepUi.rule(_view, rows.position - Vector2(30, 6), rows.size.x + 30, 0.25)
		var selected := index if c == column else -1
		_list(c, rows, Unit.MAX_ITEMS, selected, _trade_row.bind(c, u), 52.0)
		# Swapping or handing over: warn when the receiver can't use the weapon.
		if held.x >= 0 and held.x != c and c == column:
			var it: Dictionary = _trade_items(held.x)[held.y]
			if Items.is_weapon(it) and not u.can_wield(it):
				var strip := Rect2(panel.position.x + 26, panel.end.y - 52, panel.size.x - 52, 36)
				PrepUi.box(_view, strip, Color(PrepUi.WARN, 0.12), Color(PrepUi.WARN, 0.5))
				var warn := PrepUi.label(_view, tr("{unit} can't use {type}s.").format({"unit": u.display_name(), "type": tr(str(it.type))}),
					strip.position + Vector2(12, 4), &"", 18)
				warn.add_theme_color_override("font_color", PrepUi.WARN)
	if held.x >= 0:
		message = message if message != "" else tr("Holding {item}, from {unit}.").format({"item": _trade_items(held.x)[held.y].name,
			"unit": sides[held.x]})


## Row i of Trade column `c` (`u`'s items); the held item is outlined where it was.
func _trade_row(i: int, r: Rect2, c: int, u: Unit) -> void:
	var items := _trade_items(c)
	var it: Dictionary = items[i] if i < items.size() else {}
	var is_held := held == Vector2i(c, i)
	if is_held:
		PrepUi.box(_view, Rect2(r.position.x - 24, r.position.y + 3, r.size.x + 32, r.size.y - 6), Color.TRANSPARENT,
			Color(UiTheme.GOLD_PALE, 0.7))
	var note := tr("held") if is_held else PrepUi.wear_note(it)
	PrepUi.item_row(_view, it, r, note, is_held or not it.is_empty() and Items.is_weapon(it) and not u.can_wield(it))


# --- Shop ------------------------------------------------------------------------------------

func _render_shop() -> void:
	var tab := 2 if mode == "repair" else column
	var keeper: Dictionary = Campaign.chapter_data().get("shop_keeper", {})
	var says := message if message != "" else Shop.keeper_line(keeper, ["buy", "sell", "repair"][tab])
	PrepUi.shop_strip(_view, Rect2(40, 96, 876, 80), keeper, says, message != "")
	var it := _highlighted_item()
	var cost := 0
	if not it.is_empty():
		cost = -Items.cost(it.name) if tab == 0 else Items.sell_price(it) if tab == 1 else -Items.repair_cost(it)
	PrepUi.gold_box(_view, Rect2(940, 96, 300, 80), Campaign.gold, cost)

	var panel := Rect2(40, 196, 720, 460)
	PrepUi.panel(_view, panel)
	var side := Rect2(784, 196, 456, 460)
	if mode == "shop_who":
		_render_recipients(panel, side, it)
		return
	var tx := panel.position.x + 24
	for t in SHOP_TABS.size():
		var l := PrepUi.label(_view, tr(SHOP_TABS[t]), Vector2(tx + 20, panel.position.y + 18), &"TitleLabel", 21)
		var w := l.get_combined_minimum_size().x + 40
		if t == tab:
			var back := PrepUi.box(_view, Rect2(tx, panel.position.y + 10, w, 46), Color(UiTheme.GOLD, 0.18))
			PrepUi.box(_view, Rect2(tx, panel.position.y + 54, w, 2), UiTheme.GOLD_PALE)
			_view.move_child(back, l.get_index())
		else:
			l.add_theme_color_override("font_color", UiTheme.DIM)
		tx += w + 6
	if tab == 2 and not _repairables().is_empty():
		PrepUi.label(_view, tr("%d worn") % _repairables().size(), Vector2(tx + 6, panel.position.y + 24), &"SubLabel", 17)
	PrepUi.rule(_view, Vector2(panel.position.x + 14, panel.position.y + 56), panel.size.x - 28, 0.4)
	# Sell first says where from, so its headings sit lower.
	var top := panel.position.y + 68
	if tab == 1:
		_render_sell_from(panel)
		top += 44
	var rect := Rect2(panel.position.x + 56, top + 32, panel.size.x - 82, panel.end.y - 20 - top - 32)
	# Headings: [text, x in the rows, right-aligned there (numbers) or left].
	var end := rect.size.x
	var heads: Array = [["Item", 44.0, false], ["Uses", 420.0, true], ["Owned", 544.0, true], ["Price", end, true]] if tab == 0 \
		else [["Item", 44.0, false], ["Uses", 420.0, true], ["Pays", end, true]] if tab == 1 \
		else [["Weapon", 44.0, false], ["Uses", 420.0, true], ["Held by", 444.0, false], ["Cost", end, true]]
	for h: Array in heads:
		if h[2]:
			PrepUi.label_right(_view, tr(h[0]), rect.position.x + h[1], top, &"CaptionLabel")
		else:
			PrepUi.label(_view, tr(h[0]), Vector2(rect.position.x + h[1], top), &"CaptionLabel")
	var rows: Array = Campaign.shop_offers() if tab == 0 else _sell_list() if tab == 1 else _repairables()
	if rows.is_empty():
		var empty: String = [tr("Nothing for sale."), tr("The convoy is empty.") if sell_from == "" \
			else tr("{unit} carries nothing.").format({"unit": sell_from}), tr("Every weapon is in good repair.")][tab]
		PrepUi.label(_view, empty, rect.position + Vector2(44, 8), &"SubLabel")
	_list(0, rect, rows.size(), index, _shop_list_row.bind(tab, rows))

	PrepUi.panel(_view, side)
	if it.is_empty():
		return
	var users := _users(it)
	if tab == 0 and comparing and not users.is_empty():
		_render_compare(it, side, users)
		return
	_render_item_detail(it, side, "")
	if tab == 1 and sell_from != "" and Shop.last_weapon(_unit(sell_from), index):
		var strip := Rect2(side.position.x + 22, side.end.y - 196, side.size.x - 44, 36)
		PrepUi.box(_view, strip, Color(PrepUi.WARN, 0.12), Color(PrepUi.WARN, 0.5))
		PrepUi.label(_view, tr("It's {unit}'s only weapon.").format({"unit": sell_from}), strip.position + Vector2(12, 4), &"", 18) \
			.add_theme_color_override("font_color", PrepUi.WARN)
	if Items.is_weapon(it):
		_render_users(users, "", side, side.end.y - 150)


## Sell's source: the convoy or a unit (Q/E), and how much it holds.
func _render_sell_from(panel: Rect2) -> void:
	var y := panel.position.y + 66
	var x := panel.position.x + 30
	PrepUi.label(_view, tr("From"), Vector2(x, y + 8), &"CaptionLabel")
	x += 70
	if sell_from == "":
		PrepUi.label(_view, tr("Convoy"), Vector2(x, y + 2), &"NameLabel", 21)
		PrepUi.label_right(_view, tr("%d items") % Campaign.convoy.size(), panel.end.x - 30, y + 6, &"SubLabel", 17)
		return
	var u := _unit(sell_from)
	PrepUi.token(_view, u, Rect2(x, y + 2, 30, 30))
	PrepUi.label(_view, sell_from, Vector2(x + 40, y + 2), &"NameLabel", 21)
	PrepUi.label_right(_view, "%s · %d / %d" % [tr(u.unit_class), u.items.size(), Unit.MAX_ITEMS], panel.end.x - 30, y + 6,
		&"SubLabel", 17)


## Buy's side panel for a weapon someone can use: it against the weapon the compared
## unit holds (Q/E: another of `users`), and who can use it.
func _render_compare(it: Dictionary, side: Rect2, users: Array) -> void:
	var unit_name := _compared(users)
	var u := _unit(unit_name)
	var x := side.position.x + 26
	var w := side.size.x - 52
	var y := PrepUi.item_head(_view, it, Vector2(x, side.position.y + 24))
	PrepUi.label(_view, tr("Compared with"), Vector2(x, y), &"CaptionLabel")
	if users.size() > 1:
		PrepUi.label_right(_view, "◀ Q    E ▶", x + w, y, &"CaptionLabel")
	PrepUi.token(_view, u, Rect2(x, y + 26, 30, 30))
	PrepUi.label(_view, Campaign.shown_name(unit_name), Vector2(x + 40, y + 26), &"NameLabel", 21)
	var held := Shop.compare_with(u, it)
	y += 70
	if held.is_empty():
		PrepUi.label_right(_view, tr("holds no weapon"), x + w, y - 40, &"SubLabel", 17)
		PrepUi.weapon_cells(_view, it, Vector2(x, y), w)
	else:
		PrepUi.compare(_view, it, held, Vector2(x, y), w)
	_render_users(users, unit_name, side, side.end.y - 112)


## "Who can use it": `users`' tokens and names from `y`, wrapping; `chosen` outlined.
func _render_users(users: Array, chosen: String, side: Rect2, y: float) -> void:
	PrepUi.label(_view, tr("Who can use it"), Vector2(side.position.x + 26, y), &"CaptionLabel")
	if users.is_empty():
		PrepUi.label(_view, tr("Nobody in the army."), Vector2(side.position.x + 26, y + 24), &"SubLabel", 18)
	var ux := side.position.x + 26
	var uy := y + 28
	for n: String in users:
		var name_label := PrepUi.label(_view, n, Vector2(ux + 36, uy), &"", 18)
		var name_w := name_label.get_combined_minimum_size().x
		if ux + 36 + name_w > side.end.x - 20:
			ux = side.position.x + 26
			uy += 36
			if uy > side.end.y - 40:
				name_label.free()
				break
		name_label.position = Vector2(ux + 36, uy)
		if n == chosen:
			var mark := PrepUi.box(_view, Rect2(ux - 4, uy - 3, name_w + 48, 34), Color(UiTheme.GOLD, 0.15),
				Color(UiTheme.GOLD_PALE, 0.7))
			_view.move_child(mark, name_label.get_index())
		PrepUi.token(_view, _unit(n), Rect2(ux, uy + 1, 28, 28))
		ux += 36 + name_w + 18


## "Who gets it?": the convoy, then each unit (those who can use it first), and the
## highlighted one's items with the purchase where it would go.
func _render_recipients(panel: Rect2, side: Rect2, it: Dictionary) -> void:
	PrepUi.label(_view, tr("Buy {item} for {price}?").format({"item": it.name, "price": PrepUi.thousands(Items.cost(it.name))}),
		panel.position + Vector2(30, 16), &"TitleLabel", 21)
	PrepUi.label_right(_view, tr("Who gets it"), panel.end.x - 30, panel.position.y + 22, &"CaptionLabel")
	PrepUi.rule(_view, Vector2(panel.position.x + 14, panel.position.y + 56), panel.size.x - 28, 0.4)
	var who := _recipients()
	var rect := Rect2(panel.position.x + 56, panel.position.y + 70, panel.size.x - 82, panel.size.y - 90)
	_list(0, rect, who.size(), index, _recipient_row.bind(who, it), 46.0)
	PrepUi.panel(_view, side)
	var n: String = who[index] if index < who.size() else ""
	if n == "":
		PrepUi.label(_view, tr("Convoy"), side.position + Vector2(26, 20), &"NameLabel", 26)
		PrepUi.label(_view, tr("%d items") % Campaign.convoy.size(), side.position + Vector2(26, 60), &"SubLabel", 18)
		var have := Campaign.convoy.filter(func(c: Dictionary) -> bool: return c.name == it.name).size()
		PrepUi.label(_view, tr("{n} {item} there already.").format({"n": have, "item": it.name}), side.position + Vector2(26, 100), &"", 19)
		return
	var u := _unit(n)
	PrepUi.unit_head(_view, u, side)
	var full := u.items.size() >= Unit.MAX_ITEMS
	var y := PrepUi.inventory(_view, u, side.position + Vector2(26, 90), side.size.x - 52, 44.0, {} if full else it)
	var note := tr("{unit} can't carry any more.") if full else tr("{unit} can use it.") if u.can_wield(it) \
		else tr("{unit} can't use {type}s.") if Items.is_weapon(it) else ""
	if note != "":
		var l := PrepUi.wrapped(_view, note.format({"unit": n, "type": tr(str(it.get("type", "")))}), Vector2(side.position.x + 26, y + 16),
			side.size.x - 52, &"", 18)
		l.add_theme_color_override("font_color", PrepUi.GOOD if u.can_wield(it) and not full else PrepUi.WARN)


## Row i of "Who gets it?": the convoy, or a unit with how full it is (greyed when full)
## and whether it can use the weapon.
func _recipient_row(i: int, r: Rect2, who: Array, it: Dictionary) -> void:
	var n: String = who[i]
	if n == "":
		PrepUi.label(_view, tr("Convoy"), Vector2(r.position.x + 44, r.position.y + 7), &"", 20)
		PrepUi.label_right(_view, tr("%d items") % Campaign.convoy.size(), r.end.x, r.position.y + 9, &"SubLabel", 18)
		PrepUi.rule(_view, Vector2(r.position.x, r.end.y - 1), r.size.x, 0.2)
		return
	var u := _unit(n)
	var full := u.items.size() >= Unit.MAX_ITEMS
	PrepUi.token(_view, u, Rect2(r.position.x, r.position.y + 8, 30, 30), full)
	var l := PrepUi.label(_view, n, Vector2(r.position.x + 44, r.position.y + 7), &"", 20)
	if u.can_wield(it):
		PrepUi.label(_view, tr("can use"), Vector2(r.position.x + 260, r.position.y + 10), &"SubLabel", 17) \
			.add_theme_color_override("font_color", PrepUi.FADED if full else PrepUi.GOOD)
	var count := PrepUi.label_right(_view, "%d / %d" % [u.items.size(), Unit.MAX_ITEMS], r.end.x - (60 if full else 0),
		r.position.y + 9, &"SubLabel", 18)
	if full:
		l.add_theme_color_override("font_color", PrepUi.FADED)
		count.add_theme_color_override("font_color", PrepUi.FADED)
		PrepUi.label_right(_view, tr("Full"), r.end.x, r.position.y + 9, &"", 17).add_theme_color_override("font_color", PrepUi.WARN)


## Row i of the shop's `tab` from its `rows`: Buy (stock entries: how many are left when
## limited, how many the army owns, the price), Sell (what it pays) or Repair (who holds
## it and the cost).
func _shop_list_row(i: int, r: Rect2, tab: int, rows: Array) -> void:
	var x0 := r.position.x
	match tab:
		0:
			var entry: Dictionary = rows[i]
			var item := Items.make(entry.item)
			var poor := Shop.buy_problem(entry, Campaign.gold) != ""
			var left := Shop.left(entry)
			var note := "" if left < 0 else tr("sold out") if left == 0 else tr("%d left") % left
			PrepUi.item_row(_view, item, Rect2(r.position.x, r.position.y, 420, r.size.y), note, poor)
			PrepUi.label_right(_view, str(_owned(entry.item)), x0 + 44 + 500, r.position.y + 6, &"SubLabel", 19)
			var p := PrepUi.label_right(_view, PrepUi.thousands(Items.cost(entry.item)), r.end.x, r.position.y + 6, &"", 20)
			p.add_theme_color_override("font_color", PrepUi.FADED if poor else UiTheme.GOLD_BRIGHT)
		1:
			var item: Dictionary = rows[i]
			var price := Items.sell_price(item)
			_shop_row(item, r, price <= 0)
			PrepUi.label_right(_view, PrepUi.thousands(price) if price > 0 else "—", r.end.x, r.position.y + 6, &"", 20)
		2:
			var item: Dictionary = rows[i][1]
			_shop_row(item, r, false)
			PrepUi.label(_view, tr(rows[i][0]), Vector2(x0 + 44 + 400, r.position.y + 6), &"SubLabel", 19)
			var price := Items.repair_cost(item)
			var p := PrepUi.label_right(_view, PrepUi.thousands(price), r.end.x, r.position.y + 6, &"", 20)
			p.add_theme_color_override("font_color", PrepUi.FADED if price > Campaign.gold else UiTheme.GOLD_BRIGHT)


## A shop row: the item (greyed when it can't be bought or sold) and its uses.
func _shop_row(item: Dictionary, r: Rect2, faded: bool) -> void:
	PrepUi.item_row(_view, item, Rect2(r.position.x, r.position.y, 420, r.size.y), PrepUi.wear_note(item), faded)


# --- Stable, class choices ---------------------------------------------------------------

func _render_stable() -> void:
	var panel := Rect2(40, 96, 720, 560)
	PrepUi.panel(_view, panel)
	var mounts := Campaign.all_mounts()
	var rect := Rect2(panel.position.x + 56, panel.position.y + 30, panel.size.x - 82, 500)
	if mounts.is_empty():
		PrepUi.label(_view, tr("No mounts yet."), rect.position + Vector2(0, 8), &"SubLabel")
	_list(0, rect, mounts.size(), index, _stable_row.bind(mounts), 56.0)
	PrepUi.panel(_view, SIDE_PANEL)
	if index >= mounts.size():
		return
	PrepUi.mount_card(_view, mounts[index].mount, SIDE_PANEL)


## The Ranch: its keeper and the funds on top, the steeds for sale (buying one: who rides
## it) on the left, and the steed's record beside them.
func _render_ranch() -> void:
	var stock := Campaign.ranch_offers()
	var keeper := Campaign.ranch_keeper()
	var says := message if message != "" else Ranch.keeper_line(keeper)
	PrepUi.shop_strip(_view, Rect2(40, 96, 876, 80), keeper, says, message != "")
	var at := _buying if mode == "ranch_who" else index
	var offer: Dictionary = stock[at] if at >= 0 and at < stock.size() else {}
	PrepUi.gold_box(_view, Rect2(940, 96, 300, 80), Campaign.gold, 0 if offer.is_empty() else -offer.price)
	var panel := Rect2(40, 196, 720, 460)
	var side := Rect2(784, 196, 456, 460)
	PrepUi.panel(_view, panel)
	PrepUi.panel(_view, side)
	if mode == "ranch_who":
		_render_riders(panel, side, offer)
		return
	PrepUi.label(_view, tr("Steeds for sale"), panel.position + Vector2(30, 16), &"TitleLabel", 21)
	PrepUi.rule(_view, Vector2(panel.position.x + 14, panel.position.y + 56), panel.size.x - 28, 0.4)
	var rect := Rect2(panel.position.x + 56, panel.position.y + 70, panel.size.x - 82, panel.size.y - 90)
	if stock.is_empty():
		PrepUi.label(_view, tr("Sold out."), rect.position + Vector2(0, 8), &"SubLabel")
	_list(0, rect, stock.size(), index, _ranch_row.bind(stock), 52.0)
	if not offer.is_empty():
		PrepUi.mount_card(_view, offer.mount, side, offer.price, Campaign.gold)


## Row i of the Ranch: the steed, its species and level, and its price (greyed if it's too
## much).
func _ranch_row(i: int, r: Rect2, stock: Array) -> void:
	var m: Dictionary = stock[i].mount
	var labels := [
		PrepUi.label(_view, m.name, Vector2(r.position.x, r.position.y + 6), &"NameLabel", 21),
		PrepUi.label(_view, "%s · %s" % [tr(m.species), tr("Lv %d") % m.level], Vector2(r.position.x + 220, r.position.y + 10), &"SubLabel", 18),
		PrepUi.label_right(_view, PrepUi.thousands(stock[i].price), r.end.x, r.position.y + 8, &"", 20)]
	labels[2].add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	if stock[i].price > Campaign.gold:
		for l: Label in labels:
			l.add_theme_color_override("font_color", PrepUi.FADED)


## "Who rides it?": the stable, then each unit (those who can ride it first), and the
## steed's record beside them, or (C) against the mount the highlighted unit rides now.
func _render_riders(panel: Rect2, side: Rect2, offer: Dictionary) -> void:
	PrepUi.label(_view, tr("Buy {mount} for {price}?").format({"mount": offer.mount.name, "price": PrepUi.thousands(offer.price)}),
		panel.position + Vector2(30, 16), &"TitleLabel", 21)
	PrepUi.label_right(_view, tr("Who rides it"), panel.end.x - 30, panel.position.y + 22, &"CaptionLabel")
	PrepUi.rule(_view, Vector2(panel.position.x + 14, panel.position.y + 56), panel.size.x - 28, 0.4)
	var who := _ranch_riders()
	var rect := Rect2(panel.position.x + 56, panel.position.y + 70, panel.size.x - 82, panel.size.y - 90)
	_list(0, rect, who.size(), index, _rider_row.bind(who, offer.mount), 46.0)
	var n: String = who[index] if index < who.size() else ""
	if comparing and n != "":
		_render_steed_compare(offer, n, side)
	else:
		PrepUi.mount_card(_view, offer.mount, side, offer.price, Campaign.gold, "" if n == "" else Campaign.ride_problem(n, offer.mount))


## Row i of "Who rides it?": the stable, or a unit with the class it would ride as and
## where the mount it rides now goes; greyed, with why, when it can't.
func _rider_row(i: int, r: Rect2, who: Array, m: Dictionary) -> void:
	var n: String = who[i]
	if n == "":
		PrepUi.label(_view, tr("Stable"), Vector2(r.position.x + 44, r.position.y + 7), &"", 20)
		PrepUi.label_right(_view, tr("%d steeds there") % Campaign.stable.size(), r.end.x, r.position.y + 9, &"SubLabel", 17)
		PrepUi.rule(_view, Vector2(r.position.x, r.end.y - 1), r.size.x, 0.2)
		return
	var problem := Campaign.ride_problem(n, m)
	PrepUi.token(_view, _unit(n), Rect2(r.position.x, r.position.y + 8, 30, 30), problem != "")
	var l := PrepUi.label(_view, n, Vector2(r.position.x + 44, r.position.y + 7), &"", 20)
	var note := problem
	if problem == "":
		var options := Campaign.mount_options(n, m)
		note = tr("as {class}").format({"class": tr(options[0])}) if options.size() == 1 else tr("a class to choose")
		var rides: Dictionary = Campaign.army_unit(n).get("mount", {})
		if not rides.is_empty():
			note += " · " + tr("{mount} to the stable").format({"mount": rides.name})
	var nl := PrepUi.label_right(_view, note, r.end.x, r.position.y + 10, &"SubLabel", 17)
	if problem != "":
		l.add_theme_color_override("font_color", PrepUi.FADED)
		nl.add_theme_color_override("font_color", Color(PrepUi.WARN, 0.8))


## C on "Who rides it?": the steed against the mount unit `n` rides now.
func _render_steed_compare(offer: Dictionary, n: String, side: Rect2) -> void:
	var m: Dictionary = offer.mount
	var x := side.position.x + 26
	var w := side.size.x - 52
	var y := side.position.y + 20
	PrepUi.label(_view, m.name, Vector2(x, y), &"NameLabel", 26)
	PrepUi.label_right(_view, "%s, %s · %s" % [tr(m.species), tr(m.gender), tr("Lv %d") % m.level], x + w, y + 8, &"SubLabel", 17)
	y += 52
	PrepUi.token(_view, _unit(n), Rect2(x, y, 30, 30))
	PrepUi.label(_view, n, Vector2(x + 40, y), &"NameLabel", 20)
	var rides: Dictionary = Campaign.army_unit(n).get("mount", {})
	if rides.is_empty():
		PrepUi.label_right(_view, tr("on foot now"), x + w, y + 4, &"SubLabel", 17)
		PrepUi.wrapped(_view, tr("{unit} rides nothing to compare with. C: the record.").format({"unit": n}),
			Vector2(x, y + 50), w, &"", 18)
		return
	PrepUi.label_right(_view, tr("rides {mount}, {species} Lv {lv}").format({"mount": rides.name, "species": tr(rides.species),
		"lv": rides.level}), x + w, y + 4, &"SubLabel", 17)
	PrepUi.mount_compare(_view, m, rides, Vector2(x, y + 50), w)


## Row i of the Stable: the mount, its species and level, and its rider. Greyed when
## it's bound to its rider (Inseparable); Z on it says why.
func _stable_row(i: int, r: Rect2, mounts: Array) -> void:
	var m: Dictionary = mounts[i].mount
	var rider: String = mounts[i].rider
	var labels := [
		PrepUi.label(_view, m.name, Vector2(r.position.x, r.position.y + 6), &"NameLabel", 21),
		PrepUi.label(_view, "%s · %s" % [tr(m.species), tr("Lv %d") % m.level], Vector2(r.position.x + 220, r.position.y + 10), &"SubLabel", 18),
		PrepUi.label_right(_view, tr("Ridden by %s") % rider if rider != "" else tr("Free"), r.end.x, r.position.y + 10, &"", 18)]
	labels[2].add_theme_color_override("font_color", UiTheme.TEXT if rider != "" else PrepUi.GOOD)
	if rider != "" and Campaign.inseparable(rider):
		for l: Label in labels:
			l.add_theme_color_override("font_color", UiTheme.DIM)


## Stable (a mount's class for its rider) and Promote (the new class): the options,
## and what the highlighted one gives.
func _render_class_choice() -> void:
	var panel := Rect2(40, 96, 720, 560)
	PrepUi.panel(_view, panel)
	var options := _switch_options() if mode == "stable_class" else Campaign.promotion_options(Campaign.army_unit(current_unit))
	var heading := tr("Promote {unit} to:").format({"unit": current_unit}) if mode == "promote_class" \
		else tr("{unit} on foot becomes:").format({"unit": current_unit}) if _mount.is_empty() \
		else tr("{unit} riding {mount} becomes:").format({"unit": current_unit, "mount": _mount.name})
	PrepUi.label(_view, heading, panel.position + Vector2(30, 26), &"TitleLabel", 24)
	var rect := Rect2(panel.position.x + 56, panel.position.y + 80, panel.size.x - 82, 440)
	_list(0, rect, options.size(), index, _class_row.bind(options), 52.0)
	PrepUi.panel(_view, SIDE_PANEL)
	if index >= options.size():
		return
	var x := SIDE_PANEL.position.x + 26
	var y := SIDE_PANEL.position.y + 24
	var data := Classes.get_data(options[index])
	PrepUi.label(_view, tr(options[index]), Vector2(x, y), &"NameLabel", 28)
	y += 52
	PrepUi.label(_view, tr("Weapons"), Vector2(x, y), &"CaptionLabel")
	var wx := x
	for w in data.weapons:
		PrepUi.icon(_view, ClassIcon.for_weapon_type(w), Vector2(wx, y + 28), PrepUi.ICON)
		wx += 30 + PrepUi.label(_view, tr(str(w).capitalize()), Vector2(wx + 28, y + 22), &"", 19).get_combined_minimum_size().x + 14
	y += 70
	if mode == "promote_class":
		PrepUi.label(_view, tr("Gains"), Vector2(x, y), &"CaptionLabel")
		var bonus := Classes.promotion_bonus(options[index])
		var gy := y + 26
		for key in bonus:
			if bonus[key] > 0:
				PrepUi.label(_view, tr(Experience.STAT_LABELS.get(key, key)), Vector2(x, gy + 4), &"CaptionLabel", 14)
				var g := PrepUi.label_right(_view, "+%d" % bonus[key], x + 404, gy, &"", 20)
				g.add_theme_color_override("font_color", PrepUi.GOOD)
				gy += 32
	else:
		PrepUi.wrapped(_view, tr("A promoted unit picks this once, for good."), Vector2(x, y), 404, &"SubLabel", 18)


## Row i of a class choice: the class's icon and name.
func _class_row(i: int, r: Rect2, options: Array) -> void:
	PrepUi.icon(_view, ClassIcon.for_class(options[i]), Vector2(r.position.x, r.position.y + 12), PrepUi.ICON)
	PrepUi.label(_view, tr(options[i]), Vector2(r.position.x + 36, r.position.y + 6), &"NameLabel", 22)
