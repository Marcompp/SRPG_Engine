# Classes roadmap

Plan for building the next batch of classes from
[future_class_ideas.txt](../future_class_ideas.txt). The steps are in build order. Each
one says what it needs first and which questions to settle when it starts. Check a
step off (`[x]`) once it's built, the roster is regenerated, and
[classes.md](classes.md) describes the class.

**In scope:** Merchant, Skirmisher (the Levy), Bruiser, Warder, Shaman, Fencer,
Champion, Commando, Battlemage, Spellsword, Druid, Stalwart and Witch.

**Out of scope for now:** the Lancer (the lord spear tier 1 class; built 2026-11-26 as
a shell: promotions and map sprite, no skills yet), Templar, Bastion,
the heavy sword tier 1 class, Necromancer, the mounted tier 1 split and tier 3. Where a
class below has a promotion slot reserved for one of these, the slot is left empty
until that class is built.

## Decided so far (2026-11-18)

- **Names:** Skirmisher, Bruiser (the heavy axe class; its look is a quarterback:
  padded, helmeted, charging), Warder (the heavy staff class). "Commando" is still a
  placeholder. It has to suit a lord, since it's meant to become the Lancer's first
  promotion; Ranger is the leading candidate.
- **Heavy classes may promote into non-heavy ones.** That gives them a third slot
  without needing more heavy staff tier 2 classes. Bastion is out, and Templar is
  parked (it's also an institution name; Zealot is the alternative).
- **Ordered promotion lists** (from the ideas file): each tier 1 class lists its
  promotions in order of preference. A campaign offers the first `promotion_branches`
  that aren't in its `unavailable_classes`. Unavailable only means not offered: a
  level, event or roster can still put a unit in the class (2026-11-19).
- **The Skirmisher has no innate** for now; not every tier 1 class needs one
  (2026-11-19).

## Status (2026-11-19)

Every class exists in `classes.cfg` as a shell: weapons, movement, icon, promotions,
`rides=false` for the Merchant and Witch, and both sides of the Unarmed Parade. All
of them still lack skills (innates, Lv 10 and Lv 20) and map sprites. Caps and
promotion bonuses are set. Steps marked `[~]` are at that
stage.

New classes were added at slot 3 or later of existing lists, except the slot-2 changes
decided 2026-11-19: Swordsman → Swordmaster, Champion (Spellsword, Swashbuckler after);
Axeman → Huntsman, Champion (Battlemage, Berserker after); Footman → Hoplite,
Commando (Paviser, Chaplain after); Occultist → Warlock, Witch (Sorcerer, Wizard
after). A unit placed straight into a promoted class takes as its base the parent
listing it earliest (`Classes.bases_of`).

**Decisions left:**
- *Settled 2026-11-19:* the Warder's slot 2 stays Battlemage and the Druid isn't
  special, for now; the Juggernaut's 3 parents in the first two slots (Guard, Sentry,
  Bruiser) are an accepted exception.
- **Skills:** the tier 1 classes are done (2026-11-19: Bruiser Ram, Fencer Riposte,
  Warder Max MP +5, Shaman Attunement, Skirmisher Sally; the Monk swapped Max MP +5 for Serenity). Tier 2 and special skills (2026-11-19): Champion Veteran and
  Parry, Commando Skirmish and Quick Draw, Battlemage Arcane Hide and Runeblow,
  Spellsword Imbue and Flourish, Stalwart Mana Plate, Witch Hexcraft, Merchant Golden
  Arm, Stalwart Arcane Aegis. Open: the Druid's second innate and
  mastery (waiting on a direction for the class). Caps and promotion bonuses are set
  (2026-11-19; every class's promotion bonus also gained MP +2), along with rebalanced caps for the Berserker, Gladiator, Mariner,
  Swashbuckler, Sorcerer and Warlock.
- **Mount cap with class caps:** `docs/mounts.md` agrees on 12, the code
  (`Campaign.GBA_MOUNT_CAP`) uses 15. It decides how the Witch compares with the
  mounted fliers.
- **Map sprite cells** (sheets reorganised 2026-11-20: the mounted tier 1 classes moved
  to `tier1_mounted.ase`; tier 1 and tier 2 have a column per weapon and a heavy bottom
  row). Drawn: every tier 1 class of the batch (Skirmisher (1, 1), Fencer (3, 3), Shaman
  (4, 3), Bruiser (2, 4), Warder (4, 4); the Sentry redrawn at (0, 4), its old design
  now the Bruiser's), and every tier 2 class: Champion (2, 2), Druid (0, 3), Commando
  (1, 2), Spellsword (3, 2), Battlemage (2, 3), Stalwart (4, 4). Special sheet: Merchant
  (2, 0), Witch (4, 1). Every map sprite of the batch is drawn.
- **Old save names:** Battlemage and Shaman were old ids (the Wayfarer's and
  Occultist's before 2026-10-25); they're off `renames.cfg` now, as the database editor
  does when a name is reused.

## Phase 1: foundations

These steps come first because nearly every new tier 2 class is a third or later
promotion slot. With today's flat `promotes_to` lists, adding Champion to the
Swordsman would give every existing campaign three options.

### 1. [x] Ordered promotion lists and the campaign's promotion count

Built 2026-11-19:
- Campaign rules `promotion_branches` (default 2) and `unavailable_classes` (default
  none).
- `Classes.offered_promotions` is what every promotion offer goes through: prep's
  Promote, a promoted unit's first pick in the other configuration, and the glossary.
  It covers `skips_to` too. `Classes.promotions` stays the full list, for "who leads
  here" lookups.
- Mounted trees offer every available class whatever the count (the Charger and Jouster
  already have three, by design).
- Database editor: listed promotions come first, in order, with a "<" button to move
  one earlier; checking a new one adds it at the end. `ClassDatabase.problems()` flags
  a class listed twice.
- Roster: lists are numbered (slots past 2 in italics), tier 2 classes show each
  parent's slot, and the promotion graph counts parents in the first two slots, with
  later ones in brackets.

Not done: a per-campaign override of a single class's list (no need yet).

### 2. [x] Special classes can't mount

Built 2026-11-19: a class field `rides=false` (Performer, Flagbearer, Rogue, Assassin,
Phantom), checked on the unit's base class and promoted foot class by
`Classes.rides`, the way trainees already rode nothing. Prep says "A Performer doesn't
ride." The database editor has a "Can ride" checkbox. A narrow flag, not a general
`special` field: the thieves' other special behaviours get designed on their own.
The Merchant and the Witch get it when they're built.

## Phase 2: classes that fit the existing trees

These need no new tier 2 classes.

### 3. [~] Skirmisher (spear tier 1)

Built 2026-11-19: the class (promotes to Mariner, Gladiator, then Vanguard), its
Unarmed Parade units, its classes.md entry, its Lv 10 Sally. Left: its map sprite. Trainees: the Farmhand's first
tier 1 (2026-11-20), the Lass's third.

- The self-taught sibling of the Footman: more STR, less DEF and DEX, a little more AGI.
  No innate for now.
- Promotes to Mariner and Gladiator, with Vanguard reserved for slot 3.
- Map sprite: tier 1 sheet, cell (1, 1).
- Rascal, Lass and Farmhand could list it in their `promotes_to` and `skips_to` lists.
- The Footman's slot 2 moving from Gladiator to Commando is a decision left (see Status).
- *Question:* its Lv 10 skill. It must not repeat the Footman's or Axeman's (soft
  rule on overlapping skills).

### 4. [~] Bruiser (heavy axe tier 1)

- Player-phase melee armour: STR and DEF, less DEX than the Guard. The Guard holds a
  line; the Bruiser drives into one.
- Promotes to Vanguard and Juggernaut, then Champion (slot 3, non-heavy, step 6).
- Map sprite: tier 1 sheet, cell (2, 4) (the heavy row). The portrait uses the armoured outfit rule.
- *Questions:* its skill hook. Option: a Lv 10 knockback or shove. This depends on the
  "shoving enemies" to-do item, and it changes position, not damage, so the hard rule
  is fine. Otherwise a stat skill (Guard: Defense +2, Sentry: Max HP +5).

### 5. [~] Merchant (special, standalone)

Built 2026-11-19: Bargain (`buy_discount=25`: 25% off in map shops, via
`Shop.buy_price`; not in prep, not when selling) and Inventory (`convoy_reach=1`: a
Convoy command on the map for it and adjacent army units, `BattleConvoy`, put and
take, doesn't end the turn). Left: its mastery and map sprite.

- Axes. Innates **Bargain** (lower shop prices) and **Inventory** (the unit and the
  units next to it can use the convoy). Its own caps; masteries possible.
- Engine work:
  - Bargain: a price hook in `Shop` for the buy price (and the sell price?).
  - Inventory: an on-map convoy command (today the convoy is reached from prep and when
    items overflow).
- Special sheet cell; doesn't mount (step 2).
- *Questions:* who gets Bargain's discount (the unit standing on a map shop, the prep
  shop if a Merchant is deployed or in the army, or both). Whether Inventory means
  taking and putting, or taking only. Its mastery.

## Phase 3: new tier 2 classes

For each one: `classes.cfg` entry, innate, Lv 20 mastery, caps, promotion bonus, icon,
a tier 2 sheet cell, and a portrait outfit rule if one is needed. Free tier 2 cells
are (2, 2), (0, 3), (2, 3) and row 4. Champion is pencilled in at (2, 2).

The parent slots below come from the ideas file. A class reachable only from slot 3 or
later doesn't appear in a 2-option campaign; those are marked **slot 3+ only**.

### 6. [~] Champion (sword, axe)

- The sturdy, shield-carrying sword class: well-rounded, with a viking feel. Its
  innate is a shield parry. It has to stand apart from the Swashbuckler.
- Parents:
  - Swordsman, slot 2. **This moves Swashbuckler out of the Swordsman's first two.**
  - Axeman, slot 2. **This moves Berserker or Huntsman out of the Axeman's first two.**
  - Corsair, slot 3.
  - Bruiser, slot 3.
- *Question:* confirm the Swordsman and Axeman reorders. They change what the demo's
  and the Princess campaign's units are offered. Check the campaign and level data that
  name Swashbuckler or Gladiator.

### 7. [~] Commando (spear, bow); the name is a placeholder

- Fast infantry that covers ranges 1 and 2 without magic. The coverage comes from its
  weapons, not from a skill.
- Innate idea: mobility after a bow attack. This must stay clear of Canto, which is a
  mount skill.
- Parents:
  - Footman, slot 2, replacing Gladiator, which goes to the Skirmisher (step 3).
  - Archer, slot 3.
  - Sentry, slot 4.
  - Lancer, slot 1 (2026-11-26).
- *Questions:* the final name. Whether the Tracker's "Ranger" idea is the same class.

### 8. [~] Battlemage (staff, axe)

- Parents: Shaman (slot 2), Mage (slot 3), Axeman (slot 3), Warder (slot 4).
- Until the Shaman exists, it's **slot 3+ only**.
- *Questions:* identity. Ideas: a melee caster, an MP-fed axe user, or a "terraforming
  bruiser". Its tier 3 (Archmage or Exemplar) can wait.

### 9. [~] Spellsword (staff, sword)

- More physical than the Sorcerer.
- Parents: Fencer (slot 1, step 12), Swordsman (slot 3), Mage (slot 4).
- **Slot 3+ only** until the Fencer is built.
- *Questions:* what separates it from the Sorcerer, Spellknight and Faris, which also
  use sword and staff. Its weapons alone won't, so its innate and caps must. It could
  also wait for the Fencer.

### 10. [~] Druid (staff, bow)

- Parents: Shaman (slot 1), Tracker (slot 3), Monk (slot 4).
- *Questions:*
  - Special class or not (the ideas file is undecided).
  - Its kit needs to differ from the Magus, which uses the same weapons on a camel.
    Nature or terraforming spells are an obvious direction.

### 11. [~] Stalwart (heavy; staff, sword, spear)

- The premier armoured caster: a holy knight.
- Parents: Warder (slot 1), Guard (slot 3), Monk (slot 3).
- *Questions:* its innate and mastery. Magic defence is current MP, so heavy DEF plus MP
  is tough in both directions; watch its caps.

## Phase 4: tier 1 classes that need phase 3

### 12. [~] Fencer (sword tier 1, lord)

- Formal and defensive, DEX-focused; more defensive than the Swordsman and Corsair.
  One of the lord tier 1 classes, so lords don't use the same classes as everyone else.
- Promotes to Spellsword and Swashbuckler, then Swordmaster (slot 3) and Champion
  (slot 4).
- Map sprite: tier 1 sheet, cell (3, 3).
- *Questions:*
  - Its innate, if any: parrying fits the identity, but the Champion's innate is
    planned as a shield parry. Keep the two distinct, or make one lead into the other.
  - Its Lv 10 skill.

### 13. [~] Warder (heavy staff tier 1)

- The caster that can stand on the front line: defensive and warding spells,
  short-range healing. The defensive mirror of the Monk.
- Promotes to Stalwart, then slot 2, then Battlemage (slot 4) and Chaplain.
- Map sprite: tier 1 sheet, cell (4, 4) (the heavy row).
- *Questions:*
  - Slot 2, now that Templar and Bastion are out: Chaplain (non-heavy, the priest who
    lays down the armour) or Battlemage.
  - ~~Juggernaut's skill Warding echoes the class name.~~ Resolved 2026-11-23: the
    Juggernaut no longer has Warding (its +5 magic defense is in Unstoppable).

### 14. [~] Shaman (staff tier 1)

- Informal, spiritual, tribal, more defensive. Exoteric, support and terraforming
  spells.
- Promotes to Druid, Battlemage, Wizard, then Warlock.
- Map sprite: tier 1 sheet, cell (4, 3).
- *Question:* what sets it apart from the Mage, Monk and Occultist beyond theme (its
  starting spells, its Lv 10 skill).

## Phase 5: Witch

### 15. [~] Witch (staff; flies on a broom; can't mount)

Built 2026-11-19: the Occultist's slot 2; innates Flying (new skill: flying movement and
the flier tag) and Hex; `rides=false`; map sprite in the special sheet's cell (4, 1).
Left: its mastery.

- An Occultist promotion; an Archwitch tier 3 can wait.
- Its flying comes from the class (`move="flying"` with no mount), like a special case.
- Depends on steps 1 and 2, and on a solution for flier map sprites (still open in
  todo.md's art table).
- *Questions:*
  - Its mechanic beyond flight: a hex or curse specialist? Status spells?
  - Its place in the Occultist's list. The ideas file has Warlock, Necromancer, Witch,
    Sorcerer, Wizard. With the Necromancer not built, the Witch is slot 2 and **pushes
    Sorcerer out of 2-option campaigns**, unless the list is ordered differently.
  - Whether it counts as a special class.

## Phase 6: wrap-up after each class

- Added to the Unarmed Parade test map (`data/levels/unarmed_parade.cfg`) on both sides
  (male player, female generic enemy): its test fails until every class is there.
  Each side has free cells left in its 12x10 block (enlarged 2026-11-19).
- `tools/class_roster.gd` regenerated and its data notes clean.
- `docs/classes.md`: identity entry, glossary terms where new.
- `future_class_ideas.txt` and `todo.md` updated (the Levy and Merchant items come off
  the to-do list).
- Portrait outfit rules for the classes whose look differs (Witch hat, Merchant).
- Tests: `test_data` and `test_database` pass, and `ClassDatabase.problems()` is empty.

## Order at a glance

1. Promotion lists and counts.
2. No mounting for special classes.
3. Skirmisher.
4. Bruiser.
5. Merchant.
6. Champion.
7. Commando.
8. Battlemage.
9. Spellsword.
10. Druid.
11. Stalwart.
12. Fencer.
13. Warder.
14. Shaman.
15. Witch.

Steps 3–5 only need step 1 if they add a third promotion slot. They can be built
first if those slots wait.
