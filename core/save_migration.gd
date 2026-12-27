class_name SaveMigration
extends RefCounted
## Brings a game saved by an older build up to the current maps, so an update never breaks a game in progress.
##
## Saves before version 2 kept claimed routes only as numbers in the board's route list. Changing a board's
## neighborhoods renumbers its routes, so those numbers are read against the board as it was then, and every
## claim is matched to today's route by its two ends. Version 2 saves also keep the ends of each claim.
## A game that can't be matched up safely (a claimed route or a ticket's neighborhood is gone) isn't resumed.

## Neighborhoods that were renamed: old name -> new name.
const RENAMED_CITIES := {
	"Brooklyn Heights": "BK Heights",
	# Critter Trails became Bird Sanctuary (Dec 26, 2026).
	"Sprout Village": "Robin",
	"Puddle Port": "Pelican",
	"Driftwood Dock": "Heron",
	"Shellshore": "Puffin",
	"Mossy Hollow": "Wren",
	"Berry Patch": "Cardinal",
	"Fern Gully": "Kiwi",
	"Pebble Pass": "Falcon",
	"Glowshroom Grove": "Owl",
	"Mudpaw Marsh": "Flamingo",
	"Tidepool Cove": "Sandpiper",
	"Windmill Hill": "Swallow",
	"Critter Center": "Blue Jay",
	"Honeycomb Woods": "Hummingbird",
	"Frostfang Peak": "Ptarmigan",
	"Thunder Meadow": "Eagle",
	"Whisker Ruins": "Magpie",
	"Coral Reef": "Albatross",
	"Snowdrift Den": "Penguin",
	"Crystal Cave": "Kingfisher",
	"Sandclaw Dunes": "Roadrunner",
	"Aurora Lookout": "Swan",
	"Ember Crater": "Oriole",
	"Cinder Town": "Raven",
	"Lava Springs": "Toucan",
	"Moonlit Shrine": "Nightingale",
	"Skyfeather Nest": "Condor",
	"Bubble Bay": "Mallard",
	"Dozy Meadow": "Dove",
}

# Brooklyn before PLG was added and Brooklyn Heights became BK Heights (Dec 14, 2026). Keep it exactly as it was:
# the route numbering of old saves depends on this order.
const BROOKLYN_CITIES_V1 := {
	"DUMBO": Vector2(145, 110), "Brooklyn Heights": Vector2(130, 250),
	"Downtown Brooklyn": Vector2(275, 182), "Navy Yard": Vector2(462, 148),
	"Greenpoint": Vector2(777, 65), "Williamsburg": Vector2(731, 201),
	"Bushwick": Vector2(966, 217), "Cypress Hills": Vector2(1131, 123),
	"Fort Greene": Vector2(362, 254), "Clinton Hill": Vector2(531, 228),
	"Bedford-Stuyvesant": Vector2(805, 310), "Broadway Junction": Vector2(1003, 340),
	"East New York": Vector2(1155, 392), "Gowanus": Vector2(150, 385),
	"Park Slope": Vector2(278, 371), "Prospect Heights": Vector2(459, 367),
	"Crown Heights": Vector2(649, 350), "Brownsville": Vector2(858, 444),
	"Red Hook": Vector2(76, 510), "Sunset Park": Vector2(203, 517),
	"Borough Park": Vector2(354, 526), "Kensington": Vector2(498, 511),
	"Flatbush": Vector2(628, 490), "East Flatbush": Vector2(771, 576),
	"Canarsie": Vector2(1090, 539), "Bay Ridge": Vector2(92, 674),
	"Dyker Heights": Vector2(253, 660), "Bensonhurst": Vector2(371, 713),
	"Gravesend": Vector2(480, 633), "Midwood": Vector2(619, 636),
	"Marine Park": Vector2(957, 647), "Coney Island": Vector2(489, 787),
	"Brighton Beach": Vector2(657, 777), "Sheepshead Bay": Vector2(812, 760),
	"Manhattan Beach": Vector2(1044, 774),
}


## The ends of every claimed route, [a, b, player], for the save file.
static func claimed_ends(g: GameState) -> Array:
	var out := []
	for route_index in g.claimed:
		var r: Dictionary = g.board.routes[route_index]
		out.append([r.a, r.b, g.claimed[route_index]])
	return out


## The saved game dictionary brought up to the current board, or {} if it can't be resumed safely.
static func upgrade(game: Dictionary, save_version: int) -> Dictionary:
	var board_id = game.get("board_id", MapData.NYC)
	if not MapData.BOARDS.has(board_id) or typeof(game.get("claimed")) != TYPE_DICTIONARY:
		return {}
	var board: Dictionary = MapData.BOARDS[board_id]
	var ends := []
	if save_version >= 2 and typeof(game.get("claimed_routes")) == TYPE_ARRAY:
		ends = game.claimed_routes
	else:
		var old_routes := _routes_when_saved(board_id, game)
		for route_index in game.claimed:
			if typeof(route_index) != TYPE_INT or route_index < 0 or route_index >= old_routes.size():
				return {}
			ends.append([old_routes[route_index].a, old_routes[route_index].b, game.claimed[route_index]])
	# today's route number for each pair of ends
	var by_ends := {}
	for i in board.routes.size():
		by_ends[_key(board.routes[i].a, board.routes[i].b)] = i
	var claimed := {}
	for e in ends:
		if typeof(e) != TYPE_ARRAY or e.size() != 3:
			return {}
		var key := _key(_rename(e[0]), _rename(e[1]))
		if not by_ends.has(key):
			return {}
		claimed[by_ends[key]] = e[2]
	game.claimed = claimed
	game.erase("claimed_routes")
	# tickets: follow renames; a ticket someone holds must still exist, one left in the deck can just go
	for p in game.get("players", []):
		if typeof(p) != TYPE_DICTIONARY or not _fix_tickets(p.get("tickets", []), board, false):
			return {}
	if not _fix_tickets(game.get("pending_tickets", []), board, false):
		return {}
	if not _fix_tickets(game.get("ticket_deck", []), board, true):
		return {}
	return game


## Display text that may name a renamed neighborhood (bot history), with today's names.
static func rename(city) -> Variant:
	return _rename(city)


static func _routes_when_saved(board_id: String, game: Dictionary) -> Array:
	if board_id == MapData.BROOKLYN and _mentions(game, "Brooklyn Heights"):
		return MapData._build_routes(BROOKLYN_CITIES_V1, 330.0, 46.0, 6)
	return MapData.BOARDS[board_id].routes


# Whether any ticket in the save names this neighborhood.
static func _mentions(game: Dictionary, city: String) -> bool:
	var lists: Array = [game.get("ticket_deck", []), game.get("pending_tickets", [])]
	for p in game.get("players", []):
		if typeof(p) == TYPE_DICTIONARY:
			lists.append(p.get("tickets", []))
	for list in lists:
		if typeof(list) != TYPE_ARRAY:
			continue
		for t in list:
			if typeof(t) == TYPE_DICTIONARY and (t.get("a") == city or t.get("b") == city):
				return true
	return false


static func _fix_tickets(list, board: Dictionary, drop_missing: bool) -> bool:
	if typeof(list) != TYPE_ARRAY:
		return false
	for i in range(list.size() - 1, -1, -1):
		var t = list[i]
		if typeof(t) != TYPE_DICTIONARY or not t.has("a") or not t.has("b"):
			return false
		t.a = _rename(t.a)
		t.b = _rename(t.b)
		if not board.cities.has(t.a) or not board.cities.has(t.b):
			if not drop_missing:
				return false
			list.remove_at(i)
	return true


static func _rename(city) -> Variant:
	return RENAMED_CITIES.get(city, city)


static func _key(a, b) -> String:
	return "%s|%s" % ([a, b] if str(a) < str(b) else [b, a])
