class_name RampMerger
extends RefCounted
## Merges shades of the map sprites' ramps, for the ramp tool (tools/ramp_tool.tscn;
## design: docs/map_sprites.md). Merging a shade into another repaints the sheets' pixels
## of it with the other, takes its color out of the palette, and drops it from its role's
## keys (data/map_sprites.cfg) and from every ramp of that role (data/map_sprite_ramps.cfg).
## Everything is backed up first; nothing is written if anything is wrong.
##
## Merges are {role: {shade: shade it goes into}} (shades as numbers, 0 darkest).

const ROLES_FILE := "res://data/map_sprites.cfg"
const RAMPS_FILE := "res://data/map_sprite_ramps.cfg"


## Each merged shade's final shade (following chains: 3 into 2 into 1 is 3 into 1), or
## {"error"} for a cycle or a shade the role doesn't have.
static func resolve(merges: Dictionary, roles := MapSprites.ROLES) -> Dictionary:
	var result := {}
	for role: String in merges:
		if not roles.has(role):
			return {"error": "no role " + role}
		var count: int = roles[role]["keys"].size()
		result[role] = {}
		for from: int in merges[role]:
			var to: int = from
			var seen := [from]
			while merges[role].has(to):
				to = merges[role][to]
				if seen.has(to):
					return {"error": "%s: shades merge into each other" % role}
				seen.append(to)
			if from < 0 or from >= count or to < 0 or to >= count:
				return {"error": "%s has no shade %d" % [role, maxi(from, to)]}
			result[role][from] = to
	return result


## The roles after `merges` (resolved): {role: {"keys": [...]}}, in the data's order.
static func merged_roles(merges: Dictionary, roles := MapSprites.ROLES) -> Dictionary:
	var result := {}
	for role: String in roles:
		var keys: Array = roles[role]["keys"]
		var dropped: Dictionary = merges.get(role, {})
		var kept := []
		for shade in keys.size():
			if not dropped.has(shade):
				kept.append(keys[shade])
		result[role] = {"keys": kept}
	return result


## How many pixels of each key color the sheets have (hex -> count), over every frame of
## the layers that don't start with "_".
static func usage(sheets := sheet_paths()) -> Dictionary:
	var counts := {}
	for path: String in sheets:
		var sheet := AseSheet.open(path)
		if not sheet.error.is_empty():
			continue
		var used := sheet.usage()
		for i: int in used:
			var hex := sheet.colors[i].to_html(false)
			counts[hex] = counts.get(hex, 0) + used[i]
	return counts


static func sheet_paths() -> Array:
	return MapSpriteExporter.sheet_files().map(func(f): return MapSpriteExporter.ART_DIR + f)


## Applies `merges` to the sheets and the data files, after backing them all up in
## `backup_dir`. Returns {"backups": [paths]} or {"error"} (then nothing is written).
static func apply(merges: Dictionary, sheets := sheet_paths(), roles_file := ROLES_FILE, ramps_file := RAMPS_FILE,
		backup_dir := MapSpriteBaker.BACKUP_DIR) -> Dictionary:
	var resolved := resolve(merges)
	if resolved.has("error"):
		return resolved
	var roles := MapSprites.ROLES
	var new_roles := merged_roles(resolved)
	# The sheets, edited in memory.
	var edited := {}
	for path: String in sheets:
		var sheet := AseSheet.open(path)
		if not sheet.error.is_empty():
			return {"error": "%s: %s" % [path.get_file(), sheet.error]}
		var index_of := {}
		for i in sheet.colors.size():
			index_of[sheet.colors[i].to_html(false)] = i
		var remap := {}
		for role: String in resolved:
			var keys: Array = roles[role]["keys"]
			for from: int in resolved[role]:
				var from_hex := String(keys[from]).to_lower()
				var to_hex := String(keys[resolved[role][from]]).to_lower()
				if not index_of.has(from_hex):
					continue
				if not index_of.has(to_hex):
					return {"error": "%s: %s %d (#%s) isn't in the palette" % [path.get_file(), role, resolved[role][from], to_hex]}
				remap[index_of[from_hex]] = index_of[to_hex]
		sheet.remap_pixels(remap)
		sheet.remove_colors(remap.keys())
		MapSpriteLegend.name_colors(sheet, new_roles)
		if sheet.layer_index(MapSpriteLegend.LAYER_NAME) >= 0:
			var problem := MapSpriteLegend.redraw(sheet, new_roles)
			if problem != "":
				return {"error": "%s: %s" % [path.get_file(), problem]}
		edited[path] = sheet
	# The data, edited as text so comments and layout stay.
	var roles_text := FileAccess.get_file_as_string(roles_file)
	var ramps_text := FileAccess.get_file_as_string(ramps_file)
	for role: String in resolved:
		roles_text = _rewrite_keys(roles_text, role, new_roles[role]["keys"])
		ramps_text = _rewrite_ramps(ramps_text, role, resolved[role].keys())
	return _write_all(edited, roles_file, roles_text, ramps_file, ramps_text, sheets, backup_dir)


## Adds a lightest shade to roles: `additions` is {role: {"key": hex, "ramps": {ramp:
## hex}}}, the new key and, for a role with ramps (data/map_sprite_ramps.cfg), the color
## each of them gets (every ramp of the role needs one). The key joins every sheet's
## palette, named, and the legends are redrawn; no pixel changes. Backed up like apply().
## Returns {"backups"} or {"error"} (then nothing is written).
static func add_shades(additions: Dictionary, sheets := sheet_paths(), roles_file := ROLES_FILE, ramps_file := RAMPS_FILE,
		backup_dir := MapSpriteBaker.BACKUP_DIR) -> Dictionary:
	var roles := MapSprites.ROLES
	var taken := {}
	for role: String in roles:
		for k in roles[role]["keys"]:
			taken[String(k).to_lower()] = role
	var new_roles := {}
	for role: String in roles:
		new_roles[role] = {"keys": Array(roles[role]["keys"]).duplicate()}
	for role: String in additions:
		if not roles.has(role):
			return {"error": "no role " + role}
		var key := String(additions[role].get("key", "")).to_lower()
		if not Color.html_is_valid(key) or key.length() != 6:
			return {"error": "%s: %s isn't a color" % [role, key]}
		if taken.has(key):
			return {"error": "%s: #%s is already %s's key" % [role, key, taken[key]]}
		taken[key] = role
		new_roles[role]["keys"].append(key)
		var given: Dictionary = additions[role].get("ramps", {})
		for ramp: String in MapSprites.RAMPS.get(role, {}):
			if not given.has(ramp):
				return {"error": "%s: no new color for its %s ramp" % [role, ramp]}
	var edited := {}
	for path: String in sheets:
		var sheet := AseSheet.open(path)
		if not sheet.error.is_empty():
			return {"error": "%s: %s" % [path.get_file(), sheet.error]}
		for role: String in additions:
			if sheet.colors.size() >= 256:
				return {"error": "%s: the palette is full" % path.get_file()}
			sheet.colors.append(Color(additions[role].key))
			sheet.names.append("")
		MapSpriteLegend.name_colors(sheet, new_roles)
		if sheet.layer_index(MapSpriteLegend.LAYER_NAME) >= 0:
			var problem := MapSpriteLegend.redraw(sheet, new_roles)
			if problem != "":
				return {"error": "%s: %s" % [path.get_file(), problem]}
		edited[path] = sheet
	var roles_text := FileAccess.get_file_as_string(roles_file)
	var ramps_text := FileAccess.get_file_as_string(ramps_file)
	for role: String in additions:
		roles_text = _rewrite_keys(roles_text, role, new_roles[role]["keys"])
		ramps_text = _append_to_ramps(ramps_text, role, additions[role].get("ramps", {}))
	return _write_all(edited, roles_file, roles_text, ramps_file, ramps_text, sheets, backup_dir)


## Backs up the sheets and both data files, then writes them. {"backups"} or {"error"}.
static func _write_all(edited: Dictionary, roles_file: String, roles_text: String, ramps_file: String, ramps_text: String,
		sheets: Array, backup_dir: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(backup_dir))
	var backups := []
	for path: String in sheets + [roles_file, ramps_file]:
		var backup := _backup_path(path, backup_dir)
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup)) != OK:
			return {"error": "couldn't back up %s (nothing was written)" % path.get_file()}
		backups.append(backup)
	for path: String in edited:
		if edited[path].save(path) != OK:
			return {"error": "couldn't write %s (backups: %s)" % [path, backup_dir]}
	for pair in [[roles_file, roles_text], [ramps_file, ramps_text]]:
		var f := FileAccess.open(pair[0], FileAccess.WRITE)
		if f == null:
			return {"error": "couldn't write %s (backups: %s)" % [pair[0], backup_dir]}
		f.store_string(pair[1])
		f.close()
	return {"backups": backups}


## `text` (data/map_sprite_ramps.cfg) with a color added to the end of each ramp in
## `role`'s section: `colors` is {ramp: hex}.
static func _append_to_ramps(text: String, role: String, colors: Dictionary) -> String:
	var lines := text.split("\n")
	var inside := false
	for i in lines.size():
		var line := lines[i]
		if line.begins_with("["):
			inside = line.strip_edges() == "[%s]" % role
		elif inside and not line.begins_with(";") and line.contains("="):
			var key := line.get_slice("=", 0)
			var value: Variant = str_to_var(line.substr(key.length() + 1))
			if value is Array and colors.has(key):
				var all: Array = value.map(func(c): return '"%s"' % c)
				all.append('"%s"' % String(colors[key]).to_lower())
				lines[i] = "%s=[%s]" % [key, ", ".join(all)]
	return "\n".join(lines)


## `text` (data/map_sprites.cfg) with `role`'s keys replaced by `keys`.
static func _rewrite_keys(text: String, role: String, keys: Array) -> String:
	var re := RegEx.create_from_string('(?m)^(%s=\\{"keys": \\[)[^\\]]*(\\])' % role)
	return re.sub(text, "${1}%s${2}" % ", ".join(keys.map(func(k): return '"%s"' % k)))


## `text` (data/map_sprite_ramps.cfg) with the `drop` shades taken out of every ramp in
## `role`'s section.
static func _rewrite_ramps(text: String, role: String, drop: Array) -> String:
	var lines := text.split("\n")
	var inside := false
	for i in lines.size():
		var line := lines[i]
		if line.begins_with("["):
			inside = line.strip_edges() == "[%s]" % role
		elif inside and not line.begins_with(";") and line.contains("="):
			var key := line.get_slice("=", 0)
			var value: Variant = str_to_var(line.substr(key.length() + 1))
			if value is Array:
				var kept := []
				for shade in value.size():
					if not drop.has(shade):
						kept.append('"%s"' % value[shade])
				lines[i] = "%s=[%s]" % [key, ", ".join(kept)]
	return "\n".join(lines)


## A new backup's path for `path` in `backup_dir`: named by the time, never reusing one.
static func _backup_path(path: String, backup_dir: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	var base := "%s_%s" % [path.get_file().get_basename(), stamp]
	var backup := backup_dir.path_join("%s.%s" % [base, path.get_extension()])
	var n := 2
	while FileAccess.file_exists(backup):
		backup = backup_dir.path_join("%s_%d.%s" % [base, n, path.get_extension()])
		n += 1
	return backup
