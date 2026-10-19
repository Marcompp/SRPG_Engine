class_name MapSpriteLegend
extends RefCounted
## The palette legend on a map sprite sheet: a hidden "_Palette" layer where each role
## of data/map_sprites.cfg [roles] has a row with its name, in a 3x5 pixel font, and its
## key colors in shade order right after it, drawn in the sheet's own palette over a
## dark panel, in as many columns as the panel's height needs. Its
## cel sits on the first frame, linked on the others, so it shows on any frame. The
## exporter skips it, like any layer starting with "_". The ramp tool redraws it.

const LAYER_NAME := "_Palette"
const PANEL := "101010"
const TEXT := "efffef"
const ROW := 6
const SWATCH := 4
## Space after a role's name, before its swatches.
const NAME_GAP := 2

## 3x5 glyphs, rows top to bottom.
const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "0": "111101101101111", "1": "010110010010111",
	"2": "110001010100111", "3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100110101010", "7": "111001010010010", "8": "010101010101010", "9": "010101011001110",
	"_": "000000000000111",
}


## Redraws the legend for `roles` ({role: {"keys"}}) where it already is on `sheet`
## (the panel's rectangle on the "_Palette" layer). Returns an error, or "".
static func redraw(sheet: AseSheet, roles: Dictionary) -> String:
	var layer := sheet.layer_index(LAYER_NAME)
	if layer < 0 or not sheet.cels.get(layer, {}).has(0):
		return "no %s layer to redraw" % LAYER_NAME
	var old: PackedByteArray = sheet.cels[layer][0].pixels
	var low := sheet.size
	var high := Vector2i(-1, -1)
	for y in sheet.size.y:
		for x in sheet.size.x:
			if old[y * sheet.size.x + x] != sheet.transparent:
				low = low.min(Vector2i(x, y))
				high = high.max(Vector2i(x, y))
	if high.x < 0:
		return "the %s layer is empty" % LAYER_NAME
	return draw(sheet, Rect2i(low, high - low + Vector2i.ONE), roles)


## Draws the legend in `area` (making the layer if the sheet has none). Returns an
## error, or "".
static func draw(sheet: AseSheet, area: Rect2i, roles: Dictionary) -> String:
	var index_of := {}
	for i in sheet.colors.size():
		index_of[sheet.colors[i].to_html(false)] = i
	if not index_of.has(PANEL) or not index_of.has(TEXT):
		return "the palette has no %s (panel) or %s (text)" % [PANEL, TEXT]
	var per_column := (area.size.y - 2) / ROW
	var columns := ceili(roles.size() / float(per_column))
	var column_width := area.size.x / maxi(columns, 1)
	var pixels := sheet.blank()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			pixels[y * sheet.size.x + x] = index_of[PANEL]
	var n := 0
	for role: String in roles:
		var keys: Array = roles[role]["keys"]
		var at := area.position + Vector2i(2 + (n / per_column) * column_width, 2 + (n % per_column) * ROW)
		var name_width := role.length() * 4 + NAME_GAP
		if at.x + name_width + keys.size() * (SWATCH + 1) > mini(area.end.x, at.x - 2 + column_width):
			return "the legend doesn't fit (%s)" % role
		for c in role.length():
			var glyph: String = FONT.get(role[c].to_upper(), "")
			for gy in 5:
				for gx in 3:
					if glyph != "" and glyph[gy * 3 + gx] == "1":
						pixels[(at.y + gy) * sheet.size.x + at.x + c * 4 + gx] = index_of[TEXT]
		for shade in keys.size():
			var swatch: int = index_of.get(String(keys[shade]).to_lower(), -1)
			if swatch < 0:
				continue
			for sy in SWATCH:
				for sx in SWATCH:
					pixels[(at.y + 1 + sy) * sheet.size.x + at.x + name_width + shade * (SWATCH + 1) + sx] = swatch
		n += 1
	var layer := sheet.layer_index(LAYER_NAME)
	if layer < 0:
		layer = sheet.add_layer(LAYER_NAME, true)
	var frames := {0: {"pixels": pixels, "opacity": 255, "z": 0, "link": -1}}
	for frame in range(1, sheet.frame_count):
		frames[frame] = {"pixels": pixels, "opacity": 255, "z": 0, "link": 0}
	sheet.cels[layer] = frames
	return ""


## Names each key color in the palette after its role and shade ("skin 0"); other
## colors keep their names.
static func name_colors(sheet: AseSheet, roles: Dictionary) -> void:
	var name_of := {}
	for role: String in roles:
		var keys: Array = roles[role]["keys"]
		for shade in keys.size():
			name_of[String(keys[shade]).to_lower()] = "%s %d" % [role, shade]
	for i in sheet.colors.size():
		var hex := sheet.colors[i].to_html(false)
		if name_of.has(hex):
			sheet.names[i] = name_of[hex]
