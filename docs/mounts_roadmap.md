# Mounts roadmap

Step-by-step plan to build the rest of [mounts.md](mounts.md). Steps are in build
order: each lists what it needs first and the questions to settle when it starts.
Check a step off (`[x]`) once it's built and mounts.md is updated.

## Done so far

- First version (2026-10-09): stable, stat formula, mount EXP and level-ups, dying
  together and Loyal, generated enemy mounts, the status screen's Mount page.
- Class lines per family (2026-10-19): foot classes pair with mounted classes per
  family (`mounts`), mounted promotion trees, branch picking in prep. Drake, Beast,
  Thestral, Gryphon and Elephant lines; Hippogryph; placeholder species.
- The `beast` tag (weak to Fire, resists Ice).

## Decided for this plan (2026-10-19)

- **Data layers:** a family table plus variants. Families hold the defaults; species
  are variants that inherit them and override what they list. Rider restrictions
  live on the family or variant; classes keep naming which mounted class a foot
  class becomes.
- **Capture:** Unhorse plus fleeing riderless mounts.
- **Raising:** feed items and stable training.
- **Parked until resurrection is designed:** Bond's revive-together, the undead
  template, undead variants. Breeding comes last.

## Phase 1: data foundations

### 1. [x] Family table

- New `data/mount_families.cfg`, one section per family. `mount_species.cfg` entries
  become variants: `family` plus what they change. `Mounts.species_data()` returns
  the merged result, so callers don't change.
- Canto moves from the mounted classes to the family, as a family skill (`skills=["Canto"]`;
  Beasts and Elephants have none, and a variant can drop it with `"-Canto"`).
- The class line moves here too (see "Class lines" below); the classes' `mounts`
  pairings and mounted classes' `family` field go away.
- Tests: every variant's family exists; merged data is complete; removals ("-tag")
  name something the family has.

**What lives where** (decided 2026-10-19). A variant inherits everything from its
family and may override anything except the family-only fields.

| Field | Where | How a variant changes it |
|---|---|---|
| Name, identity | family only | can't |
| Class line (`line`) | family default | replaces (Bear: Beastmaster only, no Alpha) |
| `move`, `mov` | family default | replaces (Night Mare, Twinkling Reindeer fly) |
| `tags` | family default | adds; `"-tag"` removes one (Hippogryph adds `horse`) |
| Innate skills | family default | adds; `"-Skill"` removes one (pygmy drakes add one per color) |
| Canto | family default | replaces |
| Rider rules: gender, tier, refused/required tags | family default | per rule: a variant sets only the rules it changes (Bear: tier promoted) |
| Natural attack | family default | replaces (Deer: Antler in the Horse family) |
| Gender ratio | family default (50/50/0) | replaces (Gelding, Night Mare, Magitek Horse) |
| `exp_rate` | family default | replaces |
| Stats: base, growths, caps | family baseline | adjustments only (`base_change={"str": 1, "agi": -1}`, `growth_change`, `cap_change`) |
| Can become undead | family default | replaces (off for Magitek Horse, Night Mare) |
| Breeding group | family default | replaces (Deer, Elk, Reindeer: each their own) |
| Color pools (fur, mane, eye, hoof) | variant only | |
| Sprite (own body or the family's) | variant only | |
| Description | variant only | |
| Fertile | variant only | |
| One of a kind | variant only | |
| Rarity, price | variant only | |

**Names:** each family keeps a plain variant with the family's name (Pegasus,
Drake, Gryphon, Thestral, Elephant). The Horse family has none since the breeds
came in (2026-11-07): its plain horse is the Rouncey, and old saves' `"Horse"`
mounts become Rouncey (renames.cfg). The Beast family has no plain variant either:
Bear and Warg.

**Class lines** (decided 2026-10-19). Mount compatibility comes from the mounts, so
a new foot class rides whatever matches its weapons with nothing to pair by hand.

- A family's `line` maps a weapon type to the mounted class a rider with that weapon
  becomes; a variant can replace it. The target can be tier 1 or promoted.

```ini
[Horse]     line={"sword": "Equestrian", "spear": "Cavalry", "axe": "Outrider", "bow": "Nomad", "staff": "Wayfarer"}
[Pegasus]   line={"spear": "Flier"}
[Drake]     line={"axe": "Charger"}
[Beast]     line={"bow": "Wolfrider"}      ; Warg uses it as is
[Bear]      line={"bow": "Beastmaster"}    ; variant: no Alpha
[Gryphon]   line={"sword": "Gryffnight"}
[Thestral]  line={"axe": "Reaper"}
[Elephant]  line={"bow": "Mahout"}
```

- **Tier 1 targets** come from the weapons of the rider's tier 1 (base) class: a tier 1
  rider becomes that class (Archer → Wolfrider); a promoted rider picks among its
  promotions (Marksman → Alpha or Beastmaster).
- **Promoted targets** come from the weapons of the rider's promoted foot class, and
  only promoted riders get them (an Assassin, with bows, rides a bear as a
  Beastmaster; a Marksman on a bear gets only Beastmaster).
- This keeps today's results: an Assassin on a horse gets the Equestrian's promotions
  (through its base class, the Rogue), not the Nomad's too.
- **Several matches** (a two-weapon tier 1 class, say) are all options: prep asks,
  and the pick is kept for good, like a promoted branch.
- Roster `"mounts"` overrides stay, for special characters.
- Mounted classes no longer say which family they belong to: a class is mounted if
  some line names it, or it's a promotion of one that is.

### 2. [x] Rider rules as data

- Rules on the family, overridable per rule by a variant: `gender`, `tier` (tier 1 /
  promoted), and tags: `refuse_tags` / `require_tags`, checked against the rider's
  tags **before** mounting (its class's move type and `tags`, its race's, its body
  skills'). Weapons need no rule: a weapon the line doesn't list can't ride.
- **Default refused tags** (every family unless it says otherwise; decided
  2026-10-19): `heavy` (no heavy unit rides), `ship` (Galley), `spirit` (spirit
  races; the Ghost horse requires it instead) and `horse` (Centaurs and Minotaurs
  already are one). This replaces the hardcoded Centaur check.
- Edge cases get a free-form tag on the class (its existing `tags` field) that a rule
  refuses or requires. The editor shows them as a comma list; the checks warn about a
  tag nothing uses.
- Checked in a fixed order; prep shows the first rule that fails.
- Built order: refused tags, required tags, tier, a class for its weapons, the race's
  "mounted" ban (kept on races for now), gender.
- No Warg tier rule: a Wolfrider that promotes on its warg must be able to get back
  on it, so wargs take any bow user and bears (promoted only) give Beastmasters.

### 3. [x] Mount gender rule

- `gender_ratio` per family/variant (default 50 male / 50 female / 0 none), replacing
  the coin flip in `Mounts.generate`. Night Mare 0/100/0, Gelding 100/0/0, Magitek
  Horse genderless. Built 2026-10-19 (same format as races'); the variants that need
  it come in step 12.

### 4. [x] Hoof color slot

- A `hoof` color key and ramp next to fur, mane and eye; pools per variant.
- **Art:** you add hoof key colors to the mount cells in the sheets; best before more
  mount sprites are drawn.
- Built 2026-10-19: role `hoof`, 4 shades, keys `2a2420`, `4a4038`, `6e6258`,
  `958878` (darkest to lightest); ramps black, grey, tan, gold; pools per species. The
  hoof pixels of the existing mount sprites are still to repaint with these keys (by
  hand); until then they keep their current colors.

### 5. [x] Database editor: Mounts tab

- Families and variants: fields, inherited values shown greyed, checks, rename
  everywhere (rosters' `"species"`, map sprite names, stable saves).
- Makes tuning the placeholder stats practical.

## Phase 2: movement

### 6. [x] Terrain skills and mounts

- Today the rider's Swimming, Climbing and Forester are dropped when it rides (the
  mount moves for it). Decide how rider and mount terrain skills combine, so mounts
  can carry them (Kelpie swims, Beasts have Forester, Night Mare flies).
- Built 2026-10-19. Terrain skills are now ratios (`terrain_ratios`) on the move
  type's cost: below 1, min(cost, max(1, cost x ratio)); above 1, a penalty (cost x
  ratio); different skills' ratios multiply. Foot units keep their old costs
  (Forester x0.75/x0.6, Climbing x0.5/x4/7, Swimming x1/3/x0.3).
- While riding: the foot class's and race's terrain skills drop; the rider's own
  (personal, learned, equipment), the mounted class's and the mount's apply.
  Forester moved from the Beast classes to the Beast family.
- Mount skills only change terrain costs; a variant that moves differently sets
  `move` (Night Mare: flying).

### 7. [x] Drake movement

- Decided 2026-10-19: keep the `drake` move type (land dragons, no swimming). Costs
  in `data/terrain.cfg`: hills 2, mountains 4, sand 0.7, dunes 1; forests, thickets,
  snow, ice, water and indoors as a horse. The comparison that led there:

| | `drake` move type (built) | Foot + Climbing + Swimming |
|---|---|---|
| Hills / mountains | 2 / 4 MOV | 2 / 4 (Climbing's costs are the same) |
| Water | impassable | rivers, lakes, sea 2; waterfalls 6 |
| Movement priority | 3, ties horse: beats a rider's racial flying or heavy | 0: a rider's racial movement wins |
| Race/skill "+MOV on foot" bonuses | don't apply | apply |
| Tag, weaknesses | `reptile` (the species') | same |

## Phase 3: skills

### 8. [x] Inseparable (Bond)

- Skill `excludes` field (Inseparable excludes Loyal, both ways): a grant by choice
  greys out an excluded skill, a random grant leaves it out of its pool. A unit that
  ends up with both anyway: Inseparable wins, Loyal does nothing. Loyal is otherwise
  unchanged.
- The bonded mount can't be unassigned: the stable greys it out and says why.
- Immune to Unhorse (with step 13). Revive-together is parked.
- Named Inseparable, personal only, not a mastery skill (decided 2026-11-05).
- Built 2026-11-05: the skill (rider's or mount's own), `excludes` (switched off in
  Skills.of; learning and scrolls refuse an excluded skill, the scroll's Use greyed),
  Loyal's save checking it, and the stable (the mount greyed; dismounting or switching
  mounts refused, with the reason). Unhorse immunity waits for step 14; no random
  skill grants exist yet.

### 9. [~] Natural attacks

- Designed 2026-11-09 (rules and stats in [mounts.md](mounts.md)): innate weapons of
  type `natural`, granted by a skill, with no uses, no item slot and no place in the
  triangle. Breath stays an ability that Silence blocks.
- Mount attacks offered next to the rider's weapon, not replacing it: Fang (Drakes,
  Beasts), Antler (deer family), Tusk plus Trample (area; Elephants).
- Races too (Troll: Tusk, Minotaur: Horn, Lizal: Fang), and the Beast class, which
  adds Mt to them.
- Built 2026-11-09: the six weapons and skills; Fang (Lizal, Drake and Beast
  families), Talon (Gryphon family), Tusk (Troll, Elephant family), Horn (Minotaur). Claw and Antler have no
  owner yet (no deer species exist).
- Built 2026-11-09: the Beast and Steed classes (`creature`, no promotion). A creature's
  race is its mount species (`"race": "Warg"`; Races.is_species): that gives it the
  family's movement, tags and skills, and its sprite is the species' on the steeds
  sheet (MapSprites.sprite_of). Beast's innate skill is Feral (+3 Atk with natural
  weapons; the name is provisional).
- Still to do: Trample; which family's riderless steeds are Beasts and which Steeds
  (step 14), with their level and stats copied from the mount record; creatures that
  aren't mounts (Wyvern, Sea Serpent) and transformed forms, which need a cell and,
  for the first two, a species nobody can ride.

### 10. [ ] Drag Back and Beastmaster skills

- Drag Back (Beasts and Wargs, instead of Canto; decided 2026-11-05): an innate
  movement command like Shove. The unit steps back one tile away from an adjacent
  target, which follows into the tile it left. Unusable if the tile behind the unit
  (opposite the target) is blocked. Built 2026-11-05 as a family skill on the Beast
  family: allies only, like Shove (the ally must be one that can be Shoved); it ends
  the unit's turn.
- *Ask then:* the Beastmaster's mount-centered utility skills.

### 11. [ ] Mounted class learned skills (optional here)

- Mounted classes have no Lv 10 skills yet; classes.md also proposes Lv 20 mastery
  skills. (Inseparable, once called Bond, isn't one: decided 2026-11-05.)

## Phase 4: variants

### 12. [ ] Variant species

Needs steps 1 to 4, and 6 and 9 for some. Data first; sprites come as you draw them.

- **Plain:** Destrier, Gelding, Warhorse...; Mule, Donkey, Zebra; Pegasus variants
  (Standard, Ravenwing, Pegahorse); Mammoth; pygmy drake colors (a different innate
  skill per color); Jaguar/Tiger (maybe).
- **Need new skills or movement:** Unicorn (female riders, healing skill), Kelpie
  (Swimming, Aquatic), Deer/Elk/Reindeer (horns), Twinkling Reindeer (flying),
  Night Mare (flying, shadow teleport, always female, can't breed), Magitek Horse
  (heavy, genderless, one of a kind), Ghost horse (spirit; spirit races only).
- *Ask then:* stats and skills per variant, in batches.

## Phase 5: getting and raising mounts

### 13. [ ] Enemy mounts scale with the chapter

- Today an enemy's mount is half its rider's level. mounts.md wants it to scale with
  the chapter, so late enemies ride mounts worth capturing.
- *Ask then:* the formula (chapter-based, rider-based, or a map setting).

### 14. [~] Capture: Unhorse and fleeing mounts

Rules decided 2026-11-10: see "Mount survives the rider" in [mounts.md](mounts.md).

- Built 2026-11-10: Loyal ends the fight with a notice, and sets down a passenger the
  rider can't carry on foot. Unhorse (the Jousting Lance): the rider falls on foot, the
  mount stays as a riderless unit (Unit.from_mount: Beast or Steed by natural weapon,
  its record kept), Spooked, carrying the rider's passenger. Spooked Steeds bolt off
  the map's edge, Beasts go berserk; player ones act at the end of the player phase;
  none hold up a rout. Soothe and Ride, with the shared gate. When the chapter is won,
  the player's go to the stable.
- Built 2026-11-11: Beast Tamer (the Beastmaster) Tames, in place of Soothe: any
  Spooked mount, or hostile creatures at half HP or less (greyed out above it); a wild
  one gets its mount record then.
- Built 2026-11-12: Soothe for friendly sides' mounts (they stay on their side and can
  act this phase), Tame for everyone else's: anyone Tames a Steed, Beast Tamer adds
  Beasts. A tamed unit acts right away and sets its passenger down first. Ride picks
  the class when there's a choice, and shows greyed out with the reason when no
  adjacent mount takes the unit.
- Still to do: mounts placed by a chapter (default AI by class); Tame as a chance;
  a unit carried by a riderless mount Soothing or Riding it from there ([todo.md](../todo.md)).
- *Ask then:* can enemies Soothe or remount?

### 15. [ ] Raising: feed items and stable training

- Feed: consumables used in prep on a benched mount, giving EXP (maybe stat-specific
  feeds). The EXP depends on the item; the first one gives a full level.
- Training: benched mounts gain EXP between chapters, on their own or assigned.
- *Ask then:* prices, whether training needs a slot or a trainer unit.

### 16. [x] Buying mounts

Built 2026-11-06 as Ranches (design and data: [economy.md](economy.md)): map ranches and
the prep screen's Ranch sell unique steeds, set by hand or rolled from per-shop criteria,
with a full preview. Bought steeds go to the stable (or under the buyer). Prices are
placeholders.

## Parked

- **Resurrection** (not designed): Bond's revive-together, the undead template
  (skeleton, zombie), undead variants, the Ghost horse's undeath.
- **Breeding** (last): breeding groups, fertile flag, crosses table, foals
  inheriting growths or skills.
- **Small open items:** rename Thestral before release; the Fish family (maybe).
  Settled 2026-11-05: INT stays halved (mounted mages should be worse); the
  Nomads/Scouts naming is solved.
