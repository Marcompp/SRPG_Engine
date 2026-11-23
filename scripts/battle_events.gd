class_name BattleEvents
extends Node
## Map events: dialogue and cutscenes (design: docs/events.md, format: EventScript).
## Loads the map's events/<map id>.txt plus any events in the level data, fires
## them on their triggers and runs their scripts. The battle waits meanwhile, in
## the DIALOGUE state (Z advances, S skips the rest of the scene).

const EVENTS_DIR := "res://events/"

var battle: Battle
## The map these events belong to.
var level_id := ""
## What @spawn adds: the map's "event_units" ({name: roster entry}) and "groups"
## ({group: [roster entries, each with its "cell"]}). Its "reinforcements" become
## groups too ("reinforcements_<turn>"), each spawned by a turn event (see load_for).
var event_units := {}
var groups := {}
## The map's "tile_changes" ({set: [{"cell", "terrain"}]}): what @tiles applies.
var tile_changes := {}
## Phase tracks set by @theme ({side key: track}), over the map's "music" (see
## BattlePhases.phase_track).
var themes := {}
## @rest and @unrest this chapter: {unit name: chapters (-1: until @unrest; 0: @unrest)},
## which the campaign applies if the chapter is won (Campaign.finish_chapter).
var rest_changes := {}
## Walk-ins still walking (see _spawn); `_walked` when the last one arrives.
var _walking := 0
signal _walked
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
## Whether the cursor stays where a scene leaves it, instead of going back where it
## was: the start of a phase sets it, so the view goes on from the scene to the units
## healed or hurt and then to the Autocursor's cell, without panning back in between.
var stay_after_scene := false
## Set by @stop: the rest of the scene (and the scenes it @runs) doesn't run.
var _stopping := false
## How deep @run has nested scenes (a guard against a scene running itself forever).
var _depth := 0
## Each "flag" event's condition as of the last check, by id: it runs when it turns
## true (see _run_flag_events).
var _flag_states := {}
## True while flag events run, so the scenes they play don't check again themselves.
var _in_flag_events := false
## True while a death event plays: the flag events it sets off wait (see on_death).
var _holding_flags := false
## True while a scene runs: an event fired meanwhile (a death quote in a @fight)
## plays inline, as part of it.
var _in_scene := false
const MAX_DEPTH := 32
## Set by the skip key: the rest of the scene runs without waiting.
var skipping := false
## The skip fades the screen to black while the rest of the scene runs, so nothing is
## seen jumping into place; it fades back in once the camera and cursor are where the
## scene leaves them (see _unfade_after_skip).
const SKIP_FADE := 0.25
## True from the skip key until the screen is back.
var _skip_faded := false
## True while the skip's fade out is still going (the scene waits for it).
var _skip_fading := false
## Which speaker spoke last (for picking portrait sides).
var _last_side := 1
## While a @stage shows: the real map's state, put back when it ends ({} otherwise).
var _stage := {}
## True while an intro or outro plays: its scenes go back to black, not the map.
var _interlude := false
## Units turned by @face or a Talk: back to their idle pose when the scene ends
## (they keep facing that way sideways, see Unit.faces).
var _faced: Array[Unit] = []
## @face's ways, as steps from the unit's cell.
const FACE_WAYS := {"left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP, "down": Vector2i.DOWN}


func load_for(id: String) -> void:
	level_id = id
	var level := Levels.get_level(id)
	event_units = level.get("event_units", {})
	groups = level.get("groups", {}).duplicate()
	tile_changes = level.get("tile_changes", {})
	themes = {}
	events = _reinforcement_events(level)
	events.append_array(EventScript.load_file(EVENTS_DIR + id + ".txt"))
	events.append_array(EventScript.from_data(level.get("events", [])))
	fired = []
	rest_changes = {}
	# A campaign chapter starts with what its intro set (Campaign.finish_intro).
	flags = Campaign.intro_flags.duplicate(true) if Campaign.active and not Campaign.playing_intro else {}
	campaign_flags = Campaign.flags.duplicate(true) if Campaign.active else {}
	refresh_flag_states()


## The level's "reinforcements" ([{"turn": N, "units": [roster entries]}]) as events:
## a group per turn ("reinforcements_<N>", every wave of that turn), spawned with the
## banner at the start of enemy phase N, before the map's own events for it.
func _reinforcement_events(level: Dictionary) -> Array:
	var result := []
	for wave: Dictionary in level.get("reinforcements", []):
		var group := "reinforcements_%d" % wave.turn
		if not groups.has(group):
			groups[group] = []
			result.append({"id": group, "head": "reinforcements", "trigger": "turn", "args": [wave.turn, wave.turn, "enemy"],
				"repeat": false, "if": [], "unless": [], "script": [["spawn_group", group, {"announce": true}]], "line": 0})
		groups[group] = groups[group] + wave.units
	return result


## Notes each "flag" event's condition as it stands, so only a later change to true
## runs it (after loading the map, and a suspend's flags).
func refresh_flag_states() -> void:
	_flag_states = {}
	for e in events:
		if e.trigger == "flag":
			_flag_states[e.id] = EventCondition.holds(e.args[0], self)


## Whether map `id`'s events (its file and level data) have one with this trigger.
static func has_trigger(id: String, trigger: String) -> bool:
	var all := EventScript.load_file(EVENTS_DIR + id + ".txt")
	all.append_array(EventScript.from_data(Levels.get_level(id).get("events", [])))
	return all.any(func(e): return e.trigger == trigger)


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


## Units `u` can Talk to: adjacent, with a talk event naming `u` first (or either way).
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
	var here := battle.units()
	for i in events.size():
		var e: Dictionary = events[i]
		if e.trigger != "talk" or not _ready_to_run(i):
			continue
		var partner := ""
		if e.args[0] == u.unit_name:
			partner = e.args[1]
		elif e.get("either", false) and e.args[1] == u.unit_name:
			partner = e.args[0]
		for other in here:
			if partner != "" and other.unit_name == partner and not result.has(other):
				result.append(other)
	return result


func run_talk(a: Unit, b: Unit) -> void:
	var test := func(e: Dictionary) -> bool:
		if e.trigger != "talk":
			return false
		return e.args == [a.unit_name, b.unit_name] or (e.get("either", false) and e.args == [b.unit_name, a.unit_name])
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


## Before a fight: "battle X, Y" for this pair, and "battle X" events for either side,
## except a unit whose pair event just played (a quote for this foe takes the place of
## its quote for anyone, as in FE).
func before_battle(a: Unit, b: Unit) -> void:
	var names := [a.unit_name, b.unit_name]
	var spoke := []
	for pair in [[a.unit_name, b.unit_name], [b.unit_name, a.unit_name]]:
		var test := func(e: Dictionary) -> bool:
			return e.trigger == "battle" and e.args.size() == 2 and e.args == pair and pair[0] != pair[1]
		if await _fire(test):
			spoke.append(pair[0])
	var single := func(e: Dictionary) -> bool:
		return e.trigger == "battle" and e.args.size() == 1 and names.has(e.args[0]) and not spoke.has(e.args[0])
	await _fire(single)


## A unit fell, still on the map: its "death" events (its quote). The "flag" events
## they set off wait for after_death, once it's gone, as GBA FE's death events follow
## the fade.
func on_death(u: Unit) -> void:
	_holding_flags = true
	await _fire(func(e): return e.trigger == "death" and e.args[0] == u.unit_name)
	_holding_flags = false


## The fallen unit is gone from the map: the "flag" events its death set off play.
## Inside a scene (a @fight), they wait for the scene's end as usual.
func after_death() -> void:
	if _in_scene:
		return
	var next := _next_flag_event()
	if not next.is_empty():
		await run(next.script)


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


## The chapter's "intro" (before the prep screen; on a test map, before "start") or
## "outro" (after the end screen of a won map), each on a black background unless it
## shows its own. Returns whether one played.
func on_interlude(trigger: String) -> bool:
	if not events.any(func(e): return e.trigger == trigger):
		return false
	battle.ui.hide_info()
	battle.ui.hide_end()
	battle.ui.backdrop.show_background("black")
	_interlude = true
	var ran := await _fire(func(e): return e.trigger == trigger)
	_interlude = false
	battle.ui.backdrop.show_background("")
	return ran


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
	# Nothing on a stage is real: what happens there sets nothing off.
	if not _stage.is_empty():
		return false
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
	if _in_scene:
		await _exec(script)
		return
	_in_scene = true
	var previous := battle.state
	var cursor_was := battle.cursor.cell
	battle.state = Battle.State.DIALOGUE
	battle.ui.hide_info()
	await _scene(script)
	if not _in_flag_events and not _holding_flags:
		_in_flag_events = true
		var next := _next_flag_event()
		while not next.is_empty():
			await _unfade_after_skip()
			await _scene(next.script)
			next = _next_flag_event()
		_in_flag_events = false
	# Back to where the player was looking (the camera pans back with it), unless the
	# phase start keeps the view where the scene left it (stay_after_scene).
	if not stay_after_scene:
		battle.cursor.cell = cursor_was
	await _unfade_after_skip()
	skipping = false
	_in_scene = false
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
	# A stage, background or fade lasts the scene at most (intro and outro scenes go
	# back to black, see on_interlude).
	if not _stage.is_empty():
		_stage_off()
	var backdrop := battle.ui.backdrop
	# A background still up on the map fades out, as GBA FE's do, rather than cutting.
	if not _interlude and backdrop.background != "" and backdrop.fade_amount() == 0.0:
		await backdrop.fade(true, 0.0 if skipping else 0.3)
	backdrop.show_background("black" if _interlude else "")
	# A skipped scene stays black until run() has the camera in place.
	if backdrop.fade_amount() > 0.0 and not _skip_faded:
		await backdrop.fade(false, 0.0 if skipping else 0.3)


## Runs commands in order, into @if branches and @run scenes, until the end or a @stop.
func _exec(script: Array) -> void:
	for command in script:
		while _skip_fading:
			await get_tree().process_frame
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
				# A choice still needs the player, skipping or not: the screen comes back
				# for it, and goes dark again after.
				var was_faded := _skip_faded
				await _unfade_after_skip()
				var index: int = await battle.input.choose(options, tr(command[1]))
				choice = command[2][index]
				if was_faded:
					await _fade_for_skip()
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
	var first := not skipping
	skipping = true
	if first:
		# The scene waits at its next command until the screen is dark.
		_skip_fading = true
	battle.ui.dialogue.advance()
	battle.ui.dialogue.advance()
	if first:
		_fade_for_skip()


## Fades to black for a skip (see SKIP_FADE). Already black (an intro, a @fade out):
## it just stays so.
func _fade_for_skip() -> void:
	_skip_faded = true
	_skip_fading = true
	battle.ui.dialogue.hide_box()
	var backdrop := battle.ui.backdrop
	if backdrop.fade_amount() < 1.0:
		await backdrop.fade(true, SKIP_FADE)
	_skip_fading = false


## After a skip: puts the camera and cursor where they're headed at once, then fades
## back in. Does nothing if there was no skip.
func _unfade_after_skip() -> void:
	if not _skip_faded:
		return
	while _skip_fading:
		await get_tree().process_frame
	_skip_faded = false
	battle.camera.snap(battle.cursor.cell)
	battle.cursor.snap()
	await battle.ui.backdrop.fade(false, SKIP_FADE)


## Commands that are about a unit on the map: the camera goes to it first.
const FOCUS_COMMANDS: Array[String] = ["say", "move", "remove", "recruit", "give", "status", "cure", "side", "face",
	"guest"]


## Before a command: brings the unit it's about (or the cell a unit spawns on) into view
## above the dialogue box, panning only if it isn't there already.
func _focus_for(c: Array) -> void:
	var cell := Vector2i(-1, -1)
	if (c[0] == "spawn" or c[0] == "spawn_group") and _options(c).get("no camera", false):
		return
	if c[0] == "spawn" or c[0] == "spawn_group":
		var entries := _spawn_entries(c)
		if not entries.is_empty():
			cell = _options(c).get("from", entries[0].get("from", entries[0].get("cell", cell)))
	elif c[0] == "place" or c[0] == "warp" or c[0] == "cast":
		cell = c[2]
	elif c[0] == "terrain":
		cell = c[1][0]
	elif c[0] == "tiles" and not tile_changes.get(c[1], []).is_empty():
		cell = tile_changes[c[1]][0].cell
	elif (c[0] == "move" or c[0] == "remove") and c.size() > 3 and not c[3]:
		return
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
			await battle.ui.dialogue.say(speaker, _slot_for(speaker.name), tr(c[2]))
		"narrate":
			if not skipping:
				await battle.ui.dialogue.say({}, 0, tr(c[1]))
		"move":
			var u := find_unit(c[1])
			if u == null:
				return
			battle.ui.dialogue.hide_box()
			var follow: bool = c[3] if c.size() > 3 else true
			if not follow:
				battle.unfollowed.append(u)
			await _walk(u, free_cell(u, c[2]), follow)
			battle.unfollowed.erase(u)
		"place", "warp":
			var u := find_unit(c[1])
			var back := u == null
			if back:
				u = off_map_unit(c[1])
			if u == null:
				return
			var cell := free_cell(u, c[2])
			if cell == Vector2i(-1, -1):
				return
			if c[0] == "warp" and not back:
				battle.ui.dialogue.hide_box()
				await _warp(u, false)
			u.set_cell(cell)
			if back:
				_bring_back(u)
			if c[0] == "warp":
				battle.cursor.cell = cell
				await _warp(u, true)
			battle.refresh_threat()
		"enter", "shift":
			var dialogue := battle.ui.dialogue
			var at := dialogue.slot_of(_speaker(c[1]).name)
			var speaker: Dictionary = dialogue.slots[at] if at >= 0 else _speaker(c[1])
			if at >= 0:
				dialogue.set_slot(at, {})
			dialogue.set_slot(c[2], speaker)
		"exit":
			var at := battle.ui.dialogue.slot_of(_speaker(c[1]).name)
			if at >= 0:
				battle.ui.dialogue.set_slot(at, {})
		"background":
			battle.ui.dialogue.hide_box()
			battle.ui.backdrop.show_background(c[1])
		"fade":
			battle.ui.dialogue.hide_box()
			# A skip keeps the screen black until the scene is over.
			if not _skip_faded:
				await battle.ui.backdrop.fade(c[1] == "out", 0.0 if skipping else c[2])
		"shake":
			if not skipping:
				var left: float = c[1]
				while left > 0.0:
					battle.camera.shake(4.0)
					left -= get_process_delta_time()
					await get_tree().process_frame
		"stage":
			if c[1] == "":
				if not _stage.is_empty():
					_stage_off()
			else:
				_stage_on(c[1])
		"cast":
			_cast(c[1], c[2])
		"spawn", "spawn_group":
			var entries := _spawn_entries(c)
			if entries.is_empty():
				return
			battle.ui.dialogue.hide_box()
			var options := _options(c)
			if await _spawn(entries, options) > 0 and options.get("announce", false) and not skipping:
				await battle.ui.show_banner(tr("Reinforcements!"), Color("b02828"))
		"guest":
			var u := find_unit(c[1])
			if u:
				u.team = Unit.Team.PLAYER
				u.guest = true
				u.has_acted = false
				u.queue_redraw()
				battle.refresh_threat()
		"fight":
			var a := find_unit(c[1])
			var d := find_unit(c[2])
			if a == null or d == null:
				push_error("event: @fight %s, %s: both must be on the map" % [c[1], c[2]])
				return
			if c[4] != "":
				var index := a.items.find_custom(func(it): return it.name == c[4])
				if index < 0 or not a.can_wield(a.items[index]):
					push_error("event: @fight: %s has no %s to fight with" % [c[1], c[4]])
					return
				a.equip(index)
			var strikes := []
			for s in c[3]:
				strikes.append([a if s[0] == c[1] else d, s[1], s[2] if s.size() > 2 else -1])
			battle.ui.dialogue.hide_box()
			await battle.actions.do_combat(a, d, strikes)
		"gold":
			battle.gold = maxi(0, battle.gold + c[1])
		"tiles":
			if not tile_changes.has(c[1]):
				push_error("event: no tile_changes set %s" % c[1])
				return
			for change: Dictionary in tile_changes[c[1]]:
				battle.map.set_terrain(change.cell, change.terrain)
			battle.refresh_threat()
		"terrain":
			for cell: Vector2i in c[1]:
				if battle.map.in_bounds(cell):
					battle.map.set_terrain(cell, c[2])
			battle.refresh_threat()
		"win":
			battle.forced_result = "victory"
		"lose":
			battle.forced_result = "defeat"
		"theme":
			if c[2] == "":
				themes.erase(c[1])
			else:
				themes[c[1]] = c[2]
			if battle.phases.phase_music_started and Factions.key(battle.phases.phase_side) == c[1]:
				Sound.music(battle.phases.phase_track(battle.phases.phase_side))
		"rest":
			rest_changes[c[1]] = c[2]
		"unrest":
			rest_changes[c[1]] = 0
		"remove":
			var u := find_unit(c[1])
			if u:
				if c.size() > 2 and c[2]:
					battle.ui.dialogue.hide_box()
					await _warp(u, false)
				_take_off(u)
				battle.refresh_threat()
		"clear":
			var gone := battle.units().filter(func(u: Unit) -> bool: return _cleared(u, c))
			if gone.is_empty():
				return
			if c[4]:
				battle.ui.dialogue.hide_box()
				for u: Unit in gone.slice(1):
					_warp(u, false)
				await _warp(gone[0], false)
			for u: Unit in gone:
				_take_off(u)
			battle.refresh_threat()
		"recruit":
			var u := find_unit(c[1])
			if u:
				recruit(u)
		"give":
			var u := find_unit(c[1])
			if u:
				# Like @notice: the box steps aside for the notice.
				if battle.actions.shows_notice(u):
					battle.ui.dialogue.hide_box()
				await battle.actions.receive_item(u, c[2])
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
			var to: Variant = c[1]
			if to is String:
				var u := find_unit(to)
				if u == null:
					return
				to = u.cell
			battle.cursor.cell = to
			if skipping:
				battle.camera.snap(to)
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
		"notice":
			# The script's own news, so shown whatever the "notices" option says.
			if not skipping:
				battle.ui.dialogue.hide_box()
				await battle.ui.show_notice(tr(c[1]))


# --- Units ------------------------------------------------------------------------------

## A spawn command's roster entries, each with its "cell": the event unit (on the
## command's cell, if it gives one) or the group's. [] (and an error) if there's none.
func _spawn_entries(c: Array) -> Array:
	if c[0] == "spawn_group":
		if not groups.has(c[1]):
			push_error("event: no group %s" % c[1])
		return groups.get(c[1], []).map(func(e: Dictionary) -> Dictionary: return e.merged({"group": c[1]}))
	var data: Dictionary = event_units.get(c[1], {}).duplicate()
	if data.is_empty() and off_map_unit(c[1]):
		data = {"name": c[1]}  # an army unit coming back (see _take_off)
	if data.is_empty():
		push_error("event: no event_units entry for %s" % c[1])
		return []
	data.get_or_add("name", c[1])
	if c.size() > 2 and c[2] != null:
		data.cell = c[2]
	if not data.has("cell"):
		push_error("event: @spawn %s needs a cell (its entry has none)" % c[1])
		return []
	return [data]


## A spawn command's options ({} for one written as data without them).
func _options(c: Array) -> Dictionary:
	return c[-1] if c[-1] is Dictionary else {}


## Adds the units in `entries` (roster entries with a "cell", and optionally "from",
## "team" (default enemy) and "guest"). One with no "from" (`options.from` overrides
## it) appears on its cell, unless someone stands there, fading in (the camera going to
## any off screen first); one with a "from" appears there (or the nearest free cell) and
## walks to its cell (or the nearest free one). Walk-ins from different cells walk
## together, the camera following the first line; from the same cell, one after
## another. An AI unit that arrives during its own side's phase waits for the next one.
## Returns how many arrived.
func _spawn(entries: Array, options: Dictionary) -> int:
	var arrived := 0
	var taken: Array[Vector2i] = []
	var walk_ins := {}  # from cell: [[unit, cell]]
	var appearing: Array[Unit] = []
	for data: Dictionary in entries:
		# An army unit taken off the map comes back as it is (see _take_off).
		var u := off_map_unit(data.get("name", ""))
		var back := u != null
		# An army unit that fell, or is on the map already, isn't made again.
		if not back and data.get("team", "enemy") == "player" 				and (battle.fallen_names.has(data.get("name", "")) or find_unit(data.get("name", "")) != null):
			continue
		if not back:
			var team: Unit.Team = maxi(Factions.from_key(data.get("team", "enemy")), 0) as Unit.Team
			u = Unit.from_roster(data.get("name", ""), team, data.cell, data)
			u.guest = data.get("guest", false)
			u.group = data.get("group", "")
			u.has_acted = team != Unit.Team.PLAYER and team == battle.phases.phase_side
		var from: Vector2i = options.get("from", data.get("from", data.cell))
		if from == data.cell:
			if battle.unit_at(data.cell) != null or taken.has(data.cell):
				if not back:
					u.free()
				continue
			taken.append(data.cell)
			u.set_cell(data.cell)
			_arrive(u)
			if options.get("warp", false):
				await _warp(u, true)
			elif not skipping:
				u.modulate.a = 0.0
				appearing.append(u)
		else:
			var cell := free_cell(u, data.cell, taken)
			if cell == Vector2i(-1, -1):
				if not back:
					u.free()
				continue
			taken.append(cell)
			walk_ins.get_or_add(from, []).append([u, cell])
		arrived += 1
	var camera: bool = not options.get("no camera", false)
	await _fade_in(appearing, camera)
	_walking += walk_ins.size()
	for from: Vector2i in walk_ins:
		_walk_in(walk_ins[from], from, camera and from == walk_ins.keys()[0])
	if _walking > 0:
		await _walked
	battle.refresh_threat()
	return arrived


## Units appearing on their cells fade in: those on screen together, then the camera
## goes to the next one off screen, and so on (without `camera`, all at once, wherever
## they are).
func _fade_in(appearing: Array[Unit], camera := true) -> void:
	var left := appearing.duplicate()
	while not left.is_empty():
		if camera and not _on_screen(left[0].cell):
			battle.cursor.cell = left[0].cell
			await battle.camera.settle()
		var now := left.filter(func(u: Unit) -> bool: return not camera or _on_screen(u.cell))
		if now.is_empty():
			now = [left[0]]
		var tw := create_tween().set_parallel()
		for u: Unit in now:
			tw.tween_property(u, "modulate:a", 1.0, 0.3)
			left.erase(u)
		await tw.finished


## Whether `cell` is in the camera's view, once it settles.
func _on_screen(cell: Vector2i) -> bool:
	var o := battle.camera.origin
	var v := battle.camera.view
	return cell.x >= o.x and cell.y >= o.y and cell.x < o.x + v.x and cell.y < o.y + v.y


## One line of walk-ins from `from`: each appears there once the one before has stepped
## off it (or on the nearest free cell, if someone else stands there) and walks to its
## cell, so the line streams in together, the camera following it if `follow` (only one
## line at a time leads the camera).
func _walk_in(line: Array, from: Vector2i, follow: bool) -> void:
	var walking := {}
	for pair in line:
		var u: Unit = pair[0]
		var start := free_cell(u, from)
		u.set_cell(start if start != Vector2i(-1, -1) else pair[1])
		var at := u.cell
		_arrive(u)
		if not follow:
			battle.unfollowed.append(u)
		walking[u] = true
		var walk := func() -> void:
			await _walk(u, pair[1], follow)
			battle.unfollowed.erase(u)
			walking.erase(u)
		walk.call()
		# The next one appears once this one is off the start cell.
		while walking.has(u) and at != pair[1] and Vector2i((u.position / BattleMap.TILE).round()) == at:
			await get_tree().process_frame
	while not walking.is_empty():
		await get_tree().process_frame
	_walking -= 1
	if _walking == 0:
		_walked.emit()


## A spawned unit joins the map; one on the player's side (not a guest) joins the
## army when the chapter is won, like a recruit. One taken off the map comes back.
func _arrive(u: Unit) -> void:
	if u.escaped:
		_bring_back(u)
		return
	battle.units_root.add_child(u)
	if u.team == Unit.Team.PLAYER and not u.guest:
		u.biography.append(Text.entry("Joined the army at {map}.", {"map": battle.actions.map_title()}))


## Walks `u` to `cell`, or with no path to it, to the free cell it can get to nearest
## it (put there at once when skipping). With `follow`, the camera follows it and stays
## on it after.
func _walk(u: Unit, cell: Vector2i, follow: bool) -> void:
	if cell == Vector2i(-1, -1):
		return
	var reach: Dictionary = battle.map.get_reachable(u, battle.units(), 999.0)
	if not reach.parents.has(cell):
		cell = _nearest_reachable(u, cell, reach.cells)
	var path: Array[Vector2i] = []
	if not skipping and cell != u.cell:
		path = battle.map.build_path(reach.parents, u.cell, cell)
	if path.is_empty():
		u.set_cell(cell)
	else:
		await u.move_along(path)
	if follow:
		battle.cursor.cell = cell


## Of the cells `u` can get to (`cells`, with what it costs), the free one nearest
## `cell` (the cheapest to get to among equals); where it stands if none is nearer.
func _nearest_reachable(u: Unit, cell: Vector2i, cells: Dictionary) -> Vector2i:
	var best := u.cell
	for c: Vector2i in cells:
		if c != u.cell and battle.unit_at(c) != null:
			continue
		var d := BattleMap.distance(c, cell)
		var best_d := BattleMap.distance(best, cell)
		if d < best_d or d == best_d and cells[c] < cells.get(best, INF):
			best = c
	return best


## The cell nearest `cell` (itself if it's free) that `u` can stand on, with nobody
## else on it and not in `taken`; (-1, -1) if there's none.
func free_cell(u: Unit, cell: Vector2i, taken: Array[Vector2i] = []) -> Vector2i:
	var there := battle.unit_at(cell)
	if (there == null or there == u) and not taken.has(cell) and battle.can_stand_on(u, cell):
		return cell
	return battle.nearest_free_cell(u, cell, taken)


## The warp effect: the unit flares up in light and vanishes, or (`arriving`) appears
## out of it (instant when skipping).
func _warp(u: Unit, arriving: bool) -> void:
	const FLARE := Color(2.5, 2.4, 3.0, 1.0)
	if skipping:
		u.modulate = Color.WHITE if arriving else Color(1, 1, 1, 0)
		return
	Sound.play("spell")  # until there's a warp sound
	var tw := create_tween()
	if arriving:
		u.modulate = Color(FLARE, 0.0)
		tw.tween_property(u, "modulate", FLARE, 0.2)
		tw.tween_property(u, "modulate", Color.WHITE, 0.25)
	else:
		tw.tween_property(u, "modulate", FLARE, 0.2)
		tw.tween_property(u, "modulate", Color(FLARE, 0.0), 0.25)
	await tw.finished
	if not arriving:
		u.modulate = Color(1, 1, 1, 0)


# --- Stage (@stage): another map shown as a set ------------------------------------------

## Shows map `id`'s terrain and objects in place of this one's, with this map's units
## put away; @spawn adds that map's event units and groups, @cast stand-ins. See
## _stage_off.
func _stage_on(id: String) -> void:
	if not Levels.DATA.has(id) and not Chapters.DATA.has(id):
		push_error("event: @stage %s: no such map" % id)
		return
	if not _stage.is_empty():
		_stage_off()
	var map := battle.map
	var units := battle.units_root.get_children()
	for u in units:
		battle.units_root.remove_child(u)
	_stage = {"units": units, "grid": map.grid.duplicate(), "tile_hp": map.tile_hp.duplicate(),
		"tile_hp_overrides": map.tile_hp_overrides,
		"objects": map.objects.duplicate(true), "objective": Objectives.of(Levels.get_level(Levels.selected)),
		"fallen_names": battle.fallen_names.duplicate(), "campaign_deaths": battle.campaign_deaths.duplicate(true),
		"marked": battle.marked.duplicate(), "lent": battle.lent.duplicate(), "event_units": event_units,
		"groups": groups, "cursor": battle.cursor.cell}
	var level := Levels.get_level(id)
	map.load_layout(level.layout, level.get("tile_hp", {}))
	map.load_objects(level.get("objects", []), Objectives.of(level))
	event_units = level.get("event_units", {})
	groups = level.get("groups", {})
	battle.camera.setup(map.cols, map.rows)
	battle.cursor.cell = Vector2i(map.cols / 2, map.rows / 2)
	battle.camera.snap(battle.cursor.cell)
	battle.refresh_threat()


## Ends the stage: its units are gone, and the map is as it was (units, terrain,
## objects, who fell); flags and gold changes stay.
func _stage_off() -> void:
	for u in battle.units_root.get_children():
		battle.units_root.remove_child(u)
		u.queue_free()
	var map := battle.map
	map.load_layout(_stage.grid, _stage.tile_hp_overrides)
	map.tile_hp = _stage.tile_hp
	map.load_objects([], _stage.objective)
	map.objects = _stage.objects
	for u: Node in _stage.units:
		battle.units_root.add_child(u)
	battle.fallen_names.assign(_stage.fallen_names)
	battle.campaign_deaths.assign(_stage.campaign_deaths)
	battle.marked.assign(_stage.marked)
	battle.lent.assign(_stage.lent)
	event_units = _stage.event_units
	groups = _stage.groups
	battle.camera.setup(map.cols, map.rows)
	battle.cursor.cell = _stage.cursor
	battle.camera.snap(battle.cursor.cell)
	_stage = {}
	battle.refresh_threat()


## Whether a @stage shows (nothing on it counts: no EXP, no events).
func staging() -> bool:
	return not _stage.is_empty()


## @cast: a stand-in for `unit_name` (a unit of this map, or of the army) on the stage
## at `cell`, looking and fighting the same.
func _cast(unit_name: String, cell: Vector2i) -> void:
	if _stage.is_empty():
		push_error("event: @cast %s: only on a @stage" % unit_name)
		return
	var record := {}
	for u: Node in _stage.get("units", []):
		if u is Unit and u.unit_name == unit_name:
			record = SaveGame.unit_to_dict(u)
	if record.is_empty() and Campaign.active:
		record = Campaign.army_unit(unit_name)
	if record.is_empty():
		push_error("event: @cast %s: no such unit here or in the army" % unit_name)
		return
	var u := SaveGame.unit_from_dict(record)
	u.has_acted = false
	battle.units_root.add_child(u)
	u.set_cell(free_cell(u, cell))


## The unit `u` switches to the player's side for good (it joins the campaign army
## when the chapter is won). It can't act until the next player phase.
func recruit(u: Unit) -> void:
	# It can act the turn it joins (a guest stops being one: it's the army's now).
	u.team = Unit.Team.PLAYER
	u.guest = false
	u.has_acted = false
	# It leaves its post: its AI's temporary skills (Anchored, Dormant) go; the map's own stay.
	for skill: String in u.ai.get("temporary", []) + ["Dormant"]:
		u.temporary_skills.erase(skill)
	u.set_class(u.unit_class)
	u.biography.append(Text.entry("Joined the army at {map}.", {"map": battle.actions.map_title()}))
	# A generic steps out of the crowd: its real name and face show from now on, and
	# its biography keeps what it was known as.
	if u.generic:
		var was := u.display_name()
		var from: String = Affiliations.get_data(u.affiliation).get("name", "")
		u.generic = false
		u.unit_name = _recruit_key(u)
		var text := "Known as {title} ({affiliation}) before joining." if from != "" else "Known as {title} before joining."  # i18n
		u.biography.append(Text.entry(text, {"title": was, "affiliation": from}))
	u.popup(tr("Joined!"), Color.GOLD)
	u.queue_redraw()
	battle.refresh_threat()


## A recruited generic's unit_name: its name + "#n", the first n no unit here, in the
## army or among the fallen has. The "#" keeps it apart from every authored name, so two
## Kyles (or a recruit and a story character) never share one; it shows as its name.
func _recruit_key(u: Unit) -> String:
	var taken := {}
	for other in battle.units():
		taken[other.unit_name] = true
	for d: Dictionary in Campaign.army:
		taken[d.unit_name] = true
	for f: Dictionary in Campaign.fallen:
		taken[f.unit.unit_name] = true
	var n := 1
	while taken.has("%s#%d" % [u.real_name(), n]):
		n += 1
	return "%s#%d" % [u.real_name(), n]


## A unit on the map by name (any side), or null.
func find_unit(unit_name: String) -> Unit:
	for u in battle.units():
		if u.unit_name == unit_name:
			return u
	return null


## An army unit @remove or @clear took off the map this chapter, or null.
func off_map_unit(unit_name: String) -> Unit:
	for u in battle.units_root.get_children():
		if u is Unit and u.alive and u.escaped and u.unit_name == unit_name:
			return u
	return null


## Whether @clear `c` takes `u` off the map.
func _cleared(u: Unit, c: Array) -> bool:
	if c[3].has(u.unit_name):
		return false
	match c[1]:
		"side":
			return u.team == c[2]
		"group":
			return u.group == c[2]
	return true


## Takes `u` off the map for @remove and @clear. An army unit (or a lent one) stays in
## the army as it is now: off the map like an escaped unit, kept by the suspend save
## and the chapter's end, until @place, @warp or @spawn brings it back. The rest go.
func _take_off(u: Unit) -> void:
	if u.team == Unit.Team.PLAYER and not u.guest or battle.lent.has(u):
		u.escaped = true
		u.visible = false
	else:
		battle.units_root.remove_child(u)
		u.queue_free()


## An off-map unit (see _take_off) back on the map, on the cell it was given.
func _bring_back(u: Unit) -> void:
	u.escaped = false
	u.visible = true
	u.modulate = Color.WHITE


## Portrait data for a speaker: a unit's portrait (with its colors and token letter
## for the placeholder, if it has none), or a neutral placeholder for labels with no
## unit ("Messenger", translated like the lines).
func _speaker(speaker_name: String) -> Dictionary:
	for u in battle.all_units():
		if u.unit_name == speaker_name:
			var color: Color = Factions.color_of(u)
			return {"name": speaker_name, "color": color, "letter": u.token_letter(), "portrait": u.portrait_texture()}
	var label := tr(speaker_name)
	return {"name": label, "color": Color(0.45, 0.45, 0.5), "letter": label.left(1)}


## A speaker keeps the slot it already has (@enter, or an earlier line); a new one
## takes the left or right slot (DialogueBox.LEFT / RIGHT), opposite the side of
## whoever spoke last.
func _slot_for(speaker_name: String) -> int:
	var dialogue := battle.ui.dialogue
	var at := dialogue.slot_of(speaker_name)
	if at >= 0:
		_last_side = 0 if at < DialogueBox.LEFT + 1 else 1
		return at
	var anyone: bool = dialogue.slots.any(func(s): return not s.is_empty())
	var side := 1 - _last_side if anyone else 0
	_last_side = side
	return DialogueBox.LEFT if side == 0 else DialogueBox.RIGHT
