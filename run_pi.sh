#!/bin/sh
# Launch Morse BBS on the Raspberry Pi desktop, fullscreen.
# The telegraph-key bridge (hardware/key_bridge.py) is started by the game.
cd "$(dirname "$0")" || exit 1
if [ -z "${GODOT:-}" ]; then
	GODOT="$HOME/godot/Godot_v4.7.2-stable_linux.arm64"
	if [ ! -x "$GODOT" ]; then
		GODOT=$(command -v godot4 || command -v godot) || {
			echo "Godot not found. Set GODOT to the path of your Godot 4.7.2 binary." >&2
			exit 127
		}
	fi
fi
exec "$GODOT" --path . --fullscreen "$@"
