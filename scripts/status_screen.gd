class_name StatusScreen
extends Control
## Full-screen unit info, modeled on GBA Fire Emblem's status screen, in the Gilded Night
## look (docs/ui_theme.md). Laid out in SIZE units (the 16:9 screen), centered on the
## frame of a UiLayer.
##
## Left column (always shown): portrait, name, class and race beside the map sprite,
## level/EXP, HP and MP.
## Right panel: pages flipped with Left/Right, each a ledger across the panel. Stats
## (base values on bars as long as their caps, modifiers as +X; MOV, rescue, carrying,
## statuses), Items (weapon table, combat numbers, spells), Skills (innate, learned,
## equipment), Mount (mounted units only) and Biography (player units only: personal
## info beside the events).
## Detail mode (D): a highlight moves over the entries of the left column and the
## current page, and a box explains the highlighted one (text from Glossary).

const DIM := UiTheme.DIM
const CAPPED := Color8(130, 235, 120)
const CAPPED_TO := Color8(200, 255, 170)
const BAR_FROM := Color8(184, 145, 62)
const BAR_TO := UiTheme.GOLD_BRIGHT
const MP_FROM := Color8(84, 132, 220)
const MP_TO := Color8(170, 200, 255)
## Modifiers that raise a stat, and ones that lower it.
const BOOSTED := UiTheme.GOLD_BRIGHT
const LOWERED := Color8(235, 120, 105)
## Page ids, translated where shown; pages() picks the ones a unit has.
const PAGES: Array[String] = ["Stats", "Items", "Skills", "Mount", "Bio"]  # i18n
const STAT_ROWS := [["str", "STR"], ["int", "INT"], ["dex", "DEX"], ["agi", "AGI"],  # i18n
	["lck", "LCK"], ["def", "DEF"]]
const SIZE := Vector2(1280, 720)
const MARGIN := 40.0
const LEFT_WIDTH := 288.0
## The page panel, and where pages start inside it.
const PANEL_RECT := Rect2(384, 40, 856, 600)
const PAGE_ORIGIN := Vector2(36, 86)
const PAGE_WIDTH := 784.0
## A 96x80 portrait at 3x.
const PORTRAIT := Vector2(288, 240)
## Stat bars, like GBA's, are as long as the stat's cap: this many units per point.
const BAR_PER_POINT := 10.0
const BAR_MAX := 300.0
## Where the second column of a two-column page starts.
const COLUMN_2 := 470.0

## The dark veil behind the screen: see-through over the battle map, opaque over a busy
## screen (the prep screen sets 1). Set before the screen enters the tree.
var veil_alpha := 0.92
var unit: Unit
var page := 0
var detail := false

## Detail-mode targets: [{"node": Control, "text": String}]. The first
## `_left_count` belong to the left column, the rest to the current page.
var _entries: Array = []
var _left_count := 0
var _detail_index := 0
## Nodes drawn in the capped color; _process makes them pulse.
var _glow: Array[CanvasItem] = []
var _time := 0.0

var _left: Control
var _panel: Panel
var _page: Control
var _tabs: Array[Label] = []
var _hint: Label
var _highlight: Panel
var _desc_panel: PanelContainer
var _desc_label: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	position = (UiLayer.FRAME - SIZE) / 2.0
	add_child(UiLayer.backdrop(Color(6 / 255.0, 7 / 255.0, 20 / 255.0, veil_alpha)))

	_left = Control.new()
	add_child(_left)
	_panel = Panel.new()
	_panel.position = PANEL_RECT.position
	_panel.size = PANEL_RECT.size
	add_child(_panel)
	_page = Control.new()
	_page.position = PAGE_ORIGIN
	_panel.add_child(_page)
	for id in PAGES:
		var tab := _label(_panel, tr(id), Vector2(0, 26), &"CaptionLabel")
		tab.add_theme_font_size_override("font_size", 18)
		_tabs.append(tab)
	_hint = _label(self, "", Vector2(PANEL_RECT.position.x, PANEL_RECT.end.y + 10), &"SubLabel")

	_highlight = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTheme.GOLD, 0.12)
	sb.border_color = UiTheme.GOLD_BRIGHT
	sb.set_border_width_all(1)
	_highlight.add_theme_stylebox_override("panel", sb)
	_highlight.visible = false
	add_child(_highlight)

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.add_theme_font_size_override("font_size", UiTheme.SIZE_SMALL)
	_desc_label.custom_minimum_size.x = PAGE_WIDTH - 40
	_desc_panel = PanelContainer.new()
	var box: GildedStyleBox = UiTheme.hd().get_stylebox("panel", "PanelContainer").duplicate()
	box.fill_top = Color(UiTheme.NAVY_TOP, 1.0)  # opaque: the page behind shouldn't show through
	box.fill_bottom = Color(UiTheme.NAVY_BOTTOM, 1.0)
	_desc_panel.add_theme_stylebox_override("panel", box)
	_desc_panel.visible = false
	_desc_panel.add_child(_desc_label)
	add_child(_desc_panel)


func _process(delta: float) -> void:
	if not visible or _glow.is_empty():
		return
	_time += delta
	var pulse := 0.75 + 0.25 * sin(_time * 5.0)
	for node in _glow:
		node.modulate = Color(1, 1, 1, pulse)


# --- Public API -----------------------------------------------------------------

## Shows `u`, keeping the current page when it has it (Up/Down cycling keeps it).
func show_unit(u: Unit) -> void:
	var current := pages()[page] if unit else ""
	unit = u
	page = pages().find(current) if pages().has(current) else mini(page, page_count() - 1)
	detail = false
	_render()
	if not visible:
		visible = true
		UiTheme.appear(self, false)


func close() -> void:
	visible = false
	detail = false
	page = 0


## The unit's pages: Mount only while mounted, Biography only for player units.
func pages() -> Array[String]:
	return PAGES.filter(func(id: String) -> bool:
		return (id != "Mount" or not unit.mount.is_empty()) and (id != "Bio" or unit.team == Unit.Team.PLAYER))


func page_count() -> int:
	return pages().size()


func change_page(step: int) -> void:
	page = wrapi(page + step, 0, page_count())
	_render()


func enter_detail() -> void:
	if _entries.is_empty():
		return
	detail = true
	# Start on the page's first entry when it has any, otherwise on the left column.
	_detail_index = _left_count if _entries.size() > _left_count else 0
	_update_detail()


func exit_detail() -> void:
	detail = false
	_update_detail()


## Up/Down steps through the entries; Left/Right jumps between the left column and the page.
func move_detail(dir: Vector2i) -> void:
	if dir.y != 0:
		_detail_index = wrapi(_detail_index + dir.y, 0, _entries.size())
	elif dir.x != 0 and _entries.size() > _left_count:
		_detail_index = _left_count if _detail_index < _left_count else 0
	_update_detail()


func highlighted_text() -> String:
	return _entries[_detail_index].text if detail else ""


# --- Rendering ------------------------------------------------------------------

func _render() -> void:
	_glow.clear()
	_entries.clear()
	for parent in [_left, _page]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	_render_left()
	_left_count = _entries.size()
	var shown := pages()
	match shown[page]:
		"Stats":
			_render_stats()
		"Items":
			_render_items()
		"Skills":
			_render_skills()
		"Mount":
			_render_mount()
		"Bio":
			_render_bio()
	# The unit's tabs in a row, evenly spaced by their widths (tighter when there are more).
	var row: Array[Label] = []
	var widths := 0.0
	for i in _tabs.size():
		var at := shown.find(PAGES[i])
		var tab := _tabs[i]
		tab.visible = at >= 0
		tab.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if at == page else DIM)
		if at == page:
			tab.add_theme_stylebox_override("normal", UiTheme.tab_underline())
		else:
			tab.remove_theme_stylebox_override("normal")
		if tab.visible:
			row.append(tab)
			widths += tab.get_combined_minimum_size().x
	var gap := minf(56.0, (PAGE_WIDTH - widths) / maxi(row.size() - 1, 1))
	var x := PAGE_ORIGIN.x
	for tab in row:
		tab.position.x = x
		x += tab.get_combined_minimum_size().x + gap
	_update_detail()


func _render_left() -> void:
	# Portrait placeholder in a gilded frame: team color, class icon or initial, movement
	# badge (until units have portraits).
	var frame := PanelContainer.new()
	frame.position = Vector2(MARGIN, MARGIN)
	_left.add_child(frame)
	var portrait := Panel.new()
	portrait.custom_minimum_size = PORTRAIT
	var style := StyleBoxFlat.new()
	style.bg_color = Factions.COLORS[unit.team].darkened(0.3)
	portrait.add_theme_stylebox_override("panel", style)
	frame.add_child(portrait)
	var icon := ClassIcon.for_class(unit.unit_class)
	if not icon.is_empty():
		var view := ClassIcon.new()
		view.pixels = icon
		view.position = Vector2(48, 32)
		view.size = PORTRAIT - Vector2(96, 64)
		portrait.add_child(view)
	else:
		var initial := _label(portrait, unit.token_letter(), Vector2.ZERO)
		initial.add_theme_font_override("font", UiTheme.display(700))
		initial.add_theme_font_size_override("font_size", 120)
		initial.size = PORTRAIT
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if Unit.MOVE_TYPE_BADGES.has(unit.move_type):
		var badge := ColorRect.new()
		badge.color = Unit.MOVE_TYPE_BADGES[unit.move_type]
		badge.position = Vector2(PORTRAIT.x - 34, 10)
		badge.size = Vector2(24, 24)
		portrait.add_child(badge)

	var x := MARGIN + 6
	var name_label := _label(_left, unit.unit_name, Vector2(MARGIN, 322), &"NameLabel")
	name_label.add_theme_font_size_override("font_size", 36)
	name_label.size.x = LEFT_WIDTH
	_render_sprite(Vector2(MARGIN + LEFT_WIDTH, 374))
	_entry(_label(_left, unit.unit_class, Vector2(x, 376)), Glossary.unit_class(unit))
	_entry(_label(_left, unit.race, Vector2(x, 408), &"SubLabel"), Glossary.race(unit))
	_entry(_label(_left, tr("Lv %d") % unit.level, Vector2(x, 456)), Glossary.stat("lv", unit))
	if unit.team == Unit.Team.PLAYER:
		_entry(_label(_left, tr("Exp %d") % unit.exp_points, Vector2(x + 110, 456)), Glossary.stat("exp", unit))
	_meter(Vector2(x, 504), "HP", unit.hp, unit.max_hp, UiTheme.HP_FROM, UiTheme.HP_TO, Glossary.stat("hp", unit))
	_meter(Vector2(x, 542), "MP", unit.mp, unit.max_mp, MP_FROM, MP_TO, Glossary.stat("mp", unit))


## The unit's idle map sprite at 2x, its right edge at `at.x`, centered between the
## class and race rows (from `at.y`); nothing while its class has no sprite.
func _render_sprite(at: Vector2) -> void:
	var sprite_name := MapSprites.sprite_name(unit.unit_class, unit.mount.get("species", ""))
	if sprite_name == "":
		return
	var view := MapSpriteView.new()
	view.sprite = MapSprites.frames(sprite_name, MapSprites.look_for(unit), "idle")
	view.mirrored = MapSprites.mirror(view.sprite, "idle", unit.team)
	view.size = Vector2.ONE * view.sprite.cell * MapSpriteView.SCALE
	view.position = Vector2(at.x - view.size.x, at.y + 16 - view.size.y / 2.0)
	_left.add_child(view)


## A caption, a bar and "cur / max" in a row of the left column; the numbers are the entry.
func _meter(pos: Vector2, caption: String, value: int, most: int, from: Color, to: Color, help: String) -> void:
	_label(_left, tr(caption), pos + Vector2(0, 6), &"CaptionLabel")
	_bar(_left, pos + Vector2(46, 14), 150, float(value) / maxi(most, 1), from, to)
	var numbers := _label(_left, "%d / %d" % [value, most], pos + Vector2(196, 0))
	numbers.custom_minimum_size.x = 90
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_entry(numbers, help)


## GBA's personal data: each stat's own value in front of a bar as long as its cap,
## what changes it in combat (mount, skills, Inspire, carrying) as +X after the value.
## Beside them: MOV, rescue, who it's carrying, statuses.
func _render_stats() -> void:
	const ROW := 46.0
	var combat := {"str": unit.combat_str(), "int": unit.combat_int(), "dex": unit.combat_dex(),
		"agi": unit.combat_agi(), "lck": unit.combat_lck(), "def": unit.combat_def()}
	for i in STAT_ROWS.size():
		var key: String = STAT_ROWS[i][0]
		var row_y := i * ROW
		var own: int = unit.get(Experience.STATS[key])
		var change: int = combat[key] - own
		var most := unit.stat_cap(key)
		var capped := unit.is_capped(key)
		_label(_page, tr(STAT_ROWS[i][1]), Vector2(0, row_y + 7), &"CaptionLabel")
		var value_label := _label(_page, str(own), Vector2(52, row_y))
		value_label.custom_minimum_size.x = 40
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if capped:
			value_label.add_theme_color_override("font_color", CAPPED)
		var text := Glossary.stat(key, unit)
		var bonus := Skills.stat_bonus(unit, key)
		if bonus != 0:
			text += " " + tr("Skills: %+d.") % bonus
		if not unit.mount.is_empty():
			text += " " + tr("Mounted: rider %d / 2 + %s %d.") % [own, unit.mount.name, unit.mount.stats.get(key, 0)]
		if unit.inspire_bonus > 0 and key in ["str", "def"]:
			text += " " + tr("Inspired: %+d.") % unit.inspire_bonus
		if unit.carrying and key in ["dex", "agi"]:
			text += " " + tr("Carrying %s: halved.") % unit.carrying.unit_name
		_entry(value_label, text)
		if change != 0:
			var mod := _label(_page, "%+d" % change, Vector2(98, row_y + 3), &"SubLabel")
			mod.add_theme_color_override("font_color", BOOSTED if change > 0 else LOWERED)
		var fill := _bar(_page, Vector2(150, row_y + 13), minf(most * BAR_PER_POINT, BAR_MAX), float(own) / most,
			CAPPED if capped else BAR_FROM, CAPPED_TO if capped else BAR_TO)
		fill.glow = capped
		if capped:
			_glow.append(value_label)
			_glow.append(fill)

	# The second column: GBA's Mov, Aid, Trv and Cond.
	var x := COLUMN_2
	var mov_bonus := Skills.stat_bonus(unit, "mov")
	_label(_page, tr("MOV"), Vector2(x, 7), &"CaptionLabel")
	var mov := _label(_page, str(unit.mov - mov_bonus), Vector2(x + 110, 0))
	_entry(mov, tr(Glossary.STATS.mov) + " " + (tr(Glossary.MOVE_TYPES[unit.move_type]) if Glossary.MOVE_TYPES.has(unit.move_type) else ""))
	if mov_bonus != 0:
		var mod := _label(_page, "%+d" % mov_bonus, Vector2(x + 140, 3), &"SubLabel")
		mod.add_theme_color_override("font_color", BOOSTED if mov_bonus > 0 else LOWERED)
	_label(_page, unit.move_type.capitalize(), Vector2(x + 190, 3), &"SubLabel")

	_label(_page, tr("Rescue"), Vector2(x, ROW + 7), &"CaptionLabel")
	# Ships don't Rescue: allies Board them, as many as the ship has room for.
	var capacity := unit.cargo_space() + unit.passengers.size()
	var rescue := tr("Carries allies") if unit.can_carry() else (tr("Can be carried") if unit.can_be_carried() else "--")
	var rescue_help := tr("Mounted units and carriers can Rescue allies on foot. Carrying halves DEX and AGI.")
	if unit.is_ship():
		rescue = tr("Holds %d") % capacity
		rescue_help = tr("Adjacent allies can Board this ship, up to %d at once. It Unloads them onto cells next to it.") % capacity
	_entry(_label(_page, rescue, Vector2(x + 110, ROW)), rescue_help)

	_label(_page, tr("Carrying"), Vector2(x, 2 * ROW + 7), &"CaptionLabel")
	var aboard := "--"
	if unit.carrying:
		aboard = unit.carrying.unit_name
	elif unit.carried_by:
		aboard = tr("Carried by %s") % unit.carried_by.unit_name
	if unit.is_ship():
		var names: Array[String] = []
		for p in unit.passengers:
			names.append(p.unit_name)
		aboard = "%d/%d" % [names.size(), capacity]
		if not names.is_empty():
			aboard += "  " + ", ".join(names)
	var aboard_label := _label(_page, aboard, Vector2(x + 110, 2 * ROW))
	aboard_label.clip_text = true
	aboard_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	aboard_label.size.x = PAGE_WIDTH - x - 110
	if unit.is_ship():
		_entry(aboard_label, aboard)

	_render_statuses(Vector2(x, 3 * ROW))


## One square per status in its map color, with its initial (placeholders for icons);
## highlight one in detail mode for what it does and how long it lasts.
func _render_statuses(pos: Vector2) -> void:
	_label(_page, tr("Status"), pos + Vector2(0, 7), &"CaptionLabel")
	if unit.statuses.is_empty():
		_label(_page, "--", pos + Vector2(110, 0))
		return
	var x := pos.x + 110
	for status: String in unit.statuses:
		var square := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Statuses.get_data(status).color
		style.border_color = UiTheme.GOLD
		style.set_border_width_all(1)
		square.add_theme_stylebox_override("panel", style)
		square.position = Vector2(x, pos.y + 2)
		square.size = Vector2(30, 30)
		_page.add_child(square)
		var initial := _label(square, status.left(1), Vector2.ZERO)
		initial.add_theme_font_override("font", UiTheme.display(700))
		initial.add_theme_font_size_override("font_size", 18)
		initial.size = square.size
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_entry(square, "%s (%s): %s" % [status, Statuses.duration_text(unit.statuses[status], status).to_lower(),
			Statuses.get_data(status).description])
		x += 38.0


## The inventory as a table (weapons' numbers in columns), the combat numbers of the
## equipped weapon, then the spells as a table.
func _render_items() -> void:
	const ROW := 36.0
	const ITEM_COLUMNS := [["Type", 270.0], ["Mt", 400.0], ["Hit", 466.0], ["Crit", 532.0],  # i18n
		["Wt", 600.0], ["Rng", 656.0], ["Uses", 720.0]]
	_headers(ITEM_COLUMNS, 0.0, "Item")
	var top := 34.0
	if unit.items.is_empty():
		_label(_page, tr("No items"), Vector2(30, top), &"SubLabel")
	var equipped := unit.equipped_index()
	for i in unit.items.size():
		var it := unit.items[i]
		var y := top + i * ROW
		if i == equipped:
			var mark := _label(_page, tr("E"), Vector2(0, y + 6), &"CaptionLabel")
			mark.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		_entry(_label(_page, it.name, Vector2(30, y)), Glossary.item(it))
		if Items.is_weapon(it):
			var reach := str(it.min_rng) if it.min_rng == it.max_rng else "%d-%d" % [it.min_rng, it.max_rng]
			var cells := [tr(str(it.type).capitalize()), str(Weapons.mt(it)), str(Weapons.hit(it)),
				str(Weapons.crit(it)), str(it.wt), reach,
				tr("broken") if Weapons.is_broken(it) else "%d/%d" % [it.uses, Weapons.max_uses(it)]]
			for c in cells.size():
				_cell(cells[c], ITEM_COLUMNS[c][1], y, c == 0)
		elif it.has("uses"):
			_cell(str(it.uses), ITEM_COLUMNS[-1][1], y)

	# Combat numbers for the equipped weapon (before terrain and the weapon triangle).
	var armed := not unit.weapon.is_empty()
	var rng := "--"
	if armed:
		rng = str(unit.min_range) if unit.min_range == unit.max_range \
			else "%d-%d" % [unit.min_range, unit.max_range]
	var numbers := [  # i18n
		["Atk", Combat.base_attack(unit) if armed else "--", "atk"],
		["Hit", Combat.base_hit(unit) if armed else "--", "hit"],
		["Avo", Combat.base_avoid(unit), "avo"],
		["Crit", Combat.base_crit(unit) if armed else "--", "crit"],
		["AS", Combat.attack_speed(unit), "as"],
		["Rng", rng, "rng"],
	]
	top += Unit.MAX_ITEMS * ROW + 18
	_divider(top - 10)
	for i in numbers.size():
		var pos := Vector2(i * 130.0, top)
		_label(_page, tr(numbers[i][0]), pos + Vector2(0, 7), &"CaptionLabel")
		_entry(_label(_page, str(numbers[i][1]), pos + Vector2(56, 0)), tr(Glossary.COMBAT[numbers[i][2]]))

	if not unit.spells.is_empty():
		const SPELL_COLUMNS := [["MP", 400.0], ["Pow", 466.0], ["Hit", 532.0], ["Rng", 656.0]]  # i18n
		var spells_top := top + 56
		_divider(spells_top - 10)
		_headers(SPELL_COLUMNS, spells_top, "Spell")
		for i in unit.spells.size():
			var s: String = unit.spells[i]
			var spell := Spells.get_spell(s)
			var y := spells_top + 34 + i * ROW
			_entry(_label(_page, s, Vector2(30, y)), Glossary.spell(s))
			var srng := str(spell.min_rng) if spell.min_rng == spell.max_rng else "%d-%d" % [spell.min_rng, spell.max_rng]
			var cells := [str(Spells.cost(unit, s)), str(spell.get("power", "--")), str(spell.get("hit", "--")), srng]
			for c in cells.size():
				_cell(cells[c], SPELL_COLUMNS[c][1], y)


## Innate skills (personal, class, mount, race) apart from learned ones (with their
## empty slots) and what equipment grants; each with its source and what it does.
func _render_skills() -> void:
	const ROW := 36.0
	var innate := []
	var equipment := []
	var shown := Skills.visible_sources(unit)
	var innate_skills := Skills.innate(unit)
	for pair in shown:
		if pair[1] == "Learned":
			continue
		(innate if innate_skills.has(pair[0]) else equipment).append(pair)
	var y := 0.0
	y = _skill_section(tr("Innate"), innate, y, tr("None"))
	y += 14
	_divider(y - 8)
	var learned := []
	for skill: String in unit.learned:
		if not Skills.is_hidden(skill):
			learned.append([skill, ""])
	var heading := "%s  %d/%d" % [tr("Learned"), unit.learned.size(), Skills.LEARNED_CAP]
	_label(_page, heading, Vector2(0, y + 7), &"CaptionLabel")
	y += 34
	for i in Skills.LEARNED_CAP:
		if i < learned.size():
			_skill_row(learned[i][0], "", y)
		else:
			_label(_page, "--", Vector2(16, y), &"SubLabel")
		y += ROW
	if not equipment.is_empty():
		y += 14
		_divider(y - 8)
		_skill_section(tr("Equipment"), equipment, y, "")


## A caption and one row per [skill, source]; the y under it.
func _skill_section(caption: String, rows: Array, y: float, empty: String) -> float:
	_label(_page, caption, Vector2(0, y + 7), &"CaptionLabel")
	y += 34
	if rows.is_empty():
		_label(_page, empty, Vector2(16, y), &"SubLabel")
		y += 36
	for pair in rows:
		_skill_row(pair[0], tr(pair[1]), y)
		y += 36
	return y


## Skill name, source and its description cut to one line (the help box has all of it).
func _skill_row(skill: String, source: String, y: float) -> void:
	var description: String = Skills.get_data(skill).description
	_entry(_label(_page, skill, Vector2(16, y)), "%s: %s" % [skill, description])
	_label(_page, source, Vector2(250, y + 3), &"SubLabel")
	var effect := _label(_page, description, Vector2(400, y + 3), &"SubLabel")
	effect.clip_text = true
	effect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	effect.size.x = PAGE_WIDTH - 400


## The mount's record: name, species, level, then a ledger of its stats against the
## species' caps and what the rider ends up with (rider / 2 + mount), MOV and skills.
func _render_mount() -> void:
	const ROW := 40.0
	var m := unit.mount
	var data := Mounts.species_data(m.species)
	var name_label := _label(_page, m.name, Vector2(0, -6), &"NameLabel")
	name_label.add_theme_font_size_override("font_size", 28)
	_entry(_label(_page, "%s, %s" % [tr(m.species), tr(m.gender.capitalize())], Vector2(0, 36), &"SubLabel"),
		"%s: %s" % [m.species, tr(data.description)])
	_entry(_label(_page, tr("Lv %d") % m.level, Vector2(COLUMN_2, 6)),
		tr("Mount level (cap %d). Mounts level up on their own from their rider's fights.") % Mounts.LEVEL_CAP)
	var exp_text := "--" if m.level >= Mounts.LEVEL_CAP else str(m.exp)
	_entry(_label(_page, tr("Exp %s") % exp_text, Vector2(COLUMN_2 + 90, 6)),
		tr("%d EXP per level; this species earns x%s.") % [Mounts.EXP_PER_LEVEL, str(data.exp_rate)])
	var top := 84.0
	_divider(top - 12)
	_headers([["Rider", COLUMN_2 + 30], ["Mount", COLUMN_2 + 140], ["Total", COLUMN_2 + 250]], top, "")  # i18n
	top += 30
	for i in STAT_ROWS.size():
		var key: String = STAT_ROWS[i][0]
		var row_y := top + i * ROW
		var value: int = m.stats.get(key, 0)
		var most := Mounts.cap(m.species, key)
		var capped := value >= most
		_label(_page, tr(STAT_ROWS[i][1]), Vector2(0, row_y + 7), &"CaptionLabel")
		var value_label := _label(_page, str(value), Vector2(52, row_y))
		value_label.custom_minimum_size.x = 40
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if capped:
			value_label.add_theme_color_override("font_color", CAPPED)
		_entry(value_label, tr("Added to the rider's %s / 2 while riding. Cap: %d.") % [tr(STAT_ROWS[i][1]), most])
		var fill := _bar(_page, Vector2(150, row_y + 13), minf(most * BAR_PER_POINT, BAR_MAX), float(value) / most,
			CAPPED if capped else BAR_FROM, CAPPED_TO if capped else BAR_TO)
		fill.glow = capped
		if capped:
			_glow.append(value_label)
			_glow.append(fill)
		var own: int = unit.get(Experience.STATS[key])
		_cell("%d / 2" % own, COLUMN_2 + 30, row_y, true)
		_cell("+ %d" % value, COLUMN_2 + 140, row_y, true)
		_cell("= %d" % unit.ridden(own, key), COLUMN_2 + 250, row_y, true)
	var y := top + STAT_ROWS.size() * ROW + 12
	_divider(y - 8)
	_label(_page, tr("MOV"), Vector2(0, y + 7), &"CaptionLabel")
	_entry(_label(_page, "%d  %s" % [data.mov, str(data.move).capitalize()], Vector2(84, y)),
		tr(Glossary.STATS.mov) + " " + (tr(Glossary.MOVE_TYPES[data.move]) if Glossary.MOVE_TYPES.has(data.move) else ""))
	var skills: Array = m.get("skills", [])
	if not skills.is_empty():
		_label(_page, tr("Skills"), Vector2(COLUMN_2, y + 7), &"CaptionLabel")
		var x := COLUMN_2 + 90
		for skill: String in skills:
			var label := _label(_page, skill, Vector2(x, y))
			_entry(label, "%s: %s" % [skill, Skills.get_data(skill).description])
			x += label.get_combined_minimum_size().x + 24


## Two columns: personal info (the roster's description, kills, gold, mount, first
## class) and the biography's events.
func _render_bio() -> void:
	const PERSONAL_WIDTH := 300.0
	var about: Array[String] = []
	var events: Array = []
	for entry in unit.biography:
		# Roster lines are plain strings; events are Text entries.
		if entry is Dictionary:
			events.append(entry)
		else:
			about.append(Text.render(entry))
	var y := 0.0
	_label(_page, tr("Personal"), Vector2(0, 7), &"CaptionLabel")
	y += 36
	for line in about:
		var label := _wrapped(line, Vector2(0, y), PERSONAL_WIDTH, false)
		_entry(label, line)
		y += label.get_combined_minimum_size().y + 8
	y += 8
	var facts := []
	if unit.gender != "none":
		facts.append(["Gender", tr(unit.gender.capitalize()), tr("Some mounts accept riders of only one gender.")])  # i18n
	facts.append_array([  # i18n
		["Kills", str(unit.kills), tr("Foes this unit has defeated.")],
		["Gold", str(unit.gold), tr("Gold carried; a defeated unit's gold goes to the side that beat it.")],
	])
	if not unit.mount.is_empty():
		facts.append(["Mount", unit.mount.name, "%s, %s" % [tr(unit.mount.species), tr(unit.mount.gender.capitalize())]])
	if unit.base_class != "" and unit.base_class != unit.unit_class:
		facts.append(["Began as", unit.base_class, tr("The class this unit started out in.")])
	for fact in facts:
		_label(_page, tr(fact[0]), Vector2(0, y + 7), &"CaptionLabel")
		_entry(_label(_page, fact[1], Vector2(130, y)), fact[2])
		y += 36

	var rule := ColorRect.new()
	rule.color = Color(UiTheme.GOLD, 0.3)
	rule.position = Vector2(PERSONAL_WIDTH + 24, 0)
	rule.size = Vector2(1, PANEL_RECT.size.y - PAGE_ORIGIN.y - 30)
	_page.add_child(rule)
	var x := PERSONAL_WIDTH + 48
	_label(_page, tr("Biography"), Vector2(x, 7), &"CaptionLabel")
	y = 36.0
	if events.is_empty():
		_label(_page, tr("No notable events yet."), Vector2(x, y), &"SubLabel")
	for entry in events:
		var event := Text.render(entry)
		var line := _wrapped("– " + event, Vector2(x, y), PAGE_WIDTH - x, true)
		_entry(line, event)
		y += line.get_combined_minimum_size().y + 8


## A body label wrapped to `width` (italic for the biography's look).
func _wrapped(text: String, pos: Vector2, width: float, italic: bool) -> Label:
	# Wrapping must be set up before the text, or the label keeps its one-line width.
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_override("font", UiTheme.body(italic))
	line.custom_minimum_size.x = width
	line.size = Vector2(width, 0)
	line.text = text
	line.position = pos
	_page.add_child(line)
	return line


## Column captions for a table: the first column's at x 30, then [[caption, x]].
func _headers(columns: Array, y: float, first: String) -> void:
	if first != "":
		_label(_page, tr(first), Vector2(30, y + 7), &"CaptionLabel")
	for column in columns:
		_label(_page, tr(column[0]), Vector2(column[1], y + 7), &"CaptionLabel")


## A table cell: body text, dim unless `bright`.
func _cell(text: String, x: float, y: float, bright := false) -> void:
	_label(_page, text, Vector2(x, y + 3), &"" if bright else &"SubLabel")


## A faint gold rule across the page.
func _divider(y: float) -> void:
	var rule := ColorRect.new()
	rule.color = Color(UiTheme.GOLD, 0.3)
	rule.position = Vector2(0, y)
	rule.size = Vector2(PAGE_WIDTH, 1)
	_page.add_child(rule)


# --- Detail mode ------------------------------------------------------------------

func _update_detail() -> void:
	_hint.text = tr("Arrows: select   D/X: back") if detail \
		else tr("L/R: page  U/D: unit  D: info  X: close")
	var active := detail and not _entries.is_empty()
	_highlight.visible = active
	_desc_panel.visible = active
	if not active:
		return
	_detail_index = clampi(_detail_index, 0, _entries.size() - 1)
	var node: Control = _entries[_detail_index].node
	var rect := Rect2(node.global_position - global_position, node.get_combined_minimum_size().max(node.size))
	_highlight.position = rect.position - Vector2(8, 3)
	_highlight.size = rect.size + Vector2(16, 6)
	_desc_label.text = _entries[_detail_index].text
	_desc_panel.reset_size()
	# Like GBA help boxes: right under the highlighted entry (above it if there's no
	# room), in the page column so the left column stays readable.
	var box_h := _desc_panel.get_combined_minimum_size().y
	var y := rect.end.y + 10
	if y + box_h > SIZE.y - 12:
		y = rect.position.y - box_h - 10
	_desc_panel.position = Vector2(PANEL_RECT.position.x + 16, y)


# --- Helpers ----------------------------------------------------------------------

func _label(parent: Node, text: String, pos: Vector2, variation := &"") -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.theme_type_variation = variation
	parent.add_child(label)
	return label


## A gilded bar; returned so it can glow.
func _bar(parent: Node, pos: Vector2, width: float, fraction: float, from: Color, to: Color) -> GildedBar:
	var bar := GildedBar.new()
	bar.position = pos
	bar.size = Vector2(width, 8)
	bar.ratio = fraction
	bar.fill_from = from
	bar.fill_to = to
	parent.add_child(bar)
	return bar


func _entry(node: Control, text: String) -> void:
	_entries.append({"node": node, "text": text})


## A map sprite's animation drawn at SCALE, pixel-sharp, mirrored when its side faces right.
class MapSpriteView extends Control:
	const SCALE := 2.0
	var sprite: Dictionary
	var mirrored := false
	var _frame := -1

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		var frame := MapSprites.frame_at(sprite.durations, Time.get_ticks_msec())
		if frame != _frame:
			_frame = frame
			queue_redraw()

	func _draw() -> void:
		var cell: int = sprite.cell
		var src := Rect2(maxi(_frame, 0) * cell, 0, cell, cell)
		if mirrored:
			draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
		if sprite.shadow:
			draw_texture_rect_region(sprite.shadow, Rect2(Vector2.ZERO, size), src, Color(1, 1, 1, MapSprites.SHADOW_ALPHA))
		draw_texture_rect_region(sprite.body, Rect2(Vector2.ZERO, size), src)
