import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler


def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.meshes) + list(bpy.data.armatures) + list(bpy.data.actions) + list(bpy.data.materials):
        if block.users == 0:
            bpy.data.meshes.remove(block) if isinstance(block, bpy.types.Mesh) else None


def make_mat(name, rgba):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = 0.85
    return m


def add_lathe_to_bm(bm, profile, segs=16, mat_idx=0, vgroup_idx=0, dgroup_layer=None, pleat_count=0, pleat_amp=0.0, offset=(0, 0, 0), tilt_x=0.0):
    ox, oy, oz = offset
    rot = Euler((math.radians(tilt_x), 0.0, 0.0), 'XYZ').to_matrix()
    rings = []
    for r, y in profile:
        ring = []
        for s in range(segs):
            ang = (s / segs) * math.tau
            mod = 1.0 + (math.sin(ang * pleat_count) * pleat_amp if pleat_count > 0 else 0.0)
            rr = r * mod
            # Blender Z-up: Godot Y -> Blender Z, Godot -Z -> Blender +Y
            p = rot @ Vector((math.cos(ang) * rr, math.sin(ang) * rr, y))
            v = bm.verts.new((p.x + ox, p.y + oy, p.z + oz))
            v[dgroup_layer][vgroup_idx] = 1.0
            ring.append(v)
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(segs):
            ns = (s + 1) % segs
            try:
                f = bm.faces.new((rings[i][s], rings[i][ns], rings[i + 1][ns], rings[i + 1][s]))
                f.material_index = mat_idx
                f.smooth = True
            except ValueError:
                pass


def add_swept_tube_to_bm(bm, points, radii, segs=8, mat_idx=0, vgroups=None, dgroup_layer=None, flat_x=1.0):
    rings = []
    prev_t = Vector((0, 0, 1))
    prev_n = Vector((1, 0, 0))
    pts = [Vector(p) for p in points]

    for i, p in enumerate(pts):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            t = (pts[i] - pts[i - 1]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        if t.length_squared < 1e-6:
            t = prev_t

        if i == 0:
            ref = Vector((1, 0, 0)) if abs(t.dot(Vector((1, 0, 0)))) < 0.9 else Vector((0, 1, 0))
            n = t.cross(ref).normalized()
        else:
            q = prev_t.rotation_difference(t)
            n = (q @ prev_n).normalized()
        b = t.cross(n).normalized()
        prev_t, prev_n = t, n

        rad = radii[i]
        vg = vgroups[i] if isinstance(vgroups, list) else vgroups
        ring = []
        for s in range(segs):
            ang = (s / segs) * math.tau
            off = (n * (math.cos(ang) * flat_x) + b * math.sin(ang)) * rad
            v = bm.verts.new(p + off)
            if isinstance(vg, dict):
                for k, w in vg.items():
                    v[dgroup_layer][k] = w
            else:
                v[dgroup_layer][vg] = 1.0
            ring.append(v)
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(segs):
            ns = (s + 1) % segs
            try:
                f = bm.faces.new((rings[i][s], rings[i][ns], rings[i + 1][ns], rings[i + 1][s]))
                f.material_index = mat_idx
                f.smooth = True
            except ValueError:
                pass


def add_curved_blade_to_bm(bm, origin, length=1.22, width=0.075, curve=0.11, mat_idx=0, vgroup_idx=0, dgroup_layer=None):
    ox, oy, oz = origin
    slices = 12
    rings = []
    # Forward in Blender is -Y (matches Godot -Z when exported with +Y up)
    for i in range(slices + 1):
        t = i / slices
        y_fwd = -t * length
        z_curve = (t * t) * curve
        w = width * (1.0 - (t ** 3.5) * 0.85)
        thick = 0.015 * (1.0 - t * 0.72)
        coords = [
            (ox, oy + y_fwd, oz + z_curve + w * 0.55),
            (ox + thick, oy + y_fwd, oz + z_curve),
            (ox, oy + y_fwd, oz + z_curve - w * 0.45),
            (ox - thick, oy + y_fwd, oz + z_curve),
        ]
        ring = []
        for c in coords:
            v = bm.verts.new(c)
            v[dgroup_layer][vgroup_idx] = 1.0
            ring.append(v)
        rings.append(ring)

    for i in range(slices):
        for s in range(4):
            ns = (s + 1) % 4
            try:
                f = bm.faces.new((rings[i][s], rings[i][ns], rings[i + 1][ns], rings[i + 1][s]))
                f.material_index = mat_idx
                f.smooth = False
            except ValueError:
                pass


def create_armature(name, bones_spec):
    arm_data = bpy.data.armatures.new(name + "_Armature")
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')

    ebones = arm_data.edit_bones
    created = {}
    for bname, head, tail, parent_name in bones_spec:
        eb = ebones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if parent_name and parent_name in created:
            eb.parent = created[parent_name]
        created[bname] = eb

    bpy.ops.object.mode_set(mode='OBJECT')
    arm_obj.animation_data_create()
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = 'XYZ'
    return arm_obj


def add_action(arm_obj, action_name, keyframes):
    act = bpy.data.actions.new(name=action_name)
    arm_obj.animation_data.action = act
    for frame, bone_rots, bone_locs in keyframes:
        bpy.context.scene.frame_set(frame)
        for pb in arm_obj.pose.bones:
            pb.rotation_euler = Euler((0.0, 0.0, 0.0), 'XYZ')
            pb.location = Vector((0.0, 0.0, 0.0))
        for bname, deg_xyz in bone_rots.items():
            if bname in arm_obj.pose.bones:
                pb = arm_obj.pose.bones[bname]
                pb.rotation_euler = Euler((math.radians(deg_xyz[0]), math.radians(deg_xyz[1]), math.radians(deg_xyz[2])), 'XYZ')
                pb.keyframe_insert(data_path="rotation_euler", frame=frame)
        for bname, loc_xyz in bone_locs.items():
            if bname in arm_obj.pose.bones:
                pb = arm_obj.pose.bones[bname]
                pb.location = Vector(loc_xyz)
                pb.keyframe_insert(data_path="location", frame=frame)
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = action_name
    track.strips.new(action_name, 1, act)
    arm_obj.animation_data.action = None


def finalize_and_export(arm_obj, mesh_obj, out_path):
    mod = mesh_obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj
    mesh_obj.parent = arm_obj

    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_animations=True,
        export_nla_strips=True,
        export_yup=True,
    )


def build_kuro(out_path):
    clear_scene()
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.25), None),
        ("Pelvis", (0, 0, 0.72), (0, 0, 0.92), "Root"),
        ("Spine", (0, 0, 0.92), (0, 0, 1.32), "Pelvis"),
        ("Head", (0, 0, 1.36), (0, 0, 1.72), "Spine"),
        ("LegL", (-0.14, 0, 0.72), (-0.14, 0, 0.12), "Pelvis"),
        ("LegR", (0.14, 0, 0.72), (0.14, 0, 0.12), "Pelvis"),
        ("ArmL", (-0.30, 0, 1.28), (-0.34, 0, 0.84), "Spine"),
        ("ArmR", (0.30, 0, 1.28), (0.34, 0, 0.88), "Spine"),
        ("WeaponR", (0.32, -0.08, 1.12), (0.32, -0.58, 1.12), "ArmR"),
        ("Scarf1", (0, 0.16, 1.34), (0, 0.45, 1.15), "Spine"),
        ("Scarf2", (0, 0.45, 1.15), (0, 0.78, 0.95), "Scarf1"),
        ("Scarf3", (0, 0.78, 0.95), (0, 1.12, 0.78), "Scarf2"),
    ]
    arm = create_armature("KuroRig", bones)

    mesh = bpy.data.meshes.new("KuroMesh")
    obj = bpy.data.objects.new("KuroMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for mname, col in [
        ("Kuro_InkDark", (0.14, 0.14, 0.16, 1.0)),
        ("Kuro_InkBlack", (0.06, 0.06, 0.07, 1.0)),
        ("Kuro_Crimson", (0.85, 0.09, 0.17, 1.0)),
        ("Kuro_Blade", (0.94, 0.92, 0.88, 1.0)),
    ]:
        obj.data.materials.append(make_mat(mname, col))

    vg_map = {}
    for idx, (bname, _, _, _) in enumerate(bones):
        obj.vertex_groups.new(name=bname)
        vg_map[bname] = idx

    bm = bmesh.new()
    dlayer = bm.verts.layers.deform.new()

    # Legs
    add_swept_tube_to_bm(bm, [(-0.14, 0, 0.70), (-0.14, -0.02, 0.40), (-0.14, 0.02, 0.08)], [0.11, 0.09, 0.07], 8, 1, vg_map["LegL"], dlayer)
    add_swept_tube_to_bm(bm, [(0.14, 0, 0.70), (0.14, -0.02, 0.40), (0.14, 0.02, 0.08)], [0.11, 0.09, 0.07], 8, 1, vg_map["LegR"], dlayer)

    # Pleated Hakama & Haori
    add_lathe_to_bm(bm, [(0.42, 0.16), (0.38, 0.44), (0.28, 0.68), (0.21, 0.84)], 20, 0, vg_map["Pelvis"], dlayer, 10, 0.065)
    add_lathe_to_bm(bm, [(0.23, 0.78), (0.26, 0.96), (0.29, 1.18), (0.24, 1.34), (0.13, 1.40)], 16, 0, vg_map["Spine"], dlayer, 4, 0.03)
    add_lathe_to_bm(bm, [(0.24, 0.78), (0.26, 0.86), (0.24, 0.92)], 14, 2, vg_map["Spine"], dlayer)

    # Shoulders & Left sleeve
    add_swept_tube_to_bm(bm, [(-0.34, 0, 1.28), (-0.18, 0, 1.34), (0, 0, 1.35), (0.18, 0, 1.34), (0.34, 0, 1.28)], [0.10, 0.13, 0.14, 0.13, 0.10], 8, 1, vg_map["Spine"], dlayer)
    add_swept_tube_to_bm(bm, [(-0.30, 0, 1.28), (-0.38, -0.06, 1.06), (-0.40, -0.14, 0.84)], [0.10, 0.12, 0.07], 8, 0, vg_map["ArmL"], dlayer)

    # Head & curved Kasa hat
    add_lathe_to_bm(bm, [(0.09, 1.38), (0.15, 1.46), (0.17, 1.56), (0.14, 1.65), (0.01, 1.68)], 14, 1, vg_map["Head"], dlayer)
    add_lathe_to_bm(bm, [(0.68, 1.56), (0.56, 1.64), (0.38, 1.72), (0.18, 1.79), (0.05, 1.85), (0.01, 1.87)], 22, 1, vg_map["Head"], dlayer, offset=(0, -0.02, 0), tilt_x=5.0)

    # Scabbard (Saya)
    add_swept_tube_to_bm(bm, [(-0.32, 0.45, 0.76), (-0.32, 0.12, 0.86), (-0.32, -0.38, 0.98)], [0.032, 0.036, 0.032], 6, 1, vg_map["Pelvis"], dlayer)

    # Right arm + Katana
    add_swept_tube_to_bm(bm, [(0.30, 0, 1.28), (0.33, -0.05, 1.15), (0.32, -0.12, 1.12)], [0.095, 0.09, 0.065], 8, 0, vg_map["ArmR"], dlayer)
    add_swept_tube_to_bm(bm, [(0.32, -0.04, 1.12), (0.32, -0.34, 1.12)], [0.03, 0.03], 8, 1, vg_map["WeaponR"], dlayer)
    add_swept_tube_to_bm(bm, [(0.32, -0.34, 1.12), (0.32, -0.37, 1.12)], [0.095, 0.095], 12, 2, vg_map["WeaponR"], dlayer)
    add_curved_blade_to_bm(bm, (0.32, -0.37, 1.12), 1.24, 0.075, 0.10, 3, vg_map["WeaponR"], dlayer)

    # Flowing 3-bone Crimson Scarf
    add_swept_tube_to_bm(
        bm,
        [(0.0, 0.14, 1.34), (0.0, 0.38, 1.20), (0.0, 0.70, 1.00), (0.0, 1.05, 0.84)],
        [0.12, 0.10, 0.075, 0.03],
        6, 2,
        [vg_map["Scarf1"], vg_map["Scarf1"], vg_map["Scarf2"], vg_map["Scarf3"]],
        dlayer, flat_x=1.8
    )

    bm.to_mesh(mesh)
    bm.free()

    # Animations (24 fps)
    add_action(arm, "Idle", [
        (1, {"Spine": (3, 0, 0), "ArmR": (-10, 0, -18), "Scarf1": (4, 0, 4), "Scarf2": (-6, 0, -5)}, {"Pelvis": (0, 0, 0)}),
        (16, {"Spine": (6, 0, 0), "ArmR": (-13, 0, -16), "Scarf1": (-6, 0, -6), "Scarf2": (8, 0, 7)}, {"Pelvis": (0, 0, -0.02)}),
        (32, {"Spine": (3, 0, 0), "ArmR": (-10, 0, -18), "Scarf1": (4, 0, 4), "Scarf2": (-6, 0, -5)}, {"Pelvis": (0, 0, 0)}),
    ])
    add_action(arm, "Run", [
        (1, {"Spine": (18, 0, 0), "LegL": (34, 0, 0), "LegR": (-34, 0, 0), "ArmL": (-26, 0, 0), "ArmR": (-22, 0, -28), "Scarf1": (22, 0, 6), "Scarf2": (18, 0, -8)}, {"Pelvis": (0, 0, 0.04)}),
        (9, {"Spine": (20, 0, 0), "LegL": (-34, 0, 0), "LegR": (34, 0, 0), "ArmL": (26, 0, 0), "ArmR": (-18, 0, -24), "Scarf1": (24, 0, -6), "Scarf2": (20, 0, 8)}, {"Pelvis": (0, 0, 0.04)}),
        (17, {"Spine": (18, 0, 0), "LegL": (34, 0, 0), "LegR": (-34, 0, 0), "ArmL": (-26, 0, 0), "ArmR": (-22, 0, -28), "Scarf1": (22, 0, 6), "Scarf2": (18, 0, -8)}, {"Pelvis": (0, 0, 0.04)}),
    ])
    add_action(arm, "Attack1", [
        (1, {"Spine": (14, 0, 28), "ArmR": (-25, 0, 48), "WeaponR": (0, 28, 35)}, {}),
        (6, {"Spine": (18, 0, -36), "ArmR": (-10, 0, -68), "WeaponR": (-10, -20, -45)}, {}),
        (10, {"Spine": (12, 0, -32), "ArmR": (-8, 0, -55)}, {}),
    ])
    add_action(arm, "Attack2", [
        (1, {"Spine": (14, 0, -40), "ArmR": (-10, 0, -72), "WeaponR": (0, 0, -75)}, {}),
        (6, {"Spine": (16, 0, 42), "ArmR": (-8, 0, 74), "WeaponR": (0, 0, 75)}, {}),
        (10, {"Spine": (10, 0, 32), "ArmR": (-8, 0, 58)}, {}),
    ])
    add_action(arm, "Attack3", [
        (1, {"Spine": (26, 0, 0), "ArmR": (-6, 0, 0), "WeaponR": (0, 90, 0), "LegL": (-22, 0, 0), "LegR": (22, 0, 0)}, {"Pelvis": (0, -0.18, -0.05)}),
        (7, {"Spine": (28, 0, 0), "ArmR": (-8, 0, 0), "WeaponR": (0, 90, 0)}, {"Pelvis": (0, -0.25, -0.04)}),
        (12, {"Spine": (14, 0, 0), "ArmR": (-10, 0, -15)}, {"Pelvis": (0, 0, 0)}),
    ])
    add_action(arm, "Parry", [
        (1, {"Spine": (-8, 0, -22), "ArmR": (16, 0, 58), "WeaponR": (0, -48, 52), "ArmL": (18, 0, -25)}, {}),
        (8, {"Spine": (-8, 0, -22), "ArmR": (16, 0, 58), "WeaponR": (0, -48, 52), "ArmL": (18, 0, -25)}, {}),
    ])
    add_action(arm, "Dash", [
        (1, {"Spine": (32, 0, 0), "ArmR": (-20, 0, -40), "Scarf1": (36, 0, 0), "Scarf2": (24, 0, 0)}, {"Pelvis": (0, 0, -0.12)}),
        (8, {"Spine": (32, 0, 0), "ArmR": (-20, 0, -40), "Scarf1": (36, 0, 0), "Scarf2": (24, 0, 0)}, {"Pelvis": (0, 0, -0.12)}),
    ])
    add_action(arm, "Ultimate", [
        (1, {"Spine": (20, 0, 12), "ArmR": (12, 0, -52), "WeaponR": (0, 62, 0), "ArmL": (-14, 0, 18)}, {"Pelvis": (0, 0, -0.08)}),
        (12, {"Spine": (20, 0, 12), "ArmR": (12, 0, -52), "WeaponR": (0, 62, 0), "ArmL": (-14, 0, 18)}, {"Pelvis": (0, 0, -0.08)}),
    ])

    finalize_and_export(arm, obj, out_path)


def build_shogun(out_path):
    clear_scene()
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.30), None),
        ("Pelvis", (0, 0, 0.90), (0, 0, 1.18), "Root"),
        ("Spine", (0, 0, 1.18), (0, 0, 1.88), "Pelvis"),
        ("Head", (0, 0, 1.94), (0, 0, 2.42), "Spine"),
        ("LegL", (-0.24, 0, 0.88), (-0.24, 0, 0.12), "Pelvis"),
        ("LegR", (0.24, 0, 0.88), (0.24, 0, 0.12), "Pelvis"),
        ("ArmL", (-0.58, 0, 1.76), (-0.64, 0, 1.18), "Spine"),
        ("ArmR", (0.58, 0, 1.76), (0.62, 0, 1.24), "Spine"),
        ("WeaponR", (0.60, -0.16, 1.44), (0.60, -1.10, 1.44), "ArmR"),
        ("Cape1", (0, 0.28, 1.85), (0, 0.55, 1.15), "Spine"),
        ("Cape2", (0, 0.55, 1.15), (0, 0.78, 0.35), "Cape1"),
    ]
    arm = create_armature("ShogunRig", bones)

    mesh = bpy.data.meshes.new("ShogunMesh")
    obj = bpy.data.objects.new("ShogunMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for mname, col in [
        ("Shogun_Armor", (0.07, 0.07, 0.08, 1.0)),
        ("Shogun_Plate", (0.22, 0.22, 0.25, 1.0)),
        ("Shogun_Crimson", (0.85, 0.09, 0.17, 1.0)),
        ("Shogun_Blade", (0.90, 0.12, 0.20, 1.0)),
    ]:
        obj.data.materials.append(make_mat(mname, col))

    vg_map = {}
    for idx, (bname, _, _, _) in enumerate(bones):
        obj.vertex_groups.new(name=bname)
        vg_map[bname] = idx

    bm = bmesh.new()
    dlayer = bm.verts.layers.deform.new()

    # Armored legs
    add_swept_tube_to_bm(bm, [(-0.24, 0, 0.86), (-0.24, -0.04, 0.48), (-0.24, 0, 0.10)], [0.18, 0.15, 0.12], 8, 0, vg_map["LegL"], dlayer)
    add_swept_tube_to_bm(bm, [(0.24, 0, 0.86), (0.24, -0.04, 0.48), (0.24, 0, 0.10)], [0.18, 0.15, 0.12], 8, 0, vg_map["LegR"], dlayer)

    # Multi-tiered Oyoroi & pleated hakama
    add_lathe_to_bm(bm, [(0.56, 0.28), (0.46, 0.75), (0.38, 1.05)], 18, 0, vg_map["Pelvis"], dlayer, 8, 0.05)
    add_lathe_to_bm(bm, [(0.38, 1.05), (0.48, 1.48), (0.52, 1.78), (0.28, 1.94), (0.16, 2.02)], 18, 0, vg_map["Spine"], dlayer, 6, 0.03)
    add_lathe_to_bm(bm, [(0.42, 1.02), (0.44, 1.15)], 14, 2, vg_map["Spine"], dlayer)

    # Sode shoulder pauldrons & left arm
    for s in (-1.0, 1.0):
        add_swept_tube_to_bm(bm, [(s * 0.42, 0, 1.88), (s * 0.68, 0, 1.72), (s * 0.76, 0, 1.38)], [0.16, 0.22, 0.18], 6, 1, vg_map["Spine"], dlayer, flat_x=1.4)
    add_swept_tube_to_bm(bm, [(-0.56, 0, 1.74), (-0.64, -0.08, 1.44), (-0.62, -0.18, 1.18)], [0.14, 0.12, 0.09], 8, 1, vg_map["ArmL"], dlayer)

    # Crimson war cape
    add_swept_tube_to_bm(
        bm,
        [(0.0, 0.28, 1.85), (0.0, 0.48, 1.15), (0.0, 0.72, 0.35)],
        [0.36, 0.48, 0.56], 6, 2,
        [vg_map["Cape1"], vg_map["Cape1"], vg_map["Cape2"]],
        dlayer, flat_x=1.6
    )

    # Kabuto helmet & sweeping kuwagata horns
    add_lathe_to_bm(bm, [(0.14, 1.96), (0.24, 2.12), (0.18, 2.26), (0.02, 2.30)], 14, 0, vg_map["Head"], dlayer)
    add_lathe_to_bm(bm, [(0.46, 2.04), (0.36, 2.16), (0.27, 2.30), (0.14, 2.40), (0.02, 2.44)], 18, 0, vg_map["Head"], dlayer)
    for s in (-1.0, 1.0):
        add_swept_tube_to_bm(bm, [(0.0, -0.25, 2.30), (s * 0.36, -0.26, 2.48), (s * 0.62, -0.20, 2.86)], [0.055, 0.045, 0.012], 6, 2, vg_map["Head"], dlayer)

    # Right arm + Great Odachi
    add_swept_tube_to_bm(bm, [(0.56, 0, 1.74), (0.60, -0.10, 1.54), (0.60, -0.16, 1.44)], [0.14, 0.12, 0.09], 8, 1, vg_map["ArmR"], dlayer)
    add_swept_tube_to_bm(bm, [(0.60, -0.06, 1.44), (0.60, -0.44, 1.44)], [0.04, 0.04], 8, 0, vg_map["WeaponR"], dlayer)
    add_curved_blade_to_bm(bm, (0.60, -0.44, 1.44), 2.25, 0.11, 0.22, 3, vg_map["WeaponR"], dlayer)

    bm.to_mesh(mesh)
    bm.free()

    add_action(arm, "Idle", [
        (1, {"Spine": (4, 0, 0), "ArmR": (-14, 0, -24)}, {"Pelvis": (0, 0, 0)}),
        (18, {"Spine": (7, 0, 0), "ArmR": (-18, 0, -20)}, {"Pelvis": (0, 0, -0.03)}),
        (36, {"Spine": (4, 0, 0), "ArmR": (-14, 0, -24)}, {"Pelvis": (0, 0, 0)}),
    ])
    add_action(arm, "Walk", [
        (1, {"Spine": (10, 0, 0), "LegL": (24, 0, 0), "LegR": (-24, 0, 0), "ArmR": (-16, 0, -26), "Cape1": (12, 0, 0)}, {"Pelvis": (0, 0, 0.05)}),
        (12, {"Spine": (10, 0, 0), "LegL": (-24, 0, 0), "LegR": (24, 0, 0), "ArmR": (-16, 0, -26), "Cape1": (16, 0, 0)}, {"Pelvis": (0, 0, 0.05)}),
        (24, {"Spine": (10, 0, 0), "LegL": (24, 0, 0), "LegR": (-24, 0, 0), "ArmR": (-16, 0, -26), "Cape1": (12, 0, 0)}, {"Pelvis": (0, 0, 0.05)}),
    ])
    add_action(arm, "Windup", [
        (1, {"Spine": (-12, 0, 32), "ArmR": (24, 0, 62), "WeaponR": (0, 20, 45)}, {}),
        (12, {"Spine": (-16, 0, 38), "ArmR": (28, 0, 70), "WeaponR": (0, 20, 45)}, {}),
    ])
    add_action(arm, "Slash1", [
        (1, {"Spine": (18, 0, 36), "ArmR": (10, 0, 65)}, {}),
        (7, {"Spine": (22, 0, -42), "ArmR": (-10, 0, -78), "WeaponR": (0, 0, -45)}, {}),
    ])
    add_action(arm, "Slash2", [
        (1, {"Spine": (20, 0, -42), "ArmR": (-10, 0, -78)}, {}),
        (7, {"Spine": (22, 0, 42), "ArmR": (-8, 0, 78), "WeaponR": (0, 0, 45)}, {}),
    ])
    add_action(arm, "Cast", [
        (1, {"Spine": (-14, 0, 0), "ArmR": (34, 0, 0), "ArmL": (34, 0, 0), "Cape1": (24, 0, 0)}, {}),
        (14, {"Spine": (16, 0, 0), "ArmR": (-24, 0, -30), "ArmL": (-24, 0, 30)}, {}),
    ])
    add_action(arm, "Stunned", [
        (1, {"Spine": (26, 0, -10), "Head": (18, 0, 0), "ArmR": (-28, 0, 12)}, {"Pelvis": (0, 0, -0.08)}),
        (16, {"Spine": (22, 0, 10), "Head": (18, 0, 0), "ArmR": (-28, 0, 12)}, {"Pelvis": (0, 0, -0.08)}),
        (32, {"Spine": (26, 0, -10), "Head": (18, 0, 0), "ArmR": (-28, 0, 12)}, {"Pelvis": (0, 0, -0.08)}),
    ])

    finalize_and_export(arm, obj, out_path)


if __name__ == "__main__":
    base = r"d:\Programacion\Juegos\KamiInk\assets\models"
    build_kuro(os.path.join(base, "kuro.glb"))
    build_shogun(os.path.join(base, "shogun.glb"))
    print("Exported kuro.glb and shogun.glb successfully.")
