class_name MatchReview
extends PanelContainer

signal back_requested

const PAPER := Color("f2f0e8")
const INK := Color("1a1a1a")
const NAVY := Color("12306b")
const RULE := Color("c9c3b5")
const TRACK_COLORS := [Color("23714e"), Color("ae3f27"), Color("235d9b"), Color("7b408a"), Color("936111")]

var game: GameState
var scores: Array
var human: int
var area_provider: Callable
var _map_tab := false
var _wide := false
var _built := false
var _map: MapView
var _compare_caption: Label
var _filter := -1  # -1 shows every player's longest trail, -2 shows every claim
var _filters := {}
var _colors: Array = []


func _ready() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_corner_radius_all(10)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		paper.set_content_margin(side, 12)
	add_theme_stylebox_override("panel", paper)
	for seat in game.players.size():
		var index := 0 if seat == human else 1 + seat - int(seat > human)
		_colors.append(TRACK_COLORS[index])
	relayout()


func relayout() -> void:
	var area: Rect2 = area_provider.call()
	var full_width := area.size.x >= 570.0
	if full_width:
		area = area.grow_individual(-60.0, 0.0, -60.0, 0.0)
		var width := minf(area.size.x, 980.0)
		area.position.x += (area.size.x - width) / 2.0
		area.size.x = width
	else:
		area.position.y += 54.0
		area.size.y -= 54.0
	position = area.position
	size = area.size
	var wide := area.size.x >= 500.0
	if not _built or _wide != wide:
		_wide = wide
		_render()


func _render() -> void:
	_built = true
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_filters.clear()
	_map = null
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var header := HBoxContainer.new()
	header.add_child(_button("‹ Ticket back", func() -> void: back_requested.emit()))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	var overview := _button("Overview", _switch.bind(false), not _map_tab)
	header.add_child(overview)
	var map_tab := _button("Route map", _switch.bind(true), _map_tab)
	header.add_child(map_tab)
	root.add_child(header)
	root.add_child(_rule())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	root.add_child(scroll)
	var content: BoxContainer = HBoxContainer.new() if _wide else VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	if _map_tab:
		_build_map(content)
	else:
		_build_overview(content)


func _switch(map_tab: bool) -> void:
	if _map_tab == map_tab:
		return
	_map_tab = map_tab
	_render()
	# The clicked button belonged to the previous header.
	var header := get_child(0).get_child(0)
	header.get_child(3 if map_tab else 2).grab_focus()


func _label(value: String, px: int = 14, color: Color = INK, wrap := true) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(value: String, action: Callable, selected := false) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 14)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, NAVY)
	for mode in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var background := StyleBoxFlat.new()
		background.bg_color = PAPER if mode in ["normal", "focus"] else Color("e2ded2")
		background.set_corner_radius_all(5)
		background.content_margin_left = 5
		background.content_margin_right = 5
		if mode == "focus":
			background.draw_center = false
			background.border_color = NAVY
			background.set_border_width_all(2)
		elif selected:
			background.border_color = NAVY
			background.border_width_bottom = 2
		button.add_theme_stylebox_override(mode, background)
	button.pressed.connect(action)
	return button


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _column(parent: BoxContainer, ratio := 1.0) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = ratio
	parent.add_child(box)
	return box


func _name(seat: int) -> String:
	return "You" if seat == human else str(game.players[seat].name)


func _mine() -> Dictionary:
	for score in scores:
		if score.player == human:
			return score
	return {}


func _points(value: int) -> String:
	return "+%d" % value if value > 0 else str(value)


func _finish(above: int, tied: bool) -> String:
	if above == 0:
		return "Tied for 1st" if tied else "You won!"
	var places := ["1st", "2nd", "3rd", "4th", "5th"]
	return ("You tied for " if tied else "You finished ") + places[above]


func _build_overview(parent: BoxContainer) -> void:
	var summary := _column(parent, 0.88)
	var breakdown := _column(parent, 1.12)
	var mine := _mine()
	var rival: Dictionary = scores[1] if scores[0].player == human else scores[0]
	var above := scores.filter(func(score): return score.total > mine.total).size()
	var tied := scores.filter(func(score): return score.total == mine.total).size() > 1
	summary.add_child(_label(_finish(above, tied), 27))
	var total := HBoxContainer.new()
	total.add_child(_label(str(mine.total), 56, NAVY, false))
	var points := _label("points", 14, NAVY, false)
	points.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	total.add_child(points)
	summary.add_child(total)
	var margin: int = mine.total - rival.total
	var opponent := _name(rival.player)
	var margin_text := "Tied with %s" % opponent
	if margin != 0:
		margin_text = "%d %s %s" % [absi(margin), "ahead of" if margin > 0 else "behind", opponent]
	summary.add_child(_label(margin_text))
	summary.add_child(_rule())
	var held: int = game.players[human].tickets.size()
	var achievements := "%d of %d tickets completed" % [mine.done, held]
	if mine.longest > 0:
		summary.add_child(_label("You shared the longest route" if scores.filter(func(sc): return sc.longest > 0).size() > 1 else "You built the longest route", 17))
		achievements = "%d trains · %s" % [mine.longest_len, achievements]
	elif mine.done > 0 and mine.done == held:
		summary.add_child(_label("You completed all your tickets", 17))
		achievements = "%d tickets · %d trains on your longest route" % [mine.done, mine.longest_len]
	elif not game.routes_of(human).is_empty():
		var count := game.routes_of(human).size()
		summary.add_child(_label("You built %d %s" % [count, "route" if count == 1 else "routes"], 17))
	summary.add_child(_label(achievements))
	var map_link := _button("Explore your route map ▸", _switch.bind(true))
	map_link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary.add_child(map_link)
	breakdown.add_child(_label("How you scored", 18))
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 8)
	breakdown.add_child(table)
	var rows := [
		["Points", "You", opponent],
		["Claimed routes", str(mine.routes), str(rival.routes)],
		["Destination tickets", _points(mine.tickets), _points(rival.tickets)],
		["Longest route bonus", _points(mine.longest), _points(rival.longest)],
		["Final score", str(mine.total), str(rival.total)],
	]
	for row in rows:
		for i in row.size():
			var cell := _label(row[i], 13, NAVY if row == rows.front() or row == rows.back() else INK)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if i > 0:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			table.add_child(cell)
	if scores.size() > 2:
		breakdown.add_child(_rule())
		breakdown.add_child(_label("Final standings", 15))
		for score in scores:
			breakdown.add_child(_label("%s · %d points" % [_name(score.player), score.total], 13))
	if held > 0:
		breakdown.add_child(_rule())
		var tickets := VBoxContainer.new()
		var expand := _button("Your destination tickets · %d/%d complete ▸" % [mine.done, held],
			func() -> void: tickets.visible = not tickets.visible)
		expand.alignment = HORIZONTAL_ALIGNMENT_LEFT
		breakdown.add_child(expand)
		breakdown.add_child(tickets)
		tickets.hide()
		for ticket in game.players[human].tickets:
			var complete := game.is_connected_by(human, ticket.a, ticket.b)
			tickets.add_child(_label("%s → %s · %s (%s)" % [
				ticket.a, ticket.b, "Complete" if complete else "Missed", _points(ticket.points if complete else -ticket.points)
			], 13))


func _build_map(parent: BoxContainer) -> void:
	var board_col := _column(parent, 1.95)
	board_col.add_child(_label("%s · Finished board" % game.board.title, 14, NAVY))
	_map = MapView.new()
	_map.g = game
	_map.my_seat = human
	_map.player_colors = _colors
	_map.reviewing_score = true
	_map.custom_minimum_size.y = 182.0 if _wide else 225.0
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_col.add_child(_map)
	_map.controls.hide()
	var controls := HBoxContainer.new()
	board_col.add_child(controls)
	_add_filter(controls, "Longest routes", -1)
	_add_filter(controls, "All tracks", -2)
	var plus := _button("+", _map.zoom_review.bind(1.25))
	plus.tooltip_text = "Zoom in"
	plus.custom_minimum_size.x = 36
	controls.add_child(plus)
	var minus := _button("−", _map.zoom_review.bind(0.8))
	minus.tooltip_text = "Zoom out"
	minus.custom_minimum_size.x = 36
	controls.add_child(minus)
	var comparison := _column(parent)
	comparison.add_child(_label("Longest routes", 18))
	comparison.add_child(_label("Length in trains. Select a player to highlight their route.", 13))
	var longest_first := scores.duplicate()
	longest_first.sort_custom(func(a, b): return a.longest_len > b.longest_len)
	var mine := _mine()
	longest_first.erase(mine)
	longest_first.push_front(mine)
	for score in longest_first:
		var seat: int = score.player
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = _colors[seat]
		swatch.custom_minimum_size = Vector2(12, 4)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(swatch)
		comparison.add_child(row)
		_add_filter(row, "%s · %d trains" % [_name(seat).left(17), score.longest_len], seat)
		if score.longest_len > 0:
			var trail: Dictionary = score.trail
			var ends := "Loop from %s" % trail.from if trail.from == trail.to else "%s → %s" % [trail.from, trail.to]
			comparison.add_child(_label(ends, 12))
	_compare_caption = _label("", 13)
	comparison.add_child(_compare_caption)
	_show_tracks(_filter)


func _add_filter(parent: BoxContainer, value: String, filter: int) -> void:
	var button := _button(value, _show_tracks.bind(filter))
	button.toggle_mode = true
	_filters[filter] = button
	parent.add_child(button)


func _show_tracks(filter: int) -> void:
	_filter = filter
	_map.review_show_all = filter == -2
	_map.review_routes.clear()
	for score in scores:
		if filter == -1 or filter == score.player:
			for route in score.trail.routes:
				_map.review_routes[route] = true
	for key in _filters:
		_filters[key].set_pressed_no_signal(key == filter)
	if filter >= 0:
		_compare_caption.text = "Showing %s longest route." % ("your" if filter == human else "%s’s" % _name(filter))
		if _map.review_routes.is_empty():
			_compare_caption.text = "No claimed routes for %s." % ("you" if filter == human else _name(filter))
	elif filter == -2:
		_compare_caption.text = "Gray tracks were unclaimed."
	else:
		var leaders := scores.filter(func(score): return score.longest > 0)
		if leaders.is_empty():
			_compare_caption.text = "No claimed routes in this match."
		elif leaders.size() == 1:
			var leader: Dictionary = leaders[0]
			var mine := _mine()
			if leader.player == human:
				var runner_up := 0
				for score in scores:
					if score.player != human:
						runner_up = maxi(runner_up, score.longest_len)
				_compare_caption.text = "You used %d more trains and earned the +10 point bonus." % (mine.longest_len - runner_up)
			else:
				_compare_caption.text = "%s used %d more trains than you and earned the +10 point bonus." % [
					_name(leader.player), leader.longest_len - mine.longest_len]
		else:
			_compare_caption.text = "%d players tied for longest route and each earned +10 points." % leaders.size()
	_map.queue_redraw()
