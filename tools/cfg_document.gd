class_name CfgDocument
extends RefCounted
## A data file (format: docs/data.md) edited in place, for the database editor:
## ConfigFile would drop the file's comments and reflow its values on saving. Keys
## nobody changes keep their text as written; a changed key is written on one line
## (format()). Comments and blank lines before a section belong to it; those inside a
## section belong to the key after them.

## Each section: {"name", "lead": its comment and blank lines, "keys": [{"key",
## "text": its value as written, "lead": the lines before it}]}. The first one,
## named "", is the top of the file (keys outside any section, as in map files).
var sections: Array[Dictionary] = []
## Lines after the last key.
var footer: PackedStringArray = []
var path := ""
## The file's line ending, kept on writing.
var newline := "\n"


static func open(file_path: String) -> CfgDocument:
	var doc := CfgDocument.new()
	doc.path = file_path
	doc.parse(FileAccess.get_file_as_string(file_path))
	return doc


func parse(source: String) -> void:
	sections = [{"name": "", "lead": PackedStringArray(), "keys": []}]
	var pending := PackedStringArray()
	newline = "\r\n" if source.contains("\r\n") else "\n"
	var lines := source.replace("\r\n", "\n").split("\n")
	if lines.size() > 0 and lines[-1] == "":
		lines.remove_at(lines.size() - 1)
	var header := RegEx.create_from_string("^\\[(.*)\\]\\s*$")
	# Keys can have dots (portrait_rules.cfg's "helms.ase", a rule for a whole file).
	var field := RegEx.create_from_string("^([\\w.]+|\"(?:[^\"\\\\]|\\\\.)*\")\\s*=(.*)$")
	var i := 0
	while i < lines.size():
		var line := lines[i]
		var m := header.search(line)
		if m:
			sections.append({"name": m.get_string(1), "lead": pending, "keys": []})
			pending = PackedStringArray()
		else:
			m = field.search(line)
			if m:
				var text := m.get_string(2)
				# A value goes on while its brackets are open.
				while _depth(text) > 0 and i + 1 < lines.size():
					i += 1
					text += "\n" + lines[i]
				var key := m.get_string(1)
				sections[-1].keys.append({"key": str_to_var(key) if key.begins_with("\"") else key, "text": text,
					"lead": pending, "raw_key": key})
				pending = PackedStringArray()
			else:
				pending.append(line)
		i += 1
	footer = pending


func text() -> String:
	var out := PackedStringArray()
	for s in sections:
		out.append_array(s.lead)
		if s.name != "":
			out.append("[%s]" % s.name)
		for k: Dictionary in s.keys:
			out.append_array(k.lead)
			out.append("%s=%s" % [k.get("raw_key", format_key(k.key)), k.text])
	out.append_array(footer)
	return ("\n".join(out) + "\n").replace("\n", newline)


func save() -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text())
	f.close()
	return OK


# --- Reading and changing -------------------------------------------------------------

## Section names in file order (without the top of the file).
func section_names() -> Array[String]:
	var result: Array[String] = []
	for s in sections.slice(1):
		result.append(s.name)
	return result


## A section's keys as parsed ([{"key", "text", "lead"}...]), to reorder them; [] if none.
func section_keys(name: String) -> Array:
	var i := _find(name)
	return sections[i].keys if i >= 0 else []


func has_section(name: String) -> bool:
	return _find(name) >= 0


## {key: value} of a section, in file order.
func values(name: String) -> Dictionary:
	var result := {}
	var i := _find(name)
	if i >= 0:
		for k: Dictionary in sections[i].keys:
			result[k.key] = str_to_var(k.text)
	return result


func get_value(name: String, key: String, default: Variant = null) -> Variant:
	return values(name).get(key, default)


## Sets a key (written with format()); null removes it. A new key goes after the
## section's others; a missing section is added at the end.
func set_value(name: String, key: String, value: Variant) -> void:
	if not has_section(name):
		add_section(name)
	var keys: Array = sections[_find(name)].keys
	for i in keys.size():
		if keys[i].key == key:
			if value == null:
				keys.remove_at(i)
			elif str_to_var(keys[i].text) != value or typeof(str_to_var(keys[i].text)) != typeof(value):
				keys[i].text = format(value)
				keys[i].erase("raw_key")
			return
	if value != null:
		keys.append({"key": key, "text": format(value), "lead": PackedStringArray()})


## Adds an empty section after `after` (default: at the end), a blank line before it.
func add_section(name: String, after := "") -> void:
	assert(not has_section(name), "section exists: " + name)
	var s := {"name": name, "lead": PackedStringArray([""]) if sections.size() > 1 else PackedStringArray(), "keys": []}
	var at := _find(after)
	if at < 0:
		sections.append(s)
	else:
		sections.insert(at + 1, s)


## Removes a section. A group comment in its lead goes to the next section, unless
## that one starts a group of its own.
func remove_section(name: String) -> void:
	var i := _find(name)
	if i < 0:
		return
	var lead: PackedStringArray = sections[i].lead
	sections.remove_at(i)
	if i < sections.size() and _has_comment(lead) and not _has_comment(sections[i].lead):
		sections[i].lead = lead


func rename_section(name: String, new_name: String) -> void:
	assert(has_section(name) and not has_section(new_name), "can't rename %s to %s" % [name, new_name])
	sections[_find(name)].name = new_name


## Swaps a section with the one `by` places away (-1: up). Lead lines stay where they
## are, so a group comment stays at the top of its group.
func move_section(name: String, by: int) -> void:
	var i := _find(name)
	var to := i + by
	if i < 1 or to < 1 or to >= sections.size():
		return
	var lead_i: PackedStringArray = sections[i].lead
	var lead_to: PackedStringArray = sections[to].lead
	var moved: Dictionary = sections[i]
	sections[i] = sections[to]
	sections[to] = moved
	sections[i].lead = lead_i
	sections[to].lead = lead_to


# --- Formatting -----------------------------------------------------------------------

## A value as one line of GDScript: strings quoted, lists and dictionaries inline.
static func format(value: Variant) -> String:
	if value is Array:
		return "[" + ", ".join(value.map(func(v): return format(v))) + "]"
	if value is Dictionary:
		var parts := PackedStringArray()
		for k in value:
			parts.append("%s: %s" % [format(k), format(value[k])])
		return "{" + ", ".join(parts) + "}"
	return var_to_str(value)


## Keys that aren't plain lowercase names need quotes (ConfigFile drops spaces).
static func format_key(key: String) -> String:
	return key if RegEx.create_from_string("^[a-z0-9_]+$").search(key) else var_to_str(key)


func _find(name: String) -> int:
	for i in range(1, sections.size()):
		if sections[i].name == name:
			return i
	return -1


## How many brackets `text` leaves open (outside strings).
static func _depth(text: String) -> int:
	var depth := 0
	var in_string := false
	var i := 0
	while i < text.length():
		var c := text[i]
		if in_string:
			if c == "\\":
				i += 1
			elif c == "\"":
				in_string = false
		elif c == "\"":
			in_string = true
		elif c in "[{(":
			depth += 1
		elif c in "]})":
			depth -= 1
		elif c == ";":
			break  # a comment after the value
		i += 1
	return depth


static func _has_comment(lines: PackedStringArray) -> bool:
	return Array(lines).any(func(l: String) -> bool: return l.strip_edges().begins_with(";"))
