#!/usr/bin/env python3
"""Official Tripo3D OpenAPI & Direct-URL GLB Downloader (Stage 1 Neural Proxy Helper).

Supports documented, sanctioned download paths only:
  1) Official Tripo OpenAPI (v3 / v2) using `TRIPO_API_KEY` or `BLENDERMCP_TRIPO_API_KEY`.
  2) Direct signed `.glb` / `.fbx` / `.obj` asset URLs exported from Tripo Studio.

Usage:
  export TRIPO_API_KEY="tsk_..."
  python3 tools/download_tripo_model.py \
      "https://studio.tripo3d.ai/workspace/generate/...-ec47e05d-4776-4871-9861-8bd3750bd8cb" \
      --out work/neural_proxies/tripo_mecha.glb
"""

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

UUID_RE = re.compile(
    r"([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})"
)


def extract_task_id(source: str) -> str | None:
    matches = UUID_RE.findall(source)
    return matches[-1] if matches else None


def is_direct_model_url(source: str) -> bool:
    parsed = urllib.parse.urlparse(source)
    if parsed.scheme not in ("http", "https"):
        return False
    return parsed.path.lower().endswith((".glb", ".gltf", ".fbx", ".obj", ".usdz"))


def fetch_json(url: str, headers: dict[str, str], timeout: int = 30) -> tuple[int, dict | None, str]:
    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", "replace")
            try:
                return resp.status, json.loads(raw), ""
            except json.JSONDecodeError:
                return resp.status, None, f"Non-JSON response ({len(raw)} bytes)"
    except urllib.error.HTTPError as exc:
        body = ""
        try:
            body = exc.read(512).decode("utf-8", "replace").strip()
        except Exception:
            pass
        return exc.code, None, f"HTTP {exc.code} {exc.reason}" + (f": {body[:200]}" if body else "")
    except Exception as exc:
        return 0, None, str(exc)


def resolve_tripo_model_url(task_id: str, api_key: str, domain: str = "ai") -> tuple[str | None, str]:
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Accept": "application/json",
        "User-Agent": "DekaBaseMecha-TripoDownloader/1.0",
    }
    encoded_id = urllib.parse.quote(task_id, safe="")
    endpoints = [
        f"https://openapi.tripo3d.{domain}/v3/tasks/{encoded_id}",
        f"https://api.tripo3d.{domain}/v2/openapi/task/{encoded_id}",
    ]
    errors = []
    for ep in endpoints:
        status, payload, err = fetch_json(ep, headers=headers)
        if status == 200 and isinstance(payload, dict):
            data = payload.get("data") if isinstance(payload.get("data"), dict) else payload
            task_status = data.get("status")
            if task_status and task_status != "success":
                return None, f"Task {task_id} status is '{task_status}' (not 'success' yet)."
            out = data.get("output") if isinstance(data.get("output"), dict) else {}
            model_url = (
                out.get("pbr_model")
                or out.get("model_url")
                or out.get("model")
                or out.get("base_model")
                or data.get("model_url")
            )
            if isinstance(model_url, dict):
                model_url = model_url.get("url")
            if model_url:
                return str(model_url), ""
            errors.append(f"{ep} -> 200 OK but no model URL found in output keys: {list(out.keys())}")
        else:
            errors.append(f"{ep} -> {err}")
    return None, " | ".join(errors)


def download_file(url: str, out_path: str, timeout: int = 120) -> int:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "DekaBaseMecha-TripoDownloader/1.0"},
        method="GET",
    )
    total = 0
    with urllib.request.urlopen(req, timeout=timeout) as resp, open(out_path, "wb") as fh:
        while True:
            chunk = resp.read(65536)
            if not chunk:
                break
            fh.write(chunk)
            total += len(chunk)
    return total


def main() -> int:
    parser = argparse.ArgumentParser(description="Download a Tripo3D model via official OpenAPI or direct URL.")
    parser.add_argument("source", help="Tripo Studio URL, Task UUID, or direct signed .glb URL")
    parser.add_argument("--out", default="", help="Output file path (default: work/neural_proxies/tripo_<id>.glb)")
    parser.add_argument("--api-key", default="", help="Tripo API key (or set TRIPO_API_KEY / BLENDERMCP_TRIPO_API_KEY)")
    parser.add_argument("--domain", choices=("ai", "com"), default="ai", help="Tripo API domain (default: ai)")
    args = parser.parse_args()

    source = args.source.strip()
    task_id = extract_task_id(source)
    out_path = args.out.strip() or os.path.join(
        "work", "neural_proxies", f"tripo_{task_id or 'model'}.glb"
    )

    if is_direct_model_url(source):
        print(f"Downloading direct model URL -> {out_path}")
        try:
            nbytes = download_file(source, out_path)
        except Exception as exc:
            print(f"ERROR: Failed to download direct URL: {exc}", file=sys.stderr)
            return 1
        print(f"DOWNLOADED: {out_path} ({nbytes / 1024:.1f} KB)")
        return 0

    if not task_id:
        print(f"ERROR: Could not extract a Tripo task UUID from: {source}", file=sys.stderr)
        return 2

    api_key = (
        args.api_key.strip()
        or os.environ.get("TRIPO_API_KEY", "").strip()
        or os.environ.get("BLENDERMCP_TRIPO_API_KEY", "").strip()
    )
    if not api_key:
        print(
            f"BLOCKED: Tripo Studio workspace URLs require authentication (HTTP 403 without login), "
            f"and no TRIPO_API_KEY / BLENDERMCP_TRIPO_API_KEY is set.\n"
            f"Extracted UUID: {task_id}\n"
            f"Provide an official API key:\n"
            f"  TRIPO_API_KEY=tsk_... python3 tools/download_tripo_model.py \"{source}\" --out \"{out_path}\"\n"
            f"Or export/download the .glb manually from Tripo Studio (signed in) into {out_path}.",
            file=sys.stderr,
        )
        return 3

    print(f"Querying official Tripo OpenAPI for task_id={task_id} ...")
    model_url, err = resolve_tripo_model_url(task_id, api_key, domain=args.domain)
    if not model_url:
        print(
            f"ERROR: Could not retrieve model URL from official Tripo OpenAPI.\n"
            f"Details: {err}\n"
            f"Note: Web-only Tripo Studio workspace models are often separate from OpenAPI task IDs "
            f"and must be exported directly from the signed-in Tripo Studio UI.",
            file=sys.stderr,
        )
        return 4

    print(f"Downloading model -> {out_path}")
    try:
        nbytes = download_file(model_url, out_path)
    except Exception as exc:
        print(f"ERROR: Download failed: {exc}", file=sys.stderr)
        return 5

    # Verify glTF binary header if .glb
    if out_path.lower().endswith(".glb"):
        with open(out_path, "rb") as fh:
            magic = fh.read(4)
        if magic != b"glTF":
            print(f"WARNING: Downloaded file ({nbytes} B) does not start with glTF magic header: {magic!r}", file=sys.stderr)
            return 6

    print(f"SUCCESS: Saved Tripo GLB -> {out_path} ({nbytes / 1024:.1f} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
