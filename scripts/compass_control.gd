class_name WindCompass
extends Control
## A small compass rose showing the current wind direction.
## Bearing convention: 0 deg = north (world -Z), 90 deg = east (world +X).

const CARDINALS := [
	"N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
	"S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW",
]

var bearing := 0.0:
	set(value):
		bearing = value
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(74, 74)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func bearing_name(b: float) -> String:
	var idx := roundi(b / 22.5) % CARDINALS.size()
	return CARDINALS[idx]


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return # Not laid out yet.
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0

	draw_circle(c, r, Color(0.05, 0.08, 0.06, 0.92))
	draw_arc(c, r, 0.0, TAU, 48, Color(0.45, 0.65, 0.4, 0.85), 1.5)

	# Cardinal tick marks.
	for i in 4:
		var a := i * PI * 0.5
		var d := Vector2(sin(a), -cos(a))
		draw_line(c + d * (r - 7.0), c + d * (r - 2.0), Color(0.65, 0.78, 0.6), 1.2)

	# Wind arrow: points the way the wind is blowing.
	var ang := deg_to_rad(bearing)
	var d := Vector2(sin(ang), -cos(ang))
	var tip := c + d * (r - 8.0)
	var base := c - d * (r * 0.3)
	var arrow_color := Color(0.96, 0.88, 0.45)
	draw_line(base, tip, arrow_color, 2.5)

	var perp := Vector2(-d.y, d.x)
	var head1 := tip - d * 8.0 + perp * 4.5
	var head2 := tip - d * 8.0 - perp * 4.5
	draw_colored_polygon(PackedVector2Array([tip, head1, head2]), arrow_color)

	# North label.
	var font := get_theme_default_font()
	draw_string(
		font,
		Vector2(c.x - 5.0, 13.0),
		"N",
		HORIZONTAL_ALIGNMENT_CENTER,
		10.0,
		10,
		Color(0.8, 0.9, 0.8)
	)
