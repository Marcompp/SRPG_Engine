extends "res://tests/test_base.gd"
## Map events: dialogue and cutscenes.


# --- Events: dialogue and cutscenes -------------------------------------------


func test_event_script_parsing() -> void:
	var r: Dictionary = EventScript.parse("""
# a comment
== start ==
Lord: Hello there.
@narrate Dawn.
@move Bandit King (10, 4)
@give Lord, Masterwork Sword
@camera (3, 4)
@wait 0.5
== turn 3, enemy | repeat | if seen | unless gone ==
Messenger: Hurry!
== talk Lord, Thief ==
@recruit Thief
== battle Lord, Bandit King ==
== death Rider ==
""")
	check_eq(r.errors, [], "no errors")
	check_eq(r.events.size(), 5, "five events")
	var start: Dictionary = r.events[0]
	check_eq(start.script, [["say", "Lord", "Hello there."], ["narrate", "Dawn."],
		["move", "Bandit King", Vector2i(10, 4), true], ["give", "Lord", "Masterwork Sword"], ["camera", Vector2i(3, 4)],
		["wait", 0.5]], "commands parsed")
	var turn: Dictionary = r.events[1]
	check_eq(turn.args, [3, 3, "enemy"], "turn (from, to) and phase")
	check(turn.repeat and turn["if"] == ["seen"] and turn.unless == ["gone"], "options")
	check_eq(r.events[3].args, ["Lord", "Bandit King"], "names with spaces")
	var face := EventScript.parse("== caught Pell ==
@face Thief, Lord
@face Thief, (3, 4)
@face Thief, up
")
	check_eq(face.errors, [], "caught and @face parse")
	check_eq(face.events[0].script, [["face", "Thief", "Lord"], ["face", "Thief", Vector2i(3, 4)], ["face", "Thief", "up"]],
		"@face: a unit, a cell or a way")
	# Mistakes are reported with line numbers.
	r = EventScript.parse("Lord: no header\n== dance ==\n== start ==\n@fly away\nno colon here\n@move Thief")
	check_eq(r.errors.size(), 5, "every mistake reported: %s" % [r.errors])
	var wake := EventScript.parse("== wake ==
@flag any
== wake Hobb ==
@flag hobb
")
	check(wake.errors.is_empty() and wake.events.size() == 2, "wake: any sleeper, or a named one")
	wake = EventScript.parse("== wake Hobb, Tull ==
")
	check(wake.errors[0].contains("at most one"), "but only one")
	check(r.errors[0].begins_with("line 1:"), "with its line number")
	# Every event file in the project parses cleanly.
	for file in DirAccess.get_files_at(BattleEvents.EVENTS_DIR):
		if file.ends_with(".txt"):
			var result: Dictionary = EventScript.parse(FileAccess.get_file_as_string(BattleEvents.EVENTS_DIR + file))
			check_eq(result.errors, [], "events/%s parses" % file)


func test_event_ids() -> void:
	var r: Dictionary = EventScript.parse("""
== start ==
== turn 2 ==
== turn   2 | repeat ==
== turn 2 | id taunt ==
== death Rider ==
""")
	check_eq(r.errors, [], "no errors")
	check_eq(r.events.map(func(e): return e.id), ["start#1", "turn 2#1", "turn 2#2", "taunt", "death Rider#1"],
		"header text and count, spaces collapsed, options left out; or the id given")
	check(not r.events[0].has("head"), "no parsing leftovers")
	check_eq(EventScript.parse("== start | id a ==\n== turn 1 | id a ==").errors.size(), 1, "ids are unique")
	check_eq(EventScript.parse("== start | id two words ==").errors.size(), 1, "ids are one word")
	# Events added to a map's (load_text) count past the ids it already has.
	var added: Dictionary = EventScript.parse("== start ==\n== turn 1 | id taunt ==", ["start#1", "taunt"])
	check_eq(added.events[0].id, "start#2", "a default id counts past one in use")
	check_eq(added.errors.size(), 1, "an explicit id in use is an error")
	# Editing a file keeps the ids of the events whose header didn't change.
	var edited: Dictionary = EventScript.parse("== turn 5 ==\n== start ==\n== turn 2 ==")
	check_eq(edited.events[1].id, "start#1", "an event added before another keeps its id")
	# Fired events are remembered by id, so they stay fired after a reload.
	await start_level("great_valley")
	check(b.events.fired.has("start#1"), "fired by id")
	var saved: Dictionary = SaveGame.capture(b)
	b.events.load_for("great_valley")
	b.events.fired = saved.events_fired.duplicate()
	check(not b.events._ready_to_run(0), "a once-only event that ran doesn't run again")
	# Events in the level data get one by position, unless they name one.
	var data := EventScript.from_data([{"trigger": "start"}, {"id": "named", "trigger": "start"}])
	check_eq(data.map(func(e): return e.id), ["events[0]", "named"], "level data events")


func test_event_conditions() -> void:
	for bad in ["", "gold >", "gold > lots", "alive", "alarm < \"a\"", "and", "(alarm", "side Ember == banana",
			"choice", "alarm == maybe", "a b", "turn"]:
		check(EventCondition.parse(bad).error != "", "\"%s\" doesn't parse" % bad)
	check_eq(EventScript.parse("== start | if gold ==").errors.size(), 1, "a header condition is checked")
	check_eq(EventScript.parse("== start | if bridge_held ==").errors, [], "a plain flag still works")
	await start_level("great_valley")
	var ev: BattleEvents = b.events
	var holds := func(text: String) -> bool: return EventCondition.holds(text, ev)
	# Flags and values; a flag never set is false, 0 or "".
	check(not holds.call("alarm") and holds.call("alarm < 2") and holds.call("alarm == false")
		and holds.call("alarm != \"x\""), "unset flags")
	ev.set_flag("alarm", 3)
	ev.set_flag("ending", "spared")
	ev.set_flag("campaign.hired", true)
	check(holds.call("alarm") and holds.call("alarm >= 3") and not holds.call("alarm > 3"), "numbers")
	check(holds.call("ending == \"spared\"") and not holds.call("ending == 3"), "text, and types never mix")
	check(holds.call("campaign.hired") and not holds.call("hired"), "campaign flags are their own")
	ev.set_flag("zero", 0)
	check(not holds.call("zero"), "0 is false")
	# not, and, or, parentheses.
	check(holds.call("alarm or nothing and nothing"), "and before or")
	check(not holds.call("(alarm or nothing) and nothing"), "parentheses")
	check(holds.call("not nothing and not (alarm < 1)"), "not")
	# The game's own facts.
	b.gold = 3000
	b.turn = 4
	check(holds.call("gold >= 3000 and not gold > 3000") and holds.call("turn == 4"), "gold and turn")
	check(holds.call("alive Ember") and holds.call("alive \"Wyrm\"") and not holds.call("alive Nobody"), "alive")
	check(holds.call("deployed Ember") and not holds.call("deployed Wyrm"), "deployed: on the player's side")
	check(holds.call("in_army Ember"), "in_army: a player unit on the map counts")
	check(holds.call("side Wyrm == enemy") and holds.call("side Ember != enemy"), "side")
	check(not holds.call("dead Wyrm"), "not dead yet")
	b.fallen_names.append("Wyrm")
	check(holds.call("dead Wyrm"), "dead: fell on this map")
	check(not holds.call("resting Ember"), "nobody rests outside a campaign")
	ev.choice = "Yes"
	check(holds.call("choice == \"Yes\""), "choice")
	# Header conditions decide whether an event runs.
	ev.load_text("== turn 6 | if alarm >= 3 and alive Ember ==\n@flag ran\n== turn 6 | unless alarm ==\n@flag not_ran\n")
	await ev.on_turn(6, "player")
	check(ev.flags.has("ran") and not ev.flags.has("not_ran"), "if and unless with conditions")


func test_set_and_campaign_flags() -> void:
	var r: Dictionary = EventScript.parse("""== start ==
@set alarm = 3
@set alarm += 2
@set campaign.ending = "spared"
@set campaign.met = true
@flag campaign.seen
@unset alarm
""")
	check_eq(r.errors, [], "@set, @unset and campaign flags parse")
	check_eq(r.events[0].script[2], ["set", "campaign.ending", "=", "spared"], "a text value")
	for bad in ["@set alarm += \"a\"", "@set gold = 1", "@set alarm", "@flag two words", "@unset", "@set a = b"]:
		check_eq(EventScript.parse("== start ==\n" + bad).errors.size(), 1, "\"%s\" is an error" % bad)
	# Campaign flags: the chapter starts from the campaign's, keeps them if won.
	Campaign.select("princess")
	await start_chapter(0)
	Campaign.flags = {"old": 1}
	b.events.load_for(Levels.selected)
	check_eq(b.events.campaign_flags, {"old": 1}, "the chapter starts from the campaign's flags")
	await b.events.run([["set", "count", "+=", 2], ["set", "count", "-=", 1], ["set", "campaign.ending", "=", "spared"],
		["set", "campaign.old", "+=", 1]])
	check_eq(b.events.flags.get("count"), 1, "+= and -= count from 0")
	check_eq(Campaign.flags, {"old": 1}, "nothing reaches the campaign before the chapter is won")
	var saved: Dictionary = SaveGame.capture(b)
	check_eq(saved.event_campaign_flags, {"old": 2, "ending": "spared"}, "in the suspend save")
	await b.events.run([["unset", "count"]])
	check(not b.events.flags.has("count"), "@unset")
	b.battle_result = "victory"
	Campaign.finish_chapter(b)
	check_eq(Campaign.flags, {"old": 2, "ending": "spared"}, "kept when the chapter is won")
	Campaign.flags = {}
	check(Campaign.load_save(), "campaign saved")
	check_eq(Campaign.flags, {"old": 2, "ending": "spared"}, "and saved with the army")
	Campaign.active = false


func test_script_flow_parsing() -> void:
	var r: Dictionary = EventScript.parse("""== start ==
@if gold >= 3000
  @if alive Klaus
    @flag a
  @end
@elif alarm
  @flag b
@else
  @flag c
@end
@choice Hire him? | Yes | No
@run hire
@stop
== scene hire ==
@flag hired
== turn 3-9 ==
== turn 12+, enemy ==
== turn 2-4 | once ==
== flag alarm >= 3 and not calm ==
""")
	check_eq(r.errors, [], "flow parses")
	var script: Array = r.events[0].script
	check_eq(script[0], ["if", [["gold >= 3000", [["if", [["alive Klaus", [["flag", "a"]]]]]]],
		["alarm", [["flag", "b"]]], ["", [["flag", "c"]]]]], "blocks nest: branches with their commands")
	check_eq(script.slice(1), [["choice", "Hire him?", ["Yes", "No"]], ["run", "hire"], ["stop"]], "choice, run, stop")
	check_eq(r.events[1].id, "hire", "a scene's name is its id")
	check(r.events[2].args == [3, 9, "player"] and r.events[2].repeat, "a range repeats")
	check_eq(r.events[3].args, [12, -1, "enemy"], "an open range")
	check(not r.events[4].repeat, "unless once")
	check_eq(r.events[5].args, ["alarm >= 3 and not calm"], "a flag event's condition")
	for bad in ["== start ==\n@if alarm", "== start ==\n@end", "== start ==\n@else", "== start ==\n@if a\n@else\n@else\n@end",
			"== start ==\n@if a\n@else b\n@end", "== start ==\n@if gold >\n@end", "== start ==\n@choice Pick? | Only",
			"== start ==\n@run nowhere", "== scene two words ==", "== scene a | id b ==", "== turn 9-3 ==",
			"== turn soon ==", "== flag alive Klaus ==", "== flag gold > ==", "== start ==\n@stop now"]:
		check_eq(EventScript.parse(bad).errors.size(), 1, "\"%s\" is one error" % bad.replace("\n", " / "))
	check_eq(EventScript.parse("== start ==\n@if a\n== turn 2 ==\n@flag x").events[1].script, [["flag", "x"]],
		"an unclosed @if doesn't swallow the next event")
	check_eq(EventScript.parse("== start ==\n@run hire", ["hire"]).errors, [], "@run of a scene already loaded")


func test_script_flow_runs() -> void:
	await start_level("great_valley")
	var ev: BattleEvents = b.events
	check_eq(ev.load_text("""== scene greet ==
@set greeted += 1
== scene halt ==
@flag halted
@stop
@flag after_stop
== flag alarm >= 2 ==
@set rang += 1
@flag chained
== flag chained ==
@flag chain_end
== flag again | repeat ==
@set again_count += 1
== turn 3-4 ==
@set ranged += 1
== turn 6+, enemy | once ==
@set late += 1
"""), [], "events load")
	# Branches.
	b.gold = 5000
	await ev.run(EventScript.parse("== start ==\n@if gold >= 9000\n@flag rich\n@elif gold >= 3000\n@flag comfy\n" +
		"@else\n@flag poor\n@end").events[0].script)
	check(ev.flags.has("comfy") and not ev.flags.has("rich") and not ev.flags.has("poor"), "the first branch that holds")
	# @run plays a scene inline, every time; @stop ends the whole scene, scenes it ran too.
	await ev.run([["run", "greet"], ["run", "greet"]])
	check_eq(ev.flags.get("greeted"), 2, "@run, twice")
	await ev.run([["run", "halt"], ["flag", "after_run"]])
	check(ev.flags.has("halted") and not ev.flags.has("after_stop") and not ev.flags.has("after_run"), "@stop")
	await ev.run([["flag", "next_scene"]])
	check(ev.flags.has("next_scene"), "the next scene runs as usual")
	# Flag events: right after the scene that made them true, chains included, once.
	await ev.run([["set", "alarm", "=", 1]])
	check(not ev.flags.has("rang"), "not while false")
	await ev.run([["set", "alarm", "+=", 1]])
	check(ev.flags.get("rang") == 1 and ev.flags.has("chain_end"), "when it turns true, and the flag events it sets off")
	await ev.run([["set", "alarm", "+=", 1]])
	check_eq(ev.flags.get("rang"), 1, "once: still true isn't turning true")
	# A repeating flag event runs each time it turns true again.
	await ev.run([["flag", "again"]])
	await ev.run([["flag", "other"]])
	await ev.run([["unset", "again"]])
	await ev.run([["flag", "again"]])
	check_eq(ev.flags.get("again_count"), 2, "repeat: each time it turns true")
	# Turn ranges.
	for turn in range(1, 9):
		await ev.on_turn(turn, "player")
		await ev.on_turn(turn, "enemy")
	check_eq(ev.flags.get("ranged"), 2, "each turn of the range")
	check_eq(ev.flags.get("late"), 1, "an open range with once: the first turn only")
	# @choice: a menu; its answer goes into the choice condition.
	var asking: Array = EventScript.parse("== start ==\n@choice Hire him? | Yes | No\n@if choice == \"Yes\"\n@flag hired\n" +
		"@else\n@flag declined\n@end").events[0].script
	var scene := func() -> void: await ev.run(asking)
	scene.call()  # not awaited: it waits for the pick below
	await process_frame
	check_eq(b.state, b.State.CHOICE, "the choice is asked")
	check_eq(b.ui.menu_options, ["Yes", "No"] as Array[String], "with its options")
	await press(KEY_DOWN)
	await press(KEY_Z)
	while b.state != b.State.IDLE:
		await process_frame
	check(ev.flags.has("declined") and not ev.flags.has("hired"), "the answer picked")
	# A suspend keeps flag events from running again for what already happened.
	SaveGame.restore(b, SaveGame.capture(b))
	await ev.run([["flag", "noise"]])
	check_eq(ev.flags.get("rang"), 1, "after a reload, a flag already true doesn't count as turning true")


func test_unit_commands_parsing() -> void:
	var r: Dictionary = EventScript.parse("""== talk Iris & Justin ==
@move Thief (3, 4) | no camera
@move Thief (3, 4)
@place Thief (5, 6)
@warp Bandit King (1, 2)
@spawn Raider
@spawn Raider (12, 3) | from (12, 0) | announce
@spawn group cafe_ambush | warp
@guest Landbert
@rest Klaus
@rest Klaus, 2
@unrest Klaus
@remove Iris | no camera
@spawn group dooor | no camera
@camera Elma
""")
	check_eq(r.errors, [], "unit commands parse")
	var e: Dictionary = r.events[0]
	check(e.either and e.args == ["Iris", "Justin"], "talk A & B: either can start it")
	check_eq(e.script, [["move", "Thief", Vector2i(3, 4), false], ["move", "Thief", Vector2i(3, 4), true],
		["place", "Thief", Vector2i(5, 6)], ["warp", "Bandit King", Vector2i(1, 2)], ["spawn", "Raider", null, {}],
		["spawn", "Raider", Vector2i(12, 3), {"from": Vector2i(12, 0), "announce": true}],
		["spawn_group", "cafe_ambush", {"warp": true}], ["guest", "Landbert"], ["rest", "Klaus", -1],
		["rest", "Klaus", 2], ["unrest", "Klaus"], ["remove", "Iris", false, false],
		["spawn_group", "dooor", {"no camera": true}], ["camera", "Elma"]], "commands")
	r = EventScript.parse("== start ==\n@spawn Raider (1, 1) | from (0, 0) | warp\n@spawn Raider | sideways\n@place Thief\n" +
		"@move Thief (1, 1) | quietly\n@rest Klaus, 0\n@spawn group\n== talk Iris & ==")
	check_eq(r.errors.size(), 7, "bad unit commands are errors: %s" % [r.errors])


func test_unit_commands_run() -> void:
	var ev: BattleEvents = b.events
	var lord := unit_named("Lord")
	# Characters: the commands below find them by name.
	var brute := {"class": "Brute", "generic": false, "items": ["Cheap Axe"], "hp": 20, "str": 5, "dex": 4, "agi": 3, "lck": 0, "def": 2, "mov": 5}
	ev.event_units = {"Raider": brute.merged({"cell": Vector2i(4, 2)}), "Ted": brute.merged({"team": "player"})}
	ev.groups = {"stairs": [brute.merged({"name": "Up", "cell": Vector2i(5, 6), "from": Vector2i(3, 6)}),
		brute.merged({"name": "Down", "cell": Vector2i(5, 6), "from": Vector2i(3, 6)}),
		brute.merged({"name": "Side", "cell": Vector2i(4, 6), "from": Vector2i(6, 2)})]}
	# @camera to a unit: the view goes where it stands.
	b.cursor.cell = Vector2i.ZERO
	await ev._exec([["camera", "Lord"]])  # inside a scene (run() puts the cursor back after)
	check_eq(b.cursor.cell, lord.cell, "@camera Lord pans to the Lord")
	# Appearing where it stands: someone on the cell blocks it.
	var lord_cell := lord.cell
	lord.set_cell(Vector2i(4, 2))
	await ev.run([["spawn", "Raider", null, {}]])
	check(ev.find_unit("Raider") == null, "a unit on its cell keeps it from appearing")
	lord.set_cell(lord_cell)
	await ev.run([["spawn", "Raider", null, {}]])
	var raider := ev.find_unit("Raider")
	check(raider != null and raider.cell == Vector2i(4, 2), "on its entry's cell")
	check(raider != null and not raider.has_acted, "an enemy arriving in the player phase acts in its own")
	# Walking in: the nearest free cells, from the same cell one after another.
	await ev.run([["spawn_group", "stairs", {}]])
	var cells := ["Up", "Down", "Side"].map(func(n): return ev.find_unit(n).cell if ev.find_unit(n) else null)
	check_eq(cells, [Vector2i(5, 6), Vector2i(5, 5), Vector2i(4, 6)], "the group walked to its cells (or the nearest free ones)")
	check(b.state == Battle.State.IDLE and ev._walking == 0, "everyone arrived before the scene went on")
	# Blocked from cell for a walk-in: it starts next to it instead.
	var down := ev.find_unit("Down")
	await ev.run(EventScript.parse("== start ==\n@spawn Raider (6, 6) | from (5, 6)").events[0].script)
	check_eq(ev.battle.units().filter(func(u): return u.unit_name == "Raider").size(), 2, "a walk-in isn't blocked")
	# Joining and guests.
	await ev.run([["spawn", "Ted", Vector2i(3, 2), {}]])
	var ted := ev.find_unit("Ted")
	check(ted != null and ted.team == Unit.Team.PLAYER and not ted.guest and not ted.has_acted, "a player unit can act at once")
	check(ted != null and Text.render(ted.biography[-1]).begins_with("Joined the army"), "and joins the army")
	await ev.run([["guest", "Up"]])
	var up := ev.find_unit("Up")
	check(up.team == Unit.Team.PLAYER and up.guest, "@guest")
	check(not EventCondition.holds("deployed Up", ev), "a guest isn't deployed")
	# @move to an occupied cell: the nearest free one; no camera.
	await ev.run([["move", "Up", lord.cell, false]])
	check_eq(BattleMap.distance(up.cell, lord.cell), 1, "@move next to the unit on its cell")
	check(b.unfollowed.is_empty(), "the camera follows units again after")
	# @move somewhere it can't get to: it walks to the nearest cell it can, not onto it.
	var walled := Vector2i(9, 7)
	for d in BattleMap.DIRS:
		b.map.set_terrain(walled + d, "X")
	b.map.set_terrain(walled, "_")
	await ev.run([["move", "Up", walled, false]])
	check(up.cell != walled, "@move doesn't put a unit somewhere walled off")
	check_eq(BattleMap.distance(up.cell, walled), 2, "it walks to the nearest cell it can reach")
	await ev.run([["place", "Side", Vector2i(5, 2)], ["warp", "Down", Vector2i(6, 2)]])
	check(ev.find_unit("Side").cell == Vector2i(5, 2) and down.cell == Vector2i(6, 2), "@place and @warp")
	check_eq(down.modulate.a, 1.0, "the warp leaves the unit visible")
	# Resting.
	await ev.run([["rest", "Klaus", 2], ["unrest", "Archer"]])
	check(EventCondition.holds("resting Klaus", ev) and not EventCondition.holds("resting Archer", ev), "@rest and @unrest")
	check_eq(SaveGame.capture(b).event_rest_changes, {"Klaus": 2, "Archer": 0}, "saved in the suspend")
	# Talk A & B: either one starts it.
	make_characters("Thief")
	var thief := unit_named("Thief", Unit.Team.ENEMY)
	check_eq(ev.load_text("== talk Lord & Thief ==\n@flag either_talk"), [], "talk loads")
	check(ev.talk_partners(thief).has(lord) and ev.talk_partners(lord).has(thief), "both can talk")
	await ev.run_talk(thief, lord)
	check(ev.flags.has("either_talk") and ev.talk_partners(lord).is_empty(), "the second one starts it, once")


func test_clear_parsing() -> void:
	var r: Dictionary = EventScript.parse("== start ==\n@clear enemy\n@clear purple | warp\n@clear group cafe_ambush\n"
		+ "@clear all | except Iris, Justin | warp")
	check_eq(r.errors, [], "@clear parses")
	check_eq(r.events[0].script, [["clear", "side", Unit.Team.ENEMY, [], false], ["clear", "side", Unit.Team.OTHER, [], true],
		["clear", "group", "cafe_ambush", [], false], ["clear", "all", "", ["Iris", "Justin"], true]], "sides, groups, all, except, warp")
	r = EventScript.parse("== start ==\n@clear\n@clear everyone\n@clear enemy | except\n@clear enemy | loudly\n@clear group")
	check_eq(r.errors.size(), 5, "bad @clear lines are errors: %s" % [r.errors])


func test_clear_runs() -> void:
	var ev: BattleEvents = b.events
	var script := func(text: String) -> Array: return EventScript.parse("== start ==\n" + text).events[0].script
	var brute := {"class": "Brute", "items": ["Cheap Axe"], "hp": 20, "str": 5, "dex": 4, "agi": 3, "lck": 0, "def": 2, "mov": 5}
	ev.groups = {"ambush": [brute.merged({"name": "Raider", "cell": Vector2i(4, 2)}),
		brute.merged({"name": "Raider", "cell": Vector2i(5, 2)})]}
	ev.event_units = {"Ted": brute.merged({"team": "player", "cell": Vector2i(3, 2)})}
	await ev.run([["spawn_group", "ambush", {}], ["spawn", "Ted", null, {}]])
	var enemies: int = b.units_of(Unit.Team.ENEMY).size()
	await ev.run(script.call("@clear group ambush"))
	check(ev.find_unit("Raider") == null and b.units_of(Unit.Team.ENEMY).size() == enemies - 2, "@clear group: its units only")
	# Army units taken off the map stay in the army as they are.
	var ted := ev.find_unit("Ted")
	ted.exp_points = 42
	await ev.run(script.call("@clear player | except Lord | warp"))
	check(ev.find_unit("Lord") != null, "except: the Lord stays")
	check(ev.find_unit("Ted") == null and ev.off_map_unit("Ted") == ted, "Ted is off the map, not gone")
	check(b.all_units().has(ted), "so the chapter's end keeps him (Campaign.finish_chapter)")
	var saved: Array = SaveGame.capture(b).units.filter(func(d): return d.unit_name == "Ted")
	check(saved.size() == 1 and saved[0].escaped, "and so does the suspend save")
	# And come back with @spawn (no event_units entry needed), @place or @warp.
	ev.event_units = {}
	await ev.run(script.call("@spawn Ted (6, 6)"))
	check(ev.find_unit("Ted") == ted and ted.cell == Vector2i(6, 6), "@spawn brings the same unit back")
	check(ted.visible and ted.modulate.a == 1.0 and ted.exp_points == 42, "visible, as it was")
	await ev.run(script.call("@remove Ted | warp\n@warp Ted (6, 5)"))
	check(ev.find_unit("Ted") == ted and ted.cell == Vector2i(6, 5) and ted.modulate.a == 1.0, "@remove, then @warp back")
	# Anyone else is gone for good.
	await ev.run(script.call("@clear red"))
	check(b.units_of(Unit.Team.ENEMY).is_empty() and not b.all_units().any(func(u): return u.team == Unit.Team.ENEMY),
		"@clear red: the enemies are gone")


func test_map_commands() -> void:
	var r: Dictionary = EventScript.parse("""== start ==
@gold +3000
@gold -500
@tiles bridge
@terrain (3, 0)-(4, 0), M
@win
@lose
@theme player, enemy_phase
@theme green, default
""")
	check_eq(r.errors, [], "map commands parse")
	check_eq(r.events[0].script, [["gold", 3000], ["gold", -500], ["tiles", "bridge"],
		["terrain", [Vector2i(3, 0), Vector2i(4, 0)], "M"], ["win"], ["lose"], ["theme", "player", "enemy_phase"],
		["theme", "ally", ""]], "commands")
	r = EventScript.parse("== start ==\n@gold lots\n@tiles\n@terrain (1, 1), ?\n@win now\n@theme player, kazoo\n@theme sideways, default")
	check_eq(r.errors.size(), 6, "bad map commands are errors: %s" % [r.errors])
	var ev: BattleEvents = b.events
	# Gold, down to 0.
	b.gold = 1000
	await ev.run([["gold", 3000]])
	check_eq(b.gold, 4000, "@gold +")
	await ev.run([["gold", -5000]])
	check_eq(b.gold, 0, "@gold - stops at 0")
	# Terrain: a set from the map's tile_changes, or cells directly; the suspend keeps it.
	ev.tile_changes = {"bridge": [{"cell": Vector2i(7, 1), "terrain": "="}, {"cell": Vector2i(7, 3), "terrain": "="}]}
	await ev.run([["tiles", "bridge"], ["terrain", [Vector2i(3, 0), Vector2i(4, 0)], "M"]])
	check(b.map.terrain_key(Vector2i(7, 1)) == "=" and b.map.terrain_key(Vector2i(7, 3)) == "=", "@tiles")
	check(b.map.terrain_key(Vector2i(3, 0)) == "M" and b.map.terrain_key(Vector2i(4, 0)) == "M", "@terrain")
	check_eq(SaveGame.capture(b).grid[0].substr(3, 2), "MM", "terrain changes are in the suspend")
	# Phase themes.
	await ev.run([["theme", "player", "enemy_phase"]])
	check_eq(b.phases.phase_track(Unit.Team.PLAYER), "enemy_phase", "@theme")
	check_eq(SaveGame.capture(b).event_themes, {"player": "enemy_phase"}, "saved in the suspend")
	await ev.run([["theme", "player", ""]])
	check_eq(b.phases.phase_track(Unit.Team.PLAYER), "player_phase", "@theme default")
	# A turn's scenes play before its banner, and the phase's music starts with the
	# banner: a scene's @music ends there, and its @theme waits for it.
	b.phases.phase_side = Unit.Team.PLAYER
	b.phases.phase_music_started = false
	Sound.music("enemy_phase")
	await ev.run([["theme", "player", "ally_phase"]])
	check_eq(Sound.track, "enemy_phase", "an @theme before the banner doesn't play yet")
	await ev.run([["music", "player_phase"]])
	check(await b.phases._phase_start_effects(Unit.Team.PLAYER, "Player Phase", Color.BLUE), "phase start")
	check_eq(Sound.track, "ally_phase", "the banner starts the phase's track, over the scene's @music")
	check(b.phases.phase_music_started, "and later @themes play at once")
	await ev.run([["theme", "player", ""]])
	check_eq(Sound.track, "player_phase", "@theme default, at once")
	# A turn limit: losing when turn N ends.
	Levels.patches[Levels.selected] = {"objective": {"type": "rout", "turn_limit": 5}}
	b.turn = 5
	check_eq(Objectives.result(b), "", "turn limit: the last turn can still be played")
	check_eq(Objectives.result(b, true), "defeat", "and losing when it ends")
	check_eq(b.turn_text(), "Turn 5 / 5", "the objective window counts down")
	check(Objectives.defeat_text(Objectives.of(Levels.get_level(Levels.selected))).contains("turn 5 ends"), "defeat text")
	Levels.patches = {}
	# @win ends the map once the scene is over (the victory scene first).
	check_eq(ev.load_text("== victory ==\n@flag victory_scene"), [], "victory scene loads")
	await ev.run([["win"]])
	check_eq(Objectives.result(b), "victory", "@win decides the map")
	check(b.phases.check_game_over(), "the map is over")
	while not ev.flags.has("victory_scene"):
		await process_frame
	check_eq(b.battle_result, "victory", "won")


func test_scripted_fight() -> void:
	var r: Dictionary = EventScript.parse("== start ==\n@fight Lord, Brigand | Lord crit, Brigand miss, Lord hit 10 | with Cheap Knife\n" +
		"@fight Bandit King, Lord")
	check_eq(r.errors, [], "@fight parses")
	check_eq(r.events[0].script, [["fight", "Lord", "Brigand", [["Lord", "crit", -1], ["Brigand", "miss", -1], ["Lord", "hit", 10]],
		"Cheap Knife"], ["fight", "Bandit King", "Lord", [], ""]], "commands")
	r = EventScript.parse("== start ==\n@fight Lord\n@fight Lord, Brigand | Thief crit\n@fight Lord, Brigand | Lord kills\n" +
		"@fight Lord, Brigand | Lord miss 5")
	check_eq(r.errors.size(), 4, "bad fights are errors: %s" % [r.errors])
	var duel := await _duel()
	make_characters("Brigand")
	var lord: Unit = duel[0]
	var brig: Unit = duel[1]
	var hp := [lord.hp, brig.hp]
	await b.events.run([["fight", "Lord", "Brigand", [["Lord", "miss", -1], ["Brigand", "miss", -1]], "Cheap Knife"]])
	check_eq([lord.hp, brig.hp], hp, "forced misses")
	check_eq(lord.weapon.name, "Cheap Knife", "with the weapon named")
	check_eq(b.state, Battle.State.IDLE, "back to the map after")
	# Exact damage, and the listed strikes only, even one the rules wouldn't allow: the
	# Brigand strikes back with no weapon.
	var axe: Dictionary = brig.items.pop_front()
	await b.events.run([["fight", "Lord", "Brigand", [["Lord", "hit", 3], ["Brigand", "crit", 2]], ""]])
	check_eq([lord.hp, brig.hp], [hp[0] - 2, hp[1] - 3], "exactly the damage given, both ways")
	brig.items.push_front(axe)
	# A forced hit, a fall, and the death quote plays inside the scene.
	check_eq(b.events.load_text("== death Brigand ==\nBrigand: Ugh...\n@flag brig_quote"), [], "death quote loads")
	brig.hp = 1
	var exp_before := lord.exp_points
	await b.events.run([["fight", "Lord", "Brigand", [["Lord", "hit", -1]], ""], ["flag", "after_fight"]])
	check(not is_instance_valid(brig) or brig.hp <= 0, "the forced hit lands")
	check(b.events.flags.has("brig_quote") and b.events.flags.has("after_fight"), "the death quote, then the rest of the scene")
	check(lord.exp_points != exp_before or lord.level > 1, "EXP for the kill")
	check_eq(b.state, Battle.State.IDLE, "back to the map")


func test_presentation_parsing() -> void:
	var r: Dictionary = EventScript.parse("""== intro ==
@enter Iris, far_left
@shift Iris, mid_right
@exit Iris
@background tavern
@background off
@fade out
@fade in, 1.5
@shake 1.0
@stage witch_lair
@cast Klaus (3, 4)
@stage off
== outro ==
@narrate The end.
""")
	check_eq(r.errors, [], "presentation commands parse")
	check_eq([r.events[0].trigger, r.events[1].trigger], ["intro", "outro"], "intro and outro triggers")
	check_eq(r.events[0].script, [["enter", "Iris", 0], ["shift", "Iris", 4], ["exit", "Iris"], ["background", "tavern"],
		["background", ""], ["fade", "out", 0.5], ["fade", "in", 1.5], ["shake", 1.0], ["stage", "witch_lair"],
		["cast", "Klaus", Vector2i(3, 4)], ["stage", ""]], "commands")
	r = EventScript.parse("== intro, Iris ==\n== start ==\n@enter Iris, center\n@exit\n@background a tavern\n" +
		"@fade sideways\n@shake\n@cast Klaus")
	check_eq(r.errors.size(), 7, "bad presentation commands are errors: %s" % [r.errors])


func test_presentation_runs() -> void:
	var ev: BattleEvents = b.events
	var dialogue: DialogueBox = b.ui.dialogue
	# Six slots: @enter, @shift and @exit; a new speaker gets left, the next right.
	await ev._run_command(["enter", "Lord", 0])
	check_eq(dialogue.slots[0].get("name"), "Lord", "@enter")
	await ev._run_command(["shift", "Lord", 5])
	check(dialogue.slots[0].is_empty() and dialogue.slots[5].get("name") == "Lord", "@shift")
	check_eq(ev._slot_for("Lord"), 5, "a speaker keeps its slot")
	await ev._run_command(["exit", "Lord"])
	check(dialogue.slots.all(func(s): return s.is_empty()), "@exit")
	var first := ev._slot_for("Lord")
	dialogue.set_slot(first, ev._speaker("Lord"))
	check_eq([first, ev._slot_for("Thief")], [DialogueBox.LEFT, DialogueBox.RIGHT], "automatic slots, one a side")
	dialogue.close()
	# Background and fade: for the scene at most.
	await ev._run_command(["background", "tavern"])
	await ev._run_command(["fade", "out", 0.0])
	check(b.ui.backdrop.background == "tavern" and b.ui.backdrop.fade_amount() == 1.0, "@background, @fade out")
	check_eq(b.ui.backdrop._fade.size, b.ui._hd.root.size, "the fade covers the screen")
	check_eq(b.ui.backdrop._color.size, b.ui._hd.root.size, "and so does the background")
	await ev.run([["shake", 0.1], ["fade", "out", 0.1]])
	check(b.ui.backdrop.background == "" and b.ui.backdrop.fade_amount() == 0.0, "both cleared after a scene")
	# Warp.
	var lord := unit_named("Lord")
	await ev.run([["warp", "Lord", Vector2i(3, 2)]])
	check(lord.cell == Vector2i(3, 2) and lord.modulate == Color.WHITE, "@warp: there, and visible")
	# A stage: another map, stand-ins on it, everything back after.
	var grid: Array = b.map.grid.duplicate()
	var count: int = b.units().size()
	await ev._run_command(["stage", "great_valley"])
	check(ev.staging() and b.map.grid[0] == Levels.get_level("great_valley").layout[0], "@stage shows the map")
	check(b.units().is_empty(), "with this map's units put away")
	await ev._run_command(["cast", "Lord", Vector2i(2, 2)])
	var stand_in := ev.find_unit("Lord")
	check(stand_in != null and stand_in != lord and stand_in.level == lord.level, "@cast: a stand-in")
	check(not b.actions.gains_exp(stand_in), "no EXP on a stage")
	check_eq(ev.load_text("== death Lord ==\n@flag lord_fell"), [], "death event loads")
	stand_in.hp = 0
	await b.actions._remove_dead_and_award([stand_in] as Array[Unit], [])
	check(not ev.flags.has("lord_fell"), "nothing on a stage sets off events")
	await ev.run([["stage", "great_valley"], ["flag", "staged"]])
	check(not ev.staging() and b.map.grid == grid, "the map back after the scene")
	check(b.units().size() == count and b.units().has(lord), "and its units")
	check(not b.fallen_names.has("Lord") and b.campaign_deaths.is_empty(), "what happened on the stage is undone")
	check(ev.flags.has("staged"), "flags stay")
	# Intro and outro: on a black background.
	check_eq(ev.load_text("== intro ==\n@flag intro_ran\n== outro ==\n@flag outro_ran"), [], "interludes load")
	check(await ev.on_interlude("intro") and ev.flags.has("intro_ran"), "the intro plays")
	check_eq(b.ui.backdrop.background, "", "the map shows after it")
	b.battle_result = "victory"
	await b.phases.play_outro()
	await b.phases.play_outro()
	check(ev.flags.has("outro_ran"), "the outro plays after a win")
	b.battle_result = ""


func test_events_run_on_triggers() -> void:
	var lord := unit_named("Lord")
	make_characters("Brigand")
	make_characters("Thief")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var errors: Array = b.events.load_text("""
== talk Lord, Brigand ==
Lord: Put the axe down.
Brigand: ...Alright.
@recruit Brigand
@flag talked
== battle Brigand ==
Brigand: You'll regret this!
@flag quote
== death Thief ==
Thief: Ugh...
@flag thief_fell
== turn 2 | if talked ==
@flag turn_two
== turn 2 | unless talked ==
@flag never
""")
	check_eq(errors, [], "test events parse")
	# Talk: a menu command next to the Brigand, which recruits it.
	lord.set_cell(Vector2i(11, 2))
	await open_menu_in_place(lord)
	check(b.ui.menu_options.has("Talk"), "Talk next to the Brigand")
	await pick("Talk")
	check(b.ui._spell_label.text.contains("Talk to Brigand"), "forecast")
	await press(KEY_Z)
	check_eq(brig.team, Unit.Team.PLAYER, "recruited")
	check(not brig.has_acted, "it can act the turn it joins")
	check(not lord.has_acted and b.state == b.State.MENU, "talking doesn't end the turn")
	await pick("Wait")
	check(b.events.flags.has("talked"), "flag set")
	check(b.events.talk_targets(lord).is_empty(), "the talk runs once")
	check(Text.render(brig.biography[-1]).begins_with("Joined the army"), "biography entry")
	# Battle quote, once.
	var other := unit_named("Brigand", Unit.Team.ENEMY)
	await b.events.before_battle(lord, other)
	check(b.events.flags.has("quote"), "the quote runs before a fight with a unit of that name")
	b.events.flags.erase("quote")
	await b.events.before_battle(lord, other)
	check(not b.events.flags.has("quote"), "once")
	# Death quote.
	var thief := unit_named("Thief", Unit.Team.ENEMY)
	thief.hp = 0
	var none: Array = []
	await b.actions._remove_dead_and_award([thief] as Array[Unit], none)
	check(b.events.flags.has("thief_fell"), "death quote ran")
	# Turn events with conditions.
	await b.events.on_turn(2, "player")
	check(b.events.flags.has("turn_two") and not b.events.flags.has("never"), "if/unless")
	# Fired events and flags are saved.
	var saved: Dictionary = SaveGame.capture(b)
	check_eq(saved.event_flags, b.events.flags, "flags saved")
	check_eq(saved.events_fired, b.events.fired, "fired events saved")
	# Speakers: a unit keeps its side, the next one takes the other.
	check_eq(b.ui.dialogue.slots[0].get("name", ""), "", "the box is cleared after a scene")


## GBA order: the quote while the unit stands, then it fades, then what its death set off.
func test_death_aftermath_follows_the_fade() -> void:
	check_eq(b.events.load_text("""
== death Thief ==
Thief: Ugh...
@flag thief_fell
== flag thief_fell ==
@flag aftermath
"""), [], "events load")
	make_characters("Thief")
	var thief := unit_named("Thief", Unit.Team.ENEMY)
	var seen := {}
	thief.tree_exited.connect(func(): seen.quoted = b.events.flags.has("thief_fell"); seen.after = b.events.flags.has("aftermath"))
	thief.hp = 0
	var none: Array = []
	await b.actions._remove_dead_and_award([thief] as Array[Unit], none)
	check(seen.get("quoted", false), "the quote played before the unit left")
	check(not seen.get("after", true), "the flag event waited for it to go")
	check(b.events.flags.has("aftermath"), "and then played")


func test_face_and_ai_talk() -> void:
	var lord := unit_named("Lord")
	make_characters("Brigand")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	lord.set_cell(Vector2i(8, 2))
	var errors: Array = b.events.load_text("""
== talk Lord, Brigand ==
@flag talked
@recruit Brigand
""")
	check_eq(errors, [], "test events parse")
	# @face turns a unit for the scene; after it, it only keeps the side it faced.
	await b.events._run_command(["face", "Lord", "Brigand"])
	check(lord.facing != "", "@face turns the Lord")
	await b.events.run([["face", "Lord", "up"]])
	check_eq(lord.facing, "", "back to idle when the scene ends")
	# An AI with "talk" walks up to its Talk partner (named either way) and starts it.
	brig.ai.talk = true
	brig.set_cell(lord.cell + Vector2i(3, 0))
	await EnemyAI.take_turn(brig, b)
	check_eq(BattleMap.distance(brig.cell, lord.cell), 1, "the Brigand walks up to the Lord")
	check(b.events.flags.has("talked") and brig.team == Unit.Team.PLAYER, "and talks: recruited")
	check_eq(lord.hp, lord.max_hp, "instead of attacking")


func test_scene_camera_goes_to_the_speaker() -> void:
	await start_level("great_valley")
	var ember := unit_named("Ember")
	var wyrm := unit_named("Wyrm", Unit.Team.ENEMY)
	b.cursor.cell = ember.cell
	var h := b.get_viewport().get_visible_rect().size.y
	var cover := DialogueBox.covered()
	# Before a line, the camera brings the speaker into view above the dialogue box.
	await b.events._focus_for(["say", "Wyrm", "Rrr."])
	check_eq(b.cursor.cell, wyrm.cell, "the cursor goes to the speaker")
	check(b.camera.is_clear(wyrm.cell, 0.0, h - cover), "above the box")
	check(not b.ui.dialogue.at_top, "the box at the bottom")
	# A speaker on the bottom row: the view stays inside the map, and the box goes to the top.
	var low: Vector2i = Vector2i(wyrm.cell.x, b.map.rows - 1)
	b.events._place_box(low)
	check(b.camera.origin.y <= maxi(0, b.map.rows - b.camera.view.y), "the view stays inside the map")
	check(b.ui.dialogue.at_top, "the box goes to the top")
	check(b.camera.is_clear(low, cover, h), "and the bottom row shows below it")
	# Back up: the box stays at the top while the speaker is clear of it.
	b.events._place_box(low - Vector2i(0, 1))
	check(b.ui.dialogue.at_top, "a speaker clear of the box keeps it where it is")
	# After a scene, the cursor goes back where it was.
	b.cursor.cell = ember.cell
	await b.events.run([["face", "Wyrm", "left"]])
	check_eq(b.cursor.cell, ember.cell, "the cursor returns after the scene")
	check(not b.ui.dialogue.at_top, "the box back at the bottom after the scene")


func test_great_valley_events() -> void:
	await start_level("great_valley")
	check(b.events.events.size() >= 5, "events/great_valley.txt loaded")
	check(b.events.fired.has("start#1"), "the opening scene ran")
	check_eq(b.state, b.State.IDLE, "and the player phase started after it")
	var ember := unit_named("Ember")
	var wyrm := unit_named("Wyrm", Unit.Team.ENEMY)
	ember.set_cell(wyrm.cell + Vector2i(0, 1))
	check_eq(b.events.talk_targets(ember), [wyrm] as Array[Unit], "Ember can talk to the Wyrm")
	# Through the menu: select Ember, stay put, Talk, pick the Wyrm.
	b.cursor.cell = ember.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Talk")
	await press(KEY_Z)
	check_eq(wyrm.team, Unit.Team.PLAYER, "the Wyrm joins")
	check_eq(b.state, b.State.MENU, "talking doesn't end Ember's turn: her menu comes back")
	check(not b.ui.menu_options.has("Talk"), "without Talk")
	check(not ember.has_acted and not wyrm.has_acted, "and the Wyrm can act the turn it joins")
	await press(KEY_X)
	check_eq(b.state, b.State.MENU, "the move is committed: X doesn't undo it")
	await pick("Wait")
	check(ember.has_acted, "Wait ends it")
	check(b.events.flags.has("wyrm_joined"), "flag for the General's other quote")


func test_area_visit_and_end_events() -> void:
	var r: Dictionary = EventScript.parse("== area (1, 1)-(2, 2), (5, 5), Lord ==
== visit (3, 3) ==
== victory ==
== defeat ==")
	check_eq(r.errors, [], "headers parse")
	check_eq(r.events[0].args[0], [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(5, 5)],
		"rectangles and single cells")
	check_eq(r.events[0].args[1], "Lord", "who")
	check_eq(EventScript.parse("== visit ==").errors.size(), 1, "visit needs a cell")
	var errors: Array = b.events.load_text("""
== area (3, 2)-(4, 2), player ==
@flag reached
== area (10, 5), enemy ==
@flag enemy_reached
== victory ==
@flag won
""")
	check_eq(errors, [], "test events parse")
	# A player unit ending its move in the area: the scene plays and commits the move.
	var lord := unit_named("Lord")
	lord.set_cell(Vector2i(2, 2))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_RIGHT)
	await press(KEY_Z)
	check(b.events.flags.has("reached"), "area event on the move")
	check(b.input.move_committed, "the move can't be undone after the scene")
	await press(KEY_X)
	check_eq(lord.cell, Vector2i(3, 2), "X doesn't take the move back")
	await pick("Wait")
	# Enemies trigger area events at the end of their turn.
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	brig.set_cell(Vector2i(10, 5))
	check(await b.events.on_area(brig), "an enemy in the area")
	check(b.events.flags.has("enemy_reached"), "enemy area event")
	# Victory: the scene plays before the end screen.
	for e in b.units_of(Unit.Team.ENEMY):
		e.hp = 0
	b.phases.check_game_over()
	while b.state != b.State.GAME_OVER or not b.events.flags.has("won"):
		await process_frame
	check(b.events.flags.has("won"), "victory scene ran")
	check_eq(b.battle_result, "victory", "and the map is won")


func test_victory_scene_isnt_cut_short() -> void:
	var errors: Array = b.events.load_text("""
== victory ==
Lord: We won!
Lord: Let's go home.
@flag won
""")
	check_eq(errors, [], "test events parse")
	DialogueBox.auto_advance = false
	for e in b.units_of(Unit.Team.ENEMY):
		e.hp = 0
	b.phases.check_game_over()
	await process_frame
	check_eq(b.state, b.State.DIALOGUE, "the victory scene plays")
	# The end of the action checks again (bonus actions, Canto, the turn end).
	check(b.phases.check_game_over(), "the map is still over")
	check_eq(b.state, b.State.DIALOGUE, "and the scene keeps the input, instead of the end screen")
	await press(KEY_Z)
	check(not b.events.flags.has("won"), "Z moves to the next line, not off the map")
	await press(KEY_Z)
	while b.state != b.State.GAME_OVER:
		await process_frame
	check(b.events.flags.has("won"), "the whole scene played")
	DialogueBox.auto_advance = true


func test_skip_fades_until_in_place() -> void:
	var ev: BattleEvents = b.events
	var lord := unit_named("Lord")
	var start: Vector2i = b.cursor.cell
	DialogueBox.auto_advance = false
	ev.run([["say", "Lord", "One."], ["say", "Lord", "Two."], ["move", "Lord", lord.cell + Vector2i(1, 0)],
		["fade", "in", 0.0], ["set", "done", "=", true]])
	await process_frame
	check_eq(b.state, b.State.DIALOGUE, "the scene plays")
	ev.skip()
	await process_frame
	check(b.ui.backdrop.fade_amount() > 0.0, "the skip fades out")
	var frames := 0
	while not ev.flags.has("done") and frames < 600:
		frames += 1
		await process_frame
	check(b.ui.backdrop.fade_amount() > 0.9, "@fade in doesn't show the rest of the skipped scene")
	while ev._in_scene and frames < 1200:
		frames += 1
		await process_frame
	check(ev.flags.has("done"), "the whole scene ran")
	check_eq(b.cursor.cell, start, "the cursor is back")
	check(b.camera.is_settled(), "the camera is in place before the screen comes back")
	check_eq(b.ui.backdrop.fade_amount(), 0.0, "and the screen comes back")
	check(not ev.skipping, "skip over")
	DialogueBox.auto_advance = true
