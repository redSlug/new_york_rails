class_name Bot
extends RefCounted

## Bot levels. A bot's level is stored on its player as "level"; players without one play REGULAR,
## the original bot.
const EASY := "easy"
const REGULAR := "regular"
const MEDIUM := "medium"
const HARD := "hard"
const LEVELS := [EASY, REGULAR, MEDIUM, HARD]  # weakest to strongest
const LEVEL_NAMES := {EASY: "Easy", REGULAR: "Regular", MEDIUM: "Medium", HARD: "Hard"}

## What the last take_turn did, as data the UI can show: {"kind": "up", "color"} (took a face-up card),
## {"kind": "down"} (drew blind), {"kind": "claim", "a", "b", "points"}, {"kind": "tickets", "kept"} or {"kind": "pass"}.
static var last_event := {}


static func level_of(g: GameState, pi: int) -> String:
	var level = g.players[pi].get("level", REGULAR)
	return level if level in LEVELS else REGULAR


# Plays one action for the current player and returns a description of it.
static func take_turn(g: GameState) -> String:
	last_event = {"kind": "pass"}
	var pi: int = g.current
	match level_of(g, pi):
		EASY:
			return BotLevels.easy_turn(g, pi)
		MEDIUM:
			return BotLevels.smart_turn(g, pi, false)
		HARD:
			return BotLevels.smart_turn(g, pi, true)
	if not g.pending_tickets.is_empty():
		return _keep_tickets(g, pi)

	var trains: int = g.players[pi].trains
	var needed: Array = _needed_routes(g, pi).filter(func(ri): return g.board.routes[ri].length <= trains)
	var claimable: Array = needed.filter(func(ri): return not g.claim_options(ri).is_empty())

	if needed.is_empty():
		# Tickets are done (or out of reach): take more, or just score points.
		if trains >= 7 and g.ticket_deck.size() >= 3 and g.rng.randf() < 0.7:
			g.draw_tickets()
			return "drew tickets and " + _keep_tickets(g, pi)
		for ri in g.board.routes.size():
			if not g.claim_options(ri).is_empty():
				claimable.append(ri)

	if not claimable.is_empty():
		claimable.sort_custom(func(a, b): return g.board.routes[a].length > g.board.routes[b].length)
		var ri: int = claimable[0]
		var r: Dictionary = g.board.routes[ri]
		g.claim_route(ri, g.claim_options(ri)[0])
		last_event = {"kind": "claim", "a": r.a, "b": r.b, "points": MapData.ROUTE_POINTS[r.length]}
		return "claimed %s – %s (+%d)" % [r.a, r.b, MapData.ROUTE_POINTS[r.length]]
	return _draw_cards(g, pi, needed)


static func _keep_tickets(g: GameState, pi: int) -> String:
	var order := range(g.pending_tickets.size())
	order.sort_custom(func(a, b): return g.pending_tickets[a].points < g.pending_tickets[b].points)
	var keep := []
	for i in order:
		# Always keep the cheapest few; keep extras only if they are short hauls.
		if keep.size() < g.min_keep or g.pending_tickets[i].points <= 8:
			keep.append(i)
	var n := keep.size()
	g.keep_tickets(keep)
	last_event = {"kind": "tickets", "kept": n}
	return "kept %d ticket%s" % [n, "" if n == 1 else "s"]


# Unclaimed routes on the cheapest path of each unfinished ticket.
static func _needed_routes(g: GameState, pi: int) -> Array:
	var out := []
	for t in g.players[pi].tickets:
		if g.is_connected_by(pi, t.a, t.b):
			continue
		for ri in g.plan_path(pi, t.a, t.b).routes:
			if not out.has(ri):
				out.append(ri)
	return out


static func _draw_cards(g: GameState, pi: int, needed: Array) -> String:
	var hand: Dictionary = g.players[pi].hand
	var want := {}
	for ri in needed:
		var r: Dictionary = g.board.routes[ri]
		if r.color != "gray":
			want[r.color] = want.get(r.color, 0) + r.length
	var best_i := -1
	var best_score := 2.5  # beats an average blind draw
	for i in g.face_up.size():
		var c: String = g.face_up[i]
		if c == "":
			continue
		var s := 0.0
		if c == GameState.WILD:
			if g.draws_this_turn > 0:
				continue
			s = 4.0
		else:
			s = float(want.get(c, 0) + hand.get(c, 0))
		if s > best_score:
			best_score = s
			best_i = i
	var err := ""
	var what := "a card from the deck"
	var event := {"kind": "down"}
	if best_i >= 0:
		what = "a face-up %s card" % g.face_up[best_i]
		event = {"kind": "up", "color": g.face_up[best_i]}
		err = g.draw_face_up(best_i)
	else:
		err = g.draw_face_down()
	if err != "":
		g.pass_turn()
		return "passed"
	last_event = event
	return "drew " + what
