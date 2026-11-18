class_name Affiliations
extends RefCounted
## The setting's organizations (data/affiliations.cfg): what a unit belongs to, beyond
## its side. A generic shows its affiliation's title when its roster doesn't name it,
## and anyone's name shows its description in the info cursor (Unit.display_name,
## Unit.name_blurb). A level names one per side by side key ("affiliations":
## {"enemy": "bandits"}); a roster entry's "affiliation" overrides it.

static var DATA := GameData.entries("affiliations")


## An affiliation's entry ({} for "" or an unknown id).
static func get_data(id: String) -> Dictionary:
	return DATA.get(id, {})


## The affiliation a unit made for `team` on `level` gets, unless its roster names one.
static func for_side(level: Dictionary, team: Unit.Team) -> String:
	return level.get("affiliations", {}).get(Factions.key(team), "")
