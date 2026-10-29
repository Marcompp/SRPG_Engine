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

## Port decisions (2026-10-28)

- **Stats:** the hack's own, decoded from the ROM's character and class tables
  (bases, growths, generics' autolevels) and converted: HP as is, Pow to STR (to INT
  for casters, whose STR is then low), Skl to DEX, Spd to AGI, Lck, Def. MP (the
  engine's magic defense and spell fuel) is Res plus the engine class's MP base (and
  growth), so casters cast about as often as engine casters and everyone's magic
  defense stays near their FE7 Res.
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
- **New item names:** proposed with their stats in this plan, for review.

## Classes (draft, for review)

Decided 2026-10-28, apart from details found while porting. Mounted FE7 classes are an engine foot class on a mount (`"mount": {"species":
...}`), which gives the mounted class. Levels stay as in the hack.

| FE7 | Engine | Who |
|---|---|---|
| Lord (Lyn's), Mercenary, Myrmidon | Swordsman | Dahlia, Justin, generics |
| Hero | Swashbuckler (sword, axe) | Klaus |
| Swordmaster | Swordmaster | |
| Soldier | Footman | |
| Knight | Guard | Iris |
| General | Juggernaut (spear, axe) | Landbert |
| Cavalier | Footman + Horse (Jouster) | generics |
| Paladin | Chevalier (sword, spear) | Hellman, generics |
| Archer / Sniper | Archer / Marksman | Zinnia |
| Nomad / Nomad Trooper (Ranger) | Archer + Horse / Sagittary | Elma, the witch's pet |
| Fighter / Warrior | Axeman / Huntsman (axe, bow) | Wade / Borivoj |
| Brigand / Berserker | Brute / Berserker | |
| Mage / Sage | Mage / Wizard | Ted |
| Monk (light) | Cleric, with Lightning as an attack spell | Terry |
| Shaman / Druid | Occultist / Warlock | Agitha / Chrysanta |
| Priest, Cleric / Bishop | Cleric / Chaplain | |
| Troubadour / Valkyrie | Wayfarer / Spellknight | Anabele |
| Pegasus Knight / Falcon Knight | Flier / Whitewing | Tabitha, Tate / Sheeva |
| Thief / Assassin | Rogue / Assassin | Nastasha / Sasori |
| Bard | Performer | Hale |
| Cruzader (custom) | Paladin (horse; spear, staff) | Elaine |
| Magic Seal | Occultist with no spells, the Magic Seal skill, AI hold | Denning, Kishuna (the two seals) |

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
| 0x11 Mountain | `M` | |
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

- Rex Hasta's chest is at (19, 3), off the 18-wide map.
- The chest tile at (0, 23) has no event.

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
