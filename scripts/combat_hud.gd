class_name CombatHud
extends HBoxContainer
## The numbers while a fight plays out on the map (GBA's battle screen, without the
## animation): a window per fighter with its name, weapon, an HP bar that drains as
## the hits land, and its HIT, DMG (x2 when it doubles) and CRT. The player's side is
## on the right, as in GBA; the window of whoever is striking is lit, the other dimmed.
## BattleUI places it (top or bottom, away from the fight); BattleActions drives it.

## HP the bars drain (or fill) per second.
const DRAIN := 30.0
## The window that isn't striking.
const DIM := Color(0.7, 0.7, 0.78)

## [left, right]: the units shown, and each window's parts.
var units: Array[Unit] = []
var _sides: Array[Dictionary] = []
## The HP each bar shows, easing toward the unit's HP.
var _shown_hp: Array[float] = [0.0, 0.0]


func _init() -> void:
	add_theme_constant_override("separation", 24)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	for i in 2:
		_sides.append(_make_side())


func _make_side() -> Dictionary:
	var panel := PanelContainer.new()
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	# The side's color down the edge.
	var strip := ColorRect.new()
	strip.custom_minimum_size.x = 6
	row.add_child(strip)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.custom_minimum_size.x = 330
	row.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var name_label := _label(head, &"TitleLabel")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var weapon := _label(head, &"SubLabel")
	weapon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	column.add_child(hp_row)
	_label(hp_row, &"CaptionLabel", tr("HP")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar := GildedBar.new()
	bar.custom_minimum_size = Vector2(200, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(bar)
	var hp := _label(hp_row, &"TitleLabel")
	hp.custom_minimum_size.x = 44
	hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	column.add_child(stats)
	var values := {}
	for key in ["HIT", "DMG", "CRT"]:
		var caption := _label(stats, &"CaptionLabel", tr(key))
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value := _label(stats, &"TitleLabel")
		value.custom_minimum_size.x = 64
		values[key] = value
	return {"panel": panel, "strip": strip, "name": name_label, "weapon": weapon, "bar": bar, "hp": hp,
		"values": values}


func _label(parent: Control, variation := &"", text := "") -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	parent.add_child(label)
	return label


## Fills the windows for a fight between `attacker` and `defender` with forecast `f`
## (Combat.forecast or spell_forecast). `atk_label`: what the attacker uses, when it
## isn't its weapon (a spell).
func fill(attacker: Unit, defender: Unit, f: Dictionary, atk_label := "") -> void:
	var player_attacks := attacker.team == Unit.Team.PLAYER or defender.team != Unit.Team.PLAYER
	units.assign([defender, attacker] if player_attacks else [attacker, defender])
	for i in 2:
		var u := units[i]
		var is_attacker := u == attacker
		_fill_side(_sides[i], u, f.atk if is_attacker else f.def, is_attacker or f.can_counter,
			atk_label if is_attacker else "")
		_shown_hp[i] = u.hp
	striking(null)
	_refresh_hp()


func _fill_side(side: Dictionary, u: Unit, stats: Dictionary, can_strike: bool, label: String) -> void:
	side.strip.color = Factions.color_of(u)
	side.name.text = u.display_name()
	var weapon: Label = side.weapon
	weapon.text = label if label != "" else stats.get("weapon", u.weapon.get("name", "--"))
	weapon.remove_theme_color_override("font_color")
	if stats.triangle > 0:
		weapon.add_theme_color_override("font_color", BattleUI.ADVANTAGE)
	elif stats.triangle < 0:
		weapon.add_theme_color_override("font_color", BattleUI.DISADVANTAGE)
	if stats.get("multiplier", 1) > 1:
		weapon.text += " x%d" % stats.multiplier
		weapon.add_theme_color_override("font_color", BattleUI.EFFECTIVE)
	if stats.get("resisted", false):
		weapon.text += " 1/2"
	side.values.HIT.text = str(stats.hit) if can_strike else "--"
	side.values.DMG.text = ("%d%s" % [stats.dmg, " x%d" % stats.strikes if stats.get("strikes", 1) > 1 else ""]) if can_strike else "--"
	side.values.CRT.text = str(stats.crit) if can_strike else "--"


## Lights the window of `u` (the one striking now) and dims the other; null: both lit.
func striking(u: Unit) -> void:
	for i in 2:
		_sides[i].panel.modulate = Color.WHITE if u == null or units[i] == u else DIM


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_hp(delta)


## Eases each bar toward its unit's HP (a freed unit: down to 0).
func _refresh_hp(delta := 0.0) -> void:
	for i in units.size():
		var u = units[i]  # untyped: it may have died and been freed
		var valid := is_instance_valid(u)
		var hp := float(u.hp) if valid else 0.0
		_shown_hp[i] = hp if delta == 0.0 else move_toward(_shown_hp[i], hp, DRAIN * delta)
		if valid:
			_sides[i].bar.ratio = _shown_hp[i] / maxf(1.0, u.max_hp)
		_sides[i].hp.text = str(roundi(_shown_hp[i]))


## Whether the bars have caught up with the HP.
func settled() -> bool:
	for i in units.size():
		var hp := float(units[i].hp) if is_instance_valid(units[i]) else 0.0
		if not is_equal_approx(_shown_hp[i], hp):
			return false
	return true
