# SRPG_Engine

A tactical RPG prototype in the style of the GBA Fire Emblem games, built with Godot 4.4 (GDScript).

## Running

Open the folder in Godot 4.4 and press F5. The game starts on a title screen: **Campaign** (pick a campaign, then Continue it, start a New Game or Restart it; a suspended chapter of it can be resumed there too; debug builds add **Chapter Select**, a new run from any chapter with everyone who has joined by then), **Level Select** (the test maps, each on its own), **Options**, **Credits** (from `data/credits.cfg`) and **Quit** (asks first). After a suspend, a **Resume** entry at the top picks the battle back up. In a battle, Z on an empty tile (or a unit that already acted) opens the map menu:

| Entry | What it does |
|---|---|
| Units | Sortable table of every unit (Left/Right: sort column, Z: go to unit, D: status) |
| Situation | The victory text and its progress, the defeat conditions, the turn, every side's units and the gold, beside the map as it stands with the cursor; Left/Right: Forces, each side's affiliation, Leader, units and stance, and who attacks whom ([docs/situation_screen.md](docs/situation_screen.md)) |
| Options | Game speed, fast-forward speed, text speed (Normal, Fast, Slow, Instant), danger zone at start, objective window, autocursor (each player phase starts on the Lord; off, the cursor goes back where it was at End Turn), auto-end turn, end turn warning, level-up window, auto save, turn rewinds, atmosphere (the map's light and depth effects), music and sound effects volume (saved to `user://settings.cfg`) |
| Rewind | Back to the start of any earlier player phase on this map (this turn's included), newest first; this turn is greyed out until something has happened in it. Uses per map come from Options (3 by default; 1, 5, unlimited or off); history and uses are kept in suspends |
| Suspend | Saves the battle to `user://suspend.save` and returns to the title screen (deleted when the map ends) |
| Restart | Restarts the map from turn 1 (asks first); in a campaign, or goes back to the prep screen with the army as it was before the chapter |
| Quit | Back to the level select, or to the Campaign menu in a campaign (asks first; on the Victory/Defeat screen, X also goes there) |
| End Turn | Ends the player phase. Always last, so Up from the top of the menu reaches it. Asks first if units haven't acted, unless the "End turn warning" option is off |

| Level | Shows off |
|---|---|
| River Crossing | Mixed army, magic, forts, Inspire, every enemy behavior preset |
| Coastal Raid | Movement types and ships: horse, flier, rogue, naga, a Corsair and a Galley to ferry troops, vs. climbing Brigands, a Harpy and galleys; the Swashbuckler boss holds an island fort |
| Desert Outpost | Sand, dunes, paths, houses, an oasis; horses vs. scouts in the desert |
| Frozen Pass | Snow, ice, hills, mountains, thickets, a waterfall; climbers, a swimmer and armor on ice |
| Castle Keep | Indoors: floor, carpet, walls, pillars, pits and fences; slow mounted units and a wall-walking Wraith |
| Ruined Fort | Breakable terrain: a cracked wall and fence, a locked door (the Scout opens it) and trunks to fell across the river. Skills: the Lord has Sol, the Warden boss Pavise and Vantage; a Power Ring and a Celerity Scroll |
| Great Valley | A 30x20 map: the camera scrolls with the cursor (and follows moving units), stopping at the map edges |
| Loyal Steeds | Mounts: a Loyal horse and pegasus on your side (the mount takes a fatal blow once), a Loyal enemy Lancer, and a level 20 rider whose level 1 horse still levels up |
| Tilting Yard | Riderless mounts: the Lord's Jousting Lance unhorses riders and the Squire can Tame and Ride their horses (Tamsin the Beastmaster can tame even the enemy's loose Warg), while an enemy Tilter has one too. Last Resort (the Knight, the Captain boss), Free Spirit (Gale, the enemy's Warg, which turns on anyone once loose), Farewell (a green Courier, an enemy Outrider), and Poisoned Swords on both sides, whose poison kills riders but not their mounts |
| Status Trials | Status effects: the Knight starts petrified (Restore or a Panacea), the Lord poisons with a Poisoned Sword and Envenom (not the Orc), the Witch casts Sleep, Silence, Bind and Berserk (try it on the packed Brigands, or Silence the Mender), and an enemy Poisoned Sword poisons you back (Antidote) |
| Royal Pursuit | The Royal Guard (demo campaign mechanic): escape east across the river while bandits hold the bridges. On turn 3 the Guard (yellow) arrives behind you and follows Rosalind without attacking; if one gets next to her she's caught and the map is lost, and none of them may fall. Block the bridges to hold them back. The danger zone shows where they could catch her |
| Three Armies | Factions: green militia guarding a village, purple mercenaries hunting the raiders (until Gorr buys them on turn 3; the Lord can talk Varga's band over to your side), and villagers to keep alive: defeat Gorr, and the Elder must not fall |
| Mastery Grounds | The new tier 2 classes at Lv 20 with their masteries: Flow and Crowd Pleaser (kills give buffs), Fury, Master at Arms (attack the boss Ironhide with an axe user and watch its forecast switch to the sword), Precision, Killing Machine and Coup de Grâce, Spellburn, Mana Thrift and Double Cast (Wizard), Encore (Performer), Muster and Hold the Line (cures the Vipers' poison), Exorcism on the Skeletons, Big Game on the riders, Mantlet and Bulwark, Blood Magic and Hex (Occultist). The Plunderer loots the village and chest next to it; the enemy Corsair loots the far village |
| Proving Field | The 2026-11 class batch: the Champion Lord (Veteran, Parry), Commando (Skirmish after a Javelin or bow attack; Quick Draw takes up the bow when the archers shoot it), Spellsword (Imbue after Spark or Ember, Flourish to cast and strike in one turn), Battlemage (Arcane Hide, Runeblow on the armoured boss Ironclad), Stalwart (Mana Plate, Arcane Aegis against the mages), Druid, Witch (flies; Hex and Hexcraft on the low-LCK Brigands), Merchant (Golden Arm with the army's 8000 gold, Bargain at the shop beside it), and the Lv 10 Skirmisher (Sally), Fencer (Riposte), Bruiser (Ram: Shove 2 tiles), Warder, Shaman (Attunement on its fort) and redrawn Sentry. Also the Phantom's Vault and Getaway (Lockpick the vault door and chest, moving on after each), the Hoplite's Phalanx, the Berserker's Frenzy and Rampage, the Warlock's Bloodwell and the Swordmaster's Way of the Sword |

## Sound

`data/sounds.cfg` names every music track and sound effect the game plays, each a file under `audio/` (`audio/music/`, `audio/effects/`). A sound whose file is missing plays nothing, so dropping a file in at the listed path (and letting the editor import it) is all it takes. There's no music yet. Most effects are recorded sounds from free packs (sources and licenses in `audio/CREDITS.md`); the rest (cancel, text, hit, spell, break) are still placeholders made by `tools/generate_sounds.gd`, a small retro synth: each effect is a recipe of voices (wave, pitch sweep, length, envelope) at the top of the script; edit one and run `godot --headless --path . --script res://tools/generate_sounds.gd -- hit` to remake it (effects with no recipe are left alone). Tracks loop unless the entry says `"loop": false`, an entry can set its own volume, and an effect can list several files to pick one at random each time (`miss` has three swings). `scripts/sound.gd` plays them: the battle switches tracks at each phase (`player_phase`, `enemy_phase`...; a map's `"music": {"enemy": "boss_theme"}` picks others), plays `victory` or `defeat` at the end, `title` on the title screen and its menus and `prep` on the prep screen. Effects cover the cursor and menus (confirm is `select` when it picks something on the map, `confirm` in menus, and `invalid` when there's nothing to pick there, like a tile out of reach), strikes (hit, crit, miss), deaths, spells, heals, statuses, breaking, items and gold, level-ups, phase starts and dialogue typing. Events can switch tracks with `@music <track>` (until the next phase; `@music stop` for silence) and play effects with `@sound <effect>`.

## UI

The look is "Gilded Night", aiming at an HD-2D feel (design and history: [docs/ui_theme.md](docs/ui_theme.md)): the map stays pixel art at 640x360 (16:9, an exact 2x, 3x, 4x or 6x at 720p, 1080p, 1440p and 4K; a window of another shape shows more map instead of bars) with 32 px tiles (for the 32x32 map sprites, [docs/map_sprites.md](docs/map_sprites.md)), while every screen draws on a `UiLayer`, a layer scaled by 0.5 so it's laid out in HD units (1280x720) and rendered at window resolution. HUD windows anchor to the screen's edges; full-screen menus are laid out in a 960x640 frame centered on it. Panels are navy with fine double gold lines and filigree corners (`GildedStyleBox`, drawn in code), names and headings are in Cinzel and text in EB Garamond (`fonts/`, OFL), menus mark the selected row with a gold band and a pulsing diamond, and windows ease in as they open. `scripts/ui_theme.gd` holds the palette, font sizes and the shared Theme (with label variations such as `NameLabel` and `CaptionLabel`). On the map, `Atmosphere` adds light and depth between the map and the UI: color grading, slow light shafts, a vignette, a very slight tilt-shift blur, a glow under the cursor and drifting motes. The Atmosphere option turns those effects and the window easing off.

## Portraits

Units roll and keep a portrait (or a roster names a preset), shown in dialogue, on the status screen and in the prep screens; races without portrait parts yet keep a placeholder (design: [docs/portraits.md](docs/portraits.md)). Portraits (112x98) are put together from parts drawn in `art/portraits/components/<slot>.ase` (one file per slot, a layer per variant, e.g. `Plumed Helm` or `Spiky:back`, in the key colors of `data/portraits.cfg`) and painted from color ramps (`data/portrait_ramps.cfg`, stretched to each role's shades): skin, each eye's iris and sclera, hair, two trims, gems, two cloths, two armor colors and a highlight. Drawn shadows darken whatever is under them within its own ramp, hats cut the hair with masks, and `data/portrait_rules.cfg` says who wears what and which parts clash, hide, restack or move others (a helm hides the ears, a jaw moves the mouth). A generic shows shaded generic eyes instead of the eyes and brows it keeps for when it's recruited. `godot --headless --path . --script res://tools/export_portraits.gd` exports the parts to `portraits/parts/`. The dev tool, `godot --path . res://tools/portrait_editor.tscn`, picks parts, ramps and offsets, randomizes by gender, previews generics, re-exports the art, and saves named characters' recipes to `data/portrait_presets.cfg` (or bakes a PNG).

## Map sprites

Units on the map are 32x32 animated sprites where their class has one (design: [docs/map_sprites.md](docs/map_sprites.md)); the rest are still placeholder tokens. Sprites are drawn in layers (Shadow, Cape, Legs, Torso, Arms, Weapon, Head, Other) on sheets in `art/map_sprites/*.ase`, in the key colors of `data/map_sprites.cfg`, which also says which cell of a sheet is which class. Each side repaints its faction colors from `data/map_sprite_ramps.cfg`, and each unit its own: skin, hair and each eye (`colors` in its roster, or rolled from its race's pools in `data/races.cfg`, with a 5% chance of odd eyes), its mount's fur, mane, eyes and hooves (the same way, from the species' pools) and its equipped weapon's shaft and edge (`data/weapons.cfg`). These are color names shared with the portraits, each with a ramp in both. The dev tool, `godot --path . res://tools/map_sprite_viewer.tscn`, shows every sprite animated and re-exports whenever the art changes: keep it open while drawing. L shows them in rolled colors (R rolls again, G picks the race). Each animation is a frame tag on the sheet: idle, selected (the player's unit under the cursor or picked to move, as in GBA Fire Emblem) and walking down, up and sideways (right is left mirrored). An animation a sprite hasn't drawn yet plays a data version, its pose moved by per-layer offsets (`data/map_sprites.cfg`); the viewer can bake that into the sheet as frames to draw over (backing the sheet up first). The ramp painter, `godot --path . res://tools/ramp_painter.tscn`, turns a draft drawn in any colors (`art/map_sprites/drafts/`) into key colors: paint its areas as roles and each role's colors map onto its shades, then copy the written `<draft>_keyed.ase` into a sheet. The ramp tool, `godot --path . res://tools/ramp_tool.tscn`, merges shades of a ramp with a live preview, then rewrites the sheet's pixels and palette and the data's keys and ramps (backing them up first). `godot --headless --path . --script res://tools/export_map_sprites.gd` exports to `map_sprites/`, and the game does it on startup when run from the editor.

## Campaign

Campaigns live in `data/campaigns/<id>/` (`campaign.cfg`: name, description, chapter order, starting gold; `chapters/`: one file per chapter; format in `scripts/chapters.gd`, state in `scripts/campaign.gd`). Title screen > Campaign lists each with how far its save has got, and offers **New Game**, or **Continue** and **Restart** for one with a save (`user://campaign_<id>.save`; a save from before there were several campaigns becomes the Border March's). **The Princess Is Out** is the demo campaign in progress (outline: [docs/demo_outline.md](docs/demo_outline.md)); chapter 1, Over the Wall, is built: sneak Rosalind out of the palace past dozing watchmen (yellow pursuers that wake when a unit lingers near them), and talk to Doran in the kitchen to bring the Copper Kettle Company over. Chapter 2, Honest Work, is built too: rout the bandits raiding a farmstead (save its houses from the thieves, and keep Farmer Hal alive) before the Royal Guard rides in on turn 8. And chapter 3, Market Day: a thief snatches Rosalind's tiara and runs for the town gate through a crowd that lets him slip past but blocks the company; beat him to the gate or cut him off. **The Border March** is five chapters played by one army:

| Chapter | Objective | Also introduces | Recruits |
|---|---|---|---|
| 1. Border Village | Rout | Villages to Visit; a Thief that burns them | Lord, Rider, Fighter, Archer, Cleric |
| 2. Hill Fort | Seize the throne | Chests (Lockpick opens them freely, others need a Small Key) | Scout |
| 3. The Bandit King | Defeat the boss | Boss on a hilltop fort | Pegasus |
| 4. The Siege | Defend the town hall 7 turns | Reinforcement waves; losing if an enemy reaches the tile | Guard, Mage |
| 5. Flight from the Keep | Escape (Lord through the gate) | Escape command; other units can leave early | Dancer |

- **Carried over:** levels, EXP, items, promotions and the army's gold. Survivors are healed between chapters.
- **Gold:** each chapter pays a reward when won (1000 for chapter 1, up to 3000); thieves and bosses carry gold (defeat them or Steal it), some villages and chests hold gold, and chapter 3 has a shop on the map. The prep screen's Shop stocks more from chapter 3 on.
- **Permadeath:** fallen units leave the army for good. They're kept in `Campaign.fallen` (with chapter and turn) for future mechanics, and "Fell in …" is added to their biography.
- **Defeat** retries the chapter with the army as it was before it.
- **Prep screen** before each chapter, laid out like GBA Fire Emblem's ([docs/prep_screen.md](docs/prep_screen.md)): the menu beside the objective and a minimap of the chapter (start, deploy cells, enemies, boss, chests), with gold, deployed, enemy and convoy counts. Pick Units (a grid of the army with map sprites; the Lord always deploys, the wounded are marked; closing it moves the picked units to the top, kept across chapters), Items (the same grid, each card showing how full its bag is; Z on a unit: Trade, Convoy, List (every item in the army and convoy by type, with who holds it; Z takes it, F finds by name) or Give All), Shop (Buy into the convoy, Sell from it, Repair any worn or broken weapon in the army or convoy for the price of the uses it restores; owned counts, who can use an item, gold after), Stable (assign, unassign and rename mounts; riders a mount refuses say why), Promote (Lv 15+, class-dependent stat bonus, level kept), Status, Check Map, Fight! Trade swaps items as in battle (Z picks one up, Z on the other side swaps it or, on the empty slot, hands it over) and warns when the receiver can't use a weapon
- **Check Map** opens the chapter's map before it starts, with the deploy cells outlined: look around as in battle (ranges, danger zone, marks, status, unit list, objective), and Z on a unit then Z on a deploy cell to move it there (swapping with whoever is on it). The layout is kept for the battle, for restarts and for retries after a defeat. Z on an empty tile: Fight! (start from the map), Units, Situation, Options, Back to Prep; X also goes back to prep
- **Biography** logs joining, promotion, seizing and falling, plus moments from play: a unit's first kill, defeating a boss (noting a critical finishing blow), barely surviving a hit (10% HP or less, once per battle) and being saved by Miracle.
- **Generic enemies** (roster `"generic": true`, all non-boss campaign enemies) get a random name by race and gender (`data/names.cfg`; races without their own lists use the default ones), which stays hidden: in play they show their title (roster name, affiliation title or class), and the real name only in records and the info cursor on their name (`Unit.display_name`, `Unit.name_blurb`).
- **Objectives** (`scripts/objectives.gd`) work on any level: `"objective": {"type": "rout" | "boss" | "seize" | "survive" | "defend" | "escape", ...}` (any type can add `"protect": [names]`, losing if one of them falls, `"caught_by": side`, losing if a unit of that side is ever next to the Lord, after its `caught` scene; the danger zone shows where they could catch it; and `"getaway": {"unit", "cells"}`, losing if that unit reaches one of the cells, outlined in red), plus `"objects"` (villages, chests) and `"reinforcements"` (enemies arriving on a given turn).

## Tests

Headless test suite, split by topic in `tests/test_*.gd` (shared helpers in `tests/test_base.gd`): `core` (combat, magic, items, trade), `ai`, `units` (movement, classes, races), `ui` (screens, suspend, options, rewind), `campaign` (including the prep screen and Check Map), `maps` (breakable terrain, the camera), `skills`, `events`, `mounts`, `statuses`, `factions`, `text` (translation groundwork), `economy`, `weapons`, `data` (the data files and the names they use for each other) and `sound` (track and effect names, phase music, volumes). Every method named `test_*` in a suite runs on a fresh battle; there's no list to update. Battles run 60x faster than normal in tests (`SPEED_BOOST` in `tests/run_tests.gd`, via `Battle.speed_boost`); tests that check the game speed itself set it back to 1. The whole suite takes about a minute.

```
GODOT=/path/to/godot tests/run_tests.sh            # everything
GODOT=/path/to/godot tests/run_tests.sh skills ui  # just these suites
```

Exits with code 0 when every test passes, 1 otherwise. The wrapper also fails if Godot printed any runtime script error, because Godot logs those and keeps running, so the GDScript runner can't see them. To run the suite directly: `godot --headless --path . --script res://tests/run_tests.gd [-- suite...]`.

## Translation

Not translated yet, but ready for it: player-facing text goes through `tr()` with the English text as its key, and `tools/extract_strings.gd` collects every key into a gettext template (`godot --headless --path . --script res://tools/extract_strings.gd` writes `locale/messages.pot`). Rules for writing text: `docs/translation.md`.

## Controls

| Key | Action |
|---|---|
| Arrow keys | Move cursor / menu selection |
| Z, Enter, Space | Confirm |
| X, Esc, Backspace | Cancel / go back |
| C | Toggle enemy danger zone |
| D | Status screen. Left/Right: page (Stats, Items, Skills, Mount for riders, Bio for your units), Up/Down: unit, Z: the unit it carries or is carried by, D: detail mode (highlight anything to see its description), X: back/close (the cursor stays on the unit flipped to) |
| A | Jump the cursor to the next unit that hasn't acted; on an enemy, to the next enemy |
| Q / E, mouse wheel, LT / RT | Zoom the map out / in (50%, 100%, 150%, 200%; also in Options) |
| Hold X (enemy phase) | Fast-forward at 4× speed |
| Z (level-up window) | Continue |
| Hover a unit | Show its move and attack range (either side) |
| Z on an enemy | Mark it: red overlay of its threat (Z again to unmark) |
| Z on an enemy or a hurt ally while moving a unit | Move to a cell it can attack/heal from (the last cell hovered if possible, else the nearest to it), then pick the weapon or spell with that unit targeted |

## Features

- Grid movement with terrain costs, player and enemy phases, Victory (rout) and Defeat (lord dies)
- Classes (see below): each decides a unit's weapon types, movement type and abilities
- Races (see below): per-unit, independent of class; can change movement, add effectiveness tags, weaknesses and resistances, and give regen or EXP perks
- FE-style combat: hit/crit with "two RN" true hit, weapon triangle (sword > axe > spear > sword), doubling, weapon weight and durability. A weapon that runs out of uses breaks but stays (as in Three Houses): still usable at half Mt, -30 Hit and no Crit until repaired, and labeled "broken" in menus
- During a fight (weapons, or a spell at one target), a window per fighter shows its name, weapon, an HP bar that drains as hits land, and its HIT, DMG and CRT, the player's side on the right as in GBA; the striker's window is lit (`scripts/combat_hud.gd`)
- Ranged weapons (bows, javelins, hatchets, knives); bows win the triangle at range. Staves are melee weapons outside the triangle
- Effectiveness levels, checked against a unit's tags (its class's move type plus its race's tags). **Effective** (×3 might, tagged "x3" in the forecast): bows vs fliers, Pike vs horses, Hammer vs heavy armor, Woodcutter vs ships, silver weapons vs spirits. **Weak** (×2 might or spell power, "x2"): whole weapon types and spell elements vs some races (see Races). **Resistant** (half damage, "1/2"): spirits vs non-silver weapons, and some races vs elements. Levels don't stack: the strongest one counts
- 5-slot inventories with weapon choice on attack. Items opens the inventory; picking an item opens its submenu, GBA-style, with only what applies: Equip (a weapon that isn't equipped; doesn't end the turn), Use (a consumable that would do something; ends the turn) and Discard (asks first; doesn't end the turn, but the move can't be taken back). Consumables (Potion: 3 uses, heals 15; Ether: 3 uses, restores 15 MP; Antidote: 3 uses, cures Poison; Panacea: 1 use, cures every status; Repair Kit: 2 uses, restores a chosen weapon to full uses). Units can carry weapons their class can't wield (marked `(x)`), but not equip them
- Trade with adjacent allies any number of times before acting (trading commits the move)
- Map overview (`scripts/minimap.gd`): the status screen's Map page (in battle) shows the whole map as it stands with the unit ringed, and the rewind menu previews the board at the start of each turn it offers
- Items and Trade in battle use the prep screen's look (`scripts/item_window.gd`): Items lists the unit's items with icons, uses and the equipped mark, and the highlighted one's numbers and description below (its commands, Equip/Use/Discard, open under the list); Trade shows both units' items side by side, keeps the held item outlined where it was and warns when the receiver can't use a weapon
- Shove (FE9-style): any unit that isn't mounted or a ship can push an adjacent ally (also not mounted or a ship) one tile away, onto walkable empty ground; ends the shover's turn. Centaurs can shove; Centaurs, Ents and Stoneborn can't be shoved
- Weapon traits (`scripts/weapon_traits.gd`): every weapon keeps a kill history (who it killed: foe tags and weapon types; how: crits, counters or its own attacks, at range, bosses; and its wielder's state: low HP, no ally adjacent, under a status). On its 50th kill it earns one trait, a skill granted while it's equipped, rolled with weights from that history (an armor-killer leans to Armorbane, a weapon of desperate last stands to Wrath or Vantage). New trait skills: the -bane family (+5 Atk against a kind of foe) and Far Shot. The trait stays with the weapon; the description shows kills toward it, and the wielder's biography notes it
- Mounts (design: [docs/mounts.md](docs/mounts.md), data: `data/mount_families.cfg`, `data/mount_species.cfg`, `data/mounts.cfg`): Horse, Pegasus (flying, female riders only), Drake (`drake` move type, land dragons: hills 2, mountains 4, sand 0.7, dunes 1, but as slow as a horse in forests, snow, water and indoors; reptile; axe users), and placeholders to tune: Thestral and Gryphon (flying; Hippogryph is a Gryphon that also counts as a horse), Elephant (moves as a horse, counts as heavy), Bear and Warg (the Beast family; Forester instead of Canto). Bears, Wargs, Gryphons and Hippogryphs carry the `beast` tag: weak to Fire, resistant to Ice. Families hold the defaults and species are variants that change only what they list (a Bear is a Beast with more STR and DEF and less AGI). Each family's `line` maps a weapon to the mounted class its riders become, and its rider rules say who may ride: refused or required tags (by default no heavy units, ships, spirits or horses such as Centaurs), tier (Gryphons, Elephants and Bears take promoted riders) and gender (Pegasi). Riding swaps the foot class's innate skills for the mounted class's; the family's own skills (Canto) come with the mount. While mounted, STR/INT/DEX/AGI/LCK/DEF are the rider's / 2 + the mount's, HP and MP stay the rider's, and MOV is the species'. Mounts have levels (cap 10), growths, EXP worked out on their own (the combat formula with the mount's level, counted double, against the foe's, times a species rate; non-combat EXP is the fixed amount times the rate), so a young mount under a veteran levels fast, with their own level-up popup; a level 20 rider's mount keeps earning EXP, a visible gender and skills; **Loyal** lets the mount take a fatal blow once (the rider survives on foot at 1 HP). Rosters give units a `"mount": {"species": ...}` (level defaults to half the rider's; `"class"` picks a promoted rider's mounted class). A unit promotes in whichever configuration it's in, along that tree; a promoted unit picks the other configuration's class the first time it mounts or dismounts in prep, for good (losing a mount in battle takes the first). In the campaign, mounts ride with their unit or wait in the stable
- Rescue/Drop (Thracia 776-style): mounted units and Centaurs can carry an adjacent ally off the map (not a mounted unit, ship, Centaur, Ent or Stoneborn) (carrier's DEX/AGI halved) and set it down on an adjacent tile later. Each action ends the carrier's turn, but a dropped ally that hasn't acted can still move, so mounted units can ferry others. Give and Take hand the carried ally to or from an adjacent carrier, and neither ends the turn; the carried ally can Trade with its carrier or a unit next to it. A fallen carrier's passenger is set down where it fell.
- EXP and level-ups with growth rates
- MP-based magic: Heal, Restore (cures statuses), Ember, Firestorm (area), Earth Spike (raises a mountain). New spells come from level-up tables (class or roster `"learn_spells": {level: spell}`) and spellbooks (item kind `"spellbook"`, casters only). Damage spells have an element (Fire, Earth...)
- Board/Unload: a unit next to an allied ship with room can Board it (ends the boarder's turn; a Galley holds 2). The ship can Unload passengers onto adjacent cells they can stand on without ending its own turn, and passengers that haven't acted can then move. A sunk ship's passengers are set down on the nearest free cell they can stand on
- Dance (Performer) refreshes an adjacent ally (Dancing another dancer is a Duet: every ally next to either one is refreshed, chaining through other adjacent dancers, but the dancers aren't); Inspire (Flagbearer) gives every adjacent ally +STR/DEF until the next player phase: +1, plus 1 more every 5 levels (+5 at Lv 20)
- Enemy AI that heals, picks weapons and casts spells
- Kill counts per unit and per weapon (shown in the weapon's description); spell kills count for the unit only
- Auto save (Options, on by default): the start of every player phase is saved, so the title screen can resume from there
- Map events: dialogue and cutscenes (design: [docs/events.md](docs/events.md)). Each map can have an `events/<map id>.txt` file written like a screenplay (`Lord: line`, `@move Bandit (10, 4)`, `@recruit Thief`...; full format in `scripts/event_script.gd`). Triggers: map start, the start of a turn's player or enemy phase, Talk (a unit menu command next to the named unit, which commits its move but not its turn; can recruit, and a recruit can act the turn it joins), before a fight involving a unit (boss quotes), a unit's death, a unit ending its move in an area (cells or rectangles, optionally one unit or side; a scene commits the move), a village visit (before its reward), and victory/defeat (before the end screen). Events run once (or `| repeat`), can depend on flags they set (`| if flag`), and are saved with suspends and rewinds. GBA-style dialogue box with two portrait slots (placeholders until there's art): Z advances, hold X to type faster, S skips the scene. The view stays inside the map: for a speaker on the last rows, the box goes to the top of the screen. Great Valley has sample events for every trigger (opening, enemy-phase message, recruiting the Wyrm by talking to it with Ember, boss quotes, a death quote, village text, an area near the General's fort, victory and defeat)
- Maps of any size: a camera (`scripts/battle_camera.gd`) shows a 20x11 window (and a quarter row) and scrolls, GBA-style, to keep the cursor (or a moving unit) 2 tiles from the screen edge, easing into long pans (a new phase, the next enemy) instead of jumping; panels go on the side of the screen away from the cursor. Maps that fit on one screen don't scroll, and sit in the middle of it. The view zooms (the Zoom option, stepped with Q/E) around the cursor; each level is rounded to keep a whole number of screen pixels per art pixel, so the art stays crisp at any window size
- Objective window (Options: Objective window): while browsing the map, the goal in a few words and the turn (on a rout, the foes left), in the top corner on the cursor's side (the unit card and terrain window take the other), or the bottom one when the cursor is near the top. Hidden while a unit moves
- Map markers (`scripts/map_markers.gd`), drawn over the unit tokens. About the player unit selected (or hovered while browsing): a red **!** on foes with a weapon or spell effective against it (x3 or x2), a gold **!** on foes that could crit it 20% or more with anything they carry (killer weapons, crit skills; each weapon is tried as if equipped), and a speech bubble on units it can Talk to, wherever they are. Always: a crown on bosses and a coin on foes carrying gold or something stealable
- Map readability: placeholder class icons on unit tokens and status screen portraits until there are sprites (a 7x7 pixel icon per role in `data/icons.cfg`, picked by each class's `icon`; dialogue portraits keep the initial), enemy danger zone (it updates once a unit has moved, while it still picks its action, so you can see how the move changes what enemies reach), per-enemy range view, unit ranges on hover (move blue, attack red, status spells yellow, healing green), a movement arrow that follows the cursor's trail, full unit stats screen
- Status effects (design: [docs/status_effects.md](docs/status_effects.md)), defined in `data/statuses.cfg`: an active status works like a skill internally (its effects use skill keys) but isn't listed with them: it shows as a colored dot on the unit, a "Status:" line in the info panel and a square on the status screen's Stats page (highlight it for what it does and the turns left), ticks at the start of its side's phase and counts down at the end of it (a duration is how many of the unit's own phases it lasts). Poison: 4-6 damage each phase start for 3 turns, never below 1 HP unless already at 1 (then it kills, no EXP); Poison Immunity blocks it. Silence (3): no spells or racial attacks. Sleep (2): can't move, act or counter; damage wakes it. Paralyse (1): can't move. Berserk (3): the AI plays its turn at the start of its phase, attacking the nearest unit it can reach on any side (no EXP for hitting its own side). Petrify (until cured, lingers between chapters): can't move, act or counter, DEF +10, Avoid 0. Asleep or petrified enemies drop out of the danger zone. Weapons and spells with `"inflict"` give a status on a hit (the forecast shows a Status row): Poisoned Sword (poisons), and the no-damage, no-counter status spells Silence, Sleep, Bind (Paralyse), Berserk and Stone (Petrify), which the enemy AI doesn't cast yet. Envenom skill: poisons the foe it attacked after combat. Cleared between chapters unless the status lingers. Events: `@status` / `@cure`
- Factions (design: [docs/factions.md](docs/factions.md)), in `scripts/factions.gd`: besides the player (blue) and enemy (red), levels can field allies (green, roster `"allies"`), a third army (purple, `"others"`) and neutrals (yellow, `"neutrals"`). Each AI side gets its own phase after yours (Enemy, Other, Neutral, then Ally last; sides with no units are skipped) and attacks whatever its side is hostile to: green fights red and purple, purple fights everyone, neutrals fight no one. A level's `"relations"` can override who's hostile to whom. You can move through green units; a rout means defeating every unit hostile to you. Turn events can name any phase (`== turn 2, ally ==`, or by color: `green`). Your units can Heal, Restore and Rescue green allies, who earn EXP and level up; attacking a neutral turns all neutrals hostile to you. Objectives can add `"protect": [names]`. Events: `@hostile`, `@peace` (two sides start or stop fighting) and `@side` (a unit changes sides)
- Gold (design: [docs/economy.md](docs/economy.md)): one purse for the army (`Campaign.gold`, starting at 1000; a battle works on its own copy, kept if the chapter is won). Income: a chapter's `"reward"`, villages and chests with `"gold"`, enemies carrying roster `"gold"` (defeat them, or Steal it), and selling at shops (half the value). Shops: the prep screen's Shop (buy into the convoy, sell from it; the chapter's `"shop"` stock, or a default one) and shop objects on maps (`{"type": "shop", "cell", "stock": [...]}`: a unit on one gets a Shop command to buy into or sell from its inventory; buying or selling ends its turn). Every item has a price (`data/economy.cfg`); a worn one is worth its uses left. The prep screen's Repair costs the price of the uses it restores. Funds show on the prep and Situation screens
- Configurable enemy behaviors (see below) and Fort tiles (DEF +2, AVO +20, heal 20% max HP at the start of the occupant's phase)
- Movement types (see below), shown as a small colored badge on each unit
- Skills (design: [docs/skills.md](docs/skills.md)), defined in `data/skills.cfg`. A unit has the skills of every source: personal (roster `"skills"`), class, race, learned, its equipped weapon and the non-weapon items it holds (rings). Learned skills come from level-up tables (class or roster `"learn": {level: skill}`) and scrolls, capped at 5: learning a sixth asks which to forget (or not to learn it; an unread scroll isn't used up). Skills can give stat bonuses, unit menu commands (Dance, Inspire), turn-start healing/MP, an EXP multiplier and immunities; racial traits (Human EXP bonus, Troll regeneration, Fairy MP, poison immunity) are race skills. The status screen's Skills page lists them with their source (skills marked hidden never show), and skill-boosted stats show in gold. Combat skills: battle modifiers with conditions (Wrath, Death Blow, Darting Blow, Steady Stance, the Breakers), strike-order rules (Vantage, Desperation, Quick Riposte, Wary Fighter, Dazzle, Close Counter) and procs that roll each strike and pop up their name (Luna, Sol, Coup de Grâce, Pavise, Aegis, Miracle). The forecast and the enemy AI include modifiers and rules but not procs. Also: after-combat effects (Lifetaker, Galeforce, Poison Strike, Savage Blow), turn-start healing (Renewal), movement (Pass, Pathfinder, Canto: move again with the MOV left after acting, not after Wait; then Wait, and X takes the Canto move back; after Talk or Trade, X at the menu starts it), auras (Charisma, Anathema, Fortify), adjacency conditions (Solo Fighter) and growth/EXP skills (Aptitude, Paragon). Class skills (see Classes): terrain movement (Forester, Climbing, Swimming), Steal (take a non-weapon item from an adjacent foe with lower AGI), Lockpick (chests and doors without a key), Canto on mounted classes, range bonuses (Bow Range +1, Spell Range +1), terrain Hit bonuses (Sea Legs, Ambush, Highlander), Prayer (adjacent allies heal 10% each turn), Footwork (Canto after Dancing), Warding (+5 magic defense)
- Gender (`Unit.gender`, "male", "female" or "none"): shown on the status screen's Bio page; rules can check it (e.g. mounts that only take some riders). Set with `"gender"` in a roster entry; units without one get a random gender. Saved with the unit
- Breakable tiles: **Break** picks a weapon that reaches a breakable tile, then the tile. It always hits for the unit's Attack (STR + Mt), with no counter, crit or EXP, and uses weapon durability. Works at range. Cracked Wall (20 HP) becomes floor, Cracked Fence (10 HP) becomes plain, and a Trunk (15 HP) becomes plain and falls into adjacent river/lake water as a Bridge of up to 3 tiles (away from the attacker if there's water that way, otherwise toward the first side with water). Hovering a breakable tile shows its remaining HP. Tile HP is kept when suspending
- Doors (20 HP): **Open Door** for an adjacent unit that could open a chest (Lockpick: freely, anyone else uses up a Small Key); otherwise they must be broken

## Classes

Set with `"class"` in a unit's roster entry (required); defined in `data/classes.cfg` (design: [docs/classes.md](docs/classes.md)). Stats stay per unit. Units promote in the campaign's prep screen from Lv 15, keeping their level.

The dev tool `godot --path . res://tools/database_editor.tscn` edits the class table and, in its Mounts tab, the mount families and their variants (a variant's empty fields show what it inherits, and a Result panel shows it as the game loads it): every field, checked as you type, saved without losing the files' comments. Species and families can be renamed everywhere too (rosters, sprites, saves). **Rename everywhere** renames a class in every data file that uses it (rosters, sprites, promotion bonuses, the translation template) and records it in `data/renames.cfg` so older saves still load; it then lists where code and docs still mention the old name. From the command line: `godot --headless --path . --script res://tools/rename_class.gd -- Old New` (`--dry-run` to preview).

Innate skills come with the class (a promoted class lists its own full set); Lv 10 skills are learned for good on reaching level 10 in the class (see Skills). Scouts, climbers and swimmers move as foot units with a terrain skill.

| Group | Class | Weapons | Move | Innate skills | Lv 10 | Promotes to (innate skills) |
|---|---|---|---|---|---|---|
| Foot | Swordsman | Sword | foot | | Speed +2 | Swordmaster (Sword; Crit +20; Lv 20 Flow) |
| | Footman | Spear | foot | | Open Ground | Hoplite (Spear; Impale), Gladiator (Spear, Axe; Climbing, Solo Fighter, Loot; Lv 20 Crowd Pleaser) |
| | Axeman | Axe | foot | | Strength +2 | Berserker (Axe; Climbing, Wrath, Loot; Lv 20 Fury), Huntsman |
| | Archer | Bow | foot | | Skill +4 | Marksman (Bow; Bow Range +1; Lv 20 Precision), Paviser (Bow, Sword, Spear; heavy; Bulwark) |
| Rogue | Rogue | Sword | foot | Steal, Lockpick | Evasion | Assassin (Sword, Bow; Forester, Steal, Lockpick, Killing Machine; Lv 20 Coup de Grâce), Phantom (Sword; Steal, Lockpick; Lv 20 Pathfinder) |
| | Corsair | Sword | foot | Swimming, Loot | Sea Legs | Swashbuckler (Sword, Axe; Swimming, Pass, Loot), Mariner (Sword, Spear; Swimming, Boarder, Loot; Lv 20 Harpoon) |
| | Brute | Axe | foot | Climbing, Loot | Highlander | Berserker, Gladiator |
| | Tracker | Bow | foot | Forester | Ambush | Huntsman (Bow, Axe; Forester, Brawn), Assassin |
| Armor | Guard | Spear | heavy | | Defense +2 | Juggernaut (Spear, Axe, Bow; Warding; Lv 20 Unstoppable), Vanguard (Spear, Sword, Axe; Triangle Adept; Lv 20 Master at Arms) |
| | Sentry | Bow | heavy | | Max HP +5 | Juggernaut, Paviser |
| Mage | Mage | Staff | foot | | Magic +2 | Sorcerer (Staff, Sword; Spell Range +1; Lv 20 Spellburn), Wizard (Staff; Mana Thrift; Lv 20 Double Cast) |
| | Monk | Staff | foot | | Max MP +5 | Chaplain (Staff, Spear; Exorcism; Lv 20 Prayer), Wizard |
| | Occultist | Staff | foot | Hex | Blood Magic | Sorcerer, Warlock (Staff; Hex; Lv 20 Martyrdom) |
| Horse | Gallant | Sword | horse | Canto | Dressage | Chevalier (Sword, Spear; Canto, Escort; Lv 20 Gallop), Spellknight, Sagittary (Sword, Bow; Canto, Far Shot; Lv 20 Longshot) |
| | Jouster | Spear | horse | Canto | Charge | Chevalier, Paladin (Spear, Staff; Canto, Shared Blessing; Lv 20 Holy Strike), Hussar |
| | Charger | Axe | horse | Canto | Battering | Cataphract (Axe, Spear; Canto, Brace; Lv 20 Barding; also counts as heavy), Ravager (Bow, Axe; Canto, Loot; Lv 20 Cutthroat), Harbinger (Axe, Staff; Canto, Dread; Lv 20 Lifetaker; also counts as heavy) |
| | Outrider | Bow | horse | Canto | Rough Rider | Hussar (Bow, Spear; Canto, Forced March; Lv 20 Full Tilt), Ravager, Sagittary |
| | Wayfarer | Staff | horse | Canto | Luck +4 | Spellknight (Staff, Sword; Canto, Syphon; Lv 20 Duality), Paladin, Harbinger |
| Pegasus | Flier | Spear | flying | Canto | Aloft | Whitewing (Spear, Sword; Canto, From Above; Lv 20 Skydance), Skysinger (Spear, Staff; Canto, Skysong; Lv 20 Heavenly Casting) |
| Drake | Drakerider | Axe | drake | Canto | Low Profile | Dragoon (Axe, Spear; Canto, Wyrmbane; Lv 20 Rend), Scaleknight (Sword, Axe; Canto, Ironscale; Lv 20 Tail Slam; also counts as heavy) |
| Camel | Pilgrim | Staff | camel | Canto | Mirage | Magus (Staff, Bow; Canto, Mana Flow; Lv 20 Mana Burn), Faris (Staff, Sword; Canto, Sacred Blade; Lv 20 Divine Protection) |
| Beast | Packrunner | Bow | foot | (Forester, from the mount) | Pack Hunter | Alpha (Bow, Axe; Pragmatist; Lv 20 Feast), Beastmaster (Spear, Bow) |
| Promoted riders only | Reaper (Thestral) | Axe | flying | Canto, Reap | Lv 20 Death's Toll | |
| | Stormer (Gryphon) | Sword, Axe | flying | Canto, Dogfighter | Lv 20 Raking Talons | |
| | Mahout (Elephant) | Bow | horse | | | |
| Ship | Galley | Bow | ship | (Board/Unload, holds 2) | | |
| Special | Performer | Sword | foot | Dance | Footwork | |
| | Flagbearer | Spear | foot | Inspire | Muster (Lv 20 Hold the Line) | |

Mounted classes are what a unit becomes on a mount (see Mounts): which one, and who may ride at all, is the mounts' data, not the classes'. On a horse, sword users ride as Gallants, spear users as Jousters, axe users as Chargers, bow users as Outriders, staff users as Wayfarers; on a pegasus, spear users as Fliers; on a drake, axe users as Drakeriders; on a warg, bow users as Packrunners. Promoted units pick among the promotions of what their tier 1 class would ride as, plus the promoted classes some lines give straight away by weapon: axes ride Thestrals (Reaper), swords Gryphons (Stormer), bows Elephants (Mahout) and Bears (Beastmaster). A roster's `"mounts"` can pair one unit differently. Special classes don't promote, mounted or not.

Spells are separate from classes: any unit with `"spells"` in its roster entry can cast them.

## Races

Set with `"race"` in a unit's roster entry (default Human); defined in `data/races.cfg`. Design and lore notes are in [docs/races.md](docs/races.md). Racial movement comes from body skills (Winged, Aquatic, Equine, Spirit, Wooden Body, Stone Body): the class (or the mount, when riding) and the unit's own skills each propose a movement type, and the highest wins: spirit > ship > horse/drake > flying > heavy > foot/aquatic, a skill winning ties with its class (`Races.MOVE_PRIORITY`). The class's tag stays either way (a Centaur Guard moves as a horse and is a target for both the Pike and the Hammer). Races also change stat caps and growth rates (following the stat tendencies in docs/races.md), and roll a unit's hidden gender from their ratio when the roster doesn't set it (Harpies 70% female; Ents and the Stoneborn have none).

| Race | Tags | Movement | Other | Can't take |
|---|---|---|---|---|
| Human | | | 1.1x EXP | |
| Orc | greenskin | | Poison immune | |
| Troll | | | Regenerates 10% HP per turn; poison immune | |
| Elf | fae | | | |
| Fairy | flying, fae | Winged: flying | Wellspring: recovers 15% of max MP per turn | |
| Naga | aquatic, reptile (Reptilian) | Aquatic: mermaid | | Mounted classes |
| Lizal | reptile (Reptilian) | Trail Crosser: Swimming and Climbing's ratios unless mounted | Poison immune | |
| Centaur | horse | Equine: horse; +1 MOV in foot classes | Can Rescue and Shove; can't be Rescued or Shoved | Flying classes |
| Minotaur | horse | | | Mounted classes |
| Harpy | flying | Winged: flying | | Heavy classes |
| Dragon | flying, reptile (Reptilian) | Winged: flying | Fire Breath (racial attack: fire, range 1-2, STR + 6 vs DEF, no MP; its own unit menu entry) | |
| Ent | wooden | Wooden Body: heavy | Can't be Rescued or Shoved | All but foot and heavy classes; the Rogue line |
| Stoneborn | heavy | Stone Body: heavy | Can't be Rescued or Shoved; poison immune | All but foot and heavy classes; the Rogue line |
| Skeleton | undead (Undead) | | Poison immune | |
| Ghost | undead (Undead), spirit | Spirit: spirit | Poison immune | |

| Tag | Weak to (x2) | Resists (1/2) |
|---|---|---|
| aquatic | spears, Lightning | Fire, Water |
| reptile | Ice | Fire |
| wooden | axes, Fire, Ice | Water, Earth |
| undead | silver weapons, Fire, Light | Dark |
| spirit | | weapons that aren't silver |

Only Fire and Earth spells exist so far.

## Terrain and movement types

A unit's class sets its movement type. Costs live in `data/terrain.cfg` (– = impassable). Costs can be fractional, and a unit can be placed by Shove, Drop or Unload only on a tile it could enter in one move (cost ≤ MOV).

A unit's body skills can propose another one, and the highest in the movement priority wins (see Races).

Movement types: **foot** (most units), **heavy** (armor), **horse**, **mermaid** (aquatic), **ship** (seafaring), **flying**, **spirit**. Terrain specialties are skills that multiply their own terrain's cost by a ratio (`terrain_ratios`), on top of whatever movement type the unit has: below 1 the tile gets cheaper, never under 1 MOV; above 1 (a penalty) it gets dearer; different skills' ratios multiply. **Forester** (forest x0.75, thicket x0.6: 1.5 and 6 on foot; scouts, and Beast mounts), **Climbing** (hill x0.5, mountain x4/7: 2 and 4 on foot; Brutes), **Swimming** (river/lake/sea x1/3, waterfall x0.3: 2 and 6 on foot; Corsairs); Berserkers keep Climbing, and the Lizal's Trail Crosser gives the same ratios unless mounted. A horse with Swimming pays a third of its 8 in a river. **Pathfinder** makes every enterable tile cost 1. Fliers and spirits get no terrain DEF/AVO. Fliers pay 1 MOV anywhere a tile doesn't list them, and spirits always pay 1 MOV, even through walls, abysses and fences.

| Terrain | DEF | AVO | foot | heavy | horse | mermaid | ship | flying |
|---|---|---|---|---|---|---|---|---|
| Plain `.` | | | 1 | 1 | 1 | 3 | 6 | 1 |
| Path `=` | | -20 | 0.7 | 0.7 | 0.7 | 1.5 | 5 | 1 |
| House `H` | | +15 | 1 | 1 | 1.2 | 1 | 10 | 1 |
| Fort `T` (heals 20%) | +3 | +25 | 1.5 | 1.5 | 1.5 | 1.5 | 1.5 | 1 |
| Sand `S` | | +5 | 1 | 1 | 1.5 | 2 | 5 | 1 |
| Dune `D` | | +15 | 1.5 | 1.5 | 3 | 2 | 4 | 1 |
| Forest `F` | +1 | +20 | 2 | 2 | 4 | 3 | 10 | 1 |
| Thicket `#` | +2 | +30 | 10 | 10 | 20 | 10 | 20 | 1 |
| Hedge `E` (not a forest to skills) | +3 | +30 | 8 | 8 | 16 | 8 | 20 | 1 |
| Hill `h` | +2 | +20 | 4 | 10 | 10 | 10 | 20 | 1 |
| Mountain `M` | +3 | +30 | 7 | 15 | 15 | 15 | 20 | 1 |
| River `~` / Lake `L` / Sea `W` | | +10 | 6 | 8 | 8 | 1 | 1 | 1 |
| Waterfall `v` | | +30 | 20 | 20 | 20 | 6 | 8 | 1 |
| Snow `*` | | +5 | 1 | 1 | 1.5 | 2 | 5 | 1 |
| Ice `i` | | -20 | 1.5 | 1 | 2 | 1 | 4 | 1 |
| Floor `_` / Carpet `c` | | | 1 | 1 | 1.5 | 3 | 10 | 1.5 |
| Wall `X` | | | – | – | – | – | – | – |
| Pillar `I` | | +20 | 2 | 2 | 2 | 2 | 20 | 1 |
| Abyss `O` / Fence `\|` | | | – | – | – | – | – | 1 |
| Cracked Fence `/` (10 HP) / Trunk `Y` (15 HP) | | | – | – | – | – | – | 1 |
| Cracked Wall `x` / Door `+` (20 HP) | | | – | – | – | – | – | – |
| Bridge `B` (water units pass under) | | | 1 | 1 | 1 | 1 | 1 | 1 |

## Enemy behaviors

Each enemy roster entry in a map (`data/levels/`, a campaign's `chapters/`) can have an `"ai"` dictionary: a preset, a preset plus overrides, or raw settings (all documented in `scripts/ai_profiles.gd`).

```gdscript
"ai": {"preset": "boss"}
"ai": {"preset": "coward", "priority": ["Cleric"]}
"ai": {"move": "hold", "wake": {"in_threat": true, "attacked": true, "group": "south"}}
```

| Setting | Options |
|---|---|
| `move` | `charge`, `in_range` (only moves to attack), `hold` (never moves), `guard` (stays within `guard_radius`), `goto` (heads for `destination`), `follow` (heads for the unit named `target`, default the player's Lord; moves even on a side with no foes) |
| `attack` | `false` = never starts fights |
| `wake` | `radius`, `in_threat`, `turn`, `attacked`, `group`: switches to `awake_move` for good once any is met. `radius` counts any unit not friendly to its side, so a neutral sentry notices the player. Waking fires `wake` events. A sleeping `caught_by` unit catches nobody, and the danger zone shows its wake radius |
| Targeting | Each attack lands in a tier (safe kill, priority, safe hit, risky kill, other; `tier_gap` points apart), plus weighted factors: `w_damage`, `w_taken`, `w_target`, `w_hit`, `w_tile`, `w_mp`. "Safe" means counters of at most `cheap_counter` of its HP. A strong enough attack can beat one a tier up |
| `priority` / `priority_tier` | Unit names to hunt (their own tier, or with `priority_tier: false` just a tie-breaker). Lords and `protect` units count `lord_weight` of a priority target |
| `avoid_lethal` | `true`: only takes an attack whose counter would kill it when it has no other |
| `retreat_below` / `retreat_until` / `retreat_to` / `retreat_attacks` | Retreat at low HP to a healer, a healing tile, or away from players |
| `talk` | `true`: walks up to a unit it has a Talk event with (named either way) and starts it, when it can get next to them this turn (Sir Hollow) |
| `breaks` | Default `true`: when moving, opens doors (if it could open a chest) and breaks breakable tiles that block a shorter way to its goal. A tile is weighed by the turns breaking it takes, so a very tough one (Ragefest's 999 HP doors) is never worth it |
| `breach` | `true`: a wall breaker. With no one to attack, it heads for the nearest breakable tile it can break (not a door) and breaks it, opening new ways in |
| `loot` | `true`: heads for the nearest intact village or chest, or closed door it can open, and loots or opens it |

Presets: `charger` (default), `ambusher`, `boss`, `turret`, `sentry`, `sleeper`, `reinforcement`, `coward`, `thief`, `pursuer` (follows the Lord, never attacks, breaks nothing: the Royal Guard).

## Layout

- `scenes/title.tscn`, `campaign_select.tscn`, `level_select.tscn`: the start screen and its Campaign and Level Select menus (`scripts/title_screen.gd`, `campaign_select.gd`, `level_select.gd`, all built on `menu_screen.gd` and its `menu_list.gd`; Credits is `credits_screen.gd`)
- `scenes/main.tscn`: the battle scene
- `data/`: the game's database: classes, races, weapons, items, spells, skills, statuses, mounts, terrain, AI presets, prices and the maps (format: [docs/data.md](docs/data.md)), read by `scripts/game_data.gd`
- `scripts/levels.gd`: levels (terrain layout + both rosters; the maps are in `data/levels/`)
- `events/`, `scripts/event_script.gd`, `battle_events.gd`, `dialogue_box.gd`: map event scripts, their parser, the battle part that runs them, and the dialogue box
- `scripts/battle.gd`: the battle scene root: shared state (`state`, `turn`, ...), unit queries and enemy threat. Its parts are child nodes reached as `battle.input`, `battle.actions`, `battle.phases` and `battle.events` (map events, see below):
  - `battle_input.gd`: player input, menus, targeting and forecasts, the info screens; it owns `battle_trade.gd` (the trade screen) and `battle_formation.gd` (Check Map)
  - `battle_actions.gd`: what units can do and doing it (shove, rescue, ships, break, combat, EXP...), shared by the player and the enemy AI
  - `battle_phases.gd`: player/enemy phases, reinforcements, game over, campaign and suspend flow
- `scripts/combat.gd`, `experience.gd`: formulas
- `scripts/classes.gd`, `races.gd`, `weapons.gd`, `items.gd`, `spells.gd`: data rules (their tables are in `data/`)
- `scripts/enemy_ai.gd`, `ai_profiles.gd`: enemy behavior and its settings/presets
- `scripts/battle_map.gd`, `unit.gd`, `map_markers.gd`, `cursor.gd`, `ui.gd`, `combat_hud.gd`, `atmosphere.gd`: map, units, the marks over them, HUD (and the fight's numbers) and the map's light and depth effects
- `scripts/ui_theme.gd`, `ui_layer.gd`, `gilded_style_box.gd`, `gilded_bar.gd`, `gilded_banner.gd`, `diamond_cursor.gd`: the UI's look (see UI above)
- `scripts/status_screen.gd`, `glossary.gd`: the GBA-style status screen and its detail-mode help text
- `scripts/unit_list.gd`, `options_screen.gd`: the Units and Options screens
- `scripts/save_game.gd`, `settings.gd`: suspend data (units saved generically; see `Unit.SAVE_SKIP`) and options
- `scripts/campaign.gd`, `chapters.gd`, `objectives.gd`, `prep_screen.gd` (+ `scenes/prep.tscn`): the campaign, its chapters, map objectives and the prep screen
