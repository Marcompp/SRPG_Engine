class_name Campaign
extends RefCounted
## The campaign being played: one of Chapters.CAMPAIGNS (`id`, picked with select), a
## fixed run of chapters (Chapters.ORDER) played by one army that carries levels, EXP
## and items from map to map. Each campaign has its own save (save_path).
##
## What happens to a unit that falls is the campaign's "death" rule (see RULES). With
## permadeath it leaves the army for good, kept in `fallen` (its data plus where and
## when) so later mechanics can interact with death.
## Saved when a campaign starts and after each completed chapter, so a lost chapter
## is retried with the army as it was before it.

## Campaign rules: campaign.cfg keys that switch engine features per campaign, and
## their defaults for a campaign that leaves one out. "death", for a player unit that
## falls in a chapter:
##   permadeath: it leaves the army for good (`fallen`)
##   retreat:    it leaves the map, and is back for the next chapter with what it had
##               gained up to its fall
##   wounded:    as retreat, but it sits out the next chapter (`resting`)
## A fallen Lord loses the chapter whatever the rule.
## Stats and levels (tiers as in Classes.tier):
##   stat_caps:        "uniform" (Thracia: every class caps its stats at uniform_cap; HP
##                     and MP keep the default caps) or "class" (GBA: each class's own
##                     caps, over class_stats.cfg's defaults).
##   uniform_cap:      see stat_caps.
##   luck_cap:         LCK's cap in every class (with "class", a class's own LCK cap
##                     still wins); null: uniform_cap with "uniform", GBA_LUCK_CAP with
##                     "class".
##   mp_cap:           MP's cap in every class, the same way; null: class_stats.cfg's
##                     default with "uniform", GBA_MP_CAP with "class".
##   mount_cap:        mounts' stat cap, unless their species sets one; null:
##                     Mounts.DEFAULT_CAP with "uniform", GBA_MOUNT_CAP with "class"
##                     (a rider's 26 / 2 + 12: mounted units top out around 25).
##   mount_level_cap:  mounts' level cap; null: Mounts.LEVEL_CAP when promotion keeps
##                     the level, twice that otherwise (riders level for longer).
##   level_caps:       {tier: highest level}.
##   promotion_levels: the level a unit needs to promote: "trainee" into tier 1, "skip"
##                     from a trainee class straight into tier 2, "tier1" into tier 2.
##   learn_levels:     {tier: {level: new level}}: classes of that tier teach their
##                     "learn" skills at the new level instead (Classes.learn_table).
##   promotion:        what a class change does to the unit's level (Unit.class_changed;
##                     EXP goes by Unit.internal_level):
##                       keep:       nothing
##                       reset:      a promotion takes it back to Lv 1 (riding doesn't)
##                       awakening:  every class change does, riding included
##                       per_class:  it has a level in each class, and gets back the
##                                   one it left there
##   reclass_level:    the level a unit needs to change class by riding or getting off
##                     (prep's Stable); null: 10 with "awakening", none otherwise.
## Promotion choices (Classes.offered_promotions):
##   promotion_branches:  how many classes a promotion offers: the first this many of
##                        the class's ordered promotes_to (and a trainee's skips_to)
##                        that aren't unavailable.
##   unavailable_classes: classes this campaign leaves out of promotion offers. Only
##                        offers: a level, event or roster can still place a unit in
##                        one, and a unit already in one keeps it.
## Dictionary rules merge over their defaults: a campaign lists only what it changes.
const RULES := {"death": "permadeath", "stat_caps": "uniform", "uniform_cap": 20, "luck_cap": null, "mp_cap": null,
	"mount_cap": null, "mount_level_cap": null,
	"level_caps": {"trainee": Experience.LEVEL_CAP, "tier1": Experience.LEVEL_CAP, "tier2": Experience.LEVEL_CAP,
		"special": Experience.LEVEL_CAP},
	"promotion_levels": {"trainee": 5, "skip": 15, "tier1": 15}, "learn_levels": {},
	"promotion": "keep", "reclass_level": null, "promotion_branches": 2, "unavailable_classes": []}
## The values each rule can take (checked by the data tests), for those with a list.
const RULE_VALUES := {"death": ["permadeath", "retreat", "wounded"], "stat_caps": ["uniform", "class"],
	"promotion": ["keep", "reset", "awakening", "per_class"]}
## LCK's and MP's caps with "class" stat caps, unless the campaign sets luck_cap or
## mp_cap.
const GBA_LUCK_CAP := 30
const GBA_MP_CAP := 60
## Mounts' stat cap with "class" stat caps, unless the campaign sets mount_cap.
const GBA_MOUNT_CAP := 15

## Biography line for each way a unit can fall (Battle.campaign_deaths "how").
const DEATH_TEXTS := {  # i18n
	"Fell": "Fell in {map}, turn {turn}.",
	"Succumbed to poison": "Succumbed to poison in {map}, turn {turn}.",
	"Drowned": "Drowned in {map}, turn {turn}.",
}
## Biography line for a unit that fell and came back, by death rule.
const RETURN_TEXTS := {  # i18n
	"retreat": "Retreated from {map}, turn {turn}.",
	"wounded": "Badly wounded in {map}, turn {turn}.",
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
## Fallen units: {"unit": dict, "chapter": chapter name, "turn": n, "how": as in
## DEATH_TEXTS, "killer": {"name", "class", "team" (Factions.key), "title" (a generic's,
## else "")} or empty, "cell"}.
static var fallen: Array = []
## Units kept out of deployment: {name: {"chapters": how many more it sits out, this
## one included (-1: until an event's @unrest), "wounded": true if it was hurt (the
## "wounded" death rule) rather than sent away by an event's @rest}}.
static var resting: Dictionary = {}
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
## The prep screen's Ranch: its offers (see Ranch) and the chapter they were rolled for.
static var ranch_stock: Array = []
static var ranch_chapter := -1
## The prep screen's Shop: its entries (see Shop), counting down as they sell, and the
## chapter they're for.
static var shop_stock: Array = []
static var shop_chapter := -1
## Campaign flags ({name: value}): events' "campaign.<name>" (see BattleEvents), as of
## the last chapter won.
static var flags: Dictionary = {}
## Chapters whose "intro" scene already played (once per chapter: a retry skips it).
static var intros_seen: Array = []
## The map flags the current chapter's intro set, which its battle starts with.
static var intro_flags: Dictionary = {}
## True while the battle scene plays a chapter's intro, before the prep screen.
static var playing_intro := false


## The army's funds (docs/economy.md); a new campaign starts with its "start_gold",
## or START_GOLD.
static var gold := 0
const START_GOLD := 1000
## The campaign save's format (separate from the suspend save's SaveGame.VERSION).
const SAVE_VERSION := 1


## Makes `campaign_id` the campaign being played (its chapters become Chapters.ORDER).
## Its state is loaded with load_save or reset with start_new.
static func select(campaign_id: String) -> void:
	assert(Chapters.CAMPAIGNS.has(campaign_id), "unknown campaign: " + campaign_id)
	id = campaign_id
	Chapters.ORDER = Chapters.order_of(campaign_id)


## The selected campaign's campaign.cfg keys (name, description...).
static func info() -> Dictionary:
	return Chapters.CAMPAIGNS[id]


## Rules set over the campaign's, by key (tests use it).
static var overrides := {}


## A campaign rule (a key of RULES): the selected campaign's value, or the default.
## A dictionary rule is the default with the campaign's entries over it. `campaign`:
## another campaign's (overrides left out).
static func rule(key: String, campaign := "") -> Variant:
	var value: Variant = Chapters.CAMPAIGNS[campaign].get(key, RULES[key]) if campaign != "" \
		else overrides.get(key, info().get(key, RULES[key]))
	if RULES[key] is Dictionary:
		var merged: Dictionary = RULES[key].duplicate()
		merged.merge(value, true)
		return merged
	return value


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
	resting = {}
	recruited = []
	stable = []
	ranch_stock = []
	ranch_chapter = -1
	shop_stock = []
	shop_chapter = -1
	flags = {}
	intros_seen = []
	intro_flags = {}
	clear_deployment()
	add_recruits()
	save()


## Debug (title screen > Campaign > Chapter Select): a new run that starts at chapter
## `index`, with every recruit and mount up to it as they joined. Nothing the earlier
## chapters would have given (levels, items, gold, flags) carries over. `extra_gold`:
## on top of the campaign's starting funds.
static func start_at(index: int, extra_gold := 0) -> void:
	start_new()
	gold += extra_gold
	for i in range(1, index + 1):
		chapter = i
		add_recruits()
	save()


static func save() -> void:
	var file := FileAccess.open(save_path(), FileAccess.WRITE)
	file.store_var({"version": SAVE_VERSION, "campaign": id, "chapter": chapter, "gold": gold, "army": army, "convoy": convoy,
		"fallen": fallen, "resting": resting, "recruited": recruited, "stable": stable,
		"ranch_stock": ranch_stock, "ranch_chapter": ranch_chapter, "shop_stock": shop_stock, "shop_chapter": shop_chapter,
		"flags": flags, "intros_seen": intros_seen, "intro_flags": intro_flags})


## Loads the saved campaign (the state before the current chapter). False if none.
static func load_save() -> bool:
	var file := FileAccess.open(save_path(), FileAccess.READ)
	if file == null:
		return false
	var data = file.get_var()
	if not data is Dictionary or data.get("version", 0) != SAVE_VERSION:
		return false
	chapter = data.chapter
	gold = data.get("gold", info().get("start_gold", START_GOLD))
	army = data.army
	convoy = data.convoy
	fallen = data.fallen
	var saved_resting = data.get("resting", {})
	resting = {}
	if saved_resting is Array:  # before @rest: the wounded, for one chapter
		for n in saved_resting:
			resting[n] = {"chapters": 1, "wounded": true}
	else:
		resting = saved_resting
	recruited = data.recruited
	stable = data.get("stable", [])
	ranch_stock = data.get("ranch_stock", [])
	ranch_chapter = data.get("ranch_chapter", -1)
	for offer: Dictionary in ranch_stock:
		SaveGame.migrate_mount(offer.mount)
	shop_stock = data.get("shop_stock", [])
	shop_chapter = data.get("shop_chapter", -1)
	for entry: Dictionary in shop_stock:
		entry.item = Items.current_id(entry.item)
	flags = data.get("flags", {})
	intros_seen = data.get("intros_seen", [])
	intro_flags = data.get("intro_flags", {})
	# Older mount records (renamed species, missing colors) are brought up to date, and
	# units without colors roll their own, once, here.
	for m: Dictionary in stable:
		SaveGame.migrate_mount(m)
	for i in convoy.size():
		convoy[i] = Items.migrate(convoy[i])
	for unit: Dictionary in army:
		if not unit.has("colors"):
			unit["colors"] = Races.roll_colors(unit.get("race", "Human"))
		SaveGame.migrate_mount(unit.get("mount", {}))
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


## Why `unit_name` can't ride `mount`, or "" (see Unit.ride_problem); unless
## `forced` (a story mount), also its level, if riding would change its class (see
## reclass_problem).
static func ride_problem(unit_name: String, mount: Dictionary, forced := false) -> String:
	var u := SaveGame.unit_from_dict(army_unit(unit_name))
	var problem := unit_ride_problem(u, mount, forced)
	u.free()
	return problem


## ride_problem for a unit itself (one on the map, at a ranch).
static func unit_ride_problem(u: Unit, mount: Dictionary, forced := false) -> String:
	var problem := _inseparable_problem(u)
	if problem == "":
		problem = u.ride_problem(mount.species)
	if problem == "" and not forced and not u.mount_options(mount.species).has(u.unit_class):
		problem = reclass_problem(u)
	return problem


## Why `unit_name` can't get off its mount, or "": Inseparable, or its level (see
## reclass_problem).
static func dismount_problem(unit_name: String) -> String:
	var u := SaveGame.unit_from_dict(army_unit(unit_name))
	var problem := _inseparable_problem(u)
	if problem == "":
		problem = reclass_problem(u)
	u.free()
	return problem


## Whether `unit_name` is bound to the mount it rides (Inseparable): the stable greys
## that mount out.
static func inseparable(unit_name: String) -> bool:
	var u := SaveGame.unit_from_dict(army_unit(unit_name))
	var bound := _inseparable_problem(u) != ""
	u.free()
	return bound


## Why `u` can't leave its mount for the stable or another one: Inseparable.
static func _inseparable_problem(u: Unit) -> String:
	if u.mount.is_empty() or not Skills.has(u, "Inseparable"):
		return ""
	return TranslationServer.translate("{unit} and {mount} are inseparable.").format({"unit": u.display_name(), "mount": u.mount.name})


## Why `u` can't change class in the stable, or "": below the campaign's
## "reclass_level".
static func reclass_problem(u: Unit) -> String:
	var needed: Variant = rule("reclass_level")
	if needed == null:
		needed = 10 if rule("promotion") == "awakening" else 1
	if u.level >= needed:
		return ""
	return TranslationServer.translate("{unit} needs Lv {lv} to change class.").format({"unit": u.display_name(), "lv": needed})


## The classes `unit_name` could ride `mount` as: more than one when there's a choice
## (prep asks).
static func mount_options(unit_name: String, mount: Dictionary) -> Array:
	var u := SaveGame.unit_from_dict(army_unit(unit_name))
	var options := u.mount_options(mount.species)
	u.free()
	return options


## The foot classes `unit_name` could get off its mount into (as mount_options).
static func dismount_options(unit_name: String) -> Array:
	var d := army_unit(unit_name)
	return Classes.foot_options(d.base_class, d.branches)


## Puts `unit_name` on a stable mount, as `pick` (one of mount_options; default the
## first); a mount it was riding goes back to the stable. Its level follows the
## campaign's "promotion" rule (Unit.class_changed; `forced`: a story mount).
static func assign_mount(unit_name: String, mount: Dictionary, pick := "", forced := false) -> void:
	var i := army.find(army_unit(unit_name))
	var u := SaveGame.unit_from_dict(army[i])
	stable.erase(mount)
	var old_class := u.unit_class
	var before := u.mount_up(mount, pick)
	u.class_changed(old_class, false, forced)
	if not before.is_empty():
		stable.append(before)
	army[i] = SaveGame.unit_to_dict(u)
	u.free()


## Takes `unit_name` off its mount, back into its foot class (`pick` as in
## assign_mount); the mount goes to the stable.
static func unassign_mount(unit_name: String, pick := "") -> void:
	var i := army.find(army_unit(unit_name))
	var u := SaveGame.unit_from_dict(army[i])
	var old_class := u.unit_class
	stable.append(u.dismount(pick))
	u.class_changed(old_class, false)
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


## What the prep screen's Ranch sells now (see _ranch_spec), rolled the first time it's
## asked for in a chapter and then kept.
static func ranch_offers() -> Array:
	if ranch_chapter != chapter:
		ranch_chapter = chapter
		ranch_stock = Ranch.roll(_ranch_spec())
		save()
	return ranch_stock


## What the prep screen's Shop sells now (Shop.stock_for the chapter), as entries that
## count down: a limited one sold out stays so until the next chapter's prep.
static func shop_offers() -> Array:
	if shop_chapter != chapter:
		shop_chapter = chapter
		shop_stock = Shop.entries(Shop.stock_for(chapter_data()))
		save()
	return shop_stock


## Who runs the prep screen's Ranch: its spec's "keeper" (see Shop), or {}.
static func ranch_keeper() -> Dictionary:
	return _ranch_spec().get("keeper", {})


## The "ranch" of the latest chapter so far to set one, else the campaign's, else nothing.
static func _ranch_spec() -> Dictionary:
	for i in range(chapter, -1, -1):
		var data: Dictionary = Levels.get_level(Chapters.ORDER[i])
		if data.has("ranch"):
			return data.ranch
	return info().get("ranch", {})


## Buys one of ranch_offers() into the stable and returns the mount.
static func buy_steed(offer: Dictionary) -> Dictionary:
	gold -= offer.price
	ranch_stock.erase(offer)
	stable.append(offer.mount)
	save()
	return offer.mount


## Adds the current chapter's recruits to the army, and its mounts to the stable
## (once per chapter). A mount with a "rider" in the army is put under it, as its
## "class" when one is given (which becomes the rider's class for that family).
static func add_recruits() -> void:
	var id := chapter_id()
	if recruited.has(id):
		return
	recruited.append(id)
	for data in chapter_data().get("recruits", []):
		var u := Unit.from_roster(data.name, Unit.Team.PLAYER, Vector2i.ZERO, data)
		u.biography.append(Text.entry("Joined the army in {map}.", {"map": chapter_data().name}))
		army.append(SaveGame.unit_to_dict(u))
		u.free()
	for data: Dictionary in chapter_data().get("mounts", []):
		var record := Mounts.generate(data.species, data.get("level", 1), data)
		stable.append(record)
		var rider := army_unit(data.get("rider", ""))
		if rider.is_empty():
			continue
		if data.has("class"):
			rider.get_or_add("mount_classes", {})[Mounts.family(data.species)] = data["class"]
		if data.has("skill") and not rider.get("personal_skills", []).has(data.skill):
			rider.get_or_add("personal_skills", []).append(data.skill)
		if ride_problem(rider.unit_name, record, true) == "":
			assign_mount(rider.unit_name, record, data.get("class", ""), true)


## What the player calls an army unit: its given name if it was a generic (its
## unit_name is then "Kyle#1", see Unit.unit_name), else its name.
static func shown_name(unit_name: String) -> String:
	var given: String = army_unit(unit_name).get("given_name", "")
	return given if given != "" else unit_name


static func army_unit(unit_name: String) -> Dictionary:
	for d in army:
		if d.unit_name == unit_name:
			return d
	return {}


## Moves the units named in `names` to the top of the army, both groups keeping their
## order, and saves. The prep screen does it when Pick Units closes, so the units
## picked come first in its grids and in later chapters' default_deployment.
static func put_first(names: Array) -> void:
	var first := army.filter(func(d): return names.has(d.unit_name))
	var rest := army.filter(func(d): return not names.has(d.unit_name))
	army = first + rest
	save()


## Why an army unit can't deploy this chapter: "lent" (it fights for another side, the
## chapter's "lent"), "wounded" or "resting" (see `resting`); "" if it can.
static func away(unit_name: String) -> String:
	if chapter_data().get("lent", {}).has(unit_name):
		return "lent"
	if resting.has(unit_name):
		return "wounded" if resting[unit_name].wounded else "resting"
	return ""


## Whether the current chapter has an intro that hasn't played yet (the prep screen
## plays it first, see PrepScreen).
static func intro_pending() -> bool:
	return not is_complete() and not intros_seen.has(chapter_id()) and BattleEvents.has_trigger(chapter_id(), "intro")


## After the intro: what it did is kept for good, since it doesn't play again (the
## campaign saves): its map flags (for the chapter's battle), campaign flags, gold, and
## @rest / @unrest, which count this chapter.
static func finish_intro(battle: Battle) -> void:
	intros_seen.append(chapter_id())
	intro_flags = battle.events.flags.duplicate(true)
	flags = battle.events.campaign_flags.duplicate(true)
	gold = battle.gold
	for unit_name: String in battle.events.rest_changes:
		var chapters: int = battle.events.rest_changes[unit_name]
		if chapters == 0:
			resting.erase(unit_name)
		else:
			resting[unit_name] = {"chapters": chapters, "wounded": false}
	save()


## Whether the current chapter has no prep screen (its "prep": false).
static func skips_prep() -> bool:
	return not is_complete() and not chapter_data().get("prep", true)


## For a chapter with no prep screen: the default deployment (the chapter's "locked"
## cells put units where it wants them), and on to the battle.
static func deploy_without_prep() -> void:
	clear_deployment()
	deployed = default_deployment()
	active = true
	Levels.selected = chapter_id()
	Levels.resume = false


## Lord first, then the chapter's locked units, then the rest in army order (but not
## those away), up to the chapter's deployment slots.
static func default_deployment() -> Array:
	var slots: int = chapter_data().deploy.size()
	var locked: Dictionary = chapter_data().get("locked", {})
	var names := []
	for d in army:
		if d.is_lord:
			names.append(d.unit_name)
	# Units the chapter puts on a cell of their own first (with no prep screen, the ones
	# it means to field), then the rest in army order.
	for first in [true, false]:
		for d in army:
			if not d.is_lord and names.size() < slots and away(d.unit_name) == "" \
					and locked.has(d.unit_name) == first and not names.has(d.unit_name):
				names.append(d.unit_name)
	return names


## Called on victory: deployed survivors (and lent ones, whatever side they ended on)
## bring back their levels, EXP and items (healed and reset for the next map); units
## that fell move to `fallen`, or come back (rule "death"; a lent unit that's "spared"
## always does). Who rests counts down a chapter, then the chapter's @rest and @unrest
## apply. Then the campaign moves to the next chapter and saves.
static func finish_chapter(battle: Battle) -> void:
	var name: String = chapter_data().name
	stable.append_array(battle.stable_arrivals)
	var survivors := {}
	for u in battle.all_units():
		# Riderless mounts on the player's side go to the stable, and what they carried
		# to the convoy; the rest are gone.
		if not u.steed_record.is_empty():
			if u.team == Unit.Team.PLAYER:
				stable.append(u.steed_record)
				convoy.append_array(u.items)
			continue
		if u.team == Unit.Team.PLAYER and not u.guest or battle.lent.has(u):
			survivors[u.unit_name] = u
	var was := resting
	resting = {}
	for n: String in was:
		var left: int = was[n].chapters
		if left == -1 or left > 1:
			resting[n] = {"chapters": left if left == -1 else left - 1, "wounded": was[n].wounded}
	for death in battle.campaign_deaths:
		var death_rule: String = "retreat" if death.get("spared", false) else rule("death")
		var d := army_unit(death.name)
		# As it fell; older suspends have no snapshot, so the army's record (as it was
		# before the chapter). Neither for a unit recruited this chapter: it's lost.
		var record: Dictionary = death.get("unit", d)
		if record.is_empty():
			continue
		var at := {"map": name, "turn": death.turn}
		if death_rule == "permadeath":
			record.biography.append(Text.entry(DEATH_TEXTS[death.get("how", "Fell")], at))
			fallen.append({"unit": record, "chapter": name, "turn": death.turn, "how": death.get("how", "Fell"),
				"killer": death.get("killer", {}), "cell": death.get("cell", Vector2i(-1, -1))})
			army.erase(d)
			continue
		var u := SaveGame.unit_from_dict(record)
		_reset_for_next_map(u)
		u.biography.append(Text.entry(RETURN_TEXTS[death_rule], at))
		if d.is_empty():
			army.append(SaveGame.unit_to_dict(u))
		else:
			army[army.find(d)] = SaveGame.unit_to_dict(u)
		u.free()
		if death_rule == "wounded":
			resting[death.name] = {"chapters": 1, "wounded": true}
	for unit_name in survivors:
		var u: Unit = survivors[unit_name]
		_reset_for_next_map(u)
		var i := army.find(army_unit(unit_name))
		if i >= 0:
			army[i] = SaveGame.unit_to_dict(u)
		else:
			# Recruited during the chapter (see BattleEvents.recruit).
			army.append(SaveGame.unit_to_dict(u))
	for unit_name: String in battle.events.rest_changes:
		var chapters: int = battle.events.rest_changes[unit_name]
		if chapters == 0:
			resting.erase(unit_name)
		else:
			resting[unit_name] = {"chapters": chapters, "wounded": false}
	flags = battle.events.campaign_flags.duplicate(true)
	intro_flags = {}
	# The funds as the battle left them, plus the chapter's reward.
	gold = battle.gold + chapter_data().get("reward", 0)
	chapter += 1
	clear_deployment()
	if not is_complete():
		add_recruits()
	save()


static func can_promote(data: Dictionary) -> bool:
	return not promotion_options(data).is_empty()


## Classes an army unit can promote into at its level: its current class's, foot or
## mounted (see Classes.promotion_options).
static func promotion_options(data: Dictionary) -> Array:
	return Classes.promotion_options(data.base_class, data.branches, data.unit_class, data.level)


## Promotes an army unit (prep screen): new class, its level as the "promotion" rule
## says (Unit.class_changed), plus the new class's bonus. A trainee skipping to tier
## 2 also gets the bonus of the tier 1 class it skipped (its new base class's), as if
## it had promoted twice. Returns the gains actually applied (after caps).
static func promote(unit_name: String, new_class: String) -> Dictionary:
	var i := army.find(army_unit(unit_name))
	var u := SaveGame.unit_from_dict(army[i])
	var old_class := u.unit_class
	var skipping: bool = Classes.is_trainee(u.unit_class) and Classes.get_data(new_class).get("promoted", false)
	u.promote(new_class)
	u.class_changed(old_class, true)
	var gains := {}
	var bonus := Classes.promotion_bonus(new_class).duplicate()
	if skipping:
		var skipped := Classes.promotion_bonus(u.base_class)
		for key in skipped:
			bonus[key] = bonus.get(key, 0) + skipped[key]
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
	u.group = ""
	Statuses.clear_for_next_map(u)
	u.revert_form()
	u.clear_temporary_skills()
	u.was_attacked = false
	u.retreating = false
