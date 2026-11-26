# Classes (design notes)

What each class is for, and the rules and guidelines that shape them. This file is
intent only:

- **What the data says** (weapons, skills, caps, promotion bonuses, promotions, who rides
  what): [class_roster.md](class_roster.md), generated from `data/` by
  `tools/class_roster.gd`. Don't repeat it here; it goes stale.
- **Ideas not decided yet:** [future_class_ideas.txt](../future_class_ideas.txt).
- Code: `scripts/classes.gd`. Races are in [races.md](races.md), mounts in
  [mounts.md](mounts.md), skills in [skills.md](skills.md).

**Status words:** *built* (in the game), *decided* (agreed, not built), *idea* (proposed,
not decided), *open* (needs a decision). **Strength words**, for rules and guidelines:
*hard* (never broken), *strong* (broken only deliberately), *default* (the usual answer,
fine to override with a reason), *soft* (a lean). Wording like "tends to", "usually" or
"on average" describes a trend, not a rule.

## Glossary

- **Tier 0 / trainee:** a tier below tier 1, promoting into it. One weapon type, can't
  mount, shared caps. Mostly NPCs, civilians and non-combatants, or characters with no
  fighting background; very rarely enemies. Very weak classes with strong payoffs.
- **Tier 1:** basic unpromoted classes (Swordsman, Footman, Archer). Shared caps, one
  weapon type. Not every one has a unique skill, and none has a mastery. The bulk of
  units for most of a game: being one-dimensional gives them clear strengths,
  weaknesses and counterplay.
- **Tier 2:** promoted classes, a step above tier 1. Their own caps. The average one
  has at least one innate skill and one or two weapon types (heavy foot tier 2 classes
  up to three). More frequent the further a campaign goes. They're evolutions of the
  tier 1 classes and partly take on the combined identities of every class that leads
  to them, so a shared promotion carrying a parent's innate skills is intended.
- **Tier 3:** ultimate classes, a step above tier 2. Never generic: reserved for
  ultra-endgame units and very powerful bosses. Readability concerns don't apply; the
  name should be the ultimate of what it embodies, and the weapons accommodate every
  path that leads there.
- **Standalone class:** a class that, as a rule, doesn't promote. Treated as tier 1 for
  some purposes and tier 2 for others: its own caps, and a mastery. Most special classes
  are standalone (Performer, Flagbearer, Beast, Steed, ships, spirits).
- **Special class:** its identity revolves around a special mechanic rather than (just)
  stats and weapons, like the Performer's refresh. Tends to have weaker or more lopsided
  stats, not to promote, and not to reclass any other way, mounting included.
- **Thief class:** has Steal. Counts as a special class.
- **Looter class:** has Loot or Lockpick. A borderline case: looters can mount and
  promote.
- **Heavy (= armoured):** wears heavy armour: on average slightly less MOV than other
  classes (4 at tier 1, 5 at tier 2, a point under foot classes; MOV is a class stat, see
  [class_roster.md](class_roster.md)), and the heavy tag for weapon effectiveness and movement. Tends to have
  better stats to make up for it, and heavy foot tier 2 classes reach more weapon types.
  Some classes are heavy and mounted: both tags, slightly better stats.
- **Foot class:** any class that isn't mounted.
- **Mounted class:** reached mostly by units equipped with a steed. Each steed family
  opens its own class tree. Weaker stats than foot classes on average. Mounting is a
  form of reclassing: a way for the player to change and customise a unit's identity.
- **Horse classes:** unlike other families, split into several trees, one per horse
  tier 1 class. The unit's tier 1 class picks the tree by default (a roster can
  override it).
- **Promoted-only mounts** (Thestral, Gryphon, Elephant, bears): single-node trees, one
  tier 2 class each. The Beastmaster is the default class for a Beast-family steed that
  refuses tier 1 riders.
- **Flying class:** flying movement and weaknesses. Rare and never all-encompassing:
  only specialised mount families (Pegasus...) or special cases fly innately.
- **Class skills:** tied to a class, not a steed, race, item or unit. So widely
  available that they're on average not the highest-impact skills, and their design has
  to consider that enemies will often use them.
  - **Innate:** held while in the class; the class's identity. Lost if the unit
    reclasses (mounting included).
  - **Learned:** learned by levelling in the class; payoffs, kept if the unit reclasses.
  - **Mastery:** a learned skill for reaching the class's max level: a powerful payoff,
    the culmination of the class's identity. For trainee, tier 2 and standalone classes.
    Rarely seen on enemies, since enemies are rarely max level.
- **Base class** (engine): the unit's tier 1 foot class, always remembered. Its weapons
  decide which mounted tier 1 class the unit rides as, and it decides which promotions
  are offered. See [Foot and mounted](#foot-and-mounted).
- **Branches** (engine): the promoted class a unit picked in each configuration, keyed
  "foot" and by mount family (`{"foot": "Hoplite", "Horse": "Paladin"}`).
- **Professional / self-taught, formal / informal, lord:** descriptions of a class's
  vibe and theme. Nothing mechanical.

The family headings below (Scouts, Rogues, Casters...) are how this file is organised,
not categories.

## The hard rule

A class skill can **never** change an attack's damage or attack speed through anything
that can reasonably fluctuate within a full turn (player phase, enemy phase and the
rest), and least of all make the damage against the player higher outside the player's
turn. If unit A with weapon A deals x damage to unit B on the player phase, no class
skill may make that anything but x on any other phase, however the circumstances around
both units change.

Its purpose is that such effects are never wielded against the player by enemy troops,
unless as a deliberate map or game design decision. So:

- **Not covered:** random procs, Hit, Crit, and MP. Magic works differently between
  phases by nature (magic defense is current MP).
- **Rarity matters.** A skill few enemies will ever have is less of a problem:
  - Masteries: max-level enemies are rare, and an enemy that has one is likely a boss,
    which has its own design considerations. Rampage (Berserker) cuts the damage it
    takes while Berserk, a status that can arrive mid-phase: allowed on that ground,
    and because it lowers damage.
  - Trainee skills: trainees are very rarely enemies. Cornered and Unbreakable are fine
    (they also lower damage rather than raise it, which is more acceptable).
  - Rare mounts: Raking Talons (Stormer mastery) only strikes twice when it initiates,
    but there are only a handful of gryphon riders in the world, so generic Stormers,
    let alone max-level ones, are near non-existent.
- **Turn order matters.** Crowd Pleaser's buff comes after the Gladiator has used its
  turn, so an enemy Gladiator never gets it on its own phase. It only shows up against
  the player when the player loses units to it on their own turn, or for a non-hostile
  (green or other) Gladiator that kills on the enemy phase, survives and later turns on
  the player: far edge cases.
- **Exception:** Inspire (Flagbearer). It's the core of a special class's gimmick, not
  the kind of thing this rule is about.

## Guidelines

### Goals and context

- **A class is readable from its map sprite** (strong). Different classes' sprites
  shouldn't blend together, and a class's design should at least hint at what it does.
  Sprites already swap the weapon they hold to the one equipped, so a class with many
  weapon types isn't a readability problem.
- **A class is a unit's gameplay identity** (strong): what it can and can't do. That's
  why there's no free reclassing.
- **Foot vs mounted** (default; a balance goal): staying on foot gives better stats and
  skills; mounting gives mobility, and with it utility.
- Context: **classes are gameplay abstractions.** Being a "mage" means acting as one,
  plus the vibe; not belonging to a mage order or holding an in-world qualification.
- Context: **staves are some of the worst weapons**, leaving casters fairly helpless on
  the enemy phase, but spells bring a ton of utility.
- Context: **spells belong to the unit, not the class.** Mage and Monk differ in flavour,
  skills and maybe stats, not in what they can cast.

### Promotions

- **Every tier 1 class has at least 2 promotions** (strong), and the number offered
  should be about the same across a tier and class type within a campaign.
- **A tier 2 class is reached from at most 2 tier 1 classes** (default), counting the
  first two slots of each list (what a default campaign offers). To be redefined around
  the campaign's number of promotion branches. The roster's promotion graph counts it.
- **Promotion lists are ordered** (engine). A foot tier 1 or trainee class's
  `promotes_to` (and `skips_to`) is in order of preference; a campaign offers the first
  `promotion_branches` (default 2) that aren't in its `unavailable_classes`, so a
  class a campaign leaves out (a Necromancer in a campaign without necromancy) is
  replaced by the next one down. Unavailable only means not offered: a level, event
  or roster can still put a unit in it. Mounted trees are their family's design and
  offer every available class.
- **Units lose nothing on promotion** (strong, not unbreakable; to evaluate). Today's
  exception: Occultist → Sorcerer drops Hex (Sorcerer is the Occultist's slot 3 since
  2026-11-19).
- **Promotion bonuses** (soft): not too different in overall power, but they can and
  should differ a lot in specialisation. Foot totals run 12–14 counting MP (physical 13, heavy
  12–13, casters 13–14; mounted 10–11); every class gains at least MP +2, since magic defence is
  current MP (default: HP +3, MP +3, +1 to STR, DEX, AGI and DEF).
- **Split promotions only where a second identity exists** (soft).

### Class skills

Hard rulings:
- Luna and Sol are for personal skills and scrolls, not classes. Death Blow and Savage
  Blow go on no class. Battle Turner (per-foe scaling) is never a class skill.
- No class skills of the Vantage, Close Counter or Wary Fighter kind: too strong.

Strong:
- A promoted class's innate skills are never upgrades of a base class's learned skill,
  and no skill replaces another.
- No ally auras: no passive buffs or debuffs to allies around the unit (bonus Hit and
  the like), innate or mastery. Healing like Prayer's isn't one.
- No +Atk on a condition that can change between phases or turns (surroundings, HP,
  equipment, whether the foe can counter). Conditions on fixed traits (the foe's class,
  race, tags) are fine.
- No Miracle-type survival skills: unfun as innates on enemies, too dull as masteries.
- Masteries make the class's fantasy come together (complete the kit, or are
  thematically awesome), never carry a big downside, don't end fights prematurely and
  don't snowball on the player phase only (Galeforce).

Default:
- Tier 1 classes get few, low-impact skills that reinforce their identity; strong
  skills belong to promoted classes, personal skills and scrolls.
- Terrain movement (Forester, Swimming, Climbing) is innate, and promoted classes keep it.
- Mounted tier 1 skills are very low impact, so helping only on the unit's own phase is
  fine there.
- **Weapon specialists** (*built 2026-11-20*): the single-weapon tier 2
  classes carry a flat Crit innate as their specialist mark, plus a second innate that
  carries the variety (it can be less impactful). By how central crit is to the class:
  Swordmaster +20, Berserker +15, Hoplite and Warlock +10, Marksman and Wizard +5. Their other skills mostly look beyond Crit, so the mark doesn't become the
  whole kit. The Witch is a special class, not a specialist, and gets none.
- **Emergent interactions are a goal.** Skills aren't narrowed to head off combos with
  other skills; a skill players build around (Way of the Sword) is the intended result.

Soft:
- The horse tier 1 classes' Lv 10 skills each name a kind of ground the horse handles
  well (Charge and Luck +4 don't).
- One class's innate skill is never another's learned skill if any unit could have
  both classes; comparable classes (same category and tier, or same tree) don't share
  learned skills. Masteries of unrelated classes may overlap (Dazzle and Heavenly
  Casting are fine).
- No enemy-debuff auras as masteries.
- No Aegis-type skills on mounted classes.
- No status effects as a mastery's payoff.
- There are already many +Crit masteries; look elsewhere first.

Process: skill names are placeholders. Every proposed skill comes with its reason, and
the turned-down lists below are checked first.

### Names

Renamed 2026-10-25; old ids are in `data/renames.cfg`, so reusing an old name as a new
class changes what old saves load as.

- **One word** (strong).
- **A combat archetype, not a job or story role** (default, with nuance). Trainees are
  the exception: they're civilians, named for who they are (look, station, trade), and
  their weapon is incidental. Gendered names are fine where the sprite is (the Lass's
  skirt, the Lady's dress).
- **Tier feel** (default): tier 1 names are simple but have their own identity (Archer,
  Footman; a bare "weapon-man" only where that is itself an archetype, like Swordsman).
  Tier 2 names sound stronger and more specialised; obscure is fine (Paviser,
  Cataphract).
- **No Fire Emblem signature coinages** (strong-ish). Ordinary words are fine even if
  FE uses them.
- **"Knight" alone is off-limits** (rule).
- **Gender-neutral** (default).
- **At most one "(mount)-rider" name** (soft).

### Caps

- Caps depend on the campaign (`Campaign.RULES`): uniform (Thracia: every stat but HP
  and MP at 20, MP 40) or by class (GBA: HP 80, MP 60 and LCK 30 for every class, the
  rest per class). A class's `caps` lists only what differs from 20.
- **Tier 2 and standalone caps for STR, INT, DEX, AGI and DEF run from 20 to 30**
  (rule for now; may be reworked). Tier 1 and trainee classes keep the shared 20s.
- **Not balanced by totals** (default).
- **Trends** (default): special classes and the rogue family get the lowest or most
  lopsided caps; heavy classes the highest, then single-weapon specialists, the
  bow-locked Marksman favoured most. INT is also intelligence: physical classes can
  have it by character (Flagbearer, Performer 25), and casters can have STR. Anchors:
  Marksman DEX 30, Swordmaster AGI 30, Juggernaut DEF 30, Berserker STR 30, Phantom
  STR 20, Assassin DEF 20.
- **Distribution matters more than totals**; a point of total either way means little.
  Compare heavy classes among themselves, and fliers with the mounted fliers.
- Totals by category (2026-11-19): heavy 130–133; physical foot 126–132; casters
  126–128; the Witch 122 (lives by flight); rogue line 122–123; special 121–123.
- Mounted caps: see [mounts.md](mounts.md).

## Systems

### Reclassing

The only reclassing available by default (*built*):

- **Promotion** (in prep, from Lv 15, keeps the level).
- **Mounting** (in prep): every unit has a foot and a mounted configuration. The
  player weighs not only the unit's usefulness in each, but also the skills it learns
  by being raised in that class.

*Idea:* a costly, out-of-the-way reclass for players who really want it, like FE
Fates' seals.

### Foot and mounted

*Built 2026-10-19* (see [mounts_roadmap.md](mounts_roadmap.md) steps 1-2):

- **Base tier:** each mount family's `line` maps a weapon to the mounted class a rider
  with it becomes (on a horse, every sword user is a Gallant); its rider rules (tags,
  tier, gender) say who may ride at all. A roster entry may override the pairing for a
  special character (`"mounts"`).
- **Promotion picks only the current configuration's branch:** a unit on foot picks
  among its foot class's promotions, a mounted unit among its mounted class's. The
  mounted tree is independent of the foot tree.
- **The other branch is picked the first time the unit switches** (mounts or dismounts
  in prep), permanently. A unit that never switches never chooses. The later pick is
  free: any promotion of the other configuration's base class.
- **Promotion bonus:** stats are the rider's own, so the bonus comes once, from the
  class picked at promotion; the branch picked later gives none.
- **Losing the mount mid-battle (Loyal)** before the foot branch is chosen: the mounted
  class's `dismounts_to`, for good, with no asking mid-battle (*built 2026-11-19*). It's
  the promoted foot class closest by weapons, even outside the unit's own tree (a
  Chevalier from a Swordsman becomes a Mariner); the unit keeps its base class and
  still rides. A hidden, costly backdoor into otherwise impossible builds (a Loyal
  steed is rare and dies for it): never shown on the stat screen, at most hinted at in
  dialogue. A unit whose race bars the class falls back to the first promotion listed.
  Only applies with no foot branch: a promoted unit that has one goes back to it.

  | Mounted | Unhorsed |
  |---|---|
  | Chevalier, Whitewing | Mariner |
  | Hussar, Beastmaster | Commando |
  | Cataphract, Dragoon | Gladiator |
  | Scaleknight, Stormer | Champion |
  | Spellknight, Faris | Spellsword |
  | Paladin, Skysinger | Chaplain |
  | Harbinger | Battlemage |
  | Ravager | Huntsman |
  | Magus | Druid |
  | Reaper | Berserker |
  | Mahout | Marksman |
  | Sagittary, Alpha | Marksman (*stopgap*: no light sword and bow foot class yet) |

  Tests hold it to the weapons: each target must have all its mounted class's weapons,
  and a stopgap fails the tests once a fitting foot class exists. *Set aside:* heavy
  mounted classes becoming armour (armour can't ride, so it would ground them).
- **Old saves** rebuild both from the unit's foot class; a mount it can't ride any more
  goes back to the stable.
- **Special classes don't promote**, and riding doesn't change that.
- **Special classes don't ride** (Performer, Flagbearer, and the thieves Rogue,
  Assassin and Phantom): their class says `rides=false`, checked on the unit's base
  class and its promoted foot class (`Classes.rides`), so a unit that skipped to
  Phantom can't either. Prep says "A Performer doesn't ride." Trainees ride nothing
  the same way. It's a class flag rather than a tag, since it does more than make the
  unit a target for counter-weapons.

### Learned skills and masteries

- Learned skills: Lv 10 for tier 1 classes. Since promotion keeps the level, promoting
  late delays a mastery (learned skills cap at 5, `Skills.LEARNED_CAP`).
- Masteries: today at Lv 20 for every class that has one. *Open:* how the mastery
  level is defined against each tier's level cap.
- Mounted classes' learned skills are on the class, learned by the rider (decided
  2026-11-01).
- *Proposed:* the class a unit is in when it reaches the level teaches it, mounted or not.

### Trainees

*Built 2026-11-01.* Sprites in `art/map_sprites/trainees.ase`.

- **Promotion:** into tier 1 from Lv 5 (`Classes.TRAINEE_PROMOTION_LEVEL`), or from Lv 15
  straight into one of its own tier 2 classes (`skips_to`), which may lie outside its
  tier 1 classes' trees. Skipping gives both promotion bonuses (the tier 1 class's and
  the tier 2's), and the base class becomes the tier 1 class that leads there (or the
  first). Promoting into tier 1 late misses that class's Lv 10 skill: that's the
  trade-off.
- **Skills:** no innates. A Lv 10 skill that a unit promoting early trades for its tier
  1 class's, and a Lv 20 mastery meant to be stronger than average: worth staying a
  trainee for, so a Swordmaster or Assassin carrying it instead of its own mastery is a
  reward. A unit that stays to Lv 20 and then promotes never reaches Lv 20 in its tier
  2 class, so it trades that mastery for the trainee's.
- **Waiting** (Hale and Hearty, Meditation) means the Wait command with nothing else done
  that turn (moving and trading are fine); an enemy that only moves rests too.

### Looting

Loot plunders chests (no key needed) and villages. A player who loots a village ruins it
for its `loot_gold` (300 by default) instead of its visit reward. Enemies loot villages
only with the skill; chests, with it or a way to open them. An enemy of another class
that loots gets Loot as a personal skill.

## Foot classes

Your run-of-the-mill, reliable units: mostly good combat stats.

### Swords

- **Swordsman:** the fast duelist. Hits often, dodges, low power.
- **Swordmaster:** high risk, high reward. Very high crit and AGI, weak defenses (it
  survives by dodging) and unremarkable attack (it kills with crits and personal procs),
  but very good at both. The hype-moment, aura class. Flow (+Avo after a kill) rewards
  the kill-and-dodge loop. *Built 2026-11-20:* a second innate beside Crit +20, **Way
  of the Sword** (name provisional): its proc skills' activation chances x1.5 (keeps
  procs' relative odds; flat +20 and x2 were the alternatives). Every proc, defensive
  ones included (Pavise, Aegis, Miracle): a skill to build around, mostly through
  personal skills and scrolls, so on generic enemies it rarely matters.
- **Swashbuckler** (from Corsair and Fencer; Swordsman's slot 4 since 2026-11-19): a movement specialist among foot units,
  the agile road.
- **Fencer** (lord tier 1): formal and defensive, DEX-focused; a lord's sword class,
  so lords don't use everyone's classes. Its sturdiness should come from parrying and
  countering. Promotes to Spellsword and Swashbuckler (Swordmaster and Champion
  after). Lv 10 **Riposte**: +5 Hit, Crit and Avo when attacked (parrying and countering). *Added 2026-11-19.*
- **Champion** (sword, axe; from Swordsman and Axeman in slot 2, then Corsair, Bruiser
  and Fencer): the strong, bulky, shield-carrying sword class, mostly
  well-rounded, with a viking feel; FE's Hero. Its skills matter less than its spread:
  **Veteran** (+10 Hit, +10 Crit avoid; crit avoid is little-used design space) and
  the mastery **Parry** (DEX% chance to halve damage from adjacent foes: the melee
  mirror of the Paviser's Mantlet, on DEX like it). *Added 2026-11-19.*

### Spears

- **Footman:** FE's Soldier. The all-rounder, and the most common enemy.
- **Skirmisher** (the Levy): the Footman's self-taught sibling, a conscript rather
  than a professional. More STR, less DEF and DEX, a little more AGI. Promotes to
  Mariner and Gladiator (Vanguard third). No innate for now. Lv 10 **Sally**: +10 Hit
  and +5 Crit when initiating combat (the conscript that charges in; the Fencer's
  Riposte turned round, Hit and Crit rather than Avo to stay clear of the Commando's
  hit-and-run).
- **Lancer** (lord tier 1): the lord's spear class, meant as a quicker Footman. Promotes
  to Commando and Vanguard (Hoplite third). No innate. Lv 10 **Leverage**: after a
  movement command (Shove, Drag Back, Vault, Jump, Rescue, Drop...) it can still attack.
  The spear's haft: shove or hook with the shaft, then thrust. Not once per turn, since
  only the attack can follow; it doesn't use up Flourish's turn either. Player units
  only for now (the AI ignores it, as with Encore). Take Point (swap with an adjacent
  ally) was considered and should exist, as a command of its own. *Added 2026-11-26.*
- **Hoplite:** almost a reward for sticking with the most boring class. Good, balanced
  stats, especially DEF and DEX. Discipline is a flat, reliable mastery. *Built
  2026-11-20:* Impale (now unused by classes) is replaced by **Crit +10**
  and **Phalanx**: +15 Hit and +15 Crit avoid with an ally next to it. The line
  fighter, the Gladiator's Solo Fighter turned round; Veteran's pair (Champion), but
  only in formation, hence the higher numbers. Not Avo (the Hoplite isn't a dodger) and
  not Crit. With Discipline: +25 of each in formation.
- **Commando** (spear, bow; name a placeholder, Ranger the leading candidate; from
  Footman in slot 2, then Archer and Sentry; the Lancer's first promotion):
  fast infantry covering ranges 1 and 2 without magic, through its weapons rather than a
  skill. Has to suit a lord. **Skirmish** (after attacking from 2 or more tiles away,
  it can move 1 tile: hit-and-run, kept small since it's an innate) and the mastery
  **Quick Draw** (when attacked by a foe its weapon can't reach, it first takes up one
  that can: the "counters at both ranges" promise made automatic). *Added 2026-11-19.*
- **Gladiator** (from Skirmisher and Brute; the Footman's until 2026-11-19): the arena duelist, shining one-on-one away
  from the line (Solo Fighter). Crowd Pleaser stacks with each kill.

### Axes

- **Axeman:** raw power, less accuracy. Closer to FE5's Axe Fighters than to GBA FE's
  Fighters.
- **Berserker** (from Brute; Axeman's slot 4 since 2026-11-19): high risk, high reward. As a player unit,
  ideally like FE6's Berserkers: either they miss, or they one-shot. *Built
  2026-11-20,* a new identity (it had Wrath and Fury, which stay in the engine for other
  uses). Innates **Crit +15** and **Frenzy**: Crit x2 while it has a status ailment (not
  a buff), so poisoning one makes it more dangerous; Climbing and Loot stay, from the
  Brute. Mastery **Rampage** (names provisional; not "Berserk", which is the status's
  name and would clash with it as a skill source): a Berserk command that inflicts
  ordinary Berserk on itself (normal duration and rules) and ends its turn, no Canto,
  so the AI doesn't take over until its next phase (the phase it's used in counts as
  one of Berserk's turns); it triggers its own Frenzy. Meant for dropping it alone into
  a crowd of foes and seeing who's standing after; then the player moves away or cures
  it. Enemies don't use the command. While Berserk it takes 3 less damage from each
  weapon strike (Ironscale's kind, a mastery exception to the hard rule: it lowers
  damage, and max-level Berserkers are rare; halving was too strong).
- **Huntsman** (from Axeman and Tracker): imagined as FE's Warrior, a big class with
  heavy base damage; its promotion bonus is mostly HP and STR. Big Game is due a rework.

### Bows

- **Archer:** ranged chip damage and anti-air. Among the strongest player-phase units, to
  make up for rarely countering on the enemy phase: good stats all round, especially
  DEX, decent AGI and STR. *Planned:* Forester, and **Keen Eye** (more sight in fog of war, once fog
  exists).
- **Marksman:** the best player-phase unit. Bow Range +1 lets it avoid almost all
  counterattacks while supporting defensive formations and terrain. Very good stats.
  Precision turns overflow Hit into Crit. *Built 2026-11-20:* **Crit +5**
  beside Bow Range +1 (low: it already has the strongest innate, and Precision).

## Scouts

Alternatives to the plain foot units, with different stat focuses and a terrain they
cross well. They open up map design, and appear more on the enemy side.

- **Corsair:** FE's Pirate, with swords so it doesn't overlap the Brute.
- **Mariner** (name provisional): the Corsair's sturdy road, where the Swashbuckler is
  the agile one. A lightly armoured warrior charging with a two-handed spear or trident;
  a thematic vibe, not a literal terrain. Boarder storms dug-in positions on any map;
  Harpoon throws the trident.
- **Brute:** FE's Brigand. Low hit but high HP: good early-game enemies.
- **Tracker:** a woodland bow user (originally imagined as a bow-using rogue). Overlaps
  the Archer; kept separate for now, to revisit. Owns forests: the Rogue line has no
  Forester (the Assassin gets it through the Tracker).

## Rogues

Specialised utility units: a specific role rather than combat. The Rogue and its
promotions are thieves, so special classes.

- **Rogue:** Steal and Lockpick are unique utility and should feel very impactful. In
  level design, enemy thieves are anti-turtling incentives: they grab treasure and flee,
  so the player has to pick up the pace.
- **Assassin** (from Rogue and Tracker): makes Rogues more combat-viable, though far from
  reliable. Their main value is still the Rogue skills. Killing Machine (doubles crit)
  gives a low-damage, high-crit identity, distinct from the Swordmaster's
  crit-and-dodge; Coup de Grâce (a quarter of its crits kill outright, not bosses) is
  something of a gimmick and an accepted class identity.
- **Phantom:** all-in utility, the Rogue's other road, themed on a phantom thief.
  Pathfinder (every tile costs 1 MOV) at Lv 20. *Built 2026-11-20:* innate **Vault**, a
  command: it jumps over an adjacent unit of any side to the empty tile straight beyond,
  ending its turn (Canto, for a unit that has it, still follows). Allies are springboards past where MOV alone reaches; the
  vaulted unit's own tile doesn't matter (a flier over a river works), only the landing
  tile. Worse than the Swashbuckler's Pass over foes, since it ends the turn, and that
  keeps it safe on enemies: it never widens their reach. The AI ignores it for now.
  *Open:* whether Vault is the best fit.
- **Steal and INT** (*2026-11-23*): Steal still needs more AGI than the foe; taking its
  weapons, the equipped one included, also needs more INT. Not DEX: thieves cap DEX at
  28-30, so the check would almost never bite, and it would ask the AGI question again
  (quick hands, quick feet). Thief INT caps sit mid-range (23-24), so a sharp Rogue
  disarms foes and a dull one picks pockets; low-INT brutes and armour are easy marks,
  mages and commanders hold on to their gear. It gives INT a job on a physical class
  without taking one from DEX. Watch early-game Rogue INT in playtests.

## Armour

The clearest roles of all: very tanky enemies with clear weaknesses, and reliable tanks
that can take a hit on the player side.

- **Guard:** enemy-phase focused, placed in the path of melee units.
- **Sentry:** player-phase focused, very safe chip damage, with built-in counterplay: it
  can be surrounded when alone.
- **Juggernaut** (from Guard and Sentry, then Bruiser): the Guard's natural promotion,
  the tank. **Deflection**: crits deal it double damage, not triple (a gentler Crit
  Ward, so crits still threaten it). Mastery **Unstoppable**: immune to statuses and +5
  magic defense. Braced already keeps foes from moving it, so Unstoppable no longer
  stops allies' Shove, Rescue or warps. *Reworked 2026-11-23: Warding (+5 magic
  defense) was its innate; it moved into Unstoppable, which also ends the echo with
  the Warder.*
- **Vanguard:** the armoured line fighter. The whole triangle, so it can always pick the
  winning side, and Triangle Adept doubles the triangle's effects (both sides'). Master
  at Arms switches to the winning weapon when attacked.
- **Paviser** (from Archer and Sentry): the armoured archer behind a pavise. Bulwark
  covers the archer's weak spot up close with fixed numbers (it had a proc at first);
  Mantlet halves ranged damage on a DEX% chance.
- **Bruiser** (axe tier 1): player-phase melee armour, the look of a quarterback
  (padded, helmeted, charging). STR and DEF, less DEX than the Guard: the Guard holds a
  line, the Bruiser drives into one. Promotes to Vanguard and Juggernaut (Champion
  third, leaving the armour). Lv 10 **Ram**: its Shove pushes up to 2 tiles (as far as
  the way is clear), foes included. *Added 2026-11-19; tier 2 skills to design.*
- **Warder** (staff tier 1): the caster that can stand on the front line, the Monk's
  defensive mirror: warding spells, short-range healing. High DEF plus MP (magic
  defence) makes it tough both ways. Promotes to Stalwart and Battlemage (Chaplain
  third). Lv 10 **Max MP +5** (the Monk's until 2026-11-19): more MP is more magic defence. *Added 2026-11-19.*
- **Stalwart** (staff, sword, spear; from Warder, then Guard and Monk at slot 3): the
  premier armoured caster; less religion-coded than the Chaplain, and a natural pick
  for an endgame boss, so its skills keep counterplay. **Mana Plate** (+1 DEF per 10 MP
  it has, up to +6): casting thins its armour too. Mastery **Arcane Aegis**: an INT%
  chance to halve damage from spells (a chance, not immunity, so mages can still
  try). *Added 2026-11-19.*

## Casters

- **Mage:** the aggressive one, INT-focused.
- **Monk** (once Cleric, Priest): the defensive, utility one, MP-focused. Serenity (Lv 10,
  since 2026-11-19: 10% of max MP each turn) refills its MP, which is also its magic
  defence; Max MP +5 went to the Warder.
- **Occultist:** the dark mage, for cultists and the like. Hex helps status spells;
  Blood Magic pays a spell's missing MP in HP (never the last), which also leaves it at
  low MP, so open to magic.
- **Sorcerer** (from Mage and Occultist): adds swords. Spellburn trades defence for
  offence as it casts (magic defense is current MP); it raises Crit on every attack,
  not only spells.
- **Chaplain:** adds spears; the anti-undead holy caster (Exorcism), with Prayer's
  healing at Lv 20.
- **Wizard** (from Mage and Monk): the pure caster, staves only. Mana Thrift, then Double
  Cast. *Built 2026-11-20:* Crit +5 (see weapon specialists).
- **Warlock:** the Occultist's own road. Staves only, status spells and a
  self-sacrificial game plan; the highest-HP caster. Martyrdom pays off Blood Magic.
  Not a one-trick pony: status spells are one of several things it does. *Built
  2026-11-20:* innates Hex, **Crit +10** (+5 the alternative) and **Bloodwell** (name
  provisional): 1 MP per 5 missing HP at the start of its turn (spells cost 3-10);
  **Martyrdom** became +50 Hit with everything (weapons and every spell) at half HP or
  less. One low-HP engine: Blood Magic spends HP, the innate refunds it as MP (also
  magic defence while wounded), Martyrdom makes it accurate. The innate also serves a
  Warlock from the Shaman, which has no Blood Magic.
- **Witch** (the Occultist's slot 2; a special class, not a weapon specialist): flies on a broom (innate **Flying**: flying
  movement, counts as a flier, like the Winged race skill) and keeps Hex. Can't
  mount (`rides=false`). Staves. Map sprite: special sheet, cell (4, 1). Mastery
  **Hexcraft**: foes its spells hit may get a random status, at 2 x (31 - their LCK)%:
  it preys on those without luck (62% at LCK 0, 2% at 30). The status is drawn by
  each status's `weight` (Poison 40, Silence 25, Paralyse 15, Sleep 10, Berserk 5,
  Petrify 2). Hex still counts only spells with a status of their own. Not the "no
  status as a mastery payoff" guideline: that's about one narrow status; this opens up
  all of them. *Added 2026-11-19.*
- **Shaman** (staff tier 1): informal, spiritual, tribal, more defensive; exoteric,
  support and terraforming spells. A Wizard reads as a wise man, hence Shaman → Wizard.
  Promotes to Druid and Battlemage (Wizard, Warlock after). Lv 10 **Attunement**: its tile's DEF and Avo bonuses count half again (rounded down). *Added 2026-11-19.*
- **Battlemage** (staff, axe; from Shaman, then Mage, Axeman, Warder): the casters'
  bruiser, the most physical of them (top caster STR, DEF level with the Chaplain),
  and among axe users one of the least lopsided. **Arcane Hide** (+1 magic defense per
  4 DEF: armour that wards; the Stalwart's Mana Plate in reverse) and the mastery
  **Runeblow** (INT% chance: an axe strike hits the lower of the foe's DEF and magic
  defense: the one swing that cracks armour). *Added 2026-11-19.*
- **Spellsword** (staff, sword; from Fencer, then Swordsman, Mage): more physical than
  the Sorcerer; its innate and caps must set it apart from the other sword-and-staff
  classes (Sorcerer, Spellknight, Faris). The tier 2 Fencer: a finesse fighter that
  routes around problems with magic rather than overpowering them, and a physical unit
  pivoting into magic. **Imbue**: casting an elemental spell lends its element to its
  weapon strikes until its next turn (a "Fire Blade"... status). Mastery **Flourish**:
  once per turn, after casting it can attack, or after attacking it can cast (cast,
  imbue, strike in one turn). Turned down on the way: Spellblade as "weapons use the
  higher of STR and INT", a sword that turns magic at range 2 (too centralising),
  Spellweave (too strong as a passive). Equilibrium (+2 Hit and Avo per point STR and
  INT are within 10 of each other) is the alternative mastery, or a tier 3 idea.
  *Added 2026-11-19.*
- **Druid** (staff, bow; from Shaman, then Tracker, Monk): a bestial nature warrior
  (running through the woods, howling with the wolves): the lowest DEX of any bow
  user or caster, decent STR and AGI. Has to differ from the Magus (same weapons).
  Not special, for now. *Added 2026-11-19 without skills (to design).*

## Standalone and special classes

They don't promote, and are defined by one special function; their learned skills
enhance it.

- **Performer:** Dance refreshes an ally so it can move again.
  - **Duet:** Dancing an ally that can also Dance (and has acted) doesn't refresh it.
    Instead, every ally next to either dancer is refreshed. Dancers caught in that area
    join the troupe and extend it, so the effect chains. The troupe itself is never
    refreshed. That is the one rule that stops two dancers from refreshing each other
    forever: each Duet costs one dancer's action and gives no dancer an action back.
    There is no other limit. Setting up a Duet takes careful positioning and at least
    two deployment slots, and that is the cost.
- **Flagbearer:** Inspire buffs adjacent allies; Muster extends it, Hold the Line makes
  it cleanse.
- **Merchant** (axe, doesn't ride): **Bargain** pays 25% less in shops on the map (not
  in prep; selling unchanged); **Inventory** gives it and the army units next to it a
  Convoy command on the map, working like the prep screen's Convoy (put and take; it
  doesn't end the turn). Mastery **Golden Arm**: +1 Atk per 1000 gold the army has (up
  to +20), a payoff for hoarding. Player units only: gold-scaling skills (this, the
  Golden Lance) now count only on the player's side. *Built 2026-11-19.*
- **Beast** (*built 2026-11-09*): no weapon types, not a class a unit reclasses into. For
  non-humanoid monsters and animals (wild Bears, Wyverns, Drakes, Sea Serpents) and
  transformed states (Werewolves, Dragons). They fight with natural weapons
  ([mounts.md](mounts.md)), racial attacks and spells; Feral adds Mt to natural weapons
  (name provisional). Their race is their species (`"race": "Warg"`), which sets their
  movement, tags, skills and sprite.
- **Steed** (*built 2026-11-09*): for riderless mounts that don't fight. No skills; a
  mount with no natural weapon can't attack or counter.
- **Galley:** a ship.
- **Wraith** (*retired*): spirit movement now comes from the Ghost race. Still used 5
  times in `data/levels/`; those become Ghost units in a regular class.

## Trainees

| Class | Sprite | Notes |
|---|---|---|
| Forager | hooded youth | Placeholder name. Forage finds a Potion, Antidote or Ether (each tile once a map). *Open:* Lv 20 (Bounty, a better Forage, was too weak) |
| Lass | girl in a skirt | Underdog: +Crit against promoted foes |
| Rascal | boy | Cornered, Unbreakable (see [the hard rule](#the-hard-rule)) |
| Urchin | street kid | Forgettable is weak, kept for now. Scamper is Canto on foot (for now) |
| Lady | woman in a dress | Pristine, then Healer |
| Farmhand | farmer with a pitchfork | Hale and Hearty (name wip). *Open:* Lv 20 |
| Woodcutter | | Cleave: +Crit from the target's current HP, rechecked each strike |
| Gent | man with a cane | Dazzle. Fencer first: the gentleman duellist. *Open:* Lv 10 |
| Elder | | Meditation. *Open:* Lv 20, far better than Precognition |

*Open:* the second tier 2 picks first marked "?" (Hoplite, Vanguard, Swordmaster,
Paviser); a bow civilian for the empty sprite cell.

*2026-11-20, the new classes:* the Farmhand is the levy (Skirmisher first), the
Woodcutter the heavy axe (Bruiser before the bandit Brute), the Gent a duellist
(Fencer, Swordsman; skips to Swashbuckler or Phantom, the gentleman thief), the Elder the village wise one
(Shaman first; skips to Druid). Slot 3 fallbacks only (offered when a campaign leaves out
one of the first two): Lass to Skirmisher and Gladiator, Forager to Druid, Rascal to
Champion, Lady to Warder and Battlemage (the proper lady who snaps: a scary
powerhouse under the politeness). The Witch stays the Occultist's alone. Also third:
Rascal to Bruiser, Urchin to Swordsman (skipping to Swashbuckler), Gent to Corsair
(skipping to Spellsword), Forager to Sentry (the only bow class left without a new
one), Farmhand skipping to Chaplain (the country friar), Woodcutter skipping to
Champion (the fairy-tale woodcutter turned hero), the Rogue to Swashbuckler, and the
Brute to Swashbuckler, Champion, then Huntsman (an outlaw first). Skips are what suits the trainee itself, not a
continuation of its tier 1 promotions.

## Mounted classes

Mounted utility by default, but not the stats or utility of foot units. Each mount
family has its own class line (see [mounts.md](mounts.md)); variants within a family (a
Kelpie, a Destrier) share it unless they have their own line. The species sets movement
and tags. Canto comes from the mount, not the class (Beasts have Forester and Drag Back
instead).

### Horse

The horse's base classes are Gallant (sword), Jouster (spear), Charger (axe), Outrider
(bow) and Wayfarer (staff). Their promotions cover the weapon pairs; each promoted class
promotes from the base classes of its two weapons (the Cataphract only from the
Charger).

Identities (from the user):
- **Chevalier:** the plain, quintessential mounted class. Escort lets it carry without
  the DEX/AGI penalty; Gallop at Lv 20.
- **Hussar:** shock troops, for cavalry charges and dynamic entries ("dynamic entry":
  riding in from across the map mid-battle to join or reinforce a front, not the start of
  the battle). Full Tilt is the Charge-like mastery that raises Crit.
- **Cataphract:** the quintessential heavy cavalry, the tankiest horse class, keeping
  both horse and armour counterplay: less tanky than foot armour, less mobile than the
  other horse classes, decent at both. Barding works as a mastery but is unexciting.
- **Ravager:** a Brute on a horse. STR and maybe HP; Loot plus horse movement makes it a
  rogue-like utility unit.
- **Paladin:** a holy warrior who heals and fights on horseback.
- **Spellknight:** the quintessential mounted caster. Nothing that undercuts the
  high-STR caster as its own identity.
- **Sagittary:** a sniper on a horse: ranged focus, but below the Marksman. Longshot
  stacks with Bow Range +1 (a Marksman that masters the Sagittary and dismounts reaches
  +2 on its turn).
- **Harbinger:** the dark lord, the black knight. In play an all-rounder (mounted,
  heavy, physical and magic at once): a one-man army.

Deadeye (+Crit at range) is wanted in the engine, but not for the Sagittary.

### Other families

- **Pegasus** (female spear users): Flier → **Whitewing**, the quintessential flying
  class, an agile aerial duelist; or **Skysinger**, the only flying mage class (not just
  a healer). A Skysinger comes from a physical class, so no advanced spells.
- **Drake** (axe users): Drakerider → **Dragoon**, the more offensive evolution, inspired
  by Final Fantasy's Dragoon (Wyrmbane is due a rework); or **Scaleknight**, a very tanky
  class leaning on physical defense.
- **Camel** (staff users): Pilgrim → **Magus**, the scholarly caster, both its weapons
  at range, about magic and MP; or **Faris**, the holy warrior who fights up front (the
  Spellknight's weapons, leaning Monk rather than Sorcerer), more of a stat stick than
  the Paladin (still mounted, so lower stats than foot classes).
  Camels move as a `camel`: sand and dunes cost 0.7, like a path; elsewhere, as a horse.
  Weak to Pikes, like horses (the Horse tag).
- **Beast** (wargs and bears): Packrunner → **Alpha**, the pack leader, the family's
  front-line brawler; or **Beastmaster**, the mount and taming utility class, for
  acquiring mounts beyond what the game gives (Beast Tamer). Bears take promoted riders
  only and give Beastmasters only. *Open:* the Beastmaster's mastery; Feast (Sol
  renamed) on the Alpha is kept for now, the user is unconvinced.
- **Thestral** → **Reaper:** death on black wings. Thestrals are fully corporeal here.
  Death's Toll is the original Coup de Grâce (DEX/4% to kill outright, not bosses), beside
  the Assassin's crit-based one.
- **Gryphon** → **Stormer:** slower than the pegasus classes, but stronger and tankier.
- **Elephant** → **Mahout:** a slow, living siege platform. *Open:* its skills, waiting
  on missing mechanics. Howdah (carrying 2 allies like a ship's hold) has merit; Siege
  Tower (attacking from inside) overcomplicates it.
- Skydance (Whitewing mastery) may be too strong; to see in play.

### Setting notes

Drakes: lesser cousins of dragons, about as related as monkeys to humans; wingless
dragons to look at, animal intelligence, physical powerhouses (claws, fangs, spiky
scales, horns, tail). They live in mountains, deserts and underground, and don't breathe
fire. Pygmy drakes (horse-sized, much lower to the ground) are native to the continent's
mountains, domesticated by mountain peoples, and the Lizals' preferred mount.

### Earmarked

- **Snatch** (Rescue a foe that isn't a boss and drop it elsewhere): very cool, but not
  as a mastery.
- Mount skills rather than class skills: **Basking** (10% HP at the start of its turn on
  open, sunlit ground; too strong for a class, a rare drake skill), maybe **Overflight**
  (Pass).

## Skill notes

Intent behind skills, beyond their descriptions (in [class_roster.md](class_roster.md)).
Numbers are first drafts.

- **Names still provisional:** Dressage, Rough Rider, Duality (Ignis renamed), Skydance,
  Heavenly Casting, Holy Strike, Divine Protection, Hale and Hearty, Feral.
- **Charge** (Jouster): moves take the shortest path, so tiles moved can't be padded.
- **Dressage** (Gallant): a Swimming-style ratio on indoor tiles; the 1 MOV floor makes it
  do next to nothing on foot, as intended.
- **Rough Rider** (Outrider): about 0.9 on a wide range of rough tiles, the generalist
  counterpart to Forester and Climbing, and stacks with them.
- **Spellburn** (Sorcerer): +1 Crit per missing MP; +1 per 2 if too strong.
- **Big Game** (Huntsman): counts mounted foes and beasts, monsters once they have a tag.
- **Lifetaker** (Harbinger): reworked to work on either phase (it was player phase only).
- **Barding** (Cataphract): the Warding Charm's skill, renamed from a second "Warding".
- **Mantlet** (Paviser): Aegis's effect, renamed.
- **Encore** and **Double Cast**: the command comes back once per turn; player units only
  at first, the AI ignores them.
- Enemy Assassins use Killing Machine and the crit-based kill too.

## Turned down

Check these before proposing a skill or name again.

**Foot and trainees:** Bounty, Steal (Urchin: too weak, and an Urchin can still become
an Assassin), Battle Turner (Farmhand, and never a class skill), Pompous (big downside,
so not for a class), Well-Heeled (a personal skill), Poise (too weak), Precognition
(Elder), Tireless and Dig In (Farmhand), Lore and Gathered Power (Elder), Cleave as "hits
a second foe" and as Atk from the foe's HP, Executioner x4 crits (ends fights), Galeforce
(Swordmaster: player-phase snowball), Close Counter and Wary Fighter (too strong), Fortify
and Charisma (ally auras), Miracle-type survival skills, Phalanx with Avo or Crit (the
Hoplite isn't a dodger, and Crit is its flat innate's job), halving damage taken while
Berserk (Berserker: too strong), Heist (Canto after Steal, Loot and opening, as the
Phantom's innate: too slippery on enemy thieves; Getaway, a personal skill, does it).

**Horse:** Fire Breath for drakes; Far Shot and Harry, Breach and First Wave (Hussar);
Trample, Momentum Guard and Hold Fast (Cataphract: no new movement rules), Crit Ward and
Barding as innates (unfun on every enemy Cataphract); Envenom as the Ravager's mastery
(too weak), Pillage (far too strong, for any player unit), Ransack (Canto already follows
Looting and opening, and a Charger-raised Ravager has Battering), Ruthless (Atk on a
changing condition); Renewal (too strong), Medic (interesting but awkward), Miracle (lame
as a mastery) for the Paladin, Shared Grace (works, but other options were explored);
Spellbreaker, Seal Ward, Siphon, Arcane Edge (undercuts high-STR casters), Mana Flow and
Spellstrike (Spellknight); Crag Rider and Cave-born (Drakerider); Blight, Undying/Miracle,
Blood Magic and Mana Flow (Harbinger); Mark, Suppress (no statuses as payoff) and
Sniper's Nest (a sniper in cover doesn't fit a mounted class; +1 bow range as the payoff
could work) (Sagittary); Sunder (statuses as payoff).

**Other families:** Pack Tactics (an ally's attack drawing a follow-up strike: not an
effect for this engine), Takedown (fine, but too many +Crit masteries), Sky Dancer
(underwhelming), Dogfighter as the Whitewing's mastery (most fliers it meets are other
Whitewings), Evasive Maneuvers and Slipstream (Whitewing), Storm Song (Skysinger comes
from a physical class), Plainsong, spell-only From Above and Updraft (Skysinger), Jump,
High Jump and Lancet (explore beyond Final Fantasy's Dragoon), Bonebreaker and Sunder
(Dragoon), Basking and Dragonhide (Scaleknight: it leans on physical defense; half spell
damage was too strong next to the Juggernaut's Warding), Scholar (the Magus is promoted,
with few levels left), Remote Casting (far too strong for any class), Insight, Arcane
Arrows, Studied Weakness and Exploit (the Magus is about magic and MP), Dune Fighter,
Pure of Heart, Horse Fright (camel riders carry the Horse tag too), Absolution (the Faris
isn't a healer), Sandstorm (masteries shouldn't be that conditional), Radiance and Holy
Fervor (Faris), Horsebane, Storm Feathers and Skybane (Stormer), Unseen, Death's Grip,
Phantom Flight and Inevitable (Reaper), Towering (Mahout, too weak).

**Names:** Gendarme and Bishop (in-world institutions), Highlander, Archpriest and
Warlock at tier 1 (too strong), Prowler (sneaky when the class isn't), Windcaller (wrong
element), Howler (pop-culture echo), Squire (tier 0 named for a combat role), Spearman
(bare weapon-man), Dracoknight, Nomad, Cavalier, Trickster, Harrier (FE coinages).

## Open questions

- Whether Vault is the Phantom's innate for good; the Beastmaster's and Mahout's masteries; trainee gaps
  (see [Trainees](#trainees)).
- Feast (Alpha mastery) is Sol renamed, against the hard ruling that Luna and Sol are
  never class skills. Kept for now; the user is unconvinced.
- Whether "units lose nothing on promotion" becomes firmer (Occultist → Sorcerer drops
  Hex; slot 3 now).
- How the mastery level is defined; how tier 3 promotion works.
- *Idea:* heavy mounted classes get less MOV than their family's other classes (subject
  to balance).
- Can armour mount? (Today it can't.)
- Fencer: whether it exists, and its role. Tracker vs Archer overlap.
- Class growths.
- Whether Unstoppable still needs anything for Drag Back (Drag Back as built moves the
  user and an ally, not a foe).
