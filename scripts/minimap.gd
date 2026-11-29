class_name Minimap
extends Control
## A level drawn small (the prep screen's preview; reusable wherever a map needs a
## glance): each cell its terrain's color (BattleMap.TERRAIN), with markers for the
## deploy cells, the Lord's start (if the army has one), units (enemies, allies, guests,
## neutrals, others; bosses ringed), villages still to visit, chests and the objective's
## cells. Cells are square, as large as fit, centered.
## legend() lists the markers it drew, for a key beside it. With a `board` (board_of a
## battle, or board_from_save of a turn's snapshot) it shows that instead: the terrain
## as it is now and where every unit stands, one of them ringed, and the cursor.

const DEPLOY_FILL := Color(0.5, 0.7, 1.0, 0.3)
const DEPLOY_EDGE := Color8(127, 178, 255)
const LORD := UiTheme.GOLD_PALE
const CHEST := Color8(201, 162, 74)
const CHEST_EDGE := Color8(107, 78, 30)
const MARKED := Color8(255, 120, 100)
const VILLAGE_ROOF := Color8(222, 120, 70)
const VILLAGE_WALL := Color8(236, 220, 180)
## The cursor's cell on a board: white corner brackets.
const CURSOR := Color(1, 1, 1, 0.95)
## Terrain is dimmed a little so the markers stand out.
const TERRAIN_DIM := 0.25
## Marker names, translated where shown.
const LEGEND := {  # i18n
	"lord": "Your Leader", "player": "Your units", "deploy": "Deploy cells", "enemy": "Enemies", "boss": "Boss",
	"ally": "Allies", "ally_boss": "Allied boss", "guest": "Guests", "neutral": "Neutral", "neutral_boss": "Neutral boss",
	"other": "Others", "other_boss": "Other boss", "village": "Villages", "chest": "Chests", "marked": "Objective",
}

var level: Dictionary:
	set(value):
		level = value
		queue_redraw()

## A board as it stands: {"grid": the terrain rows, "units": [{"cell", "key", "focus"}],
## "chests": [cells], "villages": [cells not yet visited], "marked": the objective's cells,
## optionally "cursor": a cell}. Empty: the level as it starts.
var board: Dictionary:
	set(value):
		board = value
		queue_redraw()

var _shown := {}


## [[marker, label]] for the markers on this level, in LEGEND's order.
func legend() -> Array:
	_collect()
	var rows := []
	for key: String in LEGEND:
		if _shown.has(key):
			rows.append([key, tr(LEGEND[key])])
	return rows


## The legend as rows of marker and label in `parent`, from `pos` down.
func add_legend(parent: Control, pos: Vector2, font_size := 19, row_h := 34.0) -> void:
	var y := pos.y
	for row: Array in legend():
		var marker := _Marker.new()
		marker.key = row[0]
		marker.position = Vector2(pos.x, y + 4)
		marker.size = Vector2(18, 18)
		parent.add_child(marker)
		PrepUi.label(parent, row[1], Vector2(pos.x + 30, y - 2), &"", font_size)
		y += row_h


class _Marker extends Control:
	var key := ""

	func _draw() -> void:
		Minimap.draw_marker(self, key, Rect2(Vector2.ZERO, size))


## Unit lists of a level, and the marker for each.
const UNIT_KEYS := {"allies": "ally", "guests": "guest", "neutrals": "neutral", "others": "other", "enemies": "enemy"}
const MARKER_TEAMS := {"enemy": Unit.Team.ENEMY, "ally": Unit.Team.ALLY, "neutral": Unit.Team.NEUTRAL,
	"other": Unit.Team.OTHER, "player": Unit.Team.PLAYER}
const FOCUS := UiTheme.GOLD_BRIGHT


## The marker for a unit of `team` (a boss, the Leader, a guest: their own). A boss
## off the red side (Captain Thorne, neutral) is its side's key plus "_boss".
static func unit_key(team: int, boss: bool, lord: bool, guest := false) -> String:
	if team == Unit.Team.PLAYER and guest:
		return "guest"
	if team == Unit.Team.PLAYER:
		return "lord" if lord else "player"
	var key := "enemy"
	for k: String in MARKER_TEAMS:
		if MARKER_TEAMS[k] == team:
			key = k
	return boss_key(key) if boss else key


## The boss marker for a side's marker key: "boss" for red, else e.g. "neutral_boss"
## (a side with no boss marker of its own, guests, keeps its plain one).
static func boss_key(key: String) -> String:
	if key == "enemy":
		return "boss"
	return key + "_boss" if LEGEND.has(key + "_boss") else key


## A battle's board as it stands, `focus` ringed.
static func board_of(battle: Battle, focus: Unit = null) -> Dictionary:
	var units := []
	for u in battle.units():
		units.append({"cell": u.cell, "key": unit_key(u.team, u.is_boss, u.is_lord, u.guest), "focus": u == focus})
	return {"grid": battle.map.grid.duplicate(), "units": units, "chests": _closed_chests(battle.map.objects),
		"villages": _open_villages(battle.map.objects), "marked": battle.map.objective_cells.duplicate()}


## The board in a SaveGame.capture() snapshot (a turn the rewind menu offers).
static func board_from_save(data: Dictionary) -> Dictionary:
	var units := []
	for d: Dictionary in data.get("units", []):
		var carried: Variant = d.get("carried_by")
		if d.get("hp", 0) <= 0 or d.get("escaped", false) or (carried is Dictionary and carried.get("__unit", -1) >= 0):
			continue
		units.append({"cell": d.cell, "key": unit_key(d.team, d.get("is_boss", false), d.get("is_lord", false),
			d.get("guest", false)), "focus": false})
	var level := Levels.get_level(data.get("level", Levels.selected))
	return {"grid": data.grid, "units": units, "chests": _closed_chests(data.get("objects", [])),
		"villages": _open_villages(data.get("objects", [])), "marked": Objectives.marked_cells(Objectives.of(level))}


static func _open_villages(objects: Array) -> Array:
	return objects.filter(func(o): return o.get("type", "") == "village" and o.get("state", "intact") == "intact").map(
		func(o): return o.cell)


static func _closed_chests(objects: Array) -> Array:
	return objects.filter(func(o): return o.get("type", "") == "chest" and o.get("state", "") != "opened").map(
		func(o): return o.cell)


## Draws one legend marker in `rect` of `canvas` (for a key beside the map).
static func draw_marker(canvas: CanvasItem, key: String, rect: Rect2) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) / 2.0
	match key:
		"lord":
			var d := r * 0.75
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), LORD)
		"deploy":
			var box := Rect2(rect.position + Vector2.ONE * 2, rect.size - Vector2.ONE * 4)
			canvas.draw_rect(box, DEPLOY_FILL)
			canvas.draw_rect(box, DEPLOY_EDGE, false, 2.0)
		"enemy", "ally", "guest", "neutral", "other", "player":
			canvas.draw_circle(c, r * 0.55, _team_color(key))
		"boss", "ally_boss", "neutral_boss", "other_boss":
			canvas.draw_circle(c, r * 0.75, LORD)
			canvas.draw_circle(c, r * 0.55, _team_color("enemy" if key == "boss" else key.trim_suffix("_boss")))
		"village":  # a roof over a wall
			var w := r * 0.6
			canvas.draw_rect(Rect2(c + Vector2(-w * 0.8, -r * 0.05), Vector2(w * 1.6, r * 0.6)), VILLAGE_WALL)
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-w, 0), c + Vector2(0, -r * 0.6),
				c + Vector2(w, 0)]), VILLAGE_ROOF)
		"chest":
			var box := Rect2(c - Vector2(r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.9))
			canvas.draw_rect(box, CHEST)
			canvas.draw_rect(box, CHEST_EDGE, false, 1.0)
		"marked":
			canvas.draw_rect(Rect2(rect.position + Vector2.ONE * 2, rect.size - Vector2.ONE * 4), MARKED, false, 2.0)


static func _team_color(key: String) -> Color:
	return (Factions.TEAL if key == "guest" else Factions.COLORS[MARKER_TEAMS[key]]).lightened(0.15)


## The terrain rows drawn: the board's, else the level's.
func _layout() -> Array:
	return board.grid if not board.is_empty() else level.get("layout", [])


## The size of one cell, and where the map's top-left goes.
func _cell_and_origin() -> Array:
	var layout := _layout()
	if layout.is_empty():
		return [0.0, Vector2.ZERO]
	var cols: int = layout[0].length()
	var cell := floorf(minf(size.x / cols, size.y / layout.size()))
	var drawn := Vector2(cols, layout.size()) * cell
	return [cell, ((size - drawn) / 2.0).floor()]


## {cell: marker} for what goes on the map, and which markers appear (_shown).
func _collect() -> Dictionary:
	var marks := {}
	_shown = {}
	if not board.is_empty():
		for c: Vector2i in board.get("marked", []):
			marks[c] = "marked"
		for c: Vector2i in board.get("villages", []):
			marks[c] = "village"
		for c: Vector2i in board.get("chests", []):
			marks[c] = "chest"
		for u: Dictionary in board.units:
			marks[u.cell] = u.key
		for m: String in marks.values():
			_shown[m] = true
		return marks
	for c in Objectives.marked_cells(Objectives.of(level)):
		marks[c] = "marked"
	for o: Dictionary in level.get("objects", []):
		if o.get("type", "") in ["chest", "village"] and o.get("state", "intact") == "intact":
			marks[o.cell] = o.type
	# The Lord starts on its locked cell, else on the first deploy cell.
	var lords := Campaign.army.filter(func(d): return d.is_lord).map(func(d): return d.unit_name)
	var locked: Dictionary = level.get("locked", {})
	var deploy: Array = level.get("deploy", [])
	var lord_first := not lords.is_empty() and not lords.any(func(n): return locked.has(n))
	for i in deploy.size():
		marks[deploy[i]] = "lord" if i == 0 and lord_first else "deploy"
	for unit_name: String in locked:
		if lords.has(unit_name):
			marks[locked[unit_name]] = "lord"
	for key: String in UNIT_KEYS:
		for e: Dictionary in level.get(key, []):
			if e.has("cell"):
				marks[e.cell] = boss_key(UNIT_KEYS[key]) if Unit.roster_boss(e) else UNIT_KEYS[key]
	for m: String in marks.values():
		_shown[m] = true
	return marks


func _draw() -> void:
	var layout := _layout()
	var fit := _cell_and_origin()
	var cell: float = fit[0]
	var origin: Vector2 = fit[1]
	if cell <= 0.0:
		return
	for y in layout.size():
		var row: String = layout[y]
		for x in row.length():
			var terrain: Dictionary = BattleMap.TERRAIN.get(row[x], {})
			var color := Color(terrain.get("color", "4b6a3c")).darkened(TERRAIN_DIM)
			draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)), color)
	var marks := _collect()
	for c: Vector2i in marks:
		draw_marker(self, marks[c], Rect2(origin + Vector2(c) * cell, Vector2(cell, cell)))
	# The unit the board is about: ringed.
	for u: Dictionary in board.get("units", []):
		if u.focus:
			var r := Rect2(origin + Vector2(u.cell) * cell, Vector2(cell, cell)).grow(maxf(2.0, cell * 0.3))
			draw_rect(r, FOCUS, false, maxf(2.0, cell * 0.15))
	draw_rect(Rect2(origin, Vector2(layout[0].length(), layout.size()) * cell), Color(UiTheme.GOLD, 0.5), false, 1.0)
	if board.has("cursor"):
		_draw_cursor(Rect2(origin + Vector2(board.cursor) * cell, Vector2(cell, cell)).grow(maxf(1.0, cell * 0.12)))


## Corner brackets around `rect`, like the map's cursor.
func _draw_cursor(rect: Rect2) -> void:
	var arm := maxf(3.0, rect.size.x * 0.32)
	var width := maxf(2.0, rect.size.x * 0.1)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := rect.position + rect.size * corner
		var dir := Vector2(1 - corner.x * 2, 1 - corner.y * 2)
		draw_polyline(PackedVector2Array([p + Vector2(0, dir.y * arm), p, p + Vector2(dir.x * arm, 0)]), CURSOR, width)
