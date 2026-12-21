#!/usr/bin/env python3
"""Fix Godot 4.8 Android binary AXML duplicate android:authorities bug & re-sign APK (v1+v2+v3).

Godot 4.8 non-Gradle export overwrites BOTH FileProvider and InitializationProvider
`android:authorities` to `<package>.fileprovider`, causing INSTALL_FAILED_CONFLICTING_PROVIDER
("Lỗi gói APK" / App not installed) on Android 12–16 (incl. Samsung One UI / Note 20 Ultra).

This patcher appends `<package>.androidx-startup` to the AXML string pool, re-points ONLY
`androidx.startup.InitializationProvider`'s `android:authorities` attribute to it,
zipaligns (4-byte, page-aligned for .so), and re-signs with v1+v2+v3 schemes.
"""
from __future__ import annotations

import argparse
import os
import shutil
import struct
import subprocess
import tempfile
import zipfile
from pathlib import Path

RES_STRING_POOL_TYPE = 0x0001
RES_XML_START_ELEMENT_TYPE = 0x0102
UTF8_FLAG = 1 << 8


def _encode_utf16_entry(s: str) -> bytes:
    enc = s.encode("utf-16le")
    n_chars = len(s)
    assert n_chars < 0x8000
    return struct.pack("<H", n_chars) + enc + b"\x00\x00"


def _encode_utf8_entry(s: str) -> bytes:
    enc = s.encode("utf-8")
    n_chars = len(s)
    n_bytes = len(enc)
    assert n_chars < 0x80 and n_bytes < 0x80
    return bytes([n_chars, n_bytes]) + enc + b"\x00"


def _decode_string_pool(pool: bytes) -> tuple[list[str], int, int, int, int]:
    ctype, hdr_sz, chunk_sz = struct.unpack_from("<HHI", pool, 0)
    assert ctype == RES_STRING_POOL_TYPE, f"Expected string pool, got {hex(ctype)}"
    str_count, style_count, flags, strings_start, styles_start = struct.unpack_from("<IIIII", pool, 8)
    offsets = [struct.unpack_from("<I", pool, hdr_sz + 4 * i)[0] for i in range(str_count)]
    is_utf8 = bool(flags & UTF8_FLAG)
    strings: list[str] = []
    for off in offsets:
        pos = strings_start + off
        if is_utf8:
            # skip char len (1 or 2 bytes)
            u16len = pool[pos]
            pos += 2 if (u16len & 0x80) else 1
            blen = pool[pos]
            if blen & 0x80:
                blen = ((blen & 0x7F) << 8) | pool[pos + 1]
                pos += 2
            else:
                pos += 1
            strings.append(pool[pos : pos + blen].decode("utf-8", errors="replace"))
        else:
            u16len = struct.unpack_from("<H", pool, pos)[0]
            if u16len & 0x8000:
                u16len = ((u16len & 0x7FFF) << 16) | struct.unpack_from("<H", pool, pos + 2)[0]
                pos += 4
            else:
                pos += 2
            strings.append(pool[pos : pos + u16len * 2].decode("utf-16le", errors="replace"))
    return strings, style_count, flags, hdr_sz, styles_start


def patch_axml_provider_authority(axml: bytes, pkg_name: str) -> bytes:
    file_type, file_hdr_sz, file_sz = struct.unpack_from("<HHI", axml, 0)
    assert file_type == 0x0003, f"Not binary AXML (type={hex(file_type)})"

    # Parse chunks
    chunks: list[tuple[int, int, bytes]] = []
    pos = file_hdr_sz
    while pos < len(axml):
        ctype, hdr_sz, chunk_sz = struct.unpack_from("<HHI", axml, pos)
        chunks.append((ctype, hdr_sz, axml[pos : pos + chunk_sz]))
        pos += chunk_sz

    # First chunk is string pool
    sp_type, sp_hdr_sz, sp_bytes = chunks[0]
    assert sp_type == RES_STRING_POOL_TYPE
    strings, style_count, flags, _, styles_start = _decode_string_pool(sp_bytes)
    assert style_count == 0, "Styled string pools not expected in AndroidManifest"

    startup_auth = f"{pkg_name}.androidx-startup"
    bad_auth = f"{pkg_name}.fileprovider"
    target_provider = "androidx.startup.InitializationProvider"

    if startup_auth in strings:
        new_auth_idx = strings.index(startup_auth)
        need_rebuild_pool = False
    else:
        new_auth_idx = len(strings)
        strings.append(startup_auth)
        need_rebuild_pool = True

    # Find indices of helper strings
    idx_provider_tag = strings.index("provider")
    idx_name_attr = strings.index("name")
    idx_auth_attr = strings.index("authorities")
    idx_target_prov = strings.index(target_provider)
    idx_bad_auth = strings.index(bad_auth) if bad_auth in strings else -1

    # Rebuild string pool if we appended startup_auth
    if need_rebuild_pool:
        is_utf8 = bool(flags & UTF8_FLAG)
        encoded = [_encode_utf8_entry(s) if is_utf8 else _encode_utf16_entry(s) for s in strings]
        offsets: list[int] = []
        cur = 0
        for e in encoded:
            offsets.append(cur)
            cur += len(e)
        str_blob = b"".join(encoded)
        while len(str_blob) % 4 != 0:
            str_blob += b"\x00"
        new_strings_start = sp_hdr_sz + 4 * len(strings)
        new_chunk_sz = new_strings_start + len(str_blob)
        new_sp = (
            struct.pack("<HHIIIIII", RES_STRING_POOL_TYPE, sp_hdr_sz, new_chunk_sz, len(strings), 0, flags, new_strings_start, 0)
            + struct.pack(f"<{len(offsets)}I", *offsets)
            + str_blob
        )
        chunks[0] = (sp_type, sp_hdr_sz, new_sp)

    # Patch InitializationProvider's android:authorities attribute
    patched_count = 0
    new_chunks: list[bytes] = []
    for ctype, hdr_sz, cdata in chunks:
        if ctype == RES_XML_START_ELEMENT_TYPE:
            b = bytearray(cdata)
            # ResXMLTree_attrExt starts at hdr_sz (16): ns(4), name(4), attrStart(2), attrSize(2), attrCount(2)...
            elem_name_idx = struct.unpack_from("<I", b, hdr_sz + 4)[0]
            if elem_name_idx == idx_provider_tag:
                attr_start = struct.unpack_from("<H", b, hdr_sz + 8)[0]
                attr_size = struct.unpack_from("<H", b, hdr_sz + 10)[0]
                attr_count = struct.unpack_from("<H", b, hdr_sz + 12)[0]
                is_init_prov = False
                auth_attr_off = -1
                for i in range(attr_count):
                    aoff = hdr_sz + attr_start + i * attr_size
                    a_name_idx = struct.unpack_from("<I", b, aoff + 4)[0]
                    a_raw_idx = struct.unpack_from("<I", b, aoff + 8)[0]
                    a_data = struct.unpack_from("<I", b, aoff + 16)[0]
                    if a_name_idx == idx_name_attr and (a_raw_idx == idx_target_prov or a_data == idx_target_prov):
                        is_init_prov = True
                    if a_name_idx == idx_auth_attr:
                        auth_attr_off = aoff
                if is_init_prov and auth_attr_off >= 0:
                    cur_raw = struct.unpack_from("<I", b, auth_attr_off + 8)[0]
                    cur_data = struct.unpack_from("<I", b, auth_attr_off + 16)[0]
                    if cur_raw == idx_bad_auth or cur_data == idx_bad_auth or cur_raw != new_auth_idx:
                        struct.pack_into("<I", b, auth_attr_off + 8, new_auth_idx)
                        struct.pack_into("<I", b, auth_attr_off + 16, new_auth_idx)
                        patched_count += 1
            new_chunks.append(bytes(b))
        else:
            new_chunks.append(cdata)

    assert patched_count == 1, f"Expected to patch 1 InitializationProvider, patched {patched_count}"
    body = b"".join(new_chunks)
    total_sz = file_hdr_sz + len(body)
    return struct.pack("<HHI", file_type, file_hdr_sz, total_sz) + body


def fix_and_sign_apk(apk_path: Path, pkg_name: str, keystore: Path, ks_alias: str, ks_pass: str) -> None:
    bt_dir = Path("/opt/android-sdk/build-tools/36.0.0")
    zipalign = str(bt_dir / "zipalign")
    apksigner = str(bt_dir / "apksigner")

    with tempfile.TemporaryDirectory() as td:
        tmp_unaligned = Path(td) / "unaligned.apk"
        tmp_aligned = Path(td) / "aligned.apk"

        with zipfile.ZipFile(apk_path, "r") as zin, zipfile.ZipFile(tmp_unaligned, "w") as zout:
            for item in zin.infolist():
                # Strip old signature entries before re-signing
                if item.filename.startswith("META-INF/") and (
                    item.filename.endswith(".RSA")
                    or item.filename.endswith(".DSA")
                    or item.filename.endswith(".EC")
                    or item.filename.endswith(".SF")
                    or item.filename == "META-INF/MANIFEST.MF"
                ):
                    continue
                data = zin.read(item.filename)
                if item.filename == "AndroidManifest.xml":
                    data = patch_axml_provider_authority(data, pkg_name)
                zinfo = zipfile.ZipInfo(item.filename, date_time=item.date_time)
                zinfo.compress_type = item.compress_type
                zinfo.external_attr = item.external_attr
                zinfo.create_system = item.create_system
                zout.writestr(zinfo, data)

        subprocess.run([zipalign, "-f", "-p", "4", str(tmp_unaligned), str(tmp_aligned)], check=True)
        subprocess.run(
            [
                apksigner, "sign",
                "--v1-signing-enabled", "true",
                "--v2-signing-enabled", "true",
                "--v3-signing-enabled", "true",
                "--ks", str(keystore),
                "--ks-key-alias", ks_alias,
                "--ks-pass", f"pass:{ks_pass}",
                "--key-pass", f"pass:{ks_pass}",
                "--out", str(apk_path),
                str(tmp_aligned),
            ],
            check=True,
        )

    # Verify all 3 checks
    subprocess.run([zipalign, "-c", "4", str(apk_path)], check=True)
    subprocess.run([apksigner, "verify", "--verbose", str(apk_path)], check=True)
    xml = subprocess.check_output(
        [str(bt_dir / "aapt2"), "dump", "xmltree", str(apk_path), "--file", "AndroidManifest.xml"],
        text=True,
        stderr=subprocess.DEVNULL,
    )
    auths = [line.strip() for line in xml.splitlines() if "authorities(" in line]
    print("PATCHED_AUTHORITIES:", auths)
    assert len(set(auths)) == len(auths) and len(auths) >= 2, f"Duplicate authorities remain: {auths}"
    print(f"FIX_ANDROID_APK_OK: {apk_path} ({apk_path.stat().st_size / 1e6:.2f} MB)")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--apk", required=True)
    p.add_argument("--package", default="com.spd.dekabase")
    p.add_argument("--keystore", default=os.path.expanduser("~/.local/share/godot/keystores/debug.keystore"))
    p.add_argument("--alias", default="androiddebugkey")
    p.add_argument("--pass", dest="ks_pass", default="android")
    args = p.parse_args()
    fix_and_sign_apk(Path(args.apk), args.package, Path(args.keystore), args.alias, args.ks_pass)
