# Class roster (generated)

Generated from the data by `tools/class_roster.gd`; don't edit by hand. Run
`godot --headless --path . --script res://tools/class_roster.gd` after changing
classes, promotion bonuses, mount lines or skills. Design intent lives in
[classes.md](classes.md).

Caps list only what differs from 20 (GBA-style campaigns; uniform-cap campaigns
ignore them). Default promotion bonus: HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1.

MOV is the class's (5 where none is listed); mounted classes take the mount's,
creatures their species'. A unit that moves more or less does it by a skill.

## Foot classes

### Tier 1

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to |
|---|---|---|---|---|---|---|
| Swordsman | sword | foot 5 | – | Lv 10 Speed +2 | – | 1. Swordmaster, 2. Champion, *3. Spellsword*, *4. Swashbuckler* |
| Fencer | sword | foot 5 | – | Lv 10 Riposte | – | 1. Spellsword, 2. Swashbuckler, *3. Swordmaster*, *4. Champion* |
| Footman | spear | foot 5 | – | Lv 10 Open Ground | – | 1. Hoplite, 2. Commando, *3. Paviser*, *4. Chaplain* |
| Skirmisher | spear | foot 5 | – | Lv 10 Sally | – | 1. Mariner, 2. Gladiator, *3. Vanguard* |
| Lancer | spear | foot 5 | – | Lv 10 Leverage | – | 1. Commando, 2. Vanguard, *3. Hoplite* |
| Axeman | axe | foot 5 | – | Lv 10 Strength +2 | – | 1. Huntsman, 2. Champion, *3. Battlemage*, *4. Berserker* |
| Archer | bow | foot 5 | – | Lv 10 Skill +4 | – | 1. Marksman, 2. Paviser, *3. Commando* |
| Rogue | sword | foot 6 | Steal, Lockpick | Lv 10 Evasion | – | 1. Assassin, 2. Phantom, *3. Swashbuckler* |
| Corsair | sword | foot 5 | Swimming, Loot | Lv 10 Sea Legs | – | 1. Swashbuckler, 2. Mariner, *3. Champion* |
| Brute | axe | foot 5 | Climbing, Loot | Lv 10 Highlander | – | 1. Berserker, 2. Gladiator, *3. Swashbuckler*, *4. Champion*, *5. Huntsman* |
| Tracker | bow | foot 5 | Forester | Lv 10 Ambush | – | 1. Huntsman, 2. Assassin, *3. Druid* |
| Guard | spear | heavy 4 | Braced | Lv 10 Defense +2 | – | 1. Juggernaut, 2. Vanguard, *3. Stalwart* |
| Sentry | bow | heavy 4 | Braced | Lv 10 Max HP +5 | – | 1. Juggernaut, 2. Paviser, *3. Commando* |
| Bruiser | axe | heavy 4 | Braced | Lv 10 Ram | – | 1. Vanguard, 2. Juggernaut, *3. Champion* |
| Warder | staff | heavy 4 | Braced | Lv 10 Max MP +5 | – | 1. Stalwart, 2. Battlemage, *3. Chaplain* |
| Mage | staff | foot 5 | – | Lv 10 Magic +2 | – | 1. Sorcerer, 2. Wizard, *3. Battlemage*, *4. Spellsword* |
| Monk | staff | foot 5 | – | Lv 10 Serenity | – | 1. Chaplain, 2. Wizard, *3. Stalwart*, *4. Druid* |
| Occultist | staff | foot 5 | Hex | Lv 10 Blood Magic | – | 1. Warlock, 2. Witch, *3. Sorcerer*, *4. Wizard* |
| Shaman | staff | foot 5 | – | Lv 10 Attunement | – | 1. Druid, 2. Battlemage, *3. Wizard*, *4. Warlock* |

### Tier 2

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from (slot) |
|---|---|---|---|---|---|---|---|
| Swordmaster | sword | foot 6 | Crit +20, Way of the Sword | Lv 20 Flow | STR 24, INT 22, DEX 29, AGI 30, DEF 23 | HP +3, MP +2, STR +2, DEX +3, AGI +3, DEF +1 | Swordsman (1), Fencer (3) |
| Champion | sword, axe | foot 6 | Veteran | Lv 20 Parry | STR 27, INT 22, DEX 27, AGI 26, DEF 26 | HP +5, MP +2, STR +2, DEX +1, AGI +1, DEF +2 | Swordsman (2), Axeman (2), Corsair (3), Bruiser (3), Fencer (4), Brute (4) |
| Hoplite | spear | foot 6 | Crit +10, Phalanx | Lv 20 Discipline | STR 26, INT 23, DEX 28, AGI 25, DEF 27 | HP +4, MP +2, STR +2, DEX +1, AGI +1, DEF +3 | Footman (1), Lancer (3) |
| Gladiator | spear, axe | foot 6 | Climbing, Solo Fighter, Loot | Lv 20 Crowd Pleaser | STR 28, DEX 26, AGI 25, DEF 27 | HP +4, MP +2, STR +3, DEX +1, AGI +1, DEF +2 | Skirmisher (2), Brute (2) |
| Commando | spear, bow | foot 6 | Skirmish | Lv 20 Quick Draw | STR 25, INT 23, DEX 29, AGI 28, DEF 23 | HP +3, MP +2, STR +2, DEX +2, AGI +3, DEF +1 | Lancer (1), Footman (2), Archer (3), Sentry (3) |
| Marksman | bow | foot 6 | Bow Range +1, Crit +5 | Lv 20 Precision | STR 27, INT 23, DEX 30, AGI 27, DEF 25 | HP +3, MP +2, STR +2, DEX +3, AGI +2, DEF +1 | Archer (1) |
| Assassin | sword, bow | foot 6 | Forester, Steal, Lockpick, Killing Machine | Lv 20 Coup de Grâce | STR 21, INT 23, DEX 30, AGI 29 | HP +2, MP +2, STR +1, DEX +3, AGI +3, LCK +2 | Rogue (1), Tracker (2) |
| Phantom | sword | foot 6 | Steal, Lockpick, Vault | Lv 20 Pathfinder | INT 24, DEX 28, AGI 30 | HP +2, MP +2, DEX +2, AGI +4, LCK +3 | Rogue (2) |
| Swashbuckler | sword, axe | foot 6 | Swimming, Pass, Loot | Lv 20 Celerity | STR 26, INT 23, DEX 27, AGI 29, DEF 22 | HP +4, MP +2, STR +2, DEX +2, AGI +2, DEF +1 | Corsair (1), Fencer (2), Rogue (3), Brute (3), Swordsman (4) |
| Mariner | sword, spear | foot 6 | Swimming, Boarder, Loot | Lv 20 Harpoon | STR 28, INT 22, DEX 25, AGI 27, DEF 24 | HP +5, MP +2, STR +2, DEX +1, AGI +2, DEF +1 | Skirmisher (1), Corsair (2) |
| Berserker | axe | foot 6 | Climbing, Crit +15, Frenzy, Loot | Lv 20 Rampage | STR 30, INT 21, DEX 25, AGI 28, DEF 23 | HP +4, MP +2, STR +3, DEX +1, AGI +2, DEF +1 | Brute (1), Axeman (4) |
| Huntsman | bow, axe | foot 6 | Forester, Brawn | Lv 20 Big Game | STR 29, INT 21, DEX 26, AGI 25, DEF 25 | HP +6, MP +2, STR +3, DEX +1, DEF +1 | Axeman (1), Tracker (1), Brute (5) |
| Juggernaut | spear, axe, bow | heavy 5 | Braced, Deflection | Lv 20 Unstoppable | STR 29, INT 21, DEX 27, AGI 23, DEF 30 | HP +4, MP +2, STR +2, DEF +4 | Guard (1), Sentry (1), Bruiser (2) |
| Vanguard | spear, sword, axe | heavy 5 | Braced, Triangle Adept | Lv 20 Master at Arms | STR 29, INT 23, DEX 28, AGI 24, DEF 29 | HP +4, MP +2, STR +3, DEX +1, DEF +3 | Bruiser (1), Lancer (2), Guard (2), Skirmisher (3) |
| Paviser | bow, sword, spear | heavy 5 | Braced, Bulwark | Lv 20 Mantlet | STR 27, INT 22, DEX 29, AGI 22, DEF 30 | HP +3, MP +2, STR +2, DEX +2, DEF +3 | Archer (2), Sentry (2), Footman (3) |
| Stalwart | staff, sword, spear | heavy 5 | Braced, Mana Plate | Lv 20 Arcane Aegis | STR 26, INT 28, DEX 26, AGI 22, DEF 29 | HP +4, MP +4, INT +2, DEF +3 | Warder (1), Guard (3), Monk (3) |
| Sorcerer | staff, sword | foot 6 | Spell Range +1 | Lv 20 Spellburn | STR 23, INT 30, DEX 28, AGI 26, DEF 21 | HP +2, MP +6, INT +3, DEX +1, AGI +1 | Mage (1), Occultist (3) |
| Chaplain | staff, spear | foot 6 | Exorcism | Lv 20 Prayer | STR 24, INT 27, DEX 26, AGI 24, DEF 26 | HP +3, MP +6, INT +2, AGI +1, LCK +2 | Monk (1), Warder (3), Footman (4) |
| Wizard | staff | foot 6 | Mana Thrift, Crit +5 | Lv 20 Double Cast | INT 29, DEX 28, AGI 27, DEF 23 | HP +2, MP +8, INT +2, AGI +1, LCK +1 | Mage (2), Monk (2), Shaman (3), Occultist (4) |
| Warlock | staff | foot 6 | Hex, Crit +10, Bloodwell | Lv 20 Martyrdom | STR 23, INT 29, DEX 26, AGI 25, DEF 23 | HP +6, MP +5, INT +2, DEF +1 | Occultist (1), Shaman (4) |
| Witch | staff | foot 6 | Flying, Hex | Lv 20 Hexcraft | INT 28, DEX 26, AGI 28 | HP +2, MP +6, INT +2, AGI +3, LCK +1 | Occultist (2) |
| Battlemage | staff, axe | foot 6 | Arcane Hide | Lv 20 Runeblow | STR 27, INT 25, DEX 26, AGI 24, DEF 26 | HP +4, MP +4, STR +2, INT +2, DEF +2 | Warder (2), Shaman (2), Axeman (3), Mage (3) |
| Spellsword | staff, sword | foot 6 | Imbue | Lv 20 Flourish | STR 25, INT 26, DEX 27, AGI 27, DEF 23 | HP +3, MP +4, STR +2, INT +2, DEX +1, AGI +2 | Fencer (1), Swordsman (3), Mage (4) |
| Druid | staff, bow | foot 6 | – | – | STR 26, INT 26, DEX 25, AGI 26, DEF 24 | HP +4, MP +4, STR +2, INT +2, AGI +2 | Shaman (1), Tracker (3), Monk (4) |

### Special (no promotion)

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Rides as |
|---|---|---|---|---|---|---|
| Performer | sword | foot 5 | Dance | Lv 10 Footwork, Lv 20 Encore | INT 25, DEX 28, AGI 30 | – |
| Flagbearer | spear | foot 5 | Inspire | Lv 10 Muster, Lv 20 Hold the Line | STR 24, INT 25, DEX 24, AGI 21, DEF 27 | – |
| Merchant | axe | foot 5 | Bargain, Inventory | Lv 20 Golden Arm | STR 25, INT 25, DEX 25, AGI 23, DEF 23 | – |

### Trainees (tier 0)

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to / skips to |
|---|---|---|---|---|---|---|
| Forager | bow | foot 5 | – | Lv 10 Forage | – | 1. Archer, 2. Tracker, *3. Sentry* / 1. Marksman, 2. Huntsman, *3. Druid* |
| Lass | spear | foot 5 | – | Lv 10 Flee, Lv 20 Underdog | – | 1. Footman, 2. Guard, *3. Skirmisher* / 1. Mariner, 2. Hoplite, *3. Gladiator* |
| Rascal | axe | foot 5 | – | Lv 10 Cornered, Lv 20 Unbreakable | – | 1. Axeman, 2. Brute, *3. Bruiser* / 1. Gladiator, 2. Vanguard, *3. Champion* |
| Urchin | sword | foot 5 | – | Lv 10 Forgettable, Lv 20 Scamper | – | 1. Rogue, 2. Corsair, *3. Swordsman* / 1. Assassin, 2. Swordmaster, *3. Swashbuckler* |
| Lady | staff | foot 5 | – | Lv 10 Pristine, Lv 20 Healer | – | 1. Mage, 2. Monk, *3. Warder* / 1. Chaplain, 2. Wizard, *3. Battlemage* |
| Farmhand | spear | foot 5 | – | Lv 10 Hale and Hearty | – | 1. Skirmisher, 2. Footman, *3. Guard* / 1. Mariner, 2. Paviser, *3. Chaplain* |
| Woodcutter | axe | foot 5 | – | Lv 10 Woodsplitter, Lv 20 Cleave | – | 1. Axeman, 2. Bruiser, *3. Brute* / 1. Huntsman, 2. Vanguard, *3. Champion* |
| Gent | sword | foot 5 | – | Lv 20 Dazzle | – | 1. Fencer, 2. Swordsman, *3. Corsair* / 1. Swashbuckler, 2. Phantom, *3. Spellsword* |
| Elder | staff | foot 4 | – | Lv 10 Meditation | – | 1. Shaman, 2. Monk, *3. Occultist* / 1. Druid, 2. Wizard, *3. Warlock* |

## Mounted classes

### Horse

Line: sword → Gallant, spear → Jouster, axe → Charger, bow → Outrider, staff → Wayfarer.
Riders: refuses heavy, ship, spirit, horse. Mount skills: Canto.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to |
|---|---|---|---|---|---|---|
| Gallant | sword | horse | – | Lv 10 Dressage | – | Chevalier, Spellknight, Sagittary |
| Jouster | spear | horse | – | Lv 10 Charge | – | Chevalier, Paladin, Hussar |
| Outrider | bow | horse | – | Lv 10 Rough Rider | – | Hussar, Ravager, Sagittary |
| Charger | axe | horse | – | Lv 10 Battering | – | Cataphract, Ravager, Harbinger |
| Wayfarer | staff | horse | – | Lv 10 Luck +4 | – | Spellknight, Paladin, Harbinger |

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Chevalier | sword, spear | horse | Escort | Lv 20 Gallop | STR 24, INT 22, DEX 24, AGI 22, DEF 22 | HP +3, MP +2, STR +2, DEX +1, AGI +1, DEF +2 | Gallant, Jouster |
| Hussar | bow, spear | horse | Forced March | Lv 20 Full Tilt | STR 24, DEX 24, AGI 24, DEF 22 | HP +3, MP +2, STR +1, DEX +2, AGI +2, DEF +1 | Outrider, Jouster |
| Cataphract | axe, spear | horse, heavy | Brace | Lv 20 Barding | STR 26, DEX 24, DEF 28 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Charger |
| Spellknight | staff, sword | horse | Syphon | Lv 20 Duality | STR 22, INT 26, DEX 22, AGI 22, DEF 22 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Wayfarer, Gallant |
| Sagittary | sword, bow | horse | Far Shot | Lv 20 Longshot | STR 24, INT 22, DEX 28, AGI 22, DEF 22 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Gallant, Outrider |
| Ravager | bow, axe | horse | Loot | Lv 20 Cutthroat | STR 26, AGI 24, DEF 22 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Outrider, Charger |
| Paladin | spear, staff | horse | Shared Blessing | Lv 20 Holy Strike | STR 22, INT 24, DEX 22, AGI 22, DEF 24 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Jouster, Wayfarer |
| Harbinger | axe, staff | horse, heavy | Dread | Lv 20 Lifetaker | STR 24, INT 24, DEF 28 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Charger, Wayfarer |

### Pegasus

Line: spear → Flier.
Riders: female only; refuses heavy, ship, spirit, horse. Mount skills: Canto.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to |
|---|---|---|---|---|---|---|
| Flier | spear | flying | – | Lv 10 Aloft | – | Whitewing, Skysinger |

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Whitewing | spear, sword | flying | From Above | Lv 20 Skydance | STR 22, INT 22, DEX 24, AGI 28, DEF 22 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Flier |
| Skysinger | spear, staff | flying | Skysong | Lv 20 Heavenly Casting | INT 24, DEX 24, AGI 26 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Flier |

### Drake

Line: axe → Drakerider.
Riders: refuses heavy, ship, spirit, horse. Mount skills: Fang.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to |
|---|---|---|---|---|---|---|
| Drakerider | axe | drake | – | Lv 10 Low Profile | – | Dragoon, Scaleknight |

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Dragoon | axe, spear | drake | Wyrmbane | Lv 20 Rend | STR 26, DEX 26, AGI 24, DEF 24 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Drakerider |
| Scaleknight | sword, axe | drake, heavy | Ironscale | Lv 20 Tail Slam | STR 26, INT 22, DEX 24, AGI 22, DEF 28 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Drakerider |

### Camel

Line: staff → Pilgrim.
Riders: refuses heavy, ship, spirit, horse. Mount skills: Canto.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to |
|---|---|---|---|---|---|---|
| Pilgrim | staff | camel | – | Lv 10 Mirage | – | Magus, Faris |

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Magus | staff, bow | camel | Mana Flow | Lv 20 Mana Burn | INT 26, DEX 26, AGI 22, DEF 22 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Pilgrim |
| Faris | staff, sword | camel | Sacred Blade | Lv 20 Divine Protection | STR 24, INT 24, DEX 26, AGI 22, DEF 24 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Pilgrim |

### Beast

Line: bow → Packrunner.
Bear (variant): bow → Beastmaster.
Riders: promoted only; refuses heavy, ship, spirit, horse. Mount skills: Forester, Drag Back, Fang.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotes to |
|---|---|---|---|---|---|---|
| Packrunner | bow | foot | – | Lv 10 Pack Hunter | – | Alpha, Beastmaster |

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Alpha | bow, sword | foot | Pragmatist | Lv 20 Feast | STR 26, DEX 24, AGI 24, DEF 22 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Packrunner |
| Beastmaster | spear, bow | foot | Beast Tamer | – | STR 24, INT 22, DEX 26, AGI 24, DEF 24 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | Packrunner |

### Thestral

Line: axe → Reaper.
Riders: promoted only; refuses heavy, ship, spirit, horse. Mount skills: Canto.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Reaper | axe | flying | Reap | Lv 20 Death's Toll | STR 24, INT 24, DEX 26, AGI 24 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | *(promoted riders only)* |

### Gryphon

Line: sword → Stormer.
Riders: promoted only; refuses heavy, ship, spirit, horse. Mount skills: Canto, Talon.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Stormer | sword, axe | flying | Dogfighter | Lv 20 Raking Talons | STR 26, DEX 22, AGI 22, DEF 24 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | *(promoted riders only)* |

### Elephant

Line: bow → Mahout.
Riders: promoted only; refuses heavy, ship, spirit, horse. Mount skills: Tusk.

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Promotion bonus | Promotes from |
|---|---|---|---|---|---|---|---|
| Mahout | bow | horse | – | – | STR 30, INT 22, DEX 24, DEF 30 | HP +3, MP +3, STR +1, DEX +1, AGI +1, DEF +1 *(default)* | *(promoted riders only)* |

## Other classes

| Class | Weapons | Move, MOV | Innate | Learned | Caps (not 20) | Notes |
|---|---|---|---|---|---|---|
| Galley | bow | ship 6 | – | – | – | ship |
| Wraith | sword | spirit 5 | – | – | – | – |
| Beast | – | foot | Feral | – | – | creature |
| Steed | – | foot | – | – | – | creature |

## Promotion graph

Tier 2 classes by number of tier 1 parents that list them in their first two
slots (what a default campaign offers; mounted trees offer every slot), later
slots in brackets:

- **0:** Reaper, Stormer, Mahout
- **1:** Swordmaster (+1), Hoplite (+1), Marksman, Phantom, Berserker (+1), Stalwart (+2), Sorcerer (+1), Chaplain (+2), Warlock (+1), Witch, Spellsword (+2), Druid (+2), Cataphract, Whitewing, Skysinger, Dragoon, Scaleknight, Magus, Faris, Alpha, Beastmaster
- **2:** Champion (+4), Gladiator, Commando (+2), Assassin, Swashbuckler (+3), Mariner, Huntsman (+1), Paviser (+1), Wizard (+2), Battlemage (+2), Chevalier, Hussar, Spellknight, Sagittary, Ravager, Paladin, Harbinger
- **3:** Juggernaut, Vanguard (+1)

Trainee skips, and whether one of the trainee's tier 1 classes promotes there:

| Trainee | Skips to | Through its tier 1 |
|---|---|---|
| Forager | Marksman | Archer |
| Forager | Huntsman | Tracker |
| Forager | Druid | Tracker |
| Lass | Mariner | Skirmisher |
| Lass | Hoplite | Footman |
| Lass | Gladiator | Skirmisher |
| Rascal | Gladiator | Brute |
| Rascal | Vanguard | Bruiser |
| Rascal | Champion | Axeman, Brute, Bruiser |
| Urchin | Assassin | Rogue |
| Urchin | Swordmaster | Swordsman |
| Urchin | Swashbuckler | Rogue, Corsair, Swordsman |
| Lady | Chaplain | Monk, Warder |
| Lady | Wizard | Mage, Monk |
| Lady | Battlemage | Mage, Warder |
| Farmhand | Mariner | Skirmisher |
| Farmhand | Paviser | Footman |
| Farmhand | Chaplain | Footman |
| Woodcutter | Huntsman | Axeman, Brute |
| Woodcutter | Vanguard | Bruiser |
| Woodcutter | Champion | Axeman, Bruiser, Brute |
| Gent | Swashbuckler | Fencer, Swordsman, Corsair |
| Gent | Phantom | no |
| Gent | Spellsword | Fencer, Swordsman |
| Elder | Druid | Shaman, Monk |
| Elder | Wizard | Shaman, Monk, Occultist |
| Elder | Warlock | Shaman, Occultist |

## Who rides what

Tier 1 and special foot classes, as a Human rider (gender rules are listed per
family above, not applied here). Species listed: the families, and variants with
their own line or rider rules.

| Class | Rides as |
|---|---|
| Swordsman | Horse: Gallant |
| Fencer | Horse: Gallant |
| Footman | Horse: Jouster, Pegasus: Flier |
| Skirmisher | Horse: Jouster, Pegasus: Flier |
| Lancer | Horse: Jouster, Pegasus: Flier |
| Axeman | Horse: Charger, Drake: Drakerider |
| Archer | Horse: Outrider, Warg: Packrunner |
| Rogue | – |
| Corsair | Horse: Gallant |
| Brute | Horse: Charger, Drake: Drakerider |
| Tracker | Horse: Outrider, Warg: Packrunner |
| Guard | – |
| Sentry | – |
| Bruiser | – |
| Warder | – |
| Mage | Horse: Wayfarer, Camel: Pilgrim |
| Monk | Horse: Wayfarer, Camel: Pilgrim |
| Occultist | Horse: Wayfarer, Camel: Pilgrim |
| Shaman | Horse: Wayfarer, Camel: Pilgrim |
| Performer | – |
| Flagbearer | – |
| Merchant | – |

Mounts for promoted riders only, and the promoted foot classes that can ride them
(through any tier 1 class that leads there):

- **Thestral** (Reaper): Champion, Gladiator, Swashbuckler, Berserker, Huntsman, Battlemage
- **Gryphon** (Stormer): Swordmaster, Champion, Swashbuckler, Mariner, Sorcerer, Spellsword
- **Elephant** (Mahout): Commando, Marksman, Huntsman, Druid
- **Bear** (Beastmaster): Commando, Marksman, Huntsman, Druid

## Class skills

| Skill | Description | Where |
|---|---|---|
| Aloft | +15 Avo over water, mountains, fences, fallen trunks and the abyss. | Flier (Lv 10) |
| Ambush | +15 Hit in forests and thickets. | Tracker (Lv 10) |
| Arcane Aegis | INT% chance to halve damage from spells. | Stalwart (Lv 20) |
| Arcane Hide | +1 magic defense for every 4 DEF. | Battlemage (innate) |
| Attunement | Its tile's DEF and Avo bonuses count half again (rounded down). | Shaman (Lv 10) |
| Barding | Effective weapons and spells aren't effective against it. | Cataphract (Lv 20) |
| Bargain | Pays 25% less in shops on the map (not the prep Shop; selling is unchanged). | Merchant (innate) |
| Battering | Effective against breakable tiles (cracked walls, doors, trunks): triple weapon might. | Charger (Lv 10) |
| Beast Tamer | Can Tame a foe's Beasts too, not just its Steeds: a Spooked one, or one worn down to half HP, joins its side as a mount. | Beastmaster (innate) |
| Big Game | +5 Atk and +15 Hit against mounted foes (horses and fliers) and beasts. | Huntsman (Lv 20) |
| Blood Magic | When short on MP for a spell, pays the rest in HP (never its last HP). | Occultist (Lv 10) |
| Bloodwell | Recovers 1 MP for every 5 HP it's missing at the start of each turn. | Warlock (innate) |
| Boarder | +20 Hit against foes that get DEF or Avo from their tile. | Mariner (innate) |
| Bow Range +1 | +1 max range with bows. | Marksman (innate) |
| Brace | +4 DEF against mounted foes. | Cataphract (innate) |
| Braced | Foes can't Shove it (allies still can). | Guard (innate), Sentry (innate), Bruiser (innate), Warder (innate), Juggernaut (innate), Vanguard (innate), Paviser (innate), Stalwart (innate) |
| Brawn | Weapons weigh 5 less for it. | Huntsman (innate) |
| Bulwark | +5 DEF against adjacent foes. | Paviser (innate) |
| Celerity | +1 MOV. | Swashbuckler (Lv 20) |
| Charge | +3 Hit per tile moved this turn. | Jouster (Lv 10) |
| Cleave | +Crit equal to half the target's current HP. | Woodcutter (Lv 20) |
| Climbing | Hills cost half as much MOV (2 on foot), mountains 4/7 as much (4). | Brute (innate), Gladiator (innate), Berserker (innate) |
| Cornered | +5 DEF at half HP or less. | Rascal (Lv 10) |
| Coup de Grâce | A quarter of its crits defeat the foe in one blow (not bosses). | Assassin (Lv 20) |
| Crit +10 | +10 Crit. | Hoplite (innate), Warlock (innate) |
| Crit +15 | +15 Crit. | Berserker (innate) |
| Crit +20 | +20 Crit. | Swordmaster (innate) |
| Crit +5 | +5 Crit. | Marksman (innate), Wizard (innate) |
| Crowd Pleaser | Each foe it defeats: +2 STR and AGI until the start of its next turn (stacks). | Gladiator (Lv 20) |
| Cutthroat | +20 Crit against a foe that can't strike back at its attack. | Ravager (Lv 20) |
| Dance | Dance: refresh an adjacent ally that has already acted. Dancing a dancer is a Duet: it refreshes every ally next to either of them (chaining through other dancers), but not the dancers. | Performer (innate) |
| Dazzle | Foes can't counter its attacks. | Gent (Lv 20) |
| Death's Toll | DEX/4% chance that a hit defeats the foe in one blow (not bosses). | Reaper (Lv 20) |
| Defense +2 | +2 DEF. | Guard (Lv 10) |
| Deflection | Critical hits deal it double damage, not triple. | Juggernaut (innate) |
| Discipline | +10 Hit, Avo, Crit and Crit avoid. | Hoplite (Lv 20) |
| Divine Protection | LCK% chance to take no damage from a weapon strike. | Faris (Lv 20) |
| Dogfighter | +15 Hit and Avo against flying foes. | Stormer (innate) |
| Double Cast | Once per turn, after casting a spell, can cast again. | Wizard (Lv 20) |
| Dread | Foes fighting it get -10 Hit, Crit and Crit avoid. | Harbinger (innate) |
| Dressage | Floors, carpet, thrones and stairs cost 2/3 as much MOV (1 on a horse); never under 1, so on foot it changes nothing. | Gallant (Lv 10) |
| Duality | DEX% chance: a weapon strike adds half its INT to the damage, a spell half its STR. | Spellknight (Lv 20) |
| Encore | Once per turn, after Dancing, can Dance again. | Performer (Lv 20) |
| Escort | Carrying a unit doesn't halve its DEX and AGI. | Chevalier (innate) |
| Evasion | +10 Avo. | Rogue (Lv 10) |
| Exorcism | Effective against the undead (triple might or spell power). | Chaplain (innate) |
| Far Shot | +15 Hit at range 2 or more. | Sagittary (innate) |
| Feast | DEX% chance to heal HP equal to the damage dealt. | Alpha (Lv 20) |
| Feral | +3 Atk with natural weapons. | Beast (innate) |
| Flee | +2 MOV at half HP or less. | Lass (Lv 10) |
| Flourish | Once per turn, after casting a spell it can attack, or after attacking it can cast. | Spellsword (Lv 20) |
| Flow | After defeating a foe: +20 Avo until its next turn. | Swordmaster (Lv 20) |
| Flying | Flies (the Witch's broom). Counts as a flier. | Witch (innate) |
| Footwork | Can move again after Dancing, with the MOV it has left. | Performer (Lv 10) |
| Forage | Waiting without acting in a forest, finds an item there (once per forest tile each map). | Forager (Lv 10) |
| Forced March | Waiting without having acted (moving is fine): +2 MOV until the end of its next turn. | Hussar (innate) |
| Forester | Forests cost 3/4 as much MOV (1.5 on foot), thickets 0.6 as much (6). | Tracker (innate), Assassin (innate), Huntsman (innate) |
| Forgettable | Foes only go after it when they have nobody else to attack. | Urchin (Lv 10) |
| Frenzy | Doubles its Crit chance while it has a status ailment. | Berserker (innate) |
| From Above | Its weapon strikes and spells ignore the target's terrain DEF and Avo. | Whitewing (innate) |
| Full Tilt | +2 Crit per tile moved this turn. | Hussar (Lv 20) |
| Gallop | Canto with its full MOV. | Chevalier (Lv 20) |
| Golden Arm | +1 Atk for every 1000 gold the army has (up to +20). Player units only. | Merchant (Lv 20) |
| Hale and Hearty | Recovers 20% of max HP when it Waits without acting. | Farmhand (Lv 10) |
| Harpoon | +1 max range with spears. | Mariner (Lv 20) |
| Healer | Healing spells restore twice the HP. | Lady (Lv 20) |
| Heavenly Casting | Foes can't counter its spells. | Skysinger (Lv 20) |
| Hex | +15 Hit with spells that inflict a status. | Occultist (innate), Warlock (innate), Witch (innate) |
| Hexcraft | Foes its spells hit may get a random status: 2 x (31 - their LCK)% chance (rarer statuses less often). | Witch (Lv 20) |
| Highlander | +15 Hit on hills and mountains. | Brute (Lv 10) |
| Hold the Line | Its Inspire also cures statuses (but Petrify) and makes its targets immune to new ones until their next turn. | Flagbearer (Lv 20) |
| Holy Strike | Its weapon strikes hit the lower of the foe's DEF and magic defense. | Paladin (Lv 20) |
| Imbue | Casting an elemental spell lends its element to its weapon strikes until its next turn. | Spellsword (innate) |
| Inspire | Inspire: every adjacent ally gets +STR/DEF until your next phase (+1, plus 1 every 5 levels). | Flagbearer (innate) |
| Inventory | Convoy: use the convoy on the map. Allies next to it can too. | Merchant (innate) |
| Ironscale | Takes 2 less damage from each weapon strike. | Scaleknight (innate) |
| Killing Machine | Doubles its Crit chance. | Assassin (innate) |
| Leverage | After a movement command (Shove, Drag Back, Vault, Jump, Rescue, Drop...), it can still attack. | Lancer (Lv 10) |
| Lifetaker | Recovers 50% of max HP after defeating a foe, on either phase. | Harbinger (Lv 20) |
| Lockpick | Opens chests and doors without a key. | Rogue (innate), Assassin (innate), Phantom (innate) |
| Longshot | On its own phase: +1 max range with weapons and spells that reach 2 or more. | Sagittary (Lv 20) |
| Loot | Loot: plunder an intact village (it's ruined, for gold) or open a chest without a key. | Corsair (innate), Brute (innate), Gladiator (innate), Swashbuckler (innate), Mariner (innate), Berserker (innate), Ravager (innate) |
| Low Profile | +15 Avo against bows. | Drakerider (Lv 10) |
| Luck +4 | +4 LCK. | Wayfarer (Lv 10) |
| Magic +2 | +2 INT. | Mage (Lv 10) |
| Mana Burn | Each hit it lands takes MP from the target, half the damage dealt, and gives it that MP. | Magus (Lv 20) |
| Mana Flow | Recovers 1 extra MP at the start of each turn. | Magus (innate) |
| Mana Plate | +1 DEF for every 10 MP it has (up to +6). | Stalwart (innate) |
| Mana Thrift | Spells cost half their MP (rounded up). | Wizard (innate) |
| Mantlet | DEX% chance to halve damage from foes at range. | Paviser (Lv 20) |
| Martyrdom | +50 Hit at half HP or less. | Warlock (Lv 20) |
| Master at Arms | When attacked, first takes up the weapon that does best in the weapon triangle. | Vanguard (Lv 20) |
| Max HP +5 | +5 max HP. | Sentry (Lv 10) |
| Max MP +5 | +5 max MP. | Warder (Lv 10) |
| Meditation | Recovers 30% of max MP when it Waits without acting. | Elder (Lv 10) |
| Mirage | +15 Avo on sand and dunes. | Pilgrim (Lv 10) |
| Muster | Inspire reaches allies within 2 tiles. | Flagbearer (Lv 10) |
| Open Ground | +10 Avo on open terrain (plains, paths, sand, snow, floors, bridges). | Footman (Lv 10) |
| Pack Hunter | +10 Hit and Avo with an ally next to it. | Packrunner (Lv 10) |
| Parry | DEX% chance to halve damage from adjacent foes. | Champion (Lv 20) |
| Pass | Can move through enemies. | Swashbuckler (innate) |
| Pathfinder | Every tile it can enter costs 1 MOV. | Phantom (Lv 20) |
| Phalanx | +15 Hit and +15 Crit avoid with an ally next to it. | Hoplite (innate) |
| Pragmatist | +10 Hit and Crit against foes at half HP or less. | Alpha (innate) |
| Prayer | Adjacent allies recover 10% of max HP at the start of each turn. | Chaplain (Lv 20) |
| Precision | Its hit chance over 100 (before the cap) adds to its Crit. | Marksman (Lv 20) |
| Pristine | +10 Hit and +15 Avo at full HP. | Lady (Lv 10) |
| Quick Draw | When attacked by a foe its weapon can't reach, first takes up one that can. | Commando (Lv 20) |
| Raking Talons | When it attacks a foe it doesn't double, each of its strikes hits twice. | Stormer (Lv 20) |
| Ram | Shove pushes up to 2 tiles (as far as the way is clear). | Bruiser (Lv 10) |
| Rampage | Berserk: go berserk itself (the Berserk status), ending its turn. While Berserk, takes 3 less damage from each weapon strike. | Berserker (Lv 20) |
| Reap | +15 Crit against foes at half HP or less. | Reaper (innate) |
| Rend | Its weapon strikes ignore a quarter of the foe's DEF. | Dragoon (Lv 20) |
| Riposte | +5 Hit, +5 Crit and +5 Avo when attacked. | Fencer (Lv 10) |
| Rough Rider | Sand, dunes, forests, thickets, hills, mountains, water, snow and ice cost 0.9 as much MOV (never under 1). | Outrider (Lv 10) |
| Runeblow | INT% chance: an axe strike hits the lower of the foe's DEF and magic defense. | Battlemage (Lv 20) |
| Sacred Blade | Its weapon strikes count as Light (the undead are weak to it). | Faris (innate) |
| Sally | +10 Hit and +5 Crit when initiating combat. | Skirmisher (Lv 10) |
| Scamper | Can move again after acting, with the MOV it has left. | Urchin (Lv 20) |
| Sea Legs | +15 Hit on water. | Corsair (Lv 10) |
| Serenity | Recovers 10% of max MP at the start of each turn. | Monk (Lv 10) |
| Shared Blessing | Healing an ally with a spell heals itself by as much. | Paladin (innate) |
| Skill +4 | +4 DEX. | Archer (Lv 10) |
| Skirmish | After attacking from 2 or more tiles away, can move 1 tile. | Commando (innate) |
| Skydance | +30 Avo against foes with less AGI. | Whitewing (Lv 20) |
| Skysong | Recovers HP equal to its INT at the start of its turn. | Skysinger (innate) |
| Solo Fighter | +10 Hit and Avo with no ally next to it. | Gladiator (innate) |
| Speed +2 | +2 AGI. | Swordsman (Lv 10) |
| Spell Range +1 | +1 max range for spells. | Sorcerer (innate) |
| Spellburn | +1 Crit per missing MP. | Sorcerer (Lv 20) |
| Steal | Steal: take an item from an adjacent foe with lower AGI. Weapons, even the one in hand, only from a foe with lower INT. | Rogue (innate), Assassin (innate), Phantom (innate) |
| Strength +2 | +2 STR. | Axeman (Lv 10) |
| Swimming | Rivers, lakes and the sea cost a third as much MOV (2 on foot); waterfalls 0.3 as much (6). | Corsair (innate), Swashbuckler (innate), Mariner (innate) |
| Syphon | Recovers 1 MP for every 2 damage its weapons deal in a fight. | Spellknight (innate) |
| Tail Slam | DEF% chance: a weapon strike adds half its DEF to the damage. | Scaleknight (Lv 20) |
| Triangle Adept | Doubles the weapon triangle's effects in its fights, for both sides. | Vanguard (innate) |
| Unbreakable | Above half HP, no single blow can bring it below 1 HP. | Rascal (Lv 20) |
| Underdog | +40 Crit against foes in promoted classes. | Lass (Lv 20) |
| Unstoppable | Immune to statuses. +5 magic defense. | Juggernaut (Lv 20) |
| Vault | Vault: jump over an adjacent unit (of any side) to the empty tile straight beyond it, ending its turn. | Phantom (innate) |
| Veteran | +10 Hit and +10 Crit avoid. | Champion (innate) |
| Way of the Sword | Its skills' activation chances are 1.5 times as high. | Swordmaster (innate) |
| Woodsplitter | +5 Atk against wooden foes. | Woodcutter (Lv 10) |
| Wyrmbane | +5 Atk against reptiles and dragons. | Dragoon (innate) |

## Data notes

Facts the tables above make easy to miss. Not judgments: some are intended.

- Druid: no Lv 20 skill.
- Beastmaster: no Lv 20 skill.
- Reaper: no class promotes into it (a promoted-only mount line names it).
- Stormer: no class promotes into it (a promoted-only mount line names it).
- Mahout: no class promotes into it (a promoted-only mount line names it).
- Mahout: no Lv 20 skill.
- Old ids that saves still map to new classes (renames.cfg), so reusing one as a new class changes what old saves load as: Brigand, Cavalry, Nomad, Thug, Poacher, Turret, Swordsmaster, Reaver, Bishop, Bannerman, Equestrian, Gendarme, Raider, Sagittari, Warlord, Drakeknight, Wolfrider, Gryffnight, Cleric.
