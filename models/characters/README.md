# Characters

Rigged characters exported from Blender. Source: `source/greytown_characters.blend`
(Godot ignores that folder). Each `.glb` has one skeleton and looping clips.

| File | Look | Clips |
|---|---|---|
| `detective.glb` | the player: fedora, open grey coat, tie, half-disc eyes and back-of-head hair modelled in Blender | idle, walk, run |
| `lady.glb` | purple dress, ponytail-less long hair, blue handbag on the forearm | idle, walk, run |
| `boss.glb` | the villain: tall, bald, white turtleneck, navy jacket with yellow trim, grey gloves, moustache | idle, walk, run |
| `tophat.glb` | top hat worn low and tilted, tuxedo, bow tie | idle, walk, run |
| `worker.glb` | silver coveralls with blue trim, high bun | idle, walk, run |
| `coat.glb`, `coat_b.glb` | black long coat, collar up, blue tie | static rest pose |
| `dress.glb` | mustard dress, black tights, blue earrings, bob | idle, walk, run |
| `kid.glb`, `kid_green.glb`, `kid_yellow.glb` | schoolboys (red stripes / green stripes with a 7 / mustard), backpack | static rest pose |
| `grandpa.glb` | stooped, flat cap, cardigan, cane | idle |
| `grandma.glb` | stooped, long dress, rollator | idle |
| `baker.glb` | chubby baker, chef's hat, apron | idle, walk, run |
| `waiter.glb` | polo shirt, green apron, curly hair | idle, walk, run |
| `reader.glb` | seated, legs crossed, reading a newspaper. Place on `models/props/bench.glb` at the same position and rotation | idle only |

`bomber.glb` is the old bomber-jacket crowd model (source: `source/greytown_characters_bomber.blend`).
It is no longer in the main .blend and is not re-exported.

**Skeleton:** root, hips, spine, head, thigh.L/R, shin.L/R. The crowd rigs also have hat,
arm.L/R and coat. Walk and run animate the legs and a small hip bob only.

**Arms in panic:** the clips never move the arms, so `ArmFlail` (`mechanics/actors/arm_flail.gd`, a
`SkeletonModifier3D` added by `CharacterModel`) turns the `arm.L` / `arm.R` bones in the model's axes:
arms thrown up and flapping while a person runs in panic, raised and pumping with the chant at the
protest. It needs the arm bones **and** a mesh weighted to them. Today that is tophat, baker, waiter and
worker. `dress` has the bones but its arms are weighted to the hips, so they cannot move; `lady`, `boss`,
`bomber` and `detective` have no arm bones. To get panic arms on those, re-export from Blender with
the arms skinned to `arm.L` / `arm.R` (see `source/export_glb.py`); no code change is needed.

**Clips:** `idle` is each character's own idle. `walk` / `run` are shared `DET_Walk` /
`DET_Run` only on characters that move around the island. Coat, SuitEyes and the three kids
have no action in the source and stay in their rest poses. The grandparents and reader loop
their character-specific idle; the reader is placed separately from the NPC movement script.
`CharacterModel.set_motion(speed)` picks the clip and the playback rate from the
ground speed so the feet don't slide (walk ≈ 1.2 m/s, run ≈ 2.9 m/s at scale 1.9).

**Eyes:** the detective's eyes are now part of the .glb: two half-disc plates on the face
(`CHR_Detective_Eye.L` / `.R`, materials `MW_det_eye_white` and `MW_det_eye_ink`), placed to
read from the game camera's high angle rather than from straight ahead. Turn off
`CharacterModel.eyes` on the spy so Godot does not add its own eyes on top. The heads of the
rest of the cast are plain spheres with no eyes. The detective also has hair on the back of
the head (`CHR_Detective_HairBack`, `MW_det_hair`), hidden under the hat from the front.

**Colour:** every imported material is replaced at runtime by the shared character toon shader,
keeping its Blender base colour. Each material joins the colour group of its hue, so people grey
with the town and their clothes come back with the matching colour wave (`CharacterModel._group_for`):
red group = pink, red, orange-red and brown; yellow = mustard, gold and orange-yellow; green;
blue = blue, cyan and purple. Skin, shirts, trousers, black and grey are neutral: they come back as
the town fills with colour. `GROUP_OVERRIDES` (material name -> group) fixes any one the rule gets
wrong. Shared accent colour: blue RGB(0, 117, 200) (`MW_accent_blue`), used for the handbag, ties,
the top-hat band, earrings, kids' shoes and backpacks and the worker's trims. Materials are shared by
all characters with the same colours, so people who come and go cost nothing in `ColorFX`.

**Polygon budget:** the .blend keeps full detail; the export reduces each character to
about 4,500 triangles (about 72k for all sixteen, down from about 146k). The script bakes a
Decimate (collapse) copy of each part, shares the budget by part size so dense parts such
as the lady's hair give up the most, leaves parts under 600 triangles alone, and drops the
hair's Solidify thickness. Change `TARGET_TRIS` at the top of `source/export_glb.py` to
trade detail for speed.

**Re-exporting from Blender:** run `source/export_glb.py` (the command is at the top of
the file). In the .blend the rigs stand around a staging scene, moved and turned 45°,
and the clips are plain actions, not NLA tracks. The script exports each rig at the origin
with no rotation, facing Blender −Y (Godot +Z), excludes `_backup_` meshes and the three
reference objects named in the delivery notes, converts the custom `MW_Toon` graphs to
glTF-readable base colours in memory, and builds the available clips per character.
The detective is skipped by default; pass `--include-detective` to replace it deliberately.
The script also exports the bench to `models/props/bench.glb`.
