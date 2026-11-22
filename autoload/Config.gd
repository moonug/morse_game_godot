extends Node
## Ported from morse_game/src/core/config.py — timing model, difficulty, palette.

const DIT := 0.16
const DOT_DURATION := DIT
const DASH_DURATION := 3.0 * DIT
const LETTER_GAP := 2.0 * DASH_DURATION
const WORD_GAP := 7.0 * DIT
const DEBOUNCE_TIME := 0.0
const DOT_DASH_THRESHOLD := (DOT_DURATION + DASH_DURATION) / 2.0

# Megohmmeter main-coil PWM while the key is held (MEGOHMMETER_DOT_AMPLITUDE).
# The original's separate dash amplitude never took effect, so there's one.
const NEEDLE_DEFLECTION := 0.6

const WORD_TIME_LIMIT := 10.0
const TIME_PER_LETTER := 3.0

const DIFFICULTY_SETTINGS := {
	"easy": {
		"word_time_limit": 10.0,
		"time_per_letter": 1.5,
		"game_duration": 90.0,
		"streak_bonus_every_words": 3,
		"streak_bonus_amount": 10.0,
		"max_bonus_total": 60.0,
	},
	"hard": {
		"word_time_limit": 8.0,
		"time_per_letter": 1.5,
		"game_duration": 90.0,
		"streak_bonus_every_words": 3,
		"streak_bonus_amount": 15.0,
		"max_bonus_total": 60.0,
	},
	# TELEGRAMS mode: whole historic messages, word by word
	"telegram": {
		"word_time_limit": 10.0,
		"time_per_letter": 1.5,
		"game_duration": 120.0,
		"streak_bonus_every_words": 3,
		"streak_bonus_amount": 10.0,
		"max_bonus_total": 60.0,
	},
}

## max_bonus_total caps the streak bonus per shift: with the line adapting
## to a fast hand, 3 clean words can take 10 s, and an uncapped +10 s would
## keep the shift going forever.

## License class shown for each difficulty (real amateur-radio classes).
const CLASS_NAMES := {"easy": "NOVICE", "hard": "EXTRA", "telegram": "TELEGRAPHER"}

## End of shift: how long the "END OF SHIFT" screen holds before the QSL
## card, and from when ENTER/SPACE/the key may skip it.
const SHIFT_END_SECONDS := 4.5
const SHIFT_END_SKIP_AFTER := 1.5

var enable_crt := true
var enable_glitch := true
var enable_neon := true

var COLORS: Dictionary = {}

## UI palette: dim phosphor-green frames so the logo (its own VGA colors)
## leads; cream text; green / red kept for right / wrong.
const PALETTE := {
	"background": Color8(10, 10, 20),
	"text": Color8(255, 235, 180),
	"title": Color8(235, 240, 205),
	"menu_header": Color8(190, 210, 160),
	"morse": Color8(255, 220, 120),
	"decoded": Color8(150, 255, 150),
	"hint": Color8(165, 185, 155),
	"wrong": Color8(255, 100, 100),
	"correct": Color8(100, 255, 100),
	"border": Color8(60, 154, 90),
	"status_bg": Color8(180, 50, 50, 200),
	"status_text": Color8(255, 220, 150),
	"accent": Color8(110, 220, 130),       # live indicators (S-meter)
	"amber": Color8(255, 210, 90),         # bonuses, notices
	"highlight": Color8(255, 255, 100),    # blinking calls to action
	"warning": Color8(255, 200, 100),      # time running low
	"critical": Color8(255, 50, 50),
	"neon_glow_orange": Color8(200, 140, 80),
	"neon_glow_green": Color8(80, 160, 80),
	"neon_glow_red": Color8(160, 80, 80),
}

func _ready() -> void:
	COLORS = PALETTE.duplicate()
