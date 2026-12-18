#!/usr/bin/env python3
"""Stage 4 (neural-cad-3d) — Mathematical BVH Containment & Clearance Audit + 6-Angle Cycles GPU
Visual QA Sheet combining:
  - Updated Pass 7 Exterior DekaBase HQ (`blender/dekabase_hq.blend`)
  - 5-Floor Walkable Interior (`blender/dekabase_hq_interior.blend`)
  - Real Film-Accurate DekaBase Cockpit docked at Z=48.00m (`blender/dekabase_cockpit.blend`)
  - Real 1.80m DekaMaster Commander (`blender/dekamaster.blend`)

Run headlessly:
    blender --background blender/dekabase_hq.blend --python-exit-code 1 --python tools/audit_and_render_hq_interior_qa.py
"""

import json
import math
import os
import subprocess
import sys
import time
import bpy
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
INT_BLEND = os.path.join(ROOT, "blender", "dekabase_hq_interior.blend")
COCKPIT_BLEND = os.path.join(ROOT, "blender", "dekabase_cockpit.blend")
DM_BLEND = os.path.join(ROOT, "blender", "dekamaster.blend")
REND_DIR = os.path.join(ROOT, "renders", "hq_interior")
os.makedirs(REND_DIR, exist_ok=True)


def collect_meshes(col):
    out = [o for o in col.objects if o.type == "MESH"]
    for ch in col.children:
        out.extend(collect_meshes(ch))
    return out


def enable_gpu(scene):
    scene.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "CUDA"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = (d.type in ("CUDA", "OPTIX"))
        scene.cycles.device = "GPU"
    except Exception:
        scene.cycles.device = "CPU"
    scene.cycles.samples = 28
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_use_gpu = False
    except Exception:
        pass
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 6
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = 0.0


def add_int_point_light(name, loc, energy, radius, color, col):
    ld = bpy.data.lights.new(name + "_D", type="POINT")
    ld.energy = energy
    ld.shadow_soft_size = radius
    ld.color = color
    ob = bpy.data.objects.new(name, ld)
    ob.location = Vector(loc)
    col.objects.link(ob)
    return ob


def add_cam(name, loc, tgt, lens_mm, col):
    cd = bpy.data.cameras.new(name + "_D")
    cd.lens = lens_mm
    cd.clip_start = 0.08
    cd.clip_end = 800.0
    co = bpy.data.objects.new(name, cd)
    co.location = Vector(loc)
    co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    col.objects.link(co)
    return co


def main():
    scene = bpy.context.scene
    enable_gpu(scene)

    # 1. Append Interior collections
    int_col_names = ["01_Floors_Lobbies", "02_Stairwell", "03_Elevator_Shaft", "04_Dynamic_Nodes", "05_COL_Floors", "06_COL_StairRamps", "07_COL_WallsRails"]
    with bpy.data.libraries.load(INT_BLEND, link=False) as (df, dt):
        dt.collections = [c for c in int_col_names if c in df.collections]
    col_int_root = bpy.data.collections.new("QA_HQ_Interior")
    scene.collection.children.link(col_int_root)
    for cname in int_col_names:
        c = bpy.data.collections.get(cname)
        if c:
            col_int_root.children.link(c)
    # Evaluate world matrices BEFORE hiding collision collections so BVH uses true world positions!
    bpy.context.view_layer.update()
    for cname in ("05_COL_Floors", "06_COL_StairRamps", "07_COL_WallsRails"):
        c = bpy.data.collections.get(cname)
        if c:
            c.hide_render = True

    # 2. Append Cockpit (EXPORT_GLB atlased meshes!) docked cleanly at (0.0, 0.0, 48.00)
    with bpy.data.libraries.load(COCKPIT_BLEND, link=False) as (df, dt):
        dt.collections = ["EXPORT_GLB"] if "EXPORT_GLB" in df.collections else []
    col_cp = bpy.data.collections.get("EXPORT_GLB")
    cp_root = bpy.data.objects.new("QA_Cockpit_Root", None)
    cp_root.location = Vector((0.0, 0.0, 48.00))
    scene.collection.objects.link(cp_root)
    if col_cp:
        col_cp.name = "QA_Cockpit_Docked"
        scene.collection.children.link(col_cp)
        for o in list(col_cp.objects):
            o.parent = cp_root
            if o.name == "SM_Cockpit_RollingDoor":
                # Open rolling door upward (+1.95m) so Shot 6 looks straight inside cockpit!
                o.location.z += 1.95

    # 3. Append 1.80m DekaMaster Commander
    with bpy.data.libraries.load(DM_BLEND, link=False) as (df, dt):
        dt.collections = ["EXPORT_DEKAMASTER"] if "EXPORT_DEKAMASTER" in df.collections else []
    col_dm = bpy.data.collections.get("EXPORT_DEKAMASTER")
    dm_arm = bpy.data.objects.get("ARM_DekaMaster")
    if col_dm:
        scene.collection.children.link(col_dm)
    if dm_arm and dm_arm.animation_data:
        dm_arm.animation_data.action = None
        for tr in dm_arm.animation_data.nla_tracks:
            tr.mute = (tr.name != "AN_DekaMaster_Idle_Stand")
        scene.frame_set(1)

    bpy.context.view_layer.update()

    # 4. MATHEMATICAL CONTAINMENT & CLEARANCE AUDIT (Stage 4 Math First!)
    deps = bpy.context.evaluated_depsgraph_get()
    # Envelope limits strictly inside HQ hull at every Z (measured in Stage 2)
    poke_violations = []
    vis_cols = [bpy.data.collections.get(n) for n in ("01_Floors_Lobbies", "02_Stairwell", "03_Elevator_Shaft") if bpy.data.collections.get(n)]
    int_verts_checked = 0
    for vc in vis_cols:
        for o in collect_meshes(vc):
            if o.name.startswith("F1_ExtWalk") or o.name.startswith("F1_FrontDoor_"):
                continue  # Intentional exterior plaza approach walkway & front door sign/scanner!
            eo = o.evaluated_get(deps)
            me = eo.to_mesh()
            mw = o.matrix_world
            for v in me.vertices:
                w = mw @ v.co
                int_verts_checked += 1
                if w.z < 0.20:
                    continue
                # Dynamic envelope bounds by height band (exact outer paw X=±17.5m, Y=-22.2..+13.2m):
                if w.z < 25.4:
                    max_x = 10.6 if w.y > -11.05 else 8.0
                    min_y = -23.5 if (5.0 <= w.x <= 8.0 and w.z <= 4.7) else -11.6
                    max_y = 11.2
                elif w.z < 39.2:
                    max_x, min_y, max_y = 11.0, -11.0, 11.4
                else:
                    # Tapered upper atrium Z in [39..52]
                    t = max(0.0, min(1.0, (w.z - 39.0) / 13.0))
                    max_x = 14.5 - 2.2 * t
                    min_y = -20.5 + 11.5 * t
                    max_y = 12.2
                if abs(w.x) > max_x + 0.15 or w.y < min_y - 0.15 or w.y > max_y + 0.15 or w.z > 52.35:
                    poke_violations.append({"obj": o.name, "xyz": [round(w.x, 2), round(w.y, 2), round(w.z, 2)]})
                    break
            eo.to_mesh_clear()

    # Build BVH of static collision walls (07_COL_WallsRails) + HQ exterior hull to verify walkthrough portals!
    col_walls = bpy.data.collections.get("07_COL_WallsRails")
    bm_wall = bpy.data.meshes.new("tmp_bvh_walls")
    verts_b, polys_b = [], []
    for o in collect_meshes(col_walls):
        mw = o.matrix_world
        me = o.data
        off = len(verts_b)
        for v in me.vertices:
            verts_b.append(mw @ v.co)
        for p in me.polygons:
            polys_b.append(tuple(idx + off for idx in p.vertices))
    bvh_walls = BVHTree.FromPolygons(verts_b, polys_b)
    bpy.data.meshes.remove(bm_wall)

    # Check unobstructed walkthrough rays at Z_floor + 1.0m (waist) and Z_floor + 1.82m (head of 1.80m DekaMaster!)
    portal_rays = [
        ("FrontSmallDoor_WalkIn",    (6.44, -24.5, 1.0),  (6.44, -10.0, 1.0)),
        ("FrontSmallDoor_HeadClr",   (6.44, -24.5, 1.85), (6.44, -10.0, 1.85)),
        ("CanyonAirlock_WalkIn",     (0.00, -14.0, 1.0),  (0.00,  -8.0, 1.0)),
        ("CanyonAirlock_HeadClr",    (0.00, -14.0, 1.85), (0.00,  -8.0, 1.85)),
        ("F1_To_Stairwell",          (-7.40, +2.0, 1.0),  (-7.40, +5.2, 1.0)),
        ("F1_To_Elevator",           (+6.50, +4.0, 1.0),  (+6.50, +7.8, 1.0)),
        ("F2_Stair_To_Elev",         (-7.40, +3.0, 13.0), (+6.50, +3.0, 13.0)),
        ("F3_DekaRoom_To_Elev",      (+6.50, +3.5, 29.0), (+6.50, +7.8, 29.0)),
        ("F4_Atrium_To_FrontGlass",  (0.00,  +2.0, 41.0), (0.00, -12.8, 41.0)),
        ("F5_Elev_To_Corridor",      (+6.50, +7.8, 49.0), (+6.50, +4.8, 49.0)),
        ("F5_Corridor_To_Vestibule", (+6.50, +4.8, 49.0), (-5.60, +4.8, 49.0)),
        ("F5_Vestibule_Into_Cockpit",(-5.60, +0.24, 49.0),(-0.80, +0.24, 49.0)),
        ("F5_CockpitDoor_HeadClr",   (-5.60, +0.24, 49.85),(-0.80, +0.24, 49.85)),
    ]
    blocked_portals = []
    for pname, p0, p1 in portal_rays:
        v0, v1 = Vector(p0), Vector(p1)
        d = v1 - v0
        hit, _, _, dist = bvh_walls.ray_cast(v0, d.normalized(), d.length)
        if hit is not None:
            blocked_portals.append({"portal": pname, "hit": [round(hit.x, 2), round(hit.y, 2), round(hit.z, 2)], "dist": round(dist, 2)})

    audit = {
        "interior_verts_checked": int_verts_checked,
        "hull_poke_violations": poke_violations,
        "portal_rays_tested": len(portal_rays),
        "blocked_portals": blocked_portals,
        "status": "PASS" if (not poke_violations and not blocked_portals) else "FAIL",
    }
    audit_path = os.path.join(REND_DIR, "hq_interior_audit.json")
    with open(audit_path, "w", encoding="utf-8") as f:
        json.dump(audit, f, indent=2)
    print(f"HQ_INTERIOR_AUDIT: status={audit['status']} | verts={int_verts_checked} | pokes={len(poke_violations)} | blocked={len(blocked_portals)}", flush=True)
    if poke_violations:
        print("  POKES:", poke_violations[:8], flush=True)
    if blocked_portals:
        print("  BLOCKED:", blocked_portals, flush=True)

    # 5. ADD INTERIOR QA STUDIO LIGHTS & RENDER 6 KEY CHECKPOINT SHOTS WITH DEKAMASTER!
    col_qa = bpy.data.collections.new("QA_Interior_LightsCams")
    scene.collection.children.link(col_qa)
    # Interior fill lights for Cycles clarity
    light_specs = [
        ("L_F1_Front",  (+6.44, -18.0, 3.6),  260, 0.8, (0.85, 0.94, 1.0)),
        ("L_F1_LobA",   (0.0,   -5.5,  3.8),  900, 1.4, (0.88, 0.95, 1.0)),
        ("L_F1_LobB",   (-5.0,  +2.5,  3.8),  650, 1.2, (0.88, 0.95, 1.0)),
        ("L_F1_LobC",   (+5.5,  +2.5,  3.8),  650, 1.2, (0.85, 0.96, 1.0)),
        ("L_Stair_Mid", (-7.4,  +7.4, 14.5),  520, 0.9, (0.82, 0.95, 1.0)),
        ("L_F3_Mid",    (0.0,   -3.0, 31.4), 1100, 1.5, (0.88, 0.95, 1.0)),
        ("L_F3_Rear",   (+3.0,  +3.5, 31.4),  650, 1.2, (0.86, 0.95, 1.0)),
        ("L_F4_AtrA",   (0.0,   -6.5, 44.5), 1100, 1.6, (0.84, 0.94, 1.0)),
        ("L_F4_AtrB",   (+3.0,  +2.0, 44.0),  650, 1.2, (0.86, 0.95, 1.0)),
        ("L_F5_Vest",   (-5.4,  +0.8, 50.6),  480, 0.8, (0.90, 0.96, 1.0)),
        ("L_F5_Gal",    (+1.5,  +4.9, 50.6),  520, 0.9, (0.90, 0.96, 1.0)),
        ("L_F5_Cockpit",(0.0,   -0.2, 50.6),  460, 0.8, (0.82, 0.96, 1.0)),
    ]
    for ln, loc, en, rad, col_rgb in light_specs:
        add_int_point_light(ln, loc, en, rad, col_rgb, col_qa)

    # Slightly slide open front small doors for Shot 1 & Shot 2 visual clarity
    for o in bpy.data.objects:
        if o.name.startswith("DoorFront_") and o.name.endswith("_L"):
            o.location.x -= 0.72
        elif o.name.startswith("DoorFront_") and o.name.endswith("_R"):
            o.location.x += 0.72

    shots = [
        ("01_ext_small_door.png",   "1. Small Entry Door (1.8m DekaMaster vs 68m HQ)", (+3.8, -32.2, 2.2),  (+6.2, -21.8, 3.6),  28.0, (+6.44, -24.2, 0.02), 180.0),
        ("02_f1_lobby.png",         "2. F1 Security Lobby (0m · Stairs L / Lift R)",   (-3.6,  -9.4, 2.4),  (+1.6,  +4.2, 1.7),  22.0, (+0.4,  -4.6,  0.02), 170.0),
        ("03_stairwell_climb.png",  "3. Walkable Switchback Stairwell (Z=12..16m)",    (-5.55, +4.7, 13.9), (-8.5,  +9.0, 13.3), 22.0, (-8.5,  +7.2, 12.90), 180.0),
        ("04_f3_dekaroom.png",      "4. F3 Tactical DekaRoom (28m · Table & Lift)",    (-7.8,  +4.2, 30.6), (+2.2,  -5.6, 29.4), 21.0, (+0.0,  +0.6, 28.00),   0.0),
        ("05_f4_atrium_deck.png",   "5. F4 Sloped Sapphire Atrium Deck (40m)",         (-6.8,  +3.2, 42.6), (+2.2, -12.6, 41.4), 22.0, (0.0,   -8.5, 40.00),   0.0),
        ("06_f5_cockpit_entry.png", "6. F5 Vestibule -> Open Shutter -> Cockpit (48m)",(-6.9,  -0.9, 49.85),(-0.4,  +0.2, 49.25),22.0, (-4.25, +0.24, 48.02), +90.0),
    ]

    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x = 800
    scene.render.resolution_y = 500
    scene.render.resolution_percentage = 100

    rendered = []
    for fname, title, cam_loc, cam_tgt, lens, dm_loc, dm_yaw_deg in shots:
        t0 = time.time()
        if dm_arm:
            dm_arm.location = Vector(dm_loc)
            dm_arm.rotation_euler = Euler((0.0, 0.0, math.radians(dm_yaw_deg)), "XYZ")
            bpy.context.view_layer.update()
        cam = add_cam("Cam_" + fname, cam_loc, cam_tgt, lens, col_qa)
        scene.camera = cam
        out_p = os.path.join(REND_DIR, fname)
        scene.render.filepath = out_p
        bpy.ops.render.render(write_still=True)
        rendered.append((out_p, title))
        print(f"RENDERED_INT_QA: {fname} in {time.time() - t0:.1f}s", flush=True)

    # Stitch 2x3 contact sheet via system python3 (has Pillow)
    sheet_path = os.path.join(REND_DIR, "qa_hq_interior_6angle.png")
    stitch_code = f"""
import json
from PIL import Image, ImageDraw, ImageFont
items = {json.dumps(rendered)}
status = {json.dumps(audit['status'])}
tw, th = 800, 500
sheet = Image.new("RGB", (tw * 3, th * 2 + 64), (10, 14, 22))
dr = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 21)
    font_h = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 26)
except Exception:
    font = font_h = ImageFont.load_default()
dr.text((24, 16), f"DEKABASE HQ FORM 1 — 5-FLOOR WALKABLE INTERIOR + SMALL DOORS + COCKPIT DOCK (AUDIT: {{status}})", font=font_h, fill=(115, 228, 255))
for i, (p, title) in enumerate(items):
    im = Image.open(p).convert("RGB")
    x0 = (i % 3) * tw
    y0 = 64 + (i // 3) * th
    sheet.paste(im, (x0, y0))
    dr.rectangle((x0, y0, x0 + tw, y0 + 36), fill=(8, 16, 30))
    dr.text((x0 + 12, y0 + 6), title, font=font, fill=(240, 248, 255))
sheet.save({json.dumps(sheet_path)})
"""
    subprocess.run(["python3", "-c", stitch_code], check=True)
    print(f"SHEET_OK: {sheet_path}", flush=True)


if __name__ == "__main__":
    main()
