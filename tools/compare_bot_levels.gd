extends SceneTree
## Plays bot levels against each other and prints how often each wins.
##
##   godot --headless --script tools/compare_bot_levels.gd
##   godot --headless --script tools/compare_bot_levels.gd -- --seeds=50 --board=brooklyn
##   godot --headless --script tools/compare_bot_levels.gd -- --levels=medium,hard
##
## Two-player matches: every pair of levels, on every board, swapping seats on each seed so going
## first evens out. Then, with three or more levels, a game with one bot of each, seats rotated each game.
## One JSON line per group. Ties count as half a win for each.

var seeds := 20
var selected_board := ""
var levels: Array = Bot.LEVELS


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seeds="):
			seeds = int(argument.get_slice("=", 1))
		elif argument.begins_with("--levels="):
			levels = Array(argument.get_slice("=", 1).split(","))
		elif argument.begins_with("--board="):
			selected_board = argument.get_slice("=", 1)
		else:
			push_error("Unknown argument: " + argument)
			quit(2)
			return
	var boards: Array = MapData.BOARDS.keys() if selected_board == "" else [selected_board]
	for i in levels.size():
		for j in range(i + 1, levels.size()):
			var a: String = levels[i]
			var b: String = levels[j]
			var totals := _new_totals([a, b])
			for board_id in boards:
				for s in seeds:
					_play(board_id, [a, b], s, totals)
					_play(board_id, [b, a], s, totals)
			_print("2p", boards, totals)
	if levels.size() < 3:
		quit()
		return
	var all_totals := _new_totals(levels)
	for board_id in boards:
		for s in seeds:
			var seats := levels.duplicate()
			for r in s % seats.size():
				seats.push_back(seats.pop_front())
			_play(board_id, seats, s, all_totals)
	_print("4p", boards, all_totals)
	quit()


func _new_totals(levels: Array) -> Dictionary:
	var t := {}
	for level in levels:
		t[level] = {"games": 0, "wins": 0.0, "score": 0, "tickets_done": 0, "tickets_held": 0}
	return t


func _play(board_id: String, seats: Array, game_seed: int, totals: Dictionary) -> void:
	var names := range(seats.size()).map(func(i): return "P%d" % i)
	var g := GameState.new(names, game_seed * 7919 + seats.size(), false, board_id)
	for i in seats.size():
		g.players[i]["level"] = seats[i]
	var guard := 0
	while g.phase != "over" and guard < GameState.MAX_TURNS * 3:
		Bot.take_turn(g)
		guard += 1
	var scores := g.final_scores()
	var best := -INF
	for s in scores:
		best = maxf(best, s.total)
	var winners := scores.filter(func(s): return s.total == best).size()
	for s in scores:
		var t: Dictionary = totals[seats[s.player]]
		t["games"] += 1
		t["score"] += s.total
		t["tickets_done"] += s.done
		t["tickets_held"] += g.players[s.player].tickets.size()
		if s.total == best:
			t["wins"] += 1.0 / winners


func _print(kind: String, boards: Array, totals: Dictionary) -> void:
	var out := {"match": kind, "boards": boards, "seeds_per_board": seeds}
	for level in totals:
		var t: Dictionary = totals[level]
		out[level] = {
			"win_rate": snappedf(t.wins / t.games, 0.001),
			"avg_score": snappedf(float(t.score) / t.games, 0.1),
			"tickets_done": "%d/%d" % [t.tickets_done, t.tickets_held],
		}
	print(JSON.stringify(out))
