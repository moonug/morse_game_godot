extends Node
## All game audio, synthesized at startup (no sound files):
##  - sidetone: the tone an operator hears while the key is down. A looping
##    sine that's always playing; set_key() just flips its volume. Godot ramps
##    volume changes across one mix buffer (~10 ms), which doubles as the
##    attack/release envelope, so keying doesn't click.
##  - ether: receiver hiss plus a couple of distant stations sending famous
##    historic radio/telegraph messages (HISTORIC_TRAFFIC) in Morse,
##    through a band-pass "Ether" bus, with slow fading (QSB).
##    Ducked while playing so it doesn't compete with the operator's own tone.
##  - CRT switch-on (thump, degauss hum, crackle, rising whoosh) and
##    switch-off ("pew": a falling sweep), played by Overlay with its animation.
##  - a pen scratching paper as the examiner signs the license, following
##    the pen's speed along the stroke (Main._start_signing), and the thump
##    of the rubber stamp when a license class is chosen.
##  - recorded machine sounds (sounds/, see sounds/CREDITS.md): the paper
##    tape threaded in when an attempt starts and cut when the shift ends,
##    the QSL card coming out and stamped, a bell when a telegram is
##    delivered; a typewriter key click on every keypress (but SPACE, the
##    Morse key), the carriage return on ESC, a sheet of paper going in
##    when a license class is chosen. Loaded from the files at runtime (sounds/ has a .gdignore,
##    so the editor doesn't import them; the Pi runs from source).
## M toggles the ether (see Main._handle_keydown).

## A station started sending: {year, source, freq, db, start (s, ticks clock),
## marks}, where
## marks are [seconds from start, text sent so far] at the end of each letter,
## so the menu's ether monitor can print what it "copies" in step with the audio.
signal transmission_started(rx: Dictionary)

const RATE := 22050
const SIDETONE_HZ := 700.0
const SIDETONE_DB := -8.0
const ETHER_DB := -14.0
const ETHER_DUCK_DB := -6.0
const HISS_DB := -6.0
const CRT_DB := -6.0
const INCOMING_HZ := 600.0
const INCOMING_DB := -10.0
const MECH_DB := -6.0       # tape threading in
const TEAR_DB := 0.0        # tape cut at the end of the shift
const QSL_DB := 0.0         # QSL card coming out
const BELL_DB := -8.0
const KEY_DB := -12.0       # every keypress, so kept down
const CARRIAGE_DB := -8.0
const PAPER_DB := -4.0
const TUNE_DB := -4.0       # on the Ether bus, so it mutes with the ether
const PEN_DB := -4.0        # the examiner signing the license
const STAMP_DB := -2.0      # the license class stamped APPROVED
## The ether monitor's teleprinter: kept well under the Morse.
const EGG_DB := -2.0
const PRINT_DB := -18.0
const LINE_FEED_DB := -16.0
const SOUNDS_DIR := "res://sounds/"

## What the distant stations send: famous messages from radio and telegraph
## history and expeditions (plus two BTTF nods), [year, who/where, text]. Text only uses characters in
## MorseDecoder.CODE (no commas or apostrophes).
const HISTORIC_TRAFFIC := [
	["1844", "S. MORSE, FIRST TELEGRAM", "WHAT HATH GOD WROUGHT"],
	["1901", "MARCONI, TRANSATLANTIC", "S S S"],
	["1905", "SHINANO MARU, TSUSHIMA", "ENEMY FLEET SIGHTED IN SQUARE 203"],
	["1909", "PEARY, NORTH POLE", "STARS AND STRIPES NAILED TO THE POLE"],
	["1912", "TITANIC", "CQD CQD SOS SOS DE MGY POSITION 41.46N 50.14W"],
	["1912", "AMUNDSEN, SOUTH POLE", "POLE ATTAINED 14-17 DECEMBER 1911 ALL WELL"],
	["1928", "AIRSHIP ITALIA, ARCTIC", "SOS ITALIA NOBILE"],
	["1937", "AMELIA EARHART", "WE ARE ON THE LINE 157 337"],
	["1941", "JAPANESE NAVY", "CLIMB MOUNT NIITAKA 1208"],
	["1941", "PEARL HARBOR ATTACK", "TORA TORA TORA"],
	["1941", "CINCPAC", "AIR RAID PEARL HARBOR X THIS IS NOT DRILL"],
	["1944", "BBC TO THE RESISTANCE", "LES SANGLOTS LONGS DES VIOLONS DE L AUTOMNE"],
	["1944", "NIMITZ TO HALSEY", "WHERE IS RPT WHERE IS TASK FORCE THIRTY FOUR RR THE WORLD WONDERS"],
	["1953", "EVEREST, CODED: SUMMIT", "SNOW CONDITIONS BAD ADVANCED BASE ABANDONED YESTERDAY AWAITING IMPROVEMENT"],
	["1969", "APOLLO 11", "HOUSTON TRANQUILITY BASE HERE THE EAGLE HAS LANDED"],
	["1997", "FRENCH NAVY, LAST CW", "CALLING ALL. THIS IS OUR LAST CRY BEFORE OUR ETERNAL SILENCE"],
	# Back to the Future (meetup #9's theme) — hints at the menu easter egg
	["1955", "HILL VALLEY CLOCK TOWER", "1.21 GIGAWATTS"],
	["1985", "DOC BROWN", "GREAT SCOTT 88 MPH OUTATIME"],
]

var enable_ether := true
var _last_msg: Array = []
var sidetone: AudioStreamPlayer
var hiss: AudioStreamPlayer
var stations: Array[Dictionary] = []
var ether_bus := -1
var crt_on_sound: AudioStreamPlayer
var crt_off_sound: AudioStreamPlayer
var tape_in_sound: AudioStreamPlayer
var tape_tear_sound: AudioStreamPlayer
var qsl_sound: AudioStreamPlayer
var bell_sound: AudioStreamPlayer
var key_sound: AudioStreamPlayer
var carriage_sound: AudioStreamPlayer
var paper_sound: AudioStreamPlayer
var tune_sound: AudioStreamPlayer
var egg_music: AudioStreamPlayer
var egg_active := false
var print_sound: AudioStreamPlayer
var line_feed_sound: AudioStreamPlayer
var cw_player: AudioStreamPlayer
var pen_sound: AudioStreamPlayer
var stamp_sound: AudioStreamPlayer

func _ready() -> void:
	_setup_ether_bus()
	sidetone = _player(_sine_loop(SIDETONE_HZ), "Master")
	sidetone.volume_db = -80.0
	sidetone.play()
	hiss = _player(_noise_loop(3.0), "Ether")
	hiss.volume_db = HISS_DB
	hiss.play()
	crt_on_sound = _player(_render_crt_on(), "Master")
	crt_on_sound.volume_db = CRT_DB
	crt_off_sound = _player(_render_crt_off(), "Master")
	crt_off_sound.volume_db = CRT_DB
	tape_in_sound = _player(_recording("tape_in.wav"), "Master")
	tape_in_sound.volume_db = MECH_DB
	tape_tear_sound = _player(_recording("tape_tear.wav"), "Master")
	tape_tear_sound.volume_db = TEAR_DB
	qsl_sound = _player(_recording("qsl_out.wav"), "Master")
	qsl_sound.volume_db = QSL_DB
	bell_sound = _player(_recording("bell.wav"), "Master")
	bell_sound.volume_db = BELL_DB
	key_sound = _player(_recording("key.wav"), "Master")
	key_sound.volume_db = KEY_DB
	key_sound.max_polyphony = 4  # fast typing overlaps
	carriage_sound = _player(_recording("carriage_return.wav"), "Master")
	carriage_sound.volume_db = CARRIAGE_DB
	paper_sound = _player(_recording("paper_in.wav"), "Master")
	paper_sound.volume_db = PAPER_DB
	tune_sound = _player(_render_tuning(), "Ether")
	tune_sound.volume_db = TUNE_DB
	egg_music = _player(_egg_music_stream(), "Master")
	egg_music.volume_db = EGG_DB
	print_sound = _player(key_sound.stream, "Master")
	print_sound.volume_db = PRINT_DB
	print_sound.max_polyphony = 2
	line_feed_sound = _player(carriage_sound.stream, "Master")
	line_feed_sound.volume_db = LINE_FEED_DB
	pen_sound = _player(null, "Master")
	pen_sound.volume_db = PEN_DB
	stamp_sound = _player(_render_stamp(), "Master")
	stamp_sound.volume_db = STAMP_DB
	cw_player = _player(null, "Master")
	cw_player.volume_db = INCOMING_DB
	for i in 2:
		var p := _player(null, "Ether")
		stations.append({"player": p, "next": Time.get_ticks_msec() / 1000.0 + randf_range(1.0, 5.0), "base_db": -6.0, "qsb": randf() * TAU})

## Plays `text` in Morse as an incoming signal (not the operator's own
## sidetone): Practice sends the letter to copy, end of shift sends QRT.
func play_cw(text: String, wpm := 18.0, delay := 0.0) -> void:
	cw_player.stream = _render_cw(text, wpm, INCOMING_HZ)
	if delay > 0.0:
		var stream := cw_player.stream
		get_tree().create_timer(delay).timeout.connect(func():
			if cw_player.stream == stream:
				cw_player.play())
	else:
		cw_player.play()

## Cuts play_cw short, a delayed one included.
func stop_cw() -> void:
	cw_player.stop()
	cw_player.stream = null

func set_key(down: bool) -> void:
	sidetone.volume_db = SIDETONE_DB if down else -80.0

func toggle_ether() -> void:
	enable_ether = not enable_ether

func crt_on() -> void:
	crt_on_sound.play()

func crt_off() -> void:
	crt_off_sound.play()

func tape_in() -> void:
	tape_in_sound.play()

func tape_tear(volume_db := TEAR_DB) -> void:
	tape_tear_sound.volume_db = volume_db
	tape_tear_sound.play()

func qsl_out() -> void:
	qsl_sound.play()

func bell() -> void:
	bell_sound.play()

## One recorded keystroke, its pitch varied a little each time so a run of
## them doesn't sound like a loop.
func key_click() -> void:
	key_sound.pitch_scale = randf_range(0.92, 1.08)
	key_sound.play()

func carriage_return() -> void:
	carriage_sound.play()

func paper_in() -> void:
	paper_sound.play()

## Easter egg music: sounds/easter_egg.(ogg|mp3|wav) if someone put one
## there, otherwise the game's own fanfare (sounds/egg_fanfare.wav, an
## original piece timed to the animation). The ether is muted meanwhile.
func _egg_music_stream() -> AudioStream:
	for ext in ["ogg", "mp3", "wav"]:
		var path: String = SOUNDS_DIR + "easter_egg." + ext
		if FileAccess.file_exists(path):
			var s: AudioStream = null
			match ext:
				"ogg": s = AudioStreamOggVorbis.load_from_file(path)
				"mp3": s = AudioStreamMP3.load_from_file(path)
				"wav": s = AudioStreamWAV.load_from_file(path)
			if s:
				return s
	return _recording("egg_fanfare.wav")

func egg_start() -> void:
	egg_active = true
	egg_music.play()

func egg_stop() -> void:
	egg_active = false
	egg_music.stop()

## Teleprinter on the ether monitor: a typebar strike per printed character
## (the key click, lower and much quieter), and the paper feeding up a line
## (the carriage return, faster and quiet) when a new message starts.
## Silent with the ether off.
func print_strike() -> void:
	if not enable_ether:
		return
	print_sound.pitch_scale = randf_range(0.7, 0.8)
	print_sound.play()

## The game's own teleprinter (the transmission log): a typebar strike,
## heard whether or not the ether is on.
func type_strike() -> void:
	print_sound.pitch_scale = randf_range(0.75, 0.85)
	print_sound.play()

func line_feed() -> void:
	if not enable_ether:
		return
	log_line_feed()

## The transmission log's paper feeding up a line, ether or not.
func log_line_feed() -> void:
	line_feed_sound.pitch_scale = 1.4
	line_feed_sound.play()

## A nib scratching paper along a stroke: `speeds` is how fast the pen moves,
## sampled evenly over `seconds` (0 = lifted). The signature is always the
## same, so it's rendered once.
func pen_sign(speeds: PackedFloat32Array, seconds: float) -> void:
	if pen_sound.stream == null:
		pen_sound.stream = _render_pen(speeds, seconds)
	pen_sound.play()

func stamp() -> void:
	stamp_sound.play()

## The operator turning the tuning knob: `up` sweeps the whistle up.
func tuning(up: bool) -> void:
	tune_sound.pitch_scale = randf_range(1.05, 1.15) if up else randf_range(0.85, 0.95)
	tune_sound.play()

# ---------------------------------------------------------------- ether

func _setup_ether_bus() -> void:
	ether_bus = AudioServer.bus_count
	AudioServer.add_bus(ether_bus)
	AudioServer.set_bus_name(ether_bus, "Ether")
	AudioServer.set_bus_send(ether_bus, "Master")
	var band := AudioEffectBandPassFilter.new()
	band.cutoff_hz = 900.0
	band.resonance = 0.4
	AudioServer.add_bus_effect(ether_bus, band)
	AudioServer.set_bus_volume_db(ether_bus, ETHER_DB)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var playing := GameState.current_state == GameState.State.PLAYING or GameState.current_state == GameState.State.PRACTICE
	var target := ETHER_DB + (ETHER_DUCK_DB if playing else 0.0)
	AudioServer.set_bus_mute(ether_bus, not enable_ether or egg_active)
	AudioServer.set_bus_volume_db(ether_bus, target)
	hiss.volume_db = HISS_DB + 2.0 * sin(now * 0.7)
	for s in stations:
		var p: AudioStreamPlayer = s.player
		if p.playing:
			# QSB: the signal slowly swells and fades
			p.volume_db = s.base_db - 6.0 * (0.5 + 0.5 * sin(now * 0.9 + s.qsb))
		elif now >= s.next:
			_transmit(s)
			s.next = now + p.stream.get_length() + randf_range(2.0, 9.0)

func _transmit(s: Dictionary) -> void:
	var freq := randf_range(450.0, 1100.0)
	if absf(freq - SIDETONE_HZ) < 120.0:
		freq += 240.0
	var msg: Array = HISTORIC_TRAFFIC.pick_random()
	while msg == _last_msg:
		msg = HISTORIC_TRAFFIC.pick_random()
	_last_msg = msg
	var phrase: String = msg[2]
	var wpm := randf_range(14.0, 22.0)
	var p: AudioStreamPlayer = s.player
	p.stream = _render_cw(phrase, wpm, freq)
	s.base_db = randf_range(-12.0, -2.0)
	p.play()
	transmission_started.emit({"year": msg[0], "source": msg[1], "freq": freq,
		"keying": _cw_keying(phrase, wpm), "db": s.base_db,
		"start": Time.get_ticks_msec() / 1000.0, "marks": _cw_marks(phrase, wpm)})

## Ether bus level right now (post band-pass), in dB — what an S-meter reads.
func ether_level_db() -> float:
	if not enable_ether:
		return -80.0
	return maxf(AudioServer.get_bus_peak_volume_left_db(ether_bus, 0), -80.0)

# ---------------------------------------------------------------- synthesis

func _player(stream: AudioStream, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	add_child(p)
	return p

func _wav(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size() / 2
	return w

## One second of sine: a whole number of cycles for an integer frequency, so
## the loop point is seamless.
func _sine_loop(freq: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(RATE * 2)
	for i in RATE:
		data.encode_s16(i * 2, int(sin(TAU * freq * i / RATE) * 26000.0))
	return _wav(data, true)

## Receiver hiss: white noise leaned toward the low end (one-pole low-pass).
func _noise_loop(seconds: float) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var white := randf_range(-1.0, 1.0)
		lp = lp * 0.85 + white * 0.15
		data.encode_s16(i * 2, int(clampf(lp * 2.2 + white * 0.15, -1.0, 1.0) * 20000.0))
	return _wav(data, true)

## Morse audio for `text` at `wpm` (PARIS timing): tone bursts for dits/dahs
## with 5 ms raised edges, silence between, built by concatenating a
## pre-rendered dit and dah so a phrase costs almost nothing to render.
func _render_cw(text: String, wpm: float, freq: float) -> AudioStreamWAV:
	var unit := int(RATE * 1.2 / wpm)
	var dit := _burst(unit, freq)
	var dah := _burst(unit * 3, freq)
	var gap1 := _silence(unit)
	var gap3 := _silence(unit * 3)
	var gap7 := _silence(unit * 7)
	var data := PackedByteArray()
	for word in text.split(" ", false):
		for ci in word.length():
			var code: String = Morse.encode(word[ci])
			for ei in code.length():
				data.append_array(dit if code[ei] == "." else dah)
				if ei < code.length() - 1:
					data.append_array(gap1)
			data.append_array(gap3)
		data.append_array(gap7)
	return _wav(data, false)

## When the tone is on, as [start, end] seconds from the start, in
## _render_cw's timing (so the receiver's dial can blink with the sound).
func _cw_keying(text: String, wpm: float) -> Array:
	var unit := float(int(RATE * 1.2 / wpm)) / RATE
	var t := 0.0
	var on := []
	for word in text.split(" ", false):
		for ci in word.length():
			var code: String = Morse.encode(word[ci])
			for ei in code.length():
				var d := unit * (1.0 if code[ei] == "." else 3.0)
				on.append([t, t + d])
				t += d
				if ei < code.length() - 1:
					t += unit
			t += unit * 3.0
		t += unit * 7.0
	return on

## When each letter of `text` has been fully sent, in _render_cw's timing:
## [seconds from the start, text so far].
func _cw_marks(text: String, wpm: float) -> Array:
	var unit := float(int(RATE * 1.2 / wpm)) / RATE
	var t := 0.0
	var got := ""
	var marks := []
	for word in text.split(" ", false):
		if not got.is_empty():
			got += " "
		for ci in word.length():
			var code: String = Morse.encode(word[ci])
			for ei in code.length():
				t += unit * (1.0 if code[ei] == "." else 3.0)
				if ei < code.length() - 1:
					t += unit
			got += word[ci]
			marks.append([t, got])
			t += unit * 3.0
		t += unit * 7.0
	return marks

func _burst(samples: int, freq: float) -> PackedByteArray:
	var edge := int(RATE * 0.005)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var env := 1.0
		if i < edge:
			env = 0.5 - 0.5 * cos(PI * i / edge)
		elif i > samples - edge:
			env = 0.5 - 0.5 * cos(PI * (samples - i) / edge)
		data.encode_s16(i * 2, int(sin(TAU * freq * i / RATE) * env * 24000.0))
	return data

func _silence(samples: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(samples * 2)
	return data

## Tube switching on: a low thump and click as the power hits, the degaussing
## coil's 50 Hz hum dying away, static crackle, and a rising whoosh timed with
## the dot stretching into a line (Overlay.power_on waits 0.15 s for it).
func _render_crt_on() -> AudioStreamWAV:
	var n := int(RATE * 0.95)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := sin(TAU * 55.0 * t) * exp(-t / 0.08) * 0.9
		if t < 0.005:
			v += randf_range(-0.5, 0.5)
		if t > 0.02:
			var hum := sin(TAU * 50.0 * t) + 0.5 * sin(TAU * 150.0 * t) + 0.3 * sin(TAU * 250.0 * t)
			v += hum * 0.3 * exp(-(t - 0.02) / 0.35)
		if t > 0.1 and t < 0.7 and randf() < 0.002:
			v += randf_range(-0.4, 0.4)
		var u := (t - 0.15) / 0.3
		if u > 0.0 and u < 1.0:
			phase += TAU * 300.0 * pow(8.0, u) / RATE
			v += sin(phase) * sin(PI * u) * 0.25
		out[i] = v
	return _wav(_to_s16(out), false)

## Tube switching off: a click, then the "pew" — a tone falling from 2.2 kHz
## to 120 Hz as the picture collapses to a dot.
func _render_crt_off() -> AudioStreamWAV:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.004:
			v += randf_range(-0.6, 0.6)
		var u := t / 0.4
		if u < 1.0:
			phase += TAU * 2200.0 * pow(120.0 / 2200.0, u) / RATE
			var env := minf(t / 0.003, 1.0) * pow(1.0 - u, 2.0)
			v += sin(phase) * env * 0.6
		out[i] = v
	return _wav(_to_s16(out), false)

# ---------------------------------------------------------------- recordings

## A recorded sound from sounds/ (null, i.e. silent, if the file is missing).
func _recording(file: String) -> AudioStreamWAV:
	var stream := AudioStreamWAV.load_from_file(SOUNDS_DIR + file)
	if stream == null:
		push_warning("Radio: missing sound " + SOUNDS_DIR + file)
	return stream

## Turning the tuning knob: the beat note of a carrier the receiver passes
## gliding down through the audio range and back out (a heterodyne whistle,
## with a slight warble), over a swish of band noise that swells with it.
func _render_tuning() -> AudioStreamWAV:
	var n := int(RATE * 1.4)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / 1.4
		var env := sin(PI * u)
		# beat note: high -> near zero beat -> high again, like passing a station
		var f := 120.0 + 2200.0 * pow(absf(u - 0.45) / 0.55, 1.6)
		f *= 1.0 + 0.02 * sin(TAU * 6.0 * t)
		phase += TAU * f / RATE
		var whistle := sin(phase) * 0.35 * env * clampf(1.0 - absf(u - 0.45) * 1.4, 0.0, 1.0)
		lp = lp * 0.75 + randf_range(-1.0, 1.0) * 0.25
		var swish := lp * 0.6 * env
		out[i] = whistle + swish
	return _wav(_to_s16(out), false)

## Pen scratch: noise high-passed to a hiss, roughened by the paper grain
## (slow random amplitude) and ticks of the nib catching fibres, loud as the
## pen is fast; a soft tap each time the pen lands.
func _render_pen(speeds: PackedFloat32Array, seconds: float) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var peak := 0.001
	for v in speeds:
		peak = maxf(peak, v)
	var prev_x := 0.0
	var hp := 0.0
	var lp := 0.0
	var grain := 0.0
	var tap := 0.0
	var was_down := false
	for i in n:
		var f := float(i) / n * (speeds.size() - 1)
		var k := int(f)
		var speed := lerpf(speeds[k], speeds[mini(k + 1, speeds.size() - 1)], f - k) / peak
		var down := speed > 0.0
		if down and not was_down:
			tap = 1.0
		was_down = down
		var white := randf_range(-1.0, 1.0)
		hp = 0.55 * (hp + white - prev_x)
		prev_x = white
		lp = lp * 0.4 + hp * 0.6
		grain = grain * 0.995 + randf_range(-1.0, 1.0) * 0.005
		var rough := clampf(0.55 + grain * 12.0, 0.15, 1.0)
		var tick := randf_range(-1.0, 1.0) if randf() < 0.004 * speed else 0.0
		var s := (lp * rough * 0.55 + tick * 0.5) * pow(speed, 0.7)
		s += sin(TAU * 180.0 * i / RATE) * tap * 0.25
		tap *= 0.996
		out[i] = s
	# 5 ms fade at the ends so it doesn't click
	var fade := int(RATE * 0.005)
	for i in fade:
		out[i] *= float(i) / fade
		out[n - 1 - i] *= float(i) / fade
	return _wav(_to_s16(out), false)

## Rubber stamp on a card on the desk: silent while it comes down (in step
## with Main.STAMP_DROP_SECONDS), then a dull thump (a falling low sine) and
## the slap of rubber on paper (a short burst of darkened noise).
func _render_stamp() -> AudioStreamWAV:
	var drop := int(RATE * 0.09)
	var n := drop + int(RATE * 0.3)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(drop, n):
		var t := float(i - drop) / RATE
		phase += TAU * lerpf(150.0, 55.0, minf(t / 0.08, 1.0)) / RATE
		var thump := sin(phase) * exp(-t * 28.0) * 0.9
		lp = lp * 0.6 + randf_range(-1.0, 1.0) * 0.4
		var slap := lp * exp(-t * 90.0) * 0.8
		out[i] = thump + slap
	return _wav(_to_s16(out), false)

func _to_s16(samples: PackedFloat32Array) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	return data
