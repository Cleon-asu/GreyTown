# Characters

Rigged characters exported from Blender. Source: `source/greytown_characters.blend`
(Godot ignores that folder). Each `.glb` has one skeleton and looping clips.

| File | Look | Clips |
|---|---|---|
| `detective.glb` | the existing player model; not replaced by the full-cast export unless explicitly requested | idle, walk, run |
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

**Clips:** `idle` is each character's own idle. `walk` / `run` are shared `DET_Walk` /
`DET_Run` only on characters that move around the island. Coat, SuitEyes and the three kids
have no action in the source and stay in their rest poses. The grandparents and reader loop
their character-specific idle; the reader is placed separately from the NPC movement script.
`CharacterModel.set_motion(speed)` picks the clip and the playback rate from the
ground speed so the feet don't slide (walk ≈ 1.2 m/s, run ≈ 2.9 m/s at scale 1.9).

**Eyes:** the heads are plain spheres and the new crowd has eyes disabled. The detective keeps
its established Godot-built eyes; the remaining characters are ready for a later eye pass.

**Colour:** every imported material is replaced at runtime by the shared character toon shader.
The delivered cast keeps its Blender base colours instead of joining the town-wide colour drain.
Shared accent colour: blue RGB(0, 117, 200) (`MW_accent_blue`), used for the handbag, ties,
the top-hat band, earrings, kids' shoes and backpacks and the worker's trims.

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
