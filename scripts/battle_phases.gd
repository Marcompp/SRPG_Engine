class_name BattlePhases
extends Node
## Turn flow: player and enemy phases, game over, and leaving the battle (campaign,
## suspend/resume). Reinforcements are events (see BattleEvents.load_for).

var battle: Battle

const PREP_SCENE := "res://scenes/prep.tscn"

## Where the cursor was when the player phase ended (Autocursor off brings it back there).
var _end_turn_cell := Vector2i(-1, -1)
## Whose phase it is.
var phase_side := Unit.Team.PLAYER
## Whether phase_side's music has started (at its banner): before that, during the
## turn's scenes, an @theme for it waits for the banner instead of playing at once.
var phase_music_started := true


# --- Phases -------------------------------------------------------------------

func start_player_phase() -> void:
	battle.state = Battle.State.BUSY
	battle.enemy_phase = false
	phase_side = Unit.Team.PLAYER
	battle.ui.hide_info()
	# Every unit, including carried ones, so passengers can act once set down.
	for u in battle.units_root.get_children():
		if u is Unit:
			u.has_acted = false
			u.refreshed = false
			u.refresh_pending = false
			u.defended_this_phase = false
			u.tiles_moved = 0
			u.held_by_status = false
	clear_inspire(Unit.Team.PLAYER)
	for u in battle.units_of(Unit.Team.PLAYER):
		u.regen_mp(u.mp_regen())
	battle.turn += 1
	if not await _phase_start_effects(Unit.Team.PLAYER, tr(Factions.PHASE_BANNERS[Unit.Team.PLAYER]) \
			+ "\n" + battle.turn_text(), Color("2850b0")):
		return
	battle.cursor.cell = _start_cell()
	# Control comes back once the view gets there, as after reinforcements' pans (the
	# info window and input waking mid-pan made the jump to the Lord jarring).
	await battle.camera.settle()
	battle.refresh_threat()
	# Turn rewind can come back here.
	var snapshot := SaveGame.capture(battle, false)
	battle.turn_history.append(snapshot)
	# Auto save: the turn can be resumed from here (title screen > Resume). Same moment,
	# same snapshot.
	if Settings.value("auto_save"):
		SaveGame.write_suspend(battle, snapshot)
	battle.state = Battle.State.IDLE
	battle.input.refresh_info()


## Where the cursor starts the player phase. Autocursor: on the Lord (or the first
## unit). Off, back where the cursor was when the last player phase ended (the first
## turn still starts on the Lord).
func _start_cell() -> Vector2i:
	var players := battle.units_of(Unit.Team.PLAYER)
	if not Settings.value("autocursor") and _end_turn_cell.x >= 0:
		return _end_turn_cell
	if players.is_empty():
		return battle.cursor.cell
	var lords := players.filter(func(u: Unit) -> bool: return u.is_lord)
	return (lords[0] if not lords.is_empty() else players[0]).cell


## Inspire lasts until the start of the inspired side's next phase, and so do statuses
## that end then (Statuses.end_at_phase_start).
func clear_inspire(team: Unit.Team) -> void:
	for u in battle.units_root.get_children():
		if u is Unit and u.team == team:
			u.inspire_bonus = 0
			u.bonus_used = false
			Statuses.end_at_phase_start(u)


## The start of `team`'s phase: the turn's events (reinforcements among them), then
## the phase banner with the phase's music, then healing and status ticks. The scenes
## play under the last phase's music (or their own @music, which the phase's track
## replaces at the banner). The view goes from where the scenes leave it to each unit
## healed or hurt, with the same pan the Autocursor then takes to the Lord, so nothing
## jumps back and forth. Returns false if the battle ended.
func _phase_start_effects(team: Unit.Team, banner: String, color: Color) -> bool:
	phase_music_started = false
	battle.events.stay_after_scene = true
	await battle.events.on_turn(battle.turn, Factions.key(team))
	battle.events.stay_after_scene = false
	if check_game_over():
		return false
	Sound.music(phase_track(team))
	Sound.play("phase")
	phase_music_started = true
	await battle.ui.show_banner(banner, color)
	await heal_on_tiles(team)
	await tick_statuses(team)
	return not check_game_over()


## Seconds the view stays on each unit healed or hurt at the start of its phase.
const TURN_EFFECT_PAUSE := 0.45


## Healing tiles (e.g. Forts), regeneration (Trolls) and allies' Prayer restore a
## share of max HP to `team`'s units at the start of that team's phase; Skysong adds
## HP equal to a stat. Healing tiles with `mp_heal` (Forts, Thrones) restore a share
## of max MP too. One unit at a time, the camera going to each, as in FE.
func heal_on_tiles(team: Unit.Team) -> void:
	for u in battle.units_of(team):
		var rate: float = battle.map.terrain_heal(u.cell) + Skills.turn_heal(u)
		for ally in battle.units_of(team):
			if ally != u and BattleMap.distance(ally.cell, u.cell) == 1:
				rate += Skills.ally_turn_heal(ally)
		var flat := Skills.turn_heal_flat(u)
		var amount := 0
		if (rate > 0.0 or flat > 0) and u.hp < u.max_hp:
			amount = mini(ceili(u.max_hp * rate) + flat, u.max_hp - u.hp)
		var mp_rate := battle.map.terrain_mp_heal(u.cell)
		var mp_amount := 0
		if mp_rate > 0.0 and u.mp < u.max_mp:
			mp_amount = mini(ceili(u.max_mp * mp_rate), u.max_mp - u.mp)
		if amount == 0 and mp_amount == 0:
			continue
		await _focus_on(u)
		if amount > 0:
			u.heal(amount)
			u.popup("+%d" % amount, Color.PALE_GREEN)
		if mp_amount > 0:
			u.regen_mp(mp_amount)
			u.popup(tr("+%d MP") % mp_amount, Unit.MP_COLOR, 10.0 if amount > 0 else 0.0)
		Sound.play("heal")
		await get_tree().create_timer(TURN_EFFECT_PAUSE).timeout


## Statuses at the start of `team`'s phase (see Statuses): tick damage (Poison), shown
## one unit at a time like healing, then units that can't act (Sleep, Petrify) start
## the phase as having acted. A unit killed by a tick falls there, with no EXP for
## anyone.
func tick_statuses(team: Unit.Team) -> void:
	for u in battle.units_of(team):
		if u.statuses.is_empty():
			continue
		var damage := Statuses.tick_damage(u)
		if damage > 0:
			await _focus_on(u)
			u.take_damage(damage)
			u.popup("-%d" % damage, Color("b050e0"))
			Sound.play("status")
			await get_tree().create_timer(TURN_EFFECT_PAUSE).timeout
			if u.hp <= 0:
				await battle.actions.remove_dead([u], "Succumbed to poison", Statuses.ticks_spare_mount(u))
				continue
		# A player's Spooked mount waits for the end of the phase (run_spooked).
		if Statuses.restricts(u, "act") or team == Unit.Team.PLAYER and Statuses.is_spooked(u):
			u.has_acted = true
			u.held_by_status = Statuses.restricts(u, "act")


## Brings `u` into view (scrolling only if it's near the edge) and puts the cursor on it.
func _focus_on(u: Unit) -> void:
	battle.cursor.cell = u.cell
	battle.camera.follow(u.cell)
	await battle.camera.settle()


## Berserk units of `team` that haven't acted take their turn under AI control (see
## EnemyAI). The player's do at the end of the player phase, after the player had the
## chance to cure them or get out of their way; the AI sides' as part of their normal
## turns.
func run_berserk(team: Unit.Team) -> void:
	for u in battle.units_of(team):
		if not is_instance_valid(u) or u.hp <= 0 or u.has_acted or not Statuses.is_berserk(u) \
				or Statuses.restricts(u, "act"):
			continue
		await EnemyAI.take_turn(u, battle)
		battle.refresh_threat()
		if check_game_over():
			return


## The player's Spooked mounts take their turn under AI control at the end of the
## player phase, after the player had the chance to Soothe them (see Statuses "control").
func run_spooked() -> void:
	for u in battle.units_of(Unit.Team.PLAYER):
		if not is_instance_valid(u) or u.hp <= 0 or not Statuses.is_spooked(u):
			continue
		await EnemyAI.take_turn(u, battle)
		battle.refresh_threat()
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
	await run_berserk(Unit.Team.PLAYER)
	if check_game_over():
		return
	await run_spooked()
	if check_game_over():
		return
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


## The phase's track (see Sound): an event's @theme for the side, else the map's
## "music" entry for it ({"enemy": "boss_theme"}), else "<side>_phase". It starts with
## the phase banner, after the turn's scenes.
func phase_track(side: Unit.Team) -> String:
	var key := Factions.key(side)
	if battle.events.themes.has(key):
		return battle.events.themes[key]
	return Levels.get_level(Levels.selected).get("music", {}).get(key, key + "_phase")


## How long the AI phase may think in one frame before it waits for the next.
const AI_FRAME_BUDGET_MS := 12

## One AI side's phase: start-of-phase effects, then each of its units' turns.
## Returns false if the battle ended during it.
func ai_phase(side: Unit.Team) -> bool:
	phase_side = side
	# Greyed out means "done this phase", so the other sides' units turn back to color.
	for u in battle.units_root.get_children():
		if u is Unit:
			u.defended_this_phase = false
			u.tiles_moved = 0
			u.held_by_status = false
		if u is Unit and u.team != side:
			u.has_acted = false
	clear_inspire(side)
	for e in battle.units_of(side):
		e.regen_mp(e.mp_regen())
	if not await _phase_start_effects(side, tr(Factions.PHASE_BANNERS[side]), Factions.BANNER_COLORS[side]):
		return false
	for u in battle.units_of(side):
		u.ai_waking = maxi(0, u.ai_waking - 1)
	var sleepers := battle.units_of(side).filter(EnemyAI.is_asleep)
	EnemyAI.update_all_wake(battle, side)
	for u: Unit in sleepers:
		if is_instance_valid(u) and u.ai_awake:
			await battle.events.on_wake(u)
	if check_game_over():
		return false
	var frame := -1
	var frame_start := 0
	for e in battle.units_of(side):
		# has_acted: units that arrived this phase wait for the next one.
		if not is_instance_valid(e) or e.hp <= 0 or e.has_acted:
			continue
		# A turn with nothing to show (holding, nothing in reach) takes no frames, so a
		# crowd of them would run in one long frame: let the screen catch up now and then.
		if frame == Engine.get_process_frames() and Time.get_ticks_msec() - frame_start > AI_FRAME_BUDGET_MS:
			await battle.get_tree().process_frame
		if frame != Engine.get_process_frames():
			frame = Engine.get_process_frames()
			frame_start = Time.get_ticks_msec()
		await EnemyAI.take_turn(e, battle)
		if is_instance_valid(e) and e.hp > 0:
			await battle.events.on_area(e)
		# The danger zone follows each unit's move (and whoever its fight killed).
		battle.refresh_threat()
		if check_game_over():
			return false
		# Galeforce: one more turn.
		if is_instance_valid(e) and e.hp > 0 and e.refresh_pending:
			e.refresh_pending = false
			e.has_acted = false
			await EnemyAI.take_turn(e, battle)
			battle.refresh_threat()
			if check_game_over():
				return false
	await count_down_statuses(side)
	return true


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
			else tr("Z: retry the chapter   X: campaign menu")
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


## End screen, Z after a win: the map's "outro" scene, once, before moving on (its
## flags count: the campaign banks the chapter after it).
var _outro_played := false


func play_outro() -> void:
	if battle.battle_result == "victory" and not _outro_played:
		_outro_played = true
		await battle.events.on_interlude("outro")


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
		get_tree().change_scene_to_file(MenuScreen.CAMPAIGN_SCENE)
	else:
		get_tree().change_scene_to_file(PREP_SCENE)


# --- Suspend / resume (see SaveGame) ------------------------------------------

## Map menu > Suspend: save the battle and go back to the title screen, which then
## offers to resume it.
func suspend() -> void:
	SaveGame.write_suspend(battle)
	get_tree().change_scene_to_file(MenuScreen.TITLE_SCENE)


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
