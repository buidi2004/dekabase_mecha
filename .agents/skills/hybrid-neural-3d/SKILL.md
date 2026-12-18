---
name: hybrid-neural-3d
description: Hybrid Cloud ZeroGPU Neural Image-to-3D (Hunyuan3D-2 / TripoSG / HoloPart) + Blender Hard-Surface CAD assembly workflow using 0 local VRAM and $0 cost. Use whenever building detailed mechs, characters, helmets, crests, or organic hero props on low-VRAM GPUs (4-6GB) by generating sculpted organic sub-parts on Hugging Face A10G ZeroGPU and fusing them cleanly onto CAD-calibrated Blender rigs.
---

# Hybrid Neural-3D (ZeroGPU Cloud) + Blender Hard-Surface CAD Workflow

## When to Use This Workflow
Pure `bpy` / CAD code excels at symmetrical mechanical frames, hinges, pistons, flat armor, glowing optics, and NLA animation rigs, but produces blocky "Lego-like" silhouettes on organic/sculpted hero details (helmets, animal crests, sculpted badges, curved character faces). Conversely, pure Image-to-3D produces fused single-blob meshes with distorted mechanical proportions and unusable rigs.

**Rule of Division:**
1. **Mechanical Body, Joints, Optics & Rig (`bpy` + CAD validation):** Build all structural hulls, hinges, treads, glowing translucent beacons, and armatures in Blender with exact metric scale, `0` BVH joint overlap, and Silhouette IoU calibration (`>= 0.85-0.90`).
2. **Organic / Sculpted Hero Sub-Parts (Cloud ZeroGPU Neural 3D):** Crop isolated, clean high-resolution studio photos of ONLY the target sculpted part (e.g., helmet/head, canine crest bas-relief, curved shoulder cowl) and generate high-detail sculpted `.glb` geometry on free **NVIDIA A10G ZeroGPU Spaces** (`0 local VRAM`, `0 GB local model weights`).
3. **Blender Fusion, Symmetrization & Lookdev:** Import the neural `.glb`, bisect/mirror across `X = 0` for exact CAD L/R symmetry, decimate cleanly to game budget, align strictly to the parent bone (`parent_rigid_to_bone`), overlay crisp physical Blender optics/text (`Mat_Siren_Red`, `Mat_Eyes_Glow`, `3D S.P.D/POLICE`), and verify with 8-zone photo comparison + Godot round-trip!

## Zero-VRAM CLI Bridge (`tools/hf_neural_3d.py`)

Runs via lightweight `uv run --with gradio_client` (~5 MB, zero local PyTorch/CUDA bloat):

- **TripoSG (Rectified-Flow sculpted mesh — fast, ultra-clean edges):**
  ```bash
  uv run --with gradio_client python tools/hf_neural_3d.py \
    --backend triposg --image assets/neural_inputs/part.png \
    --out assets/neural_parts/part.glb --steps 40 --faces 35000
  ```
- **Hunyuan3D-2 (Single-View or Multi-View Front/Back/Left/Right + optional PBR texture):**
  ```bash
  uv run --with gradio_client python tools/hf_neural_3d.py \
    --backend hunyuan2 --image assets/neural_inputs/part.png \
    --out assets/neural_parts/part.glb --steps 30 --octree 304 --texture
  ```
- **Quota Tip:** Set a free Hugging Face `READ` token in `HF_TOKEN` or `~/.cache/huggingface/token` (or connect `https://huggingface.co/mcp` in `~/.gemini/config/mcp_config.json`) for 5x higher daily ZeroGPU quota.

## Mandatory Pre-Generation Input Checklist
Before calling `hf_neural_3d.py`:
- Crop tightly to ONLY the single sub-part being sculpted (mask out torso/shoulders/background clutter with pure white `(255,255,255)`).
- Prefer a crisp 3/4 or straight-front studio photo (`>= 512px`) where both depth and frontal silhouette read clearly.
- Keep local disk safe: never download 10GB+ local checkpoints when `< 20 GB` free SSD or `< 8 GB` VRAM.

## Mandatory Post-Import Blender Integration Gate
1. Import `.glb` into an isolated staging collection and render a quick 4-angle check (`front/side/back/34`) to verify orientation (`-Y` Front, `+Z` Up).
2. Clean & Symmetrize: apply transforms, remove loose islands, optionally `BISECT` + `MIRROR` on `X = 0` for exact symmetrical helmets/crests, decimate to `4k-15k` faces, smooth-shade with `WeightedNormal`.
3. Material & Optical Fusion: either preserve clean baked neural albedo on sculpted surfaces OR project/assign calibrated Tokusatsu PBR materials (`Mat_Anubicium_White`, `Mat_Anubicium_Black`) while keeping physical Blender glowing optics (ruby visor, translucent patolamps, metallic chrome trims) so nothing looks blurry.
4. Re-run `blender_cad_precision_audit.py` + `blender_export_glb.py` + Godot 4.8 live capture.
