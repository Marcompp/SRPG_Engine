# Mounts (design notes)

Design for the mount system (build plan: [mounts_roadmap.md](mounts_roadmap.md)). The first version is built (see "Decided later" and
`scripts/mounts.gd`, data in `data/mount_species.cfg`, class lines in `data/classes.cfg`); capture, raising and breeding are still open.

Mounts are creatures a unit rides into battle. Equipping one in battle prep reclasses
the unit into a mounted class. Mounts have their own stats, levels and skills, and
they are captured and raised over a campaign. The goal: a mounted unit is about as
strong as an unmounted one, never really stronger. A high-level mount can carry a
low-level rider, and a weak mount holds a strong rider back.

## Decided

### Equipping

- Mounts are not items. They live in their own **stable** screen, where they can be
  renamed, assigned to riders and managed.
- Mounts are equipped and unequipped in battle prep only. A mounted unit keeps its
  mount for the whole battle (the Loyal skill is the exception, see Death).
- Equipping a mount reclasses the unit into the mounted equivalent of its class.
  Every class needs a mounted equivalent or a "can't mount" rule (to decide per
  class).
- Races banned from mounted classes (Naga, Minotaur, Ent, Stoneborn...) can't equip
  mounts. **Centaurs can't equip mounts**: they already reach mounted classes
  without the mount stat rules.
- Each mount species can restrict its riders. **Pegasi only accept female riders.**
  This is a per-species data field, not hardcoded, so another game made with the
  engine can change it. It needs the unit gender from the feature list. Prep must
  say why a unit can't take a pegasus.

### Stats

Effective stat while mounted = rider's stat / 2 + mount's stat.

| | Cap | Mounted contribution |
|---|---|---|
| Rider | 20 (global cap) | 10 at most |
| Horse | 10 | 10 at most |
| Total | | 20, same as an unmounted unit at cap |

- The halved value is always computed from the rider's real stat, never stored
  rounded, so every 2 rider points are exactly 1 mounted point and nothing is lost
  over time.
- **MOV comes entirely from the mount**, it isn't halved.
- Each species can have its own caps in each stat, which gives each one its own
  power curve.

### Showing it to the player

- The rider's level-up screen shows the rider's own gains at full value (+1 STR):
  those are the unit's real stats.
- The mount gets its own level-up popup. Mount gains count in full, so this is
  where a mounted unit's growth shows.
- The status screen shows effective stats (detail mode breaks them into rider / 2 + mount), and a Mount page for riders: name, species, gender, level and EXP, its stats against the species caps, MOV and skills.

### Experience

- Rider and mount both gain EXP from battle, at different rates. Each species can
  have its own rate (a rare drake can level slower than a common horse).
- Mounts have a low level cap: 10, or 20 when promotion resets riders' levels (they
  level for longer); a campaign can set its own, and its own mount stat cap.
- Ceiling (agreed 2026-11-02): with GBA-style class caps, mounted units should top
  out around 25, not 30: a rider's 26 / 2 + a mount cap of 12 (the default with
  class caps). Mounted classes have rider caps (data/classes.cfg; agreed
  2026-11-02): even numbers only (a rider's stat is halved), 20 to 26, with a few
  exceptions (Mahout STR and DEF 30, Cataphract and Scaleknight DEF 28, Sagittary
  DEX 28, Whitewing AGI 28). Heavy classes lead their family; all else equal,
  Elephant >> Drake >= Beast > Camel >= Horse > fliers, though the mounts' own
  growths carry most of that. Stats above a class's caps are held, not lost, and
  come back on foot.
- Battle is the main way to level a mount. Items can level mounts on the bench, as
  a catch-up for newly captured ones.

### Death

- By default, rider and mount die together.
- **Loyal** (mount skill): the mount takes a fatal blow once. The mount dies and the
  rider stays on the map dismounted, at 1 HP. Enemy mounts can have it too, so
  players sometimes meet a dismounted enemy who survived.

### Enemies

- Enemy mounted units get a generated mount. Its level scales with the chapter, so
  late-game enemies ride better mounts, and those are the ones worth capturing.

### Species

| Species | Class set | Move | Tags | Notes |
|---|---|---|---|---|
| Horse | Ground | horse | Horse | Baseline. |
| Pegasus | Air (?) | flying | Flying | Female riders only. |
| Drake | Ground (?) | new `drake` type | Reptile | Flightless. Less MOV than a horse, better through mountains. Reptile: weak to Ice, resists Fire. No Horse tag, so pikes aren't effective; Ice is its counter. |
| Kelpie, Unicorn... | Ground | horse variants | Horse | Possible later variants, without new classes. |

Tags from the mount join the rider's class and race tags like any other tags.
Multipliers still don't stack: a Lizal on a drake is Reptile once.

### Mount gender

Mounts have a visible gender, for flavor only (unlike the unit gender, which rules check).

### Mount record

Name, species, gender, level, EXP, stats, growths, skills, current rider.

### Decided later (2026-10-09)

- **Shared mounted classes** (model 2 below): one mounted class per role, shared by
  every species; the species supplies move type and tags, plus a display name per
  (class, species) pair. *Superseded on 2026-10-19: each family has its own class
  line (see the species roster below and [classes.md](classes.md)).*
- **Who mounts:** every foot class, including casters, rogues and the specials; heavy
  armor (Guard, Sentry, Juggernaut) can't. Race bans and species rules still apply.
- **Stats:** STR, INT, DEX, AGI, LCK and DEF use rider / 2 + mount. **HP and MP stay
  the rider's own** while mounted (the mount's don't add to them), which also settles
  dismounting (Loyal): the rider keeps its own HP pool. MOV comes from the mount.
  Mounts still have their own HP and MP (sharing the units' global caps), used when
  a steed is on the map without a rider; steeds are very weak alone (around 20 base
  HP, MP base 0). *Corrected 2026-11-07. Built as data: records carry them and they
  grow on level-ups (`Mounts.POOLS`), but no screen shows them and nothing puts a
  steed on the map alone yet.*
- **First version:** species (Horse, Pegasus, Drake with a new `drake` move type),
  mount records (name, species, gender, level, EXP, growths, stats, skills), the
  stable in prep (assign, unassign, rename), the stat formula, mount EXP and
  level-ups, dying together and Loyal, generated enemy mounts, the status screen.
  Capture (Unhorse, fleeing mounts), raising items and breeding come later.

### Proposal: mounted classes (superseded)

*Built differently on 2026-10-19: mounted classes promote along their own tree, not
through the foot class, and the per-species display names are gone (each family has
its own classes). See [classes.md](classes.md), "Foot and mounted classes".*

A mounted unit remembers its foot class; unmounting returns it there. Rules:

- **Innate skills:** the mounted class's own (Canto), not the foot class's: a
  Swordsmaster on a horse is a Chevalier, without the Swordsmaster's Crit. A mounted
  Rogue can't Steal or Lockpick. (Changed 2026-10-31; it used to keep the foot
  class's, minus terrain movement.)
- **Learned (Lv 10) skills** are learned skills, so they stay either way.
- **Promotion:** a mounted unit promotes through its foot class (Rogue to Assassin),
  and the result is mounted again (Assassin to its mounted class). So promoting then
  mounting and mounting then promoting always give the same class.

| Foot class | Mounted class | Weapons | Promoted foot | Promoted mounted | Weapons |
|---|---|---|---|---|---|
| Swordsman | Equestrian | Sword | Swordsmaster | Gendarme | Sword, Spear |
| Rogue | Equestrian | Sword | Assassin | Gendarme | Sword, Spear |
| Corsair | Equestrian | Sword | Swashbuckler | Gendarme | Sword, Spear |
| Performer | Equestrian | Sword | – | – | |
| Footman | Cavalry | Spear | Hoplite | Gendarme | Sword, Spear |
| Bannerman | Cavalry | Spear | – | – | |
| Axeman | Raider *(new)* | Axe | Berserker | Warlord *(new)* | Axe, Spear |
| Brigand | Raider | Axe | Berserker | Warlord | Axe, Spear |
| Archer | Nomad | Bow | Marksman | Hussar | Bow, Spear |
| Poacher | Nomad | Bow | Reaver | Hussar | Bow, Spear |
| Mage | Battlemage *(new)* | Staff | Sorcerer | Spellknight *(new)* | Staff, Sword |
| Cleric | Battlemage | Staff | Bishop | Spellknight | Staff, Sword |

Notes:
- The mounted class's weapons replace the foot class's (a mounted Assassin uses
  sword and spear, not bow). The alternative is to keep the foot class's weapons,
  which makes mounted classes thinner (closer to the overlay model).
- Display names per species, for flavor:

| Mounted class | Horse | Pegasus | Drake |
|---|---|---|---|
| Equestrian | Equestrian | Sky Knight | Drake Knight |
| Cavalry | Cavalry | Flier | Drake Lancer |
| Raider | Raider | Sky Raider | Drake Raider |
| Nomad | Nomad | Sky Archer | Drake Archer |
| Battlemage | Battlemage | Sky Mage | Drake Mage |
| Gendarme | Gendarme | Whitewing | Drake Lord |
| Warlord | Warlord | Storm Rider | Wyrm Warlord |
| Hussar | Hussar | Sky Hussar | Drake Hussar |
| Spellknight | Spellknight | Sky Sage | Drake Sage |

- Today's Flier and Whitewing classes become Cavalry and Gendarme on a pegasus;
  existing roster units that use them get a "mount" in their roster entry instead.

## Proposal: species roster (2026-10-18, brain dump, to approve)

This changes the 2026-10-09 decision. Sharing mounted classes was meant to stop a
class explosion (every species times every weapon combination), but it wore down
class identity. Instead, each family uses rider rules (weapon, tier, gender) to keep
its own classes to **one to three**. **Horses and their variants** keep the shared
horse classes, with the split promotions drafted in [classes.md](classes.md).

**Scope.** This is a roster for the engine and the setting, not for one campaign. A
given campaign uses only a fraction of it.

### Rarity

Rarity, more than balance, decides where a mount shows up:

| Rarity | Examples | How it shows up |
|---|---|---|
| Common | Horse breeds, mules, donkeys | Bought, captured, generated on enemies; free reclassing |
| Uncommon | Pegasi, pygmy drakes, wargs, kelpies, deer | Usually comes with its rider, often bonded |
| Rare (promoted-only families) | Gryphon, Thestral, Elephant, Beasts | Late game, at a decent level or bonded to a pre-promote |
| One of a kind | Magitek Horse, Night Mare | A single reward, a bonded character, or a boss's mount |

So the promoted-only families don't have the "fresh level 1 mount drags a promoted
rider down" problem: they rarely arrive fresh.

**Flying, lore-wise.** Pegasi are the only mount humans have tamed that flies, so
nothing outclasses Fliers (no Wyvern Rider equivalent). Gryphons are wild beasts that
can't be reliably tamed: gryphon riders appear once in a blue moon. Thestrals are
Underworld hellhorses seen as omens of death. Both are limited late-game
alternatives, not upgrades. Pegasi normally come with their riders, usually bonded,
rather than being widely available for reclassing; the narrow rider rules matter
less for that reason.

### Inseparable (the Bond skill)

- The unit is immune to Unhorse.
- Its mount can't be unequipped: the stable shows it grayed out, and prep says why.
- Mainly a **personal skill**: characters whose plot or characterization centers on
  their mount, or who ride a one-of-a-kind mount, join with it.
- **Not a mastery skill** of mounted classes (decided 2026-11-05).
- **Excludes Loyal:** Loyal stays as it is for every other unit, but the two are
  never handed out together. Anything that grants a skill by choice greys out Loyal
  for a unit or mount with Inseparable (and the reverse); anything that grants one at
  random leaves the other out of its pool. If an edge case gives a unit both anyway,
  Inseparable wins and Loyal does nothing: rider and mount fall together. *Decided
  2026-11-05.*
- **Resurrected together:** if the rider is resurrected, so is the mount. If that
  resurrection makes the rider undead, the mount comes back undead too (see Undead
  mounts).

### Family rules

Every family has default **tags** (weaknesses), a **move type**, **rider rules**
and a **class line**. A variant changes only what it lists.

*Built 2026-10-19 with placeholder species (stats to tune), "?" guesses taken as
written: the class lines are in [classes.md](classes.md). Drake: axe users, Drakerider →
Dragoon / Scaleknight. Warg is a variant of the Beast family for now (with Bear), so
its class line is the Beast one and tier 1 bow users can ride bears too; rider rules
are to move to the variant later. Beasts and Wargs have Forester as a family skill
and Drag Back as family skills. Rider rules are still per class (`mounts`), not per family.*

| Family | Tags | Move | Riders | Canto | Class line |
|---|---|---|---|---|---|
| Horse | Horse | horse | Anyone but banned races and special classes | Yes | Shared (below) |
| Pegasus | Horse, Flying | flying | Female; spear users | Yes | Flier → Whitewing (Spear + Sword) / Skysinger (Spear + Staff) |
| Thestral (name tbd) | Flying | flying | Promoted; axe users (?) | ? | Reaper (Axe + ?) |
| Gryphon | Flying | flying | Promoted; sword users (?) | ? | Stormer (name tbd) (Sword + Axe?) |
| Elephant | Heavy | horse + heavy (like Cataphract) | Promoted; bow users | No | Mahout (Bow) |
| Drake | Reptile | `drake` (see Clashes) | Axe users | No (dropped 2026-11-24, playtest) | Drakerider → Dragoon / Scaleknight |
| Camel (added 2026-10-31) | Horse | `camel`: sand and dunes 0.7, otherwise as a horse | Staff users | Yes | Pilgrim → Magus (Staff + Bow) / Faris (Staff + Sword) |
| Beast | – | ? (Forester) | Promoted; bow users | No | Beastmaster (Spear + Bow) |
| Warg | – | ? (Forester) | Tier 1 bow users | No | Packrunner → Alpha (Bow + Axe?) / Beastmaster |
| Fish (maybe) | Aquatic | aquatic | Aquatic races and peoples (Sea Elves, Tritons, coastal and river humans) | ? | ? |

**Weapon rules and promotion.** A weapon rule counts the weapons the rider's class
can use. So a unit that gains a weapon type when it promotes can also take the mounts
that need it (a Swashbuckler, which gains axes, could take an axe mount). Units may
lose weapon types when they mount or dismount. Two-weapon classes are always
tier 2; which mounted class they become probably depends on the unit's tier 1 class
(needs more thought).

**Weakness tags (rough).** Today the `horse` tag covers mounted horses, Centaurs
(Equine) and Minotaurs (Half-Equine), and the Pike is effective against it. That
already matches the idea: horse units are mounted units, and pikes hit them plus
Centaurs and Minotaurs. The built Pegasus only has `flying`; the proposal adds
`horse`. **Beast** tag (built 2026-10-19): weak to Fire, resists Ice. Beast mounts (bears,
wargs), gryphons, later werewolves; hippogryphs are beast and horse. Not horses, not
reptiles. Effectiveness tags stay narrow, so one
counter-weapon never answers half the roster.

Horse class line (tier 1 foot class by weapon → mounted base → promotions):

| Foot weapon | Mounted base | Promotes to |
|---|---|---|
| Sword | Equestrian | Gendarme, Spellknight / Sagittari |
| Spear | Cavalry | Gendarme, Paladin / Hussar |
| Axe | Outrider | Cataphract, Raider / Warlord |
| Bow | Nomad (or Scout) | Hussar, Raider / Sagittari |
| Staff | Pilgrim | Spellknight, Paladin / Warlord |

Beasts and Wargs have Forester and Drag Back innate, instead of Canto. The
Beastmaster gets utility skills built around the mount mechanic.

**Drag Back** (decided 2026-11-05): an innate movement command like Shove. The unit
steps back one tile, away from an adjacent target, and the target follows into the
tile it left. It can't be used if the tile behind the unit (opposite the target) is
blocked. Built: allies only (ones that can be Shoved), and it ends the unit's turn.

**Natural attacks** (decided 2026-11-09). Innate weapons: `type="natural"` in
`weapons.cfg`, with no uses, so they never break and can't be traded, stolen, sold or
repaired. They take no item slot and have no place in the weapon triangle. STR + Mt
against DEF at range 1; spirits halve them like any non-silver weapon.

- **Source:** a visible skill grants each one, as the Fire Breath skill grants its
  ability (skill Claw, weapon Claw). A race, mount family, class or transformation can
  have the skill; a mount's attack leaves with the mount.
- **Equipped like any weapon:** a held weapon is the default, and they're offered next
  to it (Q/E, the Equip command). The unit counters only with what's equipped, so a
  Lizal Archer holding its bow still can't strike back at range 1, unless it was left
  with its Fang equipped, and then it can't strike back at range 2.
- **Breath and Trample stay abilities**: discrete actions, not body parts. Silence
  blocks breath but not Trample, which needs its own flag (`physical` only says STR
  against DEF, and Fire Breath has it too).

| Weapon | Mt | Hit | Crit | Wt | Identity |
|---|---|---|---|---|---|
| Claw | 3 | 90 | 10 | 0 | accurate |
| Fang | 4 | 80 | 15 | 0 | crits; a venomous version can use `inflict` |
| Talon | 4 | 85 | 10 | 0 | a little of everything |
| Antler | 4 | 85 | 5 | 0 | steady |
| Horn | 5 | 75 | 5 | 0 | stronger, less accurate |
| Tusk | 6 | 65 | 5 | 4 | heaviest hit, least accurate |

Starting numbers, untested.

| Mounts | Attack |
|---|---|
| Deer, Elk, Reindeer... | Antler |
| Elephant, Mammoth | Tusk, plus **Trample** (an AoE attack) |
| Drakes, Beasts, Wargs | Fang |
| Gryphon, Hippogryph | Talon |

Races get theirs the same way, in whatever class they're in (Troll: Tusk, Minotaur:
Horn, Lizal: Fang). They don't improve at shops, so the Beast class's innate skill
adds Mt to natural weapons: about +3 ([classes.md](classes.md)).

Idea for later: natural weapons whose Mt rises at set user levels (Mt 3 at Lv 1, up
to 6 at Lv 20).

### Variants

Each variant changes the family's caps, bases and growths slightly, and may add
skills. Ordinary breeds (Destrier, Gelding...) are deliberately unremarkable: they
play about the same, with minor variation, next to the fantasy variants. Colors are for the palette swaps in [map_sprites.md](map_sprites.md);
"custom sprite" means the horse body can't be reused. Mounts may need one more color
slot for **hooves**.

Only **pygmy drakes** are planned for now.

| Family | Variant | Changes | Colors |
|---|---|---|---|
| Horse | Rouncey, Cob, Destrier, Courser, Thoroughbred, Palfrey, Gelding, Mustang (built, see Horse breeds) | Stats only | Realistic: brown, grey, white, beige... |
| Horse | Pony, Mule, Donkey, Zebra, Zorse, Zonkey (built, see Horse breeds) | Stats; maybe MOV and skills later | Natural; stripes (Zebra, and the crosses' legs) need art |
| Horse | Deer, Elk, Reindeer | Stats; horn attack; custom sprite | Natural |
| Horse | Twinkling Reindeer | Very rare, gentle, fairly tame magical creature from snowy regions; flying; horn attack; custom sprite | Glowing nose |
| Horse | Skeleton horse (name tbd) | Undead tags, own stats | White, fiery purple mane |
| Horse | Zombie horse (name tbd) | Undead tags, own stats | Green or sick-gray, green/moss mane |
| Horse | Ghost horse (name tbd) | Undead, spirit move; spirit races only (by race, not move type). Mostly thematic: gives mounted ghost enemies something to ride. Most other mounts refuse spirit races | – |
| Horse | Unicorn | Female riders; good magic stats; innate healing skill | White/silver, golden mane |
| Horse | Kelpie | Swimming, Aquatic tags; custom sprite | Dark teal, ocean green or blue |
| Horse | Night Mare | Single-digit numbers in the world, can't breed; always female; flying + a shadow-teleport action skill. Comes pre-bonded (an Athos-type character) or on a boss, maybe as a very hard bonus reward | Black, purple mane |
| Horse | Magitek Horse | One of a kind, a singular reward. A robot horse: the theme is the draw. Also counts as heavy (mostly a downside); genderless | – |
| Pegasus | Standard (name tbd) | – | White, light mane |
| Pegasus | Ravenwing (name tbd) | – | Black/dark, dark mane |
| Pegasus | Pegahorse (name tbd) | – | Brown, horse mane |
| Thestral | – | Carnivorous hellhorse; custom sprite | Black, fiery mane |
| Gryphon | Gryphon, Hippogryph | – | – |
| Elephant | Elephant, Mammoth | Very high stats, unique skills | – |
| Drake | Pygmy drakes (the only rideable drakes) | Different innate skill per color | Several colors |
| Beast | Bear | Heavy, slow | – |
| Beast | Jaguar, Tiger... (maybe) | – | – |
| Warg | – | High AGI; very hard to tame | – |

### Horse breeds

*Decided and built 2026-11-07 (numbers are placeholders to tune).* Every horse class
takes every breed. No breed is just "Horse": the plain one is the **Rouncey**, the
family as it is. The ordinary breeds differ from it only slightly (caps ±1–2,
growths ±10–20, bases ±2–4, before each horse's own variance) and never in move, MOV
or skills. Pony, Mule, Donkey, Zebra, Zorse and Zonkey stray further.

What the stats mean for a steed (guidelines): **STR** strength and aggression;
**INT** intelligence, temperament and how well it suits mages; **DEX** trainability
and control; **AGI** speed and agility; **DEF** and **HP** hardiness, stamina and
size (HP also health and lifespan). **LCK** is divine favor and circumstance, not
breeding, so its cap is the same for every breed (bases and growths may vary).
Mount levels cap at 10, so bases weigh more than growths, and caps rarely bind.

| Breed | Role | Price |
|---|---|---|
| Rouncey | The default | 1500 (the family's) |
| Cob | Slow and tanky (armor units); more lopsided than the Destrier | 1000 |
| Destrier | The best physical horse, but rare; the best bases, slightly worse growths | 3500 |
| Courser | Agile, less lopsided than the Thoroughbred (nomads, swordsmen) | 2000 |
| Thoroughbred | Frail and fast | 3000 |
| Palfrey | Mages and support units | 2000 |
| Gelding | A less specialized mage option; always male | 1200 |
| Mustang | Nomads, bandits | 1500 |
| Pony | Not in the others' weight class; small riders later | 1000 |
| Mule | Very good stats, little magic | 1500 |
| Donkey | Tankier than any horse, by far the most HP, no magic to speak of | 800 |
| Zebra | A boss killer (STR, AGI), hard to train, hardly magical | 3500 |
| Zorse | Horse × zebra: strong and fast, tamer than a zebra | 3000 |
| Zonkey | Donkey × zebra: a brute, strong and tough, hard to train | 3000 |

Changes from the Rouncey (base / growth / cap). The Rouncey: STR 2/40, INT 0/5, DEX
2/35, AGI 3/45, LCK 1/30, DEF 2/35, caps the campaign's mount cap; HP 20/60, MP 0/5,
capped at the units' global caps. MP growth is given in full.

| Breed | STR | INT | DEX | AGI | DEF | HP | MP growth |
|---|---|---|---|---|---|---|---|
| Cob | +1/+10/+1 | 0/−5/−2 | −1/−10/0 | −3/−20/−2 | +3/+20/+2 | +3/+10 | 2 |
| Destrier | +3/−5/+1 | 0/−5/−1 | +2/−5/0 | +1/−5/0 | +3/−5/+1 | +4/−10 | 3 |
| Courser | – | – | +1/+5/0 | +2/+10/+1 | −1/−5/0 | −1/0 | 5 |
| Thoroughbred | −1/0/0 | – | – | +3/+20/+2 | −2/−15/−1 | −3/−10 | 5 |
| Palfrey | −2/−10/−1 | +2/+15/+2 | +1/+5/0 | – | 0/+5/0 | – | 10 |
| Gelding | −1/−5/0 | +1/+5/+1 | +1/+5/0 | – | – | – | 7 |
| Mustang | 0/+5/0 | 0/−5/0 | −2/−10/0 | +2/+10/+1 | +1/+10/0 | +2/+10 | 8 |
| Pony | −2/−10/−2 | – | – | +2/+10/+1 | −2/−10/−2 | −4/−10 | 8 |
| Mule | +2/+10/+1 | 0/−5/−2 | – | −1/−5/0 | +3/+15/+1 | +5/+20 | 2 |
| Donkey | +2/+5/0 | 0/−5/−5 | −2/−15/−2 | −3/−15/−2 | +4/+20/+2 | +10/+30 | 0 |
| Zebra | +3/+15/+2 | 0/−5/−4 | −2/−15/−2 | +3/+15/+2 | −1/−5/0 | – | 2 |
| Zorse | +2/+10/+1 | 0/−5/−2 | −1/−5/0 | +2/+10/+1 | – | +1/+5 | 2 |
| Zonkey | +3/+15/+2 | 0/−5/−4 | −2/−15/−2 | – | +3/+15/+1 | +6/+20 | 1 |

Crosses keep the best of both parents with milder extremes (the Mule, the Zorse), but
a weakness both parents share stays (the Zonkey's DEX).

The Donkey's and Zebra's DEX base changes are −2, not the −3 first drafted: a base of
2 can't go lower than 0. Open: less MOV and maybe a skill for the Donkey and Mule, a
skill for the Zebra, the Pony's small riders, the infertility of the Mule, the zebra crosses and the Gelding
(with breeding), and how rare the Destrier, the Zebra and its crosses are (no rarity field yet).

### Individual steeds

*Decided and built 2026-11-07 (`Mounts.generate`, `roll_traits`, `with_traits`).*
Every steed is an individual: two of the same breed and level differ.

- **Traits**, rolled once when a steed is made and saved on its record (`"traits"`),
  for breeding to use later (offspring could inherit them). Each is −2 to +2 on a
  bell curve (2d3 − 4: 0 a third of the time, ±2 one time in nine):
  - **Aptitude**, one per stat (HP and MP too): ±1 base and ±5 growth per point.
  - **Talent**, one per steed: every base −1 at −2, +1 at +2 (nothing at ±1).
  - **Potential**, one per steed: every growth ±5 per point.
  - Talent and potential are rolled apart, so they grade a steed's overall quality;
    an early or late bloomer is a mismatch of the two, not a roll of its own.
  - **HP, MP and LCK count double** for both, since breed barely shapes them.
- **Floors:** a base of 0 never changes. A growth of 0 only goes up, by half the
  change (a clever Mule can grow some INT). Nothing else goes below 1. Final bases
  stay within the caps; a growth may pass 100 (one point per full 100%, plus a chance at the rest).
- **Levels:** a steed made past level 1 rolls each level-up, like any level-up.
  A roster's hand-set `stats` are kept as set; a roster entry can also set `traits`.
- **Old saves:** steeds from before traits get neutral ones (their stats are already set).
- **Personality** (`Mounts.personality`): a vague summary for the stable and ranch
  screens (not shown yet): a grade from talent and potential, then the one or two
  strongest aptitudes, with "very" at ±2. "Late bloomer, very stubborn, aggressive."
  For the grade, each roll counts as high or low at ±2, or at ±1 when the other
  isn't 0:

| | Potential low | Potential average | Potential high |
|---|---|---|---|
| **Talent high** | early bloomer | gifted | prodigy |
| **Talent average** | set in its ways | – | promising |
| **Talent low** | hopeless | clumsy | late bloomer |

  The aptitude words:

| Stat | + | − |
|---|---|---|
| STR | aggressive | meek |
| INT | clever | dull |
| DEX | biddable | stubborn |
| AGI | energetic | lazy |
| LCK | lucky | ill-starred |
| DEF | sturdy | delicate |
| HP | robust | sickly |
| MP | uncanny | – |

Open: re-rolling. Roster and enemy steeds are made when a chapter starts, so
restarting a chapter rolls them again (a resumed battle keeps them; ranch stock is
rolled once and saved).

### Undead mounts

Bond resurrects the mount with the rider, so any rideable species can become undead:
zombie pegasi, zombie drakes and so on. Rather than one undead entry per species,
undeath could be a **template** applied to any species (tentative; not sold on it
yet):

- Adds the Undead tags; overrides the mount's palette (skeleton: white, fiery
  purple mane; zombie: green or sick-gray, moss mane) without erasing it, so the
  original comes back if the mount stops being undead; shifts stats.
- Keeps the species' move, rider rules and class line (a zombie pegasus still
  makes a Flier).
- Infertile.
- A per-species flag turns it off where undeath makes no sense: **Magitek Horse,
  Night Mare**.

The skeleton and zombie horses in the Variants table are then this template applied
to Horse. The ghost horse stays its own variant, since it changes movement and
riders.

### Clashes with what's built or decided

- **Shared classes.** *Resolved 2026-10-19:* the `[display]` and `[mounted_class]`
  tables are gone; each tier 1 foot class lists its mounted class per family
  (`mounts` in `classes.cfg`), and Pegasi have their own line (Flier → Whitewing,
  Skysinger); the other families followed the same day.
- **Drake movement.** *Resolved 2026-10-19:* drakes keep their own `drake` move type
  (they're land dragons: no swimming). Hills 2, mountains 4, sand 0.7, dunes 1; as bad
  as a horse in forests, snow, ice, water and indoors. Rideable drakes are still
  limited to pygmy drakes.
- **Rider rules.** `riders` only filters by gender today. It also needs weapon type,
  tier (promoted only) and race (ghost horse; most mounts refuse spirit races).
- **Mount gender.** Every mount has a visible gender today. Magitek Horses have none,
  and Night Mares are always female, so species need a gender rule.
- **Mount skills that modify movement** (Kelpie's Swimming, Night Mare's flying).
  *Resolved 2026-10-19:* terrain skills multiply the move type's cost by a ratio
  instead of replacing it, so they work for any mount (a horse with Swimming pays a
  third of its river cost). The rider's foot-class and racial terrain skills still
  drop while mounted; its own (personal, learned, equipment) and the mount's apply.
  Flying variants set `move="flying"`.
- **Thestral** is a Harry Potter coinage; rename before release.

### Open

- The Beast tag: whether it exists, and what's effective against it.
- ~~Which mounted class a two-weapon (tier 2) foot class becomes~~: by its tier 1
  class (built: a promoted unit picks among its tier 1 mounted class's promotions).
- Promoted-only families: the mounted class has no tier 1 version. Switching
  follows the branch-picking rule in [classes.md](classes.md) (mounting or
  dismounting picks among the other configuration's promotions).
- Resurrection itself isn't designed yet; Bond's revive-together rule depends on it.
- A steed without a rider is a creature: race = its species, class Beast or Steed
  (built 2026-11-09). Which one follows the natural weapon (decided 2026-11-10): Beast
  for Drakes, Wargs, Bears, Gryphons, Elephants and Deer; Steed for Horses, Camels,
  Pegasi and Thestrals.
- Warg taming ties into capture (see "Mount survives the rider" below): an enemy's
  Warg needs a skill to approach.
- Naga have no legs, so they can't ride any mount, aquatic ones included. This is
  permanent.

### Breeding (low priority)

If it happens, compatibility is by **breeding group**, plus a **fertile** flag and a
table of crosses. Recorded here for later; not in the data yet.

| Breeding group | Members | Infertile |
|---|---|---|
| Horse | Horse breeds, Donkey, Zebra, Unicorn?, Kelpie? | Mule, Zorse, Zonkey, Gelding, Night Mare, Magitek Horse, undead |
| Pegasus | Pegasus variants | Pegahorse |
| Drake | All drakes | – |
| Gryphon | Gryphon, Hippogryph? | – |
| Deer, Elk, Reindeer... | Each its own group | – |
| Each Beast kind (Bear, Warg, big cats...) | Its own kind | – |
| Elephant | Elephant, Mammoth? | – |

| Cross | Result |
|---|---|
| Horse + Donkey | Mule (infertile) |
| Horse + Zebra | Zorse (infertile) |
| Donkey + Zebra | Zonkey (infertile) |
| Pegasus + Horse | Pegahorse (infertile) |
| Gryphon + Horse | Hippogryph |

Crosses double as the lore origin of some variants. "?" = not stated yet.

## Implementation notes (2026-10-18)

How the proposal maps onto the built code (`scripts/mounts.gd`,
`data/mount_species.cfg`, `data/mounts.cfg`).

- **Class switching** (built) follows the branch-picking rule in [classes.md](classes.md):
  a mounted Swordsman is always an Gallant; a promoted unit that mounts or
  dismounts picks among the other configuration's promotions. The mounted-class
  lookup becomes (family, foot class) → mounted class, replacing the single
  `[mounted_class]` map. Species have a `family` field (default: the species itself).
- **Layered species data:** family (class line, rider rules, default tags and move,
  Canto, natural attack, breeding group) → variant (stat changes, skills, palette
  options, gender ratio, can become undead) → individual mount record. Field by
  field split: [mounts_roadmap.md](mounts_roadmap.md), step 1. The undead
  template, if kept, sits between variant and record.
- **Palette lives on the mount record** (built: the record's `colors`, fur, mane and
  eye, rolled from the species' `colors` pools or set in the roster's `mount`). The
  variant lists the options that auto-generated mounts pick from. An undead override is stored separately from the
  base palette, which is kept. Mount palettes may need a **hoof** slot, best added
  before more mount sprites are drawn.
- **Rider rules as data:** gender, races allowed/refused (families refuse spirit
  races by default), weapon, tier. Replaces the hardcoded Centaur check in
  `ride_problem`, possibly with a "can't ride" flag on races. Checked in a fixed
  order; prep shows the first rule that fails.
- **Gender ratio per species:** default 50 male / 50 female / 0 other. Examples:
  Night Mare 0/100/0, Gelding 100/0/0, Magitek Horse 0/0/100. Replaces the random
  male/female pick in `Mounts.generate`.
- **Stat caps:** 20 is the global cap for humans for now, and things can nudge caps a
  little. Effective stats aren't hard-clamped at 20; a mount with nudged caps may
  push slightly past it.
- **Natural attacks:** innate weapons, not abilities (see Natural attacks above), so
  they counter, double and crit through the normal combat code. Silence doesn't stop
  them; it does stop breath, which stays an ability. They're an option next to the
  rider's weapon, not a replacement. Trample still needs area targeting for abilities
  (`start_ability` is single-target; only spells have area targeting).
- **Bond and death:** a bonded mount stays attached to the dead rider's record, so
  any resurrection brings both back (and an undead one makes both undead). Future
  edge cases where the rider dies but the mount doesn't are left open. Bond vs
  Loyal: an `excludes` rule. Choice and random grants never give one to a unit or
  mount that has the other; a unit that ends up with both anyway has Loyal switched
  off.
- **Class names:** variants within a mount family share classes and class names;
  another family means another class and name. The `[display]` table is gone (built).

## Open questions

### Mounted classes

Two models:

1. **A class family per mount type.** Horses unlock the horse classes, pegasi the
   flying classes, drakes a new set. This needs many classes, and each new species
   adds more.
2. **Shared mounted classes.** The mount supplies the move type and tags, as races
   already do with movement overrides. A display name per class and mount type pair
   keeps the flavor (Gendarme on a pegasus shows as "Whitewing"). This adds variants
   like kelpies and unicorns without class bloat.

Leaning: shared classes, maybe split into a **ground set** (horse, drake, variants)
and an **air set** (pegasus, later griffon or wyvern). Flying changes play much more
than a horse variant does (terrain stops mattering, bows deal x3), so pegasi may need
their own classes. *Settled 2026-10-18: model 1, a class line per family, kept to one
to three classes by rider rules (built 2026-10-19).*

Also to decide:
- The mounted equivalent of every foot class (Mage, Monk, Rogue, Corsair,
  Brute, Guard, Sentry...), or which ones can't mount.
- Promotion must give the same result in either order: promote then mount, or mount
  then promote. Classes that share a promotion (Axeman and Brigand → Berserker)
  need care.
- Whether some class and mount pairs are banned (a Guard on a pegasus).

### Stats

- ~~Whether INT and MP are halved~~: INT stays halved, on purpose: mounted mages
  should be worse than foot ones (decided 2026-11-05). MP is the rider's own.
- ~~How HP works if a rider is dismounted mid-battle (Loyal)~~: the rider's own HP
  pool, which is also what it uses while mounted (decided 2026-11-07).

### Mount survives the rider (capture)

Decided and built 2026-11-10 (step 14 in [mounts_roadmap.md](mounts_roadmap.md)), but for
mounts placed by a chapter and the carried-unit cases. A player's Spooked mount acts at
the end of the player phase, after the player had the chance to Soothe it. A riderless mount earns EXP as a mount
(decided 2026-11-11): its record gains it, by the mount EXP formula and its own growths,
and the unit takes on its level-ups. Its level-up window shows HP and MP too.

- **Unhorse**: the rider dies and the mount stays riderless on that tile. A passive
  skill with no command of its own (decided 2026-11-10), granted by the Jousting Lance
  while equipped. The Pike doesn't have it, for now.
- **Free Spirit** (a mount skill) and **Farewell** (a rider skill) do the same thing
  (decided 2026-11-11): however the rider falls, the mount stays riderless and Spooked.
  Not under Loyal or Inseparable.
- **Rider-only deaths** (decided 2026-11-11): a status that harms the rider alone
  (`spares_mount` in statuses.cfg: Poison) always leaves the mount, skill or not,
  unless Inseparable.
- **Beast Tamer** (the Beastmaster's innate skill, decided 2026-11-11, reworked
  2026-11-12): Tame reaches a foe's Beasts too (see Tame). Riding one still waits
  until it's tamed.
- **Creatures** (Beast and Steed classes, decided 2026-11-11) can't Visit, Talk or
  Soothe: the commands show greyed out. They can't Tame either.
- **Items** (decided 2026-11-11): a player's riderless mount sends what it carries to
  the convoy when one of the player's units rides it, or at the chapter's end. Outside
  a campaign there's no convoy, and riding it loses them.
- **Last Resort** (decided 2026-11-11): Loyal, the rider's. It sacrifices its mount
  to survive a fatal blow, and its biography says "Sacrificed" where Loyal's says
  "Lost". With both, it counts as Loyal. Inseparable switches it off.
- **On a lethal blow**, in order: Inseparable (both fall), Loyal or Last Resort (the
  mount falls, the rider lives), Unhorse, Free Spirit or Farewell.
- **A rider who survives** being unhorsed: no way to do it is planned, so it isn't
  built. If one comes, the mount keeps the tile and the rider lands next to it.
- **The riderless unit** stays in its faction, at its own full HP. Its race is its
  species; its class is Beast if the species has a natural weapon, Steed if not.
- **Spooked** (a status, until cured): out of the player's control. Steeds flee toward
  the map edge; Beasts attack the nearest unit of any side, like Berserk. Status cures
  remove it. A mount freed during its own side's phase counts as having acted. Spooked
  mounts don't block a rout, and a loose player steed doesn't count as a survivor for
  defeat.
- **Mounts placed by a chapter** (default AI not built: they act on their roster AI):
  Beasts fight and Steeds flee by default; the map can set any other AI for them.
- **Soothe and Tame split by side** (decided 2026-11-12): Soothe is for mounts of a
  friendly side (the unit's own, green allies, unprovoked neutrals), Tame for the rest.
- **Soothe** (command, any unit but creatures): ends Spooked on an adjacent mount of a
  friendly side. It stays on its own side and can act this phase.
- **Tame** (command, any unit but creatures; built 2026-11-11 for Beast Tamer, opened
  to everyone 2026-11-12): an adjacent creature of a mount species (a Beast or Steed,
  not a transformed shapeshifter) of a side that isn't friendly, wild or riderless, not
  a boss. Anyone Tames a Steed. With Beast Tamer, Beasts too: a Spooked one at any HP,
  else at half HP or less; next to one above that, the command shows greyed out. It
  calms down and joins the tamer's side, and like a recruit it can act right away; a
  unit it carried is set down first. A wild one gets a mount record made then
  (Mounts.from_creature: its name, unless generic, gender, level and stats up to a
  mount's caps; growths and traits rolled for its species). Later: a chance that grows
  with both units' stats and levels and the creature's lost HP, in place of the flat
  threshold.
- **Who can be approached** (Soothe, Ride): defenseless mounts (Steeds) and friendly
  ones. This goes by species, so transformed units never qualify.
- **Ride** (command, units on foot): mounts it there and then, as the class the rider
  picks when there's more than one. Next to mounts that won't take the unit, the
  command shows greyed out with the reason.
- **After the chapter**: a player-side riderless mount still on the map goes to the
  stable. One that flees the map is lost. An enemy's mount nobody tamed is gone.
- Still open: other sources of Unhorse, whether enemies can Soothe or remount, and the
  carried-unit cases in [todo.md](../todo.md).

### Other

- **Boats as mounts**: leaning no. Ship classes already outrank every racial
  movement but Spirit, and boats don't fit raising, renaming, gender or mount EXP. Could come
  back later as a separate "vehicle" idea tied to Rescue.
- **Raising** between chapters (training in the stable, feed items). Each feed item
  gives its own EXP; the first one gives a full level (decided 2026-11-05).
- **Buying** (built 2026-11-06): **Ranches** on maps and in prep sell unique steeds with a
  full preview; a buyer on the map can ride one or send it to the stable (see
  [economy.md](economy.md)).
- **Breeding** (possible later; compatibility rules in the species roster proposal): two mounts produce a foal that inherits growths or
  skills. Mount gender would then matter.
- **Mount skills** depend on the skill system from the feature list.

## Dependencies

- Hidden unit gender (pegasus rule).
- Skill system (Loyal, other mount skills).
- The new `drake` move type.
- The "mounted-class penalty" in [races.md](races.md), which Equine ignores, still
  needs a definition. It may or may not be the mount stat rules above.
