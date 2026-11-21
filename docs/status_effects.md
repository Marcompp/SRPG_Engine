# Status effects (design notes)

Design notes. The whole build order is built (`scripts/statuses.gd`): the core,
Poison, Silence, Sleep, Paralyse, Petrify, Berserk, Antidote, Panacea, Restore, the
`@status` / `@cure` event commands, `inflict` on weapons and spells (Poisoned Sword; the
Silence, Sleep, Bind, Berserk and Stone spells) and the Envenom skill. What's left
is under AI ("Later") and the UI pass (icons).
A **status** is a temporary condition on a unit
(Poison, Silence, Sleep...) that changes what it can do or how it fights, until it
runs out or is cured.

## How it works

- **A status is a temporary skill source.** `Skills.of(u)` already merges personal,
  class, race, learned, weapon and item skills; active statuses become one more
  source. So a status can use any skill key (`stats`, `battle`, `rules`, `map`...)
  and combat, the forecast and the AI see it with no extra code. Statuses are
  defined in `data/statuses.cfg`, a table like the skills one.
- **On the unit:** `statuses: {name: turns_left}` (-1: until cured). Saved by
  SaveGame, so suspend, auto save and rewind keep them.
- **Several at once.** Different statuses coexist; the same one again refreshes its
  duration rather than stacking.
- **Ticks** at the start of the afflicted unit's side's phase (damage; units that
  can't act start the phase as having acted). **Turns go down at the end** of that
  side's phase; at 0 the status ends (popup "Poison wore off"). So a duration is how
  many of the unit's own phases it covers: a 1-turn Paralyse put on an enemy during
  the player phase holds through the next enemy phase.
- **Weight** (`weight`): how likely a random status is this one (Hexcraft and any
  later random-status effect: `Statuses.random_pick`). Missing or 0: never picked, so
  buffs and Spooked stay out. Poison 40, Silence 25, Paralyse 15, Sleep 10, Berserk 5,
  Petrify 2; a new status needs one to come up at random.
- **Immunity:** the existing skill key `immune: [status]` (Poison Immunity on Orcs,
  Trolls, Lizals, Stoneborn, Skeletons, Ghosts) blocks it from being inflicted;
  the attempt pops up "Immune".
- **Between chapters** statuses are cleared, except ones marked `lingers` (Petrify),
  which carry into the next chapter until cured.

### Status-only keys

| Key | Meaning |
|---|---|
| `duration` | Default turns (-1: until cured) |
| `restrict` | Any of `move`, `act` (no commands, no counterattacks), `magic` (spells and racial attacks), `items` |
| `tick` | Start of phase effect, e.g. `{"damage": [4, 6]}` |
| `cure_on_hit` | Ends when the unit takes damage (Sleep) |
| `no_avoid` | Its Avoid is 0 |
| `control` | `"berserk"`: the AI moves it, attacking the nearest unit of any side |
| `lingers` | Survives the end of the chapter |
| `buff` | A helpful status: immunity doesn't block it, cures don't remove it |
| `ends` | `"phase_start"`: ends at the start of its side's next phase instead of counting down ("until its next turn") |
| `stacks` | Giving it again adds a stack; its `stats` and `battle` effects count once per stack |

## The first set

| Status | Effect | Duration |
|---|---|---|
| Poison | Start of its phase: 4-6 damage. Never kills: a hit that would leaves it at 1 HP, but a unit already at 1 HP dies | 3 turns |
| Silence | Can't use spells or racial attacks | 3 turns |
| Sleep | Can't move, act or counter; ends when it takes damage | 2 turns |
| Paralyse | Can't move (can still act where it stands) | 1 turn |
| Berserk | The AI controls it on its side's phase (the player's at the end of the phase): attacks the nearest unit of any side | 3 turns |
| Petrify | Can't move, act or counter; +10 DEF (magic defense unchanged), Avoid 0. Lingers. Drawn grey and still from the moment it's given (`greyed`) | Until cured |

Buffs (2026-10-26), from skills: **Flowing** (+20 Avo; Flow), **Crowd's Favor** (+2 STR
and AGI per stack; Crowd Pleaser) and **Unbroken** (immune to new statuses; Hold the
Line). All last until the start of the unit's next phase.

Carried units (rescued, aboard a ship) don't tick: they're off the map.

A unit killed by Poison has "Succumbed to poison" added to its biography; nobody gets
EXP for it, and it counts as a death for defeat conditions and events.

## Sources and cures

- **Inflicting:** weapons, spells and racial attacks get
  `"inflict": {"status", "chance"}`, rolled on each hit that lands, after its damage
  (so a sleep hit isn't undone by its own damage). Counters inflict too. The forecast
  gets a Status row ("Poison 100", "Immune") when either side can inflict. The
  `after_combat` skill effect `inflict` (`value`: the status) poisons etc. the foe
  after the fight (Envenom). Event commands `@status` / `@cure`. Later: terrain (a
  poison swamp).
- **Status spells** (`status_only`): enemy-target spells with no damage and no
  counter, using the normal spell hit chance; a hit inflicts. Silence (Silence),
  Sleep (Sleep), Bind (Paralyse), Berserk (Berserk), Stone (Petrify). Poisoned Sword is
  a weak sword that always poisons on a hit.

### Berserk

- The AI plays the unit's turn in its side's phase (player units: at the end of the
  player phase, decided 2026-11-12, so the player can cure it or get out of its way
  first, as with Spooked mounts; enemies: in their usual turn order). It can't be
  selected, and doesn't count as waiting for End Turn. One berserked after it acted
  waits for its next phase.
- It attacks the nearest unit it can reach, of any side (the best way to attack
  that one); if it can't reach anyone, it walks toward the nearest unit. No healing,
  looting or retreating. Other units don't treat it as a foe, but counter it.
- No EXP for fighting your own side. Killing an ally goes in the biography: "Struck
  down X, an ally, while berserk at ..." (or "an ally gone berserk" for the one who
  killed the berserk unit on the counter).
- **Cures:** the turn count running out; a Restore spell (ally target, cures every
  status, heals nothing; the enemy AI doesn't cast it yet); items: Antidote
  (Poison), Panacea (everything).

## UI

- Popup when inflicted, cured or worn off.
- A small marker on the unit's map tile (a letter per status until there's art).
- Info panel: the status names with turns left.
- Status screen, Stats page: one square per status (its color and initial, placeholders
  for icons); highlighting one shows its description and turns left. Statuses work
  like skills internally but are never listed on the Skills page.
- Forecast: "Poison 30%" style note when the attack can inflict.

## AI

- First version: restricted units skip what they can't do; a Silenced caster
  fights with weapons; Berserk reuses the normal targeting with every unit as a foe.
  The AI doesn't cast Restore yet, and uses status weapons without valuing the status.
- Status spells (built 2026-10-26): each status has an `ai_value`, in damage points,
  and a status spell scores as if it dealt that much (times its hit chance), like any
  attack. It's worth nothing on a unit that's immune or already has it, and Silence is
  worth nothing on a unit with nothing to cast. So the AI silences casters and puts the
  awake to sleep.
- Later: finer valuing (silence the healer first, finish off a sleeping unit, berserk
  the unit standing next to its friends).

## Build order

1. **Core:** `statuses.gd`, the unit field, the skill source, ticking and expiry,
   save/restore, the chapter clear with `lingers`, immunity, the event command, the
   basic UI. Content: Poison, Antidote, Restore.
2. **Restrictions:** Silence, Sleep, Paralyse and Petrify (`restrict`,
   `cure_on_hit`, `no_avoid`, no counters), AI skipping restricted actions.
3. **Sources:** `inflict` on weapons, spells and abilities, the forecast note, the
   `inflict` after_combat effect; content: a venom weapon, the status spells.
4. **Berserk:** the AI taking over a player unit, and any-side targeting.
