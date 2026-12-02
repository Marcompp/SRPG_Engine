extends "res://tests/test_base.gd"
## Combat, magic, items and inventory, trade, shove, danger zone, hovering, broken weapons.


func test_combat_formulas() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	lord.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(6, 2))
	var f := Combat.forecast(lord, brig, b.map)
	# Lord: STR 5 + Cheap Sword 5 + triangle 1 - DEF 3 = 8; doubles (AS 9 vs -1).
	check_eq(f.atk.dmg, 8, "lord damage")
	check_eq(f.atk.hit, 100, "lord hit")
	check_eq(f.atk.triangle, 1, "lord triangle")
	check(f.atk.double, "lord should double")
	# Brigand: STR 5 + Cheap Axe 8 - 1 - DEF 4 = 8; hit 75 + 2 - 15 - avoid 25 = 37.
	check_eq(f.def.dmg, 8, "brigand damage")
	check_eq(f.def.hit, 37, "brigand hit")
	check(f.can_counter, "brigand should counter at range 1")


func test_true_hit_distribution() -> void:
	var hits := 0
	for i in 20000:
		if Combat.roll_hit(80):
			hits += 1
	var rate := hits / 200.0
	check(rate > 89.0 and rate < 95.0, "displayed 80%% should land ~92%%, got %.1f%%" % rate)
	check(Combat.roll_hit(100), "100% must always hit")
	check(not Combat.roll_hit(0), "0% must never hit")


func test_bow_and_thrown_ranges() -> void:
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([archer, brig])
	archer.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(6, 2))
	check(not archer.can_attack_at(1), "bow can't hit at range 1")
	check(not Combat.can_counter(brig, archer), "archer can't counter adjacent")
	brig.set_cell(Vector2i(7, 2))
	check(not Combat.can_counter(archer, brig), "Cheap Axe can't counter at range 2")
	brig.equip(brig.items.find(brig.items.filter(func(w): return w.name == "Hatchet")[0]))
	check(Combat.can_counter(archer, brig), "Hatchet counters at range 2")
	check_eq(Combat.triangle(archer, brig), 1, "bow wins the triangle at range")
	check_eq(Combat.triangle(brig, archer), -1, "thrown axe loses to bow at range")


## Weapons lose Combat.RANGE_HIT_PENALTY Hit per tile beyond their minimum range, in
## the forecast and on counters too; spells don't.
func test_hit_penalty_beyond_minimum_range() -> void:
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([archer, brig])
	var per: int = Combat.RANGE_HIT_PENALTY
	check_eq(per, 15, "15 per tile (combat.cfg)")
	brig.equip(brig.items.find(brig.items.filter(func(w): return w.name == "Hatchet")[0]))
	archer.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(6, 2))
	check_eq(Combat.range_hit_penalty(brig, archer), 0, "a Hatchet in melee: none")
	brig.set_cell(Vector2i(7, 2))
	check_eq(Combat.range_hit_penalty(brig, archer), per, "thrown at 2: one tile beyond its minimum")
	check_eq(Combat.range_hit_penalty(archer, brig), 0, "a bow at 2: none")
	var with := Combat.hit_margin(brig, archer, b.map, archer)
	Combat.RANGE_HIT_PENALTY = 0
	var without := Combat.hit_margin(brig, archer, b.map, archer)
	var spell := Spells.get_spell("Ember")
	var spell_without := Combat.spell_hit_margin(archer, brig, spell, b.map)
	Combat.RANGE_HIT_PENALTY = per
	check_eq(without - with, per, "it comes off the Hatchet's counter")
	check_eq(Combat.spell_hit_margin(archer, brig, spell, b.map), spell_without, "spells don't pay it")
	check_eq(Combat.forecast(archer, brig, b.map).def.hit, Combat.hit_chance(brig, archer, b.map, archer),
		"the forecast shows it")
	# A bow at 3 (Bow Range +1) pays for the tile beyond 2.
	archer.personal_skills.assign(["Bow Range +1"])
	brig.set_cell(Vector2i(8, 2))
	check(archer.can_attack_at(3), "Bow Range +1 reaches 3")
	check_eq(Combat.range_hit_penalty(archer, brig), per, "and pays for it")
	archer.personal_skills.clear()


func test_weapon_break_ends_strikes() -> void:
	# (Name kept for history: weapons no longer vanish; see test_broken_weapons_and_repair.)
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	lord.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(6, 2))
	lord.items[0].uses = 1
	lord.dexterity = 100
	Sound.played.clear()
	await b.actions.do_combat(lord, brig)
	check(Sound.played.has("break"), "breaking is heard")
	check_eq(lord.weapon.get("name", ""), "Cheap Sword", "a broken weapon stays equipped")
	check(Weapons.is_broken(lord.weapon), "and is broken")
	check_eq(lord.weapon.uses, 0, "at 0 uses, never below")


func test_units_face_each_other_in_combat() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	# The brigand on the Lord's left: the Lord turns away from its usual right.
	lord.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(4, 2))
	brig.max_hp = 99
	brig.hp = 99
	var seen := {}
	var done := [false]
	var run := func():
		await b.actions.do_combat(lord, brig)
		done[0] = true
	run.call()
	while not done[0]:
		if lord.facing != "":
			seen[lord] = lord.animation()
			seen[brig] = brig.animation()
		await process_frame
	check_eq(seen.get(lord, ""), "walk_side", "the attacker faces left, toward its foe")
	check_eq(seen.get(brig, ""), "walk_right", "the defender faces right, back at it")
	check_eq(lord.facing, "", "they turn back once the fight is over")
	check_eq(brig.facing, "", "both of them")
	# Off a straight line, the further axis wins; sideways on a tie.
	lord.face(lord.cell + Vector2i(1, 2))
	check_eq(lord.facing, "walk_down", "two down, one right: faces down")
	lord.face(lord.cell + Vector2i(-1, 1))
	check_eq(lord.facing, "walk_side", "a tie: faces sideways")
	lord.face_clear()


func test_exp_formula_and_level_up() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	check_eq(Experience.combat_exp(lord, brig, true, false), 10, "hit EXP vs Lv2")
	check_eq(Experience.combat_exp(lord, brig, true, true), 33, "kill EXP vs Lv2")
	check_eq(Experience.combat_exp(lord, brig, false, false), 1, "no-damage EXP")
	lord.exp_points = 95
	await b.actions.gain_exp(lord, 33)
	check_eq(lord.level, 2, "level after 95 + 36 EXP (33 x1.1 for Humans)")
	check_eq(lord.exp_points, 31, "leftover EXP")


func test_cancel_move_restores_unit() -> void:
	var lord := unit_named("Lord")
	b.cursor.cell = lord.cell
	var start := lord.cell
	await press(KEY_Z)
	check_eq(b.state, b.State.SELECTED, "Z selects")
	await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(b.state, b.State.MENU, "moving opens the menu")
	check(lord.cell != start, "unit moved")
	await press(KEY_X)
	check_eq(lord.cell, start, "X undoes the move")
	await press(KEY_X)
	check_eq(b.state, b.State.IDLE, "X again deselects")


func test_heal_spell() -> void:
	var cleric := unit_named("Cleric")
	var lord := unit_named("Lord")
	clear_board([cleric, lord])
	cleric.set_cell(Vector2i(4, 2))
	lord.set_cell(Vector2i(5, 2))
	lord.hp = 6
	b.cursor.cell = cleric.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Magic")
	await pick("Heal  4MP")
	await press(KEY_Z)
	check_eq(lord.hp, 18, "healed INT 5 + 10, capped at max HP")
	check_eq(cleric.mp, 8, "Heal costs 4 MP")
	check_eq(cleric.exp_points, 12, "Heal gives 11 EXP, 12 for a Human")
	check(cleric.has_acted, "casting ends the turn")


## Spell EXP grows with the base MP cost, never below a weapon's; a status that takes
## counts as dealing damage.
func test_spell_exp_weighted_by_cost() -> void:
	check_eq(Experience.spell_factor(Spells.get_spell("Ember")), 1.0, "a 3 MP spell: x1 (never below)")
	check_eq(Experience.spell_factor(Spells.get_spell("Heal")), 1.0, "4 MP: x1")
	check_eq(Experience.spell_factor(Spells.get_spell("Stone")), 1.75, "10 MP: x1.75")
	check_eq(Experience.spell_exp(Experience.SUPPORT_EXP, Spells.get_spell("Greater Heal")), 14, "Greater Heal: 11 x 1.25")
	check_eq(Experience.spell_exp(Experience.SUPPORT_EXP, Spells.get_spell("Far Heal")), 15, "Far Heal: 11 x 1.375")
	check_eq(Experience.spell_exp(80, Spells.get_spell("Stone")), Experience.EXP_PER_LEVEL, "capped at one level")
	var mage := unit_named("Mage")
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	clear_board([mage, sold])
	var dealt: Array[Unit] = []
	b.actions._apply_strike(mage, sold, {"hit": true, "no_damage": true, "dmg": 0, "crit": false, "inflict": "Sleep"}, dealt)
	check(dealt.has(mage), "a status that takes counts as dealing damage")
	Statuses.cure(sold)


## The action menu, the weapon and spell lists and targeting show the action's range
## from where the unit stands (GBA-style), the target shaded on top.
func test_action_ranges() -> void:
	var cleric := unit_named("Cleric")
	var lord := unit_named("Lord")
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	clear_board([cleric, lord, sold])
	cleric.set_cell(Vector2i(4, 2))
	lord.set_cell(Vector2i(5, 2))
	sold.set_cell(Vector2i(6, 2))
	lord.hp = 6
	var map: BattleMap = b.map
	b.cursor.cell = cleric.cell
	await press(KEY_Z)
	await press(KEY_Z)
	while b.ui.menu_choice() != "Magic":
		await press(KEY_DOWN)
	check(map.support_cells.has(Vector2i(5, 2)) and map.support_cells.has(Vector2i(4, 1)), "Magic: Heal's reach in green")
	check(map.move_cells.is_empty(), "no move range")
	await press(KEY_DOWN)
	if b.ui.menu_choice() != "Attack" and b.ui.menu_choice() != "Break":
		check(map.support_cells.is_empty() and map.attack_cells.is_empty(), "other entries show no range (%s)" % b.ui.menu_choice())
	await pick("Magic")
	check(map.support_cells.has(Vector2i(5, 2)), "the spell list: the highlighted spell's reach")
	await press(KEY_Z)
	check_eq(b.state, b.State.TARGETING, "picking a target")
	check(map.support_cells.has(Vector2i(4, 3)) and map.area_cells == [Vector2i(5, 2)], "the reach stays, the target on top")
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	# A weapon: an Cheap Sword reaches 1 tile.
	lord.items.assign([Items.make("Cheap Sword")])
	lord.equip(0)
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	while b.ui.menu_choice() != "Attack":
		await press(KEY_DOWN)
	check(map.attack_cells.has(Vector2i(5, 1)) and not map.attack_cells.has(Vector2i(5, 0)), "Attack: the weapons' reach in red")
	await pick("Attack")
	check(map.attack_cells.has(Vector2i(6, 2)), "the weapon list: the highlighted weapon's reach")
	await press(KEY_Z)
	check(map.attack_cells.has(Vector2i(4, 2)) and map.area_cells == [Vector2i(6, 2)], "targeting: the reach, the foe on top")
	await press(KEY_Z)
	check(map.area_cells.is_empty(), "attacking clears the target's shading")


func test_fire_forecast_and_counter() -> void:
	var mage := unit_named("Mage")
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	clear_board([mage, sold])
	mage.set_cell(Vector2i(5, 2))
	sold.set_cell(Vector2i(7, 2))
	var fire := Spells.get_spell("Ember")
	var f := Combat.spell_forecast(mage, sold, fire, b.map)
	check_eq(f.atk.dmg, 10, "Fire damage: INT 6 + 5 - MP 1")
	sold.mp = 0
	check_eq(Combat.spell_damage(mage, sold, fire, b.map), 11, "current MP is magic defense")
	sold.mp = 1
	check(not f.can_counter, "Cheap Spear can't counter at range 2")
	sold.equip(1)
	f = Combat.spell_forecast(mage, sold, fire, b.map)
	check(f.can_counter, "Javelin counters at range 2")
	await b.actions.do_spell_attack(mage, sold, "Ember")
	check_eq(mage.mp, 11, "Fire costs 3 MP")


func test_firestorm_targets_and_cast() -> void:
	var mage := unit_named("Mage")
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var thief := unit_named("Thief", Unit.Team.ENEMY)
	clear_board([mage, sold, brig, thief])
	mage.set_cell(Vector2i(5, 2))
	sold.set_cell(Vector2i(7, 2))
	brig.set_cell(Vector2i(8, 2))
	thief.set_cell(Vector2i(8, 3))
	check_eq(Spells.area_targets(mage, "Firestorm", Vector2i(8, 2), b.units(), b.map).size(), 3, "blast hits 3")
	var centers := Spells.area_centers(mage, "Firestorm", b.map, b.units())
	check(not centers.has(Vector2i(9, 2)), "center beyond range 3 not allowed")
	await b.actions.cast_area(mage, Vector2i(8, 2), "Firestorm")
	check_eq(mage.mp, 6, "Firestorm costs 8 MP")
	check(mage.exp_points >= 3, "EXP awarded per target")


func test_earth_spike_raises_mountain() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var knight := unit_named("Knight")
	clear_board([lord, brig, knight])
	lord.set_cell(Vector2i(1, 4))
	knight.set_cell(Vector2i(2, 6))
	brig.set_cell(Vector2i(3, 4))
	brig.max_hp = 99  # survives even a crit, so it's still there to check afterwards
	brig.hp = 99
	var centers := Spells.area_centers(lord, "Earth Spike", b.map, b.units())
	check(not centers.has(Vector2i(2, 4)), "can't target an existing mountain")
	check(centers.has(Vector2i(3, 4)), "can target an enemy's tile")
	await b.actions.cast_area(lord, Vector2i(3, 4), "Earth Spike")
	check_eq(b.map.terrain_key(Vector2i(3, 4)), "M", "tile became a mountain")
	check_eq(lord.mp, 3, "Earth Spike costs 5 MP")
	check(b.map.get_reachable(brig, b.units()).cells.size() > 1, "unit on the mountain can still leave")
	check(not b.map.get_reachable(knight, b.units()).cells.has(Vector2i(3, 4)), "nobody can enter the mountain")


func test_area_cursor_jumps_gaps() -> void:
	# A ring of centers around the caster at (5, 5) (its own cell is a gap), plus a
	# group cut off from it up and to the right.
	var centers: Array[Vector2i] = [Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 6),
		Vector2i(5, 3), Vector2i(4, 4), Vector2i(8, 1)]
	check_eq(BattleTargeting.area_step(centers, Vector2i(5, 4), Vector2i.DOWN), Vector2i(5, 6),
		"straight ahead, over the gap")
	check_eq(BattleTargeting.area_step(centers, Vector2i(4, 5), Vector2i.RIGHT), Vector2i(6, 5),
		"over the gap sideways too")
	check_eq(BattleTargeting.area_step(centers, Vector2i(5, 4), Vector2i.UP), Vector2i(5, 3), "a plain step")
	check_eq(BattleTargeting.area_step(centers, Vector2i(5, 3), Vector2i.RIGHT), Vector2i(6, 5),
		"nothing in line: the nearest cut-off center further that way")
	check_eq(BattleTargeting.area_step(centers, Vector2i(6, 5), Vector2i.RIGHT), Vector2i(8, 1),
		"and on to the next one")
	check_eq(BattleTargeting.area_step(centers, Vector2i(4, 4), Vector2i.LEFT), Vector2i(4, 4),
		"nothing further that way: stays")
	check_eq(BattleTargeting.area_step(centers, Vector2i(5, 3), Vector2i.LEFT), Vector2i(5, 3),
		"its own group off the line doesn't count: stays at the edge")
	var far: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 0), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 1)]
	check_eq(BattleTargeting.area_step(far, Vector2i(0, 0), Vector2i.RIGHT), Vector2i(4, 0), "in line beats nearer off the line")
	far.erase(Vector2i(4, 0))
	check_eq(BattleTargeting.area_step(far, Vector2i(0, 0), Vector2i.RIGHT), Vector2i(1, 2), "fewest steps")
	far.erase(Vector2i(1, 2))
	check_eq(BattleTargeting.area_step(far, Vector2i(0, 0), Vector2i.RIGHT), Vector2i(3, 1),
		"a tie in steps goes to the one closer to the line")


func test_dance_refreshes_ally() -> void:
	var dancer := unit_named("Dancer")
	var knight := unit_named("Knight")
	clear_board([dancer, knight])
	knight.set_cell(Vector2i(4, 6))
	dancer.set_cell(Vector2i(3, 6))
	knight.has_acted = true
	b.cursor.cell = dancer.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Dance")
	await press(KEY_Z)
	check(not knight.has_acted, "danced ally can act again")
	check(dancer.has_acted, "dancer's turn ends")
	check_eq(dancer.exp_points, roundi(Experience.DANCE_EXP * 1.1), "Dance EXP (Human x1.1)")


func test_duet_refreshes_around_the_troupe() -> void:
	var dancer := unit_named("Dancer")
	var partner := unit_named("Flagbearer")
	var third := unit_named("Cleric")
	var knight := unit_named("Knight")
	var mage := unit_named("Mage")
	var archer := unit_named("Archer")
	clear_board([dancer, partner, third, knight, mage, archer])
	partner.personal_skills.assign(["Dance"])
	third.personal_skills.assign(["Dance"])
	# Dancer (3,6) Duets the Flagbearer (4,6); the Cleric (5,6) is a dancer next to it,
	# so it joins and the Mage (6,6), next to the Cleric only, is refreshed too.
	dancer.set_cell(Vector2i(3, 6))
	partner.set_cell(Vector2i(4, 6))
	third.set_cell(Vector2i(5, 6))
	knight.set_cell(Vector2i(4, 5))
	mage.set_cell(Vector2i(6, 6))
	archer.set_cell(Vector2i(3, 8))
	for u in [partner, third, knight, mage, archer]:
		u.has_acted = true
	var d: Dictionary = b.actions.duet(dancer, partner)
	check_eq(d.troupe, [dancer, partner, third], "troupe chains through adjacent dancers")
	check_eq(d.refreshed, [knight, mage], "refreshes allies who acted next to the troupe")
	await open_menu_in_place(dancer)
	await pick("Dance")
	await press(KEY_Z)
	check(not knight.has_acted and not mage.has_acted, "Duet refreshed them")
	check(archer.has_acted, "an ally out of reach stays spent")
	check(partner.has_acted and third.has_acted and dancer.has_acted, "the troupe isn't refreshed")
	check(b.actions.duet(dancer, knight).is_empty(), "Dancing a non-dancer is a plain Dance")


func test_potion_heals_and_ends_turn() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.set_cell(Vector2i(4, 2))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Items")
	await pick("Potion  3")
	check(not b.ui.menu_options.has("Use"), "Potion at full HP can't be used")
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	lord.hp = 2
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Items")
	await pick("Potion  3")
	await pick("Use")
	check_eq(lord.hp, 17, "Potion heals 15")
	check(lord.has_acted, "using an item ends the turn")
	var potion: Dictionary = lord.items.filter(func(i): return i.name == "Potion")[0]
	check_eq(potion.uses, 2, "one use spent")
	potion.uses = 1
	lord.hp = 2
	lord.use_item(lord.items.find(potion))
	check(lord.items.all(func(i): return i.name != "Potion"), "empty Potion removed")


func test_ether_restores_mp() -> void:
	var mage := unit_named("Mage")
	clear_board([mage])
	mage.set_cell(Vector2i(4, 2))
	b.cursor.cell = mage.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Items")
	await pick("Ether  3")
	check(not b.ui.menu_options.has("Use"), "Ether at full MP can't be used")
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	await press(KEY_X)
	mage.mp = 1
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Items")
	await pick("Ether  3")
	await pick("Use")
	check_eq(mage.mp, mini(16, mage.max_mp), "Ether restores 15 MP, capped at max")
	check(mage.has_acted, "using an Ether ends the turn")
	var ether: Dictionary = mage.items.filter(func(i): return i.name == "Ether")[0]
	check_eq(ether.uses, 2, "one use spent")


func test_equipped_weapon_skips_items() -> void:
	var lord := unit_named("Lord")
	var potion := Items.make("Potion")
	lord.items.push_front(potion)
	check_eq(lord.weapon.name, "Cheap Sword", "equipped = first weapon, not first item")
	lord.equip(0)
	check(lord.items[0] == potion, "equip() ignores consumables")
	check_eq(lord.weapon_ranges().size(), 2, "ranges come from weapons only")


func test_targeting_turns_units() -> void:
	var lord := unit_named("Lord")
	var dancer := unit_named("Dancer")
	clear_board([lord, dancer])
	lord.set_cell(Vector2i(4, 2))
	dancer.set_cell(Vector2i(5, 2))
	lord.faces = -1
	dancer.faces = 1
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Trade")
	check_eq(lord.facing, "walk_right", "picking a target, the unit turns toward it")
	await press(KEY_X)
	check(lord.facing == "" and lord.faces == 1, "backing out, it stands turned that way")
	await pick("Trade")
	await press(KEY_Z)
	check_eq(dancer.faces, -1, "the trade partner turns back toward it")
	check_eq(lord.facing, "", "no pose held while trading")


func test_trade_swap_and_give() -> void:
	var lord := unit_named("Lord")
	var dancer := unit_named("Dancer")
	clear_board([lord, dancer])
	lord.set_cell(Vector2i(4, 2))
	dancer.set_cell(Vector2i(5, 2))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Trade")
	check_eq(b.state, b.State.TARGETING, "choosing a trade partner")
	await press(KEY_Z)
	check_eq(b.state, b.State.TRADE, "trade screen open")
	# Lord: Cheap Sword, Cheap Knife, Potion. Dancer: Potion.
	# Give the Cheap Knife (slot 1) to the Dancer's empty slot 1.
	await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(b.input.trade.cursor, Vector2i(1, 1), "cursor jumps to the partner's first empty slot")
	await press(KEY_Z)
	check_eq(dancer.items.map(func(i): return i.name), ["Potion", "Cheap Knife"], "Knife handed over")
	check_eq(lord.items.map(func(i): return i.name), ["Cheap Sword", "Potion"], "Lord lost the Cheap Knife")
	# Swap the Dancer's Potion (right slot 0) with the Lord's Cheap Sword (left slot 0).
	await press(KEY_UP)
	await press(KEY_Z)
	check_eq(b.input.trade.cursor, Vector2i(0, 2), "cursor jumps to the Lord's first empty slot, not his last item")
	await press(KEY_UP)
	await press(KEY_UP)
	await press(KEY_Z)
	check_eq(lord.items.map(func(i): return i.name), ["Potion", "Potion"], "swap: Lord")
	check_eq(dancer.items.map(func(i): return i.name), ["Cheap Sword", "Cheap Knife"], "swap: Dancer")
	check(lord.weapon.is_empty(), "Lord is now unarmed")
	await press(KEY_X)
	check_eq(b.state, b.State.MENU, "leaving the trade screen returns to the unit menu")
	check(not b.ui.menu_options.has("Attack"), "unarmed Lord has no Attack")


func test_trade_reorders_own_items() -> void:
	var lord := unit_named("Lord")
	var dancer := unit_named("Dancer")
	clear_board([lord, dancer])
	lord.set_cell(Vector2i(4, 2))
	dancer.set_cell(Vector2i(5, 2))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Trade")
	await press(KEY_Z)
	# Lord: Cheap Sword, Cheap Knife, Potion. Pick up the Potion, come back across, drop it on the Cheap Knife.
	await press(KEY_DOWN)
	await press(KEY_DOWN)
	await press(KEY_Z)
	check_eq(b.input.trade.cursor.x, 1, "picking up still jumps to the partner's side")
	await press(KEY_LEFT)
	check_eq(b.input.trade.cursor, Vector2i(0, 1), "Left comes back to the Lord's side while holding")
	await press(KEY_Z)
	check_eq(lord.items.map(func(i): return i.name), ["Cheap Sword", "Potion", "Cheap Knife"], "swapped within the Lord's items")
	check_eq(dancer.items.map(func(i): return i.name), ["Potion"], "the Dancer's untouched")
	check(b.input.move_committed, "reordering commits the move, like any trade")
	# Picking an item and dropping it on itself puts it back.
	await press(KEY_UP)
	await press(KEY_Z)
	await press(KEY_LEFT)
	await press(KEY_UP)
	check_eq(b.input.trade.cursor, Vector2i(0, 0), "back on the held item")
	await press(KEY_Z)
	check_eq(b.input.trade.held, Vector2i(-1, -1), "dropped back where it was")
	check_eq(lord.items.map(func(i): return i.name), ["Cheap Sword", "Potion", "Cheap Knife"], "nothing moved")


func test_trade_repeatable_and_keeps_action() -> void:
	var lord := unit_named("Lord")
	var knight := unit_named("Knight")
	var dancer := unit_named("Dancer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, knight, dancer, brig])
	lord.set_cell(Vector2i(4, 2))
	knight.set_cell(Vector2i(4, 3))
	dancer.set_cell(Vector2i(4, 1))
	brig.set_cell(Vector2i(5, 2))
	knight.has_acted = true
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_RIGHT)
	await press(KEY_LEFT)
	await press(KEY_Z)
	for partner in [knight, dancer, knight]:
		await pick("Trade")
		while b.input.targeting.targets[b.input.targeting.index] != partner:
			await press(KEY_RIGHT)
		await press(KEY_Z)
		# Swap the Lord's first item with the partner's last (Up from its first empty slot).
		await press(KEY_Z)
		await press(KEY_UP)
		await press(KEY_Z)
		await press(KEY_X)
		check_eq(b.state, b.State.MENU, "back in the unit menu after trading with " + partner.unit_name)
		check(not lord.has_acted, "trading doesn't use the action")
	check(knight.has_acted, "trading doesn't refresh an ally that already acted")
	var cell := lord.cell
	await press(KEY_X)
	check_eq(lord.cell, cell, "after a trade, cancel no longer undoes the move")
	check_eq(b.state, b.State.MENU, "cancel keeps the unit menu open")
	await pick("Attack")
	check_eq(b.state, b.State.MENU, "can still attack after trading")


func test_enemy_mage_uses_firestorm_on_cluster() -> void:
	var e_mage := unit_named("Mage", Unit.Team.ENEMY)
	var knight := unit_named("Knight")
	var archer := unit_named("Archer")
	var fighter := unit_named("Fighter")
	# isolate, not clear_board: parked units (e.g. the Dancer, on this Mage's
	# priority list) would otherwise be tempting single targets.
	isolate([e_mage, knight, archer, fighter])
	knight.set_cell(Vector2i(4, 6))
	archer.set_cell(Vector2i(5, 6))
	fighter.set_cell(Vector2i(4, 7))
	e_mage.set_cell(Vector2i(10, 6))
	await EnemyAI.take_turn(e_mage, b)
	check_eq(e_mage.mp, 4, "enemy Mage spent 8 MP on Firestorm")


func test_enemy_phases_run_without_errors() -> void:
	await run_enemy_phases()


func test_coastal_raid_phases_run_without_errors() -> void:
	Levels.selected = "coastal_raid"
	b.queue_free()
	await process_frame
	await _fresh_battle()
	Levels.selected = "river_crossing"
	await run_enemy_phases()


func test_danger_zone_toggle_and_coverage() -> void:
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	var e_mage := unit_named("Mage", Unit.Team.ENEMY)
	clear_board([brig])
	brig.set_cell(Vector2i(10, 2))
	check(b.map.danger_cells.is_empty(), "danger zone starts hidden")
	await press(KEY_C)
	check(b.danger_on, "C toggles the danger zone on")
	# Brigand: MOV 5 plus a Hatchet (range 1-2) reaches 7 tiles out along row 2.
	check(b.map.danger_cells.has(Vector2i(3, 2)), "cell 7 tiles from the Brigand is threatened")
	check(not b.map.danger_cells.has(Vector2i(0, 0)), "far corner is safe")
	# Enemy spells only count while the caster can afford them.
	e_mage.mp = 0
	var ranges: Array[Vector2i] = b.offense_ranges(e_mage)
	check(ranges.size() == 1 and ranges[0] == Vector2i(1, 1), "Mage with 0 MP only threatens with its staff")
	await press(KEY_C)
	check(b.map.danger_cells.is_empty(), "C again hides it")


func test_danger_zone_follows_a_move_before_acting() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, brig])
	await process_frame
	lord.set_cell(Vector2i(5, 2))
	brig.set_cell(Vector2i(10, 2))
	await press(KEY_C)
	var before: Dictionary = b.map.danger_cells.duplicate()
	check(before.has(Vector2i(4, 2)), "the Brigand can cross the river at row 2 and reach the west bank")
	# Move the Lord onto the crossing (7, 2) without acting yet: it blocks the way.
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_RIGHT)
	await press(KEY_RIGHT)
	await press(KEY_Z)
	check_eq(b.state, b.State.MENU, "moved, picking an action")
	check_eq(lord.cell, Vector2i(7, 2), "on the crossing")
	check(not b.map.danger_cells.has(Vector2i(4, 2)), "the danger zone updates: the crossing is blocked")
	await press(KEY_X)
	check_eq(b.map.danger_cells, before, "undoing the move restores it")


func test_status_spell_range() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.spells.assign(["Sleep"])  # range 1-3, no damage
	check(not b.offense_ranges(lord).has(Spells.reach_ranges("Sleep", lord)), "status spells aren't attack range")
	b.cursor.cell = lord.cell + Vector2i.UP
	await press(KEY_DOWN)
	check(not b.map.status_cells.is_empty(), "hover shows the status spell range")
	check(b.map.status_cells.all(func(c: Vector2i) -> bool: return not b.map.attack_cells.has(c)),
		"apart from the attack range (red wins where both reach)")
	check(b.map.support_cells.all(func(c: Vector2i) -> bool: return not b.map.status_cells.has(c)),
		"and the support range")


func test_hover_and_mark_enemy() -> void:
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([sold, brig])
	sold.set_cell(Vector2i(10, 4))
	brig.set_cell(Vector2i(10, 8))
	b.cursor.cell = Vector2i(9, 4)
	await press(KEY_RIGHT)
	check(b.input.hovered == sold, "hovering an enemy tracks it")
	check(not b.map.move_cells.is_empty() and not b.map.attack_cells.is_empty(), "hover shows its ranges")
	await press(KEY_LEFT)
	check(b.input.hovered == null and b.map.move_cells.is_empty(), "moving off clears the ranges")
	await press(KEY_RIGHT)
	await press(KEY_Z)
	check(b.marked.has(sold), "Z marks the enemy")
	check_eq(b.map.marked_cells, b.enemy_threat(sold), "red overlay is the enemy's threat")
	check_eq(b.state, b.State.IDLE, "marking keeps browsing")
	await press(KEY_LEFT)
	check(not b.map.marked_cells.is_empty(), "red overlay stays after moving away")
	# A second mark adds to the overlay.
	b.cursor.cell = Vector2i(9, 8)
	await press(KEY_RIGHT)
	await press(KEY_Z)
	var both: Dictionary = b.enemy_threat(sold)
	both.merge(b.enemy_threat(brig))
	check_eq(b.map.marked_cells, both, "overlay covers every marked enemy")
	# Z again unmarks; a dead enemy's mark is dropped.
	await press(KEY_Z)
	check(not b.marked.has(brig), "Z again unmarks")
	sold.hp = 0
	b.refresh_threat()
	check(b.marked.is_empty() and b.map.marked_cells.is_empty(), "dead enemy's mark is removed")


func test_peace_drops_marks() -> void:
	# Regression: in the princess campaign's last chapter, a Royal Guard marked before
	# "@peace purple, blue" kept its red zone for the rest of the map.
	var sold := unit_named("Soldier", Unit.Team.ENEMY)
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	b.marked.assign([sold, brig])
	b.refresh_threat()
	brig.team = Unit.Team.OTHER  # still hostile (Other fights the player here)
	Factions.set_hostile(Unit.Team.OTHER, Unit.Team.PLAYER, true)
	b.refresh_threat()
	check(b.marked.has(brig), "a mark stays on a unit that changed sides but is still a threat")
	Factions.set_hostile(Unit.Team.ENEMY, Unit.Team.PLAYER, false)
	Factions.set_hostile(Unit.Team.OTHER, Unit.Team.PLAYER, false)
	b.refresh_threat()
	check(b.marked.is_empty(), "making peace drops the marks")
	check(b.map.marked_cells.is_empty(), "and their red zone")


func test_danger_zone_follows_each_ai_turn() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, brig])
	await process_frame
	lord.set_cell(Vector2i(0, 9))
	brig.set_cell(Vector2i(14, 0))
	b.danger_on = true
	b.marked.assign([brig])
	b.refresh_threat()
	var before: Dictionary = b.map.danger_cells.duplicate()
	var start := brig.cell
	await b.phases.ai_phase(Unit.Team.ENEMY)
	check(brig.cell != start, "the Brigand moved")
	check(b.map.danger_cells != before, "the danger zone moved with it")
	check_eq(b.map.danger_cells, b.threat_of(b.threats_to(Unit.Team.PLAYER)), "to where it is now")
	check_eq(b.map.marked_cells, b.enemy_threat(brig), "and so did its mark")


func test_danger_zone_drops_a_kill_before_canto() -> void:
	var lord := unit_named("Lord")
	var fighter := unit_named("Fighter")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	isolate([lord, fighter, brig])  # the Brigand stays, so the kill isn't a Victory
	await process_frame
	lord.set_cell(Vector2i(0, 0))
	ride(fighter, "Rouncey")
	give_weapon(fighter, "Cheap Spear")
	fighter.dexterity = 50  # can't miss
	fighter.set_cell(Vector2i(5, 6))
	brig.set_cell(Vector2i(14, 0))
	var victim := _spawn_enemy(Vector2i(6, 6), 1)
	b.danger_on = true
	b.marked.assign([victim])
	b.refresh_threat()
	check(b.map.marked_cells.has(victim.cell), "the victim's zone shows")
	b.cursor.cell = fighter.cell
	await press(KEY_Z)
	await press(KEY_Z)  # stay put
	await pick("Attack")
	await press(KEY_Z)  # the weapon
	await press(KEY_Z)  # the target
	for i in 600:
		if b.input.canto_move or b.state == b.State.GAME_OVER:
			break
		await process_frame
	check(not is_instance_valid(victim) or victim.hp <= 0, "the victim died")
	check(b.input.canto_move, "the rider gets its Canto move")
	check(b.marked.is_empty() and b.map.marked_cells.is_empty(), "the dead victim's mark is gone")
	check_eq(b.map.danger_cells, b.threat_of(b.threats_to(Unit.Team.PLAYER)), "and the danger zone is only the survivor's")


## Skirmish (the Commando's): after an attack from 2 tiles away, a Canto move of 1 tile.
func test_skirmish_moves_one_tile_after_a_ranged_attack() -> void:
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([archer, brig])
	archer.set_cell(Vector2i(4, 2))
	brig.set_cell(Vector2i(6, 2))
	brig.hp = brig.max_hp
	archer.personal_skills.assign(["Skirmish"])
	b.cursor.cell = archer.cell
	await press(KEY_Z)
	await press(KEY_Z)  # stay put
	await pick("Attack")
	await press(KEY_Z)  # the weapon
	await press(KEY_Z)  # the target
	for i in 600:
		if b.input.canto_move or archer.has_acted or b.state == b.State.GAME_OVER:
			break
		await process_frame
	check(b.input.canto_move, "Skirmish: a move after the ranged attack")
	check(b.input.reach.cells.keys().all(func(c: Vector2i) -> bool: return BattleMap.distance(c, Vector2i(4, 2)) <= 1),
		"only 1 tile from where it shot")
	# The arrow keeps to that too: none on a cell past the limit, though the MOV left
	# would reach it.
	await press(KEY_LEFT)
	await press(KEY_LEFT)
	check(b.map.arrow_path.is_empty(), "no arrow 2 tiles away")
	await press(KEY_RIGHT)
	check_eq(b.map.arrow_path, [Vector2i(4, 2), Vector2i(3, 2)] as Array[Vector2i], "an arrow 1 tile away")
	archer.personal_skills.clear()


func test_arrow_follows_cursor_trail() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.set_cell(Vector2i(4, 2))
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	for k in [KEY_RIGHT, KEY_DOWN, KEY_RIGHT]:
		await press(k)
	var trail: Array[Vector2i] = [Vector2i(4, 2), Vector2i(5, 2), Vector2i(5, 3), Vector2i(6, 3)]
	check_eq(b.map.arrow_path, trail, "arrow follows the cursor's trail while it's a cheapest way")
	await press(KEY_UP)
	var cheapest: Array[Vector2i] = [Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)]
	check_eq(b.map.arrow_path, cheapest, "a detour snaps to the cheapest path (canto MOV isn't wasted)")
	await press(KEY_DOWN)
	await press(KEY_UP)
	check_eq(b.map.arrow_path, cheapest, "backtracking shortens the arrow")
	# (9, 2) is exactly MOV 5 away; (10, 2) is out of range.
	for i in 4:
		await press(KEY_RIGHT)
	check(b.map.arrow_path.is_empty(), "arrow hides when the cursor leaves the move range")
	await press(KEY_LEFT)
	check_eq(b.map.arrow_path.size(), 6, "back in range: shortest path to (9, 2)")
	await press(KEY_Z)
	check_eq(lord.cell, Vector2i(9, 2), "unit moves to the arrow's end")
	check_eq(b.state, b.State.MENU, "then the action menu opens")


func test_status_screen() -> void:
	var lord := unit_named("Lord")
	var screen: StatusScreen = b.ui.status_screen
	b.cursor.cell = lord.cell
	await press(KEY_D)
	check_eq(b.state, b.State.STATUS, "D opens the status screen")
	check(screen.visible and screen.unit == lord, "shows the unit under the cursor")
	check_eq(screen.page, 0, "starts on the Stats page")
	var texts := _texts(screen)
	for expected in ["Lord", "Swordsman", "Human", "Lv 1", "Exp 0"]:
		check(texts.has(expected), "left column shows '%s'" % expected)
	# HP and MP: "cur / " and the max in labels of their own (the max can glow).
	var meters: Array = screen._left.find_children("", "HBoxContainer", true, false).map(
		func(row: Node) -> String: return "".join(row.get_children().map(func(l: Label) -> String: return l.text)))
	for expected in ["18 / 18", "8 / 8"]:
		check(meters.has(expected), "left column shows '%s'" % expected)
	check(texts.has("Atk") and texts.has(str(Combat.base_attack(lord))), "Stats page: Atk from the combat formula")
	# Pages: Right flips, Left flips back; the Items page lists weapons (type, uses) and spells.
	await press(KEY_RIGHT)
	check_eq(screen.page, 1, "Right: Items page")
	texts = _texts(screen)
	check(texts.has("E") and texts.has("Cheap Sword"), "equipped weapon marked")
	check(texts.has("Sword") and not texts.has("Mt"), "weapons show their type, not their numbers")
	check(texts.has("Weapons"), "the Items page lists the weapon types it can use")
	check(Glossary.weapon_type("sword").contains("beats Axe, loses to Spear"), "with their place in the triangle")
	check(Glossary.weapon_type("bow").contains("Outside"), "bows sit outside it")
	check(not texts.has("Atk"), "the combat numbers moved to the Stats page")
	check(texts.has("Earth Spike"), "spells listed")
	var sorted := StatusScreen._by_source([["A", "Personal"], ["B", "Class"], ["C", "Bayard"], ["D", "Race"], ["E", "Class"]])
	check_eq(sorted.map(func(p): return p[0]), ["D", "B", "E", "A", "C"], "innate skills: race, class, personal, then the mount's")
	await press(KEY_RIGHT)
	await press(KEY_RIGHT)
	check_eq(screen.page, 3, "players have a 4th page (Bio)")
	check(_texts(screen).any(func(t): return t.contains("river crossing")), "biography events shown")
	# A full page leaves out the least notable moments first.
	var bio_before := lord.biography.duplicate()
	lord.biography.append(Text.entry("Seized {map}.", {"map": "Old Fort"}))
	for i in 30:
		lord.biography.append(Text.entry("Barely survived {foe} at {map}, with {hp} HP left.", {"foe": "Foe %d" % i, "map": "X", "hp": 1}))
	screen._render()
	await process_frame
	var bio_texts := _texts(screen)
	check(bio_texts.any(func(t): return t.contains("Seized Old Fort")), "a full Bio page keeps the notable moments")
	check(not bio_texts.any(func(t): return t.contains("Foe 0 ")), "drops the least notable, oldest first")
	check(bio_texts.any(func(t): return t.contains("Foe 29 ")), "keeping the newest that fit")
	check(bio_texts.any(func(t): return t.contains("less notable moments")), "and says how many it left out")
	lord.biography = bio_before
	screen._render()
	# In battle, the last page is the map as it stands, the unit ringed.
	await press(KEY_RIGHT)
	check_eq(screen.pages()[screen.page], "Map", "a Map page in battle")
	var shown: Array = screen._page.get_children().filter(func(c): return c is Minimap)
	check(shown.size() == 1 and shown[0].board.units.any(func(u): return u.focus and u.cell == lord.cell),
		"the whole map, the unit ringed")
	await press(KEY_RIGHT)
	check_eq(screen.page, 0, "pages wrap around")
	# Up/Down changes unit and keeps the page.
	await press(KEY_RIGHT)
	await press(KEY_DOWN)
	check(screen.unit != lord and screen.unit.team == Unit.Team.PLAYER, "Down shows the next ally")
	check_eq(screen.page, 1, "and stays on the same page")
	await press(KEY_X)
	check_eq(b.state, b.State.IDLE, "X closes it")
	check(not screen.visible, "screen hidden")


func test_status_screen_detail_mode() -> void:
	var lord := unit_named("Lord")
	var screen: StatusScreen = b.ui.status_screen
	b.cursor.cell = lord.cell
	await press(KEY_D)
	await press(KEY_D)
	check(screen.detail, "D again enters detail mode")
	check_eq(screen.highlighted_text(), Glossary.stat("str", lord), "starts on the page's first entry (STR)")
	check(screen.highlighted_text().contains("Cap: 20"), "stat help mentions the cap")
	await press(KEY_UP)
	check_eq(screen.highlighted_text(), tr(Glossary.COMBAT.atk), "Up from the top wraps to the page's bottom row (Atk)")
	await press(KEY_DOWN)
	check_eq(screen.highlighted_text(), Glossary.stat("str", lord), "and Down wraps back")
	await press(KEY_DOWN)
	check_eq(screen.highlighted_text(), Glossary.stat("int", lord), "Down moves to the next entry")
	await press(KEY_RIGHT)
	check(screen.highlighted_text().begins_with(tr(Glossary.STATS.mov)), "Right: the second column, the nearest line (MOV)")
	await press(KEY_RIGHT)
	check(screen.highlighted_text().begins_with(tr(Glossary.STATS.mov)), "nothing level further right: stays (not down to Rng)")
	await press(KEY_LEFT)
	check_eq(screen.highlighted_text(), Glossary.stat("str", lord), "Left: STR, on MOV's row")
	await press(KEY_DOWN)
	await press(KEY_LEFT)
	check_eq(screen.highlighted_text(), Glossary.unit_class(lord), "Left jumps to the left column (class)")
	await press(KEY_DOWN)
	check(screen.highlighted_text().begins_with("Human"), "then race")
	await press(KEY_DOWN)
	check_eq(screen.highlighted_text(), Glossary.stat("lv", lord), "then level")
	await press(KEY_DOWN)
	check_eq(screen.highlighted_text(), Glossary.stat("hp", lord), "then HP, below it though not in line")
	await press(KEY_DOWN)
	check_eq(screen.highlighted_text(), Glossary.stat("mp", lord), "then MP")
	await press(KEY_DOWN)
	check_eq(screen.highlighted_text(), Glossary.unit_class(lord), "Down from the bottom wraps to the top (class)")
	await press(KEY_UP)
	check_eq(screen.highlighted_text(), Glossary.stat("mp", lord), "Up from the top wraps to the bottom (MP)")
	await press(KEY_UP)
	await press(KEY_UP)
	check_eq(screen.highlighted_text(), Glossary.stat("exp", lord), "Up from HP: EXP, the nearest above it")
	await press(KEY_LEFT)
	check_eq(screen.highlighted_text(), Glossary.stat("lv", lord), "Left: level, on the same row")
	await press(KEY_D)
	check(not screen.detail and b.state == b.State.STATUS, "D leaves detail mode, screen stays open")
	await press(KEY_RIGHT)
	await press(KEY_D)
	check_eq(screen.highlighted_text(), Glossary.weapon_type("sword"), "Items page: starts on the weapon types")
	await press(KEY_DOWN)
	check(screen.highlighted_text().begins_with("Cheap Sword (Sword)"), "then the items: weapon details")
	await press(KEY_X)
	check(not screen.detail and b.state == b.State.STATUS, "X also leaves detail mode first")
	await press(KEY_X)
	check_eq(b.state, b.State.IDLE, "a second X closes the screen")
	# Enemies have no Bio page.
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	b.cursor.cell = brig.cell
	await press(KEY_D)
	check_eq(screen.page_count(), 4, "enemies: Stats, Items, Skills and Map only")
	await press(KEY_X)


func test_status_screen_skills_page() -> void:
	var lord := unit_named("Lord")
	var screen: StatusScreen = b.ui.status_screen
	lord.learned.assign(["Celerity", "Brawn"])
	lord.temporary_skills.assign(["Unstoppable"])
	b.cursor.cell = lord.cell
	await press(KEY_D)
	screen.page = screen.pages().find("Skills")
	screen.change_page(0)
	var texts := _texts(screen)
	check(texts.has("Temporary") and texts.has("Unstoppable"), "temporary skills get their own section")
	var label_of := func(text: String) -> Label:
		return screen._page.get_children().filter(func(c): return c is Label and c.text == text)[0]
	var temporary_y: float = label_of.call("Temporary").position.y
	check(label_of.call("Learned  2/5").position.y < temporary_y, "after the learned ones")
	lord.items.append(Items.make("Gorget"))
	screen._render()
	check(temporary_y < label_of.call("Equipment").position.y, "before equipment")
	lord.items.pop_back()
	var celerity: Label = label_of.call("Celerity")
	var brawn: Label = label_of.call("Brawn")
	check(celerity.position.y == brawn.position.y and brawn.position.x - celerity.position.x == StatusScreen.SKILL_COLUMN,
		"skills two to a row")
	check(not screen._more_below.visible, "a page that fits doesn't scroll")
	lord.temporary_skills.clear()
	screen._render()
	check(not _texts(screen).has("Temporary"), "no section without temporary skills")
	# A page too long for the panel is cut off, and scrolls to follow the highlight.
	lord.learned.assign(["Celerity", "Brawn", "Wrath", "Impale", "Evasion"])
	lord.temporary_skills.assign(["Strength +2", "Magic +2", "Skill +2", "Skill +4", "Max HP +5", "Max MP +5",
		"Speed +2", "Luck +4", "Defense +2", "Warding", "Crit +20", "Death Blow", "Bow Range +1", "Spell Range +1",
		"Harpoon", "Remote Casting", "Footwork", "Prayer", "Hex", "Mana Thrift"])
	screen._render()
	check(screen._scroll_limit() > 100 and screen._more_below.visible and not screen._more_above.visible,
		"too long: an arrow says there's more below")
	await press(KEY_D)
	# Down the left column (Adaptable, 3 learned rows, 10 temporary ones) to the bottom.
	for i in 13:
		await press(KEY_DOWN)
		var node: Control = screen._entries[screen._detail_index].node
		var y: float = (node.global_position - screen._view.global_position).y
		if y < 0 or y + node.size.y > screen._view.size.y:
			check(false, "the highlighted entry stays in view (%s)" % node.get("text"))
			break
	check_eq(screen._scroll, screen._scroll_limit(), "scrolled down to the bottom row")
	check(screen._more_above.visible and not screen._more_below.visible, "an arrow up, none down")
	await press(KEY_DOWN)
	check(screen._scroll == 0 and screen._entries[screen._detail_index].node.text == "Adaptable",
		"wrapping to the top scrolls back up")
	await press(KEY_X)
	await press(KEY_X)
	lord.learned.clear()
	lord.temporary_skills.clear()


func test_temporary_skills() -> void:
	var stats := {"class": "Swordsman", "items": [], "hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5,
		"temporary": ["Stone Body"]}
	var boss := Unit.create("Boss", Unit.Team.ENEMY, Vector2i.ZERO, stats)
	check(Skills.has_handling(boss, "immovable") and boss.tags.has("heavy"), "roster temporary skills count as its own, body ones too")
	check(Skills.sources(boss).has(["Stone Body", "Temporary"]), "sourced as Temporary")
	var copy := SaveGame.unit_from_dict(SaveGame.unit_to_dict(boss))
	check_eq(copy.temporary_skills, boss.temporary_skills, "saved with the unit")
	copy.free()
	Campaign._reset_for_next_map(boss)
	check(boss.temporary_skills.is_empty() and not Skills.has(boss, "Stone Body"), "the chapter's end drops them")
	check(not boss.tags.has("heavy") and boss.move_type != "heavy", "and what they gave its body")
	boss.free()


func test_campaign_stat_and_level_rules() -> void:
	var lord := unit_named("Lord")
	# Uniform caps (the default): one cap for every stat but HP and MP, LCK included.
	Campaign.overrides = {"uniform_cap": 25}
	check(lord.stat_cap("str") == 25 and lord.stat_cap("lck") == 25 and lord.stat_cap("hp") == 80,
		"a uniform cap of 25 moves every stat but HP and MP")
	# Caps by class: LCK goes up to 30 unless the campaign says otherwise.
	check_eq(lord.stat_cap("mp"), 40, "uniform caps: MP 40")
	Campaign.overrides = {"stat_caps": "class"}
	check(lord.stat_cap("lck") == Campaign.GBA_LUCK_CAP and lord.stat_cap("mp") == Campaign.GBA_MP_CAP,
		"class caps: LCK 30, MP 60")
	check_eq([Classes.caps("Swordmaster").agi, Classes.caps("Swordmaster").str, Classes.caps("Phantom").str],
		[30, 24, 20], "each class its own caps, 20 where it sets none")
	Campaign.overrides = {"stat_caps": "class", "luck_cap": 40, "mp_cap": 50}
	check_eq([lord.stat_cap("lck"), lord.stat_cap("mp")], [40, 50], "the campaign's luck and MP caps")
	# Tiers, and what a campaign changes by tier.
	check_eq([Classes.tier("Gent"), Classes.tier("Swordsman"), Classes.tier("Swordmaster"), Classes.tier("Performer")],
		["trainee", "tier1", "tier2", "special"], "the four tiers")
	Campaign.overrides = {"level_caps": {"trainee": 30}, "promotion_levels": {"tier1": 10, "skip": 20},
		"learn_levels": {"tier1": {10: 5}}}
	check(Classes.level_cap("Gent") == 30 and Classes.level_cap("Swordsman") == Experience.LEVEL_CAP,
		"a trainee level cap of 30; the others keep theirs")
	check_eq([Classes.promotion_level("Swordsman", "Swordmaster"), Classes.promotion_level("Gent", "Swordsman"),
		Classes.promotion_level("Gent", "Swashbuckler")], [10, 5, 20], "tier 1 promotes at 10; trainees at 5, or skip at 20")
	check_eq(Classes.first_promotion_level("Gent"), 5, "a trainee's first chance")
	check_eq(Classes.learn_table("Swordsman"), {5: "Speed +2"}, "the Swordsman's Lv 10 skill comes at 5")
	check_eq(Classes.learn_table("Swordmaster"), {20: "Flow"}, "tier 2's stays")
	Campaign.overrides = {}


func test_total_and_internal_levels() -> void:
	var lord := unit_named("Lord")
	var foe := unit_named("Brigand", Unit.Team.ENEMY)
	var offset := Classes.lower_tier_levels(lord.unit_class)
	check_eq([lord.total_level, lord.level_offset], [lord.level, offset], "a new unit counts its level and the tiers below")
	var start := lord.total_level
	Experience.apply_level_up(lord, {})
	check_eq(lord.total_level, start + 1, "every level-up counts")
	check_eq(lord.internal_level(), lord.level, "keep: EXP goes by the level")
	Campaign.overrides = {"promotion": "reset"}
	check_eq(lord.internal_level(), lord.level + offset, "reset: plus the tiers below its class")
	Campaign.overrides = {"promotion": "per_class"}
	check_eq(lord.internal_level(), start + 1 + offset, "per class: every level it has had")
	check_eq(Experience.combat_exp(lord, foe, true, false),
		Experience.exp_for_levels(lord.internal_level(), foe.internal_level(), true, false), "combat EXP uses them")
	Campaign.overrides = {}
	# Personal learn tables go by total levels, the class's by the class level.
	lord.learn_table = {start + 1: "Celerity"}
	check_eq(lord.skills_learned_at(1, start + 1), ["Celerity"] as Array[String], "a personal skill at its total level")
	# A save from before total levels: counted from its level.
	var data := SaveGame.unit_to_dict(lord)
	data.erase("total_level")
	var loaded := SaveGame.unit_from_dict(data)
	check_eq(loaded.total_level, loaded.level, "an older save counts from its level")
	loaded.free()


func test_stat_caps() -> void:
	var lord := unit_named("Lord")
	check_eq(lord.stat_cap("str"), 20, "default cap 20")
	check_eq(lord.stat_cap("hp"), 80, "HP cap 80")
	check_eq(lord.stat_cap("mp"), 40, "MP cap 40")
	lord.strength = 20
	check(lord.is_capped("str"), "STR 20 is capped")
	# A capped stat never grows, even at a 100% growth.
	lord.growths = {"str": 100, "dex": 100}
	for i in 20:
		var gains := Experience.roll_level_up(lord)
		check(not gains.has("str"), "capped STR doesn't roll")
	Experience.apply_level_up(lord, {"str": 1})
	check_eq(lord.strength, 20, "applying a gain never passes the cap")
	# Every stat rolls for every unit: INT too, caster or not.
	lord.growths = {"int": 100}
	lord.spells.clear()
	check(not lord.is_caster(), "not a caster")
	check(Experience.roll_level_up(lord).has("int"), "a non-caster still rolls INT")
	# Growths past 100%: a sure point per full 100%, the rest a chance at one more.
	check_eq(Experience.roll_growth(200), 2, "200% is +2")
	check_eq(Experience.roll_growth(0), 0, "0% is nothing")
	var rolls := {}
	for i in 200:
		rolls[Experience.roll_growth(150)] = true
	check_eq(rolls.keys().size(), 2, "150% is +1 or +2")
	check(rolls.has(1) and rolls.has(2), "150% gives both")
	lord.strength = 19
	lord.growths = {"str": 300}
	check_eq(Experience.roll_level_up(lord).get("str"), 1, "a gain stops at the cap")
	# The status screen draws capped stats in the glowing color.
	b.cursor.cell = lord.cell
	await press(KEY_D)
	var screen: StatusScreen = b.ui.status_screen
	check(not screen._glow.is_empty(), "capped stat glows")
	var glows := func(text: String) -> bool:
		return screen._glow.any(func(n: CanvasItem) -> bool: return n is Label and n.text == text)
	check(not glows.call(str(lord.max_hp)) and not glows.call(tr("Lv %d") % lord.level),
		"HP's max and the level don't glow below their caps")
	await press(KEY_X)
	# Level, max HP and max MP at their caps glow too.
	lord.base_max_hp = lord.stat_cap("hp")
	lord.base_max_mp = lord.stat_cap("mp")
	lord.level = lord.level_cap()
	await press(KEY_D)
	check(glows.call(str(lord.max_hp)), "capped max HP glows")
	check(glows.call(str(lord.max_mp)), "capped max MP glows")
	check(glows.call(tr("Lv %d") % lord.level), "the level cap glows")
	check(lord.portrait_texture() == null or screen.find_child("PortraitShadow", true, false) != null,
		"the portrait casts a shadow")
	await press(KEY_X)


func test_mp_bar_grays_when_no_spell_affordable() -> void:
	var lord := unit_named("Lord")
	var mage := unit_named("Mage")
	check(lord.can_cast_any(), "Lord with 8 MP can cast Earth Spike (5)")
	lord.mp = 4
	check(not lord.can_cast_any(), "Lord with 4 MP can't cast anything: bar goes gray")
	mage.mp = 3
	check(mage.can_cast_any(), "Mage with 3 MP can still cast Fire (3)")
	mage.mp = 2
	check(not mage.can_cast_any(), "Mage with 2 MP can't cast anything")


func test_hp_bar_option() -> void:
	var lord := unit_named("Lord")
	lord.hp = lord.max_hp
	lord._shown_hp = lord.max_hp
	check_eq(Settings.value("hp_bars"), "hurt", "defaults to When hurt")
	check(not lord.shows_hp_bar(), "When hurt: hidden at full HP")
	lord.take_damage(3)
	check(lord.shows_hp_bar(), "shows once hurt, while the bar drains")
	lord._shown_hp = lord.hp
	lord.heal(3)
	check(lord.hp == lord.max_hp and lord.shows_hp_bar(), "healed to full: shows until the bar fills")
	lord._shown_hp = lord.max_hp
	check(not lord.shows_hp_bar(), "hidden once it has filled")
	Settings.set_value("hp_bars", "always")
	check(lord.shows_hp_bar(), "Always: shows at full HP")
	Settings.set_value("hp_bars", "off")
	lord.hp -= 3
	check(not lord.shows_hp_bar(), "Off: hidden even when hurt")
	Settings.set_value("hp_bars", "hurt")


func test_hover_own_units() -> void:
	var lord := unit_named("Lord")
	var cleric := unit_named("Cleric")
	b.cursor.cell = lord.cell + Vector2i.UP
	await press(KEY_DOWN)
	check(b.input.hovered == lord, "hovering your own unit tracks it")
	var lord_reach: Dictionary = b.map.get_reachable(lord, b.units())
	check_eq(b.map.move_cells.size(), lord_reach.cells.size() + lord_reach.through.size(), "hover shows its move range")
	check(not lord_reach.through.is_empty(), "the Lord's reach passes through allies")
	for c: Vector2i in lord_reach.through:
		check(b.map.move_cells.has(c) and not b.map.attack_cells.has(c), "allies in reach show as move cells, not attack")
	check(not b.map.attack_cells.is_empty(), "and its attack range")
	# Units that already acted still show their ranges.
	lord.has_acted = true
	await press(KEY_UP)
	await press(KEY_DOWN)
	check(not b.map.move_cells.is_empty(), "acted units show ranges too")
	lord.has_acted = false
	# Healers show their support range (green) where it reaches past their weapon
	# (red wins where both reach, and a staff covers Heal's range 1).
	cleric.items.clear()
	b.cursor.cell = cleric.cell + Vector2i.UP
	await press(KEY_DOWN)
	check(not b.map.support_cells.is_empty(), "Cleric hover shows heal range")
	# Z on your own unit still selects it rather than marking.
	await press(KEY_Z)
	check_eq(b.state, b.State.SELECTED, "Z selects your unit")
	check(b.marked.is_empty(), "own units are never marked")


func test_shove_pushes_ally() -> void:
	var knight := unit_named("Knight")
	var fighter := unit_named("Fighter")
	clear_board([knight, fighter])
	knight.set_cell(Vector2i(4, 6))
	fighter.set_cell(Vector2i(5, 6))
	b.cursor.cell = knight.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Shove")
	check_eq(b.state, b.State.TARGETING, "Shove asks for a target")
	check_eq(b.map.area_cells, [Vector2i(6, 6)], "landing cell is previewed")
	check(b.ui._spell_label.text.contains("Fighter"), "preview names the target")
	await press(KEY_Z)
	check_eq(fighter.cell, Vector2i(6, 6), "ally pushed one cell away")
	check_eq(knight.cell, Vector2i(4, 6), "shover stays put")
	check(knight.has_acted, "shoving ends the shover's turn")
	check(not fighter.has_acted, "the shoved ally can still act")
	check_eq(b.state, b.State.IDLE, "back to browsing")


## Ram (the Bruiser's): Shove pushes up to 2 tiles, as far as the way is clear.
func test_ram_shoves_further() -> void:
	var knight := unit_named("Knight")
	var fighter := unit_named("Fighter")
	var lord := unit_named("Lord")
	clear_board([knight, fighter, lord])
	knight.set_cell(Vector2i(4, 6))
	fighter.set_cell(Vector2i(5, 6))
	knight.personal_skills.assign(["Ram"])
	check_eq(b.actions.shove_destination(knight, fighter), Vector2i(7, 6), "two tiles with Ram")
	lord.set_cell(Vector2i(7, 6))
	check_eq(b.actions.shove_destination(knight, fighter), Vector2i(6, 6), "one when the second is taken")
	lord.set_cell(Vector2i(6, 6))
	check(not b.actions.can_shove(knight, fighter), "none when the first is taken")
	lord.set_cell(Vector2i(10, 9))
	b.cursor.cell = knight.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Shove")
	check_eq(b.map.area_cells, [Vector2i(7, 6)], "the preview shows where it lands")
	await press(KEY_Z)
	check_eq(fighter.cell, Vector2i(7, 6), "pushed two cells")
	knight.personal_skills.clear()


## Shove works on foes too: it ends the shover's turn and gives no EXP. Braced (heavy
## armour) stops foes' Shove, not allies'; shoving a neutral provokes it.
func test_shove_foes() -> void:
	var lord := unit_named("Lord")
	var knight := unit_named("Knight")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, knight, brig])
	lord.set_cell(Vector2i(4, 6))
	brig.set_cell(Vector2i(5, 6))
	knight.set_cell(Vector2i(10, 9))
	check(b.actions.shove_targets(lord).has(brig), "a foe is a Shove target")
	var exp_before := lord.exp_points
	b.cursor.cell = lord.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Shove")
	await press(KEY_Z)
	check_eq(brig.cell, Vector2i(6, 6), "foe pushed one cell away")
	check(lord.has_acted, "shoving a foe ends the turn")
	check_eq(lord.exp_points, exp_before, "and gives no EXP")
	lord.has_acted = false
	# Braced: foes can't shove it, its own side can.
	brig.set_cell(Vector2i(5, 6))
	brig.personal_skills.assign(["Braced"])
	check(not b.actions.can_shove(lord, brig), "a Braced foe can't be shoved")
	knight.set_cell(Vector2i(4, 5))
	knight.personal_skills.assign(["Braced"])
	check(b.actions.can_shove(lord, knight), "a Braced ally can")
	brig.personal_skills.clear()
	knight.personal_skills.clear()
	for c in ["Guard", "Sentry", "Bruiser", "Warder", "Juggernaut", "Vanguard", "Paviser", "Stalwart"]:
		check(Classes.get_data(c).get("skills", []).has("Braced"), "%s is Braced" % c)
	# A neutral can be shoved, and that provokes it.
	brig.set_cell(Vector2i(10, 8))
	knight.set_cell(Vector2i(10, 7))
	brig.team = Unit.Team.NEUTRAL
	brig.set_cell(Vector2i(5, 6))
	check(b.actions.can_shove(lord, brig), "a neutral can be shoved")
	await b.actions.do_shove(lord, brig)
	check(Factions.hostile(Unit.Team.NEUTRAL, Unit.Team.PLAYER), "and is provoked")
	Factions.reset()
	brig.team = Unit.Team.ENEMY

func test_drag_back() -> void:
	var lord := unit_named("Lord")
	var fighter := unit_named("Fighter")
	var archer := unit_named("Archer")
	clear_board([lord, fighter, archer])
	check(Mounts.species_data("Warg").skills.has("Drag Back"), "Beasts drag back, from their family")
	fighter.set_cell(Vector2i(5, 6))
	lord.set_cell(Vector2i(4, 6))
	check(b.actions.drag_back_targets(fighter).is_empty(), "only with the skill")
	fighter.temporary_skills.assign(["Drag Back"])
	archer.set_cell(Vector2i(6, 6))
	check(b.actions.drag_back_targets(fighter).is_empty(), "not with the tile behind it taken")
	archer.set_cell(Vector2i(12, 2))
	b.cursor.cell = fighter.cell
	await press(KEY_Z)
	await press(KEY_Z)
	await pick("Drag Back")
	check_eq(b.state, b.State.TARGETING, "Drag Back asks for an ally")
	await press(KEY_Z)
	check_eq([fighter.cell, lord.cell], [Vector2i(6, 6), Vector2i(5, 6)], "it steps back and the ally follows")
	check(fighter.has_acted and not lord.has_acted, "it ends the unit's turn, not the ally's")
	fighter.temporary_skills.clear()


func test_stationed_and_anchored() -> void:
	var lord := unit_named("Lord")
	var knight := unit_named("Knight")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, knight, brig])
	lord.set_cell(Vector2i(4, 2))
	knight.set_cell(Vector2i(5, 2))
	knight.temporary_skills.assign(["Stationed"])
	check(knight.mov == 0 and knight.mov_text() == "--", "Stationed: MOV 0, shown as --")
	check(b.map.get_reachable(knight, b.units()).cells.keys() == [knight.cell], "it can't go anywhere")
	check(b.actions.can_shove(lord, knight), "but can still be Shoved")
	knight.temporary_skills.assign(["Anchored"])
	check(knight.mov_text() == "--" and not knight.can_be_repositioned(), "Anchored: no MOV, and can't be repositioned")
	check(not b.actions.can_shove(lord, knight) and not knight.can_be_carried(), "neither Shoved nor Rescued")
	knight.temporary_skills.clear()
	check(knight.mov > 0 and b.actions.can_shove(lord, knight), "without them, back to normal")
	# The presets grant them; an anchored enemy only threatens from its own tile and holds.
	var boss := Unit.create("Boss", Unit.Team.ENEMY, Vector2i(10, 9), {"class": "Swordsman", "items": ["Cheap Sword"],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "ai": {"preset": "boss"}})
	b.units_root.add_child(boss)
	check_eq(boss.temporary_skills, ["Anchored"], "the boss preset anchors it")
	check_eq(EnemyAI.current_move(boss), "hold", "the AI holds")
	check_eq(EnemyAI.movement_cells(boss, b).keys(), [boss.cell], "the danger zone counts only its tile")
	var turret := Unit.create("Turret", Unit.Team.ENEMY, Vector2i.ZERO, {"class": "Swordsman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "ai": {"preset": "turret"},
		"temporary": ["Warding"]})
	check_eq(turret.temporary_skills, ["Stationed", "Warding"], "turrets are Stationed; a roster's own add on")
	b.events.recruit(turret)
	check_eq(turret.temporary_skills, ["Warding"], "recruited, it leaves its post, keeping the map's own")
	turret.free()
	var mover := Unit.create("Mover", Unit.Team.ENEMY, Vector2i.ZERO, {"class": "Swordsman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5, "ai": {"preset": "boss", "temporary": []}})
	check(mover.temporary_skills.is_empty() and mover.mov == 5 and mover.is_boss, "a boss can opt out")
	mover.free()


func test_dormant() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.set_cell(Vector2i(4, 2))
	var stats := {"class": "Swordsman", "items": ["Cheap Sword"], "hp": 20, "str": 5, "dex": 5, "agi": 5,
		"lck": 5, "def": 5, "ai": {"preset": "sleeper", "wake": {"radius": 2}}}
	var sleeper := Unit.create("Sleeper", Unit.Team.ENEMY, Vector2i(10, 2), stats)
	b.units_root.add_child(sleeper)
	check_eq(sleeper.temporary_skills, ["Dormant"], "a sleeper holding still is Dormant")
	check(sleeper.mov == 5 and EnemyAI.movement_cells(sleeper, b).size() > 1, "only a label: its MOV still counts")
	EnemyAI.update_wake(sleeper, b)
	check(Skills.has(sleeper, "Dormant"), "still asleep")
	lord.set_cell(Vector2i(8, 2))
	EnemyAI.update_wake(sleeper, b)
	check(sleeper.ai_awake and not Skills.has(sleeper, "Dormant"), "waking drops it")
	var guard := Unit.create("Guard", Unit.Team.ENEMY, Vector2i.ZERO, stats.merged({"ai": {"move": "guard", "wake": {"turn": 3}}}, true))
	check(guard.temporary_skills.is_empty(), "a sleeper that still moves isn't Dormant")
	guard.free()
	var recruit := Unit.create("Recruit", Unit.Team.ENEMY, Vector2i.ZERO, stats)
	b.events.recruit(recruit)
	check(recruit.temporary_skills.is_empty(), "recruited, it's no longer Dormant")
	recruit.free()


func test_shove_blocked_cases() -> void:
	var lord := unit_named("Lord")
	var knight := unit_named("Knight")
	var archer := unit_named("Archer")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, knight, archer, brig])
	# Into a mountain: Knight at (3, 4) pushed toward (2, 4).
	lord.set_cell(Vector2i(4, 4))
	knight.set_cell(Vector2i(3, 4))
	check(not b.actions.can_shove(lord, knight), "can't shove into a mountain")
	# Into a river: (7, 5) is water.
	lord.set_cell(Vector2i(5, 5))
	knight.set_cell(Vector2i(6, 5))
	check(not b.actions.can_shove(lord, knight), "can't shove into a river")
	# Into another unit.
	lord.set_cell(Vector2i(4, 2))
	knight.set_cell(Vector2i(5, 2))
	archer.set_cell(Vector2i(6, 2))
	check(not b.actions.can_shove(lord, knight), "can't shove into an occupied cell")
	# Foes can be shoved too (test_shove_foes); non-adjacent allies can't.
	brig.set_cell(Vector2i(4, 3))
	check(b.actions.can_shove(lord, brig), "an adjacent foe can be shoved")
	archer.set_cell(Vector2i(4, 0))
	check(not b.actions.can_shove(lord, archer), "ally must be adjacent")
	# Off a raised mountain is fine.
	b.map.set_terrain(Vector2i(4, 3), "M")
	brig.set_cell(Vector2i(10, 9))
	knight.set_cell(Vector2i(4, 3))
	lord.set_cell(Vector2i(4, 4))
	check(b.actions.can_shove(lord, knight), "a unit standing on a mountain can be shoved off it")
	check_eq(b.actions.shove_targets(lord), [knight], "shove_targets lists only valid allies")


func test_broken_weapons_and_repair() -> void:
	var pair := await _duel()
	var lord: Unit = pair[0]
	var brig: Unit = pair[1]
	_spawn_enemy(Vector2i(14, 9))
	b.units_root.add_child(Unit.create("Idle", Unit.Team.PLAYER, Vector2i(0, 0), {"class": "Axeman", "items": [],
		"hp": 20, "str": 5, "dex": 5, "agi": 5, "lck": 5, "def": 5}))
	var sword := lord.items[0]
	var atk := Combat.base_attack(lord)
	var hit := Combat.base_hit(lord)
	sword.uses = 1
	check(lord.use_weapon(), "the last use breaks it")
	check(Weapons.is_broken(sword) and lord.items.has(sword), "it stays in the inventory")
	check(not lord.use_weapon(), "a broken weapon doesn't break again")
	check_eq(Combat.base_attack(lord), atk - sword.mt + floori(sword.mt / 2.0), "half Mt")
	check_eq(Combat.base_hit(lord), hit - Weapons.BROKEN_HIT_PENALTY, "-30 Hit")
	check_eq(Combat.base_crit(lord), int(lord.combat_dex() * 0.5), "no Crit")
	check_eq(Items.label(sword), "Cheap Sword  broken", "menus say it's broken")
	check(Glossary.item(sword).contains("BROKEN"), "and so does its description")
	check(Combat.damage(lord, brig, b.map) >= 0 and lord.can_attack_at(1), "it can still attack")
	# Repair Kit: pick the weapon from the Items menu.
	lord.items.append(Items.make("Repair Kit"))
	await open_menu_in_place(lord)
	await pick("Items")
	await pick("Repair Kit  2")
	await pick("Use")
	check_eq(b.input.menus.context, "repair", "choose what to repair")
	await press(KEY_X)
	check_eq(b.input.menus.context, "item", "X: back to the kit's submenu")
	await pick("Use")
	await pick("Cheap Sword  0/46")
	check_eq(sword.uses, Weapons.max_uses(sword), "repaired to full uses")
	check(not Weapons.is_broken(sword), "and no longer broken")
	check_eq(lord.items.filter(func(it): return it.name == "Repair Kit")[0].uses, 1, "the kit has a use left")
	check(lord.has_acted, "repairing ends the turn")
	check(not Items.can_use(lord, lord.items[-1]), "nothing left to repair")


func test_item_submenu_equip_and_discard() -> void:
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.items.assign([Items.make("Cheap Sword"), Items.make("Masterwork Sword"), Items.make("Potion")])
	await open_menu_in_place(lord)
	await pick("Items")
	await pick("Cheap Sword  46  (E)")
	check(not b.ui.menu_options.has("Equip"), "the equipped weapon has no Equip")
	check(not b.ui.menu_options.has("Use"), "weapons have no Use")
	await press(KEY_X)
	check_eq(b.input.menus.context, "items", "X: back to the items")
	await pick(Items.label(lord.items[1]))
	check_eq(b.ui.menu_options, ["Equip", "Discard"] as Array[String], "a spare weapon: Equip, Discard")
	await pick("Equip")
	check_eq(lord.items[0].name, "Masterwork Sword", "equipped (moved to the top)")
	check_eq(b.input.menus.context, "items", "back in the items menu")
	check_eq(b.ui.menu_index, 0, "on the weapon just equipped")
	check(not lord.has_acted, "equipping doesn't end the turn")
	await pick("Potion  3")
	await pick("Discard")
	check_eq(b.input.menus.context, "discard", "discarding asks first")
	await pick("Cancel")
	check_eq(b.input.menus.context, "item", "Cancel: back to the item")
	check_eq(lord.items.size(), 3, "nothing discarded")
	await pick("Discard")
	await pick("Discard")
	check(lord.items.all(func(it): return it.name != "Potion"), "the Potion is gone")
	check_eq(b.input.menus.context, "items", "back in the items menu")
	check(not lord.has_acted, "discarding doesn't end the turn")
	check(b.input.move_committed, "but the move can't be taken back")


func test_slow_plan_doesnt_skip_the_walk() -> void:
	# Regression: the AI's planning time went into the walk's first frame, so units in
	# a crowd seemed to teleport most of their path.
	Battle.speed_boost = 1.0  # this test checks the real game speed
	await process_frame
	var lord := unit_named("Lord")
	clear_board([lord])
	lord.set_cell(Vector2i(2, 2))
	var path: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)]
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 200:
		pass  # a slow plan
	var done := [false]
	var walk := func() -> void:
		await lord.move_along(path)
		done[0] = true
	walk.call()
	var biggest := 0.0
	var last := lord.position
	while not done[0]:
		await process_frame
		biggest = maxf(biggest, last.distance_to(lord.position))
		last = lord.position
	check(biggest < BattleMap.TILE, "it walks tile by tile (biggest step %.1f px)" % biggest)


func test_units_keep_facing_after_moving_and_fighting() -> void:
	var lord := unit_named("Lord")
	var brig := unit_named("Brigand", Unit.Team.ENEMY)
	clear_board([lord, brig])
	lord.set_cell(Vector2i(5, 2))
	check_eq(lord.faces, 0, "at first it faces its team's way")
	await lord.move_along([Vector2i(5, 2), Vector2i(4, 2), Vector2i(4, 3)] as Array[Vector2i])
	check_eq(lord.faces, -1, "walking left, then down: it still faces left")
	brig.set_cell(Vector2i(5, 3))
	for u in [lord, brig]:
		u.max_hp = 99  # both live through it, whatever the rolls
		u.hp = 99
	await b.actions.do_combat(lord, brig)
	check_eq(lord.faces, 1, "after a fight it faces the foe it fought")
	check_eq(brig.faces, -1, "and so does the foe")
