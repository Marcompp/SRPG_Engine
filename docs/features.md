# Features

Every feature the engine has, grouped by area. Each entry says what it does in a line or
two and points to where the details live. Built features only; partly built ones are
marked *(partial)*, and the last section lists what's designed but not built.

For numbers and tables (terrain costs, class lists, race tags, AI settings) see
[README.md](../README.md); for designs, the other files in `docs/`.

## Contents

1. [Core rules](#1-core-rules)
2. [Combat](#2-combat)
3. [Units: stats, growth and identity](#3-units-stats-growth-and-identity)
4. [Classes](#4-classes)
5. [Races](#5-races)
6. [Skills](#6-skills)
7. [Status effects](#7-status-effects)
8. [Weapons, items and magic](#8-weapons-items-and-magic)
9. [Mounts](#9-mounts)
10. [Movement and terrain](#10-movement-and-terrain)
11. [Unit commands](#11-unit-commands)
12. [Map objects](#12-map-objects)
13. [Factions](#13-factions)
14. [Enemy AI](#14-enemy-ai)
15. [Objectives](#15-objectives)
16. [Events: dialogue and cutscenes](#16-events-dialogue-and-cutscenes)
17. [Campaigns](#17-campaigns)
18. [Prep screen](#18-prep-screen)
19. [Economy](#19-economy)
20. [Death and the fallen](#20-death-and-the-fallen)
21. [Biography](#21-biography)
22. [Map readability](#22-map-readability)
23. [Screens and menus](#23-screens-and-menus)
24. [Saving, suspend and rewind](#24-saving-suspend-and-rewind)
25. [Options](#25-options)
26. [Controls and input QoL](#26-controls-and-input-qol)
27. [Presentation: look and game feel](#27-presentation-look-and-game-feel)
28. [Map sprites](#28-map-sprites)
29. [Portraits](#29-portraits)
30. [Sound](#30-sound)
31. [Translation](#31-translation)
32. [Data and modding](#32-data-and-modding)
33. [Dev tools](#33-dev-tools)
34. [Tests](#34-tests)
35. [Content](#35-content)
36. [Designed, not built yet](#36-designed-not-built-yet)

---

## 1. Core rules

- **Grid battles** with player and AI phases, one per side that has units (Player, Ally, Enemy, Other, Neutral).
- **Maps of any size**: a camera shows a 20x11 window and scrolls GBA-style to keep the cursor (or a moving unit) 2 tiles from the edge, easing into long pans; it never shows past the map's edges, and small maps sit centered without scrolling.
- **Map zoom**: 50%, 100%, 150%, 200%, rounded so every art pixel stays a whole number of screen pixels.
- **Lords**: a map is lost when a Lord falls. An army can have none (Ragefest's mercenaries): then
  nothing loses for a Lord, and its chapters keep to objectives that don't need one (no Seize,
  Escape or `caught_by`; `protect` names who must live).
- **Fort and Throne tiles** restore 20% of max HP and MP at the start of the occupant's phase; terrain gives DEF and Avoid.
- **Start-of-phase healing and poison** show one unit at a time: the camera goes to each (scrolling only when it's near the edge), with its popup, sound and HP bar.

## 2. Combat

- **FE-style hit/crit** with "two RN" true hit, doubling by attack speed, weapon weight.
- **Weapon triangle**: sword > axe > spear > sword; bows win it at range; staves sit outside it. Triangle Adept doubles it for both sides.
- **Ranged weapons**: bows, javelins, hatchets, knives; ranges set per weapon, extended by skills (Bow Range +1, Harpoon, Spell Range +1).
- **Range hit penalty**: a weapon strike (counters too) loses 15 Hit per tile beyond the weapon's minimum range (`combat.cfg` [range]): a Hatchet thrown at 2, a bow shot at 3. Spells don't pay it. It keeps 1-2 weapons honest, makes range 2 the bow's, and makes hitting from beyond a foe's reach a little less free.
- **Effectiveness levels**, checked against a unit's tags (move type + race + skills): Effective (x3, e.g. bows vs fliers, Pike vs horses, Hammer vs armor, Woodcutter vs ships, silver vs spirits), Weak (x2, races vs weapon types or elements), Resistant (half damage). The strongest level counts; they don't stack.
- **Forecast** shows both sides' numbers, effectiveness (x3, x2, 1/2), a Status row for inflicting weapons and spells, and switched weapons (Master at Arms). The forecast and AI include skill modifiers and strike-order rules, not procs.
- **Weapon choice on attack**; Z on an enemy while moving picks a cell to attack from and opens the weapon menu targeting it.
- **Durability**: a weapon at 0 uses breaks but stays, usable at half Mt (and Mys), -30 Hit, no Crit, labeled "broken", until repaired.
- **Kill counts** per unit and per weapon (spell kills count for the unit only).
- **Racial attacks**: e.g. the Dragon's Fire Breath (fire, range 1-2, STR + 6 vs DEF, no MP, its own menu entry). **Natural weapons** (Claw, Fang, Talon, Antler, Horn, Tusk) are innate weapons from a skill: no item slot, no uses, outside the triangle, listed after the items and in the Q/E cycle. Lizals, Trolls and Minotaurs have one, and so do riders of Drakes, Beasts, Gryphons and Elephants. **Transform** (Werewolf, Dragon): a command that makes the unit a Beast with its form's stats and weapon, costs the turn, and ends with the map.
- **Combat window** during a fight (GBA's numbers without the animation): a window per fighter with name, weapon, an HP bar that drains as hits land, and HIT, DMG and CRT; the player's side on the right, the striker's window lit.
- **Units face each other** for the exchange, and keep facing the way they last turned. Picking a target turns the unit toward it, and whoever is stolen from, danced for, healed or traded with turns back.
- **Hit feedback**: a "No damage" popup and sound, wall damage popping up over the wall.
- **Notices**: a centered box that holds the game until Z ("Cheap Sword broke!", "Got Potion", "Stole Ether", "Potion to convoy"), with the item's icon. For the player's own units only: other sides' news stays a popup over the unit. Item drops, chests, villages, steals and `@give` use it; the Notices option makes it close on its own, or turns it off (back to popups; the broken weapon then gets a big "<weapon> broke!").

## 3. Units: stats, growth and identity

- **Stats**: HP, MP, STR, INT, DEX, AGI, LCK, DEF, MOV; caps and growths come from class and race. MOV is the class's alone (mounted: the mount's; creatures: their species'), GBA-style: 5 on foot and 4 in heavy armour at tier 1, a point more at tier 2, 6 for thieves. A unit that moves more or less does it by a skill or race (Celerity, Equine, Wolf Form).
- **MP regen**: INT / 5 rounded up at the start of the unit's phase (INT 0 regains none), counting mounts and skill bonuses but not the weapon's Mys; skills and races add to it.
- **Growths over 100%**: one point per full 100%, plus a chance at one more from the rest.
- **Spell EXP** weighs the spell's base MP cost, x(MP + 4) / 8 and never below x1: damage spells and status spells (a status that takes counts as damage) on the combat formula, heals and cures 11.
- **EXP and level-ups** with growth rates; an FE-style EXP bar fills for player units; a level-up window pairs the stats (HP/MP, STR/INT, DEX/LCK, AGI/DEF) and reveals gains column by column, with sounds.
- **Promotion** from Lv 15 (the campaign can change it) in the prep screen, keeping the level (or not: see the campaign rules), with a class-dependent stat bonus.
- **Gender** (male, female, none): set in the roster or rolled from the race's ratio; shown on the Bio page; rules can check it (Pegasus riders).
- **Generic is the rule**: a roster unit that isn't the player's own (enemies, allies, others, neutrals, guests, reinforcements, event units) is generic unless it's a boss; the player's units and recruits are characters. `"generic": false` makes a character (Watchman Hobb, Captain Thorne, Old Moss), `"generic": true` a nameless boss or player unit. A data test fails when a map's events or objective look up a generic by name (`talk`, `@move`, `alive`, `protect`), or speak as one that's generic only by default.
- **Random names for generics** by race and gender (`data/names.cfg`); repeats are fine. A generic's name is only ever shown: the code knows it by a key no map or event can write (`~Kyle`), so a generic that rolls a character's name never sets off that character's events. A recruited one is keyed `Kyle#1` (`Kyle#2` for a second Kyle) and still shows as Kyle.
- **Nameless generics**: a generic shows its title everywhere in play (unit card, forecast, combat window, unit list, status screen, prompts): its roster `name` ("Bandit", "Lookout"), else its affiliation's title, else its class; a beast goes by its species. Its real name only shows in the records (biographies: "Garret the Lookout"; the fallen record's killer) and in the info cursor on its name on the status screen. Recruiting one makes it a named unit: real name and face, and a biography line with what it was known as ("Known as Lookout (Bandits) before joining.").
- **Affiliations** (`data/affiliations.cfg`): the setting's organizations (bandits, pirates, an army). A level names one per side (`"affiliations": {"enemy": "bandits"}`); a roster's `"affiliation"` overrides it. Each has a name, a title for its generics and a description, which the info cursor on a unit's name shows (a roster `"about"` replaces it with a curated line).
- **Colors per unit**: skin, hair and each eye (5% odd eyes), from the roster or rolled from race pools.
- **Guest units (teal)**: a map's `guests` fight on your side for that map only; never join the army, their deaths don't count, the unit card says "Guest". They're teal (map sprite, token, minimap, unit list), can't trade, and whatever they get (chests, villages, drops, steals, shops, forage) goes straight to the convoy; outside a campaign they keep it. Recruiting one makes it a regular unit.
- **Snapshots at a fall**: a falling player unit's state is recorded so a unit that comes back (retreat/wounded rules) keeps what it gained.

## 4. Classes

Design: [classes.md](classes.md). Data: `data/classes.cfg`.

- **Class decides** weapon types, movement type, innate skills, Lv 10 skill and Lv 20 mastery.
- **Groups**: foot (Swordsman, Footman, Axeman, Archer), rogue (Rogue, Corsair, Brute, Tracker, Skirmisher), armor (Guard, Sentry), magic (Mage, Monk, Occultist), special (Performer, Flagbearer), ships (Galley).
- **Tier 2** promotions with branching trees (Swordmaster, Hoplite, Gladiator, Berserker, Huntsman, Marksman, Paviser, Assassin, Phantom, Swashbuckler, Mariner, Juggernaut, Vanguard, Sorcerer, Wizard, Chaplain, Warlock).
- **Mounted classes** a unit becomes on a mount (Gallant, Jouster, Charger, Outrider, Wayfarer, Flier, Drakerider, Pilgrim, Packrunner and their promotions; Reaper, Stormer, Mahout for promoted riders only).
- **Lv 20 masteries** for every promoted and special class.
- **Class renames** recorded in `data/renames.cfg` so old saves still load.
- **Placeholder class icons** (7x7) on tokens of classes without a sprite.

## 5. Races

Design and lore: [races.md](races.md). Data: `data/races.cfg`.

- **Fifteen races**, independent of class: Human, Orc, Troll, Elf, Fairy, Naga, Lizal, Centaur, Minotaur, Harpy, Dragon, Ent, Stoneborn, Skeleton, Ghost.
- **Body skills** propose a movement type (Winged, Aquatic, Equine, Spirit, Wooden Body, Stone Body); the highest in the movement priority wins.
- **Tags** (aquatic, reptile, wooden, undead, spirit, fae, greenskin...) with weaknesses and resistances to weapon types and elements.
- **Racial traits as skills**: Human EXP bonus, Troll regeneration, Fairy Wellspring (MP regen), poison immunities, Trail Crosser (Lizal).
- **Stat caps, growths and gender ratios** by race.
- **Class limits** (Naga can't ride, Harpies can't be heavy, Ents and Stoneborn only foot/heavy...).
- **Rescue/Shove rules** by body (Centaurs can rescue and shove; Centaurs, Ents and Stoneborn can't be moved).

## 6. Skills

Design: [skills.md](skills.md). Data: `data/skills.cfg` (~120 skills); effect keys in `scripts/skills.gd`.

- **Sources**: personal, class, race, mount, learned (level tables and scrolls, max 5, choose one to forget), temporary (roster `"temporary"`, for one chapter), equipped weapon, held items (rings).
- **Effect kinds**: stat bonuses, battle modifiers with conditions, strike-order rules, procs (pop their name), after-combat effects, turn-start healing/MP, auras, movement, menu commands, immunities, EXP/growth, crit and spell modifiers, bonus actions.
- **Examples by kind**:
  - Modifiers: Wrath, Death Blow, Darting Blow, Steady Stance, the Breakers, Boarder, Bulwark, Solo Fighter
  - Strike order: Vantage, Desperation, Quick Riposte, Wary Fighter, Dazzle, Close Counter
  - Procs: Luna, Sol, Coup de Grâce, Pavise, Aegis, Mantlet, Miracle
  - Crit: Killing Machine, Precision, Spellburn, Fury
  - After combat: Lifetaker, Galeforce, Poison Strike, Envenom, Savage Blow, Flow, Crowd Pleaser
  - Movement: Canto, Pass, Pathfinder, Forester, Climbing, Swimming
  - Auras: Charisma, Anathema, Fortify, Prayer
  - Spells: Mana Thrift, Blood Magic, Hex, Double Cast, Spell Range +1
  - Commands: Dance, Inspire, Steal, Loot, Lockpick
  - Others: Master at Arms, Encore, Hold the Line, Muster, Exorcism, Unstoppable, Loyal, Aptitude, Paragon
- **Status screen** lists each skill with its source; skill-boosted stats show in gold; hidden skills never show.

## 7. Status effects

Design: [status_effects.md](status_effects.md). Data: `data/statuses.cfg`.

- **Ailments**: Poison (damage each phase, never below 1 HP unless at 1), Silence (no spells or racial attacks), Sleep (no move/act/counter, wakes on damage), Paralyse (no move), Berserk (AI-controlled, attacks anyone nearest), Spooked (riderless mounts: bolt or attack anyone, until Soothed), Petrify (until cured, lingers between chapters, DEF +10, Avoid 0).
- **Buffs** from skills: Flowing (+20 Avo), Crowd's Favor (stacks: +2 STR/AGI), Unbroken (immune to new statuses). Buffs end at the unit's next phase, stack, and survive cure-alls.
- **Sources**: inflicting weapons (Poisoned Sword), status spells (Silence, Sleep, Bind, Berserk, Stone), skills (Envenom), events (`@status`, `@cure`).
- **Cures**: Antidote, Panacea, Restore, Hold the Line; cleared between chapters unless lingering.
- **Shown** as a colored dot on the unit, a line in the info panel, and a square on the Stats page with turns left.

## 8. Weapons, items and magic

- **Weapons** (`data/weapons.cfg`): Cheap, Fine and Masterwork tiers, and Silver (anti-spirit) sidegrades; Lethal Sword, Poisoned Sword, Pike, Hammer, Woodcutter, Javelin, Hatchet, Hurlbat, Kunai, the knives, Quarterstaff.
- **Mys**: a weapon stat added to the wielder's INT while equipped (halved when broken). *(no weapon has it yet)*
- **Weapon traits**: each weapon records how it kills (foe tags, crits, counters, range, bosses, the wielder's state); at 50 kills it earns a trait skill rolled from that history (-bane family, Far Shot, Wrath, Vantage...). Noted in the wielder's biography.
- **Inventory**: 5 slots; units can carry weapons they can't wield (shown faded). In battle, Items shows the prep screen's item list (icons, uses, the equipped mark, the highlighted item's numbers below) with Equip, Use and Discard under it; Trade shows both units' items side by side and warns when the receiver can't use a weapon (`scripts/item_window.gd`).
- **Consumables**: Potion, Ether, Antidote, Panacea, Repair Kit, Small Key.
- **Scrolls** teach skills (Celerity Scroll, Vigor Scroll); **spellbooks** teach a caster a spell for good (Earth Spike Book, Stone Book); **rings** grant skills while held (Power Ring, Speed Ring).
- **MP-based magic** (`data/spells.cfg`): Heal, Restore, Ember, Firestorm (area), Earth Spike (raises a mountain), Silence, Sleep, Bind, Berserk, Stone. Damage spells have elements; any unit with `spells` in its roster can cast. Spells are also learned by level (class or roster `"learn_spells": {5: "Firestorm"}`, no cap) and from spellbooks.
- **Area spell cursor** skips invalid centers sensibly.

## 9. Mounts

Design: [mounts.md](mounts.md), roadmap: [mounts_roadmap.md](mounts_roadmap.md).

- **Families and species**: Horse, Pegasus, Drake, Camel, Thestral, Gryphon/Hippogryph, Elephant, Bear, Warg; species are variants of a family.
- **Horse breeds**: Rouncey (the plain horse), Cob, Destrier, Courser, Thoroughbred, Palfrey, Gelding, Mustang, plus Pony, Mule, Donkey, Zebra, Zorse and Zonkey; they differ only in stats and price.
- **Steeds' own HP and MP**: for a steed on the map without a rider (not shown anywhere yet); they never add to the rider's.
- **Rider rules** per family: refused/required tags, tier, gender.
- **Combined stats**: rider / 2 + mount for most stats; HP and MP stay the rider's; MOV is the species'.
- **Mounts are characters**: their own levels (cap 10), growths, EXP formula, their own EXP bar under the rider's and level-up window, gender, colors and skills.
- **Loyal**: the mount takes a fatal blow once; the rider survives on foot at 1 HP, and the fight ends there. **Last Resort** is the rider's version: it sacrifices the mount, and the biography says so.
- **Unhorse** (the Jousting Lance): a rider it kills falls alone, and the mount stays as a Spooked riderless unit (a Steed bolts for the map's edge, a Beast attacks anyone). **Free Spirit** (a mount's) and **Farewell** (a rider's) do the same for any death, unless Loyal or Inseparable applies. A rider killed by poison always leaves the mount, unless Inseparable. Any unit but a creature can **Soothe** a Spooked mount of a friendly side (it calms down on its own side, ready to act) or **Tame** a foe's or wild Steed (it joins the tamer's side and can act right away), and a unit on foot can **Ride** a Steed or a friendly mount, picking the class when there's a choice (greyed out, with the reason, when it can't). Riderless mounts earn mount EXP and level up on their own record. The player's riderless mounts go to the stable when the chapter is won, and anything they carry goes to the convoy (as it does when one is ridden). Beasts and Steeds can't Visit, Talk, Soothe or Tame. The Beastmaster's **Beast Tamer** Tames a foe's Beasts too: a Spooked one, or one worn down to half HP (greyed out until then).
- **Inseparable** (personal): the mount can't be taken off its rider in the stable, and Loyal and Last Resort don't work for it (they fall together).
- **Promotion paths** follow the configuration the unit is in; a promoted unit picks the other configuration's class the first time.
- **Stable** in the prep screen: assign, unassign, rename; refusals say why.
- **Chapters can give mounts**, optionally already ridden as a given class, and a given mount can teach its rider a skill.
- **Riding skills** (skill key `rides`) let a unit ride a family whatever its class, e.g. Pegasus Lover rides a pegasus as a Flier.

## 10. Movement and terrain

Costs: `data/terrain.cfg` (table in the README).

- **Movement types**: foot, heavy, horse, drake, camel, mermaid, ship, flying, spirit; fractional costs.
- **Terrain specialties** multiply their terrain's cost (Forester, Climbing, Swimming, Trail Crosser); Pathfinder makes everything cost 1.
- **Terrain**: plain, path, house, fort, sand, dune, forest, thicket, hedge, hill, mountain, river, lake, sea, waterfall, snow, ice, floor, carpet, wall, pillar, abyss, fence, bridge.
- **Fliers and spirits** get no terrain bonuses; spirits pass through walls.
- **Canto**: move again with MOV left after acting (X takes the Canto move back). After an action that keeps the turn (Talk, Trade, Unload), X at the menu goes straight to the Canto move.
- **Movement arrow** follows the cursor's trail.
- **Footstep sounds** per tile, by move type.

## 11. Unit commands

- **Attack**, **Magic**, **Items**, **Trade** (any number of times before acting; can reorder a unit's own items), **Convoy** (a Merchant and the units next to it, in a campaign; doesn't end the turn either), **Wait**.
- **Shove** (FE9-style): push an adjacent ally or foe one tile. Shoving a foe gives no EXP; shoving a neutral provokes it. Heavy armour is **Braced**: foes can't Shove it, allies still can. The AI shoves a foe when it can't damage anyone, picking the Shove that costs the foe the most ground (never one onto better ground); shoving into hazards waits on hazardous terrain.
- **Drag Back** (skill command; Beasts and Wargs): step back one tile from an adjacent ally, which follows into the vacated tile.
- **Rescue / Drop** (Thracia-style): mounted units and Centaurs carry an ally (carrier's DEX/AGI halved). **Give / Take** pass the carried unit to or from an adjacent carrier without ending the turn; the carried unit can Trade with its carrier or anyone next to it, and Z on the status screen switches between carrier and carried.
- **Board / Unload**: ships carry passengers (a Galley holds 2); a sunk ship's passengers are set ashore.
- **Dance** (Duet when dancing a dancer), **Inspire** (+STR/DEF to adjacent allies, scaling with level).
- **Steal** (an item from an adjacent foe with less AGI; its weapons, the equipped one too, only when the thief also has more INT), **Loot** (ruin a village for gold, open chests; the popup says what was taken, or an item lost to a full bag), **Visit**, **Open** chests and doors, **Break** tiles.
- **Talk** (events; can recruit): commits the move but keeps the turn, a recruit can act the turn it joins, and the two units face each other.
- **Seize**, **Escape**, **Shop** (map shops).
- **Racial attacks** (Fire Breath).
- **Bonus actions**: Encore and Double Cast bring back the menu once per turn; Flourish an attack after a spell (or a spell after an attack); Leverage an attack after a movement command. Commands are tagged by kind (`BattleActions.COMMAND_TAGS`: "movement" for Shove, Drag Back, Vault, Jump and the Rescue family) for skills like it.

## 12. Map objects

- **Villages** (visit for items/gold; thieves burn them; Loot ruins them).
- **Chests** (Lockpick, Loot or a Small Key).
- **Doors** (20 HP): open like a chest, or break.
- **Breakable tiles**: Cracked Wall, Cracked Fence, Trunk (falls into water as a bridge of up to 3 tiles). Break always hits for Attack, no counter, crit or EXP, uses durability; tile HP shows on hover.
- **Scenery units**: a unit with the Statue skill counts as a breakable tile (its name and HP show on hover; it blocks everyone; Break, spells and AI breakers hit it by tile rules, and it dies when broken). Untargetable and Unselectable on their own keep a unit from being targeted (but by Talk), or from being selected, inspected and listed.
- **Spells break tiles too**: damaging spells and racial attacks target breakable tiles from the Magic menu (after the units in reach), and area blasts damage every tile in them, foes or not; INT + power (STR for physical attacks), always hits, no counter, crit or EXP. Equinox halves a tile, rounded up. Status-only, healing and terraforming spells leave tiles alone.
- **Tile tags**: breakable terrain has effectiveness tags like a unit's (`tags` in `data/terrain.cfg`): fences, trunks and doors are wooden, so axes and fire do double and water and earth half, for weapons and spells alike.
- **Shops** on the map: a shop screen with the shopper's items always in view, weapons compared (C) with what it holds, limited stock and a keeper.
- **Ranches** on the map: unique steeds on the shop's screen, previewed in full or compared (C) with the unit's mount, ridden at once or sent to the stable.
- **Throne** tiles for Seize; **escape** cells.

## 13. Factions

Design: [factions.md](factions.md).

- **Five sides**: player (blue), ally (green), enemy (red), other (purple), neutral (yellow).
- **Default hostilities** (green fights red and purple; purple fights everyone; neutrals fight no one), overridable per level with `relations`.
- **Allies**: pass through, heal, restore and rescue them; they earn EXP.
- **Neutrals** turn hostile if attacked.
- **Events** change sides and hostilities (`@hostile`, `@peace`, `@side`, `@recruit`).

## 14. Enemy AI

Settings: `scripts/ai_profiles.gd`, presets in `data/ai_presets.cfg`.

- **Movement modes**: charge, in_range, hold, guard, goto, follow.
- **Wake conditions**: radius, in threat, turn, attacked, group (fires `wake` events). `wake_delay`: phases a woken unit spends waking up, not moving or catching anyone (pursuers: 1).
- **Targeting**: tiers (safe kill, priority, safe hit, risky kill, other) plus weighted factors (damage dealt and taken, who the target is, hit, tile, MP), all set per unit; counts whole rounds (doubling, brave weapons).
- **Retreat** at low HP to healers or healing tiles.
- **Breaks** doors and walls blocking a shorter way, with whichever weapon or spell hits that tile hardest (a weapon on ties, saving MP).
- **Spare**: names units it never starts a fight with.
- **Talk**: a unit with `talk` walks up to its Talk partner and starts the conversation (Sir Hollow).
- **Picks weapons, heals, casts damage spells, and casts status spells** (each status has an `ai_value`; skips immune or already-affected targets).
- **Presets**: charger, ambusher, boss, turret, sentry, sleeper, reinforcement, coward, thief, pursuer.
- **Reinforcements** arrive on set turns.

## 15. Objectives

`scripts/objectives.gd`.

- **Types**: rout, boss, seize, survive, defend (a tile), escape.
- **Add-ons**: `protect` (lose if one falls), `caught_by` (lose if a side ends next to the Leader, after a `caught` scene; danger zone shows the catch zone), `getaway` (lose if a unit reaches cells, outlined red).
- **Objective window** shows the goal and turn while browsing.
- **Objective screen** (map menu): victory and defeat conditions, turn, units left and gold, beside a minimap of the battle as it stands.

## 16. Events: dialogue and cutscenes

Design: [events.md](events.md); format in `scripts/event_script.gd`.

- **Screenplay-style scripts**, one file per map (`events/<map>.txt`).
- **Triggers**: start, turn (any phase or color), talk, battle (boss quotes), death, wake, area, visit, caught (a pursuer reached the Leader), victory, defeat.
- **Conditions**: flags (`if` / `unless`), once or `repeat`.
- **Commands**: say, `@narrate`, `@move`, `@spawn`, `@remove`, `@clear` (a side, a group or everyone; army units stay in the army and can come back), `@recruit`, `@give`, `@status`, `@cure`, `@hostile`, `@peace`, `@side`, `@face`, `@camera`, `@wait`, `@flag`, `@banner`, `@music`, `@sound`.
- **Dialogue box**: GBA-style, two portrait slots (placeholders), Z advances, hold X types faster, S skips the scene (the box shows the keys): the screen fades to black while the rest runs, and back once the camera and cursor are in place (a choice still shows).
- **Scene camera**: before a line or a command about a unit, the cursor goes to it and the view scrolls, only if needed, to show it clear of the box; for a unit on the map's last rows the box moves to the top of the screen. The cursor goes back after the scene.
- **Saved** with suspends and rewinds; parse errors name the line.

## 17. Campaigns

- **Several campaigns** in `data/campaigns/<id>/`, each with its own save; New Game, Continue and Restart on the title screen's Campaign menu.
- **Carried over**: levels, EXP, items, promotions, mounts, gold.
- **Defeat** retries the chapter from before it.
- **Campaign rules**: `death` = permadeath, retreat or wounded; stat caps uniform (Thracia, `uniform_cap`) or by class (GBA: foot promoted and special classes have their own, 20 to 30), with a `luck_cap` and an `mp_cap`; a stat above a new class's cap is held and comes back in a class with room; mounts' stat and level caps (`mount_cap`, `mount_level_cap`: Lv 10, or 20 when promotion resets levels); level caps, promotion levels (into tier 1, skipping to tier 2, into tier 2), how many promotions are offered (`promotion_branches`, the first of each class's ordered list) and which classes are never offered (`unavailable_classes`) and class skill levels per tier (trainee, tier 1, tier 2, special); `promotion` = keep the level, reset it on promotion (GBA), reset it on any class change, riding included (Awakening, from a `reclass_level`), or a level per class. EXP goes by an internal level that counts the tiers below (or every level a unit has had), and personal learn tables by total levels.
- **Chapter data**: objective, rewards, shop stock, deploy cells (some locked to a unit), guests, given mounts, events.
- **Restart** mid-battle from turn 1, or back to the prep screen.

## 18. Prep screen

Design: [prep_screen.md](prep_screen.md).

- **GBA-style menu** at 16:9: the objective with a minimap of the chapter (start, deploy cells, enemies, boss, chests) and counts for deployed, gold, enemies and convoy. Entries and commands that can't be used are greyed out and say why.
- **Unit grid** with map sprites under Pick Units (the Leader always deploys; resting units can't; closing it puts the picked units first, for later chapters too), Items, Trade, Status, Stable and Promote.
- **Items**: Trade (visual, warns when the receiver can't use a weapon), Convoy, List (every item in the army and convoy by type, with its holder and a name search) and Give All.
- **Shop** with Buy (for the convoy or a unit; C compares a weapon with a user's, Q/E for the next), Sell (from the convoy or any unit) and Repair tabs, owned counts, who can use an item, the gold after, limited stock and a keeper; **Stable**, **Promote**, **Status**, **Info** key, **Fight!** Every action reports what happened.
- **Check Map**: browse the map with all battle tools, and swap units between deploy cells; the layout holds for the battle, restarts and retries.

## 19. Economy

Design: [economy.md](economy.md). Prices: `data/economy.cfg`.

- **One purse** for the army; a battle works on a copy kept only on victory.
- **Income**: chapter rewards, villages, chests, enemy gold (defeat or Steal), Loot, selling at half value.
- **Item drops**: roster `"drops": [item names]` marks items a unit carries (green, "Drops" on its status screen); a player unit that defeats it gets them (the convoy when its bag is full). Other deaths lose them; a stolen one is no longer marked.
- **Shops**: prep screen and map shops, with limited stock (sold out stays sold out) and keepers; worn items are worth their uses left.
- **Ranches**: prep screen and map ranches selling unique steeds, set by hand or rolled from per-shop criteria, with keepers and "who rides it?" before paying (docs/economy.md).
- **Repair** costs the price of the uses restored.

## 20. Death and the fallen

Design: [permadeath.md](permadeath.md).

- **Rules**: permadeath (leaves the army), retreat (back next chapter), wounded (sits out the next chapter).
- **Fallen record** (`Campaign.fallen`): the unit's full record, chapter, turn, how it died, killer, cell.
- **Death causes**: fell, succumbed to poison, drowned (sunk ship).
- **Death quotes** through `death` events.

## 21. Biography

- **Logged moments**: joining, promotion, seizing, falling/retreating, first kill, defeating a boss (with a crit finish noted), barely surviving, saved by Miracle, weapon traits, Avenged {ally}, Saw {ally} fall.
- **Priorities**: when the Bio page is full, the least notable (then oldest) moments are hidden, with a "+N less notable moments" line.

## 22. Map readability

- **Danger zone** (C), updated after moving but before acting; asleep or petrified enemies drop out; sleepers show their wake radius.
- **Per-enemy marks**: Z on an enemy overlays its threat.
- **Hover ranges**: move (blue), attack (red), status spells (yellow), healing (green); cells with friendly units show blue.
- **Action ranges**, as in GBA FE: in the unit menu, Attack and Break show the weapons' reach from where the unit stands, Magic its spells', a racial attack its own; the weapon and spell lists show the highlighted one's; while picking a target the reach stays, the target shaded on top.
- **Map markers**: red ! (foe effective against you), gold ! (foe can crit you 20%+), green ! (you're effective against it), speech bubble (can Talk), crown (boss), coin (carries gold or stealables).
- **Status dots** on units; tile HP on hover.

## 23. Screens and menus

- **Title screen**: Campaign, Level Select (the test maps), Options, Credits, Quit, and Resume after a suspend.
- **Map menu**: Units, Objective, Options, Rewind, Suspend, Restart, Quit, End Turn. Menus grey out entries that can't be picked.
- **Units list**: sortable table, jump to a unit, open its status.
- **Status screen** (GBA-style): Stats (bars as long as each cap that show combat changes and run on past the cap for stats over it, combat numbers, a dynamic second column), Items (with weapon types and triangle), Skills (with sources), Mount, Bio, and in battle Map (the whole map as it stands, the unit ringed). **Detail mode** (D) navigates spatially and explains anything highlighted (`scripts/glossary.gd`).
- **Info panels**: unit card, terrain window, forecast.
- **Minimap** (`scripts/minimap.gd`) of a level's setup, a battle in progress or a rewind snapshot, with a legend: in the prep screen, the Objective screen, the status screen and Rewind.
- **Victory/Defeat** screens.

## 24. Saving, suspend and rewind

- **Suspend** saves the battle and returns to the title screen.
- **Auto save** at the start of every player phase.
- **Turn rewind** to the start of any earlier player phase (uses per map from Options). The menu previews each turn's board; the current turn is greyed out until something has happened in it.
- **Campaign saves** per campaign; old saves migrate (single-campaign save, class/species renames).

## 25. Options

Tabs (Game, Map, Display, Sound), flipped with Q/E; saved to `user://settings.cfg`.

- Game speed, fast-forward speed, text speed, danger zone at start, objective window, autocursor, auto-end turn, end turn warning, HP bars (when hurt, always, off), level-up window, notices (wait for Z, auto, off), auto save, turn rewinds, zoom, atmosphere, music volume, effects volume.

## 26. Controls and input QoL

- Keyboard, mouse (click to select, hover for ranges, wheel to zoom) and gamepad triggers for zoom.
- **A** jumps to the next unit that hasn't acted (or the next of that faction).
- **Hold X** fast-forwards AI phases.
- Closing info screens leaves the cursor on the unit shown.
- Clicking a grayed-out unit acts like clicking the terrain; Z on a unit that acted opens the map menu.
- End Turn is always last in the map menu, reachable with Up.

## 27. Presentation: look and game feel

Design: [ui_theme.md](ui_theme.md).

- **"Gilded Night" theme**: navy panels with gold double lines and filigree, Cinzel and EB Garamond, gold selection band with a pulsing diamond, windows that ease in.
- **640x360 pixel map** under an HD UI layer (1280x720 units), exact scaling at common resolutions.
- **Atmosphere**: color grading, light shafts, vignette, subtle tilt-shift, cursor glow, motes drifting over the map (they scroll with it).
- **Game feel**: popups that stay on screen, HP bars drain, hits flash and knock back, misses sidestep, crit wind-ups and screen shake, death blinks, settling damage pop-ups, idle bobbing, gliding cursor, range light wave, pop-ups sharp at any zoom.

## 28. Map sprites

Design: [map_sprites.md](map_sprites.md).

- **32x32 animated sprites** in layers (Shadow, Cape, Legs, Torso, Arms, Weapon, Head, Other): idle, selected, walking in four directions. *(partial: idle drawn for tier 1, special, tier 2; mounted and other animations to come)*
- **Recolored per unit**: faction colors, skin, hair, eyes, mount colors, the equipped weapon's colors.
- **Variants** by weapon type, unarmed and gender.
- **Data-driven fallback animations** for frames not yet drawn.
- **Riderless steeds** (`steeds` sheet), one per mount family (a species can get its own), shown in the Stable in the mount's colors.

## 29. Portraits

Design: [portraits.md](portraits.md). *(prototype; not shown in game yet)*

- 96x80 portraits assembled from layered parts and painted from color ramps, with hair shadows and part offsets; presets for named characters.

## 30. Sound

- **Music and effects** by name in `data/sounds.cfg`; a missing file plays nothing.
- **Phase music**, per-map overrides, victory/defeat/title/prep tracks.
- **Effects** for cursor, menus, strikes, crits, misses, no damage, deaths, spells, heals, statuses, breaking, items, gold, EXP and level-ups, phases, typing, footsteps.
- **Random variants** per effect; per-entry volume and looping.
- Mostly recorded sounds (`audio/CREDITS.md`) plus placeholder synth effects. *(partial: no music yet)*

## 31. Translation

Rules: [translation.md](translation.md).

- Player-facing text goes through `tr()` with the English text as the key; dialogue is translated when shown.
- `tools/extract_strings.gd` writes `locale/messages.pot`. *(no translations yet)*

## 32. Data and modding

Format: [data.md](data.md).

- **Everything in `data/*.cfg`**: classes, class stats, promotion bonuses, races, skills, statuses, weapons, weapon traits, items, spells, terrain, AI presets, mounts, prices, names, icons, sounds, sprites, portraits, combat constants.
- **Levels and chapters** as data files with ASCII layouts, rosters, objectives, objects and reinforcements.
- **Renames** (`data/renames.cfg`) keep old saves loading.

## 33. Dev tools

All run from Godot (`godot --path . res://tools/<tool>.tscn`, or `--headless --script` for scripts).

- **Database editor**: classes and mounts, validated as you type, comment-preserving saves, rename everywhere.
- **rename_class.gd**: rename a class across the data from the command line.
- **Map sprite viewer**: every sprite animated, live re-export, rolled colors, bake data animations into the sheet.
- **Ramp painter**: turn a draft into key colors. **Ramp tool**: merge shades with a live preview.
- **Portrait editor**: pick parts, ramps and offsets; save presets; bake PNGs.
- **Exporters** for map sprites and portraits; **generate_sounds.gd** synth; **extract_strings.gd**.
- **Level select** lists every test map; Check Map previews chapters.

## 34. Tests

- Headless suite (`tests/run_tests.sh`), split by topic: core, ai, units, ui, campaign, maps, skills, events, mounts, statuses, factions, text, economy, weapons, data, database, sound, map sprites, portraits.
- Battles run 60x faster in tests; the wrapper fails on any runtime script error.

## 35. Content

- **Campaigns**:
  - *The Princess Is Out* (demo, 10 chapters, wounded rule): Over the Wall, Honest Work, Market Day, The Ferry, The Haunted Manor, The Tourney, Wings, The Wandering Lights, The Kidnapping, The Sea. Outline: [demo_outline.md](demo_outline.md).
  - *The Border March* (5 chapters, the tests' campaign): Border Village, Hill Fort, The Bandit King, The Siege, Flight from the Keep.
- **Test maps**: River Crossing, Coastal Raid, Desert Outpost, Frozen Pass, Castle Keep, Ruined Fort, Great Valley, Loyal Steeds, Tilting Yard, Status Trials, Three Armies, Royal Pursuit, Mastery Grounds, Proving Field, Unarmed Parade, Wild Trials.

## 36. Designed, not built yet

From the docs and [todo.md](../todo.md):

- **Necromancy**: graves, Raise, `@raise`, raised allies, lingering ghosts, a Memorial page ([permadeath.md](permadeath.md)).
- **Biography effects** on gameplay (e.g. a unit that keeps narrowly surviving learns Miracle).
- **Weapon forging and enchanting.**
- **Transforming** skills and commands.
- **More classes**: the rest of [future_class_ideas.txt](../future_class_ideas.txt).
- **Map-changing spells** (freezing water, burning tiles, earth walls).
- **Skipping single lines** of dialogue (S skips a whole scene; holding X types faster).
- **FE4/5-style map and battle animations**; 2D-HD art per campaign.
- **Campaign database editor** for all data; more per-campaign rules as campaigns need them.
