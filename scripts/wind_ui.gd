class_name WindUI
extends CanvasLayer
## On-screen controls for the grass wind: strength, direction, speed,
## grass density, plus one-click presets.

signal wind_changed(strength: float, bearing: float, speed: float)
signal density_changed(count: int)

const PRESETS := [
	{"label": "Calm", "strength": 0.03, "speed": 0.3},
	{"label": "Breeze", "strength": 0.25, "speed": 1.0},
	{"label": "Windy", "strength": 0.5, "speed": 1.6},
	{"label": "Storm", "strength": 0.9, "speed": 2.4},
]

const DEFAULT_DENSITY := 30000.0

var _strength_slider: HSlider
var _bearing_slider: HSlider
var _speed_slider: HSlider
var _density_slider: HSlider
var _strength_value: Label
var _bearing_value: Label
var _speed_value: Label
var _density_value: Label
var _status: Label
var _compass: WindCompass
var _fps_label: Label
var _density_timer: Timer
var _fps_accum := 0.0


func _ready() -> void:
	layer = 15
	_build_ui()


## Pushes the current slider values into the grass field. Call after wiring
## the signals.
func emit_initial() -> void:
	_emit_wind()
	_emit_density()


func _process(delta: float) -> void:
	# Refresh the FPS readout twice a second — changing label text every
	# frame would force a canvas redraw for no benefit.
	_fps_accum += delta
	if _fps_accum >= 0.5 and _fps_label != null:
		_fps_accum = 0.0
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


# --- UI construction --------------------------------------------------------

func _build_ui() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(308, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.05, 0.86)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var title := Label.new()
	title.text = "Grass Wind Controls"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 0.9))
	col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Instanced grass · shader-driven wind"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color(0.6, 0.7, 0.6))
	col.add_child(subtitle)

	# --- Wind strength ---
	var strength_row := _make_slider_row("Wind strength", 0.0, 1.0, 0.01, 0.35)
	_strength_slider = strength_row["slider"]
	_strength_value = strength_row["value_label"]
	_strength_slider.value_changed.connect(_on_wind_slider_changed)
	col.add_child(strength_row["row"])

	# --- Wind direction ---
	var dir_row := _make_slider_row("Wind direction", 0.0, 360.0, 1.0, 60.0)
	_bearing_slider = dir_row["slider"]
	_bearing_value = dir_row["value_label"]
	_bearing_slider.value_changed.connect(_on_wind_slider_changed)
	col.add_child(dir_row["row"])

	# Compass + human-readable status next to it.
	var compass_row := HBoxContainer.new()
	compass_row.add_theme_constant_override("separation", 10)
	_compass = WindCompass.new()
	compass_row.add_child(_compass)
	_status = Label.new()
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.8, 0.88, 0.78))
	compass_row.add_child(_status)
	col.add_child(compass_row)

	# --- Wind speed ---
	var speed_row := _make_slider_row("Wind speed", 0.0, 3.0, 0.05, 1.0)
	_speed_slider = speed_row["slider"]
	_speed_value = speed_row["value_label"]
	_speed_slider.value_changed.connect(_on_wind_slider_changed)
	col.add_child(speed_row["row"])

	# --- Grass density ---
	var density_row := _make_slider_row("Grass density", 10000.0, 260000.0, 5000.0, DEFAULT_DENSITY)
	_density_slider = density_row["slider"]
	_density_value = density_row["value_label"]
	_density_slider.value_changed.connect(_on_density_slider_changed)
	col.add_child(density_row["row"])

	# Rebuild the field once the user stops dragging the density slider.
	_density_timer = Timer.new()
	_density_timer.one_shot = true
	_density_timer.wait_time = 0.35
	_density_timer.timeout.connect(_emit_density)
	add_child(_density_timer)

	# --- Presets ---
	var preset_label := Label.new()
	preset_label.text = "Presets"
	preset_label.add_theme_font_size_override("font_size", 13)
	preset_label.add_theme_color_override("font_color", Color(0.75, 0.84, 0.72))
	col.add_child(preset_label)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	for preset in PRESETS:
		var btn := Button.new()
		btn.text = preset["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(_on_preset_pressed.bind(preset))
		preset_row.add_child(btn)
	col.add_child(preset_row)

	# --- Hints ---
	var hint := Label.new()
	hint.text = "Click the view to capture the mouse · WASD + Q/E to fly · Shift = faster · R = reset view · Esc = release mouse"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.62, 0.68, 0.62))
	col.add_child(hint)

	# --- FPS counter, bottom-left ---
	_fps_label = Label.new()
	_fps_label.text = "— FPS"
	_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_fps_label.offset_left = 16.0
	_fps_label.offset_top = -40.0
	_fps_label.offset_right = 220.0
	_fps_label.offset_bottom = -14.0
	_fps_label.add_theme_font_size_override("font_size", 13)
	_fps_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85, 0.85))
	root.add_child(_fps_label)


func _make_slider_row(title: String, min_v: float, max_v: float, step: float, initial: float) -> Dictionary:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)

	var head := HBoxContainer.new()
	var lab := Label.new()
	lab.text = title
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.add_theme_font_size_override("font_size", 13)
	lab.add_theme_color_override("font_color", Color(0.85, 0.9, 0.84))
	head.add_child(lab)

	var val := Label.new()
	val.custom_minimum_size = Vector2(84, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 13)
	val.add_theme_color_override("font_color", Color(0.95, 0.93, 0.75))
	head.add_child(val)
	row.add_child(head)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step
	sl.value = initial
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sl)

	return {"row": row, "slider": sl, "value_label": val}


# --- Signal handlers --------------------------------------------------------

func _on_wind_slider_changed(_value: float) -> void:
	_emit_wind()


func _on_density_slider_changed(value: float) -> void:
	if _density_value != null:
		_density_value.text = "%d blades" % int(value)
	if _density_timer != null:
		_density_timer.start()


func _on_preset_pressed(preset: Dictionary) -> void:
	_strength_slider.value = preset["strength"]
	_speed_slider.value = preset["speed"]
	_emit_wind()


func _emit_wind() -> void:
	if _strength_slider == null:
		return
	var strength := _strength_slider.value
	var bearing := _bearing_slider.value
	var speed := _speed_slider.value

	_strength_value.text = "%d%%" % roundi(strength * 100.0)
	_bearing_value.text = "%d° %s" % [roundi(bearing), WindCompass.bearing_name(bearing)]
	_speed_value.text = "%.2f×" % speed
	_status.text = "%s\nToward %s" % [_wind_descriptor(strength), WindCompass.bearing_name(bearing)]
	_compass.bearing = bearing

	wind_changed.emit(strength, bearing, speed)


func _emit_density() -> void:
	if _density_slider == null:
		return
	if _density_value != null:
		_density_value.text = "%d blades" % int(_density_slider.value)
	density_changed.emit(int(_density_slider.value))


func _wind_descriptor(strength: float) -> String:
	if strength < 0.02:
		return "Calm"
	if strength < 0.1:
		return "Light air"
	if strength < 0.22:
		return "Light breeze"
	if strength < 0.38:
		return "Gentle breeze"
	if strength < 0.55:
		return "Moderate breeze"
	if strength < 0.72:
		return "Fresh breeze"
	if strength < 0.88:
		return "Strong breeze"
	return "Storm"
