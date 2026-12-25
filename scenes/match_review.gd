class_name MatchReview
extends Control
## Score details, printed on the back of the same fare card as the end-of-game screen (win_card.gd).

signal back_requested
signal easter_egg  # the hidden spot (the NYR badge) was tapped
signal hole_tapped  # the hidden spot on the black punched hole was tapped

const INK := WinCard.INK
const NAVY := WinCard.LINK
const RULE := Color("bdb8ad")
const TEXT_RIGHT := 0.835  # the text stops here, short of the punched hole and the NYR badge

var game: GameState
var scores: Array
var human: int
var when := {}  # when the game ended, for the printed date
var area_provider: Callable
var _s := 1.0  # card height over WinCard.DESIGN_H, like the card's back
var _built_size := Vector2.ZERO
var _tickets_open := false


func _ready() -> void:
	relayout()


func relayout() -> void:
	var card := WinCard.card_rect(area_provider.call())
	position = card.position
	size = card.size
	if not card.size.is_equal_approx(_built_size):
		_built_size = card.size
		_render()


func _render() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_s = size.y / WinCard.DESIGN_H
	var art := TextureRect.new()
	art.texture = WinCard.BACK
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dots := WinCard.DotText.new()
	dots.lines = printed_lines(_mine().total, _above(), _tied(), scores.size(), when)
	dots.pitch = 2.75 * _s
	dots.color = WinCard.DOT_INK
	add_child(dots)
	dots.position = Vector2(66, 18) * _s  # the top-left corner of the card is cut off, so this starts further in

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 8
	add_child(scroll)
	scroll.position = Vector2(22, 76) * _s
	scroll.size = Vector2(size.x * TEXT_RIGHT, size.y - 12 * _s) - scroll.position
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", int(18 * _s))
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	_build_overview(content)
	add_child(WinCard.badge_spot(size, func() -> void: easter_egg.emit()))
	add_child(WinCard.hole_spot(size, func() -> void: hole_tapped.emit()))


## The two dot-printed lines at the top: the score, then the place and the date.
static func printed_lines(total: int, above: int, tied: bool, players: int, dt: Dictionary) -> Array:
	var place: String = ["1ST", "2ND", "3RD", "4TH", "5TH"][above]
	var date := "%02d/%02d/%02d" % [int(dt.get("month", 1)), int(dt.get("day", 1)), int(dt.get("year", 2000)) % 100]
	return ["SCORE" + ("%d POINTS" % total).lpad(15), (("TIED " + place) if tied else "%s OF %d" % [place, players]).rpad(12) + date]


func _label(value: String, px: float, color: Color = INK, bold := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", maxi(roundi(px * _s), 10))
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bold:
		var heavy := FontVariation.new()
		heavy.base_font = get_theme_default_font()
		heavy.variation_embolden = 0.9
		label.add_theme_font_override("font", heavy)
	return label


# A blue text link, like the ones on the card's back.
func _link(value: String, action: Callable) -> Button:
	var link := Button.new()
	link.text = value
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.custom_minimum_size.y = 44
	link.add_theme_font_size_override("font_size", maxi(roundi(11.5 * _s), 11))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		link.add_theme_color_override(key, NAVY)
	for mode in ["normal", "hover", "pressed", "hover_pressed"]:
		link.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	link.mouse_filter = Control.MOUSE_FILTER_PASS  # a swipe on it still scrolls
	link.pressed.connect(action)
	return link


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size.y = maxf(1.0, 1.5 * _s)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _column(parent: BoxContainer, ratio: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(4 * _s))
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


# How many players scored more than you.
func _above() -> int:
	return scores.filter(func(score): return score.total > _mine().total).size()


func _tied() -> bool:
	return scores.filter(func(score): return score.total == _mine().total).size() > 1


func _build_overview(parent: BoxContainer) -> void:
	var summary := _column(parent, 0.9)
	var breakdown := _column(parent, 1.0)
	var mine := _mine()
	var rival: Dictionary = scores[1] if scores[0].player == human else scores[0]
	summary.add_child(_label(_finish(_above(), _tied()), 19, INK, true))
	var margin: int = mine.total - rival.total
	var opponent := _name(rival.player)
	var margin_text := "Tied with %s" % opponent
	if margin != 0:
		margin_text = "%d %s %s" % [absi(margin), "ahead of" if margin > 0 else "behind", opponent]
	summary.add_child(_label(margin_text, 14))
	summary.add_child(_rule())
	var held: int = game.players[human].tickets.size()
	var achievements := "%d of %d tickets completed" % [mine.done, held]
	if mine.longest > 0:
		summary.add_child(_label("You shared the longest route" if scores.filter(func(sc): return sc.longest > 0).size() > 1 else "You built the longest route", 13, INK, true))
		achievements = "%d trains · %s" % [mine.longest_len, achievements]
	elif mine.done > 0 and mine.done == held:
		summary.add_child(_label("You completed all your tickets", 13, INK, true))
		achievements = "%d tickets · %d trains on your longest route" % [mine.done, mine.longest_len]
	elif not game.routes_of(human).is_empty():
		var count := game.routes_of(human).size()
		summary.add_child(_label("You built %d %s" % [count, "route" if count == 1 else "routes"], 13, INK, true))
	summary.add_child(_label(achievements, 11.5))
	breakdown.add_child(_label("How you scored", 14, INK, true))
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", int(8 * _s))
	table.add_theme_constant_override("v_separation", int(2 * _s))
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
			var cell := _label(row[i], 11.5, NAVY if row == rows.front() or row == rows.back() else INK)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if i == 0:
				cell.autowrap_mode = TextServer.AUTOWRAP_OFF  # one line each, so four rivals still fit on the card
			else:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			table.add_child(cell)
	if scores.size() > 2:
		breakdown.add_child(_rule())
		breakdown.add_child(_label("Final standings", 14, INK, true))
		for score in scores:
			breakdown.add_child(_label("%s · %d points" % [_name(score.player), score.total], 11.5))
	if held > 0:
		summary.add_child(_rule())
		var tickets := VBoxContainer.new()
		var expand := _link("Your tickets · %d/%d complete ▸" % [mine.done, held],
			func() -> void:
				_tickets_open = not _tickets_open
				tickets.visible = _tickets_open)
		summary.add_child(expand)
		summary.add_child(tickets)
		tickets.visible = _tickets_open
		for ticket in game.players[human].tickets:
			var complete := game.is_connected_by(human, ticket.a, ticket.b)
			tickets.add_child(_label("%s → %s · %s (%s)" % [
				ticket.a, ticket.b, "Complete" if complete else "Missed", _points(ticket.points if complete else -ticket.points)
			], 11))
