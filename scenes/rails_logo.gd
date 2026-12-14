class_name RailsLogo
extends Control
## The New York Rails sign, drawn instead of loaded from logo.png so it has no black box or white
## stripe around it: a yellow NY roundel, the name in the page's text color, and five line dots.

const DOTS := [Color("e53935"), Color("1e88e5"), Color("43a047"), Color("8e24aa"), Color("ffd400")]

var text_color := Color.WHITE
var bold: FontVariation


func _init(height := 56.0) -> void:
	custom_minimum_size = Vector2(height * 2.9, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text = "New York Rails"


func _ready() -> void:
	bold = FontVariation.new()
	bold.base_font = get_theme_default_font()
	bold.variation_embolden = 1.1


func _draw() -> void:
	var h := size.y
	var r := h * 0.5
	var c := Vector2(r, h * 0.5)
	draw_circle(c, r, Color("ffd400"))
	var ny_size := int(h * 0.42)
	var ny_w := bold.get_string_size("NY", HORIZONTAL_ALIGNMENT_LEFT, -1, ny_size).x
	draw_string(bold, Vector2(c.x - ny_w * 0.5, c.y + ny_size * 0.36), "NY", HORIZONTAL_ALIGNMENT_LEFT, -1, ny_size, Color("111111"))
	var x := h * 1.16
	var small := int(h * 0.30)
	var big := int(h * 0.50)
	draw_string(bold, Vector2(x, h * 0.30), "New York", HORIZONTAL_ALIGNMENT_LEFT, -1, small, text_color)
	draw_string(bold, Vector2(x, h * 0.74), "Rails", HORIZONTAL_ALIGNMENT_LEFT, -1, big, text_color)
	var dot := h * 0.06
	for i in DOTS.size():
		draw_circle(Vector2(x + dot + i * dot * 3.0, h * 0.92), dot, DOTS[i])
