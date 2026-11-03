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
const ROWS: Array[String] = ["", "HP", "MP", "Dmg", "Hit", "Crit", ""]  # i18n
const STATS: Array[String] = ["dmg", "hit", "crit"]
## Pixel marks, drawn like ClassIcon's (7x7, "#" drawn).
const SKULL := [".#####.", "#######", "#..#..#", "#######", ".##.##.", ".#####.", ".#.#.#."]
const LOCK := ["..###..", ".#...#.", ".#...#.", "#######", "###.###", "###.###", "#######"]
const LOSS := Color8(255, 106, 82)
const LOSS_FLASH := Color8(255, 241, 214)
const KO_COLOR := Color8(255, 138, 115)
const CHIP_COLORS := {"proc": UiTheme.GOLD_BRIGHT, "status": Color8(227, 196, 255),
	"switch": Color8(182, 212, 255), "resist": UiTheme.DIM}

var _plates: Array[PanelContainer] = []
## The thin lighter line under each plate.
var _plate_lines: Array[ColorRect] = []
var _names: Array[Label] = []
## Per side: the controls _fill_side sets (see _make_side).
var _sides: Array[Dictionary] = []
var _tag_cells: Array[Control] = []


func _init() -> void:
	visible = false
	# The plates run edge to edge just inside the gold frame; the rest keeps the usual padding.
	var frame := GildedStyleBox.new()
	frame.inner_line = false
	frame.set_content_margin_all(1)
	add_theme_stylebox_override("panel", frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var plates := HBoxContainer.new()
	plates.add_theme_constant_override("separation", 0)
	column.add_child(plates)
	for i in 2:
		var stack := VBoxContainer.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", 0)
		plates.add_child(stack)
		var plate := PanelContainer.new()
		stack.add_child(plate)
		var line := ColorRect.new()
		line.custom_minimum_size.y = 1
		stack.add_child(line)
		_plate_lines.append(line)
		var name_label := Label.new()
		name_label.theme_type_variation = &"NameLabel"
		name_label.add_theme_color_override("font_color", Color.WHITE)
		name_label.add_theme_font_size_override("font_size", UiTheme.SIZE_TITLE)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(name_label)
		_plates.append(plate)
		_names.append(name_label)
	var body := MarginContainer.new()
	body.add_theme_constant_override("margin_left", 19)
	body.add_theme_constant_override("margin_right", 19)
	body.add_theme_constant_override("margin_top", 10)
	body.add_theme_constant_override("margin_bottom", 13)
	column.add_child(body)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for i in 2:
		_sides.append(_make_side(i == 1))
	for row in ROWS.size():
		for col in 3:
			if col == 1:
				var caption := Label.new()
				caption.theme_type_variation = &"CaptionLabel"
				caption.text = tr(ROWS[row])
				caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				caption.custom_minimum_size.x = 56
				caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				grid.add_child(caption)
				if row == ROWS.size() - 1:
					_tag_cells.append(caption)
				continue
			var cell: Control = _sides[0 if col == 0 else 1].rows[row]
			cell.custom_minimum_size.x = SIDE_WIDTH
			grid.add_child(cell)
			if row == ROWS.size() - 1:
				_tag_cells.append(cell)


## One side's cells, a row each (ROWS); `mirrored`: the defender's, whose bars fill
## from the right.
func _make_side(mirrored: bool) -> Dictionary:
	var s := {}
	# Weapon: icon, triangle arrow, name, "!", spell cost.
	var weapon := HBoxContainer.new()
	weapon.alignment = BoxContainer.ALIGNMENT_CENTER
	weapon.add_theme_constant_override("separation", 6)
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
	# HP: now, and after the fight (or a skull), over a bar that pulses what it loses.
	var hp := VBoxContainer.new()
	hp.add_theme_constant_override("separation", 4)
	var nums := HBoxContainer.new()
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.add_theme_constant_override("separation", 8)
	hp.add_child(nums)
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
	var ko_text := Label.new()
	ko_text.text = tr("KO")
	ko_text.add_theme_font_override("font", UiTheme.display(700, 2))
	ko_text.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	ko_text.add_theme_color_override("font_color", KO_COLOR)
	s.ko.add_child(ko_text)
	nums.add_child(s.ko)
	s.hp_bar = GildedBar.new()
	s.hp_bar.custom_minimum_size.y = 10
	s.hp_bar.mirrored = mirrored
	hp.add_child(s.hp_bar)
	# MP: a thin bar; a shield beside it when a spell targets it.
	var mp := HBoxContainer.new()
	mp.add_theme_constant_override("separation", 6)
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
	s.rows = [weapon, hp, mp, s.stats.dmg, s.stats.hit, s.stats.crit, s.tags]
	return s


## Fills the forecast. `atk_label`: the spell being cast, instead of the attacker's
## weapon; `magic`: it's a magic spell (MP is the target's defense); `cost`: its MP.
func fill(attacker: Unit, defender: Unit, f: Dictionary, atk_label := "", magic := false, cost := 0) -> void:
	_fill_side(0, attacker, defender, f.atk, true, atk_label, cost, false)
	_fill_side(1, defender, attacker, f.def, f.can_counter, "", 0, magic)
	var tagged: bool = _sides[0].tags.get_child_count() + _sides[1].tags.get_child_count() > 0
	for cell in _tag_cells:
		cell.visible = tagged


func _fill_side(i: int, u: Unit, foe: Unit, stats: Dictionary, can_attack: bool, spell: String, cost: int,
		guarding: bool) -> void:
	var s: Dictionary = _sides[i]
	_plates[i].add_theme_stylebox_override("panel", _plate_style(Factions.COLORS[u.team], i == 1))
	_plate_lines[i].color = Color(Factions.COLORS[u.team].lightened(0.45), 0.5)
	_names[i].text = u.unit_name

	# Weapon line.
	var weapon := u.weapon
	if spell == "" and stats.has("weapon"):  # Master at Arms: the weapon it'll switch to
		for item in u.items:
			if item.get("name", "") == stats.weapon:
				weapon = item
				break
	var effective: bool = stats.get("multiplier", 1) > 1
	s.weapon.remove_theme_color_override("font_color")
	if spell != "":
		s.weapon.text = spell
		s.icon.set_icon(ClassIcon.for_item({"kind": "spellbook"}), BattleUI.MP_TO)
	elif not weapon.is_empty():
		s.weapon.text = weapon.name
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
	s.hp_now.text = str(u.hp)
	s.hp_arrow.visible = after != u.hp
	s.hp_after.visible = after != u.hp and after > 0
	s.hp_after.text = str(after)
	s.ko.visible = after == 0 and u.hp > 0
	s.hp_bar.ratio = float(u.hp) / maxi(1, u.max_hp)
	s.hp_bar.change = float(after - u.hp) / maxi(1, u.max_hp)

	# MP, its cost, and whether it's guarding against a spell.
	var has_mp := u.max_mp > 0
	for part in [s.mp_text, s.mp_bar]:
		part.visible = has_mp
	s.no_mp.visible = not has_mp
	s.shield.visible = guarding
	if has_mp:
		var left := maxi(0, u.mp - cost)
		s.mp_text.text = str(u.mp) if cost == 0 else "%d › %d" % [u.mp, left]
		s.mp_bar.ratio = float(u.mp) / u.max_mp
		s.mp_bar.change = float(left - u.mp) / u.max_mp
		s.mp_bar.fill_to = BattleUI.MP_TO.lightened(0.5) if guarding else BattleUI.MP_TO

	# Dmg, Hit, Crit: locked when this side can't strike.
	for key in STATS:
		var cell: StatCell = s.stats[key]
		cell.locked = not can_attack
		cell.set_number(str(stats.get(key, 0)))
		cell.set_mark("")
		cell.number.remove_theme_color_override("font_color")
		cell.glow = false
	if can_attack:
		var dmg: StatCell = s.stats.dmg
		var strikes: int = stats.get("strikes", 1)
		if strikes > 1:
			dmg.set_mark("×%d" % strikes, Factions.COLORS[u.team].lightened(0.45))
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


## Whether `u` is on the player's side (its "!" is green, as on the map).
static func _players_side(u: Unit) -> bool:
	return u.team == Unit.Team.PLAYER or not Factions.hostile(u.team, Unit.Team.PLAYER)


## A name plate: the faction's color, fading toward the middle of the panel.
static func _plate_style(color: Color, mirrored: bool) -> StyleBoxTexture:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var strong := Color(color, 0.85)
	var faint := Color(color, 0.3)
	g.colors = PackedColorArray([faint, strong] if mirrored else [strong, faint])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 1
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


# Pulses: the HP and MP a fight would take, the skull, and an effective hit's glow.
func _process(_delta: float) -> void:
	if not visible:
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU)
	var loss := LOSS.lerp(LOSS_FLASH, pulse)
	for s in _sides:
		s.hp_bar.lowered_color = loss
		s.mp_bar.lowered_color = BattleUI.MP_TO.lerp(LOSS_FLASH, pulse)
		s.ko.modulate = Color.WHITE.lerp(Color(1.6, 1.6, 1.6), pulse)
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
