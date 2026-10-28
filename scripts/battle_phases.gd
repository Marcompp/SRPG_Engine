class_name BattlePhases
extends Node
## Turn flow: player and enemy phases, reinforcements, game over, and
## leaving the battle (campaign, suspend/resume).

var battle: Battle

const PREP_SCENE := "res://scenes/prep.tscn"

## Where the cursor was when the player phase ended (Autocursor off brings it back there).
var _end_turn_cell := Vector2i(-1, -1)


# --- Phases -------------------------------------------------------------------

func start_player_phase() -> void:
	battle.state = Battle.State.BUSY
	battle.enemy_phase = false
	battle.ui.hide_info()
	# Every unit, including carried ones, so passengers can act once set down.
	for u in battle.units_root.get_children():
		if u is Unit:
			u.has_acted = false
			u.refreshed = false
			u.refresh_pending = false
	clear_inspire(Unit.Team.PLAYER)
	for u in battle.units_of(Unit.Team.PLAYER):
		u.regen_mp(u.mp_regen())
	battle.turn += 1
	start_phase_music(Unit.Team.PLAYER)
	await battle.ui.show_banner(tr(Factions.PHASE_BANNERS[Unit.Team.PLAYER]) + "\n" + battle.turn_text(), Color("2850b0"))
	await heal_on_tiles(Unit.Team.PLAYER)
	await tick_statuses(Unit.Team.PLAYER)
	if check_game_over():
		return
	await battle.events.on_turn(battle.turn, "player")
	if check_game_over():
		return
	await run_berserk(Unit.Team.PLAYER)
	if check_game_over():
		return
	# Autocursor: start on the Lord (or the first unit). Off, back where the cursor was
	# when the last player phase ended (the first turn still starts on the Lord).
	var players := battle.units_of(Unit.Team.PLAYER)
	if not Settings.value("autocursor") and _end_turn_cell.x >= 0:
		battle.cursor.cell = _end_turn_cell
	elif not players.is_empty():
		var lords := players.filter(func(u: Unit) -> bool: return u.is_lord)
		battle.cursor.cell = (lords[0] if not lords.is_empty() else players[0]).cell
	battle.refresh_threat()
	# Turn rewind can come back here.
	battle.turn_history.append(SaveGame.capture(battle, false))
	# Auto save: the turn can be resumed from here (level select > Resume).
	if Settings.value("auto_save"):
		SaveGame.write_suspend(battle)
	battle.state = Battle.State.IDLE
	battle.input.refresh_info()


## Inspire lasts until the start of the inspired side's next phase, and so do statuses
## that end then (Statuses.end_at_phase_start).
func clear_inspire(team: Unit.Team) -> void:
	for u in battle.units_root.get_children():
		if u is Unit and u.team == team:
			u.inspire_bonus = 0
			u.bonus_used = false
			Statuses.end_at_phase_start(u)


## Healing tiles (e.g. Forts), regeneration (Trolls) and allies' Prayer restore a
## share of max HP to `team`'s units at the start of that team's phase.
func heal_on_tiles(team: Unit.Team) -> void:
	var healed := false
	for u in battle.units_of(team):
		var rate: float = battle.map.terrain_heal(u.cell) + Skills.turn_heal(u)
		for ally in battle.units_of(team):
			if ally != u and BattleMap.distance(ally.cell, u.cell) == 1:
				rate += Skills.ally_turn_heal(ally)
		if rate > 0.0 and u.hp < u.max_hp:
			var amount := mini(ceili(u.max_hp * rate), u.max_hp - u.hp)
			u.heal(amount)
			u.popup("+%d" % amount, Color.PALE_GREEN)
			healed = true
	if healed:
		await get_tree().create_timer(0.5).timeout


## Statuses at the start of `team`'s phase (see Statuses): tick damage (Poison), then
## units that can't act (Sleep, Petrify) start the phase as having acted. A unit
## killed by a tick falls with no EXP for anyone.
func tick_statuses(team: Unit.Team) -> void:
	var shown := false
	var dead: Array[Unit] = []
	for u in battle.units_of(team):
		if u.statuses.is_empty():
			continue
		var damage := Statuses.tick_damage(u)
		if damage > 0:
			u.take_damage(damage)
			u.popup("-%d" % damage, Color("b050e0"))
			shown = true
			if u.hp <= 0:
				dead.append(u)
				continue
		if Statuses.restricts(u, "act"):
			u.has_acted = true
	if shown:
		await get_tree().create_timer(0.5).timeout
	if not dead.is_empty():
		await battle.actions.remove_dead(dead, "Succumbed to poison")


## Berserk units of `team` take their turn under AI control (see EnemyAI); the
## enemy phase does this for enemies as part of their normal turns.
func run_berserk(team: Unit.Team) -> void:
	for u in battle.units_of(team):
		if not is_instance_valid(u) or u.hp <= 0 or u.has_acted or not Statuses.is_berserk(u):
			continue
		await EnemyAI.take_turn(u, battle)
		if check_game_over():
			return


## End of `team`'s phase: its units' statuses count down a turn (see Statuses).
func count_down_statuses(team: Unit.Team) -> void:
	var shown := false
	for u in battle.units_of(team):
		for ended in Statuses.count_down(u):
			u.popup(tr("{status} wore off").format({"status": ended}), Color.LIGHT_GRAY)
			shown = true
	if shown:
		await get_tree().create_timer(0.5).timeout


## Ends the player phase, then each AI side gets its phase (Factions.PHASE_ORDER),
## then the next turn's player phase.
func end_player_phase() -> void:
	battle.state = Battle.State.BUSY
	_end_turn_cell = battle.cursor.cell
	battle.ui.hide_info()
	await count_down_statuses(Unit.Team.PLAYER)
	battle.enemy_phase = true
	for side in Factions.PHASE_ORDER:
		if side == Unit.Team.PLAYER:
			continue
		# The enemy phase always runs (reinforcements); other sides only with units.
		if side != Unit.Team.ENEMY and battle.units_of(side).is_empty():
			continue
		if not await ai_phase(side):
			return
	if check_game_over(true):
		return
	start_player_phase()


## The phase's track and sound (see Sound): the map's "music" entry for the side
## ({"enemy": "boss_theme"}), or "<side>_phase".
func start_phase_music(side: Unit.Team) -> void:
	Sound.music(phase_track(side))
	Sound.play("phase")


func phase_track(side: Unit.Team) -> String:
	var key := Factions.key(side)
	return Levels.get_level(Levels.selected).get("music", {}).get(key, key + "_phase")


## One AI side's phase: start-of-phase effects, then each of its units' turns.
## Returns false if the battle ended during it.
func ai_phase(side: Unit.Team) -> bool:
	# Greyed out means "done this phase", so the other sides' units turn back to color.
	for u in battle.units_root.get_children():
		if u is Unit and u.team != side:
			u.has_acted = false
	start_phase_music(side)
	await battle.ui.show_banner(tr(Factions.PHASE_BANNERS[side]), Factions.BANNER_COLORS[side])
	clear_inspire(side)
	for e in battle.units_of(side):
		e.regen_mp(e.mp_regen())
	await heal_on_tiles(side)
	await tick_statuses(side)
	if check_game_over():
		return false
	if side == Unit.Team.ENEMY:
		await spawn_reinforcements()
	await battle.events.on_turn(battle.turn, Factions.key(side))
	for u in battle.units_of(side):
		u.ai_waking = maxi(0, u.ai_waking - 1)
	var sleepers := battle.units_of(side).filter(EnemyAI.is_asleep)
	EnemyAI.update_all_wake(battle, side)
	for u: Unit in sleepers:
		if is_instance_valid(u) and u.ai_awake:
			await battle.events.on_wake(u)
	for e in battle.units_of(side):
		# has_acted: reinforcements that just arrived wait for the next phase.
		if not is_instance_valid(e) or e.hp <= 0 or e.has_acted:
			continue
		await EnemyAI.take_turn(e, battle)
		if is_instance_valid(e) and e.hp > 0:
			await battle.events.on_area(e)
		if check_game_over():
			return false
		# Galeforce: one more turn.
		if is_instance_valid(e) and e.hp > 0 and e.refresh_pending:
			e.refresh_pending = false
			e.has_acted = false
			await EnemyAI.take_turn(e, battle)
			if check_game_over():
				return false
	await count_down_statuses(side)
	return true


## The level's reinforcements for this turn appear on their cell, or the nearest
## free cell they can stand on within 2 tiles (blocked otherwise), and wait a phase.
func spawn_reinforcements() -> void:
	var arrived := false
	for wave in Levels.get_level(Levels.selected).get("reinforcements", []):
		if wave.turn != battle.turn:
			continue
		for data in wave.units:
			var u := Unit.create(data.name, Unit.Team.ENEMY, data.cell, data)
			var cell := free_cell_near(u, data.cell)
			if cell == Vector2i(-1, -1):
				u.free()
				continue
			u.set_cell(cell)
			u.has_acted = true
			battle.units_root.add_child(u)
			arrived = true
	if arrived:
		battle.refresh_threat()
		await battle.ui.show_banner(tr("Reinforcements!"), Color("b02828"))


## The free cell within 2 of `origin` nearest to it that `u` can stand on, or
## (-1, -1) if there's none (reinforcements, and units spawned by events).
func free_cell_near(u: Unit, origin: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := origin + Vector2i(dx, dy)
			if absi(dx) + absi(dy) > 2 or battle.unit_at(c) != null or not battle.can_stand_on(u, c):
				continue
			if best == Vector2i(-1, -1) or BattleMap.distance(origin, c) < BattleMap.distance(origin, best):
				best = c
	return best


## Checks the map objective (see Objectives); `turn_over` is true right after an
## enemy phase ends, when survive/defend maps count a turn as done.
func check_game_over(turn_over := false) -> bool:
	# Once decided, it stays decided: the victory scene switches the state to
	# DIALOGUE, and a later check must not start the scene again.
	if battle.state == Battle.State.GAME_OVER or battle.battle_result != "":
		return true
	var result := Objectives.result(battle, turn_over)
	if result == "":
		return false
	battle.enemy_phase = false
	battle.state = Battle.State.GAME_OVER
	battle.battle_result = result
	discard_suspend()
	var won := result == "victory"
	var hint := tr("Z: restart   X: level select")
	if Campaign.active:
		var last := Campaign.chapter >= Chapters.ORDER.size() - 1
		hint = (tr("Z: continue") if not last else tr("Z: finish the campaign")) if won \
			else tr("Z: retry the chapter   X: level select")
	_show_end(won, hint)
	return true


## The map's victory/defeat scene (if any), then the end screen.
func _show_end(won: bool, hint: String) -> void:
	# Caught: the catcher speaks to the Lord ("caught" events) before the defeat scene.
	var caught: Array[Unit] = []
	if not won:
		caught = Objectives.catch(battle, Objectives.of(Levels.get_level(Levels.selected)))
	if not caught.is_empty():
		await battle.events.on_caught(caught[0], caught[1])
	await battle.events.on_end(battle.battle_result)
	Sound.music("victory" if won else "defeat")
	battle.ui.show_end(tr("Victory!") if won else tr("Defeat..."), Color("2850b0") if won else Color("602020"), hint)


# --- Campaign flow (see Campaign) ---------------------------------------------

## End screen, Z: after a win, bank the chapter and move on; after a loss, retry it
## with the army as it was before (the last campaign save).
func continue_campaign() -> void:
	if battle.battle_result == "victory":
		Campaign.finish_chapter(battle)
	else:
		Campaign.load_save()
	if Campaign.is_complete():
		Campaign.active = false
		get_tree().change_scene_to_file(Battle.LEVEL_SELECT_SCENE)
	else:
		get_tree().change_scene_to_file(PREP_SCENE)


# --- Suspend / resume (see SaveGame) ------------------------------------------

## Map menu > Suspend: save the battle and go back to the level select, which then
## offers to resume it.
func suspend() -> void:
	SaveGame.write_suspend(battle)
	get_tree().change_scene_to_file(Battle.LEVEL_SELECT_SCENE)


## Rebuilds a suspended battle and picks the player phase up where it stopped.
func resume_suspended() -> void:
	var data := SaveGame.read_suspend()
	# A campaign chapter needs the campaign it belongs to (army, convoy, chapter).
	if data.get("campaign", false):
		Campaign.select(data.get("campaign_id", Campaign.LEGACY_ID))
	Campaign.active = data.get("campaign", false) and Campaign.load_save()
	battle.events.load_for(data.level)
	SaveGame.restore(battle, data)
	_resume_player_phase()


## Whether the map menu offers Rewind: uses left and a turn start to go back to (this
## turn's only once something has happened in it).
func can_rewind() -> bool:
	return battle.rewinds_left != 0 and (battle.turn_history.size() > 1
		or battle.turn_history.size() == 1 and not turn_untouched())


## Whether nothing has happened since this turn's start: the battle is the same as its
## snapshot (the danger zone and marked enemies are only views, they don't count).
func turn_untouched() -> bool:
	if battle.turn_history.is_empty() or battle.turn_history.back().turn != battle.turn:
		return false
	var now := SaveGame.capture(battle, false)
	var start: Dictionary = battle.turn_history.back().duplicate()
	for key in ["danger_on", "marked"]:
		now.erase(key)
		start.erase(key)
	return now == start


## Turn rewind: back to the start of the player phase of turn_history[index]. Later
## snapshots are dropped and a use is spent. Rebuilds the battle in place.
func rewind_to(index: int) -> void:
	var snapshot: Dictionary = battle.turn_history[index]
	var history := battle.turn_history.slice(0, index + 1)
	var left := battle.rewinds_left - 1 if battle.rewinds_left > 0 else battle.rewinds_left
	battle.state = Battle.State.BUSY
	battle.input.selected = null
	battle.map.clear_ranges()
	for child in battle.units_root.get_children():
		battle.units_root.remove_child(child)
		child.queue_free()
	SaveGame.restore(battle, snapshot)
	battle.turn_history = history
	battle.rewinds_left = left
	if Settings.value("auto_save"):
		SaveGame.write_suspend(battle)
	var players := battle.units_of(Unit.Team.PLAYER)
	battle.cursor.cell = players[0].cell if not players.is_empty() else Vector2i.ZERO
	battle.camera.snap(battle.cursor.cell)
	battle.cursor.snap()
	await battle.ui.show_banner(tr("Rewound to") + "\n" + battle.turn_text(), Color("4a3a8a"))
	_resume_player_phase()


func _resume_player_phase() -> void:
	Sound.music(phase_track(Unit.Team.PLAYER))
	var players := battle.units_of(Unit.Team.PLAYER)
	battle.cursor.cell = players[0].cell if not players.is_empty() else Vector2i.ZERO
	battle.enemy_phase = false
	battle.refresh_threat()
	battle.state = Battle.State.IDLE
	battle.input.refresh_info()


## A map that ended can't be resumed.
func discard_suspend() -> void:
	var data := SaveGame.read_suspend()
	if not data.is_empty() and data.level == Levels.selected:
		SaveGame.delete_suspend()
