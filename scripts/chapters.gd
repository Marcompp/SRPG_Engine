class_name Chapters
extends RefCounted
## Campaigns and their chapters (see Campaign). Each campaign is a folder in
## data/campaigns/ (listed by its index.cfg): campaign.cfg, with
##   name, description: shown on the Campaign menu.
##   chapters:        chapter ids, in play order (files in its chapters/ folder).
##   start_gold:      the army's funds when it starts (default Campaign.START_GOLD).
##   ranch:           what the prep screen's Ranch sells (a spec, see Ranch) until a
##                    chapter sets its own "ranch"; neither: nothing.
## A chapter is played by the campaign's one persistent army. Same format as Levels,
## plus:
##   deploy:          player starting cells, in order (the Lord, if any, takes the first);
##                    its size is the number of units the chapter allows.
##   locked:          {unit name: deploy cell}: if deployed, the unit always starts
##                    there, and Check Map can't move it or swap anyone into its cell.
##   tile_hp:         {terrain key: HP}: breakable terrain's HP on this map, over its
##                    own (Ragefest's castle doors: 999).
##   prep:            false: no prep screen; the chapter starts with the default
##                    deployment (Campaign.deploy_without_prep), after its intro.
##   recruits:        units (roster format) that join the army at this chapter.
##   mounts:          mounts (a roster "mount" entry plus "species" and "level") that
##                    join the stable at this chapter; with "rider", an army unit that
##                    gets on it, "skill", a personal skill the rider learns first
##                    (Pegasus Lover), and "class", the mounted class it rides it as.
##   guests:          units (roster format, with "cell") on the player's side for this
##                    chapter only (Unit.guest): ferrymen, escorts.
##   objective:       see Objectives.
##   objects:         villages, chests and shops (see BattleMap.objects).
##   reward:          gold for winning the chapter (docs/economy.md).
##   ranch:           what the prep screen's Ranch sells from this chapter on, until
##                    another chapter sets its own ({}: nothing).
##   shop:            what the prep screen's Shop sells before it (default:
##                    Shop.DEFAULT_STOCK): item names, or {"item", "count"} for a
##                    limited one (see Shop).
##   shop_keeper:     who runs it ({"name", "buy", "sell", "repair"}, see Shop).
##   reinforcements:  [{"turn": N, "units": [enemy roster entries]}]; they appear at
##                    the start of enemy phase N and act from the next one (a group
##                    spawned by a turn event, see BattleEvents and below).
##   lent:            {army unit name: {"team", "cell", "ai", "spared"}}: an army unit
##                    that fights for another side this chapter, as it is (it can't be
##                    deployed). If the chapter is won it comes back with whatever it
##                    gained; if it fell, as the campaign's death rule says, or (with
##                    "spared": true) it comes back anyway.
## Maps (test maps too) can also have, for events (docs/events.md, EventScript):
##   event_units:     {name: roster entry}: what "@spawn Name" adds; "cell" optional.
##   groups:          {group: [roster entries with "cell"]}: what "@spawn group X" adds.
##   Spawned entries take "team" (default enemy; "player": joins the army if the
##   chapter is won), "guest": true (the player's for this map only), and "from": a
##   cell it appears on and walks from (stairs, a map edge).
## Chapters have no "players": the army is deployed from the prep screen. Chapter ids
## are unique across every campaign and test map (saves and Levels.get_level use them).

const DIR := "campaigns"

## {campaign id: campaign.cfg's keys}, in index order.
static var CAMPAIGNS := _load_campaigns()

## Every chapter of every campaign, by id.
static var DATA := _load_chapters()

## The selected campaign's chapters (see Campaign.select), in play order.
static var ORDER: Array[String] = order_of(CAMPAIGNS.keys()[0])


## The chapter ids of `campaign`, in play order.
static func order_of(campaign: String) -> Array[String]:
	var result: Array[String] = []
	result.assign(CAMPAIGNS[campaign].chapters)
	result.make_read_only()
	return result


static func _load_campaigns() -> Dictionary:
	var result := {}
	for id in GameData.strings(DIR + "/index", "", "order"):
		result[id] = GameData.section(DIR + "/" + id + "/campaign", "")
	result.make_read_only()
	return result


static func _load_chapters() -> Dictionary:
	var result := {}
	for id: String in CAMPAIGNS:
		var chapters := GameData.folder(DIR + "/" + id + "/chapters", CAMPAIGNS[id].chapters)
		for chapter: String in chapters:
			assert(not result.has(chapter), "chapter id used twice: " + chapter)
			result[chapter] = chapters[chapter]
	result.make_read_only()
	return result


## Which campaign a chapter belongs to ("" for none).
static func campaign_of(chapter: String) -> String:
	for id: String in CAMPAIGNS:
		if CAMPAIGNS[id].chapters.has(chapter):
			return id
	return ""
