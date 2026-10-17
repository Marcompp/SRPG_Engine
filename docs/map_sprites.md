# Map sprites (design notes)

Replacing the map's placeholder unit tokens with 32x32 pixel-art map sprites, drawn in
layers so a unit's look can follow its class, race, character and equipment. The sheets
are in `art/map_sprites/` (`tier1.ase`: the generic human version of each tier 1 class).
The first drafts are in `gitignore/MapSprites/`.

## Workflow

1. Draw in `art/map_sprites/<sheet>.ase` (indexed, the key colors of
   `data/map_sprites.cfg` [roles]; each animation is a frame tag, and its frames'
   durations set its timing).
2. Name each sprite's cell in `data/map_sprites.cfg` [sheets] (a class, or
   `Class/Species` for a mount other than the horse).
3. Keep `tools/map_sprite_viewer.tscn` open: it exports on every save and shows the
   sprites animated on a map tile, any animation (Tab), in any side's colors, greyed,
   frame by frame.
   Export errors (a color that isn't a key, an unknown layer) show there instead.
4. The game picks up the export on its next run (and exports itself from the editor).

## Animations

Each animation is a frame tag on the sheet (`data/map_sprites.cfg` [animations]; a sheet
without tags is all idle). The tier 1 sheet has 20 frames: `idle` (1-4), `selected`
(5-8), `walk_down` (9-12), `walk_up` (13-16) and `walk_side` (17-20, walking left).

- **idle:** standing. The player's units are mirrored to face right, toward the enemy.
- **selected:** as in GBA Fire Emblem, the player's unit under the cursor, or picked to
  move (through its menus), while it can still act. Mirrored like the idle.
- **walk_down, walk_up, walk_side:** a unit moving along a path, by each step's
  direction. Walking right is `walk_side` mirrored, for every side; a sheet can draw a
  `walk_right` tag to override that for its sprites.

Map battle animations (attack, dodge...) can come later as more tags.

A sprite whose frames under a tag are all the same pose (not drawn yet) plays that
animation's data version, from its section in `data/map_sprites.cfg`: step durations and
how far each layer moves down at each step, so held things move with the arms and
swapped parts follow along. A sheet with no tag for an animation plays its data version
on the idle's first frame. A sprite with frames of its own plays those; the viewer shows
it both ways side by side, and D tries the data version on every sprite. Editing the
data updates the viewer live. The cape stays put: moving it looked wrong on almost
every sprite.

To draw a sprite's own animation, start from the data one: B (twice) in the viewer
writes the selected sprite's data version of the animation shown into its sheet as
frames (`tools/map_sprite_baker.gd`), after copying the sheet to
`art/map_sprites/backups/` (not in git). Only that sprite's cell in that tag's frames
changes, but frame durations are the whole sheet's, so the tag's become the data's for
every drawn sprite on it. Reload the sheet in the art program before editing, or saving
the old copy over it undoes the bake.

Layers in different offset groups shift against each other by a pixel, so the one
behind needs a hidden pixel of buffer past the edge of the one in front: the torso under
the arms (both ways), the legs under hands and crossing weapons, whatever passes behind
the head, and the cape's top under the torso.

Idle animation notes (from the first footman): keep a held weapon on exactly the arms'
offsets, or it slides in the hand; give rests long holds and moves short ones (400 /
120 ms reads as breathing, 100 ms everywhere as twitching); let parts follow one another
by a step (torso, then arms) the same way every time; and keep each step a clean shift,
since one-pixel redraws flicker at this size.

Cells are 64x64 around the 32x32 tile, so animations can stick out past it (like GBA
Fire Emblem's 32x32 sprites on 16x16 tiles): in the tier 1 sheet the tile is at (16, 29)
in each cell. Figures are drawn standing 6 px above the cell's bottom edge, so on the map
they stand 3 px above the tile's bottom edge: inside the tile rather than on its edge,
with room for the HP and MP bars under their feet. A sheet's `cell` and
`tile` say this, so a sheet laid out differently only needs its own values. (The tier 1
sheet was drawn in 32x32 cells and moved to 64x64 on 2026-10-17; the 32 px version is
in `art/map_sprites/backups/`.)

## Grid and resolution

The figures fill most of their 32x32 cell (about 25-30 px tall), so a tile is 32 px.
To keep the 15x10 tile view, the game renders at 480x320 (an exact 2x at the 960x640
window). The HD UI layer (`UiLayer`, [ui_theme.md](ui_theme.md)) stays laid out in
960x640 units, now scaled by 0.5.

The old placeholder art (terrain doodles, objects, unit tokens, cursor, map markers,
damage popups) keeps its 16 px coordinates and is drawn scaled up by
`BattleMap.LEGACY_SCALE` until real art replaces it.

## Layers

Back to front:

- **Shadow:** its own node, apart from the body, slightly see-through (room for 3D-ish
  effects later). May depend on the legs (a centaur casts a wider one).
- **Wings:** by race, when it has them.
- **Cape:** behind everything on the body.
- **Legs:** may be swapped by race (naga tail, centaur body...).
- **Torso:** fixed per class (maybe per gender, undecided).
- **Arms, Weapon:** removed when unarmed, swapped by weapon type; maybe one layer.
- **Head:** per character; the sheet's heads are the generic human ones.
- **Other:** things in front of the head.

Mounts: the steed is part of the Legs layer, picked by the class. Nagas can't be in
mounted classes; centaurs can't be mounted, and whether they can be in mounted classes
is undecided (if so, race legs override class legs).

- **Anchors** (agreed): a hidden `Anchors` layer in the .ase with one marker pixel per
  attach point per frame (torso on legs, head on torso, grip on arms), exported to JSON,
  so a centaur's taller legs lift everything above them and heads follow the idle bob.
  Heads drawn around a fixed neck point fit any torso.
- **Rendering:** compose a unit's layers into one cached strip when its look changes
  (spawn, equip, class change), then draw it as one sprite with one shader.

## Palette

Every pixel is a key color (`data/map_sprites.cfg` [roles]) that says its role and
shade; a unit's sprite repaints each role from a ramp of the same length
(`data/map_sprite_ramps.cfg`), the way portraits work. Roles without a ramp keep their
keys. The exporter refuses colors that aren't keys, so the palette's order doesn't
matter. In the tier 1 sheet the roles sit in these palette indices:

| Indices | Ramp | Set by |
|---|---|---|
| 1-7 | skin | character |
| 8-14 | hair | character |
| 15, 16 | left eye, right eye | character |
| 17-26 | faction 1 (main color) | faction |
| 27-35 | faction 2 (second shade: undershirts...) | faction |
| 36-44 | faction 3 (darker shade) | faction |
| 45-48 | faction trim | faction |
| 49-58 | metal | generic (maybe faction) |
| 59-64 | leather | generic (maybe faction) |
| 65-71 | cloth | generic (maybe faction) |
| 72-79 | steed fur | mount |
| 80-84 | steed mane | mount |
| 85-86 | steed eye | mount |
| 87-93 | shaft (hilts, shafts, bow arcs) | weapon |
| 94-100 | edge (blades, gems, strings, arrows) | weapon |
| 101-104 | outline | never |
| 105-113 | shadow | never |
| 114-118 | steed back legs | never (open: follow the fur ramp?) |
| 119-123 | fixed blues, heads only | never (open: faction 1?) |
| 124-255 | free: head details, racial fur, feathers... | |

## Steps

1. **480x320, 32 px tiles, no visual change** (done, 2026-10-17). Viewport 480x320,
   `BattleMap.TILE` 32, `UiLayer` at 0.5; motion distances, camera speed and shake,
   and the atmosphere doubled; placeholder art scaled by `LEGACY_SCALE`.
2. **Exporter, viewer, units drawn as sprites** (done, 2026-10-17, for the tier 1
   sheet). `tools/map_sprite_exporter.gd` exports each sprite's layers as frame strips
   to `map_sprites/`; `MapSprites` stacks them and paints the faction ramps (cached per
   class and side); units draw shadow (see-through), body (greyed once acted, still),
   and the hit flash, animated in step on the wall clock; the Units node is y-sorted.
   Classes without art keep the token. HP and MP bars and the old marks still sit on
   top in their 16 px places. Recoloring went the portraits' way (key colors, not
   palette indices), so reordering the palette is harmless.
3. **Animations as frame tags** (done, 2026-10-17): idle, selected and three walk
   directions (right mirrored), each with a data version until drawn; the baker and
   the viewer work per animation.
4. **Anchors and swapping layers:** heads per character, weapon and arms by weapon,
   legs by race or mount; anchors in the exporter.
5. **Map polish:** data idle for single poses, HP and MP bars under the feet, the
   player's units facing right (done, 2026-10-17). Still to do: the old marks (lord,
   statuses, badges) over a sprite, the shadow as its own node.
6. **Data:** classes name torso, cape and arms; races legs and wings; characters a head
   and hair and skin ramps; weapon types their weapon art.
7. **Later:** map battle animations, race legs, gendered torsos, 32 px terrain tiles.

Open: whether centaurs can be in mounted classes (if so, race legs override the class's).
