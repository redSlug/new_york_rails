class_name TicketChip
extends Control
# A destination ticket as a colored badge; the same color rings its cities on the map.

static var ink := Color.WHITE  # words and faint lines: navy on the light look
var color := Color.WHITE
var points := 0
var done := false
var shown := true  # whether its route is drawn on the map
var compact := false  # phones: a smaller badge so the bottom bar stays one line
var focused := false  # phones: the map is zoomed onto this ticket

signal clicked


func _init() -> void:
	custom_minimum_size = Vector2(72, 36)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_compact(on: bool) -> void:
	compact = on
	custom_minimum_size = Vector2(50, 30) if on else Vector2(72, 36)


func set_shown(value: bool) -> void:
	shown = value
	modulate.a = 1.0 if shown or done else 0.4
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(color, 0.08 if done else 0.2)
	bg.border_color = Color("ffeb3b") if focused else Color(color, 0.3 if done else 1.0)
	bg.set_border_width_all(3 if focused else 2)
	bg.set_corner_radius_all(8)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var cy := size.y / 2.0
	var r := 8.0 if compact else 10.0
	var cx := 14.0 if compact else 18.0
	draw_circle(Vector2(cx, cy), r, Color(color, 0.4 if done else 1.0))
	if done:
		draw_polyline(PackedVector2Array([Vector2(cx - 6, cy), Vector2(cx - 1, cy + 5), Vector2(cx + 7, cy - 6)]), Color("81c784"), 3.0)
	var fs := 15 if compact else 18
	draw_string(font, Vector2(cx + r + 6, cy + fs * 0.38), str(points), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, 0.4 if done else 1.0))
	if not shown and not done:  # struck through: hidden from the map
		draw_line(Vector2(6, size.y - 6), Vector2(size.x - 6, 6), Color(ink, 0.8), 2.5)
