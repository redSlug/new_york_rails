class_name MatchReview
extends PanelContainer

signal back_requested

const PAPER := Color("f2f0e8")
const INK := Color("1a1a1a")
const NAVY := Color("12306b")
const RULE := Color("c9c3b5")

var game: GameState
var scores: Array
var human: int
var area_provider: Callable
var _wide := false
var _built := false


func _ready() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_corner_radius_all(10)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		paper.set_content_margin(side, 12)
	add_theme_stylebox_override("panel", paper)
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
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var header := HBoxContainer.new()
	header.add_child(_button("‹ Ticket back", func() -> void: back_requested.emit()))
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
	_build_overview(content)


func _label(value: String, px: int = 14, color: Color = INK, wrap := true) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(value: String, action: Callable) -> Button:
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
