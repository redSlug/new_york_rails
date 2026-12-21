extends SceneTree
## Online play end to end, without a browser: two copies of the real game screen linked by FakeOnline.
## The host invites, the friend opens the link, and both play whole games (the moves are chosen by the
## bot code, standing in for the two people tapping). Run: godot --headless --path . --script tests/test_online.gd

const FakeOnline := preload("res://tests/fake_online.gd")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func make_player(hosts: Dictionary) -> Node:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	var fake = FakeOnline.new()
	fake.hosts = hosts
	m.online.queue_free()
	m.online = fake
	m.add_child(fake)
	fake.opened.connect(m._on_net_opened)
	fake.connected.connect(m._on_net_connected)
	fake.received.connect(m._on_net_received)
	fake.closed.connect(m._on_net_closed)
	fake.failed.connect(m._on_net_failed)
	fake.shared.connect(m._on_net_shared)
	fake.waiting.connect(m._on_net_waiting)
	fake.pasted.connect(m._on_net_pasted)
	return m


func frames(n: int) -> void:
	for i in n:
		await process_frame


# Plays the turn of whichever screen is waiting on its person, the way the buttons do.
func play_one(players: Array) -> bool:
	for m in players:
		if m.g == null or m.busy or m.g.phase == "over" or m.g.current != m.HUMAN:
			continue
		var choosing: bool = not m.g.pending_tickets.is_empty()
		Bot.take_turn(m.g)
		if choosing:
			m._close_ticket_picker()
		m.busy = false
		m._advance()
		return true
	return false


func play_to_end(players: Array, max_steps: int) -> int:
	var steps := 0
	while steps < max_steps:
		if players.all(func(m) -> bool: return m.g != null and m.g.phase == "over"):
			break
		if not play_one(players):
			await frames(1)
		else:
			await frames(2)
		steps += 1
	return steps


func _initialize() -> void:
	run()


func run() -> void:
	root.size = Vector2i(1440, 900)  # headless starts with no window size, which the map can't lay out in
	await process_frame  # the tree finishes starting up before scenes added to it get _ready
	create_timer(300.0, true, false, true).timeout.connect(func() -> void:
		print("FAIL: online tests timed out")
		quit(1))
	SavedGame.path = "user://test_online_save.dat"
	SavedGame.clear()
	HighScore.path = "user://test_online_highscore.cfg"
	if FileAccess.file_exists(HighScore.path):
		DirAccess.remove_absolute(HighScore.path)
	# The frame budget must give the bot's SceneTreeTimers time to fire on fast headless runners.
	Engine.max_fps = 120
	Engine.time_scale = 40.0  # the host's bots wait between moves; don't wait for real

	var hosts := {}
	var host: Node = make_player(hosts)
	var friend: Node = make_player(hosts)
	await frames(3)

	# The host invites; the link carries the room code.
	host.setup_name = "Brad"
	host._host_friend_game()
	await frames(3)
	check(host.net_screen == "invite" and host.net_code != "", "hosting shows the invite with a room code")
	check(host.online.link(host.net_code).ends_with("?room=" + host.net_code), "the invite link carries the room code")

	# A wrong code says so instead of hanging.
	friend._join_friend("NOPE")
	await frames(3)
	check(friend.net_screen == "joining" and friend.net_status.contains("isn't open"), "a dead link explains itself")

	# Codes typed or pasted by hand (net_test.js checks the real codes: five capitals and digits, none that look alike).
	check(Online.room_from("k7qxr") == "K7QXR" and Online.room_from(" K7-QXR ") == "K7QXR", "a typed code is tidied: any case, spaces and dashes")
	check(Online.room_from("Play with me: https://redslug.github.io/new_york_rails_play/?room=K7QXR&x=1") == "K7QXR", "a whole pasted link gives its code")

	# "Join with a code": a paste with nothing useful says so; a pasted link joins its room.
	friend._show_join_code()
	await frames(2)
	check(friend.net_screen == "code" and friend.overlay != null, "Join with a code opens a box to type in")
	friend.online.clipboard = ""  # an empty clipboard, or the browser said no
	friend.online.paste()
	await frames(3)
	check(friend.net_screen == "code" and friend.net_status.contains("Nothing to paste"), "pasting something that isn't a code says so")
	friend._join_typed("")
	await frames(2)
	check(friend.net_status.contains("Type the code"), "Join with an empty box asks for the code")
	friend.online.clipboard = "https://example.test/?room=gone1"
	friend.online.paste()
	await frames(3)
	check(friend.net_screen == "joining" and friend.net_code == "GONE1", "a pasted link joins its room")

	# The bug from real play: the host's phone has the game in the background (sending the link) when the
	# friend types the code. The friend waits instead of being told the game is gone, and gets in when the host is back.
	friend._build_setup()
	friend.setup_name = "Sam"
	host.online.away = true
	friend._show_join_code()
	await frames(2)
	friend.net_typed = " " + host.net_code.to_lower() + " "
	friend._join_typed(friend.net_typed)
	await frames(3)
	check(friend.net_screen == "joining" and friend.net_status.contains("Still trying"), "the host is away: the friend keeps trying (%s)" % friend.net_status)
	check(not friend.net_on, "not linked while the host is away")
	host.online.come_back()
	await frames(6)
	check(host.net_on and friend.net_on, "both are linked")
	check(host.g != null and friend.g != null and host.g.players.size() == 2, "a two-player game started")
	check(friend.HUMAN == 1 and host.HUMAN == 0, "the friend plays seat 1, the host seat 0")
	check(host.g.players[1].name == "Sam" and friend.g.players[0].name == "Brad", "each sees the other's name")
	check(host.g.to_dict() == friend.g.to_dict(), "both screens start from the same game")
	check(friend.map_view.player_colors == host.map_view.player_colors, "both screens use the same colors")

	var steps := await play_to_end([host, friend], 3000)
	check(host.g.phase == "over" and friend.g.phase == "over", "the online game reaches the end (%d steps)" % steps)
	check(host.g.to_dict() == friend.g.to_dict(), "both screens end on the same game")
	check(host.overlay != null and friend.overlay != null, "both see the game-over screen")
	check(HighScore.best(host.g.board_id).is_empty(), "an online game stays off the leaderboard")
	check(not FileAccess.file_exists(SavedGame.path), "an online game isn't saved over a solo one")

	# Rematch from the game-over screen, this time with a bot that the host's browser plays.
	host.net_bots = 1
	host._start_game({"name": host.g.players[1].name})
	await frames(4)
	check(friend.g.players.size() == 3 and friend.g.turn_count == 0, "the friend gets the rematch, with the bot")
	steps = await play_to_end([host, friend], 6000)
	check(host.g.phase == "over" and host.g.to_dict() == friend.g.to_dict(), "a game with a bot stays in step to the end (%d steps)" % steps)
	check(not friend.bot_log.is_empty(), "the friend sees what the bot did")

	# The friend drops out mid-game: the host is told, and a bot can take over their seat.
	host.net_bots = 0
	host._start_game({"name": "Sam"})
	await frames(4)
	for i in 12:
		play_one([host, friend])
		await frames(2)
	friend._leave_online()
	await frames(3)
	check(not host.net_on and host.overlay != null, "the host is told the friend left")
	host.remote_seats = {}
	host._close_overlay()
	host.busy = false
	host._advance()
	steps = await play_to_end([host], 3000)
	check(host.g.phase == "over", "a bot finishes the game for the friend who left")

	Engine.time_scale = 1.0
	SavedGame.clear()
	if FileAccess.file_exists(HighScore.path):
		DirAccess.remove_absolute(HighScore.path)
	print("online tests done, failures: ", failures)
	quit(1 if failures > 0 else 0)
