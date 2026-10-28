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
| `turn` (N, phase) | Start of turn N's player or enemy phase | Reinforcement taunts, story beats |
| `talk` (A, B) | A has a **Talk** command next to B; an AI unit with `talk` starts it from either side. The two face each other | Conversations, recruiting an enemy |
| `battle` (unit, optionally with whom) | Before a fight involving the unit | Boss quotes, special matchups |
| `death` (unit) | The unit falls | Death quotes |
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
| music | Switches to a track (or silence) until the next phase starts |
| sound | Plays a sound effect |

## Presentation

GBA style: a dialogue box at the bottom of the screen, two portrait slots
(speakers alternate sides, a speaker who already has a slot keeps it), the name
on a plate, and text typed out letter by letter.
- **Z:** finishes the line, then advances.
- **Hold X:** fast-forwards.
- **A skip key:** skips the whole scene; commands still run, so the map ends up
  the same.

**Camera:** before a line from a unit on the map, and before a command about one
(move, spawn, remove, recruit, give, status, cure, side, face), the cursor goes to
that unit. The view scrolls only if the unit is off screen or behind the dialogue
box and portraits, and then it puts the unit in the room above them. The view never
scrolls past the map's edges: for a unit on the last rows, the box goes to the top of
the screen instead, with the portraits hanging below it (as in GBA). The box hides
while the view moves. After the scene, the cursor goes back where it was. `@camera` still pans
anywhere.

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
| `== intro ==` | Before the prep screen, on a background stage (no map) |
| `== outro ==` | After the victory scene and end screen, before the next chapter, on a background stage |
| `== scene <id> ==` | **Built.** Never on its own: `@run <id>` plays it inline, every time it's run |
| `== talk Iris & Justin ==` | Either of the two can start it (`talk A, B`: only A can) |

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

- **Groups:** a chapter's `groups`, `{"cafe_ambush": [roster entries]}`, each
  entry with its `cell` and optionally `from`: it appears there and walks to
  `cell` (FE's stairs and map edges). `@spawn group cafe_ambush`. A named unit
  stays `@spawn Name (x, y)`, from `event_units`, which also takes `from`.
- **Reinforcements are groups:** the chapter's `reinforcements` key becomes
  shorthand for a `turn N, enemy` event that spawns an unnamed group, so there is
  one mechanism. A unit spawned during its own side's phase waits for the next
  one, as reinforcements do now.
- **Joining mid-map:** a spawned entry with `"team": "player"` joins the army
  when the chapter is won (Ted, Terry, Borivoj). `@guest Landbert`: the player
  controls a unit for this map only, without it joining (`Unit.guest`).
  `@side X, player` still recruits.
- **Army units lent to another side:** a chapter's `lent`,
  `{"Zinnia": {"team": "enemy", "cell": ..., "ai": ..., "spared": true}}`: the
  army unit itself, with its own stats and items, fights for that side this
  chapter. With `spared`, falling knocks it out and it comes back after the
  chapter; without it, the campaign's death rule applies.
- `@move`, `@place`, `@warp` and `@spawn` on an occupied cell use the nearest
  free one (as spawns already do). `@move` walks there; if there's no path at all,
  it teleports for now. `@place Name (x, y)` puts a unit there instantly;
  `@warp Name (x, y)` and `@spawn ... | warp` do it with the warp effect.
- **Resting:** the wounded rule's `Campaign.resting` (sits out the next chapter)
  grows into a general state: `@rest Klaus` keeps an army unit out of deployment
  until `@unrest Klaus`, and `@rest Klaus, 2` for that many chapters. The wounded
  rule becomes `@rest X, 1`. Condition: `resting Klaus`.

### Gold, terrain, outcome, music

- `@gold +3000` / `@gold -3000`, and the `gold` condition.
- **Tile changes:** a chapter's `tile_changes`,
  `{"gate_open": [{"cell": Vector2i, "terrain": "_"}]}`. `@tiles gate_open`
  applies the set, and `@terrain (10, 13)-(11, 13), _` changes cells directly.
- `@win` / `@lose`: end the map (the victory or defeat scene runs first).
- **Turn limit:** an objective's `"turn_limit": N` (any type): losing when turn N
  starts, shown in the objective window.
- **Phase themes:** `@theme player, siege_theme` replaces that phase's track for
  the rest of the map (saved in the suspend save). `@music` stays a temporary
  override until the next phase starts.

### Scripted fights

`@fight Klaus, Chrysanta | Klaus crit` runs the real combat: forecast,
animation, damage, deaths, EXP, weapon uses. Each listed strike, in order
(`hit`, `miss`, `crit`), is forced; unlisted ones roll normally. `with Killer
Bow` picks the attacker's weapon.

### Skills (not event features)

The Magic Seal (no spells but its owner's, within its aura) and the Golden
Witch's physical immunity are skills (data/skills.cfg), going through the usual
skill checks (docs/skills.md, tags vs skills).

### Presentation

- **Six portrait slots,** FE7's: `far_left`, `mid_left`, `left`, `right`,
  `mid_right`, `far_right`. `@enter Iris, far_left` / `@exit Iris` / `@shift
  Iris, left`. With no `@enter`, speakers still get placed automatically as now.
- **Background stage:** `@background tavern` (an image under `art/backgrounds/`)
  hides the map until `@background off`. `intro` and `outro` always run on one.
- **Effects:** `@fade out` / `@fade in` (to black), `@shake 1.0` (seconds), the
  warp effect.
- **Stage:** `@stage <map id>` shows another map's terrain and objects for the
  rest of the scene (or until `@stage off`), with this map's units hidden. It is a
  set, not a battle: units are put on it with `@spawn` (that map's `event_units`
  and `groups`) or `@cast Name (x, y)` (a stand-in for a unit of this map or
  the army, looking the same), and everything on it is discarded afterwards.
  Commands that affect units, such as `@fight`, change nothing outside the stage;
  flags and gold changes still count. `intro` and `outro` can use a stage instead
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
4. Units: groups with `from`, reinforcements rebuilt on groups, joining spawns,
   `@guest`, `lent`, `@place`/`@warp`, nearest-free-cell targets, resting,
   `talk A & B`.
5. `@gold`, tile changes, `@win`/`@lose`, `turn_limit`, `@theme`.
6. `@fight`.
7. The seal and immunity skills.
8. Presentation: six slots, background stage with `intro`/`outro`, fades,
   shake, warp, `@stage`.
9. Port Ragefest Ch1, then Ch2 (docs/ragefest_port.md).

### Open questions

None so far; new ones go here as the build reaches them.
