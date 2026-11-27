class_name PortraitCombos
extends Control
## Shows how one portrait part sits with every variant of another slot (or of every
## slot), and lets you veto pairs: clicking a cell adds or removes an "excludes" rule
## in data/portrait_rules.cfg, written in place (comments kept). Run it with
##   godot --path . res://tools/portrait_combos.tscn
## or from the portrait editor's "Combinations" button, which uses its portrait as the base.
##
## Cells: grey frame, allowed; red, vetoed by a rule on one of the pair (click to allow);
## orange, ruled out some other way (a tag, a file's rule, a "requires"), which only
## portrait_rules.cfg can change. Hover a cell to see it large and why.

const RULES_FILE := "res://data/portrait_rules.cfg"
const EDITOR_SCENE := "res://tools/portrait_editor.tscn"
const PREVIEW_ZOOM := 3
const ALLOWED := Color("50505c")
const VETOED := Color("e04848")
const ELSEWHERE := Color("e09a38")
const EVERY_SLOT := "(every slot)"

## The portrait the pairs are shown on; the editor sets it before opening this.
static var base_recipe := {}

var _component_slot: OptionButton
var _component: OptionButton
var _against: OptionButton
var _sex: OptionButton
var _scale: OptionButton
var _bare: CheckBox
var _grid: VBoxContainer
var _preview: TextureRect
var _info: Label
var _status: Label
var _base := {}
var _filling := false


## Unscaled layout at the tool's own size, kept on screen. The game embedded in the
## editor's Game tab can't be resized (the layout would overflow it), so it keeps its size.
static func fit_window(window: Window, wanted: Vector2i, title: String) -> void:
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.title = title
	if Engine.is_embedded_in_editor():
		return
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen).size
	window.size = Vector2i(mini(wanted.x, usable.x - 16), mini(wanted.y, usable.y - 48))
	window.move_to_center()


func _ready() -> void:
	fit_window(get_window(), Vector2i(1400, 880), "Portrait combinations")
	_build()
	_base = _base_for(_sex.get_item_text(0))
	_fill_components()
	_show()


# --- Rules -----------------------------------------------------------------------------

## Where a pair's veto comes from: "mine" (`slot`/`v`'s own line excludes `other`/`w`
## by name), "theirs" (the other way around), "elsewhere" (a tag, a file's rule or a
## "requires": not one click), or "" (allowed).
static func veto_source(slot: String, v: String, other: String, w: String) -> String:
	if _own_excludes(slot, v).get(other, []).has(w):
		return "mine"
	if w != "" and _own_excludes(other, w).get(slot, []).has(v):
		return "theirs"
	return "elsewhere" if not Portraits.pair_clashes(slot, v, other, w).is_empty() else ""


static func _own_excludes(slot: String, v: String) -> Dictionary:
	return Portraits.RULES.get(slot, {}).get(v, {}).get("excludes", {})


## Adds (`on`) or removes `other`/`w` in `slot`/`v`'s own "excludes" in `doc` (a
## CfgDocument of portrait_rules.cfg). A variant's own excludes replace its file's, so
## the first one it gets starts from its file's. A line left empty goes, unless a
## comment is about it.
static func set_exclude(doc: CfgDocument, slot: String, v: String, other: String, w: String, on: bool) -> void:
	var own: Dictionary = doc.values(slot).get(v, {})
	var excludes: Dictionary = own.get("excludes", Portraits.rule(slot, v).get("excludes", {}).duplicate(true))
	var names: Array = excludes.get(other, []).duplicate()
	if on and not names.has(w):
		names.append(w)
	elif not on:
		names.erase(w)
	if names.is_empty():
		excludes.erase(other)
	else:
		excludes[other] = names
	if excludes.is_empty():
		own.erase("excludes")
	else:
		own["excludes"] = excludes
	var commented := doc.section_keys(slot).any(func(k): return k.key == v and Array(k.lead).any(func(l: String): return l.strip_edges().begins_with(";")))
	doc.set_value(slot, v, own if not own.is_empty() or commented else null)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode == KEY_ESCAPE:
		_back_to_editor()


## Back to the editor, on the portrait it opened this with (base_recipe).
func _back_to_editor() -> void:
	get_tree().change_scene_to_file(EDITOR_SCENE)


# --- Layout ----------------------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("24242c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	margin.add_child(columns)

	# Both columns scroll on their own, so neither's height can push the layout past a
	# short window (which cut off the top and froze the grid's scrolling).
	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = Portraits.SIZE.x * PREVIEW_ZOOM
	left_scroll.add_child(left)
	var buttons := HFlowContainer.new()
	left.add_child(buttons)
	_button(buttons, "< Back to editor (Esc)", _back_to_editor)
	_button(buttons, "Export art", _export_art)
	var form := GridContainer.new()
	form.columns = 2
	left.add_child(form)
	_component_slot = _option(form, "Component", func(_i): _fill_variants())
	for slot in Portraits.recipe_slots():
		_component_slot.add_item(slot)
	_component = _option(form, "", func(_i): _show())
	_against = _option(form, "Against", func(_i): _show())
	_against.add_item(EVERY_SLOT)
	for slot in Portraits.recipe_slots():
		_against.add_item(slot)
	_sex = _option(form, "Base", func(_i):
		_base = _base_for(_sex.get_item_text(_sex.selected))
		_show())
	if not base_recipe.is_empty():
		_sex.add_item("Editor's portrait")
	for item in ["Man", "Woman"]:
		_sex.add_item(item)
	_scale = _option(form, "Size", func(_i): _show())
	for item in ["1x", "2x"]:
		_scale.add_item(item)
	_scale.select(1)
	_bare = CheckBox.new()
	_bare.text = "Bare head (no other headgear)"
	_bare.button_pressed = true
	_bare.toggled.connect(func(_on): _show())
	left.add_child(_bare)

	_preview = TextureRect.new()
	_preview.custom_minimum_size = Portraits.SIZE * PREVIEW_ZOOM
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left.add_child(_preview)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size.x = Portraits.SIZE.x * PREVIEW_ZOOM
	_info.text = "Click a cell to veto that pair (red); click again to allow it. Orange: ruled out elsewhere."
	left.add_child(_info)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.custom_minimum_size.x = Portraits.SIZE.x * PREVIEW_ZOOM
	left.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	_grid = VBoxContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)


func _option(form: GridContainer, label_text: String, changed: Callable) -> OptionButton:
	var label := Label.new()
	label.text = label_text
	form.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.item_selected.connect(func(i):
		if not _filling:
			changed.call(i))
	form.add_child(option)
	return option


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## The base portrait: the editor's, or a footman's roll (colors as in the game), which
## is the same every time.
func _base_for(choice: String) -> Dictionary:
	if choice == "Editor's portrait":
		return base_recipe.duplicate(true)
	var u := Unit.create("Combinations", Unit.Team.PLAYER, Vector2i.ZERO, {"class": "Footman",
		"gender": "female" if choice == "Woman" else "male", "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5})
	var r: Dictionary = u.portrait
	u.free()
	return r


## Starts on the newest art file's top layer, so a part just drawn is already picked.
func _fill_components() -> void:
	var newest := {"time": -1}
	for entry: Dictionary in PortraitExporter.art_files():
		var time := FileAccess.get_modified_time(PortraitExporter.ART_DIR + entry.file)
		if time > newest.time:
			newest = {"time": time, "slot": entry.slot, "file": entry.file.get_file()}
	_filling = true
	var at := Portraits.recipe_slots().find(newest.get("slot", "hat"))
	_component_slot.select(maxi(0, at))
	_filling = false
	_fill_variants()
	for i in _component.item_count:
		var v: String = _component.get_item_metadata(i)
		if Portraits.FILES.get(_slot(), {}).get(v, "") == newest.get("file", ""):
			_component.select(i)  # the file's first variant: its top layer
			_show()
			break


func _fill_variants() -> void:
	_filling = true
	var keep := _component.get_item_text(_component.selected) if _component.selected >= 0 else ""
	_component.clear()
	var slot := _slot()
	for v: String in Portraits.PARTS.get(slot, {}):
		var file: String = Portraits.FILES.get(slot, {}).get(v, "")
		_component.add_item("%s  (%s)" % [v, file] if file != "" else v)
		_component.set_item_metadata(-1, v)
		if _component.get_item_text(_component.item_count - 1) == keep:
			_component.select(_component.item_count - 1)
	_filling = false
	_show()


func _slot() -> String:
	return _component_slot.get_item_text(_component_slot.selected)


func _variant() -> String:
	return _component.get_item_metadata(_component.selected) if _component.selected >= 0 else ""


# --- The grid --------------------------------------------------------------------------

func _show() -> void:
	for child in _grid.get_children():
		child.queue_free()
	var slot := _slot()
	var v := _variant()
	if v == "":
		_status.text = "No %s parts exported yet." % slot
		return
	var sex := "male" if _sex.selected == 0 else "female"
	var notes: Array[String] = []
	if not Portraits.fits(slot, v, sex):
		notes.append("%s/%s is %s only." % [slot, v, Portraits.gender(slot, v)])
	var hides: Array = Portraits.rule(slot, v).get("hides", [])
	if not hides.is_empty():
		notes.append("It hides %s." % ", ".join(hides))
	_set_status("\n".join(notes))
	var against := _against.get_item_text(_against.selected)
	for other in Portraits.recipe_slots():
		if other == slot or (against != EVERY_SLOT and other != against):
			continue
		if hides.has(other):
			continue
		var header := Label.new()
		header.text = other
		header.add_theme_color_override("font_color", Color("e8c070"))
		_grid.add_child(header)
		var flow := HFlowContainer.new()
		_grid.add_child(flow)
		var variants: Array = [""] if Portraits.OPTIONAL.has(other) else []
		variants.append_array(Portraits.PARTS.get(other, {}).keys())
		for w: String in variants:
			flow.add_child(_cell(slot, v, other, w))


func _recipe(slot: String, v: String, other: String, w: String) -> Dictionary:
	var r := _base.duplicate(true)
	if _bare.button_pressed:
		for s in MapSprites.HEADGEAR_SLOTS:
			if Portraits.OPTIONAL.has(s):
				r.parts[s] = ""
	r.parts[slot] = v
	r.parts[other] = w
	return r


func _cell(slot: String, v: String, other: String, w: String) -> Control:
	var r := _recipe(slot, v, other, w)
	var source := veto_source(slot, v, other, w)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("34343e")
	style.border_color = {"": ALLOWED, "mine": VETOED, "theirs": VETOED, "elsewhere": ELSEWHERE}[source]
	style.set_border_width_all(3)
	style.set_content_margin_all(3)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var image := TextureRect.new()
	image.texture = Portraits.texture(r)
	image.custom_minimum_size = Portraits.SIZE * (_scale.selected + 1)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(image)
	var label := Label.new()
	label.text = w if w != "" else "(none)"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	panel.mouse_entered.connect(func(): _hover(r, slot, v, other, w, source))
	panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_toggle(slot, v, other, w, source))
	return panel


func _hover(r: Dictionary, slot: String, v: String, other: String, w: String, source: String) -> void:
	_preview.texture = Portraits.texture(r)
	var lines: Array[String] = ["%s/%s with %s" % [slot, v, other + "/" + w if w != "" else "no " + other]]
	match source:
		"mine": lines.append("Vetoed by %s's rule. Click to allow." % v)
		"theirs": lines.append("Vetoed by %s's rule. Click to allow." % w)
		"elsewhere":
			lines.append_array(Portraits.pair_clashes(slot, v, other, w))
			lines.append("Set by a tag, a file's rule or a \"requires\": change it in portrait_rules.cfg.")
		_: lines.append("Allowed. Click to veto.")
	var hidden: Dictionary = Portraits.worn(r).hidden
	for s: String in hidden:
		if s == other:
			lines.append("(%s is hidden by %s)" % [s, hidden[s]])
	_info.text = "\n".join(lines)


func _toggle(slot: String, v: String, other: String, w: String, source: String) -> void:
	if source == "elsewhere":
		_set_status("That pair is ruled out by a tag, a file's rule or a \"requires\": change it in portrait_rules.cfg.", true)
		return
	var doc := CfgDocument.open(RULES_FILE)
	match source:
		"": set_exclude(doc, slot, v, other, w, true)
		"mine": set_exclude(doc, slot, v, other, w, false)
		"theirs": set_exclude(doc, other, w, slot, v, false)
	var err := doc.save()
	if err != OK:
		_set_status("Couldn't write %s (error %d)." % [RULES_FILE, err], true)
		return
	Portraits.reload()
	var problems := Portraits.rule_problems()
	_show()
	var what := "%s/%s with %s" % [slot, v, other + "/" + w if w != "" else "no " + other]
	_set_status(("Vetoed " if source == "" else "Allowed ") + what + "." + ("\n" + "\n".join(problems) if not problems.is_empty() else ""),
		not problems.is_empty())


func _export_art() -> void:
	var errors := PortraitExporter.run()
	if not errors.is_empty():
		_set_status("Export failed:\n" + "\n".join(errors.slice(0, 12)), true)
		return
	_fill_variants()
	_set_status("Exported %d slots from art/portraits/components/." % Portraits.PARTS.size())


func _set_status(text: String, error := false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color("f08080") if error else Color("a0d0a0"))
