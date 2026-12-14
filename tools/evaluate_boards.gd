extends SceneTree

const DEFAULT_SEEDS := 30

var seeds := DEFAULT_SEEDS
var selected_board := ""
var opening := ""
var failures := 0


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--board="):
			selected_board = argument.get_slice("=", 1)
		elif argument.begins_with("--seeds="):
			seeds = int(argument.get_slice("=", 1))
		elif argument.begins_with("--opening="):
			opening = argument.get_slice("=", 1)
		else:
			push_error("Unknown argument: " + argument)
			quit(2)
			return
	if seeds < 1 or (selected_board != "" and not MapData.BOARDS.has(selected_board)) or opening not in ["", "random", "assisted"]:
		push_error("Use --seeds=N, --board=" + "|".join(MapData.BOARDS.keys()) + ", or --opening=random|assisted.")
		quit(2)
		return

	for board_id: String in MapData.BOARDS:
		if selected_board != "" and selected_board != board_id:
			continue
		_report_map(board_id)
		for players in range(2, 6):
			if opening != "assisted":
				_simulate(board_id, players, false)
			if opening != "random":
				_simulate(board_id, players, true)
	quit(1 if failures else 0)


func _report_map(board_id: String) -> void:
	var game := GameState.new(["A", "B"], 0, false, board_id)
	var tickets := game.pending_tickets + game.ticket_deck
	var lengths := {}
	var worst_cuts := []
	var max_cut := 0
	for i in game.board.routes.size():
		var route: Dictionary = game.board.routes[i]
		lengths[route.length] = lengths.get(route.length, 0) + 1
		game.claimed[i] = 1
		var disconnected := 0
		for ticket in tickets:
			if game.plan_path(0, ticket.a, ticket.b).cost < 0:
				disconnected += 1
		if disconnected > max_cut:
			max_cut = disconnected
			worst_cuts.clear()
		if disconnected == max_cut and disconnected > 0:
			worst_cuts.append([route.a, route.b])
		game.claimed.erase(i)
	print(JSON.stringify({
		"board": board_id, "cities": game.board.cities.size(), "route_lengths": lengths,
		"eligible_tickets": tickets.size(), "max_tickets_cut_by_one_route": max_cut, "worst_cuts": worst_cuts,
		"random_offers_with_two_shared_spaces": _count_overlapping_offers(game, tickets),
	}))


func _count_overlapping_offers(game: GameState, tickets: Array) -> Dictionary:
	var paths := tickets.map(func(ticket): return game.plan_path(-1, ticket.a, ticket.b).routes)
	var overlapping_pairs := {}
	for i in paths.size():
		for j in range(i + 1, paths.size()):
			var shared := 0
			for route_index in paths[i]:
				if route_index in paths[j]:
					shared += game.board.routes[route_index].length
			if shared >= 2:
				overlapping_pairs[Vector2i(i, j)] = true
	var offers := 0
	var qualifying := 0
	for i in paths.size():
		for j in range(i + 1, paths.size()):
			for k in range(j + 1, paths.size()):
				offers += 1
				if Vector2i(i, j) in overlapping_pairs or Vector2i(i, k) in overlapping_pairs or Vector2i(j, k) in overlapping_pairs:
					qualifying += 1
	return {"qualifying": qualifying, "total": offers}


func _simulate(board_id: String, players: int, assisted: bool) -> void:
	var names := range(players).map(func(i): return "P%d" % i)
	var turns: Array[int] = []
	var claimed := 0
	var blocked := 0
	var completed := 0
	var held := 0
	var cap := 0
	var passes := 0
	var seat_scores := []
	seat_scores.resize(players)
	seat_scores.fill(0)
	var suggested_pairs := {}
	for game_seed in seeds:
		var game := GameState.new(names, game_seed, assisted, board_id)
		if assisted:
			var pair := [game.pending_tickets[0], game.pending_tickets[1]].map(
				func(ticket): return "%s → %s" % [ticket.a, ticket.b])
			pair.sort()
			var key := " / ".join(pair)
			suggested_pairs[key] = suggested_pairs.get(key, 0) + 1
			game.keep_tickets([0, 1])
		var actions := 0
		while game.phase != "over" and actions < GameState.MAX_TURNS * 3:
			Bot.take_turn(game)
			if Bot.last_event.get("kind") == "pass":
				passes += 1
			actions += 1
		if game.phase != "over":
			push_error("%s with %d players did not finish on seed %d" % [board_id, players, game_seed])
			failures += 1
			continue
		turns.append(game.turn_count)
		claimed += game.claimed.size()
		if game.turn_count == GameState.MAX_TURNS:
			cap += 1
		for score in game.final_scores():
			seat_scores[score.player] += score.total
			completed += score.done
			for ticket in game.players[score.player].tickets:
				held += 1
				if game.plan_path(score.player, ticket.a, ticket.b).cost < 0:
					blocked += 1
	if turns.is_empty():
		return
	turns.sort()
	var n := turns.size()
	var pairs := suggested_pairs.keys()
	pairs.sort_custom(func(a, b): return suggested_pairs[a] > suggested_pairs[b])
	var summary := {
		"board": board_id, "players": players, "opening": "assisted" if assisted else "random",
		"games": n, "median_turns": (turns[(n - 1) >> 1] + turns[n >> 1]) / 2.0,
		"p90_turns": turns[ceili(n * 0.9) - 1], "turn_cap": cap, "passes": passes,
		"completed_tickets": completed, "blocked_tickets": blocked, "held_tickets": held,
		"average_claimed": claimed / float(n), "average_score_by_seat": seat_scores.map(func(total): return total / float(n)),
	}
	if assisted:
		summary["unique_suggested_pairs"] = pairs.size()
		summary["most_common_pair"] = pairs[0]
		summary["most_common_pair_games"] = suggested_pairs[pairs[0]]
	print(JSON.stringify(summary))
