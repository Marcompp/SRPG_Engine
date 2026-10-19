class_name Campaign
extends RefCounted
## The campaign being played: one of Chapters.CAMPAIGNS (`id`, picked with select), a
## fixed run of chapters (Chapters.ORDER) played by one army that carries levels, EXP
## and items from map to map. Each campaign has its own save (save_path).
##
## Permadeath: a unit that falls leaves the army for good. It's kept in `fallen`
## (its data plus where and when) so later mechanics can interact with death.
## Saved when a campaign starts and after each completed chapter, so a lost chapter
## is retried with the army as it was before it.

## Biography line for each way a unit can fall (Battle.campaign_deaths "how").
const DEATH_TEXTS := {  # i18n
	"Fell": "Fell in {map}, turn {turn}.",
	"Succumbed to poison": "Succumbed to poison in {map}, turn {turn}.",
}

## Each campaign saves to save_prefix + its id + ".save" (tests use their own prefix).
static var save_prefix := "user://campaign_"
## Where campaigns were saved before there were several: that save belongs to
## LEGACY_ID (see migrate_old_save). Tests point it elsewhere.
static var old_path := "user://campaign.save"
const LEGACY_ID := "border_march"
## The selected campaign (a key of Chapters.CAMPAIGNS).
static var id: String = Chapters.CAMPAIGNS.keys()[0]
## True while the battle being played is a campaign chapter.
static var active := false
## Index into Chapters.ORDER of the chapter being prepared or played.
static var chapter := 0
## Unit dictionaries (SaveGame.unit_to_dict), in the order they joined. Unit names
## are unique within a campaign and identify units across chapters.
static var army: Array = []
## Shared item storage: overflow from full inventories, managed in the prep screen.
static var convoy: Array = []
## Fallen units: {"unit": dict, "chapter": chapter name, "turn": n}.
static var fallen: Array = []
## Chapters whose recruits already joined (so a retry doesn't add them twice).
static var recruited: Array = []
## Names of the units chosen in the prep screen for the next battle.
static var deployed: Array = []
## Starting cells the player arranged with Check Map: {unit name: cell}. Units
## without one take the chapter's free deploy cells in order (see Battle.deploy_army).
static var placement: Dictionary = {}
## True while the prep screen's Check Map shows the chapter's map (Battle formation).
static var checking_map := false
## Mounts nobody is riding (see Mounts); ridden ones live on their rider's record.
static var stable: Array = []


## The army's funds (docs/economy.md); a new campaign starts with its "start_gold",
## or START_GOLD.
static var gold := 0
const START_GOLD := 1000


## Makes `campaign_id` the campaign being played (its chapters become Chapters.ORDER).
## Its state is loaded with load_save or reset with start_new.
static func select(campaign_id: String) -> void:
	assert(Chapters.CAMPAIGNS.has(campaign_id), "unknown campaign: " + campaign_id)
	id = campaign_id
	Chapters.ORDER = Chapters.order_of(campaign_id)


## The selected campaign's campaign.cfg keys (name, description...).
static func info() -> Dictionary:
	return Chapters.CAMPAIGNS[id]


static func save_path() -> String:
	return save_prefix + id + ".save"


static func has_save() -> bool:
	return FileAccess.file_exists(save_path())


## A save from before there were several campaigns becomes LEGACY_ID's.
static func migrate_old_save() -> void:
	var legacy := save_prefix + LEGACY_ID + ".save"
	if FileAccess.file_exists(old_path) and not FileAccess.file_exists(legacy):
		DirAccess.rename_absolute(old_path, legacy)


static func start_new() -> void:
	chapter = 0
	gold = info().get("start_gold", START_GOLD)
	army = []
	convoy = []
	fallen = []
	recruited = []
	stable = []
	clear_deployment()
	add_recruits()
	save()


static func save() -> void:
	var file := FileAccess.open(save_path(), FileAccess.WRITE)
	file.store_var({"version": SaveGame.VERSION, "campaign": id, "chapter": chapter, "gold": gold, "army": army, "convoy": convoy,
		"fallen": fallen, "recruited": recruited, "stable": stable})


## Loads the saved campaign (the state before the current chapter). False if none.
static func load_save() -> bool:
	var file := FileAccess.open(save_path(), FileAccess.READ)
	if file == null:
		return false
	var data = file.get_var()
	if not data is Dictionary or data.get("version", 0) != SaveGame.VERSION:
		return false
	chapter = data.chapter
	gold = data.get("gold", info().get("start_gold", START_GOLD))
	army = data.army
	convoy = data.convoy
	fallen = data.fallen
	recruited = data.recruited
	stable = data.get("stable", [])
	# Saves from before colors: each unit and mount rolls its own, once, here.
	for m: Dictionary in stable:
		SaveGame.migrate_mount_colors(m)
	for unit: Dictionary in army:
		if not unit.has("colors"):
			unit["colors"] = Races.roll_colors(unit.get("race", "Human"))
		SaveGame.migrate_mount_colors(unit.get("mount", {}))
	# Older saves (renamed classes, from before mounts or mounted promotion trees): each
	# unit goes through SaveGame's migrations. A mount its rider can't take now is stabled.
	for i in army.size():
		var u := SaveGame.unit_from_dict(army[i])
		if u.has_meta("lost_mount"):
			stable.append(u.get_meta("lost_mount"))
		army[i] = SaveGame.unit_to_dict(u)
		u.free()
	for f: Dictionary in fallen:
		f.unit.unit_class = Classes.current_id(f.unit.unit_class)
	return true


# --- Stable (see Mounts) ----------------------------------------------------------------

## Every mount in the campaign: [{"mount": record, "rider": unit name or ""}],
## ridden ones first (army order), then the stable.
static func all_mounts() -> Array:
	var result := []
	for d in army:
		if not d.get("mount", {}).is_empty():
			result.append({"mount": d.mount, "rider": d.unit_name})
	for m in stable:
		result.append({"mount": m, "rider": ""})
	return result


## An army unit record's classes in `config` (see Classes.class_options).
static func class_options(d: Dictionary, config: String) -> Array:
	return Classes.class_options(d.base_class, d.branches, d.get("mount_classes", {}), config)


## Why `unit_name` can't ride `mount`, or "".
static func ride_problem(unit_name: String, mount: Dictionary) -> String:
	var d := army_unit(unit_name)
	var label: String = d.unit_class if d.mount.is_empty() else " / ".join(class_options(d, "foot"))
	return Mounts.ride_problem(label, d.race, d.gender, mount.species, class_options(d, Mounts.family(mount.species)))


## The classes `unit_name` could ride `mount` as: more than one when a promoted unit
## picks its class for that mount family now (prep asks).
static func mount_options(unit_name: String, mount: Dictionary) -> Array:
	return class_options(army_unit(unit_name), Mounts.family(mount.species))


## The foot classes `unit_name` could get off its mount into (as mount_options).
static func dismount_options(unit_name: String) -> Array:
	return class_options(army_unit(unit_name), "foot")


## Puts `unit_name` on a stable mount, as `pick` (one of mount_options; default the
## first); a mount it was riding goes back to the stable.
static func assign_mount(unit_name: String, mount: Dictionary, pick := "") -> void:
	var i := army.find(army_unit(unit_name))
	var u := SaveGame.unit_from_dict(army[i])
	stable.erase(mount)
	var before := u.mount_up(mount, pick)
	if not before.is_empty():
		stable.append(before)
	army[i] = SaveGame.unit_to_dict(u)
	u.free()


## Takes `unit_name` off its mount, back into its foot class (`pick` as in
## assign_mount); the mount goes to the stable.
static func unassign_mount(unit_name: String, pick := "") -> void:
	var i := army.find(army_unit(unit_name))
	var u := SaveGame.unit_from_dict(army[i])
	stable.append(u.dismount(pick))
	army[i] = SaveGame.unit_to_dict(u)
	u.free()


## Forgets the picks and placement of the chapter being prepared. Not done by
## load_save, so they survive the trip to Check Map and a retried chapter.
static func clear_deployment() -> void:
	deployed = []
	placement = {}
	checking_map = false


static func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(save_path())


static func is_complete() -> bool:
	return chapter >= Chapters.ORDER.size()


static func chapter_id() -> String:
	return Chapters.ORDER[chapter]


static func chapter_data() -> Dictionary:
	return Levels.get_level(chapter_id())


## Adds the current chapter's recruits to the army (once per chapter).
static func add_recruits() -> void:
	var id := chapter_id()
	if recruited.has(id):
		return
	recruited.append(id)
	for data in chapter_data().get("recruits", []):
		var u := Unit.create(data.name, Unit.Team.PLAYER, Vector2i.ZERO, data)
		u.biography.append(Text.entry("Joined the army in {map}.", {"map": chapter_data().name}))
		army.append(SaveGame.unit_to_dict(u))
		u.free()


static func army_unit(unit_name: String) -> Dictionary:
	for d in army:
		if d.unit_name == unit_name:
			return d
	return {}


## Lord first, then the rest in army order, up to the chapter's deployment slots.
static func default_deployment() -> Array:
	var slots: int = chapter_data().deploy.size()
	var names := []
	for d in army:
		if d.is_lord:
			names.append(d.unit_name)
	for d in army:
		if not d.is_lord and names.size() < slots:
			names.append(d.unit_name)
	return names


## Called on victory: deployed survivors bring back their levels, EXP and items
## (healed and reset for the next map); units that fell move to `fallen`. Then the
## campaign moves to the next chapter and saves.
static func finish_chapter(battle: Battle) -> void:
	var name: String = chapter_data().name
	var survivors := {}
	for u in battle.all_units():
		if u.team == Unit.Team.PLAYER:
			survivors[u.unit_name] = u
	for death in battle.campaign_deaths:
		var d := army_unit(death.name)
		if d.is_empty():
			continue
		d.biography.append(Text.entry(DEATH_TEXTS[death.get("how", "Fell")], {"map": name, "turn": death.turn}))
		fallen.append({"unit": d, "chapter": name, "turn": death.turn})
		army.erase(d)
	for unit_name in survivors:
		var u: Unit = survivors[unit_name]
		_reset_for_next_map(u)
		var i := army.find(army_unit(unit_name))
		if i >= 0:
			army[i] = SaveGame.unit_to_dict(u)
		else:
			# Recruited during the chapter (see BattleEvents.recruit).
			army.append(SaveGame.unit_to_dict(u))
	# The funds as the battle left them, plus the chapter's reward.
	gold = battle.gold + chapter_data().get("reward", 0)
	chapter += 1
	clear_deployment()
	if not is_complete():
		add_recruits()
	save()


static func can_promote(data: Dictionary) -> bool:
	return data.level >= Classes.PROMOTION_LEVEL and not promotion_options(data).is_empty()


## Classes an army unit can promote into: its current class's, foot or mounted (see
## Classes.promotion_options).
static func promotion_options(data: Dictionary) -> Array:
	return Classes.promotion_options(data.base_class, data.branches, data.unit_class)


## Promotes an army unit (prep screen): new class, same level, plus the new class's
## bonus. Returns the gains actually applied (after caps).
static func promote(unit_name: String, new_class: String) -> Dictionary:
	var i := army.find(army_unit(unit_name))
	var u := SaveGame.unit_from_dict(army[i])
	u.promote(new_class)
	var gains := {}
	var bonus := Classes.promotion_bonus(new_class)
	for key in bonus:
		var prop: String = Experience.STATS[key]
		var before: int = u.get(prop)
		u.set(prop, mini(before + bonus[key], u.stat_cap(key)))
		gains[key] = u.get(prop) - before
	u.hp = u.max_hp
	u.mp = u.max_mp
	u.biography.append(Text.entry("Promoted to {class} before {map}.", {"class": new_class, "map": chapter_data().name}))
	army[i] = SaveGame.unit_to_dict(u)
	u.free()
	return gains


## Moves an item between a unit's inventory and the convoy (prep screen).
static func store_item(unit_name: String, item_index: int) -> void:
	var d := army_unit(unit_name)
	convoy.append(d.items[item_index])
	d.items.remove_at(item_index)


static func take_item(unit_name: String, convoy_index: int) -> bool:
	var d := army_unit(unit_name)
	if d.items.size() >= Unit.MAX_ITEMS:
		return false
	d.items.append(convoy[convoy_index])
	convoy.remove_at(convoy_index)
	return true


static func _reset_for_next_map(u: Unit) -> void:
	u.hp = u.max_hp
	u.mp = u.max_mp
	u.has_acted = false
	u.carrying = null
	u.carried_by = null
	u.passengers.clear()
	u.inspire_bonus = 0
	u.escaped = false
	Statuses.clear_for_next_map(u)
	u.was_attacked = false
	u.retreating = false
