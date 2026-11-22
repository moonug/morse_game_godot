extends Control
## Morse register paper tape: paper unwinds from a supply reel on the right,
## runs between pinch rollers past a stylus that inks a mark for as long as the
## key is down (dots and dashes at their real proportions), and winds onto a
## take-up reel on the left. Both reels turn with the feed. Once a letter is decoded, its
## character is printed under its marks (green if right, red if wrong, ? if
## the pattern isn't a letter). Main places it in the game/practice screen.

const SPEED := 140.0          # px of paper per second
const PAPER_TOP := 12.0
const PAPER_H := 30.0
const MARK_H := 8.0
const REEL_R := 28.0
const HEAD_GAP := 46.0        # stylus distance from the supply reel's edge
const SPECK_SPACING := 23.0

const PAPER := Color8(196, 182, 148)
const PAPER_EDGE := Color8(150, 136, 104)
const INK := Color8(40, 36, 70)
const METAL := Color8(78, 80, 90)
const METAL_LIGHT := Color8(150, 152, 162)
const SHADOW := Color(0, 0, 0, 0.4)

var main: Control              # Main, for its font and glyph helper
var marks: Array = []         # [t_down, t_up or -1.0 while held]
var labels: Array = []        # [t, text, color]
var letter_start := -1        # index into marks of the current letter's first mark

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func clear() -> void:
	marks.clear()
	labels.clear()
	letter_start = -1

func key(down: bool) -> void:
	var t := _now()
	if down:
		if not marks.is_empty() and marks[-1][1] < 0.0:
			return
		if letter_start < 0:
			letter_start = marks.size()
		marks.append([t, -1.0])
	elif not marks.is_empty() and marks[-1][1] < 0.0:
		marks[-1][1] = t

## C (clear input) drops the letter in progress: its marks stay unlabeled.
func cancel_letter() -> void:
	letter_start = -1

## Prints `text` centered under the marks keyed since the last label.
func label(text: String, color: Color) -> void:
	if letter_start < 0 or letter_start >= marks.size():
		return
	var first: Array = marks[letter_start]
	var last: Array = marks[-1]
	var t_end: float = last[1] if last[1] >= 0.0 else _now()
	labels.append([(first[0] + t_end) / 2.0, text, color])
	letter_start = -1

func _process(_delta: float) -> void:
	if visible:
		_prune()
		queue_redraw()

## Drop marks and labels that have scrolled off the left edge.
func _prune() -> void:
	var oldest := _now() - (size.x + 200.0) / SPEED
	var drop := 0
	while drop < marks.size() and marks[drop][1] >= 0.0 and marks[drop][1] < oldest:
		drop += 1
	if drop > 0:
		marks = marks.slice(drop)
		letter_start = letter_start - drop if letter_start >= drop else -1
	while not labels.is_empty() and labels[0][0] < oldest:
		labels.pop_front()

func _draw() -> void:
	var now := _now()
	var mid := PAPER_TOP + PAPER_H / 2.0
	var left_reel := Vector2(REEL_R + 6.0, mid)
	var right_reel := Vector2(size.x - REEL_R - 6.0, mid)
	var head_x := right_reel.x - REEL_R - HEAD_GAP
	var x0 := left_reel.x
	var x1 := right_reel.x
	var scroll := now * SPEED

	# the strip: drop shadow, paper, top highlight / bottom shade for thickness
	draw_rect(Rect2(x0, PAPER_TOP + 4, x1 - x0, PAPER_H), SHADOW)
	draw_rect(Rect2(x0, PAPER_TOP, x1 - x0, PAPER_H), PAPER)
	draw_rect(Rect2(x0, PAPER_TOP, x1 - x0, 2), Color(1, 1, 1, 0.22))
	draw_rect(Rect2(x0, PAPER_TOP + PAPER_H - 3, x1 - x0, 3), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(x0, PAPER_TOP + PAPER_H - 1, x1 - x0, 1), PAPER_EDGE)

	# fibre specks travelling with the paper
	var k0 := floori(scroll / SPECK_SPACING)
	for k in range(k0, k0 + int((head_x - x0) / SPECK_SPACING) + 3):
		var x := head_x - (scroll - k * SPECK_SPACING)
		if x < x0 or x > x1:
			continue
		var h := absi(hash(k))
		var y := PAPER_TOP + 3 + float(h % int(PAPER_H - 6))
		draw_rect(Rect2(x, y, 1 + (h >> 8) % 2, 1), Color(PAPER_EDGE, 0.5))

	# ink marks: x of an instant t is where that bit of paper is now
	for m in marks:
		var t_up: float = m[1] if m[1] >= 0.0 else now
		var mx0: float = maxf(head_x - (now - m[0]) * SPEED, x0)
		var mx1: float = head_x - (now - t_up) * SPEED
		if mx1 > x0:
			draw_rect(Rect2(mx0, mid - MARK_H / 2.0, maxf(mx1 - mx0, 2.0), MARK_H), INK)

	# decoded letters under the paper (or DOT / DASH on the key check)
	var adv: float = main.font.get_char_size(ord("M"), main.font_size).x
	for l in labels:
		var x: float = head_x - (now - l[0]) * SPEED
		if x > x0 + REEL_R:
			var text: String = l[1]
			for i in text.length():
				var cx := x + (i - (text.length() - 1) / 2.0) * adv
				main._draw_glyph_centered(Vector2(cx, PAPER_TOP + PAPER_H + 16.0), text[i], main.font_size, l[2], self)

	# pinch rollers just past the stylus, turning with the paper
	var roll_angle := -scroll / 5.0
	for y in [PAPER_TOP - 5.0, PAPER_TOP + PAPER_H + 5.0]:
		var c := Vector2(head_x + 18.0, y)
		draw_circle(c + Vector2(1, 2), 6.0, SHADOW, true, -1.0, true)
		draw_circle(c, 6.0, METAL, true, -1.0, true)
		draw_arc(c, 5.5, 0, TAU, 16, METAL_LIGHT, 1.0, true)
		draw_circle(c + Vector2.from_angle(roll_angle) * 3.0, 1.2, METAL_LIGHT, true, -1.0, true)

	# stylus arm coming down onto the paper, inking while the key is down
	var tip := Vector2(head_x, mid)
	var inking: bool = not marks.is_empty() and marks[-1][1] < 0.0
	draw_line(tip + Vector2(-18, -26) + Vector2(1, 3), tip + Vector2(1, 3), SHADOW, 4.0, true)
	draw_line(tip + Vector2(-18, -26), tip, METAL_LIGHT, 3.0, true)
	draw_circle(tip + Vector2(-18, -26), 4.0, METAL, true, -1.0, true)
	draw_circle(tip, 2.5 if inking else 2.0, INK if inking else METAL_LIGHT, true, -1.0, true)

	# TX lamp in the label row above the tape: lit while the key is down
	var lamp := Vector2(size.x - 24.0, -main.CHAR_H / 2.0)
	main._draw_glyph_centered(lamp - Vector2(30, 0), "T", main.font_size, Color(METAL_LIGHT, 0.9), self)
	main._draw_glyph_centered(lamp - Vector2(18, 0), "X", main.font_size, Color(METAL_LIGHT, 0.9), self)
	if inking:
		draw_circle(lamp, 12.0, Color(1.0, 0.2, 0.15, 0.25), true, -1.0, true)
		draw_circle(lamp, 7.0, Color8(255, 70, 50), true, -1.0, true)
	else:
		draw_circle(lamp, 7.0, Color8(70, 20, 18), true, -1.0, true)
	draw_arc(lamp, 7.5, 0, TAU, 20, METAL, 1.5, true)

	# reels on top of the strip ends: paper winds off the right, onto the left
	var reel_angle := -scroll / REEL_R
	_draw_reel(left_reel, reel_angle)
	_draw_reel(right_reel, reel_angle)

func _draw_reel(c: Vector2, angle: float) -> void:
	draw_circle(c + Vector2(2, 4), REEL_R, SHADOW, true, -1.0, true)
	draw_circle(c, REEL_R, METAL, true, -1.0, true)
	draw_arc(c, REEL_R - 1.0, 0, TAU, 40, METAL_LIGHT, 1.5, true)
	# wound paper with spiral-ish turns that rotate with the reel
	draw_circle(c, REEL_R * 0.78, PAPER, true, -1.0, true)
	for i in 4:
		var r := REEL_R * (0.42 + 0.09 * i)
		var a0 := angle + i * 1.7
		draw_arc(c, r, a0, a0 + TAU * 0.8, 24, Color(PAPER_EDGE, 0.7), 1.0, true)
	draw_circle(c, REEL_R * 0.3, METAL, true, -1.0, true)
	draw_arc(c, REEL_R * 0.3, 0, TAU, 16, METAL_LIGHT, 1.0, true)
	for k in 3:
		draw_circle(c + Vector2.from_angle(angle + k * TAU / 3.0) * REEL_R * 0.16, 2.2, Color8(30, 30, 36), true, -1.0, true)
