class_name WinCard
extends Control
## The end-of-game screen: a fare card on black. It shows its NY Rails front, then flips over to a back
## printed like an old MetroCard: how long you played today, a nudge to go outside, and a New York fact.

signal score_details_requested
signal route_map_requested
signal easter_egg  # the hidden spot on the back of the card was tapped
signal hole_tapped  # the hidden spot on the black punched hole above it was tapped

const FRONT := preload("res://assets/win_card/front.jpg")
const BACK := preload("res://assets/win_card/back.jpg")
const ASPECT := 744.0 / 474.0
const INK := Color("1a1a1a")
const SOFT_INK := Color("2a2a2a")
const DOT_INK := Color("46464c")
const LINK := Color("12306b")
const DESIGN_H := 350.0  # the back's layout is drawn for a card this tall, then scaled
const MAX_CARD_H := 620.0
const SIDE_ROOM := 64.0  # kept clear on both sides for the close button

## The four ways the back can read. One is picked at random for each finished game.
const WORDINGS := [
	{"name": "Ride's over", "top": "Good for one game. Valid outside.", "mid": "",
		"big": "Your ride's over.", "sub": "Go get some fresh air."},
	{"name": "Transfer", "top": "Transfer valid at any park, street or stoop.", "mid": "",
		"big": "Time to transfer.", "sub": "Next stop: outside."},
	{"name": "Card empty", "top": "Refills at sunrise.", "mid": "Reload at your nearest park.",
		"big": "Card's empty.", "sub": "Go outside for a bit."},
	{"name": "Last stop", "top": "Everybody off.", "mid": "",
		"big": "Last stop.", "sub": "Stretch your legs outside."},
]

var wording := 0
var minutes := 0  # minutes played today, this game included
var routes := 0  # routes you claimed this game
var fact := {}  # from NycFacts: headline, detail, page, url
var when := {}  # Time.get_datetime_dict_from_system(); fixed so a rebuild prints the same time
var flipped := false  # true: start on the back with no flip (a rebuild after the flip already played)
var avail_provider: Callable  # returns the Rect2 (in this control's space) the card may use

var _card: Control
var _front: TextureRect
var _back: Control
var _flip_tween: Tween
var _leave: Control  # the "you're leaving NY Rails" warning, while it shows
var no_flip: Array[Control] = []  # other buttons over the card, like the close button, that a tap must not flip through
var _own_no_flip: Array[Control] = []  # the links and the hidden badge
var _score_link: Button
var _map_link: Button
var _press_pos := Vector2.ZERO
var _press_ok := false


## The two dot-printed lines on the back, like the EXPIRES date and card numbers on a real MetroCard.
static func printed_lines(which: int, mins: int, route_count: int, dt: Dictionary) -> Array:
	var y2 := "%02d" % (int(dt.get("year", 2000)) % 100)
	var mm := "%02d" % int(dt.get("month", 1))
	var dd := "%02d" % int(dt.get("day", 1))
	var hour := int(dt.get("hour", 0))
	var clock := "%d:%02d %s" % [12 if hour % 12 == 0 else hour % 12, int(dt.get("minute", 0)), "PM" if hour >= 12 else "AM"]
	var date := "%s/%s/%s" % [mm, dd, y2]
	match which:
		0:
			return ["PLAYED     %d MIN" % mins, "%s   %s" % [date, clock]]
		1:
			return ["EXPIRES       TODAY", "%04d MIN    %s%s%d" % [mins, mm, dd, int(dt.get("year", 2000))]]
		2:
			return ["BALANCE      0 MIN", ("USED %-4d" % mins) + "   " + date]
		_:
			return ["LAST STOP   " + date, ("%d MIN" % mins).rpad(12) + "%d ROUTES" % route_count]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_front = TextureRect.new()
	_front.texture = FRONT
	_front.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_front.stretch_mode = TextureRect.STRETCH_SCALE
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_front)
	_back = Control.new()
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_back)
	_front.visible = not flipped
	_back.visible = flipped
	resized.connect(relayout)
	relayout()
	if not flipped:
		_flip_tween = create_tween()
		_flip_tween.tween_interval(1.4)
		_flip_tween.tween_property(_card, "scale:x", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_flip_tween.tween_callback(_show_back)
		_flip_tween.tween_property(_card, "scale:x", 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_back() -> void:
	flipped = true
	_front.visible = false
	_back.visible = true


func _show_side(back: bool) -> void:
	flipped = back
	_front.visible = not back
	_back.visible = back


## Turns the card over to its other side.
func flip() -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	var to_back := not _back.visible
	_flip_tween = create_tween()
	_flip_tween.tween_property(_card, "scale:x", 0.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(_show_side.bind(to_back))
	_flip_tween.tween_property(_card, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func showing_back() -> bool:
	return _back.visible


## A tap anywhere on the screen turns the card over, unless it lands on a button (the close button,
## the fact link, the hidden badge) or the leaving-the-game warning is up. A swipe that scrolls the
## fact is not a tap.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not is_visible_in_tree():
		return
	if event.pressed:
		_press_pos = event.position
		_press_ok = _leave == null and tap_flips_at(event.position)
		return
	if _press_ok and _leave == null and event.position.distance_to(_press_pos) < 14.0 and tap_flips_at(event.position):
		flip()
	_press_ok = false


## False where a tap means something else: on the fact link, the hidden badge, or anything in no_flip.
func tap_flips_at(pos: Vector2) -> bool:
	for c in no_flip + _own_no_flip:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return false
	return true


## The card's rectangle for a given free area: as big as fits, centered, with room beside it for the close button.
static func card_rect(area: Rect2) -> Rect2:
	var max_w := maxf(area.size.x - SIDE_ROOM * 2.0, 120.0)
	var h := minf(minf(area.size.y, max_w / ASPECT), MAX_CARD_H)
	var w := h * ASPECT
	return Rect2(area.position + (area.size - Vector2(w, h)) * 0.5, Vector2(w, h))


func relayout() -> void:
	if _card == null:
		return
	var area := Rect2(Vector2.ZERO, size)
	if avail_provider.is_valid():
		area = avail_provider.call()
	var r := card_rect(area)
	_card.position = r.position
	_card.size = r.size
	_card.pivot_offset = r.size * 0.5
	_build_back(r.size)


func _label(text: String, font_size: float, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(int(round(font_size)), 9))
	l.add_theme_color_override("font_color", color)
	if bold:
		var fv := FontVariation.new()
		fv.base_font = get_theme_default_font()
		fv.variation_embolden = 0.9
		l.add_theme_font_override("font", fv)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_back(card_size: Vector2) -> void:
	for c in _back.get_children():
		c.queue_free()
	_own_no_flip.clear()
	var s := card_size.y / DESIGN_H
	var w: Dictionary = WORDINGS[clampi(wording, 0, WORDINGS.size() - 1)]
	var art := TextureRect.new()
	art.texture = BACK
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(art)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_theme_constant_override("margin_left", int(22 * s))
	pad.add_theme_constant_override("margin_top", int(5 * s))
	pad.add_theme_constant_override("margin_right", int(26 * s))
	pad.add_theme_constant_override("margin_bottom", int(12 * s))
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)

	var indent := MarginContainer.new()  # the top-left corner of the card is cut off, so these start further in
	indent.add_theme_constant_override("margin_left", int(44 * s))
	indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(indent)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", int(10 * s))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indent.add_child(head)
	head.add_child(_label(w.top, 11 * s, SOFT_INK))
	var dots := DotText.new()
	dots.lines = printed_lines(wording, minutes, routes, when)
	dots.pitch = 2.75 * s
	dots.color = DOT_INK
	head.add_child(dots)
	if w.mid != "":
		col.add_child(_spacer(6 * s))
		col.add_child(_label(w.mid, 11 * s, SOFT_INK))
	col.add_child(_spacer(12 * s))
	col.add_child(_label(w.big, 30 * s, INK, true))
	col.add_child(_label(w.sub, 18 * s, INK))
	col.add_child(_spacer(9 * s))
	var rule := ColorRect.new()
	rule.color = Color("bdb8ad")
	rule.custom_minimum_size = Vector2(card_size.x * 0.66, maxf(1.0, 1.5 * s))
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule)
	col.add_child(_spacer(7 * s))

	# The fact can be long. It gets whatever height is left, and scrolls only if it still doesn't fit.
	var fact_w := card_size.x * 0.78
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.x = fact_w
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroll.scroll_deadzone = 8
	col.add_child(scroll)
	var fbox := VBoxContainer.new()
	fbox.add_theme_constant_override("separation", int(3 * s))
	scroll.add_child(fbox)
	var headline := _label(str(fact.get("headline", "")), 14 * s, INK, true)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	headline.custom_minimum_size.x = fact_w - 4.0
	fbox.add_child(headline)
	var detail := _label(str(fact.get("detail", "")), maxf(12 * s, 11.0), Color("333333"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = fact_w - 4.0
	fbox.add_child(detail)
	if str(fact.get("url", "")) != "":
		var link := Button.new()
		link.text = "Wikipedia: %s ▸" % str(fact.get("page", ""))
		link.flat = true
		link.alignment = HORIZONTAL_ALIGNMENT_LEFT
		link.add_theme_font_size_override("font_size", maxi(int(round(12.5 * s)), 11))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			link.add_theme_color_override(key, LINK)
		var bare := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			link.add_theme_stylebox_override(st, bare)
		link.mouse_filter = Control.MOUSE_FILTER_PASS  # a swipe on it still scrolls the fact
		var url := str(fact.url)
		link.pressed.connect(func() -> void: _ask_leave(url))
		fbox.add_child(link)
		_own_no_flip.append(link)

	# Side by side, so the fact above keeps the height a second row would take.
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", int(32 * s))
	links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(links)
	_map_link = _back_link("View route map ▸", s)
	_map_link.pressed.connect(func() -> void: route_map_requested.emit())
	links.add_child(_map_link)
	_own_no_flip.append(_map_link)
	_score_link = _back_link("View score details ▸", s)
	_score_link.pressed.connect(func() -> void: score_details_requested.emit())
	links.add_child(_score_link)
	_own_no_flip.append(_score_link)

	# The Easter egg: the round NYR badge on the back. Nothing shows it can be tapped.
	var egg := badge_spot(card_size, func() -> void: easter_egg.emit())
	_back.add_child(egg)
	_own_no_flip.append(egg)
	var hole := hole_spot(card_size, func() -> void: hole_tapped.emit())
	_back.add_child(hole)
	_own_no_flip.append(hole)


## The hidden spot over the NYR badge on a card back of this size. Score details uses it too.
static func badge_spot(card_size: Vector2, on_tap: Callable) -> Control:
	var egg := Control.new()
	egg.name = "Egg"
	var r := card_size.y * 0.1
	var center := Vector2(card_size.x * (672.0 / 744.0), card_size.y * (380.0 / 474.0))
	egg.position = center - Vector2(r, r)
	egg.size = Vector2(r, r) * 2.0
	egg.mouse_filter = Control.MOUSE_FILTER_STOP
	egg.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:  # a tap arrives as a mouse press too
			on_tap.call())
	return egg


## The hidden spot over the black punched hole, just above the NYR badge. Score details uses it too.
static func hole_spot(card_size: Vector2, on_tap: Callable) -> Control:
	var spot := badge_spot(card_size, on_tap)
	spot.name = "Hole"
	var r := card_size.y * 0.075
	spot.position = card_size * Vector2(684.0 / 744.0, 292.0 / 474.0) - Vector2(r, r)
	spot.size = Vector2(r, r) * 2.0
	return spot


# The blue text buttons at the bottom of the back.
func _back_link(value: String, s: float) -> Button:
	var link := Button.new()
	link.text = value
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	link.custom_minimum_size.y = 44
	link.add_theme_font_size_override("font_size", maxi(int(round(12.5 * s)), 13))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		link.add_theme_color_override(key, LINK)
	for st in ["normal", "hover", "pressed"]:
		link.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	return link


func focus_map_link() -> void:
	if showing_back():
		_map_link.grab_focus()


func focus_score_link() -> void:
	if showing_back():
		_score_link.grab_focus()


## Before the fact link opens Wikipedia, say that it leaves the game, with a way to stay.
func _ask_leave(url: String) -> void:
	if _leave != null:
		return
	_leave = Control.new()
	_leave.name = "LeaveWarning"
	_leave.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_leave)
	_leave.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leave.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leave.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f2f0e8")
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(_label("You're leaving NY Rails", 20, INK, true))
	box.add_child(_label("This opens Wikipedia in your browser.", 15, SOFT_INK))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var stay := _leave_button("Stay", Color("dddad0"), INK)
	stay.pressed.connect(_close_leave)
	row.add_child(stay)
	var go := _leave_button("Open Wikipedia", LINK, Color.WHITE)
	go.pressed.connect(func() -> void:
		_close_leave()
		OS.shell_open(url))
	row.add_child(go)


func _leave_button(text: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 44)
	b.add_theme_font_size_override("font_size", 16)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fg)
	for st in ["normal", "hover", "pressed", "focus"]:
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = bg if st != "hover" else bg.lightened(0.08)
		bsb.set_corner_radius_all(10)
		bsb.content_margin_left = 16  # room between the words and the button's edges
		bsb.content_margin_right = 16
		b.add_theme_stylebox_override(st, bsb)
	return b


func _close_leave() -> void:
	if _leave != null:
		_leave.queue_free()
		_leave = null


func leave_warning_showing() -> bool:
	return _leave != null


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = maxf(h, 1.0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Text printed as dots on a 5x7 grid, like a fare machine's printer.
class DotText:
	extends Control
	const GLYPHS := {
		"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
		"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
		"C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
		"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
		"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
		"F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
		"G": ["01110", "10001", "10000", "10111", "10001", "10001", "01111"],
		"H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
		"I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
		"J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
		"K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
		"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
		"M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
		"N": ["10001", "10001", "11001", "10101", "10011", "10001", "10001"],
		"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
		"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
		"Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
		"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
		"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
		"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
		"U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
		"V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
		"W": ["10001", "10001", "10001", "10101", "10101", "10101", "01010"],
		"X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
		"Y": ["10001", "10001", "10001", "01010", "00100", "00100", "00100"],
		"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
		"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
		"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
		"2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
		"3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
		"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
		"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
		"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
		"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
		"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
		"9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
		":": ["00000", "01100", "01100", "00000", "01100", "01100", "00000"],
		"/": ["00000", "00001", "00010", "00100", "01000", "10000", "00000"],
		".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
		"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
	}
	var lines: Array = []
	var pitch := 2.75
	var color := Color("46464c")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var longest := 0
		for line in lines:
			longest = maxi(longest, str(line).length())
		custom_minimum_size = Vector2(longest * 6 * pitch, lines.size() * 7 * pitch + maxi(lines.size() - 1, 0) * 3 * pitch)

	func _draw() -> void:
		var r := pitch * 0.42
		for li in lines.size():
			var text := str(lines[li]).to_upper()
			var y0 := li * 10 * pitch
			for ci in text.length():
				var rows: Array = GLYPHS.get(text[ci], [])
				for ry in rows.size():
					var row: String = rows[ry]
					for rx in 5:
						if row[rx] == "1":
							draw_circle(Vector2((ci * 6 + rx + 0.5) * pitch, y0 + (ry + 0.5) * pitch), r, color)
