# Events: dialogue and cutscenes (design notes)

Design notes. The first version is built: see Decided, the format reference in
`scripts/event_script.gd` and the sample `events/great_valley.txt`. Event files are
plain text, so an exported game needs `*.txt` in the export filter.

A map's **events** are scripts that run when something happens: the map starts, a
turn begins, two units talk, a boss is attacked, a unit dies, a unit reaches a
place, the map is won. A script is a list of lines of dialogue plus a few
commands (move a unit, spawn one, recruit one...). The battle waits while a
script runs.

## Triggers

Each event has a trigger, optional conditions, and runs once unless it says
otherwise.

| Trigger | When | Typical use |
|---|---|---|
| `start` | Before the first player phase | Opening scene |
| `turn` (N, phase) | Start of turn N's player or enemy phase, before its banner and its healing and status ticks | Reinforcement taunts, story beats |
| `talk` (A, B) | A has a **Talk** command next to B; an AI unit with `talk` starts it from either side. The two face each other | Conversations, recruiting an enemy |
| `battle` (unit, optionally with whom) | Before a fight involving the unit | Boss quotes, special matchups |
| `death` (unit) | The unit falls, before it fades out. The `flag` events it sets off wait until the unit is gone, as GBA FE's death events follow the fade: an aftermath goes in one (`@flag landbert_fell`, then `== flag landbert_fell ==`) | Death quotes |
| `wake` (optionally unit) | A sleeping unit (AI `wake` settings) wakes up, at the start of its side's phase | "Who goes there?!" |
| `area` (cells, optionally who) | A unit ends its move there | Ambush triggers, "the gate is open" |
| `visit` (cell) | A village is visited | Village text (the item reward is separate) |
| `caught` (optionally the catcher) | The objective's `caught_by` side caught the Lord, before the defeat; the two face each other | "Your Highness. That's quite enough." |
| `victory` | The map is won, before the end screen | Closing scene |

Conditions: a flag is set or not set (`if: {"flag": "spared_thief"}`), a unit
is alive, a minimum turn.

## Commands

| Command | Does |
|---|---|
| say | A line of dialogue with the speaker's portrait and name |
| narrate | Text with no speaker |
| move | Walks a unit along a path to a cell (the camera follows) |
| spawn / remove | A unit appears (roster entry) or leaves |
| recruit | A unit switches to the player's side (and joins the campaign army) |
| give | Puts an item in a unit's inventory |
| status / cure | Gives a unit a status (optionally for a number of turns), or cures one or all of its statuses |
| hostile / peace | Two sides start or stop fighting each other (see docs/factions.md) |
| side | A unit changes sides |
| face | A unit turns toward another unit, a cell or a way (left, right, up, down) until the scene ends; after it, it keeps facing that way sideways. In a Talk, the two turn to each other on their own |
| camera | Pans to a cell |
| wait | Pause |
| flag / set / unset | Sets a flag, gives it a value, or clears it (map or campaign flags, see v2) |
| banner | Shows a banner like "Reinforcements!" |
| notice | Shows the notice box ("The gate is open."): until Z, or briefly under the Notices option's Auto. Shown even with Notices off, since it's the script's own news |
| music | Switches to a track (or silence) until the next phase banner |
| sound | Plays a sound effect |

## Presentation

GBA style: a dialogue box at the bottom of the screen, two portrait slots
(speakers alternate sides, a speaker who already has a slot keeps it), the name
on a plate, and text typed out letter by letter.
- **Z:** finishes the line, then advances.
- **Hold X:** fast-forwards.
- **A skip key:** skips the whole scene; commands still run, so the map ends up
  the same. The screen fades to black meanwhile (a @fade in waits for the end), and
  comes back once the camera and cursor are where the scene leaves them.

**Camera:** before a line from a unit on the map, and before a command about one
(move, spawn, remove, recruit, give, status, cure, side, face), the cursor goes to
that unit. The view scrolls only if the unit is off screen or behind the dialogue
box and portraits, and then it puts the unit in the room above them. The view never
scrolls past the map's edges: for a unit on the last rows, the box goes to the top of
the screen instead, with the portraits hanging below it (as in GBA). The box hides
while the view moves. After the scene, the cursor goes back where it was, except for
`turn` scenes: they play before the phase banner, and the view stays where the scene
left it, going on from there to the units healed or hurt at the start of the phase and
then (on the player phase) to where it starts, the Lord with Autocursor. So it never
goes back to the last enemy first. `@camera` still pans
anywhere: to a cell, or to where a unit stands (`@camera Elma`).

There's no portrait art yet, so a placeholder is drawn the way the stats screen
does it (team color and the unit's initial). Units will be able to name a
portrait image later, like maps will name a tileset.

## Writing scripts

Two options; see the open questions.

**A. A small text format** (one line per beat, commands start with `@`):

```
Lord: The bridge is ours if we hold it till dusk.
Rider: Riders, my lord. East bank, a dozen at least.
@move Bandit 10,4
Bandit: Hand over the village, and nobody drowns.
@narrate The river runs high this time of year.
```

**B. Data lists**, like the rest of the level data:

```gdscript
[["say", "Lord", "The bridge is ours if we hold it till dusk."],
 ["move", "Bandit", Vector2i(10, 4)],
 ["say", "Bandit", "Hand over the village, and nobody drowns."]]
```

The text format reads like a screenplay and is much faster to write in bulk; the
data lists need no parser. Option A can live inline in the level data (a
multi-line string per event) or in one text file per chapter.

## Decided

- **Format:** the text format, one file per map: `events/<map id>.txt` (e.g.
  `events/ch1.txt`). Data lists are the fallback for anything the text can't
  express: a level's `"events"` entry can hold scripts as lists of commands.
- **Triggers built:** `start`, `turn`, `talk` (with recruiting), `battle`, `death`,
  `wake`, `area`, `visit`, `victory`, plus `defeat`. An `area` scene fires when a unit ends
  its move there (player units: right after moving, and it commits the move;
  enemies: after their turn).
- **Speakers:** a unit's name when one matches, otherwise a free label ("Messenger")
  with a generic portrait.
- **Translation:** dialogue, `@narrate` and `@banner` text, and speakers with no
  unit, are translated when shown, with the English line as the key
  (`docs/translation.md`).

## Event system v2 (planned)

A plan, not built yet. It grew out of porting a small finished GBA hack
(Ragefest, see docs/ragefest_port.md) and checking what its chapters need. The
aim is an event system that can express a full FE-style chapter without
workarounds. Decided with the user on 2026-10-28; the open questions are at the
end.

### Event ids and saves

**Built.** Saves stored fired events by their index in the file, so editing a
chapter's event file broke a suspended battle. Every event has an **id** now:
`| id gate_opens` in the header, or by default its header text plus a count
(`turn 3#1`); level-data events get `events[<index>]`. Saves store ids (suspend
save version 2; the campaign save has its own version, `Campaign.SAVE_VERSION`).
A `== scene <id> ==` header (step 3) is an event with no trigger, run only by `@run`.

### Triggers (new)

| Header | When |
|---|---|
| `== flag landbert_dead ==` | **Built.** Its condition turns true (`== flag alarm >= 3 ==`): it was false after the previous scene and is true after this one. Queued: runs right after the scene that changed it, before control returns. Scenes never nest; a chain of flags plays as consecutive scenes. With `repeat`, it runs each time it turns true again. The condition can only test flags, since it's checked when a scene ends (for "when Landbert dies", his death event sets a flag) |
| `== turn 3-9 ==`, `== turn 12+ ==` | **Built.** Each turn in the range (the event repeats by itself once per turn); `once` makes it the first one only |
| `== intro ==` | **Built.** Before the prep screen, on a black background unless it shows its own; once per chapter (a retry skips it), so what it does is kept: its map flags (the battle starts with them), campaign flags, gold, `@rest` (counting this chapter). On a test map: before `start` |
| `== outro ==` | **Built.** After a won map's end screen (Z), before the next chapter, on a black background |
| `== scene <id> ==` | **Built.** Never on its own: `@run <id>` plays it inline, every time it's run |
| `== talk Iris & Justin ==` | **Built.** Either of the two can start it (`talk A, B`: only A can) |

Every trigger keeps `repeat`, `if` and `unless`; `if`/`unless` take a condition
(below), not just a flag name.

### Conditions

**Built** (`EventCondition`, `scripts/event_condition.gd`, which has the full
reference). A small fixed grammar, checked when the file is parsed:

- `flag` (set and not false/0/""), `flag == value`, `flag >= 3` (`==`, `!=`, `<`,
  `<=`, `>`, `>=`)
- `campaign.flag ...`: a campaign flag
- `gold >= 3000`, `turn >= 5`
- `alive Klaus`, `dead Klaus`, `in_army Sasori` (in the campaign army),
  `side Landbert == player`, `deployed Wade`, `resting Klaus`
- `choice == "Yes"`: the last `@choice` answer
- `and`, `or`, `not`, parentheses

### Flags with values, two scopes

**Built.** Campaign flags set during a chapter are kept only if it's won, like the
rest of the army's progress: a lost and retried chapter starts from the flags as
they were (`Campaign.flags`; the battle's copy is `BattleEvents.campaign_flags`, in
the suspend save). A flag never set compares as false, 0 or "", whichever the
other side is, so `alarm < 2` holds before any alarm.

- **Map flags** (`landbert_dead`) last for the chapter and go in the suspend save.
- **Campaign flags** (`campaign.sasori_hired`) are saved with the army, so later
  chapters can react to earlier ones.
- Values are true/false, ints or strings: `@flag name` (true), `@set name = 3`,
  `@set name += 1`, `@set campaign.ending = "spared"`, `@unset name`.
- Facts the game already knows (who is alive, gold, the turn) are conditions,
  not flags.

### Script flow

**Built.**

- `@if <condition>` / `@elif` / `@else` / `@end`: inline branches (they can nest).
- `@choice Hire Sasori? | Yes | No`: a standalone menu titled with the prompt (the
  battle's `choose`); the answer goes into `choice`, in English whatever the
  language (the options are translated when shown). Cancel picks the last
  option, so the safe one goes last. Skipping a scene still asks.
- `@run <scene id>`: plays a named scene inline, then carries on.
- `@stop`: ends the scene, including the scenes it's inside through `@run`.

```
== visit (17, 4) ==
Sasori: For the low, low price of 3000G I will fight for you.
@choice Hire Sasori? | Yes | No
@if choice == "Yes" and gold >= 3000
  @gold -3000
  @spawn Sasori (17, 5)
  Sasori: A pleasure doing business with you.
@elif choice == "Yes"
  Sasori: Come back when you have the coin.
@end
```

### Units

**Built** (format: `scripts/event_script.gd`, map keys: `scripts/chapters.gd`).

- **Groups:** a map's `groups`, `{"cafe_ambush": [roster entries]}`, each entry
  with its `cell` and optionally `from`: it appears there and walks to `cell`
  (FE's stairs and map edges), the camera following. `@spawn group cafe_ambush`.
  A named unit stays `@spawn Name (x, y)` (or just `@spawn Name`, on its entry's
  `cell`), from `event_units`, which also takes `from`; `| from (x, y)` sets it in
  the script. Units walking in from different cells walk together; from the same
  cell, each starts once the one before has stepped off it, so they stream in
  together (2026-11-01; before, each waited for the one before to arrive).
  `| no camera`: the view stays where it is. An army unit that fell, or is on the
  map already, isn't spawned again.
- **Blocked spawns** (decided 2026-10-28): a unit that appears where it stands (no
  `from`) is blocked by a unit on its cell, so standing on the stairs stops it, as in
  FE. One walking in from elsewhere is never blocked: it starts on the nearest free
  cell to `from` and ends on the nearest free cell to `cell`. So a story unit that
  must arrive (a paid mercenary) should walk in.
- **Reinforcements are groups:** the map's `reinforcements` key is shorthand for a
  group per turn (`reinforcements_<N>`) spawned by a `turn N, enemy` event of that
  id, ahead of the map's own events, with `| announce` (the "Reinforcements!" banner,
  if anyone arrived). An AI unit that arrives during its own side's phase waits for
  the next one; a player-side unit can act at once (as `@recruit`).
- **Joining mid-map:** a spawned entry with `"team": "player"` joins the army
  when the chapter is won (Ted, Terry, Borivoj). `@guest Landbert`, or `"guest":
  true` on an entry: the player controls a unit for this map only, without it
  joining (`Unit.guest`; a teal unit, see docs/factions.md). `@side X, player` and
  `@recruit` still recruit, a guest too (it stops being one).
- **Clearing the map** (built, 2026-10-29): `@clear enemy` (any side, by name or
  color), `@clear group cafe_ambush` (the units spawned from it, `Unit.group`) or
  `@clear all`, with `| except Iris, Justin` and `| warp` (all at once). An army unit
  (or a lent one) taken off by `@clear` or `@remove` stays in the army as it is now:
  off the map like an escaped unit, kept by the suspend save, and saved with the
  survivors if the chapter is won. It isn't a death (no quote, not fallen). `@place`,
  `@warp` or `@spawn` (no `event_units` entry needed) brings that same unit back.
  Anyone else is gone for good. Clearing every foe can rout the map, as defeating
  them would; a scene that clears them should spawn the next ones in the same scene.
- **Army units lent to another side:** a chapter's `lent`,
  `{"Zinnia": {"team": "enemy", "cell": ..., "ai": ..., "spared": true}}`: the
  army unit itself, with its own stats and items, fights for that side this
  chapter (`Battle.lent`; the prep screen shows it as away). If the chapter is won
  it comes back with whatever happened to it (EXP, levels, used items), whatever
  side it ended on. If it fell: with `spared` it comes back anyway (no rest; a
  death event can `@rest` it), without it the campaign's death rule applies.
- `@move`, `@place` and `@warp` to an occupied cell use the nearest free one.
  `@move` walks there with the camera following (`| no camera`: the view stays
  put); with no path at all it walks to the free cell it can get to nearest the
  target (2026-11-01; it used to be put on the target). `@remove ... | no camera`
  takes a unit off without the view going to it. `@place Name (x, y)` puts a unit there
  instantly; `@warp Name (x, y)` and `@spawn ... | warp` do it with the warp effect
  (a fade for now, until step 8).
- **Resting:** `Campaign.resting` is `{name: {"chapters", "wounded"}}`: `@rest Klaus`
  keeps an army unit out of deployment until `@unrest Klaus`, `@rest Klaus, 2` for
  the next two chapters. It takes effect if the chapter is won (the suspend save
  keeps the chapter's changes); a unit on the map stays there. The wounded rule
  gives one chapter. Condition: `resting Klaus` (with this chapter's changes).

### Gold, terrain, outcome, music

**Built.**

- `@gold +3000` / `@gold -3000` (down to 0), and the `gold` condition.
- **Tile changes:** a map's `tile_changes`,
  `{"gate_open": [{"cell": Vector2i, "terrain": "_"}]}`. `@tiles gate_open`
  applies the set, and `@terrain (10, 13)-(11, 13), _` changes cells directly. The
  camera shows the first cell; the suspend save keeps the terrain.
- `@win` / `@lose`: the map ends that way once the scene is over (the victory or
  defeat scene runs first).
- **Turn limit:** an objective's `"turn_limit": N` (any type): N turns to win,
  losing when turn N ends (as `survive` counts turns), shown as "Turn 3 / N" and in
  the defeat text. Ragefest's Ch2 game over runs at the start of turn 6, so it's
  `turn_limit: 5`.
- **Phase themes:** `@theme player, siege_theme` replaces that phase's track for
  the rest of the map (saved in the suspend save; `default` puts the usual one
  back). `@music` stays a temporary override until the next phase banner. A phase's
  `turn` scenes play before its banner, under the last phase's music (or their own
  `@music`); the phase's track starts with the banner, and an `@theme` for that phase
  set in them waits for it.

### Scripted fights

**Built.** `@fight Klaus, Chrysanta` runs the real combat (`BattleActions.do_combat`):
forecast, animation, damage, deaths, EXP, weapon uses, wherever the two stand. Listing
strikes scripts it, as FE7's battle data: `@fight Zinnia, Chrysanta | Zinnia hit 10,
Chrysanta crit 20` is exactly those strikes, in that order, each a `hit`, `miss` or
`crit`, with its exact damage or (no number) the real one; even strikes the rules
wouldn't allow happen (Chrysanta, a caster, striking back). A scripted strike has no
skill procs and no weapon status. `| with Lethal Bow` equips the attacker's weapon.
Events the fight sets off (a battle or death quote) play inside the scene, as does any
event fired while a scene runs. (Ragefest's ending needed the exact damage.)

### Skills (not event features)

**Built** (data/skills.cfg, decided 2026-10-28):

- **Magic Seal:** an aura that restricts "magic" (as Silence: spells and racial
  attacks) for every unit within 9 tiles, whatever its side (`"affects": "all"`,
  `"restrict": ["magic"]`). Auras can now restrict anything a status can.
- **Seal Ward:** `"aura_immune": ["Magic Seal"]`: its owner (Chrysanta) casts under
  the seals.
- **Physical Immunity:** `"weapon_immunity": true`: weapon strikes deal 0 (the
  forecast shows it; a Coup de Grâce-style proc can't get around it); spells hurt.

The radius (9: the witch's spot is 9 tiles from both seals in Ch2) and the names
are data, to settle in the port.

### Presentation

**Built** (`DialogueBox`, `SceneBackdrop`, `BattleEvents`).

- **Six portrait slots,** FE7's: `far_left`, `mid_left`, `left`, `right`,
  `mid_right`, `far_right`, three a side, overlapping. `@enter Iris, far_left` /
  `@exit Iris` / `@shift Iris, left`. With no `@enter`, a speaker takes `left` or
  `right` (opposite whoever spoke last), as with the old two slots. The name plate
  sits under the speaker's portrait, which comes in front of the ones it overlaps.
- **Background:** `@background tavern` (`art/backgrounds/tavern.png`; until the
  art exists, a plain color with the name in a corner) hides the map until
  `@background off` or the scene ends. `intro` and `outro` start on black.
- **Effects:** `@fade out` / `@fade in` (to black, 0.5 s or `@fade out, 1.5`; a
  scene that ends faded comes back), `@shake 1.0` (seconds), and the warp effect
  (`@warp`, `@spawn ... | warp`): the unit flares up in light and vanishes, or
  appears out of it, with the spell sound until there's a warp sound.
- **Stage** (built): `@stage <map id>` shows another map's terrain and objects for the
  rest of the scene (or until `@stage off`), with this map's units hidden. It is a
  set, not a battle: units are put on it with `@spawn` (that map's `event_units`
  and `groups`) or `@cast Name (x, y)` (a stand-in for a unit of this map or
  the army, looking the same), and everything on it is discarded afterwards.
  Commands that affect units, such as `@fight`, change nothing outside the stage;
  flags and gold changes still count. Nothing on a stage sets off events or gives
  EXP, and who fell there is forgotten. `intro` and `outro` can use a stage instead
  of a background. Uses: showing a place the story cuts to (the witch's lair at
  the end of Ragefest's Ch1), flashbacks, the other side of a war.
- **Expressions** (smile, blink) are left for later; they belong with the
  portrait composer.

### Build order

Each step lands with parser and runtime tests, and the docs updated as it does.

1. ~~Event ids, and the save format moved to them~~ (built).
2. ~~Conditions, flag values, campaign flags~~ (built).
3. ~~Flow: `@if`/`@elif`/`@else`/`@end`, `@choice`, `scene` and `@run`, the `flag`
   trigger, turn ranges, `@stop`~~ (built).
4. ~~Units: groups with `from`, reinforcements rebuilt on groups, joining spawns,
   `@guest`, `lent`, `@place`/`@warp`, nearest-free-cell targets, resting,
   `talk A & B`~~ (built).
5. ~~`@gold`, tile changes, `@win`/`@lose`, `turn_limit`, `@theme`~~ (built).
6. ~~`@fight`~~ (built).
7. ~~The seal and immunity skills~~ (built).
8. ~~Presentation: six slots, background stage with `intro`/`outro`, fades,
   shake, warp, `@stage`~~ (built).
9. Port Ragefest Ch1, then Ch2 (docs/ragefest_port.md).

### Open questions

None so far; new ones go here as the build reaches them.
