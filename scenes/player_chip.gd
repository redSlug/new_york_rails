class_name PlayerChip
extends Control
# One player's status drawn as shapes: avatar, a pip per train left, card and ticket counts, score.

static var ink := Color.WHITE  # words and faint lines: navy on the light look
var color := Color.WHITE
var player_name := ""
var initial := ""
var trains := 0
var max_trains := 16
var cards := 0
var tickets := 0
var score := 0
var active := false
var compact := false  # phones: a small pill with just the name, score and trains
var last_move: Array = []  # what this player did on their last turn: Bot.last_event dictionaries; empty = show nothing


func _init() -> void:
	custom_minimum_size = Vector2(236, 76)  # five of these plus two buttons must fit a 1440 window


func set_compact(on: bool, width := 128.0) -> void:
	compact = on
	custom_minimum_size = Vector2(width, 32) if on else Vector2(236, 76)


func _plural(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "s"]


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(color, 0.35) if active else Color(ink, 0.06)
	bg.set_corner_radius_all(10)
	if active:
		bg.border_color = color
		bg.set_border_width_all(3)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))

	if compact:  # one line: avatar, name, score, with a thin bar of trains left along the bottom
		var cc := Vector2(15, size.y / 2.0 - 1.0)
		draw_circle(cc, 11, color)
		var iw := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, cc + Vector2(-iw / 2.0, 5), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("111111"))
		var sc := str(score)
		var sw := font.get_string_size(sc, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, Vector2(31, 19), player_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 31 - sw - 12, 12, ink)
		draw_string(font, Vector2(size.x - sw - 7, 20), sc, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		var bar_w := size.x - 36.0
		var left := float(trains) / maxf(max_trains, 1)
		draw_rect(Rect2(31, size.y - 6, bar_w, 3), Color(ink, 0.15))
		draw_rect(Rect2(31, size.y - 6, bar_w * left, 3), color)
		return

	var c := Vector2(26, size.y / 2.0)
	draw_circle(c, 16, color)
	var w := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, c + Vector2(-w / 2.0, 6), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("111111"))

	draw_string(font, Vector2(50, 22), player_name, HORIZONTAL_ALIGNMENT_LEFT, 105, 16, ink)
	draw_string(font, Vector2(0, 28), str(score), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12, 24, ink)
	var counts := "%s · %s · %s" % [_plural(trains, "train"), _plural(cards, "card"), _plural(tickets, "ticket")]
	draw_string(font, Vector2(50, 42), counts, HORIZONTAL_ALIGNMENT_LEFT, size.x - 56, 12, Color(ink, 0.9))

	var step := 178.0 / max_trains  # a thin bar of pips under the text: trains left at a glance
	for i in max_trains:
		draw_rect(Rect2(50 + i * step, 50, step - 1.5, 5), color if i < trains else Color(ink, 0.12))
	_draw_move(font, 12.0, 70.0, 12, size.x - 20.0)


# The last turn as a row of tiny marks: a colored square per face-up card taken, a "?" square per blind draw,
# and a few words for a claimed route, tickets or a pass.
func _draw_move(font: Font, x: float, baseline: float, fs: int, max_x: float) -> void:
	var sq := float(fs - 1)
	var cx := x
	for e in last_move:
		if cx > max_x:
			return
		match e.kind:
			"up":
				draw_rect(Rect2(cx, baseline - sq + 1, sq, sq), MapView.CARD_COLORS.get(e.color, Color.GRAY))
				draw_rect(Rect2(cx, baseline - sq + 1, sq, sq), Color(ink, 0.7), false, 1.0)
				cx += sq + 5
			"down":
				draw_rect(Rect2(cx, baseline - sq + 1, sq, sq), MapView.CARD_COLORS.gray)  # a blind draw: color unknown
				draw_rect(Rect2(cx, baseline - sq + 1, sq, sq), Color(ink, 0.7), false, 1.0)
				draw_string(font, Vector2(cx + 2.0, baseline), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color(0, 0, 0, 0.7))
				cx += sq + 5
			_:
				var text := ""
				match e.kind:
					"claim": text = "route +%d" % e.points
					"tickets": text = "+%d tickets" % e.kept
					_: text = "passed"
				draw_string(font, Vector2(cx, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, max_x - cx, fs, Color(ink, 0.9))
				cx += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6
