class_name HighScore
extends RefCounted
## The human player's top finishes, kept in Godot's per-user data folder so they survive restarts.

const MAX_ENTRIES := 10  # per group: the finishes against the same number of bots
const DAY := 86400
const LOG_DAYS := 30
const LOG_SLOT := 900  # play in the same quarter hour shares one log entry; midnight always falls between two slots
const ROUTE_EFFECTS := ["off", "confetti", "sparks", "pulse"]
const WIN_EFFECTS := ["off", "random", "pride_confetti", "confetti", "fireworks", "parade"]  # "random" picks one of ten each game

static var path := "user://highscore.cfg"  # tests point this somewhere disposable


## Best first: [{"name": String, "score": int, "bots": int, "opponents": Array of bot names, "date": String}, ...]. Empty until a game has been finished.
static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(path)  # a missing file just leaves it empty
	return cfg


## Selected celebration style when claiming a route ("off", "confetti", "sparks", "pulse").
static func route_celebration() -> String:
	var val: String = str(_load().get_value("settings", "route_celebration", "confetti"))
	return val if ROUTE_EFFECTS.has(val) else "confetti"


## The start screen's look: "dark" (the original) or "light".
static func look() -> String:
	var val := str(_load().get_value("settings", "look", "dark"))
	return val if val in ["dark", "light"] else "dark"


static func set_look(val: String) -> void:
	var cfg := _load()
	cfg.set_value("settings", "look", val if val in ["dark", "light"] else "dark")
	cfg.save(path)


## How claimed routes are drawn: an index into ClaimArt.STYLES ("Big cars" by default).
static func train_style() -> int:
	var val := int(_load().get_value("settings", "train_style", 0))
	return val if val >= 0 and val < ClaimArt.STYLES.size() else 0


static func set_train_style(style: int) -> void:
	var cfg := _load()
	cfg.set_value("settings", "train_style", style if style >= 0 and style < ClaimArt.STYLES.size() else 0)
	cfg.save(path)


static func set_route_celebration(style: String) -> void:
	var cfg := _load()
	cfg.set_value("settings", "route_celebration", style if ROUTE_EFFECTS.has(style) else "confetti")
	cfg.save(path)


## Whether a won game is celebrated: "off", or "random" (one of ten celebrations each time).
## "confetti", "fireworks" and "parade" are older saved choices and also mean on.
static func win_celebration() -> String:
	var val: String = str(_load().get_value("settings", "win_celebration", "pride_confetti"))
	return val if WIN_EFFECTS.has(val) else "pride_confetti"


static func set_win_celebration(style: String) -> void:
	var cfg := _load()
	cfg.set_value("settings", "win_celebration", style if WIN_EFFECTS.has(style) else "pride_confetti")
	cfg.save(path)


## The game-over fact shown last (an index into NycFacts.FACTS), so the next game shows a different one. -1 if none yet.
static func last_fact() -> int:
	return int(_load().get_value("facts", "last", -1))


static func save_last_fact(index: int) -> void:
	var cfg := _load()
	cfg.set_value("facts", "last", index)
	cfg.save(path)


## One-time hints: true once the tip called `id` has been shown.
static func seen_tip(id: String) -> bool:
	return bool(_load().get_value("tips", id, false))


static func mark_tip(id: String) -> void:
	var cfg := _load()
	cfg.set_value("tips", id, true)
	cfg.save(path)


## The name the player last used, so the start screen can prefill it.
static func saved_name() -> String:
	return _load().get_value("player", "name", "")


static func save_name(name: String) -> void:
	var cfg := _load()
	cfg.set_value("player", "name", name)
	cfg.save(path)


static func saved_bots() -> int:
	var count = _load().get_value("player", "bots", 1)
	return count if count is int else 1


static func save_bots(count: int) -> void:
	var cfg := _load()
	cfg.set_value("player", "bots", count)
	cfg.save(path)


## The board and color last picked on the setup screen, so they're still picked after the game is closed.
static func saved_board() -> String:
	var id = _load().get_value("player", "board", MapData.NYC)
	return id if id is String and MapData.BOARDS.has(id) else MapData.NYC


static func save_board(board_id: String) -> void:
	var cfg := _load()
	cfg.set_value("player", "board", board_id)
	cfg.save(path)


static func saved_color() -> int:
	var color = _load().get_value("player", "color", 0)
	return color if color is int else 0


static func save_color(color: int) -> void:
	var cfg := _load()
	cfg.set_value("player", "color", color)
	cfg.save(path)


## The bot level picked on the setup screen (one of Bot.LEVELS); the original bots until one is picked.
static func saved_bot_level() -> String:
	var level = _load().get_value("player", "bot_level", Bot.REGULAR)
	return level if level in Bot.LEVELS else Bot.REGULAR


static func save_bot_level(level: String) -> void:
	var cfg := _load()
	cfg.set_value("player", "bot_level", level)
	cfg.save(path)


## Each bot's level, in seat order, as picked on the setup screen (tap a bot to change it). Before any bot had
## its own level, one level covered them all: that one comes back as the first bot's, and the rest follow it.
static func saved_bot_levels() -> Array:
	var levels = _load().get_value("player", "bot_levels", [])
	var out: Array = []
	if levels is Array:
		for level in levels:
			if level in Bot.LEVELS:
				out.append(level)
	if out.is_empty():
		out.append(saved_bot_level())
	return out


static func save_bot_levels(levels: Array) -> void:
	var cfg := _load()
	cfg.set_value("player", "bot_levels", levels)
	cfg.save(path)


static func _entries_key(board_id: String) -> String:
	return "entries" if board_id == MapData.NYC else "entries_" + board_id


## Every kept finish for this board, best score first. With `bots` > 0, filter by opponent count.
static func top(bots: int = 0, board_id: String = MapData.NYC) -> Array:
	var cfg := _load()
	var key := _entries_key(board_id)
	if cfg.has_section_key("board", key):
		var all: Array = cfg.get_value("board", key)
		return all if bots <= 0 else all.filter(func(e): return e.bots == bots)
	if board_id == MapData.NYC and cfg.has_section_key("best", "score"):  # the single record saved before there was a leaderboard
		return [{"name": "", "score": cfg.get_value("best", "score"), "bots": cfg.get_value("best", "bots", 0), "date": ""}]
	return []


## Seconds spent in all games, finished or not.
static func total_seconds() -> int:
	return _load().get_value("stats", "seconds", 0)


## Empties the selected board's leaderboard. The name and the time-played totals stay.
static func clear_board(board_id: String = MapData.NYC) -> void:
	var cfg := _load()
	cfg.set_value("board", _entries_key(board_id), [])
	if board_id == MapData.NYC and cfg.has_section("best"):  # the single record from before there was a leaderboard
		cfg.erase_section("best")
	cfg.save(path)


## Seconds played in the last `days` days (at most LOG_DAYS): finished games and games left unfinished.
static func played_within(days: int, now: int = 0) -> int:
	var when := now if now > 0 else int(Time.get_unix_time_from_system())
	var total := 0
	for entry in _load().get_value("stats", "log", []):
		if entry[0] > when - days * DAY:
			total += entry[1]
	return total


## Seconds played since midnight, in the device's current time zone.
static func played_today(now: int = 0) -> int:
	var when := now if now > 0 else int(Time.get_unix_time_from_system())
	var offset: int = Time.get_time_zone_from_system().bias * 60  # minutes east of UTC, in seconds
	var midnight := when - (when + offset) % DAY
	var total := 0
	for entry in _load().get_value("stats", "log", []):
		if entry[0] >= midnight:
			total += entry[1]
	return total


## "1h 05m", "7m 30s", "45s".
static func format_time(seconds: int) -> String:
	if seconds >= 3600:
		return "%dh %02dm" % [seconds / 3600, (seconds % 3600) / 60]
	if seconds >= 60:
		return "%dm %02ds" % [seconds / 60, seconds % 60]
	return "%ds" % seconds


## {"score", "bots", "date"} of the best finish, or an empty dictionary.
static func best(board_id: String = MapData.NYC) -> Dictionary:
	var board := top(0, board_id)
	return {} if board.is_empty() else board[0]


## Adds `seconds` of play to the screen-time totals. Called every few seconds of play, so time lands on the day it was played.
static func log_time(seconds: int, now: int = 0) -> void:
	if seconds <= 0:
		return
	var cfg := _load()  # keep the saved name and board
	cfg.set_value("stats", "seconds", total_seconds() + seconds)
	var when := now if now > 0 else int(Time.get_unix_time_from_system())
	var log: Array = cfg.get_value("stats", "log", [])  # [unix time, seconds] per quarter hour of play, kept for LOG_DAYS
	log = log.filter(func(entry): return entry[0] > when - LOG_DAYS * DAY)
	if not log.is_empty() and int(log[-1][0]) / LOG_SLOT == when / LOG_SLOT:
		log[-1] = [when, log[-1][1] + seconds]
	else:
		log.append([when, seconds])
	cfg.set_value("stats", "log", log)
	cfg.save(path)


## Records a finished game. Returns its place among the finishes against the same number of bots (1 = new record),
## (`seconds` is only shown there: screen time is logged while playing, by log_time), or 0 if it didn't make that group's top 10. A tie ranks below the earlier finish with the same score.
static func submit(score: int, bots: int, name: String = "", opponents: Array = [], seconds: int = 0, board_id: String = MapData.NYC) -> int:
	var cfg := _load()  # keep the saved name and screen time
	var all := top(0, board_id)
	var group := top(bots, board_id)
	var rank := group.size() + 1
	for i in group.size():
		if score > group[i].score:
			rank = i + 1
			break
	if rank > MAX_ENTRIES:
		return 0
	var entry := {"name": name, "score": score, "bots": bots, "opponents": opponents, "seconds": seconds, "date": Time.get_date_string_from_system()}
	var at := all.size()  # insert before the first entry of this group that it beats, else after the last entry that beats or ties it
	for i in all.size():
		if score > all[i].score:
			at = i
			break
	all.insert(at, entry)
	var kept: Array = []
	var seen := {}  # entries per group
	for e in all:
		seen[e.bots] = seen.get(e.bots, 0) + 1
		if seen[e.bots] <= MAX_ENTRIES:
			kept.append(e)
	cfg.set_value("board", _entries_key(board_id), kept)
	cfg.save(path)
	return rank
