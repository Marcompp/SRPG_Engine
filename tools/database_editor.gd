extends Control
## Database editor (dev tool): edit the game's data tables without touching the
## .cfg files by hand. Run from the project folder:
##   godot --path . res://tools/database_editor.tscn
## Tabs: Classes (see ClassDatabase) and Mounts (MountEditorTab). Pick an entry on the
## left, change its fields on the right; Save (Ctrl+S) writes the open tab's files,
## keeping their comments and layout.
## "Rename everywhere" renames a class in every data file that uses it (rosters,
## sprites, promotion bonuses, saves) and lists where code and docs still mention the
## old name. The checks at the bottom update as you edit. The game reads the data when
## it starts, so restart it to see changes.

const LIST_WIDTH := 300
const LABEL_WIDTH := 130
## Lists typed as text: items split on commas.
const LIST_HINT := "comma-separated"

var db := ClassDatabase.new()
var _tabs: TabContainer
var _mount_tab: MountEditorTab
## The class being edited.
var current := ""
## Set while the form is being filled in, so its signals don't change the data.
var _filling := false

var _filter: LineEdit
var _list: ItemList
var _listed: Array[String] = []
var _form: VBoxContainer
var _name: LineEdit
var _icon: OptionButton
var _move: OptionButton
var _mov: SpinBox
var _weapons: HFlowContainer
var _promoted: CheckBox
var _trainee: CheckBox
var _rides: CheckBox
## Read-only: what the mount lines say about the class (they're the mounts' data).
var _mount_info: Label
var _promotes: HFlowContainer
var _skips: HFlowContainer
var _skills: LineEdit
var _learn: LineEdit
var _tags: LineEdit
var _abilities: HFlowContainer
var _capacity: SpinBox
var _caps: LineEdit
var _used_by: Label
var _problems: RichTextLabel
var _status: Label
var _dialog: ConfirmationDialog
var _dialog_text: TextEdit
var _dialog_input: LineEdit
## What the dialog's OK does.
var _dialog_action := Callable()


func _ready() -> void:
	# A desktop tool, not a game screen.
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.size = Vector2i(1280, 840)
	window.move_to_center()
	get_tree().auto_accept_quit = false
	_build()
	_fill_list()
	_select(db.ids()[0])
	_refresh_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if db.dirty or _mount_tab.db.dirty:
			_ask("Quit without saving?", "There are unsaved changes.", func(): get_tree().quit())
		else:
			get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.ctrl_pressed and event.keycode == KEY_S:
		if _tabs.get_current_tab_control() == _mount_tab:
			_mount_tab.save()
		else:
			_save()


# --- Layout ---------------------------------------------------------------------------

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
	_tabs = TabContainer.new()
	margin.add_child(_tabs)
	var page := VBoxContainer.new()
	page.name = "Classes"
	_tabs.add_child(page)
	_mount_tab = MountEditorTab.new()
	_mount_tab.name = "Mounts"
	_mount_tab.dirty_changed.connect(_refresh_title)
	_tabs.add_child(_mount_tab)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	page.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LIST_WIDTH
	columns.add_child(left)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter"
	_filter.clear_button_enabled = true
	_filter.text_changed.connect(func(_t): _fill_list())
	left.add_child(_filter)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i: int): _select(_listed[i]))
	left.add_child(_list)
	var list_buttons := HFlowContainer.new()
	left.add_child(list_buttons)
	_button(list_buttons, "New", _new_class)
	_button(list_buttons, "Duplicate", _duplicate_class)
	_button(list_buttons, "Delete", _delete_class)
	_button(list_buttons, "Up", func(): _move_class(-1))
	_button(list_buttons, "Down", func(): _move_class(1))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_form)
	var name_row := _row("Name")
	_name = LineEdit.new()
	_name.editable = false
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name)
	_button(name_row, "Rename everywhere...", _rename_class)
	_icon = _options(_row("Icon"), ClassIcon.ICONS.keys(), func(v): _set_field("icon", v))
	_move = _options(_row("Move"), Array(BattleMap.MOVE_TYPES), func(v): _set_field("move", v))
	# 0 = not set: the default MOV on foot; mounted classes leave it out (the mount decides).
	_mov = SpinBox.new()
	_mov.max_value = 20
	_mov.tooltip_text = "0 = not set: %d, or the mount's MOV for a mounted class" % Classes.DEFAULT_MOV
	_mov.value_changed.connect(func(v: float): _set_field("mov", int(v)))
	_row("MOV").add_child(_mov)
	_weapons = _checks(_row("Weapons"))
	_promoted = CheckBox.new()
	_promoted.text = "Promoted (second tier)"
	_promoted.toggled.connect(func(on: bool): _set_field("promoted", on))
	var tier_row := _row("Tier")
	tier_row.add_child(_promoted)
	_trainee = CheckBox.new()
	_trainee.text = "Trainee (tier 0)"
	_trainee.toggled.connect(func(on: bool): _set_field("trainee", on))
	tier_row.add_child(_trainee)
	# Stored only when off ("rides": false): riding is the default.
	_rides = CheckBox.new()
	_rides.text = "Can ride (off: special classes, thieves)"
	_rides.toggled.connect(func(on: bool): _set_field("rides", on))
	tier_row.add_child(_rides)
	_mount_info = Label.new()
	_mount_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_mount_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row("Mounts").add_child(_mount_info)
	_promotes = _checks(_row("Promotes to"))
	_skips = _checks(_row("Skips to"))
	_skills = _text(_row("Innate skills"), LIST_HINT, func(t): _set_field("skills", _split(t)))
	_learn = _text(_row("Learned"), "level: skill, ...", _set_learn)
	_tags = _text(_row("Extra tags"), LIST_HINT + " (e.g. heavy)", func(t): _set_field("tags", _split(t)))
	_abilities = _checks(_row("Abilities"))
	for ability in ClassDatabase.ABILITIES:
		_check(_abilities, ability, func(_on): _set_field("abilities", _checked(_abilities)))
	_capacity = SpinBox.new()
	_capacity.max_value = 20
	_capacity.value_changed.connect(func(v: float): _set_field("capacity", int(v)))
	_row("Capacity").add_child(_capacity)
	_caps = _text(_row("Stat caps"), "stat: cap, ... (only those that differ)", _set_caps)
	_form.add_child(HSeparator.new())
	_used_by = Label.new()
	_used_by.autowrap_mode = TextServer.AUTOWRAP_WORD
	_used_by.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row("Used by").add_child(_used_by)

	page.add_child(HSeparator.new())
	_problems = RichTextLabel.new()
	_problems.custom_minimum_size.y = 90
	_problems.scroll_following = false
	page.add_child(_problems)
	var bottom := HBoxContainer.new()
	page.add_child(bottom)
	_button(bottom, "Save (Ctrl+S)", _save)
	_button(bottom, "Revert", func():
		_ask("Revert?", "Unsaved changes will be lost.", func():
			db = ClassDatabase.new()
			_after_change(current)))
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	bottom.add_child(_status)

	_dialog = ConfirmationDialog.new()
	_dialog.min_size = Vector2i(720, 420)
	var dialog_box := VBoxContainer.new()
	_dialog.add_child(dialog_box)
	_dialog_input = LineEdit.new()
	dialog_box.add_child(_dialog_input)
	_dialog_text = TextEdit.new()
	_dialog_text.editable = false
	_dialog_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialog_box.add_child(_dialog_text)
	_dialog.confirmed.connect(func(): _dialog_action.call())
	_dialog_input.text_submitted.connect(func(_t):
		_dialog.hide()
		_dialog_action.call())
	add_child(_dialog)


## A labeled row of the form; returns where its controls go.
func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = LABEL_WIDTH
	row.add_child(l)
	_form.add_child(row)
	return row


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _options(parent: Node, items: Array, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new()
	for item in items:
		o.add_item(str(item))
	o.item_selected.connect(func(i: int):
		if not _filling:
			on_pick.call(o.get_item_text(i)))
	parent.add_child(o)
	return o


func _text(parent: Node, hint: String, on_change: Callable) -> LineEdit:
	var t := LineEdit.new()
	t.placeholder_text = hint
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_submitted.connect(func(text: String): on_change.call(text))
	t.focus_exited.connect(func(): on_change.call(t.text))
	parent.add_child(t)
	return t


func _checks(parent: Node) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(flow)
	return flow


func _check(flow: HFlowContainer, text: String, on_toggle: Callable, on := false) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(func(pressed: bool):
		if not _filling:
			on_toggle.call(pressed))
	flow.add_child(c)
	return c


func _checked(flow: HFlowContainer) -> Array:
	return flow.get_children().filter(func(c: Node) -> bool: return c is CheckBox and c.button_pressed).map(
		func(c: CheckBox) -> String: return c.text)


## Ordered checks (promotions: a campaign offers the first few): the listed ones first,
## in their order, each but the first with a "<" button that moves it one earlier;
## then the unlisted `candidates`. Checking one adds it at the end.
func _ordered_checks(flow: HFlowContainer, field: String, listed: Array, candidates: Array) -> void:
	for i in listed.size():
		if i > 0:
			var earlier := Button.new()
			earlier.text = "<"
			earlier.tooltip_text = "Offer %s before %s" % [listed[i], listed[i - 1]]
			earlier.pressed.connect(func():
				var order := listed.duplicate()
				order[i] = listed[i - 1]
				order[i - 1] = listed[i]
				_set_field(field, order))
			flow.add_child(earlier)
		_check(flow, "%s" % listed[i], func(_on): _set_field(field, _checked(flow)), true)
	for id in candidates:
		if not listed.has(id):
			_check(flow, id, func(_on): _set_field(field, _checked(flow)), false)


# --- Showing a class ------------------------------------------------------------------

func _fill_list() -> void:
	_list.clear()
	_listed.clear()
	var filter := _filter.text.strip_edges().to_lower()
	var all_lines := ClassDatabase.lines()
	for id in db.ids():
		var c := db.get_entry(id)
		var tag: String = "mounted" if db.is_mounted(id, all_lines) else ""
		if c.get("promoted", false):
			tag = (tag + " promoted").strip_edges()
		if filter != "" and not (id + " " + tag).to_lower().contains(filter):
			continue
		_listed.append(id)
		_list.add_item(id + ("   (%s)" % tag if tag != "" else ""))
		if id == current:
			_list.select(_listed.size() - 1)


func _select(id: String) -> void:
	_commit_text_fields()
	current = id
	_fill_form()
	var i := _listed.find(id)
	if i >= 0:
		_list.select(i)
		_list.ensure_current_is_visible()


func _fill_form() -> void:
	_filling = true
	var c := db.get_entry(current)
	_name.text = current
	_pick(_icon, c.get("icon", ""))
	_pick(_move, c.get("move", ""))
	_mov.value = c.get("mov", 0)
	_clear(_weapons)
	for w in ClassDatabase.weapon_types():
		_check(_weapons, w, func(_on): _set_field("weapons", _checked(_weapons)), c.get("weapons", []).has(w))
	_promoted.button_pressed = c.get("promoted", false)
	var trainee: bool = c.get("trainee", false)
	_trainee.button_pressed = trainee
	_rides.button_pressed = c.get("rides", true)
	# Who rides what is the mounts' data (data/mount_families.cfg, mount_species.cfg).
	var all_lines := ClassDatabase.lines()
	var mounted := db.is_mounted(current, all_lines)
	var info: Array[String] = []
	for owner: String in all_lines:
		for w: String in all_lines[owner]:
			var target: String = all_lines[owner][w]
			if target == current:
				info.append("%s riders of %s become it" % [w, owner])
			elif not mounted and not c.get("promoted", false) and c.get("weapons", []).has(w):
				var later := " once promoted" if db.get_entry(target).get("promoted", false) else ""
				info.append("on %s: %s (%s)%s" % [owner, target, w, later])
	_mount_info.text = "\n".join(info) if not info.is_empty() else \
		("A promotion of a mounted class." if mounted else "No mount line matches its weapons.")
	# Promotions: promoted classes, mounted like it; a trainee's, tier 1 foot classes
	# and the promoted ones it skips to (and whatever it lists already).
	_clear(_promotes)
	_clear(_skips)
	# Both lists are ordered (a campaign offers the first few: Classes.offered_promotions).
	var fit_promotes: Array = []
	var fit_skips: Array = []
	for id in db.ids():
		var p := db.get_entry(id)
		var promoted: bool = p.get("promoted", false)
		var foot := not db.is_mounted(id, all_lines)
		if (not promoted and foot and not p.get("trainee", false)) if trainee \
				else (promoted and not foot == mounted and not c.get("promoted", false)):
			fit_promotes.append(id)
		if trainee and promoted and foot:
			fit_skips.append(id)
	_ordered_checks(_promotes, "promotes_to", c.get("promotes_to", []), fit_promotes)
	_ordered_checks(_skips, "skips_to", c.get("skips_to", []), fit_skips)
	_skills.text = ", ".join(c.get("skills", []))
	var learn: Dictionary = c.get("learn", {})
	_learn.text = ", ".join(learn.keys().map(func(lv): return "%s: %s" % [lv, learn[lv]]))
	_tags.text = ", ".join(c.get("tags", []))
	for box: CheckBox in _abilities.get_children():
		box.button_pressed = c.get("abilities", []).has(box.text)
	_capacity.value = c.get("capacity", 0)
	var caps: Dictionary = c.get("caps", {})
	_caps.text = ", ".join(caps.keys().map(func(k): return "%s: %s" % [k, caps[k]]))
	var refs := db.references(current)
	_used_by.text = "\n".join(refs) if not refs.is_empty() else "Nothing yet."
	_filling = false
	_refresh_problems()


func _pick(o: OptionButton, text: String) -> void:
	for i in o.item_count:
		if o.get_item_text(i) == text:
			o.select(i)
			return
	o.select(-1)


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _refresh_problems() -> void:
	var problems := db.problems()
	_problems.clear()
	if problems.is_empty():
		_problems.append_text("[color=#8c8]No problems.[/color]")
	for p in problems:
		_problems.append_text("[color=#e88]%s[/color]\n" % p)


func _refresh_title() -> void:
	get_window().title = "Database editor" + (" *" if db.dirty or (_mount_tab != null and _mount_tab.db.dirty) else "")


# --- Changing ---------------------------------------------------------------------------

func _set_field(field: String, value: Variant) -> void:
	if _filling or current == "":
		return
	db.set_field(current, field, value)
	# Deferred: the form is rebuilt, and the control that changed may be part of it.
	_after_change.call_deferred(current)


## Refreshes everything after the data changed, showing `id`.
func _after_change(id: String) -> void:
	current = id if db.ids().has(id) else db.ids()[0]
	_fill_list()
	_fill_form()
	_refresh_title()


## Applies text fields being edited (they apply when they lose focus).
func _commit_text_fields() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit:
		focused.release_focus()


func _set_learn(text: String) -> void:
	var learn := {}
	for part in _split(text):
		var bits: PackedStringArray = part.split(":", true, 1)
		if bits.size() != 2 or not bits[0].strip_edges().is_valid_int():
			_status.text = "Learned skills are \"level: skill\", like \"10: Speed +2\"."
			return
		learn[int(bits[0])] = bits[1].strip_edges()
	_set_field("learn", learn)


func _set_caps(text: String) -> void:
	var caps := {}
	for part in _split(text):
		var bits: PackedStringArray = part.split(":", true, 1)
		if bits.size() != 2 or not bits[1].strip_edges().is_valid_int():
			_status.text = "Caps are \"stat: number\", like \"str: 22\"."
			return
		caps[bits[0].strip_edges()] = int(bits[1])
	_set_field("caps", caps)


static func _split(text: String) -> Array:
	return Array(text.split(",")).map(func(s: String) -> String: return s.strip_edges()).filter(
		func(s: String) -> bool: return s != "")


func _save() -> void:
	_commit_text_fields()
	var err := db.save()
	_status.text = "Saved data/classes.cfg." if err == OK else "Couldn't save data/classes.cfg (error %d)." % err
	_refresh_title()


func _new_class() -> void:
	_ask_name("New class", "Name of the new class (added after %s):" % current, "", func(id: String):
		var problem := db.create(id, current)
		_status.text = problem if problem != "" else "Added %s: not saved yet." % id
		_after_change(id))


func _duplicate_class() -> void:
	var from := current
	_ask_name("Duplicate %s" % from, "Name of the copy:", from + " 2", func(id: String):
		var problem := db.duplicate_entry(from, id)
		_status.text = problem if problem != "" else "Copied %s to %s: not saved yet." % [from, id]
		_after_change(id))


func _delete_class() -> void:
	var id := current
	var refs := db.references(id).filter(func(r: String) -> bool: return not r.begins_with("promotion_bonuses.cfg"))
	if not refs.is_empty():
		_show("Can't delete %s" % id, "Still used by:\n" + "\n".join(refs))
		return
	_ask("Delete %s?" % id, "This saves classes.cfg (and its promotion bonus, if any) right away.", func():
		db.delete(id)
		_status.text = "Deleted %s." % id
		_after_change(""))


func _move_class(by: int) -> void:
	db.move(current, by)
	_after_change(current)


func _rename_class() -> void:
	_commit_text_fields()
	var old := current
	_ask_name("Rename %s" % old, "New name. Every data file that uses %s changes now, and unsaved changes are saved too." % old,
		old, func(new: String):
			if new == old:
				return
			var plan := db.rename(old, new, true)
			if not plan.errors.is_empty():
				_show("Can't rename %s" % old, "\n".join(plan.errors))
				return
			var files: Array = plan.texts.keys().map(func(p: String) -> String: return "  " + p.trim_prefix("res://"))
			var text := "Changes:\n%s\n  locale/messages.pot (and the map sprite export, if it has sprites)\n" % "\n".join(files)
			if not plan.mentions.is_empty():
				text += "\nStill mentions %s (code, tests, docs, events: not changed):\n  %s" % [old, "\n  ".join(plan.mentions)]
			_ask("Rename %s to %s?" % [old, new], text, func():
				var result := db.rename(old, new)
				var report := "Renamed %s to %s in:\n  %s" % [old, new, "\n  ".join(result.changed)]
				if not result.warnings.is_empty():
					report += "\n\nWarnings:\n  " + "\n  ".join(result.warnings)
				if not result.mentions.is_empty():
					report += "\n\nStill mentions %s (fix by hand):\n  %s" % [old, "\n  ".join(result.mentions)]
				_status.text = "Renamed %s to %s." % [old, new] if result.errors.is_empty() else "\n".join(result.errors)
				_after_change(new)
				_show("Renamed", report)))


# --- Dialogs ----------------------------------------------------------------------------

func _ask(title: String, text: String, on_ok: Callable) -> void:
	_open_dialog(title, text, false, "", func(): on_ok.call())


func _ask_name(title: String, text: String, start: String, on_ok: Callable) -> void:
	_open_dialog(title, text, true, start, func(): on_ok.call(_dialog_input.text.strip_edges()))


func _show(title: String, text: String) -> void:
	_open_dialog(title, text, false, "", Callable())
	_dialog.get_cancel_button().visible = false


func _open_dialog(title: String, text: String, with_input: bool, start: String, on_ok: Callable) -> void:
	_dialog.title = title
	_dialog_text.text = text
	_dialog_input.visible = with_input
	_dialog_input.text = start
	_dialog.get_cancel_button().visible = true
	_dialog_action = on_ok if on_ok.is_valid() else func(): pass
	_dialog.popup_centered()
	if with_input:
		_dialog_input.grab_focus()
		_dialog_input.select_all()
