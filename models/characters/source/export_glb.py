# Exports every character (and the bench prop) from greytown_characters.blend to
# models/characters/*.glb and models/props/bench.glb. Run from the repository root:
#   /Applications/Blender.app/Contents/MacOS/Blender -b models/characters/source/greytown_characters.blend \
#     --python models/characters/source/export_glb.py -- "$PWD/models"
# Each character file gets one armature and its meshes, its available NLA tracks, and is
# placed at the origin facing Blender -Y (Godot +Z). The detective is deliberately left
# alone unless --include-detective is passed after `--`. To export only some files,
# pass --only kid,kid_green after `--`. The .blend is not saved.
import bpy, sys

out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else bpy.path.abspath("//../..")

# file name: (armature, idle action, walk action, run action). None = no clip.
# The 8-bone rigs (detective, lady, boss) and the 12-bone crowd rigs share the leg
# bones, so DET_Walk / DET_Run drive the mobile crowd. Characters documented with no
# action are exported in their rest pose and placed as static townsfolk in Godot.
CHARS = {
    "detective": ("CHR_Detective", "DET_Idle", "DET_Walk", "DET_Run"),
    "lady": ("CHR_Lady", "LADY_Idle", "DET_Walk", "DET_Run"),
    "boss": ("CHR_Bomber", "BOSS_Idle", "DET_Walk", "DET_Run"),
    "tophat": ("CHR_TopHat", "TOPHAT_Idle", "DET_Walk", "DET_Run"),
    "worker": ("CHR_Tux", "WORKER_Idle", "DET_Walk", "DET_Run"),
    "coat": ("CHR_Coat", None, None, None),
    "coat_b": ("CHR_SuitEyes", None, None, None),
    "dress": ("CHR_Dress", "DRESS_Idle", "DET_Walk", "DET_Run"),
    "kid": ("CHR_Kid", None, None, None),
    "kid_green": ("CHR_Kid2", None, None, None),
    "kid_yellow": ("CHR_Kid3", None, None, None),
    "grandpa": ("CHR_Grandpa", "GRANDPA_Idle", None, None),
    "grandma": ("CHR_Grandma", "GRANDMA_Idle", None, None),
    "baker": ("CHR_Baker", "BAKER_Idle", "DET_Walk", "DET_Run"),
    "waiter": ("CHR_Waiter", "WAITER_Idle", "DET_Walk", "DET_Run"),
    "reader": ("CHR_Reader", "READER_Idle", None, None),   # seated on the bench, never walks
}
PROPS = {"bench": "PROP_Bench"}
EXCLUDED_OBJECTS = {"Glove.001", "mesh_char_115.009", "Cube_Cube.003"}
EXPORT_DETECTIVE = "--include-detective" in sys.argv
ONLY = set(sys.argv[sys.argv.index("--only") + 1].split(",")) if "--only" in sys.argv else None

# Polygon budget: the game runs in a browser (~100k triangles for the whole island).
# The .blend keeps the full detail; only the export is reduced. Each character is
# brought down to about TARGET_TRIS with a Decimate (collapse) modifier on its larger
# parts; small parts (decals, buttons, hands) are left untouched.
# Colours are per-face materials (no textures), so the decimation keeps every vertex
# on a border between two materials: otherwise stripes and hems come out jagged.
TARGET_TRIS = 4500
SMALL_PART = 600          # parts under this many triangles are never decimated
NO_SOLIDIFY = True        # the hair shell does not need thickness in the game


def prepare_gltf_materials():
    """Replace MW_Toon graphs in memory with glTF-readable base-colour materials.

    Blender's glTF exporter cannot follow the custom emission node group and was
    writing every baseColorFactor as black. The source .blend is never saved by
    this script, so it is safe to simplify the graphs for this export process.
    """
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.name.startswith("MW_"):
            continue
        color = mat.diffuse_color[:]
        nodes = mat.node_tree.nodes
        nodes.clear()
        output = nodes.new("ShaderNodeOutputMaterial")
        principled = nodes.new("ShaderNodeBsdfPrincipled")
        principled.inputs["Base Color"].default_value = color
        principled.inputs["Metallic"].default_value = 0.0
        principled.inputs["Roughness"].default_value = 1.0
        mat.node_tree.links.new(principled.outputs["BSDF"], output.inputs["Surface"])


def tri_count(ob):
    """Triangles as exported (Solidify left out when NO_SOLIDIFY)."""
    muted = [m for m in ob.modifiers if NO_SOLIDIFY and m.type == 'SOLIDIFY' and m.show_viewport]
    for m in muted:
        m.show_viewport = False
    dg = bpy.context.evaluated_depsgraph_get()
    me = ob.evaluated_get(dg).to_mesh()
    n = sum(len(p.vertices) - 2 for p in me.polygons)
    ob.evaluated_get(dg).to_mesh_clear()
    for m in muted:
        m.show_viewport = True
    return n


def border_group(ob):
    """A temporary vertex group of the vertices where two materials meet."""
    used = {}
    for p in ob.data.polygons:
        for v in p.vertices:
            used.setdefault(v, set()).add(p.material_index)
    vg = ob.vertex_groups.new(name="ExportKeepBorders")
    vg.add([v for v, mats in used.items() if len(mats) > 1], 1.0, 'REPLACE')
    return vg


def reduce(parts):
    """Swap in temporary decimated meshes; returns a function that puts the originals back.

    The glTF exporter does not apply modifiers on skinned meshes, so the reduction is
    baked into a copy of each mesh (vertex groups kept) and swapped in for the export.
    """
    counts = {ob: tri_count(ob) for ob in parts if ob.type == 'MESH'}
    total = sum(counts.values())
    big = sum(n for n in counts.values() if n >= SMALL_PART)
    small = total - big
    # Share the budget by the square root of each part's size, so a dense part (the
    # lady's hair) gives up more than the body it sits on.
    bigs = {ob: n for ob, n in counts.items() if n >= SMALL_PART}
    ratios = {}
    if total > TARGET_TRIS and bigs:
        budget = TARGET_TRIS - small
        w = {ob: n ** 0.5 for ob, n in bigs.items()}
        for _ in range(4):   # parts that would keep everything give their share back
            free = [ob for ob in bigs if ratios.get(ob, 0) < 1.0]
            used = sum(bigs[ob] for ob in bigs if ratios.get(ob, 0) >= 1.0)
            ws = sum(w[ob] for ob in free)
            for ob in free:
                ratios[ob] = min(1.0, (budget - used) * w[ob] / ws / bigs[ob])
        ratios = {ob: max(0.12, r) for ob, r in ratios.items()}
    swapped = []
    for ob in counts:
        solid = [m for m in ob.modifiers if m.type == 'SOLIDIFY']
        ratio = ratios.get(ob, 1.0)
        dec = ratio < 1.0
        if not dec and not (NO_SOLIDIFY and solid):
            continue
        state = {m: m.show_viewport for m in ob.modifiers}
        for m in ob.modifiers:   # keep everything except deform + solidify
            if m.type == 'ARMATURE' or (NO_SOLIDIFY and m.type == 'SOLIDIFY'):
                m.show_viewport = False
        md = None
        vg = None
        if dec:
            md = ob.modifiers.new("ExportDecimate", 'DECIMATE')
            md.decimate_type = 'COLLAPSE'
            md.ratio = ratio
            md.use_collapse_triangulate = True
            # Collapse everywhere except on material borders (weight 1, inverted).
            vg = border_group(ob)
            md.vertex_group = vg.name
            md.invert_vertex_group = True
            md.vertex_group_factor = 1000.0
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        if md:
            ob.modifiers.remove(md)
        for m, v in state.items():
            m.show_viewport = v
        # modifiers already baked into the copy must not run twice
        baked = [m for m in ob.modifiers if m.type != 'ARMATURE' and m.show_viewport]
        for m in baked:
            m.show_viewport = False
        # The border group stays until after the export: the copy's weights refer to
        # it by index. It matches no bone, so the glTF skin ignores it.
        swapped.append((ob, ob.data, me, baked, vg))
        ob.data = me

    def undo():
        for ob, orig, me, baked, vg in swapped:
            ob.data = orig
            bpy.data.meshes.remove(me)
            if vg:
                ob.vertex_groups.remove(vg)
            for m in baked:
                m.show_viewport = True
    return undo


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
    parts = [o for o in bpy.data.objects
        if o.parent == arm and "_backup_" not in o.name and o.name not in EXCLUDED_OBJECTS]
    for o in [arm] + parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    undo = reduce(parts)
    path = f"{out_dir}/characters/{file_name}.glb"
    export_selection(path)
    undo()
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


prepare_gltf_materials()
for name, (arm, idle, walk, run) in CHARS.items():
    if ONLY is not None and name not in ONLY:
        continue
    if name == "detective" and not EXPORT_DETECTIVE:
        print("SKIPPED detective (pass --include-detective to replace it)")
        continue
    export_character(name, arm, [("idle", idle), ("walk", walk), ("run", run)])
for name, obj in PROPS.items():
    if ONLY is None or name in ONLY:
        export_prop(name, obj)
