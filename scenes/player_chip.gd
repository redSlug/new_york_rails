class_name PlayerChip
extends Control
# One player's status drawn as shapes: avatar, a pip per train left, card and ticket counts, score.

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


func _init() -> void:
	custom_minimum_size = Vector2(236, 62)  # five of these plus two buttons must fit a 1440 window


func set_compact(on: bool, width := 128.0) -> void:
	compact = on
	custom_minimum_size = Vector2(width, 44) if on else Vector2(236, 62)


func _plural(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "s"]


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(color, 0.35) if active else Color(1, 1, 1, 0.06)
	bg.set_corner_radius_all(10)
	if active:
		bg.border_color = color
		bg.set_border_width_all(3)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))

	if compact:
		var cc := Vector2(20, size.y / 2.0)
		draw_circle(cc, 14, color)
		var iw := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, cc + Vector2(-iw / 2.0, 5), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("111111"))
		draw_string(font, Vector2(40, 18), player_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40 - 26, 12, Color.WHITE)
		draw_string(font, Vector2(0, 20), str(score), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 17, Color.WHITE)
		draw_string(font, Vector2(40, 35), _plural(trains, "train"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 44, 11, Color(1, 1, 1, 0.9))
		return

	var c := Vector2(26, size.y / 2.0)
	draw_circle(c, 16, color)
	var w := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, c + Vector2(-w / 2.0, 6), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("111111"))

	draw_string(font, Vector2(50, 22), player_name, HORIZONTAL_ALIGNMENT_LEFT, 105, 16, Color.WHITE)
	draw_string(font, Vector2(0, 28), str(score), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12, 24, Color.WHITE)
	var counts := "%s · %s · %s" % [_plural(trains, "train"), _plural(cards, "card"), _plural(tickets, "ticket")]
	draw_string(font, Vector2(50, 42), counts, HORIZONTAL_ALIGNMENT_LEFT, size.x - 56, 12, Color(1, 1, 1, 0.9))

	var step := 178.0 / max_trains  # a thin bar of pips under the text: trains left at a glance
	for i in max_trains:
		draw_rect(Rect2(50 + i * step, 50, step - 1.5, 5), color if i < trains else Color(1, 1, 1, 0.12))
