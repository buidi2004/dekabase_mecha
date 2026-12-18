#!/usr/bin/env python3
"""Xuất bộ khối 3D Blockout chuẩn tỷ lệ mét 1:1 (.obj + .mtl và binary glTF 2.0 .glb) không cần Blender:
- Dùng ngay cho Hybrid Pipeline (Hướng 1):
    * Meshy N1 Retexture: tải .glb/.obj lên kèm 4 ảnh trực diện để AI nướng map PBR 4K/8K giữ khít 100% khớp biến hình!
    * Hyper3D Rodin: nạp .obj/.glb làm khung Bounding Box / Voxel lock để AI đắp chi tiết cứng không méo tỷ lệ!
    * Godot 4.8: kiểm chứng ngay cơ chế nạp nóng cụm rời `assets/models/parts/*.glb`.

Cách chạy:
    python3 tools/export_blockout_clusters.py
"""

import json
import math
import os
import struct
from typing import Dict, List, Tuple

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "ai_3d_pipeline", "blockouts")

# Bảng vật liệu chuẩn nguyên tác S.P.D. (khớp 100% 8 khe shader Godot 4.8)
MATERIALS: Dict[str, Dict] = {
    "Mat_Anubicium_White":  {"rgb": (0.92, 0.94, 0.98), "metallic": 0.26, "roughness": 0.26, "emissive": (0.0, 0.0, 0.0)},
    "Mat_Anubicium_Blue":   {"rgb": (0.07, 0.27, 0.72), "metallic": 0.46, "roughness": 0.24, "emissive": (0.0, 0.0, 0.0)},
    "Mat_Anubicium_Navy":   {"rgb": (0.05, 0.11, 0.25), "metallic": 0.42, "roughness": 0.32, "emissive": (0.0, 0.0, 0.0)},
    "Mat_Anubicium_Dark":   {"rgb": (0.11, 0.13, 0.18), "metallic": 0.68, "roughness": 0.40, "emissive": (0.0, 0.0, 0.0)},
    "Mat_Anubicium_Silver": {"rgb": (0.73, 0.78, 0.85), "metallic": 0.82, "roughness": 0.23, "emissive": (0.0, 0.0, 0.0)},
    "Mat_Glass_Blue":       {"rgb": (0.07, 0.56, 0.90), "metallic": 0.18, "roughness": 0.08, "emissive": (0.08, 0.36, 0.55)},
    "Mat_Siren_Red":        {"rgb": (0.98, 0.12, 0.12), "metallic": 0.12, "roughness": 0.15, "emissive": (0.85, 0.12, 0.10)},
    "Mat_Decal_SPD":        {"rgb": (0.98, 0.78, 0.16), "metallic": 0.65, "roughness": 0.22, "emissive": (0.28, 0.21, 0.04)},
    "Mat_Chest_Grid":       {"rgb": (0.10, 0.58, 0.85), "metallic": 0.30, "roughness": 0.22, "emissive": (0.75, 0.58, 0.15)},
}


def rot_yxz_matrix(rot_deg: Tuple[float, float, float]):
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    # R = Ry * Rx * Rz (chuẩn Euler YXZ của Godot)
    return (
        (cy * cz + sy * sx * sz, cy * (-sz) + sy * sx * cz, sy * cx),
        (cx * sz,                cx * cz,                   -sx),
        (-sy * cz + cy * sx * sz, sy * sz + cy * sx * cz,   cy * cx),
    )


def apply_xf(v: Tuple[float, float, float], m, pos: Tuple[float, float, float]):
    x, y, z = v
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + pos[0],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + pos[1],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + pos[2],
    )


def apply_rot(n: Tuple[float, float, float], m):
    x, y, z = n
    rx = m[0][0] * x + m[0][1] * y + m[0][2] * z
    ry = m[1][0] * x + m[1][1] * y + m[1][2] * z
    rz = m[2][0] * x + m[2][1] * y + m[2][2] * z
    ln = math.sqrt(rx * rx + ry * ry + rz * rz) or 1.0
    return (rx / ln, ry / ln, rz / ln)


class MeshBuilder:
    """Gom nhóm hình học theo vật liệu, hỗ trợ xuất song song .obj+.mtl và binary glTF 2.0 (.glb)."""

    def __init__(self, name: str):
        self.name = name
        self.groups: Dict[str, Dict[str, List]] = {}

    def _grp(self, mat_name: str):
        if mat_name not in self.groups:
            self.groups[mat_name] = {"pos": [], "nrm": [], "uv": [], "idx": []}
        return self.groups[mat_name]

    def add_box(self, size_xyz, pos_xyz, mat_name: str, rot_deg=(0.0, 0.0, 0.0)):
        g = self._grp(mat_name)
        hx, hy, hz = size_xyz[0] * 0.5, size_xyz[1] * 0.5, size_xyz[2] * 0.5
        m = rot_yxz_matrix(rot_deg)
        # 6 mặt chuẩn CCW nhìn từ ngoài vào
        faces = [
            ((0, 0, 1),  [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
            ((0, 0, -1), [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)]),
            ((1, 0, 0),  [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)]),
            ((-1, 0, 0), [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)]),
            ((0, 1, 0),  [(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)]),
            ((0, -1, 0), [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]),
        ]
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        for fn, verts in faces:
            base = len(g["pos"])
            rn = apply_rot(fn, m)
            for v, uv in zip(verts, uvs):
                g["pos"].append(apply_xf(v, m, pos_xyz))
                g["nrm"].append(rn)
                g["uv"].append(uv)
            g["idx"].extend([base, base + 1, base + 2, base, base + 2, base + 3])

    def add_cyl(self, radius: float, height: float, pos_xyz, mat_name: str, rot_deg=(0.0, 0.0, 0.0), segs: int = 16):
        g = self._grp(mat_name)
        hy = height * 0.5
        m = rot_yxz_matrix(rot_deg)
        # Mặt bên hình trụ
        for i in range(segs):
            a0 = (i / segs) * 2.0 * math.pi
            a1 = ((i + 1) / segs) * 2.0 * math.pi
            c0, s0 = math.cos(a0), math.sin(a0)
            c1, s1 = math.cos(a1), math.sin(a1)
            base = len(g["pos"])
            verts = [
                (radius * c0, -hy, radius * s0),
                (radius * c1, -hy, radius * s1),
                (radius * c1,  hy, radius * s1),
                (radius * c0,  hy, radius * s0),
            ]
            nrms = [(c0, 0.0, s0), (c1, 0.0, s1), (c1, 0.0, s1), (c0, 0.0, s0)]
            uvs = [(i / segs, 0.0), ((i + 1) / segs, 0.0), ((i + 1) / segs, 1.0), (i / segs, 1.0)]
            for v, n, uv in zip(verts, nrms, uvs):
                g["pos"].append(apply_xf(v, m, pos_xyz))
                g["nrm"].append(apply_rot(n, m))
                g["uv"].append(uv)
            # Chú ý CCW ngoài trụ với góc thuận chiều X->Z là (0, 2, 1) & (0, 3, 2)
            g["idx"].extend([base, base + 2, base + 1, base, base + 3, base + 2])
        # Hai nắp trên & dưới
        for cap_sign in (1.0, -1.0):
            yc = cap_sign * hy
            cn = apply_rot((0.0, cap_sign, 0.0), m)
            center_i = len(g["pos"])
            g["pos"].append(apply_xf((0.0, yc, 0.0), m, pos_xyz))
            g["nrm"].append(cn)
            g["uv"].append((0.5, 0.5))
            ring_start = len(g["pos"])
            for i in range(segs):
                a = (i / segs) * 2.0 * math.pi
                c, s = math.cos(a), math.sin(a)
                g["pos"].append(apply_xf((radius * c, yc, radius * s), m, pos_xyz))
                g["nrm"].append(cn)
                g["uv"].append((0.5 + 0.5 * c, 0.5 + 0.5 * s))
            for i in range(segs):
                nxt = (i + 1) % segs
                if cap_sign > 0:
                    g["idx"].extend([center_i, ring_start + nxt, ring_start + i])
                else:
                    g["idx"].extend([center_i, ring_start + i, ring_start + nxt])

    def bounds(self):
        xs, ys, zs = [], [], []
        for g in self.groups.values():
            for x, y, z in g["pos"]:
                xs.append(x); ys.append(y); zs.append(z)
        return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))

    def export_obj(self, obj_path: str):
        mtl_path = os.path.splitext(obj_path)[0] + ".mtl"
        mtl_name = os.path.basename(mtl_path)
        with open(mtl_path, "w", encoding="utf-8") as mf:
            mf.write(f"# DekaBase S.P.D. Blockout Materials ({self.name})\n")
            for mname in self.groups.keys():
                md = MATERIALS[mname]
                r, gr, b = md["rgb"]
                er, eg, eb = md["emissive"]
                mf.write(f"\nnewmtl {mname}\n")
                mf.write(f"Kd {r:.4f} {gr:.4f} {b:.4f}\n")
                mf.write(f"Ke {er:.4f} {eg:.4f} {eb:.4f}\n")
                mf.write(f"Pm {md['metallic']:.3f}\nPr {md['roughness']:.3f}\nd 1.0\n")

        with open(obj_path, "w", encoding="utf-8") as of:
            of.write(f"# DekaBase S.P.D. 1:1 Metric Blockout — {self.name} (+Y Up, -Z Front, Units: Meters)\n")
            of.write(f"mtllib {mtl_name}\n")
            v_off = 1
            for mname, g in self.groups.items():
                of.write(f"\ng {self.name}_{mname}\nusemtl {mname}\n")
                for x, y, z in g["pos"]:
                    of.write(f"v {x:.5f} {y:.5f} {z:.5f}\n")
                for u, v in g["uv"]:
                    of.write(f"vt {u:.5f} {v:.5f}\n")
                for nx, ny, nz in g["nrm"]:
                    of.write(f"vn {nx:.5f} {ny:.5f} {nz:.5f}\n")
                idx = g["idx"]
                for i in range(0, len(idx), 3):
                    a, b, c = idx[i] + v_off, idx[i + 1] + v_off, idx[i + 2] + v_off
                    of.write(f"f {a}/{a}/{a} {b}/{b}/{b} {c}/{c}/{c}\n")
                v_off += len(g["pos"])

    def export_glb(self, glb_path: str):
        bin_buf = bytearray()
        buffer_views = []
        accessors = []
        gltf_mats = []
        primitives = []

        def pad4(buf: bytearray):
            rem = len(buf) % 4
            if rem:
                buf.extend(b"\x00" * (4 - rem))

        def push_bv(raw: bytes, target: int) -> int:
            pad4(bin_buf)
            off = len(bin_buf)
            bin_buf.extend(raw)
            bv_idx = len(buffer_views)
            buffer_views.append({"buffer": 0, "byteOffset": off, "byteLength": len(raw), "target": target})
            return bv_idx

        for mat_idx, (mname, g) in enumerate(self.groups.items()):
            md = MATERIALS[mname]
            r, gr, b = md["rgb"]
            m_dict = {
                "name": mname,
                "pbrMetallicRoughness": {
                    "baseColorFactor": [r, gr, b, 1.0],
                    "metallicFactor": md["metallic"],
                    "roughnessFactor": md["roughness"],
                },
            }
            if any(c > 0.001 for c in md["emissive"]):
                m_dict["emissiveFactor"] = list(md["emissive"])
            gltf_mats.append(m_dict)

            # POSITION
            pos_raw = b"".join(struct.pack("<fff", *p) for p in g["pos"])
            bv_pos = push_bv(pos_raw, 34962)
            p_min = [min(p[k] for p in g["pos"]) for k in range(3)]
            p_max = [max(p[k] for p in g["pos"]) for k in range(3)]
            acc_pos = len(accessors)
            accessors.append({
                "bufferView": bv_pos, "componentType": 5126, "count": len(g["pos"]),
                "type": "VEC3", "min": p_min, "max": p_max,
            })

            # NORMAL
            nrm_raw = b"".join(struct.pack("<fff", *n) for n in g["nrm"])
            bv_nrm = push_bv(nrm_raw, 34962)
            acc_nrm = len(accessors)
            accessors.append({
                "bufferView": bv_nrm, "componentType": 5126, "count": len(g["nrm"]), "type": "VEC3",
            })

            # TEXCOORD_0
            uv_raw = b"".join(struct.pack("<ff", *u) for u in g["uv"])
            bv_uv = push_bv(uv_raw, 34962)
            acc_uv = len(accessors)
            accessors.append({
                "bufferView": bv_uv, "componentType": 5126, "count": len(g["uv"]), "type": "VEC2",
            })

            # INDICES (UNSIGNED_INT)
            idx_raw = struct.pack(f"<{len(g['idx'])}I", *g["idx"])
            bv_idx = push_bv(idx_raw, 34963)
            acc_idx = len(accessors)
            accessors.append({
                "bufferView": bv_idx, "componentType": 5125, "count": len(g["idx"]), "type": "SCALAR",
            })

            primitives.append({
                "attributes": {"POSITION": acc_pos, "NORMAL": acc_nrm, "TEXCOORD_0": acc_uv},
                "indices": acc_idx,
                "material": mat_idx,
                "mode": 4,
            })

        pad4(bin_buf)
        gltf = {
            "asset": {"version": "2.0", "generator": "DekaBase_Hybrid_Blockout_Exporter"},
            "scene": 0,
            "scenes": [{"name": self.name, "nodes": [0]}],
            "nodes": [{"name": self.name, "mesh": 0}],
            "meshes": [{"name": self.name, "primitives": primitives}],
            "materials": gltf_mats,
            "buffers": [{"byteLength": len(bin_buf)}],
            "bufferViews": buffer_views,
            "accessors": accessors,
        }
        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        while len(json_bytes) % 4 != 0:
            json_bytes += b" "

        total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
        with open(glb_path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, total_len))
            f.write(struct.pack("<I4s", len(json_bytes), b"JSON"))
            f.write(json_bytes)
            f.write(struct.pack("<I4s", len(bin_buf), b"BIN\x00"))
            f.write(bin_buf)


def build_cluster_01a_head(mb: MeshBuilder, off=(0.0, 0.0, 0.0)):
    ox, oy, oz = off
    mb.add_cyl(4.2, 3.6, (ox, oy + 0.4, oz), "Mat_Anubicium_Dark")
    for s in (-1, 1):
        mb.add_cyl(0.65, 3.8, (ox + s * 3.0, oy + 1.0, oz - 1.8), "Mat_Anubicium_Silver")
    mb.add_box((10.6, 9.8, 11.4), (ox, oy + 5.8, oz + 0.2), "Mat_Anubicium_White")
    mb.add_box((10.8, 2.2, 3.8), (ox, oy + 8.8, oz - 4.6), "Mat_Anubicium_White", (8.0, 0.0, 0.0))
    mb.add_box((5.6, 2.6, 11.2), (ox, oy + 11.2, oz + 0.2), "Mat_Anubicium_Blue")
    mb.add_box((2.4, 2.5, 1.4), (ox, oy + 9.7, oz - 5.8), "Mat_Decal_SPD")
    mb.add_box((9.4, 4.0, 1.6), (ox, oy + 5.9, oz - 5.1), "Mat_Anubicium_Dark")
    mb.add_box((8.8, 3.2, 1.4), (ox, oy + 5.9, oz - 5.55), "Mat_Glass_Blue")
    for s in (-1, 1):
        mb.add_box((2.3, 0.72, 0.30), (ox + s * 2.1, oy + 5.95, oz - 6.28), "Mat_Decal_SPD", (0.0, 0.0, s * 7.0))
        mb.add_box((2.2, 4.6, 4.4), (ox + s * 4.5, oy + 3.2, oz - 3.6), "Mat_Anubicium_White")
    mb.add_box((5.8, 3.2, 2.0), (ox, oy + 2.8, oz - 5.1), "Mat_Anubicium_Silver")
    mb.add_box((4.2, 0.36, 0.35), (ox, oy + 3.3, oz - 6.15), "Mat_Anubicium_Dark")
    mb.add_box((4.2, 0.36, 0.35), (ox, oy + 2.45, oz - 6.15), "Mat_Anubicium_Dark")
    mb.add_box((2.8, 1.3, 1.6), (ox, oy + 1.2, oz - 5.35), "Mat_Siren_Red")
    for s in (-1, 1):
        mb.add_box((1.6, 5.2, 4.6), (ox + s * 5.9, oy + 6.0, oz - 0.2), "Mat_Anubicium_Dark")
        mb.add_cyl(1.35, 5.0, (ox + s * 6.75, oy + 6.0, oz - 0.4), "Mat_Siren_Red")
        mb.add_cyl(1.48, 0.65, (ox + s * 6.75, oy + 8.7, oz - 0.4), "Mat_Anubicium_Silver")
        mb.add_cyl(1.48, 0.65, (ox + s * 6.75, oy + 3.3, oz - 0.4), "Mat_Anubicium_Silver")


def build_cluster_01b_anubian(mb: MeshBuilder, off=(0.0, 0.0, 0.0)):
    ox, oy, oz = off
    mb.add_box((10.8, 9.0, 6.2), (ox, oy + 0.2, oz), "Mat_Anubicium_Blue")
    mb.add_box((9.6, 2.8, 4.4), (ox, oy + 3.8, oz - 1.6), "Mat_Anubicium_White")
    mb.add_box((4.8, 3.6, 5.2), (ox, oy - 1.8, oz - 3.8), "Mat_Anubicium_Silver")
    mb.add_box((2.2, 1.5, 1.2), (ox, oy - 0.9, oz - 6.5), "Mat_Anubicium_Dark")
    mb.add_box((4.0, 1.8, 4.0), (ox, oy - 4.1, oz - 2.8), "Mat_Anubicium_White")
    mb.add_box((1.8, 2.2, 1.2), (ox, oy + 2.6, oz - 3.4), "Mat_Glass_Blue", (0.0, 0.0, 45.0))
    for s in (-1, 1):
        mb.add_box((2.5, 8.2, 2.2), (ox + s * 4.2, oy + 7.2, oz + 0.2), "Mat_Anubicium_Blue", (0.0, 0.0, -s * 11.0))
        mb.add_box((1.4, 6.4, 2.5), (ox + s * 4.2, oy + 7.0, oz + 0.1), "Mat_Anubicium_Silver", (0.0, 0.0, -s * 11.0))
        mb.add_box((1.8, 1.3, 2.4), (ox + s * 4.9, oy + 10.9, oz + 0.2), "Mat_Decal_SPD", (0.0, 0.0, -s * 11.0))
        mb.add_box((3.1, 1.3, 1.2), (ox + s * 2.7, oy + 1.2, oz - 3.2), "Mat_Decal_SPD", (0.0, 0.0, s * 14.0))


def build_cluster_02_chest_core(mb: MeshBuilder, off=(0.0, 0.0, 0.0)):
    """Lõi lưới Volcanic Buster (19.6 x 18.8 x 2.6 m) khớp khít vào khe ngực mở của Robo để 2 cánh giáp vẫn đóng/mở động!"""
    ox, oy, oz = off
    mb.add_box((19.6, 18.8, 2.4), (ox, oy, oz + 0.4), "Mat_Anubicium_Dark")
    mb.add_box((18.4, 17.4, 1.8), (ox, oy, oz), "Mat_Anubicium_Silver")
    mb.add_box((17.2, 16.0, 1.4), (ox, oy, oz - 0.4), "Mat_Chest_Grid")
    for sx in (-1, 1):
        for sy in (-1, 1):
            mb.add_box((1.6, 1.6, 1.0), (ox + sx * 8.1, oy + sy * 7.3, oz - 0.6), "Mat_Decal_SPD")


def build_cluster_02_chest(mb: MeshBuilder, off=(0.0, 0.0, 0.0)):
    ox, oy, oz = off
    mb.add_box((25.6, 28.0, 20.8), (ox, oy + 14.0, oz + 0.6), "Mat_Anubicium_White")
    mb.add_box((26.2, 4.8, 21.8), (ox, oy + 25.8, oz + 0.4), "Mat_Anubicium_Blue")
    mb.add_box((24.2, 24.8, 6.4), (ox, oy + 14.0, oz + 11.8), "Mat_Anubicium_White")
    mb.add_box((19.6, 18.8, 2.4), (ox, oy + 13.6, oz - 9.8), "Mat_Anubicium_Dark")
    mb.add_box((18.4, 17.4, 1.8), (ox, oy + 13.6, oz - 10.2), "Mat_Anubicium_Silver")
    mb.add_box((17.2, 16.0, 1.4), (ox, oy + 13.6, oz - 10.6), "Mat_Chest_Grid")
    for sx in (-1, 1):
        mb.add_box((4.2, 2.0, 1.4), (ox + sx * 7.8, oy + 25.6, oz - 10.4), "Mat_Anubicium_Silver")
        mb.add_box((2.8, 1.3, 1.4), (ox + sx * 10.2, oy + 27.6, oz - 10.4), "Mat_Siren_Red")
        for sy in (-1, 1):
            mb.add_box((1.6, 1.6, 1.0), (ox + sx * 8.1, oy + 13.6 + sy * 7.3, oz - 10.8), "Mat_Decal_SPD")
        # Hai cánh giáp ngực mở ~104° để Meshy N1 / Rodin nhìn trọn lõi năng lượng
        mb.add_box((1.8, 19.2, 10.3), (ox + sx * 12.2, oy + 13.6, oz - 16.2), "Mat_Anubicium_White", (0.0, -sx * 14.0, 0.0))
        mb.add_box((2.2, 15.6, 9.0), (ox + sx * 12.1, oy + 13.2, oz - 16.2), "Mat_Anubicium_Blue", (0.0, -sx * 14.0, 0.0))


def build_cluster_03_shoulder_arm(mb: MeshBuilder, side: int = -1, off=(0.0, 0.0, 0.0)):
    ox, oy, oz = off
    # Gốc (0,0,0) đặt tại tâm khớp vai trái (Bone_Shoulder_L)
    mb.add_box((5.2, 7.6, 8.4), (ox - side * 5.6, oy, oz), "Mat_Anubicium_Dark")
    mb.add_cyl(3.1, 6.2, (ox - side * 5.4, oy, oz), "Mat_Anubicium_Silver", (0.0, 0.0, 90.0))
    mb.add_box((10.8, 15.6, 15.4), (ox, oy, oz), "Mat_Anubicium_White")
    mb.add_box((11.2, 6.4, 15.8), (ox, oy + 5.0, oz), "Mat_Anubicium_Blue")
    mb.add_box((6.6, 5.0, 1.2), (ox, oy - 2.4, oz - 7.6), "Mat_Anubicium_Dark")
    mb.add_box((4.0, 1.5, 7.0), (ox, oy + 8.8, oz - 1.2), "Mat_Siren_Red")
    mb.add_box((0.9, 6.8, 11.4), (ox + side * 5.5, oy, oz), "Mat_Decal_SPD")
    mb.add_box((1.1, 5.8, 10.4), (ox + side * 5.6, oy, oz), "Mat_Anubicium_Navy")
    # Tay + Bàn tay 5 nòng Finger Missiles
    mb.add_box((7.2, 13.5, 8.4), (ox, oy - 14.2, oz), "Mat_Anubicium_Dark")
    mb.add_box((7.8, 2.2, 8.8), (ox, oy - 14.2, oz), "Mat_Anubicium_Silver")
    mb.add_box((9.0, 15.4, 10.2), (ox, oy - 28.0, oz - 0.4), "Mat_Anubicium_White")
    mb.add_box((2.0, 13.0, 8.8), (ox + side * 4.8, oy - 28.0, oz - 0.4), "Mat_Anubicium_Blue")
    mb.add_box((9.4, 1.4, 10.5), (ox, oy - 33.6, oz - 0.4), "Mat_Decal_SPD")
    mb.add_box((7.6, 2.0, 8.2), (ox, oy - 35.8, oz - 0.4), "Mat_Anubicium_Silver")
    mb.add_box((6.8, 6.2, 7.2), (ox, oy - 39.2, oz - 0.4), "Mat_Anubicium_Dark")
    mb.add_box((1.8, 3.4, 2.2), (ox - side * 3.8, oy - 39.6, oz - 2.0), "Mat_Anubicium_Silver", (0.0, 0.0, side * 18.0))
    for fi in range(5):
        fx = (fi - 2.0) * 1.25
        mb.add_cyl(0.44, 3.2, (ox + fx, oy - 43.2, oz - 1.4), "Mat_Anubicium_Silver", segs=12)
        mb.add_cyl(0.34, 0.65, (ox + fx, oy - 45.0, oz - 1.4), "Mat_Siren_Red", segs=12)


def build_cluster_04a_knee_cannon(mb: MeshBuilder, off=(0.0, 0.0, 0.0)):
    ox, oy, oz = off
    mb.add_box((5.2, 7.6, 12.8), (ox, oy, oz), "Mat_Anubicium_Dark")
    mb.add_box((5.6, 4.4, 8.2), (ox, oy, oz + 0.4), "Mat_Anubicium_Blue")
    mb.add_box((5.7, 1.0, 2.0), (ox, oy + 2.6, oz - 4.2), "Mat_Decal_SPD")
    for by in (-1.45, 1.45):
        mb.add_cyl(0.92, 12.4, (ox, oy + by, oz - 10.6), "Mat_Anubicium_Silver", (90.0, 0.0, 0.0), 14)
        mb.add_cyl(1.05, 1.2, (ox, oy + by, oz - 15.8), "Mat_Anubicium_Dark", (90.0, 0.0, 0.0), 14)
        mb.add_cyl(0.78, 0.7, (ox, oy + by, oz - 16.8), "Mat_Glass_Blue", (90.0, 0.0, 0.0), 14)


def build_cluster_04b_crawler_treads(mb: MeshBuilder, off=(0.0, 0.0, 0.0)):
    ox, oy, oz = off
    # Đặt dọc theo trục Y (từ -12.2 đến +12.2) khớp hệt khoang bánh xích mặt sau ống chân!
    mb.add_box((11.6, 24.4, 5.4), (ox, oy, oz), "Mat_Anubicium_Dark")
    mb.add_box((12.0, 23.6, 1.6), (ox, oy, oz - 2.2), "Mat_Anubicium_White")
    mb.add_box((12.2, 22.0, 1.8), (ox, oy, oz + 0.8), "Mat_Anubicium_Blue")
    for wi in range(5):
        wy = 9.5 - wi * 4.8
        mb.add_cyl(2.2, 12.4, (ox, oy + wy, oz + 1.8), "Mat_Anubicium_Dark", (0.0, 0.0, 90.0), 16)
        mb.add_cyl(1.15, 13.0, (ox, oy + wy, oz + 1.8), "Mat_Anubicium_Silver", (0.0, 0.0, 90.0), 14)


def build_full_robo(mb: MeshBuilder):
    # Hông (Y = 42)
    mb.add_box((26.2, 9.8, 20.0), (0, 43.0, 0), "Mat_Anubicium_Dark")
    mb.add_box((8.4, 8.8, 2.6), (0, 43.0, -10.3), "Mat_Decal_SPD")
    mb.add_box((6.8, 7.0, 2.9), (0, 43.0, -10.4), "Mat_Anubicium_Navy")
    for s in (-1, 1):
        mb.add_box((8.2, 8.6, 2.4), (s * 8.4, 42.6, -10.1), "Mat_Anubicium_White")
        mb.add_box((7.4, 2.6, 2.7), (s * 8.4, 40.0, -10.2), "Mat_Anubicium_Blue")
    # Ngực + Đầu + Đầu chó sau lưng + 2 Vai/Tay + 2 Chân/Pháo gối/Bánh xích
    build_cluster_02_chest(mb, (0.0, 48.0, 0.0))
    build_cluster_01a_head(mb, (0.0, 76.0, 0.0))
    build_cluster_03_shoulder_arm(mb, -1, (-19.6, 69.5, 0.0))
    build_cluster_03_shoulder_arm(mb, 1, (19.6, 69.5, 0.0))
    for s in (-1, 1):
        lx = s * 9.2
        mb.add_box((13.6, 17.6, 17.2), (lx, 33.5, 0), "Mat_Anubicium_White")
        mb.add_box((11.4, 6.0, 3.0), (lx, 25.2, -10.8), "Mat_Anubicium_Blue")
        mb.add_box((15.4, 25.0, 23.2), (lx, 13.4, 0), "Mat_Anubicium_White")
        mb.add_box((12.6, 9.6, 2.2), (lx, 19.0, -11.5), "Mat_Anubicium_Blue")
        mb.add_box((11.2, 11.4, 1.8), (lx, 6.8, -11.5), "Mat_Anubicium_Silver")
        mb.add_box((9.6, 9.8, 2.1), (lx, 6.8, -11.6), "Mat_Anubicium_Dark")
        mb.add_box((11.4, 1.3, 2.2), (lx, 12.8, -11.6), "Mat_Decal_SPD")
        mb.add_box((16.2, 2.8, 25.4), (lx, 1.4, -0.8), "Mat_Anubicium_Dark")
        mb.add_box((13.2, 2.4, 4.6), (lx, 1.2, -12.4), "Mat_Anubicium_Blue")
        build_cluster_04b_crawler_treads(mb, (lx, 13.0, 11.8))
        build_cluster_04a_knee_cannon(mb, (lx + s * 8.6, 24.0, -1.0))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    specs = [
        ("cluster_01a_head_robo", build_cluster_01a_head),
        ("cluster_01b_anubian_crest", build_cluster_01b_anubian),
        ("cluster_02_chest_core", build_cluster_02_chest_core),
        ("cluster_02_chest_volcanic", build_cluster_02_chest),
        ("cluster_03_shoulder_arm_l", lambda mb: build_cluster_03_shoulder_arm(mb, -1)),
        ("cluster_04a_knee_cannon", build_cluster_04a_knee_cannon),
        ("cluster_04b_crawler_treads", build_cluster_04b_crawler_treads),
        ("dekabase_robo_full_blockout", build_full_robo),
    ]
    manifest = {}
    for name, fn in specs:
        mb = MeshBuilder(name)
        fn(mb)
        obj_p = os.path.join(OUT_DIR, f"{name}.obj")
        glb_p = os.path.join(OUT_DIR, f"{name}.glb")
        mb.export_obj(obj_p)
        mb.export_glb(glb_p)
        bmin, bmax = mb.bounds()
        dims = [round(bmax[k] - bmin[k], 2) for k in range(3)]
        tris = sum(len(g["idx"]) // 3 for g in mb.groups.values())
        manifest[name] = {
            "obj": f"blockouts/{name}.obj",
            "glb": f"blockouts/{name}.glb",
            "dimensions_m": {"x": dims[0], "y": dims[1], "z": dims[2]},
            "triangles": tris,
            "glb_bytes": os.path.getsize(glb_p),
        }
        print(f"[OK] {name}: {dims[0]}×{dims[1]}×{dims[2]} m | {tris} tris | {os.path.getsize(glb_p)} B")

    with open(os.path.join(OUT_DIR, "blockouts_manifest.json"), "w", encoding="utf-8") as mf:
        json.dump(manifest, mf, indent=2, ensure_ascii=False)
    print(f"[DONE] Xuất xong {len(specs)} bộ Blockout (.obj/.mtl + .glb) tại {OUT_DIR}")


if __name__ == "__main__":
    main()
