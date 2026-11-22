extends Node
## Ported from morse_game/src/data/high_scores.py — stored under user:// instead of
## next to the source tree.

const SAVE_PATH := "user://high_scores.json"

const TABLES := ["easy", "hard", "telegram"]

var scores: Dictionary = {}

## TELEGRAMS collected per operator: every historic message they delivered
## whole, by telegram_id(); {callsign (lowercase): [ids]}.
const ARCHIVE_PATH := "user://telegram_archive.json"
var archive: Dictionary = {}

func _ready() -> void:
	load_scores()
	if FileAccess.file_exists(ARCHIVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVE_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			archive = parsed

static func telegram_id(telegram: Array) -> String:
	return "%s %s" % [telegram[0], telegram[1]]

func archive_of(nickname: String) -> Array:
	return archive.get(nickname.to_lower().strip_edges(), [])

## Files a delivered telegram; true if it's new for this operator.
func add_to_archive(nickname: String, telegram: Array) -> bool:
	var key := nickname.to_lower().strip_edges()
	var list: Array = archive.get(key, [])
	var id := telegram_id(telegram)
	if list.has(id):
		return false
	list.append(id)
	archive[key] = list
	var f := FileAccess.open(ARCHIVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(archive, "  "))
	f.close()
	return true

func load_scores() -> void:
	scores = {}
	if not FileAccess.file_exists(SAVE_PATH):
		_ensure_tables()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		scores = parsed
	_ensure_tables()
	for t in TABLES:
		scores[t].sort_custom(better)

func _ensure_tables() -> void:
	for t in TABLES:
		if not scores.has(t):
			scores[t] = []

func save_scores() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(scores, "  "))
	f.close()

## What a session ranks by: telegrams delivered in TELEGRAPHER (a telegram
## counts when keyed whole with at most GameController.TELEGRAM_MAX_ERRORS
## errors), words sent in the other classes.
static func points(entry: Dictionary) -> int:
	var key := "telegrams" if String(entry.get("difficulty", "easy")) == "telegram" else "words_completed"
	return int(entry.get(key, 0))

## Whether session a ranks above b: more points, then more words, fewer
## errors, less time.
static func better(a: Dictionary, b: Dictionary) -> bool:
	if points(a) != points(b):
		return points(a) > points(b)
	if int(a.get("words_completed", 0)) != int(b.get("words_completed", 0)):
		return int(a.get("words_completed", 0)) > int(b.get("words_completed", 0))
	if int(a.get("errors", 0)) != int(b.get("errors", 0)):
		return int(a.get("errors", 0)) < int(b.get("errors", 0))
	return float(a.get("time_taken", 0.0)) < float(b.get("time_taken", 0.0))

func add_score(nickname: String, score: int, words_completed: int, time_taken: float, errors: int, difficulty: String, wpm := 0.0, telegrams := 0) -> void:
	if not scores.has(difficulty):
		difficulty = "easy"

	var entry := {
		"nickname": nickname,
		"score": score,
		"words_completed": words_completed,
		"time_taken": time_taken,
		"errors": errors,
		"difficulty": difficulty,
		"wpm": snappedf(wpm, 0.1),
		"telegrams": telegrams,
		"date": Time.get_datetime_string_from_system(),
	}

	var list: Array = scores[difficulty]
	list.append(entry)
	list.sort_custom(better)
	save_scores()

## Sessions with no words sent were logged by older versions; they're left
## in the file but count for nothing.
func _counts(entry: Dictionary) -> bool:
	return int(entry.get("words_completed", 0)) > 0

## The operator's best entry in a class ({} if they've never sent a word in it).
## Lists are kept sorted best-first, so the first match is the best.
func best_for(nickname: String, difficulty: String) -> Dictionary:
	var key := nickname.to_lower().strip_edges()
	for entry in scores.get(difficulty, []):
		if _counts(entry) and String(entry["nickname"]).to_lower().strip_edges() == key:
			return entry
	return {}

## Best entry per operator, best-first: the leaderboard (an operator who
## played five times is listed once). Only sessions that scored a point:
## a TELEGRAPHER shift with no telegram delivered is in the log, not here.
func best_per_operator(difficulty: String, limit: int = -1) -> Array:
	var seen := {}
	var out := []
	for entry in scores.get(difficulty, []):
		var key := String(entry["nickname"]).to_lower().strip_edges()
		if seen.has(key) or not _counts(entry) or points(entry) <= 0:
			continue
		seen[key] = true
		out.append(entry)
		if limit >= 0 and out.size() >= limit:
			break
	return out

## Every session in every class, newest first: the station log.
func all_sessions() -> Array:
	var out := []
	for t in TABLES:
		out.append_array(scores.get(t, []).filter(_counts))
	out.sort_custom(func(a, b): return String(a.get("date", "")) > String(b.get("date", "")))
	return out

## The operator's best points in a class, -1 if they've never sent a word in it.
func previous_best(nickname: String, difficulty: String) -> int:
	var best := best_for(nickname, difficulty)
	return points(best) if not best.is_empty() else -1

## Whether the callsign has a shift logged in any class.
func has_played(nickname: String) -> bool:
	for t in TABLES:
		if not best_for(nickname, t).is_empty():
			return true
	return false

## Place of a session among operators: how many other operators' bests beat it.
func get_rank(nickname: String, session: Dictionary, difficulty: String) -> int:
	var me := nickname.to_lower().strip_edges()
	var above := 0
	for entry in best_per_operator(difficulty):
		if String(entry["nickname"]).to_lower().strip_edges() != me and better(entry, session):
			above += 1
	return above + 1

## The best entry of the operator in `place` (1 = top) among everyone but
## `nickname`: who's just above them on the board. {} if there's nobody.
func operator_at(nickname: String, place: int, difficulty: String) -> Dictionary:
	var me := nickname.to_lower().strip_edges()
	var others := best_per_operator(difficulty).filter(
		func(e): return String(e["nickname"]).to_lower().strip_edges() != me)
	return others[place - 1] if place >= 1 and place <= others.size() else {}

## Operators on the board in a class, counting this one.
func operator_count(nickname: String, difficulty: String) -> int:
	var me := nickname.to_lower().strip_edges()
	var board := best_per_operator(difficulty)
	var listed := board.any(func(e): return String(e["nickname"]).to_lower().strip_edges() == me)
	return board.size() if listed else board.size() + 1
