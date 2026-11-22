extends SubViewportContainer
## The CRT: shows the game's SubViewport through shaders/overlay.gdshader.
## Drives the shader from game state (always-on look, a transient RGB-split
## glitch while GameState.error_time is fresh) and the tube power animation.
## Main asks for the SubViewport to re-render only when its picture changes.

const GLITCH_FADE := 0.5

## Tube power animation state, tweened by power_on()/power_off().
var power_x := 0.0
var power_y := 0.0
var power_glow := 0.0

func _ready() -> void:
	add_to_group("crt")
	# Hold the tube dark through the first (slow, loading) frames so the
	# switch-on isn't skipped by a long frame on the Pi.
	power_glow = 0.0
	for i in 4:
		await get_tree().process_frame
	power_on()

## Switch-on: a beat of black, a dot stretches into a glowing line, the line
## opens to the full picture and the glow fades.
func power_on() -> void:
	power_x = 0.0
	power_y = 0.004
	power_glow = 1.0
	Radio.crt_on()
	var tw := create_tween()
	tw.tween_interval(0.15)
	tw.tween_property(self, "power_x", 1.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "power_y", 1.0, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "power_glow", 0.0, 0.5).set_ease(Tween.EASE_IN)

## Switch-off: the picture collapses to a line, then a dot that fades out;
## `done` runs at the end (Main quits there).
func power_off(done: Callable) -> void:
	Radio.crt_off()
	var tw := create_tween()
	tw.tween_property(self, "power_y", 0.004, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "power_glow", 1.0, 0.22)
	tw.tween_property(self, "power_x", 0.01, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "power_glow", 0.0, 0.35)
	tw.tween_interval(0.15)
	tw.tween_callback(done)

func _process(_delta: float) -> void:
	var mat := material as ShaderMaterial
	if mat == null:
		return

	mat.set_shader_parameter("time_seconds", Time.get_unix_time_from_system())
	mat.set_shader_parameter("power_x", power_x)
	mat.set_shader_parameter("power_y", power_y)
	mat.set_shader_parameter("power_glow", power_glow)

	if Config.enable_crt:
		mat.set_shader_parameter("scanline_strength", 0.15)
		mat.set_shader_parameter("vignette_strength", 0.35)
		mat.set_shader_parameter("curvature", 0.06)
	else:
		mat.set_shader_parameter("scanline_strength", 0.0)
		mat.set_shader_parameter("vignette_strength", 0.0)
		mat.set_shader_parameter("curvature", 0.0)

	var intensity := 0.0
	if Config.enable_glitch and GameState.error_time >= 0.0:
		var elapsed := Time.get_unix_time_from_system() - GameState.error_time
		if elapsed < GLITCH_FADE:
			intensity = 1.0 - (elapsed / GLITCH_FADE)
		else:
			GameState.error_time = -1.0
	mat.set_shader_parameter("glitch_intensity", intensity)
