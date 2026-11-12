# Classes (design notes)

Reference for the class system (`scripts/classes.gd`, data in `data/classes.cfg`): what each class is for and
the rules that shape them. Races are in `docs/races.md`, mounts in
`docs/mounts.md`, skills in `docs/skills.md`.

## Principles

- **A class is readable from its map sprite.** Seeing one should tell the player a
  decent bit about the unit: which weapons it might wield, roughly what its stats
  look like, what threat or utility it brings, and how to counter it.
- **A class is a unit's gameplay identity**: what it can and can't do. That's why
  free reclassing doesn't exist.
- **Classes are gameplay abstractions**, not in-world institutions or professions.
- **Names** (renamed 2026-10-25; old ids in `data/renames.cfg`): one word, naming a
  combat archetype rather than a job or story role. Self-explanatory where possible.
  Tier 1 names are simple but each has its own identity (Archer, Footman; a bare
  "weapon-man" only where that is itself an archetype, like Swordsman). Tier 2
  names sound stronger and more specialised; obscure is fine there (Paviser,
  Cataphract). Ordinary words are fine even if Fire Emblem uses them, but not its
  signature coinages. At most one "(mount)-rider" name.
- **Foot vs mounted:** keeping a unit on foot gives better stats and skills;
  mounting gives mobility, and with it utility.

## Reclassing

The only reclassing available by default:

- **Promotion** (in prep, from Lv 15, keeps the level).
- **Mounting** (in prep): every unit has a foot and a mounted configuration. The
  player weighs not only the unit's usefulness in each, but also the skills it
  will learn by being raised in that class.

Planned: a costly, out-of-the-way reclass for players who really want it, like
FE Fates' seals.

### Foot and mounted classes (built 2026-10-19)

- **Base tier:** the mounts decide (built 2026-10-19, see [mounts_roadmap.md](mounts_roadmap.md)
  steps 1-2): each mount family's `line` maps a weapon to the mounted class a rider
  with it becomes (on a horse, every sword user is a Gallant), and its rider
  rules (tags, tier, gender) say who may ride at all. A new foot class rides whatever
  matches its weapons. A roster entry may override the pairing for a special
  character (`"mounts"`).
- **Promotion picks only the current configuration's branch.** A unit on foot picks
  among its foot class's promotions; a mounted unit picks among its mounted class's.
  One decision at a time.
- **The other branch is picked the first time the unit switches** (mounts or
  dismounts in prep): prep asks for its promoted class then. The choice is
  permanent, like a promotion. A unit that never switches never has to choose.
- So foot and mounted classes each have their own `promotes_to`, and the mounted
  tree is independent of the foot tree (the Jouster can promote into Paladin directly).
- The unit keeps both classes (foot and mounted, the second possibly not chosen yet);
  both are saved. A unit remembers its tier 1 foot class (`base_class`; a roster's
  promoted class uses the first class that promotes into it, or the roster's
  `"base_class"`) and the promoted class picked in each configuration (`branches`:
  "foot" and each mount family). A unit can ride several families, each picked once.
- **Special classes don't promote**, and riding doesn't change that: a mounted
  Performer stays a Gallant.

Decided while building (revisit freely):
- **Promotion bonus:** stats are the rider's own, so the bonus is applied once, by
  the class picked at promotion. The branch picked later gives no second bonus.
  Fine if promotion bonuses stay similar across classes.
- **Losing the mount mid-battle (Loyal)** when the foot branch isn't chosen yet:
  the first promotion listed, for good. No asking mid-battle.
- **The later pick is free:** any promotion of the other configuration's base class,
  whatever was picked first.
- **Old saves** rebuild both from the unit's foot class; a mount it can't ride any
  more (a Swordsman on a pegasus) goes back to the stable.

### Split promotions (under consideration)

A base class may promote into one of two classes. Only where a second identity
exists, not for symmetry. Ideas so far are in the promotion tree below.

## Skills

- **Innate skills are the class's identity.** Base classes get few, low-impact ones;
  strong skills belong to promoted classes (or personal skills and scrolls).
- **Learned skills (Lv 10) are small rewards** for sticking with a class. A promoted
  class's innate skills are never upgrades of a base class's learned skill.
- **Enemy consistency:** class skills end up on enemies, so they must not change
  damage or attack speed depending on who initiates, and no damage procs. Numbers a
  player checks on their turn must still hold on the enemy phase. (Coup de Grâce on the
  Assassin is an accepted exception.) Defensive procs (Aegis, Miracle) are fine.
- No ally auras as class skills, innate or mastery (Fortify, Charisma).
- Terrain movement (Forester, Swimming, Climbing) is innate, and promoted classes
  keep it.
- Skill names are placeholders.
- **Mastery skill** (agreed 2026-10-25): every promoted class, and every special
  class (they don't promote), teaches one at Lv 20.
  Since promotion keeps the level, promoting late delays it (learned skills cap at 5,
  `Skills.LEARNED_CAP`). It's the reward for reaching the class's apex, so it makes
  the class's fantasy come together: it completes the kit, or it's thematically
  awesome. Never a big downside attached, and no auras.

Proposed:
- **Which class teaches:** the one the unit is in when it reaches the level, mounted
  or not. So mounted classes need their own Lv 10 skills (they have none yet).

### Foot class skill lineup (agreed 2026-10-25)

Most of it isn't in the data yet: **built** marks what is, *(new)* a skill that
doesn't exist yet. Numbers are first drafts.

**Tier 1** (innate, Lv 10):

| Class | Innate | Lv 10 | Status |
|---|---|---|---|
| Swordsman | – | Speed +2 | built |
| Footman | – | Open Ground | built |
| Axeman | – | Strength +2 | built |
| Archer | – | Skill +4 | built |
| Rogue | Steal, Lockpick (no Forester: the Tracker owns forests) | Evasion | built |
| Corsair | Swimming, **Loot** | Sea Legs | built |
| Brute | Climbing, **Loot** | Highlander | built |
| Tracker | Forester | Ambush | built |
| Guard | – | Defense +2 | built |
| Sentry | – | Max HP +5 | built |
| Mage | – | Magic +2 | built |
| Monk | – | Max MP +5 | built |
| Occultist | **Hex**: +15 Hit with status spells | **Blood Magic** | built |
| Performer | Dance | Footwork; Lv 20 **Encore**: once per turn, after Dancing, it can Dance a second ally (it still gets no action back itself) | built |
| Flagbearer | Inspire | **Muster**: Inspire reaches 2 tiles; Lv 20 **Hold the Line**: every ally it Inspires is cured of its statuses (all but Petrify, which still needs Restore or a Panacea) and becomes Unbroken (a new status: immune to new statuses until the start of the next player phase) | built |

Loot: plunders chests (no key needed) and villages. A player who loots a village
ruins it for its `loot_gold` (300 by default) instead of its visit reward. Enemies
loot villages only with the skill; chests, with it or a way to open them.

**Tier 2** (innate, Lv 20 mastery):

| Class | Innate | Mastery | Status |
|---|---|---|---|
| Swordmaster | Crit +20 | **Flow**: after defeating a foe, +20 Avo until its next turn | built |
| Hoplite | Impale | **Discipline**: +10 Hit, Avo, Crit and Crit avoid | built |
| Gladiator | Climbing, Solo Fighter, Loot | **Crowd Pleaser**: each foe it defeats gives +2 STR and AGI until the start of its next turn (stacks) | built |
| Berserker | Climbing, Wrath, Loot | **Fury**: each strike it misses in a fight gives its next strike +15 Crit | built |
| Marksman | Bow Range +1 | **Precision**: its in-battle hit chance above 100 (before the cap) becomes Crit, one for one | built |
| Assassin | Forester, Steal, Lockpick, **Killing Machine**: doubles Crit | **Coup de Grâce** (reworked from DEX/4%): a quarter of its crits kill outright; bosses are immune | built |
| Phantom | Steal, Lockpick, plus something once Steal is rebalanced | Pathfinder | built, minus the open innate |
| Swashbuckler | Swimming, Pass, Loot | **Celerity**: +1 MOV (for now) | built |
| Mariner | Swimming, Loot, **Boarder**: +20 Hit against foes that get DEF or Avo from their tile | **Harpoon**: +1 max range with spears (the trident thrown) | built |
| Huntsman | Forester, Brawn | **Big Game**: +5 Atk and +15 Hit against mounted foes and beasts, monsters once they have a tag (numbers open) | built |
| Juggernaut | Warding | **Unstoppable**: immune to statuses; can't be Shoved or Dragged Back | built, minus Drag Back (it doesn't exist yet) |
| Vanguard | Triangle Adept | **Master at Arms**: when attacked, switches to the weapon that wins the triangle | built |
| Paviser | Bulwark | **Mantlet** (Aegis's effect, renamed): DEX% chance to halve damage from foes at range | built |
| Sorcerer | Spell Range +1 | **Spellburn**: +1 Crit per missing MP (its magic defence is its current MP, so it trades defence for offence as it casts; +1 per 2 if too strong) | built |
| Chaplain | **Exorcism**: effective (x3) against the undead | **Prayer** | built |
| Wizard | **Mana Thrift**: spells cost half their MP (rounded up) | **Double Cast**: once per turn, casts a second spell | built |
| Warlock | **Hex** (for now) | **Martyrdom**: at half HP or less, +50 Hit with status spells (casting through Blood Magic gets it there) | built |

Decided along the way: Spellburn raises the unit's Crit on every attack, not only
spells. Big Game counts mounted foes and beasts until monsters get a tag. Enemy
Assassins move to Killing Machine and the crit-based kill too. Looting needs the Loot
skill on either side (an enemy of another class that loots gets it as a personal
skill); a player who loots a village gets gold (the village's own amount, or a
default), not its visit reward.

### Build plan

In phases, a commit after each:

0. **Data only:** the Rogue and Phantom drop Forester; Lv 20 Celerity (Swashbuckler),
   Prayer (Chaplain, no longer innate), Mantlet (Paviser: Aegis's effect, renamed),
   Discipline (Hoplite) and Big Game (Huntsman); the Occultist's Blood Magic moves to
   Lv 10.
1. **One skill key or condition each:** Killing Machine (crit multiplier), the
   crit-based kill (a proc on crit, replacing Coup de Grâce), Precision (hit chance above
   100, before the cap, becomes Crit), Spellburn, Mana Thrift (one function for a
   spell's cost: the menu, the forecast, the AI and payment all read `spell.mp` today),
   Exorcism (a skill granting effectiveness, through the check weapons use), Hex (a
   "casting a status spell" condition), Muster (Inspire range), Unstoppable (immune to
   every status, can't be Shoved; Drag Back immunity once Drag Back exists).
2. **Temporary buffs as statuses** (statuses are already skill sources): statuses that
   end at the start of the unit's next phase, stacking statuses, and an after-combat
   "give myself a status on a kill". Then Flow, Crowd Pleaser and Hold the Line
   (cures, plus the Unbroken status) are mostly data.
3. **Combat flow and turns:** Fury (misses tracked per fight; the forecast shows the
   base Crit), Master at Arms (a defending Vanguard switches weapons before the fight,
   and the attacker's forecast shows it), Encore and Double Cast (the command comes
   back once per turn; player units only at first, the AI ignores them), Loot (a player
   command, loot gold for villages, enemy looting gated on the skill).

Waiting on other work: the Phantom's extra innate skill (the Steal rebalance) and
Unstoppable's Drag Back immunity (Drag Back). Each phase also covers tests, status
screen and glossary text, and the translation template.

## Stats

- Caps depend on the campaign (`Campaign.RULES`): uniform (Thracia: every stat but
  HP and MP at 20, MP 40) or by class (GBA: HP 80, MP 60 and LCK 30 for every class,
  the rest per class). A class's `caps` lists only what differs from 20.
- Class caps (agreed 2026-11-02, foot promoted and special classes; mounted classes
  to decide): STR, INT, DEX, AGI and DEF, each from 20 to 30 (a few may break 30
  later). Not balanced by totals. Trends: special classes and the rogue family get
  the lowest or most lopsided caps; heavy classes the highest, then weapon specialists
  (one weapon type), with the bow-locked Marksman favored most. INT is also
  intelligence: physical classes have it by character (Flagbearer, Performer 25),
  and casters can have STR. Anchors: Marksman DEX 30, Swordmaster AGI 30, Juggernaut
  DEF 30, Berserker STR 30, Phantom STR 20, Assassin DEF 20. Tier 1, trainee
  classes and the Galley and Wraith keep 20s. Mounted classes: see docs/mounts.md.
- Merchant (not built yet), when it is: STR 25, INT 25, DEX 25, AGI 23, DEF 23.
- Promotion bonuses are per class (`data/promotion_bonuses.cfg`).
- Class growths: not decided.

## Foot classes

Your run-of-the-mill, reliable units: mostly good combat stats.

### Swordsman → Swordmaster

- **Swordsman:** the fast duelist. Hits often, dodges, low power. Lv 10 Speed +2.
- **Swordmaster:** high risk, high reward. Very high crit and AGI, weak defenses
  (it survives by dodging) and unremarkable attack (it kills with crits and personal
  procs), but very good at both. The hype-moment, aura class. Innate Crit +20.
- Open: a slower, sturdier sword class (FE's Mercenary to the Swordsman's
  Myrmidon). **Fencer** is one idea; the name fits best if its sturdiness comes from
  parrying and countering.

### Footman → Hoplite or Gladiator

- **Footman:** FE's Soldier. The all-rounder, and the most common enemy. Lv 10 Open
  Ground (+Avo on open terrain).
- **Hoplite:** almost a reward for sticking with the most boring class. Good,
  balanced stats, especially DEF and DEX. Impale punishes mounted units.
- **Gladiator** (added 2026-10-25, shared with Brute): the arena duelist. Adds axes; Loot, Climbing (from
  the Brute) and Solo Fighter (+Hit and Avo with no ally adjacent), so it shines
  one-on-one, away from the line.

### Axeman → Berserker or Huntsman

- **Axeman:** raw power, less accuracy. Closer to FE5's Axe Fighters than to GBA FE's
  Fighters. Lv 10 Strength +2.
- **Berserker** (shared with Brute): see Brute.

### Archer → Marksman

- **Archer:** ranged chip damage and anti-air. Among the strongest player-phase units,
  to make up for rarely countering on the enemy phase: good stats all round,
  especially DEX, decent AGI and STR. Lv 10 Skill +4. Planned: Forester, and **Keen
  Eye** (more sight in fog of war, once fog exists).
- **Marksman:** the best player-phase unit. Bow Range +1 lets it avoid almost all
  counterattacks while supporting defensive formations and terrain. Very good stats.

## Scouts

Alternatives to the plain foot units, with different stat focuses and a terrain
they cross well. They open up map design, and appear more on the enemy side.

### Corsair → Swashbuckler or Mariner

- **Corsair:** FE's Pirate, with swords so it doesn't overlap the Brute. Swimming;
  Lv 10 Sea Legs (+Hit on water).
- **Swashbuckler:** a movement specialist among foot units. Adds axes; Swimming,
  Pass, Loot. Could also be a Fencer promotion if Fencer exists.
- **Mariner** (added 2026-10-26, name provisional): the Corsair's sturdy road, where
  the Swashbuckler is the agile one. Swords and spears (a trident); Swimming, Loot, and Boarder
  (+20 Hit against foes that get DEF or Avo from their tile: it storms dug-in
  positions, on any map); masters Harpoon at Lv 20.

### Brute → Berserker or Gladiator

- **Brute:** FE's Brigand. Low hit but high HP: good early-game enemies. Climbing;
  Lv 10 Highlander (+Hit on hills and mountains).
- **Berserker:** high risk, high reward. As a player unit, ideally like FE6's
  Berserkers: either they miss, or they one-shot. Climbing and Loot (from the Brute), Wrath.

### Tracker → Huntsman or Assassin

- **Tracker:** a woodland bow user (originally imagined as a bow-using rogue).
  Forester; Lv 10 Ambush (+Hit in forests). Overlaps the Archer; kept separate for
  now, to revisit.
- **Huntsman:** imagined as FE's Warrior: a big class with heavy base damage, hence
  bows and axes; its promotion bonus is mostly HP and STR. Forester, Brawn. Shared with
  the Axeman (2026-10-25).

## Rogues

Not scouts so much as specialized utility units: a specific role rather than
combat.

### Rogue → Assassin or Phantom

- **Rogue:** Steal and Lockpick are unique utility and should feel very impactful.
  In level design, enemy thieves are anti-turtling incentives: they grab treasure and
  flee, so the player has to pick up the pace. Lv 10 Evasion. (No Forester since
  2026-10-25: the Tracker owns forests.)
- **Assassin:** makes Rogues more combat-viable, though far from reliable. Their main
  value is still the Rogue skills; Coup de Grâce is something of a gimmick. Adds bows.
  Idea: **Killing Machine** (doubles crit) for a low-damage, high-crit identity
  (keep it distinct from the Swordmaster's crit-and-dodge).
- **Phantom** (added 2026-10-25; the Trickster idea): all-in utility, the Rogue's
  other road. Swords only, like the Rogue; keeps Steal and Lockpick, and
  masters Pathfinder at Lv 20 (every tile costs 1 MOV), the first Lv 20 skill.

## Armor

The clearest roles of all: very tanky enemies with clear weaknesses, and reliable
tanks that can take a hit on the player side.

- **Guard:** enemy-phase focused, placed in the path of melee units. Lv 10
  Defense +2.
- **Sentry:** player-phase focused, very safe chip damage, with built-in counterplay:
  it can be surrounded when alone. Lv 10 Max HP +5.
- **Juggernaut** (shared): more of the same, able to fill both roles. Spears, axes,
  bows; Warding (+magic defense).
- **Vanguard** (added 2026-10-25; Guard's second promotion): the armoured line
  fighter. Spears, swords, axes: the whole triangle, so it can always pick the winning
  side of it, and Triangle Adept doubles the triangle's effects (both sides').
- **Paviser** (added 2026-10-25; shared by Archer and Sentry): the
  armoured archer behind a pavise. Bows, swords, spears; Bulwark (+5 DEF against
  adjacent foes) covers the archer's weak spot up close, with fixed numbers (it had
  the Pavise proc at first).

## Casters

Staves are some of the worst weapons, leaving casters fairly helpless on the enemy
phase, but they bring a ton of utility from spells. **Spells belong to the unit,
not the class.** Mage and Monk differ in flavor, skills and maybe stat
distribution, not in what they can cast.

- **Mage:** the aggressive one, INT-focused. Lv 10 Magic +2.
- **Monk** (renamed 2026-11-05 from Cleric; also once called Priest): the defensive,
  utility one, max-MP-focused. Lv 10 Max MP +5.
- **Occultist** (added 2026-10-23 as Shaman): the dark mage, for cultists and the
  like. Blood Magic: short on MP, it pays the rest of a spell's cost in HP (never its
  last HP), which also leaves it at low MP, so open to magic. Promotes into Sorcerer
  or Warlock.
- **Sorcerer** (adds swords; Spell Range +1) and **Chaplain** (adds spears; Prayer):
  more of the same.
- **Warlock** (added 2026-10-28; the Occultist's own promotion, beside the Sorcerer):
  staves only, status spells and a self-sacrificial game plan; the highest-HP caster
  (+6 HP on promotion). Hex (for now); Lv 20 Martyrdom.
- **Wizard** (added 2026-10-25; Mage's and Monk's second promotion): the pure
  caster. Staves only; Mana Flow (+1 MP a turn), so it casts more often.

## Special classes

They don't promote (for now) and are defined by one special function; their
learned skills enhance it.

- **Performer:** Dance refreshes an ally so it can move again. Lv 10 Footwork.
  - **Duet:** Dancing an ally that can also Dance (and has acted) doesn't refresh
    it. Instead, every ally next to either dancer is refreshed. Dancers caught in
    that area join the troupe and extend it, so the effect chains. The troupe
    itself is never refreshed. That is the one rule that stops two dancers from
    refreshing each other forever: each Duet costs one dancer's action and gives
    no dancer an action back. There is no other limit. Setting up a Duet takes
    careful positioning and at least two deployment slots, and that is the cost.
- **Flagbearer:** Inspire buffs adjacent allies.

Open: whether they can mount.

## Trainees and civilians (tier 0)

Added 2026-11-01. Civilians first: cutscene characters, NPCs and villagers to protect,
and the odd trainee unit. Sprites in `art/map_sprites/trainees.ase`.

- **Names say who the person is**, never a combat role (the exception to the naming
  rule above): the weapon is incidental. Gendered names are fine where the sprite
  is (the Lass's skirt, the Lady's dress).
- **Promotion:** into tier 1 from Lv 5 (`Classes.TRAINEE_PROMOTION_LEVEL`), or from
  Lv 15 straight into one of its own tier 2 classes (`skips_to`), which may lie
  outside its tier 1 classes' trees. Skipping gives both promotion bonuses (the
  tier 1 class's and the tier 2's), and its base class becomes its tier 1 class
  that leads there (or the first that does). Promoting into tier 1 late misses that
  class's Lv 10 skill: that's the trade-off.
- **They ride nothing.**
- **Skills** (2026-11-01): no innate ones. A Lv 10 skill that a unit promoting
  early trades for its tier 1 class's, and a Lv 20 mastery meant to be stronger than
  average: the kind of skill worth staying a trainee for, so that a Swordmaster or
  Assassin carrying it instead of its own mastery is a reward. A unit that stays to
  Lv 20 and then promotes never reaches Lv 20 in its tier 2 class, so it trades that
  class's mastery for the trainee's. Learned skills are kept for good.

| Class | Lv 10 | Lv 20 |
|---|---|---|
| Forager | **Forage**: Waiting in a forest finds a Potion, Antidote or Ether (each tile once a map) | open (Bounty, a better Forage, was too weak) |
| Lass | Flee | **Underdog**: +40 Crit against foes in promoted classes |
| Rascal | Cornered | Unbreakable |
| Urchin | Forgettable (weak; kept for now) | **Scamper**: Canto on foot (for now) |
| Lady | Pristine | Healer |
| Farmhand | **Hale and Hearty** (name wip): Waiting without acting restores 20% HP | open |
| Woodcutter | Woodsplitter | **Cleave**: +Crit equal to half the target's current HP (rechecked each strike, so a follow-up after a hit gets less) |
| Gent | open | Dazzle |
| Elder | **Meditation**: Waiting without acting restores 30% MP | open (needs to be far better than Precognition) |

Turned down: Bounty, Steal (Urchin: too weak, and an Urchin can still become an
Assassin), Battle Turner (Farmhand), Pompous (big downside, so not for a class),
Well-Heeled (a personal skill), Poise (too weak), Precognition (Elder), Tireless and
Dig In (Farmhand), Lore and Gathered Power (Elder), Cleave as "hits a second foe", and Atk from the foe's HP (no class skill grants Atk directly).
Waiting means the Wait command with nothing else done that turn (moving and trading
are fine); an enemy that only moves rests too.

| Class | Weapon | Sprite | Tier 1 (Lv 5) | Tier 2 (Lv 15) |
|---|---|---|---|---|
| Forager | Bow | hooded youth | Archer, Tracker | Marksman, Huntsman |
| Lass | Spear | girl in a skirt | Footman, Guard | Mariner, Hoplite |
| Rascal | Axe | boy | Axeman, Brute | Gladiator, Vanguard |
| Urchin | Sword | street kid | Rogue, Corsair | Assassin, Swordmaster |
| Lady | Staff | woman in a dress | Mage, Monk | Chaplain, Wizard |
| Farmhand | Spear | farmer with a pitchfork | Footman, Guard | Mariner, Paviser |
| Woodcutter | Axe | | Axeman, Brute | Huntsman, Vanguard |
| Gent | Sword | man with a cane | Swordsman, Corsair | Swashbuckler, Phantom |
| Elder | Staff | | Monk, Occultist | Wizard, Warlock |

Open: Forager is a placeholder name; the second tier 2 picks marked "?" in the first
draft (Hoplite, Vanguard, Swordmaster, Paviser); a bow civilian for the empty sprite
cell; whether the Gent's second tier 1 is Corsair or Rogue.

## Mounted classes

Mounted utility by default, but not the stats or utility of foot units. Each mount
family has its own class line (see [mounts.md](mounts.md)); variants within a family
(a Kelpie, a Destrier) share it. The species sets movement and tags. All get Canto
for now, except Beasts (Forester instead; Drag Back once it's designed) and the
Mahout. Mounted classes have no Lv 10 skills yet. The new families' lines
(2026-10-19) follow mounts.md's family table, "?" guesses included.

**Horse:**

| Base | Weapons | Rides for |
|---|---|---|
| Gallant | Sword | Swordsman, Rogue, Corsair, Performer |
| Jouster *(was Cavalry)* | Spear | Footman, Flagbearer |
| Charger *(was Outrider, before that Raider)* | Axe | Axeman, Brute |
| Outrider *(was Nomad)* | Bow | Archer, Tracker |
| Wayfarer *(renamed from Battlemage)* | Staff | Mage, Monk, Occultist |

| Promoted | Weapons | Notes |
|---|---|---|
| Chevalier | Sword, Spear | The plain, quintessential mounted class |
| Hussar | Bow, Spear | |
| Cataphract *(replaces Warlord)* | Axe, Spear | Heavy and mounted: a niche apart from the Chevalier. Moves as a horse but counts as heavy too (`tags`: Pike and Hammer both effective) |
| Ravager | Bow, Axe | Mounted equivalent of Berserkers and Huntsmen |
| Paladin | Spear, Staff | Promotes from Jouster and Wayfarer |
| Spellknight | Staff, Sword | Mounted Sorcerer |
| Sagittary | Sword, Bow | Promotes from Gallant and Outrider |
| Harbinger | Axe, Staff | Armored: counts as heavy, like the Cataphract. Promotes from Charger and Wayfarer |

**Pegasus** (female spear users): Flier (Spear; rides for Footman, Flagbearer) →
Whitewing (Spear, Sword) or Skysinger (Spear, Staff). These replace the old display
names (a Jouster, then called Cavalry, on a pegasus used to show as "Flier").

**Drake** (axe users): Drakerider (Axe; rides for Axeman, Brute) → Dragoon (Axe, Spear)
or Scaleknight (Sword, Axe; counts as heavy).

**Camel** (staff users; added 2026-10-31): Pilgrim (Staff; rides for Mage, Monk,
Occultist) → Magus (Staff, Bow) or Faris (Staff, Sword). The Magus is the scholarly
caster, both of its weapons at range; the Faris is the holy warrior, a healer who
fights up front (the Spellknight's weapons, but leaning Monk rather than Sorcerer).
Camels move as a `camel`: sand and dunes cost 0.7, like a path; everywhere else, as a
horse. Weak to Pikes, like horses (the Horse tag). Mounted classes have no skills beyond Canto yet.

**Beast** (wargs and bears): Packrunner (Bow; rides for Archer, Tracker) → Alpha (Bow,
Axe) or Beastmaster (Spear, Bow). Forester (from the mount), no Canto. Bears take promoted riders
only and give Beastmasters only (the Bear variant's own line).

**Promoted riders only.** These families' lines point straight at a promoted class,
so only promoted riders wielding that weapon get it.

| Family | Class | Weapons | Rides for |
|---|---|---|---|
| Thestral | Reaper | Axe | Berserker, Swashbuckler, Huntsman |
| Gryphon | Stormer | Sword, Axe | Swordmaster, Assassin, Swashbuckler, Sorcerer |
| Elephant | Mahout | Bow | Marksman, Assassin, Huntsman |
| Beast (bears) | Beastmaster | Spear, Bow | Marksman, Assassin, Huntsman; on a warg, Marksman and Huntsman can also pick Alpha, through their tier 1 class |

### Mounted class skill lineup (built 2026-11-02, horse, pegasus, drake and camel tier 1s)

Everything in the table is built. Still open: the pegasus, drake, camel and beast
promotions, the Packrunner, and the promoted-only mounts (Reaper, Stormer, Mahout).
Mounted tier 1 skills are meant to be very low impact, so a
skill that only helps on the unit's own phase is fine there. Horse Lv 10 skills each
name a kind of ground the horse handles well.

| Class | Innate | Lv 10 / Lv 20 |
|---|---|---|
| Jouster | Canto | **Charge**: +3 Hit per tile moved this turn (moves take the shortest path, so tiles moved can't be padded) |
| Gallant | Canto | **Dressage** *(name tbd)*: a Swimming-style ratio on indoor tiles (floor, carpet, throne, stairs). The 1 MOV floor makes it do next to nothing on foot, as intended |
| Charger | Canto | **Battering**: effective against breakable tiles (map `tile_hp` overrides still count) |
| Outrider | Canto | **Rough Rider** *(name tbd)*: about 0.9 on a wide range of rough tiles; the generalist counterpart to Forester and Climbing, and stacks with them |
| Wayfarer | Canto | Luck +4 |
| Flier | Canto | **Aloft**: +15 Avo over water, mountains, fences (cracked ones too), fallen trunks and the abyss |
| Pilgrim | Canto | **Mirage**: +15 Avo on sand and dunes |
| Drakerider | Canto | **Low Profile**: +15 Avo against bows (pygmy drakes ride close to the ground) |
| Packrunner | Forester (from the mount) | **Pack Hunter**: +10 Hit and Avo with an ally next to it |
| Chevalier | Canto, **Escort**: no DEX/AGI halving while carrying | **Gallop**: Canto with full MOV |
| Ravager | Canto, Loot | **Cutthroat**: +20 Crit against a foe that can't counter it (out of range, no weapon, asleep...) |
| Hussar | Canto, **Forced March**: Waiting without having acted (moving is fine) gives +2 MOV until the end of its next turn | **Full Tilt**: +2 Crit per tile moved this turn |
| Cataphract | Canto, **Brace**: +4 DEF against mounted foes | **Barding** (built: the Warding Charm's skill, renamed from a second "Warding"): effective weapons and spells aren't effective against it |
| Sagittary | Canto, Far Shot | **Longshot**: on its own phase, ranged attacks (any weapon or spell that reaches 2 or more) get +1 max range, so a 1-2 knife or a spell gains too. It stacks with the Marksman's Bow Range +1: a Marksman that mounts, masters the Sagittary and dismounts reaches +2 on its turn |
| Spellknight | Canto, **Syphon**: recovers 1 MP for every 2 damage its weapons deal in a fight (MP is also its magic defense) | **Duality** *(Ignis renamed, name tbd)*: DEX% chance that a weapon strike adds half its INT, or a spell half its STR |
| Harbinger | Canto, **Dread**: foes fighting it get -10 Hit, -10 Crit and -10 Crit avoid | **Lifetaker**, reworked: 50% HP after any kill, on either phase (it was player phase only; no other unit has it) |
| Paladin | Canto, **Shared Blessing**: healing an ally with a spell heals itself by as much | **Holy Strike** *(for now)*: its weapon strikes target the lower of the foe's DEF and magic defense |

Deadeye (+Crit at range) is wanted in the engine, but not for the Sagittary.

Other families (built 2026-11-02):

| Class | Innate | Lv 20 |
|---|---|---|
| Alpha | Forester (mount), **Pragmatist**: +10 Hit and Crit against foes at half HP or less | **Feast** (Sol renamed; kept for now, the user is unconvinced): DEX% chance to heal by the damage dealt |
| Whitewing | Canto, **From Above**: its weapon strikes and spells ignore the target's terrain DEF and Avo | **Skydance** *(name for now)*: +30 Avo against foes with less AGI (may be too strong; to see in play) |
| Skysinger | Canto, **Skysong** (FE's Imbue): recovers HP equal to its INT at the start of its turn | **Heavenly Casting** *(name for now)*: foes can't counter its spells |
| Dragoon | Canto, **Wyrmbane**: +5 Atk against reptiles and dragons | **Rend**: its weapon strikes ignore a quarter of the foe's DEF |
| Scaleknight | Canto, **Ironscale**: 2 less damage from each weapon strike | **Tail Slam**: DEF% chance that a weapon strike adds half its DEF |
| Magus | Canto, **Mana Flow**: +1 MP at the start of each turn | **Mana Burn**: each hit it lands (weapon or spell) takes MP from the target, half the damage, and gives it that MP |
| Faris | Canto, **Sacred Blade**: its weapon strikes count as Light (the undead are weak to it) | **Divine Protection** *(for now)*: LCK% chance to take no damage from a weapon strike |
| Stormer | Canto, **Dogfighter**: +15 Hit and Avo against fliers | **Raking Talons**: when it initiates against a foe it doesn't double, each strike hits twice (like a brave weapon) |
| Reaper | Canto, **Reap**: +15 Crit against foes at half HP or less | **Death's Toll**: DEX/4% chance that a hit kills outright (not bosses); the original Coup de Grâce, beside the Assassin's crit-based one |

Open: the Beastmaster (waits for capture and taming) and the Mahout (waits for a
couple of missing mechanics; Howdah, carrying 2 allies like a ship's hold, has merit,
Siege Tower, them attacking from inside, overcomplicates it). Thestrals are fully
corporeal in this setting. No statuses as a mastery's payoff.

Earmarked: **Snatch** (Rescue a foe that isn't a boss and drop it elsewhere): very
cool, but not as a mastery. Mount skills rather than class skills: Basking (10% HP at
the start of its turn on open ground), maybe Overflight (Pass).

Turned down along the way: Pack Tactics (an ally's attack drawing a follow-up strike:
not an effect for this engine), Takedown (fine, but too many +Crit masteries), Sky
Dancer (underwhelming), Dogfighter as the Whitewing's mastery (most fliers it meets are
other Whitewings), Evasive Maneuvers and Slipstream (Whitewing), Storm Song (a Skysinger
comes from a physical class, so no advanced spells), Plainsong, spell-only From Above
and Updraft (Skysinger), Jump, High Jump and Lancet (explore beyond Final Fantasy's
Dragoon), Bonebreaker and Sunder (Dragoon), Basking and Dragonhide (the Scaleknight
leans on physical defense; Dragonhide, half spell damage, was too strong next to the
Juggernaut's Warding), Scholar (the Magus is promoted, with few levels left), Remote
Casting (far too strong for any class), Insight, Arcane Arrows, Studied Weakness and
Exploit (the Magus is about magic and MP), Dune Fighter, Pure of Heart, Horse Fright
(camel riders carry the Horse tag too), Absolution (the Faris isn't a healer),
Sandstorm (masteries shouldn't be that conditional), Radiance and Holy Fervor (Faris),
Horsebane, Storm Feathers and Skybane (Stormer), Unseen, Death's Grip, Phantom Flight
and Inevitable (Reaper), Towering (Mahout, too weak). Faris: "stat stick" is relative
to the Paladin; it's still a mounted class, with lower stats than foot classes.

Identities for the other families' promoted classes (from the user, 2026-11-02):
- **Alpha:** the pack leader, the family's front-line brawler.
- **Beastmaster:** the mount and taming utility class, for acquiring mounts beyond
  what the game gives. Innate: **Beast Tamer** (2026-11-11), Tame a foe's Beasts too,
  not just its Steeds: a Spooked one, or one at half HP or less. Its mastery is still open.
- **Whitewing:** the quintessential flying class, an agile aerial duelist.
- **Skysinger:** the only flying mage class (not just a healer).
- **Dragoon:** the more offensive evolution of the Drakerider, inspired by Final
  Fantasy's Dragoon.
- **Scaleknight:** a very tanky class.
- **Magus:** the scholarly caster, both of its weapons at range.
- **Faris:** more of a stat stick than the Paladin.
- **Stormer:** slower than the pegasus classes, but stronger and tankier.
- **Reaper:** death on black wings. **Mahout:** a slow, living siege platform.

Identities for the promoted horse classes (from the user):
- **Hussar:** shock troops, for cavalry charges and dynamic entries. Idea: a
  mastery like Charge that raises Crit.
- **Cataphract:** the quintessential heavy cavalry, the tankiest horse class, keeping
  both horse and armor counterplay: less tanky than foot armor, less mobile than the
  other horse classes, decent at both. Barding could work as a mastery, but it's
  unexciting.
- **Ravager:** a Brute on a horse. STR and maybe HP; Loot plus horse movement makes
  it a rogue-like utility unit.
- **Paladin:** a holy warrior who heals and fights on horseback.
- **Spellknight:** the quintessential mounted caster. Nothing that undercuts the
  high-STR caster as its own identity.
- **Sagittary:** a sniper on a horse: ranged focus, but below the Marksman.
- **Harbinger:** the dark lord, the black knight. In play an all-rounder (mounted,
  heavy, physical and magic at once): a one-man army.
- "Dynamic entry" (Hussar) means riding in from across the map mid-battle to join or
  reinforce a front, not the start of the battle.

Drakes (setting): lesser cousins of dragons, about as related as monkeys to humans;
wingless dragons to look at, animal intelligence, physical powerhouses (claws,
fangs, spiky scales, horns, tail). They live in mountains, deserts and underground.
Pygmy drakes (horse-sized, much lower to the ground) are native to the continent's
mountains, domesticated by mountain peoples, and the Lizals' preferred mount.

Earmarked: **Basking** (10% HP at the start of its turn on open, sunlit ground), too
strong for a class, but a candidate rare skill drakes can have or learn as mounts.

Turned down: Fire Breath for drakes (drakes don't breathe fire in this setting);
Far Shot and Harry (Hussar); Trample (Cataphract); Envenom as the Ravager's mastery (too
weak); Pillage (foes it defeats leave it their items: far too strong, for any player
unit); Renewal for the Paladin (too strong); Spellbreaker, Seal Ward and Siphon
(Spellknight; Arcane Edge too, since it undercuts high-STR casters). Crit Ward and
Barding as innates (unfun on every enemy Cataphract); Medic (Paladin, heal the unit
it carries) interesting but awkward. Second round (2026-11-01): Crag Rider and Cave-born
(Drakerider); Breach and First Wave (Hussar); Momentum Guard and Hold Fast (Cataphract:
no new movement rules); Ransack (Canto already follows Looting and opening, and a
Charger-raised Ravager has Battering); Mana Flow and Spellstrike (Spellknight, further
off than Arcane Edge and Siphon); Blight and Undying/Miracle (Harbinger: Miracle is
unfun on enemies, too dull for a mastery); Miracle (Paladin, lame as a mastery).
Shared Grace (Paladin) works, but other options are being explored. Third round: Ruthless
(Ravager: no class skill gives Atk on a condition that can change between phases or
turns, like surroundings, HP, MP, equipment or whether the foe can counter; fixed traits
like the foe's class, race or tags are fine), Mark (Sagittary), Battle Turner
(never a class skill). Fourth round: Suppress (Sagittary: no status effects as its payoff),
Sniper's Nest (a sniper in cover doesn't fit a mounted class; +1 bow range as the payoff
could work), Blood Magic and Mana Flow (Harbinger innate).

## Promotion tree (draft)

Status: **current** = in the game; **idea** = proposed, not decided.

| Base | Promotes to | Status |
|---|---|---|
| Swordsman | Swordmaster | current |
| | Swashbuckler (Sword, Axe), shared with Corsair | idea |
| Footman | Hoplite | current |
| | Gladiator (Spear, Axe; Climbing, Solo Fighter), shared with Brute | current |
| Axeman | Berserker | current |
| | Huntsman, shared with Tracker | current |
| Archer | Marksman | current |
| | Paviser (Bow, Sword, Spear; heavy; Bulwark), shared with Sentry | current |
| Corsair | Swashbuckler | current |
| | Mariner (Sword, Spear; Swimming), name provisional | current |
| Brute | Berserker | current |
| | Gladiator | current |
| Tracker | Huntsman | current |
| | Assassin, shared with Rogue | current |
| Rogue | Assassin | current |
| | Phantom (the Trickster idea): all-in utility, Sword; Pathfinder at Lv 20 | current |
| Guard | Juggernaut | current |
| | Vanguard (Spear, Sword, Axe; heavy; Triangle Adept) | current |
| Sentry | Juggernaut | current |
| | Paviser, shared with Archer | current |
| Mage | Sorcerer | current |
| | Wizard (Staff; Mana Thrift), shared with Monk | current |
| Monk | Chaplain | current |
| | Wizard | current |
| Occultist | Sorcerer, shared with Mage | built |
| | Warlock (Staff): status spells, self-sacrifice, the highest-HP caster | built |
| Performer, Flagbearer | – | no promotion |


This is the foot tree. The mounted base classes have their own (see Foot and mounted
classes):

| Base | Promotes to | Status |
|---|---|---|
| Gallant | Chevalier | current |
| | Spellknight, shared with Wayfarer | current |
| | Sagittary, swords and bows, shared with Outrider | current |
| Jouster | Chevalier | current |
| | Paladin, shared with Wayfarer | current |
| | Hussar, shared with Outrider | current |
| Charger | Cataphract | current |
| | Ravager, shared with Outrider | current |
| | Harbinger, shared with Wayfarer | current |
| Outrider | Hussar | current |
| | Ravager, shared with Charger | current |
| | Sagittary, swords and bows, shared with Gallant | current |
| Wayfarer | Spellknight | current |
| | Paladin | current |
| | Harbinger; armored, axes and staves | current |
| Flier (Pegasus) | Whitewing (Spear, Sword), Skysinger (Spear, Staff) | current |
| Drakerider (Drake) | Dragoon (Axe, Spear), Scaleknight (Sword, Axe; heavy) | current |
| Pilgrim (Camel) | Magus (Staff, Bow), Faris (Staff, Sword) | current |
| Packrunner (Beast) | Alpha (Bow, Axe), Beastmaster (Spear, Bow) | current |

## Planned and missing

- **Steed** (built 2026-11-09): the same kind of class, for riderless mounts that don't
  fight. No skills; a mount with no natural weapon can't attack or counter.
- **Beast** (built 2026-11-09): a special class with no weapon types and no promotion, not one a unit reclasses into. For
  actual non-humanoid monsters and animals (wild Bears, Wyverns, Drakes, Sea Serpents)
  and transformed states (Werewolves, Dragons). They fight with natural weapons
  ([mounts.md](mounts.md)), racial attacks and spells; an innate skill adds Mt to
  natural weapons (Feral, +3 Atk; name provisional). Their race is their species
  (`"race": "Warg"`), which sets their movement, tags, skills and sprite.
- **A mounted armored class:** Cataphract (built). Open: can Guard and Sentry mount (today
  armor can't)?
- **The full promotion tree**, if split promotions happen.

## Retired

- **Wraith:** spirit movement now comes from the Ghost race. Still used 5 times in
  the maps in `data/levels/`; those become Ghost units in a regular class.

## Open questions

- Split promotions: yes or no, and which.
- Fencer: whether it exists, and its role.
- Tracker vs Archer overlap (revisit later).
- Can armor mount? (Special classes can; they just don't promote.)
- Class growths, and per-class caps for promoted classes.
- The Lv 20 mastery skill and the "class you're in teaches" rule (proposed).
- ~~Mounted classes' learned skills: on the class, or learned by the mount?~~ Decided
  2026-11-01: on the class, learned by the rider.
- The Warlock's own innate skill (it borrows Hex for now).
