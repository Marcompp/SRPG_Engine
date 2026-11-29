# Situation screen (design notes)

Map menu > **Situation** (`SituationScreen`, opened by `open_situation()` in
`scripts/battle_input.gd`; it replaced the Objective screen): the map as it stands,
the full victory and defeat conditions, the turn and every side's unit count, on one
screen. Settled with the user on 2026-11-26 after three rounds of mockups benchmarked
on the Fire Emblem generations. Built 2026-11-29.

**Priorities**, which decide what gets room: the map and the full victory condition,
then the turn, then the unit counts and gold, then the full defeat conditions.

**Any map shape.** Maps can be tall or wide, big or small, so the map takes whatever
room the fixed parts leave, its cells square and as large as fit (the minimap's rule:
`floor(min(w / cols, h / rows))`). A fixed left column beats a band across the top on
everything but very wide maps (over about 2.4:1), and those are rare.

## Layout ("Ledger Column")

```
┌──────────────────────────────────────────────────────────────┐
│ CH. 4 · The Old Mill   ◂Q Situation · Forces E▸   Turn 9 / 24│  header plate
├───────────────────┬──────────────────────────────────────────┤
│ VICTORY           │                                          │
│ Seize the Gate-   │                                  [Gold]  │
│ house with Rosa-  │                                          │
│ lind              │                 the map                  │
│   6 enemies left  │          (fills what's left,             │
│                   │           centered, square cells)        │
│ Defeat            │                                          │
│ Rosalind falls.   │                                          │
│                   │                                          │
│ ● You        7    │                                          │
│ ● Enemy     12    │                           [Villages 3/5] │
│ ● Guests     1    │                                          │
└───────────────────┴──────────────────────────────────────────┘
```

- **Header plate:** chapter number and title at the left (the level's name split at
  its colon; a long title shrinks to end before the tabs), then at the right the page
  tabs (Left / Right switch, as on the status screen's pages) and the turn. The
  mockup centered the tabs; at the right they leave a long title room.
- **Left column**, top to bottom: Victory (the largest text) and its progress line,
  then Defeat (smaller, plain), then the unit counts.
- **The map** fills the rest. Gold sits on a plate on the map window's top-right
  border; villages on one on its bottom border.
- **No legend.** The unit counts sit close enough to the map to be its color key, the
  objective's markers appear inline in the condition text, and villages have their
  plate. No callouts pointing into the map.

## Situation page content

- **Victory text** is generated, and a level can override it (a key in the level's
  objective; the old doc comment on `open_objective()` promised this but nothing read
  it). Defaults:
  - rout: "Defeat every enemy"
  - boss: "Defeat [boss name]"
  - seize: "Seize the [terrain name] with [Leader]" (the tile's terrain, e.g. "the
    Throne"; an override gives "Seize the gatehouse")
  - escape: "Escape with [Leader]"
  - survive / defend: "Survive for X turns" / "Defend for X turns"
  - talk (a new objective type, later): "Talk to X", or "Talk to X with Y"
  - any type with a `turn_limit` appends "within X turns".
- **Progress line**, short: rout "X enemies left" ("? left" under fog of war, once
  there is fog); survive and defend "X turns left"; boss, seize and escape show
  nothing. (Escape maps may later have consequences for units left behind: future
  design.)
- **Defeat:** plain text lines, no status dots. Without a Leader, the army loses when
  every unit falls, and the text says so.
- **Turn:** "Turn 9 / 24" for survive, defend and turn limits; plain "Turn 9"
  otherwise. A hidden-turns flag can show "/ ?" later. No progress bar.
- **Unit counts:** in two columns when there are more than three sides; every side on the map, guests as their own side (teal), carried
  units counted, reinforcements not yet arrived hidden.
- **The map:** terrain as it stands, every unit (bosses ringed in their side's
  color), villages, chests, doors, the objective's tiles, and the cursor's cell. Not
  the camera's view.

## Forces page

A ledger beside a narrower map: one row per side, its name and affiliation (the
level's for the side, else the one most of its units share), its Leader, its unit
count and its stance toward you ("You", "Hostile", "Allied", "Not hostile"). The
Leader is found automatically (the player's Lord, another side's first boss) and a
level can name any side's with an optional `"leaders": {"enemy": "Name", ...}` (side
keys, "guest" for guests). With three or more sides, a grid shows who attacks whom,
rows attacking columns (relations are one-way: see [factions.md](factions.md)).

More pages may come later; two are enough for now.

## Build order

1. ~~Objectives: the generated victory text and its override (`"text"`), a list of
   defeat lines, the progress strings, `"leaders"` (player only so far).~~ Done
   2026-11-29.
2. ~~The Situation page: header plate and tabs, left column, the map window with its
   gold and villages plates and the cursor, the goal's marker before its text; the menu
   entry renamed.~~ Done 2026-11-29, screenshotted on small, big, wide and four-side
   maps (no map is taller than wide yet).
3. ~~The Forces page.~~ Done 2026-11-29.

The talk objective type and the hidden-turns flag wait until a chapter needs them.
