extends Node
## Replaces morse_game/src/input/gpio_handler.py and the megohmmeter part of
## src/hardware/megohmmeter_control.py. Godot can't touch GPIO, so
## hardware/key_bridge.py reads the key (GPIO17 -> GND) and drives the needle
## coils, talking to this node over local UDP. On Linux this node launches the
## bridge itself; anywhere else (or if the bridge fails) the game simply stays
## keyboard-only and needle commands go nowhere.

signal key_down
signal key_up(duration: float)

const PORT := 5005
const BRIDGE_SCRIPT := "hardware/key_bridge.py"
const ONLINE_TIMEOUT := 3.0

var udp := PacketPeerUDP.new()
var bridge_pid := -1
var last_packet_time := -INF
var needle := 0.0

func _ready() -> void:
	var err := udp.bind(PORT, "127.0.0.1")
	if err != OK:
		push_warning("TelegraphKey: cannot bind UDP %d (error %d), key disabled" % [PORT, err])
		return
	udp.set_dest_address("127.0.0.1", PORT + 1)
	_start_bridge()

func _start_bridge() -> void:
	if OS.get_name() != "Linux" or "--no-key-bridge" in OS.get_cmdline_user_args():
		return
	var script := _find_bridge_script()
	if script.is_empty():
		push_warning("TelegraphKey: %s not found, key disabled" % BRIDGE_SCRIPT)
		return
	bridge_pid = OS.create_process("python3", [script, "--port", str(PORT)])
	if bridge_pid <= 0:
		push_warning("TelegraphKey: failed to start python3 %s" % script)
		bridge_pid = -1

## Running from the project folder the script is under res://; in an exported
## build res:// lives inside the .pck, so look next to the executable instead.
func _find_bridge_script() -> String:
	for path in [
		ProjectSettings.globalize_path("res://" + BRIDGE_SCRIPT),
		OS.get_executable_path().get_base_dir().path_join(BRIDGE_SCRIPT),
	]:
		if FileAccess.file_exists(path):
			return path
	return ""

func is_online() -> bool:
	return Time.get_ticks_msec() / 1000.0 - last_packet_time < ONLINE_TIMEOUT

## Megohmmeter needle: 0 = rest on the pullback coil, >0 = deflect.
func set_needle(value: float) -> void:
	if value == needle or not udp.is_bound():
		return
	needle = value
	udp.put_packet(("NEEDLE %.2f" % value).to_ascii_buffer())

func _process(_delta: float) -> void:
	while udp.get_available_packet_count() > 0:
		var msg := udp.get_packet().get_string_from_ascii().strip_edges()
		last_packet_time = Time.get_ticks_msec() / 1000.0
		if msg == "DOWN":
			key_down.emit()
		elif msg.begins_with("UP "):
			key_up.emit(msg.substr(3).to_float())

func _exit_tree() -> void:
	if bridge_pid > 0:
		OS.kill(bridge_pid)
	udp.close()
