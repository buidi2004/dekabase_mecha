#!/usr/bin/env python3
"""Optimize assets/models/dekamachines_5squad.glb embedded PNG textures to glTF EXT_texture_webp.

- Preserves 100% of geometry, nodes, UVs, skinning, materials, and transforms byte-for-byte.
- Keeps hero albedos & decals at full 2048x2048 (WebP Q92) so S.P.D. / 01..05 markings remain crisp.
- Keeps tiny <=64px palette textures lossless WebP so exact indexed colors never drift.
- Downscales 2048x2048 secondary maps (normal / orm / emit) to 1024x1024 WebP Q92 to save ~75% VRAM.
- Saves a lossless backup of the original PNG GLB to work/dekamachines_5squad_orig_png_backup.glb.
"""

import io
import json
import os
import shutil
import struct
import sys
from PIL import Image

SRC_GLB = "assets/models/dekamachines_5squad.glb"
BACKUP_GLB = "work/dekamachines_5squad_orig_png_backup.glb"


def pad4(b: bytes, pad_byte: bytes = b"\x00") -> bytes:
    rem = len(b) % 4
    return b if rem == 0 else b + pad_byte * (4 - rem)


def optimize_glb(src_path: str, dst_path: str) -> None:
    orig_size = os.path.getsize(src_path)
    with open(src_path, "rb") as f:
        magic, version, total_len = struct.unpack("<III", f.read(12))
        assert magic == 0x46546C67, "Not a valid GLB file"
        json_len, json_type = struct.unpack("<II", f.read(8))
        assert json_type == 0x4E4F534A, "Missing JSON chunk"
        gltf = json.loads(f.read(json_len).decode("utf-8"))
        bin_len, bin_type = struct.unpack("<II", f.read(8))
        assert bin_type == 0x004E4942, "Missing BIN chunk"
        bin_data = f.read(bin_len)

    images = gltf.get("images", [])
    bvs = gltf.get("bufferViews", [])
    img_bv_to_idx = {}
    for idx, im in enumerate(images):
        if "bufferView" in im:
            img_bv_to_idx[im["bufferView"]] = idx

    # Re-encode every embedded image to WebP
    new_img_blobs = {}
    raw_vram_before = 0
    raw_vram_after = 0
    img_bytes_before = 0
    img_bytes_after = 0

    for idx, im in enumerate(images):
        if "bufferView" not in im:
            continue
        bv = bvs[im["bufferView"]]
        off = bv.get("byteOffset", 0)
        length = bv["byteLength"]
        raw = bin_data[off : off + length]
        img_bytes_before += length

        pil_im = Image.open(io.BytesIO(raw))
        w0, h0 = pil_im.size
        raw_vram_before += w0 * h0 * 4

        name = im.get("name", f"img_{idx}").lower()
        is_palette = (w0 <= 64 or h0 <= 64 or "pal_" in name)
        is_secondary_2k = (
            max(w0, h0) >= 2048
            and any(k in name for k in ("_normal", "_orm", "_emit"))
            and "decal" not in name
            and "albedo" not in name
        )

        if is_secondary_2k:
            pil_im = pil_im.resize((w0 // 2, h0 // 2), Image.Resampling.LANCZOS)

        w1, h1 = pil_im.size
        raw_vram_after += w1 * h1 * 4

        out_buf = io.BytesIO()
        if is_palette:
            pil_im.save(out_buf, format="WEBP", lossless=True, method=6)
        else:
            pil_im.save(out_buf, format="WEBP", quality=92, method=6)
        webp_bytes = out_buf.getvalue()
        img_bytes_after += len(webp_bytes)

        new_img_blobs[im["bufferView"]] = webp_bytes
        im["mimeType"] = "image/webp"
        print(
            f"  [{idx:02d}] {im.get('name','?'):34s} {w0}x{h0}->{w1}x{h1}  "
            f"{length/1024:7.1f} KB -> {len(webp_bytes)/1024:6.1f} KB"
            f"{' (lossless)' if is_palette else ''}"
        )

    # Update textures to standard glTF 2.0 EXT_texture_webp (matches Blender/Godot 4.8)
    for tex in gltf.get("textures", []):
        if "source" in tex:
            src_idx = tex.pop("source")
            exts = tex.setdefault("extensions", {})
            exts["EXT_texture_webp"] = {"source": src_idx}

    for ext_field in ("extensionsUsed", "extensionsRequired"):
        lst = gltf.setdefault(ext_field, [])
        if "EXT_texture_webp" not in lst:
            lst.append("EXT_texture_webp")

    # Rebuild BIN buffer cleanly with 4-byte alignment (zero gaps, geometry untouched)
    new_bin = bytearray()
    for bv_i, bv in enumerate(bvs):
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        new_off = len(new_bin)
        if bv_i in new_img_blobs:
            chunk = new_img_blobs[bv_i]
        else:
            old_off = bv.get("byteOffset", 0)
            old_len = bv["byteLength"]
            chunk = bin_data[old_off : old_off + old_len]
        new_bin.extend(chunk)
        bv["byteOffset"] = new_off
        bv["byteLength"] = len(chunk)

    while len(new_bin) % 4 != 0:
        new_bin.append(0)

    gltf["buffers"][0]["byteLength"] = len(new_bin)
    json_bytes = pad4(json.dumps(gltf, separators=(",", ":")).encode("utf-8"), b" ")
    total_out = 12 + 8 + len(json_bytes) + 8 + len(new_bin)

    tmp_dst = dst_path + ".tmp"
    with open(tmp_dst, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total_out))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(new_bin), 0x004E4942))
        f.write(new_bin)
    os.replace(tmp_dst, dst_path)

    new_size = os.path.getsize(dst_path)
    print("\n=== GLB OPTIMIZATION SUMMARY ===")
    print(f"File size   : {orig_size/1e6:.2f} MB -> {new_size/1e6:.2f} MB ({(new_size - orig_size)/orig_size*100:.1f}%)")
    print(f"Image bytes : {img_bytes_before/1e6:.2f} MB -> {img_bytes_after/1e6:.2f} MB ({(img_bytes_after - img_bytes_before)/img_bytes_before*100:.1f}%)")
    print(f"Raw RGBA ram: {raw_vram_before/1e6:.1f} MB -> {raw_vram_after/1e6:.1f} MB ({(raw_vram_after - raw_vram_before)/raw_vram_before*100:.1f}%)")


def main() -> int:
    os.makedirs(os.path.dirname(BACKUP_GLB), exist_ok=True)
    if not os.path.exists(BACKUP_GLB):
        shutil.copy2(SRC_GLB, BACKUP_GLB)
        print(f"Saved original lossless backup: {BACKUP_GLB}")
    else:
        print(f"Using existing backup source: {BACKUP_GLB}")
    optimize_glb(BACKUP_GLB, SRC_GLB)
    return 0


if __name__ == "__main__":
    sys.exit(main())
