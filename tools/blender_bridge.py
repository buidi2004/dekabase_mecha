#!/usr/bin/env python3
"""Live TCP bridge to Blender running the official `mcp_for_blender` addon (127.0.0.1:9876).

Allows sending `ping`, `get_scene_info`, `execute_code`, `get_viewport_screenshot`,
`export_scene`, or executing a local `.py` file directly inside the live Blender GUI session.
"""

import argparse
import json
import os
import socket
import sys


def send_command(cmd_type: str, params: dict | None = None, host: str = "127.0.0.1", port: int = 9876, timeout: float = 120.0):
    payload = json.dumps({"type": cmd_type, "params": params or {}}).encode("utf-8")
    with socket.create_connection((host, port), timeout=10.0) as sock:
        sock.settimeout(timeout)
        sock.sendall(payload)
        chunks = []
        while True:
            chunk = sock.recv(65536)
            if not chunk:
                break
            chunks.append(chunk)
            try:
                return json.loads(b"".join(chunks).decode("utf-8"))
            except json.JSONDecodeError:
                continue
    raise RuntimeError("Blender closed connection before sending a valid JSON response.")


def main():
    ap = argparse.ArgumentParser(description="Live bridge to Blender MCP addon socket")
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=9876)
    ap.add_argument("--timeout", type=float, default=180.0)
    sub = ap.add_subparsers(dest="action", required=True)

    sub.add_parser("ping")
    sub.add_parser("scene")

    p_exec = sub.add_parser("exec")
    p_exec.add_argument("--code", help="Inline Python code to run in Blender")
    p_exec.add_argument("--file", help="Path to Python script to run in Blender")

    p_shot = sub.add_parser("screenshot")
    p_shot.add_argument("out_path", help="Output PNG path")
    p_shot.add_argument("--max-size", type=int, default=1280)

    args = ap.parse_args()

    if args.action == "ping":
        res = send_command("ping", {}, args.host, args.port, args.timeout)
    elif args.action == "scene":
        res = send_command("get_scene_info", {}, args.host, args.port, args.timeout)
    elif args.action == "exec":
        if args.file:
            abs_p = os.path.abspath(args.file)
            code = f"_ns = {{'__name__': '__main__', '__file__': {abs_p!r}}}\nwith open({abs_p!r}, 'r', encoding='utf-8') as _f:\n    exec(compile(_f.read(), {abs_p!r}, 'exec'), _ns)\n"
        elif args.code:
            code = args.code
        else:
            ap.error("Provide --code or --file")
        res = send_command("execute_code", {"code": code}, args.host, args.port, args.timeout)
    elif args.action == "screenshot":
        res = send_command("get_viewport_screenshot", {"filepath": os.path.abspath(args.out_path), "max_size": args.max_size}, args.host, args.port, args.timeout)
    else:
        ap.error("Unknown action")

    print(json.dumps(res, ensure_ascii=False, indent=2))
    if isinstance(res, dict) and res.get("status") == "error":
        sys.exit(1)


if __name__ == "__main__":
    main()
