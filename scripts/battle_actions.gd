class_name BattleActions
extends Node
## What units do: target queries ("who can this unit shove?") and the
## actions themselves, with their animations, for both the player and the enemy
## AI, including combat resolution and EXP.

## What kind of command each action is, by its BattleInput.last_action name, for the
## skills that care. "movement": it moves a unit, the user or another (Leverage). A
## command that's in no category isn't listed.
const COMMAND_TAGS := {
	"shove": ["movement"], "drag_back": ["movement"], "vault": ["movement"], "jump": ["movement"],
	"rescue": ["movement"], "drop": ["movement"], "board": ["movement"], "unload": ["movement"],
	"give": ["movement"], "take": ["movement"],
}

var battle: Battle
## Tiles foraged this battle (Skills "rest"): spent for the rest of the map.
var foraged := {}
## Player units that already got a close-call biography entry this battle.
var _close_calls := {}
## Who struck the killing blow, by the fallen unit's instance id (for its death record).
var _killers := {}
## Riders killed by a blow that Unhorses (see unhorses): their mounts stay on the map
## once they're removed.
var _unhorsed: Array[Unit] = []
## Player units each unit has killed this battle, by the killer's instance id (so a
## unit that brings it down has avenged them).
var _slain_by := {}
## HP each unit's weapon strikes have taken off foes in the current fight (Syphon).
var weapon_damage := {}


# --- Who can do what ----------------------------------------------------------


## Whether `action` (a BattleInput.last_action name) is a command of `tag`'s kind
## (COMMAND_TAGS).
static func command_is(action: String, tag: String) -> bool:
	return COMMAND_TAGS.get(action, []).has(tag)


func enemies_in_range(u: Unit, w: Dictionary) -> Array[Unit]:
	var result: Array[Unit] = []
	for e in battle.foes_of(u):
		if u.reaches(w, BattleMap.distance(u.cell, e.cell)):
			result.append(e)
	return result


func can_attack_any(u: Unit) -> bool:
	for w in u.weapons():
		if not enemies_in_range(u, w).is_empty():
			return true
	return false


## Spells the unit can afford and that have a valid target from its current cell.
func castable_spells(u: Unit) -> Array[String]:
	var result: Array[String] = []
	if not u.can_use_magic():
		return result
	for s in u.spells:
		if Spells.can_afford(u, s) and Spells.has_targets(u, s, battle.targets(), battle.map):
			result.append(s)
	return result


## Adjacent units on the same team; trading is allowed even if they already acted.
## A carried unit trades too: with its carrier, or anyone next to the carrier (each
## carried unit comes right after its carrier). Teal units (guests) don't trade.
## Whether `u` can use the convoy on the map (the Convoy command): in a campaign, an
## army unit (not a guest) with Inventory (Skills "convoy_reach"), or within that reach
## of an allied one that has it.
func can_use_convoy(u: Unit) -> bool:
	if not Campaign.active or u.team != Unit.Team.PLAYER or Factions.is_teal(u):
		return false
	for ally in battle.units_of(u.team):
		var reach := Skills.highest(ally, "convoy_reach", -1)
		if reach >= 0 and not Factions.is_teal(ally) and BattleMap.distance(u.cell, ally.cell) <= reach:
			return true
	return false


func trade_partners(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if Factions.is_teal(u):
		return result
	var near: Array[Unit] = [u]
	for ally in battle.targets_of(u.team):
		if ally != u and BattleMap.distance(u.cell, ally.cell) == 1:
			near.append(ally)
	for ally in near:
		for partner: Unit in ([ally] if ally != u else []) + ([ally.carrying] if ally.carrying else []):
			if partner.team == u.team and not Factions.is_teal(partner) 					and not (u.items.is_empty() and partner.items.is_empty()):
				result.append(partner)
	return result


## Units on sides friendly to `u`'s (its own, and green allies for the player's): the
## ones it can support (Heal, Rescue). Trade, Shove, Inspire and Dance stay within
## its own side.
func friendly_units(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for o in battle.targets():
		if Factions.friendly(u.team, o.team):
			result.append(o)
	return result


## Provoking: the player's side attacking a neutral turns all neutrals hostile to
## the player (they fight back on their phase).
func provoke(attacker: Unit, target: Unit) -> void:
	if attacker.team != Unit.Team.PLAYER or target.team != Unit.Team.NEUTRAL \
			or Factions.hostile(Unit.Team.NEUTRAL, Unit.Team.PLAYER):
		return
	Factions.set_hostile(Unit.Team.NEUTRAL, Unit.Team.PLAYER, true)
	target.popup(tr("Provoked!"), Color.ORANGE_RED, 10.0)
	battle.refresh_threat()


## Adjacent allies who have already acted this phase.
func dance_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not Skills.commands(u).has("dance"):
		return result
	for ally in battle.targets_of(u.team):
		if ally != u and ally.has_acted and BattleMap.distance(u.cell, ally.cell) == 1:
			result.append(ally)
	return result


## Inspire: every adjacent ally (within Skills "inspire_range" with Muster) gets +STR/DEF
## (Classes.inspire_bonus, growing with the user's level) until the start of its side's
## next phase. Ends the user's turn.
func inspire_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not Skills.commands(u).has("inspire"):
		return result
	for ally in battle.targets_of(u.team):
		if ally != u and BattleMap.distance(u.cell, ally.cell) <= Skills.highest(u, "inspire_range", 1):
			result.append(ally)
	return result


# --- Map objectives and objects (see Objectives) ------------------------------

func do_seize(u: Unit) -> void:
	u.popup(tr("Seize!"), Color.GOLD)
	u.biography.append(Text.entry("Seized {map}.", {"map": map_title()}))
	battle.objective_done = true
	await get_tree().create_timer(0.5).timeout


## The unit (and whoever it carries) leaves the map for good; the Lord leaving wins.
func do_escape(u: Unit) -> void:
	u.popup(tr("Escape"), Color.PALE_GREEN)
	await get_tree().create_timer(0.4).timeout
	u.escaped = true
	u.visible = false
	if u.is_lord:
		battle.objective_done = true


func do_visit(u: Unit) -> void:
	await battle.events.on_visit(u.cell)
	var village := battle.map.object_at(u.cell)
	village.state = "visited"
	battle.map.queue_redraw()
	if village.has("item"):
		await receive_item(u, village.item)
	battle.add_gold(village.get("gold", 0), u)
	await get_tree().create_timer(0.7).timeout


## Units with Lockpick open chests freely; anyone else needs a Small Key.
func can_open_chest(u: Unit) -> bool:
	return Skills.has(u, "Lockpick") or u.items.any(func(it): return it.name == "Small Key")


## Gold a player unit gets for looting a village with no "loot_gold" of its own.
const LOOT_GOLD := 300


## Loot plunders chests (without a key) and villages (not doors).
func can_loot(u: Unit) -> bool:
	return Skills.has(u, "Loot")


## A player's Loot on a village: the village is ruined and pays its "loot_gold" (or
## LOOT_GOLD), not its visit reward.
func do_loot(u: Unit) -> void:
	var village := battle.map.object_at(u.cell)
	village.state = "looted"
	battle.map.queue_redraw()
	u.popup(tr("Looted!"), Color.ORANGE_RED)
	battle.add_gold(village.get("loot_gold", LOOT_GOLD), u)
	await get_tree().create_timer(0.7).timeout


func do_open(u: Unit) -> void:
	var chest := battle.map.object_at(u.cell)
	if not can_loot(u):  # Loot opens chests without a key
		_spend_key(u)
	chest.state = "opened"
	battle.map.queue_redraw()
	if chest.has("item"):
		await receive_item(u, chest.item)
	battle.add_gold(chest.get("gold", 0), u)
	await get_tree().create_timer(0.7).timeout


## Lockpick opens chests and doors freely; anyone else uses up a Small Key.
func _spend_key(u: Unit) -> void:
	if Skills.has(u, "Lockpick"):
		return
	var key := u.items.find(u.items.filter(func(it): return it.name == "Small Key")[0])
	u.items[key].uses -= 1
	if u.items[key].uses <= 0:
		u.items.remove_at(key)


## Whether news about `u` goes in the notice box (UI.show_notice) rather than a
## popup over it: the player's own units, with the "notices" option on, outside a
## skipped scene or an event's @stage.
func shows_notice(u: Unit) -> bool:
	return u.team == Unit.Team.PLAYER and Settings.value("notices") != "off" 		and not battle.events.skipping and not battle.events.staging()


## Tells the player about something that changed for `u` (an item got, a weapon
## broken): the notice box, with `icon` (ClassIcon rows), when shows_notice(u), else a
## popup over `u` in `color`.
func announce(u: Unit, text: String, color: Color, icon: Array = []) -> void:
	if shows_notice(u):
		await battle.ui.show_notice(text, icon)
	else:
		u.popup(text, color)


## give_item, announced.
func receive_item(u: Unit, item_name: String) -> void:
	await announce(u, give_item(u, item_name), Color.GOLD, ClassIcon.for_item(Items.make(item_name)))


## Puts a new item in `u`'s inventory, or the convoy when it's full (campaign only).
## Returns the popup text.
func give_item(u: Unit, item_name: String) -> String:
	Sound.play("item")
	return _stow(u, Items.make(item_name), tr("Got {item}"))


## Where an item `u` gets goes: the convoy for a teal unit (a guest's finds are the
## army's), else its inventory, or the convoy when that's full. The convoy is a
## campaign's; outside one, a teal unit keeps it like anyone, and with no room it's
## lost. Returns the popup text: `got` ("Got {item}") when `u` keeps it.
func _stow(u: Unit, item: Dictionary, got: String) -> String:
	var item_name: String = item.name
	if u.items.size() < Unit.MAX_ITEMS and not (Factions.is_teal(u) and Campaign.active):
		u.items.append(item)
		return got.format({"item": item_name})
	if Campaign.active:
		Campaign.convoy.append(item)
		return tr("{item} to convoy").format({"item": item_name})
	return tr("No room: {item}").format({"item": item_name})


## `u` buys `offer` from the ranch it stands on: with a `pick` (one of its mount_options),
## it rides the steed, and a mount it was riding goes to the stable; without one, the
## steed goes there. The stable gets them when the chapter is won (Battle.stable_arrivals).
func buy_steed(u: Unit, offer: Dictionary, pick := "") -> void:
	Sound.play("item")
	battle.gold -= offer.price
	battle.map.object_at(u.cell).stock.erase(offer)
	if pick == "":
		battle.stable_arrivals.append(offer.mount)
		return
	var old_class := u.unit_class
	var before := u.mount_up(offer.mount, pick)
	u.class_changed(old_class, false)
	if not before.is_empty():
		battle.stable_arrivals.append(before)
	u.queue_redraw()


## `u` Waits without having acted: its skills' "rest" effects (see Skills). A forage
## finds an item on an unspent tile of its terrain, which is then spent.
func rest(u: Unit) -> void:
	var r := Skills.rest(u)
	var said: Array[String] = []
	var heal := mini(ceili(u.max_hp * r.heal), u.max_hp - u.hp)
	if heal > 0:
		u.heal(heal)
		said.append("+%d HP" % heal)
	var mp := mini(ceili(u.max_mp * r.mp_fraction), u.max_mp - u.mp)
	if mp > 0:
		u.regen_mp(mp)
		said.append("+%d MP" % mp)
	for forage: Dictionary in r.forage:
		if foraged.has(u.cell) or not forage.terrain.has(battle.map.terrain_key(u.cell)):
			continue
		foraged[u.cell] = true
		var item := _weighted_pick(forage.items)
		if u.team == Unit.Team.PLAYER:
			said.append(give_item(u, item))
		elif u.items.size() < Unit.MAX_ITEMS:
			u.items.append(Items.make(item))
			said.append(tr("Found {item}").format({"item": item}))
		break
	for status: String in r.statuses:
		if Statuses.inflict(u, status):
			said.append(status)
	for i in said.size():
		u.popup(said[i], Color.PALE_GREEN, 10.0 * (said.size() - 1 - i))


## A key of `weights` ({key: weight}), at random by weight.
static func _weighted_pick(weights: Dictionary) -> String:
	var total := 0.0
	for w in weights.values():
		total += w
	var roll := randf() * total
	for key: String in weights:
		roll -= weights[key]
		if roll < 0.0:
			return key
	return weights.keys()[-1]


## An enemy on a village burns it (its reward is lost); on a chest, takes the item
## and the gold.
func loot(enemy: Unit, object: Dictionary) -> void:
	if object.type == "village":
		object.state = "looted"
		enemy.popup(tr("Looted!"), Color.ORANGE_RED)
	else:
		object.state = "opened"
		# Each thing taken (or lost) gets its own popup, stacked.
		var said: Array[String] = []
		if object.has("item"):
			if enemy.items.size() < Unit.MAX_ITEMS:
				enemy.items.append(Items.make(object.item))
				said.append(tr("Stole {item}").format({"item": object.item}))
			else:
				said.append(tr("{item} lost").format({"item": object.item}))
		# The chest's gold goes with the looter: defeat it to get it back.
		if object.get("gold", 0) > 0:
			enemy.gold += object.gold
			said.append(tr("Stole {gold} gold").format({"gold": object.gold}))
		if said.is_empty():
			said.append(tr("Empty!"))
		for i in said.size():
			enemy.popup(said[i], Color.ORANGE_RED, 10.0 * (said.size() - 1 - i))
	battle.map.queue_redraw()
	await get_tree().create_timer(0.6).timeout


# --- Repair -----------------------------------------------------------------------

## Weapons `u` carries that have used up some of their uses (indices in u.items).
func repairable_weapons(u: Unit) -> Array[int]:
	var result: Array[int] = []
	for i in u.items.size():
		var it := u.items[i]
		if Items.is_weapon(it) and it.uses < Weapons.max_uses(it):
			result.append(i)
	return result


## Uses the repair item at `kit` to restore the weapon at `weapon` to full uses.
func repair_weapon(u: Unit, kit: int, weapon: int) -> void:
	var w := u.items[weapon]
	w.uses = Weapons.max_uses(w)
	u.popup(tr("Repaired {item}").format({"item": w.name}), Color.PALE_GREEN)
	u.items[kit].uses -= 1
	if u.items[kit].uses <= 0:
		u.items.remove_at(kit)
	await get_tree().create_timer(0.5).timeout


# --- Steal ------------------------------------------------------------------------

## Items in `target`'s bag that `thief` can steal: any non-weapon, and weapons (the
## equipped one too) when the thief's INT beats the target's. The bold thief takes the
## sword from the Brute's hand; the scholar keeps hold of hers. Natural weapons aren't
## items, so they stay put.
func stealable_items(thief: Unit, target: Unit) -> Array[int]:
	var result: Array[int] = []
	var weapons_too := can_steal_weapons(thief, target)
	for i in target.items.size():
		if weapons_too or not Items.is_weapon(target.items[i]):
			result.append(i)
	return result


## Whether `thief` outwits `target` enough to take its weapons: more INT.
func can_steal_weapons(thief: Unit, target: Unit) -> bool:
	return thief.combat_int() > target.combat_int()


## Adjacent foes `u` can steal from: it needs the Steal skill, room for the item (or
## the campaign convoy) and more AGI than the foe (and more INT for its weapons; see
## stealable_items).
func steal_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not Skills.commands(u).has("steal") or (u.items.size() >= Unit.MAX_ITEMS and not Campaign.active):
		return result
	for foe in battle.targets():
		if Factions.hostile(u.team, foe.team) and BattleMap.distance(u.cell, foe.cell) == 1 \
				and u.combat_agi() > foe.combat_agi() and (not stealable_items(u, foe).is_empty() or foe.gold > 0):
			result.append(foe)
	return result


## `index`: the item in foe.items, or -1 for its gold.
func do_steal(u: Unit, foe: Unit, index: int) -> void:
	provoke(u, foe)
	u.face(foe.cell)
	foe.face(u.cell)
	if index < 0:
		await u.lunge(foe.cell)
		battle.add_gold(foe.gold, u)
		foe.gold = 0
		await get_tree().create_timer(0.5).timeout
		u.face_clear()
		foe.face_clear()
		if gains_exp(u):
			await gain_exp(u, Experience.STEAL_EXP)
		return
	var item: Dictionary = foe.items[index]
	foe.items.remove_at(index)
	item.erase("drops")
	await u.lunge(foe.cell)
	await announce(u, _stow(u, item, tr("Stole {item}")), Color.GOLD, ClassIcon.for_item(item))
	await get_tree().create_timer(0.5).timeout
	u.face_clear()
	foe.face_clear()
	if gains_exp(u):
		await gain_exp(u, Experience.STEAL_EXP)


# --- Breakable tiles and doors (see BattleMap breakable terrain) --------------

## Damage `u`'s weapon deals to the breakable tile at `cell`: STR + might, the might
## multiplied by the tile's tags (a wooden door is weak to axes) or by skills that make
## it effective against tiles (Battering); see Combat.weapon_tile_damage. Always hits,
## never crits, no counter, no EXP.
func tile_damage(u: Unit, cell: Vector2i) -> int:
	return Combat.weapon_tile_damage(u, u.weapon, battle.map.tile_tags(cell))


## Damage `spell_name` cast by `caster` deals to the breakable tile at `cell`.
func spell_tile_damage(caster: Unit, spell_name: String, cell: Vector2i) -> int:
	return Combat.spell_tile_damage(caster, Spells.get_spell(spell_name), battle.map.tile_tags(cell),
		battle.map.breakable_hp(cell))


## Breakable tiles `w` can reach from where `u` stands.
func breakable_cells(u: Unit, w: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in battle.map.breakable_cells():
		if u.reaches(w, BattleMap.distance(u.cell, cell)):
			result.append(cell)
	return result


func breakable_in_reach(u: Unit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for w in u.weapons():
		for cell in breakable_cells(u, w):
			if not result.has(cell):
				result.append(cell)
	return result


func adjacent_doors(u: Unit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for d in BattleMap.DIRS:
		if battle.map.is_door(u.cell + d):
			result.append(u.cell + d)
	return result


func do_break(u: Unit, cell: Vector2i) -> void:
	battle.map.clear_ranges()
	var amount := tile_damage(u, cell)
	u.face(cell)
	await u.lunge(cell)
	Sound.play("hit")
	_tile_damage_popup(u, cell, amount)
	if u.use_weapon():
		await _weapon_broke(u)
	await _damage_tile(u, cell, amount)
	await get_tree().create_timer(0.5).timeout
	u.face_clear()


## A single-target spell (or racial attack) cast at a breakable tile: it always hits,
## for Combat.spell_tile_damage; no counter, no EXP (as a weapon Break).
## Imbue (Skills "imbue"): casting `spell_name` gives `caster` the status its element
## maps to (Fire Blade...: its weapon strikes count as that element until its next
## turn), replacing an earlier one.
func imbue(caster: Unit, spell_name: String) -> void:
	var element: String = Spells.get_spell(spell_name).get("element", "")
	for skill in Skills.of(caster):
		var table: Dictionary = Skills.get_data(skill).get("imbue", {})
		if table.has(element):
			for s: String in table.values():
				caster.statuses.erase(s)
			Statuses.inflict(caster, table[element])
			return


func cast_at_tile(caster: Unit, cell: Vector2i, spell_name: String) -> void:
	imbue(caster, spell_name)
	battle.map.clear_ranges()
	var amount := spell_tile_damage(caster, spell_name, cell)
	caster.spend_mp(Spells.cost(caster, spell_name))
	caster.popup(spell_name, Color.LIGHT_SKY_BLUE)
	Sound.play("spell")
	caster.face(cell)
	await caster.lunge(cell)
	_tile_damage_popup(caster, cell, amount)
	await _damage_tile(caster, cell, amount)
	await get_tree().create_timer(0.5).timeout
	caster.face_clear()


func _tile_damage_popup(u: Unit, cell: Vector2i, amount: int) -> void:
	var tile_name := battle.map.breakable_name(cell)
	u.popup(tr("{tile} -{damage}").format({"tile": tile_name, "damage": amount}), Color.WHITE, 0.0, false, cell)


## Takes `amount` off the tile at `cell` (`u` dealt it, from where it stands), with the
## "broken!" popup if that breaks it. A unit that counts as terrain there takes it
## instead, and dies if it's broken (its death event plays; nobody gets EXP).
func _damage_tile(u: Unit, cell: Vector2i, amount: int) -> void:
	var tile_name := battle.map.breakable_name(cell)
	var scenery := battle.map.terrain_unit_at(cell)
	if scenery:
		scenery.take_damage(amount)
		if scenery.hp > 0:
			return
		await get_tree().create_timer(0.3).timeout
		Sound.play("break")
		u.popup(tr("{tile} broken!").format({"tile": tile_name}), Color.GOLD, 0.0, false, cell)
		await remove_dead([scenery], "Broken")
		return
	if battle.map.damage_tile(cell, amount, u.cell):
		await get_tree().create_timer(0.3).timeout
		Sound.play("break")
		u.popup(tr("{tile} broken!").format({"tile": tile_name}), Color.GOLD, 0.0, false, cell)


func do_open_door(u: Unit, cell: Vector2i) -> void:
	battle.map.clear_ranges()
	_spend_key(u)
	battle.map.set_terrain(cell, battle.map.breakable_info(cell).becomes)
	u.popup(tr("Door opened"), Color.GOLD)
	await get_tree().create_timer(0.5).timeout


# --- Shove --------------------------------------------------------------------

## Shove (FE9): push an adjacent ally or foe one cell straight away from the shover.
## Every unit can Shove; it ends the shover's turn and leaves the target's
## action state alone. Shoving a foe gives no EXP; shoving a neutral provokes it.
## Where a Shove lands `target`: the last cell of shove_path, or (when it can't move at
## all) the first cell it would have gone to.
func shove_destination(shover: Unit, target: Unit) -> Vector2i:
	var path := shove_path(shover, target)
	return path.back() if not path.is_empty() else target.cell + (target.cell - shover.cell)


## The cells a Shove moves `target` through, straight away from `shover`: one, or up to
## the shover's Skills "shove_distance" (Ram: 2), stopping before the first cell the
## target can't stand on or that's taken. Empty: it can't be shoved at all.
func shove_path(shover: Unit, target: Unit) -> Array[Vector2i]:
	var step := target.cell - shover.cell
	var path: Array[Vector2i] = []
	var cell := target.cell
	for i in maxi(1, Skills.highest(shover, "shove_distance", 1)):
		cell += step
		if not battle.can_stand_on(target, cell) or battle.unit_at(cell) != null:
			break
		path.append(cell)
	return path


## The landing cell must be on the map, enterable by the target in one move, and empty.
## Mounted units can neither shove nor be shoved (they Rescue instead); neither can
## ships. Some races change this (see Unit.can_shove and can_be_shoved). The target is
## on the shover's own team or a hostile one (not a friendly other side: green allies
## act on their own phase); a Braced foe can't be shoved.
func can_shove(shover: Unit, target: Unit) -> bool:
	if target == shover or BattleMap.distance(shover.cell, target.cell) != 1:
		return false
	var hostile := Factions.hostile(shover.team, target.team)
	if target.team != shover.team and not hostile:
		return false
	if hostile and Skills.flag(target, "braced"):
		return false
	if not shover.can_shove() or not target.can_be_shoved():
		return false
	return not shove_path(shover, target).is_empty()


func shove_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for other in battle.targets():
		if can_shove(u, other):
			result.append(other)
	return result


func do_shove(shover: Unit, target: Unit) -> void:
	var path: Array[Vector2i] = [target.cell]
	path.append_array(shove_path(shover, target))
	provoke(shover, target)
	battle.map.clear_ranges()
	shover.popup(tr("Shove"), Color.WHITE)
	shover.face(target.cell)
	await shover.lunge(target.cell)
	await target.move_along(path)
	await get_tree().create_timer(0.2).timeout
	shover.face_clear()


# --- Drag Back ----------------------------------------------------------------

## Drag Back (a skill command: Beasts and Wargs, instead of Canto): the unit steps
## back one cell, straight away from an adjacent ally, and the ally follows into the
## cell it left. Like Shove, it ends the unit's turn and leaves the ally's alone.
func drag_back_destination(dragger: Unit, target: Unit) -> Vector2i:
	return dragger.cell + (dragger.cell - target.cell)


## The cell behind the unit must be one it can stand on, and empty; the ally must be
## one that can be Shoved, able to stand on the unit's cell. A unit held in place
## (Stationed, a rooting status) can't step back.
func can_drag_back(dragger: Unit, target: Unit) -> bool:
	if target.team != dragger.team or BattleMap.distance(dragger.cell, target.cell) != 1:
		return false
	if not target.can_be_shoved() or Skills.flag(dragger, "no_move") or Statuses.restricts(dragger, "move"):
		return false
	var dest := drag_back_destination(dragger, target)
	return battle.can_stand_on(dragger, dest) and battle.unit_at(dest) == null \
		and battle.can_stand_on(target, dragger.cell)


func drag_back_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not Skills.commands(u).has("drag_back"):
		return result
	for ally in battle.targets_of(u.team):
		if ally != u and can_drag_back(u, ally):
			result.append(ally)
	return result


func do_drag_back(dragger: Unit, target: Unit) -> void:
	var from := dragger.cell
	var back: Array[Vector2i] = [from, drag_back_destination(dragger, target)]
	var follow: Array[Vector2i] = [target.cell, from]
	battle.map.clear_ranges()
	dragger.popup(tr("Drag Back"), Color.WHITE)
	await dragger.move_along(back)
	dragger.face(target.cell)
	await target.move_along(follow)
	await get_tree().create_timer(0.2).timeout
	dragger.face_clear()


# --- Vault --------------------------------------------------------------------

## Vault (a skill command: the Phantom): the unit jumps over an adjacent unit of any
## side to the cell straight beyond it, ending its turn (Canto still follows, for a unit
## that has it). The vaulted unit's
## own cell doesn't matter (a flier over a river is a springboard), only the landing
## cell: one the unit can stand on, and empty. A unit held in place can't vault.
func vault_destination(vaulter: Unit, target: Unit) -> Vector2i:
	return target.cell + (target.cell - vaulter.cell)


func can_vault(vaulter: Unit, target: Unit) -> bool:
	if target == vaulter or BattleMap.distance(vaulter.cell, target.cell) != 1:
		return false
	if Skills.flag(vaulter, "no_move") or Statuses.restricts(vaulter, "move"):
		return false
	var dest := vault_destination(vaulter, target)
	return battle.map.in_bounds(dest) and battle.can_stand_on(vaulter, dest) and battle.unit_at(dest) == null


func vault_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not Skills.commands(u).has("vault"):
		return result
	for other in battle.targets():
		if can_vault(u, other):
			result.append(other)
	return result


func do_vault(vaulter: Unit, target: Unit) -> void:
	battle.map.clear_ranges()
	vaulter.popup(tr("Vault"), Color.WHITE)
	await vaulter.move_along([vaulter.cell, target.cell, vault_destination(vaulter, target)])
	await get_tree().create_timer(0.2).timeout
	battle.refresh_threat()


# --- Jump ---------------------------------------------------------------------

## Jump (a skill command): the unit leaps two tiles in a straight line (not
## diagonally), ending its turn. Vault without the springboard: what lies in between
## doesn't matter (a unit, a wall, a river), only the landing tile, which must be one it
## can stand on, and empty. A unit held in place can't jump.
func jump_cells(u: Unit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not Skills.commands(u).has("jump") or Skills.flag(u, "no_move") or Statuses.restricts(u, "move"):
		return result
	for d in BattleMap.DIRS:
		var dest: Vector2i = u.cell + d * 2
		if battle.map.in_bounds(dest) and battle.can_stand_on(u, dest) and battle.unit_at(dest) == null:
			result.append(dest)
	return result


func do_jump(u: Unit, dest: Vector2i) -> void:
	battle.map.clear_ranges()
	u.popup(tr("Jump"), Color.WHITE)
	await u.move_along([u.cell, (u.cell + dest) / 2, dest])
	await get_tree().create_timer(0.2).timeout
	battle.refresh_threat()


# --- Rescue and drop ----------------------------------------------------------

## Rescue (Thracia 776 style): a mounted unit (or a Centaur) picks up an adjacent
## ally that can be carried (see Unit.can_be_carried) and carries it off the map. Carrying halves the rescuer's DEX and AGI
## (Unit.combat_dex/agi). Rescuing and dropping each end the rescuer's turn; the
## carried unit keeps its own action, so a dropped ally that hasn't acted yet can
## still move. That's what lets mounted units ferry others.
func rescue_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not u.can_carry() or u.carrying:
		return result
	for ally in friendly_units(u):
		if ally != u and ally.can_be_carried() and not ally.carrying \
				and BattleMap.distance(u.cell, ally.cell) == 1:
			result.append(ally)
	return result


## Adjacent cells where the carried unit could be set down.
func drop_cells_for(u: Unit) -> Array[Vector2i]:
	if not u.carrying:
		return []
	return landing_cells(u, u.carrying)


## Empty cells next to `carrier` that `passenger` can stand on.
func landing_cells(carrier: Unit, passenger: Unit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for d in BattleMap.DIRS:
		var c := carrier.cell + d
		if battle.can_stand_on(passenger, c) and battle.unit_at(c) == null:
			result.append(c)
	return result


func do_rescue(rescuer: Unit, ally: Unit) -> void:
	battle.map.clear_ranges()
	rescuer.popup(tr("Rescue"), Color.WHITE)
	var path: Array[Vector2i] = [ally.cell, rescuer.cell]
	await ally.move_along(path)
	ally.visible = false
	ally.carried_by = rescuer
	rescuer.carrying = ally
	rescuer.queue_redraw()
	await get_tree().create_timer(0.2).timeout


func do_drop(carrier: Unit, cell: Vector2i) -> void:
	battle.map.clear_ranges()
	var ally := carrier.carrying
	release(carrier, carrier.cell)
	var path: Array[Vector2i] = [carrier.cell, cell]
	await ally.move_along(path)
	await get_tree().create_timer(0.2).timeout


## Give: adjacent units on the same side that could carry `u`'s passenger instead.
## Take: adjacent units on the same side carrying someone `u` could carry. Neither
## ends the turn (both commit the move, like Trade).
func give_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not u.carrying:
		return result
	for ally in battle.targets_of(u.team):
		if ally != u and ally.can_carry() and not ally.carrying and BattleMap.distance(u.cell, ally.cell) == 1:
			result.append(ally)
	return result


func take_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not u.can_carry() or u.carrying:
		return result
	for ally in battle.targets_of(u.team):
		if ally != u and ally.carrying and BattleMap.distance(u.cell, ally.cell) == 1:
			result.append(ally)
	return result


## Give / Take: `from`'s passenger goes over to `to`.
func hand_over(from: Unit, to: Unit, label: String) -> void:
	battle.map.clear_ranges()
	var passenger := from.carrying
	from.carrying = null
	to.carrying = passenger
	passenger.carried_by = to
	passenger.cell = to.cell
	from.queue_redraw()
	to.queue_redraw()
	to.popup(label, Color.WHITE)
	await get_tree().create_timer(0.3).timeout


## Puts the carried unit back on the map at `cell` (no animation).
func release(carrier: Unit, cell: Vector2i) -> void:
	var ally := carrier.carrying
	carrier.carrying = null
	carrier.queue_redraw()
	ally.carried_by = null
	ally.set_cell(cell)
	ally.visible = true


# --- Ships --------------------------------------------------------------------

## Ships: an adjacent ally Boards a ship with room (ending the boarder's turn, like
## being rescued, but initiated by the passenger). The ship can then Unload
## passengers onto adjacent cells they can stand on without ending its own turn,
## and a passenger that hasn't acted can still move. Ships can't board ships, and a
## rescuer that is carrying someone can't board.
func board_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if u.is_ship() or u.carrying:
		return result
	for ally in battle.targets_of(u.team):
		if ally.is_ship() and ally.cargo_space() > 0 and BattleMap.distance(u.cell, ally.cell) == 1:
			result.append(ally)
	return result


## Passengers that have somewhere to be unloaded.
func unloadable(ship: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for p in ship.passengers:
		if not landing_cells(ship, p).is_empty():
			result.append(p)
	return result


func do_board(u: Unit, ship: Unit) -> void:
	battle.map.clear_ranges()
	u.popup(tr("Board"), Color.WHITE)
	var path: Array[Vector2i] = [u.cell, ship.cell]
	await u.move_along(path)
	u.visible = false
	u.carried_by = ship
	ship.passengers.append(u)
	ship.queue_redraw()
	await get_tree().create_timer(0.2).timeout


func do_unload(ship: Unit, passenger: Unit, cell: Vector2i) -> void:
	battle.map.clear_ranges()
	ship.passengers.erase(passenger)
	ship.queue_redraw()
	passenger.carried_by = null
	passenger.set_cell(ship.cell)
	passenger.visible = true
	var path: Array[Vector2i] = [ship.cell, cell]
	await passenger.move_along(path)
	await get_tree().create_timer(0.2).timeout


# --- Support ------------------------------------------------------------------

## Transform: into its beast form, or back out of it.
func do_transform(u: Unit) -> void:
	battle.map.clear_ranges()
	if u.transformed_from != "":
		u.revert_form()
	else:
		u.transform()
	u.flash()
	u.popup(tr("Transform"), Color.GOLD)
	await get_tree().create_timer(0.5).timeout
	battle.refresh_threat()


## Rampage's command: `u` gives itself Berserk (its usual duration), ending its turn.
## Player units only: the AI never uses it.
func do_berserk(u: Unit) -> void:
	battle.map.clear_ranges()
	Statuses.inflict(u, "Berserk")
	u.flash()
	u.popup(tr("Berserk"), Color(Statuses.get_data("Berserk").color))
	await get_tree().create_timer(0.5).timeout
	battle.refresh_threat()


func do_inspire(u: Unit) -> void:
	var bonus := Classes.inspire_bonus(u.level)
	var allies := inspire_targets(u)
	battle.map.clear_ranges()
	u.popup(tr("Inspire"), Color.GOLD)
	await get_tree().create_timer(0.3).timeout
	var rally: String = ""
	for skill in Skills.of(u):
		rally = Skills.get_data(skill).get("rally_status", rally)
	for ally in allies:
		ally.inspire_bonus = maxi(ally.inspire_bonus, bonus)
		ally.popup(tr("STR/DEF +%d") % bonus, Color.GOLD)
		if rally != "":
			Statuses.cure(ally, "", false)
			Statuses.inflict(ally, rally)
	await get_tree().create_timer(0.5).timeout
	if gains_exp(u):
		await gain_exp(u, Experience.INSPIRE_EXP)


## Duet: Dancing an ally that can Dance too. The troupe is the two of them plus
## every dancer chained to them by adjacency; the other allies next to any troupe
## member who have acted are refreshed. The troupe isn't, so dancers can't loop.
## {"troupe": Array[Unit], "refreshed": Array[Unit]}, or {} for a plain Dance.
func duet(dancer: Unit, target: Unit) -> Dictionary:
	if not Skills.commands(target).has("dance"):
		return {}
	var allies := battle.targets_of(dancer.team)
	var troupe: Array[Unit] = [dancer, target]
	var i := 0
	while i < troupe.size():
		for ally in allies:
			if not troupe.has(ally) and Skills.commands(ally).has("dance") \
					and BattleMap.distance(troupe[i].cell, ally.cell) == 1:
				troupe.append(ally)
		i += 1
	var refreshed: Array[Unit] = []
	for ally in allies:
		if ally.has_acted and not troupe.has(ally) and troupe.any(func(t: Unit) -> bool:
				return BattleMap.distance(t.cell, ally.cell) == 1):
			refreshed.append(ally)
	return {"troupe": troupe, "refreshed": refreshed}


## Refreshes the target so it can move and act again this phase, or performs a
## Duet when the target can Dance too.
func do_dance(dancer: Unit, target: Unit) -> void:
	var d := duet(dancer, target)
	dancer.popup(tr("Duet") if d else tr("Dance"), Color.PINK)
	dancer.face(target.cell)
	target.face(dancer.cell)
	await dancer.lunge(target.cell)
	if d:
		for t: Unit in d.troupe:
			if t != dancer:
				t.popup(tr("Duet"), Color.PINK)
		for ally: Unit in d.refreshed:
			ally.has_acted = false
			ally.popup(tr("Refreshed"), Color.PINK)
	else:
		target.has_acted = false
		target.popup(tr("Refreshed"), Color.PINK)
	await get_tree().create_timer(0.5).timeout
	dancer.face_clear()
	target.face_clear()
	if earns_exp(dancer):
		await gain_exp(dancer, Experience.DANCE_EXP)


func cast_heal(caster: Unit, target: Unit, spell_name: String) -> void:
	imbue(caster, spell_name)
	var spell := Spells.get_spell(spell_name)
	var amount := Spells.heal_amount(caster, spell, target)
	caster.spend_mp(Spells.cost(caster, spell_name))
	caster.popup(spell_name, Color.LIGHT_SKY_BLUE)
	Sound.play("spell")
	caster.face(target.cell)
	if target != caster:
		target.face(caster.cell)
	await caster.lunge(target.cell)
	if spell.get("cures", false):
		Statuses.cure(target)
		target.popup(tr("Cured"), Color.PALE_GREEN)
	else:
		target.heal(amount)
		target.popup("+%d" % amount, Color.PALE_GREEN)
		# Shared Blessing: healing an ally heals the caster too.
		var shared := mini(floori(amount * Skills.highest_float(caster, "shared_heal")), caster.max_hp - caster.hp)
		if target != caster and shared > 0:
			caster.heal(shared)
			caster.popup("+%d" % shared, Color.PALE_GREEN)
	Sound.play("heal")
	await get_tree().create_timer(0.5).timeout
	caster.face_clear()
	target.face_clear()
	if gains_exp(caster):
		await gain_exp(caster, Experience.spell_exp(Experience.SUPPORT_EXP, spell))


# --- Combat -------------------------------------------------------------------

## `forced`: {unit: ["hit" / "miss" / "crit", ...]} for an event's @fight: each unit's
## strikes take its outcomes in order (see Combat.strike); the rest roll.
## `script`: an event's @fight strikes, [[striker, "hit" / "miss" / "crit", damage (-1:
## the real damage)], ...]: then the fight is exactly those strikes, in that order, even
## ones the rules wouldn't allow (a caster striking back); see Combat.strike.
func do_combat(attacker: Unit, defender: Unit, script := []) -> void:
	provoke(attacker, defender)
	await battle.events.before_battle(attacker, defender)
	battle.ui.show_combat(attacker, defender, Combat.forecast(attacker, defender, battle.map))
	# Master at Arms: the defender takes up the weapon that wins the triangle.
	var switch := Combat.triangle_weapon(defender, attacker, battle.map)
	if not switch.is_empty():
		defender.wield(switch)
		defender.popup(defender.weapon.name, Color.GOLD)
	# A weapon that breaks stays equipped, weakened, for the rest of the fight.
	var dealt: Array[Unit] = []
	var misses := {}  # Fury: strikes missed in a row, per unit
	defender.notify_attacked()
	attacker.face(defender.cell)
	defender.face(attacker.cell)
	var order: Array = Combat.strike_order(attacker, defender, battle.map) if script.is_empty() \
		else script.map(func(s): return [s[0], defender if s[0] == attacker else attacker, s[1], s[2]])
	for pair in order:
		var a: Unit = pair[0]
		var d: Unit = pair[1]
		if a.hp <= 0 or d.hp <= 0:
			break
		if a.weapon.is_empty() and script.is_empty():
			continue
		var fury: int = misses.get(a, 0) * Skills.highest(a, "miss_crit", 0)
		var result := Combat.strike(a, d, battle.map, attacker, fury, pair[2] if pair.size() > 2 else "",
			pair[3] if pair.size() > 2 else -1)
		misses[a] = 0 if result.hit else misses.get(a, 0) + 1
		result["counter"] = a != attacker
		battle.ui.combat_hud.striking(a)
		await a.lunge(d.cell, result.crit)
		_apply_strike(a, d, result, dealt)
		if result.hit and not a.weapon.is_empty() and a.use_weapon():
			await _weapon_broke(a)
		await get_tree().create_timer(0.45).timeout
		# A mount falling under Loyal ends the fight.
		if result.has("mount_fell"):
			await mount_fell(d, result)
			break
	await _finish_exchange(attacker, defender, dealt)


## `u`'s weapon just used up its last use: the break sound and the notice box, or (for
## other sides, or with notices off) a big "<weapon> broke!" over the damage popups
## and a beat to read it.
func _weapon_broke(u: Unit) -> void:
	var text := tr("%s broke!") % tr(u.weapon.name)
	Sound.play("break")
	if shows_notice(u):
		await battle.ui.show_notice(text, ClassIcon.for_item(u.weapon))
		return
	u.popup(text, Color.ORANGE_RED, 12.0, true)
	await get_tree().create_timer(0.5).timeout


## Single-target damage spell: one cast (never doubles), then the target may counter once.
func do_spell_attack(caster: Unit, target: Unit, spell_name: String) -> void:
	imbue(caster, spell_name)
	provoke(caster, target)
	await battle.events.before_battle(caster, target)
	var spell := Spells.get_spell(spell_name)
	var dealt: Array[Unit] = []
	battle.ui.show_combat(caster, target, Combat.spell_forecast(caster, target, spell, battle.map), spell_name)
	battle.ui.combat_hud.striking(caster)
	target.notify_attacked()
	caster.face(target.cell)
	target.face(caster.cell)
	caster.spend_mp(Spells.cost(caster, spell_name))
	caster.popup(spell_name, Color.LIGHT_SKY_BLUE)
	Sound.play("spell")
	var result := Combat.spell_strike(caster, target, spell, battle.map)
	await caster.lunge(target.cell, result.crit)
	_apply_strike(caster, target, result, dealt)
	await get_tree().create_timer(0.45).timeout
	await mount_fell(target, result)
	if target.hp > 0 and not result.has("mount_fell") and not spell.get("status_only", false) \
			and Combat.can_counter(caster, target, battle.map, true):
		var counter := Combat.strike(target, caster, battle.map, caster, 0, "", -1, true)
		counter["counter"] = true
		battle.ui.combat_hud.striking(target)
		await target.lunge(caster.cell, counter.crit)
		_apply_strike(target, caster, counter, dealt)
		if counter.hit and target.use_weapon():
			await _weapon_broke(target)
		await get_tree().create_timer(0.45).timeout
		await mount_fell(caster, counter)
	await _finish_exchange(caster, target, dealt, spell)


## Area spell: separate hit roll per enemy in the blast, no counters; breakable tiles
## in the blast always take damage (Spells.area_tiles). Terraforming spells then change
## the target cell, hit or miss.
func cast_area(caster: Unit, center: Vector2i, spell_name: String) -> void:
	imbue(caster, spell_name)
	var spell := Spells.get_spell(spell_name)
	var victims := Spells.area_targets(caster, spell_name, center, battle.targets(), battle.map)
	var tiles := {}  # cell -> damage, worked out before anything breaks
	for cell in Spells.area_tiles(spell_name, center, battle.map):
		tiles[cell] = spell_tile_damage(caster, spell_name, cell)
	for v in victims:
		provoke(caster, v)
	for v in victims:
		v.notify_attacked()
	caster.spend_mp(Spells.cost(caster, spell_name))
	caster.popup(spell_name, Color.LIGHT_SKY_BLUE)
	Sound.play("spell")
	caster.face(center)
	await caster.lunge(center)
	battle.map.show_area([], Spells.area_cells(spell_name, center, battle.map))
	var damaged: Array[Unit] = []
	var fell := []  # [victim, result] for mounts that fell under Loyal
	for v in victims:
		var result := Combat.spell_strike(caster, v, spell, battle.map)
		var dealt: Array[Unit] = []
		_apply_strike(caster, v, result, dealt)
		if not dealt.is_empty():
			damaged.append(v)
		if result.has("mount_fell"):
			fell.append([v, result])
	for v in victims:
		v.defended_this_phase = true
	for cell: Vector2i in tiles:
		_tile_damage_popup(caster, cell, tiles[cell])
	for cell: Vector2i in tiles:
		await _damage_tile(caster, cell, tiles[cell])
	if spell.has("terraform"):
		battle.map.set_terrain(center, spell.terraform)
	await get_tree().create_timer(0.6).timeout
	for pair in fell:
		await mount_fell(pair[0], pair[1])
	caster.face_clear()
	battle.map.clear_ranges()
	# EXP: sum of what each target would give, times the spell's factor, capped at one level.
	var awards: Array = []
	if gains_exp(caster) and not victims.is_empty():
		var total := 0
		for v in victims:
			total += Experience.combat_exp(caster, v, damaged.has(v), v.hp <= 0)
		var mount_total := 0
		if not caster.exp_mount().is_empty():
			for v in victims:
				mount_total += Experience.mount_combat_exp(caster.exp_mount(), v, damaged.has(v), v.hp <= 0)
		awards.append([caster, Experience.spell_exp(total, spell), Experience.spell_exp(mount_total, spell) if mount_total > 0 else 0])
	await _remove_dead_and_award(victims, awards)


## Applies one strike's result with popups; records the striker in `dealt` if it did damage.
func _apply_strike(a: Unit, d: Unit, result: Dictionary, dealt: Array[Unit]) -> void:
	var saved_by := ""
	for proc in result.get("procs", []):
		if not Skills.is_hidden(proc[1]):
			proc[0].popup(proc[1] + "!", Color.GOLD, 10.0)
		if proc[0] == d and Skills.get_data(proc[1]).proc.effect == "survive":
			saved_by = proc[1]
	if result.get("heal", 0) > 0:
		a.heal(result.heal)
		a.popup("+%d" % result.heal, Color.PALE_GREEN)
	if result.hit and result.get("no_damage", false):
		pass
	elif result.hit:
		var dealt_hp := mini(result.dmg, d.hp)
		if not result.get("spell", false):
			weapon_damage[a] = weapon_damage.get(a, 0) + dealt_hp
		d.take_damage(result.dmg)
		# Mana Burn: MP from the target, for a share of the damage.
		var burn := mini(floori(dealt_hp * Skills.highest_float(a, "mana_burn")), d.mp)
		if burn > 0:
			d.mp -= burn
			a.regen_mp(burn)
			a.popup("+%d MP" % burn, Color.LIGHT_SKY_BLUE, 10.0)
		if result.dmg > 0 and not dealt.has(a):
			dealt.append(a)
		if result.dmg == 0:
			Sound.play("no_damage")
			d.popup(tr("No damage"), Color.LIGHT_GRAY)
		else:
			Sound.play("crit" if result.crit else "hit")
			d.popup((tr("Crit! %d") if result.crit else "%d") % result.dmg,
				Color.ORANGE if result.crit else Color.WHITE, 0.0, result.crit)
		if result.dmg > 0:
			d.recoil(a.cell, result.crit)
		if result.crit or d.hp <= 0:
			battle.camera.shake(6.0 if result.crit else 4.0)
		# Its mount's Loyal, unless something switches it off (Inseparable). The fight
		# ends there (`mount_fell`: the mount's name, for the notice).
		if d.hp <= 0 and loyal(d):
			result["mount_fell"] = _loyal_save(d)
		elif d.hp <= 0:
			if unhorses(a, d):
				_unhorsed.append(d)
			_record_kill(a, d, result)
		elif saved_by != "":
			_note(d, Text.entry("Survived a lethal blow from {foe} at {map}, thanks to {skill}.",
				{"foe": foe_label(a), "map": map_title(), "skill": saved_by}))
		elif result.dmg > 0:
			_record_close_call(d, a)
	else:
		Sound.play("miss")
		d.popup(tr("Miss"), Color.LIGHT_GRAY)
		d.dodge(a.cell)
	# After the damage, so a sleep-inducing hit isn't undone by its own damage.
	# A status that takes counts as dealing damage, for EXP (status spells deal none).
	if result.hit and result.get("inflict", "") != "" and d.hp > 0:
		if inflict(d, result.inflict) and not dealt.has(a):
			dealt.append(a)


## Loyal (or Last Resort): the mount takes the fatal blow and falls; the rider stays,
## on foot, at 1 HP (at the level the campaign's "promotion" rule gives it: see
## Unit.class_changed). The biography tells which: the mount's devotion comes first.
## A unit it carried and can't any more is set down on the nearest free cell. Returns
## the mount's name (see mount_fell).
func _loyal_save(d: Unit) -> String:
	var old_class := d.unit_class
	var sacrificed: bool = not d.mount.get("skills", []).has("Loyal")
	var lost := d.dismount("", true)
	d.class_changed(old_class, false, true)
	d.hp = 1
	var args := {"mount": lost.name, "species": str(lost.species).to_lower(), "map": map_title()}
	if sacrificed:
		_note(d, Text.entry("Sacrificed {mount}, their {species}, at {map}.", args))
	else:
		_note(d, Text.entry("Lost {mount}, their {species}, at {map}.", args))
	if d.carrying and not d.can_carry():
		var land := battle.nearest_free_cell(d.carrying, d.cell)
		if land != Vector2i(-1, -1):
			release(d, land)
	d.queue_redraw()
	battle.refresh_threat()
	return lost.name


## A strike's mount fell under Loyal (its result's "mount_fell"): the notice for the
## player's units, a popup for the rest.
func mount_fell(d: Unit, result: Dictionary) -> void:
	if result.has("mount_fell"):
		await announce(d, tr("{mount} fell!").format({"mount": result.mount_fell}), Color.LIGHT_GRAY)


# --- Riderless mounts ---------------------------------------------------------

## Whether `a` killing `d` leaves `d`'s mount on the map (Unhorse; docs/mounts.md):
## not when they're Inseparable (Loyal comes first, in _apply_strike).
func unhorses(a: Unit, d: Unit) -> bool:
	return not d.mount.is_empty() and Skills.has(a, "Unhorse") and not Skills.has(d, "Inseparable")


## Whether `d`'s mount outlives it, however it falls: Free Spirit (the mount's) or
## Farewell (the rider's). Not when they're Inseparable, or under Loyal (which would
## take the blow instead).
func outlives_rider(d: Unit) -> bool:
	return not d.mount.is_empty() and (Skills.has(d, "Free Spirit") or Skills.has(d, "Farewell")) \
		and not Skills.has(d, "Inseparable") and not loyal(d)


## Whether `d`'s mount takes a fatal blow for it: the mount's Loyal, or the rider's
## Last Resort, unless something switches them off (Inseparable).
func loyal(d: Unit) -> bool:
	return not d.mount.is_empty() and (d.mount.get("skills", []).has("Loyal") and Skills.has(d, "Loyal")
		or Skills.has(d, "Last Resort"))


## Puts `record`, a mount whose rider fell, on `cell` for `team`: a riderless mount
## (Unit.from_mount), Spooked. Freed on its own side's phase, it waits for the next.
func free_mount(record: Dictionary, team: Unit.Team, cell: Vector2i) -> Unit:
	var steed := Unit.from_mount(record, team, cell)
	battle.units_root.add_child(steed)
	Statuses.inflict(steed, "Spooked")
	steed.has_acted = battle.phases.phase_side == team
	steed.popup(tr("Spooked"), Statuses.get_data("Spooked").color, 10.0)
	battle.refresh_threat()
	return steed


## Whether `u` may Soothe or Ride `steed`: a riderless mount that can't fight (a
## Steed), or one of a side that isn't hostile to `u`'s. Mounts don't approach mounts.
func can_approach(u: Unit, steed: Unit) -> bool:
	return u != steed and u.steed_record.is_empty() and not steed.steed_record.is_empty() \
		and (steed.weapon.is_empty() or not Factions.hostile(u.team, steed.team))


## Soothe: adjacent Spooked mounts of a side friendly to `u`'s (Tame takes the rest).
func soothe_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for o in battle.targets():
		if Statuses.is_spooked(o) and BattleMap.distance(u.cell, o.cell) == 1 and can_approach(u, o) \
				and Factions.friendly(u.team, o.team):
			result.append(o)
	return result


## Tame: adjacent creatures of a mount species (a Beast or Steed, not a transformed
## shapeshifter) of a side that isn't friendly to `u`'s, wild or riderless. Not bosses.
## Anyone but a creature Tames one that can't fight (a Steed); a Beast Tamer, Beasts
## too. See tame_targets for which are ready.
func tame_candidates(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if Classes.is_creature(u.unit_class):
		return result
	var tamer := Skills.has(u, "Beast Tamer")
	for o in battle.targets():
		if Classes.is_creature(o.unit_class) and Races.is_species(o.race) and not o.is_boss \
				and BattleMap.distance(u.cell, o.cell) == 1 and not Factions.friendly(u.team, o.team) \
				and (o.weapon.is_empty() or tamer):
			result.append(o)
	return result


## Tame: the candidates ready for it: a Steed always, a Beast once Spooked or worn down
## to half HP or less.
func tame_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for o in tame_candidates(u):
		if o.weapon.is_empty() or spooked_mount(o) or o.hp * 2 <= o.max_hp:
			result.append(o)
	return result


func spooked_mount(o: Unit) -> bool:
	return not o.steed_record.is_empty() and Statuses.is_spooked(o)


## Tame: `creature` calms down and joins `u`'s side as a mount (a wild one gets a record
## of its own, Mounts.from_creature): it can be ridden, earns mount EXP and goes to the
## stable. Like a recruit, it can act right away. A unit it carried is set down first.
func do_tame(u: Unit, creature: Unit) -> void:
	battle.map.clear_ranges()
	u.popup(tr("Tame"), Color.WHITE)
	u.face(creature.cell)
	await u.lunge(creature.cell)
	if creature.carrying:
		var land := battle.nearest_free_cell(creature.carrying, creature.cell)
		if land != Vector2i(-1, -1):
			release(creature, land)
	if creature.steed_record.is_empty():
		creature.steed_record = Mounts.from_creature(creature)
	# It leaves its post, as a recruit does (BattleEvents.recruit).
	for skill: String in creature.ai.get("temporary", []) + ["Dormant"]:
		creature.temporary_skills.erase(skill)
	creature.ai = AIProfiles.resolve({})
	creature.team = u.team
	Statuses.cure(creature, "Spooked")
	creature.has_acted = false
	creature.popup(tr("Tamed"), Color.PALE_GREEN)
	creature.queue_redraw()
	battle.refresh_threat()
	await get_tree().create_timer(0.3).timeout
	u.face_clear()


## Soothe: `steed` calms down, on its own side, and can act this phase.
func do_soothe(u: Unit, steed: Unit) -> void:
	battle.map.clear_ranges()
	u.popup(tr("Soothe"), Color.WHITE)
	u.face(steed.cell)
	await u.lunge(steed.cell)
	Statuses.cure(steed, "Spooked")
	steed.has_acted = false
	steed.popup(tr("Calmed"), Color.PALE_GREEN)
	steed.queue_redraw()
	battle.refresh_threat()
	await get_tree().create_timer(0.3).timeout
	u.face_clear()


## Ride: adjacent riderless mounts `u` may approach, from foot, whether it can ride them
## or not (see ride_problem).
func ride_candidates(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	if not u.mount.is_empty():
		return result
	for o in battle.targets():
		if can_approach(u, o) and BattleMap.distance(u.cell, o.cell) == 1:
			result.append(o)
	return result


## Why `u` can't ride `steed` (translated), or "": see Ranch.ride_problem. A carrier
## already carrying someone can't take on the mount's passenger.
func ride_problem(u: Unit, steed: Unit) -> String:
	if u.carrying and steed.carrying:
		return tr("Both carry someone")
	return Ranch.ride_problem(u, steed.steed_record)


## Ride: the candidates `u` can ride.
func ride_targets(u: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for o in ride_candidates(u):
		if ride_problem(u, o) == "":
			result.append(o)
	return result


## Ride: `u` gets on `steed` where it stands, as `pick` (one of Unit.mount_options;
## default the first), and carries whoever the mount carried. A player rider sends
## what the mount carried to the convoy (in a campaign: outside one there's none, and
## it's lost).
func do_ride(u: Unit, steed: Unit, pick := "") -> void:
	battle.map.clear_ranges()
	var record := steed.steed_record
	var passenger := steed.carrying
	if u.team == Unit.Team.PLAYER and Campaign.active:
		Campaign.convoy.append_array(steed.items)
	var cell := steed.cell
	steed.carrying = null
	steed.get_parent().remove_child(steed)
	steed.queue_free()
	u.popup(tr("Ride"), Color.WHITE)
	var path: Array[Vector2i] = [u.cell, cell]
	await u.move_along(path)
	var old_class := u.unit_class
	u.mount_up(record, pick)
	u.class_changed(old_class, false)
	if passenger:
		u.carrying = passenger
		passenger.carried_by = u
		passenger.cell = u.cell
	u.queue_redraw()
	battle.refresh_threat()
	await get_tree().create_timer(0.2).timeout


## A Spooked mount that reached the map's edge leaves it (EnemyAI): it's lost to its
## side. A unit it carried is set down first, as near as there's room.
func bolt(steed: Unit) -> void:
	if steed.carrying:
		var land := battle.nearest_free_cell(steed.carrying, steed.cell)
		if land != Vector2i(-1, -1):
			release(steed, land)
	steed.popup(tr("Fled"), Color.LIGHT_GRAY)
	await get_tree().create_timer(0.3).timeout
	var tw := steed.create_tween()
	tw.tween_property(steed, "modulate:a", 0.0, 0.3)
	await tw.finished
	if steed.carrying:
		# Nowhere to land: the passenger goes with it.
		steed.carrying.get_parent().remove_child(steed.carrying)
		steed.carrying.queue_free()
	steed.get_parent().remove_child(steed)
	steed.hp = 0  # gone: what still holds it (the AI phase's loop) skips it
	steed.queue_free()
	battle.refresh_threat()


## The map's name for biographies: "Border Village" for "Chapter 1: Border Village".
func map_title() -> String:
	var title: String = Levels.get_level(Levels.selected).name
	return title.get_slice(": ", 1) if title.contains(": ") else title


## How a biography names a foe: "Garret the Bandit" for generics (a Text entry): the
## records are where a generic's real name shows (see Unit.display_name).
func foe_label(u: Unit) -> Variant:
	return Text.entry("{name} the {title}", {"name": u.real_name(), "title": u.display_name()}) if u.generic else u.real_name()


## Adds a biography entry (a Text entry) for player units (enemies have no Biography page).
func _note(u: Unit, entry: Dictionary) -> void:
	if u.team == Unit.Team.PLAYER:
		u.biography.append(entry)


## Kill counts (unit and weapon) and kill biography moments: a boss (noting a
## critical finishing blow) or a unit's first kill.
func _record_kill(a: Unit, d: Unit, result: Dictionary) -> void:
	_killers[d.get_instance_id()] = a
	# The player's side takes the gold a defeated unit carried.
	if a.team == Unit.Team.PLAYER and d.gold > 0:
		battle.add_gold(d.gold, a)
		d.gold = 0
	if a.team == d.team:
		var text := "Struck down {foe}, an ally, while berserk at {map}." if Statuses.is_berserk(a) \
			else "Struck down {foe}, an ally gone berserk, at {map}."  # i18n
		_note(a, Text.entry(text, {"foe": foe_label(d), "map": map_title()}))
		return
	a.kills += 1
	for ally: String in _slain_by.get(d.get_instance_id(), []):
		if a.team == Unit.Team.PLAYER:
			_note(a, Text.entry("Avenged {ally} at {map}.", {"ally": ally, "map": map_title()}))
	if not result.get("spell", false) and not a.weapon.is_empty() and not Weapons.is_natural(a.weapon):
		var alone := not battle.units().any(func(o: Unit) -> bool:
			return o != a and o.team == a.team and BattleMap.distance(o.cell, a.cell) == 1)
		var weapon_name: String = a.weapon.name
		var earned := WeaponTraits.record_kill(a.weapon, a, d, result, alone)
		if earned != "":
			a.popup(tr("{weapon}: {trait}!").format({"weapon": weapon_name, "trait": tr(earned)}), Color.GOLD, 20.0)
			_note(a, Text.entry("Their {weapon} earned {trait} at {map}, after {kills} kills.",
				{"weapon": weapon_name, "trait": earned, "map": map_title(), "kills": WeaponTraits.KILLS_FOR_TRAIT}))
	if d.is_boss:
		var text := "Defeated {foe} with a critical hit at {map}." if result.crit else "Defeated {foe} at {map}."  # i18n
		_note(a, Text.entry(text, {"foe": foe_label(d), "map": map_title()}))
	elif a.kills == 1:
		_note(a, Text.entry("Felled their first foe, {foe}, at {map}.", {"foe": foe_label(d), "map": map_title()}))


## A player unit left at 10% HP or less (at least 1) by a hit: once per battle.
func _record_close_call(d: Unit, a: Unit) -> void:
	if d.team != Unit.Team.PLAYER or _close_calls.has(d) or d.hp > maxi(1, d.max_hp / 10):
		return
	_close_calls[d] = true
	_note(d, Text.entry("Barely survived {foe} at {map}, with {hp} HP left.",
		{"foe": foe_label(a), "map": map_title(), "hp": d.hp}))


## EXP for both sides of a one-on-one exchange, then deaths. `spell`: the attacker's,
## whose cost weighs its EXP (Experience.spell_factor).
func _finish_exchange(attacker: Unit, defender: Unit, dealt: Array[Unit], spell := {}) -> void:
	# The bars finish draining, then the numbers go.
	while battle.ui.combat_hud.visible and not battle.ui.combat_hud.settled():
		await get_tree().process_frame
	battle.ui.hide_combat()
	attacker.face_clear()
	defender.face_clear()
	defender.defended_this_phase = true
	# Work out EXP before dead units are freed.
	var awards: Array = []
	for pair in [[attacker, defender], [defender, attacker]]:
		var u: Unit = pair[0]
		var foe: Unit = pair[1]
		# No EXP for fighting a side that's no foe either way (your own, when Berserk).
		if gains_exp(u) and not Factions.friendly(u.team, foe.team) and u.hp > 0:
			var mount_exp := 0 if u.exp_mount().is_empty() \
				else Experience.mount_combat_exp(u.exp_mount(), foe, dealt.has(u), foe.hp <= 0)
			var amount := Experience.combat_exp(u, foe, dealt.has(u), foe.hp <= 0)
			if u == attacker and not spell.is_empty():
				amount = Experience.spell_exp(amount, spell)
				mount_exp = Experience.spell_exp(mount_exp, spell) if mount_exp > 0 else 0
			awards.append([u, amount, mount_exp])
	# After-combat skills, also decided before the dead are freed.
	var after := []
	for pair in [[attacker, defender], [defender, attacker]]:
		var u: Unit = pair[0]
		var foe: Unit = pair[1]
		if u.hp > 0:
			for effect in Skills.after_combat(u, foe, battle.map, u == attacker, foe.hp <= 0):
				after.append([u, foe, foe.cell, effect])
	# Syphon: MP for the damage its weapon dealt in the fight.
	var syphoned := {}
	for u: Unit in [attacker, defender]:
		var mp := mini(floori(weapon_damage.get(u, 0) * Skills.highest_float(u, "weapon_mp")), u.max_mp - u.mp)
		if u.hp > 0 and mp > 0:
			syphoned[u] = mp
	weapon_damage.clear()
	var involved: Array[Unit] = [attacker, defender]
	await _remove_dead_and_award(involved, awards)
	for u in syphoned:
		if is_instance_valid(u) and u.hp > 0:
			u.regen_mp(syphoned[u])
			u.popup("+%d MP" % syphoned[u], Color.LIGHT_SKY_BLUE)
	for entry in after:
		await _after_combat(entry[0], entry[1], entry[2], entry[3])


## Applies one after_combat skill effect (see Skills) for `u`, whose foe stood at
## `foe_cell`. Untyped units on purpose: either may have died and been freed, and
## a typed parameter rejects freed objects before the checks below run.
func _after_combat(u, foe, foe_cell: Vector2i, effect: Dictionary) -> void:
	if not is_instance_valid(u) or u.hp <= 0:
		return
	var shown := not Skills.is_hidden(effect.skill)
	match effect.effect:
		"heal":
			var amount := mini(ceili(u.max_hp * effect.value), u.max_hp - u.hp)
			if amount <= 0:
				return
			u.heal(amount)
			u.popup("+%d" % amount, Color.PALE_GREEN)
		"refresh":
			if u.refreshed:
				return
			u.refreshed = true
			u.refresh_pending = true
		"inflict":
			if not is_instance_valid(foe) or foe.hp <= 0:
				return
			inflict(foe, effect.value)
		"gain_status":
			inflict(u, effect.value)
		"damage_foe", "damage_near_foe":
			var victims: Array[Unit] = []
			if effect.effect == "damage_foe":
				if is_instance_valid(foe) and foe.hp > 0:
					victims.append(foe)
			else:
				for o in battle.targets():
					if Factions.hostile(u.team, o.team) and o != foe and BattleMap.distance(o.cell, foe_cell) <= 2:
						victims.append(o)
			if victims.is_empty():
				return
			for v in victims:
				var amount := mini(ceili(v.max_hp * effect.value), v.hp - 1)
				if amount > 0:
					v.take_damage(amount)
					v.popup("-%d" % amount, Color.MEDIUM_PURPLE)
	if shown:
		u.popup(effect.skill + "!", Color.GOLD, 10.0)
	await get_tree().create_timer(0.4).timeout


## Gives `u` a status (for `turns`; 0: its default), with a popup: its name, or
## "Immune". Returns whether it took.
func inflict(u: Unit, status: String, turns := 0) -> bool:
	var took := Statuses.inflict(u, status, turns)
	if took:
		Sound.play("status")
	u.popup(status if took else tr("Immune"), Statuses.get_data(status).color if took else Color.LIGHT_GRAY)
	return took


## Removes units killed outside a fight (e.g. by poison): no EXP for anyone. `how`
## starts their campaign biography's last line ("Succumbed to poison in ...").
## `spare_mounts`: what killed them harmed the rider alone (Statuses "spares_mount"),
## so their mounts stay, unless Inseparable.
func remove_dead(units: Array[Unit], how := "Fell", spare_mounts := false) -> void:
	await _remove_dead_and_award(units, [], how, spare_mounts)


## Notes that `u` fell (before it's freed). A player unit's death goes to
## Battle.campaign_deaths: how, where and to whom it fell ("killer": name, class and
## side, or empty for poison and drowning), and a snapshot of the unit as it fell,
## which the campaign brings back when its death rule lets fallen units return
## (Campaign.rule). Player units next to it saw it fall (a biography moment), but
## not one that struck it down (while berserk).
func _record_death(u: Unit, how: String) -> void:
	battle.fallen_names.append(u.unit_name)
	# An army unit lent to another side (Battle.lent) falls as one of the army.
	var lent: Dictionary = Levels.get_level(Levels.selected).get("lent", {}).get(u.unit_name, {}) \
		if battle.lent.has(u) else {}
	battle.lent.erase(u)
	if (u.team != Unit.Team.PLAYER or u.guest) and lent.is_empty():
		return
	var killer = _killers.get(u.get_instance_id())
	var killer_record := {}
	if is_instance_valid(killer):
		killer_record = {"name": killer.real_name(), "class": killer.own_class(), "team": Factions.key(killer.team),
			"title": killer.display_name() if killer.generic else ""}
		_slain_by.get_or_add(killer.get_instance_id(), []).append(u.unit_name)
	u.revert_form()
	battle.campaign_deaths.append({"name": u.unit_name, "turn": battle.turn, "how": how,
		"killer": killer_record, "cell": u.cell, "unit": SaveGame.unit_to_dict(u), "spared": lent.get("spared", false)})
	for o in battle.units():
		if o != u and o != killer and o.team == u.team and o.hp > 0 and BattleMap.distance(o.cell, u.cell) == 1:
			_note(o, Text.entry("Saw {ally} fall at {map}.", {"ally": u.display_name(), "map": map_title()}))


func _remove_dead_and_award(involved: Array[Unit], awards: Array, how := "Fell", spare_mounts := false) -> void:
	var drops := []  # [killer, item]
	for u in involved:
		if u.hp <= 0:
			# Unhorsed, or its mount outlives it: the rider falls on foot (so a death
			# rule that brings it back brings it back without the mount), and the
			# mount stays.
			var steed := {}
			if _unhorsed.has(u) or outlives_rider(u) \
					or spare_mounts and not u.mount.is_empty() and not Skills.has(u, "Inseparable"):
				_unhorsed.erase(u)
				var old_class := u.unit_class
				steed = u.dismount("", true)
				u.class_changed(old_class, false, true)
			_record_death(u, how)
			var killer = _killers.get(u.get_instance_id())
			if is_instance_valid(killer) and killer.team == Unit.Team.PLAYER and killer.hp > 0:
				for item: Dictionary in u.items:
					if item.get("drops", false):
						drops.append([killer, item])
			await battle.events.on_death(u)
			var cell := u.cell
			var carried := u.carrying
			var aboard := u.passengers.duplicate()
			var team := u.team
			await u.die()
			# The mount, and the unit its rider carried, which stays on it.
			if not steed.is_empty():
				var loose := free_mount(steed, team, cell)
				if carried:
					loose.carrying = carried
					carried.carried_by = loose
					carried.cell = cell
				carried = null
			# A fallen carrier's passenger is set down where it fell.
			if carried:
				carried.carried_by = null
				carried.set_cell(cell)
				carried.visible = true
			# A sunk ship's passengers make for the nearest free cell they can stand on.
			for p: Unit in aboard:
				p.carried_by = null
				var land := battle.nearest_free_cell(p, cell)
				if land == Vector2i(-1, -1):
					p.hp = 0
					_record_death(p, "Drowned")
					p.queue_free()
					continue
				p.set_cell(land)
				p.visible = true
			await battle.events.after_death()
	for award in awards:
		await gain_exp(award[0], award[1], award[2])
	for drop in drops:
		await _take_drop(drop[0], drop[1])


## Item drops: a foe's marked item (Unit "drops") goes to the player unit that
## defeated it, or the convoy (see _stow; outside a campaign, with no room, it's lost).
func _take_drop(u: Unit, item: Dictionary) -> void:
	item.erase("drops")
	Sound.play("item")
	var kept := u.items.size() < Unit.MAX_ITEMS and not (Factions.is_teal(u) and Campaign.active)
	var text := _stow(u, item, tr("Got {item}"))
	await announce(u, text, Color.GOLD if kept or Campaign.active else Color.LIGHT_GRAY, ClassIcon.for_item(item))
	await get_tree().create_timer(0.5).timeout


## Whether `u` still gets anything from EXP: its own levels, or its mount's (a
## level-20 rider's mount keeps learning).
## The player's units and green allies earn EXP (allies level up without the
## level-up window), if they still can (see earns_exp).
func gains_exp(u: Unit) -> bool:
	# Not on an event's @stage: nothing there is real.
	return (u.team == Unit.Team.PLAYER or u.team == Unit.Team.ALLY) and earns_exp(u) and not battle.events.staging()


## A riderless mount earns as a mount (Unit.exp_mount): its record levels, not the unit.
func earns_exp(u: Unit) -> bool:
	var m := u.exp_mount()
	return u.levels_up() or (not m.is_empty() and m.level < Mounts.level_cap())


## `mount_amount`: what its mount earns, worked out separately (see
## Experience.mount_combat_exp); -1 (non-combat EXP): `amount` times the species rate.
func gain_exp(u: Unit, amount: int, mount_amount := -1) -> void:
	var m := u.exp_mount()
	if mount_amount < 0 and not m.is_empty():
		mount_amount = roundi(amount * Mounts.species_data(m.species).exp_rate)
	amount = roundi(amount * Skills.exp_multiplier(u))
	var rider := u.levels_up()
	var mounted: bool = not m.is_empty() and m.level < Mounts.level_cap() and mount_amount > 0
	if not rider and not mounted:
		return
	if not rider:
		amount = 0
	# Player units get the EXP bar (filling up to each level-up), the mount's under it,
	# filling alongside; others a popup each.
	var bar := u.team == Unit.Team.PLAYER
	var mount_shown := mini(m.exp + mount_amount, Mounts.EXP_PER_LEVEL) if mounted else -1
	if bar:
		battle.ui.show_exp(u)
		await battle.ui.fill_exp(u.exp_points, mini(u.exp_points + amount, Experience.EXP_PER_LEVEL),
			m.exp if mounted else -1, mount_shown)
	else:
		if rider:
			u.popup(tr("+%d EXP") % amount, Color.AQUAMARINE)
		if mounted:
			u.popup(tr("{mount} +{exp} EXP").format({"mount": m.name, "exp": mount_amount}),
				BattleUI.MOUNT_EXP_TO, 10.0)
		await get_tree().create_timer(0.5).timeout
	if not rider:
		if bar:
			battle.ui.hide_exp()
		await _mount_exp(u, mount_amount if mounted else 0, bar)
		return
	u.exp_points += amount
	while u.exp_points >= Experience.EXP_PER_LEVEL and u.level < u.level_cap():
		u.exp_points -= Experience.EXP_PER_LEVEL
		var gains := Experience.roll_level_up(u)
		var before := {}
		for key in Experience.STATS:
			before[key] = u.get(Experience.STATS[key])
		Experience.apply_level_up(u, gains)
		Sound.play("level_up")
		if bar:
			battle.ui.hide_exp()
			await battle.ui.show_level_up(u, before, gains)
		else:
			u.popup(tr("Level %d!") % u.level, Color.AQUAMARINE, 10.0)
			await get_tree().create_timer(0.5).timeout
		for skill in u.skills_learned_at(u.level, u.total_level):
			await learn_skill(u, skill)
		for spell in u.spells_learned_at(u.level, u.total_level):
			await learn_spell(u, spell)
		# The rest of the EXP fills the new level's bar from empty.
		if bar and u.exp_points > 0 and u.level < u.level_cap():
			battle.ui.show_exp(u, 0, mount_shown)
			await battle.ui.fill_exp(0, mini(u.exp_points, Experience.EXP_PER_LEVEL))
	if u.level >= u.level_cap():
		u.exp_points = 0
	if bar:
		battle.ui.hide_exp()
	await _mount_exp(u, mount_amount if mounted else 0, bar)


## The mount's own EXP (already shown filling, see gain_exp) and level-ups, after the
## rider's: a level-up window like the rider's for player units (`bar`), else a popup.
## A riderless mount's unit takes on what its record gained.
func _mount_exp(u: Unit, amount: int, bar: bool) -> void:
	if amount <= 0:
		return
	var m := u.exp_mount()
	var level_ups := Mounts.gain_exp(m, amount)
	# The stats before each level-up, worked back from where they ended up.
	var befores := []
	var stats: Dictionary = m.stats.duplicate()
	for i in range(level_ups.size() - 1, -1, -1):
		for s: String in level_ups[i]:
			stats[s] -= level_ups[i][s]
		befores.push_front(stats.duplicate())
	var first_level: int = m.level - level_ups.size() + 1
	for i in level_ups.size():
		if not u.steed_record.is_empty():
			u.level = first_level + i
			for s: String in level_ups[i]:
				u.set(Experience.STATS[s], u.get(Experience.STATS[s]) + level_ups[i][s])
			u.hp += level_ups[i].get("hp", 0)
			u.mp += level_ups[i].get("mp", 0)
			u.queue_redraw()
		Sound.play("level_up")
		if bar:
			await battle.ui.show_mount_level_up(u, first_level + i, befores[i], level_ups[i])
		else:
			u.popup(tr("{mount} Lv {level}!").format({"mount": m.name, "level": first_level + i}),
				BattleUI.MOUNT_EXP_TO, 10.0)
			await get_tree().create_timer(0.5).timeout
	# The rest of its EXP fills the new level's bar from empty.
	if bar and not level_ups.is_empty() and m.exp > 0:
		battle.ui.show_exp(u, -1, 0)
		await battle.ui.fill_exp(u.exp_points, u.exp_points, 0, m.exp)
		battle.ui.hide_exp()


## Teaches `u` a skill for good (Unit.learned). With Skills.LEARNED_CAP already
## learned, a player unit picks one to forget, or not to learn the new one; an
## enemy doesn't learn it. Not one it has, or one that can't go with one it has
## (Skills.excluded). Returns whether it was learned.
func learn_skill(u: Unit, skill: String) -> bool:
	if Skills.has(u, skill) or Skills.excluded(u, skill):
		return false
	if u.learned.size() >= Skills.LEARNED_CAP:
		if u.team != Unit.Team.PLAYER:
			return false
		var options: Array[String] = []
		options.assign(u.learned)
		options.append("Don't learn")  # i18n
		var index: int = await battle.input.choose(options,
			tr("{unit}: learn {skill}? Forget:").format({"unit": u.display_name(), "skill": skill}))
		if index >= u.learned.size():
			return false
		u.popup(tr("Forgot {skill}").format({"skill": u.learned[index]}), Color.LIGHT_GRAY)
		u.learned.remove_at(index)
		await get_tree().create_timer(0.4).timeout
	u.learned.append(skill)
	if not Skills.is_hidden(skill):
		u.popup(tr("Learned {skill}").format({"skill": skill}), Color.GOLD)
		await get_tree().create_timer(0.6).timeout
	return true


## Teaches `u` a spell for good (level-up tables, spellbooks). Spells have no cap.
## Returns whether it was new.
func learn_spell(u: Unit, spell: String) -> bool:
	if u.spells.has(spell):
		return false
	u.spells.append(spell)
	u.popup(tr("Learned {skill}").format({"skill": spell}), Color.LIGHT_SKY_BLUE)
	await get_tree().create_timer(0.6).timeout
	return true
