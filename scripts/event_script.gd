class_name EventScript
extends RefCounted
## Parses a map's event file (events/<map id>.txt) into events. Design: docs/events.md.
##
## An event starts with a header line, then its script, one beat per line:
##
##   # Comments start with "#"; blank lines are ignored.
##   == start ==                       before the first player phase
##   == turn 3 ==                      start of turn 3's player phase
##   == turn 3, enemy ==               start of turn 3's enemy phase (also ally, other, neutral)
##   == turn 3-9 ==                    each of those turns (a range repeats unless "once")
##   == turn 12+ ==                    every turn from 12 on
##   == talk Lord, Thief ==            Lord gets a Talk command next to Thief
##   == talk Iris & Justin ==          either of the two can start it
##   == battle Bandit King ==          before any fight involving the Bandit King
##   == battle Lord, Bandit King ==    before a fight between these two
##   == death Rider ==                 when Rider falls
##   == caught ==                      the objective's "caught_by" side caught the Lord
##   == caught Pell ==                 ...by this unit (played instead of a plain "caught")
##   == area (12, 3)-(14, 5), (20, 1) ==   a unit ends its move on one of these cells
##                                     ("(x, y)-(x, y)" is a rectangle)
##   == area (12, 3)-(14, 5), Lord ==  ...only this unit (or a side: "player", "ally"...)
##   == visit (3, 3) ==                the village there is visited (before its reward)
##   == intro ==                       a chapter's opening, before the prep screen (a
##                                     test map's: before "start"), on a black background
##   == outro ==                       after a won map's end screen, before the next
##                                     chapter, on a black background
##   == victory ==                     the map is won, before the end screen
##   == defeat ==                      the map is lost, before the end screen
##   == flag landbert_dead ==          right after a scene that made this flag condition
##   == flag alarm >= 3 and not calm == true (it was false before); only flags
##   == scene hire_sasori ==           no trigger: plays where a script says "@run hire_sasori"
##   Options after "|": "repeat" (run every time), "if <condition>", "unless
##   <condition>" (see EventCondition: a flag, "gold >= 3000", "alive Klaus"...),
##   "id <name>" (see below):
##   == turn 2 | if bridge_held ==
##   == turn 2 | if alarm >= 3 and not dead Klaus ==
##   == turn 2 | id bridge_taunt ==
##
##   Each event has an id, which saves use to remember what already ran: "id <name>"
##   (letters, digits and "_"), or by default its header text, spaces collapsed, plus
##   "#" and its count among events with that header ("turn 2#1", "turn 2#2"). So
##   editing a file only forgets what ran in events whose header changed.
##
##   Lord: We hold the bridge.         a line of dialogue (unit name or any label)
##   @narrate The river runs high.     text with no speaker
##   @move Bandit King (10, 4)         walk a unit to a cell, the camera following (an
##                                     occupied cell: the nearest free one; no path:
##                                     it walks to the nearest cell it can get to)
##   @move Thief (3, 4) | no camera    ...with the camera staying where it is
##   @place Thief (3, 4)               put a unit there at once (or the nearest free cell)
##   @warp Thief (3, 4)                ...with the warp effect
##   @spawn Raider (12, 3)             add a unit from the level's "event_units"
##   @spawn Raider                     ...on its entry's "cell"
##   @spawn Raider (12, 3) | from (12, 0)   it appears there and walks to its cell
##                                     (an entry's "from" does the same)
##   @spawn group cafe_ambush          every unit in the level's "groups" entry
##   Spawn options after "|": "from (x, y)", "warp" (appears with the warp effect),
##   "announce" (the "Reinforcements!" banner, if anyone arrived), "no camera" (the
##   view stays where it is). A unit that appears where it stands is blocked by a unit
##   on that cell (standing on the stairs stops it); one walking in from elsewhere
##   starts and ends on the nearest free cells. Units walking in from different cells
##   walk together; from the same cell, each starts once the one before has stepped off
##   it, so they stream in together.
##   @guest Landbert                   a unit fights on the player's side for this map
##                                     only (it doesn't join the army)
##   @rest Klaus                       an army unit sits out the chapters after this one
##   @rest Klaus, 2                    until "@unrest Klaus" (or for this many); kept if
##   @unrest Klaus                     the chapter is won
##   @remove Thief                     take a unit off the map
##   @remove Chrysanta | warp          ...with the warp effect
##   @remove Iris | no camera          ...with the camera staying where it is
##   @clear enemy                      take a side off the map (a side by name or
##   @clear group cafe_ambush          color), a group's units, or everyone ("all")...
##   @clear all | except Iris, Justin  ...but these; "| warp" all at once with the effect.
##                                     Army units (and lent ones) taken off stay in the
##                                     army as they are, and come back with @place,
##                                     @warp or @spawn (no event_units entry needed);
##                                     the rest are gone
##   @recruit Thief                    a unit joins the player's side
##   @give Lord, Masterwork Sword          an item for a unit
##   @status Lord, Poison              give a unit a status (see Statuses)...
##   @status Lord, Poison, 5           ...for this many turns (-1: until cured)
##   @cure Lord                        cure a unit's statuses (or "@cure Lord, Poison")
##   @hostile other, player            these two sides fight each other (see Factions;
##   @peace other, enemy               sides by name or color: "purple, blue"); or stop
##   @side Varga, ally                 a unit changes sides (@recruit: joins the player)
##   @face Thief, Lord                 a unit turns toward another (or a cell, "(3, 4)",
##                                     or a way: left, right, up, down) for the scene
##   @camera (10, 4)                   pan the view
##   @camera Elma                      ...to where a unit stands
##   @wait 0.5                         pause, in seconds
##   @flag bridge_held                 set a flag (true; see "if"/"unless")
##   @set alarm = 3                    give a flag a value (a number, "text", true or
##   @set alarm += 1                   false), or add to / take from a number (from 0)
##   @set campaign.ending = "spared"   "campaign." flags last the campaign (if the
##                                     chapter is won)
##   @unset alarm                      clear a flag
##   @if gold >= 3000                  run the lines up to the next @elif, @else or @end
##   @elif alive Klaus                 if the condition holds (see EventCondition);
##   @else                             blocks nest, and indenting them is optional
##   @end
##   @choice Hire him? | Yes | No      a menu; the answer goes into "choice" (cancel
##                                     picks the last option, so make it the safe one)
##   @run hire_sasori                  play a scene here, then carry on
##   @stop                             end the scene here
##   @gold +3000                       add to the army's funds (or "-3000": take away,
##                                     down to 0)
##   @tiles gate_open                  apply the level's "tile_changes" entry
##   @terrain (10, 13)-(11, 13), _     change these cells' terrain (a terrain key from
##                                     data/terrain.cfg)
##   @win                              the map is won (or lost: @lose) once the scene
##   @lose                             ends; the victory (defeat) scene runs first
##   @theme player, siege_theme        a phase's track for the rest of the map (any
##                                     side; "default" for its usual one)
##   @fight Klaus, Chrysanta           a real fight, Klaus attacking (forecast, damage,
##                                     EXP, deaths, weapon uses), wherever they stand
##   @fight Klaus, Chrysanta | Klaus hit, Chrysanta crit 20   a scripted fight: these
##                                     strikes and no others, in order, each a hit, miss
##                                     or crit, and a hit or crit can give its exact
##                                     damage (else the real one); even strikes the rules
##                                     wouldn't allow (a caster striking back)
##   @fight Iris, Bandit | with Lethal Bow   the attacker uses this weapon
##   @enter Iris, far_left             a portrait in a slot (far_left, mid_left, left,
##   @shift Iris, mid_right            right, mid_right, far_right); a speaker with none
##   @exit Iris                        gets left or right on its first line
##   @background tavern                art/backgrounds/tavern.png over the map, until
##   @background off                   "off" or the scene ends
##   @fade out                         fade to black (or back: "@fade in"), over 0.5
##   @fade in, 1.5                     seconds or as many as given; cleared after a scene
##   @shake 1.0                        shake the view, in seconds
##   @stage witch_lair                 another map as a set until "@stage off" or the
##   @stage off                        scene ends: its terrain and objects, this map's
##                                     units put away; @spawn adds its event units and
##                                     groups; what happens there sets off no events, gives
##                                     no EXP and is undone after (flags and gold stay)
##   @cast Klaus (3, 4)                on a stage: a stand-in for a unit of this map or
##                                     the army
##   @banner Reinforcements!           a banner
##   @music tension                    switch to a track (data/sounds.cfg [music]) until
##                                     the next phase starts; "@music stop" for silence
##   @sound item                       a sound effect (data/sounds.cfg [effects])
##
## Each event is {"id", "trigger", "args" (a turn's: [from, to (-1: no end), phase]), "repeat", "if": [conditions], "unless": [conditions],
## "script": [command arrays], "line"}. Commands are arrays: ["say", speaker, text],
## ["narrate", text], ["move", unit, cell, camera follows], ["place", unit, cell],
## ["warp", unit, cell], ["spawn", name, cell or null, options], ["spawn_group", group,
## options] (options: {"from": cell, "warp": true, "announce": true, "no camera": true}), ["remove", unit, warp, follow],
## ["clear", "side" / "group" / "all", side (Unit.Team) / group id / "", [kept names],
## warp], ["guest", unit], ["rest", unit, chapters (-1: until @unrest)], ["unrest", unit],
## ["recruit", unit], ["give", unit, item], ["status", unit, status, turns (0: its
## default)], ["cure", unit, status ("": all)], ["hostile", side, side], ["peace", side,
## side], ["side", unit, side] (sides as Unit.Team), ["face", unit, unit name, cell
## or way], ["camera", cell], ["wait", seconds],
## ["flag", name], ["set", name, "=" / "+=" / "-=", value], ["unset", name],
## ["if", [[condition ("" for @else), [commands]], ...]], ["choice", prompt, [options]],
## ["run", scene id], ["stop"], ["gold", amount], ["tiles", set], ["terrain", [cells],
## key], ["win"], ["lose"], ["theme", side key, track ("": the default)], ["fight",
## attacker, defender, [[unit, "hit" / "miss" / "crit", damage (-1: real)], ...], weapon ("": as
## equipped)], ["enter" / "shift", speaker, slot (DialogueBox.SLOTS index)], ["exit",
## speaker], ["background", name ("": off)], ["fade", "out" / "in", seconds], ["shake",
## seconds], ["stage", map id ("": off)], ["cast", unit, cell], ["banner", text], ["notice", text], ["music", track ("": stop)], ["sound", effect]. A level's "events" entry can
## hold events in that same shape (with "script" written as command arrays) for
## anything the text can't express; one with no "id" gets "events[<index>]".

const TRIGGERS: Array[String] = ["start", "turn", "talk", "battle", "death", "wake", "area", "visit", "victory",
	"defeat", "caught", "flag", "scene", "intro", "outro"]
const COMMANDS: Array[String] = ["say", "narrate", "move", "spawn", "remove", "recruit", "give", "status",
	"cure", "hostile", "peace", "side", "face", "camera", "wait", "flag", "set", "unset", "banner", "notice", "music", "sound",
	"if", "choice", "run", "stop", "place", "warp", "spawn_group", "guest", "rest", "unrest", "gold", "tiles",
	"terrain", "win", "lose", "theme", "fight", "enter", "shift", "exit", "background", "fade", "shake", "stage",
	"cast", "clear"]


## Events in the file at `path`, or [] if there's none. Errors are pushed (and
## returned by parse()).
static func load_file(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var result := parse(FileAccess.get_file_as_string(path))
	for e in result.errors:
		push_error("%s: %s" % [path, e])
	return result.events


## A level's "events" entry, each with an id ("events[<index>]" if it names none).
static func from_data(data_events: Array) -> Array:
	var result := []
	for i in data_events.size():
		var e: Dictionary = data_events[i].duplicate()
		if e.get("id", "") == "":
			e.id = "events[%d]" % i
		for condition in e.get("if", []) + e.get("unless", []):
			var parsed := EventCondition.parse(condition)
			if parsed.error != "":
				push_error("event %s: condition \"%s\": %s" % [e.id, condition, parsed.error])
		result.append(e)
	return result


## Every name `events` look a unit up by: trigger units, speakers (unless not
## `speakers`), command units and conditions' ("alive Klaus"). Some are free labels (a
## speaker with no unit, "@camera" on one that never comes): a check compares them
## against a roster, not the reverse.
static func unit_names(events: Array, speakers := true) -> Array[String]:
	var names: Array[String] = []
	var add := func(n: Variant) -> void:
		if n is String and n != "" and not names.has(n):
			names.append(n)
	var conditions := func(texts: Array) -> void:
		for text: String in texts:
			if text != "":
				for n in _condition_units(EventCondition.parse(text).get("ast", [])):
					add.call(n)
	for e: Dictionary in events:
		match e.trigger:
			"talk", "battle", "death", "wake", "caught":
				for n in e.args:
					add.call(n)
			"area":
				if Factions.from_key(e.args[1]) < 0:
					add.call(e.args[1])
		conditions.call(e.get("if", []) + e.get("unless", []))
		var scripts: Array = [e.script]
		while not scripts.is_empty():
			for c: Array in scripts.pop_back():
				match c[0]:
					"say", "enter", "shift", "exit":
						if speakers:
							add.call(c[1])
					"move", "place", "warp", "remove", "guest", "rest", "unrest", "recruit", "give", "status", "cure", "side", "cast", "camera":
						add.call(c[1])
					"face", "fight":
						add.call(c[1])
						add.call(c[2])
					"clear":
						for n in c[3]:
							add.call(n)
					"if":
						for branch: Array in c[1]:
							conditions.call([branch[0]])
							scripts.append(branch[1])
	return names


## The unit names a parsed condition tests ("alive Klaus", "side Varga == ally").
static func _condition_units(ast: Array) -> Array:
	if ast.is_empty():
		return []
	match ast[0]:
		"or", "and":
			return _condition_units(ast[1]) + _condition_units(ast[2])
		"not":
			return _condition_units(ast[1])
		"side":
			return [ast[1]]
	return [ast[1]] if EventCondition.UNIT_TESTS.has(ast[0]) else []


## {"events": [...], "errors": ["line N: ..."]}. `taken`: ids already in use (events
## added to a map's), which default ids count past and explicit ones can't reuse.
static func parse(text: String, taken: Array = []) -> Dictionary:
	var events := []
	var errors := []
	var current: Dictionary = {}
	var header_counts := {}
	## Line of each id, to report duplicates.
	var ids := {}
	## Open @if blocks: [if command, line]; commands go to the last branch of the top one.
	var blocks := []
	var lines := text.split("\n")
	for i in lines.size():
		var line := lines[i].strip_edges()
		var n := i + 1
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("==") and line.ends_with("=="):
			if not blocks.is_empty():
				errors.append("line %d: @if without @end" % blocks[-1][1])
				blocks = []
			current = _header(line.substr(2, line.length() - 4).strip_edges(), n, errors)
			if current.is_empty():
				continue
			var head: String = current.head
			current.erase("head")
			if current.id == "":
				header_counts[head] = header_counts.get(head, 0) + 1
				current.id = "%s#%d" % [head, header_counts[head]]
				while taken.has(current.id):
					header_counts[head] += 1
					current.id = "%s#%d" % [head, header_counts[head]]
			if ids.has(current.id):
				errors.append("line %d: id \"%s\" already used on line %d" % [n, current.id, ids[current.id]])
			elif taken.has(current.id):
				errors.append("line %d: id \"%s\" already used" % [n, current.id])
			ids[current.id] = n
			events.append(current)
			continue
		if current.is_empty():
			errors.append("line %d: script before any \"== trigger ==\" header" % n)
			continue
		var word := line.get_slice(" ", 0)
		if word in ["@if", "@elif", "@else", "@end"]:
			_block(word, line.substr(word.length()).strip_edges(), blocks, current.script, n, errors)
			continue
		var command := _command(line, n, errors)
		if not command.is_empty():
			var target: Array = blocks[-1][0][1][-1][1] if not blocks.is_empty() else current.script
			target.append(command)
	if not blocks.is_empty():
		errors.append("line %d: @if without @end" % blocks[-1][1])
	# @run names a scene of this file (or one already loaded, see `taken`).
	var scenes := events.filter(func(e): return e.trigger == "scene").map(func(e): return e.id)
	for e in events:
		for scene_id in _runs(e.script):
			if not scenes.has(scene_id) and not taken.has(scene_id):
				errors.append("line %d: @run %s: no \"== scene %s ==\"" % [e.line, scene_id, scene_id])
	return {"events": events, "errors": errors}


## @if / @elif / @else / @end: opens, extends or closes a block (see parse). An @if
## command is ["if", [[condition, commands], ...]]; the condition "" is the @else.
static func _block(word: String, rest: String, blocks: Array, script: Array, n: int, errors: Array) -> void:
	if word in ["@if", "@elif"]:
		var parsed := EventCondition.parse(rest)
		if parsed.error != "":
			errors.append("line %d: %s \"%s\": %s" % [n, word, rest, parsed.error])
			rest = "false"  # keeps the block's shape, so the lines after it parse as usual
	match word:
		"@if":
			var command := ["if", [[rest, []]]]
			var target: Array = blocks[-1][0][1][-1][1] if not blocks.is_empty() else script
			target.append(command)
			blocks.append([command, n])
		"@elif", "@else":
			if blocks.is_empty():
				errors.append("line %d: %s without @if" % [n, word])
			elif blocks[-1][0][1][-1][0] == "":
				errors.append("line %d: %s after @else" % [n, word])
			elif word == "@else" and rest != "":
				errors.append("line %d: @else takes no condition (@elif does)" % n)
			else:
				blocks[-1][0][1].append([rest if word == "@elif" else "", []])
		"@end":
			if blocks.is_empty():
				errors.append("line %d: @end without @if" % n)
			else:
				blocks.pop_back()


## Scene ids a script @runs, in its blocks too.
static func _runs(script: Array) -> Array:
	var result := []
	for c in script:
		if c[0] == "run":
			result.append(c[1])
		elif c[0] == "if":
			for branch in c[1]:
				result.append_array(_runs(branch[1]))
	return result


static func _header(text: String, n: int, errors: Array) -> Dictionary:
	var parts := text.split("|")
	var head := parts[0].strip_edges()
	var word := head.get_slice(" ", 0)
	if not TRIGGERS.has(word):
		errors.append("line %d: unknown trigger \"%s\"" % [n, word])
		return {}
	var rest := head.substr(word.length()).strip_edges()
	var args: Array = []
	if word in ["area", "visit"]:
		args = _cells_and_who(rest)
	elif word == "flag":
		args = [rest]
	elif word == "talk" and rest.contains("&"):
		args = Array(rest.split("&")).map(func(a): return a.strip_edges())
	else:
		for a in rest.split(","):
			if a.strip_edges() != "":
				args.append(a.strip_edges())
	var e := {"id": "", "head": " ".join(head.split(" ", false)), "trigger": word, "args": args, "repeat": false,
		"if": [], "unless": [], "script": [], "line": n}
	match word:
		"turn":
			# "3", "3-9" or "12+" -> [from, to (-1: no end), phase].
			var m := RegEx.create_from_string("^(\\d+)\\s*(?:(-)\\s*(\\d+)|(\\+))?$").search(
				args[0] if not args.is_empty() else "")
			if m == null or args.size() > 2 or (m.get_string(2) != "" and m.get_string(3).to_int() < m.get_string(1).to_int()):
				errors.append("line %d: \"turn\" needs a turn (3), a range (3-9) or a start (12+), then optionally a phase" % n)
				return {}
			if args.size() > 1 and Factions.from_key(args[1]) < 0:
				errors.append("line %d: turn phase must be one of %s" % [n, ", ".join(Factions.KEYS.values())])
				return {}
			var from := m.get_string(1).to_int()
			var to := -1 if m.get_string(4) != "" else (m.get_string(3).to_int() if m.get_string(2) != "" else from)
			var phase: String = Factions.key(Factions.from_key(args[1])) if args.size() > 1 else "player"  # "green" -> "ally"
			e.args = [from, to, phase]
			# A range runs on each of its turns (unless "once").
			e.repeat = to != from
		"scene":
			if args.size() != 1 or not RegEx.create_from_string("^\\w+$").search(args[0]):
				errors.append("line %d: \"scene\" needs a name (letters, digits and \"_\"), its id for @run" % n)
				return {}
			e.id = args[0]
		"flag":
			var parsed := EventCondition.parse(rest)
			if parsed.error != "":
				errors.append("line %d: \"flag\" condition \"%s\": %s" % [n, rest, parsed.error])
				return {}
			if not EventCondition.only_flags(parsed.ast):
				errors.append("line %d: a \"flag\" event's condition can only test flags (it's checked when a scene ends)" % n)
				return {}
		"talk":
			if args.size() != 2 or args.has(""):
				errors.append("line %d: \"talk\" needs two unit names (\"A, B\": A starts it; \"A & B\": either)" % n)
				return {}
			e.either = rest.contains("&")
		"battle":
			if args.size() < 1 or args.size() > 2:
				errors.append("line %d: \"battle\" needs one or two unit names" % n)
				return {}
		"death":
			if args.size() != 1:
				errors.append("line %d: \"death\" needs a unit name" % n)
				return {}
		"wake", "caught":
			if args.size() > 1:
				errors.append("line %d: \"%s\" takes at most one unit name" % [n, word])
				return {}
		"area":
			if args[0].is_empty():
				errors.append("line %d: \"area\" needs cells, like \"(3, 4)\" or \"(3, 4)-(6, 5)\"" % n)
				return {}
		"visit":
			if args[0].size() != 1 or args[1] != "":
				errors.append("line %d: \"visit\" needs one cell, like \"(3, 4)\"" % n)
				return {}
		"victory", "defeat", "intro", "outro":
			if not args.is_empty():
				errors.append("line %d: \"%s\" takes no arguments" % [n, word])
				return {}
	for option in parts.slice(1):
		var o := option.strip_edges()
		if o == "repeat":
			e.repeat = true
		elif o.begins_with("if ") or o.begins_with("unless "):
			var key := "if" if o.begins_with("if ") else "unless"
			var condition := o.substr(key.length() + 1).strip_edges()
			var parsed := EventCondition.parse(condition)
			if parsed.error != "":
				errors.append("line %d: condition \"%s\": %s" % [n, condition, parsed.error])
				return {}
			e[key].append(condition)
		elif o.begins_with("id "):
			var id := o.substr(3).strip_edges()
			if not RegEx.create_from_string("^\\w+$").search(id):
				errors.append("line %d: an id is letters, digits and \"_\" (got \"%s\")" % [n, id])
				return {}
			if word == "scene":
				errors.append("line %d: a scene's name is its id" % n)
				return {}
			e.id = id
		elif o == "once":
			e.repeat = false
		else:
			errors.append("line %d: unknown option \"%s\"" % [n, o])
	return e


static func _command(line: String, n: int, errors: Array) -> Array:
	if not line.begins_with("@"):
		var colon := line.find(":")
		if colon <= 0:
			errors.append("line %d: expected \"Speaker: text\" or an @command" % n)
			return []
		return ["say", line.substr(0, colon).strip_edges(), line.substr(colon + 1).strip_edges()]
	var word := line.substr(1).get_slice(" ", 0)
	var rest := line.substr(1 + word.length()).strip_edges()
	match word:
		"choice":
			var parts := Array(rest.split("|")).map(func(p): return p.strip_edges())
			if parts.size() < 3 or parts.has(""):
				errors.append("line %d: @choice needs a prompt and two or more options, like \"@choice Hire him? | Yes | No\"" % n)
				return []
			return ["choice", parts[0], parts.slice(1)]
		"run":
			if not RegEx.create_from_string("^\\w+$").search(rest):
				errors.append("line %d: @run needs a scene name" % n)
				return []
			return ["run", rest]
		"stop", "win", "lose":
			if rest != "":
				errors.append("line %d: @%s takes nothing" % [n, word])
				return []
			return [word]
		"gold":
			if not rest.replace(" ", "").is_valid_int():
				errors.append("line %d: @gold needs an amount, like \"@gold +3000\" or \"@gold -500\"" % n)
				return []
			return ["gold", rest.replace(" ", "").to_int()]
		"tiles":
			if not RegEx.create_from_string("^\\w+$").search(rest):
				errors.append("line %d: @tiles needs the name of a \"tile_changes\" set" % n)
				return []
			return ["tiles", rest]
		"terrain":
			var parsed := _cells_and_who(rest)
			if parsed[0].is_empty() or not BattleMap.TERRAIN.has(parsed[1]):
				errors.append("line %d: @terrain needs cells and a terrain key, like \"@terrain (3, 4)-(5, 4), _\"" % n)
				return []
			return ["terrain", parsed[0], parsed[1]]
		"enter", "shift":
			var parts := rest.split(",")
			var slot := DialogueBox.SLOTS.find(parts[1].strip_edges()) if parts.size() == 2 else -1
			if parts[0].strip_edges() == "" or slot < 0:
				errors.append("line %d: @%s needs \"Speaker, slot\" (slots: %s)" % [n, word, ", ".join(DialogueBox.SLOTS)])
				return []
			return [word, parts[0].strip_edges(), slot]
		"exit":
			if rest == "":
				errors.append("line %d: @exit needs a speaker" % n)
				return []
			return ["exit", rest]
		"background", "stage":
			if not RegEx.create_from_string("^\\w+$").search(rest):
				errors.append("line %d: @%s needs a name, or \"off\"" % [n, word])
				return []
			return [word, "" if rest == "off" else rest]
		"fade":
			var parts := rest.split(",")
			var way := parts[0].strip_edges()
			var seconds := parts[1].strip_edges() if parts.size() == 2 else "0.5"
			if not way in ["out", "in"] or parts.size() > 2 or not seconds.is_valid_float():
				errors.append("line %d: @fade needs \"out\" or \"in\", and optionally seconds" % n)
				return []
			return ["fade", way, seconds.to_float()]
		"shake":
			if not rest.is_valid_float() or rest.to_float() <= 0.0:
				errors.append("line %d: @shake needs seconds" % n)
				return []
			return ["shake", rest.to_float()]
		"cast":
			var cell: Variant = _cell(rest)
			var name := rest.substr(0, rest.find("(")).strip_edges() if cell != null else ""
			if name == "":
				errors.append("line %d: @cast needs a name and a cell, like \"@cast Klaus (3, 4)\"" % n)
				return []
			return ["cast", name, cell]
		"fight":
			var parts := rest.split("|")
			var pair := Array(parts[0].split(",")).map(func(p): return p.strip_edges())
			if pair.size() != 2 or pair.has(""):
				errors.append("line %d: @fight needs \"Attacker, Defender\"" % n)
				return []
			var strikes := []
			var weapon := ""
			for o in parts.slice(1):
				o = o.strip_edges()
				if o.begins_with("with "):
					weapon = o.substr(5).strip_edges()
					continue
				for s in o.split(","):
					var m := RegEx.create_from_string("^(.+?) (hit|miss|crit)(?: (\\d+))?$").search(s.strip_edges())
					if m == null or not pair.has(m.get_string(1)) or m.get_string(2) == "miss" and m.get_string(3) != "":
						errors.append("line %d: @fight: \"%s\" should be one of the two, then hit, miss or crit (and the damage)"
							% [n, s.strip_edges()])
						return []
					strikes.append([m.get_string(1), m.get_string(2), m.get_string(3).to_int() if m.get_string(3) != "" else -1])
			return ["fight", pair[0], pair[1], strikes, weapon]
		"theme":
			var parts := rest.split(",")
			var track := parts[1].strip_edges() if parts.size() == 2 else ""
			if parts.size() != 2 or Factions.from_key(parts[0].strip_edges()) < 0 \
					or not (track == "default" or Sound.MUSIC.has(track)):
				errors.append("line %d: @theme needs \"side, track\" (a track from data/sounds.cfg, or default)" % n)
				return []
			return ["theme", Factions.key(Factions.from_key(parts[0].strip_edges())), "" if track == "default" else track]
		"flag", "unset":
			if not EventCondition.is_flag_name(rest):
				errors.append("line %d: @%s needs a flag name (a word, or \"campaign.\" and a word)" % [n, word])
				return []
			return [word, rest]
		"set":
			var m := RegEx.create_from_string("^(\\S+)\\s*(\\+=|-=|=)\\s*(.+)$").search(rest)
			var value = EventCondition.value_of(m.get_string(3).strip_edges()) if m else null
			if m == null or not EventCondition.is_flag_name(m.get_string(1)) or value == null:
				errors.append("line %d: @set needs \"flag = value\" (a number, \"text\", true or false), or += / -= a number" % n)
				return []
			if m.get_string(2) != "=" and not value is int:
				errors.append("line %d: @set %s only adds or takes away numbers" % [n, m.get_string(2)])
				return []
			return ["set", m.get_string(1), m.get_string(2), value]
		"remove":
			var parts := rest.split("|")
			var options := Array(parts.slice(1)).map(func(o): return o.strip_edges())
			if parts[0].strip_edges() == "" or options.any(func(o): return o != "warp" and o != "no camera"):
				errors.append("line %d: @remove needs a unit name (and optionally \"| warp\", \"| no camera\")" % n)
				return []
			return ["remove", parts[0].strip_edges(), options.has("warp"), not options.has("no camera")]
		"clear":
			var parts := rest.split("|")
			var target := parts[0].strip_edges()
			var kept := []
			var warp := false
			var bad := false
			for o in parts.slice(1):
				o = o.strip_edges()
				if o == "warp":
					warp = true
				elif o.begins_with("except "):
					for name in o.substr(7).split(","):
						kept.append(name.strip_edges())
					bad = bad or kept.has("")
				else:
					bad = true
			var group := RegEx.create_from_string("^group (\\w+)$").search(target)
			if bad or not (target == "all" or group or Factions.from_key(target) >= 0):
				errors.append(("line %d: @clear needs a side, \"group <id>\" or \"all\" (and optionally"
					+ " \"| except A, B\", \"| warp\")") % n)
				return []
			if group:
				return ["clear", "group", group.get_string(1), kept, warp]
			if target == "all":
				return ["clear", "all", "", kept, warp]
			return ["clear", "side", Factions.from_key(target), kept, warp]
		"narrate", "banner", "notice", "recruit":
			if rest == "":
				errors.append("line %d: @%s needs an argument" % [n, word])
				return []
			return [word, rest]
		"move", "place", "warp":
			var parts := rest.split("|")
			var cell: Variant = _cell(parts[0])
			var name := parts[0].substr(0, parts[0].find("(")).strip_edges() if cell != null else ""
			var options := Array(parts.slice(1)).map(func(o): return o.strip_edges())
			if cell == null or name == "":
				errors.append("line %d: @%s needs a name and a cell, like \"@%s Thief (3, 4)\"" % [n, word, word])
				return []
			if options.any(func(o): return word != "move" or o != "no camera"):
				errors.append("line %d: @%s: unknown option \"%s\"" % [n, word, " | ".join(options)])
				return []
			return ["move", name, cell, not options.has("no camera")] if word == "move" else [word, name, cell]
		"spawn":
			var parts := rest.split("|")
			var head := parts[0].strip_edges()
			var options := {}
			for o in parts.slice(1):
				o = o.strip_edges()
				if o == "warp" or o == "announce" or o == "no camera":
					options[o] = true
				elif o.begins_with("from ") and _cell(o) != null:
					options.from = _cell(o)
				else:
					errors.append("line %d: @spawn: unknown option \"%s\" (from (x, y), warp, announce, no camera)" % [n, o])
					return []
			if options.has("from") and options.has("warp"):
				errors.append("line %d: @spawn: a unit either walks in (from) or warps in, not both" % n)
				return []
			if head.begins_with("group "):
				return ["spawn_group", head.substr(6).strip_edges(), options]
			var cell: Variant = _cell(head)
			var name := head.substr(0, head.find("(")).strip_edges() if cell != null else head
			if name == "" or name == "group":
				errors.append("line %d: @spawn needs a name, like \"@spawn Thief (3, 4)\", or \"group\" and a group" % n)
				return []
			return ["spawn", name, cell, options]
		"guest", "unrest":
			if rest == "":
				errors.append("line %d: @%s needs a unit name" % [n, word])
				return []
			return [word, rest]
		"rest":
			var parts := rest.split(",")
			var count := parts[1].strip_edges() if parts.size() == 2 else "-1"
			if parts[0].strip_edges() == "" or parts.size() > 2 or not count.is_valid_int() or count.to_int() < 1 and count != "-1":
				errors.append("line %d: @rest needs \"Unit\" or \"Unit, chapters\"" % n)
				return []
			return ["rest", parts[0].strip_edges(), count.to_int()]
		"face":
			var parts := rest.split(",", false, 1)
			if parts.size() != 2:
				errors.append("line %d: @face needs \"Unit, who\" (a unit, a cell or left, right, up, down)" % n)
				return []
			var toward: Variant = _cell(parts[1])
			return ["face", parts[0].strip_edges(), toward if toward != null else parts[1].strip_edges()]
		"camera":
			var cell: Variant = _cell(rest)
			if cell == null and (rest == "" or rest.contains("(")):
				errors.append("line %d: @camera needs a cell or a unit, like \"@camera (3, 4)\" or \"@camera Elma\"" % n)
				return []
			return ["camera", cell if cell != null else rest]
		"wait":
			if not rest.is_valid_float():
				errors.append("line %d: @wait needs seconds" % n)
				return []
			return ["wait", rest.to_float()]
		"give":
			var parts := rest.split(",", false, 1)
			if parts.size() != 2:
				errors.append("line %d: @give needs \"Unit, Item\"" % n)
				return []
			return ["give", parts[0].strip_edges(), parts[1].strip_edges()]
		"status":
			var parts := rest.split(",")
			var turns := parts[2].strip_edges() if parts.size() == 3 else "0"
			if parts.size() < 2 or parts.size() > 3 or not Statuses.DATA.has(parts[1].strip_edges()) 					or not turns.is_valid_int():
				errors.append("line %d: @status needs \"Unit, Status\" or \"Unit, Status, turns\" (statuses: %s)"
					% [n, ", ".join(Statuses.DATA.keys())])
				return []
			return ["status", parts[0].strip_edges(), parts[1].strip_edges(), turns.to_int()]
		"hostile", "peace":
			var parts := rest.split(",")
			if parts.size() != 2 or Factions.from_key(parts[0].strip_edges()) < 0 \
					or Factions.from_key(parts[1].strip_edges()) < 0:
				errors.append("line %d: @%s needs two sides, like \"@%s other, player\"" % [n, word, word])
				return []
			return [word, Factions.from_key(parts[0].strip_edges()), Factions.from_key(parts[1].strip_edges())]
		"side":
			var parts := rest.split(",")
			if parts.size() != 2 or Factions.from_key(parts[1].strip_edges()) < 0:
				errors.append("line %d: @side needs \"Unit, side\" (player, ally, enemy, other, neutral)" % n)
				return []
			return ["side", parts[0].strip_edges(), Factions.from_key(parts[1].strip_edges())]
		"music":
			if rest != "stop" and not Sound.MUSIC.has(rest):
				errors.append("line %d: @music needs a track from data/sounds.cfg or \"stop\" (tracks: %s)"
					% [n, ", ".join(Sound.MUSIC.keys())])
				return []
			return ["music", "" if rest == "stop" else rest]
		"sound":
			if not Sound.EFFECTS.has(rest):
				errors.append("line %d: @sound needs an effect from data/sounds.cfg (effects: %s)"
					% [n, ", ".join(Sound.EFFECTS.keys())])
				return []
			return ["sound", rest]
		"cure":
			var parts := rest.split(",")
			var status := parts[1].strip_edges() if parts.size() == 2 else ""
			if rest == "" or parts.size() > 2 or (status != "" and not Statuses.DATA.has(status)):
				errors.append("line %d: @cure needs \"Unit\" or \"Unit, Status\"" % n)
				return []
			return ["cure", parts[0].strip_edges(), status]
	errors.append("line %d: unknown command @%s" % [n, word])
	return []


## For area/visit headers: [cells, who]: every "(x, y)" and "(x, y)-(x, y)" rectangle
## in `text`, and whatever text is left ("" for anyone, a unit name, or a side: "player",
## "enemy", "ally", "other", "neutral").
static func _cells_and_who(text: String) -> Array:
	var cells: Array = []
	var re := RegEx.create_from_string("\\(\\s*(-?\\d+)\\s*,\\s*(-?\\d+)\\s*\\)(\\s*-\\s*\\(\\s*(-?\\d+)\\s*,\\s*(-?\\d+)\\s*\\))?")
	for m in re.search_all(text):
		var a := Vector2i(m.get_string(1).to_int(), m.get_string(2).to_int())
		var b := a
		if m.get_string(3) != "":
			b = Vector2i(m.get_string(4).to_int(), m.get_string(5).to_int())
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				if not cells.has(Vector2i(x, y)):
					cells.append(Vector2i(x, y))
	var who := re.sub(text, "", true).replace(",", " ").strip_edges()
	return [cells, who]


## The "(x, y)" at the end of `text`, or null.
static func _cell(text: String) -> Variant:
	var m := RegEx.create_from_string("\\((\\s*-?\\d+)\\s*,\\s*(-?\\d+)\\s*\\)\\s*$").search(text)
	if m == null:
		return null
	return Vector2i(m.get_string(1).strip_edges().to_int(), m.get_string(2).to_int())
