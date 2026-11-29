extends "res://tests/test_base.gd"
## Factions: green allies, purple third army, yellow neutrals, relations, phases.


## A Brigand on `side` at `cell` (named after the side unless `unit_name` is given).
func _spawn(side: Unit.Team, cell: Vector2i, unit_name := "") -> Unit:
	var u := Unit.create(unit_name if unit_name else Factions.NAMES[side], side, cell, {"class": "Brute",
		"items": ["Cheap Axe"], "hp": 30, "str": 6, "dex": 4, "agi": 3, "lck": 0, "def": 3})
	b.units_root.add_child(u)
	return u


func test_default_relations() -> void:
	var P := Unit.Team.PLAYER
	check(Factions.hostile(P, Unit.Team.ENEMY) and Factions.hostile(Unit.Team.ENEMY, P), "player and enemy fight")
	check(Factions.friendly(P, Unit.Team.ALLY), "green is friendly")
	check(Factions.hostile(Unit.Team.OTHER, Unit.Team.ENEMY) and Factions.hostile(Unit.Team.ENEMY, Unit.Team.OTHER),
		"purple and red fight each other")
	check(Factions.hostile(P, Unit.Team.NEUTRAL) and not Factions.hostile(Unit.Team.NEUTRAL, P),
		"you can attack neutrals, they don't attack you")
	Factions.reset({"relations": {"other": ["enemy"]}})
	check(not Factions.hostile(Unit.Team.OTHER, P) and Factions.hostile(Unit.Team.OTHER, Unit.Team.ENEMY),
		"a level can override a side's foes")
	Factions.reset()


func test_targets_and_movement() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.set_cell(Vector2i(4, 2))
	var ally := _spawn(Unit.Team.ALLY, Vector2i(5, 2))
	var other := _spawn(Unit.Team.OTHER, Vector2i(4, 3))
	var neutral := _spawn(Unit.Team.NEUTRAL, Vector2i(3, 2))
	var foes: Array[Unit] = b.actions.enemies_in_range(lord, lord.weapon)
	check(foes.has(other) and foes.has(neutral) and not foes.has(ally), "you can attack purple and yellow, not green")
	var reach: Dictionary = b.map.get_reachable(lord, b.units())
	check(reach.parents.has(Vector2i(6, 2)) and reach.parents[Vector2i(6, 2)] == ally.cell,
		"you move through green units")
	check(not reach.parents.values().has(neutral.cell), "but not through neutrals")
	check(not reach.cells.has(ally.cell), "and can't stop on them")


func test_ai_phases() -> void:
	var lord := unit_named("Lord")
	isolate([lord])
	await process_frame
	lord.set_cell(Vector2i(0, 0))
	var ally := _spawn(Unit.Team.ALLY, Vector2i(10, 6))
	var red := _spawn(Unit.Team.ENEMY, Vector2i(11, 6))
	var purple := _spawn(Unit.Team.OTHER, Vector2i(11, 7))
	var neutral := _spawn(Unit.Team.NEUTRAL, Vector2i(13, 9))
	var neutral_cell := neutral.cell
	# They all live through the phases, whatever the rolls (red and purple may attack
	# the neutral, which never acts itself).
	for u in [ally, red, purple, neutral]:
		u.max_hp = 99
		u.hp = 99
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check(red.was_attacked, "green attacks red on its phase")
	check(ally.was_attacked, "red or purple attack green")
	check_eq(neutral.cell, neutral_cell, "neutrals stay out of it")
	check_eq(b.state, b.State.IDLE, "back to the player phase")


func test_rout_and_danger_zone() -> void:
	var lord := unit_named("Lord")
	isolate([lord])
	await process_frame
	var purple := _spawn(Unit.Team.OTHER, Vector2i(10, 6))
	_spawn(Unit.Team.ALLY, Vector2i(12, 6))
	_spawn(Unit.Team.NEUTRAL, Vector2i(13, 9))
	b.danger_on = true
	b.refresh_threat()
	check(not b.map.danger_cells.is_empty(), "purple is in the danger zone")
	check_eq(Objectives.result(b), "", "no rout while purple stands")
	remove_unit(purple)
	b.refresh_threat()
	check_eq(Objectives.result(b), "victory", "green and neutral units don't count for a rout")


func test_relations_saved() -> void:
	Factions.set_hostile(Unit.Team.OTHER, Unit.Team.PLAYER, false)
	var data := SaveGame.capture(b)
	Factions.reset()
	SaveGame.restore(b, data)
	check(not Factions.hostile(Unit.Team.OTHER, Unit.Team.PLAYER), "relations come back with a save")
	Factions.reset()
	check(Factions.hostile(Unit.Team.OTHER, Unit.Team.PLAYER), "(reset)")
	var r: Dictionary = EventScript.parse("== turn 2, green ==\nAlly: Hi.\n== turn 2, sideways ==\n")
	check_eq(r.events[0].args, [2, 2, "ally"], "turn events can name any side's phase, by color too")
	check_eq(r.errors.size(), 1, "unknown phases are reported")


func test_purple_fights_red() -> void:
	var lord := unit_named("Lord")
	isolate([lord])
	await process_frame
	lord.set_cell(Vector2i(0, 0))
	var red := _spawn(Unit.Team.ENEMY, Vector2i(11, 6))
	var purple := _spawn(Unit.Team.OTHER, Vector2i(11, 7))
	for u in [red, purple]:
		u.base_max_hp = 80
		u.hp = 80
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check(red.was_attacked and purple.was_attacked, "red and purple attack each other on their phases")
	check_eq(lord.hp, lord.max_hp, "the Lord, out of reach, is left alone")


func test_supporting_green_allies() -> void:
	var cleric := unit_named("Cleric")
	var fighter := unit_named("Fighter")
	clear_board([cleric, fighter])
	cleric.set_cell(Vector2i(4, 2))
	cleric.mp = 20
	var ally := _spawn(Unit.Team.ALLY, Vector2i(5, 2))
	ally.hp = 5
	check(Spells.targets_for(cleric, "Heal", b.units()).has(ally), "you can heal green allies")
	await b.actions.cast_heal(cleric, ally, "Heal")
	check(ally.hp > 5, "healed")
	fighter.set_cell(Vector2i(4, 3))
	check(not b.actions.trade_partners(cleric).has(ally), "but not trade with them")
	ride(fighter, "Rouncey")
	ally.set_cell(Vector2i(5, 3))
	check(b.actions.rescue_targets(fighter).has(ally), "and you can rescue them")
	check(not b.actions.shove_targets(fighter).has(ally), "not shove them")
	var neutral := _spawn(Unit.Team.NEUTRAL, Vector2i(3, 3))
	neutral.hp = 5
	check(not Spells.targets_for(cleric, "Heal", b.units()).has(neutral), "neutrals aren't your allies")


func test_provoking_neutrals() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	var villager := _spawn(Unit.Team.NEUTRAL, Vector2i(5, 7))
	villager.max_hp = 60  # so no crit can fell it mid-test
	villager.hp = 60
	brig.set_cell(Vector2i(6, 7))
	await b.actions.do_combat(brig, villager)
	check(not Factions.hostile(Unit.Team.NEUTRAL, Unit.Team.PLAYER), "red attacking neutrals doesn't provoke them")
	await b.actions.do_combat(lord, villager)
	check(Factions.hostile(Unit.Team.NEUTRAL, Unit.Team.PLAYER), "your attack does: neutrals turn on you")
	check(b.threats_to(Unit.Team.PLAYER).has(villager), "they're a threat now")
	check(not Factions.hostile(Unit.Team.NEUTRAL, Unit.Team.ENEMY), "only to you")


func test_green_allies_gain_exp() -> void:
	var lord := unit_named("Lord")
	isolate([lord])
	await process_frame
	var ally := _spawn(Unit.Team.ALLY, Vector2i(5, 6))
	var red := _spawn(Unit.Team.ENEMY, Vector2i(6, 6))
	ally.dexterity = 60
	red.agility = 0
	red.luck = 0
	red.hp = 1
	var before := ally.exp_points + ally.level * Experience.EXP_PER_LEVEL
	await b.actions.do_combat(ally, red)
	check(ally.exp_points + ally.level * Experience.EXP_PER_LEVEL > before, "green allies earn EXP for kills")
	check_eq(b.state, b.State.IDLE, "with no level-up window to wait on")
	check(Objectives.defeat_text({"type": "rout", "protect": ["Elder"]}).contains("Elder falls"),
		"a protect list is part of the defeat conditions")


func test_faction_event_commands() -> void:
	var r: Dictionary = EventScript.parse("== start ==\n@hostile other, player\n@peace purple, red\n@side Lord, green\n"
		+ "@hostile purple\n@side Lord, sideways")
	check_eq(r.errors.size(), 2, "bad commands are reported: %s" % [r.errors])
	check_eq(r.events[0].script, [["hostile", Unit.Team.OTHER, Unit.Team.PLAYER], ["peace", Unit.Team.OTHER, Unit.Team.ENEMY],
		["side", "Lord", Unit.Team.ALLY]], "sides by name or color")
	var archer := unit_named("Archer")
	await b.events.run([["peace", Unit.Team.PLAYER, Unit.Team.ENEMY], ["side", "Archer", Unit.Team.OTHER]])
	check(not Factions.hostile(Unit.Team.PLAYER, Unit.Team.ENEMY) and not Factions.hostile(Unit.Team.ENEMY, Unit.Team.PLAYER),
		"@peace works both ways")
	check_eq(archer.team, Unit.Team.OTHER, "@side moves a unit to a side")
	Factions.reset()


func test_three_armies_map() -> void:
	await start_level("three_armies")
	# Map menu > Situation > Forces: each side, its Leader and stance, who attacks whom.
	var rows: Array = b.input.side_rows(Levels.get_level("three_armies"))
	check_eq(rows.map(func(r: Dictionary) -> String: return r.key), ["player", "enemy", "other", "neutral", "ally"],
		"the sides, yours first")
	var by_key := {}
	for r: Dictionary in rows:
		by_key[r.key] = r
	check_eq(by_key.enemy.leader, "Gorr", "a side's boss leads it")
	check_eq(by_key.player.leader, "Lord", "the Lord leads the player")
	check_eq([by_key.player.stance, by_key.enemy.stance, by_key.other.stance, by_key.neutral.stance, by_key.ally.stance],
		["You", "Hostile", "Not hostile", "Not hostile", "Allied"], "stances toward you")
	check_eq(by_key.other.attacks, ["enemy"], "the mercenaries hunt only the raiders")
	var lord := unit_named("Lord")
	var varga := unit_named("Varga", Unit.Team.OTHER)
	check(Factions.hostile(Unit.Team.OTHER, Unit.Team.ENEMY) and not Factions.hostile(Unit.Team.OTHER, Unit.Team.PLAYER),
		"the mercenaries start out hunting only the raiders")
	check(Objectives.defeat_text(Objectives.of(Levels.get_level("three_armies"))).contains("Elder falls"), "protect the Elder")
	# The betrayal on turn 3's enemy phase.
	await b.events.on_turn(3, "enemy")
	check(Factions.hostile(Unit.Team.OTHER, Unit.Team.PLAYER) and not Factions.hostile(Unit.Team.OTHER, Unit.Team.ENEMY),
		"turn 3: the mercenaries turn on you")
	# Talking to Varga brings them over.
	lord.set_cell(varga.cell + Vector2i(0, 1))
	check(b.events.talk_targets(lord).has(varga), "the Lord can talk to Varga")
	b.input.selected = lord
	await b.events.run_talk(lord, varga)
	check_eq(varga.team, Unit.Team.ALLY, "Varga joins as an ally")
	check_eq(unit_named("Kett", Unit.Team.ALLY).team, Unit.Team.ALLY, "with the whole band")
	# Losing the Elder loses the map.
	Levels.selected = "three_armies"  # (start_level points it back at the default map)
	check_eq(Objectives.result(b), "", "(still going)")
	var elder := unit_named("Elder", Unit.Team.NEUTRAL)
	elder.hp = 0
	var dead: Array[Unit] = [elder]
	await b.actions.remove_dead(dead)
	check_eq(Objectives.result(b), "defeat", "the Elder falls: defeat")
	Levels.selected = "river_crossing"


func test_three_armies_phases_run() -> void:
	await start_level("three_armies")
	await run_enemy_phases()


# --- The Royal Guard (objective "caught_by", AI preset "pursuer") ------------

func test_royal_guard_catches_the_lord() -> void:
	Levels.selected = "royal_pursuit"
	b.queue_free()
	await process_frame
	await _fresh_battle()
	var obj := Objectives.of(Levels.get_level(Levels.selected))
	check(Objectives.defeat_text(obj).contains("Neutral"), "the defeat text names the side")
	await b.events.on_turn(3, "player")
	var pell := unit_named("Pell", Unit.Team.NEUTRAL)
	var rosalind := unit_named("Rosalind")
	check(pell != null and unit_named("Captain Thorne", Unit.Team.NEUTRAL) != null, "the Guard arrives on turn 3")
	# The danger zone shows where they could catch her.
	await press(KEY_C)
	check(not b.catch_zone().is_empty(), "a catch zone")
	check(b.catch_zone().keys().all(func(c: Vector2i) -> bool: return b.map.danger_cells.has(c)),
		"inside the danger zone")
	# A pursuer heads for the Lord even though its side has no foes, and never attacks.
	pell.set_cell(Vector2i(6, 4))
	var hp := rosalind.hp
	check_eq(Objectives.result(b), "", "four tiles away isn't caught")
	await EnemyAI.take_turn(pell, b)
	check_eq(BattleMap.distance(pell.cell, rosalind.cell), 1, "Pell walks up to her (%s)" % pell.cell)
	check_eq(rosalind.hp, hp, "without attacking")
	check_eq(Objectives.result(b), "defeat", "and catches her")
	# The catch plays as the catcher talking to her: its own "caught" scene first.
	check_eq(b.events.load_text("== caught ==
@flag any
== caught Pell ==
@flag pell
"), [], "caught events parse")
	await b.events.on_caught(pell, rosalind)
	check(b.events.flags.has("pell") and not b.events.flags.has("any"), "Pell's own scene plays")
	pell.set_cell(rosalind.cell + Vector2i(2, 0))
	check_eq(Objectives.result(b), "", "two tiles away isn't caught")
	# Nor is she while an ally carries her.
	var bex := unit_named("Bex")
	bex.set_class("Jouster")
	bex.set_cell(rosalind.cell + Vector2i.DOWN)
	await b.actions.do_rescue(bex, rosalind)
	pell.set_cell(bex.cell + Vector2i.LEFT)
	check_eq(Objectives.result(b), "", "a carried Lord can't be caught")
	Levels.selected = "river_crossing"


func test_blocking_the_guard() -> void:
	Levels.selected = "royal_pursuit"
	b.queue_free()
	await process_frame
	await _fresh_battle()
	await b.events.on_turn(3, "player")
	var thorne := unit_named("Captain Thorne", Unit.Team.NEUTRAL)
	var doran := unit_named("Doran")
	var rosalind := unit_named("Rosalind")
	# Rosalind across the river, Doran on the bridge: the only way over is blocked.
	rosalind.set_cell(Vector2i(10, 2))
	doran.set_cell(Vector2i(7, 2))
	thorne.set_cell(Vector2i(5, 2))
	unit_named("Ives", Unit.Team.NEUTRAL).set_cell(Vector2i(0, 9))
	unit_named("Pell", Unit.Team.NEUTRAL).set_cell(Vector2i(0, 0))
	for e in b.units_of(Unit.Team.ENEMY):
		remove_unit(e)
	await EnemyAI.take_turn(thorne, b)
	check(thorne.cell.x < 7, "the Guard can't pass a unit on the bridge (%s)" % thorne.cell)
	check_eq(doran.hp, doran.max_hp, "and doesn't fight it")
	Levels.selected = "river_crossing"


func test_royal_pursuit_phases_run() -> void:
	await start_level("royal_pursuit")
	Levels.selected = "royal_pursuit"  # (start_level points it back at the default map)
	await run_enemy_phases()
	check(not b.units_of(Unit.Team.NEUTRAL).is_empty(), "the Guard arrived")
	Levels.selected = "river_crossing"


# --- Sleeping watchmen (demo chapter 1: Over the Wall) -------------------------

func _start_over_the_wall() -> void:
	Campaign.select("princess")
	await start_chapter(0)
	Levels.selected = Chapters.ORDER[0]  # (start_chapter's battle loads it; keep it for Objectives)


func test_sleeping_watchmen() -> void:
	await _start_over_the_wall()
	var rosalind := unit_named("Rosalind")
	var hobb := unit_named("Watchman Hobb", Unit.Team.NEUTRAL)
	check(rosalind != null and rosalind.cell == Vector2i(2, 2), "Rosalind starts in her tower")
	check(EnemyAI.is_asleep(hobb), "the watch dozes")
	await press(KEY_C)
	check(b.catch_zone().has(Vector2i(11, 3)) and not b.catch_zone().has(Vector2i(12, 3)),
		"the danger zone shows a sleeper's wake radius, not its reach")
	rosalind.set_cell(hobb.cell + Vector2i.LEFT)
	check_eq(Objectives.result(b), "", "a sleeping watchman catches nobody")
	# Lingering near one wakes it (neutrals notice the player's units), with its group.
	var woke: Array = b.events.load_text("== wake Watchman Hobb ==\n@flag hobb_woke\n")
	check_eq(woke, [], "a wake event parses")
	rosalind.set_cell(Vector2i(7, 3))
	var post := hobb.cell
	await b.phases.ai_phase(Unit.Team.NEUTRAL)
	check(not EnemyAI.is_asleep(hobb), "Hobb wakes")
	check(not EnemyAI.is_asleep(unit_named("Watchman Tull", Unit.Team.NEUTRAL)), "and wakes Tull too (same group)")
	check(EnemyAI.is_asleep(unit_named("Watchman Ede", Unit.Team.NEUTRAL)), "but not the gate watch")
	check(b.events.flags.has("hobb_woke"), "the wake event ran")
	# The phase he wakes in, he's still waking up: he stays put and catches nobody.
	check(EnemyAI.is_waking(hobb), "still waking up")
	check_eq(hobb.cell, post, "so he doesn't move yet")
	check_eq(b.battle_result, "", "nor catch her")
	rosalind.set_cell(hobb.cell + Vector2i.LEFT)
	check_eq(Objectives.result(b), "", "even standing next to him")
	# His next phase, he's up: he walks up to her and catches her.
	rosalind.set_cell(Vector2i(7, 3))
	for u in b.units_of(Unit.Team.NEUTRAL):
		u.has_acted = false  # (the other sides' phases would do it)
	await b.phases.ai_phase(Unit.Team.NEUTRAL)
	check(not EnemyAI.is_waking(hobb), "awake now")
	check_eq(b.battle_result, "defeat", "then he walks up to her: caught")
	Levels.selected = "river_crossing"


func test_talking_to_doran_recruits_the_company() -> void:
	await _start_over_the_wall()
	var rosalind := unit_named("Rosalind")
	var doran := unit_named("Doran", Unit.Team.ALLY)
	check(doran != null, "the company starts green")
	rosalind.set_cell(Vector2i(12, 6))
	b.input.selected = rosalind
	check(b.events.talk_targets(rosalind).has(doran), "Rosalind can talk to Doran")
	await b.events.run_talk(rosalind, doran)
	for n in ["Doran", "Bex", "Fennick", "Mags"]:
		check(unit_named(n) != null, "%s joins" % n)
	Levels.selected = "river_crossing"


func test_over_the_wall_phases_run() -> void:
	await _start_over_the_wall()
	check_eq(Campaign.gold, 0, "the company is broke")
	await run_enemy_phases()
	Levels.selected = "river_crossing"


func test_honest_work_guard_arrives() -> void:
	Campaign.select("princess")
	await start_chapter(1)
	Levels.selected = Chapters.ORDER[1]
	check(unit_named("Juniper") != null, "Juniper joins for chapter 2")
	check(unit_named("Farmer Hal", Unit.Team.ALLY) != null, "the farmer is green, so he can't catch anyone")
	await run_enemy_phases()
	await b.events.on_turn(8, "player")
	check_eq(b.units_of(Unit.Team.NEUTRAL).size(), 3, "the Guard rides in on turn 8")
	check(b.events.flags.has("guard_here"), "and the ending knows")
	Levels.selected = "river_crossing"


# --- Market Day (demo chapter 3): objective "getaway" ------------------------

func test_market_day_getaway() -> void:
	Campaign.select("princess")
	await start_chapter(2)
	Levels.selected = Chapters.ORDER[2]
	var tam := unit_named("Sly Tam", Unit.Team.ENEMY)
	var obj := Objectives.of(Levels.get_level(Levels.selected))
	check(Objectives.defeat_text(obj).contains("Sly Tam gets away"), "the defeat text says so")
	check(b.map.objective_cells.has(Vector2i(21, 5)) and b.map.getaway_cells.has(Vector2i(21, 5)), "the gate is marked")
	# He slips through the crowd: the townsfolk are friendly to his side.
	var folk: Unit = b.unit_at(Vector2i(8, 6))
	check(folk != null and Factions.friendly(tam.team, folk.team), "townsfolk let the thieves past")
	check(not Factions.friendly(Unit.Team.PLAYER, folk.team), "but not the company")
	await EnemyAI.take_turn(tam, b)
	check(tam.cell.x > 3, "Tam runs east (%s)" % tam.cell)
	check_eq(unit_named("Rosalind").hp, unit_named("Rosalind").max_hp, "without fighting")
	check_eq(Objectives.result(b), "", "not out yet")
	tam.set_cell(Vector2i(21, 5))
	check_eq(Objectives.result(b), "defeat", "at the gate he's gone")
	Levels.selected = "river_crossing"


func test_market_day_phases_run() -> void:
	Campaign.select("princess")
	await start_chapter(2)
	Levels.selected = Chapters.ORDER[2]
	await run_enemy_phases()
	Levels.selected = "river_crossing"


func test_honest_work_farmer_lasts_a_turn() -> void:
	Campaign.select("princess")
	await start_chapter(1)
	var hal := unit_named("Farmer Hal", Unit.Team.ALLY)
	b.phases.end_player_phase()
	while b.state != b.State.IDLE and b.state != b.State.GAME_OVER:
		await process_frame
	check(is_instance_valid(hal) and hal.hp > 0, "Hal lives through the first enemy phase, before the company can reach him")
	Levels.selected = "river_crossing"


# --- The Ferry (demo chapter 4): guest units and ships --------------------------

func test_ferry_guests_cross_the_river() -> void:
	Campaign.select("princess")
	await start_chapter(3)
	Levels.selected = Chapters.ORDER[3]
	var moss := unit_named("Old Moss")
	var tilly := unit_named("Tilly")
	check(moss != null and moss.guest and tilly.guest, "the ferrymen are guests on the player's side")
	check(Campaign.army_unit("Old Moss").is_empty(), "not in the army")
	# Two board Old Moss's ferry from the bank and the pier.
	var rosalind := unit_named("Rosalind")
	var doran := unit_named("Juniper")
	rosalind.set_cell(Vector2i(7, 4))
	doran.set_cell(Vector2i(8, 3))
	for u in [rosalind, doran]:
		check(b.actions.board_targets(u).has(moss), "%s can board from the dock" % u.unit_name)
		await b.actions.do_board(u, moss)
	check_eq(moss.cargo_space(), 0, "a ferry takes two")
	# One turn's rowing reaches the far pier, where both can get off.
	var reach: Dictionary = b.map.get_reachable(moss, b.units())
	check(reach.cells.has(Vector2i(13, 3)), "Moss reaches the east landing in one turn")
	var moss_path: Array[Vector2i] = b.map.build_path(reach.parents, moss.cell, Vector2i(13, 3))
	await moss.move_along(moss_path)
	check_eq(b.actions.unloadable(moss).size(), 2, "and can unload both there")
	var tilly_reach: Dictionary = b.map.get_reachable(tilly, b.units())
	check(tilly_reach.cells.has(Vector2i(13, 9)), "Tilly reaches the south landing in one turn")
	# Guests stay behind when the chapter is won, and their deaths aren't the army's.
	tilly.hp = 0
	var involved: Array[Unit] = [tilly]
	await b.actions._remove_dead_and_award(involved, [])
	check(b.campaign_deaths.all(func(d): return d.name != "Tilly"), "a guest's death isn't a campaign death")
	check_eq(Objectives.result(b), "defeat", "but losing a ferry loses the crossing")
	b.battle_result = "victory"
	Campaign.finish_chapter(b)
	check(Campaign.army_unit("Old Moss").is_empty(), "guests don't join the army")
	check(not Campaign.army_unit("Rosalind").is_empty(), "the company carries on")
	Levels.selected = "river_crossing"


func test_ferry_guests_are_teal() -> void:
	Campaign.select("princess")
	await start_chapter(3)
	Levels.selected = Chapters.ORDER[3]
	var moss := unit_named("Old Moss")
	var tilly := unit_named("Tilly")
	var rosalind := unit_named("Rosalind")
	check(Factions.is_teal(tilly) and not Factions.is_teal(rosalind), "guests are teal")
	check_eq(Factions.color_of(tilly), Factions.TEAL, "and drawn teal")
	check_eq(MapSprites.look_for(tilly).faction, "teal", "their map sprites use the teal ramps")
	check_eq(Minimap.unit_key(tilly.team, false, false, tilly.guest), "guest", "the minimap marks them apart")
	# No trading with them, either way.
	moss.set_cell(Vector2i(13, 3))
	rosalind.set_cell(tilly.cell + Vector2i(0, -1))
	check(not b.actions.trade_partners(rosalind).has(tilly), "a player unit can't trade with a guest")
	check(b.actions.trade_partners(tilly).is_empty(), "and a guest trades with no one")
	# What a guest gets goes to the convoy, even with room to carry it.
	var carried := tilly.items.size()
	var convoy := Campaign.convoy.size()
	check(b.actions.give_item(tilly, "Potion").contains("convoy"), "a guest's find says it went to the convoy")
	check_eq(tilly.items.size(), carried, "the guest doesn't keep it")
	check_eq(Campaign.convoy.size(), convoy + 1, "the convoy does")
	check_eq(Campaign.convoy[-1].name, "Potion", "the item itself")
	var drop := Items.make("Cheap Sword")
	await b.actions._take_drop(tilly, drop)
	check_eq(tilly.items.size(), carried, "a foe's drop goes to the convoy too")
	check_eq(Campaign.convoy[-1].name, "Cheap Sword", "the dropped item")
	Levels.selected = "river_crossing"


func test_teal_outside_a_campaign_keeps_items() -> void:
	var guest := _spawn(Unit.Team.PLAYER, Vector2i(2, 2), "Visitor")
	guest.guest = true
	guest.items.clear()
	check(not Campaign.active, "a test map has no convoy")
	b.actions.give_item(guest, "Potion")
	check_eq(guest.items.size(), 1, "with no convoy, a guest keeps what it gets")
	b.events.recruit(guest)
	check(not guest.guest and not Factions.is_teal(guest), "a recruited guest is a regular unit")


func test_ferry_guard_and_phases() -> void:
	Campaign.select("princess")
	await start_chapter(3)
	Levels.selected = Chapters.ORDER[3]
	check_eq(Campaign.rule("death"), "wounded", "the demo's fallen sit out a chapter")
	await run_enemy_phases()
	await b.events.on_turn(7, "player")
	check_eq(b.units_of(Unit.Team.NEUTRAL).size(), 3, "the Guard arrives on turn 7")
	Levels.selected = "river_crossing"


# --- The Haunted Manor (demo chapter 5): harmless ghosts, a ghost recruit --------

func test_haunted_manor_sir_hollow_joins() -> void:
	Campaign.select("princess")
	await start_chapter(4)
	Levels.selected = Chapters.ORDER[4]
	var rosalind := unit_named("Rosalind")
	var hollow := unit_named("Sir Hollow", Unit.Team.NEUTRAL)
	check(hollow != null and hollow.move_type == "spirit", "Sir Hollow is a yellow ghost who moves through walls")
	check(rosalind.items.any(func(it): return it.name == "Small Key"), "Pettigrew hands over a key")
	check(not Factions.hostile(Unit.Team.PLAYER, hollow.team), "the ghosts are nobody's foes")
	var before := hollow.cell
	await EnemyAI.take_turn(hollow, b)
	check(BattleMap.distance(hollow.cell, rosalind.cell) < BattleMap.distance(before, rosalind.cell),
		"he drifts toward Rosalind (%s)" % hollow.cell)
	hollow.set_cell(rosalind.cell + Vector2i.UP)
	check(b.events.talk_targets(rosalind).has(hollow), "she can talk to him")
	await b.events.run_talk(rosalind, hollow)
	check_eq(hollow.team, Unit.Team.PLAYER, "he joins")
	b.battle_result = "victory"
	Campaign.finish_chapter(b)
	check(not Campaign.army_unit("Sir Hollow").is_empty(), "and stays in the army")
	Levels.selected = "river_crossing"


func test_haunted_manor_phases_run() -> void:
	Campaign.select("princess")
	await start_chapter(4)
	Levels.selected = Chapters.ORDER[4]
	await run_enemy_phases()
	check(is_instance_valid(unit_named("Pale Maid", Unit.Team.NEUTRAL)), "nobody hurts the harmless ghosts")
	Levels.selected = "river_crossing"


# --- The Tourney (demo chapter 6): three sides, a defector, a masked knight -----

func test_tourney_three_sides_and_wren() -> void:
	Campaign.select("princess")
	await start_chapter(5)
	Levels.selected = Chapters.ORDER[5]
	var rosalind := unit_named("Rosalind")
	var wren := unit_named("Wren", Unit.Team.OTHER)
	var rook := unit_named("Black Rook", Unit.Team.ENEMY)
	check(wren != null and rook != null, "the Gulls are purple, the bandits red")
	check(Factions.hostile(Unit.Team.OTHER, Unit.Team.ENEMY) and Factions.hostile(Unit.Team.OTHER, Unit.Team.PLAYER),
		"the Gulls fight everyone")
	wren.set_cell(rosalind.cell + Vector2i.UP)
	check(b.events.talk_targets(rosalind).has(wren), "Rosalind can talk to Wren")
	await b.events.run_talk(rosalind, wren)
	check_eq(wren.team, Unit.Team.PLAYER, "Wren defects")
	await b.events.on_turn(3, "player")
	var knight := unit_named("Masked Knight", Unit.Team.NEUTRAL)
	check(knight != null, "the masked knight enters on turn 3")
	knight.set_cell(rosalind.cell + Vector2i.RIGHT)
	check_eq(Objectives.result(b), "defeat", "and catches Rosalind if she gets next to her")
	Levels.selected = "river_crossing"


func test_tourney_truce_and_phases() -> void:
	Campaign.select("princess")
	await start_chapter(5)
	Levels.selected = Chapters.ORDER[5]
	var errors: Array = b.events.load_text("== start ==\n@peace purple, blue\n")
	check_eq(errors, [], "a truce parses")
	await run_enemy_phases()
	check(b.state == b.State.IDLE or b.state == b.State.GAME_OVER, "three sides take their turns")
	Levels.selected = "river_crossing"


# --- Wings (demo chapter 7): a gifted pegasus, a walking statue -------------------

func test_wings_pegasus_and_plinth() -> void:
	Campaign.select("princess")
	await start_chapter(6)
	Levels.selected = Chapters.ORDER[6]
	var rosalind := unit_named("Rosalind")
	check_eq(rosalind.mount.get("name", ""), "Clover", "the ranch's pegasus comes with the chapter")
	check_eq(rosalind.unit_class, "Flier", "Rosalind rides her as a Flier")
	check(rosalind.personal_skills.has("Pegasus Lover"), "thanks to Pegasus Lover, learned with her")
	check(rosalind.mount_classes.is_empty(), "a visible skill, not a hidden override")
	check_eq(rosalind.move_type, "flying", "and flies")
	check(rosalind.spells.has("Ember"), "keeping her spells")
	check(rosalind.items.any(func(it): return it.name == "Javelin"), "with a Javelin from the rancher")
	check(Campaign.stable.is_empty(), "the pegasus isn't left in the stable")
	await b.events.on_turn(2, "player")
	var plinth := unit_named("Sir Plinth", Unit.Team.ALLY)
	check(plinth != null and plinth.move_type == "heavy", "Sir Plinth walks up the road on turn 2 (stone moves as heavy)")
	plinth.set_cell(rosalind.cell + Vector2i.DOWN)
	await b.events.run_talk(rosalind, plinth)
	check_eq(plinth.team, Unit.Team.PLAYER, "and joins when she talks to him")
	await run_enemy_phases()
	Levels.selected = "river_crossing"


func test_chapter_mounts_go_to_the_stable_without_a_rider() -> void:
	Campaign.select("princess")
	Campaign.start_new()
	Campaign.army = Campaign.army.filter(func(d): return d.unit_name != "Rosalind")
	for i in range(1, 7):
		Campaign.chapter = i
		Campaign.add_recruits()
	check(Campaign.stable.any(func(m): return m.name == "Clover"), "no rider in the army: the mount waits in the stable")


# --- The Wandering Lights (demo chapter 8): a fairy who casts at everyone --------

func test_wandering_lights_moth() -> void:
	Campaign.select("princess")
	await start_chapter(7)
	Levels.selected = Chapters.ORDER[7]
	var rosalind := unit_named("Rosalind")
	var moth := unit_named("Moth", Unit.Team.OTHER)
	check(rosalind.statuses.has("Silence"), "Moth silences Rosalind at the start")
	check(moth != null and moth.move_type == "flying", "Moth is a purple fairy, and flies")
	check(Factions.hostile(Unit.Team.OTHER, Unit.Team.ENEMY), "she plays her games on the bandits too")
	moth.set_cell(rosalind.cell + Vector2i.UP)
	check(b.events.talk_targets(rosalind).has(moth), "Rosalind can talk to her")
	await b.events.run_talk(rosalind, moth)
	check_eq(moth.team, Unit.Team.PLAYER, "Moth joins")
	check(not rosalind.statuses.has("Silence"), "and gives Rosalind her magic back")
	b.battle_result = "victory"
	Campaign.finish_chapter(b)
	check(Campaign.army_unit("Moth").get("spells", []).has("Berserk"), "she keeps her spells in the army")
	Levels.selected = "river_crossing"


func test_wandering_lights_moth_casts() -> void:
	Campaign.select("princess")
	await start_chapter(7)
	Levels.selected = Chapters.ORDER[7]
	var moth := unit_named("Moth", Unit.Team.OTHER)
	var mp := moth.mp
	await run_enemy_phases()
	check(not is_instance_valid(moth) or moth.mp < mp, "Moth casts her spells on her phase")
	Levels.selected = "river_crossing"


# --- The Kidnapping (demo chapter 9): two starting groups --------------------------

func test_kidnapping_split_start() -> void:
	Campaign.select("princess")
	Campaign.start_new()
	for i in range(1, 9):
		Campaign.chapter = i
		Campaign.add_recruits()
	# The company joins by talk in chapter 1: stand-ins fill the army.
	var template: Dictionary = Campaign.army.filter(func(d): return not d.is_lord)[0]
	for i in 6:
		var d := template.duplicate(true)
		d.unit_name = "Kettle %d" % i
		Campaign.army.append(d)
	# Doran second in the army, where the default deployment would put him in the cell.
	var doran_data := template.duplicate(true)
	doran_data.unit_name = "Doran"
	Campaign.army.insert(1, doran_data)
	Campaign.active = true
	Campaign.deployed = Campaign.default_deployment()
	Levels.selected = Chapters.ORDER[8]
	b.queue_free()
	await process_frame
	await _fresh_battle()
	var rosalind := unit_named("Rosalind")
	check_eq(rosalind.cell, Vector2i(4, 3), "Rosalind wakes up in the cell")
	var inside: Array = b.units_of(Unit.Team.PLAYER).filter(func(u): return u.cell.x < 6 and u.cell.y < 5)
	var outside: Array = b.units_of(Unit.Team.PLAYER).filter(func(u): return u.cell.x > 18)
	check_eq(inside.size(), 3, "with two of the company")
	check(not outside.is_empty(), "the rest are outside the walls")
	check_eq(unit_named("Doran").cell, Vector2i(21, 10), "Doran always leads the group outside")
	var reach: Dictionary = b.map.get_reachable(rosalind, b.units())
	check(not reach.cells.has(Vector2i(7, 3)), "locked in until the door or the cracked wall breaks")
	await b.events.on_turn(8, "player")
	check(unit_named("Captain Thorne", Unit.Team.NEUTRAL) != null, "the Guard arrives on turn 8")
	await run_enemy_phases()
	Levels.selected = "river_crossing"


# --- The Sea (demo chapter 10): turn the Guard ----------------------------------------

func test_sea_guard_spares_rosalind_and_turns() -> void:
	Campaign.select("princess")
	await start_chapter(9)
	Levels.selected = Chapters.ORDER[9]
	var rosalind := unit_named("Rosalind")
	var thorne := unit_named("Captain Thorne", Unit.Team.OTHER)
	check(thorne != null and Factions.hostile(thorne.team, Unit.Team.PLAYER), "the Guard fights the company")
	thorne.set_cell(rosalind.cell + Vector2i.RIGHT)
	var plan := EnemyAI._best_attack(thorne, b, {thorne.cell: 0})
	check(plan.is_empty() or plan.target != rosalind, "but never strikes the princess (spare)")
	await EnemyAI.take_turn(thorne, b)
	check(not rosalind.was_attacked, "even standing next to her")
	thorne.has_acted = false
	thorne.set_cell(rosalind.cell + Vector2i.RIGHT)
	check(b.events.talk_targets(rosalind).has(thorne), "Rosalind can talk to Thorne")
	await b.events.run_talk(rosalind, thorne)
	check(not Factions.hostile(thorne.team, Unit.Team.PLAYER), "and the Guard stands down")
	check(Factions.hostile(thorne.team, Unit.Team.ENEMY), "and turns on Fabian's men")
	await run_enemy_phases()
	Levels.selected = "river_crossing"


## A boss off the red side keeps its side's color on the minimap (Captain Thorne).
func test_minimap_boss_markers_by_side() -> void:
	check_eq(Minimap.unit_key(Unit.Team.ENEMY, true, false), "boss", "a red boss")
	check_eq(Minimap.unit_key(Unit.Team.NEUTRAL, true, false), "neutral_boss", "a yellow boss")
	check_eq(Minimap.unit_key(Unit.Team.OTHER, true, false), "other_boss", "a purple boss")
	check_eq(Minimap.unit_key(Unit.Team.NEUTRAL, false, false), "neutral", "a yellow unit")
	check_eq(Minimap.boss_key("guest"), "guest", "guests have no boss marker of their own")
	var level := Levels.get_level("royal_pursuit")
	check(Unit.roster_boss(level.event_units["Captain Thorne"]), "Captain Thorne is a boss")
