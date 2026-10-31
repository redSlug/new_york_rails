class_name TicketChip
extends Control
# A destination ticket as a colored badge; the same color rings its cities on the map.

var color := Color.WHITE
var points := 0
var done := false
var shown := true  # whether its route is drawn on the map

signal clicked


func _init() -> void:
	custom_minimum_size = Vector2(72, 36)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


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
	bg.border_color = Color(color, 0.3 if done else 1.0)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	draw_circle(Vector2(18, 18), 10, Color(color, 0.4 if done else 1.0))
	if done:
		draw_polyline(PackedVector2Array([Vector2(12, 18), Vector2(17, 23), Vector2(25, 12)]), Color("81c784"), 3.0)
	draw_string(font, Vector2(36, 25), str(points), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.4 if done else 1.0))
	if not shown and not done:  # struck through: hidden from the map
		draw_line(Vector2(6, size.y - 6), Vector2(size.x - 6, 6), Color(1, 1, 1, 0.8), 2.5)
