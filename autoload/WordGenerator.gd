extends Node
## Ported from morse_game/src/core/word_generator.py — network/IT themed words.

var easy_words: Array[String] = [
	"WIFI", "LAN", "WAN", "VPN", "DNS", "FTP", "HTTP", "TCP",
	"UDP", "IP", "MAC", "PING", "PORT", "HOST", "NODE", "LINK",
	"DATA", "PACK", "BYTE", "BITS", "MODE", "SYNC", "AUTH",
	"KEY", "API", "WEB", "MAIL", "CHAT", "CALL", "SAFE", "LOCK",
	"PASS", "USER", "ROOT", "LOAD", "FAST", "SLOW", "HIGH",
	"LOW", "LOSS", "FAIL", "CACHE",
	"DISK", "SIZE", "FREE", "USED", "HELP", "INFO", "NOTE",
	"WARN", "OK", "YES", "NO", "NEW", "OLD", "HOT", "ON", "OFF",
	"HUB", "FIRE", "WALL", "GATE", "WIRE",
	"CHIP", "CARD", "SLOT", "RACK", "CASE", "FAN", "LED",
	"SSH", "TEL", "RDP", "VNC", "LIVE", "REAL", "TIME",
	"WORD", "SIGN", "OUT", "EXIT",
	"TEAM", "WORK",
	"AI", "ML", "AR", "VR", "UX", "UI", "QA", "CI",
	"CD", "DEV", "OPS", "IT", "HR", "CEO", "CTO", "CFO",
	"FAQ", "STOP", "RUN", "END", "QUIT",
]

var hard_words: Array[String] = [
	"HTTPS", "SMTP", "POP3", "IMAP", "SOAP", "JSON",
	"CODE", "TEST", "DEMO", "SWITCH", "BRIDGE", "MODEM",
	"RADIO", "FIBER", "COPPER", "MOUSE", "SCREEN", "TOUCH",
	"DOCKER", "KUBE", "NODE", "POD", "SCALE",
	"BALANCE", "HEALTH", "CHECK", "MONITOR", "TRACE",
	"DEBUG", "BUILD", "DEPLOY", "PUSH", "PULL", "MERGE",
	"BRANCH", "TAG", "RELEASE", "PATCH", "UPDATE",
	"UPGRADE", "MIGRATE",
	"SPEED", "LATENCY", "DELAY", "JITTER", "RETRY", "BACKUP",
	"RESTORE", "MEMORY", "SPACE", "TOTAL",
	"SIGNAL", "WAVE", "SATELLITE",
	"TOKEN", "HASH", "CERT", "CLOUD", "EDGE", "CORE", "BACK",
	"FRONT", "ACCESS", "REMOVE", "CREATE", "DELETE", "MODIFY",
	"SERVER", "CLIENT", "SYSTEM", "NETWORK",
	"SCRIPT", "CONFIG", "STATUS", "ACTIVE", "PASSIVE",
	"STATIC", "DYNAMIC", "PUBLIC", "PRIVATE", "VIRTUAL",
	"DIGITAL", "ANALOG", "BINARY", "DECIMAL",
	"FORMAT", "ENCRYPT", "DECRYPT", "COMPRESS",
	"EXPAND", "IMPORT", "EXPORT", "STREAM", "DOWNLOAD",
	"UPLOAD", "ONLINE", "OFFLINE", "REMOTE", "LOCAL",
	"GLOBAL", "REGION", "ZONE", "CLUSTER", "WORKER",
	"MASTER", "SLAVE", "PRIMARY", "SECOND",
]

var used_words: Array[String] = []
var difficulty := "easy"

## NOVICE moves up as it goes well: at level 1 about half the words have 5
## letters, at level 2 about half have 6 (GameController decides the level).
var novice_level := 0
var novice_longer: Array = [[], [], []]   # per level: the longer words it adds
const LONGER_CHANCE := 0.5

func _ready() -> void:
	var all_words := easy_words + hard_words
	novice_longer[1] = all_words.filter(func(w): return w.length() == 5)
	novice_longer[2] = all_words.filter(func(w): return w.length() == 6)
	easy_words = easy_words.filter(func(w): return w.length() <= 4)
	hard_words = hard_words.filter(func(w): return w.length() <= 6)

func set_difficulty(new_difficulty: String) -> void:
	if new_difficulty in ["easy", "hard"]:
		difficulty = new_difficulty
		used_words.clear()

func get_random_word() -> String:
	var word_list: Array = easy_words if difficulty == "easy" else hard_words
	if difficulty == "easy" and novice_level > 0 and randf() < LONGER_CHANCE:
		word_list = novice_longer[novice_level]
	var available := word_list.filter(func(w): return not used_words.has(w))

	if available.is_empty():
		used_words.clear()
		available = word_list.duplicate()

	var word: String = available[randi() % available.size()]
	used_words.append(word)

	if used_words.size() > 20:
		used_words = used_words.slice(used_words.size() - 10)

	return word

func reset() -> void:
	used_words.clear()
	novice_level = 0

# ---------------------------------------------------------------- TELEGRAMS mode
## Historic messages (Radio.HISTORIC_TRAFFIC) keyed word by word, in order.

var telegram: Array = []                 # [year, source, text] being keyed
var telegram_words: PackedStringArray = []
var telegram_index := -1                  # word being keyed
var _telegrams_used: Array = []

func start_telegrams() -> void:
	_telegrams_used.clear()
	_pick_telegram()

## Not repeated within a shift; three times in four one the operator
## hasn't collected yet (HighScores archive), while there are any.
const UNCOLLECTED_CHANCE := 0.75

func _pick_telegram() -> void:
	var pool: Array = Radio.HISTORIC_TRAFFIC.filter(func(m): return not _telegrams_used.has(m))
	if pool.is_empty():
		_telegrams_used.clear()
		pool = Radio.HISTORIC_TRAFFIC.duplicate()
	var have := HighScores.archive_of(GameState.nickname)
	var fresh := pool.filter(func(m): return not have.has(HighScores.telegram_id(m)))
	telegram = fresh.pick_random() if not fresh.is_empty() and randf() < UNCOLLECTED_CHANCE else pool.pick_random()
	_telegrams_used.append(telegram)
	telegram_words = String(telegram[2]).split(" ", false)
	telegram_index = -1

## True once the last word of the current telegram has been dealt with.
func telegram_finished() -> bool:
	return telegram_index >= telegram_words.size() - 1

## The next word, starting a new telegram after the last one's done.
func next_telegram_word() -> String:
	if telegram_finished():
		_pick_telegram()
	telegram_index += 1
	return telegram_words[telegram_index]
