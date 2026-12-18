#!/usr/bin/env python3
"""Render Pass N Cycles GPU (GTX 1650) QA views of DekaBase HQ (Day Patrol + Night Alert)
AND compute quantitative Silhouette IoU + 10-band diff boards + 6-view Real-Photo vs 3D Compare Plate!

Run:
    blender --background blender/dekabase_hq.blend --python tools/blender_render_hq_qa.py -- --tag pass1
"""

import json
import math
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
RENDER_DIR = os.path.join(ROOT, "renders", "hq")
REF_DIR = os.path.join(ROOT, "references", "hq")
MATTES = os.path.join(REF_DIR, "mattes")
os.makedirs(RENDER_DIR, exist_ok=True)


def parse_args():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    tag = "pass1"
    mode = "all"
    for i, a in enumerate(args):
        if a == "--tag" and i + 1 < len(args):
            tag = args[i + 1]
        elif a in ("--render", "--compose", "--head-render", "--head-compose"):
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
    except Exception as e:
        print("GPU fallback:", e)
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
    glare.threshold = 1.6
    glare.size = 6
    glare.mix = -0.78
    comp = nt.nodes.new("CompositorNodeComposite")
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def set_hq_lighting_mode(mode: str):
    col_day = bpy.data.collections.get("07_Light_DayPatrol")
    col_night = bpy.data.collections.get("07_Light_NightAlert")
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
                bg.inputs["Color"].default_value = (0.012, 0.022, 0.055, 1.0)
                bg.inputs["Strength"].default_value = 0.35
            else:
                if sky and not bg.inputs["Color"].is_linked:
                    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
                bg.inputs["Strength"].default_value = 0.44

    def set_em(mat_name, strength):
        mat = bpy.data.materials.get(mat_name)
        if mat and mat.use_nodes:
            bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = strength

    if is_night:
        set_em("Mat_HQ_CurtainGlass", 2.2)
        set_em("Mat_HQ_ClerestoryDark", 0.55)
        set_em("Mat_Siren_Core", 4.2)
        set_em("Mat_Siren_Red", 0.25)
        set_em("Mat_Dog_Eyes_Gold", 5.8)
        set_em("Mat_HQ_GoldWindow", 3.6)
        set_em("Mat_HQ_RoofRedPanel", 1.2)
        set_em("Mat_HQ_BrowCreamLight", 2.4)
        set_em("Mat_Glass_Cyan", 2.6)
        scene.view_settings.exposure = -0.35
    else:
        set_em("Mat_HQ_CurtainGlass", 0.10)
        set_em("Mat_HQ_ClerestoryDark", 0.04)
        set_em("Mat_Siren_Core", 0.95)
        set_em("Mat_Siren_Red", 0.06)
        set_em("Mat_Dog_Eyes_Gold", 2.6)
        set_em("Mat_HQ_GoldWindow", 0.36)
        set_em("Mat_HQ_RoofRedPanel", 0.06)
        set_em("Mat_HQ_BrowCreamLight", 0.68)
        set_em("Mat_Glass_Cyan", 0.65)
        scene.view_settings.exposure = -0.10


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

    plaza = bpy.data.collections.get("06_Ground_Plaza_Context")
    if plaza:
        plaza.hide_render = False

    shots = [
        ("Cam_TV_Hero34",          f"hq_01_tv_hero34_{tag}.png",       780, 840, "DAY"),
        ("Cam_TV_FrontLow",        f"hq_02_tv_frontlow_{tag}.png",     900, 680, "DAY"),
        ("Cam_Macro_FlankTurbine", f"hq_03_macro_turbine_{tag}.png",   900, 680, "DAY"),
        ("Cam_Macro_DogHead",      f"hq_04_macro_head_{tag}.png",      900, 680, "DAY"),
        ("Cam_Rear34_Elev",        f"hq_05_rear34_elev_{tag}.png",     820, 720, "DAY"),
        ("Cam_Top_Aerial34",       f"hq_06_top_aerial_{tag}.png",      820, 720, "DAY"),
        ("Cam_Low_Underside",      f"hq_07_low_underside_{tag}.png",   900, 680, "DAY"),
        ("Cam_TV_WideSide",        f"hq_08_wide_side_{tag}.png",       900, 540, "DAY"),
        ("Cam_Ortho_Front",        f"hq_09_ortho_front_{tag}.png",     720, 720, "DAY"),
        ("Cam_Ortho_SideR",        f"hq_10_ortho_sider_{tag}.png",     720, 720, "DAY"),
        ("Cam_Ortho_Back",         f"hq_11_ortho_back_{tag}.png",      720, 720, "DAY"),
        ("Cam_TV_Hero34",          f"hq_12_night_alert_{tag}.png",     820, 820, "NIGHT"),
    ]
    for cam_name, fname, w, h, mode in shots:
        cam = bpy.data.objects.get(cam_name)
        if not cam:
            continue
        set_hq_lighting_mode(mode)
        scene.camera = cam
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = os.path.join(RENDER_DIR, fname)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED: {fname}")

    # Fast transparent silhouettes for quantitative IoU (hide plaza so ground silhouette is pure!)
    set_hq_lighting_mode("DAY")
    if plaza:
        plaza.hide_render = True
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = 2
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 1
    setup_compositor_glare(scene, False)

    iou_views = [
        ("Cam_Ortho_Front", "sil_front.png", 640, 640),
        ("Cam_Ortho_SideR", "sil_sider.png", 640, 640),
        ("Cam_Ortho_Back",  "sil_back.png",  640, 640),
        ("Cam_TV_Hero34",   "sil_tv34.png",  640, 690),
    ]
    for cam_name, fname, w, h in iou_views:
        scene.camera = bpy.data.objects[cam_name]
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = os.path.join(RENDER_DIR, fname)
        bpy.ops.render.render(write_still=True)

    # Restore clean Day Patrol state
    if plaza:
        plaza.hide_render = False
    scene.render.film_transparent = False
    scene.camera = bpy.data.objects["Cam_TV_Hero34"]


def compute_iou_and_boards(tag: str):
    """Build 4-view quantitative IoU diff board + 6-pair Real Photo vs 3D Compare Plate."""
    import numpy as np
    from PIL import Image, ImageDraw
    def diff_panel(ref_matte_p, ren_sil_p, title, height=480):
        rm = Image.open(ref_matte_p).convert("RGBA").getchannel("A").point(lambda v: 255 if v > 16 else 0)
        nm = Image.open(ren_sil_p).convert("RGBA").getchannel("A").point(lambda v: 255 if v > 16 else 0)
        rm_c = rm.crop(rm.getbbox())
        nm_c = nm.crop(nm.getbbox())
        rm_s = rm_c.resize((max(1, int(round(rm_c.width * height / rm_c.height))), height), Image.NEAREST)
        nm_s = nm_c.resize((max(1, int(round(nm_c.width * height / nm_c.height))), height), Image.NEAREST)
        W = max(rm_s.width, nm_s.width) + 28
        def pad(m):
            c = Image.new("L", (W, height), 0)
            c.paste(m, ((W - m.width) // 2, 0))
            return np.array(c) > 127
        a, b = pad(rm_s), pad(nm_s)
        inter = int(np.logical_and(a, b).sum())
        union = int(np.logical_or(a, b).sum())
        iou = inter / union if union else 0.0
        vis = np.full((height, W, 3), (18, 22, 30), dtype=np.uint8)
        vis[np.logical_and(a, b)]  = (72, 225, 130)  # Green = match
        vis[np.logical_and(a, ~b)] = (50, 215, 255)  # Cyan = missing in 3D
        vis[np.logical_and(~a, b)] = (255, 70, 90)   # Red = excess in 3D

        bands = []
        im_v = Image.fromarray(vis, "RGB")
        dr = ImageDraw.Draw(im_v)
        for bi in range(10):
            y = int((bi + 0.5) * height / 10)
            xa, xb = np.where(a[y])[0], np.where(b[y])[0]
            wa = (xa[-1] - xa[0] + 1) / height if len(xa) else 0.0
            wb = (xb[-1] - xb[0] + 1) / height if len(xb) else 0.0
            d = wb - wa
            bands.append(round(d, 3))
            dr.line([(0, y), (W, y)], fill=(55, 65, 80), width=1)
            dr.text((4, y - 10), f"B{bi} {d:+.02f}", fill=(255, 235, 120) if abs(d) <= 0.05 else (255, 110, 110))
        hdr = Image.new("RGB", (W, height + 34), (10, 14, 22))
        hdr.paste(im_v, (0, 34))
        dh = ImageDraw.Draw(hdr)
        dh.text((8, 8), f"{title} | IoU={iou:.3f}", fill=(100, 245, 150) if iou >= 0.85 else (255, 210, 80))
        return hdr, {"title": title, "iou": round(iou, 4), "band_deltas": bands, "max_band_err": round(max(abs(x) for x in bands), 4)}

    specs = [
        (os.path.join(MATTES, "matte_dx_front.png"),   os.path.join(RENDER_DIR, "sil_front.png"), "FRONT vs DX"),
        (os.path.join(MATTES, "matte_dx_side_r.png"),  os.path.join(RENDER_DIR, "sil_sider.png"), "SIDE_R vs DX"),
        (os.path.join(MATTES, "matte_dx_back.png"),    os.path.join(RENDER_DIR, "sil_back.png"),  "BACK vs DX"),
        (os.path.join(MATTES, "matte_tv_mini_34.png"), os.path.join(RENDER_DIR, "sil_tv34.png"),  "HERO 3/4 vs TOEI"),
    ]
    panels, report = [], []
    for rp, np_, t in specs:
        p, info = diff_panel(rp, np_, t)
        panels.append(p)
        report.append(info)
        print(f"IOU_METRIC: {info['title']:18s} IoU={info['iou']:.4f} max_band={info['max_band_err']:.3f} deltas={info['band_deltas']}")

    tot_w = sum(p.width for p in panels) + 12 * (len(panels) - 1)
    max_h = max(p.height for p in panels)
    iou_board = Image.new("RGB", (tot_w, max_h), (12, 16, 22))
    cx = 0
    for p in panels:
        iou_board.paste(p, (cx, 0))
        cx += p.width + 12
    iou_p = os.path.join(RENDER_DIR, f"iou_diff_board_{tag}.png")
    iou_board.save(iou_p)
    with open(os.path.join(RENDER_DIR, f"iou_report_{tag}.json"), "w") as f:
        json.dump(report, f, indent=2)
    print("SAVED_IOU_BOARD:", iou_p)

    # 8-Pair Real Photo vs 3D Render Compare Plate (ALL angles: 3/4, Front, Macro Turbine, Macro Head, Underside, Rear 3/4, DX Front, DX Side)!
    pairs = [
        ("TOEI MINIATURE 3/4",     os.path.join(REF_DIR, "tv_web/q_tv_mini_01.jpg"),                os.path.join(RENDER_DIR, f"hq_01_tv_hero34_{tag}.png")),
        ("TOEI TV FRONT LOW",      os.path.join(REF_DIR, "tv_fine/lfel_front/lfel_front_03.jpg"),   os.path.join(RENDER_DIR, f"hq_02_tv_frontlow_{tag}.png")),
        ("TOEI MACRO TURBINE",     os.path.join(REF_DIR, "tv_frames/crwl/crwl_008.jpg"),            os.path.join(RENDER_DIR, f"hq_03_macro_turbine_{tag}.png")),
        ("TOEI HEAD & ATRIUM",     os.path.join(REF_DIR, "tv_fine/crwl_head/crwl_head_04.jpg"),     os.path.join(RENDER_DIR, f"hq_04_macro_head_{tag}.png")),
        ("TOEI UNDERSIDE/TREADS",  os.path.join(REF_DIR, "tv_fine/crwl_macro/crwl_macro_11.jpg"),   os.path.join(RENDER_DIR, f"hq_07_low_underside_{tag}.png")),
        ("TOEI REAR 3/4 (uvfa)",   os.path.join(REF_DIR, "tv_fine/uvfa_rear/uvfa_rear_03.jpg"),     os.path.join(RENDER_DIR, f"hq_05_rear34_elev_{tag}.png")),
        ("DX ORTHO FRONT",         os.path.join(MATTES, "dx_front.png"),                            os.path.join(RENDER_DIR, f"hq_09_ortho_front_{tag}.png")),
        ("DX ORTHO RIGHT SIDE",    os.path.join(MATTES, "dx_side_r.png"),                           os.path.join(RENDER_DIR, f"hq_10_ortho_sider_{tag}.png")),
    ]
    cw, ch = 440, 380
    plate = Image.new("RGB", (cw * 4, ch * 4), (14, 18, 24))
    dp = ImageDraw.Draw(plate)
    for idx, (lbl, ref_p, ren_p) in enumerate(pairs):
        row = idx // 2
        col_pair = (idx % 2) * 2
        for sub, (sub_lbl, p) in enumerate([(f"REF: {lbl}", ref_p), (f"3D ({tag}): {lbl}", ren_p)]):
            x0 = (col_pair + sub) * cw
            y0 = row * ch
            if os.path.exists(p):
                im = Image.open(p).convert("RGB")
                im.thumbnail((cw - 12, ch - 32), Image.LANCZOS)
                plate.paste(im, (x0 + (cw - im.width) // 2, y0 + 26 + (ch - 32 - im.height) // 2))
            dp.rectangle([x0, y0, x0 + cw - 1, y0 + 24], fill=(10, 14, 22))
            dp.text((x0 + 8, y0 + 5), sub_lbl, fill=(100, 235, 255) if sub == 0 else (255, 220, 90))
    cmp_p = os.path.join(RENDER_DIR, f"qa_compare_{tag}.png")
    plate.save(cmp_p, quality=92)
    print("SAVED_COMPARE_PLATE:", cmp_p)

    # 12-Angle Complete Multi-View Turntable & Detail Showcase Sheet!
    all12 = [
        ("01. HERO 3/4 (TOEI)",    f"hq_01_tv_hero34_{tag}.png"),
        ("02. FRONT LOW (LAUNCH)", f"hq_02_tv_frontlow_{tag}.png"),
        ("03. MACRO 8-SPOKE RUBY", f"hq_03_macro_turbine_{tag}.png"),
        ("04. MACRO DOG HEAD",     f"hq_04_macro_head_{tag}.png"),
        ("05. REAR 3/4 ELEVATED",  f"hq_05_rear34_elev_{tag}.png"),
        ("06. TOP AERIAL ROOF",    f"hq_06_top_aerial_{tag}.png"),
        ("07. LOW UNDERSIDE/TREAD",f"hq_07_low_underside_{tag}.png"),
        ("08. WIDE SIDE PROFILE",  f"hq_08_wide_side_{tag}.png"),
        ("09. ORTHO FRONT",        f"hq_09_ortho_front_{tag}.png"),
        ("10. ORTHO RIGHT SIDE",   f"hq_10_ortho_sider_{tag}.png"),
        ("11. ORTHO BACK",         f"hq_11_ortho_back_{tag}.png"),
        ("12. NIGHT ALERT MODE",   f"hq_12_night_alert_{tag}.png"),
    ]
    tw, th = 460, 400
    board12 = Image.new("RGB", (tw * 4, th * 3 + 44), (12, 16, 22))
    d12 = ImageDraw.Draw(board12)
    d12.rectangle([0, 0, tw * 4, 44], fill=(8, 12, 20))
    d12.text((16, 12), f"DEKABASE HQ ({tag.upper()}) — 12-ANGLE DEEP ARCHITECTURAL INSPECTION SHEET (68.0m 1:1)", fill=(255, 220, 90))
    for i, (lbl, fn) in enumerate(all12):
        r, c = divmod(i, 4)
        x0, y0 = c * tw, 44 + r * th
        p = os.path.join(RENDER_DIR, fn)
        if os.path.exists(p):
            im = Image.open(p).convert("RGB")
            im.thumbnail((tw - 10, th - 32), Image.LANCZOS)
            board12.paste(im, (x0 + (tw - im.width) // 2, y0 + 26 + (th - 32 - im.height) // 2))
        d12.rectangle([x0, y0, x0 + tw - 1, y0 + 24], fill=(16, 22, 32))
        d12.text((x0 + 8, y0 + 5), lbl, fill=(100, 235, 255))
    b12_p = os.path.join(RENDER_DIR, f"qa_12angle_sheet_{tag}.png")
    board12.save(b12_p, quality=92)
    print("SAVED_12ANGLE_SHEET:", b12_p)


def render_head_6angle(tag: str):
    """Render 6 dedicated macro inspection views of the Anubian Dog Head."""
    scene = bpy.context.scene
    enable_cuda_gpu(scene)
    scene.cycles.samples = 32
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.02
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.film_transparent = False
    scene.render.resolution_percentage = 100
    setup_compositor_glare(scene, True)
    set_hq_lighting_mode("DAY")

    head_shots = [
        ("Cam_Head_Front",     f"head_01_front_{tag}.png",     720, 640),
        ("Cam_Head_SideR",     f"head_02_sider_{tag}.png",     820, 600),
        ("Cam_Head_Back",      f"head_03_back_{tag}.png",      720, 640),
        ("Cam_Head_Hero34Low", f"head_04_hero34low_{tag}.png", 820, 640),
        ("Cam_Head_Top34",     f"head_05_top34_{tag}.png",     820, 640),
        ("Cam_Head_TopDown",   f"head_06_topdown_{tag}.png",   760, 640),
    ]
    for cam_name, fname, w, h in head_shots:
        cam = bpy.data.objects.get(cam_name)
        if not cam:
            print("MISSING_CAM:", cam_name)
            continue
        scene.camera = cam
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = os.path.join(RENDER_DIR, fname)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED_HEAD: {fname}")


def compose_head_6angle_board(tag: str):
    """Build 6-Angle Side-by-Side 1080p Online Real DekaBase vs 3D Macro Comparison Board."""
    from PIL import Image, ImageDraw
    REFS = os.path.join(ROOT, "references")
    HDW = os.path.join(REF_DIR, "online_head", "hd_macro", "w")
    HDT = os.path.join(REF_DIR, "online_head", "hd_macro", "t")
    pairs = [
        ("01. FRONT-3/4 (vs 1080p wh_04)",       os.path.join(HDW, "wh_04.jpg"),   (0.20, 0.00, 0.80, 0.64), os.path.join(RENDER_DIR, f"head_01_front_{tag}.png")),
        ("02. EXACT SIDE (vs 1080p wh_13)",      os.path.join(HDW, "wh_13.jpg"),   (0.14, 0.02, 0.92, 0.68), os.path.join(RENDER_DIR, f"head_02_sider_{tag}.png")),
        ("03. BACK HINGE (vs 1080p wb_05)",      os.path.join(HDW, "wb_05.jpg"),   (0.22, 0.02, 0.78, 0.62), os.path.join(RENDER_DIR, f"head_03_back_{tag}.png")),
        ("04. HERO 3/4 (vs 1080p wh_08)",        os.path.join(HDW, "wh_08.jpg"),   (0.14, 0.14, 0.88, 0.92), os.path.join(RENDER_DIR, f"head_04_hero34low_{tag}.png")),
        ("05. HIGH TOP-3/4 (vs Toei tn_04)",     os.path.join(HDT, "tn_04.jpg"),   (0.28, 0.00, 0.95, 0.76), os.path.join(RENDER_DIR, f"head_05_top34_{tag}.png")),
        ("06. OVERHEAD TOP (vs omo_090)",        os.path.join(REFS, "omo_090.jpg"),(0.34, 0.20, 0.66, 0.62), os.path.join(RENDER_DIR, f"head_06_topdown_{tag}.png")),
    ]
    cw, ch = 460, 380
    board = Image.new("RGB", (cw * 4, ch * 3 + 44), (10, 14, 22))
    dr = ImageDraw.Draw(board)
    dr.rectangle([0, 0, cw * 4, 44], fill=(8, 12, 20))
    dr.text((16, 12), f"DEKABASE HQ DOG HEAD ({tag.upper()}) — 6-ANGLE FORENSIC REFERENCE vs 3D MACRO COMPARISON", fill=(255, 220, 90))
    for idx, (lbl, ref_p, box, ren_p) in enumerate(pairs):
        row = idx // 2
        col_pair = (idx % 2) * 2
        # Ref crop
        x0, y0 = col_pair * cw, 44 + row * ch
        if os.path.exists(ref_p):
            im = Image.open(ref_p).convert("RGB")
            w, h = im.size
            crop = im.crop((int(w * box[0]), int(h * box[1]), int(w * box[2]), int(h * box[3])))
            crop.thumbnail((cw - 12, ch - 32), Image.LANCZOS)
            board.paste(crop, (x0 + (cw - crop.width) // 2, y0 + 26 + (ch - 32 - crop.height) // 2))
        dr.rectangle([x0, y0, x0 + cw - 1, y0 + 24], fill=(14, 20, 30))
        dr.text((x0 + 8, y0 + 5), f"REF: {lbl}", fill=(95, 235, 255))
        # 3D render
        x1 = (col_pair + 1) * cw
        if os.path.exists(ren_p):
            im = Image.open(ren_p).convert("RGB")
            im.thumbnail((cw - 12, ch - 32), Image.LANCZOS)
            board.paste(im, (x1 + (cw - im.width) // 2, y0 + 26 + (ch - 32 - im.height) // 2))
        dr.rectangle([x1, y0, x1 + cw - 1, y0 + 24], fill=(14, 20, 30))
        dr.text((x1 + 8, y0 + 5), f"3D ({tag}): {lbl}", fill=(255, 225, 95))
    out_p = os.path.join(RENDER_DIR, f"qa_head_compare_{tag}.png")
    board.save(out_p, quality=94)
    print("SAVED_HEAD_COMPARE:", out_p)


if __name__ == "__main__":
    tag, mode = parse_args()
    if mode in ("all", "render"):
        import bpy
        render_all(tag)
    if mode in ("all", "compose"):
        compute_iou_and_boards(tag)
    if mode == "head-render":
        import bpy
        render_head_6angle(tag)
    if mode == "head-compose":
        compose_head_6angle_board(tag)
    print(f"HQ_QA_{tag.upper()}_{mode.upper()}_COMPLETE")
