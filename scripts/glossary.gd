class_name Glossary
extends RefCounted
## Help text for the status screen's detail mode (D on the status screen).
## Weapon, item and spell entries are built from their data, so numbers stay in
## sync; the *_NOTES dictionaries add hand-written flavor where it helps. Every
## function returns translated text.

const STATS := {  # i18n
	"hp": "Hit points. The unit falls when they reach 0.",
	"mp": "Magic points. Spent to cast spells. Current MP also reduces spell damage taken (magic defense). Recovers INT / 5 each turn, rounded up ({regen}).",
	"str": "Strength. Adds to the damage of weapon attacks.",
	"int": "Intelligence. Adds to the power of spells, healing included.",
	"dex": "Dexterity. Raises hit rate (x2) and critical rate (/2).",
	"agi": "Agility. Sets attack speed, which gives avoid (x2) and lets the unit attack twice. Weapon weight above STR slows it down.",
	"lck": "Luck. Raises hit (/2) and avoid, and lowers the chance of taking a critical hit.",
	"def": "Defense. Reduces damage from weapon attacks.",
	"mov": "Movement points per turn. How far that goes depends on the movement type and terrain.",
	"lv": "Level. Rises every 100 EXP, up to {level_cap}.",
	"exp": "Experience. Earned by fighting, healing, dancing and inspiring; 100 EXP is a level.",
}

const COMBAT := {  # i18n
	"atk": "Attack: STR + the equipped weapon's might. Weapon triangle: +1 with advantage, -1 with disadvantage.",
	"hit": "Base hit rate: weapon hit + DEX x2 + LCK / 2. The target's avoid is subtracted, and a weapon loses some for each tile beyond its minimum range.",
	"avo": "Avoid: attack speed x2 + LCK, plus the terrain bonus (none for fliers and spirits).",
	"crit": "Base critical rate: weapon crit + DEX / 2. The target's LCK is subtracted. Crits deal triple damage.",
	"as": "Attack speed: AGI minus any weapon weight above STR. At 4 or more above the foe's, the unit attacks twice.",
	"rng": "Distances the equipped weapon can strike at. Each tile beyond the minimum costs Hit (not for spells).",
}

const MOVE_TYPES := {  # i18n
	"foot": "On foot: the standard costs for every terrain.",
	"heavy": "Heavy armor: slow in hills, mountains and water, but sure-footed on ice. Weak to Hammers.",
	"horse": "Mounted on horseback: fast on open ground, slowed by forests, sand and indoors. Weak to Pikes. Can Rescue allies; can't Shove or be Shoved.",
	"drake": "Riding a drake: hills, mountains and sand are easy going; forests, snow, water and indoors are as slow as on a horse.",
	"camel": "Riding a camel: sand and dunes are as fast as a path; everywhere else, as slow as a horse. Weak to Pikes. Can Rescue allies; can't Shove or be Shoved.",
	"mermaid": "Aquatic: moves freely through water, slowly on land.",
	"ship": "Seafaring: sails water; land is very slow going. Weak to Woodcutters.",
	"flying": "Flying: 1 MOV over any terrain except walls (1.5 indoors), but no terrain bonuses. Weak to bows. Can Rescue allies; can't Shove or be Shoved.",
	"spirit": "Spirit: 1 MOV through anything, walls included, but no terrain bonuses. Takes half damage from weapons that aren't silver.",
}

const WEAPON_NOTES := {  # i18n
	"Lethal Sword": "Its high critical rate makes it deadly.",
	"Cheap Knife": "Light enough to throw at range 2.",
	"Fine Knife": "Light enough to throw at range 2.",
	"Masterwork Knife": "Light enough to throw at range 2.",
	"Silver Knife": "Light enough to throw at range 2.",
	"Kunai": "Light enough to throw at range 2. Its high critical rate makes it deadly.",
	"Javelin": "A spear that can be thrown at range 2.",
	"Hatchet": "An axe that can be thrown at range 2.",
	"Hurlbat": "An axe that can be thrown at range 2.",
	"Cheap Bow": "Can't hit adjacent foes. Wins the weapon triangle when shooting from range.",
	"Masterwork Bow": "Can't hit adjacent foes. Wins the weapon triangle when shooting from range.",
	"Silver Bow": "Can't hit adjacent foes. Wins the weapon triangle when shooting from range.",
	"Pike": "A long spear made for unhorsing riders.",
	"Jousting Lance": "A blunted lance that knocks riders from the saddle, leaving their mounts behind.",
	"Hammer": "Crushes armor.",
	"Woodcutter": "Splits planks and hulls alike.",
	"Quarterstaff": "A caster's staff for close defense.",
}

const SPELL_NOTES := {  # i18n
	"Heal": "Restores INT + {power} HP to an adjacent ally.",
	"Ember": "Single-target fire magic: INT + {power} damage. The target may counter.",
	"Firestorm": "Hits every enemy in a small cross: INT + {power} damage each. No counters.",
	"Earth Spike": "INT + {power} damage to a unit on the target tile, then raises a mountain there.",
	"Restore": "Cures every status of an adjacent ally.",
}


static func stat(key: String, unit: Unit) -> String:
	var text: String = TranslationServer.translate(STATS[key]).format({"regen": unit.base_mp_regen(), "level_cap": unit.level_cap()})
	if Experience.STATS.has(key):
		text += " " + TranslationServer.translate("Cap: %d.") % unit.stat_cap(key)
	return text


static func unit_class(unit: Unit) -> String:
	var data := Classes.get_data(unit.unit_class)
	var text := TranslationServer.translate("{class}. Weapons: {weapons}. Movement: {movement}.").format({"class": unit.unit_class,
		"weapons": ", ".join(data.weapons.map(func(w): return str(w).capitalize())) if not data.weapons.is_empty()
			else TranslationServer.translate("None"),
		"movement": unit.move_type.capitalize()})
	if not unit.mount.is_empty():
		text += " " + TranslationServer.translate("Riding {mount} ({species}, Lv {level}); on foot: {class}.").format({"mount": unit.mount.name,
			"species": unit.mount.species, "level": unit.mount.level, "class": " / ".join(unit.foot_options())})
	var promotions := unit.promotion_options()
	if Classes.is_trainee(unit.unit_class):
		text += " " + TranslationServer.translate("Promotes to {tier1} from Lv {lv}, or to {tier2} from Lv {late}.").format({
			"tier1": ", ".join(Classes.offered_promotions(unit.unit_class)), "lv": Campaign.rule("promotion_levels").trainee,
			"tier2": ", ".join(Classes.offered_promotions(unit.unit_class, "skips_to")), "late": Campaign.rule("promotion_levels").skip})
	elif not promotions.is_empty():
		text += " " + TranslationServer.translate("Promotes to %s.") % ", ".join(promotions)
	elif data.get("promoted", false):
		text += " " + TranslationServer.translate("Promoted class.")
	return text


## A weapon type, with its place in the weapon triangle (Combat.TRIANGLE: key beats value).
static func weapon_type(type: String) -> String:
	var text := type.capitalize() + "."
	var beats: String = Combat.TRIANGLE.get(type, "")
	var loses_to := ""
	for other: String in Combat.TRIANGLE:
		if Combat.TRIANGLE[other] == type:
			loses_to = other
	if beats != "":
		text += " " + TranslationServer.translate("Weapon triangle: beats {beats}, loses to {loses}.").format({
			"beats": beats.capitalize(), "loses": loses_to.capitalize()})
	else:
		text += " " + TranslationServer.translate("Outside the weapon triangle.")
	return text


## A unit type (an effectiveness tag: horse, heavy, beast...): the weapons effective
## against it, and what it's weak to or resists (Combat.TAG_TRAITS).
static func tag(tag_name: String) -> String:
	var text := tag_name.capitalize() + "."
	var against: Array[String] = []
	for weapon: String in Weapons.DATA:
		if Weapons.DATA[weapon].get("effective", []).has(tag_name):
			against.append(weapon)
	if not against.is_empty():
		text += " " + TranslationServer.translate("Effective against it (x{multiplier} might): {weapons}.").format({
			"multiplier": Combat.EFFECTIVE_MULTIPLIER, "weapons": ", ".join(against)})
	var traits: Dictionary = Combat.TAG_TRAITS.get(tag_name, {})
	var weak: Array = traits.get("weak", [])
	var resist: Array = traits.get("resist", [])
	if not weak.is_empty():
		text += " " + TranslationServer.translate("Weak to: %s.") % ", ".join(weak.map(func(w): return str(w).capitalize()))
	if not resist.is_empty():
		text += " " + TranslationServer.translate("Resists: %s.") % ", ".join(resist.map(func(r): return str(r).capitalize()))
	return text


static func race(unit: Unit) -> String:
	return "%s: %s" % [unit.race, unit.race_data().description]


static func item(it: Dictionary) -> String:
	if Items.is_weapon(it):
		var rng := str(it.min_rng) if it.min_rng == it.max_rng else "%d-%d" % [it.min_rng, it.max_rng]
		if Weapons.is_natural(it):
			return TranslationServer.translate("%s (%s). Mt %d  Hit %d  Crit %d  Wt %d  Rng %s. Part of its body: takes no item slot and never breaks.") % [
				it.name, str(it.type).capitalize(), it.mt, it.hit, it.crit, it.wt, rng]
		var base: Dictionary = Weapons.DATA[it.name]
		var text := TranslationServer.translate("%s (%s). Mt %d  Hit %d  Crit %d  Wt %d  Rng %s  Uses %d/%d.") % [
			it.name, str(it.type).capitalize(), it.mt, it.hit, it.crit, it.wt, rng, it.uses, base.uses]
		var notes := weapon_notes(it)
		return text + (" " + notes if notes != "" else "")
	match it.get("kind", ""):
		"heal":
			return TranslationServer.translate("{item}: restores {amount} HP to the user and ends its turn. Uses {uses}.").format({
				"item": it.name, "amount": it.heal, "uses": it.uses})
		"mp":
			return TranslationServer.translate("{item}: restores {amount} MP to the user and ends its turn. Uses {uses}.").format({
				"item": it.name, "amount": it.mp, "uses": it.uses})
		"cure":
			return TranslationServer.translate("{item}: cures the user's {statuses} and ends its turn. Uses {uses}.").format({"item": it.name,
				"statuses": it.cures if it.has("cures") else TranslationServer.translate("statuses"), "uses": it.uses})
		"repair":
			return TranslationServer.translate("{item}: restores one of the user's weapons to full uses, broken ones too. Ends the user's turn. Uses {uses}.").format({
				"item": it.name, "uses": it.uses})
		"scroll":
			return TranslationServer.translate("{item}: teaches {skill} ({description}) for good. Ends the user's turn.").format({"item": it.name,
				"skill": it.skill, "description": Skills.get_data(it.skill).description})
		"spellbook":
			return TranslationServer.translate("{item}: teaches a caster the spell {spell} for good. Ends the user's turn.").format({
				"item": it.name, "spell": spell(it.spell)})
	var text: String = it.name + "."
	for skill: String in it.get("skills", []):
		text += " " + TranslationServer.translate("Held: {skill} ({description})").format({"skill": skill,
			"description": Skills.get_data(skill).description})
	if it.has("uses"):
		text += " " + TranslationServer.translate("Uses %d.") % it.uses
	return text


## What a weapon does beyond its numbers (Mys, effectiveness, statuses, silver, its
## note, skills, kills, broken), as sentences; "" when nothing.
static func weapon_notes(it: Dictionary) -> String:
	var text := ""
	if it.get("mys", 0) > 0:
		text += " " + TranslationServer.translate("Mys {mys}: adds to INT while equipped.").format({"mys": it.mys})
	var effective: Array = it.get("effective", [])
	if not effective.is_empty():
		text += " " + TranslationServer.translate("Effective (x{multiplier} might) against {targets}.").format({
			"multiplier": Combat.EFFECTIVE_MULTIPLIER,
			"targets": ", ".join(effective.map(func(t): return str(t).capitalize()))})
	if it.has("inflict"):
		text += " " + TranslationServer.translate("Hits inflict {status} ({chance}%).").format({"status": it.inflict.status,
			"chance": it.inflict.get("chance", 100)})
	if it.get("silver", false):
		text += " " + TranslationServer.translate("Silver: spirits don't resist it, and the undead are weak to it.")
	if WEAPON_NOTES.has(it.name):
		text += " " + TranslationServer.translate(WEAPON_NOTES[it.name])
	for skill: String in it.get("skills", []):
		text += " " + TranslationServer.translate("Equipped: {skill} ({description})").format({"skill": skill,
			"description": Skills.get_data(skill).description})
	if it.has("trait"):
		text += " " + TranslationServer.translate("Kills: %d.") % it.kills
	elif it.get("kills", 0) > 0:
		text += " " + TranslationServer.translate("Kills: %d (a trait at %d).") % [it.kills, WeaponTraits.KILLS_FOR_TRAIT]
	if Weapons.is_broken(it):
		text += " " + TranslationServer.translate("BROKEN: half Mt and Mys, -%d Hit, no Crit until repaired.") % Weapons.BROKEN_HIT_PENALTY
	return text.strip_edges()


static func spell(spell_name: String) -> String:
	var s := Spells.get_spell(spell_name)
	var rng := str(s.max_rng) if s.min_rng == s.max_rng else "%d-%d" % [s.min_rng, s.max_rng]
	var note := TranslationServer.translate(SPELL_NOTES[spell_name]).format({"power": s.get("power", 0)}) if SPELL_NOTES.has(spell_name) else ""
	if s.get("status_only", false):
		note = TranslationServer.translate("No damage: a hit inflicts {status} ({description}). Can't be countered.").format({
			"status": s.inflict.status, "description": Statuses.get_data(s.inflict.status).description})
	return TranslationServer.translate("{spell}. {note} Cost {mp} MP, range {range}.").format({"spell": spell_name, "note": note, "mp": s.mp,
		"range": rng})
