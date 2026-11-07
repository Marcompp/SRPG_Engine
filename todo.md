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
- [~] The camera can be jarring. Long jumps now pan and ease in
- [ ] The choice UI is bad
- [ ] Shopkeepers for the demo's shops (chapter 3's stall, chapter 10's harbour, the prep
  shop): names and lines, once the shops are playtested
- [ ] (low priority) AI planning: attack scoring is most of what's left; skipping units without
  auras in Skills.battle_mods would cut it further
- [ ] Spells should be able to damage breakable terrain
- [ ] Start-of-turn healing and poison are very hard to notice (maybe have something like FE, where each unit gets focused on individually?)
- [ ] Thrones/Forts/etc should recover a little MP as well as HP
- [ ] Skipping an event should fade out the screen until the event is done and the camera/cursor is in place
- [ ] House events/dialogue seem to take a while to load

## Events

Final goal: nothing about a map or chapter is hardcoded. A robust event system defines it
all, covering everything GBA FE eventing can do.

Nothing open right now; new gaps go here as campaigns find them.

## Mechanics

- [ ] Ranch prices should take a steed's current stats into account somewhat (design open)
- [X] Growths over 100% - guaranteed at least +1 in the stat, plus a chance at +2. The same logic goes if the growth is over 200% or 300%, etc (though this will likely never happen)
- [ ] The info button should work for any sort of menu or selection, giving help text on every option, etc
- [ ] The list menu should be organised by faction
- [~] Mounts: phases 3 to 5 are open (Bond, natural attacks, Drag Back, variant species,
  capture, raising), each waiting on design answers ([docs/mounts_roadmap.md](docs/mounts_roadmap.md))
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
- [ ] In-battle skill popups
- More status effect ideas ([docs/status_effects.md](docs/status_effects.md))
- More faction ideas ([docs/factions.md](docs/factions.md))

## Classes and data

More class ideas: [future_class_ideas.txt](future_class_ideas.txt).

- [ ] The Warlock's own innate skill (it borrows the Occultist's Hex for now)
- [ ] Classes for pure monster units with no weapons
- [ ] Rogue counts as a special class in some ways and can't mount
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
