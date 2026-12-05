# Characters

Rigged characters exported from Blender. Source: `source/greytown_characters.blend`
(Godot ignores that folder). Each `.glb` has one skeleton and three looping clips.

| File | Used by | Look |
|---|---|---|
| `detective.glb` | the player (`scenes/actors/spy.tscn`) | fedora, open grey coat, hands in pockets |
| `lady.glb` | crowd NPCs 1, 3, 5 | purple dress, long hair, blue handbag |
| `bomber.glb` | crowd NPCs 2, 4 | bomber jacket, hands in pockets (source: `source/greytown_characters_bomber.blend`) |
| `boss.glb` | not in the game yet (preview only) | black turtleneck, moustache, taller (head 0.17 higher) |

**Skeleton:** root, hips, spine, head, thigh.L/R, shin.L/R. Only the legs and a small hip
bob animate. Arms and the upper body never move.

**Clips:** `idle` (bow-legged stance, breathing), `walk`, `run`.
`CharacterModel.set_motion(speed)` picks the clip and the playback rate from the
ground speed so the feet don't slide (walk ≈ 1.2 m/s, run ≈ 2.9 m/s at scale 1.9).

**Eyes:** built in Godot, not in the .glb. `CharacterModel` paints the Blender eye plate
(`MW_det_eye`) skin and attaches two 3D eyes to the `head` bone: a white disc and a black
half-disc pupil (flat side up), each extruded a few millimetres. They use the greyable
material, so they take light and the hat brim's shadow, and they never move. Size, pupil
and depth are in the CharacterModel's Eyes group in the Inspector.

**Colour:** every imported material is replaced at runtime by a greyable material,
registered with `ColorFX`, so the characters grey and regain colour with the town.
Outfit colours use the NPC's `coat_material` colour group; skin, shoes and trousers
are neutral. The player stays in colour (group 5).

**Re-exporting from Blender:** run `source/export_glb.py` (the command is at the top of
the file). In the .blend the rigs stand around a staging scene, moved and turned 45°,
and the clips are plain actions, not NLA tracks. The script exports each rig at the origin
with no rotation, facing Blender −Y (Godot +Z), and builds the clips: `idle` from the
character's own idle (`DET_Idle`, `LADY_Idle`, `BOSS_Idle`), and `walk` / `run` from
`DET_Walk` / `DET_Run`, which all three share. The bomber is no longer in the main .blend
(its rig became the boss), so `bomber.glb` comes from `source/greytown_characters_bomber.blend`.
