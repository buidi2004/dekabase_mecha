#!/usr/bin/env python3
"""Render Cycles GPU (GTX 1650) multi-angle QA images directly from the live Blender scene
and assemble a high-res labeled turnaround & side-by-side TV-suit comparison sheet!

Run live via:
    python3 tools/blender_bridge.py exec --file tools/blender_render_qa.py
"""

import os
import bpy

ROOT = "/home/buidi/Documents/dekabase_mecha"
RENDER_DIR = os.path.join(ROOT, "renders")
os.makedirs(RENDER_DIR, exist_ok=True)


def setup_compositor_glare(scene):
    """Add subtle cinematic Tokusatsu optical bloom/glare on glowing Patolamps, Gold Grid, and Green Knees."""
    scene.use_nodes = True
    nt = scene.node_tree
    nt.nodes.clear()
    rl = nt.nodes.new("CompositorNodeRLayers")
    rl.location = (-200, 0)
    glare = nt.nodes.new("CompositorNodeGlare")
    glare.location = (120, 0)
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    glare.threshold = 2.15
    glare.size = 6
    glare.mix = -0.68
    comp = nt.nodes.new("CompositorNodeComposite")
    comp.location = (420, 0)
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_angles():
    import subprocess
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    free_mib = 0
    try:
        out = subprocess.check_output(["nvidia-smi", "--query-gpu=memory.free", "--format=csv,noheader,nounits"], text=True).strip()
        free_mib = int(out.splitlines()[0].strip())
    except Exception:
        free_mib = 0
    cp = bpy.context.preferences.addons["cycles"].preferences
    if free_mib >= 1200:
        cp.compute_device_type = "CUDA"
        cp.get_devices()
        for d in cp.devices:
            d.use = (d.type == "CUDA")
        scene.cycles.device = "GPU"
        scene.cycles.samples = 40
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 16
        scene.cycles.max_bounces = 4
        scene.cycles.diffuse_bounces = 2
        scene.cycles.glossy_bounces = 2
        scene.cycles.transmission_bounces = 4
        if hasattr(scene.render, "compositor_device"):
            scene.render.compositor_device = "CPU"
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    setup_compositor_glare(scene)

    # Frame 3D viewport nicely to Hero camera too
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            for space in area.spaces:
                if space.type == "VIEW_3D":
                    space.region_3d.view_perspective = "CAMERA"

    shots = [
        ("Cam_Front",        "qa_01_front.png",        768,  960),
        ("Cam_Left",         "qa_02_left_side.png",    768,  960),
        ("Cam_Back",         "qa_03_back.png",         768,  960),
        ("Cam_Hero34",       "qa_04_hero_34.png",      960, 1080),
        ("Cam_HeadCloseup",  "qa_05_head_closeup.png", 900,  760),
        ("Cam_LowAngleFilm", "qa_06_low_angle_film.png", 1080, 1080),
    ]
    for cam_name, fname, w, h in shots:
        cam = bpy.data.objects.get(cam_name)
        if cam is None:
            print(f"MISSING_CAM: {cam_name}")
            continue
        scene.camera = cam
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        out_p = os.path.join(RENDER_DIR, fname)
        scene.render.filepath = out_p
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError as e:
            if "CUDA" in str(e) or "memory" in str(e).lower():
                print("CUDA_OOM_FALLBACK_TO_CPU_OIDN:", e)
                scene.cycles.device = "CPU"
                scene.cycles.samples = 28
                scene.cycles.denoiser = "OPENIMAGEDENOISE"
                bpy.ops.render.render(write_still=True)
            else:
                raise
        print(f"RENDERED: {fname} ({w}x{h})")

    # Restore hero camera
    if "Cam_Hero34" in bpy.data.objects:
        scene.camera = bpy.data.objects["Cam_Hero34"]
    print("QA_RENDERS_COMPLETE")


if __name__ == "__main__":
    render_angles()
