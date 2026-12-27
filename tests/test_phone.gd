extends SceneTree
## The phone layout at a small phone's size (667x375, sideways): the ticket picker in the bar's place,
## Build before a tap claims a route, a ticket chip zooming onto its cities, double-tap zoom,
## names staying beside their stops, and how much of the screen the map gets.
## Run: godot --headless --path . --script tests/test_phone.gd

var failures := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("FAIL: ", msg)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	run()


func click(m: Node, pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		m.map_view._gui_input(ev)


func run() -> void:
	create_timer(120.0, true, false, true).timeout.connect(func() -> void:
		print("FAIL: phone tests timed out")
		quit(1))
	for size in [Vector2i(667, 375), Vector2i(844, 390)]:
		await phone_at(size)
	for size in [Vector2i(667, 375), Vector2i(390, 844)]:
		await match_review_at(size)
	await screen_time()
	print("phone tests done, failures: ", failures)
	quit(1 if failures > 0 else 0)


func phone_at(screen: Vector2i) -> void:
	await process_frame
	root.size = screen
	await process_frame
	SavedGame.path = "user://test_phone_save.dat"
	SavedGame.clear()
	HighScore.path = "user://test_phone_highscore.cfg"
	if FileAccess.file_exists(HighScore.path):
		DirAccess.remove_absolute(HighScore.path)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await frames(3)
	m._apply_layout()
	var tag := "%dx%d: " % [screen.x, screen.y]
	check(m.compact, tag + "a phone-sized window uses the phone layout")
	# The menu fits: nothing is cut off at the side, so it never has to scroll sideways.
	m._close_overlay()  # the new-game screen is up at launch
	m._show_menu()
	await frames(3)
	var menu_scroll: ScrollContainer = m.overlay.find_children("*", "ScrollContainer", true, false)[0]
	var menu_panel: Control = m.overlay.find_children("*", "PanelContainer", true, false)[0]
	check(menu_scroll.get_global_rect().grow(1.0).encloses(menu_panel.get_global_rect()), tag + "the whole menu is on screen (%s in %s)" % [menu_panel.get_global_rect(), menu_scroll.get_global_rect()])
	m._close_overlay()
	await frames(2)
	# The new-game screen: the original board first and picked, no Classic maps or Use random tickets
	# buttons, and tapping a bot changes how good that bot is.
	check(m.setup_board == MapData.NYC, tag + "a new player starts on the original New York City board")
	m._build_setup()
	await frames(2)
	var pickers: Array = m.overlay.find_children("*", "OptionButton", true, false)
	check(pickers.size() == 1 and pickers[0].get_item_metadata(0) == MapData.NYC and pickers[0].selected == 0, tag + "one Board dropdown, New York City first and picked")
	var setup_buttons: Array = m.overlay.find_children("*", "Button", true, false)
	check(setup_buttons.all(func(b: Button) -> bool: return b.text != "Use random tickets" and not b.text.begins_with("Classic")), tag + "no Classic maps or Use random tickets buttons")
	var chips_found: Array = setup_buttons.filter(func(b: Button) -> bool: return b.text.contains("●"))
	check(chips_found.size() == m.setup_bots, tag + "one chip per bot")
	# On an actual phone the boards too busy for it aren't offered.
	m.on_phone = true
	m._build_setup()
	await frames(2)
	var phone_pick: OptionButton = m.overlay.find_children("*", "OptionButton", true, false)[0]
	var offered: Array = range(phone_pick.item_count).map(func(i: int) -> String: return phone_pick.get_item_metadata(i))
	check(offered == [MapData.NYC, MapData.SUBWAY_MINI, MapData.MANHATTAN, MapData.BRONX, MapData.QUEENS, MapData.CRITTER, MapData.PLANTS, MapData.OCEAN], tag + "a phone is offered only the friendly boards (%s)" % [offered])
	m.on_phone = false
	m._build_setup()
	await frames(2)
	check(m.overlay.find_children("*", "OptionButton", true, false)[0].item_count == MapData.BOARDS.size(), tag + "a tablet or computer is offered every board")
	# Three bots: a plain tap changes only the bot you tapped, every time, and the chips are big enough to hit.
	m.setup_bots = 3
	m.setup_bot_levels = [Bot.REGULAR]
	m._build_setup()
	await frames(2)
	chips_found = m.overlay.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("●"))
	check(chips_found.size() == 3, tag + "three chips for three bots")
	if chips_found.size() == 3:
		check(chips_found.all(func(b: Button) -> bool: return b.size.y >= 52.0 and b.size.x >= 68.0), tag + "bot chips are at least 68x52 (first is %s)" % chips_found[0].size)
		chips_found[1].pressed.emit()
		check(m._bot_level(0) == Bot.REGULAR and m._bot_level(1) == Bot.MEDIUM and m._bot_level(2) == Bot.REGULAR, tag + "tapping the second bot changes only that bot")
		check(chips_found[1].text.begins_with("Medium") and chips_found[0].text.begins_with("Regular"), tag + "the tapped chip shows its new level")
		chips_found[1].pressed.emit()
		chips_found[1].pressed.emit()
		chips_found[1].pressed.emit()
		check(m._bot_level(1) == Bot.REGULAR, tag + "four taps go all the way round: Hard back to Easy, then Regular")
		check(HighScore.saved_bot_levels().size() >= 2, tag + "each bot's level is saved")
		chips_found[2].pressed.emit()
		m.setup_bots = 3
		m.setup_board = MapData.NYC
		m._start_game()
		await frames(3)
		check(m.g.players[1].level == Bot.REGULAR and m.g.players[3].level == Bot.MEDIUM, tag + "each bot plays at its own level")
		m.g = null
		SavedGame.clear()
		m._build_setup()
		await frames(2)
	# The board and color picked on the new-game screen come back after the game is closed and opened again.
	m.map_view.g = null  # as at launch: no earlier game's tickets left on the map
	m.map_view.tickets = []
	m._build_setup()
	await frames(2)
	var board_pick: OptionButton = m.overlay.find_children("*", "OptionButton", true, false)[0]
	for i in board_pick.item_count:
		if board_pick.get_item_metadata(i) == MapData.MANHATTAN:
			board_pick.select(i)
			board_pick.item_selected.emit(i)
	HighScore.save_color(2)
	var reopened: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(reopened)
	await frames(3)
	check(reopened.setup_board == MapData.MANHATTAN and reopened.setup_color == 2, tag + "reopening keeps the last board and color")
	reopened.queue_free()
	await frames(2)
	m.setup_board = MapData.NYC
	HighScore.save_board(MapData.NYC)
	HighScore.save_color(0)
	m._build_setup()  # redraw the preview map for the board put back
	await frames(2)
	# Best pair deals a pair; tapping it again deals another. No separate refresh button.
	var setup_now: Array = m.overlay.find_children("*", "Button", true, false)
	check(setup_now.all(func(b: Button) -> bool: return b.text != "↻"), tag + "no refresh button beside the tickets")
	var best: Array = setup_now.filter(func(b: Button) -> bool: return b.text == "Best pair")
	check(best.size() == 1, tag + "one Best pair button")
	if best.size() == 1:
		best[0].pressed.emit()
		var first_seed: int = m.setup_route_preview.rng.seed if m.setup_route_preview != null else -1
		check(m.setup_route_preview != null and best[0].button_pressed, tag + "Best pair deals a pair and stays lit")
		var changed := false
		for attempt in 3:  # a reseed could in theory land on the same seed
			best[0].pressed.emit()
			if m.setup_route_preview != null and m.setup_route_preview.rng.seed != first_seed:
				changed = true
				break
		check(changed and best[0].button_pressed, tag + "tapping Best pair again deals another pair")
		m.setup_route_preview = null
	# A saved game on another board doesn't change the new-game screen's board.
	var saved_path: String = SavedGame.path
	SavedGame.path = "user://test_phone_board_save.dat"
	var subway_game := GameState.new(["You", "Ada"], 3, false, MapData.SUBWAY)
	SavedGame.save(subway_game, {"player_colors": [MapView.PLAYER_COLORS[0], MapView.PLAYER_COLORS[1]]})
	m.setup_board = MapData.NYC
	check(m._resume_game(), tag + "the saved subway game comes back")
	check(m.g != null and m.g.board_id == MapData.SUBWAY, tag + "the resumed game is on the subway board")
	check(m.setup_board == MapData.NYC, tag + "the new-game screen keeps the board picked there")
	SavedGame.clear()
	SavedGame.path = saved_path
	m.g = null
	m.setup_bots = 1
	m.setup_bot_levels = [Bot.REGULAR]
	m._close_overlay()
	m.setup_bots = 1
	m.setup_board = MapData.NYC
	m._start_game()
	await frames(5)

	# The opening ticket choice replaces the bottom bar instead of covering the map.
	check(m.picker_panel != null, tag + "the ticket picker opens at the start")
	check(not m.bar_frame.visible, tag + "the bottom bar steps aside while the picker is up")
	var picker: Control = m.picker_panel
	check(picker.size.y <= m.bar_height + 24.0, tag + "the picker is no taller than the bar (%d vs %d)" % [picker.size.y, m.bar_height])
	var map_bottom: float = m.map_view.get_global_rect().end.y
	check(picker.get_global_rect().position.y >= map_bottom - 24.0, tag + "the picker leaves the map uncovered")
	var texts: Array = []
	for cb in picker.find_children("*", "Button", true, false).filter(func(b) -> bool: return b.toggle_mode):
		texts.append(cb.text)
	check(texts.size() >= 2, tag + "the picker lists the tickets")
	var any_short := false
	for tk in m.g.pending_tickets:
		for t in texts:
			if MapData.NYC_SHORT_NAMES.has(tk.a) and t.contains(MapData.NYC_SHORT_NAMES[tk.a]):
				any_short = true
	check(texts.all(func(t: String) -> bool: return not t.contains("\n")), tag + "ticket names fit on one line of text: %s" % [texts])
	var picker_buttons: Array = picker.find_children("*", "Button", true, false).filter(func(b) -> bool: return not b.toggle_mode)
	check(picker_buttons.size() == 1, tag + "no copy of the hand or face-up cards in the picker (%d buttons)" % picker_buttons.size())
	Bot.take_turn(m.g)  # keeps tickets the way the Keep button does
	m._close_ticket_picker()
	m.busy = false
	m._advance()
	await frames(4)
	check(m.bar_frame.visible, tag + "the bar comes back after Keep")
	while m.g.phase == "setup" or m.g.current != m.HUMAN:
		await frames(2)
		if m.g.phase == "setup" and m.g.current == m.HUMAN and not m.g.pending_tickets.is_empty():
			Bot.take_turn(m.g)
			m._close_ticket_picker()
			m.busy = false
			m._advance()
	await frames(3)

	# The map's share of the screen, with the slimmer bars.
	var map_rect: Rect2 = m.map_view.get_global_rect()
	var share: float = map_rect.size.x * map_rect.size.y / float(screen.x * screen.y)
	print(tag, "map takes %d%% of the screen, bar %d px tall, player pills %d px" % [roundi(share * 100.0), m.bar_height, m.top_frame.get_combined_minimum_size().y])
	check(share >= 0.6, tag + "the map gets at least 60 percent of the screen (got %d)" % roundi(share * 100.0))
	check(m.bar_frame.size.y <= 60.0, tag + "the bottom bar is one line (%d px)" % m.bar_frame.size.y)

	# A tap on a route only selects it; Build claims it.
	var p: Dictionary = m.g.players[m.HUMAN]
	for c in MapData.COLORS:
		p.hand[c] = 6
	var target := -1
	for i in m.g.board.routes.size():
		if not m.g.claimed.has(i) and not m.g.claim_options(i).is_empty() and m.g.board.routes[i].color != "gray":
			target = i
			break
	check(target >= 0, tag + "found a route to claim")
	m._on_route_clicked(target)
	check(not m.g.claimed.has(target), tag + "one tap doesn't claim a route")
	check(m.claim_bar.visible and m.map_view.selected_route == target, tag + "one tap shows Build / Cancel")
	m._on_route_clicked(target)
	check(not m.g.claimed.has(target), tag + "a second tap on the same route still waits for Build")
	m._cancel_claim()
	check(not m.claim_bar.visible and m.map_view.selected_route == -1, tag + "Cancel puts it back")
	m._on_route_clicked(target)
	m._confirm_claim()
	await frames(2)
	check(m.g.claimed.get(target, -1) == m.HUMAN, tag + "Build claims it")
	check(not m.claim_bar.visible, tag + "Build closes the bar")

	# Your own turns are kept for your summary, and tapping your own player shows them.
	check(not m.my_log.is_empty() and m.my_log.back().back().kind == "claim", tag + "your claim is in your own turn record")
	m._show_moves(m.HUMAN)
	await frames(2)
	var summary_texts: Array = m.overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(summary_texts.any(func(t: String) -> bool: return t.begins_with("Claimed")), tag + "your summary lists your claim: %s" % [summary_texts])
	check(not summary_texts.has("Your own turns aren't recorded."), tag + "your summary no longer says your turns aren't recorded")
	m._close_overlay()
	await frames(2)

	# The bot-moves list starts closed; "Map only" is the last button in the column, at the bottom, apart from it.
	check(not m.feed_open and not m.feed_panel.visible, tag + "the bot-moves list is closed by default")
	var column: Array = m.side.get_children()
	check(not column.has(m.hide_all_button), tag + "Map only floats on its own, outside the column")
	var map_only_rect: Rect2 = m.hide_all_button.get_global_rect()
	check(map_only_rect.end.y >= screen.y - 20.0, tag + "Map only sits at the bottom of the screen (ends at %d)" % map_only_rect.end.y)
	check(map_only_rect.position.y - m.feed_button.get_global_rect().end.y >= 12.0, tag + "a gap between the bot-moves button and Map only")
	# "Map only" is one button that stays where it is: it just says "Show UI" while the rest is hidden.
	var toggle: Button = m.hide_all_button
	check(toggle.visible and toggle.text == "Map only", tag + "the Map only button shows on a phone")
	toggle.pressed.emit()
	await frames(3)
	check(m.hide_all and toggle.visible and toggle.text == "Show UI" and not m.side.visible, tag + "tapping Map only hides the UI and the button says Show UI")
	check(toggle.get_global_rect() == map_only_rect, tag + "Show UI is in exactly the same place as Map only")
	toggle.pressed.emit()
	await frames(3)
	check(not m.hide_all and m.side.visible and toggle.text == "Map only", tag + "tapping Show UI brings everything back")
	check(toggle.get_global_rect() == map_only_rect, tag + "and the button hasn't moved")
	# A bot's card draws show as colored squares on the bot-moves button: the color for face-up, gray ? for blind.
	m.bot_feed.append({"who": 1, "events": [{"kind": "up", "color": MapData.COLORS[0]}, {"kind": "down"}]})
	m._refresh_feed()
	await frames(2)
	var squares: Array = m.feed_button.get_node("Face").find_children("*", "PanelContainer", true, false)
	check(squares.size() == 2, tag + "two squares for two cards drawn (got %d)" % squares.size())
	check(not m.feed_panel.visible, tag + "a new bot move doesn't open the list")
	m.feed_button.pressed.emit()
	await frames(2)
	check(m.feed_panel.visible, tag + "the bot-moves button opens the list")
	m.feed_button.pressed.emit()
	await frames(1)
	m.bot_feed.pop_back()
	m._refresh_feed()

	# Tap a ticket chip: zoom onto its two ends; tap again: the whole map.
	await frames(2)
	var chips: Array = m.ticket_line.get_children()
	check(chips.size() > 0 and m.ticket_scroll.visible, tag + "ticket chips sit in the one-line strip")
	if chips.size() > 0:
		chips[0].clicked.emit()
		await frames(2)
		check(m.map_view.focus_cities.size() == 2, tag + "a ticket chip marks its two cities")  # a ticket across the whole map can't zoom in further
		var mv: Control = m.map_view
		for city in mv.focus_cities:
			var sp: Vector2 = mv._s(mv.board.cities[city])
			check(Rect2(Vector2.ZERO, mv.size).has_point(sp), tag + "%s is on screen after focusing" % city)
		m.ticket_line.get_children()[0].clicked.emit()
		await frames(2)
		check(is_equal_approx(m.map_view.zoom, 1.0) and m.map_view.focus_cities.is_empty(), tag + "the same chip again shows the whole map")

	# Two stops next to each other: focusing zooms well in and keeps both on screen.
	var near: Dictionary = m.g.board.routes[0]
	m.map_view.focus_on(near.a, near.b)
	check(m.map_view.zoom > 1.5, tag + "focusing on two nearby stops zooms in (zoom %.2f)" % m.map_view.zoom)
	for city in [near.a, near.b]:
		check(Rect2(Vector2.ZERO, m.map_view.size).has_point(m.map_view._s(m.map_view.board.cities[city])), tag + "%s stays on screen" % city)
	m.map_view.clear_focus()

	# Double tap on the map zooms in there; again zooms back out.
	var mv2: Control = m.map_view
	var spot: Vector2 = mv2.size / 2.0
	click(m, spot)
	click(m, spot)
	check(mv2.zoom > 1.5, tag + "double tap zooms in (zoom %.2f)" % mv2.zoom)
	await create_timer(0.4).timeout
	click(m, spot)
	click(m, spot)
	check(is_equal_approx(mv2.zoom, 1.0), tag + "double tap again shows the whole map")

	# Every stop's name stays beside its dot on every board.
	for board_id in MapData.BOARDS:
		mv2.g = GameState.new(["You", "Ada"], 1, false, board_id)
		mv2.tickets = []
		mv2.queue_redraw()
		await frames(2)
		var worst := 0.0
		var worst_city := ""
		for city in mv2._label_pos:
			var label: String = mv2.board.short_names.get(city, city)
			var w := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, mv2._font_px()).x
			var pos: Vector2 = mv2._label_pos[city]
			var rect := Rect2(pos.x - 3, pos.y - mv2._font_px(), w + 6, mv2._font_px() + 6)
			var c: Vector2 = mv2._s(mv2.board.cities[city])
			var gap := 0.0 if rect.has_point(c) else (c - c.clamp(rect.position, rect.end)).length()
			if gap > worst:
				worst = gap
				worst_city = city
		print(tag, "%s: farthest name from its dot is %s, %d px" % [board_id, worst_city, roundi(worst)])
		check(worst <= 40.0, tag + "%s: %s's name is %d px from its dot" % [board_id, worst_city, roundi(worst)])
	m.queue_free()
	await frames(2)



func match_review_at(screen: Vector2i) -> void:
	root.size = screen
	await frames(2)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var game := GameState.new(["You", "Metro Bot"], 1)
	while game.phase != "over":
		Bot.take_turn(game)
	main.g = game
	main.game_online = true  # do not record the fixture in the test leaderboard
	main.game_over_flipped = true
	main._show_game_over()
	await frames(2)
	var tag := "%dx%d results: " % [screen.x, screen.y]
	var card: WinCard = main.win_card
	var score_link: Button = card._score_link
	check(score_link.is_visible_in_tree() and score_link.size.y >= 44, tag + "fare card link is visible and touch sized")
	if screen.x > screen.y:  # held upright, the "turn your phone sideways" screen covers the card
		check(card._card.get_global_rect().grow(1).encloses(score_link.get_global_rect()), tag + "score link fits on the existing fare card")
	check(not card.tap_flips_at(score_link.get_global_rect().get_center()), tag + "score link never flips the card")
	var map_link: Button = card._map_link
	check(map_link.is_visible_in_tree() and map_link.size.y >= 44, tag + "route map link is visible and touch sized")
	if screen.x > screen.y:  # held upright, the "turn your phone sideways" screen covers the card
		check(card._card.get_global_rect().grow(1).encloses(map_link.get_global_rect()), tag + "route map link fits on the fare card")
	var map_rect := map_link.get_global_rect()
	var score_rect := score_link.get_global_rect()
	check(absf(map_rect.position.y - score_rect.position.y) <= 1.0 and map_rect.end.x <= score_rect.position.x, tag + "route map link sits left of score details, in one row")
	check(not card.tap_flips_at(map_link.get_global_rect().get_center()), tag + "route map link never flips the card")
	map_link.pressed.emit()
	await frames(2)
	check(main.end_map != null and not card.visible, tag + "route map link opens the finished board")
	if main.end_map != null:
		var map: MapView = main.end_map.get_node("Map")
		var close: Button = main.end_map.get_node("Close")
		check(map.g == game and not map.reviewing_score, tag + "it is the finished game, drawn as in play")
		check(root.get_visible_rect().grow(1).encloses(map.get_global_rect()), tag + "map fits the screen")
		check(close.is_visible_in_tree() and root.get_visible_rect().encloses(close.get_global_rect()), tag + "✕ is on screen")
		close.pressed.emit()
		await frames(2)
		check(main.end_map == null and main.overlay != null and card.visible and card.showing_back(), tag + "✕ goes back to the back of the card")
	card._score_link.pressed.emit()  # closing the map redraws the back of the card
	await frames(2)
	var review: MatchReview = main.match_review
	check(review != null and not card.visible, tag + "score link opens the review from the real fare card")
	if review != null:
		check(root.get_visible_rect().grow(1).encloses(review.get_global_rect()), tag + "overview fits the visible phone viewport")
		check(review.find_children("*", "MapView", true, false).is_empty(), tag + "score details has no route map")
		if screen.x > screen.y:  # held upright, the "turn your phone sideways" screen covers the card
			var tap := InputEventMouseButton.new()
			tap.button_index = MOUSE_BUTTON_LEFT
			tap.pressed = true
			tap.position = (review.get_node("Egg") as Control).get_global_rect().get_center()
			root.push_input(tap, true)
			tap = tap.duplicate()
			tap.pressed = false
			root.push_input(tap, true)
			var flying: Array = main.egg_fx._particles.filter(func(p): return p.kind == "confetti")
			check(not flying.is_empty() and flying.all(func(p): return CelebrationFx.TRANS_PRIDE.has(p.color)), tag + "the hidden badge on score details throws trans confetti")
		review.back_requested.emit()
		await frames(2)
		check(main.match_review == null and card.showing_back() and card.visible, tag + "back returns to the same ticket face")
		card._score_link.pressed.emit()
		await frames(2)
		(card.no_flip[0] as Button).pressed.emit()  # the screen's ✕
		await frames(2)
		check(main.match_review == null and main.overlay != null and card.showing_back() and card.visible, tag + "✕ on score details goes back to the card")
	main.queue_free()
	await frames(2)


# Screen time counts only play that was on screen, and never twice.
func screen_time() -> void:
	SavedGame.path = "user://test_phone_save.dat"
	SavedGame.clear()
	HighScore.path = "user://test_phone_highscore.cfg"
	if FileAccess.file_exists(HighScore.path):
		DirAccess.remove_absolute(HighScore.path)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await frames(2)
	m.set_process(false)  # this test ticks the clock itself
	m._start_game()
	m.play_msec = 0
	m.unbanked_msec = 0
	m.clock_last_msec = 0
	var now := 0
	for i in 60:
		now += 1000
		m._tick_clock(now)
	check(m._today_seconds() == 60 and m._game_seconds() == 60, "a minute of play counts as a minute")
	check(HighScore.played_today() == 60, "it is saved while playing, not only at the end")
	now += 8 * 3600 * 1000
	m._tick_clock(now)
	check(m._today_seconds() == 60 and m._game_seconds() == 60, "a night with the phone locked counts nothing")
	m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	now += 1000
	m._tick_clock(now)
	m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(m._today_seconds() == 60, "another app in front counts nothing")
	m._pause_game()
	now += 1000
	m._tick_clock(now)
	check(m._today_seconds() == 60, "the new-game and break screens count nothing")
	check(m._resume_game() and m._game_seconds() == 60 and m._today_seconds() == 60, "a resumed game keeps its time without counting it again")
	now += 1000
	m._tick_clock(now)
	check(m._today_seconds() == 61, "and the clock carries on")
	m.queue_free()
	await frames(2)
	SavedGame.clear()
	DirAccess.remove_absolute(HighScore.path)
