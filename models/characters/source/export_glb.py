# Exports every character (and the bench prop) from greytown_characters.blend to
# models/characters/*.glb and models/props/bench.glb. Run from the repository root:
#   /Applications/Blender.app/Contents/MacOS/Blender -b models/characters/source/greytown_characters.blend \
#     --python models/characters/source/export_glb.py -- "$PWD/models"
# Each character file gets one armature and its meshes, NLA tracks idle / walk / run, and is
# placed at the origin facing Blender -Y (Godot +Z). The .blend is not saved.
import bpy, sys

out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else bpy.path.abspath("//../..")

# file name: (armature, idle action, walk action, run action). None = no clip.
# The 8-bone rigs (detective, lady, boss) and the 12-bone crowd rigs share the leg
# bones, so DET_Walk / DET_Run drive every walker. MW_Idle is the plain crowd idle.
CHARS = {
    "detective": ("CHR_Detective", "DET_Idle", "DET_Walk", "DET_Run"),
    "lady": ("CHR_Lady", "LADY_Idle", "DET_Walk", "DET_Run"),
    "boss": ("CHR_Bomber", "BOSS_Idle", "DET_Walk", "DET_Run"),
    "tophat": ("CHR_TopHat", "TOPHAT_Idle", "DET_Walk", "DET_Run"),
    "worker": ("CHR_Tux", "WORKER_Idle", "DET_Walk", "DET_Run"),
    "coat": ("CHR_Coat", "MW_Idle", "DET_Walk", "DET_Run"),
    "coat_b": ("CHR_SuitEyes", "MW_Idle", "DET_Walk", "DET_Run"),
    "dress": ("CHR_Dress", "DRESS_Idle", "DET_Walk", "DET_Run"),
    "kid": ("CHR_Kid", "MW_Idle", "DET_Walk", "DET_Run"),
    "kid_green": ("CHR_Kid2", "MW_Idle", "DET_Walk", "DET_Run"),
    "kid_yellow": ("CHR_Kid3", "MW_Idle", "DET_Walk", "DET_Run"),
    "grandpa": ("CHR_Grandpa", "GRANDPA_Idle", "DET_Walk", None),
    "grandma": ("CHR_Grandma", "GRANDMA_Idle", "DET_Walk", None),
    "baker": ("CHR_Baker", "BAKER_Idle", "DET_Walk", "DET_Run"),
    "waiter": ("CHR_Waiter", "WAITER_Idle", "DET_Walk", "DET_Run"),
    "reader": ("CHR_Reader", "READER_Idle", None, None),   # seated on the bench, never walks
}
PROPS = {"bench": "PROP_Bench"}


def export_selection(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
        export_apply=True, export_animation_mode='NLA_TRACKS', export_yup=True,
        export_skins=True, export_force_sampling=True, export_frame_range=False)


def export_character(file_name, arm_name, clips):
    arm = bpy.data.objects[arm_name]
    keep = (arm.location.copy(), arm.rotation_euler.copy())
    ad = arm.animation_data or arm.animation_data_create()
    keep_action, keep_slot = ad.action, ad.action_slot
    arm.location = (0, 0, 0)
    arm.rotation_euler = (0, 0, 0)
    ad.action = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for clip, act_name in clips:
        if not act_name:
            continue
        act = bpy.data.actions[act_name]
        track = ad.nla_tracks.new()
        track.name = clip
        strip = track.strips.new(clip, int(act.frame_range[0]), act)
        strip.action_slot = act.slots[0]
    bpy.ops.object.select_all(action='DESELECT')
    parts = [o for o in bpy.data.objects if o.parent == arm]
    for o in [arm] + parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = f"{out_dir}/characters/{file_name}.glb"
    export_selection(path)
    print("EXPORTED", path, [o.name for o in parts])
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    ad.action = keep_action
    if keep_action:
        ad.action_slot = keep_slot
    arm.location, arm.rotation_euler = keep


def export_prop(file_name, obj_name):
    ob = bpy.data.objects[obj_name]
    keep = ob.matrix_world.copy()
    ob.matrix_world = ob.matrix_world.Identity(4)
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = f"{out_dir}/props/{file_name}.glb"
    export_selection(path)
    print("EXPORTED", path)
    ob.matrix_world = keep


for name, (arm, idle, walk, run) in CHARS.items():
    export_character(name, arm, [("idle", idle), ("walk", walk), ("run", run)])
for name, obj in PROPS.items():
    export_prop(name, obj)
