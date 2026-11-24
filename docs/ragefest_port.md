# Ragefest port (plan)

Ragefest is a two-chapter FE7 hack the user made in 2017 for a Ragefest
contest. It's being ported as a campaign to test the engine: every beat it needs
should be expressible with real features, not workarounds. The event features
it led to are designed in docs/events.md ("Event system v2"). The port comes
after those are built.

Decided: faithful in story beats, maps, triggers and dialogue. FE7 classes and
items map to the engine's own. The campaign is committed as
`data/campaigns/ragefest`; the ROM and extracted files stay in `gitignore/`. The
arena and the player-named mercenary company are dropped.

## Status (2026-10-29)

Both chapters are in: `data/campaigns/ragefest/chapters/ragefest_1.cfg` and
`ragefest_2.cfg` (map, rosters, waves) and `events/ragefest_1.txt` and `ragefest_2.txt`
(the hack's events and dialogue, lightly edited). They're written by
`python tools/ragefest/gen_ch1.py` and `gen_ch2.py` (from the repository's root; they
read `gitignore/Ragefest.zip`), the scripts from `tools/ragefest/ch1_events.txt` and
`ch2_events.txt`, whose commands are written by hand. `tests/test_ragefest.gd` plays
them. Left out: the hack's meta prologue and closing words to its contest's host.
Found by the port and added: the Gate terrain, `@remove ... | warp`, objectives'
`"rout": false`, `@fight` strikes with exact damage, `"tile_hp"`, spells'
`"range_per_int"`, battle quotes for one foe replacing those for anyone, and locked
units deploying first in a chapter with no prep screen.
In Ch2, Zinnia's battle quote for Dahlia uses Iris's face in the hack; the port gives
those lines to Dahlia.

## Port decisions (2026-10-28)

- **Stats:** the hack's own, decoded from the ROM's character and class tables
  (bases, growths, generics' autolevels) and converted: HP as is, Pow to STR (to INT
  for casters, whose STR is then 1), Skl to DEX, Spd to AGI, Lck, Def. MP (the
  engine's magic defense and spell fuel) is Res, plus 8 for casters (anyone with
  spells), whose MP growth is their Res growth + 10: engine classes have no base
  stats, and that's the gap between the demo's casters and FE7's. Mov is the
  engine class's (the table's Mov column is FE7's, mostly the same). FE7 character
  bases add to the class's; generics' autolevels use the class growths. Mounted, the rider keeps the FE7 values and its mount, at the unit's
  level up to a steed's cap of 10 (Sheeva's and Tate's are 10), gets the rest (V - V/2),
  since mounted stats are the rider's half plus the mount's (docs/mounts.md). The
  named riders' steeds have fixed names, genders and colors (`STEEDS` in port.py:
  Sheeva's Tempest, Tate's Gossamer, Tabitha's Clover, Hellman's Dreadnought, Elma's
  Regalia, Elaine's Vigil). Named units keep their engine class's skills; Hale, a
  former Occultist, starts with its Blood Magic learned (`"learned"`). A few values the
  conversion gets wrong are set by hand
  (`OVERRIDES` in tools/ragefest/port.py: Hale's MP). Changed from the hack after the
  playtest (2026-11-01): Terry starts with 9 STR, and Anabele with Heal instead of Greater Heal
  and the learned skill Healer (healing spells restore twice the HP).
- **Items:** what the engine lacks (steel weapons, reavers, Killer Bow, Longbow,
  Light Brand, Wo Dao, the tomes and staves) is added to the shared catalog
  (data/weapons.cfg, spells.cfg, items.cfg) under engine names. Tomes and staves
  become spells.
- **Deployment:** as in the hack, no prep screen: the chapters have `"prep":
  false` (built), so they start with the default deployment, and their `locked`
  cells put each army unit where the hack loads it. The shops are the map's.
- **Dialogue:** a light edit: the original lines, tidied, with FE7-only references
  fixed.
- **Races:** Ragefest is part of the setting, but every character is Human.
- **Portraits:** the engine's placeholders for now (the hack's PNGs wait for the
  portrait composer).
- **Music:** each FE7 track becomes a named mood (data/sounds.cfg, silent until
  there's music), so the event files are final.
- **Death rule:** permadeath, as FE7.
- **No Lord** (2026-10-29): the Flower Mercs are equals, so nobody is the Lord (the
  hack's Lyn-class Dahlia was only its game-over flag). Each chapter's `protect` lists
  who must live, Dahlia among them, as the hack's game-over deaths did.
- **Starting inventories** (2026-10-30, `INVENTORY` in port.py): Agitha, Anabele and
  Terry carry a Quarterstaff; Agitha, Anabele and Ted an Ether; Sasori's Prism Blade is
  a Masterwork Knife, and he joins knowing Radiance.
- **Sasori is a hybrid** (2026-10-30, `HYBRIDS` in port.py): a mage as much as an assassin,
  so his Pow becomes both STR and INT (growth 15 each), with a caster's MP (+8, growth +10);
  his INT is set to 14 (`OVERRIDES`), under his STR of 17.
- **Breaking walls** (2026-11-01, `AI` in port.py): the hack's BreakWall units are wall
  breakers (AI `breach`): they go for the cracked wall and break it, opening a new way in.
  Everyone else breaks a wall only when it's a shorter way to a foe, and leaves the 999 HP
  doors alone (they'd take about a hundred turns). Its StealChests thieves open doors as
  they would chests.
- **New item names:** proposed with their stats in this plan, for review.

## Personal skills (2026-10-29)

Picked with the user from suggestions, set in `OVERRIDES` (tools/ragefest/port.py).
Every playable character has one. Skills don't name other characters. Elma's +8 STR
is to be playtested. Justin's and Borivoj's are about who they are in the setting, not
just useful here: Borivoj is a folk hero, the Battle Turner, a warrior who appears when
a battle seems lost and joins the losing side, if they're brave, to make a difference
with his strength.

| Unit | Skill | Why |
|---|---|---|
| Dahlia | Pristine: +10 Hit, +15 Avo at full HP | Vain; fights best before she's touched |
| Wade | Lady's Man: +10 Hit and Avo next to a female ally | The flirt |
| Tabitha | Forgettable: foes only go after her with nobody else to attack | The running gag: nobody remembers her |
| Agitha | Precognition: +20 Avo against the first attack each phase | The fortune teller sees it coming |
| Nastasha | Getaway: Canto after Stealing, Looting, or opening a chest or door | A heist needs an exit |
| Hale | Remote Casting: doubles spells' max range (the user's idea) | Defends the castle without leaving his room |
| Elaine | Spellbreaker: +50 Hit and Avo against a foe casting at her | The Templar who hunts the witch |
| Iris | Pragmatist: +10 Hit and Crit against foes at half HP or less | Does whatever it takes |
| Tate | Golden Lance: +1 Atk per 1000 gold the army has (up to +5) | Money is her power |
| Sasori | Far Shot: +15 Hit at range 2+; joins with Precision learned | A ninja's aim, with knives thrown at range |
| Anabele | Second Wind: 1 MP per HP lost | A hunted healer who keeps going |
| Terry | Cornered: +5 DEF at half HP or less | He braces when Ted's ideas go wrong |
| Landbert | Pompous: +5 DEF, -10 Avo, -15 Crit avoid | All show: armored, but an easy target |
| Zinnia | Eager: +2 MOV on turn 1 | Rushing in before the enemy has even arrived (and easier to bait in Ch2) |
| Klaus | Unbreakable: above half HP, no single blow brings him below 1 HP | Determination |
| Elma | Reckless Devotion: +8 STR while carrying a unit | Risk for reward: strong, but carrying halves DEX and AGI |
| Ted | Oblivious: foes' skills and auras give them no combat bonuses against him | Too full of himself to notice the trick coming |
| Justin | Cold Feet: +20 Avo at half HP or less | Flaky: his bravado runs out and he wants out of the fight |
| Borivoj | Battle Turner: +1 Atk and DEF per foe within 3 tiles | The folk hero who turns lost battles |

Also built for later, but not given to anyone here: Flee (+2 MOV at half HP or less).

## Classes (draft, for review)

Decided 2026-10-28, apart from details found while porting. Mounted FE7 classes are an engine foot class on a mount (`"mount": {"species":
...}`), which gives the mounted class. Levels stay as in the hack.

| FE7 | Engine | Who |
|---|---|---|
| Lord (Lyn's), Mercenary, Myrmidon | Swordsman | Dahlia, Justin, generics |
| Hero | Vanguard (sword, spear, axe) | Klaus, the queen's knight |
| Swordmaster | Swordmaster | |
| Soldier | Footman | |
| Knight | Guard | Iris |
| General | Juggernaut (spear, axe) | Landbert |
| Cavalier | Footman + Horse (Jouster) | generics |
| Paladin | Chevalier (sword, spear) | Hellman, generics |
| Archer / Sniper | Archer / Marksman | Zinnia |
| Nomad / Nomad Trooper (Ranger) | Archer + Horse / Sagittary | Elma |
| Fighter / Warrior | Axeman / Huntsman (axe, bow) | Wade / Borivoj |
| Brigand / Berserker | Brute / Berserker | |
| Mage / Sage | Mage / Wizard | Ted |
| Monk (light) | Monk, with Lightning as an attack spell | Terry |
| Shaman / Druid | Occultist / Warlock | Agitha / Chrysanta, Hale |
| Priest, Cleric / Bishop | Monk / Chaplain | |
| Troubadour / Valkyrie | Wayfarer / Spellknight | Anabele |
| Pegasus Knight / Falcon Knight | Flier / Whitewing | Tabitha, Tate / Sheeva |
| Thief / Assassin | Rogue / Assassin | Nastasha / Sasori |
| Cruzader (custom) | Paladin (horse; spear, staff) | Elaine |
| Magic Seal | Occultist with no spells, the Magic Seal skill, AI hold | Denning, Kishuna (the two seals) |

## Items

Every item the two chapters use (rosters, shops, chests). Stats are FE7's (the
engine's weapons follow the GBA tiers already); tomes and staves become spells with
power = FE7 Mt and an MP cost by tier. Names: the hack's own where it renamed an item, FE7's where they're plain words, an
engine name where FE7 coined one (names reviewed with the user 2026-10-29). **New**
means a new catalog entry; **feature** means a mechanic the engine didn't have. All
built (data/weapons.cfg, spells.cfg, items.cfg, statuses.cfg, skills.cfg; prices are
FE7's, in economy.cfg). The vendor's tomes and staves are sold as spellbooks.

| FE7 | Engine | Notes |
|---|---|---|
| Iron Sword, Killing Edge, Silver Sword | Cheap Sword, Lethal Sword, Masterwork Sword | existing |
| (none) | Fine Knife, Masterwork Knife | new: the Cheap Knife's tiers (range 1-2), for Sasori |
| Steel Sword | Fine Sword | new |
| Iron Blade / Steel Blade | Cheap Greatsword / Fine Greatsword | new |
| Wo Dao | Shotel | new (light, high crit) |
| Armorslayer | Estoc | new, effective vs heavy |
| Longsword | Horsecleaver | new, effective vs horse |
| Lancereaver | Hooksword | new, **feature**: reverses the triangle |
| Light Brand | Prism Blade | new, **feature**: at range 2, a magic strike |
| Iron Spear, Javelin, Silver Spear | Cheap Spear, Javelin, Masterwork Spear | existing |
| Steel Spear | Fine Spear | new |
| Slim Spear | Light Spear | new |
| Heavy Spear | Awlpike | new, effective vs heavy |
| Short Spear | Assegai | new, range 1-2 |
| Spear | Pilum | new, range 1-2 |
| Killer Lance | Lethal Spear | new |
| Horseslayer | Pike | existing (effective vs horse) |
| Axereaver | Hook Spear | new, **feature**: reverses the triangle |
| Iron Axe, Steel Axe | Cheap Axe, Fine Axe | existing |
| Hand Axe | Hatchet | existing |
| Killer Axe | Lethal Axe | new |
| Brave Axe | Double Axe | new, **feature**: strikes twice |
| Tomahawk | Francisca | new, range 1-2 |
| Iron Bow, Silver Bow | Cheap Bow, Masterwork Bow | existing |
| Steel Bow, Killer Bow | Fine Bow, Lethal Bow | new |
| Short Bow | Short Bow | new |
| Longbow | Gaiden Bow | new; the hack's own name and range (1-3) |
| Fire | Ember | existing |
| Thunder | Spark | new spell, lightning |
| Lightning (light) | Radiance | new spell, light |
| Shine | Sunburst | new spell, light |
| Aureola | Beldama's Wrath | new spell, light (the hack named it Minerva) |
| Flux | Shadow Bolt | new spell, dark |
| Nosferatu | Leech | new spell, dark, **feature**: heals the caster by the damage |
| Eclipse | Equinox | new spell, dark, **feature**: halves the target's HP |
| Fenrir | Gold Storm | new spell, dark (the hack's name) |
| Gespenst | Wraithcall | new spell, dark |
| Ereshkigal | Anarchy | new spell, dark, the witch's (the hack's name) |
| Heal | Heal | existing |
| Mend | Greater Heal | new spell (heals more) |
| Physic | Far Heal | new spell (heal at range) |
| Vulnerary | Potion | existing |
| Elixir | Elixir | new (full heal) |
| Pure Water | Holy Water | new, **feature** (item kind "status"): Warded, +7 magic defense for 5 turns (FE7's fades by 1 a turn) |
| Delphi Shield | Warding Charm | new, **feature**: held, effective weapons aren't effective on it |
| Door Key, Chest Key | Small Key | existing: the engine's keys open doors and chests |
| Iron Rune | Gorget | new held item: its skill (Crit Ward) means the holder can't be crit |
| Rex Hasta (chest) | Trollstick | new: the hack's item 0x91, named Trollstick in its text (spear, Mt 21, Hit 0, Crit 100, Wt 11, 25 uses) |

## The named cast, converted

From the ROM (character table 0xBDCE18, class table 0xBE015C), as each is first
loaded in the events (the `UNIT` line's class and level, which override the
character table's). Casters' Pow is INT (STR 1); everyone else's INT is 0. Several
values pass the engine's default caps (20 a stat); they load as they are and don't
grow further. Dahlia, Zinnia and Tabitha are characters 0x03, 0x1C and 0x1D (their
"main" entries, with the hack's descriptions; 0x2D, 0x32 and 0x31 are copies, 0x32 the
captured Zinnia); Iris is 0x21 (0x2B is a copy).

| Unit | FE7 class | Engine | Lv | HP | STR | INT | DEX | AGI | LCK | DEF | MP | Mov | Growths HP/Pow/Skl/Spd/Def/Res/Lck |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Dahlia | 0x0B | Swordsman | 5 | 31 | 10 | 0 | 13 | 12 | 12 | 11 | 8 | 5 | 70/40/60/60/20/30/55 |
| Iris | 0x15 | Guard | 10 | 37 | 14 | 0 | 13 | 9 | 11 | 16 | 7 | 5 | 60/45/25/40/25/15/30 |
| Zinnia | 0x19 | Archer | 1 | 24 | 15 | 0 | 16 | 16 | 6 | 6 | 5 | 5 | 80/50/40/50/10/25/30 |
| Wade | 0x12 | Axeman | 6 | 41 | 14 | 0 | 10 | 7 | 13 | 10 | 5 | 5 | 85/50/35/40/30/25/30 |
| Tabitha | 0x32 | Footman + Pegasus | 4 | 21 | 9 | 0 | 13 | 14 | 7 | 8 | 15 | 7 | 60/40/50/55/15/35/50 |
| Klaus | 0x0C | Vanguard | 8 | 38 | 16 | 0 | 12 | 10 | 9 | 13 | 5 | 6 | 80/35/30/40/30/25/20 |
| Elma | 0x30 | Sagittary | 5 | 33 | 14 | 0 | 12 | 12 | 14 | 10 | 6 | 8 | 75/30/35/50/20/25/45 |
| Landbert | 0x16 | Juggernaut | 4 | 54 | 14 | 0 | 9 | 8 | 2 | 15 | 12 | 5 | 85/50/10/10/10/15/30 |
| Elaine | 0x31 | Paladin | 7 | 31 | 1 | 14 | 16 | 13 | 16 | 12 | 21 | 8 | 60/25/45/55/10/20/40 |
| Agitha | 0x25 | Occultist | 7 | 17 | 1 | 11 | 9 | 12 | 7 | 7 | 17 | 5 | 70/45/40/35/25/45/25 |
| Anabele | 0x1D | Monk | 2 | 21 | 1 | 10 | 5 | 9 | 21 | 5 | 24 | 5 | 50/50/30/40/15/55/60 |
| Tate | 0x32 | Footman + Pegasus | 14 | 26 | 10 | 0 | 15 | 17 | 6 | 7 | 8 | 7 | 70/35/60/50/20/50/30 |
| Ted | 0x20 | Mage | 7 | 23 | 1 | 11 | 11 | 12 | 18 | 7 | 16 | 5 | 65/40/40/50/20/40/30 |
| Terry | 0x1C | Monk | 3 | 40 | 1 | 9 | 9 | 8 | 5 | 13 | 23 | 5 | 60/40/30/35/20/40/15 |
| Borivoj | 0x13 | Huntsman | 1 | 56 | 20 | 0 | 19 | 19 | 19 | 14 | 7 | 6 | 85/50/30/40/20/20/40 |
| Justin | 0x10 | Swordmaster | 2 | 26 | 9 | 0 | 13 | 24 | 17 | 7 | 2 | 6 | 75/30/50/70/15/25/45 |
| Nastasha | 0x3D | Rogue | 16 | 32 | 11 | 0 | 13 | 19 | 10 | 10 | 5 | 6 | 60/25/45/60/25/25/60 |
| Hale | 0x26 | Warlock | 20 | 19 | 1 | 30 | 6 | 4 | 1 | 0 | 8 | 6 | 85/5/5/70/30/70/80 |
| Sasori | 0x3E | Assassin | 10 | 34 | 17 | 0 | 30 | 27 | 10 | 6 | 11 | 6 | 65/15/40/35/30/30/20 |
| Sheeva | 0x33 | Whitewing | 15 | 39 | 25 | 0 | 15 | 12 | 7 | 12 | 8 | 8 | 75/50/40/45/25/30/45 |
| Chrysanta | 0x27 | Warlock | 15 | 44 | 1 | 17 | 13 | 14 | 1 | 23 | 15 | 6 | 85/50/10/10/10/15/30 |
| Hellman | 0x2A | Chevalier | 10 | 54 | 27 | 0 | 24 | 15 | 3 | 28 | 6 | 8 | 60/20/30/35/15/15/25 |

## Sources

`gitignore/Ragefest.zip`:

- `Events/RagefestNeo.txt`: Ch1's final events (Event Assembler).
  `RagefestFinal.txt`: Ch2's. The other `.txt` and `.map` files are older drafts.
- The dialogue is in `Ragefest.gba`, stored uncompressed (FEditor): the text table
  is at 0xB808AC, and each pointer has the high bit set. Script `TEX1 0x8xx` lines
  name the entries. The control codes are FE7's: `[08]`-`[0D]` portrait slots,
  `[10]` load portrait, `[11]` clear, `[80][xx]` expressions, `[1F]` and `[03]`
  pauses.
- Maps: the event pointer table is at 0xC9C9C8 and the chapter data at 0xC9A200
  (0x98 bytes each: +7 tile config, +8 map, +0xB map changes, +0x78 events). The
  maps and tile configs are LZ77. Ch1: map 0x04, 18x24. Ch2: map 0x08, 21x15.
- `Pasta1.xlsx` maps the cast to classes; `Graphics/*.png` are the portraits.

## Terrain

| FE7 | Engine | Notes |
|---|---|---|
| 0x01 Plains | `.` | |
| 0x05 House | `H` | visit events |
| 0x06 Armory, 0x07 Vendor | `.` + shop object | |
| 0x08 Arena | `.` | dropped |
| 0x0A Fort | `T` | |
| 0x0C Forest | `F` | |
| 0x11 Mountain | `h` | a Hill (changed 2026-11-01) |
| 0x17 Floor | `_` | |
| 0x1A Wall | `X` | |
| 0x1B Cracked wall | `x` | |
| 0x1D Pillar | `I` | |
| 0x1E Door | `+` | |
| 0x1F Throne | `K` | |
| 0x21 Chest | `_` + chest object | |
| 0x2D Stairs | `s` | where waves enter |
| 0x3F | `X` | a decorated wall tile |
| 0x3B | `O` Abyss | impassable on foot, fliers 1 (the void around the lair) |

## Bugs in the hack (fixed in the port)

- Rex Hasta's chest is at (19, 3), off the 18-wide map, and the chest tile at
  (0, 23) has no event: the port puts the Trollstick in the (0, 23) chest.

## Ch1 "The Siege": survive 25 turns

| Beat | Needs |
|---|---|
| Start: mercs outside the shut gate; Elma, Klaus, Landbert and soldiers inside, green; Elaine walks in and leaves | start, `@move`, `@remove` |
| T2: Hellman's army; Wade joins; Landbert player-controlled | groups, joining spawn, `@guest` |
| Landbert dies: gate opens, the mercs are placed inside, Elma and Klaus join, the music changes | death, `@tiles`, `@place`, `@side`, `@theme`, flag trigger |
| After that: Agitha warps in | flag trigger, `@warp` |
| T3 Tabitha, T6 Anabele (player) chased, T7 wall breakers, T9 Tate, T11 archers, T12 Ted and Terry, T14 pegasi, T16 Nastasha, T18 cavaliers, T21 Borivoj, T23 squad, T24 witch | turn, groups with `from`, joining spawns |
| Waves every turn 3-9, 10-15, 19-23... | turn ranges |
| Tate hired by Elma's Talk; Nastasha (green looter) recruited by Elma; the lord conversations | `talk A & B`, conditions |
| Cafe: Justin appears and walks off, returns as a sleeping enemy, Iris recruits him | visit, `@move`/`@remove`, flag trigger, groups, wake AI |
| Houses: 3000G; Hale joins; Sasori yes/no + 3000G | `@gold`, `@choice`, `@if`, joining spawn |
| Armory, vendor, 3 chests, 2 doors | objects |
| Ending: witch warps in, screen shakes, scripted fights, Klaus knocked out, the witch leaves with Zinnia, the lair shown | `@warp`, `@shake`, `@fight`, `@rest Klaus`, `@stage` (the lair) |
| Four lord conversations, death quotes, boss quote, an epilogue per character for the defeat screen | talk, death, battle, defeat |

## Ch2 "The Rescue": defeat the Golden Witch, turn limit 6 (game over as turn 6 starts: `turn_limit: 5`)

| Beat | Needs |
|---|---|
| Tavern scene, then the lair | `intro`, background stage, fades |
| Zinnia fights for the witch, spared | `lent` |
| Two Magic Seals; the witch is immune to physical attacks | skills |
| Elaine joins; Klaus is absent | joining spawn, resting |
| Epilogue on backgrounds | `outro` |
