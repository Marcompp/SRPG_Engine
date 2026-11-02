class_name BattleUI
extends CanvasLayer
## HUD: unit/terrain info, action menu, combat forecast, phase banner, end screen, and
## the full-screen views (dialogue, unit list, status, options). All of it is on one HD
## layer (UiLayer, Gilded Night: docs/ui_theme.md), laid out in HD units (1280x720 at
## 640x360) and stacked in the order it's added.

var menu_options: Array[String] = []
## Entries greyed out: index -> why (show_menu sets it).
var menu_disabled := {}
var menu_index := 0
## Optional prompt shown above the menu options (e.g. the end-turn warning).
var _menu_title := ""
## Level-up windows wait for confirm; the test suite turns this off (2 s timeout instead).
var level_up_waits := true
## The fighters' numbers during a fight (see show_combat).
var combat_hud: CombatHud
## Dialogue box for map events (see BattleEvents).
var dialogue: DialogueBox
## Events' backgrounds and fades, under the dialogue box.
var backdrop: SceneBackdrop
## The camera, for placing panels away from the cursor (the battle sets it).
var camera: BattleCamera
signal level_up_confirmed
## False in tests: notices close on their own, as under the "notices" option's Auto.
var notices_wait := true
signal notice_confirmed
signal notice_closed
var _fast_forward: Label

## Everything this shows, in HD units.
var _hd: UiLayer
## Unit card: face, name, class and level, HP (and MP) bars, then the equipped weapon
## with the unit's statuses, and its Atk, Hit, Avo and Crit (CARD_NUMBERS).
var _card: PanelContainer
var _face: Panel
var _face_icon: ClassIcon
var _face_letter: Label
var _card_name: Label
var _card_sub: Label
var _hp_bar: GildedBar
var _hp_text: Label
var _mp_row: HBoxContainer
var _mp_bar: GildedBar
var _mp_text: Label
var _weapon_icon: ClassIcon
var _weapon_name: Label
var _weapon_uses: Label
## A square per status (named after it), at the end of the weapon row.
var _card_statuses: HBoxContainer
## The value label for each of CARD_NUMBERS.
var _card_numbers: Array[Label] = []
## What the unit is carrying, or who's aboard (hidden when there's nothing).
var _card_notes: Label
## Terrain window: the terrain's name and its bonus (or a breakable tile's HP).
var _terrain: PanelContainer
var _terrain_name: Label
var _terrain_bonus: Label
var _menu: PanelContainer
var _menu_prompt: Label
## One label per visible menu row (MENU_ROWS); the selected one holds the cursor.
var _menu_rows: Array[Label] = []
var _menu_cursor: DiamondCursor
var _forecast: PanelContainer
## Forecast grid cells, indexed [row][column]; column 0 is the row header.
var _forecast_cells: Array = []
var _spell_forecast: PanelContainer
var _spell_label: Label
## A map preview beside the menu, for the highlighted entry (the rewind menu's turns):
## (index) -> [caption, Minimap board]. Unset: no preview.
var menu_board := Callable()
## Called with the highlighted entry's index whenever it changes (and when the menu
## opens): the battle menus show that action's range on the map.
var menu_highlight := Callable()
var _board_panel: PanelContainer
var _board_caption: Label
var _board_map: Minimap
## The Items list and the Trade window (ItemWindow).
var item_window: ItemWindow
## Whose items the Items list shows (null: it's closed), and the row it keeps
## highlighted while that item's commands are open (-1: it follows the menu).
var _items_unit: Unit
var _items_fixed := -1
var _items_right := true
var _level_up: PanelContainer
var _level_title: Label
## [name, value, gain] labels for each stat: {key: [Label, Label, Label]}.
var _level_rows := {}
## While the level-up window is still revealing its gains (confirm skips to the end).
var _revealing := false
var _skip_reveal := false
## EXP window (player units): a bar that fills as EXP comes in, FE style, and a
## thinner one under it for the unit's mount.
var _exp: PanelContainer
var _exp_bar: GildedBar
var _exp_text: Label
## The rider's row ([caption, bar, points]) and the mount's ([name, bar, points]).
var _exp_row: Array[Control] = []
var _mount_exp_row: Array[Control] = []
var _mount_exp_bar: GildedBar
var _mount_exp_text: Label
## The frame the EXP tick last sounded on (both bars filling tick once).
var _exp_ticked := -1
var _banner: GildedBanner
var _notice: PanelContainer
var _notice_icon: ClassIcon
var _notice_text: Label
## GBA-style unit info screen.
var status_screen: StatusScreen
## Sortable table of every unit (map menu > Units).
var unit_list: UnitListScreen
## Map menu > Options.
var options_screen: OptionsScreen
var _objective: PanelContainer
var _objective_label: Label
var _objective_map: Minimap
## Holds the map's legend, rebuilt for what's on it.
var _objective_legend: Control
## Objective window on the map (Options: Objective window): the goal and the turn.
var _goal: PanelContainer
var _goal_text: Label
var _goal_turn: Label

## Gap between HUD windows and the screen edge, in HD units.
const MARGIN := 28
const MENU_ROW_HEIGHT := 44
## The unit card's numbers, as on the info screen's (Combat.base_*).
const CARD_NUMBERS: Array[String] = ["Atk", "Hit", "Avo", "Crit"]  # i18n
const MP_FROM := Color8(84, 132, 220)
const MP_TO := Color8(170, 200, 255)
const EXP_FROM := Color8(196, 150, 60)
const EXP_TO := Color8(250, 228, 150)
## The mount's EXP bar, and its level-up window's title: a saddle-leather tan.
const MOUNT_EXP_FROM := Color8(150, 100, 60)
const MOUNT_EXP_TO := Color8(232, 190, 130)
## Seconds the EXP bar takes per point it fills (at least EXP_MIN_FILL in all).
const EXP_FILL_PER_POINT := 0.016
const EXP_MIN_FILL := 0.2
## Seconds between each stat's gain appearing in the level-up window.
const STAT_REVEAL_STEP := 0.16
## Seconds a notice stays up when it doesn't wait for Z.
const NOTICE_SECONDS := 1.5
## The level-up window's stats, in pairs across: each row matches a body stat with a
## magic or fortune one. Gains appear down the left column, then the right.
const LEVEL_UP_LAYOUT := [["hp", "mp"], ["str", "int"], ["dex", "lck"], ["agi", "def"]]
## A mount's level-up window: the same, without HP and MP (see Mounts.STATS).
const MOUNT_LEVEL_UP_LAYOUT := [["str", "int"], ["dex", "lck"], ["agi", "def"]]


func _ready() -> void:
	# Above the map's Atmosphere layer (1).
	layer = 2
	_hd = UiLayer.new(layer)
	add_child(_hd)

	_card = _make_card()
	_terrain = _make_terrain()
	_goal = _make_goal()
	_menu = _make_menu()
	_forecast = _make_forecast()
	_spell_label = Label.new()
	_spell_forecast = _make_panel(_spell_label)
	_level_up = _make_level_up()
	_notice = _make_notice()
	_exp = _make_exp()
	_objective = _make_objective()
	combat_hud = CombatHud.new()
	_hd.root.add_child(combat_hud)
	_board_panel = _make_board_panel()
	item_window = ItemWindow.new()
	_hd.root.add_child(item_window)
	_hd.root.move_child(item_window, _menu.get_index())  # the item's commands go over it
	# Full-screen views over the HUD; the status screen over the unit list, which opens it.
	backdrop = SceneBackdrop.new()
	_hd.root.add_child(backdrop)
	dialogue = DialogueBox.new()
	_hd.root.add_child(dialogue)
	_hd.root.move_child(_hd.frame, -1)  # the menus' frame over the HUD and dialogue
	unit_list = UnitListScreen.new()
	_hd.frame.add_child(unit_list)
	status_screen = StatusScreen.new()
	_hd.frame.add_child(status_screen)
	options_screen = OptionsScreen.new()
	_hd.frame.add_child(options_screen)

	_fast_forward = Label.new()
	_fast_forward.visible = false
	_fast_forward.theme_type_variation = "CaptionLabel"
	_fast_forward.add_theme_font_size_override("font_size", 18)
	_fast_forward.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	_fast_forward.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_fast_forward.add_theme_constant_override("outline_size", 6)
	_hd.root.add_child(_fast_forward)
	_fast_forward.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_fast_forward.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	_banner = GildedBanner.new()
	_banner.visible = false
	_hd.root.add_child(_banner)


## A HUD window holding `content`, hidden until placed.
func _make_panel(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.add_child(content)
	_hd.root.add_child(panel)
	return panel


func _label(parent: Control, variation := &"", text := "") -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	parent.add_child(label)
	return label


func _make_card() -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	column.add_child(head)
	# Face: a placeholder until units have portraits (team color, class icon or initial).
	_face = Panel.new()
	_face.custom_minimum_size = Vector2(76, 76)
	_face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(_face)
	_face_icon = ClassIcon.new()
	_face.add_child(_face_icon)
	_face_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_face_letter = _label(_face)
	_face_letter.add_theme_font_override("font", UiTheme.display(700))
	_face_letter.add_theme_font_size_override("font_size", 40)
	_face_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_face_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_face_letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info)
	_card_name = _label(info, &"NameLabel")
	_card_sub = _label(info, &"SubLabel")
	var hp_row := _bar_row(info, "HP")
	_hp_bar = hp_row.get_child(1)
	_hp_text = hp_row.get_child(2)
	_mp_row = _bar_row(info, "MP")
	_mp_bar = _mp_row.get_child(1)
	_mp_bar.fill_from = MP_FROM
	_mp_bar.fill_to = MP_TO
	_mp_text = _mp_row.get_child(2)
	var rule := ColorRect.new()
	rule.color = Color(UiTheme.GOLD, 0.35)
	rule.custom_minimum_size.y = 1
	column.add_child(rule)
	var weapon := HBoxContainer.new()
	weapon.add_theme_constant_override("separation", 10)
	column.add_child(weapon)
	_weapon_icon = ClassIcon.new()
	_weapon_icon.color = UiTheme.GOLD_BRIGHT
	_weapon_icon.custom_minimum_size = Vector2(24, 24)
	_weapon_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weapon.add_child(_weapon_icon)
	_weapon_name = _label(weapon)
	_weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_uses = _label(weapon, &"SubLabel")
	_weapon_uses.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_card_statuses = HBoxContainer.new()
	_card_statuses.add_theme_constant_override("separation", 6)
	weapon.add_child(_card_statuses)
	var numbers := HBoxContainer.new()
	numbers.add_theme_constant_override("separation", 0)
	column.add_child(numbers)
	for caption in CARD_NUMBERS:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 8)
		cell.custom_minimum_size.x = 108
		numbers.add_child(cell)
		_label(cell, &"CaptionLabel", tr(caption)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_card_numbers.append(_label(cell))
	_card_notes = _label(column, &"SubLabel")
	_card_notes.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	return _make_panel(column)


## A caption, a bar and a "cur / max" label in a row.
func _bar_row(parent: Control, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var label := _label(row, &"CaptionLabel", tr(caption))
	label.custom_minimum_size.x = 30
	var bar := GildedBar.new()
	bar.custom_minimum_size.x = 150
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var value := _label(row)
	value.custom_minimum_size.x = 86
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return row


func _make_terrain() -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_terrain_name = _label(column, &"TitleLabel")
	_terrain_bonus = _label(column, &"SubLabel")
	return _make_panel(column)


func _make_goal() -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_goal_text = _label(column, &"TitleLabel")
	_goal_turn = _label(column, &"SubLabel")
	return _make_panel(column)


func _make_menu() -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.custom_minimum_size.x = 250
	_menu_prompt = _label(column, &"SubLabel")
	_menu_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_prompt.custom_minimum_size.x = 340
	var selected: StyleBox = UiTheme.selected_row().duplicate()
	selected.content_margin_left = 44
	selected.content_margin_right = 24
	for i in MENU_ROWS:
		var row := _label(column)
		row.custom_minimum_size.y = MENU_ROW_HEIGHT
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_theme_stylebox_override("normal", _plain_row())
		row.set_meta("selected_style", selected)
		_menu_rows.append(row)
	# Always in the tree (on the selected row), so it's freed with the HUD.
	_menu_cursor = DiamondCursor.new()
	_menu_rows[0].add_child(_menu_cursor)
	var panel := _make_panel(column)
	# The panel's own margins are kept small so the selection band reaches its edges.
	var sb: GildedStyleBox = panel.get_theme_stylebox("panel").duplicate()
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	panel.add_theme_stylebox_override("panel", sb)
	return panel


## The MP row is only shown for spells, where current MP is the magic defense; the
## Status row only when a side's hits can inflict a status.
const FORECAST_ROWS: Array[String] = ["", "", "HP", "MP", "Dmg", "Hit", "Crit", "Status"]  # i18n
const DIM := UiTheme.DIM
const ADVANTAGE := Color8(160, 230, 120)
const DISADVANTAGE := Color8(240, 130, 110)
const EFFECTIVE := UiTheme.GOLD_BRIGHT


func _make_forecast() -> PanelContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 2)
	for row_index in FORECAST_ROWS.size():
		var row: Array[Label] = []
		for col in 3:
			var label := Label.new()
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if col == 0 else HORIZONTAL_ALIGNMENT_CENTER
			if col == 0:
				label.text = tr(FORECAST_ROWS[row_index])
				label.theme_type_variation = &"CaptionLabel"
			elif row_index == 0:
				label.theme_type_variation = &"TitleLabel"
			else:
				label.custom_minimum_size.x = 124
			label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			grid.add_child(label)
			row.append(label)
		_forecast_cells.append(row)
	return _make_panel(grid)


func _make_level_up() -> PanelContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_level_title = _label(box, &"TitleLabel")
	_level_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 2)
	for pair in LEVEL_UP_LAYOUT:
		for key: String in pair:
			_level_rows[key] = _make_level_up_stat(grid, key)
	box.add_child(grid)
	var hint := _label(box, &"SubLabel", tr("Z: continue"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return _make_panel(box)


## The notice box: an item's icon (if any) and a line, centered on the screen.
func _make_notice() -> PanelContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_notice_icon = ClassIcon.new()
	_notice_icon.custom_minimum_size = Vector2(32, 32)
	_notice_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_notice_icon)
	_notice_text = _label(row, &"TitleLabel")
	return _make_panel(row)


## One stat's name, value and gain cells in the level-up grid.
func _make_level_up_stat(grid: GridContainer, key: String) -> Array[Label]:
	var row: Array[Label] = []
	for col in 3:
		var label := Label.new()
		if col == 0:
			label.text = tr(Experience.STAT_LABELS[key])
			label.theme_type_variation = &"CaptionLabel"
			label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		elif col == 1:
			label.custom_minimum_size.x = 32
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else:
			label.add_theme_color_override("font_color", ADVANTAGE)
			label.custom_minimum_size.x = 48
		grid.add_child(label)
		row.append(label)
	return row


## "EXP", the bar and the points (0-99); under it the mount's name, its thinner bar
## and its points.
func _make_exp() -> PanelContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	var caption := _label(grid, &"CaptionLabel", tr("EXP"))
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_exp_bar = _make_exp_bar(grid, 12, EXP_FROM, EXP_TO)
	_exp_text = _label(grid)
	_exp_text.custom_minimum_size.x = 40
	_exp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_exp_row.assign([caption, _exp_bar, _exp_text])
	var mount_name := _label(grid, &"SubLabel")
	mount_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mount_name.add_theme_color_override("font_color", MOUNT_EXP_TO)
	_mount_exp_bar = _make_exp_bar(grid, 6, MOUNT_EXP_FROM, MOUNT_EXP_TO)
	_mount_exp_text = _label(grid, &"SubLabel")
	_mount_exp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mount_exp_row.assign([mount_name, _mount_exp_bar, _mount_exp_text])
	return _make_panel(grid)


func _make_exp_bar(parent: Control, height: int, from: Color, to: Color) -> GildedBar:
	var bar := GildedBar.new()
	bar.custom_minimum_size = Vector2(300, height)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.fill_from = from
	bar.fill_to = to
	parent.add_child(bar)
	return bar


## Places a panel in a screen corner; right-side panels grow leftward.
func _place(panel: Control, right: bool, bottom: bool) -> void:
	var preset := Control.PRESET_TOP_LEFT
	if right and bottom:
		preset = Control.PRESET_BOTTOM_RIGHT
	elif right:
		preset = Control.PRESET_TOP_RIGHT
	elif bottom:
		preset = Control.PRESET_BOTTOM_LEFT
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	panel.reset_size()
	panel.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, MARGIN)
	_open(panel)


## A panel centered on the screen.
func _center(panel: Control) -> void:
	panel.reset_size()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_open(panel)


## Shows a panel, easing it in if it was hidden (moving an open one doesn't replay it).
func _open(panel: Control) -> void:
	if panel.visible:
		return
	panel.visible = true
	UiTheme.appear(panel)


## Put panels on the side of the screen away from the cursor (the camera says where
## the cell is on screen, so this works on scrolled and centered maps).
func _away_right(cursor_cell: Vector2i) -> bool:
	return _cell_center(cursor_cell).x <= _hd.root.size.x / UiLayer.UNITS / 2.0


## Whether the cursor is in the top `rows` rows of the screen.
func _near_top(cursor_cell: Vector2i, rows: int) -> bool:
	return _cell_center(cursor_cell).y < rows * BattleMap.TILE


## Whether the cursor is in the bottom `rows` rows of the screen.
func _near_bottom(cursor_cell: Vector2i, rows: int) -> bool:
	return _cell_center(cursor_cell).y >= _hd.root.size.y / UiLayer.UNITS - rows * BattleMap.TILE


## Where the middle of `cell` is on screen, in game pixels.
func _cell_center(cell: Vector2i) -> Vector2:
	var corner := camera.screen_point(cell) if camera else Vector2(cell * BattleMap.TILE)
	return corner + Vector2.ONE * BattleMap.TILE / 2.0


## The unit card (when there's a unit) and the terrain window, on the side of the screen
## away from the cursor: the card at the top unless the cursor is near it, the terrain at
## the other end. `tile_hp` is the remaining HP of a breakable tile (-1 otherwise), out
## of `tile_max_hp` (BattleMap.max_tile_hp); it's shown instead of the terrain bonuses.
func update_info(unit: Unit, terrain: Dictionary, cursor_cell: Vector2i, tile_hp := -1, tile_max_hp := -1) -> void:
	_terrain_name.text = terrain.name
	# Show the bonus the unit on the tile actually gets (fliers and spirits get none).
	if tile_hp >= 0:
		_terrain_bonus.text = tr("HP %d/%d") % [tile_hp, tile_max_hp if tile_max_hp >= 0 else terrain.breakable.hp]
	elif unit and BattleMap.NO_TERRAIN_BONUS.has(unit.move_type):
		_terrain_bonus.text = tr("No bonus (%s)") % unit.move_type.capitalize()
	else:
		_terrain_bonus.text = tr("DEF %+d · AVO %+d") % [terrain.def, terrain.avo]
	var right := _away_right(cursor_cell)
	if not unit:
		_card.visible = false
		_place(_terrain, right, not _near_bottom(cursor_cell, 3))
		return
	_fill_card(unit)
	var card_bottom := _near_top(cursor_cell, 4)
	_place(_card, right, card_bottom)
	_place(_terrain, right, not card_bottom)


func _fill_card(unit: Unit) -> void:
	var face_style := StyleBoxFlat.new()
	face_style.bg_color = Factions.COLORS[unit.team].darkened(0.25)
	face_style.border_color = UiTheme.GOLD
	face_style.set_border_width_all(1)
	_face.add_theme_stylebox_override("panel", face_style)
	_face_icon.pixels = ClassIcon.for_class(unit.unit_class)
	_face_icon.queue_redraw()
	_face_letter.text = unit.token_letter() if _face_icon.pixels.is_empty() else ""
	_card_name.text = unit.unit_name
	var sub: Array[String] = [unit.unit_class, tr("Lv %d") % unit.level]
	if unit.guest:
		sub.append(tr("Guest"))
	elif unit.team == Unit.Team.PLAYER:
		sub.append(tr("EXP %d") % unit.exp_points)
	_card_sub.text = " · ".join(sub)
	_hp_bar.ratio = float(unit.hp) / maxi(1, unit.max_hp)
	_hp_text.text = "%d / %d" % [unit.hp, unit.max_hp]
	_mp_row.visible = unit.max_mp > 0
	_mp_bar.ratio = float(unit.mp) / maxi(1, unit.max_mp)
	_mp_text.text = "%d / %d" % [unit.mp, unit.max_mp]

	# The weapon row: the equipped weapon, else a caster's first spell.
	var armed := not unit.weapon.is_empty()
	_weapon_name.remove_theme_color_override("font_color")
	if armed:
		_weapon_icon.pixels = ClassIcon.for_item(unit.weapon)
		_weapon_name.text = unit.weapon.name
		_weapon_uses.text = tr("broken") if Weapons.is_broken(unit.weapon) else str(unit.weapon.uses)
	elif not unit.spells.is_empty():
		_weapon_icon.pixels = ClassIcon.for_item({"kind": "spellbook"})
		_weapon_name.text = unit.spells[0]
		_weapon_uses.text = ""
	else:
		_weapon_icon.pixels = []
		_weapon_name.text = tr("No weapon")
		_weapon_name.add_theme_color_override("font_color", UiTheme.DIM)
		_weapon_uses.text = ""
	_weapon_icon.queue_redraw()
	for square in _card_statuses.get_children():
		square.free()
	for s: String in unit.statuses:
		_card_statuses.add_child(status_square(s, 26.0))
	# Avo is the only one that doesn't need a weapon.
	var values := [Combat.base_attack(unit), Combat.base_hit(unit), Combat.base_avoid(unit), Combat.base_crit(unit)] \
		if armed else ["--", "--", Combat.base_avoid(unit), "--"]
	for i in CARD_NUMBERS.size():
		_card_numbers[i].text = str(values[i])
	var notes := unit_notes(unit)
	_card_notes.text = "\n".join(notes)
	_card_notes.visible = not notes.is_empty()


func hide_info() -> void:
	_card.visible = false
	_terrain.visible = false
	_goal.visible = false


## The objective window, on the cursor's side of the screen (the unit card and terrain
## window take the other): at the top, or the bottom when the cursor is near the top.
func show_goal(lines: Array[String], cursor_cell: Vector2i) -> void:
	_goal_text.text = lines[0]
	_goal_turn.text = lines[1]
	_place(_goal, not _away_right(cursor_cell), _near_top(cursor_cell, 3))


func hide_goal() -> void:
	_goal.visible = false


func goal_visible() -> bool:
	return _goal.visible


## `disabled`: entries greyed out (index -> why; the menus refuse them).
func show_menu(options: Array[String], cursor_cell: Vector2i, title := "", disabled := {}) -> void:
	menu_options = options
	menu_disabled = disabled
	menu_index = 0
	_menu_title = title
	_refresh_menu()
	_place(_menu, _away_right(cursor_cell), false)
	_refresh_board()


## Puts the selection on entry `index` (show_menu starts at the first).
func menu_select(index: int) -> void:
	menu_index = clampi(index, 0, maxi(0, menu_options.size() - 1))
	_refresh_menu()


func menu_move(step: int) -> void:
	if step == 0:
		return
	menu_index = wrapi(menu_index + step, 0, menu_options.size())
	_refresh_menu()


func menu_choice() -> String:
	return menu_options[menu_index]


func hide_menu() -> void:
	_menu.visible = false
	hide_items()
	menu_board = Callable()
	menu_highlight = Callable()
	_board_panel.visible = false


## The Objective window: the text, and the map as it stands beside it with the legend.
func _make_objective() -> PanelContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	_objective_label = Label.new()
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.custom_minimum_size.x = 420
	_objective_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_objective_label)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(650, 320)
	row.add_child(holder)
	_objective_map = Minimap.new()
	_objective_map.size = Vector2(480, 320)
	holder.add_child(_objective_map)
	_objective_legend = Control.new()
	_objective_legend.position.x = 500
	holder.add_child(_objective_legend)
	return _make_panel(row)


func _make_board_panel() -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_board_caption = _label(column, &"TitleLabel")
	_board_map = Minimap.new()
	_board_map.custom_minimum_size = Vector2(600, 380)
	column.add_child(_board_map)
	return _make_panel(column)


## The menu_board preview for the highlighted entry, on the side away from the menu.
func _refresh_board() -> void:
	if not menu_board.is_valid():
		_board_panel.visible = false
		return
	var shown: Array = menu_board.call(menu_index)
	_board_caption.text = shown[0]
	_board_map.level = Levels.get_level(Levels.selected)
	_board_map.board = shown[1]
	var menu_right := _menu.anchor_left > 0.5
	_place(_board_panel, not menu_right, false)


## The Items list for `u` in place of the menu, which still holds the choices (an
## entry per item). With `fixed` (an item's index), that row stays highlighted and the
## menu (the item's commands) shows under the list instead.
func show_items(u: Unit, cursor_cell: Vector2i, fixed := -1) -> void:
	hide_info()
	_items_unit = u
	_items_fixed = fixed
	_items_right = _away_right(cursor_cell)
	_refresh_items()


func hide_items() -> void:
	_items_unit = null
	item_window.close()


func _refresh_items() -> void:
	if not is_instance_valid(_items_unit):
		return
	var highlight := _items_fixed if _items_fixed >= 0 else menu_index
	item_window.show_items(_items_unit, highlight, _items_right, _hd.root.size, _items_fixed < 0)
	if _items_fixed < 0:
		_menu.visible = false
		return
	_menu.reset_size()
	_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_menu.position = Vector2(item_window.list_rect.position.x + (item_window.list_rect.size.x - _menu.size.x if _items_right else 0.0),
		item_window.list_rect.end.y + 12)


## Options the menu shows at once (it scrolls past that).
const MENU_ROWS := 9


## The menu's visible rows, as shown (for tests and debugging).
func menu_text() -> String:
	var shown: Array[String] = []
	for row in _menu_rows:
		if row.visible:
			shown.append(row.text)
	return "\n".join(shown)


func _refresh_menu() -> void:
	_menu_prompt.text = _menu_title
	_menu_prompt.visible = _menu_title != ""
	# A window of MENU_ROWS options that scrolls with the selection; "..." stands in
	# for options hidden above or below.
	var first := clampi(menu_index - MENU_ROWS / 2, 0, maxi(0, menu_options.size() - MENU_ROWS))
	var last := mini(first + MENU_ROWS, menu_options.size())
	for r in MENU_ROWS:
		var row := _menu_rows[r]
		var i := first + r
		row.visible = i < last
		if not row.visible:
			continue
		var hidden := (i == first and first > 0) or (i == last - 1 and last < menu_options.size())
		row.text = "..." if hidden else tr(menu_options[i])
		var selected := i == menu_index and not hidden
		row.add_theme_stylebox_override("normal", row.get_meta("selected_style") if selected else _plain_row())
		var color := UiTheme.GOLD_BRIGHT if selected else (UiTheme.DIM if hidden else UiTheme.TEXT)
		if menu_disabled.has(i) and not hidden:
			color = Color(color, 0.4)
		row.add_theme_color_override("font_color", color)
		if selected:
			if _menu_cursor.get_parent() != row:
				_menu_cursor.reparent(row, false)
			_menu_cursor.position = Vector2(22, MENU_ROW_HEIGHT / 2.0)
	if _items_unit and _items_fixed < 0:
		_refresh_items()
	if _menu.visible or menu_board.is_valid():
		_refresh_board()
	if menu_highlight.is_valid():
		menu_highlight.call(menu_index)


var _plain: StyleBoxEmpty


## Unselected menu rows: no background, the same margins as the selected one.
func _plain_row() -> StyleBoxEmpty:
	if not _plain:
		_plain = StyleBoxEmpty.new()
		_plain.content_margin_left = 44
		_plain.content_margin_right = 24
	return _plain


## `atk_label` replaces the attacker's weapon name (e.g. with the spell being cast).
## `magic` shows each side's MP, which spells subtract instead of DEF.
func show_forecast(attacker: Unit, defender: Unit, f: Dictionary, cursor_cell: Vector2i, atk_label := "",
		magic := false) -> void:
	_fill_forecast_column(1, attacker, f.atk, true, atk_label)
	_fill_forecast_column(2, defender, f.def, f.can_counter)
	for label in _forecast_cells[3]:
		label.visible = magic
	var statuses: bool = not f.atk.get("inflict", {}).is_empty() or (f.can_counter and not f.def.get("inflict", {}).is_empty())
	for label in _forecast_cells[7]:
		label.visible = statuses
	_forecast_cells[7][1].text = inflict_text(f.atk.get("inflict", {}), defender)
	_forecast_cells[7][2].text = inflict_text(f.def.get("inflict", {}), attacker) if f.can_counter else "--"
	_place(_forecast, _away_right(cursor_cell), false)


func _fill_forecast_column(col: int, unit: Unit, stats: Dictionary, can_attack: bool, label_override := "") -> void:
	var cells: Array = []
	for row in _forecast_cells:
		cells.append(row[col])
	cells[0].text = unit.unit_name
	var weapon_label: Label = cells[1]
	if label_override:
		weapon_label.text = label_override
	elif stats.has("weapon"):
		weapon_label.text = stats.weapon  # Master at Arms: the weapon it'll switch to
	else:
		weapon_label.text = unit.weapon.name if not unit.weapon.is_empty() else "--"
	if stats.triangle > 0:
		weapon_label.add_theme_color_override("font_color", ADVANTAGE)
	elif stats.triangle < 0:
		weapon_label.add_theme_color_override("font_color", DISADVANTAGE)
	else:
		weapon_label.remove_theme_color_override("font_color")
	# Effectiveness and weaknesses (x3 / x2 might) beat the triangle color;
	# resistances halve damage.
	if stats.get("multiplier", 1) > 1:
		weapon_label.text += " x%d" % stats.multiplier
		weapon_label.add_theme_color_override("font_color", EFFECTIVE)
	if stats.get("resisted", false):
		weapon_label.text += " 1/2"
	cells[2].text = str(unit.hp)
	cells[3].text = str(unit.mp)
	cells[4].text = ("%d%s" % [stats.dmg, " x%d" % stats.strikes if stats.get("strikes", 1) > 1 else ""]) if can_attack else "--"
	cells[5].text = str(stats.hit) if can_attack else "--"
	cells[6].text = str(stats.crit) if can_attack else "--"


func show_heal_forecast(caster: Unit, target: Unit, spell_name: String, amount: int, cursor_cell: Vector2i) -> void:
	var cost: int = Spells.cost(caster, spell_name)
	var effect := tr("HP %d -> %d") % [target.hp, target.hp + amount]
	if Spells.get_spell(spell_name).get("cures", false):
		effect = tr("Cures {statuses}").format({"statuses": ", ".join(target.statuses.keys())})
	_spell_label.text = tr("%s  (%d MP)\n%s  %s\n%s  %s") % [
		spell_name, cost, caster.unit_name, _cost_text(caster, cost), target.unit_name, effect]
	_place(_spell_forecast, _away_right(cursor_cell), false)


## "MP 8 -> 3", plus the HP a Blood Magic caster pays past its MP.
func _cost_text(caster: Unit, cost: int) -> String:
	var split := Spells.cost_split(caster, cost)
	var text: String = tr("MP %d -> %d") % [caster.mp, caster.mp - split.get("mp", cost)]
	if split.get("hp", 0) > 0:
		text += "  " + tr("HP %d -> %d") % [caster.hp, caster.hp - split.hp]
	return text


## `rows`: [name, hp, dmg, hit] per enemy inside the blast.
## `note` is an extra line, e.g. the terrain change a terraforming spell will make.
func show_area_forecast(caster: Unit, spell_name: String, rows: Array, cursor_cell: Vector2i, note := "") -> void:
	var cost: int = Spells.cost(caster, spell_name)
	var lines: Array[String] = ["%s  %s" % [spell_name, _cost_text(caster, cost)]]
	if rows.is_empty():
		lines.append(tr("No targets"))
	for r in rows:
		lines.append(tr("%s  HP %d  Dmg %d  Hit %d") % r)
	if note:
		lines.append(note)
	_spell_label.text = "\n".join(lines)
	_place(_spell_forecast, _away_right(cursor_cell), _near_top(cursor_cell, 5))


func show_rescue_forecast(target: Unit, cursor_cell: Vector2i) -> void:
	_spell_label.text = tr("Rescue {unit}\nDEX/AGI halved while carrying").format({"unit": target.unit_name})
	_place(_spell_forecast, _away_right(cursor_cell), false)


## `verb`: "Drop {unit}" (a rescued ally) or "Unload {unit}" (a ship's passenger), untranslated.
func show_drop_forecast(carried: Unit, dest_terrain: String, cursor_cell: Vector2i, verb := "Drop {unit}") -> void:
	_spell_label.text = tr(verb).format({"unit": carried.unit_name}) + "\n-> " + dest_terrain
	_place(_spell_forecast, _away_right(cursor_cell), false)


func show_board_forecast(ship: Unit, cursor_cell: Vector2i) -> void:
	_spell_label.text = tr("Board %s\nAboard: %d/%d") % [ship.unit_name, ship.passengers.size(),
		ship.passengers.size() + ship.cargo_space()]
	_place(_spell_forecast, _away_right(cursor_cell), false)


func show_inspire_forecast(allies: Array[Unit], bonus: int, cursor_cell: Vector2i) -> void:
	var names: Array[String] = []
	for a in allies:
		names.append(a.unit_name)
	_spell_label.text = tr("Inspire  STR/DEF +%d") % bonus + "\n" + ", ".join(names)
	_place(_spell_forecast, _away_right(cursor_cell), false)


func show_shove_forecast(target: Unit, dest_terrain: String, cursor_cell: Vector2i) -> void:
	_spell_label.text = tr("Shove") + "\n%s -> %s" % [target.unit_name, dest_terrain]
	_place(_spell_forecast, _away_right(cursor_cell), false)


## `duet` is BattleActions.duet's result: {} for a plain Dance.
func show_dance_forecast(target: Unit, duet: Dictionary, cursor_cell: Vector2i) -> void:
	if duet:
		var names: Array[String] = []
		for a: Unit in duet.refreshed:
			names.append(a.unit_name)
		_spell_label.text = tr("Duet") + "\n" + (", ".join(names) if names else tr("Nobody to refresh"))
	else:
		_spell_label.text = tr("Dance") + "\n" + tr("{unit} can act again").format({"unit": target.unit_name})
	_place(_spell_forecast, _away_right(cursor_cell), false)


## Forecast for actions aimed at a tile (Break, Open Door).
func show_cell_forecast(text: String, cursor_cell: Vector2i) -> void:
	_spell_label.text = text
	_place(_spell_forecast, _away_right(cursor_cell), false)


## Extra lines for the info panel and stats screen: command skills, buffs, cargo.
## A status as a square in its map color with its initial (a placeholder until there
## are icons), named after the status.
static func status_square(status: String, side: float) -> Panel:
	var square := Panel.new()
	square.name = status
	square.custom_minimum_size = Vector2(side, side)
	square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Statuses.get_data(status).color
	style.border_color = UiTheme.GOLD
	style.set_border_width_all(1)
	square.add_theme_stylebox_override("panel", style)
	var initial := Label.new()
	initial.text = status.left(1)
	initial.add_theme_font_override("font", UiTheme.display(700))
	initial.add_theme_font_size_override("font_size", roundi(side * 0.6))
	initial.add_theme_color_override("font_color", Color.BLACK if style.bg_color.get_luminance() > 0.6 else Color.WHITE)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	square.add_child(initial)
	initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return square


## The unit card's notes, for what only some units have: inspired, carrying, aboard.
static func unit_notes(unit: Unit) -> Array[String]:
	var lines: Array[String] = []
	if unit.inspire_bonus > 0:
		lines.append(TranslationServer.translate("Inspired: STR/DEF +%d") % unit.inspire_bonus)
	if unit.carrying:
		lines.append(TranslationServer.translate("Carrying: %s (DEX/AGI halved)") % unit.carrying.unit_name)
	if unit.is_ship():
		var names: Array[String] = []
		for p in unit.passengers:
			names.append(p.unit_name)
		lines.append(TranslationServer.translate("Aboard (%d/%d): %s") % [unit.passengers.size(), unit.passengers.size() + unit.cargo_space(),
			", ".join(names) if not names.is_empty() else "--"])
	return lines


## Forecast Status cell: "Poison 100", "Immune" or "--".
static func inflict_text(inflict: Dictionary, target: Unit) -> String:
	if inflict.is_empty():
		return "--"
	if Skills.is_immune(target, inflict.status):
		return TranslationServer.translate("Immune")
	return "%s %d" % [inflict.status, inflict.get("chance", 100)]


static func item_label(unit: Unit, index: int) -> String:
	var item := unit.items[index]
	return Items.label(item, " ") + (" " + TranslationServer.translate("E") if index == unit.equipped_index() else "")


## Partner's inventory while choosing who to trade with.
func show_trade_preview(partner: Unit, cursor_cell: Vector2i) -> void:
	var lines: Array[String] = [tr("Trade with {unit}").format({"unit": partner.unit_name})]
	for i in partner.items.size():
		lines.append("  " + item_label(partner, i))
	if partner.items.is_empty():
		lines.append("  " + tr("(no items)"))
	_spell_label.text = "\n".join(lines)
	_place(_spell_forecast, _away_right(cursor_cell), false)


## Two inventories side by side (ItemWindow.show_trade). `cursor`/`held`: x = side (0
## left, 1 right), y = slot; held is (-1, -1) when nothing is picked up.
func show_trade(left: Unit, right: Unit, cursor: Vector2i, held: Vector2i) -> void:
	hide_info()
	item_window.show_trade(left, right, cursor, held, _hd.root.size)


func hide_trade() -> void:
	item_window.close()


## The combat windows for a fight (CombatHud), centered at the top of the screen, or
## the bottom when the fighters are in the top half.
func show_combat(attacker: Unit, defender: Unit, f: Dictionary, atk_label := "") -> void:
	hide_info()
	hide_forecast()
	combat_hud.fill(attacker, defender, f, atk_label)
	var middle := (_cell_center(attacker.cell).y + _cell_center(defender.cell).y) / 2.0
	var bottom := middle < _hd.root.size.y / UiLayer.UNITS / 2.0
	combat_hud.reset_size()
	combat_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM if bottom else Control.PRESET_CENTER_TOP,
		Control.PRESET_MODE_MINSIZE, MARGIN)
	combat_hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
	combat_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	_open(combat_hud)


func hide_combat() -> void:
	combat_hud.visible = false


func hide_forecast() -> void:
	_forecast.visible = false
	_spell_forecast.visible = false


## Shows `unit`'s EXP bar at `points` (-1: its current EXP), and its mount's under it
## at `mount_points` (-1: the mount's current EXP), at the bottom of the screen (the
## top when the unit is near the bottom), centered. A bar at its level cap is left out.
func show_exp(unit: Unit, points := -1, mount_points := -1) -> void:
	hide_info()
	var rider := unit.level < unit.level_cap()
	var mounted: bool = not unit.mount.is_empty() and unit.mount.level < Mounts.level_cap()
	for c in _exp_row:
		c.visible = rider
	for c in _mount_exp_row:
		c.visible = mounted
	_set_exp(unit.exp_points if points < 0 else points)
	if mounted:
		(_mount_exp_row[0] as Label).text = unit.mount.name
		_set_mount_exp(unit.mount.exp if mount_points < 0 else mount_points)
	_exp.reset_size()
	var bottom := not _near_bottom(unit.cell, 4)
	var preset := Control.PRESET_CENTER_BOTTOM if bottom else Control.PRESET_CENTER_TOP
	_exp.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, MARGIN)
	_exp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_exp.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	_open(_exp)


## Fills the EXP bar from `from` to `to` points (at most Experience.EXP_PER_LEVEL),
## and the mount's from `mount_from` to `mount_to` alongside it (-1: it stays), ticking
## as they go, then holds a moment so the result reads.
func fill_exp(from: int, to: int, mount_from := -1, mount_to := -1) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_method(_tick_exp, float(from), float(to),
		maxf(EXP_MIN_FILL, (to - from) * EXP_FILL_PER_POINT))
	var full := to >= Experience.EXP_PER_LEVEL
	if mount_from >= 0:
		tw.tween_method(_tick_mount_exp, float(mount_from), float(mount_to),
			maxf(EXP_MIN_FILL, (mount_to - mount_from) * EXP_FILL_PER_POINT))
		full = full or mount_to >= Mounts.EXP_PER_LEVEL
	tw.chain().tween_interval(0.3 if full else 0.45)
	await tw.finished


func _tick_exp(points: float) -> void:
	var before := _exp_text.text
	_set_exp(int(points))
	if _exp_text.text != before:
		_tick_sound()


func _tick_mount_exp(points: float) -> void:
	var before := _mount_exp_text.text
	_set_mount_exp(int(points))
	if _mount_exp_text.text != before:
		_tick_sound()


func _tick_sound() -> void:
	if _exp_ticked != Engine.get_process_frames():
		_exp_ticked = Engine.get_process_frames()
		Sound.play("exp")


func _set_exp(points: int) -> void:
	_exp_bar.ratio = float(points) / Experience.EXP_PER_LEVEL
	# A full bar reads 00, as the level rolls over.
	_exp_text.text = "%02d" % (points % Experience.EXP_PER_LEVEL)


func _set_mount_exp(points: int) -> void:
	_mount_exp_bar.ratio = float(points) / Mounts.EXP_PER_LEVEL
	_mount_exp_text.text = "%02d" % (points % Mounts.EXP_PER_LEVEL)


func hide_exp() -> void:
	_exp.visible = false


## Shows the stats as they were before the level-up, then each gain in turn: the
## stat goes up and a "+1" pops in beside it. Confirm during that shows the rest at
## once; after it, confirm closes the window (or it closes itself, see the option).
func show_level_up(unit: Unit, before: Dictionary, gains: Dictionary) -> void:
	await _show_level_up(tr("%s  Level Up!  Lv %d") % [unit.unit_name, unit.level],
		before, gains, LEVEL_UP_LAYOUT)


## The same for `unit`'s mount reaching `level` (its stats, no HP or MP), titled in
## the mount's tan.
func show_mount_level_up(unit: Unit, level: int, before: Dictionary, gains: Dictionary) -> void:
	await _show_level_up(tr("%s  Level Up!  Lv %d") % [unit.mount.name, level],
		before, gains, MOUNT_LEVEL_UP_LAYOUT, MOUNT_EXP_TO)


func _show_level_up(title: String, before: Dictionary, gains: Dictionary, layout: Array,
		tint := Color.TRANSPARENT) -> void:
	hide_info()
	_level_title.text = title
	if tint.a > 0.0:
		_level_title.add_theme_color_override("font_color", tint)
	else:
		_level_title.remove_theme_color_override("font_color")
	for key: String in _level_rows:
		var shown: bool = layout.any(func(pair: Array) -> bool: return pair.has(key))
		for label: Label in _level_rows[key]:
			label.visible = shown
	var reveal: Array = []  # [row, value after]
	for column in 2:
		for pair in layout:
			var key: String = pair[column]
			var row: Array = _level_rows[key]
			row[1].text = str(before[key])
			row[2].text = ""
			if gains.has(key):
				reveal.append([row, before[key] + gains[key], "+%d" % gains[key]])
	_center(_level_up)
	_revealing = true
	_skip_reveal = false
	await get_tree().create_timer(0.35).timeout
	for r in reveal:
		var row: Array = r[0]
		row[1].text = str(r[1])
		row[2].text = r[2]
		if not _skip_reveal:
			Sound.play("stat_up")
			_pop(row[1])
			_pop(row[2])
			await get_tree().create_timer(STAT_REVEAL_STEP).timeout
	_revealing = false
	if level_up_waits and Settings.value("level_up_wait"):
		await level_up_confirmed
	else:
		await get_tree().create_timer(1.6).timeout
	_level_up.visible = false


## Shows `text` (translated) in the notice box, with `icon` (ClassIcon rows; [] for
## none), until Z, or for NOTICE_SECONDS when the "notices" option is Auto (or Off: the
## callers that honor Off don't call this then). One at a time: a second waits its turn.
func show_notice(text: String, icon: Array = []) -> void:
	while _notice.visible:
		await notice_closed
	hide_info()
	_notice_text.text = text
	_notice_icon.pixels = icon
	_notice_icon.visible = not icon.is_empty()
	_notice_icon.queue_redraw()
	_center(_notice)
	if notices_wait and Settings.value("notices") == "wait":
		await notice_confirmed
	else:
		await get_tree().create_timer(NOTICE_SECONDS).timeout
	_notice.visible = false
	notice_closed.emit()


## A quick bounce on a label that just changed.
func _pop(label: Label) -> void:
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE * 1.5
	label.create_tween().tween_property(label, "scale", Vector2.ONE, 0.18) 		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Confirm closes the level-up window (or, while it's still revealing the gains, shows
## them all) and the notice box. The battle ignores input while it's busy, so they
## handle this themselves.
func _unhandled_input(event: InputEvent) -> void:
	if _notice.visible and (event.is_action_pressed("confirm") or event.is_action_pressed("cancel")):
		get_viewport().set_input_as_handled()
		Sound.play("confirm")
		notice_confirmed.emit()
		return
	if _level_up.visible and event.is_action_pressed("confirm"):
		get_viewport().set_input_as_handled()
		if _revealing:
			_skip_reveal = true
			return
		Sound.play("confirm")
		level_up_confirmed.emit()


## Shows the fast-forward speed in the top-right corner (hidden at normal speed).
func show_fast_forward(speed: float) -> void:
	_fast_forward.visible = speed > 1.0
	_fast_forward.text = ">> x%d" % int(speed)


## `text`'s first line is the title, the rest (e.g. the turn) goes under it.
func show_banner(text: String, color: Color) -> void:
	var lines := text.split("
", true, 1)
	_banner.show_text(lines[0], lines[1] if lines.size() > 1 else "", color)
	_banner.modulate.a = 0.0
	_banner.visible = true
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.2)
	tw.tween_interval(0.7)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.2)
	await tw.finished
	_banner.visible = false


## `text` and `hint` come translated.
func show_end(text: String, color: Color, hint := "") -> void:
	if hint == "":
		hint = tr("Z: restart   X: level select")
	hide_info()
	hide_menu()
	hide_forecast()
	_banner.show_text(text, hint, color)
	_banner.modulate.a = 1.0
	_banner.visible = true


func hide_end() -> void:
	_banner.visible = false


# --- Status screen (see StatusScreen) ---------------------------------------------

func show_status(unit: Unit) -> void:
	status_screen.show_unit(unit)


func hide_status() -> void:
	status_screen.close()


# --- Objective (map menu > Objective) ------------------------------------------------

## `board`: the map's units and chests (Minimap.board_of; {}: the level's setup).
func show_objective(lines: Array[String], board := {}) -> void:
	hide_info()
	_objective_label.text = "\n".join(lines)
	_objective_map.level = Levels.get_level(Levels.selected)
	_objective_map.board = board
	for c in _objective_legend.get_children():
		c.queue_free()
	_objective_map.add_legend(_objective_legend, Vector2(0, 4), 18, 32.0)
	_center(_objective)


func hide_objective() -> void:
	_objective.visible = false
