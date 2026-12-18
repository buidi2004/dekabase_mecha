# Workspace Mandatory Rule — Priority 5-Stage `neural-cad-3d` Pipeline

For ALL 3D modeling, mecha, character, prop, and Godot `.glb` tasks in this repository, **ALWAYS** load `.agents/skills/neural-cad-3d/SKILL.md` FIRST and strictly execute the 5-stage closed loop:

1. **Stage 1 (Cloud Neural Proxy — 0 Local VRAM):** Run `tools/fetch_neural_proxy.py` (`trellis2`, `hunyuan21`, `hunyuan2`, or `partpacker`, authenticated via `HF_TOKEN`) or inspect any user-supplied `.glb` up close with raking oblique light + vertex depth measurement.
2. **Stage 2 (3D Landmark Extraction — Zero Guessing):** Run `tools/proxy_landmark_and_bvh_probe.py --extract-landmarks` to output `work/proxy_landmarks.json` before writing any Blender `bmesh` code.
3. **Stage 3 (Hybrid CAD + Micro-Bake):** Build crisp manifold multi-tier CAD for hard-surface/articulated parts; bake 2K Normal/AO/Curvature (`--bake-subpart`) for organic sculpted reliefs; project crisp 2K vector/PIL textures for decals/foils.
4. **Stage 4 (Spatial Oracle QA — Math First, VLM Second):** Run `tools/spatial_qa_oracle.py` (2D XOR + Canny Edge + missing/excess bboxes) AND `tools/proxy_landmark_and_bvh_probe.py --bvh-probe` (3D `BVHTree` depth hotspots) before VLM visual audit. Never declare `SHIP` with unresolved >3% depth hotspots, `HIGH`/`MED` visual defects, or BVH overlaps.
5. **Stage 5 (Game-Ready Export & Godot 4.x Verification):** Strip `_NEURAL_PROXY`, pack ORM PBR textures, export `assets/models/<name>.glb`, and verify via live Godot 4.x Vulkan capture (`err=0`).
