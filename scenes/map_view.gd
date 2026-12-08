class_name MapView
extends Control

signal route_clicked(index: int)

const PLAYER_COLORS := [Color("32cd32"), Color("e81c1c"), Color("1c5cff"), Color("ffd400"), Color("8e24aa")]  # lime green first: the human's default
const CARD_COLORS := {
	"red": Color("d32f2f"), "blue": Color("1e88e5"), "green": Color("43a047"),
	"yellow": Color("fdd835"), "black": Color("37474f"), "white": Color("eceff1"),
	"gray": Color("9e9e9e"), "wild": Color("7e57c2"),
}
const TICKET_COLORS := [
	Color("ff4081"), Color("00e5ff"), Color("ff6e40"), Color("ffab40"),
	Color("ea80fc"), Color("ffffff"), Color("84ffff"), Color("ff8a80"),
]
const PAPER := Color("f3f0e8")
# The whole schematic fits this rectangle; the view stretches it to fill the window.
const WORLD_RECT := Rect2(0, -90, 1230, 890)  # includes the borough-name strips
const MAX_ZOOM := 5.0  # relative to the fitted view
const FONT_SIZE := 16
const SHORT_NAMES := {
	"Prospect Lefferts Gardens": "PLG", "Upper West Side": "UWS", "Financial District": "FIDI", "Long Island City": "LIC",
	"East New York": "ENY", "Sheepshead Bay": "Sheepshead", "Sunset Park": "Sunset Pk", "Washington Heights": "Wash. Hts.",
	"Jackson Heights": "Jackson Hts.", "Crown Heights": "Crown Hts.", "Williamsburg": "Williamsbg", "Hunts Point": "Hunts Pt", "Bushwick": "Bushwk",
}  # map labels only
const BOROUGH_FONT := 34
const BOROUGH_LABELS := {
	"MANHATTAN": Vector2(290, -30), "THE BRONX": Vector2(745, -30), "QUEENS": Vector2(1030, -30),
	"STATEN ISLAND": Vector2(175, 760), "BROOKLYN": Vector2(555, 760),
}

var g: GameState
var hover := -1
var turn_color := Color.TRANSPARENT  # border color shows whose turn it is
var hidden_tickets := {}  # ticket key -> true; hidden from the map, toggled from its chip
var show_tickets := true  # toggled by the Mine button (desktop) or Hide/Show pinned (phone)
var mine_button: Button
var tickets: Array = []  # your tickets: {a, b, points, color, done}
var preview: Array = []  # tickets ticked in the choice dialog, shown before you keep them
var _all_tickets: Array = []
var flash_route := -1  # route to pulse after a bot claims it
var flash_alpha := 0.0
var claim_fx_route := -1  # route currently celebrating a human claim
var claim_fx_alpha := 0.0
var claim_fx_style := ""
var _victory_glow := false
var _victory_time := 0.0
var controls: HBoxContainer  # the zoom buttons; main moves them into the side column on phones
var _touches := {}  # finger index -> position, for pinch zoom
var _pinch_dist := 0.0
var _phone := false
var label_scale := 1.0  # bigger on small screens so neighborhood names stay readable
var zoom := 1.0  # 1 = whole map stretched to fill the window
var claim_style := 0  # index into ClaimArt.STYLES, chosen on the setup screen
var player_colors: Array = PLAYER_COLORS.duplicate()  # per player; the human picks theirs
var pan := Vector2.ZERO
# Text/badge layout, recomputed only when the view, claims or tickets change.
var _layout_key: Array = []
var _label_pos := {}  # city -> label baseline
var _badge_pos := {}  # ticket index -> points-badge center
var _ticket_pts := {}  # ticket index -> curve points
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO


func _ready() -> void:
	set_process(false)
	clip_contents = true
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.position = Vector2(8, 8)
	add_child(box)
	controls = box
	var mine := Button.new()
	mine.text = "Mine"
	mine.tooltip_text = "Show or hide your ticket routes"
	mine.toggle_mode = true
	mine.button_pressed = true
	mine.custom_minimum_size = Vector2(64, 32)
	mine.focus_mode = Control.FOCUS_NONE
	mine.toggled.connect(func(on: bool):
		show_tickets = on
		queue_redraw())
	mine_button = mine
	box.add_child(mine)


static func ticket_key(t: Dictionary) -> String:
	return "%s|%s" % [t.a, t.b]


func set_show_tickets(on: bool) -> void:
	show_tickets = on
	if mine_button != null:
		mine_button.set_pressed_no_signal(on)
	queue_redraw()


# A fresh game: every ticket pinned and showing.
func reset_ticket_view() -> void:
	hidden_tickets.clear()
	set_show_tickets(true)


func toggle_ticket(key: String) -> void:
	if hidden_tickets.has(key):
		hidden_tickets.erase(key)
	else:
		hidden_tickets[key] = true
	queue_redraw()


func _font_px() -> int:
	return roundi(FONT_SIZE * label_scale)


func _borough_px() -> int:
	return roundi(BOROUGH_FONT * (0.6 if _phone else label_scale))


func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	queue_redraw()


func _draw_claimed(i: int, owner: int, width: float) -> void:
	ClaimArt.draw(self, claim_style, player_colors[owner], g.players[owner].name.left(1), _segments(i), width)


func flash(route_index: int) -> void:
	flash_route = route_index
	create_tween().tween_method(_set_flash, 1.0, 0.0, 1.5)


func _set_flash(v: float) -> void:
	flash_alpha = v
	queue_redraw()


func route_screen_segments(route_index: int) -> Array:
	var out: Array = []
	for seg in _segments(route_index):
		out.append([seg[0] + position, seg[1] + position])
	return out


func celebrate_claim(route_index: int, style: String) -> void:
	if style == "off":
		return
	claim_fx_route = route_index
	claim_fx_style = style
	create_tween().tween_method(_set_claim_fx, 1.0, 0.0, 1.1)


func _set_claim_fx(v: float) -> void:
	claim_fx_alpha = v
	queue_redraw()


func set_victory_glow(on: bool) -> void:
	_victory_glow = on
	set_process(on)
	queue_redraw()


func _process(delta: float) -> void:
	if _victory_glow:
		_victory_time += delta
		queue_redraw()


# Pixels per map unit on each axis.
func _scale() -> Vector2:
	return size / WORLD_RECT.size * zoom


func _s(p: Vector2) -> Vector2:
	return (p - WORLD_RECT.position) * _scale() + pan


# Keeps the map covering the whole view.
func _clamp_pan() -> void:
	pan = pan.clamp(size * (1.0 - zoom), Vector2.ZERO)


func _zoom_at(p: Vector2, factor: float) -> void:
	var nz := clampf(zoom * factor, 1.0, MAX_ZOOM)
	pan = p - (p - pan) * (nz / zoom)
	zoom = nz
	_clamp_pan()
	queue_redraw()


func _overlap_area(rect: Rect2, others: Array) -> float:
	var total := 0.0
	for o in others:
		var hit := rect.intersection(o)
		if hit.size.x > 0.0 and hit.size.y > 0.0:
			total += 6000.0 + hit.size.x * hit.size.y  # any overlap is a last resort
	return total


# Decides where every piece of text goes so nothing overlaps: ticket badges first, then city names.
func _update_layout(font: Font, radius: float, width: float) -> void:
	var key := [size, label_scale, zoom, pan, g.claimed.hash() if g != null else 0, tickets.hash(), preview.hash(), show_tickets, claim_style, hidden_tickets.hash()]
	if key == _layout_key:
		return
	_layout_key = key
	_all_tickets = tickets + preview
	_label_pos.clear()
	_badge_pos.clear()
	_ticket_pts.clear()
	var screen := Rect2(Vector2.ZERO, size)
	var taken: Array = [Rect2(0, 0, 220, 46)]  # the zoom buttons, then everything placed
	for name in BOROUGH_LABELS:
		var lw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, _borough_px()).x
		var bp := _s(BOROUGH_LABELS[name])
		taken.append(Rect2(bp.x - lw / 2.0 - 4, bp.y - _borough_px(), lw + 8, _borough_px() + 10))
	if g != null and claim_style >= 2:  # bullets with a player's initial sit mid-route
		for i in g.claimed:
			var segs := _segments(i)
			var bm: Vector2 = (segs[0][0] + segs[segs.size() - 1][1]) / 2.0
			taken.append(Rect2(bm - Vector2.ONE * 20.0, Vector2.ONE * 40.0))
	var dots := {}
	for city in MapData.CITIES:
		dots[city] = _s(MapData.CITIES[city])
	# Points along routes (and ticket lines), bucketed so label tests stay cheap.
	var cell := 40.0
	var grid := {}
	var add_point := func(pt: Vector2) -> void:
		var cell_key := Vector2i(floori(pt.x / cell), floori(pt.y / cell))
		if not grid.has(cell_key):
			grid[cell_key] = []
		grid[cell_key].append(pt)
	for r in MapData.ROUTES:
		var ra: Vector2 = dots[r.a]
		var rb: Vector2 = dots[r.b]
		for k in range(0, int(ra.distance_to(rb) / 5.0) + 1):
			add_point.call(ra.lerp(rb, k * 5.0 / maxf(ra.distance_to(rb), 1.0)))

	for k in _all_tickets.size():
		var t: Dictionary = _all_tickets[k]
		if t.done or hidden_tickets.has(ticket_key(t)) or (k < tickets.size() and not show_tickets):
			continue
		var pa: Vector2 = dots[t.a]
		var pb: Vector2 = dots[t.b]
		# Big arcs: each ticket bows to a different side/amount so lines don't pile onto each other.
		var bow := pa.distance_to(pb) * (0.3 + 0.12 * (k / 2)) * (1.0 if k % 2 == 0 else -1.0)
		var ctrl := (pa + pb) / 2.0 + (pb - pa).orthogonal().normalized() * bow
		var pts := PackedVector2Array()
		for step in 61:
			var u := step / 60.0
			pts.append(pa.lerp(ctrl, u).lerp(ctrl.lerp(pb, u), u))
			add_point.call(pts[step])
		_ticket_pts[k] = pts
	for k in _ticket_pts:  # badge: slide along its line until it clears every other text and badge
		var pts: PackedVector2Array = _ticket_pts[k]
		var best := pts[30]
		var best_rect := Rect2(best - Vector2.ONE * 19.0, Vector2.ONE * 38.0)
		var best_cost := INF
		for idx in [30, 24, 36, 18, 42, 12, 48, 8, 52]:
			var rect := Rect2(pts[idx] - Vector2.ONE * 19.0, Vector2.ONE * 38.0)
			var cost := _overlap_area(rect, taken)
			for city in dots:
				var dr := radius + 16.0
				var hit := rect.intersection(Rect2(dots[city] - Vector2.ONE * dr, Vector2.ONE * dr * 2.0))
				if hit.size.x > 0.0 and hit.size.y > 0.0:
					cost += 6000.0
			if not screen.encloses(rect):
				cost += 1000.0
			if cost < best_cost:
				best_cost = cost
				best = pts[idx]
				best_rect = rect
				if cost == 0.0:
					break
		_badge_pos[k] = best
		taken.append(best_rect)

	var margin := width * 1.3 + 4.0 if claim_style >= 3 else width * 0.7 + 3.0
	var fs := float(_font_px())
	for city in MapData.CITIES:
		var c: Vector2 = dots[city]
		if not screen.grow(-4).has_point(c):
			continue
		var label: String = SHORT_NAMES.get(city, city)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_px()).x
		var spots := [  # label baselines: beside, above/below, then diagonals
			c + Vector2(radius + 5, fs * 0.35), c + Vector2(-radius - 5 - w, fs * 0.35),
			c + Vector2(-w / 2.0, -radius - 6), c + Vector2(-w / 2.0, radius + fs + 2),
			c + Vector2(radius + 3, -radius - 3), c + Vector2(-radius - 3 - w, -radius - 3),
			c + Vector2(radius + 3, radius + fs), c + Vector2(-radius - 3 - w, radius + fs),
		]
		for dist in [28.0, 40.0, 54.0, 72.0, 96.0, 130.0]:  # then rings of spots farther out
			for a in 16:
				var q: Vector2 = c + Vector2.from_angle(TAU * a / 16.0) * dist
				spots.append(q + Vector2(-w / 2.0, fs / 2.0 - 3.0))
		var chosen: Vector2 = spots[0]
		var chosen_rect := Rect2()
		var best_cost := INF
		for p in spots:
			var rect := Rect2(p.x - 3, p.y - _font_px(), w + 6, _font_px() + 6)
			var cost := _overlap_area(rect, taken)
			for other in dots:  # other stops (with room for ticket rings) and this one's own dot
				var dr := radius + (3.0 if other == city else 16.0)
				var hit := rect.intersection(Rect2(dots[other] - Vector2.ONE * dr, Vector2.ONE * dr * 2.0))
				if hit.size.x > 0.0 and hit.size.y > 0.0:
					cost += 6000.0
			var clear := rect.grow(margin)
			for cx in range(floori(clear.position.x / cell), floori(clear.end.x / cell) + 1):
				for cy in range(floori(clear.position.y / cell), floori(clear.end.y / cell) + 1):
					for pt in grid.get(Vector2i(cx, cy), []):
						if clear.has_point(pt) and pt.distance_to(c) > radius + 4.0:
							cost += 12.0
			cost += rect.get_center().distance_to(c) * 1.5  # prefer staying next to the dot
			if not screen.encloses(rect):
				cost += 8000.0 if _phone else 1000.0
			if cost < best_cost:
				best_cost = cost
				chosen = p
				chosen_rect = rect
		_label_pos[city] = chosen
		taken.append(chosen_rect)


func _route_width() -> float:
	return clampf(5.0 + 3.0 * (_scale().x + _scale().y) / 2.0, 7.0, 14.0)


func _city_radius() -> float:
	return clampf(5.0 + 2.0 * (_scale().x + _scale().y) / 2.0, 7.0, 11.0)


# Screen-space pieces of a route, one per train.
func _segments(i: int) -> Array:
	var r: Dictionary = MapData.ROUTES[i]
	var a := _s(MapData.CITIES[r.a])
	var b := _s(MapData.CITIES[r.b])
	var dist := a.distance_to(b)
	var dir := (b - a) / maxf(dist, 0.001)
	var trim := minf(_city_radius() + 3.0, maxf(dist / 2.0 - 5.0, 0.0))
	var s := a + dir * trim
	var e := b - dir * trim
	var n: int = r.length
	var gap := minf(3.0, s.distance_to(e) / n * 0.2)
	var out := []
	for k in n:
		out.append([s.lerp(e, float(k) / n) + dir * gap, s.lerp(e, float(k + 1) / n) - dir * gap])
	return out


func _pick(pos: Vector2) -> int:
	var best := -1
	var best_d := 12.0
	for i in MapData.ROUTES.size():
		var r: Dictionary = MapData.ROUTES[i]
		var d := Geometry2D.get_closest_point_to_segment(pos, _s(MapData.CITIES[r.a]), _s(MapData.CITIES[r.b])).distance_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_pinch_dist = 0.0
		if _touches.size() >= 2:
			_dragged = true  # a two-finger gesture is never a tap
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			var d: float = pts[0].distance_to(pts[1])
			if _pinch_dist > 0.0 and d > 0.0:
				_zoom_at((pts[0] + pts[1]) / 2.0, d / _pinch_dist)
			_pinch_dist = d
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressing = true
				_dragged = false
				_press_pos = event.position
			else:
				if _pressing and not _dragged:
					var i := _pick(event.position)
					if i >= 0:
						route_clicked.emit(i)
				_pressing = false
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(event.position, 1.15)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(event.position, 1.0 / 1.15)
	elif event is InputEventMouseMotion:
		if _touches.size() >= 2:
			return  # the pinch handles it
		if _pressing:
			if not _dragged and event.position.distance_to(_press_pos) > 6.0:
				_dragged = true
			if _dragged:
				pan += event.relative
				_clamp_pan()
				queue_redraw()
		else:
			var h := _pick(event.position)
			if h != hover:
				hover = h
				queue_redraw()
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, event.factor)
	elif event is InputEventPanGesture:
		pan -= event.delta * 12.0
		_clamp_pan()
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and size.x > 0.0:
		_clamp_pan()
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT and hover != -1:
		hover = -1
		queue_redraw()


func _draw() -> void:
	_phone = size.x < 1000.0
	label_scale = lerpf(0.75, 1.3, clampf((zoom - 1.0) / 1.5, 0.0, 1.0)) if _phone else clampf(1200.0 / size.x, 1.0, 1.6)  # small views get bigger names
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var font := ThemeDB.fallback_font
	var width := _route_width()
	if flash_alpha > 0.0 and flash_route >= 0:
		for seg in _segments(flash_route):
			draw_line(seg[0], seg[1], Color(1, 1, 1, flash_alpha), width + 14.0)
	if claim_fx_alpha > 0.0 and claim_fx_route >= 0:
		for seg in _segments(claim_fx_route):
			draw_line(seg[0], seg[1], Color(1.0, 0.83, 0.0, claim_fx_alpha * 0.75), width + 20.0)
	for i in MapData.ROUTES.size():
		var r: Dictionary = MapData.ROUTES[i]
		var owner := -1
		if g != null and g.claimed.has(i):
			owner = g.claimed[i]
		if owner >= 0:
			if _victory_glow and owner == 0:
				var segs := _segments(i)
				var pulse := 0.28 + 0.28 * sin(_victory_time * 5.0 + float(i))
				draw_line(segs[0][0], segs[segs.size() - 1][1], Color(1.0, 0.83, 0.0, pulse), width * 2.2 + 16.0)
			_draw_claimed(i, owner, width)
			if claim_fx_alpha > 0.0 and claim_fx_route == i and claim_fx_style == "pulse" and claim_style < 2:
				var segs := _segments(i)
				var mid: Vector2 = (segs[0][0] + segs[segs.size() - 1][1]) * 0.5
				var initial: String = str(g.players[owner].name).left(1) if g != null else "Y"
				ClaimArt._bullet(self, mid, player_colors[owner], initial, 15.0)
			continue
		var outline := Color("ffeb3b") if i == hover else Color(0, 0, 0, 0.85)
		for seg in _segments(i):
			draw_line(seg[0], seg[1], outline, width + 4.0)
			draw_line(seg[0], seg[1], CARD_COLORS[r.color], width)

	var radius := _city_radius()
	_update_layout(font, radius, width)
	for k in _ticket_pts:  # unfinished tickets: ringed cities, curved line, points badge
		var t: Dictionary = _all_tickets[k]
		var pts: PackedVector2Array = _ticket_pts[k]
		draw_polyline(pts, Color(0, 0, 0, 0.36), 10.0, true)  # semi-transparent so the routes show through
		draw_polyline(pts, Color(t.color, 0.75), 6.0, true)
		for pt in [pts[0], pts[pts.size() - 1]]:
			draw_arc(pt, radius + 6 + (k % 3) * 4, 0.0, TAU, 32, Color(0, 0, 0, 0.75), 8.0)
			draw_arc(pt, radius + 6 + (k % 3) * 4, 0.0, TAU, 32, t.color, 4.5)
		var mid: Vector2 = _badge_pos[k]
		var tw := font.get_string_size(str(t.points), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_circle(mid, 18, Color("111111"))
		draw_circle(mid, 15, t.color)
		draw_string(font, mid + Vector2(-tw / 2.0, 6), str(t.points), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("111111"))
	for city in MapData.CITIES:
		var c := _s(MapData.CITIES[city])
		draw_circle(c, radius, Color("1b2430"))
		draw_circle(c, radius - 3, Color("eceff1"))
	for city in _label_pos:
		var label: String = SHORT_NAMES.get(city, city)
		var pos: Vector2 = _label_pos[city]
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_px()).x
		draw_rect(Rect2(pos.x - 3, pos.y - _font_px(), w + 6, _font_px() + 6), Color(1, 1, 1, 0.95))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_px(), Color("1b2430"))
	for label in BOROUGH_LABELS:  # borough names sit in the clear strips above and below the stops
		var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _borough_px()).x
		draw_string(font, _s(BOROUGH_LABELS[label]) + Vector2(-lw / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, _borough_px(), Color("33414f"))
	if turn_color.a > 0.0:
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), turn_color, false, 6.0)
