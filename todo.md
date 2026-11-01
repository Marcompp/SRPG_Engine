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
- [X] I think some reinforcements near the end of Ragefest Ch1 are missing
- [ ] I'm pretty sure the timing of Agitha's join event is wrong - it's meant to happen at the start of the turn, when the conditions are met, not immediatelly after conditions are met

**Engine**
- [~] Weapon breaking needs an indication. There's a big "<weapon> broke!", a sound and a beat to read it; more to come
- [X] Skip dialogue. S skips a scene and holding X types faster; skipping single lines is still to do (low priority)
- [ ] The shop functionality in the prep screen needs work
- [X] On place reinforcements seem jarring. They fade in now, the camera going to any off screen first; review it in the next playtest - Ok
- [X] Small bug - when marked unit stops being hostile, the danger zone remains forever. Marks drop when a unit stops being a threat (the Royal Guard after @peace)


- [X] When attacking an archer with Tabitha at range, the bow's effectiveness isn't working on her? Steel, Killer, Short and Gaiden Bows weren't effective against fliers; all bows are now (a data test checks)
- [X] The player army's warping after Landbert's death is meant to be off-screen. As in the hack, the five leave the field out of view, then come in through the opened gate together (the hack's Dooor group, `@spawn ... | no camera`) while the view holds on Elma; review it in the next playtest
- [X] NPCs that stay in place and do nothing still take up time during their turns (low priority). The camera pans and pauses only for a unit about to do something
- [X] For some reason, mounted units have the skills of their unmounted counterparts. A leftover from the first mounts design; mounted units now have only the mounted class's skills (plus mount, race, personal, learned)
- [X] There are some enemy footmen who teleport when they move. The AI's planning time (100-300 ms in a crowd) went into the walk's first frame; walks now start two frames later. Planning is about twice as fast now (Ch1's crowd: ~2.4 s to ~1.1 s a phase); attack scoring is most of what's left, and skipping units without auras in Skills.battle_mods would cut it further
- [X] Danger zones don't update during the enemy turn. They follow each AI unit's turn now
- [X] They also don't update after battle but before canto. Fixed: refreshed as the action ends, before canto
- [ ] Sometimes the placeholder sprites appear before the real map sprites load
- [ ] Unnarmed parade gets really, really laggy, specially when hovering a player unit
- [ ] The choice UI is bad
- [ ] THe in-map shopping screen needs a lot of work
 
## Events

Final goal: nothing about a map or chapter is hardcoded. A robust event system defines it
all, covering everything GBA FE eventing can do.

Nothing open right now; new gaps go here as campaigns find them.

## Mechanics

- [ ] Find some utility for Int for non-magic users
- [~] Permadeath mechanics. Death rules and the fallen record are built; necromancy is
  designed and not built yet ([docs/permadeath.md](docs/permadeath.md))
- [ ] Weapon forging
- [ ] Weapon enchanting
- [ ] Transforming skills and commands
- [ ] More janky spell effects:
  - utility spells
  - map-changing spells (freeze water, burning tiles, a breakable earth wall...)
- [ ] (low priority) Biography moments with gameplay effects, e.g. a unit that keeps
  narrowly surviving learns Miracle
- [~] Settle which racial traits count as skills (almost all of them)
- More status effect ideas ([docs/status_effects.md](docs/status_effects.md))
- More faction ideas ([docs/factions.md](docs/factions.md))
- In-Battle skill popups

## Classes and data

- [ ] The Warlock's own innate skill (it borrows the Occultist's Hex for now)
- [ ] Classes for pure monster units with no weapons
- [ ] Rogue counts as a special class in some ways and can't mount
- [ ] Rename Cleric to Monk (the class has also been called Priest; its tier 2 is Chaplain)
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
  - Cleric: a promotion shared with one of the heavy classes
  - Corsair and Brute → a Viking-like class (FE's Hero) with a shield parry skill;
    needs to stand apart from the Swashbuckler
  - Swordsman → Spellsword (sword and staff)
  - Footman → Paviser?
- [~] Random names for generics. Names are done; random looks are the
  [random portraits](#presentation) item
- [~] Database editor. Classes and mounts are done; the rest of the data is still to come
- [~] Per-campaign feature toggles. Only `death` exists so far

## UI

- [~] Reorganise the info screen for the new resolution
- [ ] Fix the map icons attached to units
- [ ] Outside the map, when the map is smaller than the screen: a thick, smooth, blurry fog
  of war in a 2D-HD style
- [X] Properly display stats going above caps (see the info page item above)
- [ ] Skill info page: make it be distributed in two cols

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
- [ ] Portraits in game ([docs/portraits.md](docs/portraits.md))
- [ ] Tiles
- [ ] Battle graphics

## Presentation

Long-term goals:

- [ ] Random portraits for generics: combinations of eyes, face shape, nose, mouth, colouring,
  facial hair..., with a hat and clothes from the starting class for the generic look
- [ ] FE4/5-style map animations (only magic and other special commands get them)
- [ ] FE4/5-style flow for battle animations, with GBA FE-inspired graphics
- [ ] 2D-HD art style, if possible, ideally chosen per campaign
- [~] Sound: step sounds per move type are in and most effects are recorded; there's no
  music yet, and some effects are still placeholder synth
