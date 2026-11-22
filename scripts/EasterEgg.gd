extends Control
## Back to the Future easter egg (LinkmeetupBBS #9 is BTTF-themed: OUTATIME,
## 15.10.2026 >> 26.10.1985). Keying "88" or "OUTATIME" on the main menu
## (see Main._update_menu_morse) plays it over the menu:
##   0 .. ACCEL      flux capacitor fluxing, speedometer climbing to 88 MPH
##   ACCEL           white flash + RGB glitch + fire trails
##   ACCEL ..        time circuits panel, GREAT SCOTT!, back to the menu
## Any key or a telegraph key press skips it once the jump has happened.

const ACCEL := 3.2
const FLASH := 0.45
const TRAILS := 1.6
const MIN_SHOW := ACCEL + 1.0
const DURATION := 13.0

const RED := Color8(255, 70, 50)
const GREEN := Color8(90, 255, 110)
const AMBER := Color8(255, 190, 60)
const FLUX := Color8(255, 250, 200)

var main: Control
var trigger := ""
var playing := false
var start_time := 0.0
var glitched := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func is_playing() -> bool:
	return playing

func play(code: String) -> void:
	trigger = code
	playing = true
	start_time = _now()
	glitched = false
	visible = true
	Radio.egg_start()

func skip() -> void:
	if _t() >= MIN_SHOW:
		_stop()

func _stop() -> void:
	playing = false
	visible = false
	Radio.egg_stop()

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _t() -> float:
	return _now() - start_time

func _process(_delta: float) -> void:
	if not is_playing():
		return
	var t := _t()
	if t >= ACCEL and not glitched:
		glitched = true
		GameState.error_time = Time.get_unix_time_from_system()
	if t >= DURATION:
		_stop()
		return
	queue_redraw()

# ---------------------------------------------------------------- drawing

func _row_y(row: float) -> float:
	return main.offset_y + row * main.CHAR_H + main.CHAR_H / 2.0

func _cx() -> float:
	return main.offset_x + main.cols * main.CHAR_W / 2.0

func _text(row: float, text: String, scale: int, color: Color, glow: Color, strength := 1.0) -> void:
	main.draw_neon_text(Vector2(_cx(), _row_y(row)), text, main.font_size * scale, [color, glow, strength], self)

func _draw() -> void:
	if not is_playing():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Config.COLORS.background)
	var t := _t()
	if t < ACCEL:
		_draw_acceleration(t)
	else:
		_draw_time_circuits(t - ACCEL)
		_draw_trails(t - ACCEL)
		var flash := 1.0 - (t - ACCEL) / FLASH
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash))

func _draw_acceleration(t: float) -> void:
	var k := t / ACCEL
	var mph := int(88.0 * k * k)
	var title := "[ PLATE: OUTATIME ]" if trigger == "OUTATIME" else "[ FLUX CAPACITOR ENGAGED ]"
	_text(2, title, 1, Config.COLORS.title, Config.COLORS.neon_glow_orange, 0.6)
	_text(6, "%2d MPH" % mph, 3, AMBER, Config.COLORS.neon_glow_orange)
	_draw_flux_capacitor(Vector2(_cx(), _row_y(17)), main.CHAR_H * 6.0, t, k)
	if int(t * 3.0) % 2 == 0:
		_text(26, "1.21 GIGAWATTS", 1, Config.COLORS.hint, Config.COLORS.neon_glow_orange, 0.4)

## Three arms in a Y meeting in the middle, light pulses running inward faster
## and faster as the speed climbs.
func _draw_flux_capacitor(center: Vector2, arm: float, t: float, k: float) -> void:
	var dirs := [Vector2(-0.87, -0.5), Vector2(0.87, -0.5), Vector2(0, 1)]
	var dim := Color(FLUX, 0.18)
	draw_rect(Rect2(center - Vector2(arm, arm) * 1.15, Vector2(arm, arm) * 2.3), Color(FLUX, 0.25), false, 2.0)
	var phase := t * (1.0 + 8.0 * k * k)
	for d in dirs:
		var tip: Vector2 = center + d * arm
		draw_line(center, tip, dim, 10.0, true)
		for p in 4:
			var f := fmod(phase + p * 0.25, 1.0)
			var pos := tip.lerp(center, f)
			for r in [10.0, 6.0]:
				draw_circle(pos, r, Color(FLUX, 0.12 + 0.25 * k), true, -1.0, true)
			draw_circle(pos, 3.5, FLUX, true, -1.0, true)
	var core := 0.4 + 0.6 * k * (0.5 + 0.5 * sin(t * 40.0))
	for r in [22.0, 14.0, 8.0]:
		draw_circle(center, r, Color(FLUX, 0.15 * core), true, -1.0, true)
	draw_circle(center, 5.0, FLUX, true, -1.0, true)

## The DeLorean dash display: we've just left 15.10.2026 for 26.10.1985.
func _draw_time_circuits(t: float) -> void:
	var now := Time.get_time_dict_from_system()
	var left_at := "OCT 15 2026 %02d:%02d" % [now.hour, now.minute]
	var circuits := [
		["DESTINATION TIME", "OCT 26 1985 01:21", RED, Config.COLORS.neon_glow_red],
		["PRESENT TIME", "OCT 26 1985 01:21", GREEN, Config.COLORS.neon_glow_green],
		["LAST TIME DEPARTED", left_at, AMBER, Config.COLORS.neon_glow_orange],
	]
	for i in circuits.size():
		var c: Array = circuits[i]
		var row := 3 + i * 4
		if t > 0.3 * i:
			_text(row, c[1], 2, c[2], c[3])
			_text(row + 1.6, c[0], 1, Config.COLORS.hint, c[3], 0.3)
	if t > 1.4 and int(t * 2.5) % 4 != 3:
		_text(18, "GREAT SCOTT!", 3, AMBER, Config.COLORS.neon_glow_orange)
	if t > 2.4:
		_text(22, "ROADS? WHERE WE'RE GOING, WE DON'T NEED ROADS.", 1, Config.COLORS.text, Config.COLORS.neon_glow_orange, 0.4)
	if t > MIN_SHOW - ACCEL and int(t * 2.0) % 2 == 0:
		_text(main.rows - 3, "PRESS ANY KEY TO RETURN TO 2026", 1, Config.COLORS.hint, Config.COLORS.neon_glow_orange, 0.2)

## Two fire trails burning across the screen where the DeLorean vanished.
func _draw_trails(t: float) -> void:
	var fade := 1.0 - t / TRAILS
	if fade <= 0.0:
		return
	var w := size.x
	for y in [_row_y(25), _row_y(27)]:
		var x := 0.0
		while x < w:
			var seg := randf_range(8.0, 30.0)
			var flick := randf_range(0.5, 1.0)
			draw_rect(Rect2(x, y - 6, seg, 12), Color(1.0, 0.45, 0.1, 0.35 * fade * flick))
			draw_rect(Rect2(x, y - 2, seg, 4), Color(1.0, 0.85, 0.4, fade * flick))
			x += seg
