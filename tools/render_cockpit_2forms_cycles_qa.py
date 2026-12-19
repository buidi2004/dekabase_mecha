#!/usr/bin/env python3
"""Render a 4-panel Cycles GPU QA comparison board verifying:
  1. Form 1A Japanese DekaRoom HQ Wide (`tn_01` / `ep49_34s` framing)
  2. Form 1A Crawler `D.B.D.S.` 1P Helm (`crwl_10s` / `crwl_80s` roller + pistol stick + screen)
  3. Form 2A Robo Solo Bare Deck (`rkyv_wide_135s` — rear pedestals & wings hidden!)
  4. Form 2B Robo `SUPER MAGNETIC SYSTEM` Console Close-Up (`ep49_110s` + `rkyv_189s`)
"""

import os
import bpy

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "renders", "cockpit_2forms_qa")
os.makedirs(OUT_DIR, exist_ok=True)


def setup_cycles(samples=32, w=768, h=432):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "CUDA"
        prefs.get_devices()
        for dev in prefs.devices:
            dev.use = True
        s.cycles.device = "GPU"
    except Exception:
        s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.render.resolution_percentage = 100
    s.render.image_settings.file_format = "PNG"
    s.view_settings.view_transform = "AgX"


def render_cam(cam_name: str, out_png: str):
    cam = bpy.data.objects.get(cam_name)
    if cam is None:
        raise RuntimeError(f"Camera not found: {cam_name}")
    bpy.context.scene.camera = cam
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def main():
    # --- Render Panels 1 & 2 from Form 1A (.blend) ---
    bpy.ops.wm.open_mainfile(filepath=os.path.join(ROOT, "blender", "dekabase_cockpit_form1_hq.blend"))
    setup_cycles(samples=36)
    p1 = os.path.join(OUT_DIR, "cycles_f1_tn01_wide.png")
    p2 = os.path.join(OUT_DIR, "cycles_f1_crawler_dbds.png")
    crwl_nodes = ("SM_Form1_CrawlerConsole", "SM_Form1_DBDS_Screen", "SM_Form1_CrawlerRoller", "SM_Form1_CrawlerStick")
    # Panel 1: Form 1A HQ Mode (`tn_01` / `ep49_34s`) — Crawler Console cleanly RETRACTED!
    for nm in crwl_nodes:
        o = bpy.data.objects.get(nm)
        if o:
            o.hide_render = True
            o.hide_viewport = True
    render_cam("Cam_F1_Tn01_Wide", p1)
    # Panel 2: Form 1A Crawler Mode (`crwl_10s` / `crwl_80s`) — Crawler D.B.D.S. Console DEPLOYED!
    for nm in crwl_nodes:
        o = bpy.data.objects.get(nm)
        if o:
            o.hide_render = False
            o.hide_viewport = False
    render_cam("Cam_F1_Crawler_DBDS_1P", p2)

    # --- Render Panels 3 & 4 from Form 2 (.blend) ---
    bpy.ops.wm.open_mainfile(filepath=os.path.join(ROOT, "blender", "dekabase_cockpit.blend"))
    setup_cycles(samples=36)
    p3 = os.path.join(OUT_DIR, "cycles_f2a_solo_bare.png")
    p4 = os.path.join(OUT_DIR, "cycles_f2b_super_mag.png")

    # Panel 3: Form 2A Solo Bare Deck (`rkyv_wide_135s`) — TeamStations hidden + authentic moody teal-green standby!
    for nm in ("SM_Cockpit_RearPedestals", "SM_Cockpit_WingConsoles"):
        o = bpy.data.objects.get(nm)
        if o:
            o.hide_render = True
            o.hide_viewport = True
    saved_l = {}
    for o in bpy.data.objects:
        if o.type == "LIGHT" and o.name.startswith("Patrol_"):
            saved_l[o.name] = (o.data.energy, tuple(o.data.color))
            o.data.energy *= 0.42
            o.data.color = (0.58, 0.90, 0.86)
    saved_em = {}
    saved_tint = None
    for mnm, solo_em in (("Mat_Opt_LED_Ceiling", 0.72), ("Mat_Opt_CircuitGlow", 0.36), ("Mat_Opt_OverheadCRTs", 0.85)):
        m = bpy.data.materials.get(mnm)
        if m and m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
            inp = m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
            saved_em[mnm] = inp.default_value
            inp.default_value = solo_em
            if mnm == "Mat_Opt_CircuitGlow" and "CircuitTint" in m.node_tree.nodes:
                tn = m.node_tree.nodes["CircuitTint"].inputs["B"]
                saved_tint = tuple(tn.default_value)
                tn.default_value = (0.58, 0.74, 0.76, 1.0)
    render_cam("Cam_FilmMatch_Hero34", p3)

    # Panel 4: Restore full bright Patrol lights & TeamStations -> inspect `SUPER MAGNETIC SYSTEM` close-up!
    for lnm, (e0, c0) in saved_l.items():
        lo = bpy.data.objects.get(lnm)
        if lo and lo.type == "LIGHT":
            lo.data.energy = e0
            lo.data.color = c0
    for mnm, em0 in saved_em.items():
        m = bpy.data.materials.get(mnm)
        if m and m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
            m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = em0
            if mnm == "Mat_Opt_CircuitGlow" and saved_tint is not None and "CircuitTint" in m.node_tree.nodes:
                m.node_tree.nodes["CircuitTint"].inputs["B"].default_value = saved_tint
    for nm in ("SM_Cockpit_RearPedestals", "SM_Cockpit_WingConsoles"):
        o = bpy.data.objects.get(nm)
        if o:
            o.hide_render = False
            o.hide_viewport = False
    render_cam("Cam_Closeup_SWP34_License", p4)
    print(f"CYCLES_4PANELS_RENDERED -> {OUT_DIR}")


if __name__ == "__main__":
    main()
