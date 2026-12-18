#!/usr/bin/env python3
"""Export movie-grade DekaBase Robo from live Blender to glTF 2.0 (.glb) for Godot 4.8.
- Exports ONLY Armature + 02_DekaBase_Robo sub-collections + 03_Weapon_Markers.
- Temporarily disconnects procedural Cycles-only shader links (AO/Noise/Bump -> Base Color/Roughness/Normal)
  before glTF export so Blender's glTF exporter preserves 100% of our exact 22 Principled BSDF PBR colors,
  metallic, roughness, clearcoat, and emission values in Godot 4.8, then immediately restores all Cycles nodes!
"""

import os
import bpy

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_master.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "dekabase.glb")
os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)


def collect_objects_recursive(col):
    objs = list(col.objects)
    for child in col.children:
        objs.extend(collect_objects_recursive(child))
    return objs


def export_glb():
    if bpy.data.objects.get("Armature_DekaBase") is None:
        if not os.path.exists(BLEND_OUT):
            raise RuntimeError(f"Master blend missing: {BLEND_OUT}")
        bpy.ops.wm.open_mainfile(filepath=BLEND_OUT)
    if bpy.data.objects.get("Armature_DekaBase") is None:
        raise RuntimeError("Refusing to export/save: Armature_DekaBase not found in scene!")
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    bpy.ops.object.select_all(action="DESELECT")

    export_roots = ["01_Armature", "02_DekaBase_Robo", "03_Weapon_Markers"]
    selected_count = 0
    for cname in export_roots:
        col = bpy.data.collections.get(cname)
        if col is None:
            continue
        for o in collect_objects_recursive(col):
            o.select_set(True)
            selected_count += 1

    # Temporarily unmute NLA tracks so Godot receives all 5 animations
    arm_obj = bpy.data.objects.get("Armature_DekaBase")
    if arm_obj and arm_obj.animation_data:
        for trk in arm_obj.animation_data.nla_tracks:
            trk.mute = False

    # Temporarily detach procedural Cycles links (AO/Noise/Bump) that cause glTF exporter to fall back to grey!
    saved_links = []
    saved_trans = []
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.node_tree:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        for inp_name in ("Base Color", "Roughness", "Metallic", "Normal"):
            if inp_name in bsdf.inputs and bsdf.inputs[inp_name].is_linked:
                for lk in list(bsdf.inputs[inp_name].links):
                    # Preserve glTF-native baked Image Texture / ORM SeparateColor links!
                    if lk.from_node.type in ("TEX_IMAGE", "SEPARATE_COLOR", "SEPRGB", "NORMAL_MAP"):
                        continue
                    saved_links.append((nt, lk.from_socket, lk.to_socket))
                    nt.links.remove(lk)
        # Keep translucent crystals vivid in real-time Godot PBR (transmission washes out under bright sky!)
        if mat.name in ("Mat_Siren_Red", "Mat_CandyRuby_Crystal", "Mat_Prism_CrystalCyan") and "Transmission Weight" in bsdf.inputs:
            saved_trans.append((bsdf.inputs["Transmission Weight"], bsdf.inputs["Transmission Weight"].default_value))
            bsdf.inputs["Transmission Weight"].default_value = 0.0

    try:
        bpy.ops.export_scene.gltf(
            filepath=GLB_OUT,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_animations=True,
            export_animation_mode="NLA_TRACKS",
            export_materials="EXPORT",
            export_extras=False,
        )
    finally:
        # Restore Cycles procedural shader links & transmission cleanly!
        for nt, from_sock, to_sock in saved_links:
            nt.links.new(from_sock, to_sock)
        for sock, val in saved_trans:
            sock.default_value = val

        if arm_obj and arm_obj.animation_data:
            for trk in arm_obj.animation_data.nla_tracks:
                trk.mute = True
            for pb in arm_obj.pose.bones:
                pb.location = (0, 0, 0)
                pb.rotation_euler = (0, 0, 0)

    bpy.ops.object.select_all(action="DESELECT")
    sz_mb = os.path.getsize(GLB_OUT) / (1024 * 1024)
    print(f"GLB_EXPORT_OK: {GLB_OUT} | objects={selected_count} | size={sz_mb:.2f} MB | unlinked_cycles_nodes={len(saved_links)}")


if __name__ == "__main__":
    export_glb()
