class_name SavedGame
extends RefCounted
## The game in progress, written after every change so it comes back if the phone drops the tab or app
## while you're away. Cleared when the game ends.

const VERSION := 1

static var path := "user://savegame.dat"  # tests point this somewhere disposable


static func save(g: GameState, extra: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_var({"version": VERSION, "game": g.to_dict(), "extra": extra})
	f.close()


## {"game": GameState, "extra": Dictionary}, or {} when there is no usable save.
static func load_game() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data = f.get_var(false)  # false: never decode objects from the file
	f.close()
	if typeof(data) != TYPE_DICTIONARY or data.get("version") != VERSION or typeof(data.get("game")) != TYPE_DICTIONARY:
		clear()
		return {}
	var g := GameState.from_dict(data.game)
	if g == null or g.phase == "over":
		clear()
		return {}
	return {"game": g, "extra": data.get("extra", {})}


static func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
