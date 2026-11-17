class_name Settings
extends RefCounted
## Player options, saved to user://settings.cfg and loaded on first use.
## Read with Settings.value("key"); the Options screen changes them and saves.

## Tests point this elsewhere so they always run with the defaults.
static var path := "user://settings.cfg"

## The Options screen's tabs, in order; each option names its own.
const TABS: Array[String] = ["Game", "Map", "Display", "Sound"]  # i18n
## Every option, in display order within its tab: key, tab, label, and its choices as
## [value, text] (texts translated where shown). The first choice is the default,
## unless "default" gives another's index.
const OPTIONS := [  # i18n
	{"key": "game_speed", "tab": "Game", "label": "Game speed",
		"choices": [[1.0, "Normal"], [1.5, "Fast"], [2.0, "Faster"]]},
	{"key": "fast_forward_speed", "tab": "Game", "label": "Fast-forward (hold X)",
		"choices": [[4.0, "x4"], [3.0, "x3"], [2.0, "x2"]]},
	{"key": "text_speed", "tab": "Game", "label": "Text speed",
		"choices": [[1.0, "Normal"], [2.0, "Fast"], [0.5, "Slow"], [0.0, "Instant"]]},
	{"key": "danger_zone_default", "tab": "Map", "label": "Danger zone at start",
		"choices": [[false, "Off"], [true, "On"]]},
	{"key": "objective_window", "tab": "Map", "label": "Objective window",
		"choices": [[true, "On"], [false, "Off"]]},
	{"key": "autocursor", "tab": "Map", "label": "Autocursor",
		"choices": [[true, "On"], [false, "Off"]]},
	{"key": "auto_end_turn", "tab": "Map", "label": "Auto-end turn",
		"choices": [[true, "On"], [false, "Off"]]},
	{"key": "end_turn_warning", "tab": "Map", "label": "End turn warning",
		"choices": [[true, "On"], [false, "Off"]]},
	# The HP bar under each unit on the map (Unit._draw); casters' MP bars always show.
	{"key": "hp_bars", "tab": "Map", "label": "HP bars",
		"choices": [["hurt", "When hurt"], ["always", "Always"], ["off", "Off"]]},
	{"key": "level_up_wait", "tab": "Game", "label": "Level-up window",
		"choices": [[true, "Wait for Z"], [false, "Auto (2 s)"]]},
	# Weapons breaking, items got or sent to the convoy: a box that holds the game, or
	# the floating popup over the unit (UI.show_notice, BattleActions.announce).
	{"key": "notices", "tab": "Game", "label": "Notices",
		"choices": [["wait", "Wait for Z"], ["auto", "Auto (1.5 s)"], ["off", "Off"]]},
	{"key": "auto_save", "tab": "Game", "label": "Auto save",
		"choices": [[true, "Each turn"], [false, "Off"]]},
	{"key": "rewinds", "tab": "Game", "label": "Turn rewinds",
		"choices": [[3, "3 per map"], [5, "5 per map"], [1, "1 per map"], [-1, "Unlimited"], [0, "Off"]]},
	# The combat forecast's layout (ForecastPanel.layout).
	{"key": "forecast", "tab": "Display", "label": "Forecast",
		"choices": [["plates", "Plates"], ["cards", "Cards"], ["strip", "Strip"]]},
	{"key": "atmosphere", "tab": "Display", "label": "Atmosphere",
		"choices": [[true, "On"], [false, "Off"]]},
	# Smallest to biggest: Q/E step through them in this order (BattleCamera).
	{"key": "zoom", "tab": "Display", "label": "Zoom", "default": 1,
		"choices": [[0.5, "50%"], [1.0, "100%"], [1.5, "150%"], [2.0, "200%"]]},
	{"key": "music_volume", "tab": "Sound", "label": "Music", "default": 4,
		"choices": [[0.0, "Off"], [0.25, "25%"], [0.5, "50%"], [0.75, "75%"], [1.0, "100%"]]},
	{"key": "effects_volume", "tab": "Sound", "label": "Sound effects", "default": 4,
		"choices": [[0.0, "Off"], [0.25, "25%"], [0.5, "50%"], [0.75, "75%"], [1.0, "100%"]]},
]

static var _values := {}
static var _loaded := false


static func value(key: String) -> Variant:
	_ensure_loaded()
	return _values[key]


static func set_value(key: String, v: Variant) -> void:
	_ensure_loaded()
	_values[key] = v


## The option with this key (from OPTIONS).
static func option_for(key: String) -> Dictionary:
	for o in OPTIONS:
		if o.key == key:
			return o
	return {}


## Index of the current value among an option's choices.
static func choice_index(option: Dictionary) -> int:
	var current: Variant = value(option.key)
	for i in option.choices.size():
		if option.choices[i][0] == current:
			return i
	return 0


static func save() -> void:
	_ensure_loaded()
	var cfg := ConfigFile.new()
	for key in _values:
		cfg.set_value("options", key, _values[key])
	cfg.save(path)


## Back to defaults and reread from `path` (used when tests switch the path).
static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_values.clear()
	for option in OPTIONS:
		_values[option.key] = option.choices[option.get("default", 0)][0]
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for option in OPTIONS:
		var saved: Variant = cfg.get_value("options", option.key, _values[option.key])
		# Only accept values the option actually offers.
		if option.choices.any(func(c): return c[0] == saved):
			_values[option.key] = saved
