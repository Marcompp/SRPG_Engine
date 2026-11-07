class_name CampaignSelect
extends MenuScreen
## Title screen > Campaign: every campaign (Chapters.CAMPAIGNS) with how far its save
## has got. Z on one lists what can be done with it: Resume its suspended chapter,
## Continue from the preparations of its next chapter, and New Game (Restart when it
## has a save, which asks first). Debug builds add Chapter Select, which lists its
## chapters and starts a new run at any of them (Campaign.start_at). X goes back a step.

## Chapter Select's runs start with this much more gold, to try the shops with.
const CHAPTER_SELECT_GOLD := 3000

## The campaign whose actions are listed ("" while listing campaigns).
var campaign_id := ""
## True while listing campaign_id's chapters (Chapter Select).
var picking_chapter := false


func _init() -> void:
	list_rows = 6
	list_top = 140.0
	heading_text = tr("Campaign")


func _build_choices() -> void:
	choices.clear()
	if campaign_id == "":
		_list_campaigns()
	elif picking_chapter:
		_list_chapters()
	else:
		_list_actions()


## One entry per campaign, starting on the one played last.
func _list_campaigns() -> void:
	heading.text = tr("Campaign")
	Campaign.migrate_old_save()
	# Listing reads every campaign's save; the selected campaign is put back after.
	var was_selected := Campaign.id
	for id: String in Chapters.CAMPAIGNS:
		Campaign.select(id)
		var about := tr(Campaign.info().get("description", ""))
		var detail := tr("New")
		if Campaign.load_save():
			detail = tr("Complete") if Campaign.is_complete() \
				else tr("Chapter %d/%d") % [Campaign.chapter + 1, Chapters.ORDER.size()]
		choices.append({"campaign_id": id, "label": tr(Campaign.info().name), "detail": detail, "description": about})
	Campaign.select(was_selected)
	index = maxi(0, choices.find_custom(func(c: Dictionary) -> bool: return c.campaign_id == was_selected))


## What can be done with `campaign_id`.
func _list_actions() -> void:
	Campaign.select(campaign_id)
	heading.text = tr(Campaign.info().name)
	var suspended := SaveGame.read_suspend()
	if suspended.get("campaign", false) and suspended.get("campaign_id", "") == campaign_id \
			and Chapters.DATA.has(suspended.level):
		choices.append({"id": "resume", "label": tr("Resume: %s, Turn %d") % [tr(Levels.get_level(suspended.level).name),
			suspended.turn], "description": tr("Continue the suspended battle.")})
	var saved := Campaign.load_save()
	if saved and not Campaign.is_complete():
		var chapter_name := tr(Campaign.chapter_data().name)
		choices.append({"id": "continue", "label": tr("Continue: %s") % chapter_name,
			"description": tr("Back to the preparations for %s.") % chapter_name})
	if not saved:
		choices.append({"id": "new", "label": tr("New Game"), "description": tr(Campaign.info().get("description", ""))})
	else:
		choices.append({"id": "restart", "label": tr("Restart"), "description": tr("Every chapter cleared. Start it again from chapter 1.")
			if Campaign.is_complete() else tr("Start again from chapter 1. Your progress in it is lost.")})
	if OS.is_debug_build():
		choices.append({"id": "chapters", "label": tr("Chapter Select"), "detail": tr("Debug"),
			"description": tr("Start a new run at any chapter, with everyone who has joined by then at their starting levels.")})
	index = 0


## Chapter Select: each of campaign_id's chapters.
func _list_chapters() -> void:
	heading.text = tr("Chapter Select")
	var about := tr("Start a new run here, with everyone who has joined by then at their starting levels.")
	about += " " + tr("Comes with %dG extra.") % CHAPTER_SELECT_GOLD
	if Campaign.has_save():
		about += " " + tr("Overwrites your progress in it.")
	for i in Chapters.ORDER.size():
		var chapter: Dictionary = Levels.get_level(Chapters.ORDER[i])
		choices.append({"chapter": i, "label": tr(chapter.name), "detail": "%d/%d" % [i + 1, Chapters.ORDER.size()],
			"description": about})
	index = 0


func _choose(choice: Dictionary) -> void:
	if campaign_id == "":
		campaign_id = choice.campaign_id
		_build_choices()
		refresh()
		return
	if picking_chapter:
		if not Campaign.has_save():
			_start_new(choice.chapter)
			return
		ask(tr("Start %s at %s? Your progress in it is lost.") % [tr(Campaign.info().name), choice.label],
			["Cancel", "Start"], func(option: String) -> void:  # i18n
				if option == "Start":
					_start_new(choice.chapter))
		return
	match choice.id:
		"resume":
			Levels.selected = SaveGame.read_suspend().level
			Levels.resume = true
			Campaign.active = true  # resume_suspended() reloads the campaign too
			get_tree().change_scene_to_file(BATTLE_SCENE)
		"continue":
			Campaign.load_save()
			get_tree().change_scene_to_file(PREP_SCENE)
		"new":
			_start_new()
		"chapters":
			picking_chapter = true
			_build_choices()
			refresh()
		"restart":
			ask(tr("Restart %s? Your progress in it is lost.") % tr(Campaign.info().name), ["Cancel", "Restart"],  # i18n
				func(option: String) -> void:
					if option == "Restart":
						_start_new())


## A new run of campaign_id: from chapter `at` (Chapter Select), else a plain New Game.
func _start_new(at := -1) -> void:
	# A suspended chapter of the old run can't be resumed into the new one.
	var suspended := SaveGame.read_suspend()
	if suspended.get("campaign", false) and suspended.get("campaign_id", "") == campaign_id:
		SaveGame.delete_suspend()
	if at < 0:
		Campaign.start_new()
	else:
		Campaign.start_at(at, CHAPTER_SELECT_GOLD)
	get_tree().change_scene_to_file(PREP_SCENE)


func _back() -> void:
	Sound.play("cancel")
	if campaign_id == "":
		get_tree().change_scene_to_file(TITLE_SCENE)
		return
	if picking_chapter:
		picking_chapter = false
		_build_choices()
		index = choices.find_custom(func(c: Dictionary) -> bool: return c.id == "chapters")
		refresh()
		return
	var was := campaign_id
	campaign_id = ""
	_build_choices()
	index = choices.find_custom(func(c: Dictionary) -> bool: return c.campaign_id == was)
	refresh()
