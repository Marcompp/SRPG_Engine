class_name ForecastPanel
extends PanelContainer
## The combat forecast: a name plate per fighter in its faction's color, then a column
## per side (the attacker's on the left) with its numbers centered, and the row names
## down the middle: weapon, HP now and after, MP, Dmg, Hit, Crit, then the skills and
## statuses that could come up.
## Marks: the weapon triangle's bobbing arrow; an effective weapon's gold damage, halo
## and the map's "!" after its name (green: the player's side is effective, red: a foe
## is); a bouncing ×2 (or ×4) for the strikes; a skull where a side would fall if
## every strike landed; a lock where the defender can't strike back. A magic spell
## lights the target's MP bar (MP is its magic defense) and takes its cost off the
## caster's.

## Each side's column, in HD units.
const SIDE_WIDTH := 190
## A card's insides, in HD units.
const CARD_WIDTH := 250
const ROWS: Array[String] = ["", "HP", "MP", "Dmg", "Hit", "Crit", ""]  # i18n
const STATS: Array[String] = ["dmg", "hit", "crit"]
## Pixel marks, drawn like ClassIcon's (7x7, "#" drawn).
const SKULL := [".#####.", "#######", "#..#..#", "#######", ".##.##.", ".#####.", ".#.#.#."]
const LOCK := ["..###..", ".#...#.", ".#...#.", "#######", "###.###", "###.###", "#######"]
const LOSS := Color8(255, 106, 82)
const LOSS_FLASH := Color8(255, 241, 214)
const KO_COLOR := Color8(255, 138, 115)
## Motion, in seconds at normal game speed: the strip's slide in, the second card's
## delay behind the first, and bars and numbers catching up when the fight changes.
const SLIDE_SECONDS := 0.22
const CARD_DELAY := 0.07
const REFRESH_SECONDS := 0.18
## How far the strip slides in from its edge, in HD units.
const SLIDE := 24.0
const CHIP_COLORS := {"proc": UiTheme.GOLD_BRIGHT, "status": Color8(227, 196, 255),
	"switch": Color8(182, 212, 255), "resist": UiTheme.DIM}

## How it's laid out (the "forecast" option): "plates" (one panel, the row names down
## the middle), "cards" (a card per fighter, side by side) or "strip" (a wide band
## along the bottom or top edge; UI.show_forecast places it).
var layout := "":
	set(v):
		if v != layout:
			layout = v
			_build()
## Per side: the controls _fill_side sets (see _make_side), plus the layout's plate,
## the line under it, the name, and the strip's colored edge (null where it has none).
var _sides: Array[Dictionary] = []
## Shown only when either side has chips.
var _tag_cells: Array[Control] = []
## The cards' "VS" badge, over the gap between them, across the bottom of the plates.
var _vs: Label
var _vs_gap: Control
## The strip's "Melee" or "Range 2", under its "VS".
var _range_label: Label
## Whether this fill moves bars and numbers to their new values (the panel was already
## open, on another fight).
var _refreshing := false


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	layout = "plates"


## Rebuilds the controls for `layout`; the next fill fills them.
func _build() -> void:
	for child in get_children():
		child.free()
	_sides.clear()
	_tag_cells.clear()
	_vs = null
	_range_label = null
	for i in 2:
		_sides.append(_make_side(i == 1 and layout != "cards"))
	match layout:
		"cards":
			_build_cards()
		"strip":
			_build_strip()
		_:
			_build_plates()


## Gilded Night's frame without its inner line or padding: plates run edge to edge just
## inside the gold line, and the rest pads itself.
static func _bare_frame() -> GildedStyleBox:
	var frame := GildedStyleBox.new()
	frame.inner_line = false
	frame.set_content_margin_all(1)
	return frame


static func _margins(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(child)
	return m


static func _vbox(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


static func _hbox(separation: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box


static func _caption(text: String) -> Label:
	var caption := Label.new()
	caption.theme_type_variation = &"CaptionLabel"
	caption.text = text
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return caption


## Adds `parts` in order, or reversed (the right-hand side of a mirrored layout).
static func _add_facing(box: BoxContainer, parts: Array, reversed: bool) -> void:
	if reversed:
		parts = parts.duplicate()
		parts.reverse()
	for part in parts:
		box.add_child(part)


## A fighter's name plate (s.plate, s.plate_line, s.name), with a thin lighter line
## under it; _fill_side colors it.
static func _make_plate(s: Dictionary) -> VBoxContainer:
	var stack := _vbox(0)
	s.plate = PanelContainer.new()
	stack.add_child(s.plate)
	s.name = Label.new()
	s.name.theme_type_variation = &"NameLabel"
	s.name.add_theme_color_override("font_color", Color.WHITE)
	s.name.add_theme_font_size_override("font_size", UiTheme.SIZE_TITLE)
	s.name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.plate.add_child(s.name)
	s.plate_line = ColorRect.new()
	s.plate_line.custom_minimum_size.y = 1
	stack.add_child(s.plate_line)
	return stack


## One panel: the two plates, then a column per side with the row names between.
func _build_plates() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _bare_frame())
	add_child(frame)
	var column := _vbox(0)
	frame.add_child(column)
	var plates := _hbox(0)
	column.add_child(plates)
	for s in _sides:
		var plate := _make_plate(s)
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plates.add_child(plate)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(_margins(grid, 19, 10, 19, 13))
	var rows := []
	for s in _sides:
		var hp := _vbox(4)
		hp.add_child(s.hp_nums)
		hp.add_child(s.hp_bar)
		rows.append([s.weapon_line, hp, s.mp, s.stats.dmg, s.stats.hit, s.stats.crit, s.tags])
	for row in ROWS.size():
		for col in 3:
			var cell: Control
			if col == 1:
				cell = _caption(tr(ROWS[row]))
				cell.custom_minimum_size.x = 56
			else:
				cell = rows[0 if col == 0 else 1][row]
				cell.custom_minimum_size.x = SIDE_WIDTH
			grid.add_child(cell)
			if row == ROWS.size() - 1:
				_tag_cells.append(cell)


## A card per fighter, side by side, with a "VS" badge over the gap: plate, weapon, HP,
## MP, then Dmg, Hit and Crit in a row with their names above.
func _build_cards() -> void:
	var row := _hbox(0)
	add_child(row)
	for i in 2:
		var s: Dictionary = _sides[i]
		var card := PanelContainer.new()
		var frame := _bare_frame()
		frame.corners = false
		card.add_theme_stylebox_override("panel", frame)
		row.add_child(card)
		if i == 0:
			_vs_gap = Control.new()
			_vs_gap.custom_minimum_size.x = 14
			row.add_child(_vs_gap)
		var column := _vbox(0)
		card.add_child(column)
		column.add_child(_make_plate(s))
		var body := _vbox(6)
		body.custom_minimum_size.x = CARD_WIDTH
		column.add_child(_margins(body, 14, 8, 14, 11))
		body.add_child(s.weapon_line)
		body.add_child(s.hp_nums)
		body.add_child(s.hp_bar)
		body.add_child(s.mp)
		var rule := ColorRect.new()
		rule.custom_minimum_size.y = 1
		rule.color = Color(UiTheme.GOLD, 0.25)
		body.add_child(rule)
		var trio := HBoxContainer.new()
		for r in range(3, 6):
			var cell := _vbox(0)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_stretch_ratio = 1.4 if r == 3 else 1.0  # room for the ×2
			cell.add_child(_caption(tr(ROWS[r])))
			cell.add_child(s.stats[STATS[r - 3]])
			trio.add_child(cell)
		body.add_child(trio)
		body.add_child(s.tags)
		_tag_cells.append(s.tags)
	_vs = Label.new()
	_vs.text = tr("VS")
	_vs.add_theme_font_override("font", UiTheme.display(700, 3))
	_vs.add_theme_font_size_override("font_size", UiTheme.SIZE_CAPTION)
	_vs.add_theme_color_override("font_color", UiTheme.GOLD)
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(UiTheme.NAVY_BOTTOM, 1.0)
	pill.border_color = Color(UiTheme.GOLD, 0.6)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(99)
	pill.content_margin_left = 10
	pill.content_margin_right = 10
	pill.content_margin_top = 2
	pill.content_margin_bottom = 1
	_vs.add_theme_stylebox_override("normal", pill)
	# Over both cards, so neither hides it.
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.add_child(_vs)


## A wide band: each fighter's name and weapon, the HP and MP bars facing each other,
## its numbers in a line, and "VS" and the range between.
func _build_strip() -> void:
	var frame := PanelContainer.new()
	var style := _bare_frame()
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	frame.add_theme_stylebox_override("panel", style)
	add_child(frame)
	var row := _hbox(14)
	frame.add_child(row)
	for i in 2:
		var s: Dictionary = _sides[i]
		var right := i == 1
		var side := _hbox(12)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.edge = ColorRect.new()
		s.edge.custom_minimum_size.x = 3
		var column := _vbox(5)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_add_facing(side, [s.edge, column], right)
		var top := _hbox(10)
		s.name = Label.new()
		s.name.theme_type_variation = &"NameLabel"
		s.name.add_theme_font_size_override("font_size", UiTheme.SIZE_TITLE)
		s.name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		_add_facing(top, [s.name, s.weapon_line], right)
		column.add_child(top)
		var hp := _hbox(10)
		s.hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_add_facing(hp, [s.hp_nums, s.hp_bar], right)
		column.add_child(hp)
		column.add_child(s.mp)
		# Dmg, Hit, Crit from the outer edge in, each its name then its number.
		var stats := _hbox(22)
		stats.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
		var groups := []
		for r in range(3, 6):
			var group := _hbox(8)
			var cell: StatCell = s.stats[STATS[r - 3]]
			cell.custom_minimum_size.x = 44
			group.add_child(_caption(tr(ROWS[r])))
			group.add_child(cell)
			if r == 3:  # room for the ×2 hanging off the damage
				var room := Control.new()
				room.custom_minimum_size.x = 30
				group.add_child(room)
			groups.append(group)
		_add_facing(stats, groups, right)
		column.add_child(stats)
		s.tags.alignment = FlowContainer.ALIGNMENT_END if right else FlowContainer.ALIGNMENT_BEGIN
		column.add_child(s.tags)
		_tag_cells.append(s.tags)
		row.add_child(side)
		if i == 0:
			var middle := _vbox(0)
			middle.custom_minimum_size.x = 64
			middle.alignment = BoxContainer.ALIGNMENT_CENTER
			var vs := _caption(tr("VS"))
			vs.add_theme_font_override("font", UiTheme.display(700, 2))
			vs.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
			vs.add_theme_color_override("font_color", UiTheme.GOLD)
			middle.add_child(vs)
			_range_label = _caption("")
			middle.add_child(_range_label)
			row.add_child(middle)


## One side's parts, unparented, for a layout to arrange; `mirrored`: the right-hand
## side of a mirrored layout, whose bars fill from the right.
func _make_side(mirrored: bool) -> Dictionary:
	var s := {"plate": null, "plate_line": null, "name": null, "edge": null}
	# Weapon: icon, triangle arrow, name, "!", spell cost; chevrons either side when Q/E
	# can switch it.
	var weapon := _hbox(6)
	weapon.alignment = BoxContainer.ALIGNMENT_CENTER
	s.weapon_line = weapon
	s.chevrons = []
	for text in ["‹", "›"]:
		var chevron := Label.new()
		chevron.text = text
		chevron.add_theme_color_override("font_color", UiTheme.GOLD)
		chevron.visible = false
		s.chevrons.append(chevron)
	weapon.add_child(s.chevrons[0])
	s.icon = WeaponIcon.new()
	weapon.add_child(s.icon)
	s.arrow = TriangleArrow.new()
	weapon.add_child(s.arrow)
	s.weapon = Label.new()
	weapon.add_child(s.weapon)
	s.bang = Bang.new()
	weapon.add_child(s.bang)
	s.cost = Label.new()
	s.cost.theme_type_variation = &"SubLabel"
	s.cost.add_theme_color_override("font_color", BattleUI.MP_TO)
	weapon.add_child(s.cost)
	weapon.add_child(s.chevrons[1])
	# HP: now, and after the fight (or a skull), and a bar that pulses what it loses.
	var nums := _hbox(8)
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	s.hp_nums = nums
	s.hp_now = Label.new()
	nums.add_child(s.hp_now)
	s.hp_arrow = Label.new()
	s.hp_arrow.text = "›"
	s.hp_arrow.add_theme_color_override("font_color", UiTheme.DIM)
	nums.add_child(s.hp_arrow)
	s.hp_after = Label.new()
	s.hp_after.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	nums.add_child(s.hp_after)
	s.ko = HBoxContainer.new()
	s.ko.add_theme_constant_override("separation", 4)
	var skull := ClassIcon.new()
	skull.pixels = SKULL
	skull.color = KO_COLOR
	skull.custom_minimum_size = Vector2(21, 21)
	skull.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.ko.add_child(skull)
	s.ko_text = Label.new()
	s.ko_text.text = tr("KO")
	s.ko_text.add_theme_font_override("font", UiTheme.display(700, 2))
	s.ko_text.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	s.ko_text.add_theme_color_override("font_color", KO_COLOR)
	s.ko_text.add_theme_constant_override("shadow_offset_x", 0)
	s.ko_text.add_theme_constant_override("shadow_offset_y", 0)
	s.ko_text.add_theme_constant_override("shadow_outline_size", 10)
	s.ko.add_child(s.ko_text)
	nums.add_child(s.ko)
	s.hp_bar = GildedBar.new()
	s.hp_bar.custom_minimum_size.y = 10
	s.hp_bar.mirrored = mirrored
	# MP: a thin bar; a shield beside it when a spell targets it.
	var mp := _hbox(6)
	s.mp = mp
	s.shield = ClassIcon.new()
	s.shield.pixels = ClassIcon.ICONS.shield.pixels
	s.shield.color = BattleUI.MP_TO
	s.shield.custom_minimum_size = Vector2(16, 16)
	s.shield.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mp_text = Label.new()
	s.mp_text.theme_type_variation = &"SubLabel"
	s.mp_text.add_theme_color_override("font_color", BattleUI.MP_TO)
	s.mp_bar = GildedBar.new()
	s.mp_bar.custom_minimum_size.y = 5
	s.mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mp_bar.fill_from = BattleUI.MP_FROM
	s.mp_bar.fill_to = BattleUI.MP_TO
	s.mp_bar.mirrored = mirrored
	s.no_mp = Label.new()
	s.no_mp.theme_type_variation = &"SubLabel"
	s.no_mp.text = tr("No MP")
	s.no_mp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.no_mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mp_parts: Array = [s.shield, s.mp_text, s.mp_bar, s.no_mp]
	if mirrored:
		mp_parts.reverse()
	for part in mp_parts:
		mp.add_child(part)
	s.stats = {}
	for key in STATS:
		s.stats[key] = StatCell.new()
	s.tags = HFlowContainer.new()
	s.tags.alignment = FlowContainer.ALIGNMENT_CENTER
	s.tags.add_theme_constant_override("h_separation", 6)
	s.tags.add_theme_constant_override("v_separation", 6)
	return s


## Fills the forecast. `atk_label`: the spell being cast, instead of the attacker's
## weapon; `magic`: it's a magic spell (MP is the target's defense); `cost`: its MP;
## `cycling`: Q/E switch the attacker's weapon or spell (chevrons either side of it).
func fill(attacker: Unit, defender: Unit, f: Dictionary, atk_label := "", magic := false, cost := 0,
		cycling := false) -> void:
	_refreshing = visible and Settings.value("atmosphere")
	for chevron in _sides[0].chevrons:
		chevron.visible = cycling
	_fill_side(0, attacker, defender, f.atk, true, atk_label, cost, false)
	_fill_side(1, defender, attacker, f.def, f.can_counter, "", 0, magic)
	var tagged: bool = _sides[0].tags.get_child_count() + _sides[1].tags.get_child_count() > 0
	for cell in _tag_cells:
		cell.visible = tagged
	if _range_label:
		var reach := BattleMap.distance(attacker.cell, defender.cell)
		_range_label.text = tr("Melee") if reach <= 1 else tr("Range %d") % reach


func _fill_side(i: int, u: Unit, foe: Unit, stats: Dictionary, can_attack: bool, spell: String, cost: int,
		guarding: bool) -> void:
	var s: Dictionary = _sides[i]
	var color: Color = Factions.color_of(u)
	s.name.text = u.display_name()
	if s.plate:
		s.plate.add_theme_stylebox_override("panel", _plate_style(color, i == 1, layout == "cards"))
		s.plate_line.color = Color(color.lightened(0.45), 0.5)
	if s.edge:
		s.edge.color = color
		s.name.add_theme_color_override("font_color", color.lightened(0.45))

	# Weapon line.
	var weapon := u.weapon
	if spell == "" and stats.has("weapon"):  # Master at Arms: the weapon it'll switch to
		for item in u.weapons():
			if item.get("name", "") == stats.weapon:
				weapon = item
				break
	var effective: bool = stats.get("multiplier", 1) > 1
	s.weapon.remove_theme_color_override("font_color")
	if spell != "":
		_set_text(s.weapon, spell)
		s.icon.set_icon(ClassIcon.for_item({"kind": "spellbook"}), BattleUI.MP_TO)
	elif not weapon.is_empty():
		_set_text(s.weapon, weapon.name)
		s.icon.set_icon(ClassIcon.for_item(weapon), UiTheme.GOLD_BRIGHT)
	else:
		s.weapon.text = tr("No weapon")
		s.weapon.add_theme_color_override("font_color", UiTheme.DIM)
		s.icon.set_icon([], UiTheme.GOLD_BRIGHT)
	s.icon.halo = effective
	s.arrow.steps = stats.get("triangle", 0)
	s.bang.visible = effective
	s.bang.color = MapMarkers.WEAK_COLOR if _players_side(u) else MapMarkers.EFFECTIVE_COLOR
	s.cost.visible = spell != ""
	s.cost.text = tr("%d MP") % cost

	# HP now and after.
	var after: int = stats.get("hp_after", u.hp)
	_set_text(s.hp_now, str(u.hp))
	s.hp_arrow.visible = after != u.hp
	s.hp_after.visible = after != u.hp and after > 0
	_set_text(s.hp_after, str(after))
	var ko: bool = after == 0 and u.hp > 0
	if ko and not s.ko.visible:
		_pop(s.ko)
	s.ko.visible = ko
	_set_bar(s.hp_bar, float(u.hp) / maxi(1, u.max_hp), float(after - u.hp) / maxi(1, u.max_hp))

	# MP, its cost, and whether it's guarding against a spell.
	var has_mp := u.max_mp > 0
	for part in [s.mp_text, s.mp_bar]:
		part.visible = has_mp
	s.no_mp.visible = not has_mp
	s.shield.visible = guarding and has_mp
	if has_mp:
		var left := maxi(0, u.mp - cost)
		_set_text(s.mp_text, str(u.mp) if cost == 0 else "%d › %d" % [u.mp, left])
		_set_bar(s.mp_bar, float(u.mp) / u.max_mp, float(left - u.mp) / u.max_mp)
		s.mp_bar.fill_to = BattleUI.MP_TO.lightened(0.5) if guarding else BattleUI.MP_TO

	# Dmg, Hit, Crit: locked when this side can't strike.
	for key in STATS:
		var cell: StatCell = s.stats[key]
		cell.locked = not can_attack
		if cell.number.text != str(stats.get(key, 0)):
			_pop(cell.number)
		cell.set_number(str(stats.get(key, 0)))
		cell.set_mark("")
		cell.number.remove_theme_color_override("font_color")
		cell.glow = false
	if can_attack:
		var dmg: StatCell = s.stats.dmg
		var strikes: int = stats.get("strikes", 1)
		if strikes > 1:
			dmg.set_mark("×%d" % strikes, Factions.color_of(u).lightened(0.45))
		if effective:
			dmg.number.add_theme_color_override("font_color", BattleUI.EFFECTIVE)
			dmg.glow = true
		elif stats.get("resisted", false):
			dmg.number.add_theme_color_override("font_color", UiTheme.DIM)

	# Skills and statuses that could come up.
	for chip in s.tags.get_children():
		chip.free()
	var inflict: Dictionary = stats.get("inflict", {})
	if can_attack and not inflict.is_empty():
		_add_chip(s.tags, BattleUI.inflict_text(inflict, foe), "status")
	if can_attack and stats.get("resisted", false):
		_add_chip(s.tags, tr("Resisted"), "resist")
	for proc: Dictionary in stats.get("procs", []):
		_add_chip(s.tags, "%s %d%%" % [proc.skill, proc.rate], "proc")
	var from: String = stats.get("switched_from", "")
	if from != "" and from != s.weapon.text:
		_add_chip(s.tags, tr("Master at Arms"), "switch")


## Sets a label's text, popping it if the fight changed it.
func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
		_pop(label)


## A quick swell and settle, when the panel moves to another fight.
func _pop(c: Control) -> void:
	if not _refreshing:
		return
	_kill_tween(c)
	c.pivot_offset = c.get_combined_minimum_size() / 2.0
	c.scale = Vector2.ONE * 1.2
	var tw := c.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(c, "scale", Vector2.ONE, _seconds(REFRESH_SECONDS))
	c.set_meta("forecast_tween", tw)


## Sets a bar, gliding to it when the panel moves to another fight.
func _set_bar(bar: GildedBar, ratio: float, change: float) -> void:
	_kill_tween(bar)
	if not _refreshing:
		bar.ratio = ratio
		bar.change = change
		return
	var tw := bar.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(bar, "ratio", ratio, _seconds(REFRESH_SECONDS))
	tw.tween_property(bar, "change", change, _seconds(REFRESH_SECONDS))
	bar.set_meta("forecast_tween", tw)


static func _kill_tween(c: Control) -> void:
	var running: Tween = c.get_meta("forecast_tween") if c.has_meta("forecast_tween") else null
	if running and running.is_valid():
		running.kill()
	c.scale = Vector2.ONE


static func _seconds(at_normal_speed: float) -> float:
	return at_normal_speed / float(Settings.value("game_speed"))


## The opening motion, after UI places the panel and fades it in: the strip slides in
## from its edge (the bottom one when `from_below`), the second card follows the first.
func enter(from_below: bool) -> void:
	if not Settings.value("atmosphere"):
		return
	match layout:
		"strip":
			var home := position
			position.y += SLIDE if from_below else -SLIDE
			create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC) \
				.tween_property(self, "position", home, _seconds(SLIDE_SECONDS))
		"cards":
			var second: Control = get_child(0).get_child(2)
			second.modulate.a = 0.0
			create_tween().tween_property(second, "modulate:a", 1.0, _seconds(UiTheme.APPEAR_SECONDS)) \
				.set_delay(_seconds(CARD_DELAY))


## Whether `u` is on the player's side (its "!" is green, as on the map).
static func _players_side(u: Unit) -> bool:
	return u.team == Unit.Team.PLAYER or not Factions.hostile(u.team, Unit.Team.PLAYER)


## A name plate: the faction's color, fading toward the middle of the panel (`mirrored`:
## the right-hand plate), or for a card, downward.
static func _plate_style(color: Color, mirrored: bool, downward := false) -> StyleBoxTexture:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var strong := Color(color, 0.85)
	var faint := Color(color, 0.45 if downward else 0.3)
	g.colors = PackedColorArray([faint, strong] if mirrored and not downward else [strong, faint])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 1 if downward else 64
	tex.height = 64 if downward else 1
	if downward:
		tex.fill_to = Vector2(0, 1)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.content_margin_top = 6
	sb.content_margin_bottom = 5
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	return sb


func _add_chip(flow: HFlowContainer, text: String, kind: String) -> void:
	var color: Color = CHIP_COLORS[kind]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color, 0.12)
	sb.border_color = Color(color, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", sb)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UiTheme.SIZE_CAPTION + 2)
	label.add_theme_color_override("font_color", color)
	chip.add_child(label)
	flow.add_child(chip)


# Pulses: the HP and MP a fight would take, the skull (glowing red), and an effective
# hit's glow.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _vs:
		_vs.size = _vs.get_combined_minimum_size()
		var line: Control = _sides[0].plate_line
		_vs.position = Vector2(_vs_gap.position.x + (_vs_gap.size.x - _vs.size.x) / 2.0,
			line.global_position.y - global_position.y - _vs.size.y / 2.0).floor()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU)
	var loss := LOSS.lerp(LOSS_FLASH, pulse)
	for s in _sides:
		s.hp_bar.lowered_color = loss
		s.mp_bar.lowered_color = BattleUI.MP_TO.lerp(LOSS_FLASH, pulse)
		var ko_pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 800.0 * TAU)
		s.ko.modulate = Color.WHITE.lerp(Color(1.6, 1.6, 1.6), ko_pulse)
		s.ko_text.add_theme_color_override("font_shadow_color", Color(Color8(255, 90, 60), 0.6 * ko_pulse))
		s.stats.dmg.pulse = pulse


# --- For tests ----------------------------------------------------------------

## The chips' texts on side `i` (0: attacker, 1: defender).
func chip_texts(i: int) -> Array[String]:
	var result: Array[String] = []
	for chip in _sides[i].tags.get_children():
		result.append(chip.get_child(0).text)
	return result


## Weapon (or spell) name on side `i`, and whether it's marked effective.
func weapon_text(i: int) -> String:
	return _sides[i].weapon.text


func is_effective(i: int) -> bool:
	return _sides[i].bang.visible


## "dmg", "hit" or "crit" on side `i`, with its strikes mark ("8 ×2"); "" when locked.
func stat_text(i: int, key: String) -> String:
	var cell: StatCell = _sides[i].stats[key]
	if cell.locked:
		return ""
	return cell.number.text + (" " + cell.mark.text if cell.mark.visible else "")


## "24", "24 › 12" or "21 › KO".
func hp_text(i: int) -> String:
	var s: Dictionary = _sides[i]
	if s.ko.visible:
		return "%s › KO" % s.hp_now.text
	return s.hp_now.text + (" › " + s.hp_after.text if s.hp_after.visible else "")


# --- Parts ----------------------------------------------------------------------

## A weapon icon with an optional pulsing gold halo (an effective weapon).
class WeaponIcon extends Control:
	var icon := ClassIcon.new()
	var halo := false:
		set(v):
			halo = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)

	func set_icon(pixels: Array, color: Color) -> void:
		icon.pixels = pixels
		icon.color = color
		icon.queue_redraw()
		visible = not pixels.is_empty()

	func _process(_delta: float) -> void:
		if halo and is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		if not halo:
			return
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1100.0 * TAU)
		var center := size / 2.0
		var r := size.x / 2.0
		for i in 3:
			draw_circle(center, r + 2.0 + i * (2.0 + 2.0 * pulse), Color(UiTheme.GOLD_BRIGHT, 0.1))
		draw_arc(center, r, 0.0, TAU, 32, UiTheme.GOLD_BRIGHT, 2.0, true)


## The weapon triangle: arrows up (advantage) or down, two when Triangle Adept doubles
## it, bobbing.
class TriangleArrow extends Control:
	var steps := 0:
		set(v):
			steps = v
			visible = v != 0

	func _init() -> void:
		custom_minimum_size = Vector2(14, 26)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var up := steps > 0
		var color := BattleUI.ADVANTAGE if up else BattleUI.DISADVANTAGE
		var n := absi(steps)
		var h := 9.0
		var bob := sin(Time.get_ticks_msec() / 1000.0 * TAU) * 2.0 * (-1.0 if up else 1.0)
		var top := (size.y - n * h - (n - 1) * 2.0) / 2.0 + bob
		for i in n:
			var y := top + i * (h + 2.0)
			var points := [Vector2(size.x / 2.0, y), Vector2(size.x, y + h), Vector2(0, y + h)] if up \
				else [Vector2(0, y), Vector2(size.x, y), Vector2(size.x / 2.0, y + h)]
			draw_colored_polygon(PackedVector2Array(points), color)


## The map's "!" (MapMarkers._exclamation), at 3 HD units a pixel, with its 1-pixel bob.
class Bang extends Control:
	const PX := 3.0
	var color := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(4, 11) * PX
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var o := Vector2(0, 0.0 if fmod(Time.get_ticks_msec() / 500.0, 2.0) < 1.0 else PX)
		draw_rect(Rect2(o, Vector2(4, 10) * PX), MapMarkers.OUTLINE)
		draw_rect(Rect2(o + Vector2(1, 1) * PX, Vector2(2, 4) * PX), color)
		draw_rect(Rect2(o + Vector2(1, 7) * PX, Vector2(2, 2) * PX), color)


## A number centered in its cell, with a mark (×2) hanging off its right edge so it
## doesn't push the number aside, bouncing; or a lock, when the side can't strike.
class StatCell extends Control:
	var number := Label.new()
	var mark := Label.new()
	var lock := ClassIcon.new()
	var locked := false:
		set(v):
			locked = v
			number.visible = not v
			mark.visible = mark.visible and not v
			lock.visible = v
			update_minimum_size()
	## An effective hit's glow, and its pulse (0 to 1, set by the panel).
	var glow := false
	var pulse := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		number.add_theme_font_size_override("font_size", UiTheme.SIZE_BODY + 3)
		number.add_theme_constant_override("shadow_offset_x", 0)
		number.add_theme_constant_override("shadow_offset_y", 0)
		number.add_theme_constant_override("shadow_outline_size", 8)
		add_child(number)
		mark.add_theme_font_override("font", UiTheme.body(false, 700))
		mark.add_theme_font_size_override("font_size", UiTheme.SIZE_NAME + 2)
		mark.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		mark.add_theme_constant_override("shadow_outline_size", 6)
		mark.rotation = deg_to_rad(-8)
		add_child(mark)
		lock.pixels = LOCK
		lock.color = Color(UiTheme.DIM, 0.6)
		lock.size = Vector2(21, 21)
		add_child(lock)
		lock.visible = false

	func set_number(text: String) -> void:
		number.text = text
		update_minimum_size()

	func set_mark(text: String, color := Color.WHITE) -> void:
		mark.text = text
		mark.visible = text != "" and not locked
		mark.add_theme_color_override("font_color", color)

	func _get_minimum_size() -> Vector2:
		return number.get_combined_minimum_size()

	func _process(_delta: float) -> void:
		if not is_visible_in_tree():
			return
		number.add_theme_color_override("font_shadow_color",
			Color(UiTheme.GOLD_BRIGHT, 0.35 + 0.4 * pulse) if glow else Color.TRANSPARENT)
		number.size = number.get_combined_minimum_size()
		number.position = ((size - number.size) / 2.0).floor()
		lock.position = ((size - lock.size) / 2.0).floor()
		if mark.visible:
			mark.size = mark.get_combined_minimum_size()
			mark.pivot_offset = mark.size / 2.0
			var lift := -5.0 * absf(sin(Time.get_ticks_msec() / 900.0 * PI))
			mark.position = Vector2(number.position.x + number.size.x + 8.0,
				number.position.y + (number.size.y - mark.size.y) / 2.0 + lift).floor()
