class_name PrepUi
extends RefCounted
## Building blocks for the prep screen's Gilded Night layouts (docs/ui_theme.md): panels,
## labels, the selected-row band, item rows with icons, unit tokens and portrait
## placeholders. Everything is built as child Controls of `parent`, in its units.

## Text for empty item slots and items a unit can't use.
const FADED := Color(UiTheme.DIM, 0.5)
## Warnings ("can't use swords") and good news ("deploying").
const WARN := Color8(240, 170, 130)
const GOOD := Color8(159, 211, 138)
const ROW_H := 46.0
## Item icons are 7x7 pixels at 3x.
const ICON := 21.0


static func panel(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


static func label(parent: Control, text: String, pos: Vector2, variation := &"", font_size := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.theme_type_variation = variation
	if font_size > 0:
		l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A label right-aligned so it ends at `right_x`.
static func label_right(parent: Control, text: String, right_x: float, y: float, variation := &"", font_size := 0) -> Label:
	var l := label(parent, text, Vector2(right_x - 400, y), variation, font_size)
	l.size.x = 400
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


## A label that wraps within `width`.
static func wrapped(parent: Control, text: String, pos: Vector2, width: float, variation := &"", font_size := 0) -> Label:
	var l := label(parent, text, pos, variation, font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.size.x = width
	return l


## How tall a label's text is, wrapped lines included (it must be in the tree).
static func text_height(l: Label) -> float:
	return l.get_line_count() * l.get_line_height() + maxi(0, l.get_line_count() - 1) * l.get_theme_constant("line_spacing")


## The highlighted row's gold band, with the diamond at its left.
static func band(parent: Control, rect: Rect2) -> Panel:
	var b := Panel.new()
	b.theme_type_variation = &"SelectedRow"
	b.position = rect.position
	b.size = rect.size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	var d := DiamondCursor.new()
	d.position = Vector2(14, rect.size.y / 2.0)
	b.add_child(d)
	return b


## A thin gold rule across `width`.
static func rule(parent: Control, pos: Vector2, width: float, alpha := 0.3) -> void:
	var r := ColorRect.new()
	r.color = Color(UiTheme.GOLD, alpha)
	r.position = pos
	r.size = Vector2(width, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)


## A flat box (a well behind an icon, a stat cell): fill and optional outline.
static func box(parent: Control, rect: Rect2, fill: Color, edge := Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	if edge.a > 0.0:
		sb.border_color = edge
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


## Pixel icon rows (ClassIcon) at `pos`, `side` units square.
static func icon(parent: Control, pixels: Array, pos: Vector2, side := ICON, tint := UiTheme.GOLD_BRIGHT) -> void:
	if pixels.is_empty():
		return
	var view := ClassIcon.new()
	view.pixels = pixels
	view.color = tint
	view.position = pos
	view.size = Vector2(side, side)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)


## "uses/max" for a weapon ("broken" when broken), "uses" for a consumable, "" for
## items that never run out.
static func uses_text(item: Dictionary) -> String:
	if Items.is_weapon(item):
		return TranslationServer.translate("broken") if Weapons.is_broken(item) else "%d/%d" % [item.uses, Weapons.max_uses(item)]
	if item.has("uses"):
		var most: int = Items.CONSUMABLES.get(item.name, {}).get("uses", item.uses)
		return "%d/%d" % [item.uses, most]
	return ""


## A short note for an item in a list: worn or broken weapons.
static func wear_note(item: Dictionary) -> String:
	if not Items.is_weapon(item):
		return ""
	if Weapons.is_broken(item):
		return ""
	return TranslationServer.translate("Worn") if item.uses * 4 <= Weapons.max_uses(item) else ""


## An inventory row in `rect`: icon in a well, name, a note and uses. `item` {} is an
## empty slot. `faded` greys it out (an item the unit can't use, or a held one).
static func item_row(parent: Control, item: Dictionary, rect: Rect2, note := "", faded := false) -> void:
	var y := rect.position.y + (rect.size.y - 30) / 2.0
	var x := rect.position.x
	# Only an empty slot is fully faded. A faded item (unusable, unaffordable...) keeps
	# its icon and gets lighter text, so it never passes for an empty slot.
	var color := FADED if item.is_empty() else UiTheme.DIM if faded else UiTheme.TEXT
	if not item.is_empty():
		box(parent, Rect2(x, y, 30, 30), Color(UiTheme.GOLD, 0.12))
		icon(parent, ClassIcon.for_item(item), Vector2(x + 4.5, y + 4.5), ICON, UiTheme.GOLD_BRIGHT)
	var name_label := label(parent, item.get("name", TranslationServer.translate("Empty")), Vector2(x + 44, y - 2))
	name_label.add_theme_color_override("font_color", color)
	var right := rect.end.x
	var uses := label_right(parent, uses_text(item), right, y - 2)
	uses.add_theme_color_override("font_color", color)
	if note != "":
		var n := label_right(parent, note, right - 90, y + 2, &"SubLabel", 17)
		if note == TranslationServer.translate("Worn") or Items.is_weapon(item) and Weapons.is_broken(item):
			n.add_theme_color_override("font_color", WARN)


## A steed's full record in `rect` (the Stable, and the preview at a Ranch): name, species,
## gender and level, its `price` (with `gold` to pay it; -1: not for sale), its stats with
## MOV, its skills and its picture, and a `note` under that (why it can't be had).
static func mount_card(parent: Control, m: Dictionary, rect: Rect2, price := -1, gold := 0, note := "") -> void:
	var say := TranslationServer.translate
	var x := rect.position.x + 26
	var width := rect.size.x - 52
	var y := rect.position.y + 20
	label(parent, m.name, Vector2(x, y), &"NameLabel", 28)
	label(parent, "%s, %s · %s" % [say.call(m.species), say.call(m.gender), say.call("Lv %d") % m.level],
		Vector2(x, y + 40), &"SubLabel", 18)
	if price >= 0:
		var cost := label_right(parent, "%sG" % thousands(price), x + width, y + 6, &"NameLabel", 22)
		if price > gold:
			cost.add_theme_color_override("font_color", WARN)
	y += 76
	# Two columns of stats: MOV (the species') closes the second.
	var rows: Array = Mounts.STATS.map(func(s: String) -> Array:
		return [Experience.STAT_LABELS.get(s, s.capitalize()), int(m.stats[s])])
	rows.append(["MOV", int(Mounts.species_data(m.species).get("mov", 0))])
	var col := (width - 24) / 2.0
	for i in rows.size():
		var cx := x + (i % 2) * (col + 24)
		var cy := y + (i / 2) * 32
		label(parent, say.call(rows[i][0]), Vector2(cx, cy + 6), &"CaptionLabel", 14)
		label_right(parent, str(rows[i][1]), cx + col, cy, &"", 20)
		rule(parent, Vector2(cx, cy + 28), col, 0.15)
	y += 32 * ceili(rows.size() / 2.0) + 8
	label(parent, say.call("Skills"), Vector2(x, y), &"CaptionLabel")
	y += 22
	var skills := Mounts.skills_of(m)
	if skills.is_empty():
		label(parent, say.call("None"), Vector2(x, y), &"SubLabel", 17)
	# In a column, which knows how tall each wrapped description came out; the
	# picture beside it.
	var column := VBoxContainer.new()
	column.position = Vector2(x, y)
	column.custom_minimum_size.x = width - 136
	column.add_theme_constant_override("separation", 4)
	parent.add_child(column)
	for skill: String in skills:
		var line := Label.new()
		line.theme_type_variation = &"SubLabel"
		line.add_theme_font_size_override("font_size", 16)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# A command's description already opens with its name ("Steal: take an item...").
		var about: String = say.call(Skills.get_data(skill).get("description", ""))
		line.text = about if about.begins_with(say.call(skill) + ":") else "%s: %s" % [say.call(skill), about]
		column.add_child(line)
	var steed := MapSprites.steed_name(m.species)
	if steed != "":
		sprite(parent, MapSprites.frames(steed, MapSprites.steed_look(m, Unit.Team.PLAYER), "idle"),
			Unit.Team.PLAYER, Rect2(x + width - 124, y - 22, 124, 124), 1.5)
	if note != "":
		label(parent, note, Vector2(x, rect.end.y - 34), &"", 17).add_theme_color_override("font_color", WARN)


## A unit's map token: its idle map sprite, or its class icon (or initial) on its team
## color when its class has no sprite. `dim` greys it (benched, can't).
static func token(parent: Control, u: Unit, rect: Rect2, dim := false) -> void:
	var back := box(parent, rect, Factions.color_of(u).darkened(0.45 if not dim else 0.7), Color(1, 1, 1, 0.15))
	back.clip_contents = true
	var sprite_name := MapSprites.sprite_of(u)
	if sprite_name != "":
		var view := sprite(back, MapSprites.frames(sprite_name, MapSprites.look_for(u), "idle"), u.team, Rect2(Vector2.ZERO, rect.size))
		if dim:
			view.modulate = Color(0.6, 0.6, 0.7)
		return
	var pixels := ClassIcon.for_class(u.unit_class)
	if not pixels.is_empty():
		icon(back, pixels, rect.size * 0.2, minf(rect.size.x, rect.size.y) * 0.6, Color.WHITE if not dim else UiTheme.DIM)
	else:
		var l := label(back, u.token_letter(), Vector2.ZERO, &"NameLabel")
		l.size = rect.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## An idle map sprite (a frames() result) of `team`, what's drawn of it centered in
## `rect` (frames leave room above the figure), `zoom` times the usual size.
static func sprite(parent: Control, frames: Dictionary, team: Unit.Team, rect: Rect2, zoom := 1.0) -> StatusScreen.MapSpriteView:
	var view := StatusScreen.MapSpriteView.new()
	view.sprite = frames
	view.mirrored = MapSprites.mirror(frames, "idle", team)
	view.size = Vector2.ONE * frames.cell * StatusScreen.MapSpriteView.SCALE
	view.scale = Vector2.ONE * zoom
	var cell: int = frames.cell
	var drawn := Rect2(frames.body.get_image().get_region(Rect2i(0, 0, cell, cell)).get_used_rect())
	var center := drawn.get_center()
	if view.mirrored:
		center.x = cell - center.x
	view.position = (rect.get_center() - center * StatusScreen.MapSpriteView.SCALE * zoom).floor()
	parent.add_child(view)
	return view


## A unit's portrait in a gilded frame on its team color, as large as fits; without
## one, the class icon (or initial), as on the status screen.
static func portrait(parent: Control, u: Unit, rect: Rect2) -> void:
	var frame := box(parent, rect, Factions.color_of(u).darkened(0.3), Color(UiTheme.GOLD, 0.6))
	var face := u.portrait_texture()
	var pixels := ClassIcon.for_class(u.unit_class)
	if face != null:
		var view := TextureRect.new()
		view.texture = face
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view.size = rect.size
		frame.clip_contents = true
		frame.add_child(view)
	elif not pixels.is_empty():
		var side := minf(rect.size.x, rect.size.y) * 0.55
		icon(frame, pixels, (rect.size - Vector2(side, side)) / 2.0, side, Color.WHITE)
	else:
		var l := label(frame, u.token_letter(), Vector2.ZERO, &"NameLabel", int(rect.size.y * 0.6))
		l.size = rect.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## An HP bar with "hp / max" after it, `width` wide in all.
static func hp_bar(parent: Control, u: Unit, pos: Vector2, width: float) -> void:
	label(parent, "HP", pos + Vector2(0, 2), &"CaptionLabel")
	var bar := GildedBar.new()
	bar.position = pos + Vector2(44, 10)
	bar.size = Vector2(width - 44 - 96, 8)
	bar.ratio = float(u.hp) / maxf(1.0, u.max_hp)
	parent.add_child(bar)
	label_right(parent, "%d / %d" % [u.hp, u.max_hp], pos.x + width, pos.y - 2)


## A weapon's numbers as a row of small cells (Mt Hit Crit Wt Rng), `width` wide.
static func weapon_cells(parent: Control, w: Dictionary, pos: Vector2, width: float) -> void:
	var rng := str(w.min_rng) if w.min_rng == w.max_rng else "%d-%d" % [w.min_rng, w.max_rng]
	var cells := [["Mt", str(w.mt)], ["Hit", str(w.hit)], ["Crit", str(w.crit)], ["Wt", str(w.wt)], ["Rng", rng]]  # i18n
	var gap := 8.0
	var cell_w := (width - gap * (cells.size() - 1)) / cells.size()
	for i in cells.size():
		var x := pos.x + i * (cell_w + gap)
		box(parent, Rect2(x, pos.y, cell_w, 58), Color(0, 0, 0, 0.25), Color(UiTheme.GOLD, 0.2))
		var cap := label(parent, TranslationServer.translate(cells[i][0]), Vector2(x, pos.y + 4), &"CaptionLabel", 13)
		cap.size.x = cell_w
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var v := label(parent, cells[i][1], Vector2(x, pos.y + 22), &"", 22)
		v.size.x = cell_w
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## A tag on a unit card ("Leader", "Recovering"): small capitals in an outlined box,
## its right edge at `right`.
## (Text is measured once it's in the tree, where the theme's fonts apply.)
static func tag(parent: Control, text: String, right: float, center_y: float, color: Color) -> void:
	var b := box(parent, Rect2(right, center_y - 12, 0, 24), Color.TRANSPARENT, color)
	var l := label(b, text, Vector2(8, 3), &"CaptionLabel", 12)
	l.add_theme_color_override("font_color", color)
	var w := l.get_combined_minimum_size().x + 16
	b.position.x = right - w
	b.size.x = w


## A key hint: the key in an outlined box, then what it does. Returns its width.
static func key_hint(parent: Control, key: String, text: String, pos: Vector2) -> float:
	var b := box(parent, Rect2(pos.x, pos.y + 4, 24, 24), Color.TRANSPARENT, Color(UiTheme.GOLD, 0.6))
	var k := label(b, key, Vector2.ZERO, &"CaptionLabel", 13)
	k.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	var kw := maxf(24.0, k.get_combined_minimum_size().x + 12)
	b.size.x = kw
	k.position = Vector2((kw - k.get_combined_minimum_size().x) / 2.0, 3)
	var t := label(parent, text, Vector2(pos.x + kw + 8, pos.y), &"SubLabel", 18)
	return kw + 8 + t.get_combined_minimum_size().x + 24


## An item's details in `rect` of `parent`: its icon, name and kind (with `where` it
## is, if given), a weapon's numbers, uses, what it does, and whether `u` can use it.
## Returns where the details end.
static func item_detail(parent: Control, it: Dictionary, rect: Rect2, where := "", u: Unit = null) -> float:
	var x := rect.position.x + 26
	var w := rect.size.x - 52
	var y := item_head(parent, it, Vector2(x, rect.position.y + 24), where)
	if Items.is_weapon(it):
		weapon_cells(parent, it, Vector2(x, y), w)
		y += 70
	var uses := uses_text(it)
	if uses != "":
		label(parent, TranslationServer.translate("Uses"), Vector2(x, y + 4), &"CaptionLabel", 14)
		label_right(parent, uses, x + w, y, &"", 20)
		y += 34
	# What it does (a weapon's numbers are in the cells above).
	var body: String = Glossary.weapon_notes(it) if Items.is_weapon(it) else Glossary.item(it)
	if body != "":
		var desc := wrapped(parent, body, Vector2(x, y), w, &"", 18)
		y += text_height(desc) + 16
	if u and Items.is_weapon(it):
		var can := u.can_wield(it)
		var note := TranslationServer.translate("{unit} can use it.") if can else TranslationServer.translate("{unit} can't use {type}s.")
		var n := wrapped(parent, note.format({"unit": u.display_name(), "type": TranslationServer.translate(str(it.type))}), Vector2(x, y), w, &"", 18)
		n.add_theme_color_override("font_color", GOOD if can else WARN)
		y += text_height(n)
	return y


## An item's icon, name and kind (with `where` it is, if given) at `pos`. Returns where
## it ends.
static func item_head(parent: Control, it: Dictionary, pos: Vector2, where := "") -> float:
	box(parent, Rect2(pos.x, pos.y, 52, 52), Color(UiTheme.GOLD, 0.12), Color(UiTheme.GOLD, 0.4))
	icon(parent, ClassIcon.for_item(it), Vector2(pos.x + 8.5, pos.y + 8.5), 35)
	label(parent, it.name, Vector2(pos.x + 66, pos.y), &"TitleLabel", 24)
	var kind := TranslationServer.translate(str(it.type).capitalize()) if Items.is_weapon(it) else TranslationServer.translate("Item")
	label(parent, kind + (" · " + where if where != "" else ""), Vector2(pos.x + 66, pos.y + 30), &"SubLabel", 17)
	return pos.y + 72


## The name strip at the top of a unit's inventory window: map token, name, class and
## how full the bag is, over a rule at `rect`'s y + `height`.
static func unit_head(parent: Control, u: Unit, rect: Rect2, height := 76.0) -> void:
	token(parent, u, Rect2(rect.position.x + 22, rect.position.y + 16, 48, 48))
	label(parent, u.display_name(), rect.position + Vector2(84, 12), &"NameLabel", 24)
	label(parent, TranslationServer.translate(u.unit_class), rect.position + Vector2(84, 44), &"SubLabel", 16)
	label_right(parent, "%d / %d" % [u.items.size(), Unit.MAX_ITEMS], rect.end.x - 24, rect.position.y + 24,
		&"SubLabel", 18)
	rule(parent, Vector2(rect.position.x + 20, rect.position.y + height), rect.size.x - 40, 0.25)


## `u`'s item slots from `pos`, `width` wide and `slot` tall each (E on the equipped
## weapon); `incoming`, an item about to be added ({}: none), outlined in the first empty
## slot. Returns where they end.
static func inventory(parent: Control, u: Unit, pos: Vector2, width: float, slot := 40.0, incoming := {}) -> float:
	var equipped := u.equipped_index()
	for i in Unit.MAX_ITEMS:
		var r := Rect2(pos.x + 30, pos.y + i * slot, width - 30, slot)
		if i < u.items.size():
			var it: Dictionary = u.items[i]
			var note: String = TranslationServer.translate("E") if i == equipped else wear_note(it)
			item_row(parent, it, r, note, Items.is_weapon(it) and not u.can_wield(it))
		elif i == u.items.size() and not incoming.is_empty():
			box(parent, Rect2(r.position.x - 8, r.position.y + 2, r.size.x + 8, r.size.y - 4), Color(UiTheme.GOLD, 0.1),
				Color(UiTheme.GOLD_PALE, 0.6))
			item_row(parent, incoming, r, TranslationServer.translate("new"))
		else:
			item_row(parent, {}, r)
	return pos.y + Unit.MAX_ITEMS * slot


## A shop's strip in `rect`: its keeper's portrait (standing up out of the strip) and
## name, and `text` (what it says, or `news` of what just happened, in gold). A shop
## with no keeper ({}) has just the text.
static func shop_strip(parent: Control, rect: Rect2, keeper: Dictionary, text: String, news := false) -> void:
	panel(parent, rect)
	var x := rect.position.x + 28
	var y := rect.position.y + 22
	if keeper.has("name"):
		var face := Rect2(rect.position.x + 16, rect.position.y - 32, 100, rect.size.y + 26)
		var frame := box(parent, face, Factions.COLORS[Factions.NEUTRAL].darkened(0.45), Color(UiTheme.GOLD, 0.6))
		var letter := label(frame, keeper.name.left(1), Vector2.ZERO, &"NameLabel", 48)
		letter.size = face.size
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		x = face.end.x + 22
		label(parent, TranslationServer.translate(keeper.name), Vector2(x, rect.position.y + 10), &"CaptionLabel")
		y = rect.position.y + 32
	var said := wrapped(parent, text, Vector2(x, y), rect.end.x - 28 - x, &"", 22)
	if news:
		said.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)


## The funds in `rect`, and what they'd be after `change` (0: no line), in WARN when
## they'd go below 0.
static func gold_box(parent: Control, rect: Rect2, gold: int, change := 0) -> void:
	panel(parent, rect)
	label(parent, TranslationServer.translate("Gold"), rect.position + Vector2(24, 18), &"CaptionLabel")
	label_right(parent, thousands(gold), rect.end.x - 24, rect.position.y + 10, &"NameLabel", 30)
	if change != 0:
		var after := label_right(parent, TranslationServer.translate("after: %s") % thousands(gold + change), rect.end.x - 24,
			rect.position.y + 46, &"SubLabel", 17)
		after.add_theme_color_override("font_color", WARN if gold + change < 0 else GOOD if change > 0 else UiTheme.DIM)


## 12,345.
static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Weapon `w`'s numbers beside `held`'s (the one a unit would set it next to), from
## `pos`, `width` wide: lighter is better for Weight, more reach for Range. Returns
## where it ends.
static func compare(parent: Control, w: Dictionary, held: Dictionary, pos: Vector2, width: float) -> float:
	var reach := func(x: Dictionary) -> String:
		return str(x.min_rng) if x.min_rng == x.max_rng else "%d-%d" % [x.min_rng, x.max_rng]
	var rows := [  # i18n
		["Might", str(w.mt), str(held.mt), w.mt - held.mt],
		["Hit", str(w.hit), str(held.hit), w.hit - held.hit],
		["Crit", str(w.crit), str(held.crit), w.crit - held.crit],
		["Weight", str(w.wt), str(held.wt), held.wt - w.wt],
		["Range", reach.call(w), reach.call(held), signi(w.max_rng - held.max_rng) if w.max_rng != held.max_rng
			else signi(held.min_rng - w.min_rng), false],
	]
	return compare_rows(parent, rows, held.name, "Holds", pos, width)


## Steed `m`'s stats and MOV beside `rides`' (the mount a unit rides now), from `pos`,
## `width` wide. Returns where it ends.
static func mount_compare(parent: Control, m: Dictionary, rides: Dictionary, pos: Vector2, width: float) -> float:
	var rows := []
	for s: String in Mounts.STATS:
		rows.append([Experience.STAT_LABELS.get(s, s.capitalize()), str(int(m.stats[s])), str(int(rides.stats[s])),
			int(m.stats[s]) - int(rides.stats[s])])
	var mov := func(x: Dictionary) -> int: return int(Mounts.species_data(x.species).get("mov", 0))
	rows.append(["MOV", str(mov.call(m)), str(mov.call(rides)), mov.call(m) - mov.call(rides)])
	return compare_rows(parent, rows, rides.name, "Rides", pos, width)


## A comparison table from `pos`, `width` wide, headed "vs `other`": a row per
## [label, this, other's, how much better this is (+) or worse (-), and optionally false
## to show only ▲/▼ without the amount], `caption` over the other's column.
static func compare_rows(parent: Control, rows: Array, other: String, caption: String, pos: Vector2, width: float) -> float:
	var say := TranslationServer.translate
	var col_new := pos.x + width - 190
	var col_other := pos.x + width - 96
	label(parent, say.call("vs %s") % other, pos, &"CaptionLabel", 12)
	label_right(parent, say.call("This"), col_new, pos.y, &"CaptionLabel", 12)
	label_right(parent, say.call(caption), col_other, pos.y, &"CaptionLabel", 12)
	var y := pos.y + 22
	for r: Array in rows:
		label(parent, say.call(r[0]), Vector2(pos.x, y + 3), &"CaptionLabel", 14)
		label_right(parent, r[1], col_new, y, &"", 20)
		label_right(parent, r[2], col_other, y, &"SubLabel", 20)
		var change: int = r[3]
		var amount: bool = r[4] if r.size() > 4 else true
		var text := "–" if change == 0 else ("▲" if change > 0 else "▼") + (" %d" % absi(change) if amount else "")
		var c := label_right(parent, text, pos.x + width, y + 1, &"", 18)
		c.add_theme_color_override("font_color", UiTheme.DIM if change == 0 else GOOD if change > 0 else WARN)
		rule(parent, Vector2(pos.x, y + 26), width, 0.12)
		y += 28
	return y
