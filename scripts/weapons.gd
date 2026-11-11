class_name Weapons
extends RefCounted
## Weapon definitions. Values follow the GBA Fire Emblem iron/steel/silver tiers, as
## Cheap/Fine/Masterwork; Silver weapons are an anti-spirit sidegrade.
## min_rng/max_rng are Manhattan distances the weapon can strike at.
## effective: move types this weapon's might is tripled against (Combat.EFFECTIVE_MULTIPLIER).
## mys:       added to the wielder's INT while equipped, so to every spell it casts
##            (damage and healing); optional, most weapons have none.
## silver:    spirits don't resist it (they halve damage from other weapons).
## brave:     true: strikes twice in a row each time it strikes (the Double Axe).
## reaver:    true: turns the weapon triangle around, doubled, against a weapon without
##            one (Hooksword, Hook Spear; see Combat._triangle_of).
## magic_at_range: true: from 2 or more tiles it strikes with magic: half STR plus Mt
##            against magic defense (the Prism Blade; Combat.damage).
## inflict:   {"status", "chance"}: each hit that lands gives the target that status
##            (see Statuses) with `chance`% odds.
## skills:    skills its wielder has while it's equipped (the Jousting Lance's Unhorse).
## colors:    {"shaft", "edge"}: color names its sprites are painted with
##            (map_sprite_ramps.cfg [shaft]: hilts, shafts, bow arcs; [edge]: blades,
##            heads, gems, strings, arrows).
## type "natural" (Claw, Fang...): part of the body, granted by a skill's
##            "natural_weapons" and never carried. No uses, so they never break; no item
##            slot; outside the weapon triangle.

static var DATA := GameData.entries("weapons")
static var _natural := {}


## Returns a fresh copy (so each unit tracks its own uses).
## Broken weapons (0 uses left) stay in the inventory and keep working, weakened
## (as in Three Houses): half Mt, -BROKEN_HIT_PENALTY Hit, no Crit. Repair restores them.
const BROKEN_HIT_PENALTY := 30


static func is_broken(w: Dictionary) -> bool:
	return w.has("uses") and w.uses <= 0


## A weapon's colors ({"shaft", "edge"}), from its data, so saved weapons follow edits
## to it; {} when unarmed.
static func colors(w: Dictionary) -> Dictionary:
	return DATA[w.name].get("colors", {}) if DATA.has(w.get("name", "")) else w.get("colors", {})


static func max_uses(w: Dictionary) -> int:
	return DATA[w.name].uses if DATA.has(w.name) else w.get("uses", 0)


## Mt, Mys, Hit and Crit as they work in combat (broken weapons are weakened).
static func mt(w: Dictionary) -> int:
	return floori(w.mt / 2.0) if is_broken(w) else w.mt


static func mys(w: Dictionary) -> int:
	var value: int = w.get("mys", 0)
	return floori(value / 2.0) if is_broken(w) else value


static func hit(w: Dictionary) -> int:
	return w.hit - BROKEN_HIT_PENALTY if is_broken(w) else w.hit


static func crit(w: Dictionary) -> int:
	return 0 if is_broken(w) else w.crit


static func make(weapon_name: String) -> Dictionary:
	var w: Dictionary = DATA[weapon_name].duplicate()
	w.name = weapon_name
	return w


static func is_natural(w: Dictionary) -> bool:
	return w.get("type", "") == "natural"


## Natural weapon `weapon_name`: one read-only copy, as nothing about it changes.
static func natural(weapon_name: String) -> Dictionary:
	if not _natural.has(weapon_name):
		var w := make(weapon_name)
		w.make_read_only()
		_natural[weapon_name] = w
	return _natural[weapon_name]
