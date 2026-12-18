#!/usr/bin/env python3
"""Render 10-Angle Cycles GPU QA views of DekaBase Crawler (Day Patrol + Night Alert)
AND compose 6-pair Real 1080p/DX/Uploaded-GLB vs 3D Compare Plate + 10-Angle Sheet!

Run:
    blender --background blender/dekabase_crawler.blend --python tools/blender_render_crawler_qa.py -- --tag pass1 --render
    python3 tools/blender_render_crawler_qa.py --tag pass1 --compose
"""
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
RENDER_DIR = os.path.join(ROOT, "renders", "crawler")
REF_DIR = os.path.join(ROOT, "references")
os.makedirs(RENDER_DIR, exist_ok=True)


def parse_args():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    tag, mode = "pass1", "all"
    for i, a in enumerate(args):
        if a == "--tag" and i + 1 < len(args):
            tag = args[i + 1]
        elif a in ("--render", "--compose"):
            mode = a[2:]
    return tag, mode


def enable_cuda_gpu(scene):
    scene.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "CUDA"
        prefs.get_devices()
        for dev in prefs.devices:
            dev.use = (dev.type == "CUDA")
        scene.cycles.device = "GPU"
    except Exception:
        scene.cycles.device = "CPU"


def setup_compositor_glare(scene, enable=True):
    scene.use_nodes = enable
    if not enable:
        return
    nt = scene.node_tree
    nt.nodes.clear()
    rl = nt.nodes.new("CompositorNodeRLayers")
    glare = nt.nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    glare.threshold = 1.5
    glare.size = 6
    glare.mix = -0.76
    comp = nt.nodes.new("CompositorNodeComposite")
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def set_lighting(mode: str):
    col_day = bpy.data.collections.get("09_Light_DayPatrol")
    col_night = bpy.data.collections.get("09_Light_NightAlert")
    is_night = (mode == "NIGHT")
    if col_day:
        col_day.hide_viewport = is_night
        col_day.hide_render = is_night
    if col_night:
        col_night.hide_viewport = not is_night
        col_night.hide_render = not is_night

    scene = bpy.context.scene
    world = scene.world
    if world and world.use_nodes:
        nt = world.node_tree
        bg = next((n for n in nt.nodes if n.type == "BACKGROUND"), None)
        sky = next((n for n in nt.nodes if n.type == "TEX_SKY"), None)
        if bg:
            if is_night:
                for lk in list(bg.inputs["Color"].links):
                    nt.links.remove(lk)
                bg.inputs["Color"].default_value = (0.010, 0.018, 0.048, 1.0)
                bg.inputs["Strength"].default_value = 0.32
            else:
                if sky and not bg.inputs["Color"].is_linked:
                    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
                bg.inputs["Strength"].default_value = 0.44

    def set_em(mname, val):
        m = bpy.data.materials.get(mname)
        if m and m.use_nodes:
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = val

    if is_night:
        set_em("Mat_Crawler_GreenBeam", 5.8)
        set_em("Mat_Crawler_GreenReflector", 1.2)
        set_em("Mat_HQ_GoldWindow", 3.6)
        set_em("Mat_Siren_Core", 4.4)
        set_em("Mat_Siren_Red", 0.25)
        set_em("Mat_HQ_RoofRedPanel", 1.1)
        set_em("Mat_HQ_CurtainGlass", 2.0)
        scene.view_settings.exposure = -0.35
    else:
        set_em("Mat_Crawler_GreenBeam", 0.95)
        set_em("Mat_Crawler_GreenReflector", 0.18)
        set_em("Mat_HQ_GoldWindow", 0.36)
        set_em("Mat_Siren_Core", 0.95)
        set_em("Mat_Siren_Red", 0.06)
        set_em("Mat_HQ_RoofRedPanel", 0.06)
        set_em("Mat_HQ_CurtainGlass", 0.10)
        scene.view_settings.exposure = -0.26


def render_all(tag: str):
    scene = bpy.context.scene
    enable_cuda_gpu(scene)
    scene.cycles.samples = 28
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.film_transparent = False
    scene.render.resolution_percentage = 100
    setup_compositor_glare(scene, True)

    shots = [
        ("Cam_CRWL_Hero34",      f"crwl_01_hero34_{tag}.png",      920, 640, "DAY"),
        ("Cam_CRWL_Ortho_SideR", f"crwl_02_ortho_sider_{tag}.png", 960, 560, "DAY"),
        ("Cam_CRWL_Ortho_Front", f"crwl_03_ortho_front_{tag}.png", 760, 640, "DAY"),
        ("Cam_CRWL_Ortho_Back",  f"crwl_04_ortho_back_{tag}.png",  760, 640, "DAY"),
        ("Cam_CRWL_Rear34",      f"crwl_05_rear34_{tag}.png",      920, 640, "DAY"),
        ("Cam_CRWL_TopAerial",   f"crwl_06_top_aerial_{tag}.png",  920, 640, "DAY"),
        ("Cam_CRWL_FrontLow",    f"crwl_07_front_low_{tag}.png",   900, 620, "DAY"),
        ("Cam_CRWL_MacroTurret", f"crwl_08_macro_turret_{tag}.png",900, 620, "DAY"),
        ("Cam_CRWL_MacroHead",   f"crwl_09_macro_head_{tag}.png",  860, 640, "DAY"),
        ("Cam_CRWL_Hero34",      f"crwl_10_night_alert_{tag}.png", 920, 640, "NIGHT"),
    ]
    for cam_name, fname, w, h, mode in shots:
        cam = bpy.data.objects.get(cam_name)
        if not cam:
            continue
        set_lighting(mode)
        scene.camera = cam
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = os.path.join(RENDER_DIR, fname)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED: {fname}")

    set_lighting("DAY")
    scene.camera = bpy.data.objects["Cam_CRWL_Hero34"]


def compose_boards(tag: str):
    from PIL import Image, ImageDraw
    # 1) 6-Pair Photo/Reference vs 3D Compare Plate
    pairs = [
        ("DX 3/4 (merc_b_06)",           os.path.join(REF_DIR, "extra_20/merc_b_06.jpg"),                   os.path.join(RENDER_DIR, f"crwl_01_hero34_{tag}.png")),
        ("DX EXACT SIDE (merc_b_08)",    os.path.join(REF_DIR, "extra_20/merc_b_08.jpg"),                   os.path.join(RENDER_DIR, f"crwl_02_ortho_sider_{tag}.png")),
        ("DX FRONT (merc_b_07)",         os.path.join(REF_DIR, "extra_20/merc_b_07.jpg"),                   os.path.join(RENDER_DIR, f"crwl_03_ortho_front_{tag}.png")),
        ("WOTAFA 1080p SIDE-3/4",        os.path.join(REF_DIR, "crawler/hd/wc_side34_1080p.jpg"),           os.path.join(RENDER_DIR, f"crwl_07_front_low_{tag}.png")),
        ("WOTAFA 1080p 4x4 TURRET",      os.path.join(REF_DIR, "crawler/hd/wc_turret_1080p.jpg"),           os.path.join(RENDER_DIR, f"crwl_08_macro_turret_{tag}.png")),
        ("TOEI EP.49 NIGHT GREEN BEAMS", os.path.join(REF_DIR, "hq/online_head/ep49/e_005.jpg"),            os.path.join(RENDER_DIR, f"crwl_10_night_alert_{tag}.png")),
    ]
    cw, ch = 460, 360
    plate = Image.new("RGB", (cw * 4, ch * 3 + 42), (10, 14, 22))
    dp = ImageDraw.Draw(plate)
    dp.rectangle([0, 0, cw * 4, 42], fill=(8, 12, 20))
    dp.text((14, 12), f"DEKABASE CRAWLER ({tag.upper()}) — 6-ANGLE REAL PHOTO vs 3D CYCLES COMPARISON (44.0m H x 81.3m L 1:1)", fill=(255, 225, 100))
    for idx, (lbl, ref_p, ren_p) in enumerate(pairs):
        row = idx // 2
        col_pair = (idx % 2) * 2
        for sub, (sl, p) in enumerate([(f"REF: {lbl}", ref_p), (f"3D ({tag}): {lbl}", ren_p)]):
            x0, y0 = (col_pair + sub) * cw, 42 + row * ch
            if os.path.exists(p):
                im = Image.open(p).convert("RGB")
                im.thumbnail((cw - 12, ch - 30), Image.LANCZOS)
                plate.paste(im, (x0 + (cw - im.width) // 2, y0 + 26 + (ch - 30 - im.height) // 2))
            dp.rectangle([x0, y0, x0 + cw - 1, y0 + 24], fill=(14, 20, 30))
            dp.text((x0 + 8, y0 + 5), sl, fill=(95, 235, 255) if sub == 0 else (255, 220, 90))
    cmp_p = os.path.join(RENDER_DIR, f"qa_crawler_compare_{tag}.png")
    plate.save(cmp_p, quality=93)
    print("SAVED:", cmp_p)

    # 2) 10-Angle Inspection Showcase Sheet (2x5 grid)
    all10 = [
        ("01. HERO 3/4",        f"crwl_01_hero34_{tag}.png"),
        ("02. ORTHO SIDE R",    f"crwl_02_ortho_sider_{tag}.png"),
        ("03. ORTHO FRONT",     f"crwl_03_ortho_front_{tag}.png"),
        ("04. ORTHO BACK",      f"crwl_04_ortho_back_{tag}.png"),
        ("05. REAR 3/4",        f"crwl_05_rear34_{tag}.png"),
        ("06. TOP AERIAL",      f"crwl_06_top_aerial_{tag}.png"),
        ("07. FRONT LOW",       f"crwl_07_front_low_{tag}.png"),
        ("08. MACRO 4x4 TURRET",f"crwl_08_macro_turret_{tag}.png"),
        ("09. MACRO DOG HEAD",  f"crwl_09_macro_head_{tag}.png"),
        ("10. NIGHT ALERT",     f"crwl_10_night_alert_{tag}.png"),
    ]
    tw, th = 440, 340
    sh = Image.new("RGB", (tw * 5, th * 2 + 42), (10, 14, 22))
    ds = ImageDraw.Draw(sh)
    ds.rectangle([0, 0, tw * 5, 42], fill=(8, 12, 20))
    ds.text((14, 12), f"DEKABASE CRAWLER ({tag.upper()}) — 10-ANGLE DEEP ARCHITECTURAL INSPECTION SHEET (44.0m H x 81.3m L 1:1)", fill=(255, 225, 100))
    for i, (lbl, fn) in enumerate(all10):
        r, c = divmod(i, 5)
        x0, y0 = c * tw, 42 + r * th
        p = os.path.join(RENDER_DIR, fn)
        if os.path.exists(p):
            im = Image.open(p).convert("RGB")
            im.thumbnail((tw - 10, th - 30), Image.LANCZOS)
            sh.paste(im, (x0 + (tw - im.width) // 2, y0 + 26 + (th - 30 - im.height) // 2))
        ds.rectangle([x0, y0, x0 + tw - 1, y0 + 24], fill=(14, 20, 30))
        ds.text((x0 + 8, y0 + 5), lbl, fill=(95, 235, 255))
    sh_p = os.path.join(RENDER_DIR, f"qa_crawler_10angle_{tag}.png")
    sh.save(sh_p, quality=93)
    print("SAVED:", sh_p)


if __name__ == "__main__":
    tag, mode = parse_args()
    if mode in ("all", "render"):
        import bpy
        render_all(tag)
    if mode in ("all", "compose"):
        compose_boards(tag)
    print(f"CRAWLER_QA_{tag.upper()}_{mode.upper()}_COMPLETE")
