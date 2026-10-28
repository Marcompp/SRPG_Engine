class_name BattleEvents
extends Node
## Map events: dialogue and cutscenes (design: docs/events.md, format: EventScript).
## Loads the map's events/<map id>.txt plus any events in the level data, fires
## them on their triggers and runs their scripts. The battle waits meanwhile, in
## the DIALOGUE state (Z advances, S skips the rest of the scene).

const EVENTS_DIR := "res://events/"

var battle: Battle
## The map these events belong to (its "event_units" are what @spawn adds).
var level_id := ""
## Every event of this map (see EventScript for the shape).
var events: Array = []
## Ids of events that already ran (once-only events don't run again).
var fired: Array = []
## Map flags ({name: value}) set by @flag and @set, read by conditions (EventCondition).
var flags := {}
## Campaign flags ("campaign.<name>", stored without the prefix): Campaign.flags as
## the chapter started, plus this map's changes, which the campaign keeps if the
## chapter is won (Campaign.finish_chapter). Outside a campaign they last the map.
var campaign_flags := {}
## The last @choice answer in the running scene (the "choice" condition).
var choice := ""
## Set by @stop: the rest of the scene (and the scenes it @runs) doesn't run.
var _stopping := false
## How deep @run has nested scenes (a guard against a scene running itself forever).
var _depth := 0
## Each "flag" event's condition as of the last check, by id: it runs when it turns
## true (see _run_flag_events).
var _flag_states := {}
## True while flag events run, so the scenes they play don't check again themselves.
var _in_flag_events := false
const MAX_DEPTH := 32
## Set by the skip key: the rest of the scene runs without waiting.
var skipping := false
## Which speaker spoke last (for picking portrait sides).
var _last_side := 1
## Units turned by @face or a Talk: back to their idle pose when the scene ends
## (they keep facing that way sideways, see Unit.faces).
var _faced: Array[Unit] = []
## @face's ways, as steps from the unit's cell.
const FACE_WAYS := {"left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP, "down": Vector2i.DOWN}


func load_for(id: String) -> void:
	level_id = id
	events = EventScript.load_file(EVENTS_DIR + id + ".txt")
	events.append_array(EventScript.from_data(Levels.get_level(id).get("events", [])))
	fired = []
	flags = {}
	campaign_flags = Campaign.flags.duplicate(true) if Campaign.active else {}
	refresh_flag_states()


## Notes each "flag" event's condition as it stands, so only a later change to true
## runs it (after loading the map, and a suspend's flags).
func refresh_flag_states() -> void:
	_flag_states = {}
	for e in events:
		if e.trigger == "flag":
			_flag_states[e.id] = EventCondition.holds(e.args[0], self)


## Adds events written in the text format (tests, tools).
func load_text(text: String) -> Array:
	var result := EventScript.parse(text, events.map(func(e): return e.id))
	events.append_array(result.events)
	for e in result.events:
		if e.trigger == "flag":
			_flag_states[e.id] = EventCondition.holds(e.args[0], self)
	return result.errors


# --- Triggers ------------------------------------------------------------------------

func on_start() -> void:
	await _fire(func(e): return e.trigger == "start")


func on_turn(turn: int, phase: String) -> void:
	var test := func(e: Dictionary) -> bool:
		return e.trigger == "turn" and e.args[0] <= turn and (e.args[1] < 0 or turn <= e.args[1]) \
			and e.args[2] == phase
	await _fire(test)


## Units `u` can Talk to: adjacent, with a talk event naming `u` first.
func talk_targets(u: Unit) -> Array[Unit]:
	return talk_partners(u).filter(func(other: Unit) -> bool: return BattleMap.distance(u.cell, other.cell) == 1)


## Units on the map with a Talk event with `u` either way (`u` starts it, or they do),
## for the status screen's Talk line.
func talk_links(u: Unit) -> Array[Unit]:
	var result := talk_partners(u)
	for other in battle.units():
		if other != u and not result.has(other) and talk_partners(other).has(u):
			result.append(other)
	return result


## Units on the map `u` has a Talk event with, wherever they are (MapMarkers shows them).
func talk_partners(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for i in events.size():
		var e: Dictionary = events[i]
		if e.trigger != "talk" or e.args[0] != u.unit_name or not _ready_to_run(i):
			continue
		for other in battle.units():
			if other.unit_name == e.args[1] and not result.has(other):
				result.append(other)
	return result


func run_talk(a: Unit, b: Unit) -> void:
	var test := func(e: Dictionary) -> bool:
		return e.trigger == "talk" and e.args[0] == a.unit_name and e.args[1] == b.unit_name
	a.face(b.cell)
	b.face(a.cell)
	_faced.append_array([a, b])
	await _fire(test, true)
	_unface()


## Caught by the objective's "caught_by" side: the two face each other, and the first
## "caught <catcher>" event plays, else the first "caught" one.
func on_caught(catcher: Unit, lord: Unit) -> void:
	catcher.face(lord.cell)
	lord.face(catcher.cell)
	_faced.append_array([catcher, lord])
	if not await _fire(func(e): return e.trigger == "caught" and e.args == [catcher.unit_name], true):
		await _fire(func(e): return e.trigger == "caught" and e.args.is_empty(), true)
	_unface()


## Before a fight: "battle X" events for either side, "battle X, Y" for this pair.
func before_battle(a: Unit, b: Unit) -> void:
	var names := [a.unit_name, b.unit_name]
	var test := func(e: Dictionary) -> bool:
		if e.trigger != "battle" or not names.has(e.args[0]):
			return false
		return e.args.size() == 1 or (names.has(e.args[1]) and e.args[0] != e.args[1])
	await _fire(test)


func on_death(u: Unit) -> void:
	await _fire(func(e): return e.trigger == "death" and e.args[0] == u.unit_name)


## A sleeping unit (AI "wake" settings) just woke up: "wake" events for it, or for any.
func on_wake(u: Unit) -> void:
	await _fire(func(e): return e.trigger == "wake" and (e.args.is_empty() or e.args[0] == u.unit_name))


## A unit ended its move on `u.cell`. Returns whether a scene played.
func on_area(u: Unit) -> bool:
	var test := func(e: Dictionary) -> bool:
		if e.trigger != "area" or not e.args[0].has(u.cell):
			return false
		var who: String = e.args[1]
		return who == "" or who == u.unit_name or Factions.from_key(who) == u.team
	return await _fire(test)


func on_visit(cell: Vector2i) -> void:
	await _fire(func(e): return e.trigger == "visit" and e.args[0][0] == cell)


## The map was won ("victory") or lost ("defeat"), before the end screen.
func on_end(result: String) -> void:
	await _fire(func(e): return e.trigger == result)


func _ready_to_run(i: int) -> bool:
	var e: Dictionary = events[i]
	if fired.has(e.id) and not e.repeat:
		return false
	for condition in e["if"]:
		if not EventCondition.holds(condition, self):
			return false
	for condition in e.unless:
		if EventCondition.holds(condition, self):
			return false
	return true


# --- Flags ---------------------------------------------------------------------------

## A flag's value ("campaign.x" for a campaign flag), or null if it was never set.
func flag_value(flag: String):
	if flag.begins_with("campaign."):
		return campaign_flags.get(flag.trim_prefix("campaign."))
	return flags.get(flag)


func set_flag(flag: String, value) -> void:
	if flag.begins_with("campaign."):
		campaign_flags[flag.trim_prefix("campaign.")] = value
	else:
		flags[flag] = value


func unset_flag(flag: String) -> void:
	if flag.begins_with("campaign."):
		campaign_flags.erase(flag.trim_prefix("campaign."))
	else:
		flags.erase(flag)


## Runs every eligible event matching `test`, in file order (`first_only`: just one).
## Returns whether any ran.
func _fire(test: Callable, first_only := false) -> bool:
	var ran := false
	for i in events.size():
		if test.call(events[i]) and _ready_to_run(i):
			if not fired.has(events[i].id):
				fired.append(events[i].id)
			ran = true
			await run(events[i].script)
			if first_only:
				break
	return ran


# --- Running scripts --------------------------------------------------------------------

## Runs a script (command arrays, see EventScript). Input switches to the dialogue
## controls meanwhile, and goes back to what it was after. Then the "flag" events it
## set off play, one scene after another.
func run(script: Array) -> void:
	if script.is_empty():
		return
	var previous := battle.state
	var cursor_was := battle.cursor.cell
	battle.state = Battle.State.DIALOGUE
	battle.ui.hide_info()
	await _scene(script)
	if not _in_flag_events:
		_in_flag_events = true
		var next := _next_flag_event()
		while not next.is_empty():
			await _scene(next.script)
			next = _next_flag_event()
		_in_flag_events = false
	# Back to where the player was looking (the camera pans back with it).
	battle.cursor.cell = cursor_was
	skipping = false
	battle.state = previous


## One scene: its script, then the box closes and the units it turned turn back.
func _scene(script: Array) -> void:
	skipping = false
	choice = ""
	_stopping = false
	await _exec(script)
	_stopping = false
	battle.ui.dialogue.close()
	_unface()


## Runs commands in order, into @if branches and @run scenes, until the end or a @stop.
func _exec(script: Array) -> void:
	for command in script:
		if _stopping:
			return
		match command[0]:
			"if":
				for branch in command[1]:
					if branch[0] == "" or EventCondition.holds(branch[0], self):
						await _exec(branch[1])
						break
			"run":
				var scene := _event(command[1])
				if scene.is_empty() or scene.trigger != "scene":
					push_error("event: @run %s: no such scene" % command[1])
				elif _depth >= MAX_DEPTH:
					push_error("event: @run %s: scenes nested %d deep (does one run itself?)" % [command[1], _depth])
				else:
					_depth += 1
					await _exec(scene.script)
					_depth -= 1
			"stop":
				_stopping = true
			"choice":
				var options: Array[String] = []
				for o in command[2]:
					options.append(tr(o))
				battle.ui.dialogue.hide_box()
				var index: int = await battle.input.choose(options, tr(command[1]))
				choice = command[2][index]
			_:
				await _focus_for(command)
				await _run_command(command)


## The event with this id, or {}.
func _event(id: String) -> Dictionary:
	for e in events:
		if e.id == id:
			return e
	return {}


## The first "flag" event whose condition turned true since the last check (marked as
## run), or {}. Every one's state is brought up to date on the way.
func _next_flag_event() -> Dictionary:
	for i in events.size():
		var e: Dictionary = events[i]
		if e.trigger != "flag":
			continue
		var now := EventCondition.holds(e.args[0], self)
		var was: bool = _flag_states.get(e.id, false)
		_flag_states[e.id] = now
		if now and not was and _ready_to_run(i):
			if not fired.has(e.id):
				fired.append(e.id)
			return e
	return {}


func _unface() -> void:
	for u in _faced:
		if is_instance_valid(u):
			u.face_clear()
			u.queue_redraw()
	_faced.clear()


## The skip key: finish the scene without waiting (commands still take effect).
func skip() -> void:
	skipping = true
	battle.ui.dialogue.advance()
	battle.ui.dialogue.advance()


## Commands that are about a unit on the map: the camera goes to it first.
const FOCUS_COMMANDS: Array[String] = ["say", "move", "remove", "recruit", "give", "status", "cure", "side", "face"]


## Before a command: brings the unit it's about (or the cell a unit spawns on) into view
## above the dialogue box, panning only if it isn't there already.
func _focus_for(c: Array) -> void:
	var cell := Vector2i(-1, -1)
	if c[0] == "spawn":
		cell = c[2]
	elif FOCUS_COMMANDS.has(c[0]):
		var u := find_unit(c[1])
		if u != null:
			cell = u.cell
	if cell == Vector2i(-1, -1) or not battle.map.in_bounds(cell):
		return
	battle.cursor.cell = cell
	_place_box(cell)
	if skipping:
		battle.camera.snap(cell)
		battle.cursor.snap()
	elif not battle.camera.is_settled():
		# The last line doesn't stay up while the view moves to the next speaker.
		battle.ui.dialogue.hide_box()
		await battle.camera.settle()


## Puts the dialogue box where it doesn't cover `cell`, and the view where `cell`
## shows: it stays if the cell is already clear of the box, otherwise the box goes to
## the bottom and the view scrolls, or (a cell on the map's last rows, which the view
## can't scroll past) the box goes to the top.
func _place_box(cell: Vector2i) -> void:
	var box := battle.ui.dialogue
	var cover := DialogueBox.covered()
	var h := battle.get_viewport().get_visible_rect().size.y
	var cam := battle.camera
	if box.at_top and cam.is_clear(cell, cover, h) and cam.show_between(cell, cover, h):
		return
	if cam.show_between(cell, 0.0, h - cover):
		box.at_top = false
	elif cam.show_between(cell, cover, h):
		box.at_top = true
	else:
		# Too little room either way (a short map at a big zoom): whichever shows it more.
		box.at_top = cam.screen_point(cell).y > (h - BattleMap.TILE * cam.zoom.y) / 2.0


func _run_command(c: Array) -> void:
	match c[0]:
		"say":
			if skipping:
				return
			var speaker := _speaker(c[1])
			await battle.ui.dialogue.say(speaker, _side_for(speaker.name), tr(c[2]))
		"narrate":
			if not skipping:
				await battle.ui.dialogue.say({}, 0, tr(c[1]))
		"move":
			var u := find_unit(c[1])
			if u == null:
				return
			battle.ui.dialogue.hide_box()
			var cell: Vector2i = c[2]
			var path: Array[Vector2i] = []
			var reach: Dictionary = battle.map.get_reachable(u, battle.units(), 999.0)
			if reach.parents.has(cell):
				path = battle.map.build_path(reach.parents, u.cell, cell)
			if skipping or path.is_empty():
				u.set_cell(cell)
			else:
				await u.move_along(path)
		"spawn":
			var data: Dictionary = Levels.get_level(level_id).get("event_units", {}).get(c[1], {}) if level_id != "" else {}
			if data.is_empty():
				push_error("event: no event_units entry for %s" % c[1])
				return
			var team: Unit.Team = maxi(Factions.from_key(data.get("team", "enemy")), 0) as Unit.Team
			var u := Unit.create(data.get("name", c[1]), team, c[2], data)
			# Someone on the cell already: the nearest free one (as reinforcements do).
			var cell: Vector2i = c[2] if battle.unit_at(c[2]) == null else battle.phases.free_cell_near(u, c[2])
			if cell == Vector2i(-1, -1):
				u.free()
				return
			u.set_cell(cell)
			battle.units_root.add_child(u)
			battle.refresh_threat()
		"remove":
			var u := find_unit(c[1])
			if u:
				battle.units_root.remove_child(u)
				u.queue_free()
				battle.refresh_threat()
		"recruit":
			var u := find_unit(c[1])
			if u:
				recruit(u)
		"give":
			var u := find_unit(c[1])
			if u:
				u.popup(battle.actions.give_item(u, c[2]), Color.GOLD)
		"status":
			var u := find_unit(c[1])
			if u:
				battle.actions.inflict(u, c[2], c[3])
		"hostile", "peace":
			Factions.set_hostile(c[1], c[2], c[0] == "hostile")
			Factions.set_hostile(c[2], c[1], c[0] == "hostile")
			battle.refresh_threat()
		"side":
			var u := find_unit(c[1])
			if u and c[2] == Unit.Team.PLAYER:
				recruit(u)
			elif u:
				u.team = c[2]
				battle.marked.erase(u)
				u.queue_redraw()
				battle.refresh_threat()
		"cure":
			var u := find_unit(c[1])
			if u and not Statuses.cure(u, c[2]).is_empty():
				u.popup(tr("Cured"), Color.PALE_GREEN)
		"face":
			var u := find_unit(c[1])
			if u == null:
				return
			var toward: Vector2i
			if c[2] is Vector2i:
				toward = c[2]
			elif FACE_WAYS.has(c[2]):
				toward = u.cell + FACE_WAYS[c[2]]
			else:
				var other := find_unit(c[2])
				if other == null:
					return
				toward = other.cell
			u.face(toward)
			_faced.append(u)
			u.queue_redraw()
		"camera":
			battle.cursor.cell = c[1]
			if skipping:
				battle.camera.snap(c[1])
				battle.cursor.snap()
			else:
				await battle.camera.settle()
		"wait":
			if not skipping:
				await get_tree().create_timer(c[1]).timeout
		"flag":
			set_flag(c[1], true)
		"set":
			var value = c[3]
			if c[2] != "=":
				# += and -= count from 0 for a flag never set.
				var now = flag_value(c[1])
				if now == null:
					now = 0
				if not now is int:
					push_error("event: @set %s %s on a flag that holds %s, not a number" % [c[1], c[2], now])
					return
				value = now + value if c[2] == "+=" else now - value
			set_flag(c[1], value)
		"unset":
			unset_flag(c[1])
		"music":
			if c[1] == "":
				Sound.stop_music()
			else:
				Sound.music(c[1])
		"sound":
			if not skipping:
				Sound.play(c[1])
		"banner":
			if not skipping:
				battle.ui.dialogue.hide_box()
				await battle.ui.show_banner(tr(c[1]), Color("4a3a8a"))


## The unit `u` switches to the player's side for good (it joins the campaign army
## when the chapter is won). It can't act until the next player phase.
func recruit(u: Unit) -> void:
	# It can act the turn it joins.
	u.team = Unit.Team.PLAYER
	u.has_acted = false
	battle.marked.erase(u)
	u.biography.append(Text.entry("Joined the army at {map}.", {"map": battle.actions.map_title()}))
	u.popup(tr("Joined!"), Color.GOLD)
	u.queue_redraw()
	battle.refresh_threat()


## A unit on the map by name (any side), or null.
func find_unit(unit_name: String) -> Unit:
	for u in battle.units():
		if u.unit_name == unit_name:
			return u
	return null


## Portrait data for a speaker: a unit's colors and token letter, or a neutral
## portrait for labels with no unit ("Messenger", translated like the lines).
func _speaker(speaker_name: String) -> Dictionary:
	for u in battle.all_units():
		if u.unit_name == speaker_name:
			var color: Color = Factions.COLORS[u.team]
			return {"name": speaker_name, "color": color, "letter": u.token_letter()}
	var label := tr(speaker_name)
	return {"name": label, "color": Color(0.45, 0.45, 0.5), "letter": label.left(1)}


## A speaker keeps the side it already has; a new one takes the side opposite
## whoever spoke last.
func _side_for(speaker_name: String) -> int:
	var slots: Array = battle.ui.dialogue.slots
	for side in 2:
		if slots[side].get("name", "") == speaker_name:
			_last_side = side
			return side
	var side := 1 - _last_side if not slots[0].is_empty() or not slots[1].is_empty() else 0
	_last_side = side
	return side
