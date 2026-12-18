---
name: neural-cad-3d
description: MANDATORY HIGHEST-PRIORITY Hybrid Neural-Proxy + Parametric CAD + Spatial Oracle 5-stage 3D pipeline for hard-surface mecha, characters, vehicles, props, and Godot-ready GLB assets. ALWAYS use whenever modeling or refining 3D assets from reference photos to achieve Tripo/Hunyuan/TRELLIS visual accuracy with clean articulated game topology.
---

# Neural-Guided Parametric 3D Pipeline (Web-AI Parity + Game-Ready)

**MANDATORY PRIORITY PROTOCOL:** NEVER guess complex 3D proportions, depths, offsets, or sculpted reliefs blindly from 2D photos. ALWAYS execute this 5-stage closed loop on EVERY 3D modeling or overhaul task from reference images.

## Hardware Guardrail (Low-VRAM Local Machine — GTX 1650 4GB)
- NEVER run local multi-billion-parameter 3D diffusion weights (`Hunyuan3D` / `TRELLIS` / `PartCrafter`) on local 4GB–6GB VRAM GPUs.
- ALWAYS offload Stage 1 & 2 neural inference to cloud Hugging Face Spaces via `tools/fetch_neural_proxy.py` (or global `~/.gemini/config/skills/neural-cad-3d/scripts/fetch_neural_proxy.py`), authenticated via `HF_TOKEN` (auto-loaded from `$HF_TOKEN` or `~/.cache/huggingface/token`).
- Keep local Blender CPU/GPU exclusively for CAD `bmesh`, Retopology (`im-remesh` / sharp-preserving Decimate), Cycles 2K Baking, and Godot `.glb` export.

---

## Stage 1 — Multi-View Prep & Cloud Neural Proxy Acquisition
1. Inspect all reference images (`front`, `3/4`, `side`, `back`). Crop cleanly with background removed (PNG) if needed.
2. Run Cloud Neural Proxy generation (uses 0 local VRAM, `$0` cost):
   ```bash
   python3 tools/fetch_neural_proxy.py --image <front_clean.png> --out work/proxy_neural.glb --backend trellis2
   ```
   *(Backends: `trellis2` (`microsoft/TRELLIS.2`), `hunyuan21` (`tencent/Hunyuan3D-2.1`), `hunyuan2` (`tencent/Hunyuan3D-2`), `partpacker` (`nvidia/PartPacker`). Auto-fallback if a Space is busy.)*
3. If the subject needs automatic part separation (head, torso, arms, weapons), also run `--backend partpacker` to obtain `work/proxy_parts.glb`.
4. If the user already supplied a `.glb` reference sculpt, use it directly as `work/proxy_neural.glb` (ALWAYS inspect it up close with raking oblique lighting + numerical vertex-depth measurement — never dismiss from a zoomed-out flat render!).
5. Import `work/proxy_neural.glb` into Blender inside a hidden collection `_NEURAL_PROXY`, normalized to real-world target height (`Z = 0.000` ground contact, exact target meters).

---

## Stage 2 — 3D Coordinate & Cross-Section Extraction (Zero Guessing)
Before writing ANY `bmesh` / CAD geometry code:
1. Run the Blender Landmark & Relief Extractor on `work/proxy_neural.glb`:
   ```bash
   ~/.local/bin/blender --background --python-exit-code 1 --python tools/proxy_landmark_and_bvh_probe.py -- --extract-landmarks --proxy work/proxy_neural.glb --target-height <meters> --out work/proxy_landmarks.json
   ```
2. Inspect `work/proxy_landmarks.json` (horizontal cross-sections every 5% of height, bounding boxes, lateral/frontal relief protrusion depths in meters, and chamfer angles).
3. Use ONLY those measured 3D coordinates and real multi-tier relief depths as anchors for parametric Blender modeling — NEVER flatten deep 3D reliefs into 2D surface stickers.

---

## Stage 3 — Hybrid Assembly (Parametric CAD + Neural Micro-Bake)
Classify every sub-part into two tracks:
- **Track A (Hard-Surface Mechanical / Articulated Parts — Arms, Chest Doors, K-Truss, Legs, Hinges, Fenders):** Build crisp, manifold, zero-T-junction parametric CAD/`bmesh` geometry snapped to `work/proxy_landmarks.json` with true multi-tier relief depth, real mechanical standoffs/air gaps, chamfers, bevels, and `0`-collision `BVHTree` joints.
- **Track B (Complex Organic / Sculpted Reliefs — Emblems, Animal Heads, Helmets, Intricate Grilles):** Extract the localized sub-mesh from `_NEURAL_PROXY`, retopologize cleanly (`im-remesh` or sharp-preserving Decimate to target tri budget), and **Cycles Bake 2K Normal + AO + Curvature** onto the low-poly mesh via:
  ```bash
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/proxy_landmark_and_bvh_probe.py -- --bake-subpart --proxy work/proxy_neural.glb --out-dir work/baked_part --target-tris 8000
  ```
- **Decals & Logos (`S.P.D`, `POLICE`, Chest Foils):** NEVER let neural diffusion hallucinate text. Project crisp 2K vector/NumPy/PIL textures or orthographic photo crops onto clean planar UVs.

---

## Stage 4 — Spatial Oracle QA (Math First, VLM Second)
Before asking a VLM subagent to score aesthetics, ALWAYS run BOTH mathematical oracles:
1. **2D Silhouette XOR + Canny Edge Diff (`tools/spatial_qa_oracle.py`):**
   ```bash
   python3 tools/spatial_qa_oracle.py --ref <ref_ortho.png> --render <render_ortho.png> --out work/qa_oracle
   ```
   Computes exact `silhouette_iou`, `edge_f1`, color-coded XOR map (`White=Match`, `Green=MISSING_IN_3D`, `Red=EXCESS_IN_3D`), Canny edge overlay, and JSON normalized XYWH bounding boxes of the Top 5 missing/excess regions.
2. **3D Proxy Deviation Probe (`BVHTree` in `tools/proxy_landmark_and_bvh_probe.py`):**
   ```bash
   ~/.local/bin/blender --background <model.blend> --python-exit-code 1 --python tools/proxy_landmark_and_bvh_probe.py -- --bvh-probe --proxy work/proxy_neural.glb --collection <CollectionName> --out work/qa_hotspots.json
   ```
   Samples 2,000+ surface points across the CAD mesh, measures nearest-surface distance to `_NEURAL_PROXY`, and flags the **Top 5 XYZ hotspots** where depth/protrusion deviates > 3% of model width (immediately catching "flat slab" errors).
3. Pass `qa_oracle_board.png` (`_xor.png`, `_edges.png`), `qa_hotspots.json`, and the side-by-side macro comparison sheet to an independent `research` visual QA auditor.
4. **Strict SHIP Gate:** Do NOT declare `SHIP` until `silhouette_iou >= 0.90` (for matched ortho/crop views), `0 HIGH` / `0 MED` defects, and `0` joint BVH overlaps.

---

## Stage 5 — Game-Ready GLB & Engine Verification
1. Strip `_NEURAL_PROXY`, pack glTF-native ORM (`Occlusion-Roughness-Metallic`) 2K/1K PNG textures, verify triangle budget and bone names/animations, and export `assets/models/<name>.glb`.
2. Verify in live **Godot 4.x Vulkan Forward+** screenshot capture (`err=0`, zero grey fallback materials, zero inverted normals, zero UV corruption) before final sign-off.

---

## Global Fallback Script Paths
If working in a fresh repository without `tools/`, invoke the pre-installed global copies directly:
- `~/.gemini/config/skills/neural-cad-3d/scripts/fetch_neural_proxy.py`
- `~/.gemini/config/skills/neural-cad-3d/scripts/spatial_qa_oracle.py`
- `~/.gemini/config/skills/neural-cad-3d/scripts/proxy_landmark_and_bvh_probe.py`
