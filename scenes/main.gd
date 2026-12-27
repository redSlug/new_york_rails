extends Control

var HUMAN := 0  # your seat: 0, or 1 when you joined a friend's online game
const BOT_NAMES := ["Ada", "Bo", "Cy", "Di", "Eli", "Flo", "Gus", "Hal"]  # pool; the first ones with a free initial play
const MAX_BOTS := 4
const NAME_LENGTH := 12
const SIDE_W := 116.0  # width of the right-hand button column on phones
const DARK_TEXT := ["yellow", "white"]

var g: GameState
var map_view: MapView
var score_box: HBoxContainer
var top_frame: PanelContainer
var bar_frame: PanelContainer
var toast: PanelContainer
var toast_label: Label
var toast_tween: Tween
var bar: HBoxContainer
var overlay: Control = null
var dialog_scroll: ScrollContainer
var ticket_overlay: Control = null  # the ticket picker lives apart from `overlay`, so the menu can open over it without losing your choices
var busy := false
var nudge_shown := -1  # today's play, in seconds, at the latest break nudge shown (PlayNudges); read at the first check
var nudge_day := ""  # the day nudge_shown belongs to, so a new day starts the nudges over
var nudge_note: PanelContainer  # the quiet note at the top of the screen, made the first time one is shown
var nudge_tween: Tween
var break_check := 0.0
var bar_height := 0.0  # tallest the bottom bar has been
const CLOCK_GAP_MSEC := 2000  # a longer wait than this between frames means the app was in the background or the phone was locked
const BANK_MSEC := 15000  # play time is added to the saved log this often, so a page the phone drops loses little

var play_msec := 0  # time played in the current game while it was on screen, for the leaderboard time
var unbanked_msec := 0  # the part of play time not in the saved log yet
var clock_last_msec := 0  # when the play clock last ticked
var clock_paused := false  # on the new-game, goodbye and break screens
var app_away := false  # desktop: another app is in front
var setup_color := 0  # index into MapView.PLAYER_COLORS
var setup_name := ""  # the human's name; empty plays as "You"
var setup_bots := 1
var setup_bot_levels: Array = []  # each bot's level (Bot.LEVELS), in seat order; a bot past the end plays the last one's
var setup_board := MapData.NYC
var setup_route_preview: GameState
var compact := false  # phone-sized window: the map fills the screen, controls float at the edges
var on_phone := false  # an actual phone, not a tablet or a narrow window: busy boards aren't offered
var tray_shift := Vector2.ZERO  # how far the player has dragged the tray from its home spot
var tray_drag := {"down": false}
var tray_open := false  # the face-up cards panel (compact only)
var holding := false  # your second draw just ended the turn: the face-up cards stay on screen a moment so you can see the replacement
var side: VBoxContainer
var draw_button: Button
var tickets_button: Button
var lines_button: Button  # phones: hide or show all your ticket lines on the map
var my_tickets_button: Button  # phones: opens the per-ticket list
var tray: PanelContainer
var top_actions: HBoxContainer
var menu_top_button: Button
var restart_button: Button
var quit_button: Button
var rotate_hint: Control
var last_dp := Vector2.ZERO
var insets := Vector4.ZERO  # safe-area insets on a phone (notch, home bar), CSS px: top, right, bottom, left
var dialog_rebuild := Callable()  # redraws the open dialog at the new size after a rotation
var hide_top := false  # phones: hide the player pills / the card strip / the button column for more map
var hide_bottom := false
var hide_side := false
var hide_all := false  # the "Map only" button: bars, buttons and the ticket strip, leaving just the map
var cards_peek: PanelContainer  # your cards, just above the ticket picker
var picker_panel: Control  # the ticket-choice strip while it is open
var bot_log := {}  # player index -> their last few turns, each an Array of Bot.last_event dictionaries
var my_log: Array = []  # your own last few turns, same shape; kept apart from bot_log, which the host sends in online play
const LOG_TURNS := 5
var bot_feed: Array = []  # every bot's turns in the order played, newest last: {"who": player index, "events": [...]}
const FEED_TURNS := 30
var feed_open := false
var feed_button: Button  # phones: the last bot move, in the button column above the gap
var hide_all_button: Button  # phones: "Map only" / "Show UI", one button that stays put at the bottom right
var feed_corner_button: Button  # desktop: the same button, in the map's top-right corner
var feed_panel: PanelContainer
var feed_scroll: ScrollContainer
var feed_list: VBoxContainer
var game_id := 0  # bumped on restart so a stale bot loop exits
var celebration_fx: CelebrationFx
var last_human_claim := -1
var game_over_place := -1
var game_over_preview := false  # the settings preview of the game-over screen: shown as a win, not scored
var game_over_fact := {}  # the New York fact on the game-over screen, kept so a resize shows the same one
var game_over_wording := -1  # which of WinCard.WORDINGS the card's back uses; picked once per finished game
var game_over_style := ""  # which celebration plays; picked once per finished game
var game_over_flipped := false  # the card has already flipped, so a rebuild shows its back straight away
var game_over_when := {}  # the date and time printed on the card
var win_card: WinCard = null
var light_ui := false  # the light look: everything but the map and the game-over card
var backdrop_fill: ColorRect  # the plain color behind the bars
var egg_show := -1  # which of CelebrationFx.SHOWS the black hole on the card backs last started
var shown_game: GameState  # the game on the game-over card: this one, or a made-up one for the Settings preview
var settings_from_setup := false  # Settings was opened from the new-game screen, so Back returns there
var dialog_max_width := 760.0  # phones: the widest a scrolling dialog may be
var egg_fx: CelebrationFx = null  # the bursts from the hidden badge on the card backs
var match_review: MatchReview = null
var end_map: Control = null  # the finished board on its own, opened from the back of the fare card
var claim_bar: PanelContainer  # phones: "Build this route?" after tapping one, so a stray tap never spends cards
var claim_label: Label
var building := false  # set while Build is pressed, so the tap goes through
var focused_ticket := ""  # phones: the ticket key the map is zoomed onto, from tapping its chip
var ticket_flow: HFlowContainer  # your ticket badges on desktop, wrapping
var ticket_line: HBoxContainer  # on a phone, one row that scrolls sideways instead of making the bar taller
var ticket_scroll: ScrollContainer
# Online play with a friend (web build only; see scenes/online.gd). The host's browser runs the bots and both send the
# whole game after every move, so neither side ever has to work out the other's moves.
var online: Online
var game_online := false  # this game was played online: not saved to disk, not put on the leaderboard
var net_on := false  # linked to the friend right now
var net_host := false
var remote_seats := {}  # seat -> true for the friend's seat
var net_rev := 0  # the newest game version sent or applied; anything older that arrives is ignored
var net_code := ""  # the room code being hosted or joined
var net_status := ""  # the line the invite / joining dialog shows
var net_typed := ""  # what's in the "Join with a code" box, kept across rebuilds
var net_code_box: Button = null  # on phones: shows what's typed in the web page's code box (Online.ask_code); a tap opens it
var net_screen := ""  # "invite" or "joining" while that dialog is up
var net_bots := 0  # bots in an online game, besides the two of you
var update_check: UpdateCheck  # web: notices a newer deploy while the app stays open


# Adds the time since the last frame to the play clock. Phones stop drawing frames while the app is in the background
# or the screen is locked, so a long gap is time away, not play.
func _tick_clock(now: int) -> void:
	var step := now - clock_last_msec
	clock_last_msec = now
	if g == null or g.phase == "over" or clock_paused or app_away or step > CLOCK_GAP_MSEC:
		return
	play_msec += step
	unbanked_msec += step
	if unbanked_msec >= BANK_MSEC:
		_bank_time()


# Moves the whole seconds played since the last time into the saved log.
func _bank_time() -> void:
	HighScore.log_time(unbanked_msec / 1000)
	unbanked_msec %= 1000


func _notification(what: int) -> void:
	if OS.has_feature("web"):  # there the browser stops the frames instead
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		app_away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		app_away = false


# Seconds played in the game in progress, on any day.
func _game_seconds() -> int:
	return play_msec / 1000 if g != null and g.phase != "over" else 0


# Seconds played today (since midnight): the saved log plus the last few seconds.
func _today_seconds() -> int:
	return HighScore.played_today() + unbanked_msec / 1000


# Seconds played in the last `days` days: the saved log plus the last few seconds.
func _played_seconds(days: int) -> int:
	return HighScore.played_within(days) + unbanked_msec / 1000


# Leaving a game unfinished (new game, quit, break): stops the clock and saves the time and the game.
func _pause_game() -> void:
	clock_paused = true
	_bank_time()
	if g != null and g.phase != "over":
		_save_game()


# Checked once a second. Reopening the app doesn't reset anything: the total comes from the saved log, and the latest
# nudge shown today is saved too, so a reload doesn't show it again.
func _process(delta: float) -> void:
	_tick_clock(Time.get_ticks_msec())
	break_check += delta
	if break_check < 1.0:
		return
	break_check = 0.0
	var today := Time.get_date_string_from_system()
	if nudge_shown < 0 or today != nudge_day:
		nudge_shown = PlayNudges.shown_today()
		nudge_day = today
	var nudge := PlayNudges.due(_today_seconds(), nudge_shown)
	if nudge.is_empty() or overlay != null:  # an open dialog makes it wait its turn
		return
	nudge_shown = nudge.at
	PlayNudges.set_shown(nudge.at)
	if nudge.kind == PlayNudges.QUIET:
		_show_quiet_nudge(PlayNudges.quiet_text(nudge))
	else:
		_show_break_reminder(nudge)


func _ready() -> void:
	on_phone = _detect_phone()
	setup_bots = clampi(HighScore.saved_bots(), 1, MAX_BOTS)
	setup_bot_levels = HighScore.saved_bot_levels()
	setup_board = HighScore.saved_board()
	setup_color = clampi(HighScore.saved_color(), 0, MapView.PLAYER_COLORS.size() - 1)
	ThemeDB.fallback_font = load("res://assets/DejaVuSans.ttf")  # the built-in font lacks arrows and stars, and a web build has no system fonts to borrow
	_build_ui()
	get_window().size_changed.connect(_apply_layout)
	var poll := Timer.new()  # phones can report a rotation late, or not at all, so look again now and then
	poll.wait_time = 0.4
	poll.timeout.connect(_apply_layout)
	add_child(poll)
	poll.start()
	_apply_layout()
	update_check = UpdateCheck.new()
	update_check.update_found.connect(_on_update_found)
	add_child(update_check)
	online = Online.new()
	add_child(online)
	online.opened.connect(_on_net_opened)
	online.connected.connect(_on_net_connected)
	online.received.connect(_on_net_received)
	online.closed.connect(_on_net_closed)
	online.failed.connect(_on_net_failed)
	online.shared.connect(_on_net_shared)
	online.waiting.connect(_on_net_waiting)
	online.pasted.connect(_on_net_pasted)
	online.progress.connect(_on_net_progress)
	online.typing.connect(_on_net_typing)
	online.typed.connect(_on_net_typed)
	var invite := online.take_invite()
	if invite != "":
		_join_friend(invite)  # opened from a friend's invite link: straight into their game
	elif not _resume_game():
		_show_setup()


# ---- UI construction ----

func _build_ui() -> void:
	var bg := ColorRect.new()
	backdrop_fill = bg
	bg.color = Color("1b2430")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	map_view = MapView.new()
	_stay_dark(map_view)  # the map looks the same in both looks
	add_child(map_view)
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.route_clicked.connect(_on_route_clicked)
	map_view.empty_tapped.connect(_cancel_claim)

	# Top strip: one chip per player, and the upper-right buttons on desktop
	top_frame = PanelContainer.new()
	top_frame.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.95)))
	add_child(top_frame)
	top_frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_frame.offset_left = 8
	top_frame.offset_right = -8
	top_frame.offset_top = 6
	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 12)
	top_frame.add_child(top_row)
	score_box = HBoxContainer.new()
	score_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_box.alignment = BoxContainer.ALIGNMENT_CENTER
	score_box.add_theme_constant_override("separation", 10)
	top_row.add_child(score_box)
	top_actions = HBoxContainer.new()
	top_actions.alignment = BoxContainer.ALIGNMENT_END
	top_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_actions.add_theme_constant_override("separation", 8)
	top_row.add_child(top_actions)
	var restart := Button.new()
	restart_button = restart
	restart.text = "↻"
	restart.tooltip_text = "New game"
	restart.custom_minimum_size = Vector2(44, 44)
	restart.pressed.connect(_show_setup)
	top_actions.add_child(restart)
	quit_button = Button.new()
	quit_button.text = "✕"
	quit_button.tooltip_text = "Quit"
	quit_button.custom_minimum_size = Vector2(44, 44)
	quit_button.pressed.connect(_confirm_quit)
	top_actions.add_child(quit_button)
	menu_top_button = Button.new()
	menu_top_button.text = "☰"
	menu_top_button.tooltip_text = "Menu"
	menu_top_button.custom_minimum_size = Vector2(44, 44)
	menu_top_button.add_theme_font_size_override("font_size", 22)
	menu_top_button.focus_mode = Control.FOCUS_NONE
	menu_top_button.pressed.connect(_show_menu)
	top_actions.add_child(menu_top_button)

	# Bottom strip: card market and hand. Its border lights up on your turn.
	bar_frame = PanelContainer.new()
	add_child(bar_frame)
	bar_frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar_frame.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar_frame.offset_left = 8
	bar_frame.offset_right = -8
	bar_frame.offset_bottom = -6
	bar = HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 40)
	bar_frame.add_child(bar)
	ticket_flow = HFlowContainer.new()  # your ticket badges, left of the cards
	ticket_flow.custom_minimum_size = Vector2(250, 0)
	ticket_flow.add_theme_constant_override("h_separation", 6)
	ticket_flow.add_theme_constant_override("v_separation", 6)
	bar.add_child(ticket_flow)
	ticket_scroll = ScrollContainer.new()  # phones: the badges stay on one line and scroll sideways
	ticket_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ticket_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	ticket_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ticket_scroll.visible = false
	bar.add_child(ticket_scroll)
	ticket_line = HBoxContainer.new()
	ticket_line.add_theme_constant_override("separation", 4)
	ticket_scroll.add_child(ticket_line)

	# Phones: a column of big buttons down the right edge, and a tray for the face-up cards
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 5)
	side.visible = false
	add_child(side)
	side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	side.offset_left = -(SIDE_W + 8)
	side.offset_right = -8
	side.offset_top = 8
	var menu := Button.new()
	menu.text = "☰  Menu"
	menu.custom_minimum_size = Vector2(0, 38)
	menu.pressed.connect(_show_menu)
	side.add_child(menu)
	draw_button = Button.new()
	draw_button.text = "Draw\ncards"
	draw_button.custom_minimum_size = Vector2(0, 46)
	draw_button.pressed.connect(func() -> void:
		tray_open = not tray_open
		_rebuild_tray())
	_tint_button(draw_button, Color("2f7de1"))
	side.add_child(draw_button)
	tickets_button = Button.new()
	tickets_button.text = "Draw\ntickets"
	tickets_button.custom_minimum_size = Vector2(0, 46)
	tickets_button.pressed.connect(_on_tickets)
	_tint_button(tickets_button, Color("8e24aa"))
	side.add_child(tickets_button)
	lines_button = Button.new()
	lines_button.text = "Hide pinned"
	lines_button.tooltip_text = "Hide or show the lines of your pinned tickets"
	lines_button.custom_minimum_size = Vector2(0, 34)
	lines_button.focus_mode = Control.FOCUS_NONE
	lines_button.pressed.connect(func() -> void:
		map_view.set_show_tickets(not map_view.show_tickets)
		_sync_lines_button())
	my_tickets_button = Button.new()
	my_tickets_button.text = "Pin tickets"
	my_tickets_button.tooltip_text = "Choose which tickets are pinned to the map"
	my_tickets_button.custom_minimum_size = Vector2(0, 34)
	my_tickets_button.focus_mode = Control.FOCUS_NONE
	my_tickets_button.pressed.connect(_show_my_tickets)
	side.add_child(my_tickets_button)
	side.add_child(lines_button)
	feed_button = _make_feed_button()
	side.add_child(feed_button)
	# "Map only" floats at the bottom right, under the column and clear of the bot-moves button, and is the same
	# button that says "Show UI" while everything else is hidden, so the same tap goes in and out.
	hide_all_button = Button.new()
	hide_all_button.text = "Map only"
	hide_all_button.tooltip_text = "Hide the bars and buttons, leaving just the map"
	hide_all_button.custom_minimum_size = Vector2(SIDE_W, 34)
	hide_all_button.focus_mode = Control.FOCUS_NONE
	hide_all_button.visible = false
	hide_all_button.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed"]:
		var alpha: float = {"normal": 0.62, "hover": 0.78, "pressed": 0.9}[state]
		var sb := _box(Color(0.12, 0.17, 0.24, alpha))
		sb.border_color = Color(1, 1, 1, 0.55)
		hide_all_button.add_theme_stylebox_override(state, sb)
	hide_all_button.pressed.connect(func() -> void: _set_hide_all(not hide_all))
	add_child(hide_all_button)
	hide_all_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	feed_corner_button = _make_feed_button()
	add_child(feed_corner_button)
	feed_corner_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)

	# The rolling list of bot moves. It doesn't dim or block the game, so it can stay open while the bots play.
	feed_panel = PanelContainer.new()
	feed_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.93)))
	feed_panel.visible = false
	add_child(feed_panel)
	feed_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	feed_scroll = ScrollContainer.new()
	feed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	feed_scroll.scroll_deadzone = 8
	feed_panel.add_child(feed_scroll)
	feed_list = VBoxContainer.new()
	feed_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_list.add_theme_constant_override("separation", 7)
	feed_scroll.add_child(feed_list)

	tray = PanelContainer.new()
	tray.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.97)))
	tray.visible = false
	add_child(tray)
	tray.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tray.offset_left = 8
	tray.offset_right = -(SIDE_W + 16)
	tray.gui_input.connect(_drag_tray.bind(tray_drag))

	rotate_hint = ColorRect.new()
	rotate_hint.color = Color("1b2430")
	rotate_hint.visible = false
	rotate_hint.z_index = 100  # above any dialog
	add_child(rotate_hint)
	rotate_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hint := Label.new()
	hint.text = "Turn your phone sideways to play"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotate_hint.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Brief message for rejected moves, fades on its own
	toast = PanelContainer.new()
	toast.add_theme_stylebox_override("panel", _panel_style(Color("b71c1c", 0.94)))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = 14
	toast_label = Label.new()
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(toast_label)

	claim_bar = PanelContainer.new()
	claim_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.97)))
	claim_bar.visible = false
	add_child(claim_bar)
	claim_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	claim_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var claim_row := HBoxContainer.new()
	claim_row.add_theme_constant_override("separation", 8)
	claim_bar.add_child(claim_row)
	claim_label = Label.new()
	claim_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	claim_row.add_child(claim_label)
	var build_btn := Button.new()
	build_btn.text = "Build"
	build_btn.custom_minimum_size = Vector2(76, 40)
	_tint_button(build_btn, Color("2e7d32"))
	build_btn.pressed.connect(_confirm_claim)
	claim_row.add_child(build_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(76, 40)
	cancel_btn.pressed.connect(_cancel_claim)
	claim_row.add_child(cancel_btn)

	celebration_fx = CelebrationFx.new()
	add_child(celebration_fx)
	_stay_dark(toast)
	_stay_dark(hide_all_button)
	_apply_look()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		_toggle_fullscreen()


func _toggle_fullscreen() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


# The window size in CSS-style pixels, so a phone reports its ~800x360 and not its raw pixel count.
func _dp() -> Vector2:
	var px := Vector2(get_window().size)
	if OS.has_feature("web"):
		var w: float = float(JavaScriptBridge.eval("window.innerWidth"))
		var h: float = float(JavaScriptBridge.eval("window.innerHeight"))
		if w > 0.0 and h > 0.0:
			return Vector2(w, h)
	elif OS.has_feature("mobile"):
		return px / DisplayServer.screen_get_scale()
	return px


func _apply_layout() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return  # the on-screen keyboard resizes the page; rebuilding under it would close the keyboard
	var dp := _dp()
	if dp == last_dp:
		if dialog_scroll != null:
			_fit_dialog_scroll()  # mobile browser chrome can move without resizing the canvas
		if win_card != null:
			win_card.relayout()
		if match_review != null:
			match_review.relayout()
		return
	var rotated := absf(dp.x - last_dp.x) > 60.0 or (dp.x > dp.y) != (last_dp.x > last_dp.y)
	if rotated:
		tray_shift = Vector2.ZERO
	var was_narrow := _narrow_setup()
	last_dp = dp
	var was := compact
	compact = dp.x < 1000.0
	# Phones lay the UI out in their real size; desktops keep the 1440x900 design and scale it.
	var want := Vector2i(dp) if compact else Vector2i(1440, 900)
	if get_window().content_scale_size != want:
		get_window().content_scale_size = want
	top_actions.visible = not compact
	restart_button.visible = not compact
	quit_button.visible = not compact and _can_quit()
	menu_top_button.visible = not compact
	rotate_hint.visible = compact and dp.y > dp.x
	var top_row: HBoxContainer = top_frame.get_child(0)
	top_row.alignment = BoxContainer.ALIGNMENT_BEGIN if compact else BoxContainer.ALIGNMENT_CENTER
	score_box.alignment = BoxContainer.ALIGNMENT_BEGIN if compact else BoxContainer.ALIGNMENT_CENTER
	top_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if compact else _panel_style(Color(0.1, 0.14, 0.19, 0.95)))
	map_view.controls.visible = not compact  # on a phone the ticket-line buttons live in the side column instead
	bar_height = 0.0  # re-measured by _refresh() below; a spike from an odd intermediate size must not stick
	insets = _read_insets() if compact else Vector4.ZERO
	_place_map()
	if g != null:
		_refresh()
	var setup_columns_changed := dialog_scroll != null and was_narrow != _narrow_setup()
	if match_review != null:
		match_review.relayout()
	elif end_map != null:
		pass  # it stretches with the window; rebuilding the card would close it
	elif (rotated or was != compact or setup_columns_changed) and overlay != null and dialog_rebuild.is_valid():
		dialog_rebuild.call()
	elif dialog_scroll != null:
		_fit_dialog_scroll()


func _read_insets() -> Vector4:
	if not OS.has_feature("web"):
		return Vector4.ZERO
	var js := "(function(){var d=document.createElement('div');d.style.cssText='position:fixed;left:0;top:0;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';document.body.appendChild(d);var s=getComputedStyle(d);var r=[s.paddingTop,s.paddingRight,s.paddingBottom,s.paddingLeft].map(parseFloat).join(',');document.body.removeChild(d);return r;})()"
	var parts := str(JavaScriptBridge.eval(js)).split(",")
	if parts.size() != 4:
		return Vector4.ZERO
	return Vector4(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))


# "Map only": hides or restores every bar at once, including the ticket strip, so the whole map can be studied.
# The map itself is untouched, so which ticket lines are shown or hidden is kept.
func _set_hide_all(on: bool) -> void:
	hide_all = on
	hide_top = on
	hide_bottom = on
	hide_side = on
	if picker_panel != null and is_instance_valid(picker_panel):
		picker_panel.visible = not on
	_place_map()
	_rebuild_tray()
	await get_tree().process_frame  # the map has its new size by now, so fit it to the space
	map_view.reset_view()


func _inset() -> Vector4:
	return insets if compact else Vector4.ZERO


# Right edge for the strips along the top and bottom: clear of the button column and the notch.
func _frame_right() -> float:
	if compact:
		return (0.0 if hide_side else -(SIDE_W + 16.0)) - insets.y
	return -8.0


# Where the map sits: it gives up space to whichever bars are showing.
func _place_map() -> void:
	var top := compact and hide_top
	var bottom := compact and hide_bottom
	var side_hidden := compact and hide_side
	top_frame.visible = not top
	bar_frame.visible = not bottom and picker_panel == null  # the ticket picker sits in its place, with no second set of cards behind it
	side.visible = compact and not side_hidden
	hide_all_button.visible = compact
	hide_all_button.text = "Show UI" if hide_all else "Map only"
	hide_all_button.tooltip_text = "Bring the bars and buttons back" if hide_all else "Hide the bars and buttons, leaving just the map"
	var inset := _inset()
	var right := _frame_right()
	top_frame.offset_left = 8.0 + inset.w
	top_frame.offset_top = 6.0 + inset.x
	top_frame.offset_right = right
	bar_frame.offset_left = 8.0 + inset.w
	bar_frame.offset_right = right
	bar_frame.offset_bottom = -(6.0 + inset.z)
	_place_tray()
	side.anchor_bottom = 1.0
	side.offset_left = -(SIDE_W + 8.0) - inset.y
	side.offset_right = -8.0 - inset.y
	side.offset_top = 8.0 + inset.x
	side.offset_bottom = -(8.0 + inset.z)
	hide_all_button.offset_left = -(SIDE_W + 8.0) - inset.y
	hide_all_button.offset_right = -8.0 - inset.y
	hide_all_button.offset_top = -(42.0 + inset.z)
	hide_all_button.offset_bottom = -(8.0 + inset.z)
	map_view.offset_left = inset.w
	map_view.offset_right = (right + 8.0) if compact else 0.0
	map_view.offset_top = (inset.x if top else inset.x + top_frame.get_combined_minimum_size().y + 8.0) if compact else top_frame.get_combined_minimum_size().y + 14.0
	map_view.offset_bottom = -inset.z if bottom else -(bar_height + 12.0 + inset.z)
	if compact and last_dp.y - (map_view.offset_top - map_view.offset_bottom) < last_dp.y * 0.4:
		map_view.offset_bottom = -maxf(inset.z, 0.0)  # the map keeps at least 40% of the height instead of shrinking to a sliver
	_place_cards_peek()
	map_view.queue_redraw()
	_place_feed()


func _tint_button(b: Button, col: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := _box(col if state != "disabled" else col.darkened(0.55))
		if state == "hover":
			sb = _box(col.lightened(0.15))
		b.add_theme_stylebox_override(state, sb)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(key, Color(1, 1, 1, 0.5) if key == "font_disabled_color" else Color.WHITE)


func _show_menu() -> void:
	if overlay != null:
		return
	var box := _open_overlay(false, true)
	box.custom_minimum_size.x = minf(340.0, last_dp.x - 70.0) if compact else 340.0  # just wide enough for the two columns
	dialog_rebuild = _show_menu
	var title := Label.new()
	title.text = "Menu"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	var mid_game := g != null and g.phase != "over"
	var keep_playing: Button = null
	for spec in [["New game", _show_setup], ["Keep playing", _close_overlay], ["Leaderboard", func() -> void: _show_leaderboard(true)], ["Screen time", _show_screen_time], ["About", _show_about], ["⚙ Settings", func() -> void:
		settings_from_setup = false
		_show_settings()]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(150, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if spec[0] == "Keep playing" and mid_game:  # mid-game, going back to it is what the menu offers first
			keep_playing = b
			for st in ["normal", "hover", "pressed"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = LOOKS.light.card if light_ui else (Color("2a3646").lightened(0.08) if st == "hover" else Color("232e3d"))
				sb.set_corner_radius_all(6)
				sb.set_border_width_all(1)
				sb.border_color = Color(_accent(), 0.85)
				b.add_theme_stylebox_override(st, sb)
			for col_key in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(col_key, _accent())
		b.pressed.connect(func() -> void:
			_close_overlay()
			spec[1].call())
		grid.add_child(b)
	if keep_playing != null:
		keep_playing.grab_focus()  # Enter or Space goes back to the game
	var quit_row := Button.new()  # under the menu grid, on the web too (there it ends on the "you can close this" screen)
	quit_row.text = "Quit"
	quit_row.custom_minimum_size = Vector2(150, 44)
	quit_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # centered under the grid
	quit_row.pressed.connect(func() -> void:
		_close_overlay()
		_confirm_quit())
	box.add_child(quit_row)
	# a tap anywhere that isn't a button (the dimmed background, the panel's empty space) closes the menu
	for node in overlay.get_children() + overlay.find_children("*", "PanelContainer", true, false) + overlay.find_children("*", "ScrollContainer", true, false):
		_on_tap(node, _close_overlay)


func _human_color() -> Color:
	if map_view != null and not map_view.player_colors.is_empty():
		return map_view.player_colors[HUMAN]
	return MapView.PLAYER_COLORS[setup_color]


func _style_seg_button(b: Button, selected: bool) -> void:
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		if selected:
			sb.bg_color = Color("3c3720").lightened(0.08) if st == "hover" else Color("34301c")
			sb.set_border_width_all(2)
			sb.border_color = _accent()
			if light_ui:
				sb.bg_color = Color("fff3c4")
		else:
			sb.bg_color = Color("2f3e52") if st == "hover" else Color("253141")
			if light_ui:
				sb.bg_color = LOOKS.light.button_hover if st == "hover" else LOOKS.light.button
			sb.set_border_width_all(1)
			sb.border_color = _ink(0.14)
		sb.set_corner_radius_all(5)
		b.add_theme_stylebox_override(st, sb)
	var fg := _accent() if selected else _ink(0.82)
	for col_key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(col_key, fg)


func _build_setting_card(heading: String, current: String, options: Array, on_select: Callable, on_preview: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = _ink(0.04)
	card_sb.set_corner_radius_all(7)
	card_sb.set_border_width_all(1)
	card_sb.border_color = _ink(0.11)
	card_sb.set_content_margin_all(8 if compact else 12)
	card.add_theme_stylebox_override("panel", card_sb)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6 if compact else 8)
	card.add_child(inner)

	var head := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = heading
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14 if compact else 16)
	head.add_child(lbl)

	if on_preview.is_valid():  # a setting you see at once, like the look, has nothing to preview
		var prev := Button.new()
		prev.text = "▶ Preview"
		prev.custom_minimum_size = Vector2(92, 28 if compact else 32)
		prev.add_theme_font_size_override("font_size", 12 if compact else 13)
		prev.disabled = current == "off"
		prev.pressed.connect(on_preview)
		head.add_child(prev)
	inner.add_child(head)

	if options.is_empty():  # the caller fills in its own choices
		return card
	var row := GridContainer.new()
	row.columns = options.size()
	row.add_theme_constant_override("h_separation", 6)
	for opt in options:
		var key: String = opt[0]
		var b := Button.new()
		b.text = opt[1]
		b.custom_minimum_size = Vector2(90 if compact else 112, 34 if compact else 40)
		b.add_theme_font_size_override("font_size", 12 if compact else 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_seg_button(b, current == key)
		b.pressed.connect(func() -> void: on_select.call(key))
		row.add_child(b)
	inner.add_child(row)
	return card


func _show_settings() -> void:
	# Picking an option rebuilds this screen, so remember how far down you were.
	var scrolled := dialog_scroll.scroll_vertical if dialog_scroll != null and dialog_rebuild == _show_settings else 0
	var box := _open_overlay(true)
	dialog_rebuild = _show_settings
	box.custom_minimum_size = Vector2(minf(480.0, last_dp.x - 56.0) if compact else 480.0, 0)
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 20 if compact else 24)
	box.add_child(title)

	var cur_route := HighScore.route_celebration()
	box.add_child(_build_setting_card(
		"When you claim a route",
		cur_route,
		[["off", "Off"], ["confetti", "✦ Confetti"], ["sparks", "⚡ Sparks"], ["pulse", "◎ Pulse"]],
		func(val: String) -> void:
			HighScore.set_route_celebration(val)
			_show_settings(),
		_preview_route_celebration
	))

	box.add_child(_build_setting_card(
		"When you win the game",
		HighScore.win_celebration(),
		[["off", "Off"], ["pride_confetti", "🏳 Trans colors"], ["random", "✦ Surprise me (10 kinds)"]],
		func(val: String) -> void:
			HighScore.set_win_celebration(val)
			_show_settings(),
		func() -> void:
			celebration_fx.preview_victory(_win_style_now(), _human_color())
	))

	box.add_child(_build_setting_card(
		"Light or dark",
		HighScore.look(),
		[["light", "☀ Light"], ["dark", "☾ Dark"]],
		func(val: String) -> void:
			HighScore.set_look(val)
			_apply_look()
			_show_settings(),
		Callable()
	))
	box.add_child(_train_style_card())
	box.add_child(_game_over_card())

	var nav := GridContainer.new()
	nav.columns = 2
	nav.add_theme_constant_override("h_separation", 8)
	var go_back := func() -> void:
		_close_overlay()
		if settings_from_setup:
			_build_setup()
		else:
			_show_menu()
	var back := Button.new()
	back.text = "← Back" if settings_from_setup else "← Back to Menu"
	back.custom_minimum_size = Vector2(150, 36 if compact else 44)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(go_back)
	nav.add_child(back)

	var keep := Button.new()
	keep.text = "Keep playing"
	keep.custom_minimum_size = Vector2(150, 36 if compact else 44)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(_close_overlay)
	if settings_from_setup:  # no game to keep playing
		keep.free()
		nav.columns = 1
	else:
		nav.add_child(keep)
	box.add_child(nav)

	if not compact:
		for node in overlay.get_children():
			_on_tap(node, go_back)
		return
	# A swipe anywhere scrolls. "Tap outside to go back" is off here: it would also catch taps on the buttons.
	_allow_dialog_swipe(box)
	for card in box.find_children("*", "PanelContainer", true, false):
		card.mouse_filter = Control.MOUSE_FILTER_PASS
	if scrolled > 0:
		var scroll := dialog_scroll
		await get_tree().process_frame
		if is_instance_valid(scroll):
			scroll.scroll_vertical = scrolled


# Settings: a button for each of the four ways the game-over card can read. Each shows it for 30 seconds.
# Settings: how your claimed routes look. Each button shows three cars in that style, in your color.
func _train_style_card() -> PanelContainer:
	var card := _build_setting_card("Train style", "", [], Callable(), Callable())
	var inner := card.get_child(0) as VBoxContainer
	var current := HighScore.train_style()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	inner.add_child(row)
	for st in ClaimArt.STYLES.size():
		var b := Button.new()
		b.tooltip_text = ClaimArt.STYLES[st]
		b.custom_minimum_size = Vector2(0, 52 if compact else 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_contents = true
		_style_seg_button(b, st == current)
		var preview := StylePreview.new()
		preview.style = st
		preview.color = _human_color()
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(preview)
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.pressed.connect(func() -> void:
			HighScore.set_train_style(st)
			map_view.claim_style = st
			map_view.queue_redraw()
			_show_settings())
		row.add_child(b)
	var name_label := Label.new()
	name_label.text = ClaimArt.STYLES[current]
	name_label.add_theme_font_size_override("font_size", 12 if compact else 13)
	name_label.add_theme_color_override("font_color", _ink(0.7))
	inner.add_child(name_label)
	return card


# Settings: a button for each of the four ways the game-over card can read, to try it without playing.
func _game_over_card() -> PanelContainer:
	var card := _build_setting_card("Try the game-over card", "", [], Callable(), Callable())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	card.get_child(0).add_child(grid)
	for i in WinCard.WORDINGS.size():
		var b := Button.new()
		b.text = WinCard.WORDINGS[i].name
		b.custom_minimum_size = Vector2(0, 34 if compact else 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_seg_button(b, false)
		b.pressed.connect(_preview_game_over.bind(i))
		grid.add_child(b)
	return card


# Shows the end screen as a win for a made-up game, without scoring or saving anything. ✕ goes back to Settings.
func _preview_game_over(wording := -1) -> void:
	_close_overlay()
	_reset_game_over_card()
	game_over_preview = true
	game_over_wording = wording
	_show_game_over()


func _end_game_over_preview() -> void:
	game_over_preview = false
	game_over_fact = {}
	game_over_place = -1
	_reset_game_over_card()
	_close_overlay()
	_show_settings()


func _reset_game_over_card() -> void:
	game_over_wording = -1
	game_over_style = ""
	game_over_flipped = false
	game_over_when = {}


func _preview_route_celebration() -> void:
	var style := HighScore.route_celebration()
	var routes: Array = map_view.board.routes
	if style == "off" or routes.is_empty():
		return
	var ri := last_human_claim
	if ri < 0 or ri >= routes.size():
		for i in routes.size():
			var r: Dictionary = routes[i]
			if (r.a == "Williamsburg" and r.b == "Park Slope") or (r.a == "Park Slope" and r.b == "Williamsburg"):
				ri = i
				break
		if ri < 0:
			ri = routes.size() / 2
	var my_game := game_id
	_close_overlay()
	_celebrate_route_claim(ri)
	await get_tree().create_timer(1.55).timeout
	if my_game == game_id and overlay == null:
		_show_settings()


func _show_about() -> void:
	var box := _open_overlay()
	dialog_rebuild = _show_about
	var title := Label.new()
	title.text = "About"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	var ver := Button.new()  # tap to copy the hash, so it can be pasted into a message
	ver.text = "Build (commit): %s\ntap to copy" % Version.BUILD
	ver.custom_minimum_size = Vector2(0, 52)
	ver.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Version.BUILD)
		ver.text = "Build (commit): %s\ncopied!" % Version.BUILD)
	box.add_child(ver)
	if OS.has_feature("web"):  # force the newest deploy: drop the stored copies of the game and reload
		var reload := Button.new()
		reload.text = "Reload latest version"
		reload.custom_minimum_size = Vector2(0, 44)
		reload.pressed.connect(func() -> void:
			reload.text = "Reloading…"
			reload.disabled = true
			_reload_latest())
		box.add_child(reload)
		box.add_child(_section("Your saved game and scores are kept."))
	var back := Button.new()
	back.text = "Back"
	var go_back := func() -> void:
		_close_overlay()  # _show_menu does nothing while a dialog is still open
		_show_menu()
	back.pressed.connect(go_back)
	box.add_child(back)
	for node in overlay.get_children() + overlay.find_children("*", "PanelContainer", true, false) + overlay.find_children("*", "ScrollContainer", true, false):
		_on_tap(node, go_back)


# Web: a newer build was deployed while the app was open. Between games, and right after the app was opened or
# brought back, it reloads into the new build by itself. Otherwise it never interrupts: the new-game screen and
# the game-over screen offer a button, and the next time the app starts it's the new build anyway.
func _on_update_found(came_back: bool) -> void:
	var between_games := (g == null or g.phase == "over") and not net_on and net_screen == ""  # never while linked to a friend
	if came_back and between_games and (overlay == null or dialog_rebuild == _build_setup):
		_apply_update()
		return
	if overlay != null and (dialog_rebuild == _build_setup or dialog_rebuild == _show_game_over):
		dialog_rebuild.call()  # redraw it with the update button


func _update_button() -> Button:
	var b := Button.new()
	b.text = "✦ New version ready, tap to update"
	b.tooltip_text = "Your scores and settings are kept"
	b.custom_minimum_size = Vector2(0, 44)
	_tint_button(b, Color("2e7d32"))
	b.pressed.connect(func() -> void:
		b.text = "Updating…"
		b.disabled = true
		_apply_update())
	return b


func _apply_update() -> void:
	update_check.mark_tried()
	_reload_latest()


# Web only: refetch the game's files past every cache, remove the service worker and its stored copies
# (the big engine file is kept, it only changes with the Godot version), then reload the page.
func _reload_latest() -> void:
	JavaScriptBridge.eval("""(async function () {
		try {
			var files = ['index.html', 'index.js', 'index.pck', 'index.service.worker.js', 'index.manifest.json'];
			await Promise.all(files.map(function (f) { return fetch(f, {cache: 'reload'}).catch(function () {}); }));
			var regs = await navigator.serviceWorker.getRegistrations();
			for (var r of regs) { await r.unregister(); }
			var keys = await caches.keys();
			for (var k of keys) { if (k.indexOf('engine-') !== 0) { await caches.delete(k); } }
		} catch (e) {}
		location.reload();
	})()""")


func _panel_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if light_ui and color.r < 0.12 and color.b < 0.2:  # the navy panels turn cream; colored ones (warnings, notes) stay
		color = Color(LOOKS.light.bg, color.a)
	sb.bg_color = color
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	return sb


# Lines, borders and faded words: white on the dark look, navy on the light one.
func _ink(alpha := 1.0) -> Color:
	return Color(LOOKS.light.text if light_ui else Color.WHITE, alpha)


# The yellow used for words and outlines, darkened where it would be unreadable on cream.
func _accent() -> Color:
	return Color("7a5600") if light_ui else Color("ffd400")


# Things that keep their own dark or colored background keep white words in either look.
func _stay_dark(c: Control) -> void:
	c.theme = ThemeDB.get_default_theme()


# Recolors everything that is already built. Screens opened later read light_ui as they are built.
func _apply_look() -> void:
	light_ui = HighScore.look() == "light"
	theme = _look_theme(LOOKS.light) if light_ui else null
	PlayerChip.ink = _ink()
	TicketChip.ink = _ink()
	backdrop_fill.color = LOOKS.light.bg if light_ui else Color("1b2430")
	rotate_hint.color = backdrop_fill.color
	top_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if compact else _panel_style(Color(0.1, 0.14, 0.19, 0.95)))
	feed_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.93)))
	tray.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.97)))
	claim_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.97)))
	if g != null:
		for chip in score_box.get_children():
			chip.queue_redraw()
		_refresh()


func _box(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.border_color = Color(0, 0, 0, 0.5)
	return sb


# Wild cards: a diagonal rainbow, tinted lighter/darker for hover/pressed/disabled.
func _rainbow(tint: Color = Color.WHITE) -> StyleBoxTexture:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("e53935"), Color("fb8c00"), Color("fdd835"), Color("43a047"), Color("1e88e5"), Color("8e24aa")])
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 84
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 1)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.modulate_color = tint
	return sb


func _text_color(card: String) -> Color:
	return Color("111111") if DARK_TEXT.has(card) else Color.WHITE


func _card_button(card: String, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(60, 84)
	var col: Color = MapView.CARD_COLORS[card]
	b.add_theme_stylebox_override("normal", _box(col))
	b.add_theme_stylebox_override("hover", _box(col.lightened(0.2)))
	b.add_theme_stylebox_override("pressed", _box(col.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", _box(col.darkened(0.35)))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, _text_color(card))
	if card == GameState.WILD:
		b.add_theme_stylebox_override("normal", _rainbow())
		b.add_theme_stylebox_override("hover", _rainbow(Color(1.2, 1.2, 1.2)))
		b.add_theme_stylebox_override("pressed", _rainbow(Color(0.8, 0.8, 0.8)))
		b.add_theme_stylebox_override("disabled", _rainbow(Color(0.55, 0.55, 0.55)))
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		b.add_theme_constant_override("outline_size", 5)
	return b


# ---- Game flow ----

func _show_setup() -> void:
	_pause_game()  # "New game" abandons the one in progress
	game_id += 1  # stops any bot loop still running
	_leave_online()
	busy = false
	_build_setup()


func _narrow_setup() -> bool:
	return compact and last_dp.x - _inset().w - _inset().y < 550.0


func _build_setup() -> void:
	var box := _open_overlay(true)
	dialog_rebuild = _build_setup
	var light := HighScore.look() == "light"
	var p: Dictionary = LOOKS["light" if light else "dark"]
	# The page itself: its own colors, the glow and the fading subway lines behind everything.
	var margin := box.get_parent() as MarginContainer
	var panel := margin.get_parent() as PanelContainer
	var frame := _panel_style(p.bg)
	frame.set_content_margin_all(0)
	frame.set_border_width_all(2)
	frame.border_color = p.frame
	panel.add_theme_stylebox_override("panel", frame)
	panel.theme = _look_theme(p)
	var pad := 14 if compact else 26
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, pad)
	var logo_height := 40.0 if compact else 60.0
	var backdrop := SetupBackdrop.new()
	backdrop.light = light
	backdrop.logo_center = Vector2(pad + logo_height * 0.5, pad + logo_height * 0.5)
	backdrop.lines_from = pad + logo_height * 2.9 + 8.0
	panel.add_child(backdrop)
	panel.move_child(backdrop, 0)
	box.custom_minimum_size = Vector2(0 if compact else 700.0, 0)  # on a phone the content decides, so nothing gets clipped
	box.add_theme_constant_override("separation", 10 if compact else 18)

	# Top bar: the logo on the left; light or dark and the scores on the right.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	var logo := RailsLogo.new(logo_height)
	logo.text_color = p.text
	top.add_child(logo)
	var top_gap := Control.new()
	top_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_gap)
	var small_size := Vector2(38, 38) if compact else Vector2(46, 46)
	var look_button := Button.new()
	look_button.text = "☀" if not light else "☾"  # shows the look you'd switch to
	look_button.tooltip_text = "Light mode" if not light else "Dark mode"
	look_button.custom_minimum_size = small_size
	look_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	look_button.add_theme_font_size_override("font_size", 18 if compact else 22)
	look_button.pressed.connect(func() -> void:
		HighScore.set_look("dark" if light else "light")
		_apply_look()
		_build_setup())
	top.add_child(look_button)
	var settings := Button.new()
	settings.text = "⚙"
	settings.tooltip_text = "Settings"
	settings.custom_minimum_size = small_size
	settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settings.add_theme_font_size_override("font_size", 18 if compact else 22)
	settings.pressed.connect(func() -> void:
		settings_from_setup = true
		_show_settings())
	top.add_child(settings)
	var scores := Button.new()
	scores.tooltip_text = "Leaderboard"
	scores.custom_minimum_size = Vector2(0, small_size.y)
	scores.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if compact:
		scores.add_theme_font_size_override("font_size", 14)
	scores.pressed.connect(_show_leaderboard)
	top.add_child(scores)
	if _can_quit():
		var exit_button := Button.new()
		exit_button.text = "Quit"
		exit_button.custom_minimum_size = Vector2(0, small_size.y)
		exit_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		exit_button.pressed.connect(_quit_app)
		top.add_child(exit_button)
	if update_check != null and update_check.is_ready():
		box.add_child(_update_button())
	if SavedGame.dropped_old_game:
		var note := _section("Your last game was on an older version of this map, so it couldn't be picked up again. Sorry!")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)

	var narrow := _narrow_setup()
	var columns: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14 if compact else 28)
	box.add_child(columns)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6 if compact else 10)
	right.add_theme_constant_override("separation", 10 if compact else 14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.25
	columns.add_child(left)
	columns.add_child(right)

	# Board: one dropdown, starting on the map the game always had.
	left.add_child(_section("Board"))
	var board_description := _section("")
	board_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hooks := {}  # lambdas copy plain locals when made, so the ones filled in later live here
	left.add_child(_board_picker(setup_board, on_phone, func(board_id: String) -> void:
		if setup_board != board_id:
			setup_board = board_id
			HighScore.save_board(board_id)
			setup_route_preview = null
			hooks.refresh_board.call()))
	left.add_child(board_description)

	# You: your color (tap it to pick another; the bots take the rest) and your name.
	left.add_child(_section("You"))
	var you_row := HBoxContainer.new()
	you_row.add_theme_constant_override("separation", 8)
	left.add_child(you_row)
	var field_height := 38 if compact else 44
	var swatch := Button.new()
	swatch.tooltip_text = "Your color"
	swatch.custom_minimum_size = Vector2(field_height, field_height)
	you_row.add_child(swatch)
	setup_name = setup_name if setup_name != "" else HighScore.saved_name()
	if compact and OS.has_feature("web"):
		# Open the browser prompt on release so a swipe can begin over the name.
		var name_button := Button.new()
		name_button.text = setup_name if not setup_name.is_empty() else "You"
		name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_button.custom_minimum_size.y = field_height
		name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_button.pressed.connect(func() -> void:
			var js := "prompt('Your name', %s)" % JSON.stringify(setup_name)
			var answer = JavaScriptBridge.eval(js)
			DisplayServer.virtual_keyboard_hide()
			JavaScriptBridge.eval("if (document.activeElement) document.activeElement.blur()")
			get_viewport().gui_release_focus()
			if answer is String:
				setup_name = (answer as String).strip_edges().substr(0, NAME_LENGTH)
				name_button.text = setup_name if not setup_name.is_empty() else "You")
		you_row.add_child(name_button)
	else:
		var name_edit := LineEdit.new()
		name_edit.placeholder_text = "Your name"
		name_edit.max_length = NAME_LENGTH
		name_edit.text = setup_name
		name_edit.custom_minimum_size.y = field_height
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.text_changed.connect(func(t: String) -> void: setup_name = t.strip_edges())
		you_row.add_child(name_edit)
	var color_row := HBoxContainer.new()  # the picker, open only while choosing
	color_row.add_theme_constant_override("separation", 6 if compact else 8)
	color_row.visible = false
	left.add_child(color_row)

	# Bots: how many, each in the color it will play. Tap a bot to change how good that one bot is.
	left.add_child(_section("Bots"))
	var bots_row := HBoxContainer.new()
	bots_row.add_theme_constant_override("separation", 6)
	left.add_child(bots_row)
	var minus := Button.new()
	minus.text = "−"
	minus.tooltip_text = "One bot fewer"
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	var plus := Button.new()
	plus.text = "+"
	plus.tooltip_text = "One more bot"
	var chip_height := 54 if compact else 64
	for b in [minus, plus]:
		b.custom_minimum_size = Vector2(field_height, chip_height)
		b.add_theme_font_size_override("font_size", 20 if compact else 24)
	bots_row.add_child(minus)
	bots_row.add_child(chips)
	bots_row.add_child(plus)
	var level_note := _section("Tap a bot to make it easier or harder.")
	level_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(level_note)

	hooks.refresh_bots = func() -> void:
		for old in chips.get_children():
			chips.remove_child(old)
			old.queue_free()
		var bot_colors: Array = []  # the order _start_game hands them out
		for c in MapView.PLAYER_COLORS.size():
			if c != setup_color:
				bot_colors.append(MapView.PLAYER_COLORS[c])
		for i in setup_bots:
			var chip := Button.new()
			var col: Color = bot_colors[i]
			var show_level := func() -> void:
				var level := _bot_level(i)
				var strength := Bot.LEVELS.find(level) + 1
				chip.text = "%s\n%s" % [Bot.LEVEL_NAMES[level], "●".repeat(strength) + "○".repeat(Bot.LEVELS.size() - strength)]
			show_level.call()
			chip.tooltip_text = "Tap to make this bot easier or harder"
			chip.custom_minimum_size = Vector2(70 if compact else 84, chip_height)
			chip.add_theme_font_size_override("font_size", 12 if compact else 14)
			chip.focus_mode = Control.FOCUS_NONE
			for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				var sb := _box(col.lightened(0.12) if state.contains("hover") else col)
				sb.set_content_margin_all(4)
				chip.add_theme_stylebox_override(state, sb)
			var ink := Color("1b2430") if col.get_luminance() > 0.5 else Color.WHITE
			for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				chip.add_theme_color_override(key, ink)
			if dialog_scroll != null:
				chip.mouse_filter = Control.MOUSE_FILTER_PASS
			# A plain tap, the same as every other button here: only this bot moves up a level, Hard goes back to Easy.
			chip.pressed.connect(func() -> void:
				_set_bot_level(i, Bot.LEVELS[(Bot.LEVELS.find(_bot_level(i)) + 1) % Bot.LEVELS.size()])
				show_level.call())
			chips.add_child(chip)
		minus.disabled = setup_bots <= 1
		plus.disabled = setup_bots >= MAX_BOTS
	hooks.refresh_bots.call()
	minus.pressed.connect(func() -> void:
		if setup_bots > 1:
			setup_bots -= 1
			HighScore.save_bots(setup_bots)
			hooks.refresh_bots.call())
	plus.pressed.connect(func() -> void:
		if setup_bots < MAX_BOTS:
			setup_bots += 1
			HighScore.save_bots(setup_bots)
			hooks.refresh_bots.call())

	var refresh_color := func() -> void:
		var sb := _box(MapView.PLAYER_COLORS[setup_color])
		sb.set_border_width_all(3)
		sb.border_color = p.sel_border
		for state in ["normal", "hover", "pressed", "focus"]:
			swatch.add_theme_stylebox_override(state, sb)
	refresh_color.call()
	swatch.pressed.connect(func() -> void: color_row.visible = not color_row.visible)
	for c in MapView.PLAYER_COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(40 if compact else 52, 34 if compact else 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := _box(MapView.PLAYER_COLORS[c])
		if c == setup_color:
			sb.set_border_width_all(4)
			sb.border_color = p.sel_border
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, sb)
		b.pressed.connect(func() -> void:
			setup_color = c
			HighScore.save_color(c)
			_build_setup())
		color_row.add_child(b)

	# Tickets: random, or the best pair of several deals. Tapping Best pair again deals another pair.
	var card := PanelContainer.new()
	var card_style := _panel_style(p.card)
	card_style.set_border_width_all(1)
	card_style.border_color = p.line
	card_style.set_content_margin_all(10 if compact else 14)
	card.add_theme_stylebox_override("panel", card_style)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	right.add_child(card)
	var card_box := VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 8)
	card.add_child(card_box)
	card_box.add_child(_section("Your first tickets"))
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 6)
	card_box.add_child(seg)
	var random_button := Button.new()
	random_button.text = "Random"
	random_button.tooltip_text = "Get your tickets at random when the game starts."
	var best_button := Button.new()
	best_button.text = "Best pair"
	best_button.tooltip_text = "Try several random ticket deals and preview a pair that builds well together. Tap again for another pair."
	for b in [random_button, best_button]:
		b.toggle_mode = true  # no ButtonGroup: it would swallow a second tap on Best pair; refresh_preview keeps one lit
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36 if compact else 40
		if compact:
			b.add_theme_font_size_override("font_size", 14)
		seg.add_child(b)
	var preview_text := Label.new()
	preview_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if compact:
		preview_text.add_theme_font_size_override("font_size", 13)
	card_box.add_child(preview_text)
	var refresh_preview := func() -> void:
		var has_offer := setup_route_preview != null
		random_button.set_pressed_no_signal(not has_offer)
		best_button.set_pressed_no_signal(has_offer)
		if has_offer:
			var first: Dictionary = setup_route_preview.pending_tickets[0]
			var second: Dictionary = setup_route_preview.pending_tickets[1]
			var shared := setup_route_preview.opening_shared_trains
			preview_text.text = "%s → %s\n%s → %s" % [first.a, first.b, second.a, second.b]
			if shared > 0:
				preview_text.text += "\nShares %d train %s" % [shared, "space" if shared == 1 else "spaces"]
			preview_text.text += "\nTap Best pair again for another pair."
		else:
			preview_text.text = "Dealt at random when the game starts."
	var deal_best := func() -> void:
		# The ticket draw is seeded before the starting cards are dealt to the players.
		# Only a few pairs are good enough to suggest, so draw again rather than show the same one twice running.
		var last: Array = [] if setup_route_preview == null else setup_route_preview.pending_tickets.slice(0, 2)
		for attempt in 5:
			setup_route_preview = GameState.new(["You", "Bot"], randi(), true, setup_board)
			if setup_route_preview.pending_tickets.slice(0, 2) != last:
				break
		refresh_preview.call()
	best_button.pressed.connect(deal_best)
	random_button.pressed.connect(func() -> void:
		setup_route_preview = null
		refresh_preview.call())
	hooks.refresh_board = func() -> void:
		board_description.text = MapData.BOARDS[setup_board].description
		var best := HighScore.best(setup_board)
		scores.text = "★ Scores" if best.is_empty() else "★ Best %d" % best.score
		if g == null and map_view != null:  # nothing played yet: the map behind shows the board you picked
			map_view.board = MapData.BOARDS[setup_board]
			map_view._layout_key.clear()
			map_view.reset_view()
		refresh_preview.call()
	hooks.refresh_board.call()

	var start := Button.new()
	start.text = "Play against bots"
	start.custom_minimum_size.y = 48 if compact else 56
	start.add_theme_font_size_override("font_size", 17 if compact else 20)
	_tint_button(start, Color("ffd400"))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		start.add_theme_color_override(state, Color("1b2430"))
	start.pressed.connect(_start_game)
	right.add_child(start)
	if Online.available():
		var invite := Button.new()
		invite.text = "Invite a friend"
		invite.tooltip_text = "Play this board against a friend in their own browser: send them a link."
		invite.custom_minimum_size.y = 44 if compact else 48
		for state in ["normal", "hover", "pressed"]:
			var style := _box(p.button_hover if state == "hover" else p.button)
			style.border_color = p.button_border
			invite.add_theme_stylebox_override(state, style)
		invite.pressed.connect(_host_friend_game)
		right.add_child(invite)
		var by_code := Button.new()
		by_code.text = "Join with a code"
		by_code.tooltip_text = "Your friend invited you: type the code from their screen."
		by_code.custom_minimum_size.y = 44 if compact else 48
		for state in ["normal", "hover", "pressed"]:
			var style := _box(p.button_hover if state == "hover" else p.button)
			style.border_color = p.button_border
			by_code.add_theme_stylebox_override(state, style)
		by_code.pressed.connect(_show_join_code)
		right.add_child(by_code)
	_allow_dialog_swipe(box)


# The colors of the new-game screen, dark (the original) and light.
const LOOKS := {
	"dark": {"bg": Color("1b2430"), "card": Color("101923"), "field": Color("243243"), "field_hover": Color("2d3e52"),
		"line": Color("455c72"), "sel": Color("455c72"), "sel_border": Color("ffd400"), "text": Color.WHITE,
		"button": Color("31465b"), "button_hover": Color("405971"), "button_border": Color("839ab5"), "frame": Color(1, 1, 1, 0.18)},
	"light": {"bg": Color("f3f0e8"), "card": Color("ffffff"), "field": Color("e6e1d5"), "field_hover": Color("ddd7c9"),
		"line": Color("c9c1b0"), "sel": Color("ffffff"), "sel_border": Color("1b2430"), "text": Color("1b2430"),
		"button": Color("ffffff"), "button_hover": Color("f7f3ea"), "button_border": Color("8a8170"), "frame": Color(0, 0, 0, 0.18)},
}


func _flat(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(width)
	sb.border_color = border
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


# Buttons, fields, the dropdown and its list in one look's colors; set on the new-game panel.
func _look_theme(p: Dictionary) -> Theme:
	var t := Theme.new()
	t.set_color("font_color", "Label", p.text)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, _flat(p.field, p.line, 1))
		t.set_stylebox("hover", type, _flat(p.field_hover, p.line, 1))
		t.set_stylebox("pressed", type, _flat(p.sel, p.sel_border, 2))
		t.set_stylebox("hover_pressed", type, _flat(p.sel, p.sel_border, 2))
		t.set_stylebox("focus", type, _flat(Color(0, 0, 0, 0), Color(p.sel_border, 0.6), 1))
		var off := _flat(p.field, p.line, 1)
		off.bg_color.a = 0.45
		t.set_stylebox("disabled", type, off)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(key, type, p.text)
		t.set_color("font_disabled_color", type, Color(p.text, 0.35))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(key, "CheckBox", p.text)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())  # no button box round a checkbox
	t.set_stylebox("normal", "LineEdit", _flat(p.field, p.line, 1))
	t.set_stylebox("focus", "LineEdit", _flat(Color(0, 0, 0, 0), p.sel_border, 2))
	t.set_color("font_color", "LineEdit", p.text)
	t.set_color("font_placeholder_color", "LineEdit", Color(p.text, 0.5))
	t.set_color("caret_color", "LineEdit", p.text)
	t.set_stylebox("panel", "PopupMenu", _flat(p.card, p.line, 1))
	t.set_stylebox("hover", "PopupMenu", _flat(p.field, p.field, 0))
	for key in ["font_color", "font_hover_color"]:
		t.set_color(key, "PopupMenu", p.text)
	return t


# Bot number i's level on the new-game screen (0 is the first bot). A bot added later starts at the level of the one before it.
func _bot_level(i: int) -> String:
	if setup_bot_levels.is_empty():
		return Bot.REGULAR
	return setup_bot_levels[mini(i, setup_bot_levels.size() - 1)]


func _set_bot_level(i: int, level: String) -> void:
	while setup_bot_levels.size() < maxi(i + 1, setup_bots):  # write out every bot's level, so the ones after i keep theirs
		setup_bot_levels.append(_bot_level(setup_bot_levels.size()))
	setup_bot_levels[i] = level
	HighScore.save_bot_levels(setup_bot_levels)


func _allow_dialog_swipe(box: VBoxContainer) -> void:
	if dialog_scroll != null:
		for button in box.find_children("*", "BaseButton", true, false):
			# Let the scroll container see the gesture and cancel the tap when it becomes a drag.
			button.mouse_filter = Control.MOUSE_FILTER_PASS


# A touch screen whose short side is phone-sized. Tablets (600 and up) and computers don't count.
func _detect_phone() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches && Math.min(screen.width, screen.height) < 600"))


# Every board in one dropdown, the original New York City board first. With friendly_only, the boards too busy
# for a phone are left out (except the selected one, say after joining a friend's game on it).
func _board_picker(selected: String, friendly_only: bool, on_selected: Callable) -> OptionButton:
	var pick := OptionButton.new()
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size.y = 38 if compact else 44
	if compact:
		pick.add_theme_font_size_override("font_size", 14)
	var ids: Array = [MapData.NYC]
	for board_id: String in MapData.BOARDS:
		if board_id != MapData.NYC and (not friendly_only or board_id == selected
				or not MapData.BOARDS[board_id].get("phone_unfriendly", false)):
			ids.append(board_id)
	for i in ids.size():
		var note := " (not mobile friendly)" if MapData.BOARDS[ids[i]].get("phone_unfriendly", false) else ""
		pick.add_item(MapData.BOARDS[ids[i]].title + note, i)
		pick.set_item_metadata(i, ids[i])
		if ids[i] == selected:
			pick.select(i)
	pick.item_selected.connect(func(i: int) -> void: on_selected.call(pick.get_item_metadata(i)))
	if dialog_scroll != null:
		pick.mouse_filter = Control.MOUSE_FILTER_PASS
	return pick


# Mid-game, a stray click shouldn't throw the game away, so ask first.
# A web page can't close itself, so a browser or installed web app has no Quit; you leave it the usual way.
func _can_quit() -> bool:
	return not OS.has_feature("web")


# A page can't close itself, so on the web Quit tries anyway and otherwise says it is safe to leave.
func _quit_app() -> void:
	_pause_game()
	if not OS.has_feature("web"):
		get_tree().quit()
		return
	JavaScriptBridge.eval("window.close()")
	var box := _open_overlay()
	dialog_rebuild = _quit_app
	var title := Label.new()
	title.text = "Thanks for playing!"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	box.add_child(_suggestion())
	box.add_child(_section("You can close this app now."))
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(_show_setup)
	box.add_child(back)


# A gentle note at the top of the screen that fades on its own. It never blocks a tap.
func _show_quiet_nudge(text: String) -> void:
	if nudge_note == null:
		nudge_note = PanelContainer.new()
		_stay_dark(nudge_note)
		var style := _panel_style(Color("1f3a5a", 0.95))
		style.set_border_width_all(1)
		style.border_color = Color(1, 1, 1, 0.25)
		nudge_note.add_theme_stylebox_override("panel", style)
		nudge_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(nudge_note)
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nudge_note.add_child(label)
	var label: Label = nudge_note.get_child(0)
	label.text = text
	label.add_theme_font_size_override("font_size", 15 if compact else 18)  # one short line, so it fits a phone held sideways
	nudge_note.reset_size()  # fit the new text
	nudge_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	nudge_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	nudge_note.offset_top = _inset().x + 14
	move_child(nudge_note, -1)  # above the board and the buttons
	nudge_note.visible = true
	nudge_note.modulate.a = 0.0
	if nudge_tween != null:
		nudge_tween.kill()
	nudge_tween = create_tween()
	nudge_tween.tween_property(nudge_note, "modulate:a", 1.0, 0.6)
	nudge_tween.tween_interval(6.0)
	nudge_tween.tween_property(nudge_note, "modulate:a", 0.0, 1.0)
	nudge_tween.tween_callback(nudge_note.hide)


# From an hour of play today: a break screen. "Take a break" saves and leaves; "Keep playing" waits a few seconds
# the later it gets (PlayNudges), so carrying on is a choice rather than a reflex.
func _show_break_reminder(nudge: Dictionary) -> void:
	var box := _open_overlay(true)
	dialog_rebuild = _show_break_reminder.bind(nudge)
	var title := Label.new()
	title.text = PlayNudges.break_title(nudge)
	title.add_theme_font_size_override("font_size", 22 if compact else 28)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = minf(560.0, last_dp.x - 80.0) if compact else 560.0
	box.add_child(title)
	box.add_child(_section(PlayNudges.break_text(nudge)))
	box.add_child(_suggestion())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var rest := Button.new()
	rest.text = "Take a break"
	rest.custom_minimum_size = Vector2(200, 48)
	_tint_button(rest, Color("2e7d32"))
	rest.pressed.connect(_take_break)
	row.add_child(rest)
	var keep := Button.new()
	keep.custom_minimum_size = Vector2(200, 48)
	keep.pressed.connect(_close_overlay)
	row.add_child(keep)
	box.add_child(row)
	_allow_dialog_swipe(box)
	for left in range(int(nudge.wait), -1, -1):
		if not is_instance_valid(keep):
			return
		keep.text = "Keep playing (%d)" % left if left > 0 else "Keep playing"
		keep.disabled = left > 0
		if left > 0:
			await get_tree().create_timer(1.0).timeout


# Saves the game and leaves, like Quit. A web page can't close itself, so there it shows a resting screen instead.
func _take_break() -> void:
	_pause_game()  # banks today's play and saves the game, so nothing is lost
	if not OS.has_feature("web"):
		get_tree().quit()
		return
	JavaScriptBridge.eval("window.close()")
	_show_on_break()


func _show_on_break() -> void:
	var box := _open_overlay()
	dialog_rebuild = _show_on_break
	var title := Label.new()
	title.text = "Enjoy your break!"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	box.add_child(_section("Your game is saved. You can close this app now, and it will pick up right where you left off."))
	box.add_child(_suggestion())
	var back := Button.new()
	back.text = "Back to the game"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(func() -> void:
		clock_paused = false  # time on this screen was a break, not play
		_close_overlay())
	box.add_child(back)


# What to do next, in big type: the screen after a game and the leaderboard end on it.
func _wrapped(text: String, font_size: int, width: float, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


func _suggestion() -> Label:
	var l := Label.new()
	l.text = "Time for a break? Try %s." % Activities.pick()
	l.add_theme_font_size_override("font_size", 18 if compact else 24)
	l.add_theme_color_override("font_color", _accent())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(560.0, last_dp.x - 80.0) if compact else 560.0
	return l


func _confirm_quit() -> void:
	if overlay != null:
		return
	var box := _open_overlay()
	var title := Label.new()
	title.text = "Quit New York Rails?"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var yes := Button.new()
	yes.text = "Quit"
	yes.custom_minimum_size = Vector2(140, 48)
	yes.pressed.connect(_quit_app)
	row.add_child(yes)
	var no := Button.new()
	no.text = "Keep playing"
	no.custom_minimum_size = Vector2(140, 48)
	no.pressed.connect(_close_overlay)
	row.add_child(no)
	box.add_child(row)


# Calls `action` when `c` is clicked or tapped, but not when the press turns into a drag (scrolling).
func _on_tap(c: Control, action: Callable) -> void:
	var start := [Vector2.ZERO]
	c.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				start[0] = ev.position
			elif ev.position.distance_to(start[0]) < 10.0:
				action.call())


# Lets a bottom-anchored panel be dragged around the screen by any of its `handles`.
func _make_draggable(panel: Control, handles: Array) -> void:
	var state := {"down": false, "free": false}
	var on_input := func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			state.down = ev.pressed
		elif ev is InputEventMouseMotion and state.down:
			if not state.free:  # from now on the panel is placed by position, not pinned to the bottom
				var r := panel.get_global_rect()
				panel.grow_vertical = Control.GROW_DIRECTION_END
				panel.set_anchors_preset(Control.PRESET_TOP_LEFT, false)
				panel.size = r.size
				panel.position = r.position
				state.free = true
			var limit := get_viewport_rect().size - panel.size
			panel.position = (panel.position + ev.relative).clamp(Vector2.ZERO, limit.max(Vector2.ZERO))
	for h in handles:
		h.gui_input.connect(on_input)


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	if compact:
		l.add_theme_font_size_override("font_size", 13)
	l.modulate = Color(1, 1, 1, 0.75)
	return l


# friend: the friend who joined an online game you host ({"name": ...}); empty for a game against bots.
func _start_game(friend: Dictionary = {}) -> void:
	_close_overlay()
	_close_ticket_picker()  # a game restarted from the menu while still choosing tickets
	play_msec = 0
	clock_paused = false
	var with_friend := not friend.is_empty()
	var human := setup_name if setup_name != "" else ("Host" if with_friend else "You")
	HighScore.save_name(setup_name)
	var names := [human]
	if with_friend:
		var other := str(friend.get("name", "")).strip_edges().substr(0, NAME_LENGTH)
		if other == "" or other.to_lower() == human.to_lower():
			other = "Guest" if human == "Friend" else "Friend"
		names.append(other)
	var seats := names.size() + (net_bots if with_friend else setup_bots)
	for bot_name in BOT_NAMES:  # skip bots whose initial would look like a player's on the map
		if names.size() >= seats:
			break
		if names.all(func(n: String) -> bool: return bot_name.left(1).to_upper() != n.left(1).to_upper()):
			names.append(bot_name)
	game_id += 1
	_cancel_claim()
	focused_ticket = ""
	map_view.focus_cities = []
	map_view.reset_view()
	map_view.claim_style = HighScore.train_style()
	var colors: Array = [MapView.PLAYER_COLORS[setup_color]]  # bots take the remaining colors in order
	for c in MapView.PLAYER_COLORS.size():
		if c != setup_color:
			colors.append(MapView.PLAYER_COLORS[c])
	map_view.player_colors = colors
	var best_opening := setup_route_preview != null
	var seed_value := setup_route_preview.rng.seed if best_opening else randi()
	g = GameState.new(names, seed_value, best_opening, setup_board)
	SavedGame.dropped_old_game = false
	for i in range(2 if with_friend else 1, g.players.size()):  # the bots; online, seat 1 is your friend
		g.players[i]["level"] = _bot_level(i - (2 if with_friend else 1))
	setup_route_preview = null
	bot_log = {}
	my_log = []
	bot_feed = []
	feed_open = false  # the bot-moves list starts closed; its button opens it
	last_human_claim = -1
	game_over_place = -1
	game_over_fact = {}
	_reset_game_over_card()
	if celebration_fx != null:
		celebration_fx.clear_all()
	map_view.reset_ticket_view()
	map_view.g = g
	HUMAN = 0
	map_view.my_seat = HUMAN
	game_online = with_friend
	net_on = with_friend
	remote_seats = {1: true} if with_friend else {}
	net_screen = ""
	if with_friend:
		net_rev += 1
		online.send({"t": "start", "v": NetCodec.PROTOCOL, "rev": net_rev, "seat": 1, "game": g.to_dict(), "colors": colors})
	busy = false
	_maybe_zoom_tip()
	_advance()


# Writes the game in progress to disk (or deletes the save once it's over), so it survives the browser or phone dropping the page.
func _save_game() -> void:
	if g == null or game_online:  # an online game can't go on without the friend; leave any saved solo game alone
		return
	if g.phase == "over":
		SavedGame.clear()
		return
	SavedGame.save(g, {
		"player_colors": map_view.player_colors, "claim_style": map_view.claim_style,
		"elapsed": play_msec / 1000, "bot_log": bot_log, "my_log": my_log, "bot_feed": bot_feed,
		"unpinned": map_view.hidden_tickets.keys(), "show_pinned": map_view.show_tickets,
	})


# Picks up a saved game, if there is one. Returns whether it did.
func _resume_game() -> bool:
	var saved := SavedGame.load_game()
	if saved.is_empty():
		return false
	var extra: Dictionary = saved.extra
	var colors = extra.get("player_colors", [])
	if typeof(colors) != TYPE_ARRAY or colors.size() < saved.game.players.size():
		SavedGame.clear()
		return false
	game_id += 1
	g = saved.game  # the new-game screen keeps its own board: the one last picked there
	HUMAN = 0
	map_view.my_seat = HUMAN
	game_online = false
	game_over_place = -1
	game_over_fact = {}
	_reset_game_over_card()
	play_msec = int(extra.get("elapsed", 0)) * 1000  # already in the saved log, on the days it was played
	clock_paused = false
	map_view.reset_view()
	map_view.claim_style = HighScore.train_style()  # the Settings pick, also for a game saved before it changed
	map_view.player_colors = colors
	map_view.g = g
	var log = extra.get("bot_log", {})
	bot_log = log if typeof(log) == TYPE_DICTIONARY else {}
	var feed = extra.get("bot_feed", [])
	bot_feed = feed if typeof(feed) == TYPE_ARRAY else []
	var mine = extra.get("my_log", [])
	my_log = mine if typeof(mine) == TYPE_ARRAY else []
	feed_open = false
	map_view.reset_ticket_view()
	var unpinned = extra.get("unpinned", [])
	if typeof(unpinned) == TYPE_ARRAY:
		for key in unpinned:
			map_view.hidden_tickets[str(key)] = true
	map_view.set_show_tickets(bool(extra.get("show_pinned", true)))
	busy = false
	_advance()
	return true


# Remembers what a bot just did, for the line under its name and the history dialog.
func _log_move(pi: int, event: Dictionary, new_turn: bool) -> void:
	var turns: Array = bot_log.get(pi, [])
	if new_turn or turns.is_empty():
		turns.append([])
		if turns.size() > LOG_TURNS:
			turns.pop_front()
	turns.back().append(event)
	bot_log[pi] = turns
	if new_turn or bot_feed.is_empty() or bot_feed.back().who != pi:
		bot_feed.append({"who": pi, "events": []})
		if bot_feed.size() > FEED_TURNS:
			bot_feed.pop_front()
	bot_feed.back().events.append(event)


func _make_feed_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(SIDE_W, 46)
	b.clip_contents = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Show or hide what the bots have been doing"
	b.pressed.connect(func() -> void:
		feed_open = not feed_open
		_refresh_feed())
	# Its face is drawn by _fill_feed_button: a line of words, then words or card squares.
	var face := VBoxContainer.new()
	face.name = "Face"
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	face.add_theme_constant_override("separation", 2)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.offset_left = 6
	face.offset_right = -6
	face.offset_top = 3
	face.offset_bottom = -3
	return b


func _feed_label(text: String) -> Label:
	var l := _plain(text)
	l.add_theme_font_size_override("font_size", 13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# Who moved last and what they did. A card draw shows one square per card in its color (gray with ? for a blind draw).
func _fill_feed_button(b: Button) -> void:
	var face: VBoxContainer = b.get_node("Face")
	for c in face.get_children():
		face.remove_child(c)
		c.queue_free()
	b.text = ""
	if bot_feed.is_empty():
		face.add_child(_feed_label("Bot moves"))
		return
	var entry: Dictionary = bot_feed.back()
	var e: Dictionary = entry.events.back()
	if e.kind != "up" and e.kind != "down":
		for line in _feed_summary(entry).split("\n"):
			face.add_child(_feed_label(line))
		return
	face.add_child(_feed_label("%s drew" % g.players[entry.who].name))
	var squares := HBoxContainer.new()
	squares.alignment = BoxContainer.ALIGNMENT_CENTER
	squares.add_theme_constant_override("separation", 5)
	squares.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for d in entry.events:
		if d.kind == "up" or d.kind == "down":
			squares.add_child(_card_square(d, Vector2(16, 16)))
	face.add_child(squares)


# A small card: its color for a face-up draw (rainbow for a wild), gray with a ? for a blind draw.
func _card_square(e: Dictionary, size: Vector2) -> PanelContainer:
	var color: String = e.get("color", "gray")
	var sw := _swatch(MapView.CARD_COLORS.get(color, MapView.CARD_COLORS.gray))
	if color == GameState.WILD:
		sw.add_theme_stylebox_override("panel", _rainbow())
	sw.custom_minimum_size = size
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if e.kind == "down" and not e.has("color"):  # a bot's blind draw: nobody else sees the color
		var q := _plain("?")
		q.add_theme_font_size_override("font_size", 12)
		q.add_theme_color_override("font_color", Color("111111"))
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.add_child(q)
	return sw


# Two short lines for the button: who moved last, and what they did.
func _feed_summary(entry: Dictionary) -> String:
	var who: String = g.players[entry.who].name
	var events: Array = entry.events
	var e: Dictionary = events.back()
	match e.kind:
		"claim":
			return "%s built\nroute +%d" % [who, e.points]
		"tickets":
			return "%s took\n%d ticket%s" % [who, e.kept, "" if e.kept == 1 else "s"]
		"up", "down":
			return "%s drew\n%d card%s" % [who, events.size(), "" if events.size() == 1 else "s"]
	return "%s\npassed" % who


# One turn in the list: the bot's name in its color, then words, or a square per card drawn.
func _feed_row(entry: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var who := _plain(g.players[entry.who].name)
	who.add_theme_color_override("font_color", map_view.player_colors[entry.who].lightened(0.3))
	who.add_theme_font_size_override("font_size", 13)
	who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(who)
	var drew := false
	for e in entry.events:
		var text := "passed"
		match e.kind:
			"claim":
				text = "built %s – %s (+%d)" % [e.a, e.b, e.points]
			"tickets":
				text = "took %d ticket%s" % [e.kept, "" if e.kept == 1 else "s"]
			"up", "down":
				if not drew:
					var verb := _plain("drew")
					verb.add_theme_font_size_override("font_size", 13)
					row.add_child(verb)
					drew = true
				row.add_child(_card_square(e, Vector2(16, 18)))
				continue
		var l := _plain(text)
		l.add_theme_font_size_override("font_size", 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
	return row


# Updates the last-move buttons and redraws the list, newest first.
func _refresh_feed() -> void:
	if g == null:
		return
	for b in [feed_button, feed_corner_button]:
		b.disabled = bot_feed.is_empty()
		_fill_feed_button(b)
		var col: Color = _ink(0.14) if bot_feed.is_empty() else map_view.player_colors[bot_feed.back().who]
		for state in ["normal", "hover", "pressed", "disabled"]:
			var sb := _box(Color("2f3e52") if state == "hover" else Color("232e3d"))
			if light_ui:
				sb.bg_color = LOOKS.light.button_hover if state == "hover" else LOOKS.light.button
			sb.border_color = col
			b.add_theme_stylebox_override(state, sb)
	for c in feed_list.get_children():
		feed_list.remove_child(c)
		c.queue_free()
	for k in range(bot_feed.size() - 1, -1, -1):
		feed_list.add_child(_feed_row(bot_feed[k]))
	feed_scroll.scroll_vertical = 0
	_place_feed()


# The list sits against the right side of the map: beside the button column on phones, under the corner button on desktop.
func _place_feed() -> void:
	if feed_panel == null:
		return
	var inset := _inset()
	var top := map_view.offset_top + 8.0
	feed_corner_button.visible = not compact and g != null and not hide_all
	feed_corner_button.offset_left = -(SIDE_W + 20.0)
	feed_corner_button.offset_right = -20.0
	feed_corner_button.offset_top = top
	feed_corner_button.offset_bottom = top + 46.0
	if not compact:
		top += 52.0
	var right := _frame_right() - 4.0 if compact else -20.0
	var width := 250.0 if compact else 320.0
	var room := last_dp.y - inset.x - inset.z if compact else 900.0
	var height := clampf(room + map_view.offset_bottom - map_view.offset_top - 16.0, 100.0, 300.0 if compact else 420.0)
	feed_panel.visible = feed_open and g != null and not bot_feed.is_empty() and not hide_all
	feed_panel.offset_left = right - width
	feed_panel.offset_right = right
	feed_panel.offset_top = top
	feed_panel.offset_bottom = top + height


# A small colored square, like a card: its real color for a face-up draw, gray for a blind one.
func _swatch(color: Color) -> PanelContainer:
	var sw := PanelContainer.new()
	sw.custom_minimum_size = Vector2(22, 22)
	var sb := _box(color)
	sb.border_color = Color(1, 1, 1, 0.7)
	sb.set_border_width_all(1)
	sw.add_theme_stylebox_override("panel", sb)
	return sw


# One bot move as a row of parts: swatch + words for cards, plain words for the rest.
func _event_parts(e: Dictionary) -> Array:
	match e.kind:
		"up":
			var wild: bool = e.color == GameState.WILD
			return [_swatch(MapView.CARD_COLORS.get(e.color, MapView.CARD_COLORS.gray)), _plain("Took a face-up wild" if wild else "Took face-up %s" % e.color)]
		"down":
			if e.has("color"):  # your own draw: you know what you got
				var wild_d: bool = e.color == GameState.WILD
				var sw := _swatch(MapView.CARD_COLORS.get(e.color, MapView.CARD_COLORS.gray))
				if wild_d:
					sw.add_theme_stylebox_override("panel", _rainbow())
				return [sw, _plain("Drew a wild from the deck" if wild_d else "Drew %s from the deck" % e.color)]
			return [_swatch(MapView.CARD_COLORS.gray), _plain("Drew from the deck (color hidden)")]
		"claim":
			return [_plain("Claimed %s – %s (+%d)" % [e.a, e.b, e.points])]
		"tickets":
			return [_plain("Took %d ticket%s" % [e.kept, "" if e.kept == 1 else "s"])]
	return [_plain("Passed")]


func _plain(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


# Tap a player's pill: their last few turns, newest first.
func _show_moves(pi: int) -> void:
	if overlay != null or g == null:
		return
	var box := _open_overlay()
	dialog_rebuild = _show_moves.bind(pi)
	var title := Label.new()
	title.text = "Your summary" if pi == HUMAN else "%s's recent turns" % g.players[pi].name
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var p: Dictionary = g.players[pi]
	var cards := g.hand_size(pi)
	var tix: int = p.tickets.size()
	var summary := Label.new()  # only here, not on the main screen
	summary.text = "%d card%s  ·  %d ticket%s  ·  %d train%s" % [cards, "" if cards == 1 else "s", tix, "" if tix == 1 else "s", p.trains, "" if p.trains == 1 else "s"]
	box.add_child(summary)
	var turns: Array = my_log if pi == HUMAN else bot_log.get(pi, [])
	if pi == HUMAN and not turns.is_empty():
		box.add_child(_section("Your last turns, newest first:"))
	if turns.is_empty():
		box.add_child(_section("Nothing yet."))
	for k in range(turns.size() - 1, -1, -1):
		var row := HFlowContainer.new()  # wraps on a narrow phone
		row.add_theme_constant_override("h_separation", 6)
		row.custom_minimum_size = Vector2(minf(420.0, last_dp.x - 90.0), 0)
		row.add_child(_plain("•"))
		var first := true
		var own_draws: bool = pi == HUMAN and turns[k].all(func(e) -> bool: return e.kind == "up" or e.kind == "down")
		if own_draws:  # your card draws on one short line: Drew ■ red (face-up) + ■ black (deck)
			row.add_child(_plain("Drew"))
		for e in turns[k]:
			if not first:
				row.add_child(_plain("+"))
			first = false
			if own_draws:
				row.add_child(_card_square(e, Vector2(22, 22)))
				var word: String = "wild" if e.get("color", "") == GameState.WILD else e.get("color", "a card")
				row.add_child(_plain("%s (%s)" % [word, "face-up" if e.kind == "up" else "deck"]))
				continue
			for part in _event_parts(e):
				row.add_child(part)
		box.add_child(row)
	var back := Button.new()
	back.text = "Close"
	back.pressed.connect(_close_overlay)
	box.add_child(back)
	for node in overlay.get_children() + overlay.find_children("*", "PanelContainer", true, false) + overlay.find_children("*", "ScrollContainer", true, false):
		_on_tap(node, _close_overlay)


# Pinned = not in hidden_tickets. A ticket you have finished is never pinned.
func _pinned_count() -> int:
	var n := 0
	for tk in g.players[HUMAN].tickets:
		if not g.is_connected_by(HUMAN, tk.a, tk.b) and not map_view.hidden_tickets.has(MapView.ticket_key(tk)):
			n += 1
	return n


func _open_ticket_count() -> int:
	var n := 0
	for tk in g.players[HUMAN].tickets:
		if not g.is_connected_by(HUMAN, tk.a, tk.b):
			n += 1
	return n


func _sync_lines_button() -> void:
	lines_button.text = "Hide pinned" if map_view.show_tickets else "Show pinned"
	lines_button.disabled = _pinned_count() == 0  # nothing pinned: nothing to show or hide
	lines_button.tooltip_text = "Pin a ticket first" if lines_button.disabled else "Hide or show the lines of your pinned tickets"
	my_tickets_button.disabled = _open_ticket_count() == 0


# "Pin tickets": each ticket you hold, in its line color, with a word on the right: Pinned or Unpinned.
# New tickets start pinned; a finished ticket is no longer pinnable.
func _show_my_tickets() -> void:
	if overlay != null or g == null:
		return
	var box := _open_overlay()
	dialog_rebuild = _show_my_tickets
	var title := Label.new()
	title.text = "Pin tickets"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	box.add_child(_section("Pinned tickets are drawn on the map. Tap the word on the right to pin or unpin."))
	# The list scrolls inside its own fixed-height area, so the title above and Close below never leave the screen.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	scroll.get_v_scroll_bar().custom_minimum_size.x = 16  # a wide bar to drag, in case a swipe on a button doesn't scroll
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	box.add_child(scroll)
	# Order: unpinned (still open) first, then pinned, then finished ones last.
	var all: Array = g.players[HUMAN].tickets
	var open_unpinned := func(t) -> bool: return not g.is_connected_by(HUMAN, t.a, t.b) and map_view.hidden_tickets.has(MapView.ticket_key(t))
	var open_pinned := func(t) -> bool: return not g.is_connected_by(HUMAN, t.a, t.b) and not map_view.hidden_tickets.has(MapView.ticket_key(t))
	var kept: Array = all.filter(open_unpinned)
	kept.append_array(all.filter(open_pinned))
	kept.append_array(all.filter(func(t): return g.is_connected_by(HUMAN, t.a, t.b)))
	for tk in kept:
		var key := MapView.ticket_key(tk)
		var col: Color = MapView.TICKET_COLORS[int(tk.get("ci", 0)) % MapView.TICKET_COLORS.size()]
		var done := g.is_connected_by(HUMAN, tk.a, tk.b)
		var pinned := not map_view.hidden_tickets.has(key) and not done
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.modulate = Color(1, 1, 1, 0.45) if done else Color.WHITE  # finished: greyed out
		row.add_child(_swatch(col))
		var l := Label.new()
		l.text = "%s → %s  (%d pts)" % [tk.a, tk.b, tk.points]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(150, 0)
		row.add_child(l)
		var state := Button.new()  # the far-right word
		state.text = "Done ✓" if done else ("Pinned" if pinned else "Unpinned")
		state.custom_minimum_size = Vector2(96, 36)
		state.disabled = done
		if not done and not pinned:
			state.modulate = Color(1, 1, 1, 0.6)
		state.pressed.connect(func() -> void:
			map_view.toggle_ticket(key)
			_refresh()
			_close_overlay()
			_show_my_tickets())
		row.add_child(state)
		list.add_child(row)
	var room := last_dp.y - _inset().x - _inset().z - 190.0  # what is left once the title, hint and Close button are placed
	scroll.custom_minimum_size = Vector2(maxf(minf(440.0, last_dp.x - 90.0), 200.0), clampf(kept.size() * 46.0, 60.0, maxf(room, 120.0)))
	var back := Button.new()
	back.text = "Close"
	back.pressed.connect(_close_overlay)
	box.add_child(back)
	for node in overlay.get_children():
		_on_tap(node, _close_overlay)


func _warn(msg: String) -> void:
	toast.add_theme_stylebox_override("panel", _panel_style(Color("b71c1c", 0.94)))
	toast_label.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	if toast_tween != null:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.6)  # long enough to read on a phone
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.5)
	toast_tween.tween_callback(toast.hide)


# Runs bot turns until the human needs to act (or the game ends).
# Online, every step is sent to the friend; from_net: this step came from them, so it isn't sent back.
func _advance(from_net := false) -> void:
	if busy:
		return
	busy = true
	var my_game := game_id
	var first := true
	while true:
		if net_on and not (first and from_net):
			_net_send_state()
		first = false
		_refresh()
		if g.phase == "over":
			_show_game_over()
			break
		if g.current == HUMAN:
			if not g.pending_tickets.is_empty():
				_show_ticket_dialog()
			break
		if net_on and (remote_seats.has(g.current) or not net_host):
			break  # your friend's turn, or a bot's, which the host's browser plays
		await get_tree().create_timer(0.15 if g.phase == "setup" else 0.8).timeout
		if my_game != game_id:
			return
		var before := g.claimed.keys()
		var mover: int = g.current
		var new_turn := g.draws_this_turn == 0  # a second draw belongs to the same turn
		Bot.take_turn(g)
		_log_move(mover, Bot.last_event, new_turn)
		for ri in g.claimed:
			if not before.has(ri):
				map_view.flash(ri)
	busy = false


func _can_act() -> bool:
	return not busy and g.phase == "play" and g.current == HUMAN and g.pending_tickets.is_empty()


func _on_route_clicked(i: int) -> void:
	if not _can_act():
		return
	var opts := g.claim_options(i)
	var r: Dictionary = g.board.routes[i]
	if opts.is_empty():
		_warn("%s – %s: %s" % [r.a, r.b, g.can_claim(i, r.color if r.color != "gray" else MapData.colors_of(g.board)[0])])
		return
	if compact and not building:  # phones: a tap picks the route, and only Build claims it
		map_view.selected_route = i
		map_view.queue_redraw()
		claim_label.text = "%s – %s · %d train%s" % [_short(r.a), _short(r.b), r.length, "" if r.length == 1 else "s"]
		claim_bar.offset_top = map_view.offset_top + 6.0
		claim_bar.visible = true
		return
	_cancel_claim()
	if r.color == "gray" and opts.size() > 1:  # gray routes: you pick which color to pay with
		_choose_color(i, opts)
		return
	_claim_with(i, opts[0])


func _confirm_claim() -> void:
	var i := map_view.selected_route
	if i < 0:
		return
	building = true
	_on_route_clicked(i)
	building = false


func _cancel_claim() -> void:
	if claim_bar != null:
		claim_bar.visible = false
	if map_view != null and map_view.selected_route != -1:
		map_view.selected_route = -1
		map_view.queue_redraw()


# A city as the map writes it, e.g. "Wash. Hts." for Washington Heights.
func _short(city: String) -> String:
	return g.board.short_names.get(city, city) if g != null else city


func _celebrate_route_claim(route_index: int) -> void:
	var style := HighScore.route_celebration()
	if style == "off" or map_view == null or celebration_fx == null:
		return
	var r: Dictionary = map_view.board.routes[route_index]
	var pts: int = MapData.ROUTE_POINTS[r.length]
	map_view.celebrate_claim(route_index, style)
	celebration_fx.play_route(map_view.route_screen_segments(route_index), pts, style, _human_color())


# Remembers what you just did, for your summary (tap your own player).
func _log_mine(event: Dictionary, new_turn: bool) -> void:
	if new_turn or my_log.is_empty():
		my_log.append([])
		if my_log.size() > LOG_TURNS:
			my_log.pop_front()
	my_log.back().append(event)


func _do_human_claim(route_index: int, color: String) -> void:
	if g.claim_route(route_index, color) != "":
		return
	var r: Dictionary = g.board.routes[route_index]
	_log_mine({"kind": "claim", "a": r.a, "b": r.b, "points": MapData.ROUTE_POINTS[r.length]}, true)
	last_human_claim = route_index
	_celebrate_route_claim(route_index)
	_advance()


func _claim_with(i: int, color: String) -> void:
	var wilds := g.wilds_needed(i, color)
	if wilds > 0:
		_confirm_wild(i, color, wilds)
		return
	_do_human_claim(i, color)


# Gray routes accept any single color, so the player chooses which cards to spend.
func _choose_color(route_index: int, opts: Array) -> void:
	if overlay != null:
		return
	var r: Dictionary = g.board.routes[route_index]
	var box := _open_overlay()
	var title := Label.new()
	title.text = "Pay with which color?"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var info := Label.new()
	info.text = "%s – %s needs %d cards of one color." % [r.a, r.b, r.length]
	box.add_child(info)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for color in opts:
		var have: int = g.players[HUMAN].hand.get(color, 0)
		var wilds := g.wilds_needed(route_index, color)
		var b := _card_button(color, "%d" % mini(have, r.length) + ("\n+%d ★" % wilds if wilds > 0 else ""))
		b.custom_minimum_size = Vector2(72, 84)
		b.pressed.connect(func() -> void:
			_close_overlay()
			_claim_with(route_index, color))
		row.add_child(b)
	box.add_child(row)
	var hint := Label.new()
	hint.text = "★ marks wild cards the build would also use."
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(_close_overlay)
	box.add_child(cancel)


# Asks before a claim spends wild cards, which are the most valuable cards in the hand.
func _confirm_wild(route_index: int, color: String, wilds: int) -> void:
	if overlay != null:
		return
	var r: Dictionary = g.board.routes[route_index]
	var box := _open_overlay()
	var title := Label.new()
	title.text = "Use %d wild card%s?" % [wilds, "" if wilds == 1 else "s"]
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var info := Label.new()
	info.text = "%s – %s (%d trains) will use %d %s card%s and %d wild.\nYou have %d wild in hand." % [
		r.a, r.b, r.length, r.length - wilds, color, "" if r.length - wilds == 1 else "s", wilds,
		g.players[HUMAN].hand.get(GameState.WILD, 0)]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var build := Button.new()
	build.text = "Build it"
	build.custom_minimum_size = Vector2(140, 48)
	build.pressed.connect(func() -> void:
		_close_overlay()
		_do_human_claim(route_index, color))
	row.add_child(build)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(140, 48)
	cancel.pressed.connect(_close_overlay)
	row.add_child(cancel)
	box.add_child(row)


func _on_face_up(i: int) -> void:
	if not _can_act():
		return
	var card: String = g.face_up[i]
	var new_turn := g.draws_this_turn == 0  # a second draw belongs to the same turn
	var err := g.draw_face_up(i)
	if err != "":
		_warn(err)
		return
	_log_mine({"kind": "up", "color": card}, new_turn)
	if g.current != HUMAN and g.phase == "play":  # that was your second draw: let the new face-up card sink in before the bots move
		var my_game := game_id
		holding = true
		_refresh()
		await get_tree().create_timer(1.0).timeout
		holding = false
		if my_game != game_id:
			return  # a new game was started meanwhile
	_advance()


func _on_deck() -> void:
	if not _can_act():
		return
	var before: Dictionary = g.players[HUMAN].hand.duplicate()
	var new_turn := g.draws_this_turn == 0
	var err := g.draw_face_down()
	if err != "":
		_warn(err)
		return
	var got := ""
	for c in g.players[HUMAN].hand:
		if int(g.players[HUMAN].hand[c]) > int(before.get(c, 0)):
			got = c
	_log_mine({"kind": "down", "color": got} if got != "" else {"kind": "down"}, new_turn)
	_advance()


func _on_tickets() -> void:
	if not _can_act():
		return
	var open: Array = g.players[HUMAN].tickets.filter(func(tk): return not g.is_connected_by(HUMAN, tk.a, tk.b))
	if open.is_empty() or overlay != null:
		_draw_tickets()
		return
	# More tickets mean more to finish, and each unfinished one costs points at the end, so check first.
	var box := _open_overlay()
	var title := Label.new()
	title.text = "You still have %d unfinished ticket%s" % [open.size(), "" if open.size() == 1 else "s"]
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	var lost := 0
	for tk in open:
		var l := Label.new()
		l.text = "%s → %s   (−%d if unfinished)" % [tk.a, tk.b, tk.points]
		box.add_child(l)
		lost += tk.points
	box.add_child(_section("Your cards"))
	box.add_child(_hand_row(compact))
	box.add_child(_section("They would cost you %d points now. Draw more tickets anyway?" % lost))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var yes := Button.new()
	yes.text = "Draw tickets"
	yes.custom_minimum_size = Vector2(140, 48)
	yes.pressed.connect(func() -> void:
		_close_overlay()
		_draw_tickets())
	row.add_child(yes)
	var no := Button.new()
	no.text = "Cancel"
	no.custom_minimum_size = Vector2(140, 48)
	no.pressed.connect(_close_overlay)
	row.add_child(no)
	box.add_child(row)


func _draw_tickets() -> void:
	var err := g.draw_tickets()
	if err != "":
		_warn(err)
		return
	_refresh()
	_show_ticket_dialog()


# Phones: a ticket's chip zooms the map onto its two cities; the same chip again goes back to the whole map.
func _focus_ticket(key: String, a: String, b: String) -> void:
	if focused_ticket == key:
		focused_ticket = ""
		map_view.clear_focus()
	else:
		focused_ticket = key
		map_view.focus_on(a, b)
	_refresh()


# Shown once, the first time you play on a phone.
func _maybe_zoom_tip() -> void:
	if not compact or HighScore.seen_tip("zoom"):
		return
	HighScore.mark_tip("zoom")
	await get_tree().create_timer(1.0).timeout
	_tip("Tip: pinch or double-tap the map to zoom. Tap a ticket to find it.")


func _tip(msg: String) -> void:
	_warn(msg)
	toast.add_theme_stylebox_override("panel", _panel_style(Color(0.13, 0.3, 0.5, 0.95)))
	toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(5.0)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.6)
	toast_tween.tween_callback(toast.hide)


# ---- Refresh ----

func _refresh() -> void:
	_save_game()
	if map_view.selected_route >= 0 and (g.current != HUMAN or g.phase != "play" or g.claimed.has(map_view.selected_route)):
		_cancel_claim()
	for c in score_box.get_children():
		score_box.remove_child(c)
		c.queue_free()
	for i in g.players.size():
		var chip := PlayerChip.new()
		# on a phone the pills shrink to share the room beside the button column
		chip.set_compact(compact, clampf((last_dp.x - SIDE_W - 24.0 - 10.0 * g.players.size()) / g.players.size(), 90.0, 128.0))
		chip.color = map_view.player_colors[i]
		chip.initial = g.players[i].name.left(1)
		chip.player_name = g.players[i].name
		chip.max_trains = g.starting_trains(g.players.size())
		chip.trains = g.players[i].trains
		chip.cards = g.hand_size(i)
		chip.tickets = g.players[i].tickets.size()
		var turns: Array = bot_log.get(i, [])
		chip.last_move = turns.back() if not turns.is_empty() else []
		var who := i
		_on_tap(chip, func() -> void: _show_moves(who))
		chip.score = g.players[i].score
		chip.active = i == g.current and g.phase != "over"
		score_box.add_child(chip)
	_place_map()

	for holder in [ticket_flow, ticket_line]:
		for c in holder.get_children():
			holder.remove_child(c)
			c.queue_free()
	var mine_tickets := []
	for k in g.players[HUMAN].tickets.size():
		var tk: Dictionary = g.players[HUMAN].tickets[k]
		var col: Color = MapView.TICKET_COLORS[int(tk.get("ci", k)) % MapView.TICKET_COLORS.size()]
		var done := g.is_connected_by(HUMAN, tk.a, tk.b)
		if done:
			map_view.hidden_tickets[MapView.ticket_key(tk)] = true  # finishing a ticket unpins it
		mine_tickets.append({"a": tk.a, "b": tk.b, "points": tk.points, "color": col, "done": done})
		var tchip := TicketChip.new()
		tchip.set_compact(compact)
		tchip.color = col
		tchip.points = tk.points
		tchip.done = done
		tchip.tooltip_text = "%s → %s  (click to show/hide on the map)" % [tk.a, tk.b]
		var tkey := MapView.ticket_key(tk)
		tchip.set_shown(not map_view.hidden_tickets.has(tkey))
		tchip.focused = compact and focused_ticket == tkey
		var ta: String = tk.a
		var tb: String = tk.b
		tchip.clicked.connect(func():
			if compact:  # phones: tap a ticket to zoom onto its two ends, tap again to see the whole map
				_focus_ticket(tkey, ta, tb)
				return
			if done:
				_warn("Finished tickets can't be pinned")
				return
			map_view.toggle_ticket(tkey)
			tchip.set_shown(not map_view.hidden_tickets.has(tkey))
			_sync_lines_button())
		(ticket_line if compact else ticket_flow).add_child(tchip)
	map_view.tickets = mine_tickets
	_sync_lines_button()

	var mine := g.phase == "play" and g.current == HUMAN
	map_view.turn_color = Color.TRANSPARENT if g.phase == "over" else map_view.player_colors[g.current]
	var fsb := _panel_style(Color(0.1, 0.14, 0.19, 0.92))
	fsb.border_color = map_view.player_colors[HUMAN] if mine else _ink(0.08)
	fsb.set_border_width_all((2 if compact else 4) if mine else 1)
	if compact:
		fsb.set_content_margin_all(4)
	bar_frame.add_theme_stylebox_override("panel", fsb)

	map_view.queue_redraw()
	_rebuild_bar()
	_refresh_feed()


# The player's cards, one colored box per color with its count.
func _hand_row(small: bool) -> HBoxContainer:
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 4)
	for card in MapData.colors_of(g.board) + [GameState.WILD]:
		var n: int = g.players[HUMAN].hand.get(card, 0)
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(28, 36) if small else Vector2(60, 84)
		pc.add_theme_stylebox_override("panel", _rainbow() if card == GameState.WILD else _box(MapView.CARD_COLORS[card]))
		pc.modulate.a = 1.0 if n > 0 else 0.35
		var l := Label.new()
		l.text = ("★%d" if small else "★\n%d") % n if card == GameState.WILD else "%d" % n
		l.add_theme_font_size_override("font_size", 12 if small else 22)
		if card == GameState.WILD:
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
			l.add_theme_constant_override("outline_size", 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", _text_color(card))
		pc.add_child(l)
		hrow.add_child(pc)
	return hrow


func _rebuild_bar() -> void:
	for c in bar.get_children():
		if c == ticket_flow or c == ticket_scroll:
			continue
		bar.remove_child(c)
		c.queue_free()
	var live := g.phase == "play" and g.current == HUMAN and g.pending_tickets.is_empty()

	bar.add_theme_constant_override("separation", 12 if compact else 40)
	ticket_flow.visible = not compact
	ticket_scroll.visible = compact
	ticket_scroll.custom_minimum_size.y = 30.0 if compact else 0.0
	draw_button.disabled = not live
	tickets_button.disabled = not live or g.draws_this_turn > 0 or g.ticket_deck.is_empty()
	if not live and not holding:
		tray_open = false
	var market := VBoxContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for i in g.face_up.size():
		var card: String = g.face_up[i]
		var b := _card_button(card if card != "" else "gray", "★" if card == GameState.WILD else "")
		b.disabled = not live or card == ""
		b.pressed.connect(_on_face_up.bind(i))
		row.add_child(b)
	var deck := _card_button("gray", "DECK\n%d" % (g.train_deck.size() + g.discard.size()))
	deck.disabled = not live
	deck.pressed.connect(_on_deck)
	row.add_child(deck)
	var tb := Button.new()
	tb.text = "TICKETS\n%d" % g.ticket_deck.size()
	tb.custom_minimum_size = Vector2(100, 84)
	tb.disabled = not live or g.draws_this_turn > 0 or g.ticket_deck.is_empty()
	tb.pressed.connect(_on_tickets)
	row.add_child(tb)
	# Two pips show draws taken this turn. They always take their space (just invisible off-turn)
	# so the bar never changes width when the turn passes.
	var pips := Label.new()
	var taken := mini(g.draws_this_turn, 2) if live else 0
	pips.text = "●".repeat(taken) + "○".repeat(2 - taken)
	pips.custom_minimum_size = Vector2(52, 84)
	pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pips.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pips.add_theme_font_size_override("font_size", 22)
	pips.add_theme_color_override("font_color", map_view.player_colors[HUMAN])
	pips.modulate.a = 1.0 if live else 0.0
	row.add_child(pips)
	market.add_child(row)
	if not compact:
		bar.add_child(market)
	else:
		market.free()

	var hand := VBoxContainer.new()
	hand.add_child(_hand_row(compact))
	bar.add_child(hand)
	if compact:
		bar.move_child(ticket_scroll, -1)  # cards on the left, ticket badges beside them on one line
	else:
		bar.move_child(ticket_flow, 0)

	# The map ends where the bottom strip begins, so the strip never covers it.
	# It only ever grows, so the map doesn't jump when the bar's height wobbles.
	var max_bar := last_dp.y * 0.45 if compact else INF  # even a glitchy reading can't take more than 45% of the height
	bar_height = minf(maxf(bar_height, bar_frame.get_combined_minimum_size().y), max_bar)
	_place_map()
	_rebuild_tray(live or holding)


# The face-up cards and the deck, in a tray above the bottom strip. Stays open between your two draws.
# The tray sits above the bottom bar, plus however far it has been dragged.
func _place_tray() -> void:
	tray.offset_left = 8.0 + _inset().w + tray_shift.x
	tray.offset_right = _frame_right() + tray_shift.x
	tray.offset_bottom = (-(8.0 + _inset().z) if hide_bottom else -(bar_height + 16.0 + _inset().z)) + tray_shift.y


func _drag_tray(ev: InputEvent, state: Dictionary) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		state.down = ev.pressed
	elif ev is InputEventMouseMotion and state.down:
		var r := tray.get_global_rect()
		var screen := get_viewport_rect().size
		tray_shift += Vector2(clampf(ev.relative.x, -r.position.x, screen.x - r.end.x), clampf(ev.relative.y, -r.position.y, screen.y - r.end.y))
		_place_tray()


func _rebuild_tray(live_now := true) -> void:
	for c in tray.get_children():
		tray.remove_child(c)
		c.queue_free()
	var live := (live_now and g != null and g.phase == "play" and g.current == HUMAN and g.pending_tickets.is_empty()) or holding
	tray.visible = compact and tray_open and live and not hide_all  # "Map only" hides it too
	if not tray.visible:
		return
	_place_tray()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	tray.add_child(row)
	for i in g.face_up.size():
		var card: String = g.face_up[i]
		var b := _card_button(card if card != "" else "gray", "★" if card == GameState.WILD else "")
		b.custom_minimum_size = Vector2(54, 68)
		b.disabled = card == "" or holding
		b.pressed.connect(_on_face_up.bind(i))
		row.add_child(b)
	var deck := _card_button("gray", "DECK\n%d" % (g.train_deck.size() + g.discard.size()))
	deck.disabled = holding
	deck.custom_minimum_size = Vector2(70, 68)
	deck.add_theme_font_size_override("font_size", 13)
	deck.pressed.connect(_on_deck)
	row.add_child(deck)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var hint := Label.new()
	hint.text = "⠿ draw 2\n(a ★ counts\nas both)"
	hint.mouse_filter = Control.MOUSE_FILTER_STOP  # the tray moves when dragged by its text or empty space
	hint.mouse_default_cursor_shape = Control.CURSOR_DRAG
	hint.gui_input.connect(_drag_tray.bind(tray_drag))
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1, 1, 1, 0.7)
	row.add_child(hint)
	var close := Button.new()
	close.text = "✕"
	close.custom_minimum_size = Vector2(44, 44)
	close.pressed.connect(func() -> void:
		tray_open = false
		_rebuild_tray())
	row.add_child(close)


# ---- Overlays ----

func _open_overlay(use_phone_scroll := false, fit_width := false) -> VBoxContainer:
	_close_overlay()
	overlay = Control.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var solid := _panel_style(Color("1b2430"))  # opaque, so the map and buttons behind don't show through
	solid.set_border_width_all(2)
	solid.border_color = _ink(0.18)
	panel.add_theme_stylebox_override("panel", solid)
	if compact and use_phone_scroll:
		dialog_scroll = ScrollContainer.new()
		dialog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		dialog_scroll.follow_focus = true
		dialog_scroll.scroll_deadzone = 8
		var scrollbar := dialog_scroll.get_v_scroll_bar()
		scrollbar.custom_minimum_size.x = 20
		scrollbar.add_theme_stylebox_override("scroll", _box(LOOKS.light.field if light_ui else Color("293746")))
		scrollbar.add_theme_stylebox_override("grabber", _box(Color("a4b7cc")))
		scrollbar.add_theme_stylebox_override("grabber_highlight", _box(Color("cfdded")))
		scrollbar.add_theme_stylebox_override("grabber_pressed", _box(Color("cfdded")))
		overlay.add_child(dialog_scroll)
		dialog_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fit_dialog_scroll()
		dialog_scroll.add_child(panel)
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var center := CenterContainer.new()
		overlay.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var inset := _inset()
		center.offset_left = inset.w
		center.offset_right = -inset.y
		center.offset_top = inset.x
		center.offset_bottom = -inset.z
		if compact and fit_width:  # a short dialog like the menu: only as wide as its buttons, centered both ways
			var fit_scroll := ScrollContainer.new()
			fit_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED  # widens to the panel, margins and all
			fit_scroll.custom_minimum_size = Vector2(minf(360.0, last_dp.x - inset.y - inset.w - 16.0), last_dp.y - inset.x - inset.z - 16.0)
			center.add_child(fit_scroll)
			var fit_center := CenterContainer.new()
			fit_center.custom_minimum_size = fit_scroll.custom_minimum_size
			fit_scroll.add_child(fit_center)
			fit_center.add_child(panel)
			panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		elif compact:
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(minf(last_dp.x - inset.y - inset.w - 16.0, 760.0), last_dp.y - inset.x - inset.z - 16.0)
			center.add_child(scroll)
			scroll.add_child(panel)
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10 if compact else 18)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(minf(440.0, last_dp.x - 70.0) if compact else 440.0, 0)
	box.add_theme_constant_override("separation", 6 if compact else 10)
	if compact and not use_phone_scroll:
		box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	margin.add_child(box)
	return box


func _fit_dialog_scroll() -> void:
	var inset := _inset()
	var side_margin := maxf(8.0, (last_dp.x - inset.w - inset.y - dialog_max_width) / 2.0)
	var bottom_covered := 0.0
	if OS.has_feature("web"):
		var visible_bottom := float(JavaScriptBridge.eval("window.visualViewport ? window.visualViewport.height + window.visualViewport.offsetTop : window.innerHeight"))
		if visible_bottom > 0.0:
			bottom_covered = maxf(0.0, last_dp.y - visible_bottom)
	dialog_scroll.offset_left = inset.w + side_margin
	dialog_scroll.offset_right = -inset.y - side_margin
	dialog_scroll.offset_top = inset.x + 8.0
	dialog_scroll.offset_bottom = -maxf(inset.z, bottom_covered) - 8.0


func _close_ticket_picker() -> void:
	if map_view != null and not map_view.preview.is_empty():
		map_view.preview = []
		map_view.queue_redraw()
	picker_panel = null
	if ticket_overlay != null:
		ticket_overlay.queue_free()
		ticket_overlay = null
	if map_view != null:
		_place_map()


func _close_overlay() -> void:
	dialog_rebuild = Callable()
	dialog_scroll = null
	dialog_max_width = 760.0
	if celebration_fx != null:
		celebration_fx.stop_victory()
	if map_view != null:
		map_view.set_victory_glow(false)
	win_card = null
	match_review = null
	end_map = null
	if overlay != null:
		overlay.queue_free()
		overlay = null


func _show_ticket_dialog() -> void:
	if ticket_overlay != null:
		return
	# A strip over the bottom bar, not a centered popup, so the map stays visible while you choose:
	# each ticket you check is drawn on the map straight away.
	ticket_overlay = Control.new()
	ticket_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ticket_overlay)
	ticket_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	ticket_overlay.add_child(panel)
	picker_panel = panel
	panel.visible = not hide_all
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 8.0 + _inset().w
	panel.offset_right = _frame_right()
	panel.offset_bottom = -(6.0 + _inset().z)
	panel.custom_minimum_size.y = bar_height if compact else bar_frame.size.y  # it takes the bottom bar's place, at the bar's height
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.1, 0.14, 0.19, 0.98)))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4 if compact else 10)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(stack)
	# No cards in the picker itself: your hand and the draw cards sit just above it (_build_cards_peek).
	var suggested_pair := g.opening_shared_trains >= 0
	if suggested_pair and not compact:
		var note := "Suggested pair shares %d train spaces." % g.opening_shared_trains
		if g.opening_shared_trains == 0:
			note = "Suggested pair checked."
		stack.add_child(_section(note))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6 if compact else 12)
	stack.add_child(row)
	var title := Label.new()
	title.text = ("Keep\n%d+" if compact else "Choose tickets\nkeep at least %d\nchecked ones show on the map") % g.min_keep
	title.add_theme_font_size_override("font_size", 13 if compact else 16)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)

	var confirm := Button.new()
	confirm.text = "Keep" if compact else "Keep\nselected"
	confirm.custom_minimum_size = Vector2(64 if compact else 120, 0)
	if compact:
		_tint_button(confirm, Color("2e7d32"))
	var boxes: Array = []
	var frames: Array = []
	var update := func() -> void:
		var n := 0
		var shown: Array = []
		for i in boxes.size():
			var on: bool = boxes[i].button_pressed
			var col: Color = MapView.TICKET_COLORS[int(g.pending_tickets[i].ci) % MapView.TICKET_COLORS.size()]  # fixed per ticket
			var sb := _box(Color(col, 0.18 if on else 0.0))
			sb.border_color = col if on else _ink(0.25)
			frames[i].add_theme_stylebox_override("panel", sb)
			if on:
				n += 1
				var tk: Dictionary = g.pending_tickets[i]
				shown.append({"a": tk.a, "b": tk.b, "points": tk.points, "color": col, "done": false})
		confirm.disabled = n < g.min_keep
		map_view.preview = shown
		map_view.queue_redraw()
	for tk in g.pending_tickets:
		var frame := PanelContainer.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cb: Button
		if compact:  # a flat toggle, no checkbox icon, names as the map writes them: fits the bar's height
			cb = Button.new()
			cb.toggle_mode = true
			cb.flat = true
			cb.text = "%s → %s · %d" % [_short(tk.a), _short(tk.b), tk.points]
			cb.add_theme_font_size_override("font_size", 12)
			cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cb.custom_minimum_size = Vector2(70, 0)
			cb.focus_mode = Control.FOCUS_NONE
			for st in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
				var pad := StyleBoxEmpty.new()
				pad.set_content_margin_all(2)
				cb.add_theme_stylebox_override(st, pad)
			cb.add_theme_color_override("font_pressed_color", _ink())
			cb.add_theme_color_override("font_hover_pressed_color", _ink())
			cb.add_theme_color_override("font_color", _ink(0.55))
		else:
			cb = CheckBox.new()
			cb.text = "%s → %s\n%d pts" % [tk.a, tk.b, tk.points]
		cb.tooltip_text = "%s → %s, %d points" % [tk.a, tk.b, tk.points]
		cb.button_pressed = not suggested_pair or boxes.size() < 2
		cb.toggled.connect(func(_on: bool) -> void: update.call())
		frame.add_child(cb)
		boxes.append(cb)
		frames.append(frame)
		row.add_child(frame)
	confirm.pressed.connect(func() -> void:
		var idx: Array = []
		for i in boxes.size():
			if boxes[i].button_pressed:
				idx.append(i)
		var err := g.keep_tickets(idx)
		if err != "":
			_warn(err)
			return
		_log_mine({"kind": "tickets", "kept": idx.size()}, true)
		_close_ticket_picker()
		busy = false
		_advance())
	row.add_child(confirm)
	update.call()
	cards_peek = _build_cards_peek()
	ticket_overlay.add_child(cards_peek)
	_place_map()


func _build_cards_peek() -> PanelContainer:
	var peek := PanelContainer.new()
	var sb := _panel_style(Color(0.1, 0.14, 0.19, 0.98))
	sb.set_content_margin_all(4)
	peek.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	peek.add_child(row)
	row.add_child(_section("Your cards"))
	var hand := _hand_row(true)
	if not compact:  # room for bigger ones
		for pc in hand.get_children():
			pc.custom_minimum_size = Vector2(44, 52)
			pc.get_child(0).add_theme_font_size_override("font_size", 18)
	row.add_child(hand)
	# To the right of your hand: what there is to draw. Only to look at; you draw from the bar after Keep.
	row.add_child(VSeparator.new())
	row.add_child(_section("To draw"))
	row.add_child(_draw_row())
	return peek


# The face-up cards and the deck, as they look in the bar but not tappable.
func _draw_row() -> HBoxContainer:
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 4)
	var cards: Array = g.face_up.filter(func(c: String) -> bool: return c != "")
	cards.append("deck")
	for card in cards:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(22, 36) if compact else Vector2(44, 52)
		pc.add_theme_stylebox_override("panel", _rainbow() if card == GameState.WILD else _box(MapView.CARD_COLORS["gray" if card == "deck" else card]))
		var l := Label.new()
		if card == "deck":
			l.text = "DECK\n%d" % (g.train_deck.size() + g.discard.size())
		elif card == GameState.WILD:
			l.text = "★"
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
			l.add_theme_constant_override("outline_size", 5)
		l.add_theme_font_size_override("font_size", (9 if card == "deck" else 12) if compact else (13 if card == "deck" else 18))
		l.add_theme_color_override("font_color", _text_color("gray" if card == "deck" else card))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(l)
		drow.add_child(pc)
	return drow


# Sits on top of the picker, and the map ends above it so no stop is hidden while you choose.
func _place_cards_peek() -> void:
	if cards_peek == null or not is_instance_valid(cards_peek) or picker_panel == null:
		return
	cards_peek.visible = not hide_all
	if hide_all:
		return
	var below := 6.0 + _inset().z + maxf(picker_panel.get_combined_minimum_size().y, picker_panel.custom_minimum_size.y) + 4.0
	var height := cards_peek.get_combined_minimum_size().y
	cards_peek.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cards_peek.offset_left = 8.0 + _inset().w
	cards_peek.offset_right = cards_peek.offset_left + cards_peek.get_combined_minimum_size().x
	cards_peek.offset_bottom = -below
	cards_peek.offset_top = -below - height
	map_view.offset_bottom = minf(map_view.offset_bottom, -(below + height + 4.0))


# The game-over screen: only a fare card on black. It flips over to say how long you played today and to go
# outside, with a New York fact and its Wikipedia link. The wording (one of four) and the celebration (one of ten)
# are picked at random. The close button in the corner is the only other thing on screen.
func _show_game_over() -> void:
	_bank_time()
	shown_game = GameState.new(["You", "Bot"], randi(), false, setup_board) if game_over_preview else g
	var scores := shown_game.final_scores()
	scores.sort_custom(func(a, b): return a.total > b.total)
	_close_overlay()
	dialog_rebuild = _show_game_over
	var human_won: bool = scores[0].player == HUMAN or game_over_preview
	var mine: int = scores.filter(func(sc): return sc.player == HUMAN)[0].total
	var opponents: Array = []
	for i in shown_game.players.size():
		if i != HUMAN:
			opponents.append(shown_game.players[i].name)
	if game_over_preview:
		game_over_place = 0
	elif game_over_place < 0 and not game_online:  # the leaderboard is for games against bots
		game_over_place = HighScore.submit(mine, opponents.size(), g.players[HUMAN].name, opponents,
			play_msec / 1000, g.board_id)
	if game_over_fact.is_empty():
		game_over_fact = NycFacts.pick()
	if game_over_wording < 0:
		game_over_wording = randi() % WinCard.WORDINGS.size()
	if game_over_style == "":
		game_over_style = _win_style_now()
	if game_over_when.is_empty():
		game_over_when = Time.get_datetime_dict_from_system()

	overlay = Control.new()
	_stay_dark(overlay)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK  # nothing of the game shows behind the card
	overlay.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	win_card = WinCard.new()
	win_card.wording = game_over_wording
	win_card.minutes = _today_seconds() / 60
	win_card.routes = shown_game.routes_of(HUMAN).size()
	win_card.fact = game_over_fact
	win_card.when = game_over_when
	win_card.flipped = game_over_flipped
	win_card.avail_provider = _win_card_area
	win_card.z_index = 60  # above the confetti, which falls over the black between the card and the edges
	overlay.add_child(win_card)
	win_card.score_details_requested.connect(_show_match_review.bind(scores))
	# The hidden badge's fireworks burst in front of the card, so they show even on a phone
	# where the card fills nearly the whole screen.
	egg_fx = CelebrationFx.new()
	overlay.add_child(egg_fx)
	egg_fx.z_index = 61
	win_card.easter_egg.connect(func() -> void: egg_fx.burst_colors(CelebrationFx.RAINBOW))
	egg_show = -1
	win_card.hole_tapped.connect(_next_show)
	if not game_over_flipped:
		get_tree().create_timer(2.4).timeout.connect(func() -> void: game_over_flipped = true)

	var close := Button.new()
	close.text = "✕"
	close.tooltip_text = "Close"
	close.custom_minimum_size = Vector2(48, 48)
	close.add_theme_font_size_override("font_size", 22)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close.add_theme_color_override(key, Color("d8d8d8"))
	for st in ["normal", "hover", "pressed", "focus"]:
		var round_sb := StyleBoxFlat.new()
		round_sb.bg_color = Color("111111") if st != "hover" else Color("222222")
		round_sb.set_corner_radius_all(24)
		round_sb.set_border_width_all(2)
		round_sb.border_color = Color("3a3a3a")
		close.add_theme_stylebox_override(st, round_sb)
	close.z_index = 60
	overlay.add_child(close)
	win_card.no_flip.append(close)
	close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	var inset := _inset()
	close.offset_right = -12.0 - inset.y
	close.offset_left = close.offset_right - 48.0
	close.offset_top = 10.0 + inset.x
	close.offset_bottom = close.offset_top + 48.0
	close.pressed.connect(func() -> void:
		if match_review != null:
			match_review.back_requested.emit()  # on score details, ✕ goes back to the card
		elif game_over_preview:
			_end_game_over_preview()
		else:
			_show_setup())  # the game is over: ✕ leads to a new game, not back to the finished board
	win_card.route_map_requested.connect(_show_end_map.bind(close))

	if human_won and HighScore.win_celebration() != "off":
		celebration_fx.start_victory(game_over_style, _human_color())


# The black hole on the card backs: swaps whatever is celebrating for the next kind of show.
func _next_show() -> void:
	egg_show += 1
	celebration_fx.clear_all()
	egg_fx.start_show(egg_show)


# The celebration picked in Settings; "Surprise me" picks one of the kinds at random.
func _win_style_now() -> String:
	var choice := HighScore.win_celebration()
	return CelebrationFx.random_victory_style() if choice == "random" else choice


func _show_match_review(scores: Array) -> void:
	if match_review != null:
		return
	game_over_flipped = true
	win_card.hide()
	celebration_fx.stop_victory()
	match_review = MatchReview.new()
	match_review.game = shown_game
	match_review.human = HUMAN
	match_review.scores = scores
	match_review.when = game_over_when
	match_review.area_provider = _win_card_area
	match_review.z_index = 60
	overlay.add_child(match_review)
	match_review.easter_egg.connect(func() -> void: egg_fx.burst_colors(CelebrationFx.TRANS_PRIDE))
	match_review.hole_tapped.connect(_next_show)
	match_review.back_requested.connect(func() -> void:
		match_review.hide()
		match_review.queue_free()
		match_review = null
		win_card.show()
		win_card.relayout()
		win_card.focus_score_link())


# The finished board and nothing else, like "Map only" in a game. ✕ goes back to the card.
func _show_end_map(card_close: Button) -> void:
	if end_map != null or match_review != null:
		return
	game_over_flipped = true
	win_card.hide()
	card_close.hide()  # the map has its own ✕ in the same corner
	celebration_fx.stop_victory()
	egg_fx.clear_all()
	end_map = Control.new()
	end_map.z_index = 60
	overlay.add_child(end_map)
	end_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var map := MapView.new()
	map.name = "Map"
	map.g = shown_game
	map.my_seat = HUMAN
	map.player_colors = map_view.player_colors
	map.claim_style = map_view.claim_style
	map.tickets = map_view.tickets
	map.hidden_tickets = map_view.hidden_tickets.duplicate()
	end_map.add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := _inset()
	map.offset_left = inset.w
	map.offset_top = inset.x
	map.offset_right = -inset.y
	map.offset_bottom = -inset.z
	map.controls.visible = map_view.controls.visible
	map.set_show_tickets(map_view.show_tickets)
	var close := card_close.duplicate(0) as Button  # looks the same, without the card's signals
	close.name = "Close"
	close.visible = true
	end_map.add_child(close)
	close.pressed.connect(func() -> void:
		end_map.hide()
		end_map.queue_free()
		end_map = null
		card_close.show()
		win_card.show()
		win_card.relayout()
		win_card.focus_map_link())


# Where the game-over card may sit: the whole screen minus the notch, the home bar, and any browser bar
# covering the bottom of the page.
func _win_card_area() -> Rect2:
	var inset := _inset()
	var bottom_covered := 0.0
	if OS.has_feature("web") and compact:
		var visible_bottom := float(JavaScriptBridge.eval("window.visualViewport ? window.visualViewport.height + window.visualViewport.offsetTop : window.innerHeight"))
		if visible_bottom > 0.0:
			bottom_covered = maxf(0.0, last_dp.y - visible_bottom)
	var size := get_viewport_rect().size
	var margin := 10.0 if compact else 40.0
	var top := inset.x + margin
	var left := inset.w + margin
	var right := size.x - inset.y - margin
	var bottom := size.y - maxf(inset.z, bottom_covered) - margin
	return Rect2(left, top, maxf(right - left, 100.0), maxf(bottom - top, 100.0))


func _show_screen_time() -> void:
	var box := _open_overlay()
	dialog_rebuild = _show_screen_time
	var title := Label.new()
	title.text = "Screen time"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	for spec in [["Today", _today_seconds()], ["Last 24 hours", _played_seconds(1)], ["Last 7 days", _played_seconds(7)], ["Last 30 days", _played_seconds(30)]]:
		var name_label := Label.new()
		name_label.text = spec[0]
		grid.add_child(name_label)
		var time_label := Label.new()
		time_label.text = HighScore.format_time(spec[1])
		grid.add_child(time_label)
	box.add_child(grid)
	var now_playing := _game_seconds()
	box.add_child(_section("The game in progress is included. You have played it for %s in all." % HighScore.format_time(now_playing) if now_playing > 0 else "Every game counts, finished or not."))
	var back := Button.new()
	back.text = "Back"
	var go_back := func() -> void:
		_close_overlay()  # _show_menu does nothing while a dialog is still open
		_show_menu()
	back.pressed.connect(go_back)
	box.add_child(back)
	for node in overlay.get_children() + overlay.find_children("*", "PanelContainer", true, false) + overlay.find_children("*", "ScrollContainer", true, false):
		_on_tap(node, go_back)


func _confirm_clear_board(in_game: bool, on_back: Callable, board_id: String) -> void:
	var box := _open_overlay(true)
	dialog_rebuild = _confirm_clear_board.bind(in_game, on_back, board_id)
	var count := HighScore.top(0, board_id).size()
	var title := Label.new()
	title.text = "Clear %s scores?" % MapData.BOARDS[board_id].title
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	box.add_child(_section("This deletes all %d saved score%s. Your screen time stays." % [count, "" if count == 1 else "s"]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var no := Button.new()  # the safe choice comes first
	no.text = "Cancel"
	no.custom_minimum_size = Vector2(140, 48)
	no.pressed.connect(_show_leaderboard.bind(in_game, on_back, board_id))
	row.add_child(no)
	var yes := Button.new()
	yes.text = "Clear…"
	yes.custom_minimum_size = Vector2(140, 48)
	yes.pressed.connect(_confirm_clear_board_again.bind(in_game, on_back, board_id))
	row.add_child(yes)
	box.add_child(row)
	_allow_dialog_swipe(box)


# The second, slower check: the "Yes" button stays dead for a few seconds.
func _confirm_clear_board_again(in_game: bool, on_back: Callable, board_id: String) -> void:
	dialog_rebuild = _confirm_clear_board_again.bind(in_game, on_back, board_id)
	_slow_confirm("This permanently deletes the scores for %s." % MapData.BOARDS[board_id].title, "No, keep my scores", "Yes, clear it",
		_show_leaderboard.bind(in_game, on_back, board_id),
		func() -> void:
			HighScore.clear_board(board_id)
			_show_leaderboard(in_game, on_back, board_id))


func _confirm_leaderboard_quit(in_game: bool, on_back: Callable, board_id: String) -> void:
	dialog_rebuild = _confirm_leaderboard_quit.bind(in_game, on_back, board_id)
	_slow_confirm("The game will close.", "No, stay", "Yes, quit", _show_leaderboard.bind(in_game, on_back, board_id), _quit_app)


# An "Are you sure?!" dialog whose Yes button is greyed out for 3 seconds, with the safe No first.
func _slow_confirm(message: String, no_text: String, yes_text: String, on_no: Callable, on_yes: Callable) -> void:
	var rebuild := dialog_rebuild
	var box := _open_overlay(false, true)  # a small box in the middle, only as big as what's in it
	box.custom_minimum_size.x = 0
	dialog_rebuild = rebuild
	var title := Label.new()
	title.text = "Are you sure?!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("ff6b5e"))
	box.add_child(title)
	box.add_child(_section(message))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var no := Button.new()
	no.text = no_text
	no.custom_minimum_size = Vector2(140, 48)
	no.pressed.connect(on_no)
	row.add_child(no)
	var yes := Button.new()
	yes.custom_minimum_size = Vector2(140, 48)
	yes.disabled = true
	yes.pressed.connect(on_yes)
	row.add_child(yes)
	box.add_child(row)
	_allow_dialog_swipe(box)
	for left in range(3, -1, -1):
		if not is_instance_valid(yes):
			return
		yes.text = "%s (%d)" % [yes_text, left] if left > 0 else yes_text
		yes.disabled = left > 0
		if left > 0:
			await get_tree().create_timer(1.0).timeout


func _show_leaderboard(in_game := false, on_back := Callable(), board_id := "") -> void:
	if board_id.is_empty():
		board_id = g.board_id if in_game and g != null else setup_board
	var box := _open_overlay(true)
	dialog_rebuild = _show_leaderboard.bind(in_game, on_back, board_id)
	box.custom_minimum_size = Vector2(0 if compact else 640.0, 0)
	if compact:  # 70% of the screen's width, with room on both sides to tap out of it
		dialog_max_width = roundf((last_dp.x - _inset().w - _inset().y) * 0.7)
		_fit_dialog_scroll()
	var title := Label.new()
	title.text = "Leaderboard"
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	var board_row := HBoxContainer.new()
	board_row.add_theme_constant_override("separation", 10)
	box.add_child(board_row)
	board_row.add_child(_section("Board"))
	board_row.add_child(_board_picker(board_id, false, func(selected: String) -> void:
		if selected != board_id:
			_show_leaderboard(in_game, on_back, selected)))
	var board := HighScore.top(0, board_id)
	if board.is_empty():
		box.add_child(_section("No finished games yet."))
	var groups := VBoxContainer.new()
	groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	groups.add_theme_constant_override("separation", 14)
	if compact:
		box.add_child(groups)
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.scroll_deadzone = 8
		scroll.get_v_scroll_bar().custom_minimum_size.x = 16
		scroll.custom_minimum_size.y = 400
		scroll.add_child(groups)
		box.add_child(scroll)
	var bot_counts: Array = []  # one group per number of bots played against, fewest first
	for e in board:
		if not bot_counts.has(e.bots):
			bot_counts.append(e.bots)
	bot_counts.sort()
	for n in bot_counts:
		var group_title := _section("Against %d bot%s   (top %d)" % [n, "" if n == 1 else "s", HighScore.MAX_ENTRIES])
		groups.add_child(group_title)
		var grid := GridContainer.new()
		grid.columns = 2 if compact else 6
		grid.add_theme_constant_override("h_separation", 8 if compact else 18)
		grid.add_theme_constant_override("v_separation", 6)
		if not compact:
			for heading in ["#", "Player", "Score", "Played against", "Time", "Date"]:
				grid.add_child(_section(heading))
		var place := 0
		for e in board:
			if e.bots != n:
				continue
			place += 1
			var vs: String
			if e.get("opponents", []).is_empty():  # entries saved before opponent names were kept
				vs = "%d bot%s" % [e.bots, "" if e.bots == 1 else "s"]
			else:
				vs = ", ".join(e.opponents)
			var player: String = e.get("name", "")
			if player.is_empty():
				player = "You"
			var duration := HighScore.format_time(e.seconds) if e.has("seconds") else "—"
			var date: String = e.get("date", "")
			if compact:
				grid.add_child(_section("%d. %s · %d pts" % [place, player, e.score]))
				var detail := _section("%s · %s · %s" % [vs, duration, date])
				detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_child(detail)
			else:
				for cell in ["%d" % place, player, "%d" % e.score, vs, duration, date]:
					var label := Label.new()
					label.text = cell
					grid.add_child(label)
		groups.add_child(grid)
	var time_summary := _section("Time played:   today %s   ·   last 24 hours %s   ·   7 days %s   ·   30 days %s" % [
		HighScore.format_time(_today_seconds()), HighScore.format_time(_played_seconds(1)),
		HighScore.format_time(_played_seconds(7)), HighScore.format_time(_played_seconds(30))])
	time_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(time_summary)
	var back := Button.new()
	back.text = "Back"
	var go_back: Callable = on_back if on_back.is_valid() else (_close_overlay if in_game else _show_setup)
	back.pressed.connect(go_back)
	box.add_child(back)
	if not board.is_empty():
		var clear := Button.new()
		clear.text = "Clear leaderboard"
		clear.pressed.connect(_confirm_clear_board.bind(in_game, on_back, board_id))
		box.add_child(clear)
	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(_confirm_leaderboard_quit.bind(in_game, on_back, board_id))
	box.add_child(quit)
	var tip := _suggestion()
	if compact:
		tip.custom_minimum_size.x = 0  # wraps to the narrower panel instead of widening it
	box.add_child(tip)
	if compact:
		_allow_dialog_swipe(box)
		# A tap outside the panel closes it: on the dimmed background, or in the empty space under a short list.
		_on_tap(overlay.get_child(0), go_back)
		var scroll := dialog_scroll
		var panel: Control = scroll.get_child(scroll.get_child_count() - 1)
		var press := [Vector2.ZERO]
		scroll.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
				var at: Vector2 = scroll.get_global_transform() * ev.position
				if ev.pressed:
					press[0] = at
				elif at.distance_to(press[0]) < 10.0 and not panel.get_global_rect().has_point(at):
					go_back.call())
	else:
		box.add_child(_section("or tap anywhere to go back"))
		for node in overlay.get_children() + overlay.find_children("*", "PanelContainer", true, false) + overlay.find_children("*", "ScrollContainer", true, false):
			_on_tap(node, go_back)


# ---- Online play with a friend ----

func _leave_online() -> void:
	if online != null:
		online.leave()
	net_on = false
	net_screen = ""
	net_code = ""
	remote_seats = {}


func _host_friend_game() -> void:
	_leave_online()
	net_host = true
	net_status = "Opening a game…"
	online.host()
	_show_invite()


func _join_friend(code: String) -> void:
	online.hide_code()
	_leave_online()
	net_host = false
	net_code = code
	net_status = "Joining your friend's game…"
	online.join(code)
	_show_joining()


func _net_dialog_title(box: VBoxContainer, text: String) -> void:
	var title := Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", 20 if compact else 26)
	title.add_theme_color_override("font_color", _accent())
	box.add_child(title)


func _show_invite() -> void:
	var box := _open_overlay(true)
	dialog_rebuild = _show_invite
	net_screen = "invite"
	box.custom_minimum_size = Vector2(0 if compact else 520.0, 0)
	_net_dialog_title(box, "Invite a friend")
	box.add_child(_section("%s board. The game starts as soon as your friend opens the link, or types the code in Join with a code." % MapData.BOARDS[setup_board].title))
	if net_code != "":
		var code_row := HBoxContainer.new()
		code_row.add_theme_constant_override("separation", 10)
		var code_label := Label.new()
		code_label.text = "Code"
		code_label.add_theme_font_size_override("font_size", 18 if compact else 20)
		code_row.add_child(code_label)
		var code_button := Button.new()  # big and plain, to read out or type; a tap copies it
		code_button.text = net_code
		code_button.tooltip_text = "Tap to copy the code"
		code_button.add_theme_font_size_override("font_size", 30 if compact else 36)
		code_button.custom_minimum_size = Vector2(0, 52)
		code_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		code_button.pressed.connect(func() -> void: online.copy_code(net_code))
		code_row.add_child(code_button)
		var tap := Label.new()
		tap.text = "Tap to copy"
		tap.add_theme_color_override("font_color", _ink(0.6))
		code_row.add_child(tap)
		box.add_child(code_row)
		var link := LineEdit.new()  # selectable, so the link can be copied by hand too
		link.text = online.link(net_code)
		link.editable = false
		link.select_all_on_focus = true
		link.custom_minimum_size = Vector2(0, 40)
		box.add_child(link)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var share := Button.new()
		share.text = "Send link"
		share.custom_minimum_size = Vector2(150, 48)
		share.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tint_button(share, Color("ffd400"))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			share.add_theme_color_override(state, Color("1b2430"))
		share.pressed.connect(func() -> void: online.share(net_code))
		row.add_child(share)
		var copy := Button.new()
		copy.text = "Copy link"
		copy.custom_minimum_size = Vector2(150, 48)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.pressed.connect(func() -> void: online.copy(net_code))
		row.add_child(copy)
		box.add_child(row)
	var status := Label.new()
	status.text = net_status
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	box.add_child(_section("Bots in the game too"))
	var bots_row := HBoxContainer.new()
	bots_row.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	for n in 4:
		var b := Button.new()
		b.text = "None" if n == 0 else "%d" % n
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = n == net_bots
		b.custom_minimum_size = Vector2(56, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: net_bots = n)
		bots_row.add_child(b)
	box.add_child(bots_row)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(0, 44)
	cancel.pressed.connect(func() -> void:
		_leave_online()
		_build_setup())
	box.add_child(cancel)


func _show_joining() -> void:
	var box := _open_overlay(true)
	dialog_rebuild = _show_joining
	net_screen = "joining"
	box.custom_minimum_size = Vector2(0 if compact else 480.0, 0)
	_net_dialog_title(box, "Joining a friend's game")
	var status := Label.new()
	status.text = net_status
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var retry := Button.new()
	retry.text = "Try again"
	retry.custom_minimum_size = Vector2(140, 44)
	retry.pressed.connect(func() -> void: _join_friend(net_code))
	row.add_child(retry)
	var cancel := Button.new()
	cancel.text = "Play on my own"
	cancel.custom_minimum_size = Vector2(140, 44)
	cancel.pressed.connect(func() -> void:
		_leave_online()
		_build_setup())
	row.add_child(cancel)
	box.add_child(row)


func _refresh_net_dialog() -> void:
	if net_screen == "invite":
		_show_invite()
	elif net_screen == "joining":
		_show_joining()
	elif net_screen == "code":
		_show_join_code()


## "Join with a code": the friend types the code from the host's screen, or pastes the code or the whole link.
func _show_join_code() -> void:
	if net_screen != "code":
		_leave_online()
		net_screen = "code"
		net_status = ""
		net_typed = ""
	var box := _open_overlay(true)
	dialog_rebuild = _show_join_code
	box.custom_minimum_size = Vector2(0 if compact else 480.0, 0)
	_net_dialog_title(box, "Join a friend's game")
	box.add_child(_section("Type the code on your friend's screen, or paste their link."))
	var field: LineEdit = null
	net_code_box = null
	if _web_code_box():
		# On a phone the keyboard can take most of the screen (all of it in landscape) and cover a box in here, so the
		# typing happens in the page's own box at the top of the screen; this just shows what's in it.
		net_code_box = Button.new()
		net_code_box.add_theme_font_size_override("font_size", 26 if compact else 30)
		net_code_box.custom_minimum_size = Vector2(0, 52)
		net_code_box.pressed.connect(func() -> void: online.ask_code(net_typed))
		_show_typed_code()
		box.add_child(net_code_box)
	else:
		field = LineEdit.new()
		field.text = net_typed
		field.placeholder_text = "Code, like K7QXR"
		field.add_theme_font_size_override("font_size", 26 if compact else 30)
		field.custom_minimum_size = Vector2(0, 52)
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.text_changed.connect(func(t: String) -> void: net_typed = t)
		field.text_submitted.connect(func(t: String) -> void: _join_typed(t))
		box.add_child(field)
	if net_status != "":
		var status := Label.new()
		status.text = net_status
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var paste := Button.new()
	paste.text = "Paste"
	paste.custom_minimum_size = Vector2(120, 48)
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste.pressed.connect(func() -> void: online.paste())
	row.add_child(paste)
	var join := Button.new()
	join.text = "Join"
	join.custom_minimum_size = Vector2(120, 48)
	join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tint_button(join, Color("ffd400"))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		join.add_theme_color_override(state, Color("1b2430"))
	join.pressed.connect(func() -> void: _join_typed(net_typed))
	row.add_child(join)
	box.add_child(row)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(func() -> void:
		online.hide_code()
		net_screen = ""
		net_code_box = null
		_build_setup())
	box.add_child(back)
	if net_typed == "":
		if field != null:
			field.grab_focus.call_deferred()  # brings up the keyboard on phones
		else:
			online.ask_code("")


## Phones and tablets type the code in the web page's own box (see _show_join_code).
func _web_code_box() -> bool:
	return Online.available() and (compact or DisplayServer.is_touchscreen_available())


func _show_typed_code() -> void:
	if net_code_box == null or not is_instance_valid(net_code_box):
		return
	var shown := net_typed.strip_edges().to_upper()
	net_code_box.text = shown if shown != "" else "Tap to type the code"
	net_code_box.add_theme_color_override("font_color", _ink() if shown != "" else _ink(0.55))


func _on_net_typing(text: String) -> void:
	if net_screen != "code":
		return
	net_typed = text
	_show_typed_code()


func _on_net_typed(text: String) -> void:
	if net_screen != "code":
		return
	net_typed = text
	_join_typed(text)


func _join_typed(text: String) -> void:
	var code := Online.room_from(text)
	if code.length() < 4:
		if net_screen != "code":
			_show_join_code()
		net_typed = text
		net_status = "Type the code from your friend's screen first." if code == "" else "That code is too short. Codes have 5 letters and numbers."
		_show_join_code()
		if net_code_box != null:
			online.ask_code(text, net_status)  # back to the box at the top, with why
		return
	_join_friend(code)


func _on_net_pasted(text: String) -> void:
	if net_screen != "code":
		return
	if Online.room_from(text) == "":
		net_status = "Nothing to paste. Copy the code or link from your friend first, or type the code."
		_show_join_code()
		return
	net_typed = text.strip_edges()
	_join_typed(net_typed)


func _on_net_waiting() -> void:
	if net_screen == "joining" and not net_host:
		net_status = "Your friend's game isn't open on their screen right now. Still trying… ask them to switch back to New York Rails and keep it open."
		_refresh_net_dialog()


func _on_net_progress(kind: String) -> void:
	if net_screen != "joining" or net_host:
		return
	match kind:
		"no-answer":
			net_status = "Your friend's game hasn't answered yet. Still trying… It has to be open on your friend's screen, on another phone or computer (one phone can't host and join at once)."
		"linking":
			net_status = "Found your friend's game. Connecting…"
		"retrying":
			net_status = "Still connecting. Trying again…"
		_:
			return
	_refresh_net_dialog()


func _on_net_opened(code: String) -> void:
	net_code = code
	net_status = "Waiting for your friend to open the link… Keep this screen open: your friend can only join while it's on your screen."
	_refresh_net_dialog()


func _on_net_connected() -> void:
	if net_host:
		net_status = "Your friend is joining…"
		_refresh_net_dialog()
		return
	net_status = "Connected. Waiting for the game to start…"
	_refresh_net_dialog()
	var my_name := setup_name if setup_name != "" else HighScore.saved_name()
	online.send({"t": "hello", "v": NetCodec.PROTOCOL, "name": my_name})


func _on_net_received(msg: Dictionary) -> void:
	match str(msg.get("t", "")):
		"hello":
			if not net_host or net_on or net_screen != "invite":
				return
			if msg.get("v") != NetCodec.PROTOCOL:
				online.send({"t": "bye", "why": "version"})
				net_status = "Your friend has a different version of the game. Ask them to reload the page, then send the link again."
				_refresh_net_dialog()
				return
			_start_game({"name": msg.get("name", "")})
		"start":
			if not net_host:
				_begin_joined_game(msg)
		"state":
			_apply_net_state(msg)
		"bye":
			if msg.get("why") == "version":
				net_status = "Your friend has a different version of the game. Reload this page, then open the link again."
				_refresh_net_dialog()


# The friend's side: the host started the game (or a rematch).
func _begin_joined_game(msg: Dictionary) -> void:
	var game := NetCodec.game_from(msg)
	var colors = msg.get("colors")
	var seat = msg.get("seat")
	var ok: bool = game != null and msg.get("v") == NetCodec.PROTOCOL and typeof(colors) == TYPE_ARRAY and typeof(seat) == TYPE_INT
	if ok:
		ok = colors.size() >= game.players.size() and seat > 0 and seat < game.players.size() \
			and colors.all(func(c) -> bool: return typeof(c) == TYPE_COLOR)
	if not ok:
		net_status = "That game couldn't be opened. Reload this page, then open the link again."
		_refresh_net_dialog()
		return
	_close_overlay()
	_close_ticket_picker()
	game_id += 1
	g = game
	HUMAN = seat
	remote_seats = {0: true}
	game_online = true
	net_on = true
	net_screen = ""
	net_rev = int(msg.get("rev", 0))
	play_msec = 0
	clock_paused = false
	map_view.reset_view()
	map_view.claim_style = HighScore.train_style()
	map_view.player_colors = colors
	map_view.my_seat = HUMAN
	map_view.g = g
	map_view.reset_ticket_view()
	bot_log = {}
	my_log = []
	bot_feed = []
	feed_open = false  # the bot-moves list starts closed; its button opens it
	last_human_claim = -1
	game_over_place = -1
	game_over_fact = {}
	_reset_game_over_card()
	if celebration_fx != null:
		celebration_fx.clear_all()
	busy = false
	_advance(true)


func _net_send_state() -> void:
	net_rev += 1
	var msg := {"t": "state", "rev": net_rev, "game": g.to_dict()}
	if net_host:
		msg.log = bot_log  # the host's browser plays the bots, so only it has their history
		msg.feed = bot_feed
	online.send(msg)


func _apply_net_state(msg: Dictionary) -> void:
	if not net_on or g == null:
		return
	var rev = msg.get("rev")
	if typeof(rev) != TYPE_INT or rev <= net_rev:
		return
	if net_host and not remote_seats.has(g.current):
		return  # the friend can only move the game on during their own turn
	var game := NetCodec.game_from(msg)
	if game == null or game.players.size() != g.players.size() or game.board_id != g.board_id:
		return
	net_rev = rev
	var before := g.claimed.keys()
	game_id += 1  # stops any wait still running for the old state
	g = game
	map_view.g = g
	var log = msg.get("log")
	if not net_host and typeof(log) == TYPE_DICTIONARY:
		bot_log = log
	var feed = msg.get("feed")
	if not net_host and typeof(feed) == TYPE_ARRAY:
		bot_feed = feed
	for ri in g.claimed:
		if not before.has(ri):
			map_view.flash(ri)
	holding = false
	busy = false
	_advance(true)


func _on_net_closed() -> void:
	if net_on:
		net_on = false
		if g != null and g.phase != "over":
			_show_net_lost()
		return
	if net_screen == "joining":
		net_status = "The connection closed before the game started."
		_refresh_net_dialog()
	elif net_screen == "invite" and net_host and net_code != "":
		# a friend's knock that never got through; the game is still open for them to try again
		_on_net_opened(net_code)


func _on_net_failed(reason: String) -> void:
	if net_screen != "":
		net_status = reason
		_refresh_net_dialog()
	elif net_on:
		_warn(reason)


func _on_net_shared(how: String) -> void:
	match how:
		"copied":
			_warn("Link copied. Paste it to your friend.")
		"failed":
			_warn("Couldn't copy the link. Select it and copy it by hand.")
		"code-copied":
			_warn("Code copied: %s" % net_code)
		"code-failed":
			_warn("Couldn't copy. Read the code out to your friend: %s" % net_code)


func _show_net_lost() -> void:
	_close_ticket_picker()
	var box := _open_overlay()
	dialog_rebuild = _show_net_lost
	var others: Array = []
	for seat in remote_seats:
		others.append(g.players[seat].name)
	var who := " and ".join(others) if not others.is_empty() else "your friend"
	_net_dialog_title(box, "Lost the connection")
	box.add_child(_section("%s left the game, or the connection dropped." % who))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var bots := Button.new()
	bots.text = "A bot plays for %s" % who
	bots.custom_minimum_size = Vector2(0, 44)
	bots.pressed.connect(func() -> void:
		remote_seats = {}  # their seat is now an ordinary bot, played by this browser
		_close_overlay()
		busy = false
		_advance())
	row.add_child(bots)
	var again := Button.new()
	again.text = "New game"
	again.custom_minimum_size = Vector2(140, 44)
	again.pressed.connect(func() -> void:
		_close_overlay()
		_show_setup())
	row.add_child(again)
	box.add_child(row)
