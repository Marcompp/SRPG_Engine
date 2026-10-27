class_name Minimap
extends Control
## A level drawn small (the prep screen's preview; reusable wherever a map needs a
## glance): each cell its terrain's color (BattleMap.TERRAIN), with markers for the
## deploy cells, the Lord's start, units (enemies, allies and guests, neutrals, others;
## bosses ringed),
## chests and the objective's cells. Cells are square, as large as fit, centered.
## legend() lists the markers it drew, for a key beside it.

const DEPLOY_FILL := Color(0.5, 0.7, 1.0, 0.3)
const DEPLOY_EDGE := Color8(127, 178, 255)
const LORD := UiTheme.GOLD_PALE
const CHEST := Color8(201, 162, 74)
const CHEST_EDGE := Color8(107, 78, 30)
const MARKED := Color8(255, 120, 100)
## Terrain is dimmed a little so the markers stand out.
const TERRAIN_DIM := 0.25
## Marker names, translated where shown.
const LEGEND := {  # i18n
	"lord": "Your Leader", "deploy": "Deploy cells", "enemy": "Enemies", "boss": "Boss",
	"ally": "Allies", "neutral": "Neutral", "other": "Others", "chest": "Chests", "marked": "Objective",
}

var level: Dictionary:
	set(value):
		level = value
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


## Unit lists of a level, and the marker for each.
const UNIT_KEYS := {"allies": "ally", "guests": "ally", "neutrals": "neutral", "others": "other", "enemies": "enemy"}
const MARKER_TEAMS := {"enemy": Unit.Team.ENEMY, "ally": Unit.Team.ALLY, "neutral": Unit.Team.NEUTRAL,
	"other": Unit.Team.OTHER}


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
		"enemy", "ally", "neutral", "other":
			canvas.draw_circle(c, r * 0.55, _team_color(key))
		"boss":
			canvas.draw_circle(c, r * 0.75, LORD)
			canvas.draw_circle(c, r * 0.55, _team_color("enemy"))
		"chest":
			var box := Rect2(c - Vector2(r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.9))
			canvas.draw_rect(box, CHEST)
			canvas.draw_rect(box, CHEST_EDGE, false, 1.0)
		"marked":
			canvas.draw_rect(Rect2(rect.position + Vector2.ONE * 2, rect.size - Vector2.ONE * 4), MARKED, false, 2.0)


static func _team_color(key: String) -> Color:
	return Factions.COLORS[MARKER_TEAMS[key]].lightened(0.15)


## The size of one cell, and where the map's top-left goes.
func _cell_and_origin() -> Array:
	var layout: Array = level.get("layout", [])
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
	for c in Objectives.marked_cells(Objectives.of(level)):
		marks[c] = "marked"
	for o: Dictionary in level.get("objects", []):
		if o.get("type", "") == "chest":
			marks[o.cell] = "chest"
	var deploy: Array = level.get("deploy", [])
	for i in deploy.size():
		marks[deploy[i]] = "lord" if i == 0 else "deploy"
	for c: Vector2i in level.get("locked", {}).values():
		marks[c] = "lord"
	for key: String in UNIT_KEYS:
		for e: Dictionary in level.get(key, []):
			if e.has("cell"):
				marks[e.cell] = "boss" if e.get("boss", false) else UNIT_KEYS[key]
	for m: String in marks.values():
		_shown[m] = true
	return marks


func _draw() -> void:
	var layout: Array = level.get("layout", [])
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
	draw_rect(Rect2(origin, Vector2(layout[0].length(), layout.size()) * cell), Color(UiTheme.GOLD, 0.5), false, 1.0)
