# Portraits (design notes)

GBA Fire Emblem–style mugshots **assembled from layered parts and painted from
color ramps**, so generic units get a unique face at runtime and named characters
are presets made with the same parts. Units roll and keep one (`Unit.portrait`), and
dialogue, the status screen and the prep screens show it; units of races without
parts yet keep the placeholder (team color with the class icon or letter).

## What exists

- **Art:** `art/portraits/components/<slot>.ase` (ears.ase, jaw.ase...), or any
  number of files in a `<slot>/` folder, named by category (`hat/helms.ase`,
  `hat/hoods.ase`; 2026-11-16; hair by type of hairstyle, `hair/swept.ase`, each
  with a `_Viking` close-fitting helm and its `_Viking mask` on top for reference,
  2026-12-03), or both. A variant can only be in one of a slot's
  files; folders starting with `_` (scratch copies) are skipped. 112x98, indexed, with the key colors as the palette
  (`art/portraits/keys.gpl` is the same palette, rewritten by every export). Each
  layer is a variant or one of its pieces (see Pipeline). Locked `_Male under`,
  `_Female under`, `_Male over` and `_Female over` layers show the rest of a male
  and female portrait around the part.
- **Exporter** (`tools/portrait_exporter.gd`, run by `tools/export_portraits.gd`
  or the editor): reads `.ase` itself (`tools/ase_file.gd`), checks names and
  colors, writes `portraits/parts/` and its `index.cfg`. Frame 0 only so far.
- **Composer** (`scripts/portraits.gd`): recipes, (role, shade) composition with
  each role's own shade count, ramps stretched to fit, sided roles, offsets with
  `follows` and spacing, drawn shadows and lights, hat masks, the rules
  (`data/portrait_rules.cfg`), generic display, random recipes by gender with
  pools, presets and baked PNGs.
- **Editor** (`tools/portrait_editor.tscn`): run it with
  `godot --path . res://tools/portrait_editor.tscn`. Pick parts, ramps (each eye
  separately too) and offsets; randomize (R) for anyone, men or women; toggle
  shadows (S) and generic display (G); hover the preview to see which part and
  (role, shade) a pixel is; see clashes and hidden slots; "Export art" re-reads the
  `.ase` files, so you can keep the art program open; save, load and delete presets
  (`data/portrait_presets.cfg`); bake a PNG (`portraits/baked/`).
- **Combinations** (`tools/portrait_combos.tscn`, or the editor's "Combinations"
  button, which uses the editor's portrait): one part with every variant of another
  slot, or of every slot. Click a cell to veto the pair (an `excludes` on the part's
  own line in `portrait_rules.cfg`, written in place with its comments) and again
  to allow it. Red is a veto a click can undo; orange is ruled out by a tag, a
  file's rule or a `requires`, which only the file changes. It opens on the newest
  art file's top layer, so a part just drawn is already picked; "Export art" re-reads
  the art.
- **Contact sheets** (`tools/portrait_sheet.gd`): generics as the game rolls them,
  every pairing of two slots (`hat:hair`), and every offset a roll can give a slot
  against another's variants (`offsets:eyes:hat`), with clashes and broken gaps
  framed in red, as PNGs in `gitignore/portrait_sheets/`. Run it after exporting:
  `godot --headless --path . --script res://tools/portrait_sheet.gd -- units hat:hair`
- **Tests:** the `portraits` suite, which also fails if the exported parts are
  out of date with the art or the rules name parts that don't exist.

The art was made in a workshop outside the repo (`gitignore/Portrait Workshopp/`,
with an HTML creator that previews the same rules); the files here are its cleaned
result. Not built yet: animation frames, race part pools, roll weights by gender,
parts for non-human races.

**Size.** 112x98. Nothing assumes it: the size is the art's canvas, recorded by the
export (`index.cfg` `[canvas]`) and read as `Portraits.SIZE`.

## Pipeline

```
art/portraits/components/<slot>.ase, <slot>/*.ase  --tools/export_portraits.gd-->  portraits/parts/<slot>/<variant>[_<piece>].png
                                                                     portraits/parts/index.cfg  (where each part goes)
data/portraits.cfg (stack, roles and keys, slot settings), portrait_ramps.cfg, portrait_rules.cfg, portrait_presets.cfg
```

Parts are drawn in `.ase` files (the source of truth, one per slot, so each part is
drawn over the reference layers); the game reads only the exported PNGs and the
manifest. Layer names (no layer groups: LibreSprite lacks them):

| Name | Meaning |
|---|---|
| `Plumed Helm` | The `plumed_helm` variant of the file's slot (lowercase, `_` for spaces) |
| `Spiky:back` | A piece the stack places on its own (`hair:back`, behind the head) |
| `Keen:left`, `Keen:right` | One side: sided colors and eye spacing apply |
| `Spiky:shadow`, `:light` | Shades what's under it (see Shadows) |
| `Wizard Hat:mask` | Where the slots it masks can't be (see Masks) |
| `Robe:collar` | A mask piece of another name, from the slot's `masks` (see Masks) |
| `Wraps:dye` | Recolors the skin under it (see Dyes) |
| `_Male under` (leading `_`) | Ignored: references |

Variants are listed top layer first, as the art program shows them; a slot's first
is the default. The exporter **fails on any pixel that isn't a key color** and names
the layer and position.

## Colors

Every pixel is a **(role, shade)** pair, not a color: parts are drawn in fixed key
colors (`data/portraits.cfg [roles]`), one per shade, darkest first, and colored at
the very end. That's what makes shadows and recolors work on any palette.

| Role | Shades | Covers |
|---|---|---|
| `skin` | 10 | Face, neck, ears, bare skin; shadows are drawn in it too |
| `iris`, `sclera` | 7, 2 | Eyes; each becomes `_l`/`_r` in a left or right piece, so each eye can differ |
| `hair` | 6 | Hair, brows, beards, stubble |
| `trim1`, `trim2` | 7, 7 | Metal and embroidery: silver and gold by default |
| `gem` | 4 | Jewels |
| `cloth1`, `cloth2` | 6, 6 | Clothing |
| `armor1`, `armor2` | 5, 5 | Plate and its accent |
| `highlight` | 4 | Armour's polish: always `armor1`'s ramp, carried on past its lightest shade (`ramp_of`, 2026-11-26) |
| `outline_hot`, `outline_cool` | 2, 2 | Outlines, never recolored |

Each role can be painted with its own keys (named by its `default`: skin's are
"peach") or with any ramp of its family in `data/portrait_ramps.cfg`. Those have four
colors; they're stretched to the role's shade count with the keys' lightness spacing
(in CIE Lab), so a ten-shade skin gets ten tan shades shaded like the art. A recipe
picks a ramp per role; unpicked, a role keeps its keys.

## Shadows and highlights

A `:shadow` piece has **no color of its own**: each pixel darkens whatever is
already under it, within that pixel's own ramp, so a hair shadow on the forehead
becomes darker skin and on a brow darker hair. It's drawn in skin keys and the key
says how strong: the lightest skin tone does nothing, each darker one darkens more,
scaled to the ramp it lands on (a step on 10-shade skin is about half a step on
5-shade armor). A `:light` piece lightens the same way. They land just before the
part's frontmost piece, so a hair shadow falls on the face but not on the hair's own
front. Outlines never change, and nothing goes past the darkest or lightest shade.

## Masks

A slot with `masks` in `data/portraits.cfg [slots]` (the hat masks the hair) cuts
those slots wherever its `:mask` piece has a pixel, shadows included, so each hair
doesn't need a version for each hat. A hat with no mask piece hides the masked slots
entirely. Hats mask facial hair and face masks too (2026-12-02): a beard or a
mask stops where the hat does, and closed helms (no mask piece) hide them. A face
mask's dye isn't cut, since the skin it recolors isn't.

Hats also **hide the hair's front** (2026-12-03: `[slots]` hat `"hides":
["hair:front"]`; until then the main piece too), so any hairstyle goes with any hat.
A hairstyle splits by what a close-fitting hat does to it: its **front** is what the
hat cuts (face-framing locks out to the left, locks over the ear); its **main** piece
what the hat keeps (bangs, the hair hugging the skull, sideburns), drawn reaching up
into the crown so the mask, not the piece's edge, makes the cut; its **back** the
silhouette, trail and the fall under the cheek, which the jaw and clothes hide where
they start. A hat's rule can keep the front with `"shows"`: circlets do, and brimmed
hats, which leave room for locks under the brim. The shadow still lands where the
front would have (just before its place in the stack), cut by the hat's mask as
before.

`masks` can also be `{mask piece: [slots]}`, naming pieces other than `mask`. Clothes
have a **`collar`** (2026-12-02): where hair, facial hair, hats and earrings can't
be, so they don't poke through a high collar drawn in `clothes:front`. Unlike `mask`,
a part without the piece cuts nothing. A collar is drawn like a mask, any color. Masks were first drawn as everything above and beside the hat's front
(flood-filled from the bottom edge), then touched up.

## Dyes

A `:dye` piece turns the skin under it into another role, so a face mask covers
whatever jaw, nose and neck the portrait has instead of redrawing one (2026-12-02).
Each pixel is drawn in a key of the role the skin becomes (`cloth1` for a cloth
wrap; the shade drawn doesn't matter, any role but skin and the outlines). Each skin
shade lands by its lightness among the skin keys on that role's shades, so the jaw's
shape and shading carry over, and outlines stay. Like shadows, it lands just before
the part's frontmost piece, before the part's own shadow: everything under the part
in the stack is dyed (the nose too, so its shape shows through), nothing over it
(the ears). The part's own art then only adds what the dye can't: the edge, folds,
ties.

The `mask` slot (face masks, just under the headband, so both can be worn) masks the
mouth and facial hair; with no `:mask` piece it cuts them where it dyes. A map head
can list a `mask` piece like a hat or headband. Eye masks (`domino`, `masquerade`)
stay headbands: they sit over the eyes, not under the nose.

## Stacking

Back to front (`data/portraits.cfg [stack]`; a slot can have pieces at several
depths):

`cape:back, clothes:back, hat:back, earring:back, neck, head, hair:back, clothes,
cape, jaw, mouth, facial_hair, nose, eyes, generic_eyes, brows, mask, headband,
ears, earring:front, hair, hair:front, hat, clothes:front`

Hair's main piece (bangs, locks, the hair hugging the skull) goes over the ears and
headbands (2026-12-03; it was just over the brows). `short`, a cropped cap with
nothing to hang over them, restacks it back after the brows, so a headband shows on it.

`clothes:back` is behind the head (a hood), `clothes` the outfit, `clothes:front`
what goes over the chin (a high collar, a gorget): in front of everything, even a
helm's lower edge. Hoods and the Bishop's hat restack their front after it, so they
drape over the collar (2026-11-21). The `.ase` reference layers follow this order,
so the art program previews what the game makes.

## Rules

`data/portrait_rules.cfg` gives variants rules, one line each, by slot (its header
explains the format). A line named for an art file (`hoods.ase`) gives every variant
in that file its fields, unless the variant's own line sets them: new hoods hang
their backs behind the cape with no line of their own (2026-11-16). The export's
`[files]` section says which file each variant is from (`Portraits.FILES`).

| Field | Does |
|---|---|
| `gender` | `male`, `female` or `both` (default): who a random roll gives it to |
| `tags` | Labels other rules can name instead of variants (`tall`, `long`) |
| `excludes` | Parts or tags it can't be worn with (either side is enough) |
| `requires` | Parts or tags it can only be worn with (`""`: that slot empty) |
| `hides` | Slots, or `slot:piece`s (`hair:front`; `hair:main` for the main piece), left out while it's worn (helms hide the ears and earrings); added to its slot's `[slots]` `hides` |
| `shows` | Of its slot's `[slots]` `hides`, the ones it leaves in (a circlet keeps the hair's front) |
| `restack` | Moves another piece's layer while it's worn (`"ears": "after hair:front"`) |
| `moves` | Shifts another slot or piece, whichever variant it is (jaw `soft` moves the mouth up and left) |
| `masked_by` | Hides a piece wherever other pieces draw, even ones behind it in the stack (heavy armour: `{"clothes": ["head"]}`, so its collar never covers the face) |
| `offsets` | Ranges a random roll moves it within (`{"y": [-1, 1]}`); parts don't move otherwise |
| `roll` | `false` keeps it out of random rolls (story-only parts) |

Rolls never produce a clash; a recipe made by hand can, and the editor says so.
`Portraits.rule_problems()` (and the tests) catch rules naming parts, tags, slots
or fields that don't exist.

## Generics

A generic's portrait shows `generic_eyes` (a shaded band, as FE's generics have)
instead of its eyes and brows. The eyes and brows are still rolled and saved with
the unit, and shown once it's recruited or becomes a named character:
`Portraits.compose(recipe, true, generic)`. Generic eyes aren't part of recipes and
stay put: the eyes' offsets don't move them.

## Offsets

- **Placement.** A recipe can move each slot (`x`, `y`) and push the right
  piece away from the left one (`spacing`: the left eye stays). A random roll picks
  them from the slot's `[slots]` ranges, or the variant's own (its `offsets` rule).
- **Gaps.** `[slots]` `gap` keeps a slot's rolled offset within a range of another's:
  the mouth stays within 1 of the nose, so it never rises while the nose drops, or
  the other way. A roll re-picks a mouth that breaks it; the editor flags one made by
  hand. Eye offsets against hats were measured (2026-11-26): at worst a brim or visor
  sits a pixel lower on the lids, so they need none.
- **Parents.** A slot can follow another one's offset and moves: brows follow the eyes,
  facial hair the nose.
- **Rule moves** add on top, so a jaw shape says where its mouth goes.
- **Features carry no skin patch.** A moved feature with a rectangle of face around
  it would misalign with the head's shading (Full's mouth still has one).

## Animation

Animated slots (eyes, mouth) are to be drawn as `.ase` frames with names in the
manifest: eyes `open, half, closed`, mouth `closed, half, open`. Every frame of a
part has the same canvas position. Since shadows have to land on each frame, the
composer would bake every combination (3 eyes x 3 mouths = 9 small images per
portrait), and the dialogue box picks frames: blinking on a timer, the mouth moving
while text types.

## Runtime and presets

`Portraits` takes a **recipe** and returns images or textures:

```
{"parts": {"head": "round", "eyes": "keen", "hair": "spiky", "hat": "", ...},
 "ramps": {"skin": "tan", "hair": "black", "iris": "brown", "iris_r": "green", ...},
 "offsets": {"eyes": {"y": -1, "spacing": 1}, "mouth": {"y": 1}}}
```

- **Units** (`Unit.portrait`, `Portraits.for_unit`): a roster's `"portrait"` names a
  preset or gives a recipe; otherwise the unit rolls one for its gender when it's
  created, and keeps it (saves too; units from older saves roll theirs once). A
  named unit's roll is seeded by its name, so a recurring character looks the same
  in every map; a generic's is random. Only races listed in `[units] races` of
  `data/portraits.cfg` roll one (the parts are human heads); the rest show the
  placeholder. Skin, hair and each eye are the unit's colors (`Unit.colors`, rolled
  from its race's pools, see `docs/races.md`, `[units] colors` maps them to roles):
  the same names as its map sprite's, so every name a race can roll has a ramp in
  `portrait_ramps.cfg` (the `map_sprites` tests check). The sclera stays white
  (`"roll": false` in `[roles]`).
- **Outfits** (`[outfits]`): what a class wears, matched by its traits so new and
  renamed classes need nothing: trainees are civilians, heavy units armored, staff
  users robed, riders and fliers mounted, the rest fighters. Each lists the clothes,
  hats and capes it rolls from (repeats weigh, `""` leaves the slot empty). A WIP: a
  unit's map head comes first, and where it lists portrait pieces (`data/map_sprites.cfg`
  [heads] `portrait`) the portrait wears those instead (see `docs/map_sprites.md`, Heads).
- **Outfit colors** (`[outfit_colors]`): matching sets for the clothes' roles (cloth,
  armor, trim, highlight), each worn by the sides it names: blues and greens for the
  player, crimson, black and brown for enemies. A unit picks one when it rolls and
  keeps it, so a recruit doesn't change clothes.
- **Named characters:** a recipe in `data/portrait_presets.cfg`, made in the editor.
  It can also bake a PNG for a character who needs hand-drawn touches, and a baked
  PNG takes priority over the recipe.
- **On screen:** dialogue shows portraits at 3x (336x294 slots), standing free and
  facing the middle: the art faces left, so the three left slots mirror it, and the
  far slots reach into the sides of a 16:9 screen. The status screen shows it at 3x
  on the team color, cut to the head and shoulders by its frame (`PORTRAIT_CROP`),
  and the prep screens scale it to their frames.

Composition is a few thousand pixel lookups per layer, so it runs on the CPU once
when a portrait is first needed, then caches (`Portraits.texture`).

## Open questions

- **Crops.** FE shows a small crop in menus (32x32); each crop could be a rect in
  data, around the face.
- **Flipping.** The left dialogue slots mirror the whole portrait, so asymmetric
  parts (a scar, an eyepatch) swap sides there.
- **Named characters:** recipes only, or mostly baked PNGs with hand edits?
