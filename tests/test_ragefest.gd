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
	check(unit_named("Elma", Unit.Team.ALLY) != null and unit_named("Klaus", Unit.Team.ALLY) != null, "Elma and Klaus are green")
	check(ev.find_unit("Elaine") == null, "Elaine walked in and left")
	check_eq(ev.find_unit("Landbert").cell, Vector2i(4, 12), "Landbert went inside")
	check_eq(b.map.terrain_key(Vector2i(10, 13)), "G", "the gate is shut")
	check_eq(b.map.tile_hp.get(Vector2i(5, 10)), 999, "the castle's doors hardly break")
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
	# Landbert falls: the gate opens, the queen's guard joins, Agitha warps in.
	landbert.hp = 0
	await b.actions._remove_dead_and_award([landbert] as Array[Unit], [])
	check_eq(b.map.terrain_key(Vector2i(10, 13)), "_", "the gate opens")
	check(unit_named("Elma") != null and unit_named("Klaus") != null, "Elma and Klaus join")
	check(unit_named("Agitha") != null, "Agitha warped in")
	check_eq(ev.themes.get("player"), "rf_siege_alt", "the player phase theme changes")
	# Houses.
	var gold: int = b.gold
	await ev.on_visit(Vector2i(5, 16))
	check_eq(b.gold, gold + 3000, "the moneyman's 3000G")
	await ev.on_visit(Vector2i(6, 20))
	check(unit_named("Hale") != null, "Hale joins from his house")
	var hale := unit_named("Hale")
	check_eq(Spells.max_range(Spells.get_spell("Far Heal"), hale), 16, "Far Heal reaches half his INT")
	await ev.on_visit(Vector2i(15, 17))
	check(ev.find_unit("Justin") != null and ev.find_unit("Justin").team == Unit.Team.ENEMY, "Justin comes back as an enemy")
