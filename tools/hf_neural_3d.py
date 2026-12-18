#!/usr/bin/env python3
"""Hybrid Cloud ZeroGPU Neural Image-to-3D Bridge for Blender & Antigravity (0 local VRAM, $0).

Calls live public NVIDIA A10G ZeroGPU Spaces via lightweight gradio_client (no local PyTorch/CUDA weights!):
- `hunyuan2`   : tencent/Hunyuan3D-2 (supports single-image OR multi-view front/back/left/right + texture!)
- `hunyuan21`  : tencent/Hunyuan3D-2.1 (PBR textured mesh)
- `triposg`    : VAST-AI/TripoSG (Tripo AI Rectified-Flow high-detail sculptor + optional texture)
- `holopart`   : VAST-AI/HoloPart (auto part-segmentation + occluded geometry completion)

Usage:
    uv run --with gradio_client python tools/hf_neural_3d.py --backend hunyuan2 --image head.png --out head.glb --texture
    uv run --with gradio_client python tools/hf_neural_3d.py --backend triposg --image badge.png --out badge.glb --faces 30000
"""

import argparse
import os
import shutil
import sys
from gradio_client import Client, handle_file


def get_hf_token():
    tok = os.environ.get("HF_TOKEN") or os.environ.get("HUGGINGFACE_HUB_TOKEN")
    if tok:
        return tok.strip()
    p = os.path.expanduser("~/.cache/huggingface/token")
    if os.path.exists(p):
        return open(p).read().strip()
    return None


def extract_path(val):
    """Extract local filepath from Gradio return value (str, dict, or tuple)."""
    if isinstance(val, str) and os.path.exists(val):
        return val
    if isinstance(val, dict):
        for k in ("path", "value", "url"):
            if k in val and isinstance(val[k], str) and os.path.exists(val[k]):
                return val[k]
    if isinstance(val, (list, tuple)):
        for item in val:
            p = extract_path(item)
            if p:
                return p
    return None


def run_hunyuan2(args, token):
    print("[ZeroGPU A10G] Connecting to tencent/Hunyuan3D-2 ...")
    client = Client("tencent/Hunyuan3D-2", token=token)
    img = handle_file(args.image) if args.image else None
    mv_f = handle_file(args.mv_front) if args.mv_front else None
    mv_b = handle_file(args.mv_back) if args.mv_back else None
    mv_l = handle_file(args.mv_left) if args.mv_left else None
    mv_r = handle_file(args.mv_right) if args.mv_right else None

    ep = "/generation_all" if args.texture else "/shape_generation"
    print(f"[ZeroGPU A10G] Running {ep} (steps={args.steps}, octree={args.octree}, rembg={not args.no_rembg}) ...")
    res = client.predict(
        caption=args.caption,
        image=img,
        mv_image_front=mv_f,
        mv_image_back=mv_b,
        mv_image_left=mv_l,
        mv_image_right=mv_r,
        steps=args.steps,
        guidance_scale=args.guidance,
        seed=args.seed,
        octree_resolution=args.octree,
        check_box_rembg=(not args.no_rembg),
        num_chunks=8000,
        randomize_seed=False,
        api_name=ep,
    )
    print("[ZeroGPU A10G] Raw result:", res)
    # In /generation_all, res[0] is white mesh, res[1] is textured GLB!
    if args.texture and isinstance(res, (list, tuple)) and len(res) >= 2:
        p = extract_path(res[1]) or extract_path(res[0])
    else:
        p = extract_path(res)
    if not p:
        raise RuntimeError(f"Could not find output mesh file in result: {res}")
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    shutil.copy2(p, args.out)
    print(f"NEURAL_3D_OK: {args.out} ({os.path.getsize(args.out)/1024:.1f} KB)")
    # Also save untextured high-res white mesh alongside if /generation_all returned both
    if args.texture and isinstance(res, (list, tuple)):
        p_white = extract_path(res[0])
        if p_white and p_white != p:
            w_out = os.path.splitext(args.out)[0] + "_white.glb"
            shutil.copy2(p_white, w_out)
            print(f"NEURAL_3D_WHITE_OK: {w_out} ({os.path.getsize(w_out)/1024:.1f} KB)")


def run_triposg(args, token):
    print("[ZeroGPU A10G] Connecting to VAST-AI/TripoSG ...")
    client = Client("VAST-AI/TripoSG", token=token)
    img_in = handle_file(args.image)
    if not args.no_rembg:
        print("[ZeroGPU A10G] Running TripoSG /run_segmentation ...")
        seg = client.predict(image=img_in, api_name="/run_segmentation")
        seg_p = extract_path(seg)
        if seg_p:
            img_in = handle_file(seg_p)
    print(f"[ZeroGPU A10G] Running TripoSG /image_to_3d (steps={args.steps}, faces={args.faces}) ...")
    res = client.predict(
        image=img_in,
        seed=args.seed,
        num_inference_steps=args.steps,
        guidance_scale=args.guidance,
        simplify=True,
        target_face_num=args.faces,
        api_name="/image_to_3d",
    )
    p = extract_path(res)
    if not p:
        raise RuntimeError(f"Could not find TripoSG output GLB in result: {res}")
    if args.texture:
        print("[ZeroGPU A10G] Running TripoSG /run_texture ...")
        tex_res = client.predict(image=img_in, mesh_path=handle_file(p), seed=args.seed, api_name="/run_texture")
        tp = extract_path(tex_res)
        if tp:
            os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
            shutil.copy2(p, os.path.splitext(args.out)[0] + "_white.glb")
            p = tp
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    shutil.copy2(p, args.out)
    print(f"NEURAL_3D_OK: {args.out} ({os.path.getsize(args.out)/1024:.1f} KB)")


def run_hunyuan21(args, token):
    print("[ZeroGPU A10G] Connecting to tencent/Hunyuan3D-2.1 ...")
    client = Client("tencent/Hunyuan3D-2.1", token=token)
    img = handle_file(args.image) if args.image else None
    mv_f = handle_file(args.mv_front) if args.mv_front else None
    mv_b = handle_file(args.mv_back) if args.mv_back else None
    mv_l = handle_file(args.mv_left) if args.mv_left else None
    mv_r = handle_file(args.mv_right) if args.mv_right else None
    ep = "/generation_all" if args.texture else "/shape_generation"
    print(f"[ZeroGPU A10G] Running Hunyuan3D-2.1 {ep} (steps={args.steps}, octree={args.octree}) ...")
    res = client.predict(
        image=img,
        mv_image_front=mv_f,
        mv_image_back=mv_b,
        mv_image_left=mv_l,
        mv_image_right=mv_r,
        steps=args.steps,
        guidance_scale=args.guidance,
        seed=args.seed,
        octree_resolution=args.octree,
        check_box_rembg=(not args.no_rembg),
        num_chunks=8000,
        randomize_seed=False,
        api_name=ep,
    )
    if args.texture and isinstance(res, (list, tuple)) and len(res) >= 2:
        p = extract_path(res[1]) or extract_path(res[0])
    else:
        p = extract_path(res)
    if not p:
        raise RuntimeError(f"No output GLB in Hunyuan3D-2.1 result: {res}")
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    shutil.copy2(p, args.out)
    print(f"NEURAL_3D_OK: {args.out} ({os.path.getsize(args.out)/1024:.1f} KB)")


def run_trellis(args, token):
    print("[ZeroGPU A10G] Connecting to trellis-community/TRELLIS ...")
    client = Client("trellis-community/TRELLIS", token=token)
    client.predict(api_name="/start_session")
    img_in = handle_file(args.image)
    if not args.no_rembg:
        pre = client.predict(image=img_in, api_name="/preprocess_image")
        pp = extract_path(pre)
        if pp:
            img_in = handle_file(pp)
    print("[ZeroGPU A10G] Running TRELLIS /generate_and_extract_glb (1024px PBR) ...")
    res = client.predict(
        image=img_in,
        multiimages=[],
        seed=args.seed,
        ss_guidance_strength=7.5,
        ss_sampling_steps=12,
        slat_guidance_strength=3.0,
        slat_sampling_steps=12,
        multiimage_algo="stochastic",
        mesh_simplify=0.95,
        texture_size=1024,
        api_name="/generate_and_extract_glb",
    )
    p = extract_path(res[2]) if isinstance(res, (list, tuple)) and len(res) >= 3 else extract_path(res)
    if not p:
        raise RuntimeError(f"No GLB in TRELLIS result: {res}")
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    shutil.copy2(p, args.out)
    print(f"NEURAL_3D_OK: {args.out} ({os.path.getsize(args.out)/1024:.1f} KB)")


def main():
    ap = argparse.ArgumentParser(description="Cloud ZeroGPU Neural 3D Generator (0 local VRAM)")
    ap.add_argument("--backend", choices=["hunyuan2", "hunyuan21", "trellis", "triposg"], default="hunyuan2")
    ap.add_argument("--image", help="Primary input image path")
    ap.add_argument("--mv-front", help="Multi-view Front image (hunyuan2)")
    ap.add_argument("--mv-back", help="Multi-view Back image (hunyuan2)")
    ap.add_argument("--mv-left", help="Multi-view Left image (hunyuan2)")
    ap.add_argument("--mv-right", help="Multi-view Right image (hunyuan2)")
    ap.add_argument("--caption", default=None)
    ap.add_argument("--out", required=True, help="Output .glb path")
    ap.add_argument("--texture", action="store_true", help="Also generate baked PBR texture")
    ap.add_argument("--steps", type=int, default=35)
    ap.add_argument("--guidance", type=float, default=6.5)
    ap.add_argument("--octree", type=int, default=304)
    ap.add_argument("--faces", type=int, default=35000)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--no-rembg", action="store_true")
    args = ap.parse_args()

    token = get_hf_token()
    print(f"[Auth] HF token detected: {bool(token)}")
    if args.backend == "hunyuan2":
        run_hunyuan2(args, token)
    elif args.backend == "hunyuan21":
        run_hunyuan21(args, token)
    elif args.backend == "trellis":
        run_trellis(args, token)
    else:
        run_triposg(args, token)


if __name__ == "__main__":
    main()
