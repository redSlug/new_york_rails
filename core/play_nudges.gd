class_name PlayNudges
extends RefCounted
## When and how to nudge the player to take a break, going by how long they have played today (since midnight).
## It starts gently, with a short note at the top of the screen that fades on its own. From an hour on it is a break
## screen, and its "Keep playing" button waits a little longer each time. Nothing ever ends the game or loses progress:
## the game is saved, and "Take a break" only leaves the way Quit does.

const QUIET := "quiet"  # a short note at the top of the screen; play carries on
const BREAK := "break"  # the break screen: "Take a break" or, after a short wait, "Keep playing"

## [minutes played today, kind, seconds that "Keep playing" stays greyed out]
const STEPS := [
	[20, QUIET, 0],
	[40, QUIET, 0],
	[55, QUIET, 0],
	[60, BREAK, 0],
	[75, BREAK, 5],
	[90, BREAK, 10],
]
const REPEAT_MINUTES := 15  # past the last step, another break screen every 15 more minutes
const WAIT_STEP := 5  # each repeat makes "Keep playing" wait this much longer...
const MAX_WAIT := 20  # ...up to this

## The nudge at position `i`: {"at": seconds played today, "kind": QUIET or BREAK, "wait": seconds}. Past STEPS it repeats.
static func mark(i: int) -> Dictionary:
	if i < STEPS.size():
		return {"at": STEPS[i][0] * 60, "kind": STEPS[i][1], "wait": STEPS[i][2]}
	var last: Array = STEPS[-1]
	var k := i - STEPS.size() + 1
	return {"at": (last[0] + k * REPEAT_MINUTES) * 60, "kind": BREAK, "wait": mini(last[2] + k * WAIT_STEP, MAX_WAIT)}


## The nudge to show now, given today's play and the latest nudge already shown today (both in seconds), or {} if none.
## When several have been passed (the app was closed for a while), only the latest one is shown.
static func due(total: int, shown: int) -> Dictionary:
	var found := {}
	var i := 0
	while true:
		var m := mark(i)
		if m.at > total:
			break
		if m.at > shown:
			found = m
		i += 1
	return found


## The short note for a quiet nudge.
static func quiet_text(nudge: Dictionary) -> String:
	var minutes: int = nudge.at / 60
	if minutes >= 50:
		return "Almost an hour of play today. This could be a nice last game."
	if minutes >= 30:
		return "%d minutes of play today. Maybe grab a glass of water?" % minutes
	return "%d minutes of play today. A good moment to stretch." % minutes


## "an hour", "an hour and 15 minutes", "2 hours", "2 hours and 30 minutes".
static func say_time(seconds: int) -> String:
	var hours := seconds / 3600
	var minutes := (seconds % 3600) / 60
	var h := "an hour" if hours == 1 else "%d hours" % hours
	if hours == 0:
		return "%d minutes" % minutes
	return h if minutes == 0 else "%s and %d minutes" % [h, minutes]


## The break screen's heading.
static func break_title(nudge: Dictionary) -> String:
	return "You've played for %s today" % say_time(nudge.at)


## The break screen's message, a little firmer each time.
static func break_text(nudge: Dictionary) -> String:
	if nudge.at <= 60 * 60:
		return "That's a good stretch. How about a break? Your game is saved, so it will be right here when you come back."
	if nudge.at < 90 * 60:
		return "Still going! A short break away from the screen will feel good. Your game will wait for you."
	return "That's a lot of screen time for one day. Your game is saved, so nothing is lost if you stop now. Come back to it tomorrow?"


## Kept in the screen-time file (HighScore.path).
## Seconds of play at the latest nudge shown today, so reopening the app doesn't repeat one. 0 on a new day.
static func shown_today() -> int:
	var cfg := ConfigFile.new()
	cfg.load(HighScore.path)
	if str(cfg.get_value("nudges", "day", "")) != Time.get_date_string_from_system():
		return 0
	return int(cfg.get_value("nudges", "shown", 0))


static func set_shown(seconds: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(HighScore.path)  # keep everything else in the file
	cfg.set_value("nudges", "day", Time.get_date_string_from_system())
	cfg.set_value("nudges", "shown", seconds)
	cfg.save(HighScore.path)
