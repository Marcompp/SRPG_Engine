# Map sprites (design notes)

Replacing the map's placeholder unit tokens with 32x32 pixel-art map sprites, drawn in
layers so a unit's look can follow its class, race, character and equipment. The sheets
are in `art/map_sprites/` (`tier1.ase`: the generic human version of each foot tier 1
class, a column per weapon (bow, spear, axe, sword, staff) and the heavy classes on the
bottom row; `tier1_mounted.ase`: the mounted tier 1 classes, horses on the top row and
the other families on the third (split off 2026-11-20); `tier2.ase`: the foot tier 2
classes laid out the same way, with a weapon layer per weapon type;
`special.ase`: the special classes, 5x3 cells; `trainees.ase`: trainee and civilian
classes, laid out like tier1; `tier2_mounted.ase`: the mounted tier 2 classes, laid out
like tier2; both 2026-10-30). A new sheet starts as a copy of an
existing one with the cels cleared (same palette, layers, tags and legend), plus its own
line in `data/map_sprites.cfg` [sheets].
The first drafts are in `gitignore/MapSprites/`.

## Workflow

1. Draw in `art/map_sprites/<sheet>.ase` (indexed, the key colors of
   `data/map_sprites.cfg` [roles]; each animation is a frame tag, and its frames'
   durations set its timing).
2. Name each sprite's cell in `data/map_sprites.cfg` [sheets] (a class, or
   `Class/Species` for another species of a mounted class's family than its own).
3. Keep `tools/map_sprite_viewer.tscn` open: it exports on every save and shows the
   sprites animated on a map tile, any animation (Tab), in any side's colors, greyed,
   frame by frame.
   Export errors (a color that isn't a key, an unknown layer) show there instead.
4. The game picks up the export on its next run (and exports itself from the editor).

## Drafts and the ramp painter

A new sprite can start as a draft in any colors: an .ase in `art/map_sprites/drafts/` (gitignored; RGBA
or indexed, any layers; the first frame counts), which the exporter and the other tools
ignore. `tools/ramp_painter.tscn` (`RampPainting`) turns it into key colors: paint the
draft's areas as roles (brush, a fill of touching pixels of one color, or every pixel of
a color on the layer; on one layer or all), and each role's draft colors map onto its
shades by brightness ("brightness": for drafts drawn near the ramp's colors), stretched
over the ramp ("fit": for drafts in other colors) or spread evenly ("spread"), with any
color sendable to any shade by hand. Pixels already in key colors count as their own
role. The result previews in any side's colors; Enter (twice) writes `<draft>_keyed.ase`,
indexed in the sheets' palette, whose layers are copied into a sheet cell. The painting is
saved beside the draft (`<draft>.roles.json`) and the draft reloads when saved again, so
it can be redrawn and painted further.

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

Leave a tag's frames empty in a cell until that animation is drawn: an empty tag plays
the data version on the idle's first frame, so it follows the idle as it's redrawn. A
copy of the pose under the tag doesn't: it stays as it was when copied (on 2026-10-23
most tier 1 sprites' walks and selected had drifted from their redrawn idles that way,
and were cleared, or re-baked where baked).

A sprite whose frames under a tag are all the same pose (not drawn yet) plays that
animation's data version, from its section in `data/map_sprites.cfg`: step durations and
how far each layer moves down at each step, so held things move with the arms and
swapped parts follow along. A sheet with no tag for an animation plays its data version
on the idle's first frame. A sprite with frames of its own plays those; the viewer shows
it both ways side by side, and D tries the data version on every sprite. Editing the
data updates the viewer live. The cape stays put: moving it looked wrong on almost
every sprite.

A sprite can have its own offsets for some layers of an animation, over the
animation's (`[sprite_offsets]`, 2026-11-21): the Footman's weapon held still while
everyone else's bobs. They play wherever that sprite plays the data version (it costs
nothing more: the data version is made once per look either way), and the baker writes
them. The viewer's close-up has them as a table, a row per layer the sprite draws and a
column per step: click a step to move that layer a pixel down there, right-click up, x
puts the row back on the animation's, and W writes the edits (with any moved necks).
Clicking a layer's name focuses it: the others go faint in the close-up, and a bake
writes only it.

To draw a sprite's own animation, start from the data one: B (twice) in the viewer
writes the selected sprite's data version of the animation shown into its sheet as
frames (`tools/map_sprite_baker.gd`), each layer from the tag's first frame (the idle's
first where that layer is empty there; Shift+B: the idle's for every layer, to follow a
redrawn idle), after copying the sheet to
`art/map_sprites/backups/` (not in git). Only that sprite's cell in that tag's frames
changes, but frame durations are the whole sheet's, so the tag's become the data's for
every drawn sprite on it. With a layer focused, only that layer (and its `@variant`
versions) is rewritten, and the tag keeps its timing: re-shift the weapon without
losing a hand-drawn torso. That needs something drawn under the tag already (bake every
layer first), or the other layers would go missing. C (twice) clears the sprite's cell
under the tag instead, so it plays the data version again. U (twice) undoes the last
bake, clear or seam fill from the backup, as long as the sheet is still as that write
left it (nothing saved over it since). Reload the sheet in the art program before
editing, or saving the old copy over it undoes the bake.

Layers in different offset groups shift against each other by a pixel, so the one
behind needs a hidden pixel of buffer past the edge of the one in front: the torso under
the arms (both ways), the legs under hands and crossing weapons, whatever passes behind
the head, and the cape's top under the torso.

Those seams needn't be found or filled by hand (`tools/map_sprite_seams.gd`, 2026-11-03).
In the viewer, S marks them in red: pixels empty in a frame, with pixels right above and
below, that the animation's first frame covers (with its neighbors above and below, so a
gap drawn into the art and moved along with the figure doesn't count). Each strip's seams
are found once, from the frames the viewer already composes, so the export isn't slowed.
F (twice) fills the selected sprite's in its sheet, Shift+F (twice) every sprite's on
that sheet, after copying the sheet to `art/map_sprites/backups/`; the closed ones are
outlined in cyan up close (not filled in, so their color shows), on the version the game
plays. The data version shown beside a drawn one, to compare, isn't marked: a fill leaves
it alone, as the game doesn't play it. In a drawn frame, the layer behind of the two around the hole reaches into it,
in that frame (the fill shows). In a data version, a buffer pixel goes into the pose,
on the layer behind, else the one in front, else one that showed there at rest, and
only where a layer in front hides it at rest in every variant of the sprite, so no pose
changes. The fill copies the layer's own pixel next to the hole (the next one in, if
that's an outline with a color past it). Seams no fill can close without showing in some
variant (an unarmed sprite's arms not covering the buffer an armed one needs) stay red,
for drawing by hand.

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
The game renders at 640x360 (16:9, a 20x11.25 tile view; see [ui_theme.md](ui_theme.md));
it went to 480x320 first, keeping the old 15x10 view. The HD UI layer (`UiLayer`) is
scaled by 0.5.

The old placeholder art (terrain doodles, objects, unit tokens, cursor, map markers,
damage popups) keeps its 16 px coordinates and is drawn scaled up by
`BattleMap.LEGACY_SCALE` until real art replaces it.

## Layers

Back to front:

- **Shadow:** its own node, apart from the body, slightly see-through (room for 3D-ish
  effects later). May depend on the legs (a centaur casts a wider one).
- **Wings:** by race, when it has them: drawn only as `Wings@race` layers
  (`Wings@fairy`, `Wings@harpy`, `Wings@dragon`; see Variants), so other races have none.
  Painted with the unit's own wings color.
- **Cape:** behind everything on the body.
- **Legs:** may be swapped by race (naga tail, centaur body...): `Legs@naga`, drawn on
  the body as it stands. The exporter grounds it (2026-12-03): the whole body but the
  shadow moves down by how far the version's bottom row is above the plain legs' (up if
  below), on the first frame both are drawn, so a shorter tail or taller centaur legs
  stand where feet do. `index.cfg` gets it as the sprite's `"ground"`; the export fails if
  it pushes the body out of the cell; `[legs] ground` overrides it per sprite.
- **Torso:** fixed per class; `Torso@male` or `Torso@female` where a gender differs.
- **Steed:** the mount's head (and neck), in front of the rider's torso; bobs with the
  torso. Drawn per class, swapped where a species' head differs from its family's
  (deer, reindeer and elk are horses with antlers).
- **Arms, Weapon:** the weapon is hidden when unarmed, and the arms swap to their
  unarmed version where one is drawn (see Variants); swapped by weapon type later.
- **Head:** per character; the sheet's heads are the generic human ones, the class's default
  headgear. Any sprite's head can go on any other (see Heads below).
- **Other:** things in front of the head.

Mounts: the steed's body is part of the Legs layer and its head is the Steed layer,
both picked by the class; a species can swap the head. Nagas can't be in
mounted classes; centaurs can't be mounted, and whether they can be in mounted classes
is undecided (if so, race legs override class legs).

Mounts on their own (no rider) are drawn on the `steeds` sheet, a cell per family
(Horse, Beast, Drake, Elephant, Pegasus, Thestral, Gryphon; 2026-10-28; Camel 2026-10-31), named after it;
a species drawn apart from its family gets a cell under its own name, which wins
(`MapSprites.steed_name`). They're painted from the mount record's colors and its side's
faction (`MapSprites.steed_look`). The Stable shows the highlighted mount's. Units in a
creature class (Beast, Steed) use them too, by the species in their race
(`MapSprites.sprite_of`); one with no cell draws as a token.

### Variants

A variant is a state of the unit that changes its sprite's layers (`data/map_sprites.cfg`
[variants]; `MapSprites.look_for` says which a unit is in). It can hide layers, and a
sheet layer named `Layer@variant` replaces `Layer` while it's on, for the sprites that
draw something on it (the others keep `Layer`). A variant layer moves with its base
layer's data offsets, the baker shifts it the same way, and it can be hidden in the art
program (the exporter doesn't look at visibility).

A layer can be for several variants at once: `Arms@female@unarmed` is for units in both.
Of a layer's versions whose variants are all on, the one naming the most wins (so
`Arms@female@unarmed` beats `Arms@unarmed` for an unarmed woman); on a tie, the one whose
variants come first in [variants].

- **unarmed** (no equipped weapon): hides Weapon; `Arms@unarmed` for arms that look
  wrong empty-handed (done, 2026-10-19).
- **sword, spear, axe, bow, staff** (the equipped weapon's type): `Weapon@sword`... and
  `Arms@sword`... (done, 2026-10-24). The tier 2 sheet has no plain Weapon, only one
  `Weapon@type` per type (a sprite shows no weapon of a type it hasn't drawn), and
  `Arms@type` where holding it changes the arms; tier 1 keeps its plain Weapon. Ahead of
  male and female in [variants], so a weapon's arms beat a gender's on a tie.
- **male, female** (the unit's gender; genderless units are in neither): any layer, e.g.
  `Torso@male` (done, 2026-10-20).

Variants of one `group` (weapon: unarmed and the types; gender; race) never go together.
A variant named after a race, lowercase (fairy, harpy, dragon), is on for that race's
units; the viewer turns on the rolled race's (G) unless V picked one.

The viewer's V cycles the variants, and every combination of them across groups, on every sprite; the
Unarmed Parade test map shows every class unarmed, male on the player's side and female
on the enemy's. Later variants follow the same way:
`Steed@antlers` for deer, reindeer and elk; heads per character.

- **Anchors** (agreed, heads and legs done): one attach point per part (torso on legs, head on
  torso, grip on arms), so a centaur's taller legs lift everything above them. Heads use
  necks found from the art (below), not a marker layer; legs versions are grounded by
  their bottom row (see Legs above), drawn already joined to the torso.

### Heads

A unit will wear a head of its own (its headgear or hairstyle, picked with its portrait;
fixed when it's made, kept in any class), so any sprite's head has to fit any body
(2026-11-03). What makes that work:

- **Heads only move up and down.** Each frame of the Head layer (and its variants) is the
  first frame moved straight up or down, or the export fails naming the frame. The
  exporter writes each frame's shift into `index.cfg`.
- **Necks.** Each sprite has one neck point: on its first frame, the pixel where its head
  meets its body (the row under the chin, below the middle of the face). The exporter
  finds it 4 rows under the right eye's top pixel and 1 left (so on 50 of the 53 heads
  that showed their eyes), or guesses it under the middle of the head's bottom row for
  heads that cover their eyes (`index.cfg` marks those `"guessed"`). `data/map_sprites.cfg`
  [heads] `neck` overrides it per sprite. One point does for both: where heads go on
  this body, and where this head goes on others, since a sprite's own head fits it.
- **Wearing one:** a look's `"head"` names the sprite whose head it wears; that head's
  first frame goes neck on neck and bobs with the body's own (`MapSprites.worn_head`,
  `head_dy`).
- **Checking:** the viewer's H puts one head on every sprite, "?" marks guessed necks,
  Alt+arrows move the selected one's and W writes them to [heads].
- Things on other layers behind the head (hunched classes' mantles: Huntsman,
  Beastmaster) show around smaller heads, as they should. Copies of the head on other
  layers don't: they belong in Head.

- **A unit's head** (`Unit.head`, 2026-11-14): a sprite's name, set once when the unit
  is made and saved, so it's kept in every class (`MapSprites.starting_head`). A
  roster's `"head"` sets it. A rolled portrait (every generic's) takes its first
  class's head, and its portrait wears that head's pieces: `data/map_sprites.cfg`
  [heads] `portrait` gives each head's portrait pieces by slot (the Archer's head is a
  `kettle` hat). A given portrait (a preset or a recipe) picks the head instead: one
  whose listed pieces it all wears beats one it partly matches, then the one matching
  more of them (`plumed_hat` with `domino_lens` is the Phantom's head, `plumed_hat` alone
  the Marksman's); ties go to the first sprite listed with its hat, else its headband, else its mask,
  else its hair (so the Footman's for `plain_helm`, over the Jouster's and the Guard's).
  With none, its class's (2026-11-27). A head's portrait leaves the headgear slots (hat, headband, mask) it doesn't
  list empty: the Swordsman's `plain` headband rolls no helm over it. Saves
  from before heads pick one the same way when loaded, and renamed classes' heads
  follow. Heads with no pieces listed roll their portrait's hat from the class's outfit,
  as before (the outfits are a stopgap until each class's head has its pieces; clothes
  are to follow the torso the same way).

Next: a back piece for heads (long hair behind the body), map heads for hairstyles,
race heads (non-humanoid races) over headgear.
- **Rendering:** compose a unit's layers into one cached strip when its look changes
  (spawn, equip, class change), then draw it as one sprite with one shader.

## Palette

Every pixel is a key color (`data/map_sprites.cfg` [roles]) that says its role and
shade; a unit's sprite repaints each role from a ramp of the same length
(`data/map_sprite_ramps.cfg`), the way portraits work. Roles without a ramp keep their
keys. The exporter refuses colors that aren't keys, so the palette's order doesn't
matter. In the tier 1 sheet each key color is named in the palette ("skin 0", "faction1
4"...), and a hidden `_Palette` layer holds a legend (each ramp's name and swatches, in
the bottom-right cells), which the exporter skips like any layer starting with "_".

### Who picks each ramp

A unit's look names a ramp for each role, by the role's `set_by` key
(`MapSprites.look_for`):

| Roles | Painted from | Set by |
|---|---|---|
| faction 1-3, trim, contrast | its side's color | the side |
| skin, hair, eye_l, eye_r, wings | its colors (`Unit.colors`) | the roster, or rolled from its race's pools (5% odd eyes; wings only for races with a `wings` pool) |
| fur, mane, steed_eye, hoof | its mount's colors (the record's `colors`) | the roster's `mount`, or rolled from the species' pools |
| shaft, edge | its equipped weapon's `colors` | the weapon's data (`data/weapons.cfg`) |

The names are shared with the portraits (and later battle sprites): each system has
its own ramp for each name (wings have map sprite ramps only, for now), so a unit is painted alike everywhere. A look without a
key (unarmed, no mount) leaves those roles in the art's own colors. A sprite is made
and cached per look, about 5 ms per animation, so every unit can have its own.

The first ramps for each name were generated from 4-color anchors (the portrait
ramps where one existed), spaced at each role's key lightness so they keep the art's
shading; tune them freely. Some art uses hair and mane keys for things that aren't
hair (the Tracker's legs, the Guard's arms, the Charger's arms, the Wayfarer's
"Other"), so those parts now take the unit's hair or mane color.

The map sprite viewer previews them: L gives every sprite a rolled look (its own
colors, a mount's and a random weapon's), R rolls again, G picks the race.

To use fewer shades, `tools/ramp_tool.tscn` (`RampMerger`) merges shades of a ramp: pick a
shade, then the one it goes into, and every sprite previews it, in any side's colors.
Applying (Enter twice) backs up the sheets and both data files, repaints the merged
shade's pixels with the other, takes its color out of the palette, drops it from the
role's keys and from every side's ramp, redoes the palette names and legend, and
exports again. `AseSheet` is what edits the sheet: it rewrites only the palette and the
cels, and keeps every other chunk as it was. The roles sat in these palette indices
before any merges:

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
| 119-123 | fixed blues | never (removed 2026-10-28: their pixels became faction 1) |
| 124-255 | free: head details, racial fur, feathers... | |

Added later, at the end of the palette: wings (6 shades, character; 2026-10-28);
contrast (4 shades, faction; 2026-11-01): small details that stand out against the
faction's colors, like brooches and the underside of capes. Red for the player (blue)
side, green for the enemy (red); the other sides' are placeholders.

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
4. **Anchors and swapping layers:** variants as `Layer@variant` layers (done for
   unarmed, 2026-10-19). Weapon and arms by weapon type done 2026-10-24. Still to do: heads per character,
   legs by race or mount (race legs grounded 2026-12-03), steed heads by species.
5. **Map polish:** data idle for single poses, HP and MP bars under the feet, the
   player's units facing right (done, 2026-10-17). Still to do: the old marks (lord,
   statuses, badges) over a sprite, the shadow as its own node.
6. **Data:** classes name torso, cape and arms; races legs and wings; characters a
   head; weapon types their weapon art. Colors are done (2026-10-18): units' skin,
   hair and eyes, mounts' fur, mane, eyes and hooves, weapons' shaft and edge.
7. **Later:** map battle animations, race legs, 32 px terrain tiles.

Open: whether centaurs can be in mounted classes (if so, race legs override the class's).
