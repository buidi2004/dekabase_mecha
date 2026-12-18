#!/usr/bin/env python3
"""Stage 1 — Cloud ZeroGPU Neural 3D Proxy Fetcher (0 local VRAM, $0).

Connects to Hugging Face Spaces via gradio_client using persisted HF_TOKEN
(env var, ~/.cache/huggingface/token, or ~/.config/environment.d/hf_token.conf)
and downloads a clean reference .glb proxy mesh for Stage 2 landmark extraction.

Backends:
  - trellis2   : microsoft/TRELLIS.2 (fallback: trellis-community/TRELLIS)
  - hunyuan21  : tencent/Hunyuan3D-2.1 (Shape + optional PBR)
  - hunyuan2   : tencent/Hunyuan3D-2 (single or multi-view)
  - partpacker : nvidia/PartPacker (auto part-level separation)
"""

from __future__ import annotations

import argparse
import inspect
import json
import os
import shutil
import sys
from pathlib import Path
from typing import Any

from gradio_client import Client, handle_file

SPACES: dict[str, str] = {
    "trellis2": "microsoft/TRELLIS.2",
    "trellis": "trellis-community/TRELLIS",
    "hunyuan21": "tencent/Hunyuan3D-2.1",
    "hunyuan2": "tencent/Hunyuan3D-2",
    "partpacker": "nvidia/PartPacker",
    "holopart": "VAST-AI/HoloPart",
    "partcrafter": "wgsxm/PartCrafter",
}

FALLBACK_CHAIN: dict[str, list[str]] = {
    "trellis2": ["trellis2", "hunyuan21", "hunyuan2"],
    "trellis": ["trellis", "hunyuan21", "hunyuan2"],
    "hunyuan21": ["hunyuan21", "hunyuan2"],
    "hunyuan2": ["hunyuan2"],
    "partpacker": ["partpacker", "holopart", "partcrafter"],
    "holopart": ["holopart", "partcrafter", "partpacker"],
    "partcrafter": ["partcrafter", "holopart", "partpacker"],
}

MESH_EXTS = (".glb", ".gltf", ".obj", ".ply")


def resolve_hf_token(cli_token: str | None = None) -> tuple[str | None, str]:
    """Locate HF_TOKEN cleanly without ever echoing secrets."""
    if cli_token and cli_token.strip():
        return cli_token.strip(), "cli"

    for env_key in ("HF_TOKEN", "HUGGINGFACE_HUB_TOKEN", "HUGGINGFACE_TOKEN"):
        val = os.environ.get(env_key, "").strip()
        if val:
            return val, f"env:{env_key}"

    cache_tok = Path.home() / ".cache" / "huggingface" / "token"
    if cache_tok.is_file():
        val = cache_tok.read_text(encoding="utf-8").strip()
        if val:
            return val, "cache:~/.cache/huggingface/token"

    env_d = Path.home() / ".config" / "environment.d" / "hf_token.conf"
    if env_d.is_file():
        for line in env_d.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("HF_TOKEN="):
                val = line.split("=", 1)[1].strip().strip('"').strip("'")
                if val:
                    return val, "env.d:hf_token.conf"

    return None, "guest"


def make_client(space_id: str, token: str | None) -> Client:
    """Create gradio_client.Client compatible with both v1 (hf_token=) and v2 (token=)."""
    sig = inspect.signature(Client.__init__).parameters
    kwargs: dict[str, Any] = {}
    if token:
        if "token" in sig:
            kwargs["token"] = token
        elif "hf_token" in sig:
            kwargs["hf_token"] = token
    return Client(space_id, **kwargs)


def extract_mesh_paths(result: Any) -> list[str]:
    """Recursively collect all existing local .glb/.gltf/.obj paths in Gradio output."""
    found: list[str] = []

    def _walk(obj: Any) -> None:
        if isinstance(obj, str):
            low = obj.lower()
            if low.endswith(MESH_EXTS) and os.path.exists(obj):
                if obj not in found:
                    found.append(obj)
        elif isinstance(obj, dict):
            for key in ("value", "path", "url"):
                if key in obj:
                    _walk(obj[key])
            for val in obj.values():
                _walk(val)
        elif isinstance(obj, (list, tuple)):
            for item in obj:
                _walk(item)

    _walk(result)
    return found


def extract_image_path(result: Any) -> str | None:
    """Find first existing image path returned by a preprocess endpoint."""
    if isinstance(result, str) and os.path.exists(result):
        if result.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
            return result
    if isinstance(result, dict):
        for k in ("path", "value", "url"):
            p = extract_image_path(result.get(k))
            if p:
                return p
        for v in result.values():
            p = extract_image_path(v)
            if p:
                return p
    if isinstance(result, (list, tuple)):
        for item in result:
            p = extract_image_path(item)
            if p:
                return p
    return None


def _build_schema_kwargs(ep_spec: dict[str, Any], image_file: Any, seed: int) -> dict[str, Any]:
    """Map an input image + safe defaults dynamically onto any Gradio endpoint schema."""
    kwargs: dict[str, Any] = {}
    image_bound = False
    for param in ep_spec.get("parameters", []):
        pname = param.get("parameter_name")
        if not pname:
            continue
        comp = (param.get("component") or "").lower()
        ptype = (param.get("python_type", {}).get("type") or "").lower()
        has_default = param.get("parameter_has_default", False)
        default_val = param.get("parameter_default")

        if (not image_bound) and (
            "image" in comp
            or "file" in comp
            or "filepath" in ptype
            or pname in ("image", "input", "input_image", "img")
        ):
            kwargs[pname] = image_file
            image_bound = True
        elif pname == "seed":
            kwargs[pname] = seed
        elif has_default:
            kwargs[pname] = default_val
    return kwargs


def inspect_space_endpoints(backend: str, token: str | None, source: str) -> dict[str, Any]:
    """Connect authenticated and inspect active Gradio endpoints (0 GPU quota burned)."""
    space_id = SPACES[backend]
    print(f"[NeuralProxy] Checking {space_id} (HF_TOKEN={'SET' if token else 'GUEST'}, source={source}) ...")
    client = make_client(space_id, token)
    api_info = client.view_api(return_format="dict")
    named = api_info.get("named_endpoints", {})
    summary = {
        "backend": backend,
        "space_id": space_id,
        "authenticated": bool(token),
        "token_source": source,
        "named_endpoints": {
            ep: [p.get("parameter_name") for p in spec.get("parameters", [])]
            for ep, spec in named.items()
        },
    }
    print(json.dumps(summary, indent=2))
    return summary


def run_backend(backend: str, args: argparse.Namespace, token: str | None, source: str) -> str:
    """Execute one cloud backend and return local temp mesh path."""
    space_id = SPACES[backend]
    print(f"[NeuralProxy] Connecting to {space_id} (HF_TOKEN={'SET' if token else 'GUEST'}, source={source}) ...")
    client = make_client(space_id, token)
    api_info = client.view_api(return_format="dict")
    named: dict[str, Any] = api_info.get("named_endpoints", {})
    endpoints = list(named.keys())
    print(f"[NeuralProxy] {space_id} endpoints: {endpoints}")

    img_handle = handle_file(args.image)

    if backend in ("hunyuan21", "hunyuan2"):
        ep = "/generation_all" if args.texture else "/shape_generation"
        if ep not in named:
            ep = "/generation_all" if "/generation_all" in named else endpoints[0]
        param_names = {p.get("parameter_name") for p in named[ep].get("parameters", [])}
        call_kwargs: dict[str, Any] = {}
        if "caption" in param_names:
            call_kwargs["caption"] = args.caption
        if "image" in param_names:
            call_kwargs["image"] = img_handle
        for mv_arg, mv_key in (
            (args.mv_front, "mv_image_front"),
            (args.mv_back, "mv_image_back"),
            (args.mv_left, "mv_image_left"),
            (args.mv_right, "mv_image_right"),
        ):
            if mv_key in param_names:
                call_kwargs[mv_key] = handle_file(mv_arg) if mv_arg else None
        for k, v in (
            ("steps", args.steps),
            ("guidance_scale", args.guidance),
            ("seed", args.seed),
            ("octree_resolution", args.octree),
            ("check_box_rembg", not args.no_rembg),
            ("num_chunks", 8000),
            ("randomize_seed", False),
        ):
            if k in param_names:
                call_kwargs[k] = v
        print(f"[NeuralProxy] Invoking {space_id} {ep} ...")
        res = client.predict(**call_kwargs, api_name=ep)
        paths = extract_mesh_paths(res)
        if not paths:
            raise RuntimeError(f"No mesh file returned by {space_id} {ep}: {res}")
        # Prefer textured mesh (usually index 1) when --texture is requested
        if args.texture and len(paths) >= 2:
            return paths[1]
        return paths[0]

    if backend in ("trellis2", "trellis"):
        if "/start_session" in named:
            client.predict(api_name="/start_session")
        if (not args.no_rembg) and "/preprocess_image" in named:
            pre_kw = _build_schema_kwargs(named["/preprocess_image"], img_handle, args.seed)
            pre_res = client.predict(**pre_kw, api_name="/preprocess_image")
            pre_img = extract_image_path(pre_res)
            if pre_img:
                img_handle = handle_file(pre_img)

        for direct_ep in ("/generate_glb", "/generate_and_extract_glb"):
            if direct_ep in named:
                kw = _build_schema_kwargs(named[direct_ep], img_handle, args.seed)
                print(f"[NeuralProxy] Invoking {space_id} {direct_ep} ...")
                res = client.predict(**kw, api_name=direct_ep)
                paths = extract_mesh_paths(res)
                if paths:
                    return paths[-1]

        gen_ep = next((e for e in ("/image_to_3d", "/generate_3d", "/run") if e in named), None)
        if gen_ep is None:
            gen_ep = next(
                (
                    e
                    for e in endpoints
                    if not any(skip in e for skip in ("extract", "session", "preprocess", "start_generation", "lambda"))
                ),
                endpoints[0],
            )
        kw = _build_schema_kwargs(named[gen_ep], img_handle, args.seed)
        print(f"[NeuralProxy] Invoking {space_id} {gen_ep} ...")
        res = client.predict(**kw, api_name=gen_ep)
        paths = extract_mesh_paths(res)
        if paths:
            return paths[-1]

        ext_ep = next((e for e in ("/extract_glb", "/export_glb") if e in named), None)
        if ext_ep:
            ext_kw = _build_schema_kwargs(named[ext_ep], img_handle, args.seed)
            print(f"[NeuralProxy] Invoking {space_id} {ext_ep} ...")
            res = client.predict(**ext_kw, api_name=ext_ep)
            paths = extract_mesh_paths(res)
            if paths:
                return paths[-1]
        raise RuntimeError(f"No mesh file returned by {space_id}: {res}")

    # Generic / PartPacker / HoloPart schema-driven execution
    if "/start_session" in named:
        client.predict(api_name="/start_session")
    target_ep = next(
        (e for e in endpoints if any(k in e.lower() for k in ("run_full", "process", "generate", "predict", "run", "pack", "3d"))),
        endpoints[0],
    )
    kw = _build_schema_kwargs(named[target_ep], img_handle, args.seed)
    print(f"[NeuralProxy] Invoking {space_id} {target_ep} ...")
    res = client.predict(**kw, api_name=target_ep)
    paths = extract_mesh_paths(res)
    if not paths:
        raise RuntimeError(f"No mesh file returned by {space_id} {target_ep}: {res}")
    return paths[0]


def main() -> int:
    parser = argparse.ArgumentParser(description="Stage 1 Cloud Neural 3D Proxy Fetcher (0 local VRAM)")
    parser.add_argument("--image", help="Clean input reference image (.png/.jpg)")
    parser.add_argument("--out", default="work/proxy_neural.glb", help="Destination .glb/.obj path")
    parser.add_argument("--backend", choices=list(SPACES.keys()), default="trellis2")
    parser.add_argument("--token", default=None, help="Optional HF token override (else auto-loaded)")
    parser.add_argument("--texture", action="store_true", help="Request PBR texture generation when supported")
    parser.add_argument("--mv-front", default=None)
    parser.add_argument("--mv-back", default=None)
    parser.add_argument("--mv-left", default=None)
    parser.add_argument("--mv-right", default=None)
    parser.add_argument("--caption", default=None)
    parser.add_argument("--steps", type=int, default=35)
    parser.add_argument("--guidance", type=float, default=6.5)
    parser.add_argument("--octree", type=int, default=304)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--no-rembg", action="store_true")
    parser.add_argument("--no-fallback", action="store_true", help="Disable automatic fallback chain on Space errors")
    parser.add_argument(
        "--check-endpoints",
        action="store_true",
        help="Verify authenticated Space connection and print live endpoints without consuming GPU quota",
    )
    args = parser.parse_args()

    token, source = resolve_hf_token(args.token)
    if args.check_endpoints:
        inspect_space_endpoints(args.backend, token, source)
        return 0

    if not args.image:
        parser.error("--image is required unless --check-endpoints is set.")
    if not os.path.isfile(args.image):
        print(f"[NeuralProxy] ERROR: Reference image not found: {args.image}", file=sys.stderr)
        return 2

    chain = [args.backend] if args.no_fallback else FALLBACK_CHAIN.get(args.backend, [args.backend])
    errors: list[str] = []

    for cand in chain:
        try:
            mesh_src = run_backend(cand, args, token, source)
            out_file = Path(args.out)
            out_file.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(mesh_src, out_file)
            size_mb = out_file.stat().st_size / 1e6
            print(f"NEURAL_PROXY_OK: backend={cand} space={SPACES[cand]} out={out_file} size_mb={size_mb:.2f}")
            return 0
        except Exception as exc:
            msg = f"{cand} ({SPACES[cand]}): {exc}"
            errors.append(msg)
            print(f"[NeuralProxy] WARN backend failed -> {msg}", file=sys.stderr)

    print("[NeuralProxy] ERROR: All candidate backends failed:", file=sys.stderr)
    for err in errors:
        print(f"  - {err}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
