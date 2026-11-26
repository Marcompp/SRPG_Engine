class_name StatusScreen
extends Control
## Full-screen unit info, modeled on GBA Fire Emblem's status screen, in the Gilded Night
## look (docs/ui_theme.md). Laid out in SIZE units (the 16:9 screen), centered on the
## frame of a UiLayer.
##
## Left column (always shown): portrait, name, class and race beside the map sprite,
## level/EXP, HP and MP, and the unit's types (what weapons are effective against).
## Right panel: pages flipped with Left/Right, each a ledger across the panel. Stats
## (the front page: base values on bars as long as their caps, modifiers as +X and on
## the bars; MOV, mount, carrying, statuses and Talk, as they apply; the equipped weapon
## and the combat numbers), Items (the weapon types it can use, the inventory, spells),
## Skills (innate, learned, temporary, equipment), Mount (mounted units only) and Biography (player
## units only: personal info beside the events) and Map (in battle: the whole map as it
## stands, the unit ringed).
## Detail mode (D): a highlight moves over the entries of the left column and the
## current page by where they are on screen, and a box explains the highlighted one
## (text from Glossary).

const DIM := UiTheme.DIM
const CAPPED := Color8(130, 235, 120)
const CAPPED_TO := Color8(200, 255, 170)
const BAR_FROM := Color8(184, 145, 62)
const BAR_TO := UiTheme.GOLD_BRIGHT
const MP_FROM := Color8(84, 132, 220)
const MP_TO := Color8(170, 200, 255)
## Modifiers that raise a stat, and ones that lower it (their numbers and bar segments).
const RAISED := Color8(96, 205, 150)
const LOWERED := Color8(235, 120, 105)
## Type squares for tags without a move type's badge color.
const TAG_COLOR := Color8(120, 96, 60)
## Page ids, translated where shown; pages() picks the ones a unit has.
const PAGES: Array[String] = ["Stats", "Items", "Skills", "Mount", "Bio", "Map"]  # i18n
const STAT_ROWS := [["str", "STR"], ["int", "INT"], ["dex", "DEX"], ["agi", "AGI"],  # i18n
	["lck", "LCK"], ["def", "DEF"]]
const SIZE := Vector2(1280, 720)
const MARGIN := 40.0
const LEFT_WIDTH := 288.0
## The page panel, and where pages start inside it.
const PANEL_RECT := Rect2(384, 40, 856, 600)
const PAGE_ORIGIN := Vector2(36, 86)
const PAGE_WIDTH := 784.0
## The page's height on screen. A page that runs longer (a unit with many skills) is cut
## off there, with an arrow; in detail mode it scrolls to keep the highlighted entry in
## view, with SCROLL_CONTEXT around it (a section's caption).
const PAGE_HEIGHT := PANEL_RECT.size.y - PAGE_ORIGIN.y - 30
const SCROLL_CONTEXT := 40.0
## How far past the page's edges it still shows (labels set a little outside it).
const VIEW_MARGIN := 12.0
## The Skills page's grid: two columns across the page.
const SKILL_COLUMN := PAGE_WIDTH / 2
## Room for the diamond before each skill's name.
const SKILL_INDENT := 20.0
## The portrait's frame. The 112x98 portrait shows in it at 3x, cut to the head and
## shoulders: the portrait pixel at the frame's top left is PORTRAIT_CROP.
const PORTRAIT := Vector2(288, 240)
const PORTRAIT_SCALE := 3.0
const PORTRAIT_CROP := Vector2(0, 10)
## The portrait's shadow on the frame's background: its silhouette in this color,
## moved this many portrait pixels (right, away from the way the art faces, and up).
const PORTRAIT_SHADOW := Color(0, 0, 0, 0.35)
const PORTRAIT_SHADOW_OFFSET := Vector2(3, -1)
## Stat bars, like GBA's, are as long as the stat's cap: this many units per point. A
## stat past its cap runs on past the bar's outline, up to BAR_ROOM from its start
## (where the second column begins), fading out if it goes further.
const BAR_PER_POINT := 10.0
const BAR_MAX := 300.0
const BAR_ROOM := 320.0
## Where the second column of a two-column page starts, and its values inside it.
const COLUMN_2 := 470.0
const VALUE_X := 110.0
## How far above or below Left/Right may land within the left column or the page.
const SIDEWAYS_REACH := 60.0
## The Mount page's picture space: room for a 64-pixel sprite cell at 2x.
const MOUNT_PICTURE := Vector2(176, 128)

## The dark veil behind the screen: see-through over the battle map, opaque over a busy
## screen (the prep screen sets 1). Set before the screen enters the tree.
var veil_alpha := 0.92
var unit: Unit
## Who a unit has a Talk with, either way: (Unit) -> Array[Unit]. The battle sets it; the
## prep screen has no map, so its status screen shows no Talk line.
var talk_partners := Callable()
## The board for the Map page: (Unit) -> Dictionary (Minimap.board_of). The battle sets
## it; without it (the prep screen) there's no Map page.
var map_board := Callable()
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
## The page, inside a view that clips it to PAGE_HEIGHT; scrolled down by `_scroll`.
var _view: Control
var _page: Control
var _scroll := 0.0
var _more_above: Polygon2D
var _more_below: Polygon2D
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
	_view = Control.new()
	_view.clip_contents = true
	_view.position = PAGE_ORIGIN - Vector2.ONE * VIEW_MARGIN
	_view.size = Vector2(PAGE_WIDTH, PAGE_HEIGHT) + Vector2.ONE * VIEW_MARGIN * 2
	_panel.add_child(_view)
	_page = Control.new()
	_page.position = Vector2.ONE * VIEW_MARGIN
	_view.add_child(_page)
	var arrow_x := PAGE_ORIGIN.x + PAGE_WIDTH + 14
	_more_above = _scroll_arrow(Vector2(arrow_x, PAGE_ORIGIN.y), -1)
	_more_below = _scroll_arrow(Vector2(arrow_x, PAGE_ORIGIN.y + PAGE_HEIGHT), 1)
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


## The unit's pages: Mount only while mounted, Biography only for player units, Map
## only in battle.
func pages() -> Array[String]:
	return PAGES.filter(func(id: String) -> bool:
		return (id != "Mount" or not unit.mount.is_empty()) and (id != "Bio" or unit.team == Unit.Team.PLAYER) 			and (id != "Map" or map_board.is_valid()))


## The unit Z switches to: the one this unit carries, or the one carrying it. On a
## ship, Z goes through the passengers and back to the ship. Null when there's none.
func linked_unit() -> Unit:
	if unit.carrying:
		return unit.carrying
	if not unit.passengers.is_empty():
		return unit.passengers[0]
	if unit.carried_by:
		var aboard := unit.carried_by.passengers
		var i := aboard.find(unit)
		if i >= 0 and i + 1 < aboard.size():
			return aboard[i + 1]
	return unit.carried_by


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


## Moves the highlight to the nearest entry on screen in direction `dir`. Left/Right
## take the closest one that way, favoring the same row, so they cross between the left
## column and the page and between a page's columns. Up/Down stay in their part of the
## screen (the left column or the page): the closest one in the same column, else the
## closest one that way at all, else they wrap around to the top or bottom row.
## Left/Right with nothing that way stay put; within one part of the screen they only
## go to entries about level with the highlighted one (SIDEWAYS_REACH).
func move_detail(dir: Vector2i) -> void:
	if dir == Vector2i.ZERO or _entries.is_empty():
		return
	var from := _entry_rect(_detail_index)
	var axis := Vector2(dir).normalized()
	var side := Vector2(axis.y, axis.x)
	var vertical := dir.y != 0
	var on_left := _detail_index < _left_count
	var choices: Array[int] = []
	for i in _entries.size():
		if i != _detail_index and (not vertical or (i < _left_count) == on_left):
			choices.append(i)
	var best := -1
	var best_score := INF
	for pass_ in ([true, false] if vertical else [false]):
		for i in choices:
			var r := _entry_rect(i)
			# Ahead: its middle is past the highlighted entry's edge that way (labels in
			# a column start together but differ in width, so middles alone would mislead).
			var ahead := _edge_gap(from, Rect2(r.get_center(), Vector2.ZERO), axis)
			var in_line := _overlaps(from, r, side)
			if ahead <= 0.0 or (pass_ and not in_line):
				continue
			# Sideways within one part of the screen: only to entries about level with it
			# (its rows don't always line up), never down to a far row.
			if not vertical and (i < _left_count) == on_left and not in_line 					and absf(r.get_center().y - from.get_center().y) > SIDEWAYS_REACH:
				continue
			# Gap between the facing edges (0 when they overlap), then how far off the line.
			var gap := maxf(0.0, _edge_gap(from, r, axis))
			var off := 0.0 if in_line else absf((r.get_center() - from.get_center()).dot(side))
			var score := gap + off * 3.0
			if score < best_score:
				best = i
				best_score = score
		if best >= 0:
			break
	if best < 0 and vertical:
		# Wrap: the entry furthest the other way (the top or bottom row); on a tie, the
		# one nearest the column.
		var furthest := 0.0
		var nearest := INF
		for i in choices:
			var r := _entry_rect(i)
			var back := (from.get_center() - r.get_center()).dot(axis)
			var off := absf((r.get_center() - from.get_center()).dot(side))
			if back <= 0.0:
				continue
			if back > furthest + 4.0 or (back > furthest - 4.0 and off < nearest):
				best = i
				furthest = maxf(furthest, back)
				nearest = off
	if best >= 0:
		_detail_index = best
		_update_detail()


func highlighted_text() -> String:
	return _entries[_detail_index].text if detail else ""


# --- Rendering ------------------------------------------------------------------

func _render() -> void:
	_glow.clear()
	_glow.append_array([_more_above, _more_below])
	_entries.clear()
	_scroll = 0.0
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
		"Map":
			_render_map()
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
	# The portrait in a gilded frame on its team color, cut to the head; without one,
	# the class icon or initial. Then the movement badge.
	var frame := PanelContainer.new()
	frame.position = Vector2(MARGIN, MARGIN)
	_left.add_child(frame)
	var portrait := Panel.new()
	portrait.custom_minimum_size = PORTRAIT
	portrait.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Factions.color_of(unit).darkened(0.3)
	portrait.add_theme_stylebox_override("panel", style)
	frame.add_child(portrait)
	var face := unit.portrait_texture()
	var icon := ClassIcon.for_class(unit.unit_class)
	if face != null:
		for shadow in [true, false]:
			var view := TextureRect.new()
			view.texture = face
			view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			view.stretch_mode = TextureRect.STRETCH_SCALE
			view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			view.size = Vector2(face.get_size()) * PORTRAIT_SCALE
			view.position = -PORTRAIT_CROP * PORTRAIT_SCALE
			if shadow:
				# Black times the portrait's alpha: its silhouette, cast on the background.
				view.name = "PortraitShadow"
				view.self_modulate = PORTRAIT_SHADOW
				view.position += PORTRAIT_SHADOW_OFFSET * PORTRAIT_SCALE
			portrait.add_child(view)
	elif not icon.is_empty():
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
	var name_label := _label(_left, unit.display_name(), Vector2(MARGIN, 322), &"NameLabel")
	name_label.add_theme_font_size_override("font_size", 36)
	name_label.size.x = LEFT_WIDTH
	# Who it is: a curated line, its affiliation's, and a generic's real name.
	if unit.name_blurb() != "":
		_entry(name_label, unit.name_blurb())
	_render_sprite(Vector2(MARGIN + LEFT_WIDTH, 374))
	_entry(_label(_left, unit.unit_class, Vector2(x, 376)), Glossary.unit_class(unit))
	_entry(_label(_left, unit.race, Vector2(x, 408), &"SubLabel"), Glossary.race(unit))
	var level_label := _label(_left, tr("Lv %d") % unit.level, Vector2(x, 456))
	_entry(level_label, Glossary.stat("lv", unit))
	if unit.level >= unit.level_cap():
		_cap_glow(level_label)
	if unit.team == Unit.Team.PLAYER:
		_entry(_label(_left, tr("Exp %d") % unit.exp_points, Vector2(x + 110, 456)), Glossary.stat("exp", unit))
	_meter(Vector2(x, 504), "HP", unit.hp, unit.max_hp, UiTheme.HP_FROM, UiTheme.HP_TO, Glossary.stat("hp", unit),
		unit.is_capped("hp"))
	_meter(Vector2(x, 542), "MP", unit.mp, unit.max_mp, MP_FROM, MP_TO, Glossary.stat("mp", unit),
		unit.is_capped("mp"))
	# What the unit counts as (horse, heavy, beast...): what weapons are effective against,
	# and what it's weak to or resists. Placeholder squares until there are icons.
	var shown := unit.tags.filter(func(t: String) -> bool: return t != "foot")
	if not shown.is_empty():
		_label(_left, tr("Type"), Vector2(x, 586), &"CaptionLabel")
		var tag_x := x + 56
		for tag: String in shown:
			var square := _badge(_left, Vector2(tag_x, 582), 26.0, tr(tag.capitalize()), Unit.MOVE_TYPE_BADGES.get(tag, TAG_COLOR))
			_entry(square, Glossary.tag(tag))
			tag_x += 32.0


## The unit's idle map sprite at 2x, its right edge at `at.x`, centered between the
## class and race rows (from `at.y`); nothing while its class has no sprite.
func _render_sprite(at: Vector2) -> void:
	var sprite_name := MapSprites.sprite_of(unit)
	if sprite_name == "":
		return
	var view := MapSpriteView.new()
	view.sprite = MapSprites.frames(sprite_name, MapSprites.look_for(unit), "idle")
	view.mirrored = MapSprites.mirror(view.sprite, "idle", unit.team)
	view.size = Vector2.ONE * view.sprite.cell * MapSpriteView.SCALE
	view.position = Vector2(at.x - view.size.x, at.y + 16 - view.size.y / 2.0)
	_left.add_child(view)


## A caption, a bar and "cur / max" in a row of the left column; the numbers are the entry.
## `capped` (the max at its cap): the max glows, as a capped stat's value does.
func _meter(pos: Vector2, caption: String, value: int, most: int, from: Color, to: Color, help: String,
		capped := false) -> void:
	_label(_left, tr(caption), pos + Vector2(0, 6), &"CaptionLabel")
	_bar(_left, pos + Vector2(46, 14), 150, float(value) / maxi(most, 1), from, to)
	var numbers := HBoxContainer.new()
	numbers.position = pos + Vector2(196, 0)
	numbers.custom_minimum_size.x = 90
	numbers.alignment = BoxContainer.ALIGNMENT_END
	numbers.add_theme_constant_override("separation", 0)
	_left.add_child(numbers)
	_label(numbers, "%d / " % value, Vector2.ZERO)
	var max_label := _label(numbers, str(most), Vector2.ZERO)
	if capped:
		_cap_glow(max_label)
	_entry(numbers, help)


## Draws `label` in the capped color, pulsing with the capped stats.
func _cap_glow(label: Label) -> void:
	label.add_theme_color_override("font_color", CAPPED)
	_glow.append(label)


## GBA's personal data: each stat's own value in front of a bar as long as its cap,
## what changes it in combat (mount, skills, Inspire, carrying) as +X after the value and
## on the bar (green past the fill, red cut from its end). Beside them, only what applies
## to the unit (see _render_situation). Under them, the equipped weapon and the combat
## numbers.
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
			text += " " + tr("Carrying %s: halved.") % unit.carrying.display_name()
		_entry(value_label, text)
		if change != 0:
			var mod := _label(_page, "%+d" % change, Vector2(98, row_y + 3), &"SubLabel")
			mod.add_theme_color_override("font_color", RAISED if change > 0 else LOWERED)
		var fill := _stat_bar(Vector2(150, row_y + 13), most, own, capped)
		fill.change = float(change) / most
		fill.glow = capped
		if capped:
			_glow.append(value_label)
			_glow.append(fill)
	_render_situation()
	_render_battle_numbers(STAT_ROWS.size() * ROW + 18)


## The second column, beside the stats: only the lines that apply, stacked. MOV (with
## its move type) always; the mount's name while riding; what it carries (a ship: its
## capacity, then a line per seat; a rider or carrier: who, if anyone) or who carries
## it; statuses; who it has a Talk with (in a battle).
func _render_situation() -> void:
	const LINE := 36.0
	var x := COLUMN_2
	var y := 0.0
	# Unable to move (Stationed, Anchored): "--", and no bonus to show.
	var still := Skills.flag(unit, "no_move")
	var mov_bonus := 0 if still else Skills.stat_bonus(unit, "mov")
	_label(_page, tr("MOV"), Vector2(x, y + 7), &"CaptionLabel")
	var mov_help := tr(Glossary.STATS.mov) + " " + (tr(Glossary.MOVE_TYPES[unit.move_type]) if Glossary.MOVE_TYPES.has(unit.move_type) else "")
	if still:
		var why: String = Skills.of(unit).filter(func(s: String) -> bool: return Skills.data_for(unit, s).get("no_move", false))[0]
		mov_help += " " + tr("Can't move: %s.") % why
	_entry(_label(_page, unit.mov_text() if still else str(unit.mov - mov_bonus), Vector2(x + VALUE_X, y)), mov_help)
	if mov_bonus != 0:
		var mod := _label(_page, "%+d" % mov_bonus, Vector2(x + VALUE_X + 30, y + 3), &"SubLabel")
		mod.add_theme_color_override("font_color", RAISED if mov_bonus > 0 else LOWERED)
	var move_name := tr(unit.move_type.capitalize())
	_badge(_page, Vector2(x + VALUE_X + 74, y + 5), 24.0, move_name, Unit.MOVE_TYPE_BADGES.get(unit.move_type, DIM))
	_label(_page, move_name, Vector2(x + VALUE_X + 106, y + 3), &"SubLabel")
	y += LINE

	if not unit.mount.is_empty():
		_label(_page, tr("Mount"), Vector2(x, y + 7), &"CaptionLabel")
		_entry(_label(_page, unit.mount.name, Vector2(x + VALUE_X, y)),
			tr("{mount}, {species}: see the Mount page.").format({"mount": unit.mount.name, "species": tr(unit.mount.species)}))
		y += LINE

	if unit.is_ship():
		var capacity := unit.cargo_space() + unit.passengers.size()
		_label(_page, tr("Capacity"), Vector2(x, y + 7), &"CaptionLabel")
		_entry(_label(_page, "%d/%d" % [unit.passengers.size(), capacity], Vector2(x + VALUE_X, y)),
			tr("Adjacent allies can Board this ship, up to %d at once. It Unloads them onto cells next to it.") % capacity)
		y += LINE
		for seat in capacity:
			var filled := seat < unit.passengers.size()
			_label(_page, "·  " + (unit.passengers[seat].display_name() if filled else "--"), Vector2(x + 16, y),
				&"" if filled else &"SubLabel")
			y += LINE
	elif unit.can_carry():
		_label(_page, tr("Carrying"), Vector2(x, y + 7), &"CaptionLabel")
		_entry(_label(_page, unit.carrying.display_name() if unit.carrying else "--", Vector2(x + VALUE_X, y)),
			tr("Mounted units and carriers can Rescue an ally on foot, and Give or Take one from each other. Carrying halves DEX and AGI. Z shows the carried unit."))
		y += LINE
	elif unit.carried_by:
		_label(_page, tr("Carried by"), Vector2(x, y + 7), &"CaptionLabel")
		_label(_page, unit.carried_by.display_name(), Vector2(x + VALUE_X, y))
		y += LINE

	_render_statuses(Vector2(x, y))
	y += LINE

	if talk_partners.is_valid():
		_label(_page, tr("Talk"), Vector2(x, y + 7), &"CaptionLabel")
		var names: Array[String] = []
		for other: Unit in talk_partners.call(unit):
			names.append(other.display_name())
		var talk := _label(_page, ", ".join(names) if not names.is_empty() else "--", Vector2(x + VALUE_X, y))
		talk.clip_text = true
		talk.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		talk.size.x = PAGE_WIDTH - x - VALUE_X
		if not names.is_empty():
			_entry(talk, tr("Can Talk with: %s.") % ", ".join(names))


## A weapon's Uses column: "--" for a natural weapon, which has none.
func _uses_text(w: Dictionary) -> String:
	if Weapons.is_natural(w):
		return "--"
	return tr("broken") if Weapons.is_broken(w) else "%d/%d" % [w.uses, Weapons.max_uses(w)]


## The equipped weapon (name, type, uses), then its combat numbers (before terrain and
## the weapon triangle) in a row across the page, under a rule at `top`.
func _render_battle_numbers(top: float) -> void:
	var armed := not unit.weapon.is_empty()
	_divider(top - 10)
	if armed:
		var mark := _label(_page, tr("E"), Vector2(0, top + 6), &"CaptionLabel")
		mark.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		_entry(_label(_page, unit.weapon.name, Vector2(30, top)), Glossary.item(unit.weapon))
		_cell(tr(str(unit.weapon.type).capitalize()), 400.0, top, true)
		_cell(_uses_text(unit.weapon), 560.0, top)
	else:
		_label(_page, tr("Unarmed"), Vector2(30, top), &"SubLabel")
	top += 44
	var rng := "--"
	if armed:
		rng = str(unit.min_range) if unit.min_range == unit.max_range else "%d-%d" % [unit.min_range, unit.max_range]
	var numbers := [  # i18n
		["Atk", Combat.base_attack(unit) if armed else "--", "atk"],
		["Hit", Combat.base_hit(unit) if armed else "--", "hit"],
		["Avo", Combat.base_avoid(unit), "avo"],
		["Crit", Combat.base_crit(unit) if armed else "--", "crit"],
		["AS", Combat.attack_speed(unit), "as"],
		["Rng", rng, "rng"],
	]
	for i in numbers.size():
		var pos := Vector2(i * 130.0, top)
		_label(_page, tr(numbers[i][0]), pos + Vector2(0, 7), &"CaptionLabel")
		_entry(_label(_page, str(numbers[i][1]), pos + Vector2(56, 0)), tr(Glossary.COMBAT[numbers[i][2]]))


## One square per status in its map color, with its initial (placeholders for icons);
## highlight one in detail mode for what it does and how long it lasts.
func _render_statuses(pos: Vector2) -> void:
	_label(_page, tr("Status"), pos + Vector2(0, 7), &"CaptionLabel")
	if unit.statuses.is_empty():
		_label(_page, "--", pos + Vector2(VALUE_X, 0))
		return
	var x := pos.x + VALUE_X
	for status: String in unit.statuses:
		var square := _badge(_page, Vector2(x, pos.y + 2), 30.0, status, Statuses.get_data(status).color)
		_entry(square, "%s (%s): %s" % [status, Statuses.duration_text(unit.statuses[status], status).to_lower(),
			Statuses.get_data(status).description])
		x += 38.0


## A placeholder icon until there's art: a square in `color` with a gold border and the
## first letter of `what`, dark or light to stand out from the color.
func _badge(parent: Node, pos: Vector2, side: float, what: String, color: Color) -> Panel:
	var square := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = UiTheme.GOLD
	style.set_border_width_all(1)
	square.add_theme_stylebox_override("panel", style)
	square.position = pos
	square.size = Vector2(side, side)
	parent.add_child(square)
	var initial := _label(square, what.left(1), Vector2.ZERO)
	initial.add_theme_font_override("font", UiTheme.display(700))
	initial.add_theme_font_size_override("font_size", roundi(side * 0.6))
	initial.add_theme_color_override("font_color", Color.BLACK if color.get_luminance() > 0.6 else Color.WHITE)
	initial.size = square.size
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return square


## The weapon types the unit can use, then the inventory as a table (weapon type and
## uses; the help box has the rest), then the spells as a table.
func _render_items() -> void:
	const ROW := 36.0
	const ITEM_COLUMNS := [["Type", 400.0], ["Uses", 560.0]]  # i18n
	_render_weapon_types()
	_headers(ITEM_COLUMNS, 50.0, "Item")
	var top := 84.0
	var rows := unit.item_rows()
	if rows.is_empty():
		_label(_page, tr("No items"), Vector2(30, top), &"SubLabel")
	var equipped := unit.equipped_row()
	for i in rows.size():
		var it := rows[i]
		var y := top + i * ROW
		if i == equipped:
			var mark := _label(_page, tr("E"), Vector2(0, y + 6), &"CaptionLabel")
			mark.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		var item_label := _label(_page, it.name, Vector2(30, y))
		_entry(item_label, Glossary.item(it))
		# An item it drops when defeated (Unit "drops"), as GBA FE's green item.
		if it.get("drops", false):
			item_label.add_theme_color_override("font_color", UiTheme.HP_FROM)
			var tag := _label(_page, tr("Drops"), Vector2(ITEM_COLUMNS[1][1] + 90, y + 6), &"CaptionLabel")
			tag.add_theme_color_override("font_color", UiTheme.HP_FROM)
		if Items.is_weapon(it):
			_cell(tr(str(it.type).capitalize()), ITEM_COLUMNS[0][1], y, true)
			_cell(_uses_text(it), ITEM_COLUMNS[1][1], y)
		elif it.has("uses"):
			_cell(str(it.uses), ITEM_COLUMNS[-1][1], y)

	top += Unit.MAX_ITEMS * ROW + 18

	if not unit.spells.is_empty():
		const SPELL_COLUMNS := [["MP", 400.0], ["Pow", 466.0], ["Hit", 532.0], ["Rng", 656.0]]  # i18n
		var spells_top := top
		_divider(spells_top - 10)
		_headers(SPELL_COLUMNS, spells_top, "Spell")
		for i in unit.spells.size():
			var s: String = unit.spells[i]
			var spell := Spells.get_spell(s)
			var y := spells_top + 34 + i * ROW
			_entry(_label(_page, s, Vector2(30, y)), Glossary.spell(s))
			var far := Spells.max_range(spell, unit)
			var srng := str(spell.min_rng) if spell.min_rng == far else "%d-%d" % [spell.min_rng, far]
			var cells := [str(Spells.cost(unit, s)), str(spell.get("power", "--")), str(spell.get("hit", "--")), srng]
			for c in cells.size():
				_cell(cells[c], SPELL_COLUMNS[c][1], y)


## "Weapons" and each type the unit can equip: its icon (data/icons.cfg, by the type's
## name) and name; the help box gives its place in the weapon triangle.
func _render_weapon_types() -> void:
	_label(_page, tr("Weapons"), Vector2(0, 7), &"CaptionLabel")
	var x := 130.0
	if unit.weapon_types.is_empty():
		_label(_page, tr("None"), Vector2(x, 0), &"SubLabel")
	for type: String in unit.weapon_types:
		var icon := ClassIcon.for_weapon_type(type)
		if not icon.is_empty():
			var view := ClassIcon.new()
			view.pixels = icon
			view.position = Vector2(x, 4)
			view.size = Vector2(21, 21)
			_page.add_child(view)
		var label := _label(_page, tr(type.capitalize()), Vector2(x + 28, 0))
		_entry(label, Glossary.weapon_type(type))
		x += 28 + label.get_combined_minimum_size().x + 28


## Innate skills (race, class, personal, then the mount's), learned ones (with their
## empty slots), temporary ones (this chapter's, when it has any) and what equipment
## grants, two to a row; each with its source (the help box says what it does).
func _render_skills() -> void:
	var innate := []
	var temporary := []
	var equipment := []
	var innate_skills := Skills.innate(unit)
	for pair in Skills.visible_sources(unit):
		match pair[1]:
			"Learned":
				pass
			"Temporary":
				temporary.append([pair[0], ""])
			_:
				(innate if innate_skills.has(pair[0]) else equipment).append(pair)
	var y := _skill_section(tr("Innate"), _by_source(innate), 0.0, tr("None"))
	var learned := []
	for skill: String in unit.learned:
		if not Skills.is_hidden(skill):
			learned.append([skill, ""])
	learned.resize(Skills.LEARNED_CAP)  # the empty slots
	var heading := "%s  %d/%d" % [tr("Learned"), unit.learned.size(), Skills.LEARNED_CAP]
	y = _skill_section(heading, learned, y + 14, "")
	if not temporary.is_empty():
		y = _skill_section(tr("Temporary"), temporary, y + 14, "")
	if not equipment.is_empty():
		_skill_section(tr("Equipment"), equipment, y + 14, "")


## A caption (ruled off, unless it's the page's first) over its [skill, source] rows,
## two to a row (null: an empty slot); the y under it.
func _skill_section(caption: String, rows: Array, y: float, empty: String) -> float:
	const ROW := 36.0
	if y > 0:
		_divider(y - 8)
	_label(_page, caption, Vector2(0, y + 7), &"CaptionLabel")
	y += 34
	if rows.is_empty():
		_label(_page, empty, Vector2(16, y), &"SubLabel")
		return y + ROW
	for i in rows.size():
		var at := Vector2((i % 2) * SKILL_COLUMN, y + floori(i / 2.0) * ROW)
		if rows[i] == null:
			_label(_page, "--", at + Vector2(16 + SKILL_INDENT, 0), &"SubLabel")
		else:
			_skill_row(rows[i][0], tr(rows[i][1]), at)
	return y + ceili(rows.size() / 2.0) * ROW


## [skill, source] pairs sorted Race, Class, Personal, then the rest (the mount's, under
## its name or species), each group keeping its own order.
static func _by_source(pairs: Array) -> Array:
	const ORDER := ["Race", "Class", "Personal"]
	var rank := func(source: String) -> int:
		var at := ORDER.find(source)
		return at if at >= 0 else ORDER.size()
	var sorted := []
	for r in ORDER.size() + 1:
		for pair in pairs:
			if rank.call(pair[1]) == r:
				sorted.append(pair)
	return sorted


## Skill name after a small gold diamond, and its source at the grid cell's right end
## (the name cut short if it would run into it); the help box says what it does.
func _skill_row(skill: String, source: String, at: Vector2) -> void:
	const PAD := 16.0
	var diamond := Polygon2D.new()
	diamond.polygon = PackedVector2Array([Vector2(0, -4), Vector2(4, 0), Vector2(0, 4), Vector2(-4, 0)])
	diamond.color = UiTheme.GOLD
	diamond.position = at + Vector2(PAD + 5, 18)
	_page.add_child(diamond)
	var name_label := _label(_page, skill, at + Vector2(PAD + SKILL_INDENT, 0))
	_entry(name_label, "%s: %s" % [skill, Skills.get_data(skill).description])
	if source == "":
		return
	var from := _label(_page, source, at + Vector2(0, 3), &"SubLabel")
	from.position.x = at.x + SKILL_COLUMN - PAD * 2 - from.get_combined_minimum_size().x
	var room := from.position.x - 12 - name_label.position.x
	if name_label.get_combined_minimum_size().x > room:
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.size.x = room


## The mount's record: name, species and level beside a framed space for its picture;
## under them, its stats (bars as long as the species' caps) and MOV on the left, its
## skills (its own and its species') on the right.
func _render_mount() -> void:
	const ROW := 36.0
	var m := unit.mount
	var data := Mounts.species_data(m.species)
	var name_label := _label(_page, m.name, Vector2(0, -6), &"NameLabel")
	name_label.add_theme_font_size_override("font_size", 28)
	_entry(_label(_page, "%s, %s" % [tr(m.species), tr(m.gender.capitalize())], Vector2(0, 36), &"SubLabel"),
		"%s: %s" % [m.species, tr(data.description)])
	_entry(_label(_page, tr("Lv %d") % m.level, Vector2(0, 76)),
		tr("Mount level (cap %d). Mounts level up on their own from their rider's fights.") % Mounts.level_cap())
	var exp_text := "--" if m.level >= Mounts.level_cap() else str(m.exp)
	_entry(_label(_page, tr("Exp %s") % exp_text, Vector2(90, 76)),
		tr("%d EXP per level; this species earns x%s.") % [Mounts.EXP_PER_LEVEL, str(data.exp_rate)])
	var picture := _render_mount_picture()
	var top := maxf(112.0, picture.position.y + picture.size.y) + 24
	_divider(top - 12)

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
		var fill := _stat_bar(Vector2(110, row_y + 13), most, value, capped)
		fill.glow = capped
		if capped:
			_glow.append(value_label)
			_glow.append(fill)
	var mov_y := top + STAT_ROWS.size() * ROW + 8
	_label(_page, tr("MOV"), Vector2(0, mov_y + 7), &"CaptionLabel")
	_entry(_label(_page, "%d  %s" % [data.mov, str(data.move).capitalize()], Vector2(76, mov_y)),
		tr(Glossary.STATS.mov) + " " + (tr(Glossary.MOVE_TYPES[data.move]) if Glossary.MOVE_TYPES.has(data.move) else ""))

	# The skills column, ruled off from the stats.
	var rule := ColorRect.new()
	rule.color = Color(UiTheme.GOLD, 0.3)
	rule.position = Vector2(COLUMN_2 - 24, top - 4)
	rule.size = Vector2(1, mov_y + 40 - top)
	_page.add_child(rule)
	var skills: Array = m.get("skills", []).duplicate()
	for skill: String in data.get("skills", []):
		if not skills.has(skill):
			skills.append(skill)
	_label(_page, tr("Skills"), Vector2(COLUMN_2, top + 7), &"CaptionLabel")
	var y := top + ROW
	if skills.is_empty():
		_label(_page, tr("None"), Vector2(COLUMN_2 + 16, y), &"SubLabel")
	for skill: String in skills:
		_entry(_label(_page, skill, Vector2(COLUMN_2 + 16, y)), "%s: %s" % [skill, Skills.get_data(skill).description])
		y += ROW


## The space for the mount's picture (its battle sprite, once mounts have one), in the
## page's top right corner: a gilded frame around the species' initial for now, like the
## portrait placeholder. Returns the frame, placed by its full size (border included) so
## it stays inside the page.
func _render_mount_picture() -> Control:
	var frame := PanelContainer.new()
	_page.add_child(frame)
	var picture := Panel.new()
	picture.custom_minimum_size = MOUNT_PICTURE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiTheme.NAVY_BOTTOM, 1.0).lightened(0.06)
	picture.add_theme_stylebox_override("panel", style)
	frame.add_child(picture)
	var initial := _label(picture, tr(unit.mount.species).left(1), Vector2.ZERO)
	initial.add_theme_font_override("font", UiTheme.display(700))
	initial.add_theme_font_size_override("font_size", 72)
	initial.add_theme_color_override("font_color", DIM)
	initial.size = MOUNT_PICTURE
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.size = frame.get_combined_minimum_size()
	frame.position = Vector2(PAGE_WIDTH - frame.size.x, 0)
	return frame


## The whole map as it stands (Minimap), the unit ringed, with its legend.
func _render_map() -> void:
	var preview := Minimap.new()
	preview.size = Vector2(PAGE_WIDTH - 200, PANEL_RECT.size.y - PAGE_ORIGIN.y - 40)
	preview.level = Levels.get_level(Levels.selected)
	preview.board = map_board.call(unit)
	_page.add_child(preview)
	preview.add_legend(_page, Vector2(PAGE_WIDTH - 170, 8), 18, 32.0)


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
	rule.size = Vector2(1, PAGE_HEIGHT)
	_page.add_child(rule)
	var x := PERSONAL_WIDTH + 48
	_label(_page, tr("Biography"), Vector2(x, 7), &"CaptionLabel")
	y = 36.0
	if events.is_empty():
		_label(_page, tr("No notable events yet."), Vector2(x, y), &"SubLabel")
	# All of them while they fit; past that, the least notable are left out (then the
	# oldest), for a line saying how many.
	var lines: Array[Label] = []
	for entry in events:
		lines.append(_wrapped("– " + Text.render(entry), Vector2(x, y), PAGE_WIDTH - x, true))
	var room := PAGE_HEIGHT - y
	var height := func(line: Label) -> float: return line.get_combined_minimum_size().y + 8
	var total: float = lines.reduce(func(sum, line): return sum + height.call(line), 0.0)
	var kept := range(lines.size())
	if total > room:
		room -= 36  # the "left out" line
		var by_note := range(lines.size())
		by_note.sort_custom(func(i, j):
			var a := Unit.biography_priority(events[i])
			var b := Unit.biography_priority(events[j])
			return a > b or (a == b and i > j))
		kept = []
		var used := 0.0
		for i in by_note:
			if used + height.call(lines[i]) > room:
				break
			used += height.call(lines[i])
			kept.append(i)
		kept.sort()
	for i in lines.size():
		if not kept.has(i):
			lines[i].queue_free()
			continue
		lines[i].position.y = y
		_entry(lines[i], Text.render(events[i]))
		y += height.call(lines[i])
	if kept.size() < lines.size():
		var more := _label(_page, tr("+%d less notable moments") % (lines.size() - kept.size()), Vector2(x, y), &"SubLabel")
		_entry(more, tr("The page is full, so the least notable moments are left out."))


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
	if not detail and linked_unit():
		_hint.text += "  " + tr("Z: %s") % linked_unit().display_name()
	var active := detail and not _entries.is_empty()
	_highlight.visible = active
	_desc_panel.visible = active
	if active:
		_detail_index = clampi(_detail_index, 0, _entries.size() - 1)
		_follow(_detail_index)
	_page.position.y = VIEW_MARGIN - _scroll
	_more_above.visible = _scroll > 0.0
	_more_below.visible = _scroll < _scroll_limit()
	if not active:
		return
	var rect := _entry_rect(_detail_index)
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


## Scrolls the page so entry `i` (if it's on the page) is in view, with SCROLL_CONTEXT
## above and below it, as far as the page goes.
func _follow(i: int) -> void:
	if i < _left_count:
		return
	var node: Control = _entries[i].node
	var top := (node.global_position - _page.global_position).y
	var bottom := top + _entry_rect(i).size.y
	_scroll = clampf(_scroll, bottom + SCROLL_CONTEXT - PAGE_HEIGHT, top - SCROLL_CONTEXT)
	_scroll = clampf(_scroll, 0.0, _scroll_limit())


## How far the page can scroll: how much further than PAGE_HEIGHT it runs.
func _scroll_limit() -> float:
	var bottom := 0.0
	for child in _page.get_children():
		# Not what's on its way out (the Bio page's left-out moments).
		if child is Control and not child.is_queued_for_deletion():
			bottom = maxf(bottom, child.position.y + maxf(child.size.y, child.get_combined_minimum_size().y))
	return maxf(0.0, bottom - PAGE_HEIGHT)


# --- Helpers ----------------------------------------------------------------------

## A small gold triangle on the panel, its tip at `tip`, pointing up (-1) or down (1):
## more of the page that way.
func _scroll_arrow(tip: Vector2, dir: int) -> Polygon2D:
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2.ZERO, Vector2(-7, -dir * 9), Vector2(7, -dir * 9)])
	arrow.color = UiTheme.GOLD_BRIGHT
	arrow.position = tip
	arrow.visible = false
	_panel.add_child(arrow)
	return arrow


## Entry `i`'s box on the screen (in this control's coordinates).
func _entry_rect(i: int) -> Rect2:
	var node: Control = _entries[i].node
	return Rect2(node.global_position - global_position, node.get_combined_minimum_size().max(node.size))


## Distance from `from`'s edge facing `axis` to `to`'s edge facing back (negative when they overlap).
static func _edge_gap(from: Rect2, to: Rect2, axis: Vector2) -> float:
	if axis.x > 0:
		return to.position.x - from.end.x
	if axis.x < 0:
		return from.position.x - to.end.x
	if axis.y > 0:
		return to.position.y - from.end.y
	return from.position.y - to.end.y


## Whether two boxes overlap along `side`: in x for a horizontal `side` (they share a
## column), in y for a vertical one (they share a row).
static func _overlaps(a: Rect2, b: Rect2, side: Vector2) -> bool:
	if side.x != 0:
		return a.position.x < b.end.x and b.position.x < a.end.x
	return a.position.y < b.end.y and b.position.y < a.end.y


func _label(parent: Node, text: String, pos: Vector2, variation := &"") -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.theme_type_variation = variation
	parent.add_child(label)
	return label


## A stat's bar: an outline as long as `cap`, filled to `value`, which may run past it.
func _stat_bar(pos: Vector2, cap: int, value: int, capped: bool) -> GildedBar:
	var width := minf(cap * BAR_PER_POINT, BAR_MAX)
	var fill := _bar(_page, pos, width, 0.0, CAPPED if capped else BAR_FROM, CAPPED_TO if capped else BAR_TO)
	fill.max_ratio = BAR_ROOM / width
	fill.ratio = float(value) / cap
	return fill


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


## A map sprite's animation drawn at SCALE, pixel-sharp, mirrored when its side faces right;
## `spent` draws it greyed, as the map does once a unit has acted (Unit.looks_spent()).
class MapSpriteView extends Control:
	const SCALE := 2.0
	var sprite: Dictionary
	var mirrored := false
	var spent := false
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
		draw_texture_rect_region(sprite.acted if spent else sprite.body, Rect2(Vector2.ZERO, size), src)
