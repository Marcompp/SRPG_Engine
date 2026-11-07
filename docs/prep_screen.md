# Prep screen (design notes)

The battle preparations before each campaign chapter (`scripts/prep_screen.gd`), redone
on 2026-10-27 after playtest feedback ("very little feedback, things were hard to find,
no visual aspect, items lost in unit inventories were impossible to find"). The layout
follows GBA Fire Emblem's prep screens, in the Gilded Night look
([ui_theme.md](ui_theme.md)), at 1280x720 (the 16:9 screen). Mockups:
https://claude.ai/artifact/SBa6jTJPBrYVvWkXSpDXoa (Items there is an earlier take; the
built one uses the Pick Units grid).

## Screens

- **Menu:** the entries on the left (counts beside some: deployed, mounts, units ready to
  promote), the objective (victory and defeat) with a **Minimap** of the chapter and its
  legend, and tiles for deployed, gold, enemies (plus reinforcements) and the convoy.
  The footer says what the highlighted entry is for.
- **The unit grid** (`UnitGrid`) is the base of every menu that picks a unit: Pick Units,
  Items, Trade's partner, Status, the Stable's rider, Promote. A card per unit: map
  sprite, name, class and level, a tag (Leader, Recovering, Ready, Rides X). Bright
  cards are the ones the menu is about (deploying, can ride, can promote); the rest are
  dim but still listed, and picking one says why it can't.
- **Pick Units:** the grid and the highlighted unit's portrait, stats and items;
  "Deploying N of M" at the top. Closing it moves the picked units to the top of the
  army (saved), so every grid lists them first and later chapters deploy them by default.
- **Items:** the grid with each unit's bag as five small diamonds; the side panel shows
  the highlighted unit's items and equipped weapon. Z opens its commands in the side
  panel: Trade, Convoy, List, Give All.
- **List:** every item in the army and convoy, in tabs by type (with counts), the unit's
  own first, then the convoy's, then everyone else's, each with who holds it. Z takes it
  (its own: into the convoy). F opens a search box that matches names across every tab.
  The side panel shows the item's numbers, notes and whether the unit can use it.
- **Trade:** the two units' portraits and items side by side; the held item stays
  outlined where it was, and a strip warns when the receiver can't use the weapon.
- **Ranch:** the chapter's steeds for sale, the highlighted one's full record beside the
  list; buying one asks who rides it (docs/economy.md).
- **Shop:** Buy, Sell and Repair as tabs, a line that shows what just happened, gold and
  the gold after, how many of each item the army owns, and who can use the highlighted
  one.

Feedback: every action says what happened in the footer (or the shop's line), and
refusals play the invalid sound. Menu entries and item commands that can't be used
(Stable with no mounts, Promote with nobody ready, Trade with nobody to trade with,
Give All with nothing to give...) are greyed out; the footer says why, and Z on one
says it again.

A campaign battle's Restart can also go back to the prep screen (the army as it was
before the chapter, as after a loss).

## Pieces

- `Minimap` (`scripts/minimap.gd`): any level drawn small, with markers and a legend;
  or, with a `board`, a battle as it stands (the status screen's Map page, the unit
  ringed) or a rewind snapshot (the rewind menu's preview of each turn).
- `UnitGrid` (`scripts/unit_grid.gd`) and `PrepUi` (`scripts/prep_ui.gd`: panels, item
  rows with icons, tokens, portrait placeholders, weapon cells, key hints).
- Item icons: `ClassIcon.for_item`, from `data/icons.cfg` (weapon types, and potion,
  ring, scroll, key, kit for the rest).

## Later

- Save as a menu entry (changes already save at once).
- Real portraits, once units have them (the placeholders are the status screen's).
- The List's "with it" numbers (Atk, Crit, AS before and after) from the mockup.
