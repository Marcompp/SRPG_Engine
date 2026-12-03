extends Node2D
class_name Battle
## Battle scene root: the map, units, cursor and UI, plus state shared by
## its parts: input (BattleInput), unit actions (BattleActions) and turn flow
## (BattlePhases). Also answers questions about units on the map and enemy threat.

## What input is accepted right now: BUSY while anything animates, GAME_OVER at the end.
## FORMATION: the prep screen's Check Map, before the battle starts (see BattleInput).
enum State { IDLE, FORMATION, SELECTED, MENU, TARGETING, AREA_TARGET, TRADE, SHOP, RANCH, STATUS, UNIT_LIST, OBJECTIVE, OPTIONS, CHOICE, DIALOGUE, BUSY, GAME_OVER,
	CONVOY }

@onready var map: BattleMap = $Map
@onready var units_root: Node2D = $Units
@onready var cursor: Cursor = $Cursor
@onready var ui: BattleUI = $UI

var state := State.BUSY
## Whether the enemy danger zone overlay is shown (toggled with danger_zone).
var danger_on := false
## Enemies the player marked (Z); their threat is drawn as a red overlay.
var marked: Array[Unit] = []
## Current turn number (a turn is one player phase plus one enemy phase).
var turn := 0
## True during the enemy phase, when holding cancel fast-forwards.
var enemy_phase := false
## Units the camera doesn't follow while they move (@move ... | no camera).
var unfollowed: Array[Unit] = []
## Army units lent to another side this chapter (a chapter's "lent", see
## Campaign.finish_chapter): on the map, or until they fall.
var lent: Array[Unit] = []
## Set by Seize, or by the Lord's Escape: wins seize/escape objectives.
var objective_done := false
## Set by an event's @win or @lose ("victory", "defeat"): ends the map that way.
var forced_result := ""
## Player units that fell this battle ({"name", "turn"}), for campaign permadeath.
var campaign_deaths: Array = []
## Names of the units of every side that fell this battle (objective "protect").
var fallen_names: Array[String] = []
## "victory" or "defeat" once the battle has ended.
var battle_result := ""
## Turn rewind: a snapshot (SaveGame.capture without history) from the start of each
## player phase, oldest first, and the uses left this map (-1: unlimited). The
## Options setting sets the uses when a map starts.
var turn_history: Array = []
var rewinds_left := 0

## Scrolls the view over maps bigger than the screen (see BattleCamera).
var camera: BattleCamera
## Warnings, talk bubbles, boss crowns and loot over the units (see MapMarkers).
var markers: MapMarkers
## The battle's parts, created in _ready (child nodes, so input gets events).
var input: BattleInput
var actions: BattleActions
var phases: BattlePhases
var events: BattleEvents


# --- Setup --------------------------------------------------------------------

func _ready() -> void:
	Text.manual(self)  # the code translates what it shows
	Skills.field = units  # auras and adjacency conditions look at the units on the map
	map.field = units  # units that count as breakable terrain (Skills "as_terrain")
	Skills.funds = func() -> int: return gold  # Golden Lance
	ui.battle_gold = func() -> int: return gold
	Skills.battle_turn = func() -> int: return turn  # Eager
	input = _add_part(BattleInput.new(), "Input")
	actions = _add_part(BattleActions.new(), "Actions")
	phases = _add_part(BattlePhases.new(), "Phases")
	Skills.phase_side = func() -> Unit.Team: return phases.phase_side  # Longshot
	events = _add_part(BattleEvents.new(), "Events")
	events.load_for(Levels.selected)
	camera = BattleCamera.new()
	camera.name = "Camera"
	add_child(camera)
	ui.camera = camera
	ui.status_screen.talk_partners = events.talk_links
	ui.status_screen.map_board = func(u: Unit) -> Dictionary: return Minimap.board_of(self, u)
	# Light and depth on the map, between it and the UI (docs/ui_theme.md).
	add_child(Atmosphere.new(cursor, map))
	markers = MapMarkers.new()
	markers.name = "Markers"
	markers.battle = self
	add_child(markers)
	move_child(markers, units_root.get_index() + 1)  # over the units, under the cursor
	if Campaign.active and Campaign.playing_intro:
		_play_intro()
		return
	if Levels.resume:
		Levels.resume = false
		phases.resume_suspended()
		_start_camera()
		return
	danger_on = Settings.value("danger_zone_default")
	rewinds_left = Settings.value("rewinds")
	var level := Levels.get_level(Levels.selected)
	Factions.reset(level)
	gold = Campaign.gold if Campaign.active else level.get("gold", 0)
	map.load_layout(level.layout, level.get("tile_hp", {}))
	map.load_objects(level.get("objects", []), Objectives.of(level))
	if level.has("deploy"):
		deploy_army(level)
	else:
		for data in level.players:
			units_root.add_child(Unit.from_roster(data.name, Unit.Team.PLAYER, data.cell, data))
	for roster: String in Factions.ROSTERS:
		if roster != "players":
			for data in level.get(roster, []):
				units_root.add_child(Unit.from_roster(data.get("name", ""), Factions.ROSTERS[roster], data.cell, data))
	for data in level.get("guests", []):
		var guest := Unit.from_roster(data.get("name", ""), Unit.Team.PLAYER, data.cell, data, true)
		guest.guest = true
		units_root.add_child(guest)
	var players := units_of(Unit.Team.PLAYER)
	cursor.cell = players[0].cell if not players.is_empty() else Vector2i.ZERO
	_start_camera()
	if Campaign.active and Campaign.checking_map and level.has("deploy"):
		input.formation.start(level.deploy)
		return
	await begin()


## A campaign chapter's intro, before its prep screen (see Campaign.intro_pending): the
## battle scene with the chapter's map but no units, under the intro's background.
## What it did is kept (Campaign.finish_intro); then on to the prep screen.
func _play_intro() -> void:
	var level := Levels.get_level(Levels.selected)
	Factions.reset(level)
	gold = Campaign.gold
	map.load_layout(level.layout, level.get("tile_hp", {}))
	map.load_objects(level.get("objects", []), Objectives.of(level))
	_start_camera()
	await events.on_interlude("intro")
	Campaign.playing_intro = false
	Campaign.finish_intro(self)
	get_tree().change_scene_to_file(BattlePhases.PREP_SCENE)


## Starts the battle: map start events (after the intro, on a test map: a chapter's
## plays before its prep screen), then the first player phase.
func begin() -> void:
	Sound.music(phases.phase_track(Unit.Team.PLAYER))
	if not Campaign.active:
		await events.on_interlude("intro")
	await events.on_start()
	if phases.check_game_over():
		return
	phases.start_player_phase()


func _start_camera() -> void:
	camera.setup(map.cols, map.rows)
	camera.snap(cursor.cell)
	cursor.snap()


## The cell the camera keeps in view: a unit while it moves, otherwise the cursor.
func camera_focus() -> Vector2i:
	for u in units():
		if u.moving and not unfollowed.has(u):
			return Vector2i((u.position / BattleMap.TILE).round())
	return cursor.cell


func _add_part(part: Node, part_name: String) -> Node:
	part.name = part_name
	part.battle = self
	add_child(part)
	return part


## Campaign chapter: the units picked in the prep screen on the chapter's deploy
## cells. The chapter's "locked" units take their own cell; units placed with Check
## Map (Campaign.placement) keep theirs; the rest take the free cells in order (so by
## default the Lord gets the first).
func deploy_army(level: Dictionary) -> void:
	var cells: Array = level.deploy
	var names: Array = Campaign.deployed if not Campaign.deployed.is_empty() else Campaign.default_deployment()
	var cell_of := {}
	# Locked units first: they always start on their own cell.
	var locked: Dictionary = level.get("locked", {})
	for unit_name in names:
		if locked.has(unit_name):
			cell_of[unit_name] = locked[unit_name]
	for unit_name in names:
		var placed: Variant = Campaign.placement.get(unit_name)
		if placed != null and not cell_of.has(unit_name) and cells.has(placed) and not cell_of.values().has(placed):
			cell_of[unit_name] = placed
	var free := cells.filter(func(c): return not cell_of.values().has(c))
	for unit_name in names:
		var data := Campaign.army_unit(unit_name)
		if data.is_empty():
			continue
		if not cell_of.has(unit_name):
			if free.is_empty():
				continue
			cell_of[unit_name] = free.pop_front()
		var u := SaveGame.unit_from_dict(data)
		u.team = Unit.Team.PLAYER
		u.set_cell(cell_of[unit_name])
		units_root.add_child(u)
	# Army units lent to another side this chapter, as they are.
	var lending: Dictionary = level.get("lent", {})
	for unit_name: String in lending:
		var data := Campaign.army_unit(unit_name)
		if data.is_empty() or names.has(unit_name):
			continue
		var u := SaveGame.unit_from_dict(data)
		u.team = maxi(Factions.from_key(lending[unit_name].get("team", "enemy")), 0) as Unit.Team
		u.ai = AIProfiles.resolve(lending[unit_name].get("ai", {}))
		u.set_cell(lending[unit_name].cell)
		units_root.add_child(u)
		lent.append(u)


# --- Queries ------------------------------------------------------------------

## Every living unit, including carried and boarded ones (which are off the map).
func all_units() -> Array[Unit]:
	var result: Array[Unit] = []
	for child in units_root.get_children():
		if child is Unit and child.alive:
			result.append(child)
	return result


## Units on the map (carried units are off the map and excluded).
func units() -> Array[Unit]:
	var result: Array[Unit] = []
	for child in units_root.get_children():
		if child is Unit and child.alive and child.carried_by == null and not child.escaped:
			result.append(child)
	return result


## The army's funds during this battle (docs/economy.md): the campaign's when the
## battle starts, written back to it when the chapter is won.
var gold := 0
## Mounts for the stable when the chapter is won: bought on this map, or swapped out for
## a new steed. Kept here, and saved with the battle, so a rewind or a resume gets them
## right along with the gold (Campaign.finish_chapter moves them).
var stable_arrivals: Array = []


## Adds `amount` to the funds, with a popup on `at`.
func add_gold(amount: int, at: Unit) -> void:
	if amount <= 0:
		return
	gold += amount
	Sound.play("item")
	at.popup(tr("+%d gold") % amount, Color.GOLD, 10.0)


## Units on the map that commands, spells and attacks can pick (Talk excepted, which
## goes by its events): every command's targets come from here, foes_of() and
## targets_of(). Not untargetable ones, nor ones that count as terrain (those are
## broken as tiles: BattleMap.breakable_cells).
func targets() -> Array[Unit]:
	var result: Array[Unit] = []
	Skills.cached(func() -> void: result.assign(units().filter(func(u: Unit) -> bool: return is_targetable(u))))
	return result


## Whether `u` can be picked as a unit (targets()).
static func is_targetable(u: Unit) -> bool:
	return not Skills.flag(u, "untargetable") and not Skills.flag(u, "as_terrain")


## targets() on `team`.
func targets_of(team: Unit.Team) -> Array[Unit]:
	var result: Array[Unit] = []
	result.assign(targets().filter(func(u: Unit) -> bool: return u.team == team))
	return result


## Units the player can select, inspect and see listed (the cursor's unit card, the
## info key, A, the unit list, hover ranges, side counts, the danger zone): not
## unselectable ones (Skills "unselectable").
func shown_units() -> Array[Unit]:
	var result: Array[Unit] = []
	Skills.cached(func() -> void:
		result.assign(units().filter(func(u: Unit) -> bool: return not Skills.flag(u, "unselectable"))))
	return result


## shown_units() on `team`.
func shown_units_of(team: Unit.Team) -> Array[Unit]:
	var result: Array[Unit] = []
	result.assign(shown_units().filter(func(u: Unit) -> bool: return u.team == team))
	return result


## The unit at `cell` the player can see as one (shown_units()), or null.
func shown_unit_at(cell: Vector2i) -> Unit:
	var u := unit_at(cell)
	return u if u and not Skills.flag(u, "unselectable") else null


## Units `u`'s side is hostile to (see Factions) that it may attack.
func foes_of(u: Unit) -> Array[Unit]:
	# targets() filtered, side first: skills cost far more to ask about than sides.
	var result: Array[Unit] = []
	for o in units():
		if Factions.hostile(u.team, o.team) and is_targetable(o):
			result.append(o)
	return result


## Units whose side is hostile to `team` (the danger zone, warnings): those the player
## can see (shown_units()).
func threats_to(team: Unit.Team) -> Array[Unit]:
	# shown_units() filtered, side first: skills cost far more to ask about than sides.
	var result: Array[Unit] = []
	for o in units():
		if Factions.hostile(o.team, team) and not Skills.flag(o, "unselectable"):
			result.append(o)
	return result


## threats_to() that can be defeated as units (targets()): what a rout must defeat, and
## the Objective screen's "left" count.
func foes_left(team: Unit.Team) -> Array[Unit]:
	var result: Array[Unit] = []
	Skills.cached(func() -> void: result.assign(threats_to(team).filter(func(u: Unit) -> bool: return is_targetable(u))))
	return result


func units_of(team: Unit.Team) -> Array[Unit]:
	var result: Array[Unit] = []
	for u in units():
		if u.team == team:
			result.append(u)
	return result


func unit_at(cell: Vector2i) -> Unit:
	# Straight over the children (it's called a lot): the units() test, cell first.
	for child in units_root.get_children():
		if child is Unit and child.cell == cell and child.alive and child.carried_by == null and not child.escaped:
			return child
	return null


## Whether `u` may be placed on `cell` (shoved, dropped, unloaded): the cell must be
## enterable within one move, i.e. cost no more than its MOV. Rivers cost foot units
## 6, so a MOV 5 foot soldier can't be dropped into one. A unit held in place
## (Stationed) counts its MOV as if free: this is about terrain, not a move.
func can_stand_on(u: Unit, cell: Vector2i) -> bool:
	var cost := map.unit_cost(u, cell)
	return cost >= 0 and cost <= u.free_mov()


## Nearest empty cell to `from` that `u` can stand on, not in `taken`, or (-1, -1) if
## there's none. Rings outward from `from`, each in reading order, so the first free
## cell found is the answer.
func nearest_free_cell(u: Unit, from: Vector2i, taken: Array[Vector2i] = []) -> Vector2i:
	var occupied := {}
	for o in units():
		occupied[o.cell] = true
	for c in taken:
		occupied[c] = true
	for r in map.cols + map.rows:
		var ring: Array[Vector2i] = []
		for dy in range(-r, r + 1):
			var dx := r - absi(dy)
			ring.append(from + Vector2i(-dx, dy))
			if dx != 0:
				ring.append(from + Vector2i(dx, dy))
		ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or a.y == b.y and a.x < b.x)
		for c in ring:
			if map.in_bounds(c) and not occupied.has(c) and can_stand_on(u, c):
				return c
	return Vector2i(-1, -1)


## Weapon ranges plus damaging spell reach (status-only spells: see status_ranges),
## for the spells it has the MP for. As on its own phase (Longshot): what it reaches
## when it acts.
func offense_ranges(u: Unit) -> Array[Vector2i]:
	return Skills.as_own_phase(u, _offense_ranges.bind(u))


func _offense_ranges(u: Unit) -> Array[Vector2i]:
	var offense := u.weapon_ranges()
	for s in u.attack_spells():
		if Spells.is_support(s) or Spells.get_spell(s).get("status_only", false) or not Spells.can_afford(u, s):
			continue
		var r := Spells.reach_ranges(s, u)
		if not offense.has(r):
			offense.append(r)
	return offense


## Reach of the unit's status-only spells (Sleep, Silence...): offensive, but no damage.
## Only the ones it has the MP for.
func status_ranges(u: Unit) -> Array[Vector2i]:
	return Skills.as_own_phase(u, _status_ranges.bind(u))


func _status_ranges(u: Unit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for s in u.attack_spells():
		if not Spells.get_spell(s).get("status_only", false) or not Spells.can_afford(u, s):
			continue
		var r := Spells.reach_ranges(s, u)
		if not result.has(r):
			result.append(r)
	return result


## "Turn N", or "Turn N / M" on maps with a turn limit.
func turn_text() -> String:
	var objective := Objectives.of(Levels.get_level(Levels.selected))
	if objective.type in ["survive", "defend"]:
		return tr("Turn %d / %d") % [turn, objective.turns]
	if objective.has("turn_limit"):
		return tr("Turn %d / %d") % [turn, objective.turn_limit]
	return tr("Turn %d") % turn


## The objective window's lines: the goal, then the turn (and on a rout, the foes left).
func goal_lines() -> Array[String]:
	var objective := Objectives.of(Levels.get_level(Levels.selected))
	var status := turn_text()
	if objective.type == "rout":
		status += "  ·  " + tr("%d left") % foes_left(Unit.Team.PLAYER).size()
	return [Objectives.short_text(objective), status]


# --- Enemy threat (danger zone and marked enemies) ----------------------------

## Every cell an enemy could attack next phase: where it can move, plus what its
## weapons and affordable damage spells reach from there.
## Cells `e` could attack this coming phase (none while asleep or petrified).
func enemy_threat(e: Unit) -> Dictionary:
	if Statuses.restricts(e, "act"):
		return {}
	return EnemyAI.threat_from(e, self, EnemyAI.movement_cells(e, self))


func threat_of(enemies: Array[Unit]) -> Dictionary:
	var cells := {}
	for e in enemies:
		cells.merge(enemy_threat(e))
	return cells


## Cells where the objective's "caught_by" side (the Royal Guard) could catch the
## Lord next phase: next to anywhere they can move. For a sleeper with a wake radius,
## the cells where ending a turn would wake it instead.
func catch_zone() -> Dictionary:
	var cells := {}
	for u in Objectives.catchers(self, Objectives.of(Levels.get_level(Levels.selected))):
		if Statuses.restricts(u, "act"):
			continue
		if EnemyAI.is_asleep(u):
			var radius: int = u.ai.wake.get("radius", -1)
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					var c := u.cell + Vector2i(x, y)
					if absi(x) + absi(y) <= radius and map.in_bounds(c):
						cells[c] = true
			continue
		for c in EnemyAI.movement_cells(u, self):
			for d in BattleMap.DIRS:
				if map.in_bounds(c + d):
					cells[c + d] = true
	return cells


## Recomputes the purple (all enemies) and red (marked enemies) overlays. Called
## whenever positions may have changed, and drops marks on enemies that died or
## aren't a threat anymore (recruited, switched sides, or their faction made peace).
func refresh_threat() -> void:
	# A plain loop, not filter(): a marked enemy that died has been freed, and a
	# lambda with a `Unit` parameter can't even be called with a freed object.
	var still: Array[Unit] = []
	for e in marked:
		if is_instance_valid(e) and e.hp > 0 and Factions.hostile(e.team, Unit.Team.PLAYER):
			still.append(e)
	marked = still
	# Read-only planning over many units: skills checked once each (see Skills.cached).
	Skills.cached(func() -> void:
		var danger := {}
		if danger_on:
			danger = threat_of(threats_to(Unit.Team.PLAYER))
			danger.merge(catch_zone())
		map.danger_cells = danger
		map.marked_cells = threat_of(marked))


# --- Game speed ---------------------------------------------------------------

## Extra speed multiplier on top of the game speed. Only the test runner changes it,
## so animations and pauses go by quickly.
static var speed_boost := 1.0


## Game speed comes from Options; holding cancel during the enemy phase multiplies
## it by the fast-forward speed (also from Options).
func _process(_delta: float) -> void:
	_update_focus()
	camera.follow(camera_focus())
	var ff: float = Settings.value("fast_forward_speed") if enemy_phase and Input.is_action_pressed("cancel") else 1.0
	var speed: float = Settings.value("game_speed") * ff * speed_boost
	if Engine.time_scale != speed:
		Engine.time_scale = speed
		ui.show_fast_forward(ff)


## The unit playing its "selected" animation, as in GBA Fire Emblem: the one picked to
## move, else the player's unit under the cursor while browsing (Unit.animation() checks
## it can still act).
var _focus: Unit


func _update_focus() -> void:
	var focus: Unit = null
	if not enemy_phase:
		if is_instance_valid(input.selected):
			focus = input.selected
		elif state in [State.IDLE, State.FORMATION]:
			focus = shown_unit_at(cursor.cell)
	if focus and focus.team != Unit.Team.PLAYER:
		focus = null
	if focus == _focus:
		return
	if is_instance_valid(_focus):
		_focus.focused = false
	_focus = focus
	if focus:
		focus.focused = true


func _exit_tree() -> void:
	# Leaving mid-fast-forward (restart, level select) must not keep the game sped up.
	Engine.time_scale = 1.0
