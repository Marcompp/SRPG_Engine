class_name TitleScreen
extends MenuScreen
## The title screen, where the game starts: Campaign (CampaignSelect), Level Select
## (the test maps), Options, Credits and Quit (asks first). When a battle was
## suspended, a "Resume" entry at the top picks it back up.

var _options: OptionsScreen
var _credits: CreditsScreen


func _init() -> void:
	list_width = 420.0
	list_top = 220.0
	heading_text = ProjectSettings.get_setting("application/config/name")


func _build() -> void:
	heading.position.y = 110
	heading.add_theme_font_size_override("font_size", 56)
	# Under the narrow list, centered on the screen.
	description.position.x = 120
	description.size.x = UiLayer.FRAME.x - 240
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_options = OptionsScreen.new()
	_options.veil_alpha = 1.0
	screen.add_child(_options)
	_credits = CreditsScreen.new()
	screen.add_child(_credits)


func _build_choices() -> void:
	choices.clear()
	Campaign.migrate_old_save()
	var suspended := SaveGame.read_suspend()
	if not suspended.is_empty() and (Levels.DATA.has(suspended.level) or Chapters.DATA.has(suspended.level)):
		var level := Levels.get_level(suspended.level)
		choices.append({"id": "resume", "label": tr("Resume: %s, Turn %d") % [tr(level.name), suspended.turn],
			"description": tr("Continue the suspended battle.")})
	choices.append({"id": "campaign", "label": tr("Campaign"), "description": tr("Play a campaign from the start, or carry on with one.")})
	choices.append({"id": "level_select", "label": tr("Level Select"), "description": tr("Play any test map on its own.")})
	choices.append({"id": "options", "label": tr("Options"),
		"description": tr("Game speed, fast-forward, danger zone, turn and level-up settings.")})
	choices.append({"id": "credits", "label": tr("Credits"), "description": tr("Who made the game and what it's made with.")})
	choices.append({"id": "quit", "label": tr("Quit"), "description": tr("Close the game.")})
	index = 0


func _hint_text() -> String:
	return tr("Up/Down: choose   Z: confirm")


func _choose(choice: Dictionary) -> void:
	match choice.id:
		"resume":
			var level: String = SaveGame.read_suspend().level
			Levels.selected = level
			Levels.resume = true
			Campaign.active = Chapters.DATA.has(level)  # resume_suspended() reloads the campaign too
			get_tree().change_scene_to_file(BATTLE_SCENE)
		"campaign":
			get_tree().change_scene_to_file(CAMPAIGN_SCENE)
		"level_select":
			get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)
		"options":
			_options.open()
		"credits":
			_credits.open()
		"quit":
			ask(tr("Quit the game?"), ["Cancel", "Quit"], func(option: String) -> void:  # i18n
				if option == "Quit":
					get_tree().quit())


func _overlay_input(event: InputEvent) -> bool:
	if _options.visible:
		if event.is_action_pressed("ui_up", true):
			_options.move(-1)
		elif event.is_action_pressed("ui_down", true):
			_options.move(1)
		elif event.is_action_pressed("ui_left", true):
			_options.change(-1)
		elif event.is_action_pressed("ui_right", true):
			_options.change(1)
		elif event.is_action_pressed("confirm") or event.is_action_pressed("cancel"):
			_options.close()
		return true
	if _credits.visible:
		if event.is_action_pressed("ui_up", true):
			_credits.scroll(-1)
		elif event.is_action_pressed("ui_down", true):
			_credits.scroll(1)
		elif event.is_action_pressed("confirm") or event.is_action_pressed("cancel"):
			_credits.close()
		return true
	return false
