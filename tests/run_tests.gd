extends SceneTree

var failures := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func route(a: String, b: String) -> int:
	for i in MapData.ROUTES.size():
		var r: Dictionary = MapData.ROUTES[i]
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return i
	return -1


func length_of(a: String, b: String) -> int:
	return MapData.ROUTES[route(a, b)].length


# Gives the current player exactly enough cards, then claims.
func claim_for(g: GameState, a: String, b: String, hand_color: String = "") -> String:
	var ri := route(a, b)
	var r: Dictionary = MapData.ROUTES[ri]
	var color: String = r.color if r.color != "gray" else "red"
	g.players[g.current].hand = {(hand_color if hand_color != "" else color): r.length}
	return g.claim_route(ri, color)


func play_state(n: int = 2) -> GameState:
	var names := []
	for i in n:
		names.append("P%d" % i)
	var g := GameState.new(names, 1)
	g.phase = "play"
	g.pending_tickets = []
	g.current = 0
	return g


func shared_ticket_trains(g: GameState, first: Dictionary, second: Dictionary) -> int:
	var first_routes: Array = g.plan_path(-1, first.a, first.b).routes
	var second_routes: Array = g.plan_path(-1, second.a, second.b).routes
	var shared := 0
	for route_index in first_routes:
		if route_index in second_routes:
			shared += g.board.routes[route_index].length
	return shared


func offer_edge_distance(g: GameState) -> float:
	var area := Rect2(g.board.cities.values()[0], Vector2.ZERO)
	for spot: Vector2 in g.board.cities.values():
		area = area.expand(spot)
	var stops: Array = []
	for t in g.pending_tickets.slice(0, 2):
		stops.append_array([t.a, t.b])
	return g._edge_distance(stops, area)


# A game saved while the bird board still had its first names resumes with the new ones.
func test_bird_board_renames() -> void:
	var g := GameState.new(["A", "B"], 3, false, MapData.CRITTER)
	var data := g.to_dict()
	data.claimed = {0: 0}
	data.claimed_routes = [[g.board.routes[0].a, g.board.routes[0].b, 0]]
	for old_name: String in SaveMigration.RENAMED_CITIES:
		for slot in 2:
			if data.claimed_routes[0][slot] == SaveMigration.RENAMED_CITIES[old_name]:
				data.claimed_routes[0][slot] = old_name
		for t in data.pending_tickets:
			for end in ["a", "b"]:
				if t[end] == SaveMigration.RENAMED_CITIES[old_name]:
					t[end] = old_name
	var upgraded := SaveMigration.upgrade(data, 2)
	check(not upgraded.is_empty() and upgraded.claimed == {0: 0} and upgraded.pending_tickets.all(func(t): return g.board.cities.has(t.a) and g.board.cities.has(t.b)),
		"a game saved on the old creature names resumes on the bird board")


func test_assisted_opening() -> void:
	var assisted_overlap := 0
	var random_overlap := 0
	for seed_value in 24:
		var normal := GameState.new(["A", "B", "C"], seed_value)
		var assisted := GameState.new(["A", "B", "C"], seed_value, true)
		var offered := assisted.pending_tickets
		check(normal.opening_shared_trains == -1, "random opening has no recommendation")
		check(assisted.phase == "setup" and assisted.current == 0 and offered.size() == 3 and assisted.min_keep == 2,
			"assisted opening starts with the standard three-ticket choice")
		var shared := shared_ticket_trains(assisted, offered[0], offered[1])
		check(shared == assisted.opening_shared_trains, "recommendation matches the first two tickets")
		check(shared > 0, "recommended pair shares track")
		assisted_overlap += shared
		var normal_offer := normal.pending_tickets
		random_overlap += maxi(shared_ticket_trains(normal, normal_offer[0], normal_offer[1]),
			maxi(shared_ticket_trains(normal, normal_offer[0], normal_offer[2]), shared_ticket_trains(normal, normal_offer[1], normal_offer[2])))
		check(assisted.players == normal.players and assisted.face_up == normal.face_up and assisted.train_deck == normal.train_deck,
			"assisted opening leaves the initial train card deal alone")
		var original_tickets := (normal.ticket_deck + normal_offer).map(func(t): return [t.a, t.b, t.points])
		var remaining_tickets := (assisted.ticket_deck + offered).map(func(t): return [t.a, t.b, t.points])
		check(original_tickets.size() == remaining_tickets.size()
			and original_tickets.all(func(ticket): return remaining_tickets.count(ticket) == 1), "assisted opening preserves every ticket once")
	check(assisted_overlap > random_overlap, "the suggested pair shares more track than random offers across fixed seeds")

	for board_id: String in MapData.BOARDS:
		var best_edge := 0.0
		var random_edge := 0.0
		for seed_value in 12:
			best_edge += offer_edge_distance(GameState.new(["A", "B"], seed_value, true, board_id))
			random_edge += offer_edge_distance(GameState.new(["A", "B"], seed_value, false, board_id))
		check(best_edge < random_edge, "suggested pairs run nearer the middle than random ones on " + board_id)

	var assisted := GameState.new(["A", "B"], 42, true)
	var data := assisted.to_dict()
	check(assisted.to_dict() == GameState.new(["A", "B"], 42, true).to_dict(), "assisted opening is reproducible")
	var more_bots := GameState.new(["You", "A", "B", "C", "D"], assisted.rng.seed, true)
	check(more_bots.pending_tickets == assisted.pending_tickets, "changing player names or bot count preserves the previewed offer")
	var restored := GameState.from_dict(data)
	check(restored.to_dict() == data, "saved opening restores the recommendation and ticket order")
	check(restored.keep_tickets([0, 1]) == "" and restored.current == 1 and restored.opening_shared_trains == -1,
		"recommendation expires before the bot's opening offer")
	data.erase("opening_shared_trains")
	data.erase("board_id")
	var legacy := GameState.from_dict(data)
	check(legacy.board_id == MapData.NYC and legacy.opening_shared_trains == -1, "older saves restore to the NYC map")


func test_board_geometry(board_id: String) -> void:
	var board: Dictionary = MapData.BOARDS[board_id]
	var cities: Dictionary = board.cities
	var routes: Array = board.routes
	# Map sanity
	var total := 0
	for r in routes:
		check(cities.has(r.a) and cities.has(r.b), "route cities exist")
		check(r.length >= 1 and r.length <= (7 if board_id == MapData.SUBWAY else 6), "route length in range")
		total += r.length
	print(board_id, " cities: ", cities.size(), "  routes: ", routes.size(), "  total length: ", total)
	if board_id == MapData.SUBWAY:
		test_subway_track(board)
	else:
		test_straight_routes(board)
	var names: Array = cities.keys()
	var game := GameState.new(["A", "B", "C", "D", "E"], 1, false, board_id)
	for c in cities:
		check(game.plan_path(-1, names[0], c).cost >= 0, "%s reachable" % c)
	for t in board.tickets:
		check(cities.has(t[0]) and cities.has(t[1]), "ticket cities exist")
	check(game.ticket_deck.size() + game.pending_tickets.size() >= 21, "enough tickets survive the length filter")


# Readability: cities spaced apart, routes never cross, touch, or run alongside each other
func test_straight_routes(board: Dictionary) -> void:
	var cities: Dictionary = board.cities
	var routes: Array = board.routes
	var names: Array = cities.keys()
	var min_space := INF
	for i in names.size():
		for j in range(i + 1, names.size()):
			min_space = minf(min_space, cities[names[i]].distance_to(cities[names[j]]))
	check(min_space >= 48.0, "cities at least 48px apart (closest: %d)" % min_space)
	for i in routes.size():
		for j in range(i + 1, routes.size()):
			var x: Dictionary = routes[i]
			var y: Dictionary = routes[j]
			var pa: Vector2 = cities[x.a]
			var pb: Vector2 = cities[x.b]
			var qa: Vector2 = cities[y.a]
			var qb: Vector2 = cities[y.b]
			var shared := [x.a, x.b].filter(func(n): return n == y.a or n == y.b)
			if shared.is_empty():
				check(Geometry2D.segment_intersects_segment(pa, pb, qa, qb) == null, "%s-%s crosses %s-%s" % [x.a, x.b, y.a, y.b])
				check(MapData.segment_gap(pa, pb, qa, qb) >= MapData.MIN_GAP, "%s-%s too close to %s-%s" % [x.a, x.b, y.a, y.b])
			else:
				var sp: Vector2 = cities[shared[0]]
				var d1: Vector2 = (pb if shared[0] == x.a else pa) - sp
				var d2: Vector2 = (qb if shared[0] == y.a else qa) - sp
				check(absf(d1.angle_to(d2)) >= 0.6, "%s-%s overlaps %s-%s at %s" % [x.a, x.b, y.a, y.b, shared[0]])


# The subway follows the real track, which does cross itself (on different levels), so it gets its own checks:
# every station is on the map once, stations sit apart, and the stops you build between have room for a name.
func test_subway_track(board: Dictionary) -> void:
	var cities: Dictionary = board.cities
	var stations := cities.size()
	var points: Array = cities.values()
	for r in board.routes:
		check(r.path.size() == r.stops.size() + 2, "%s-%s has a track point for every station" % [r.a, r.b])
		check(r.path[0] == cities[r.a] and r.path[r.path.size() - 1] == cities[r.b], "%s-%s track starts and ends at its stops" % [r.a, r.b])
		check(MapData.colors_of(board).has(r.color) or r.color == "gray", "%s-%s has a subway card color" % [r.a, r.b])
		stations += r.stops.size()  # track between stations may share ground, so only the stops are spaced
	var closest := INF
	for i in points.size():
		for j in range(i + 1, points.size()):
			closest = minf(closest, points[i].distance_to(points[j]))
	check(closest >= 9.0, "stations at least 9 map units apart (closest: %.1f)" % closest)
	var names: Array = cities.keys()
	var hub_space := INF
	for i in names.size():
		for j in range(i + 1, names.size()):
			hub_space = minf(hub_space, cities[names[i]].distance_to(cities[names[j]]))
	check(hub_space >= 9.0, "stops at least 9 map units apart (closest: %.1f)" % hub_space)
	for name in board.major:
		check(cities.has(name), "%s is a stop" % name)


func test_extra_boards() -> void:
	for board_id in [MapData.MANHATTAN, MapData.STATE, MapData.BROOKLYN, MapData.SUBWAY, MapData.SUBWAY_MINI, MapData.BRONX, MapData.QUEENS, MapData.CRITTER, MapData.PLANTS, MapData.OCEAN]:
		var game := GameState.new(["A", "B", "C", "D", "E"], 17, true, board_id)
		var original_offer := game.pending_tickets.duplicate(true)
		check(GameState.new(["A", "B"], 17, true, board_id).pending_tickets == original_offer,
			"the preview matches the full game on " + board_id)
		check(game.opening_shared_trains == shared_ticket_trains(game, original_offer[0], original_offer[1]),
			"the opening uses the selected board's tracks")
		for _player in 5:
			check(game.pending_tickets.size() == 3 and game.min_keep == 2, "all players get three starting tickets")
			game.keep_tickets([0, 1, 2])
		while game.phase == "play" and game.claimed.is_empty():
			Bot.take_turn(game)
		check(not game.claimed.is_empty(), "bots claim routes on " + board_id)
		var data := game.to_dict()
		var restored := GameState.from_dict(data)
		check(restored.board_id == board_id and restored.to_dict() == data, "map and claimed route indices restore together")
		var guard := 0
		while restored.phase != "over" and guard < 2000:
			Bot.take_turn(restored)
			guard += 1
		check(restored.phase == "over" and restored.final_scores().size() == 5, "game finishes and scores on " + board_id)

	var brooklyn := GameState.new(["A", "B"], 7, false, MapData.BROOKLYN)
	var routes: Array = brooklyn.board.routes
	var six_train_routes := routes.filter(func(track): return track.length == 6)
	check(six_train_routes.size() >= 2, "Brooklyn offers multiple six-train claims")
	if not six_train_routes.is_empty():
		var track: Dictionary = six_train_routes[0]
		var color: String = track.color if track.color != "gray" else "red"
		brooklyn.keep_tickets([0, 1])
		brooklyn.keep_tickets([0, 1])
		brooklyn.players[0].hand = {color: 6}
		check(brooklyn.claim_route(routes.find(track), color) == ""
			and brooklyn.players[0].score == 15 and brooklyn.players[0].trains == brooklyn.starting_trains(2) - 6,
			"a six-train claim pays 15 points and spends six trains")


# Break nudges: gentle notes first, then break screens whose "Keep playing" waits longer, never repeated after a reload.
func test_play_nudges() -> void:
	check(PlayNudges.due(19 * 60, 0).is_empty(), "no nudge before 20 minutes")
	var first := PlayNudges.due(20 * 60, 0)
	check(first.kind == PlayNudges.QUIET and first.at == 20 * 60, "a quiet note at 20 minutes")
	check(PlayNudges.due(25 * 60, 20 * 60).is_empty(), "a nudge already shown isn't shown again")
	var hour := PlayNudges.due(60 * 60, 55 * 60)
	check(hour.kind == PlayNudges.BREAK and hour.wait == 0, "a break screen at an hour, Keep playing right away")
	check(PlayNudges.due(70 * 60, 20 * 60).at == 60 * 60, "after a long gap only the latest passed nudge shows")
	var waits := []
	var at := 0
	for i in 12:
		var m := PlayNudges.mark(i)
		check(m.at > at, "nudges come in order")
		at = m.at
		if m.kind == PlayNudges.BREAK:
			waits.append(m.wait)
	check(PlayNudges.mark(6).at == 105 * 60 and PlayNudges.mark(6).kind == PlayNudges.BREAK, "past 90 minutes, a break screen every 15 minutes")
	for i in range(1, waits.size()):
		check(waits[i] >= waits[i - 1] and waits[i] <= PlayNudges.MAX_WAIT, "Keep playing waits a little longer each time, up to a limit")
	check(waits[-1] == PlayNudges.MAX_WAIT, "the wait reaches its limit")
	check(PlayNudges.say_time(3600) == "an hour" and PlayNudges.say_time(75 * 60) == "an hour and 15 minutes"
		and PlayNudges.say_time(2 * 3600) == "2 hours", "times read naturally")
	check(PlayNudges.quiet_text(first) != "" and PlayNudges.break_text(hour) != "" and PlayNudges.break_title(hour) == "You've played for an hour today", "nudges have words")
	var real_path := HighScore.path
	HighScore.path = "user://test_nudges.cfg"
	DirAccess.remove_absolute(HighScore.path)
	check(PlayNudges.shown_today() == 0, "nothing shown yet today")
	HighScore.save_name("Pat")
	PlayNudges.set_shown(40 * 60)
	check(PlayNudges.shown_today() == 40 * 60, "the latest nudge shown survives a reload")
	HighScore.log_time(30)
	check(HighScore.saved_name() == "Pat" and PlayNudges.shown_today() == 40 * 60, "nudges and screen time share the file without losing each other")
	var cfg := ConfigFile.new()
	cfg.load(HighScore.path)
	cfg.set_value("nudges", "day", "2000-01-01")
	cfg.save(HighScore.path)
	check(PlayNudges.shown_today() == 0, "a new day starts the nudges over")
	DirAccess.remove_absolute(HighScore.path)
	HighScore.path = real_path


func test_nyc_facts() -> void:
	var real_path := HighScore.path
	HighScore.path = "user://test_facts.cfg"
	DirAccess.remove_absolute(HighScore.path)
	check(NycFacts.FACTS.size() == 48, "48 game-over facts")
	for f in NycFacts.FACTS:
		check(f.size() == 5 and f.all(func(x): return str(x) != ""), "every fact has a headline, detail, go line, page and title: " + str(f[0]))
	check(HighScore.last_fact() == -1, "no fact shown yet")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var prev := -1
	for i in 60:
		var e := NycFacts.pick(rng)
		check(e.index != prev and e.url.begins_with("https://en.wikipedia.org/wiki/"), "a fact is never the same twice in a row")
		prev = e.index
	check(HighScore.last_fact() == prev, "the last fact shown is remembered")
	DirAccess.remove_absolute(HighScore.path)
	HighScore.path = real_path


func _init() -> void:
	test_nyc_facts()
	for board_id in MapData.BOARDS:
		test_board_geometry(board_id)
	test_extra_boards()
	test_play_nudges()
	var g0 := GameState.new(["A", "B", "C", "D", "E"], 1)

	# Setup phase deals tickets in order
	check(g0.phase == "setup" and g0.pending_tickets.size() == 3 and g0.min_keep == 2, "setup offers 3, keep 2")
	check(g0.keep_tickets([0]) != "", "must keep two at start")
	check(g0.keep_tickets([0, 1]) == "" and g0.current == 1, "keep advances setup")
	for i in 4:
		g0.keep_tickets([0, 1, 2])
	check(g0.phase == "play" and g0.current == 0, "setup ends in play")
	check(g0.players[4].tickets.size() == 3, "all tickets kept")
	test_assisted_opening()
	test_bird_board_renames()

	# Claiming and scoring: two routes that share a city
	var r1: Dictionary = MapData.ROUTES[0]
	var r2: Dictionary = {}
	for r in MapData.ROUTES:
		if r != r1 and (r.a == r1.a or r.a == r1.b or r.b == r1.a or r.b == r1.b):
			r2 = r
			break
	var shared: String = r1.a if (r1.a == r2.a or r1.a == r2.b) else r1.b
	var end1: String = r1.b if shared == r1.a else r1.a
	var end2: String = r2.b if shared == r2.a else r2.a
	var g := play_state()
	check(claim_for(g, r1.a, r1.b) == "", "claim route")
	check(g.players[0].score == MapData.ROUTE_POINTS[r1.length] and g.current == 1, "scored and turn advanced")
	g.current = 0
	check(claim_for(g, r1.a, r1.b) == "already claimed", "no double claim")
	check(claim_for(g, r2.a, r2.b) == "", "claim second route")
	check(g.players[0].trains == GameState.TRAINS_BY_PLAYERS[g.players.size()] - r1.length - r2.length, "trains deducted")
	g.players[0].tickets = [{"a": end1, "b": end2, "points": 5}]
	check(g.is_connected_by(0, end1, end2), "ticket connected via claimed routes")
	check(not g.is_connected_by(0, end1, "Far Rockaway") or end2 == "Far Rockaway", "not connected")
	check(g.longest_path(0) == r1.length + r2.length, "longest path")
	check(g.plan_path(0, end1, end2).cost == 0, "own routes are free in plan_path")

	# Wilds substitute
	var r3: Dictionary = {}
	for r in MapData.ROUTES:
		if r != r1 and r != r2:
			r3 = r
			break
	g.current = 1
	check(claim_for(g, r3.a, r3.b, "wild") == "", "wilds substitute")
	check(g.players[1].hand["wild"] == 0, "wilds spent")
	g.current = 1
	var saved_hand: Dictionary = g.players[1].hand.duplicate()
	var ri3: int = MapData.ROUTES.find(r3)
	g.players[1].hand = {"red": 1, "blue": 0, "wild": 3}
	check(g.wilds_needed(ri3, "red") == r3.length - 1, "wilds_needed counts only the shortfall")
	g.players[1].hand = {"red": 9, "wild": 3}
	check(g.wilds_needed(ri3, "red") == 0, "no wilds needed with enough colored cards")
	g.players[1].hand = saved_hand
	g.current = 1
	g.players[1].hand = {}
	var r4: Dictionary = MapData.ROUTES[MapData.ROUTES.size() - 1]
	check(g.claim_route(MapData.ROUTES.size() - 1, "red") != "", "reject empty hand")

	# Drawing rules
	g = play_state()
	g.face_up[0] = "wild"
	check(g.draw_face_down() == "" and g.current == 0, "first draw keeps turn")
	check(g.draw_face_up(0) != "", "face-up wild not allowed as second draw")
	check(g.claim_route(0, "red") != "", "cannot claim after drawing")
	check(g.draw_face_down() == "" and g.current == 1, "second draw ends turn")
	g.face_up[2] = "wild"
	check(g.draw_face_up(2) == "" and g.current == 0, "face-up wild is the whole turn")

	# Ticket draw mid-game
	g = play_state()
	var before := g.ticket_deck.size()
	check(g.draw_tickets() == "" and g.pending_tickets.size() == 3 and g.min_keep == 1, "draw 3 keep 1")
	check(g.keep_tickets([]) != "", "must keep one")
	check(g.keep_tickets([1]) == "" and g.current == 1, "keep ends turn")
	check(g.ticket_deck.size() == before - 1, "returned tickets go back to the deck")

	# Ticket colors are fixed per ticket: distinct within an offer, and they survive keeping
	g = play_state()
	g.draw_tickets()
	var cis: Array = g.pending_tickets.map(func(t): return t.ci)
	check(cis[0] != cis[1] and cis[1] != cis[2] and cis[0] != cis[2], "offered tickets get distinct colors")
	g.keep_tickets([1, 2])
	check(g.players[0].tickets[0].ci == cis[1] and g.players[0].tickets[1].ci == cis[2], "kept tickets keep their offered colors")
	g.current = 0
	g.draw_tickets()
	check(not g.pending_tickets.any(func(t): return t.ci == cis[1] or t.ci == cis[2]), "new offers avoid colors already held")

	# End game trigger: trigger player plus everyone else gets a last turn
	g = play_state(3)
	g.players[0].trains = 2
	g.pass_turn()
	check(g.phase == "play" and g.end_remaining == 3, "end triggered")
	g.pass_turn()
	g.pass_turn()
	check(g.phase == "play", "still going")
	g.pass_turn()
	check(g.phase == "over", "game over after final round")

	# Bots can finish full games
	var total_turns := 0
	var done_tickets := 0
	var all_tickets := 0
	for seed_value in 30:
		var gs := GameState.new(["A", "B", "C", "D", "E"], seed_value)
		var guard := 0
		while gs.phase != "over" and guard < 2000:
			Bot.take_turn(gs)
			guard += 1
		check(gs.phase == "over", "bot game %d finished" % seed_value)
		total_turns += gs.turn_count
		var scores := gs.final_scores()
		check(scores.size() == 5, "scores for all players")
		for s in scores:
			done_tickets += s.done
			all_tickets += gs.players[s.player].tickets.size()
	print("avg turns per bot game: ", total_turns / 30, "  tickets completed: ", done_tickets, "/", all_tickets)

	# Every bot level finishes games on every board, and stays legal on both draws of a turn
	for level in Bot.LEVELS:
		for board_id in MapData.BOARDS:
			for seed_value in 3:
				var lg := GameState.new(["A", "B", "C"], 100 + seed_value, false, board_id)
				for p in lg.players:
					p["level"] = level
				var guard := 0
				while lg.phase != "over" and guard < 2000:
					Bot.take_turn(lg)
					check(["up", "down", "claim", "tickets", "pass"].has(Bot.last_event.kind), "%s bot reports a known move" % level)
					guard += 1
				check(lg.phase == "over", "%s bots finish a game on %s (seed %d)" % [level, board_id, seed_value])
				check(not lg.claimed.is_empty(), "%s bots claim track on %s" % [level, board_id])
	var mixed := GameState.new(["A", "B", "C", "D"], 5)
	for i in Bot.LEVELS.size():
		mixed.players[i]["level"] = Bot.LEVELS[i]
	check(Bot.level_of(mixed, 0) == Bot.EASY and Bot.level_of(mixed, 3) == Bot.HARD, "each bot keeps its own level")
	check(Bot.level_of(GameState.new(["A", "B"], 5), 1) == Bot.REGULAR, "bots without a level play the original way")
	var restored_levels := GameState.from_dict(mixed.to_dict())
	check(restored_levels.players[3].level == Bot.HARD, "bot levels survive a save")

	# High score file (written to a throwaway path, never the real one)
	HighScore.path = "user://test_highscore.cfg"
	DirAccess.remove_absolute(HighScore.path)
	check(HighScore.saved_bots() == 1, "new players default to one bot")
	HighScore.save_bots(3)
	check(HighScore.saved_bots() == 3, "bot selection is saved before any game is played")
	check(HighScore.saved_bot_level() == Bot.REGULAR, "new players start with the original bots")
	HighScore.save_bot_level(Bot.HARD)
	check(HighScore.saved_bot_level() == Bot.HARD, "bot level is saved")
	check(HighScore.saved_bot_levels() == [Bot.HARD], "before bots had their own levels, the one level carries over")
	HighScore.save_bot_levels([Bot.EASY, Bot.HARD, Bot.MEDIUM])
	check(HighScore.saved_bot_levels() == [Bot.EASY, Bot.HARD, Bot.MEDIUM], "each bot's level is saved")
	check(HighScore.best().is_empty(), "no high score before any game")
	check(HighScore.submit(40, 2, "Sam") == 1, "first score is a record")
	check(HighScore.best().score == 40 and HighScore.best().bots == 2, "record is stored")
	check(HighScore.best().name == "Sam", "name is stored")
	check(HighScore.submit(40, 2, "Kim", ["Ada", "Bo"]) == 2, "a tie ranks below the earlier finish")
	check(HighScore.top()[1].opponents == ["Ada", "Bo"], "opponent names are stored")
	check(HighScore.submit(25, 2, "Lou") == 3, "a lower score takes the next place")
	check(HighScore.best().score == 40 and HighScore.best().name == "Sam", "record survives lower scores")
	check(HighScore.submit(55, 4, "Ana") == 1 and HighScore.best().name == "Ana", "a higher score takes first place")
	check(HighScore.submit(10, 1, "Solo") == 1, "each number of bots has its own ranking")
	check(HighScore.top().size() == 5, "board lists every finish")
	for i in 12:
		HighScore.submit(100 + i, 1, "p%d" % i)
	check(HighScore.top(1).size() == HighScore.MAX_ENTRIES, "each group is capped at the top 10")
	check(HighScore.top(2).size() == 3 and HighScore.top(4).size() == 1, "a full group does not push out the others")
	check(HighScore.submit(1, 1) == 0, "a score below a full group's top 10 is not recorded")
	check(Activities.LIST.has(Activities.pick()), "an activity is suggested after a game")
	HighScore.save_name("Zed")
	var played_before := HighScore.played_within(30)
	HighScore.clear_board()
	check(HighScore.top().is_empty() and HighScore.saved_name() == "Zed" and HighScore.played_within(30) == played_before, "clearing the board keeps the name and time played")
	check(HighScore.saved_bots() == 3, "clearing the board keeps the saved bot selection")
	HighScore.submit(80, 1, "Manhattan player", [], 0, MapData.MANHATTAN)
	HighScore.submit(90, 1, "State player", [], 0, MapData.STATE)
	check(HighScore.best().is_empty() and HighScore.best(MapData.MANHATTAN).score == 80
		and HighScore.best(MapData.STATE).score == 90, "each map has a separate leaderboard")
	HighScore.clear_board(MapData.STATE)
	check(HighScore.best(MapData.STATE).is_empty() and HighScore.best(MapData.MANHATTAN).score == 80,
		"clearing one map keeps the other leaderboards")
	HighScore.submit(60, 1, "Zed")
	for i in 5:
		HighScore.submit(100 + i, 1, "p%d" % i)
	check(HighScore.saved_name() == "Zed" and HighScore.top().size() == 6, "saving the name keeps the board")
	DirAccess.remove_absolute(HighScore.path)
	HighScore.submit(10, 1, "T", [], 90)
	check(HighScore.top()[0].seconds == 90 and HighScore.total_seconds() == 0, "a finish shows its game time; screen time is logged while playing, not again at the end")
	var board_before := HighScore.top().size()
	HighScore.log_time(45)
	HighScore.log_time(0)
	check(HighScore.total_seconds() == 45 and HighScore.top().size() == board_before, "logged time counts without touching the board")
	var d := HighScore.DAY
	DirAccess.remove_absolute(HighScore.path)
	HighScore.log_time(100, 100 * d)
	HighScore.log_time(10, 110 * d - 100)
	HighScore.log_time(1, 120 * d)
	check(HighScore.played_within(1, 120 * d + 10) == 1, "last 24 hours")
	check(HighScore.played_within(7, 120 * d + 10) == 1 and HighScore.played_within(30, 120 * d + 10) == 111, "7 and 30 day windows")
	check(HighScore.played_today(120 * d + 10) == 1 and HighScore.played_today(120 * d + 2 * d) == 0, "today counts only games since local midnight")
	check(HighScore.played_within(30, 160 * d) == 0, "old games age out")
	HighScore.log_time(5, 160 * d)
	check(HighScore.played_within(30, 160 * d + 1) == 5, "log drops games older than 30 days")
	DirAccess.remove_absolute(HighScore.path)
	for t in range(0, 3600, 15):
		HighScore.log_time(15, 200 * d + t)
	check(HighScore.played_within(1, 200 * d + 3600) == 3600 and HighScore._load().get_value("stats", "log").size() == 4, "an hour logged in small pieces adds up, in one entry per quarter hour")
	check(HighScore.format_time(45) == "45s" and HighScore.format_time(450) == "7m 30s" and HighScore.format_time(3900) == "1h 05m", "time formatting")
	DirAccess.remove_absolute(HighScore.path)
	check(HighScore.route_celebration() == "confetti" and HighScore.win_celebration() == "pride_confetti", "route celebration defaults to confetti, winning to trans colors")
	check(HighScore.train_style() == 0, "train style defaults to Big cars")
	HighScore.set_train_style(2)
	check(HighScore.train_style() == 2, "train style persists")
	HighScore.set_train_style(99)
	check(HighScore.train_style() == 0, "an unknown train style falls back to Big cars")
	HighScore.set_route_celebration("sparks")
	HighScore.set_win_celebration("parade")
	check(HighScore.route_celebration() == "sparks" and HighScore.win_celebration() == "parade", "celebration settings persist")
	HighScore.clear_board()
	check(HighScore.route_celebration() == "sparks" and HighScore.win_celebration() == "parade", "clearing leaderboard keeps settings")
	HighScore.set_route_celebration("off")
	HighScore.set_win_celebration("off")
	check(HighScore.route_celebration() == "off" and HighScore.win_celebration() == "off", "celebrations can be turned off")
	HighScore.set_route_celebration("bogus")
	HighScore.set_win_celebration("bogus")
	check(HighScore.route_celebration() == "confetti" and HighScore.win_celebration() == "pride_confetti", "invalid celebration names fall back to the defaults")
	DirAccess.remove_absolute(HighScore.path)

	var fx := CelebrationFx.new()
	fx.play_route([[Vector2(10, 10), Vector2(60, 10)]], 7, "confetti", Color("32cd32"))
	check(fx._particles.size() > 0 and fx._badges.size() == 1, "confetti route celebration spawns particles and score badge")
	fx.clear_all()
	fx.play_route([[Vector2(10, 10), Vector2(60, 10)]], 4, "off", Color("32cd32"))
	check(fx._particles.is_empty() and fx._badges.is_empty(), "off route celebration spawns nothing")
	check(CelebrationFx.VICTORY_STYLES.size() == 10, "ten end-of-game celebrations")
	var fireworks_kinds := 0
	for style in CelebrationFx.VICTORY_STYLES:
		fx.clear_all()
		fx.start_victory(style, Color("32cd32"))
		check(fx._victory_mode != "" and (fx._particles.size() > 0 or fx._rings.size() > 0), "celebration %s starts with something on screen" % style)
		if fx._victory_mode in ["fireworks", "finale"]:
			fireworks_kinds += 1
	check(fireworks_kinds == 4, "four of the ten are fireworks")
	fx.clear_all()
	fx.start_victory("pride_confetti", Color("32cd32"))
	check(fx._palette == CelebrationFx.TRANS_PRIDE, "trans pride confetti uses light blue, pink and white")
	var rings_before := fx._rings.size()
	fx.burst_fireworks()
	check(fx._rings.size() == rings_before + 3, "the hidden spot sets off three more fireworks")
	fx.free()
	check(CelebrationFx.VICTORY_STYLES.has(CelebrationFx.random_victory_style()), "a random celebration is one of the ten")
	check(load("res://scenes/main.gd") != null, "main.gd compiles cleanly")

	# The game-over card's printed lines, like the numbers on the back of a MetroCard
	var when := {"year": 2026, "month": 12, "day": 7, "hour": 16, "minute": 5}
	check(WinCard.WORDINGS.size() == 4, "four ways the card can read")
	check(WinCard.printed_lines(0, 47, 9, when) == ["PLAYED     47 MIN", "12/07/26   4:05 PM"], "ride's over prints minutes, date and time")
	check(WinCard.printed_lines(1, 47, 9, when) == ["EXPIRES       TODAY", "0047 MIN    12072026"], "transfer prints like an expiry date and card number")
	check(WinCard.printed_lines(2, 47, 9, when) == ["BALANCE      0 MIN", "USED 47     12/07/26"], "card empty prints a zero balance")
	check(WinCard.printed_lines(3, 47, 9, when) == ["LAST STOP   12/07/26", "47 MIN      9 ROUTES"], "last stop prints minutes and routes")
	check(WinCard.printed_lines(0, 5, 0, {"year": 2026, "month": 1, "day": 1, "hour": 0, "minute": 0})[1] == "01/01/26   12:00 AM", "midnight prints as 12 AM")
	var area := Rect2(0, 0, 667, 375)
	check(MatchReview.printed_lines(67, 0, false, 5, when) == ["SCORE      67 POINTS", "1ST OF 5    12/07/26"], "score details prints points, place and date")
	check(MatchReview.printed_lines(102, 1, true, 5, when) == ["SCORE     102 POINTS", "TIED 2ND    12/07/26"], "score details prints a tie")
	var cr := WinCard.card_rect(area)
	check(area.encloses(cr) and cr.position.x >= WinCard.SIDE_ROOM - 0.5, "the card fits a small phone with room for the close button")
	var wc := WinCard.new()
	wc._ask_leave("https://en.wikipedia.org/wiki/Grand_Central_Terminal")
	check(wc.leave_warning_showing(), "the fact link first warns that it leaves the game")
	wc._close_leave()
	check(not wc.leave_warning_showing(), "Stay closes the warning without leaving")
	wc.free()

	# Bots report what they did, for the UI
	var eg := GameState.new(["A", "B", "C"], 11)
	var kinds := {}
	for i in 60:
		if eg.phase == "over":
			break
		var turn_before := eg.draws_this_turn
		Bot.take_turn(eg)
		var ev: Dictionary = Bot.last_event
		kinds[ev.kind] = true
		check(["up", "down", "claim", "tickets", "pass"].has(ev.kind), "bot event kind is known")
		if ev.kind == "up":
			check(MapView.CARD_COLORS.has(ev.color), "face-up event names its color")
		if ev.kind == "claim":
			check(ev.has("a") and ev.has("b") and ev.points > 0, "claim event names the route and points")
	check(kinds.has("tickets") and kinds.has("down") or kinds.has("up"), "bots report tickets and card draws")

	# The replay map must show a contiguous, owned trail worth exactly what the score counted.
	for score in eg.final_scores():
		var trail: Dictionary = score.trail
		var used := {}
		var stop: String = trail.from
		var length := 0
		for ri in trail.routes:
			var track: Dictionary = eg.board.routes[ri]
			check(not used.has(ri) and eg.claimed[ri] == score.player, "longest trail uses each owned route at most once")
			check(stop == track.a or stop == track.b, "longest trail is contiguous")
			stop = track.b if stop == track.a else track.a
			used[ri] = true
			length += track.length
		check(length == score.longest_len and stop == trail.to, "the map trail matches the scoring length and endpoint")

	# Saved game: round-trips exactly, and play carries on identically from the copy
	SavedGame.path = "user://test_savegame.dat"
	SavedGame.clear()
	check(SavedGame.load_game().is_empty(), "no save yet")
	var sg := GameState.new(["A", "B", "C"], 7)
	sg.keep_tickets([0, 1])
	sg.keep_tickets([0, 1])
	sg.keep_tickets([0, 1])
	sg.phase = "play"
	sg.current = 0
	Bot.take_turn(sg)
	SavedGame.save(sg, {"elapsed": 42})
	var loaded := SavedGame.load_game()
	check(not loaded.is_empty() and loaded.extra.elapsed == 42, "save loads")
	var cp: GameState = loaded.game
	check(cp.to_dict() == sg.to_dict(), "loaded game matches the saved one")
	check(cp.claimed.keys() == sg.claimed.keys() and cp.players[0].tickets == sg.players[0].tickets, "claims and tickets survive")
	for i in 12:
		Bot.take_turn(sg)
		Bot.take_turn(cp)
	check(cp.to_dict() == sg.to_dict(), "a resumed game plays on identically (deck order and rng restored)")
	cp.phase = "over"
	SavedGame.save(cp, {})
	check(SavedGame.load_game().is_empty(), "a finished game is not resumed")
	SavedGame.clear()
	check(not FileAccess.file_exists(SavedGame.path), "clear removes the save")

	# Online play: a game sent between browsers after every move arrives exactly as it left, and two copies
	# kept in step that way play a whole game to the same end.
	var host := GameState.new(["Host", "Friend", "Ada"], 21)
	var msg := NetCodec.decode(NetCodec.encode({"t": "start", "rev": 1, "seat": 1, "game": host.to_dict(), "colors": [Color.RED, Color.BLUE, Color.GREEN]}))
	check(msg.t == "start" and msg.colors[1] == Color.BLUE, "a start message survives the trip")
	var friend := NetCodec.game_from(msg)
	check(friend != null and friend.to_dict() == host.to_dict(), "the friend's copy of the game matches the host's")
	var steps := 0
	while host.phase != "over" and steps < 2000:
		var mover: GameState = friend if host.current == 1 else host  # the friend's browser plays seat 1
		Bot.take_turn(mover)
		var sent := NetCodec.decode(NetCodec.encode({"t": "state", "rev": steps + 2, "game": mover.to_dict()}))
		var arrived := NetCodec.game_from(sent)
		if mover == friend:
			host = arrived
		else:
			friend = arrived
		steps += 1
	check(host.phase == "over" and host.to_dict() == friend.to_dict(), "an online game played by passing the state stays in step to the end")
	check(typeof(host.claimed.keys()[0]) == TYPE_INT, "claimed routes keep int keys over the wire")
	check(NetCodec.decode("not a message").is_empty() and NetCodec.decode("").is_empty(), "junk text is no message")
	check(NetCodec.game_from({"game": {"players": "x"}}) == null, "a malformed game is refused")
	var bad := host.to_dict()
	bad.current = 9
	check(NetCodec.game_from({"game": bad}) == null, "a game whose current player doesn't exist is refused")

	# Saves from older builds still load after an update
	var v1 := sg.to_dict()  # a version 1 save had no claimed_routes
	_write_save({"version": 1, "game": v1, "extra": {}})
	loaded = SavedGame.load_game()
	check(not loaded.is_empty() and loaded.game.claimed == sg.claimed, "a version 1 save still loads with its claims")
	# Brooklyn before PLG: adding a neighborhood renumbered the routes, so old route numbers must be read against the old map
	var old_routes := MapData._build_routes(SaveMigration.BROOKLYN_CITIES_V1, 330.0, 46.0, 6)
	var bk := GameState.new(["A", "B"], 3, false, MapData.BROOKLYN)
	check(old_routes.size() != bk.board.routes.size() or old_routes != bk.board.routes, "PLG changed Brooklyn's route list")
	var old_claims := {}
	var want := []
	for pass_bh in [true, false]:  # routes at Brooklyn Heights first, then a few others
		for i in old_routes.size():
			var r: Dictionary = old_routes[i]
			var at_bh: bool = r.a == "Brooklyn Heights" or r.b == "Brooklyn Heights"
			if at_bh == pass_bh and not old_claims.has(i) and want.size() < 6 and (pass_bh or i % 4 == 1):
				old_claims[i] = want.size() % 2
				want.append([SaveMigration.rename(r.a), SaveMigration.rename(r.b), old_claims[i]])
	var bd := bk.to_dict()
	bd.claimed = old_claims
	for list in [bd.ticket_deck, bd.pending_tickets, bd.players[0].tickets, bd.players[1].tickets]:
		for j in range(list.size() - 1, -1, -1):
			var t: Dictionary = list[j]
			if t.a == "Prospect Lefferts Gardens" or t.b == "Prospect Lefferts Gardens":
				list.remove_at(j)  # PLG didn't exist yet
				continue
			for k in ["a", "b"]:
				if t[k] == "BK Heights":
					t[k] = "Brooklyn Heights"
	var bh_found := false
	for t in bd.ticket_deck + bd.pending_tickets + bd.players[0].tickets + bd.players[1].tickets:
		bh_found = bh_found or t.a == "Brooklyn Heights" or t.b == "Brooklyn Heights"
	check(bh_found, "an old Brooklyn save names Brooklyn Heights somewhere")
	_write_save({"version": 1, "game": bd, "extra": {}})
	loaded = SavedGame.load_game()
	check(not loaded.is_empty(), "an old Brooklyn save (before PLG) still loads")
	if not loaded.is_empty():
		var lg: GameState = loaded.game
		check(lg.claimed.size() == want.size(), "every old claim is kept")
		for w in want:
			var found := -1
			for i in lg.board.routes.size():
				var r: Dictionary = lg.board.routes[i]
				if (r.a == w[0] and r.b == w[1]) or (r.a == w[1] and r.b == w[0]):
					found = i
			check(found >= 0 and lg.claimed.get(found, -1) == w[2], "old claim %s-%s lands on the same route today" % [w[0], w[1]])
		for t in lg.ticket_deck + lg.pending_tickets + lg.players[0].tickets + lg.players[1].tickets:
			check(lg.board.cities.has(t.a) and lg.board.cities.has(t.b), "every ticket names a neighborhood on today's map")
		for i in 8:
			lg.phase = "play" if lg.phase == "setup" else lg.phase
			Bot.take_turn(lg)  # and it plays on
		# a migrated game saves as version 2 and round-trips
		SavedGame.save(lg, {})
		var again := SavedGame.load_game()
		check(not again.is_empty() and again.game.claimed == lg.claimed, "a migrated game saves and loads again")
	# a version 2 save whose claimed route no longer exists isn't resumed, and the player is told
	var gone := sg.to_dict()
	gone["claimed_routes"] = [["Atlantis", "Harlem", 0]]
	_write_save({"version": 2, "game": gone, "extra": {}})
	check(SavedGame.load_game().is_empty() and SavedGame.dropped_old_game, "a save that can't be matched to today's map is dropped safely")
	check(not FileAccess.file_exists(SavedGame.path), "the unusable save is cleared")
	_write_save({"version": 99, "game": sg.to_dict(), "extra": {}})
	check(SavedGame.load_game().is_empty() and FileAccess.file_exists(SavedGame.path), "a save from a newer build is left alone")
	SavedGame.clear()

	print("tests done, failures: ", failures)
	quit(1 if failures > 0 else 0)


func _write_save(data: Dictionary) -> void:
	var f := FileAccess.open(SavedGame.path, FileAccess.WRITE)
	f.store_var(data)
	f.close()
