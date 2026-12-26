class_name GameState
extends RefCounted

## Trains each player starts with, by player count. Fewer players need more trains to use the board;
## with 5 players 30 claims about 47 of the 65 routes, with 2 players 40 claims about 27.
const TRAINS_BY_PLAYERS := {2: 48, 3: 40, 4: 36, 5: 32}
const WILD := "wild"
const END_TRAINS := 2
const MAX_TURNS := 250
const TICKET_COLOR_COUNT := 8  # size of MapView.TICKET_COLORS
const OPENING_TOP_PAIRS := 10  # "Best pair" deals one of this many best-scoring pairs
const OPENING_EDGE_WEIGHT := 0.6  # how much being out by the edge of the board counts against a pair

var board_id: String
var board: Dictionary
var players: Array = []  # each: {name, hand:{color:int}, trains, tickets:[], score}
var current := 0
var claimed := {}  # route index -> player index
var train_deck: Array = []
var discard: Array = []
var face_up: Array = []
var ticket_deck: Array = []
var pending_tickets: Array = []  # tickets offered to the current player
var opening_shared_trains := -1  # -1 for the ordinary offer, otherwise the overlap of the first two tickets
var min_keep := 0
var phase := "setup"  # setup -> play -> over
var draws_this_turn := 0
var end_remaining := -1
var turn_count := 0
var rng := RandomNumberGenerator.new()
var _routes_at := {}  # stop -> indices of the routes that end there, for path finding


func _init(player_names: Array, seed_value: int = 0, best_opening: bool = false, map_id: String = MapData.NYC) -> void:
	board_id = map_id
	board = MapData.BOARDS[board_id]
	for i in board.routes.size():
		for stop in [board.routes[i].a, board.routes[i].b]:
			if not _routes_at.has(stop):
				_routes_at[stop] = []
			_routes_at[stop].append(i)
	rng.seed = seed_value
	var trains := starting_trains(player_names.size())
	for n in player_names:
		players.append({"name": n, "hand": {}, "trains": trains, "tickets": [], "score": 0})
	_build_deck()
	var opening_paths: Array[Dictionary] = []
	var max_ticket_cost: int = board.get("max_ticket_cost", 14)
	for t in board.tickets:
		var path := plan_path(-1, t[0], t[1])
		var cost: int = path.cost
		if cost >= 6 and cost <= max_ticket_cost:
			ticket_deck.append({"a": t[0], "b": t[1], "points": cost + 2})
			if best_opening:
				var stops := {}
				for route_index in path.routes:
					var route: Dictionary = board.routes[route_index]
					stops[route.a] = true
					stops[route.b] = true
				path.stops = stops.keys()
				opening_paths.append(path)
	var opening: Array = []
	if opening_paths.size() >= 3:
		opening = _best_opening_offer(opening_paths)
		for ticket in opening:
			ticket_deck.erase(ticket)
	_shuffle(ticket_deck)
	ticket_deck.append_array(opening)
	for p in players:
		for i in 4:
			_add_card(p, _draw_from_deck())
	for i in 5:
		face_up.append(_draw_from_deck())
	_offer_tickets(3, 2)


func starting_trains(player_count: int) -> int:
	return board.get("starting_trains", TRAINS_BY_PLAYERS)[player_count]


## Everything needed to pick the game up again, as plain data (see SavedGame).
func to_dict() -> Dictionary:
	return {
		"board_id": board_id, "players": players.duplicate(true), "current": current, "claimed": claimed.duplicate(),
		"train_deck": train_deck.duplicate(), "discard": discard.duplicate(), "face_up": face_up.duplicate(),
		"ticket_deck": ticket_deck.duplicate(true), "pending_tickets": pending_tickets.duplicate(true),
		"min_keep": min_keep, "opening_shared_trains": opening_shared_trains,
		"phase": phase, "draws_this_turn": draws_this_turn, "end_remaining": end_remaining,
		"turn_count": turn_count, "rng_seed": rng.seed, "rng_state": rng.state,
	}


## The game saved by to_dict, or null if the data doesn't look right.
static func from_dict(d: Dictionary) -> GameState:
	for key in ["players", "current", "claimed", "train_deck", "discard", "face_up", "ticket_deck", "pending_tickets", "min_keep", "phase", "draws_this_turn", "end_remaining", "turn_count", "rng_seed", "rng_state"]:
		if not d.has(key):
			return null
	var names: Array = []
	for p in d.players:
		if typeof(p) != TYPE_DICTIONARY or not TRAINS_BY_PLAYERS.has(d.players.size()):
			return null
		names.append(p.name)
	var map_id = d.get("board_id", MapData.NYC)
	if not MapData.BOARDS.has(map_id):
		return null
	var g := GameState.new(names, 0, false, map_id)
	g.players = d.players
	g.current = d.current
	g.claimed = d.claimed
	g.train_deck = d.train_deck
	g.discard = d.discard
	g.face_up = d.face_up
	g.ticket_deck = d.ticket_deck
	g.pending_tickets = d.pending_tickets
	g.opening_shared_trains = int(d.get("opening_shared_trains", -1))
	g.min_keep = d.min_keep
	g.phase = d.phase
	g.draws_this_turn = d.draws_this_turn
	g.end_remaining = d.end_remaining
	g.turn_count = d.turn_count
	g.rng.seed = d.rng_seed
	g.rng.state = d.rng_state
	return g


func _build_deck() -> void:
	for c in MapData.colors_of(board):
		for i in 12:
			train_deck.append(c)
	for i in 14:
		train_deck.append(WILD)
	_shuffle(train_deck)


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _draw_from_deck() -> String:
	if train_deck.is_empty() and not discard.is_empty():
		train_deck = discard
		discard = []
		_shuffle(train_deck)
	return train_deck.pop_back() if not train_deck.is_empty() else ""


func _add_card(p: Dictionary, color: String) -> void:
	if color == "":
		return
	p.hand[color] = p.hand.get(color, 0) + 1


func hand_size(player_index: int) -> int:
	var n := 0
	for c in players[player_index].hand:
		n += players[player_index].hand[c]
	return n


func _can_act() -> bool:
	return phase == "play" and pending_tickets.is_empty()


# ---- Card drawing ----

func draw_face_down() -> String:
	if not _can_act():
		return "not allowed now"
	var c := _draw_from_deck()
	if c == "":
		return "deck is empty"
	_add_card(players[current], c)
	_finish_draw(1)
	return ""


func draw_face_up(index: int) -> String:
	if not _can_act():
		return "not allowed now"
	if index < 0 or index >= face_up.size() or face_up[index] == "":
		return "no card there"
	var c: String = face_up[index]
	if c == WILD and draws_this_turn > 0:
		return "a face-up wild must be your only draw"
	_add_card(players[current], c)
	face_up[index] = _draw_from_deck()
	_fix_wilds()
	_finish_draw(2 if c == WILD else 1)
	return ""


func _finish_draw(cost: int) -> void:
	draws_this_turn += cost
	if draws_this_turn >= 2:
		_end_turn()


# Too many wilds face-up: throw the row away and redeal it.
func _fix_wilds() -> void:
	for attempt in 5:
		if face_up.count(WILD) < 3:
			return
		discard.append_array(face_up.filter(func(c): return c != ""))
		for i in face_up.size():
			face_up[i] = _draw_from_deck()


# ---- Tickets ----

# Scores every pair of tickets that share track: the more of their trains they share and the nearer the
# middle of the board they run, the better. Deals one of the best few, plus a third ticket at random.
func _best_opening_offer(paths: Array[Dictionary]) -> Array:
	var area := Rect2(board.cities.values()[0], Vector2.ZERO)
	for spot: Vector2 in board.cities.values():
		area = area.expand(spot)
	var pairs: Array = []
	for i in paths.size():
		for j in range(i + 1, paths.size()):
			var shared := 0
			var stops := {}
			for stop in paths[i].stops:
				stops[stop] = true
			for route_index in paths[i].routes:
				if route_index in paths[j].routes:
					shared += board.routes[route_index].length
			if shared == 0:
				continue
			for stop in paths[j].stops:
				stops[stop] = true
			var score: float = float(shared) / (paths[i].cost + paths[j].cost) - OPENING_EDGE_WEIGHT * _edge_distance(stops.keys(), area)
			pairs.append({"first": i, "second": j, "shared": shared, "score": score})
	if pairs.is_empty():
		return []
	pairs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x.score != y.score:
			return x.score > y.score
		return x.first < y.first if x.first != y.first else x.second < y.second)
	var pick: Dictionary = pairs[rng.randi_range(0, mini(OPENING_TOP_PAIRS, pairs.size()) - 1)]
	opening_shared_trains = pick.shared
	var rest := range(paths.size())
	rest.erase(pick.first)
	rest.erase(pick.second)
	var third: int = rest[rng.randi_range(0, rest.size() - 1)]
	# _offer_tickets pops from the end, so deal the recommended pair first.
	return [ticket_deck[third], ticket_deck[pick.second], ticket_deck[pick.first]]


# How far out the stops are on average: 0 in the middle of the board, 1 in a corner.
func _edge_distance(stops: Array, area: Rect2) -> float:
	var total := 0.0
	for stop in stops:
		total += ((board.cities[stop] - area.get_center()) / (area.size / 2.0)).length() / sqrt(2.0)
	return total / stops.size()


func _offer_tickets(count: int, keep: int) -> void:
	pending_tickets = []
	for i in mini(count, ticket_deck.size()):
		pending_tickets.append(ticket_deck.pop_back())
	_assign_ticket_colors()
	min_keep = mini(keep, pending_tickets.size())


# Each offered ticket gets a color index ("ci") that sticks to it from the offer dialog through
# the chip row and the map, so unticking one never recolors the others. Prefers colors the
# player doesn't already hold on a kept ticket.
func _assign_ticket_colors() -> void:
	var used := {}
	for t in players[current].tickets:
		used[t.get("ci", -1)] = true
	var free: Array = []
	for c in TICKET_COLOR_COUNT:
		if not used.has(c):
			free.append(c)
	for c in TICKET_COLOR_COUNT:
		if used.has(c):
			free.append(c)  # palette exhausted: reuse
	for i in pending_tickets.size():
		pending_tickets[i]["ci"] = free[i % free.size()]


func draw_tickets() -> String:
	if not _can_act():
		return "not allowed now"
	if draws_this_turn > 0:
		return "you already drew a card"
	if ticket_deck.is_empty():
		return "no tickets left"
	_offer_tickets(3, 1)
	return ""


func keep_tickets(indices: Array) -> String:
	if pending_tickets.is_empty():
		return "no tickets offered"
	if indices.size() < min_keep:
		return "keep at least %d" % min_keep
	for i in pending_tickets.size():
		if indices.has(i):
			players[current].tickets.append(pending_tickets[i])
		else:
			ticket_deck.push_front(pending_tickets[i])  # back of the deck
	pending_tickets = []
	opening_shared_trains = -1
	if phase == "setup":
		current += 1
		if current >= players.size():
			current = 0
			phase = "play"
		else:
			_offer_tickets(3, 2)
	else:
		_end_turn()
	return ""


# ---- Claiming routes ----

# Colors the current player could claim this route with, most plentiful first.
func claim_options(route_index: int) -> Array:
	var out := []
	var r: Dictionary = board.routes[route_index]
	var colors: Array = MapData.colors_of(board) if r.color == "gray" else [r.color]
	for c in colors:
		if can_claim(route_index, c) == "":
			out.append(c)
	out.sort_custom(func(a, b): return players[current].hand.get(a, 0) > players[current].hand.get(b, 0))
	return out


# Returns "" if the route can be claimed with `color`, otherwise a reason.
func can_claim(route_index: int, color: String) -> String:
	if not _can_act():
		return "not allowed now"
	var r: Dictionary = board.routes[route_index]
	var p: Dictionary = players[current]
	if claimed.has(route_index):
		return "already claimed"
	if draws_this_turn > 0:
		return "you already drew a card"
	if p.trains < r.length:
		return "not enough trains"
	if r.color != "gray" and color != r.color:
		return "wrong color"
	if p.hand.get(color, 0) + p.hand.get(WILD, 0) < r.length:
		return "not enough %s cards" % (r.color if r.color != "gray" else "matching")
	return ""


# How many wild cards claiming this route with `color` would spend (colored cards are used first).
func wilds_needed(route_index: int, color: String) -> int:
	var r: Dictionary = board.routes[route_index]
	return r.length - mini(players[current].hand.get(color, 0), r.length)


func claim_route(route_index: int, color: String) -> String:
	var err := can_claim(route_index, color)
	if err != "":
		return err
	var r: Dictionary = board.routes[route_index]
	var p: Dictionary = players[current]
	var from_color := mini(p.hand.get(color, 0), r.length)
	p.hand[color] = p.hand.get(color, 0) - from_color
	p.hand[WILD] = p.hand.get(WILD, 0) - (r.length - from_color)
	for i in from_color:
		discard.append(color)
	for i in r.length - from_color:
		discard.append(WILD)
	p.trains -= r.length
	p.score += MapData.ROUTE_POINTS[r.length]
	claimed[route_index] = current
	_end_turn()
	return ""


# ---- Turn flow ----

func pass_turn() -> void:
	if phase == "play" and pending_tickets.is_empty():
		_end_turn()


func _end_turn() -> void:
	draws_this_turn = 0
	turn_count += 1
	if end_remaining > 0:
		end_remaining -= 1
		if end_remaining == 0:
			phase = "over"
			return
	elif end_remaining == -1 and players[current].trains <= END_TRAINS:
		end_remaining = players.size()
	if turn_count >= MAX_TURNS:
		phase = "over"
		return
	current = (current + 1) % players.size()


# ---- Network queries ----

func routes_of(player_index: int) -> Array:
	var out := []
	for idx in claimed:
		if claimed[idx] == player_index:
			out.append(board.routes[idx])
	return out


func is_connected_by(player_index: int, a: String, b: String) -> bool:
	var adj := {}
	for r in routes_of(player_index):
		adj[r.a] = adj.get(r.a, []) + [r.b]
		adj[r.b] = adj.get(r.b, []) + [r.a]
	var seen := {a: true}
	var stack := [a]
	while not stack.is_empty():
		var c = stack.pop_back()
		if c == b:
			return true
		for n in adj.get(c, []):
			if not seen.has(n):
				seen[n] = true
				stack.append(n)
	return false


# Cheapest way for a player to link a and b. Their own routes are free and
# routes owned by others are blocked. Returns {cost, routes} where routes are
# the still-unclaimed route indices needed; cost is -1 if unreachable.
func plan_path(player_index: int, a: String, b: String) -> Dictionary:
	return _find_path(player_index, [a], [b])


# Find the cheapest connection between any of the start and destination stops.
func _find_path(player_index: int, starts: Array, destinations: Array) -> Dictionary:
	var dist := {}
	var prev := {}
	var done := {}
	for c in board.cities:
		dist[c] = INF
	for city in starts:
		dist[city] = 0.0
	var destination := ""
	while true:
		var u := ""
		var best := INF
		for c in board.cities:
			if not done.has(c) and dist[c] < best:
				best = dist[c]
				u = c
		if u == "":
			break
		done[u] = true
		if u in destinations:
			destination = u
			break
		for i: int in _routes_at.get(u, []):
			var r: Dictionary = board.routes[i]
			var v := ""
			if r.a == u:
				v = r.b
			elif r.b == u:
				v = r.a
			else:
				continue
			var w := float(r.length)
			if claimed.has(i):
				if claimed[i] != player_index:
					continue
				w = 0.0
			if dist[u] + w < dist[v]:
				dist[v] = dist[u] + w
				prev[v] = i
	if destination == "":
		return {"cost": -1, "routes": []}
	var routes := []
	var city := destination
	while prev.has(city):
		var ri: int = prev[city]
		if not claimed.has(ri):
			routes.append(ri)
		var rr: Dictionary = board.routes[ri]
		city = rr.a if rr.b == city else rr.b
	return {"cost": int(dist[destination]), "routes": routes}


# A longest trail can revisit stops, but never a claimed route. Keep its route IDs
# so the score review can highlight exactly the track counted by the scoring rules.
func longest_path(player_index: int) -> int:
	return longest_trail(player_index).length


func longest_trail(player_index: int) -> Dictionary:
	var adjacent := {}
	var indices := claimed.keys()
	indices.sort()  # equal-length trails highlight the same track on every peer
	for idx in indices:
		if claimed[idx] != player_index:
			continue
		var route: Dictionary = board.routes[idx]
		for city in [route.a, route.b]:
			if not adjacent.has(city):
				adjacent[city] = []
			adjacent[city].append(idx)
	var best := {"length": 0, "routes": [], "from": "", "to": ""}
	for city in adjacent:
		_record_trail(city, city, adjacent, [], {}, 0, best)
	return best


func _record_trail(start: String, stop: String, adjacent: Dictionary, path: Array, used: Dictionary, length: int, best: Dictionary) -> void:
	if length > best.length:
		best.merge({"length": length, "routes": path.duplicate(), "from": start, "to": stop}, true)
	for idx in adjacent[stop]:
		if used.has(idx):
			continue
		var route: Dictionary = board.routes[idx]
		var next: String = route.b if route.a == stop else route.a
		path.append(idx)
		used[idx] = true
		_record_trail(start, next, adjacent, path, used, length + route.length, best)
		used.erase(idx)
		path.pop_back()


func final_scores() -> Array:
	var longest := []
	var best := 0
	for i in players.size():
		var trail := longest_trail(i)
		longest.append(trail)
		best = maxi(best, trail.length)
	var out := []
	for i in players.size():
		var tix := 0
		var done := 0
		for t in players[i].tickets:
			if is_connected_by(i, t.a, t.b):
				tix += t.points
				done += 1
			else:
				tix -= t.points
		var trail: Dictionary = longest[i]
		var bonus := 10 if best > 0 and trail.length == best else 0
		out.append({
			"player": i, "routes": players[i].score, "tickets": tix, "done": done,
			"longest": bonus, "longest_len": trail.length, "trail": trail,
			"total": players[i].score + tix + bonus,
		})
	return out
