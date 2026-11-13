class_name DialogueBox
extends Control
## Dialogue (Gilded Night, docs/ui_theme.md): six portrait slots (FE7's, SLOTS) above a
## full-width text box at the bottom of the screen, the speaker's name on a plate over
## the box's top edge above its portrait, and text typed out letter by letter, with a
## gold arrow once the line is done.
## Laid out in 960x640 HD units (UiLayer.FRAME), at the bottom middle of BattleUI's
## UiLayer whatever the screen's size, or at the top (`at_top`: the portraits then hang
## below the box) when the speaker is on the map's last rows. Driven by BattleEvents: say()
## shows a line and returns once the player advances.
## Z (advance): finishes the line, then moves on. Holding X types faster.

signal advanced

## At Normal text speed (Options: Text speed multiplies it; 0 shows lines at once).
const CHARS_PER_SECOND := 45.0
## Multiplier while cancel (X) is held.
const FAST := 4.0
## The "text" sound plays every this many letters while a line types out.
const BLIP_EVERY := 3
const MARGIN := 28.0
const BOX_HEIGHT := 150.0
## Portrait slots: 3x the portraits' 112x98 (Portraits.SIZE). Units without a portrait
## get a placeholder: their team color and token letter.
const PORTRAIT := Vector2(336, 294)
## How far the portraits and the name plate reach down behind / over the box's edge.
const TUCK := 14.0
const NARRATOR := ""
## The portrait slots, left to right (events' @enter and @shift name them).
const SLOTS: Array[String] = ["far_left", "mid_left", "left", "right", "mid_right", "far_right"]
## Each slot's left edge in FRAME units: three a side, overlapping, as in GBA FE. The
## outer ones reach past the frame, into the sides of a 16:9 screen.
const SLOT_X: Array[float] = [-80.0, 32.0, 144.0, 480.0, 592.0, 704.0]
## The slots a speaker gets with no @enter: one a side.
const LEFT := 2
const RIGHT := 3

## Tests set this: lines show in full and continue at once.
static var auto_advance := false
## Portraits: [{"name", "color", "letter", optional "portrait" (a Texture2D)} or {}] for
## each of SLOTS.
var slots: Array = [{}, {}, {}, {}, {}, {}]
## The box at the top of the screen instead of the bottom.
var at_top := false:
	set(value):
		at_top = value
		if _box != null:
			_layout()

var _box: PanelContainer
var _name_plate: PanelContainer
var _name_label: Label
var _text: Label
var _portraits: Array[Panel] = []
var _letters: Array[Label] = []
var _faces: Array[TextureRect] = []
var _arrow: Polygon2D
## The keys: hold X to type faster, S to skip the scene.
var _hint: Label
var _typing := false
var _shown := 0.0
## Letters shown when the "text" sound last played.
var _blipped := 0
var _time := 0.0
var _plate_slot := LEFT


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for slot in SLOTS.size():
		var frame := Panel.new()
		frame.size = PORTRAIT
		add_child(frame)
		var letter := Label.new()
		letter.add_theme_font_override("font", UiTheme.display(700))
		letter.add_theme_font_size_override("font_size", 96)
		letter.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		letter.size = PORTRAIT
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		frame.add_child(letter)
		var face := TextureRect.new()
		face.size = PORTRAIT
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_SCALE
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		frame.add_child(face)
		_portraits.append(frame)
		_letters.append(letter)
		_faces.append(face)
	_box = PanelContainer.new()
	_box.size = Vector2(UiLayer.FRAME.x - 2 * MARGIN, BOX_HEIGHT)
	add_child(_box)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", UiTheme.SIZE_DIALOGUE)
	_text.custom_minimum_size = Vector2(_box.size.x - 88, BOX_HEIGHT - 52)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# Shaped once per line, then revealed letter by letter: no reshaping (and no words
	# jumping to the next line) as it types.
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_child(_text)
	_box.add_child(pad)
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(-8, -5), Vector2(8, -5), Vector2(0, 5)])
	_arrow.color = UiTheme.GOLD_PALE
	_arrow.visible = false
	_box.add_child(_arrow)
	_hint = Label.new()
	_hint.theme_type_variation = &"SubLabel"
	_hint.add_theme_font_size_override("font_size", UiTheme.SIZE_CAPTION)
	_hint.text = tr("Hold X: faster   S: skip scene")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.size = Vector2(400, 24)
	add_child(_hint)
	_name_plate = PanelContainer.new()
	_name_plate.theme_type_variation = &"PlatePanel"
	_name_label = Label.new()
	_name_label.theme_type_variation = &"TitleLabel"
	_name_label.add_theme_font_size_override("font_size", 27)
	_name_plate.add_child(_name_label)
	add_child(_name_plate)
	_layout()


## Places the box at the bottom of the screen (portraits standing on it) or the top
## (portraits hanging below it).
func _layout() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP if at_top else Control.PRESET_CENTER_BOTTOM)
	offset_left = -UiLayer.FRAME.x / 2.0
	offset_right = UiLayer.FRAME.x / 2.0
	offset_top = 0.0 if at_top else -UiLayer.FRAME.y
	offset_bottom = UiLayer.FRAME.y if at_top else 0.0
	var box_top := MARGIN if at_top else UiLayer.FRAME.y - MARGIN - BOX_HEIGHT
	_box.position = Vector2(MARGIN, box_top)
	var portrait_y := box_top + BOX_HEIGHT - TUCK if at_top else box_top - PORTRAIT.y + TUCK
	for slot in SLOTS.size():
		_portraits[slot].position = Vector2(SLOT_X[slot], portrait_y)
	_hint.position = Vector2(UiLayer.FRAME.x - MARGIN - 64 - _hint.size.x, box_top + BOX_HEIGHT - 32)
	_place_plate()


## The name plate over the box's edge, under the speaker's portrait (on the screen).
func _place_plate() -> void:
	_name_plate.reset_size()
	var x := clampf(SLOT_X[_plate_slot] + (PORTRAIT.x - _name_plate.size.x) / 2.0, MARGIN + 12,
		UiLayer.FRAME.x - MARGIN - 12 - _name_plate.size.x)
	var y := _box.position.y + BOX_HEIGHT - TUCK if at_top else _box.position.y - _name_plate.size.y + TUCK
	_name_plate.position = Vector2(x, y)


## Shows `text` said by `speaker` (a slot entry, or {} for narration) in `slot` (an
## index of SLOTS), and returns once the player advances past it.
func say(speaker: Dictionary, slot: int, text: String) -> void:
	if not visible:
		visible = true
		UiTheme.appear(self, false)
	if not speaker.is_empty():
		slots[slot] = speaker
	_refresh_portraits(slot if not speaker.is_empty() else -1)
	_name_plate.visible = not speaker.is_empty()
	if not speaker.is_empty():
		_name_label.text = speaker.name
		_plate_slot = slot
		_place_plate()
	# Narration is set in italics.
	_text.add_theme_font_override("font", UiTheme.body(speaker.is_empty()))
	_text.text = text
	_arrow.visible = false
	if auto_advance:
		_text.visible_characters = -1
		return
	if Settings.value("text_speed") == 0.0:
		# Instant: the whole line at once.
		_finish_line()
		await advanced
		return
	_shown = 0.0
	_blipped = -BLIP_EVERY
	_text.visible_characters = 0
	_typing = true
	await advanced


## Z: finish the line if it's still typing, otherwise move on.
func advance() -> void:
	if not visible:
		return
	if _typing:
		_finish_line()
	else:
		advanced.emit()


## Puts `speaker` (a slot entry) in `slot`, or empties it ({}); shown with the next
## line, or now if the box is up.
func set_slot(slot: int, speaker: Dictionary) -> void:
	slots[slot] = speaker
	if visible:
		_refresh_portraits(-1)


## The slot `speaker_name` is in, or -1.
func slot_of(speaker_name: String) -> int:
	for slot in slots.size():
		if slots[slot].get("name", "") == speaker_name:
			return slot
	return -1


## Ends a scene: hides the box and clears the portraits.
func close() -> void:
	visible = false
	slots = [{}, {}, {}, {}, {}, {}]
	_typing = false
	at_top = false


## How far down from its edge of the screen the box and portraits reach, in viewport
## pixels: the map shows clear past it.
static func covered() -> float:
	return (MARGIN + BOX_HEIGHT + PORTRAIT.y - TUCK) / UiLayer.UNITS


## Hides the box (e.g. while units move) but keeps who's on screen.
func hide_box() -> void:
	visible = false


func _finish_line() -> void:
	_typing = false
	_text.visible_characters = -1
	_arrow.visible = true


func _process(delta: float) -> void:
	if _arrow.visible:
		# The arrow bobs while it waits.
		_time = fmod(_time + delta, 1.0)
		_arrow.position = Vector2(_box.size.x - 34, _box.size.y - 26 + roundf(sin(_time * TAU) * 3))
	if not _typing:
		return
	var speed: float = CHARS_PER_SECOND * Settings.value("text_speed") * (FAST if Input.is_action_pressed("cancel") else 1.0)
	_shown += delta * speed
	_text.visible_characters = int(_shown)
	if _text.visible_characters >= _blipped + BLIP_EVERY:
		_blipped = _text.visible_characters
		Sound.play("text")
	if _text.visible_characters >= _text.get_total_character_count():
		_finish_line()


func _refresh_portraits(speaking: int) -> void:
	for side in slots.size():
		var s: Dictionary = slots[side]
		_portraits[side].visible = not s.is_empty()
		if s.is_empty():
			continue
		# The speaker in front of the portraits it overlaps.
		if side == speaking:
			move_child(_portraits[side], _box.get_index() - 1)
		# A portrait stands free, facing the middle (the art faces left, so the left
		# slots mirror it); without one, a framed placeholder with the token letter.
		var face: Texture2D = s.get("portrait")
		_faces[side].texture = face
		_faces[side].flip_h = side < RIGHT
		_letters[side].visible = face == null
		var style: StyleBox = StyleBoxEmpty.new()
		if face == null:
			var flat := StyleBoxFlat.new()
			flat.bg_color = (s.color as Color).darkened(0.3)
			flat.border_color = UiTheme.GOLD
			flat.set_border_width_all(1)
			flat.shadow_color = Color(0, 0, 0, 0.35)
			flat.shadow_size = 10
			style = flat
		_portraits[side].add_theme_stylebox_override("panel", style)
		_letters[side].text = s.letter
		# The listener is dimmed, as in GBA FE.
		_portraits[side].modulate = Color.WHITE if side == speaking or speaking < 0 else Color(0.55, 0.55, 0.6)
