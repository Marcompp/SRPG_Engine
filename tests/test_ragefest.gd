extends "res://tests/test_base.gd"
## The Ragefest port (docs/ragefest_port.md): its chapters load and their events play.


func test_siege_plays() -> void:
	Campaign.select("ragefest")
	Campaign.start_new()
	check(Campaign.skips_prep(), "no prep screen")
	await start_chapter(0)
	var ev: BattleEvents = b.events
	# The opening: the mercenaries outside the gate, the queen's guard inside.
	for m in [["Dahlia", Vector2i(11, 15)], ["Iris", Vector2i(10, 16)], ["Zinnia", Vector2i(10, 15)]]:
		var u := unit_named(m[0])
		check(u != null and u.cell == m[1], "%s starts on the hack's cell" % m[0])
	# The mercenaries have no Lord: none to lose, none on the preview.
	check(not b.units().any(func(u): return u.is_lord), "nobody is the Lord")
	check_eq(Objectives.result(b), "", "and that isn't a defeat")
	var preview := Minimap.new()
	preview.level = Campaign.chapter_data()
	check(not preview.legend().any(func(r): return r[0] == "lord"), "no Leader on the minimap")
	preview.free()
	check(unit_named("Elma", Unit.Team.ALLY) != null and unit_named("Klaus", Unit.Team.ALLY) != null, "Elma and Klaus are green")
	check(ev.find_unit("Elaine") == null, "Elaine walked in and left")
	check_eq(ev.find_unit("Landbert").cell, Vector2i(4, 12), "Landbert went inside")
	check_eq(b.map.terrain_key(Vector2i(10, 13)), "G", "the gate is shut")
	check_eq(b.map.tile_hp.get(Vector2i(5, 10)), 999, "the castle's doors hardly break")
	check_eq(b.map.max_tile_hp(Vector2i(5, 10)), 999, "a door shows 999/999")
	check_eq(b.map.max_tile_hp(Vector2i(15, 11)), 20, "the cracked wall 20/20")
	var breakers: Array = ev.groups.walb.filter(func(e): return e.get("ai", {}).get("breach", false))
	check_eq(breakers.size(), 4, "the hack's BreakWall squad are wall breakers")
	# Turn 2: Hellman's army, Wade, and Landbert under the player's orders.
	await ev.on_turn(2, "player")
	check(ev.find_unit("Hellman") != null and ev.find_unit("Hellman").team == Unit.Team.ENEMY, "Hellman's army arrived")
	check(unit_named("Wade") != null, "Wade joined")
	var landbert := ev.find_unit("Landbert")
	check(landbert.team == Unit.Team.PLAYER and landbert.guest, "Landbert fights for the player, as a guest")
	# Every later turn's events spawn without trouble.
	for turn in range(3, 25):
		await ev.on_turn(turn, "player")
	check(unit_named("Tabitha") != null and unit_named("Ted") != null and unit_named("Borivoj") != null, "joiners arrived")
	check(ev.find_unit("Tate") != null and ev.find_unit("Nastasha") != null, "Tate and Nastasha are on the map")
	check(ev.find_unit("Chrysanta") == null, "the witch came and went")
	var sheeva := ev.find_unit("Sheeva")
	check(sheeva != null and sheeva.combat_str() == 25 and sheeva.strength == 25, "mounted: the rider keeps the hack's STR, which the mount makes up")
	# Landbert falls: the gate opens and the queen's guard joins; Agitha warps in as the
	# next turn starts.
	landbert.hp = 0
	var gate_on_fade := {}
	landbert.tree_exited.connect(func(): gate_on_fade.open = b.map.terrain_key(Vector2i(10, 13)) == "_")
	await b.actions._remove_dead_and_award([landbert] as Array[Unit], [])
	check(not gate_on_fade.get("open", true), "his quote, his fade, then the gate")
	check_eq(b.map.terrain_key(Vector2i(10, 13)), "_", "the gate opens")
	for m in [["Dahlia", Vector2i(9, 8)], ["Iris", Vector2i(8, 7)], ["Zinnia", Vector2i(7, 8)], ["Wade", Vector2i(8, 9)],
			["Tabitha", Vector2i(10, 7)]]:
		check_eq(unit_named(m[0]).cell, m[1], "%s came in through the gate" % m[0])
	check(unit_named("Elma") != null and unit_named("Klaus") != null, "Elma and Klaus join")
	check_eq(ev.themes.get("player"), "rf_siege_alt", "the player phase theme changes")
	check(unit_named("Agitha") == null, "Agitha waits for the next turn")
	await ev.on_turn(25, "enemy")
	check(unit_named("Agitha") == null, "the player's turn, not just any phase")
	await ev.on_turn(25, "player")
	check(unit_named("Agitha") != null, "Agitha warped in")
	# Houses.
	var gold: int = b.gold
	await ev.on_visit(Vector2i(5, 16))
	check_eq(b.gold, gold + 3000, "the moneyman's 3000G")
	await ev.on_visit(Vector2i(6, 20))
	check(unit_named("Hale") != null, "Hale joins from his house")
	var hale := unit_named("Hale")
	check_eq(Spells.max_range(Spells.get_spell("Far Heal"), hale), 32, "Far Heal reaches half his INT, doubled by Remote Casting")
	await ev.on_visit(Vector2i(15, 17))
	check(ev.find_unit("Justin") == null, "Justin walks off")
	await ev.on_turn(26, "player")
	check(ev.find_unit("Justin") != null and ev.find_unit("Justin").team == Unit.Team.ENEMY, "Justin comes back as an enemy next turn")
	# The ending: on a stage, the witch takes Zinnia; the map is as it was after.
	var cells: Array = b.units().map(func(u): return u.cell)
	await ev.on_end("victory")
	check(not ev.staging() and b.map.cols == 18, "the ending's stages are over")
	check_eq(b.map.max_tile_hp(Vector2i(1, 21)), 999, "the doors still show 999 HP at most after a stage")
	check_eq(b.units().map(func(u): return u.cell), cells, "and the map's units are back")
	check_eq(ev.rest_changes.get("Klaus"), 1, "Klaus sits out the next chapter")
	# A rewind or Resume rebuilds the map: the doors keep their 999 HP at most.
	var snapshot := SaveGame.capture(b, false)
	for u in b.units_root.get_children():
		b.units_root.remove_child(u)
		u.queue_free()
	SaveGame.restore(b, snapshot)
	check_eq(b.map.max_tile_hp(Vector2i(1, 21)), 999, "and after a rewind or Resume")


func test_rescue_plays() -> void:
	Campaign.select("ragefest")
	await start_chapter(1)
	var ev: BattleEvents = b.events
	check(BattleEvents.has_trigger(Levels.selected, "intro"), "Ch2 opens with its intro")
	var witch := ev.find_unit("Chrysanta")
	check(witch != null and witch.cell == Vector2i(10, 2), "the witch waits on her dais")
	check(Skills.weapon_immune(witch) and witch.can_use_magic(), "immune to weapons, and the seals don't stop her")
	var zinnia := ev.find_unit("Zinnia")
	check(zinnia != null and zinnia.team == Unit.Team.ENEMY and b.lent.has(zinnia), "Zinnia fights for her")
	var elaine := unit_named("Elaine")
	check(elaine != null, "Elaine joins")
	check(elaine.can_use_magic(), "out of the seals' reach")
	elaine.set_cell(Vector2i(4, 6))
	check(not elaine.can_use_magic(), "next to a seal, no magic")
	check_eq(Objectives.of(Levels.get_level(Levels.selected)).turn_limit, 5, "five turns")
	# Zinnia falls, spared; the witch falls: won, and the outro plays.
	zinnia.hp = 0
	await b.actions._remove_dead_and_award([zinnia] as Array[Unit], [])
	check(b.campaign_deaths.any(func(d): return d.name == "Zinnia" and d.spared), "Zinnia is spared")
	witch.hp = 0
	await b.actions._remove_dead_and_award([witch] as Array[Unit], [])
	check(b.phases.check_game_over(), "the witch's fall ends the map")
	check_eq(b.battle_result, "victory", "won")
	while b.state != Battle.State.GAME_OVER:
		await process_frame
	await b.phases.play_outro()
	Campaign.finish_chapter(b)
	check(not Campaign.army_unit("Zinnia").is_empty(), "Zinnia is back in the army")
