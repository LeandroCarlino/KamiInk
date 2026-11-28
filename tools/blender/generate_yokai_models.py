import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Euler

sys.path.insert(0, os.path.dirname(__file__))
import generate_kami_models as gkm


def clean_all():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)
    for a in list(bpy.data.armatures):
        if a.users == 0:
            bpy.data.armatures.remove(a)


def build_ashigaru(out_path):
    clean_all()
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.22), None),
        ("Pelvis", (0, 0, 0.56), (0, 0, 0.78), "Root"),
        ("Spine", (0, 0, 0.78), (0, 0, 1.25), "Pelvis"),
        ("Head", (0, 0, 1.32), (0, 0, 1.68), "Spine"),
        ("LegL", (-0.13, 0, 0.54), (-0.13, 0, 0.08), "Pelvis"),
        ("LegR", (0.13, 0, 0.54), (0.13, 0, 0.08), "Pelvis"),
        ("ArmR", (0.28, 0, 1.15), (0.28, -0.25, 1.05), "Spine"),
        ("SpearR", (0.28, -0.25, 1.05), (0.28, -1.25, 1.05), "ArmR"),
    ]
    arm = gkm.create_armature("AshigaruRig", bones)
    mesh = bpy.data.meshes.new("AshigaruMesh")
    obj = bpy.data.objects.new("AshigaruMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for mn, col in [
        ("Yokai_Body", (0.16, 0.16, 0.18, 1.0)),
        ("Yokai_Black", (0.06, 0.06, 0.07, 1.0)),
        ("Yokai_Crimson", (0.85, 0.09, 0.17, 1.0)),
    ]:
        obj.data.materials.append(gkm.make_mat(mn, col))

    vg = {b[0]: i for i, b in enumerate(bones)}
    for bname in vg:
        obj.vertex_groups.new(name=bname)

    bm = bmesh.new()
    dl = bm.verts.layers.deform.new()

    gkm.add_swept_tube_to_bm(bm, [(-0.13, 0, 0.54), (-0.13, -0.02, 0.30), (-0.13, 0.02, 0.06)], [0.095, 0.08, 0.065], 7, 1, vg["LegL"], dl)
    gkm.add_swept_tube_to_bm(bm, [(0.13, 0, 0.54), (0.13, -0.02, 0.30), (0.13, 0.02, 0.06)], [0.095, 0.08, 0.065], 7, 1, vg["LegR"], dl)
    gkm.add_lathe_to_bm(bm, [(0.32, 0.48), (0.24, 0.72), (0.22, 0.85), (0.27, 1.15), (0.22, 1.28), (0.11, 1.35)], 14, 0, vg["Spine"], dl, 6, 0.04)
    gkm.add_lathe_to_bm(bm, [(0.11, 1.32), (0.16, 1.44), (0.12, 1.56), (0.01, 1.60)], 12, 1, vg["Head"], dl)
    gkm.add_lathe_to_bm(bm, [(0.56, 1.50), (0.42, 1.56), (0.22, 1.63), (0.02, 1.70)], 18, 1, vg["Head"], dl)
    gkm.add_swept_tube_to_bm(bm, [(0.28, 0.55, 1.05), (0.28, -0.60, 1.05), (0.28, -1.75, 1.05)], [0.03, 0.03, 0.028], 8, 1, vg["SpearR"], dl)
    gkm.add_swept_tube_to_bm(bm, [(0.28, -1.75, 1.05), (0.28, -1.96, 1.05), (0.28, -2.28, 1.05)], [0.05, 0.06, 0.008], 6, 2, vg["SpearR"], dl)

    bm.to_mesh(mesh)
    bm.free()

    gkm.add_action(arm, "Idle", [
        (1, {"Spine": (4, 0, 0), "ArmR": (-8, 0, 0)}, {}),
        (16, {"Spine": (8, 0, 0), "ArmR": (-12, 0, 0)}, {}),
        (32, {"Spine": (4, 0, 0), "ArmR": (-8, 0, 0)}, {}),
    ])
    gkm.add_action(arm, "Run", [
        (1, {"Spine": (18, 0, 0), "LegL": (32, 0, 0), "LegR": (-32, 0, 0), "ArmR": (10, 0, 0)}, {"Pelvis": (0, 0, 0.04)}),
        (9, {"Spine": (18, 0, 0), "LegL": (-32, 0, 0), "LegR": (32, 0, 0), "ArmR": (-10, 0, 0)}, {"Pelvis": (0, 0, 0.04)}),
        (17, {"Spine": (18, 0, 0), "LegL": (32, 0, 0), "LegR": (-32, 0, 0), "ArmR": (10, 0, 0)}, {"Pelvis": (0, 0, 0.04)}),
    ])
    gkm.add_action(arm, "Windup", [
        (1, {"Spine": (-10, 0, 14), "ArmR": (12, 0, 0)}, {"SpearR": (0, 0.45, 0)}),
        (10, {"Spine": (-14, 0, 18), "ArmR": (16, 0, 0)}, {"SpearR": (0, 0.55, 0)}),
    ])
    gkm.add_action(arm, "Lunge", [
        (1, {"Spine": (26, 0, -10), "ArmR": (-14, 0, 0)}, {"SpearR": (0, -0.65, 0)}),
        (8, {"Spine": (24, 0, -10), "ArmR": (-10, 0, 0)}, {"SpearR": (0, -0.55, 0)}),
    ])
    gkm.add_action(arm, "Stunned", [
        (1, {"Spine": (24, 0, -8), "Head": (20, 0, 0)}, {"Pelvis": (0, 0, -0.08)}),
        (16, {"Spine": (20, 0, 8), "Head": (20, 0, 0)}, {"Pelvis": (0, 0, -0.08)}),
        (32, {"Spine": (24, 0, -8), "Head": (20, 0, 0)}, {"Pelvis": (0, 0, -0.08)}),
    ])
    gkm.finalize_and_export(arm, obj, out_path)


def build_archer(out_path):
    clean_all()
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.20), None),
        ("Pelvis", (0, 0, 0.52), (0, 0, 0.78), "Root"),
        ("Spine", (0, 0, 0.78), (0, 0, 1.28), "Pelvis"),
        ("Head", (0, 0, 1.32), (0, 0, 1.72), "Spine"),
        ("BowL", (-0.30, -0.25, 1.05), (-0.30, -0.45, 1.45), "Spine"),
    ]
    arm = gkm.create_armature("ArcherRig", bones)
    mesh = bpy.data.meshes.new("ArcherMesh")
    obj = bpy.data.objects.new("ArcherMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for mn, col in [
        ("Yokai_Body", (0.16, 0.16, 0.18, 1.0)),
        ("Yokai_Black", (0.06, 0.06, 0.07, 1.0)),
        ("Yokai_Paper", (0.24, 0.24, 0.27, 1.0)),
        ("Yokai_Crimson", (0.85, 0.09, 0.17, 1.0)),
    ]:
        obj.data.materials.append(gkm.make_mat(mn, col))

    vg = {b[0]: i for i, b in enumerate(bones)}
    for bname in vg:
        obj.vertex_groups.new(name=bname)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.new()

    gkm.add_lathe_to_bm(bm, [(0.36, 0.08), (0.30, 0.55), (0.24, 1.05), (0.22, 1.24), (0.11, 1.34)], 16, 0, vg["Spine"], dl, 8, 0.045)
    gkm.add_lathe_to_bm(bm, [(0.20, 1.32), (0.19, 1.46), (0.14, 1.62), (0.02, 1.76)], 6, 2, vg["Head"], dl, offset=(0, 0.04, 0), tilt_x=-12.0)
    gkm.add_swept_tube_to_bm(bm, [(0.15, 0.22, 0.90), (0.15, 0.22, 1.42)], [0.07, 0.09], 8, 1, vg["Spine"], dl)
    gkm.add_swept_tube_to_bm(
        bm,
        [(-0.30, -0.03, 0.28), (-0.30, -0.37, 0.70), (-0.30, -0.45, 1.10), (-0.30, -0.33, 1.60), (-0.30, 0.01, 2.00)],
        [0.022, 0.036, 0.042, 0.036, 0.020], 8, 1, vg["BowL"], dl
    )
    gkm.add_swept_tube_to_bm(bm, [(-0.30, -0.03, 1.05), (-0.30, -0.68, 1.05)], [0.018, 0.018], 6, 3, vg["BowL"], dl)

    bm.to_mesh(mesh)
    bm.free()

    gkm.add_action(arm, "Idle", [
        (1, {"Spine": (2, 0, 0), "BowL": (0, 0, 0)}, {"Pelvis": (0, 0, 0)}),
        (16, {"Spine": (5, 0, 0), "BowL": (4, 0, 0)}, {"Pelvis": (0, 0, 0.03)}),
        (32, {"Spine": (2, 0, 0), "BowL": (0, 0, 0)}, {"Pelvis": (0, 0, 0)}),
    ])
    gkm.add_action(arm, "Walk", [
        (1, {"Spine": (10, 0, 4)}, {"Pelvis": (0, 0, 0.05)}),
        (10, {"Spine": (10, 0, -4)}, {"Pelvis": (0, 0, 0.0)}),
        (18, {"Spine": (10, 0, 4)}, {"Pelvis": (0, 0, 0.05)}),
    ])
    gkm.add_action(arm, "Aim", [
        (1, {"Spine": (-4, 0, -18), "BowL": (0, 10, -12)}, {}),
        (10, {"Spine": (-6, 0, -22), "BowL": (0, 12, -16)}, {}),
    ])
    gkm.add_action(arm, "Stunned", [
        (1, {"Spine": (24, 0, 0), "Head": (18, 0, 0)}, {"Pelvis": (0, 0, -0.08)}),
        (16, {"Spine": (20, 0, 6), "Head": (18, 0, 0)}, {"Pelvis": (0, 0, -0.08)}),
        (32, {"Spine": (24, 0, 0), "Head": (18, 0, 0)}, {"Pelvis": (0, 0, -0.08)}),
    ])
    gkm.finalize_and_export(arm, obj, out_path)


def build_oni(out_path):
    clean_all()
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.25), None),
        ("Pelvis", (0, 0, 0.72), (0, 0, 1.05), "Root"),
        ("Spine", (0, 0, 1.05), (0, 0, 1.80), "Pelvis"),
        ("Head", (0, 0, 1.88), (0, 0, 2.38), "Spine"),
        ("LegL", (-0.30, 0, 0.72), (-0.30, 0, 0.10), "Pelvis"),
        ("LegR", (0.30, 0, 0.72), (0.30, 0, 0.10), "Pelvis"),
        ("ArmL", (-0.68, 0, 1.62), (-0.74, -0.15, 0.85), "Spine"),
        ("ClubR", (0.75, 0, 1.56), (0.75, -0.55, 2.65), "Spine"),
    ]
    arm = gkm.create_armature("OniRig", bones)
    mesh = bpy.data.meshes.new("OniMesh")
    obj = bpy.data.objects.new("OniMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for mn, col in [
        ("Yokai_Body", (0.15, 0.15, 0.17, 1.0)),
        ("Yokai_Black", (0.06, 0.06, 0.07, 1.0)),
        ("Yokai_Charcoal", (0.24, 0.24, 0.27, 1.0)),
        ("Yokai_Crimson", (0.85, 0.09, 0.17, 1.0)),
    ]:
        obj.data.materials.append(gkm.make_mat(mn, col))

    vg = {b[0]: i for i, b in enumerate(bones)}
    for bname in vg:
        obj.vertex_groups.new(name=bname)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.new()

    gkm.add_swept_tube_to_bm(bm, [(-0.30, 0, 0.72), (-0.30, -0.04, 0.38), (-0.30, 0.02, 0.08)], [0.22, 0.18, 0.15], 8, 2, vg["LegL"], dl)
    gkm.add_swept_tube_to_bm(bm, [(0.30, 0, 0.72), (0.30, -0.04, 0.38), (0.30, 0.02, 0.08)], [0.22, 0.18, 0.15], 8, 2, vg["LegR"], dl)
    gkm.add_lathe_to_bm(bm, [(0.56, 0.56), (0.46, 0.85), (0.58, 1.32), (0.66, 1.65), (0.44, 1.88), (0.18, 1.96)], 16, 0, vg["Spine"], dl, 5, 0.05)
    gkm.add_lathe_to_bm(bm, [(0.52, 0.82), (0.54, 0.96)], 14, 3, vg["Spine"], dl)
    gkm.add_swept_tube_to_bm(bm, [(-0.68, 0, 1.60), (-0.78, -0.08, 1.20), (-0.82, -0.22, 0.82)], [0.20, 0.16, 0.14], 8, 2, vg["ArmL"], dl)
    gkm.add_lathe_to_bm(bm, [(0.16, 1.86), (0.32, 2.04), (0.28, 2.24), (0.04, 2.34)], 14, 1, vg["Head"], dl)
    for s in (-1.0, 1.0):
        gkm.add_swept_tube_to_bm(bm, [(s * 0.14, -0.08, 2.24), (s * 0.26, -0.14, 2.48), (s * 0.22, -0.04, 2.74)], [0.085, 0.055, 0.015], 7, 3, vg["Head"], dl)
    gkm.add_lathe_to_bm(
        bm,
        [(0.07, 1.56), (0.09, 2.05), (0.22, 2.85), (0.26, 3.45), (0.18, 3.68), (0.01, 3.74)],
        10, 1, vg["ClubR"], dl, 8, 0.14, offset=(0.75, -0.15, 0), tilt_x=24.0
    )

    bm.to_mesh(mesh)
    bm.free()

    gkm.add_action(arm, "Idle", [
        (1, {"Spine": (6, 0, 0), "ClubR": (0, 0, 0)}, {}),
        (18, {"Spine": (10, 0, 0), "ClubR": (-6, 0, 0)}, {"Pelvis": (0, 0, -0.04)}),
        (36, {"Spine": (6, 0, 0), "ClubR": (0, 0, 0)}, {}),
    ])
    gkm.add_action(arm, "Walk", [
        (1, {"Spine": (10, 0, 4), "LegL": (24, 0, 0), "LegR": (-24, 0, 0)}, {"Pelvis": (0, 0, 0.06)}),
        (14, {"Spine": (10, 0, -4), "LegL": (-24, 0, 0), "LegR": (24, 0, 0)}, {"Pelvis": (0, 0, 0.06)}),
        (28, {"Spine": (10, 0, 4), "LegL": (24, 0, 0), "LegR": (-24, 0, 0)}, {"Pelvis": (0, 0, 0.06)}),
    ])
    gkm.add_action(arm, "Windup", [
        (1, {"Spine": (-16, 0, 0), "ClubR": (-38, 0, 0)}, {}),
        (14, {"Spine": (-24, 0, 0), "ClubR": (-56, 0, 0)}, {}),
    ])
    gkm.add_action(arm, "Slam", [
        (1, {"Spine": (24, 0, 0), "ClubR": (62, 0, 0)}, {}),
        (8, {"Spine": (28, 0, 0), "ClubR": (72, 0, 0)}, {"Pelvis": (0, 0, -0.12)}),
    ])
    gkm.add_action(arm, "Stunned", [
        (1, {"Spine": (26, 0, -8), "Head": (20, 0, 0)}, {"Pelvis": (0, 0, -0.10)}),
        (16, {"Spine": (22, 0, 8), "Head": (20, 0, 0)}, {"Pelvis": (0, 0, -0.10)}),
        (32, {"Spine": (26, 0, -8), "Head": (20, 0, 0)}, {"Pelvis": (0, 0, -0.10)}),
    ])
    gkm.finalize_and_export(arm, obj, out_path)


def build_kitsune(out_path):
    clean_all()
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.20), None),
        ("Pelvis", (0, 0, 0.55), (0, 0, 0.90), "Root"),
        ("Spine", (0, 0, 0.90), (0, 0, 1.42), "Pelvis"),
        ("Head", (0, 0, 1.46), (0, 0, 1.82), "Spine"),
        ("Tails", (0, 0.22, 0.52), (0, 0.85, 1.15), "Pelvis"),
    ]
    arm = gkm.create_armature("KitsuneRig", bones)
    mesh = bpy.data.meshes.new("KitsuneMesh")
    obj = bpy.data.objects.new("KitsuneMesh", mesh)
    bpy.context.collection.objects.link(obj)
    for mn, col in [
        ("Yokai_Body", (0.16, 0.16, 0.18, 1.0)),
        ("Yokai_Black", (0.06, 0.06, 0.07, 1.0)),
        ("Yokai_Mask", (0.94, 0.92, 0.88, 1.0)),
        ("Yokai_Crimson", (0.85, 0.09, 0.17, 1.0)),
    ]:
        obj.data.materials.append(gkm.make_mat(mn, col))

    vg = {b[0]: i for i, b in enumerate(bones)}
    for bname in vg:
        obj.vertex_groups.new(name=bname)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.new()

    gkm.add_lathe_to_bm(bm, [(0.42, 0.14), (0.32, 0.55), (0.20, 1.05), (0.24, 1.32), (0.11, 1.44)], 16, 0, vg["Spine"], dl, 6, 0.05)
    gkm.add_lathe_to_bm(bm, [(0.22, 0.94), (0.24, 1.06)], 14, 3, vg["Spine"], dl)
    gkm.add_swept_tube_to_bm(bm, [(0, 0.06, 1.56), (0, -0.10, 1.54), (0, -0.27, 1.48)], [0.16, 0.14, 0.03], 8, 2, vg["Head"], dl)
    for s in (-1.0, 1.0):
        gkm.add_swept_tube_to_bm(bm, [(s * 0.09, 0.0, 1.62), (s * 0.15, 0.04, 1.82), (s * 0.19, 0.10, 1.96)], [0.07, 0.045, 0.012], 6, 1, vg["Head"], dl)
    for i in (-1, 0, 1):
        ox = i * 0.14
        gkm.add_swept_tube_to_bm(
            bm,
            [(ox, 0.22, 0.52), (ox * 1.4, 0.58, 0.68), (ox * 2.1, 0.92, 1.02), (ox * 2.4, 1.08, 1.38)],
            [0.07, 0.12, 0.13, 0.04], 8, 1, vg["Tails"], dl
        )

    bm.to_mesh(mesh)
    bm.free()

    gkm.add_action(arm, "Float", [
        (1, {"Spine": (4, 0, 0), "Tails": (0, 0, 8)}, {"Pelvis": (0, 0, 0.06)}),
        (16, {"Spine": (8, 0, 0), "Tails": (6, 0, -8)}, {"Pelvis": (0, 0, 0.18)}),
        (32, {"Spine": (4, 0, 0), "Tails": (0, 0, 8)}, {"Pelvis": (0, 0, 0.06)}),
    ])
    gkm.add_action(arm, "Cast", [
        (1, {"Spine": (-10, 0, 0), "Tails": (18, 0, 0)}, {"Pelvis": (0, 0, 0.14)}),
        (10, {"Spine": (18, 0, 0), "Tails": (-12, 0, 0)}, {"Pelvis": (0, 0, 0.10)}),
    ])
    gkm.add_action(arm, "Stunned", [
        (1, {"Spine": (24, 0, -10), "Head": (18, 0, 0)}, {"Pelvis": (0, 0, -0.05)}),
        (16, {"Spine": (20, 0, 10), "Head": (18, 0, 0)}, {"Pelvis": (0, 0, -0.05)}),
        (32, {"Spine": (24, 0, -10), "Head": (18, 0, 0)}, {"Pelvis": (0, 0, -0.05)}),
    ])
    gkm.finalize_and_export(arm, obj, out_path)


if __name__ == "__main__":
    base = r"d:\Programacion\Juegos\KamiInk\assets\models"
    build_ashigaru(os.path.join(base, "ashigaru.glb"))
    build_archer(os.path.join(base, "archer.glb"))
    build_oni(os.path.join(base, "oni.glb"))
    build_kitsune(os.path.join(base, "kitsune.glb"))
    print("Exported all 4 Yokai GLBs successfully.")
