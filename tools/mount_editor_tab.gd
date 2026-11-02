class_name MountEditorTab
extends VBoxContainer
## The database editor's Mounts tab (see MountDatabase): families and their variants on
## the left, the picked one's fields on the right. A variant's empty field inherits
## its family's, shown greyed; the Result panel shows the variant as the game will load
## it. Save writes data/mount_families.cfg and data/mount_species.cfg, keeping their
## comments. "Rename everywhere" renames a species or family in every data file that
## uses it (rosters, sprites, saves).

## Emitted when unsaved changes appear or go (the editor's title shows them).
signal dirty_changed

const LIST_WIDTH := 300
const LABEL_WIDTH := 130
const FAMILY_OF := "(family's)"
## A species' stat changes, and the family stats they change (shown under them).
const CHANGES_OF := {"base_change": "base", "growth_change": "growths", "cap_change": "caps"}
## Fields: [key ("riders.tier": a rule; "colors.fur": a pool), label, kind]. Kinds:
## move, family, tier (picked from a list), list (comma-separated), int, float,
## stats/ratio ("str: 2, agi: 3"), line ("sword: Gallant"), text.
const FAMILY_FORM := [
	["move", "Move", "move"], ["tags", "Tags", "list"], ["skills", "Innate skills", "list"],
	["mov", "MOV", "int"], ["exp_rate", "EXP rate", "float"],
	["base", "Base stats", "stats"], ["growths", "Growths (%)", "stats"], ["caps", "Caps", "stats"],
	["line", "Class line", "line"],
	["riders.refuse_tags", "Refused tags", "list"], ["riders.require_tags", "Required tags", "list"],
	["riders.tier", "Riders' tier", "tier"], ["riders.gender", "Riders' genders", "list"],
	["gender_ratio", "Gender ratio", "ratio"],
]
const SPECIES_FORM := [
	["family", "Family", "family"], ["move", "Move", "move"],
	["tags", "Tags (+, -tag)", "list"], ["skills", "Skills (+, -skill)", "list"],
	["mov", "MOV", "int"], ["exp_rate", "EXP rate", "float"],
	["base_change", "Base +/-", "stats"], ["growth_change", "Growths +/-", "stats"], ["cap_change", "Caps +/-", "stats"],
	["line", "Class line", "line"],
	["riders.refuse_tags", "Refused tags", "list"], ["riders.require_tags", "Required tags", "list"],
	["riders.tier", "Riders' tier", "tier"], ["riders.gender", "Riders' genders", "list"],
	["gender_ratio", "Gender ratio", "ratio"],
	["colors.fur", "Fur colors", "list"], ["colors.mane", "Mane colors", "list"],
	["colors.eye", "Eye colors", "list"], ["colors.hoof", "Hoof colors", "list"],
	["description", "Description", "text"],
]

var db := MountDatabase.new()
## The entry being edited: a family or a species.
var current := ""
var is_family := false
var _filling := false

var _list: ItemList
## The list's rows: [{"id", "family": bool}].
var _rows: Array[Dictionary] = []
var _form: VBoxContainer
var _name: LineEdit
var _result: Label
var _used_by: Label
var _problems: RichTextLabel
var _status: Label
var _dialog: ConfirmationDialog
var _dialog_text: TextEdit
var _dialog_input: LineEdit
var _dialog_action := Callable()


func _ready() -> void:
	_build()
	_fill_list()
	_select(db.family_ids()[0], true)


# --- Layout ---------------------------------------------------------------------------

func _build() -> void:
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LIST_WIDTH
	columns.add_child(left)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i: int): _select(_rows[i].id, _rows[i].family))
	left.add_child(_list)
	var buttons := HFlowContainer.new()
	left.add_child(buttons)
	_button(buttons, "New family", _new_family)
	_button(buttons, "New variant", _new_species)
	_button(buttons, "Duplicate", _duplicate_species)
	_button(buttons, "Delete", _delete)
	_button(buttons, "Up", func(): _move(-1))
	_button(buttons, "Down", func(): _move(1))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	_form = VBoxContainer.new()
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_form)

	add_child(HSeparator.new())
	_problems = RichTextLabel.new()
	_problems.custom_minimum_size.y = 90
	add_child(_problems)
	var bottom := HBoxContainer.new()
	add_child(bottom)
	_button(bottom, "Save (Ctrl+S)", save)
	_button(bottom, "Revert", func():
		_ask("Revert?", "Unsaved changes will be lost.", func():
			db = MountDatabase.new()
			_after_change()))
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


# --- Showing an entry -----------------------------------------------------------------

func _fill_list() -> void:
	_list.clear()
	_rows.clear()
	for f in db.family_ids():
		_rows.append({"id": f, "family": true})
		_list.add_item("%s   (family)" % f)
		for s in db.species_of(f):
			_rows.append({"id": s, "family": false})
			_list.add_item("      " + s)
	for s in db.species_ids():
		if not db.families.has_section(db.family_of(s)):
			_rows.append({"id": s, "family": false})
			_list.add_item("      %s   (no family)" % s)
	for i in _rows.size():
		if _rows[i].id == current and _rows[i].family == is_family:
			_list.select(i)
			_list.ensure_current_is_visible()


func _select(id: String, family: bool) -> void:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused is LineEdit or focused is TextEdit:
		focused.release_focus()
	current = id
	is_family = family
	_fill_list()
	_fill_form()


func _fill_form() -> void:
	_filling = true
	for child in _form.get_children():
		_form.remove_child(child)
		child.queue_free()
	var entry := db.get_family(current) if is_family else db.get_species(current)
	var family := current if is_family else db.family_of(current)
	var inherited := db.get_family(family) if not is_family else {}
	var name_row := _row("Family" if is_family else "Species")
	_name = LineEdit.new()
	_name.text = current
	_name.editable = false
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name)
	_button(name_row, "Rename everywhere...", _rename)
	for spec: Array in FAMILY_FORM if is_family else SPECIES_FORM:
		var hint: Variant = _value(inherited, CHANGES_OF.get(spec[0], spec[0]))
		if hint == null and spec[0] == "riders.refuse_tags":
			hint = Mounts.DEFAULT_REFUSED  # what an unset list means, family or not
		_field(spec[0], spec[1], spec[2], _value(entry, spec[0]), hint)
	_form.add_child(HSeparator.new())
	_result = Label.new()
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row("Variants" if is_family else "Result").add_child(_result)
	if is_family:
		_result.text = ", ".join(db.species_of(current)) if not db.species_of(current).is_empty() else "None yet."
	else:
		_result.text = _summary(db.merged().get(current, {}))
	_used_by = Label.new()
	_used_by.autowrap_mode = TextServer.AUTOWRAP_WORD
	_used_by.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row("Used by").add_child(_used_by)
	var refs := db.references(current, is_family)
	_used_by.text = "\n".join(refs) if not refs.is_empty() else "Nothing yet."
	_filling = false
	_refresh_problems()


## One field's control. `value`: the entry's own (null: unset); `inherited`: the
## family's, shown greyed under an empty field of a species.
func _field(key: String, label: String, kind: String, value: Variant, inherited: Variant) -> void:
	var row := _row(label)
	match kind:
		"move", "family", "tier":
			var choices: Array = {"move": Array(BattleMap.MOVE_TYPES), "family": Array(db.family_ids()),
				"tier": Array(MountDatabase.TIERS)}[kind]
			var blank := FAMILY_OF if (not is_family and kind != "family") else "(any)"
			var o := OptionButton.new()
			if kind != "family":
				o.add_item(blank + (" %s" % inherited if inherited != null and not is_family else ""))
			for c in choices:
				o.add_item(c)
			var shown: String = value if value != null else (current if kind == "family" else "")
			o.select(maxi(0, choices.find(shown) + (0 if kind == "family" else 1)) if shown != "" else 0)
			o.item_selected.connect(func(i: int):
				if not _filling:
					var picked: String = o.get_item_text(i)
					_set_value(key, null if i == 0 and kind != "family" else (picked if not (kind == "family" and picked == current) else null)))
			row.add_child(o)
		_:
			var t := LineEdit.new()
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.text = _format(value, kind) if value != null else ""
			var from_family := "family: " if CHANGES_OF.has(key) else ""
			t.placeholder_text = from_family + _format(inherited, kind) if inherited != null else \
				{"list": "e.g. a, b (comma-separated)", "stats": "e.g. str: 2, agi: 3",
				"ratio": "male: 50, female: 50 (the default)", "line": "e.g. sword: Gallant, spear: Jouster"}.get(kind, "")
			var apply := func(text: String) -> void:
				var parsed: Variant = _parse(text, kind)
				if parsed is String and parsed.begins_with("!"):
					_status.text = parsed.substr(1)
				else:
					_set_value(key, parsed)
			t.text_submitted.connect(apply)
			t.focus_exited.connect(func(): apply.call(t.text))
			row.add_child(t)


## `entry`'s value at `key` ("riders.tier": inside riders), or null.
static func _value(entry: Dictionary, key: String) -> Variant:
	if key.contains("."):
		return entry.get(key.get_slice(".", 0), {}).get(key.get_slice(".", 1))
	return entry.get(key)


static func _format(value: Variant, kind: String) -> String:
	match kind:
		"list":
			return ", ".join(value.map(func(v): return str(v)))
		"stats", "ratio", "line":
			return ", ".join(value.keys().map(func(k): return "%s: %s" % [k, value[k]]))
	return str(value)


## `text` as a value of `kind`: null when empty; "!message" when it doesn't read.
static func _parse(text: String, kind: String) -> Variant:
	text = text.strip_edges()
	if text == "":
		return null
	match kind:
		"list":
			return Array(text.split(",")).map(func(s: String) -> String: return s.strip_edges()).filter(
				func(s: String) -> bool: return s != "")
		"int":
			return int(text) if text.is_valid_int() else "!Type a whole number."
		"float":
			return float(text) if text.is_valid_float() else "!Type a number."
		"stats", "ratio", "line":
			var result := {}
			for part in text.split(","):
				var bits := part.split(":", true, 1)
				if bits.size() != 2:
					return "!Type pairs like \"%s\"." % ("sword: Gallant" if kind == "line" else "str: 2")
				var k := bits[0].strip_edges()
				var v := bits[1].strip_edges()
				if kind == "line":
					result[k] = v
				elif v.is_valid_int():
					result[k] = int(v)
				else:
					return "!%s needs a whole number." % k
			return result
	return text


## A merged species, as the game loads it.
static func _summary(m: Dictionary) -> String:
	if m.is_empty():
		return "(its family doesn't exist)"
	var lines := PackedStringArray([
		"%s, MOV %s, EXP x%s" % [m.get("move", "?"), m.get("mov", "?"), m.get("exp_rate", "?")],
		"Tags: %s   Skills: %s" % [", ".join(m.get("tags", [])), ", ".join(m.get("skills", []))],
		"Base: %s" % _format(m.get("base", {}), "stats"),
		"Growths: %s" % _format(m.get("growths", {}), "stats"),
		"Caps: %s (others: the campaign's mount cap, %d by default%s)" % [_format(m.get("caps", {}), "stats"),
			Mounts.DEFAULT_CAP, "" if m.get("cap_change", {}).is_empty() else ", changed by " + _format(m.cap_change, "stats")],
		"Line: %s" % _format(m.get("line", {}), "line"),
		"Riders: %s" % _format(m.get("riders", {}), "line"),
		"Gender ratio: %s" % _format(m.get("gender_ratio", Races.DEFAULT_GENDER_RATIO), "ratio"),
	])
	return "\n".join(lines)


func _refresh_problems() -> void:
	var problems := db.problems()
	_problems.clear()
	if problems.is_empty():
		_problems.append_text("[color=#8c8]No problems.[/color]")
	for p in problems:
		_problems.append_text("[color=#e88]%s[/color]\n" % p)


# --- Changing ---------------------------------------------------------------------------

func _set_value(key: String, value: Variant) -> void:
	if _filling or current == "":
		return
	var entry := db.get_family(current) if is_family else db.get_species(current)
	if key.contains("."):
		var outer := key.get_slice(".", 0)
		var inner: Dictionary = entry.get(outer, {}).duplicate()
		if value == null:
			inner.erase(key.get_slice(".", 1))
		else:
			inner[key.get_slice(".", 1)] = value
		db.set_field(is_family, current, outer, inner)
	else:
		db.set_field(is_family, current, key, value)
	_after_change.call_deferred()


func _after_change() -> void:
	if not (db.families if is_family else db.species).has_section(current):
		current = db.family_ids()[0]
		is_family = true
	_fill_list()
	_fill_form()
	dirty_changed.emit()


func save() -> void:
	var err := db.save()
	_status.text = "Saved the mount files." if err == OK else "Couldn't save the mount files (error %d)." % err
	dirty_changed.emit()


func _new_family() -> void:
	_ask_name("New family", "Name of the new family (a plain variant with its name comes with it):", "", func(id: String):
		var problem := db.create_family(id)
		_status.text = problem if problem != "" else "Added %s: not saved yet." % id
		if problem == "":
			current = id
			is_family = true
		_after_change())


func _new_species() -> void:
	var family := current if is_family else db.family_of(current)
	_ask_name("New variant of %s" % family, "Name of the new variant:", "", func(id: String):
		var problem := db.create_species(id, family, "" if is_family else current)
		_status.text = problem if problem != "" else "Added %s: not saved yet." % id
		if problem == "":
			current = id
			is_family = false
		_after_change())


func _duplicate_species() -> void:
	if is_family:
		_status.text = "Pick a variant to duplicate."
		return
	var from := current
	_ask_name("Duplicate %s" % from, "Name of the copy:", from + " 2", func(id: String):
		var problem := db.duplicate_species(from, id)
		_status.text = problem if problem != "" else "Copied %s to %s: not saved yet." % [from, id]
		if problem == "":
			current = id
		_after_change())


func _delete() -> void:
	var id := current
	var family := is_family
	var refs := db.references(id, family)
	if not refs.is_empty():
		_show("Can't delete %s" % id, "Still used by:\n" + "\n".join(refs))
		return
	_ask("Delete %s?" % id, "This saves the mount files right away.", func():
		db.delete(id, family)
		_status.text = "Deleted %s." % id
		_after_change())


func _move(by: int) -> void:
	db.move(is_family, current, by)
	_after_change()


func _rename() -> void:
	var old := current
	var family := is_family
	var kind := "family" if family else "species"
	_ask_name("Rename %s" % old, "New name. Every data file that uses this %s changes now, and unsaved changes are saved too." % kind,
		old, func(new: String):
			if new == old:
				return
			var plan := db.rename(old, new, family, true)
			if not plan.errors.is_empty():
				_show("Can't rename %s" % old, "\n".join(plan.errors))
				return
			var files: Array = plan.texts.keys().map(func(p: String) -> String: return "  " + p.trim_prefix("res://"))
			var text := "Changes:\n%s\n  locale/messages.pot\n" % "\n".join(files)
			if not plan.mentions.is_empty():
				text += "\nStill mentions %s (code, tests, docs, events: not changed):\n  %s" % [old, "\n  ".join(plan.mentions)]
			_ask("Rename %s to %s?" % [old, new], text, func():
				var result := db.rename(old, new, family)
				var report := "Renamed %s to %s in:\n  %s" % [old, new, "\n  ".join(result.changed)]
				if not result.warnings.is_empty():
					report += "\n\nWarnings:\n  " + "\n  ".join(result.warnings)
				if not result.mentions.is_empty():
					report += "\n\nStill mentions %s (fix by hand):\n  %s" % [old, "\n  ".join(result.mentions)]
				_status.text = "Renamed %s to %s." % [old, new] if result.errors.is_empty() else "\n".join(result.errors)
				current = new
				_after_change()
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
