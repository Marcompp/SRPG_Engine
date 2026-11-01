class_name LevelSelect
extends MenuScreen
## Title screen > Level Select (for testing): every test map (Levels.ORDER), Z plays
## one on its own, X goes back to the title.


func _init() -> void:
	heading_text = tr("Level Select")


## Starts on the last test map played.
func _build_choices() -> void:
	choices.clear()
	for id in Levels.ORDER:
		var level := Levels.get_level(id)
		choices.append({"label": tr(level.name), "description": tr(level.description), "level": id})
	index = maxi(0, Levels.ORDER.find(Levels.selected))


func _hint_text() -> String:
	return tr("Up/Down: choose   Z: play   X: back   (%d/%d)") % [index + 1, choices.size()]


func _choose(choice: Dictionary) -> void:
	Campaign.active = false
	Levels.selected = choice.level
	Levels.resume = false
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _back() -> void:
	Sound.play("cancel")
	get_tree().change_scene_to_file(TITLE_SCENE)
