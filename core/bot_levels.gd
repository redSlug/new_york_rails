class_name BotLevels
extends RefCounted
## The easy, medium and hard bots. The regular bot (the original one) lives in Bot.
##
## Easy: keeps the cheapest tickets it must, never asks for more, and half the time wastes a turn on a
## blind draw or a stray route.
## Medium: keeps only the tickets its trains can cover, draws the colors its next routes are short of,
## and saves face-up wilds for when they help, but a quarter of the time makes a loose move.
## Hard: no loose moves. It plans all its tickets together so they share track and use fewer, longer
## routes, judges how many turns are left, drops tickets it can't finish, claims bottleneck and contested
## track first, cuts an opponent's network where two pieces are about to join, and in the last round
## grabs whatever scores most.
## Bots only use what a player at the table could see: their own hand and tickets, the board, the
## face-up cards and how many trains everyone has left.

const EASY_SLIP := 0.5  # chance an easy bot makes a random move instead of a sensible one
const MEDIUM_SLIP := 0.25  # chance a medium bot makes a loose move instead of following its plan
const MEDIUM_BUDGET := 0.8  # medium bots plan to use this share of their trains on tickets
const OVER_BUDGET_PENALTY := 2.5  # points a ticket plan loses per train it needs beyond the budget
const HARD_ROUTE_OVERHEAD := 1.0  # extra cost hard bots give each route in a plan: fewer, longer routes take fewer turns and score more

static var _overhead := 0.0  # route overhead for the bot planning right now


# ---- Easy ----

static func easy_turn(g: GameState, pi: int) -> String:
	if not g.pending_tickets.is_empty():
		return _keep_cheapest(g)
	if g.rng.randf() < EASY_SLIP:
		return _loose_move(g)
	var trains: int = g.players[pi].trains
	var needed: Array = Bot._needed_routes(g, pi).filter(func(ri): return g.board.routes[ri].length <= trains)
	var claimable := _claimable(g, needed)
	if claimable.is_empty() and needed.is_empty():
		claimable = _claimable(g, range(g.board.routes.size()))
	if not claimable.is_empty():
		return _claim(g, claimable[g.rng.randi_range(0, claimable.size() - 1)])
	# Takes a face-up card only when it is a color it is collecting; never a face-up wild.
	var want := {}
	for ri in needed:
		want[g.board.routes[ri].color] = true
	for i in g.face_up.size():
		var c: String = g.face_up[i]
		if c != "" and c != GameState.WILD and want.has(c):
			return _draw_up(g, i)
	return _draw_blind(g)


# A blind draw, or half the time a random route that may not help at all.
static func _loose_move(g: GameState) -> String:
	if g.draws_this_turn == 0 and g.rng.randf() < 0.5:
		var any: Array = _claimable(g, range(g.board.routes.size()))
		if not any.is_empty():
			return _claim(g, any[g.rng.randi_range(0, any.size() - 1)])
	return _draw_blind(g)


# Keeps just the cheapest tickets it has to.
static func _keep_cheapest(g: GameState) -> String:
	var order := range(g.pending_tickets.size())
	order.sort_custom(func(a, b): return g.pending_tickets[a].points < g.pending_tickets[b].points)
	var keep := order.slice(0, g.min_keep)
	g.keep_tickets(keep)
	Bot.last_event = {"kind": "tickets", "kept": keep.size()}
	return "kept %d ticket%s" % [keep.size(), "" if keep.size() == 1 else "s"]


# ---- Medium and hard ----

static func smart_turn(g: GameState, pi: int, hard: bool) -> String:
	_overhead = HARD_ROUTE_OVERHEAD if hard else 0.0
	var adj := _adjacency(g)
	if not g.pending_tickets.is_empty():
		return _keep_tickets(g, pi, hard, adj)
	if not hard and g.rng.randf() < MEDIUM_SLIP:
		return _loose_move(g)
	var p: Dictionary = g.players[pi]
	var plan := _active_plan(g, pi, hard, adj)
	var needed: Array = plan.routes.filter(func(ri): return g.board.routes[ri].length <= p.trains)
	var can_claim := g.draws_this_turn == 0

	if hard and can_claim and g.end_remaining > 0:
		# Last round: whatever adds the most points now, counting tickets it would finish.
		var best_ri := -1
		var best_gain := 0.0
		for ri in _claimable(g, range(g.board.routes.size())):
			var gain := float(MapData.ROUTE_POINTS[g.board.routes[ri].length])
			for t in p.tickets:
				if not g.is_connected_by(pi, t.a, t.b) and _connected_with(g, pi, t.a, t.b, ri):
					gain += 2.0 * t.points  # from minus its points to plus
			if gain > best_gain:
				best_gain = gain
				best_ri = ri
		if best_ri >= 0:
			return _claim(g, best_ri)

	var claimable: Array = _claimable(g, needed) if can_claim else []
	if not claimable.is_empty():
		var score := {}
		for ri in claimable:
			score[ri] = _claim_priority(g, pi, ri, plan.tickets, hard, adj)
		claimable.sort_custom(func(a, b): return score[a] > score[b])
		return _claim(g, claimable[0])

	if hard and can_claim:
		var block := _best_block(g, pi, plan, adj)
		if block >= 0:
			return _claim(g, block)

	if needed.is_empty() and can_claim:
		# Every ticket is done or out of reach: take more if there is time, otherwise score track.
		var room: float = _capacity(g, pi) if hard else float(p.trains)
		if plan.dropped == 0 and room >= (10.0 if hard else 12.0) and g.ticket_deck.size() >= 2:
			g.draw_tickets()
			return "drew tickets and " + _keep_tickets(g, pi, hard, adj)
		var any := _claimable(g, range(g.board.routes.size()))
		if not any.is_empty():
			var value := {}
			for ri in any:
				value[ri] = _filler_value(g, pi, ri, hard)
			any.sort_custom(func(a, b): return value[a] > value[b])
			return _claim(g, any[0])
	return _draw_for(g, pi, needed)


# Tickets still worth working on, and the unclaimed routes that finish them, planned together so
# later tickets reuse track planned for earlier ones. Hard bots drop the tickets they can't finish
# in time, so they don't spend trains on lost causes.
static func _active_plan(g: GameState, pi: int, hard: bool, adj: Dictionary) -> Dictionary:
	var open: Array = []
	for t in g.players[pi].tickets:
		if not g.is_connected_by(pi, t.a, t.b):
			open.append(t)
	if not hard:
		# Medium routes each ticket on its own cheapest path, like the regular bot.
		var all_plan := _joint_plan(g, pi, open, adj)
		all_plan["routes"] = Bot._needed_routes(g, pi)
		all_plan["tickets"] = open
		all_plan["dropped"] = 0
		return all_plan
	var limit := _capacity(g, pi)
	# Best points per train first; tickets with no way through are left out.
	var cost := {}
	var order: Array = []
	for i in open.size():
		cost[i] = _path(g, pi, open[i].a, open[i].b, {}, adj).cost
		if cost[i] > 0:
			order.append(i)
	order.sort_custom(func(a, b): return float(open[a].points) / cost[a] > float(open[b].points) / cost[b])
	var kept: Array = []
	var plan := {"routes": [], "cost": 0, "missed": []}
	for i in order:
		var trial := kept.duplicate()
		trial.append(open[i])
		var trial_plan := _joint_plan(g, pi, trial, adj)
		if trial_plan.missed.is_empty() and trial_plan.cost <= limit:
			kept = trial
			plan = trial_plan
	if kept.is_empty() and not order.is_empty():
		# Nothing fits: chase the cheapest one anyway, a finished ticket beats an unfinished one.
		var cheapest: int = order[0]
		for i in order:
			if cost[i] < cost[cheapest]:
				cheapest = i
		kept = [open[cheapest]]
		plan = _joint_plan(g, pi, kept, adj)
	plan["tickets"] = kept
	plan["dropped"] = order.size() - kept.size()
	return plan


static func _keep_tickets(g: GameState, pi: int, hard: bool, adj: Dictionary) -> String:
	var offer: Array = g.pending_tickets
	var held: Array = []
	for t in g.players[pi].tickets:
		if not g.is_connected_by(pi, t.a, t.b):
			held.append(t)
	var base := _joint_plan(g, pi, held, adj)
	var budget: float = _capacity(g, pi) * 0.9 if hard else g.players[pi].trains * MEDIUM_BUDGET
	var best_keep: Array = []
	var best_value := -INF
	for mask in range(1, 1 << offer.size()):
		var keep: Array = []
		for i in offer.size():
			if mask & (1 << i):
				keep.append(i)
		if keep.size() < g.min_keep:
			continue
		var tickets := held.duplicate()
		var points := 0
		for i in keep:
			tickets.append(offer[i])
			points += offer[i].points
		var plan := _joint_plan(g, pi, tickets, adj)
		var value := float(points)
		for t in plan.missed:
			value -= 2.0 * t.points
		var over: float = plan.cost - budget
		if over > 0:
			value -= over * OVER_BUDGET_PENALTY
		value -= (plan.cost - base.cost) * 0.1  # between equals, the cheaper set
		if value > best_value:
			best_value = value
			best_keep = keep
	var n := best_keep.size()
	g.keep_tickets(best_keep)
	Bot.last_event = {"kind": "tickets", "kept": n}
	return "kept %d ticket%s" % [n, "" if n == 1 else "s"]


# A short route that cuts an opponent's network from where it is clearly heading, or -1. Uses only
# their claimed track: two pieces of their network a few trains apart probably belong to one ticket.
static func _best_block(g: GameState, pi: int, plan: Dictionary, adj: Dictionary) -> int:
	var spare: float = _capacity(g, pi) - plan.cost
	var best := -1
	var best_value := 5.0  # worth a turn only when it costs them this many extra trains or more
	for o in g.players.size():
		if o == pi:
			continue
		var pieces := _components(g, o)
		for i in pieces.size():
			for j in range(i + 1, pieces.size()):
				var link := _path_between(g, o, pieces[i], pieces[j], adj, -1)
				if link.cost < 0 or link.cost > 6:
					continue
				for ri in link.routes:
					var r: Dictionary = g.board.routes[ri]
					if r.length > 3 or r.length + 2 > spare or g.claim_options(ri).is_empty():
						continue
					var detour := _path_between(g, o, pieces[i], pieces[j], adj, ri)
					var value := 10.0 if detour.cost < 0 else float(detour.cost - link.cost)
					value -= r.length * 0.5
					if value > best_value:
						best_value = value
						best = ri
	return best


# The connected pieces of a player's track, each as an Array of stops.
static func _components(g: GameState, o: int) -> Array:
	var links := {}
	for ri in g.claimed:
		if g.claimed[ri] == o:
			var r: Dictionary = g.board.routes[ri]
			links[r.a] = links.get(r.a, []) + [r.b]
			links[r.b] = links.get(r.b, []) + [r.a]
	var seen := {}
	var out: Array = []
	for start in links:
		if seen.has(start):
			continue
		var piece: Array = []
		var stack := [start]
		seen[start] = true
		while not stack.is_empty():
			var c = stack.pop_back()
			piece.append(c)
			for n in links[c]:
				if not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append(piece)
	return out


# Cheapest way for player o to join two pieces of their network, plain train counts.
static func _path_between(g: GameState, o: int, from: Array, to: Array, adj: Dictionary, avoid: int) -> Dictionary:
	var saved := _overhead
	_overhead = 0.0
	var best := {"cost": -1, "routes": []}
	for a in from:
		var p := _path_to_any(g, o, a, to, adj, avoid)
		if p.cost >= 0 and (best.cost < 0 or p.cost < best.cost):
			best = p
	_overhead = saved
	return best


# Higher is claimed first: long routes, routes that are hard to replace, and routes opponents are near.
static func _claim_priority(g: GameState, pi: int, ri: int, tickets: Array, hard: bool, adj: Dictionary) -> float:
	var r: Dictionary = g.board.routes[ri]
	var s := float(r.length)
	var color: String = g.claim_options(ri)[0]
	if g.wilds_needed(ri, color) == 0:
		s += 0.5  # keeps wilds for routes that need them
	if not hard:
		return s
	var with_it := _joint_plan(g, pi, tickets, adj)
	var without := _joint_plan(g, pi, tickets, adj, ri)
	if without.missed.size() > with_it.missed.size():
		s += 8.0  # the only way through
	else:
		s += minf(without.cost - with_it.cost, 8.0) * 0.75
	for other in g.claimed:
		if g.claimed[other] != pi:
			var o: Dictionary = g.board.routes[other]
			if o.a == r.a or o.a == r.b or o.b == r.a or o.b == r.b:
				s += 1.0  # someone is building next to it
				break
	return s


# Value of a route claimed only for its points, once tickets are done or out of reach.
static func _filler_value(g: GameState, pi: int, ri: int, hard: bool) -> float:
	var r: Dictionary = g.board.routes[ri]
	var s := float(MapData.ROUTE_POINTS[r.length])
	if hard:
		# Prefer track that touches its own network: it can lengthen the longest route.
		for other in g.claimed:
			if g.claimed[other] == pi:
				var o: Dictionary = g.board.routes[other]
				if o.a == r.a or o.a == r.b or o.b == r.a or o.b == r.b:
					s += 1.5
					break
		# Don't strand trains: one or two left over can't score much.
		var left: int = g.players[pi].trains - r.length
		if left > 0 and left < 3:
			s -= 1.0
	return s


# About how many more trains this player can still place before the game ends.
static func _capacity(g: GameState, pi: int) -> float:
	var p: Dictionary = g.players[pi]
	var turns := 0.0
	if g.end_remaining > 0:
		turns = 1.0
	else:
		var fewest: int = p.trains
		for q in g.players:
			fewest = mini(fewest, q.trains)
		turns = maxf(1.0, (fewest - GameState.END_TRAINS) / 1.3)
	return minf(float(p.trains), g.hand_size(pi) * 0.8 + turns * 1.1)


# ---- Drawing cards ----

# Draws toward the routes it needs next. Colors are counted against the hand route by route, so the
# card it takes is one a route is actually short of.
static func _draw_for(g: GameState, pi: int, needed: Array) -> String:
	var hand: Dictionary = g.players[pi].hand.duplicate()
	var short := {}  # color -> cards still missing
	var gray_need := 0
	for ri in needed:
		var r: Dictionary = g.board.routes[ri]
		var color: String = r.color
		if color == "gray":
			var best := ""
			for c in MapData.colors_of(g.board):
				if best == "" or hand.get(c, 0) > hand.get(best, 0):
					best = c
			color = best
		var have: int = hand.get(color, 0)
		var used := mini(have, r.length)
		hand[color] = have - used
		var missing: int = r.length - used
		if missing <= 0:
			continue
		short[color] = short.get(color, 0) + missing
		if r.color == "gray":
			gray_need += missing
	var total := 0
	for c in short:
		total += short[c]
	var best_i := -1
	var best_score := 0.0
	for i in g.face_up.size():
		var c: String = g.face_up[i]
		if c == "" or c == GameState.WILD:
			continue
		var s := float(mini(short.get(c, 0), 4))
		if s == 0.0 and gray_need > 0:
			s = 0.5  # any color helps a gray route a little
		if needed.is_empty():
			s = float(g.players[pi].hand.get(c, 0)) * 0.25  # nothing planned: build a long run of one color
		if s > best_score:
			best_score = s
			best_i = i
	if best_i < 0 and g.draws_this_turn == 0 and total >= 3:
		var wild := g.face_up.find(GameState.WILD)
		if wild >= 0:
			return _draw_up(g, wild)
	if best_i >= 0:
		return _draw_up(g, best_i)
	return _draw_blind(g)


# ---- Shared ----

static func _claimable(g: GameState, routes: Array) -> Array:
	return routes.filter(func(ri): return not g.claim_options(ri).is_empty())


static func _claim(g: GameState, ri: int) -> String:
	var r: Dictionary = g.board.routes[ri]
	g.claim_route(ri, g.claim_options(ri)[0])
	Bot.last_event = {"kind": "claim", "a": r.a, "b": r.b, "points": MapData.ROUTE_POINTS[r.length]}
	return "claimed %s – %s (+%d)" % [r.a, r.b, MapData.ROUTE_POINTS[r.length]]


static func _draw_up(g: GameState, i: int) -> String:
	var c: String = g.face_up[i]
	if g.draw_face_up(i) != "":
		return _draw_blind(g)
	Bot.last_event = {"kind": "up", "color": c}
	return "drew a face-up %s card" % c


static func _draw_blind(g: GameState) -> String:
	if g.draw_face_down() == "":
		Bot.last_event = {"kind": "down"}
		return "drew a card from the deck"
	# The deck is empty: take any face-up card the rules allow, or pass.
	for i in g.face_up.size():
		var c: String = g.face_up[i]
		if c != "" and not (c == GameState.WILD and g.draws_this_turn > 0) and g.draw_face_up(i) == "":
			Bot.last_event = {"kind": "up", "color": c}
			return "drew a face-up %s card" % c
	g.pass_turn()
	Bot.last_event = {"kind": "pass"}
	return "passed"


static func _adjacency(g: GameState) -> Dictionary:
	var adj := {}
	for i in g.board.routes.size():
		var r: Dictionary = g.board.routes[i]
		if not adj.has(r.a):
			adj[r.a] = []
		if not adj.has(r.b):
			adj[r.b] = []
		adj[r.a].append(i)
		adj[r.b].append(i)
	return adj


# Plans tickets one after another; routes already planned cost nothing for the next ticket.
# `avoid` is a route to plan around. Returns {routes, cost, missed}.
static func _joint_plan(g: GameState, pi: int, tickets: Array, adj: Dictionary, avoid: int = -1) -> Dictionary:
	var order := tickets.duplicate()
	order.sort_custom(func(a, b): return a.points > b.points)  # long tickets lay the spine
	var free := {}
	var routes: Array = []
	var cost := 0
	var missed: Array = []
	for t in order:
		var path := _path(g, pi, t.a, t.b, free, adj, avoid)
		if path.cost < 0:
			missed.append(t)
			continue
		cost += path.cost
		for ri in path.routes:
			free[ri] = true
			routes.append(ri)
	return {"routes": routes, "cost": cost, "missed": missed}


# Cheapest link from a to b: own track and `free` routes cost nothing, others' track is blocked.
# Returns {cost, routes} with the routes still to claim; cost is -1 if there is no way through.
static func _path(g: GameState, pi: int, a: String, b: String, free: Dictionary, adj: Dictionary, avoid: int = -1) -> Dictionary:
	return _path_to_any(g, pi, a, [b], adj, avoid, free)


# As _path, to whichever of `goals` is cheapest to reach.
static func _path_to_any(g: GameState, pi: int, a: String, goals: Array, adj: Dictionary, avoid: int = -1, free: Dictionary = {}) -> Dictionary:
	var dist := {a: 0.0}
	var trains := {a: 0}
	var prev := {}
	var done := {}
	var reached := ""
	while true:
		var u := ""
		var best := INF
		for c in dist:
			if not done.has(c) and dist[c] < best:
				best = dist[c]
				u = c
		if u == "":
			break
		if u in goals:
			reached = u
			break
		done[u] = true
		for ri in adj.get(u, []):
			if ri == avoid:
				continue
			var r: Dictionary = g.board.routes[ri]
			var v: String = r.b if r.a == u else r.a
			var t: int = r.length
			if g.claimed.has(ri):
				if g.claimed[ri] != pi:
					continue
				t = 0
			elif free.has(ri):
				t = 0
			var w := float(t) + (_overhead if t > 0 else 0.0)
			if dist[u] + w < dist.get(v, INF):
				dist[v] = dist[u] + w
				trains[v] = trains[u] + t
				prev[v] = ri
	if reached == "":
		return {"cost": -1, "routes": []}
	var routes: Array = []
	var city := reached
	while prev.has(city):
		var ri: int = prev[city]
		if not g.claimed.has(ri) and not free.has(ri):
			routes.append(ri)
		var r: Dictionary = g.board.routes[ri]
		city = r.a if r.b == city else r.b
	return {"cost": trains[reached], "routes": routes}


# Whether a and b would be linked through this player's track if they also owned `extra`.
static func _connected_with(g: GameState, pi: int, a: String, b: String, extra: int) -> bool:
	var adj := {}
	var owned: Array = []
	for ri in g.claimed:
		if g.claimed[ri] == pi:
			owned.append(ri)
	owned.append(extra)
	for ri in owned:
		var r: Dictionary = g.board.routes[ri]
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
