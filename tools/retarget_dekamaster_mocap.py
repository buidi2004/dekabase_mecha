#!/usr/bin/env python3
"""Standalone Blender 4.2 LTS CLI batch humanoid animation retargeter for DekaMaster.

Imports every .fbx, .bvh, and .glb animation clip from --in-dir, auto-maps
Mixamo (mixamorig:*), Cascadeur, AccuRIG (CC_Base_*), Rokoko, and Godot Humanoid
skeletons onto the standard 22-bone Humanoid skeleton, retargets using clean
rest-pose-aware world-space COPY_ROTATION constraints + hip-height-scaled root
COPY_LOCATION, bakes each clip via bpy.ops.nla.bake into a clean NLA track,
clamps foot ground penetration (Z >= 0.0), verifies 100% rigid armor weight
preservation, and exports GLB + FBX for Godot 4.8.

Usage:
    /home/buidi/.local/bin/blender --background \\
      --python tools/retarget_dekamaster_mocap.py -- \\
      --rig exports/dekamaster_anim_kit/dekamaster_clean_rigged.blend \\
      --in-dir assets/animations/dekamaster_mocap \\
      --out exports/dekamaster_anim_kit/dekamaster_with_mocap.glb
"""

from __future__ import annotations

import argparse
import math
import os
import re
import sys
from typing import Dict, List, Optional, Sequence, Tuple


# ---------------------------------------------------------------------------
# Standard 22-Bone Target Humanoid Skeleton + Optional Finger Bones
# ---------------------------------------------------------------------------

CANONICAL_HUMANOID_BONES: Tuple[str, ...] = (
    "Hips",
    "Spine",
    "Spine1",
    "Spine2",
    "Neck",
    "Head",
    "LeftShoulder",
    "LeftArm",
    "LeftForeArm",
    "LeftHand",
    "RightShoulder",
    "RightArm",
    "RightForeArm",
    "RightHand",
    "LeftUpLeg",
    "LeftLeg",
    "LeftFoot",
    "LeftToeBase",
    "RightUpLeg",
    "RightLeg",
    "RightFoot",
    "RightToeBase",
)

# Bones where shortest-arc rest-pose limb direction alignment (T-pose <-> A-pose)
# is safe and prevents arm-torso clipping when source & target rest poses differ.
LIMB_ALIGN_CANONICAL_BONES = frozenset({
    "LeftArm",
    "LeftForeArm",
    "RightArm",
    "RightForeArm",
    "LeftUpLeg",
    "LeftLeg",
    "RightUpLeg",
    "RightLeg",
})

FOOT_CANONICAL_BONES: Tuple[str, ...] = (
    "LeftFoot",
    "LeftToeBase",
    "RightFoot",
    "RightToeBase",
)

# Whole-token or explicit helper/twist patterns that must NOT match primary joints.
REJECT_TOKEN_RE = re.compile(
    r"(?:^|[._\-\s:])("
    r"twist\d*|roll\d*|sharebone|helper|corrective|muscle|breast|"
    r"ik|pole|target|ctrl|mch|wgt|end|nub|leaf|"
    r"eye[lr]?|jaw|teeth|tongue|ear[lr]?|"
    r"weapon|prop|sword|sheath|license|cape|coat|skirt|hair"
    r")(?:$|[._\-\s:])",
    re.IGNORECASE,
)
REJECT_SUBSTRINGS: Tuple[str, ...] = (
    "twist",
    "sharebone",
    "corrective",
    "clavicle_pec",
    "top_end",
)

# Ordered priority aliases (normalized lowercase alphanumerics with optional side)
# covering:
#   - Standard Humanoid / Mixamo (mixamorig:Hips, mixamorig1:LeftArm, ...)
#   - Cascadeur (pelvis, stomach, chest, clavicle_l, arm_l, forearm_l, thigh_l, shin_l, ...)
#   - AccuRIG / Reallusion CC (CC_Base_Hip, CC_Base_Waist, CC_Base_Spine01, CC_Base_L_Upperarm, ...)
#   - Rokoko Studio / Rokoko Video (hip, spine, chest, upperChest, leftUpperArm, ...)
#   - Godot SkeletonProfileHumanoid / VRM / QuickMagic / Rigify / Legacy DekaMaster
SOURCE_ALIASES: Dict[str, Tuple[str, ...]] = {
    "Hips": (
        "hips",
        "hip",
        "pelvis",
        "cc_base_hip",
        "cc_base_pelvis",
        "bip01_pelvis",
        "bip001_pelvis",
        "mixamorig_hips",
        "root_hips",
        "cog",
        "center",
    ),
    "Spine": (
        "spine",
        "spine0",
        "spine_0",
        "spine01",
        "spine_01",
        "spine_1",
        "waist",
        "cc_base_waist",
        "stomach",
        "abdomen",
        "abdomenlower",
        "lowerback",
        "torso",
        "bip01_spine",
        "bip001_spine",
    ),
    "Spine1": (
        "spine1",
        "spine_1",
        "spine01",
        "spine_01",
        "spine02",
        "spine_02",
        "spine_2",
        "cc_base_spine01",
        "abdomenupper",
        "chestlower",
        "midspine",
        "spine_mid",
        "bip01_spine1",
        "bip001_spine1",
        "spine.001",
        "spine.002",
    ),
    "Spine2": (
        "spine2",
        "spine_2",
        "spine02",
        "spine_02",
        "spine03",
        "spine_03",
        "spine_3",
        "upperchest",
        "upper_chest",
        "chest",
        "chestupper",
        "cc_base_spine02",
        "ribcage",
        "thorax",
        "bip01_spine2",
        "bip001_spine2",
        "spine.003",
    ),
    "Neck": (
        "neck",
        "neck1",
        "neck_1",
        "neck01",
        "neck_01",
        "necktwist01",
        "cc_base_necktwist01",
        "cc_base_neck",
        "necklower",
        "bip01_neck",
        "bip001_neck",
        "spine.004",
    ),
    "Head": (
        "head",
        "cc_base_head",
        "headtop",
        "bip01_head",
        "bip001_head",
        "spine.006",
    ),
    "LeftShoulder": (
        "leftshoulder",
        "left_shoulder",
        "l_shoulder",
        "shoulder_l",
        "shoulder.l",
        "leftclavicle",
        "left_clavicle",
        "l_clavicle",
        "clavicle_l",
        "clavicle.l",
        "cc_base_l_clavicle",
        "leftcollar",
        "left_collar",
        "l_collar",
        "collar_l",
        "collar.l",
        "bip01_l_clavicle",
        "bip001_l_clavicle",
    ),
    "LeftArm": (
        "leftarm",
        "left_arm",
        "leftupperarm",
        "left_upperarm",
        "left_upper_arm",
        "leftuparm",
        "l_arm",
        "l_arm_upper",
        "l_upperarm",
        "l_upper_arm",
        "l_uparm",
        "arm_l",
        "arm.l",
        "upperarm_l",
        "upperarm.l",
        "upper_arm_l",
        "upper_arm.l",
        "uparm_l",
        "uparm.l",
        "cc_base_l_upperarm",
        "bip01_l_upperarm",
        "bip001_l_upperarm",
        "leftshldr",
        "lshldr",
    ),
    "LeftForeArm": (
        "leftforearm",
        "left_forearm",
        "leftlowerarm",
        "left_lowerarm",
        "left_lower_arm",
        "l_forearm",
        "l_arm_lower",
        "l_lowerarm",
        "l_lower_arm",
        "forearm_l",
        "forearm.l",
        "lowerarm_l",
        "lowerarm.l",
        "lower_arm_l",
        "lower_arm.l",
        "elbow_l",
        "elbow.l",
        "cc_base_l_forearm",
        "bip01_l_forearm",
        "bip001_l_forearm",
    ),
    "LeftHand": (
        "lefthand",
        "left_hand",
        "leftwrist",
        "left_wrist",
        "l_hand",
        "hand_l",
        "hand.l",
        "wrist_l",
        "wrist.l",
        "cc_base_l_hand",
        "bip01_l_hand",
        "bip001_l_hand",
    ),
    "RightShoulder": (
        "rightshoulder",
        "right_shoulder",
        "r_shoulder",
        "shoulder_r",
        "shoulder.r",
        "rightclavicle",
        "right_clavicle",
        "r_clavicle",
        "clavicle_r",
        "clavicle.r",
        "cc_base_r_clavicle",
        "rightcollar",
        "right_collar",
        "r_collar",
        "collar_r",
        "collar.r",
        "bip01_r_clavicle",
        "bip001_r_clavicle",
    ),
    "RightArm": (
        "rightarm",
        "right_arm",
        "rightupperarm",
        "right_upperarm",
        "right_upper_arm",
        "rightuparm",
        "r_arm",
        "r_arm_upper",
        "r_upperarm",
        "r_upper_arm",
        "r_uparm",
        "arm_r",
        "arm.r",
        "upperarm_r",
        "upperarm.r",
        "upper_arm_r",
        "upper_arm.r",
        "uparm_r",
        "uparm.r",
        "cc_base_r_upperarm",
        "bip01_r_upperarm",
        "bip001_r_upperarm",
        "rightshldr",
        "rshldr",
    ),
    "RightForeArm": (
        "rightforearm",
        "right_forearm",
        "rightlowerarm",
        "right_lowerarm",
        "right_lower_arm",
        "r_forearm",
        "r_arm_lower",
        "r_lowerarm",
        "r_lower_arm",
        "forearm_r",
        "forearm.r",
        "lowerarm_r",
        "lowerarm.r",
        "lower_arm_r",
        "lower_arm.r",
        "elbow_r",
        "elbow.r",
        "cc_base_r_forearm",
        "bip01_r_forearm",
        "bip001_r_forearm",
    ),
    "RightHand": (
        "righthand",
        "right_hand",
        "rightwrist",
        "right_wrist",
        "r_hand",
        "hand_r",
        "hand.r",
        "wrist_r",
        "wrist.r",
        "cc_base_r_hand",
        "bip01_r_hand",
        "bip001_r_hand",
    ),
    "LeftUpLeg": (
        "leftupleg",
        "left_upleg",
        "leftupperleg",
        "left_upperleg",
        "left_upper_leg",
        "leftthigh",
        "left_thigh",
        "l_upleg",
        "l_upperleg",
        "l_leg_upper",
        "l_thigh",
        "upleg_l",
        "upleg.l",
        "upperleg_l",
        "upper_leg_l",
        "thigh_l",
        "thigh.l",
        "cc_base_l_thigh",
        "bip01_l_thigh",
        "bip001_l_thigh",
        "lthigh",
    ),
    "LeftLeg": (
        "leftleg",
        "left_leg",
        "leftlowerleg",
        "left_lowerleg",
        "left_lower_leg",
        "leftshin",
        "left_shin",
        "leftcalf",
        "left_calf",
        "leftknee",
        "l_leg",
        "l_leg_lower",
        "l_lowerleg",
        "l_shin",
        "l_calf",
        "leg_l",
        "leg.l",
        "lowerleg_l",
        "lower_leg_l",
        "shin_l",
        "shin.l",
        "calf_l",
        "calf.l",
        "knee_l",
        "cc_base_l_calf",
        "bip01_l_calf",
        "bip001_l_calf",
        "lshin",
    ),
    "LeftFoot": (
        "leftfoot",
        "left_foot",
        "leftankle",
        "l_foot",
        "foot_l",
        "foot.l",
        "ankle_l",
        "ankle.l",
        "cc_base_l_foot",
        "bip01_l_foot",
        "bip001_l_foot",
        "lfoot",
    ),
    "LeftToeBase": (
        "lefttoebase",
        "left_toebase",
        "left_toe_base",
        "lefttoes",
        "left_toes",
        "lefttoe",
        "left_toe",
        "leftball",
        "left_ball",
        "l_toebase",
        "l_toe",
        "l_toes",
        "l_ball",
        "toebase_l",
        "toe_l",
        "toe.l",
        "toes_l",
        "toes.l",
        "ball_l",
        "ball.l",
        "foot_toe_l",
        "cc_base_l_toebase",
        "bip01_l_toe0",
        "bip001_l_toe0",
        "ltoe",
    ),
    "RightUpLeg": (
        "rightupleg",
        "right_upleg",
        "rightupperleg",
        "right_upperleg",
        "right_upper_leg",
        "rightthigh",
        "right_thigh",
        "r_upleg",
        "r_upperleg",
        "r_leg_upper",
        "r_thigh",
        "upleg_r",
        "upleg.r",
        "upperleg_r",
        "upper_leg_r",
        "thigh_r",
        "thigh.r",
        "cc_base_r_thigh",
        "bip01_r_thigh",
        "bip001_r_thigh",
        "rthigh",
    ),
    "RightLeg": (
        "rightleg",
        "right_leg",
        "rightlowerleg",
        "right_lowerleg",
        "right_lower_leg",
        "rightshin",
        "right_shin",
        "rightcalf",
        "right_calf",
        "rightknee",
        "r_leg",
        "r_leg_lower",
        "r_lowerleg",
        "r_shin",
        "r_calf",
        "leg_r",
        "leg.r",
        "lowerleg_r",
        "lower_leg_r",
        "shin_r",
        "shin.r",
        "calf_r",
        "calf.r",
        "knee_r",
        "cc_base_r_calf",
        "bip01_r_calf",
        "bip001_r_calf",
        "rshin",
    ),
    "RightFoot": (
        "rightfoot",
        "right_foot",
        "rightankle",
        "r_foot",
        "foot_r",
        "foot.r",
        "ankle_r",
        "ankle.r",
        "cc_base_r_foot",
        "bip01_r_foot",
        "bip001_r_foot",
        "rfoot",
    ),
    "RightToeBase": (
        "righttoebase",
        "right_toebase",
        "right_toe_base",
        "righttoes",
        "right_toes",
        "righttoe",
        "right_toe",
        "rightball",
        "right_ball",
        "r_toebase",
        "r_toe",
        "r_toes",
        "r_ball",
        "toebase_r",
        "toe_r",
        "toe.r",
        "toes_r",
        "toes.r",
        "ball_r",
        "ball.r",
        "foot_toe_r",
        "cc_base_r_toebase",
        "bip01_r_toe0",
        "bip001_r_toe0",
        "rtoe",
    ),
}

# Prefix regexes stripped during bone-name normalization
STRIP_PREFIX_RE = re.compile(
    r"^(?:"
    r"mixamorig\d*[:_]|"
    r"armature\||"
    r"character\d+[_:]|"
    r"valvebiped[._]|"
    r"cc_base_|"
    r"rl_|"
    r"bip\d+[_ ]|"
    r"def[-_]|"
    r"org[-_]|"
    r"rig[:_]|"
    r"sk_|"
    r"jnt_|"
    r"b_|"
    r"bn_"
    r")",
    re.IGNORECASE,
)


def normalize_bone_name(raw_name: str) -> Tuple[str, str]:
    """Return (cleaned_lower_with_sep, stripped_alnum) for robust bone matching."""
    name = raw_name.strip()
    if ":" in name:
        # Handle arbitrary namespaces like "mixamorig1:Hips" or "char:LeftArm"
        prefix, rest = name.rsplit(":", 1)
        if rest:
            name = rest
    if "|" in name:
        name = name.rsplit("|", 1)[-1]
    lower = name.lower().strip()
    # Strip known rig prefixes iteratively (e.g. "DEF-CC_Base_L_Thigh")
    cleaned = lower
    for _ in range(3):
        nxt = STRIP_PREFIX_RE.sub("", cleaned)
        if nxt == cleaned:
            break
        cleaned = nxt
    cleaned = re.sub(r"[\s\-]+", "_", cleaned)
    alnum = re.sub(r"[^a-z0-9]", "", cleaned)
    return cleaned, alnum


def is_rejected_helper_bone(raw_name: str) -> bool:
    """True if bone looks like a twist/IK/control/leaf/prop helper rather than primary joint."""
    low = raw_name.lower()
    # Allow AccuRIG CC_Base_NeckTwist01 since AccuRIG uses it as primary neck!
    if "necktwist01" in low or "neck_twist01" in low:
        return False
    # Reject explicit Mixamo leaf end bones (e.g. HeadTop_End, LeftToe_End)
    if low.endswith("_end") or low.endswith(".end") or low.endswith("top_end"):
        return True
    if REJECT_TOKEN_RE.search(low):
        return True
    for bad in REJECT_SUBSTRINGS:
        if bad in low:
            return True
    return False


def _canonicalize_alias_key(alias: str) -> Tuple[str, str]:
    low = alias.lower().strip()
    low_sep = re.sub(r"[\s\-]+", "_", low)
    alnum = re.sub(r"[^a-z0-9]", "", low_sep)
    return low_sep, alnum


def resolve_armature_bones(bone_names: Sequence[str], prefer_exact_canonical: bool = False) -> Dict[str, str]:
    """Map canonical humanoid bone names -> actual bone names in an armature.

    Enforces 1-to-1 bijection (never assigns two canonical bones to the same bone)
    and intelligently resolves 2-bone vs 3-bone spine chains (e.g. Spine+Chest ->
    Spine+Spine2, or Waist+Spine01+Spine02 -> Spine+Spine1+Spine2).
    """
    result: Dict[str, str] = {}
    used: set[str] = set()

    exact_lookup = {b: b for b in bone_names}
    lower_lookup = {b.lower(): b for b in bone_names}
    norm_entries: List[Tuple[str, str, str, bool]] = []
    for b in bone_names:
        cleaned, alnum = normalize_bone_name(b)
        norm_entries.append((b, cleaned, alnum, is_rejected_helper_bone(b)))

    # Pass 0: Exact canonical name match (ideal for target standard Humanoid skeleton)
    if prefer_exact_canonical:
        for canon in CANONICAL_HUMANOID_BONES:
            if canon in exact_lookup:
                result[canon] = exact_lookup[canon]
                used.add(exact_lookup[canon])
            elif canon.lower() in lower_lookup:
                hit = lower_lookup[canon.lower()]
                result[canon] = hit
                used.add(hit)

    # Pass 1: Special AccuRIG / Cascadeur / 2-vs-3 spine disambiguation
    # Detect explicit AccuRIG Waist+Spine01+Spine02 pattern first so Spine01 isn't stolen by Spine.
    has_waist = any(c in ("waist", "stomach") and not rej for _, c, _, rej in norm_entries)
    has_spine01 = any(c in ("spine01", "spine_01") and not rej for _, c, _, rej in norm_entries)
    has_spine02 = any(c in ("spine02", "spine_02") and not rej for _, c, _, rej in norm_entries)
    has_spine03 = any(c in ("spine03", "spine_03") and not rej for _, c, _, rej in norm_entries)
    has_chest = any(c == "chest" and not rej for _, c, _, rej in norm_entries)
    has_upper_chest = any(a == "upperchest" and not rej for _, _, a, rej in norm_entries)

    spine_override_order: Dict[str, Tuple[str, ...]] = {}
    if has_waist and has_spine01 and has_spine02:
        # AccuRIG: Waist -> Spine, Spine01 -> Spine1, Spine02 -> Spine2
        spine_override_order = {
            "Spine": ("cc_base_waist", "waist", "stomach"),
            "Spine1": ("cc_base_spine01", "spine01", "spine_01"),
            "Spine2": ("cc_base_spine02", "spine02", "spine_02", "chest", "upperchest"),
        }
    elif has_spine01 and has_spine02 and has_spine03:
        # UE/Cascadeur 3-spine: spine_01 -> Spine, spine_02 -> Spine1, spine_03 -> Spine2
        spine_override_order = {
            "Spine": ("spine_01", "spine01"),
            "Spine1": ("spine_02", "spine02"),
            "Spine2": ("spine_03", "spine03", "chest"),
        }
    elif has_chest and has_upper_chest:
        # Godot Humanoid / VRM / Rokoko 3-spine: Spine -> Spine, Chest -> Spine1, UpperChest -> Spine2
        spine_override_order = {
            "Spine": ("spine", "waist", "stomach"),
            "Spine1": ("chest",),
            "Spine2": ("upperchest", "upper_chest"),
        }

    # Pass 2: Ordered alias lookup (exact normalized sep match, then alnum match)
    for canon in CANONICAL_HUMANOID_BONES:
        if canon in result:
            continue
        aliases = spine_override_order.get(canon, SOURCE_ALIASES[canon])
        matched: Optional[str] = None

        # 2a. Raw lowercase exact match (handles "CC_Base_L_Thigh" before prefix stripping)
        for alias in aliases:
            al = alias.lower()
            if al in lower_lookup:
                cand = lower_lookup[al]
                if cand not in used and not is_rejected_helper_bone(cand):
                    matched = cand
                    break

        # 2b. Normalized cleaned-with-sep match (handles "mixamorig:Hips", "DEF-thigh.L")
        if matched is None:
            for alias in aliases:
                a_sep, _ = _canonicalize_alias_key(alias)
                for raw, cleaned, _, rej in norm_entries:
                    if raw in used or rej:
                        continue
                    if cleaned == a_sep:
                        matched = raw
                        break
                if matched:
                    break

        # 2c. Stripped alphanumeric match (handles "Left_Upper_Arm" == "leftupperarm")
        if matched is None:
            for alias in aliases:
                _, a_alnum = _canonicalize_alias_key(alias)
                for raw, _, alnum, rej in norm_entries:
                    if raw in used or rej:
                        continue
                    if alnum == a_alnum:
                        matched = raw
                        break
                if matched:
                    break

        if matched is not None:
            result[canon] = matched
            used.add(matched)

    # Pass 3: If source had only 2 spine bones (Spine + Chest) and Spine2 wasn't filled
    # while Spine1 grabbed "chest", promote Chest -> Spine2 so upper torso matches cleanly.
    if "Spine" in result and "Spine1" in result and "Spine2" not in result:
        s1_clean, _ = normalize_bone_name(result["Spine1"])
        if "chest" in s1_clean:
            result["Spine2"] = result.pop("Spine1")

    return result


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    """Parse CLI arguments cleanly both inside Blender (`-- ...`) and standalone Python."""
    if "--" in argv:
        cli_args = list(argv[argv.index("--") + 1 :])
    else:
        cli_args = list(argv[1:])

    parser = argparse.ArgumentParser(
        prog="retarget_dekamaster_mocap.py",
        description=(
            "Batch retarget .fbx / .bvh / .glb humanoid mocap animations onto "
            "DekaMaster's standard Humanoid rig in Blender 4.2 LTS, clamp foot "
            "ground penetration (Z >= 0.0), preserve 100% rigid armor weights, "
            "and export GLB + FBX for Godot 4.8."
        ),
    )
    parser.add_argument(
        "--rig",
        required=True,
        help="Path to clean rigged target .blend file (e.g. exports/dekamaster_anim_kit/dekamaster_clean_rigged.blend).",
    )
    parser.add_argument(
        "--in-dir",
        required=True,
        help="Input directory containing .fbx, .bvh, and/or .glb animation clips.",
    )
    parser.add_argument(
        "--out",
        required=True,
        help="Output .glb file path (e.g. exports/dekamaster_anim_kit/dekamaster_with_mocap.glb).",
    )
    parser.add_argument(
        "--out-fbx",
        default=None,
        help="Optional explicit output .fbx path (default: same stem as --out with .fbx extension).",
    )
    parser.add_argument(
        "--no-fbx",
        action="store_true",
        help="Skip companion .fbx export (export only .glb).",
    )
    parser.add_argument(
        "--out-blend",
        default=None,
        help="Optional path to save the baked .blend scene with all NLA tracks.",
    )
    parser.add_argument(
        "--target-armature",
        default=None,
        help="Optional explicit target armature object name inside --rig (auto-detected if omitted).",
    )
    parser.add_argument(
        "--fps",
        type=int,
        default=30,
        help="Target scene FPS for baking (default: 30).",
    )
    parser.add_argument(
        "--bake-step",
        type=int,
        default=1,
        help="Frame step for bpy.ops.nla.bake (default: 1).",
    )
    parser.add_argument(
        "--ground-z",
        type=float,
        default=0.0,
        help="Minimum allowed foot Z height in meters for ground clamping (default: 0.0).",
    )
    parser.add_argument(
        "--no-ground-clamp",
        action="store_true",
        help="Disable post-bake foot ground-penetration clamping.",
    )
    parser.add_argument(
        "--no-limb-pose-align",
        action="store_true",
        help="Disable automatic T-pose <-> A-pose limb direction alignment.",
    )
    parser.add_argument(
        "--in-place",
        action="store_true",
        help="Zero out horizontal XY root translation so all clips play in-place.",
    )
    parser.add_argument(
        "--keep-existing-actions",
        action="store_true",
        help="Keep any pre-existing NLA tracks already present on the target rig.",
    )
    parser.add_argument(
        "--bvh-scale",
        type=float,
        default=0.01,
        help="Default global import scale for .bvh files (default: 0.01 for cm BVH; auto-scaled by hip height ratio regardless).",
    )
    parser.add_argument(
        "--recursive",
        action="store_true",
        help="Scan --in-dir recursively for .fbx/.bvh/.glb files.",
    )
    return parser.parse_args(cli_args)


# ---------------------------------------------------------------------------
# Blender 4.2 Execution Helpers (imported lazily so `--help` works in pure Python)
# ---------------------------------------------------------------------------

SUPPORTED_EXTS = (".fbx", ".bvh", ".glb", ".gltf")


def collect_clip_files(in_dir: str, recursive: bool = False) -> List[str]:
    files: List[str] = []
    if recursive:
        for root, _, filenames in os.walk(in_dir):
            for fn in sorted(filenames):
                if os.path.splitext(fn)[1].lower() in SUPPORTED_EXTS:
                    files.append(os.path.join(root, fn))
    else:
        for fn in sorted(os.listdir(in_dir)):
            full = os.path.join(in_dir, fn)
            if os.path.isfile(full) and os.path.splitext(fn)[1].lower() in SUPPORTED_EXTS:
                files.append(full)
    return files


def sanitize_action_name(filepath: str, existing_names: set[str], suffix: str = "") -> str:
    stem = os.path.splitext(os.path.basename(filepath))[0]
    base = re.sub(r"[^A-Za-z0-9_\-]+", "_", stem).strip("_") or "mocap_clip"
    if suffix:
        clean_suf = re.sub(r"[^A-Za-z0-9_\-]+", "_", suffix).strip("_")
        if clean_suf and clean_suf.lower() != base.lower():
            base = f"{base}__{clean_suf}"
    name = base
    idx = 2
    while name in existing_names:
        name = f"{base}_{idx}"
        idx += 1
    existing_names.add(name)
    return name


def run_blender_pipeline(args: argparse.Namespace) -> int:
    import bpy
    from mathutils import Matrix, Quaternion, Vector

    rig_path = os.path.abspath(args.rig)
    in_dir = os.path.abspath(args.in_dir)
    out_glb = os.path.abspath(args.out)
    out_fbx = None if args.no_fbx else os.path.abspath(
        args.out_fbx if args.out_fbx else os.path.splitext(out_glb)[0] + ".fbx"
    )
    out_blend = os.path.abspath(args.out_blend) if args.out_blend else None

    if not os.path.isfile(rig_path):
        raise FileNotFoundError(f"Target rig .blend not found: {rig_path}")
    if not os.path.isdir(in_dir):
        raise FileNotFoundError(f"Input mocap directory not found: {in_dir}")

    clip_files = collect_clip_files(in_dir, recursive=args.recursive)
    if not clip_files:
        print(f"[WARN] No .fbx/.bvh/.glb clips found in {in_dir}. Nothing to retarget.")
        return 0

    print(f"[INFO] Opening target rig: {rig_path}")
    bpy.ops.wm.open_mainfile(filepath=rig_path)
    scene = bpy.context.scene
    scene.render.fps = args.fps
    scene.render.fps_base = 1.0

    # --- 1. Locate Target Armature & Snapshot Rigid Armor Weights ---
    tgt_arm = _find_target_armature(bpy, args.target_armature)
    if tgt_arm is None:
        raise RuntimeError(f"No Armature object found in {rig_path}")
    print(f"[INFO] Target armature: {tgt_arm.name} ({len(tgt_arm.data.bones)} bones)")

    # Ensure armature is visible, selectable, and in POSE evaluation mode
    tgt_arm.hide_viewport = False
    tgt_arm.hide_set(False)
    tgt_arm.data.pose_position = "POSE"
    _ensure_all_bone_collections_visible(tgt_arm)

    # Snapshot all skinned meshes bound to tgt_arm so we can verify 100% weight preservation
    rig_meshes = _find_armature_meshes(bpy, tgt_arm)
    weight_snapshot = _snapshot_mesh_weights(rig_meshes)
    print(f"[INFO] Bound meshes ({len(rig_meshes)}): {[m.name for m in rig_meshes]}")

    # Map canonical humanoid names -> target armature bone names
    tgt_bone_map = resolve_armature_bones(
        [b.name for b in tgt_arm.data.bones],
        prefer_exact_canonical=True,
    )
    if "Hips" not in tgt_bone_map:
        raise RuntimeError(
            f"Could not find 'Hips' (or pelvis) bone in target armature '{tgt_arm.name}'. "
            f"Available bones: {[b.name for b in tgt_arm.data.bones[:30]]}"
        )
    print(f"[INFO] Target canonical map ({len(tgt_bone_map)}/22): {tgt_bone_map}")

    # Clear existing animation/NLA tracks unless --keep-existing-actions
    if tgt_arm.animation_data is None:
        tgt_arm.animation_data_create()
    tgt_arm.animation_data.action = None
    if not args.keep_existing_actions:
        while len(tgt_arm.animation_data.nla_tracks) > 0:
            tgt_arm.animation_data.nla_tracks.remove(tgt_arm.animation_data.nla_tracks[0])
    else:
        for trk in tgt_arm.animation_data.nla_tracks:
            trk.mute = True

    _reset_pose(tgt_arm)
    bpy.context.view_layer.update()

    # Precompute target rest metrics (hip height, facing axis, foot contact points)
    tgt_hips_name = tgt_bone_map["Hips"]
    tgt_hips_rest_world = _bone_head_world(tgt_arm, tgt_hips_name)
    tgt_foot_contacts = _collect_foot_contact_points(tgt_arm, rig_meshes, tgt_bone_map, Vector)
    tgt_ground_rest_z = _compute_rest_ground_z(tgt_arm, tgt_foot_contacts, tgt_bone_map)
    tgt_hip_height = max(tgt_hips_rest_world.z - tgt_ground_rest_z, 0.05)
    tgt_left_vec = _compute_armature_left_axis(tgt_arm, tgt_bone_map, Vector)

    print(
        f"[INFO] Target rest metrics: hips_z={tgt_hips_rest_world.z:.4f}m, "
        f"ground_z={tgt_ground_rest_z:.4f}m, hip_height={tgt_hip_height:.4f}m, "
        f"foot_contacts={sum(len(v) for v in tgt_foot_contacts.values())}"
    )

    used_action_names: set[str] = {
        trk.name for trk in tgt_arm.animation_data.nla_tracks
    }
    baked_clips: List[Tuple[str, int, int, int, float]] = []

    # --- 2. Batch Process Every Clip in --in-dir ---
    for clip_path in clip_files:
        print("\n" + "=" * 72)
        print(f"[CLIP] Importing: {os.path.basename(clip_path)}")

        pre_objs = set(bpy.data.objects)
        pre_actions = set(bpy.data.actions)
        pre_armatures = set(bpy.data.armatures)
        pre_meshes = set(bpy.data.meshes)

        try:
            _import_clip_file(bpy, clip_path, bvh_scale=args.bvh_scale)
            new_objs = [o for o in bpy.data.objects if o not in pre_objs]
            new_actions = [a for a in bpy.data.actions if a not in pre_actions]
            src_arms = [o for o in new_objs if o.type == "ARMATURE"]

            if not src_arms:
                print(f"[WARN] No armature found in {os.path.basename(clip_path)}; skipping.")
                continue

            # Pick the source armature with the most bones (and preferably animation data)
            src_arm = max(
                src_arms,
                key=lambda a: (
                    1 if (a.animation_data and a.animation_data.action) else 0,
                    len(a.data.bones),
                ),
            )
            src_bone_map = resolve_armature_bones(
                [b.name for b in src_arm.data.bones],
                prefer_exact_canonical=False,
            )

            # Determine paired canonical bones present in BOTH source and target
            paired_canon = [
                c for c in CANONICAL_HUMANOID_BONES
                if c in src_bone_map and c in tgt_bone_map
            ]
            print(
                f"[INFO] Source armature '{src_arm.name}' ({len(src_arm.data.bones)} bones) "
                f"-> mapped {len(paired_canon)}/22 humanoid bones"
            )
            if "Hips" not in paired_canon or len(paired_canon) < 4:
                print(
                    f"[WARN] Insufficient bone mapping ({len(paired_canon)} bones: {paired_canon}) "
                    f"for {os.path.basename(clip_path)}; skipping."
                )
                continue

            # Gather actions to bake from this file (usually 1; glb/fbx may contain multiple)
            clip_actions = _collect_source_actions(src_arm, new_actions)
            if not clip_actions:
                print(f"[WARN] No animation action/keyframes in {os.path.basename(clip_path)}; skipping.")
                continue

            # Align source armature in world space:
            # 1) Measure rest pose (temporarily set REST so animation at frame 1 doesn't skew metrics)
            src_arm.data.pose_position = "REST"
            bpy.context.view_layer.update()

            src_hips_name = src_bone_map["Hips"]
            src_hips_rest_world = _bone_head_world(src_arm, src_hips_name)
            src_ground_rest_z = _compute_source_ground_z(src_arm, src_bone_map)
            src_hip_height = max(src_hips_rest_world.z - src_ground_rest_z, 0.05)
            hip_ratio = tgt_hip_height / src_hip_height

            src_left_vec = _compute_armature_left_axis(src_arm, src_bone_map, Vector)
            yaw_delta = _compute_yaw_alignment(src_left_vec, tgt_left_vec)

            # Create temporary root alignment Empty so source hips rest coincides with target hips rest,
            # yaw matches target facing, and uniform scale = hip_ratio scales root translation cleanly!
            align_empty = bpy.data.objects.new("__rt_src_align_root", None)
            bpy.context.collection.objects.link(align_empty)
            align_empty.location = Vector((
                src_hips_rest_world.x,
                src_hips_rest_world.y,
                src_ground_rest_z,
            ))
            align_empty.rotation_euler = (0.0, 0.0, 0.0)
            align_empty.scale = (1.0, 1.0, 1.0)
            bpy.context.view_layer.update()

            # Detach src_arm from any imported parent while preserving world transform, then parent to align_empty
            src_world_before = src_arm.matrix_world.copy()
            src_arm.parent = align_empty
            src_arm.matrix_parent_inverse = align_empty.matrix_world.inverted()
            src_arm.matrix_world = src_world_before
            bpy.context.view_layer.update()

            align_empty.rotation_euler = (0.0, 0.0, yaw_delta)
            align_empty.scale = (hip_ratio, hip_ratio, hip_ratio)
            align_empty.location = Vector((
                tgt_hips_rest_world.x,
                tgt_hips_rest_world.y,
                tgt_ground_rest_z,
            ))
            bpy.context.view_layer.update()

            print(
                f"[INFO] Alignment: hip_ratio={hip_ratio:.4f} "
                f"(src_h={src_hip_height:.3f}m -> tgt_h={tgt_hip_height:.3f}m), "
                f"yaw_delta={math.degrees(yaw_delta):.1f} deg"
            )

            # Build rest-pose-aware offset helper bones inside temporary src_arm (REST pose active!)
            helper_map = _create_rest_offset_helpers(
                bpy=bpy,
                src_arm=src_arm,
                tgt_arm=tgt_arm,
                paired_canon=paired_canon,
                src_bone_map=src_bone_map,
                tgt_bone_map=tgt_bone_map,
                limb_pose_align=(not args.no_limb_pose_align),
                Matrix=Matrix,
                Vector=Vector,
            )

            # Switch source back to POSE mode for playback
            src_arm.data.pose_position = "POSE"
            bpy.context.view_layer.update()

            multi = len(clip_actions) > 1
            for src_act in clip_actions:
                if src_arm.animation_data is None:
                    src_arm.animation_data_create()
                src_arm.animation_data.action = src_act
                frame_start, frame_end = _get_action_frame_range(src_act)
                if frame_end < frame_start:
                    frame_end = frame_start

                action_name = sanitize_action_name(
                    clip_path,
                    used_action_names,
                    suffix=(src_act.name if multi else ""),
                )
                print(
                    f"[BAKE] Action '{action_name}' | frames {frame_start}..{frame_end} "
                    f"(step={args.bake_step}, mapped={len(helper_map)} bones)"
                )

                _reset_pose(tgt_arm)
                _clear_retarget_constraints(tgt_arm)
                _attach_retarget_constraints(
                    tgt_arm=tgt_arm,
                    src_arm=src_arm,
                    tgt_bone_map=tgt_bone_map,
                    src_bone_map=src_bone_map,
                    helper_map=helper_map,
                )

                scene.frame_start = frame_start
                scene.frame_end = frame_end
                scene.frame_set(frame_start)
                bpy.context.view_layer.update()

                # Bake mapped pose bones cleanly into a new Action
                baked_action = _bake_target_action(
                    bpy=bpy,
                    tgt_arm=tgt_arm,
                    mapped_tgt_bones=[tgt_bone_map[c] for c in helper_map.keys()],
                    frame_start=frame_start,
                    frame_end=frame_end,
                    step=args.bake_step,
                    action_name=action_name,
                )

                # Optional in-place XY lock
                if args.in_place:
                    _apply_in_place_xy(
                        bpy=bpy,
                        tgt_arm=tgt_arm,
                        hips_name=tgt_hips_name,
                        hips_rest_world=tgt_hips_rest_world,
                        frame_start=frame_start,
                        frame_end=frame_end,
                        step=args.bake_step,
                        Vector=Vector,
                    )

                # Clamp foot ground penetration (Z >= ground_z)
                min_z_after = 0.0
                if not args.no_ground_clamp:
                    min_z_after, clamped_frames = _clamp_foot_ground_penetration(
                        bpy=bpy,
                        tgt_arm=tgt_arm,
                        hips_name=tgt_hips_name,
                        foot_contacts=tgt_foot_contacts,
                        frame_start=frame_start,
                        frame_end=frame_end,
                        step=args.bake_step,
                        ground_z=args.ground_z,
                        Vector=Vector,
                    )
                    print(
                        f"[CLAMP] Ground Z >= {args.ground_z:.4f}m | "
                        f"clamped_frames={clamped_frames} | post_min_foot_z={min_z_after:.5f}m"
                    )

                # Push baked action into a clean NLA track and mute while baking remaining clips
                baked_action.use_fake_user = True
                trk = tgt_arm.animation_data.nla_tracks.new()
                trk.name = action_name
                strip = trk.strips.new(action_name, start=frame_start, action=baked_action)
                strip.name = action_name
                strip.action_frame_start = float(frame_start)
                strip.action_frame_end = float(frame_end)
                trk.mute = True

                tgt_arm.animation_data.action = None
                _reset_pose(tgt_arm)
                baked_clips.append((action_name, frame_start, frame_end, len(helper_map), min_z_after))

        finally:
            # Clean up all temporary imported objects, helper empties, source armatures/actions
            _clear_retarget_constraints(tgt_arm)
            _cleanup_imported_datablocks(bpy, pre_objs, pre_actions, pre_armatures, pre_meshes, keep_actions={
                s.action for trk in tgt_arm.animation_data.nla_tracks for s in trk.strips if s.action
            })

    if not baked_clips:
        raise RuntimeError(f"No clips were successfully retargeted from {in_dir}.")

    # --- 3. Verify 100% Rigid Armor Weight Preservation ---
    _verify_mesh_weights_unchanged(rig_meshes, weight_snapshot)
    print(f"[VERIFY] 100% rigid armor / mesh vertex weights verified intact across {len(rig_meshes)} meshes.")

    # --- 4. Prepare NLA Tracks & Export GLB + FBX ---
    _reset_pose(tgt_arm)
    tgt_arm.animation_data.action = None
    for trk in tgt_arm.animation_data.nla_tracks:
        trk.mute = False
    bpy.context.view_layer.update()

    if out_blend:
        os.makedirs(os.path.dirname(out_blend), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=out_blend)
        print(f"[SAVED] Blend: {out_blend}")

    # Select ONLY target armature + its hierarchy/bound meshes for clean export
    export_objs = _collect_export_objects(bpy, tgt_arm, rig_meshes)
    _select_only(bpy, export_objs, active=tgt_arm)

    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_force_sampling=True,
        export_anim_slide_to_zero=True,
        export_anim_single_armature=True,
        export_reset_pose_bones=True,
        export_materials="EXPORT",
    )
    glb_mb = os.path.getsize(out_glb) / (1024.0 * 1024.0)
    print(f"[EXPORT] GLB OK -> {out_glb} ({glb_mb:.2f} MB, {len(baked_clips)} NLA clips)")

    if out_fbx:
        os.makedirs(os.path.dirname(out_fbx), exist_ok=True)
        _select_only(bpy, export_objs, active=tgt_arm)
        bpy.ops.export_scene.fbx(
            filepath=out_fbx,
            use_selection=True,
            object_types={"ARMATURE", "MESH", "EMPTY"},
            use_mesh_modifiers=False,
            add_leaf_bones=False,
            use_armature_deform_only=False,
            armature_nodetype="NULL",
            bake_anim=True,
            bake_anim_use_all_bones=True,
            bake_anim_use_nla_strips=True,
            bake_anim_use_all_actions=False,
            bake_anim_force_startend_keying=True,
            bake_anim_step=float(args.bake_step),
            bake_anim_simplify_factor=0.0,
            path_mode="COPY",
            embed_textures=True,
        )
        fbx_mb = os.path.getsize(out_fbx) / (1024.0 * 1024.0)
        print(f"[EXPORT] FBX OK -> {out_fbx} ({fbx_mb:.2f} MB, {len(baked_clips)} NLA clips)")

    print("\n=== RETARGET SUMMARY ===")
    for name, fs, fe, nbones, min_z in baked_clips:
        print(f"  - {name:32s} | frames {fs:4d}..{fe:4d} | bones={nbones:2d} | min_foot_z={min_z:+.4f}m")
    return 0


# ---------------------------------------------------------------------------
# Internal Blender Utility Functions
# ---------------------------------------------------------------------------

def _find_target_armature(bpy, preferred_name: Optional[str]):
    if preferred_name:
        obj = bpy.data.objects.get(preferred_name)
        if obj and obj.type == "ARMATURE":
            return obj
        raise RuntimeError(f"Requested target armature '{preferred_name}' not found.")
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if not arms:
        return None
    # Prefer armature with standard humanoid bones (Hips/Spine/Head) and most bones
    def score(arm):
        mapped = resolve_armature_bones([b.name for b in arm.data.bones], prefer_exact_canonical=True)
        return (len(mapped), len(arm.data.bones))
    return max(arms, key=score)


def _ensure_all_bone_collections_visible(arm_obj) -> None:
    if hasattr(arm_obj.data, "collections"):
        for col in arm_obj.data.collections:
            col.is_visible = True
    for b in arm_obj.data.bones:
        b.hide = False


def _find_armature_meshes(bpy, arm_obj) -> List:
    meshes = []
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        bound = (obj.parent == arm_obj)
        for mod in obj.modifiers:
            if mod.type == "ARMATURE" and mod.object == arm_obj:
                bound = True
                # Guard: enforce vertex groups only (never envelopes) to keep rigid armor crisp
                mod.use_vertex_groups = True
                mod.use_bone_envelopes = False
        if bound:
            meshes.append(obj)
    return meshes


def _snapshot_mesh_weights(meshes: Sequence) -> Dict[str, Tuple[Tuple[str, ...], int, int]]:
    """Capture exact vertex-group names, vertex count, and quantized weight hash per mesh."""
    snap: Dict[str, Tuple[Tuple[str, ...], int, int]] = {}
    for m in meshes:
        vg_names = tuple(vg.name for vg in m.vertex_groups)
        acc = 0
        for v in m.data.vertices:
            for g in v.groups:
                acc = (acc * 1315423911 + v.index * 31 + g.group * 17 + int(round(g.weight * 10000))) & 0xFFFFFFFFFFFFFFFF
        snap[m.name] = (vg_names, len(m.data.vertices), acc)
    return snap


def _verify_mesh_weights_unchanged(meshes: Sequence, before: Dict[str, Tuple[Tuple[str, ...], int, int]]) -> None:
    after = _snapshot_mesh_weights(meshes)
    for name, sig_before in before.items():
        if name not in after or after[name] != sig_before:
            raise RuntimeError(
                f"Rigid armor / vertex weight integrity check FAILED on mesh '{name}'! "
                f"before={sig_before}, after={after.get(name)}"
            )


def _reset_pose(arm_obj) -> None:
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.rotation_axis_angle = (0.0, 0.0, 1.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def _bone_head_world(arm_obj, bone_name: str):
    return arm_obj.matrix_world @ arm_obj.data.bones[bone_name].head_local


def _bone_tail_world(arm_obj, bone_name: str):
    return arm_obj.matrix_world @ arm_obj.data.bones[bone_name].tail_local


def _compute_armature_left_axis(arm_obj, bone_map: Dict[str, str], Vector):
    """Return unit XY vector pointing from Right side -> Left side in world space."""
    pairs = (
        ("LeftUpLeg", "RightUpLeg"),
        ("LeftArm", "RightArm"),
        ("LeftShoulder", "RightShoulder"),
        ("LeftFoot", "RightFoot"),
    )
    for l_key, r_key in pairs:
        if l_key in bone_map and r_key in bone_map:
            v = _bone_head_world(arm_obj, bone_map[l_key]) - _bone_head_world(arm_obj, bone_map[r_key])
            v_xy = Vector((v.x, v.y, 0.0))
            if v_xy.length > 1e-4:
                return v_xy.normalized()
    return Vector((1.0, 0.0, 0.0))


def _compute_yaw_alignment(src_left, tgt_left) -> float:
    """Compute Z yaw rotation angle (radians) aligning src_left onto tgt_left."""
    a_src = math.atan2(src_left.y, src_left.x)
    a_tgt = math.atan2(tgt_left.y, tgt_left.x)
    diff = a_tgt - a_src
    while diff > math.pi:
        diff -= 2.0 * math.pi
    while diff < -math.pi:
        diff += 2.0 * math.pi
    # Ignore tiny sub-5-degree numeric noise
    if abs(diff) < math.radians(5.0):
        return 0.0
    return diff


def _collect_foot_contact_points(tgt_arm, rig_meshes: Sequence, tgt_bone_map: Dict[str, str], Vector) -> Dict[str, List]:
    """Precompute local-space sole contact points on each foot/toe bone for fast exact clamping."""
    foot_bones = [tgt_bone_map[c] for c in FOOT_CANONICAL_BONES if c in tgt_bone_map]
    contacts: Dict[str, List] = {bn: [] for bn in foot_bones}
    if not foot_bones:
        return contacts

    arm_inv = tgt_arm.matrix_world.inverted()
    foot_set = set(foot_bones)

    # Sample actual deformed boot/sole mesh vertices weighted to each foot/toe bone
    per_bone_candidates: Dict[str, List[Tuple[float, object]]] = {bn: [] for bn in foot_bones}
    for mesh_obj in rig_meshes:
        vg_idx_to_bone = {
            vg.index: vg.name for vg in mesh_obj.vertex_groups if vg.name in foot_set
        }
        if not vg_idx_to_bone:
            continue
        mw = mesh_obj.matrix_world
        for v in mesh_obj.data.vertices:
            best_bn = None
            best_w = 0.0
            for g in v.groups:
                bn = vg_idx_to_bone.get(g.group)
                if bn is not None and g.weight > best_w:
                    best_w = g.weight
                    best_bn = bn
            if best_bn is not None and best_w >= 0.25:
                v_world = mw @ v.co
                per_bone_candidates[best_bn].append((v_world.z, v_world))

    for bn in foot_bones:
        bone = tgt_arm.data.bones[bn]
        bone_inv = bone.matrix_local.inverted()
        cands = per_bone_candidates[bn]
        if cands:
            cands.sort(key=lambda item: item[0])
            min_z = cands[0][0]
            # Keep up to 32 bottom-most sole vertices within 3cm of the sole bottom
            picked = [pt for z, pt in cands if z <= min_z + 0.03][:32]
            if not picked:
                picked = [cands[0][1]]
            for pt_world in picked:
                pt_arm = arm_inv @ pt_world
                contacts[bn].append(bone_inv @ pt_arm)
        else:
            # Skeleton-only fallback: use bone head & tail in bone local space
            contacts[bn].append(Vector((0.0, 0.0, 0.0)))
            contacts[bn].append(Vector((0.0, bone.length, 0.0)))

    return contacts


def _compute_rest_ground_z(tgt_arm, foot_contacts: Dict[str, List], tgt_bone_map: Dict[str, str]) -> float:
    zs: List[float] = []
    for bn, pts in foot_contacts.items():
        bone = tgt_arm.data.bones[bn]
        bm = tgt_arm.matrix_world @ bone.matrix_local
        for lp in pts:
            zs.append((bm @ lp).z)
    if zs:
        return min(zs)
    for c in FOOT_CANONICAL_BONES:
        if c in tgt_bone_map:
            zs.append(_bone_head_world(tgt_arm, tgt_bone_map[c]).z)
            zs.append(_bone_tail_world(tgt_arm, tgt_bone_map[c]).z)
    return min(zs) if zs else 0.0


def _compute_source_ground_z(src_arm, src_bone_map: Dict[str, str]) -> float:
    zs: List[float] = []
    for c in FOOT_CANONICAL_BONES:
        if c in src_bone_map:
            zs.append(_bone_head_world(src_arm, src_bone_map[c]).z)
            zs.append(_bone_tail_world(src_arm, src_bone_map[c]).z)
    return min(zs) if zs else 0.0


def _import_clip_file(bpy, filepath: str, bvh_scale: float = 0.01) -> None:
    ext = os.path.splitext(filepath)[1].lower()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(
            filepath=filepath,
            use_anim=True,
            anim_offset=0.0,
            ignore_leaf_bones=False,
            automatic_bone_orientation=False,
        )
    elif ext == ".bvh":
        bpy.ops.import_anim.bvh(
            filepath=filepath,
            target="ARMATURE",
            global_scale=bvh_scale,
            frame_start=1,
            use_fps_scale=True,
            update_scene_fps=False,
            update_scene_duration=False,
            rotate_mode="NATIVE",
            axis_forward="-Z",
            axis_up="Y",
        )
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(
            filepath=filepath,
            bone_heuristic="BLENDER",
        )
    else:
        raise ValueError(f"Unsupported animation format: {ext}")


def _collect_source_actions(src_arm, new_actions: Sequence) -> List:
    """Return all imported actions that contain valid bone keyframes for src_arm."""
    found = []
    seen = set()
    if src_arm.animation_data and src_arm.animation_data.action:
        act = src_arm.animation_data.action
        if len(act.fcurves) > 0:
            found.append(act)
            seen.add(act)
    for act in new_actions:
        if act in seen:
            continue
        if len(act.fcurves) == 0:
            continue
        if any(fc.data_path.startswith("pose.bones[") for fc in act.fcurves):
            found.append(act)
            seen.add(act)
    return found


def _get_action_frame_range(action) -> Tuple[int, int]:
    frames: List[float] = []
    for fc in action.fcurves:
        for kp in fc.keyframe_points:
            frames.append(kp.co.x)
    if frames:
        return int(math.floor(min(frames))), int(math.ceil(max(frames)))
    r0, r1 = action.frame_range
    return int(math.floor(r0)), int(math.ceil(r1))


def _create_rest_offset_helpers(
    bpy,
    src_arm,
    tgt_arm,
    paired_canon: Sequence[str],
    src_bone_map: Dict[str, str],
    tgt_bone_map: Dict[str, str],
    limb_pose_align: bool,
    Matrix,
    Vector,
) -> Dict[str, str]:
    """Add rest-pose-aware offset helper bones inside temporary src_arm.

    Each helper bone `__rt_off_<canon>` is parented to its corresponding source bone
    and oriented in REST pose so its world rotation equals target bone's world rest
    orientation (optionally swing-aligned for T-pose <-> A-pose limbs). Consequently,
    when the source bone animates by world delta dR(f) = R_s(f) * R_s0^-1, the helper
    automatically achieves R_helper(f) = dR(f) * R_t0, letting a clean WORLD->WORLD
    COPY_ROTATION constraint drive the target bone with zero rest-axis distortion.
    """
    src_rot_world = src_arm.matrix_world.to_3x3().normalized()
    src_rot_inv = src_rot_world.inverted()
    tgt_rot_world = tgt_arm.matrix_world.to_3x3().normalized()

    # Precompute desired helper orientation in src_arm local space BEFORE entering Edit mode
    helper_specs: List[Tuple[str, str, str, object]] = []
    for canon in paired_canon:
        src_bn = src_bone_map[canon]
        tgt_bn = tgt_bone_map[canon]

        t_bone = tgt_arm.data.bones[tgt_bn]
        s_bone = src_arm.data.bones[src_bn]

        r_tgt_world = tgt_rot_world @ t_bone.matrix_local.to_3x3().normalized()
        r_helper_world = r_tgt_world

        # Optional T-pose <-> A-pose swing alignment on upper/lower limbs
        if limb_pose_align and canon in LIMB_ALIGN_CANONICAL_BONES:
            v_src = (src_rot_world @ (s_bone.tail_local - s_bone.head_local))
            v_tgt = (tgt_rot_world @ (t_bone.tail_local - t_bone.head_local))
            if v_src.length > 1e-5 and v_tgt.length > 1e-5:
                v_src.normalize()
                v_tgt.normalize()
                ang = v_tgt.angle(v_src)
                if math.radians(2.0) < ang < math.radians(65.0):
                    q_swing = v_tgt.rotation_difference(v_src)
                    r_helper_world = q_swing.to_matrix() @ r_tgt_world

        r_helper_local = src_rot_inv @ r_helper_world
        helper_name = f"__rt_off_{canon}"
        helper_specs.append((canon, src_bn, helper_name, r_helper_local))

    _select_only(bpy, [src_arm], active=src_arm)
    bpy.ops.object.mode_set(mode="EDIT")

    helper_map: Dict[str, str] = {}
    try:
        ebones = src_arm.data.edit_bones
        for canon, src_bn, helper_name, r_helper_local in helper_specs:
            parent_eb = ebones.get(src_bn)
            if parent_eb is None:
                continue
            hb = ebones.new(helper_name)
            hb.parent = parent_eb
            hb.use_connect = False
            hb.use_deform = False

            bone_len = max(parent_eb.length * 0.5, 0.05)
            mat4 = r_helper_local.to_4x4()
            mat4.translation = parent_eb.head.copy()
            hb.head = parent_eb.head.copy()
            hb.tail = parent_eb.head + (r_helper_local @ Vector((0.0, bone_len, 0.0)))
            hb.matrix = mat4
            hb.length = bone_len
            helper_map[canon] = hb.name
    finally:
        bpy.ops.object.mode_set(mode="OBJECT")

    return helper_map


def _clear_retarget_constraints(tgt_arm) -> None:
    for pb in tgt_arm.pose.bones:
        for con in list(pb.constraints):
            if con.name.startswith("__rt_"):
                pb.constraints.remove(con)


def _attach_retarget_constraints(
    tgt_arm,
    src_arm,
    tgt_bone_map: Dict[str, str],
    src_bone_map: Dict[str, str],
    helper_map: Dict[str, str],
) -> None:
    for canon, helper_name in helper_map.items():
        tgt_bn = tgt_bone_map[canon]
        pb = tgt_arm.pose.bones[tgt_bn]

        con_rot = pb.constraints.new(type="COPY_ROTATION")
        con_rot.name = f"__rt_rot_{canon}"
        con_rot.target = src_arm
        con_rot.subtarget = helper_name
        con_rot.target_space = "WORLD"
        con_rot.owner_space = "WORLD"
        con_rot.mix_mode = "REPLACE"
        con_rot.influence = 1.0

    # Root Hips world location scaled by hip height ratio (via aligned src_arm root)
    hips_tgt = tgt_arm.pose.bones[tgt_bone_map["Hips"]]
    con_loc = hips_tgt.constraints.new(type="COPY_LOCATION")
    con_loc.name = "__rt_loc_Hips"
    con_loc.target = src_arm
    con_loc.subtarget = src_bone_map["Hips"]
    con_loc.target_space = "WORLD"
    con_loc.owner_space = "WORLD"
    con_loc.influence = 1.0


def _bake_target_action(
    bpy,
    tgt_arm,
    mapped_tgt_bones: Sequence[str],
    frame_start: int,
    frame_end: int,
    step: int,
    action_name: str,
):
    _select_only(bpy, [tgt_arm], active=tgt_arm)
    bpy.ops.object.mode_set(mode="POSE")

    mapped_set = set(mapped_tgt_bones)
    for pb in tgt_arm.pose.bones:
        sel = pb.name in mapped_set
        if hasattr(pb, "select"):
            pb.select = sel
        else:
            pb.bone.select = sel

    tgt_arm.animation_data.action = None
    try:
        bpy.ops.nla.bake(
            frame_start=frame_start,
            frame_end=frame_end,
            step=step,
            only_selected=True,
            visual_keying=True,
            clear_constraints=True,
            clear_parents=False,
            use_current_action=False,
            clean_curves=False,
            bake_types={"POSE"},
            channel_types={"LOCATION", "ROTATION"},
        )
    finally:
        bpy.ops.object.mode_set(mode="OBJECT")

    baked_action = tgt_arm.animation_data.action
    if baked_action is None:
        raise RuntimeError(f"bpy.ops.nla.bake did not produce an Action for '{action_name}'.")
    baked_action.name = action_name
    return baked_action


def _hips_local_basis_3x3(tgt_arm, hips_pb):
    """Return 3x3 matrix mapping hips_pb.location delta -> world translation delta."""
    if hips_pb.parent is None:
        return (tgt_arm.matrix_world @ hips_pb.bone.matrix_local).to_3x3()
    rest_rel = hips_pb.parent.bone.matrix_local.inverted() @ hips_pb.bone.matrix_local
    return (tgt_arm.matrix_world @ hips_pb.parent.matrix @ rest_rel).to_3x3()


def _apply_in_place_xy(
    bpy,
    tgt_arm,
    hips_name: str,
    hips_rest_world,
    frame_start: int,
    frame_end: int,
    step: int,
    Vector,
) -> None:
    scene = bpy.context.scene
    hips_pb = tgt_arm.pose.bones[hips_name]
    for f in range(frame_start, frame_end + 1, step):
        scene.frame_set(f)
        bpy.context.view_layer.update()
        cur_world = tgt_arm.matrix_world @ hips_pb.head
        delta_world = Vector((hips_rest_world.x - cur_world.x, hips_rest_world.y - cur_world.y, 0.0))
        if delta_world.length > 1e-6:
            basis_inv = _hips_local_basis_3x3(tgt_arm, hips_pb).inverted()
            hips_pb.location = hips_pb.location + (basis_inv @ delta_world)
            hips_pb.keyframe_insert(data_path="location", frame=f)


def _clamp_foot_ground_penetration(
    bpy,
    tgt_arm,
    hips_name: str,
    foot_contacts: Dict[str, List],
    frame_start: int,
    frame_end: int,
    step: int,
    ground_z: float,
    Vector,
) -> Tuple[float, int]:
    """Lift Hips along world +Z on any baked frame where any foot contact dips below ground_z."""
    if not foot_contacts:
        return ground_z, 0

    scene = bpy.context.scene
    hips_pb = tgt_arm.pose.bones[hips_name]
    clamped_count = 0
    post_global_min_z = float("inf")

    frames = list(range(frame_start, frame_end + 1, step))
    if frames[-1] != frame_end:
        frames.append(frame_end)

    for f in frames:
        scene.frame_set(f)
        bpy.context.view_layer.update()

        min_z = _eval_min_foot_z(tgt_arm, foot_contacts)
        if min_z < ground_z:
            lift_z = ground_z - min_z
            basis_inv = _hips_local_basis_3x3(tgt_arm, hips_pb).inverted()
            hips_pb.location = hips_pb.location + (basis_inv @ Vector((0.0, 0.0, lift_z)))
            hips_pb.keyframe_insert(data_path="location", frame=f)
            bpy.context.view_layer.update()
            min_z = _eval_min_foot_z(tgt_arm, foot_contacts)
            clamped_count += 1

        if min_z < post_global_min_z:
            post_global_min_z = min_z

    if post_global_min_z == float("inf"):
        post_global_min_z = ground_z
    return post_global_min_z, clamped_count


def _eval_min_foot_z(tgt_arm, foot_contacts: Dict[str, List]) -> float:
    min_z = float("inf")
    arm_mw = tgt_arm.matrix_world
    for bn, local_pts in foot_contacts.items():
        pb = tgt_arm.pose.bones.get(bn)
        if pb is None:
            continue
        m = arm_mw @ pb.matrix
        for lp in local_pts:
            z = (m @ lp).z
            if z < min_z:
                min_z = z
    return min_z


def _cleanup_imported_datablocks(bpy, pre_objs, pre_actions, pre_armatures, pre_meshes, keep_actions) -> None:
    for obj in list(bpy.data.objects):
        if obj not in pre_objs:
            bpy.data.objects.remove(obj, do_unlink=True)
    for act in list(bpy.data.actions):
        if act not in pre_actions and act not in keep_actions:
            bpy.data.actions.remove(act, do_unlink=True)
    for arm in list(bpy.data.armatures):
        if arm not in pre_armatures and arm.users == 0:
            bpy.data.armatures.remove(arm, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh not in pre_meshes and mesh.users == 0:
            bpy.data.meshes.remove(mesh, do_unlink=True)


def _collect_export_objects(bpy, tgt_arm, rig_meshes: Sequence) -> List:
    export_set = {tgt_arm}
    export_set.update(rig_meshes)

    # Also include any child empties/props parented under tgt_arm (e.g. weapon sockets)
    changed = True
    while changed:
        changed = False
        for obj in bpy.data.objects:
            if obj in export_set:
                continue
            if obj.parent in export_set and obj.type in ("MESH", "EMPTY", "ARMATURE"):
                export_set.add(obj)
                changed = True

    return list(export_set)


def _select_only(bpy, objs: Sequence, active=None) -> None:
    if bpy.context.mode != "OBJECT":
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.hide_viewport = False
        obj.hide_set(False)
        obj.select_set(True)
    if active is not None:
        bpy.context.view_layer.objects.active = active


def main(argv: Sequence[str] = sys.argv) -> int:
    args = parse_args(argv)
    try:
        import bpy  # noqa: F401
    except ImportError:
        print(
            "[ERROR] This script must be run inside Blender 4.2:\n"
            "  /home/buidi/.local/bin/blender --background --python tools/retarget_dekamaster_mocap.py -- --help",
            file=sys.stderr,
        )
        return 2
    return run_blender_pipeline(args)


if __name__ == "__main__":
    raise SystemExit(main())
