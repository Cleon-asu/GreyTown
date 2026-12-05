# Exports the detective, the lady and the boss from greytown_characters.blend to
# assets/characters/*.glb. Run from the repository root:
#   /Applications/Blender.app/Contents/MacOS/Blender -b assets/characters/source/greytown_characters.blend \
#     --python assets/characters/source/export_glb.py -- "$PWD/assets/characters"
# Each file gets one armature and its meshes, NLA tracks idle / walk / run, and is
# placed at the origin. The .blend is not saved.
import bpy, sys

out_dir = sys.argv[sys.argv.index("--") + 1]
CHARS = {
    "detective": ("CHR_Detective", "DET_Idle"),
    "lady": ("CHR_Lady", "LADY_Idle"),
    "boss": ("CHR_Bomber", "BOSS_Idle"),
}
CLIPS = [("walk", "DET_Walk"), ("run", "DET_Run")]
for file_name, (arm_name, idle) in CHARS.items():
    arm = bpy.data.objects[arm_name]
    keep_loc = arm.location.copy()
    keep_rot = arm.rotation_euler.copy()
    # The rigs are placed and turned 45° for the staging scene; export them at
    # the origin facing Blender -Y (Godot +Z).
    arm.location = (0, 0, 0)
    arm.rotation_euler = (0, 0, 0)
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for clip, act_name in [("idle", idle)] + CLIPS:
        act = bpy.data.actions[act_name]
        track = ad.nla_tracks.new()
        track.name = clip
        strip = track.strips.new(clip, int(act.frame_range[0]), act)
        strip.action_slot = act.slots[0]
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    parts = [o for o in bpy.data.objects if o.parent == arm]
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = f"{out_dir}/{file_name}.glb"
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
        export_apply=True, export_animation_mode='NLA_TRACKS', export_yup=True,
        export_skins=True, export_force_sampling=True, export_frame_range=False)
    print("EXPORTED", path, [o.name for o in parts])
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    arm.location = keep_loc
    arm.rotation_euler = keep_rot
