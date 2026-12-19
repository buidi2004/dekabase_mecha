#!/usr/bin/env python3
"""Phase 0 baseline for the DekaBase lighting/graphics optimization plan (v1.2).

One command reproduces the full Gate G0 baseline:
    python3 tools/run_gfx_pass0.py

Outputs:
  renders/gfx_audit/pass0/01..08_*.png     8 canonical 1920x1080 shots (Appendix C)
  work/gfx_pass0_bench.json                median of 3 independent bench runs per preset
  work/gfx_pass0_hist.json                 luminance histograms + stats for the 8 shots
  work/gfx_pass0_raw/                      raw capture manifest, bench JSONs and logs

The script snapshots the project into /tmp/opencode/gfx_pass0_snapshot first so concurrent
edits cannot change files mid-measurement, computes a build hash, uses an isolated
XDG_DATA_HOME (default graphics preset = Điện Ảnh/Ultra), and runs Godot 4.8 Vulkan at
1920x1080 fullscreen with no prior spd_settings.cfg.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import statistics
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

try:
    import numpy as np
    from PIL import Image
except Exception as exc:  # pragma: no cover
    print(f"ERROR: needs Pillow + numpy ({exc})", file=sys.stderr)
    sys.exit(2)

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_GODOT = "/home/buidi/Documents/duabo/tools/bin/godot"
SNAPSHOT = Path("/tmp/opencode/gfx_pass0_snapshot")
USERDATA = Path("/tmp/opencode/gfx_pass0_userdata")
RAW_DIR = ROOT / "work" / "gfx_pass0_raw"
SHOT_DIR = ROOT / "renders" / "gfx_audit" / "pass0"
BENCH_OUT = ROOT / "work" / "gfx_pass0_bench.json"
HIST_OUT = ROOT / "work" / "gfx_pass0_hist.json"

COPY_FILES = ["project.godot"]
COPY_DIRS = [".godot", "assets", "scripts", "shaders", "scenes", "textures"]
COPY_TOOLS = ["tools/bench_deep_perf_pass8.gd", "tools/capture_gfx_pass0_shots.gd"]

BENCH_PRESETS = [
    "hq_hub_front",
    "dekared_foot3p",
    "dekared_hybrid_magnum",
    "dekared_cockpit",
    "mecha3p_volcanic",
    "hq_f1_lobby",
    "hq_f4_atrium",
    "map_aerial_city",
]
INT_FIELDS = {"draw_calls", "primitives", "objects"}
FLOAT_DIGITS = {
    "fps": 1,
    "ms": 2,
    "p96_ms": 2,
    "cpu_proc_ms": 2,
    "cpu_phys_ms": 2,
    "vram_mb": 1,
    "tex_vram_mb": 1,
}


def utc_now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def log(msg: str) -> None:
    print(f"[pass0 {time.strftime('%H:%M:%S')}] {msg}", flush=True)


def run_quiet(cmd: list[str], timeout: float = 20) -> str:
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, errors="replace", timeout=timeout)
        return (p.stdout + p.stderr).strip()
    except Exception as exc:
        return f"unavailable: {exc}"


def probe_gpu() -> str:
    out = run_quiet(
        ["nvidia-smi", "--query-gpu=name,driver_version,memory.total", "--format=csv,noheader"],
        timeout=10,
    )
    return out.replace("\n", " | ") if out else "unknown"


def other_godot_procs() -> list[str]:
    out = run_quiet(["ps", "-eo", "pid,etime,pcpu,cmd"], timeout=10)
    found: list[str] = []
    for line in out.splitlines():
        if "duabo/tools/bin/godot" in line and "ps -eo" not in line:
            found.append(line.strip()[:200])
    return found[:8]


def make_snapshot() -> None:
    if SNAPSHOT.exists():
        shutil.rmtree(SNAPSHOT)
    SNAPSHOT.mkdir(parents=True)
    for name in COPY_FILES:
        src = ROOT / name
        if src.is_file():
            shutil.copy2(src, SNAPSHOT / name)
    for name in COPY_DIRS:
        src = ROOT / name
        if src.is_dir():
            shutil.copytree(src, SNAPSHOT / name, symlinks=True)
    for rel in COPY_TOOLS:
        src = ROOT / rel
        if not src.is_file():
            raise RuntimeError(f"missing tool script: {rel}")
        dst = SNAPSHOT / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
    (SNAPSHOT / "work").mkdir(exist_ok=True)
    if USERDATA.exists():
        shutil.rmtree(USERDATA)
    USERDATA.mkdir(parents=True)


def build_hash() -> tuple[str, int]:
    h = hashlib.sha256()
    files: list[Path] = []
    for rel in COPY_FILES + COPY_TOOLS:
        p = SNAPSHOT / rel
        if p.is_file():
            files.append(p)
    for name in COPY_DIRS:
        base = SNAPSHOT / name
        if not base.exists():
            continue
        for p in sorted(base.rglob("*")):
            if p.is_file():
                files.append(p)
    files = sorted(set(files), key=lambda p: p.relative_to(SNAPSHOT).as_posix())
    for p in files:
        rel = p.relative_to(SNAPSHOT).as_posix()
        h.update(rel.encode("utf-8"))
        h.update(b"\0")
        with p.open("rb") as fh:
            while True:
                chunk = fh.read(1024 * 1024)
                if not chunk:
                    break
                h.update(chunk)
        h.update(b"\0")
    return h.hexdigest(), len(files)


def run_godot(
    godot: str,
    script: str,
    cwd: Path,
    log_path: Path,
    timeout: float,
    extra_user_args: list[str],
) -> dict:
    cmd = [
        godot,
        "--path",
        str(cwd),
        "--screen",
        "1",
        "--fullscreen",
        "--resolution",
        "1920x1080",
        "--script",
        script,
        "--",
        *extra_user_args,
    ]
    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(USERDATA)
    env.pop("WAYLAND_DISPLAY", None)
    t0 = time.monotonic()
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(cwd),
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors="replace",
            timeout=timeout,
        )
        out = proc.stdout or ""
        rc = proc.returncode
        timed_out = False
    except subprocess.TimeoutExpired as exc:
        out = exc.stdout or ""
        if isinstance(out, bytes):
            out = out.decode("utf-8", "replace")
        rc = -9
        timed_out = True
    wall = round(time.monotonic() - t0, 2)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(out, encoding="utf-8")
    return {"returncode": rc, "timed_out": timed_out, "wall_s": wall, "log": str(log_path), "output": out}


def fail_with_log(result: dict, step: str) -> None:
    tail = "\n".join(result["output"].splitlines()[-25:])
    raise RuntimeError(f"{step} failed (rc={result['returncode']}, timed_out={result['timed_out']})\n{tail}")


def capture_shots(godot: str, warmup: int, timeout: float) -> tuple[list[dict], dict]:
    SHOT_DIR.mkdir(parents=True, exist_ok=True)
    for old in SHOT_DIR.glob("0*_*.png"):
        old.unlink()
    manifest_path = RAW_DIR / "capture_manifest.json"
    log_path = RAW_DIR / "capture.log"
    log("[1/3] Chụp 8 ảnh chuẩn 1920x1080 (một tiến trình Godot, mỗi shot instantiate mới)...")
    res = run_godot(
        godot,
        "tools/capture_gfx_pass0_shots.gd",
        SNAPSHOT,
        log_path,
        timeout,
        [f"--out-dir={SHOT_DIR}", f"--manifest={manifest_path}", f"--warmup={warmup}"],
    )
    if res["timed_out"] or res["returncode"] != 0 or not manifest_path.is_file():
        fail_with_log(res, "capture_shots")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    shots = manifest.get("shots", [])
    if len(shots) != 8:
        raise RuntimeError(f"capture expected 8 shots, got {len(shots)}")
    for s in shots:
        p = Path(s["file"])
        if not p.is_file():
            raise RuntimeError(f"capture missing file {p}")
        with Image.open(p) as im:
            if im.size != (1920, 1080):
                raise RuntimeError(f"capture size mismatch {p}: {im.size} != (1920, 1080)")
        s["file"] = p.resolve().relative_to(ROOT.resolve()).as_posix()
        log(f"    {s['id']} {Path(s['file']).name}  preset={s['preset']}  draws={s['draw_calls']} prims={s['primitives']} vram={s['vram_mb']}MB")
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    return shots, {"wall_s": res["wall_s"], "returncode": res["returncode"], "log": str(log_path.resolve().relative_to(ROOT.resolve()))}


def run_bench(godot: str, runs: int, timeout: float) -> tuple[list[dict], list[dict], list[dict]]:
    raw_runs: list[dict] = []
    run_meta: list[dict] = []
    run_env: list[dict] = []
    for idx in range(1, runs + 1):
        tag = f"gfx_pass0_r{idx}"
        log_path = RAW_DIR / f"bench_run{idx}.log"
        env_before = {
            "utc": utc_now(),
            "loadavg": [round(x, 2) for x in os.getloadavg()],
            "gpu_util_mem": run_quiet(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used", "--format=csv,noheader"], 10),
            "other_godot_procs": other_godot_procs(),
        }
        log(f"[2/3] Bench lần {idx}/{runs} ({tag}), 8 preset, warmup 24 + sample 55 frame...")
        res = run_godot(
            godot,
            "tools/bench_deep_perf_pass8.gd",
            SNAPSHOT,
            log_path,
            timeout,
            [f"--tag={tag}", "--preset=hq_hub_front"],
        )
        snap_json = SNAPSHOT / "work" / f"pass8_bench_{tag}.json"
        if res["timed_out"] or res["returncode"] != 0 or not snap_json.is_file():
            fail_with_log(res, f"bench run {idx}")
        data = json.loads(snap_json.read_text(encoding="utf-8"))
        missing = [p for p in BENCH_PRESETS if p not in data]
        if missing:
            raise RuntimeError(f"bench run {idx} missing presets: {missing}")
        for p in BENCH_PRESETS:
            png = SNAPSHOT / "work" / f"pass8_{tag}_{p}.png"
            if png.is_file():
                with Image.open(png) as im:
                    if im.size != (1920, 1080):
                        raise RuntimeError(f"bench PNG size mismatch {png.name}: {im.size}")
        raw_copy = RAW_DIR / f"bench_run{idx}.json"
        raw_copy.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
        raw_runs.append(data)
        meta = {
            "run": idx,
            "tag": tag,
            "wall_s": res["wall_s"],
            "load_ms": data.get("_meta", {}).get("load_ms"),
            "raw_json": raw_copy.resolve().relative_to(ROOT.resolve()).as_posix(),
            "log": log_path.resolve().relative_to(ROOT.resolve()).as_posix(),
        }
        run_meta.append(meta)
        env_before["after_gpu_util_mem"] = run_quiet(
            ["nvidia-smi", "--query-gpu=utilization.gpu,memory.used", "--format=csv,noheader"], 10
        )
        env_before["other_godot_procs_after"] = other_godot_procs()
        run_env.append({"run": idx, **env_before})
        log(f"    xong {res['wall_s']}s load_ms={meta['load_ms']} fps(hq_hub_front)={data['hq_hub_front']['fps']}")
    return raw_runs, run_meta, run_env


def median_bench(raw_runs: list[dict]) -> tuple[dict, dict]:
    presets: dict[str, dict] = {}
    for p in BENCH_PRESETS:
        vals = [r[p] for r in raw_runs]
        fields = [k for k in vals[0].keys() if k != "_meta"]
        med: dict[str, float | int] = {}
        for f in fields:
            numbers = [v[f] for v in vals if f in v]
            m = statistics.median(numbers)
            if f in INT_FIELDS:
                med[f] = int(round(m))
            else:
                med[f] = round(float(m), FLOAT_DIGITS.get(f, 2))
        presets[p] = med

    def col(name: str) -> list[float]:
        return [float(presets[p][name]) for p in BENCH_PRESETS]

    summary = {
        "presets_count": len(BENCH_PRESETS),
        "fps_min": round(min(col("fps")), 1),
        "fps_median_across_presets": round(statistics.median(col("fps")), 1),
        "ms_median_across_presets": round(statistics.median(col("ms")), 2),
        "ms_max": round(max(col("ms")), 2),
        "p96_ms_worst": round(max(col("p96_ms")), 2),
        "draw_calls_median": int(round(statistics.median(col("draw_calls")))),
        "draw_calls_peak": int(max(col("draw_calls"))),
        "primitives_median": int(round(statistics.median(col("primitives")))),
        "primitives_peak": int(max(col("primitives"))),
        "objects_peak": int(max(col("objects"))),
        "vram_mb_peak": round(max(col("vram_mb")), 1),
        "tex_vram_mb_peak": round(max(col("tex_vram_mb")), 1),
    }
    return presets, summary


def compute_hist(shots: list[dict], build: str, godot_version: str) -> dict:
    per_shot: dict[str, dict] = {}
    means: list[float] = []
    for s in shots:
        path = ROOT / s["file"]
        with Image.open(path) as im:
            rgb = im.convert("RGB")
            w, h = rgb.size
            arr = np.asarray(rgb, dtype=np.float32) / 255.0
        lum = 0.2126 * arr[..., 0] + 0.7152 * arr[..., 1] + 0.0722 * arr[..., 2]
        flat = lum.reshape(-1)
        total = int(flat.size)
        hist256, _ = np.histogram(flat, bins=256, range=(0.0, 1.0))
        hist256_i = [int(x) for x in hist256]
        hist64 = hist256.reshape(64, 4).sum(axis=1)
        hist64_norm = [round(float(x) / float(total), 6) for x in hist64]
        pct = np.percentile(flat, [1, 5, 25, 50, 75, 95, 99])
        stats = {
            "mean_luma": round(float(flat.mean()), 4),
            "std_luma": round(float(flat.std()), 4),
            "min_luma": round(float(flat.min()), 4),
            "max_luma": round(float(flat.max()), 4),
            "p01": round(float(pct[0]), 4),
            "p05": round(float(pct[1]), 4),
            "p25": round(float(pct[2]), 4),
            "p50": round(float(pct[3]), 4),
            "p75": round(float(pct[4]), 4),
            "p95": round(float(pct[5]), 4),
            "p99": round(float(pct[6]), 4),
            "white_ge_0.98_pct": round(float((flat >= 0.98).mean() * 100.0), 3),
            "black_le_0.02_pct": round(float((flat <= 0.02).mean() * 100.0), 3),
            "mean_rgb": [round(float(arr[..., c].mean()), 4) for c in range(3)],
        }
        means.append(stats["mean_luma"])
        per_shot[s["id"]] = {
            "shot": s["name"],
            "label": s["label"],
            "preset": s["preset"],
            "file": s["file"],
            "width": w,
            "height": h,
            "pixels": total,
            "stats": stats,
            "hist_256_counts": hist256_i,
            "hist_64_normalized": hist64_norm,
        }
    return {
        "_meta": {
            "schema": "deka_pass0_hist_v1",
            "created_utc": utc_now(),
            "build_hash": build,
            "godot": godot_version,
            "shots": len(per_shot),
            "luminance_formula": "Y' = 0.2126*R' + 0.7152*G' + 0.0722*B' on sRGB-encoded [0,1] RGB (Rec.709 luma); 256-bin and 64-bin normalized histograms",
            "images_dir": "renders/gfx_audit/pass0/",
        },
        "aggregate": {
            "mean_luma_across_shots": round(float(statistics.fmean(means)), 4),
            "median_mean_luma": round(float(statistics.median(means)), 4),
            "min_mean_luma": round(float(min(means)), 4),
            "max_mean_luma": round(float(max(means)), 4),
            "worst_p99": round(max(per_shot[k]["stats"]["p99"] for k in per_shot), 4),
            "worst_white_ge_0.98_pct": round(max(per_shot[k]["stats"]["white_ge_0.98_pct"] for k in per_shot), 3),
            "worst_black_le_0.02_pct": round(max(per_shot[k]["stats"]["black_le_0.02_pct"] for k in per_shot), 3),
        },
        "shots": per_shot,
    }


def print_tables(bench: dict, hist: dict) -> None:
    print("\n=== BENCH MEDIAN (3 lần, 1920x1080, vsync off) ===")
    hdr = f"{'preset':<23} {'FPS':>6} {'ms':>6} {'p96':>6} {'draws':>6} {'prims':>8} {'VRAM':>8}"
    print(hdr)
    for p in BENCH_PRESETS:
        m = bench["presets"][p]
        print(f"{p:<23} {m['fps']:>6.1f} {m['ms']:>6.2f} {m['p96_ms']:>6.2f} {m['draw_calls']:>6d} {m['primitives']:>8d} {m['vram_mb']:>7.1f}M")
    s = bench["summary"]
    print(
        "SUMMARY: fps_min=%.1f fps_med=%.1f ms_med=%.2f ms_max=%.2f p96_worst=%.2f draws_peak=%d prims_peak=%d vram_peak=%.1fMB"
        % (
            s["fps_min"], s["fps_median_across_presets"], s["ms_median_across_presets"], s["ms_max"],
            s["p96_ms_worst"], s["draw_calls_peak"], s["primitives_peak"], s["vram_mb_peak"],
        )
    )
    print("\n=== LUMINANCE HISTOGRAM (8 ảnh chuẩn) ===")
    print(f"{'id':<4} {'shot':<20} {'mean':>6} {'p05':>6} {'p50':>6} {'p95':>6} {'p99':>6} {'>=.98%':>7} {'<=.02%':>7}")
    for sid, d in hist["shots"].items():
        st = d["stats"]
        print(
            f"{sid:<4} {d['shot']:<20} {st['mean_luma']:>6.3f} {st['p05']:>6.3f} {st['p50']:>6.3f} "
            f"{st['p95']:>6.3f} {st['p99']:>6.3f} {st['white_ge_0.98_pct']:>7.3f} {st['black_le_0.02_pct']:>7.3f}"
        )


def main() -> int:
    ap = argparse.ArgumentParser(description="Run Phase 0 baseline (1 command, Gate G0)")
    ap.add_argument("--godot", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    ap.add_argument("--bench-runs", type=int, default=3)
    ap.add_argument("--warmup", type=int, default=24)
    ap.add_argument("--shot-timeout", type=float, default=300.0)
    ap.add_argument("--bench-timeout", type=float, default=240.0)
    ap.add_argument("--keep-snapshot", action="store_true")
    args = ap.parse_args()
    if args.bench_runs < 1:
        ap.error("--bench-runs must be >= 1")
    godot = str(Path(args.godot))
    if not Path(godot).is_file():
        raise SystemExit(f"Godot binary not found: {godot}")
    if not Path("/tmp/opencode").is_dir():
        Path("/tmp/opencode").mkdir(parents=True, exist_ok=True)

    started = time.time()
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    for old in RAW_DIR.glob("*"):
        if old.is_file():
            old.unlink()

    godot_version = run_quiet([godot, "--version"], timeout=15)
    gpu = probe_gpu()
    log("Tạo snapshot build cố định + băm build hash...")
    make_snapshot()
    bhash, nfiles = build_hash()
    log(f"    build_hash={bhash} ({nfiles} files) | godot={godot_version} | GPU={gpu}")

    env_global = {
        "started_utc": utc_now(),
        "loadavg_start": [round(x, 2) for x in os.getloadavg()],
        "other_godot_procs_start": other_godot_procs(),
        "gpu_util_mem_start": run_quiet(
            ["nvidia-smi", "--query-gpu=utilization.gpu,memory.used", "--format=csv,noheader"], 10
        ),
    }

    try:
        shots, capture_meta = capture_shots(godot, args.warmup, args.shot_timeout)
        raw_runs, run_meta, run_env = run_bench(godot, args.bench_runs, args.bench_timeout)
        bench_med, summary = median_bench(raw_runs)

        raw_copy = {
            "build_hash": bhash,
            "godot": godot_version,
            "gpu": gpu,
            "runs": [
                {
                    **run_meta[i],
                    "presets": {p: {k: v for k, v in raw_runs[i][p].items()} for p in BENCH_PRESETS},
                }
                for i in range(len(raw_runs))
            ],
        }
        (RAW_DIR / "all_runs.json").write_text(json.dumps(raw_copy, indent=2, ensure_ascii=False), encoding="utf-8")

        any_concurrent = any(e["other_godot_procs"] or e["other_godot_procs_after"] for e in run_env)
        bench_doc = {
            "_meta": {
                "schema": "deka_pass0_bench_v1",
                "build_hash": bhash,
                "hash_scope": "sha256 over project.godot, .godot, assets/, scripts/, shaders/, scenes/, textures/, tools/bench_deep_perf_pass8.gd, tools/capture_gfx_pass0_shots.gd",
                "hashed_files": nfiles,
                "created_utc": utc_now(),
                "godot": godot_version,
                "gpu": gpu,
                "resolution": "1920x1080",
                "window_mode": "fullscreen (--screen 1 --fullscreen --resolution 1920x1080)",
                "vsync": "disabled in bench script (DisplayServer.VSYNC_DISABLED)",
                "graphics_settings": "XDG_DATA_HOME cô lập, không có spd_settings.cfg → mặc định Điện Ảnh (graphics_preset=2), render_scale=1.0",
                "runs": args.bench_runs,
                "warmup_frames_per_preset": 24,
                "sample_frames_per_preset": 55,
                "aggregation": "median per field per preset across independent process runs; fps/ms/p96 from SceneTree delta; p96 is mức 4% chậm nhất (1% low proxy)",
                "raw_dir": "work/gfx_pass0_raw/",
                "run_environment": [{"global": env_global}, *run_env],
                "notes": [
                    "cpu_proc_ms lấy từ Performance.TIME_PROCESS của engine có giá trị bất thường (hàng trăm ms dù frame ~5–12 ms); giữ nguyên trong raw/median để đối chiếu nhưng KHÔNG dùng cho gate hoặc kết luận.",
                    "Nếu other_godot_procs khác rỗng trong lúc đo, số liệu fps/ms chịu tranh chấp CPU/GPU từ tiến trình khác; VRAM/draw/prims/histogram ít bị ảnh hưởng hơn. Chạy lại lệnh khi máy rảnh để có số sạch.",
                    "Lần chụp ảnh và 3 lần bench chạy trong snapshot cố định (build_hash) nên sửa file đồng thời không ảnh hưởng build đo.",
                ],
            },
            "presets": bench_med,
            "summary": summary,
            "runs": raw_copy["runs"],
        }
        hist_doc = compute_hist(shots, bhash, godot_version)
        hist_doc["_meta"]["capture"] = capture_meta
        hist_doc["_meta"]["raw_manifest"] = "work/gfx_pass0_raw/capture_manifest.json"
        hist_doc["_meta"]["build_hash"] = bhash
        BENCH_OUT.write_text(json.dumps(bench_doc, indent=2, ensure_ascii=False), encoding="utf-8")
        HIST_OUT.write_text(json.dumps(hist_doc, indent=2, ensure_ascii=False), encoding="utf-8")
        print_tables(bench_doc, hist_doc)
        log(f"HOÀN TẤT trong {time.time() - started:.1f}s | build_hash={bhash[:16]}… | concurrent_godot_detected={any_concurrent}")
        log(f"    shots: {SHOT_DIR.relative_to(ROOT)}/ ({len(shots)} PNG 1920x1080)")
        log(f"    bench: {BENCH_OUT.relative_to(ROOT)}")
        log(f"    hist : {HIST_OUT.relative_to(ROOT)}")
        log(f"    raw  : {RAW_DIR.relative_to(ROOT)}/")
        return 0
    except Exception:
        if not args.keep_snapshot:
            print(f"[pass0] snapshot kept for debugging: {SNAPSHOT}", file=sys.stderr)
        raise
    finally:
        if not args.keep_snapshot:
            shutil.rmtree(SNAPSHOT, ignore_errors=True)
            shutil.rmtree(USERDATA, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
