---
trigger: always_on
description: Mandatory highest-priority 5-stage Neural-CAD-3D + Spatial Oracle pipeline for ALL 3D modeling, mecha, character, prop, and Godot asset tasks.
---

# MANDATORY 3D PIPELINE PRIORITY RULE (`neural-cad-3d`)

Whenever the user asks to create, sculpt, rebuild, optimize, or refine ANY 3D asset (mecha, robot, character, helmet, vehicle, weapon, prop, or architecture) from reference images or `.glb` files, you **MUST** prioritize and load the **`neural-cad-3d`** skill FIRST and execute its full 5-stage closed loop:

1. **Stage 1 — Cloud Neural Proxy (0 Local VRAM):** Acquire a 3D neural reference proxy `.glb` via `fetch_neural_proxy.py` (`microsoft/TRELLIS.2`, `tencent/Hunyuan3D-2.1`, `tencent/Hunyuan3D-2`, or `nvidia/PartPacker` using persisted `HF_TOKEN`) — OR use the user's supplied `.glb` directly (always inspect up close with raking light + vertex depth measurement). NEVER run local multi-billion-parameter 3D diffusion weights on 4GB–6GB local VRAM.
2. **Stage 2 — 3D Landmark & Relief Extraction (Zero Guessing):** Run `proxy_landmark_and_bvh_probe.py --extract-landmarks` to measure exact 3D cross-sections, bounding boxes, and multi-tier protrusion depths (`work/proxy_landmarks.json`) BEFORE writing any Blender `bmesh`/CAD code.
3. **Stage 3 — Hybrid Assembly:** Build Track A hard-surface mechanical/articulated parts as crisp, manifold, zero-T-junction CAD with true multi-tier relief depth anchored to `proxy_landmarks.json`; bake Track B complex sculpted reliefs (`--bake-subpart` 2K Normal/AO/Curvature) onto clean low-poly meshes; keep decals/text (`S.P.D`, `POLICE`, foils) crisp 2K vector/PIL.
4. **Stage 4 — Spatial Oracle QA (Math First, VLM Second):** Run BOTH `spatial_qa_oracle.py` (2D Silhouette XOR + Canny Edge Diff + missing/excess bboxes) AND `proxy_landmark_and_bvh_probe.py --bvh-probe` (3D `BVHTree` surface deviation hotspots) BEFORE declaring visual QA `SHIP`. Fix all >3% flat-slab/depth hotspots and 0-overlap BVH checks.
5. **Stage 5 — Game-Ready GLB & Live Engine Check:** Strip `_NEURAL_PROXY`, pack glTF ORM 2K/1K PBR textures, export `.glb`, and verify in live **Godot 4.x Vulkan** screenshot capture (`err=0`, 0 grey fallback).

- **Project scripts:** `tools/fetch_neural_proxy.py`, `tools/spatial_qa_oracle.py`, `tools/proxy_landmark_and_bvh_probe.py`
- **Global fallback scripts:** `~/.gemini/config/skills/neural-cad-3d/scripts/`
