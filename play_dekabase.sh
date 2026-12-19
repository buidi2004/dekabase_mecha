#!/usr/bin/env bash
# DekaBase S.P.D. — Direct Game Launcher (Godot 4.8 Forward+ Vulkan)
set -e
PROJECT_DIR="/home/buidi/Documents/dekabase_mecha"
GODOT_BIN="/home/buidi/Documents/duabo/tools/bin/godot"

cd "$PROJECT_DIR"
exec "$GODOT_BIN" --path "$PROJECT_DIR" --maximized res://scenes/main_gameplay_sandbox.tscn "$@"
