# Characters

Rigged characters exported from Blender. Source: `source/greytown_characters.blend`
(Godot ignores that folder). Each `.glb` has one skeleton and looping clips.

| File | Look | Clips |
|---|---|---|
| `detective.glb` | the player: fedora, open grey coat, tie | idle, walk, run |
| `lady.glb` | purple dress, ponytail-less long hair, blue handbag on the forearm | idle, walk, run |
| `boss.glb` | the villain: tall, bald, white turtleneck, navy jacket with yellow trim, grey gloves, moustache | idle, walk, run |
| `tophat.glb` | top hat worn low and tilted, tuxedo, bow tie | idle, walk, run |
| `worker.glb` | silver coveralls with blue trim, high bun | idle, walk, run |
| `coat.glb`, `coat_b.glb` | black long coat, collar up, blue tie | idle, walk, run |
| `dress.glb` | mustard dress, black tights, blue earrings, bob | idle, walk, run |
| `kid.glb`, `kid_green.glb`, `kid_yellow.glb` | schoolboys (red stripes / green stripes with a 7 / mustard), backpack | idle, walk, run |
| `grandpa.glb` | stooped, flat cap, cardigan, cane | idle, walk |
| `grandma.glb` | stooped, long dress, rollator | idle, walk |
| `baker.glb` | chubby baker, chef's hat, apron | idle, walk, run |
| `waiter.glb` | polo shirt, green apron, curly hair | idle, walk, run |
| `reader.glb` | seated, legs crossed, reading a newspaper. Place on `models/props/bench.glb` at the same position and rotation | idle only |

`bomber.glb` is the old bomber-jacket crowd model (source: `source/greytown_characters_bomber.blend`).
It is no longer in the main .blend and is not re-exported.

**Skeleton:** root, hips, spine, head, thigh.L/R, shin.L/R. The crowd rigs also have hat,
arm.L/R and coat. Walk and run animate the legs and a small hip bob only.

**Clips:** `idle` is each character's own idle (crowd without one use `MW_Idle`); `walk` / `run`
are the shared `DET_Walk` / `DET_Run`. Poses that are part of the look (the grandparents' stoop,
the reader sitting) are in the mesh or the idle, so walk/run keep them only partly.
`CharacterModel.set_motion(speed)` picks the clip and the playback rate from the
ground speed so the feet don't slide (walk ≈ 1.2 m/s, run ≈ 2.9 m/s at scale 1.9).

**Eyes:** built in Godot, not in the .glb. The heads are plain spheres. Only the boss still has the
Blender eye plate (`MW_det_eye`); the detective, the lady and the new crowd have none, so
`CharacterModel` has to place the eyes without it.

**Colour:** every imported material is replaced at runtime by a greyable material,
registered with `ColorFX`. Shared accent colour: blue RGB(0, 117, 200) (`MW_accent_blue`),
used for the handbag, ties, the top-hat band, earrings, kids' shoes and backpacks and the
worker's trims.

**Polygon budget:** the .blend keeps full detail; the export reduces each character to
about 4,500 triangles (about 72k for all sixteen, down from about 146k). The script bakes a
Decimate (collapse) copy of each part, shares the budget by part size so dense parts such
as the lady's hair give up the most, leaves parts under 600 triangles alone, and drops the
hair's Solidify thickness. Change `TARGET_TRIS` at the top of `source/export_glb.py` to
trade detail for speed.

**Re-exporting from Blender:** run `source/export_glb.py` (the command is at the top of
the file). In the .blend the rigs stand around a staging scene, moved and turned 45°,
and the clips are plain actions, not NLA tracks. The script exports each rig at the origin
with no rotation, facing Blender −Y (Godot +Z), and builds the clips per character from the
table at the top of the script. It also exports the bench to `models/props/bench.glb`.
