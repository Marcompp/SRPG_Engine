extends SceneTree
## Writes docs/class_roster.md: every class as the data has it (classes.cfg,
## promotion_bonuses.cfg, class_stats.cfg, the mount lines and skills.cfg), so the
## design notes in docs/classes.md don't have to repeat it. Run from the project folder:
##   godot --headless --path . --script res://tools/class_roster.gd
## The file is generated: edit the data, then run this again.

const OUT := "res://docs/class_roster.md"
const CAP_ORDER: Array[String] = ["hp", "mp", "str", "int", "dex", "agi", "lck", "def"]
## Icons that stand for a weapon type, for the icon check.
const ICON_WEAPON := {"sword": "sword", "dagger": "sword", "spear": "spear", "axe": "axe",
	"bow": "bow", "magic": "staff", "heal": "staff"}
## Rider used to check who may ride what (race and gender rules aside, reported apart).
const RIDER_RACE := "Human"

var lines: Array[String] = []
var used_skills := {}  # skill -> ["Class (innate)", "Class (Lv 10)"...]


func _initialize() -> void:
	_header()
	_foot()
	_mounted()
	_other()
	_promotions()
	_riders()
	_skills()
	_notes()
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("Wrote %s (%d classes)" % [OUT.trim_prefix("res://"), Classes.DATA.size()])
	quit(0)


# --- Grouping ------------------------------------------------------------------------

func _ids(filter: Callable) -> Array:
	return Classes.DATA.keys().filter(filter)


func _is_other(c: String) -> bool:
	var d: Dictionary = Classes.DATA[c]
	return d.get("creature", false) or d.has("abilities") or d.get("move", "") == "spirit"


func _is_foot(c: String) -> bool:
	return not Classes.is_mounted(c) and not _is_other(c)


## Mount families whose line leads to `c`, directly or through a tier 1 class.
func _families_of(c: String) -> Array:
	var result: Array = []
	for sp: String in Mounts.SPECIES:
		for target: String in Mounts.SPECIES[sp].get("line", {}).values():
			if target == c or Classes.promotions(target).has(c):
				var f := Mounts.family(sp)
				if not result.has(f):
					result.append(f)
	return result


# --- Formatting ----------------------------------------------------------------------

func _list(a: Array) -> String:
	return ", ".join(a) if not a.is_empty() else "–"


func _caps(c: String) -> String:
	var caps: Dictionary = Classes.DATA[c].get("caps", {})
	var parts: Array = []
	for s in CAP_ORDER:
		if caps.has(s):
			parts.append("%s %d" % [s.to_upper(), caps[s]])
	return _list(parts)


func _bonus(c: String) -> String:
	var b := Classes.promotion_bonus(c)
	var parts: Array = []
	for s in CAP_ORDER:
		if b.get(s, 0):
			parts.append("%s +%d" % [s.to_upper(), b[s]])
	return ", ".join(parts) + ("" if Classes.PROMOTION_BONUS.has(c) else " *(default)*")


func _learned(c: String) -> String:
	var learn: Dictionary = Classes.DATA[c].get("learn", {})
	var levels := learn.keys()
	levels.sort()
	return _list(levels.map(func(lv: int) -> String: return "Lv %d %s" % [lv, learn[lv]]))


## Move type and tags, and MOV when the class sets it (mounted classes don't: the
## mount decides).
func _move(c: String) -> String:
	var d: Dictionary = Classes.DATA[c]
	var mov: String = " %d" % d.mov if d.has("mov") else ""
	return d.get("move", "foot") + mov + "".join(d.get("tags", []).map(func(t: String) -> String: return ", " + t))


func _note_skills(c: String) -> void:
	var d: Dictionary = Classes.DATA[c]
	for s: String in d.get("skills", []):
		used_skills.get_or_add(s, []).append("%s (innate)" % c)
	for lv: int in d.get("learn", {}):
		used_skills.get_or_add(d.learn[lv], []).append("%s (Lv %d)" % [c, lv])


func _table(ids: Array, last_header: String, last: Callable, bonus := false) -> void:
	var head := "| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) |"
	var rule := "|---|---|---|---|---|---|"
	if bonus:
		head += " Promotion bonus |"
		rule += "---|"
	lines.append(head + " %s |" % last_header)
	lines.append(rule + "---|")
	for c: String in ids:
		var d: Dictionary = Classes.DATA[c]
		_note_skills(c)
		var row := "| %s | %s | %s | %s | %s | %s |" % [c, _list(d.get("weapons", [])), _move(c),
			_list(d.get("skills", [])), _learned(c), _caps(c)]
		if bonus:
			row += " %s |" % _bonus(c)
		lines.append(row + " %s |" % last.call(c))
	lines.append("")


# --- Sections ------------------------------------------------------------------------

func _header() -> void:
	lines.append_array([
		"# Class roster (generated)",
		"",
		"Generated from the data by `tools/class_roster.gd`; don't edit by hand. Run",
		"`godot --headless --path . --script res://tools/class_roster.gd` after changing",
		"classes, promotion bonuses, mount lines or skills. Design intent lives in",
		"[classes.md](classes.md).",
		"",
		"Caps list only what differs from 20 (GBA-style campaigns; uniform-cap campaigns",
		"ignore them). Default promotion bonus: %s." % _bonus("").trim_suffix(" *(default)*"),
		"",
		"MOV is the class's (%d where none is listed); mounted classes take the mount's," % Classes.DEFAULT_MOV,
		"creatures their species'. A unit that moves more or less does it by a skill.",
		""])


func _foot() -> void:
	var foot := func(c: String) -> bool: return _is_foot(c)
	lines.append("## Foot classes\n")
	lines.append("### Tier 1\n")
	_table(_ids(func(c): return foot.call(c) and Classes.tier(c) == "tier1"),
		"Promotes to", func(c): return _ordered(Classes.promotions(c)))
	lines.append("### Tier 2\n")
	_table(_ids(func(c): return foot.call(c) and Classes.tier(c) == "tier2"),
		"Promotes from (slot)", _parents, true)
	lines.append("### Special (no promotion)\n")
	_table(_ids(func(c): return foot.call(c) and Classes.tier(c) == "special"),
		"Rides as", _rides_as)
	lines.append("### Trainees (tier 0)\n")
	_table(_ids(func(c): return Classes.tier(c) == "trainee"),
		"Promotes to / skips to", func(c): return "%s / %s" % [
			_ordered(Classes.promotions(c)), _ordered(Classes.DATA[c].get("skips_to", []))])


## An ordered promotion list with slot numbers; slots past the default 2 are marked,
## since only a campaign with more promotion_branches offers them.
func _ordered(list: Array) -> String:
	if list.is_empty():
		return "–"
	var parts: Array = []
	for i in list.size():
		parts.append(("%d. %s" if i < 2 else "*%d. %s*") % [i + 1, list[i]])
	return ", ".join(parts)


## The tier 1 (or trainee) classes that promote into `c`, each with its slot there.
func _parents(c: String) -> String:
	var b := Classes.bases_of(c)
	return _list(b.map(func(p): return "%s (%d)" % [p, Classes.promotions(p).find(c) + 1]))


func _mounted() -> void:
	lines.append("## Mounted classes\n")
	var done := {}
	for f: String in Mounts.FAMILIES:
		var ids := _ids(func(c): return Classes.is_mounted(c) and _families_of(c).has(f))
		if ids.is_empty():
			continue
		var line: Dictionary = Mounts.FAMILIES[f].get("line", {})
		lines.append("### %s\n" % f)
		lines.append("Line: " + _list(line.keys().map(func(w): return "%s → %s" % [w, line[w]])) + ".")
		for sp: String in Mounts.SPECIES:
			if sp != f and Mounts.family(sp) == f and Mounts.SPECIES[sp].get("line", line) != line:
				var l: Dictionary = Mounts.SPECIES[sp].line
				lines.append("%s (variant): %s." % [sp, _list(l.keys().map(func(w): return "%s → %s" % [w, l[w]]))])
		lines.append("Riders: %s. Mount skills: %s.\n" % [_riders_rule(f), _list(Mounts.FAMILIES[f].get("skills", []))])
		var tier1 := ids.filter(func(c): return not Classes.DATA[c].get("promoted", false))
		var tier2 := ids.filter(func(c): return Classes.DATA[c].get("promoted", false) and not done.has(c))
		if not tier1.is_empty():
			_table(tier1, "Promotes to", func(c): return _list(Classes.promotions(c)))
		if not tier2.is_empty():
			_table(tier2, "Promotes from", func(c):
				var b := Classes.bases_of(c)
				return _list(b) if not b.is_empty() else "*(promoted riders only)*", true)
		for c in ids:
			done[c] = true


## A species standing for family `f`: itself, or its first variant.
func _rep(f: String) -> String:
	if Mounts.SPECIES.has(f):
		return f
	for sp: String in Mounts.SPECIES:
		if Mounts.family(sp) == f:
			return sp
	return f


func _riders_rule(f: String) -> String:
	var r: Dictionary = Mounts.species_data(_rep(f)).riders
	var parts: Array = []
	if r.has("tier"):
		parts.append("%s only" % r.tier)
	if r.has("gender"):
		parts.append(" or ".join(r.gender) + " only")
	if r.has("require_tags"):
		parts.append("needs " + ", ".join(r.require_tags))
	parts.append("refuses " + _list(r.get("refuse_tags", [])))
	return "; ".join(parts)


func _other() -> void:
	lines.append("## Other classes\n")
	_table(_ids(_is_other), "Notes", func(c):
		var d: Dictionary = Classes.DATA[c]
		var n: Array = []
		if d.get("creature", false):
			n.append("creature")
		n.append_array(d.get("abilities", []))
		return _list(n))


func _promotions() -> void:
	lines.append("## Promotion graph\n")
	lines.append("Tier 2 classes by number of tier 1 parents that list them in their first two")
	lines.append("slots (what a default campaign offers; mounted trees offer every slot), later")
	lines.append("slots in brackets:\n")
	var by_count := {}
	for c: String in _ids(func(c): return Classes.tier(c) == "tier2"):
		var bases := Classes.bases_of(c)
		# Mounted trees offer every class whatever the count (Classes.offered_promotions).
		var early := bases.filter(func(p): return Classes.is_mounted(p) or Classes.promotions(p).find(c) < 2).size()
		var late := bases.size() - early
		by_count.get_or_add(early, []).append(c + (" (+%d)" % late if late > 0 else ""))
	var counts := by_count.keys()
	counts.sort()
	for n: int in counts:
		lines.append("- **%d:** %s" % [n, ", ".join(by_count[n])])
	lines.append("\nTrainee skips, and whether one of the trainee's tier 1 classes promotes there:\n")
	lines.append("| Trainee | Skips to | Through its tier 1 |")
	lines.append("|---|---|---|")
	for c: String in _ids(func(c): return Classes.tier(c) == "trainee"):
		for s: String in Classes.DATA[c].get("skips_to", []):
			var via := Classes.promotions(c).filter(func(t): return Classes.promotions(t).has(s))
			lines.append("| %s | %s | %s |" % [c, s, _list(via) if not via.is_empty() else "no"])
	lines.append("")


## Species with different riding rules: one per family, plus variants whose line or
## rider rules (gender aside) differ. {label: species}.
func _species() -> Dictionary:
	var result := {}
	var seen := {}
	for sp: String in Mounts.SPECIES:
		var d := Mounts.species_data(sp)
		var riders: Dictionary = d.riders.duplicate()
		riders.erase("gender")
		var key := [Mounts.family(sp), d.get("line", {}), riders]
		if seen.has(key):
			continue
		seen[key] = true
		result[sp] = key
	# Name a family by itself when it has one set of rules, else by species.
	var per_family := {}
	for sp: String in result:
		per_family[result[sp][0]] = per_family.get(result[sp][0], 0) + 1
	var labelled := {}
	for sp: String in result:
		var f: String = result[sp][0]
		labelled[f if per_family[f] == 1 else sp] = sp
	return labelled


## What a unit in tier 1 or special class `c`, or promoted into foot class `promoted`
## (from `c`), could ride `sp` as; [] if it can't.
func _ride(c: String, sp: String, promoted := "") -> Array:
	var branches := {"foot": promoted} if promoted != "" else {}
	var options := Classes.mount_options(c, branches, {}, sp)
	var genders: Array = Mounts.species_data(sp).riders.get("gender", ["male"])
	var problem := Mounts.ride_problem({"class": c, "race": RIDER_RACE, "gender": genders[0],
		"tags": Mounts.rider_tags(promoted if promoted != "" else c, RIDER_RACE),
		"promoted": promoted != "", "options": options}, sp)
	return options if problem == "" else []


func _rides_as(c: String) -> String:
	var parts: Array = []
	var species := _species()
	for label: String in species:
		var o := _ride(c, species[label])
		if not o.is_empty():
			parts.append("%s: %s" % [label, ", ".join(o)])
	return _list(parts)


func _riders() -> void:
	lines.append("## Who rides what\n")
	lines.append("Tier 1 and special foot classes, as a %s rider (gender rules are listed per" % RIDER_RACE)
	lines.append("family above, not applied here). Species listed: the families, and variants with")
	lines.append("their own line or rider rules.\n")
	lines.append("| Class | Rides as |")
	lines.append("|---|---|")
	for c: String in _ids(func(c): return _is_foot(c) and Classes.tier(c) in ["tier1", "special"]):
		lines.append("| %s | %s |" % [c, _rides_as(c)])
	lines.append("\nMounts for promoted riders only, and the promoted foot classes that can ride them")
	lines.append("(through any tier 1 class that leads there):\n")
	var species := _species()
	for label: String in species:
		var sp: String = species[label]
		if Mounts.species_data(sp).riders.get("tier", "") != "promoted":
			continue
		var who: Array = []
		for c: String in _ids(func(c): return _is_foot(c) and Classes.tier(c) == "tier2"):
			for base: String in Classes.bases_of(c):
				if not _ride(base, sp, c).is_empty():
					who.append(c)
					break
		var line: Dictionary = Mounts.SPECIES[sp].get("line", {})
		lines.append("- **%s** (%s): %s" % [label, _list(line.values()), _list(who)])
	lines.append("")


func _skills() -> void:
	lines.append("## Class skills\n")
	lines.append("| Skill | Description | Where |")
	lines.append("|---|---|---|")
	var names := used_skills.keys()
	names.sort()
	for s: String in names:
		var desc: String = Skills.DATA.get(s, {}).get("description", "*(no description)*")
		lines.append("| %s | %s | %s |" % [s, desc.replace("|", "\\|").replace("\n", " "), ", ".join(used_skills[s])])
	lines.append("")


func _notes() -> void:
	lines.append("## Data notes\n")
	lines.append("Facts the tables above make easy to miss. Not judgments: some are intended.\n")
	var notes: Array = []
	for c: String in Classes.DATA:
		var d: Dictionary = Classes.DATA[c]
		if Classes.tier(c) == "tier2" and Classes.bases_of(c).is_empty():
			notes.append("%s: no class promotes into it%s." % [c,
				" (a promoted-only mount line names it)" if Classes.is_mounted(c) else ""])
		if Classes.tier(c) in ["tier2", "special"] and not _is_other(c) and not d.get("learn", {}).has(20):
			notes.append("%s: no Lv 20 skill." % c)
		var icon_weapon: String = ICON_WEAPON.get(d.get("icon", ""), "")
		if icon_weapon != "" and not d.get("weapons", []).has(icon_weapon):
			notes.append("%s: icon \"%s\", but it doesn't wield %s (%s)." % [c, d.icon, icon_weapon, _list(d.get("weapons", []))])
		if (Classes.tier(c) == "special" or d.get("rides", true) == false) and _is_foot(c) and _rides_as(c) != "–":
			notes.append("%s: can ride (%s); class skills come from the mounted class while it does." % [c, _rides_as(c)])
	notes.append("Old ids that saves still map to new classes (renames.cfg), so reusing one as a new class changes what old saves load as: %s." % ", ".join(Classes.RENAMED.keys()))
	for p in ClassDatabase.new().problems():
		notes.append("Database check: " + p)
	for n in notes:
		lines.append("- " + n)
