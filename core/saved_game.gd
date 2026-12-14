class_name SavedGame
extends RefCounted
## The game in progress, written after every change so it comes back if the phone drops the tab or app
## while you're away. Cleared when the game ends.
##
## A save from an older build still loads after an update: SaveMigration matches it up with today's maps.

const VERSION := 2  # 2: also keeps the two ends of each claimed route ("claimed_routes"), so maps can change

static var path := "user://savegame.dat"  # tests point this somewhere disposable
## Set when load_game found a saved game it couldn't safely continue (it was made on a map that has changed too much).
static var dropped_old_game := false


static func save(g: GameState, extra: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var game := g.to_dict()
	game["claimed_routes"] = SaveMigration.claimed_ends(g)
	f.store_var({"version": VERSION, "game": game, "extra": extra})
	f.close()


## {"game": GameState, "extra": Dictionary}, or {} when there is no usable save.
static func load_game() -> Dictionary:
	dropped_old_game = false
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data = f.get_var(false)  # false: never decode objects from the file
	f.close()
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("game")) != TYPE_DICTIONARY:
		clear()
		return {}
	var version = data.get("version")
	if typeof(version) != TYPE_INT or version < 1 or version > VERSION:  # a newer build's save: leave it alone
		return {}
	var game := SaveMigration.upgrade(data.game, version)
	if game.is_empty():
		dropped_old_game = true
		clear()
		return {}
	var g := GameState.from_dict(game)
	if g == null or g.phase == "over":
		clear()
		return {}
	var extra = data.get("extra", {})
	if typeof(extra) != TYPE_DICTIONARY:
		extra = {}
	return {"game": g, "extra": extra}


static func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
