# To do

**Goal:** a feature-rich engine for Fire Emblem-style strategy RPGs, focused on emergent
ludonarrative.

**Inspirations**
- FE4 and FE5: ludonarrative resonance, gameplay flow, pacing
- FE5: balance and jankiness
- GBA FE: presentation, UI, game feel, approachability
- FE9 and FE10: base mechanics
- 3DS FE (Awakening, Fates): UI, QoL, UX, unit customization
- FE2/Echoes: experimental mechanics

`[ ]` open, `[~]` partly done (what's left is written after it). Finished things come off
this list. They're described in [docs/features.md](docs/features.md), and git history
keeps the rest.

---

## Playtest feedback (the demo)

**Demo content**
- [~] The Prologue Royal Guard is unpredictable. A woken watchman now spends that phase
  waking up; check it again in the next playtest

**Engine**
- [ ] Notices, next: jingles (the map music dips while one plays; needs the sound files), forage finds,
  skills learned, weapon ranks, recruits
- [ ] Skipping single lines of dialogue (low priority). S skips a scene and holding X types faster
- [~] Sometimes the placeholder sprites appear before the real map sprites load
- [ ] The camera can be jarring. Long jumps now pan and ease in
Autocursor is jarring after reinforcements (make it visually the same as the camera pan after reinforcements?)
- [ ] The choice UI is bad
- [ ] Shopkeepers for the demo's shops (chapter 3's stall, chapter 10's harbour, the prep
  shop): names and lines, once the shops are playtested
- [ ] (low priority) AI planning: attack scoring is most of what's left; skipping units without
  auras in Skills.battle_mods would cut it further
- [ ] House events/dialogue seem to take a while to load
- [X] After taming, the Beastmaster kept using the selected animation (Tame now clears its facing: check in game)
- [ ] The swordfighter's generic portrait seems not to work properly

## Events

Final goal: nothing about a map or chapter is hardcoded. A robust event system defines it
all, covering everything GBA FE eventing can do.

Nothing open right now; new gaps go here as campaigns find them.

## Mechanics

- [ ] Ranch prices should take a steed's current stats into account somewhat (design open)
- [ ] The info button should work for any sort of menu or selection, giving help text on every option, etc
- [ ] The list menu should be organised by faction
- [~] Mounts: phases 3 to 5 are open (Bond (X), natural attacks, Drag Back (X), variant species,
  capture, raising), each waiting on design answers ([docs/mounts_roadmap.md](docs/mounts_roadmap.md))
- [ ] Find some utility for Int for non-magic users
- [~] Permadeath mechanics. Death rules and the fallen record are built; necromancy is
  designed and not built yet ([docs/permadeath.md](docs/permadeath.md))
- [ ] Weapon forging
- [ ] Weapon enchanting
- [X] Transforming skills and commands
- [ ] More janky spell effects:
  - utility spells
  - map-changing spells (freeze water, burning tiles, a breakable earth wall...)
- [ ] (low priority) Biography moments with gameplay effects, e.g. a unit that keeps
  narrowly surviving learns Miracle
- [~] Settle which racial traits count as skills (almost all of them)
- [ ] In-battle skill popups
- More status effect ideas ([docs/status_effects.md](docs/status_effects.md))
- More faction ideas ([docs/factions.md](docs/factions.md))
- [ ] Capture mechanic (will need designing)

- [~] Steed+carry edge case. Built: an unhorsed rider's passenger stays on the mount, a rider who rides it takes the passenger on, and a bolting mount sets it down first (as near as there's room). Left: the carried unit's own options below. When a mounted unit is unmounted somehow while carrying an unit - the carried unit remains with the steed if it survives, and is dropped to the nearest available tile. If a player unit is being carried by a riderless steed, selecting the steed (even if it's not player controlled) will give them two options - to be dropped/dismount/whatever and to tame/take control of the steed (grayed out if the unit is incompatible with the steed), which will cause the unit to mount the steed. If the steed is mounted by another unit, then the carried unit will be then carried by the resulting mounted unit. If the steed is killed, or inventoried, etc, the unit will be dropped to the nearest available tile. If the steed flees the map, the unit is gone from the map too, and what happens to it will depend on future design for unit capture / steed fleeing / etc

- [ ] Review Steal mechanics (stealing weapons should absolutelly be possible, but gated by the thief's stats)
- [ ] Shoving enemies - it probably should be allowed. Enemies should only do it if a) they decide to target an units they can shove but cannot damage or b) they'll be shoving the target into hazardous terrain (not implemented yet). All Heavy armor classes should have an innate skill that prevents them from being shoved by enemies (but not allies).

- [ ] Skill that makes unit untargettable (for scenary/non-combatents)
- [ ] Skill that makes the unit un-selectable and un-inspectable (and excluded from the list screen)
- [ ] Skill that makes the unit be treated as (breakable) terrain
Example usecase for the two above features: Having Sir Plinth appear in the castle as a statue. This would be accomplished by having him appear in the map as petrified unit that cannot be selected or inspected. Hovering over him would show Sir Plinth, and his HP as if he was destructable terrain.


## Classes and data

More class ideas: [future_class_ideas.txt](future_class_ideas.txt). The next batch
(Merchant, Skirmisher, Bruiser, Warder, Shaman, Fencer, Champion, Commando, Battlemage,
Spellsword, Druid, Stalwart, Witch) is planned in [docs/classes_roadmap.md](docs/classes_roadmap.md).

- [ ] The Warlock's own innate skill (it borrows the Occultist's Hex for now)
- [ ] Classes for pure monster units with no weapons
- [ ] Special classes can't mount: Performer, Flagbearer and thief classes (Steal: Rogue,
  Assassin, Phantom) ride today, and lose Dance/Inspire while mounted. Thieves count as
  special classes in other ways too
- [ ] Rework Big Game (Huntsman) and Wyrmbane (Dragoon)
- [ ] (idea, subject to balance) Heavy mounted classes (Cataphract, Harbinger, Scaleknight)
  get less MOV than their family's other classes; today MOV comes only from the mount
- [ ] The Levy (name TBD): a second tier 1 spear class, promoting to Mariner or Gladiator
- [ ] Merchant, a special class: uses axes, with the innate skills Bargain (lower shop prices)
  and Inventory (the unit and adjacent units can use the convoy)
- [ ] (low priority) A third set of tier 1 classes for lords:
  - Sword: Fencer, promoting to Swashbuckler or Vanguard/Duelist
  - Spear: Lancer, promoting to Hoplite or Vanguard
  - Axe: a heavy axe class, promoting to Juggernaut or Vanguard
- [ ] (low priority) Third promotions, ideas:
  - Mage → Battlemage: axe and staff, maybe shared with the Axeman
  - Tracker → Ranger: bows and spears? Maybe shared with the Levy and the Archer
  - Monk: a promotion shared with one of the heavy classes
  - Corsair and Brute → a Viking-like class (FE's Hero) with a shield parry skill;
    needs to stand apart from the Swashbuckler
  - Swordsman → Spellsword (sword and staff)
  - Footman → Paviser?
- [~] Random names for generics. Names are done; random looks are the
  [random portraits](#presentation) item
- [~] Database editor. Classes and mounts are done; the rest of the data is still to come
- [~] Per-campaign feature toggles. Death, stat caps, level caps, promotion and reclass
  rules exist (Campaign.RULES); more as campaigns need them

## UI

- [~] Reorganise the info screen for the new resolution. Still to do:
  - Stat page: a radar graph, and some subtle way to tell growths
  - Items page: item icons; rethink whether spells belong there
  - Skills page: icons (low priority)
- [ ] Fix the map icons attached to units
- [ ] Outside the map, when the map is smaller than the screen: a thick, smooth, blurry fog
  of war in a 2D-HD style

## Art

**Map sprites** ([docs/map_sprites.md](docs/map_sprites.md))

| | Idle | Active | Walking |
|---|---|---|---|
| Tier 1 | done | | |
| Special | done | | |
| Tier 2 | done | | |
| Tier 2 mounted | horse done | | |
| Steeds without riders | partly | | |
| Fliers | solution needed | | |

- [ ] Layers for variants: weapons, unarmed, gender, race...
- [~] Map sprites clearly told apart by class, using the faction palette

**Portraits**
- [~] Portraits in game ([docs/portraits.md](docs/portraits.md))
- [ ] Hats for every class generic to use
- [ ] Clothes for every class generic to use
- [ ] Many more hairstyles
- [ ] New layers: scars, masks, etc
- [ ] Put more limiters in the randomization (stop the random position fluctuation for now, mark down which components are incompatible, etc, etc)
- [ ] Better sort out the color ramp situation
- [ ] Divide hair into three layers (front for fringes, regular for the back of the head, back for long hair, etc)
- [ ] Add shadow to portraits in info screen?
- [ ] Outline solution

**Battle graphics**
- [ ] Everything
- [ ] Units
- [ ] Background

**Tiles**
- [ ] Everything

**Status Icons**
- [ ] Everything

## Presentation

Long-term goals:

- [ ] Random portraits for generics: combinations of eyes, face shape, nose, mouth, colouring,
  facial hair..., with a hat and clothes from the starting class for the generic look
- [ ] FE4/5-style map animations (only magic and other special commands get them)
- [ ] FE4/5-style flow for battle animations, with GBA FE-inspired graphics
- [ ] 2D-HD art style, if possible, ideally chosen per campaign
- [~] Sound: step sounds per move type are in and most effects are recorded; there's no
  music yet, and some effects are still placeholder synth
