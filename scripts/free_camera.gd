class_name FreeCamera
extends Camera3D
## Free-flying camera for looking around the grass field.
##
## Click the view to capture the mouse, move the mouse to look, WASD + Q/E to
## fly, Shift to sprint, R to reset the view and Esc to release the mouse.

@export var move_speed := 7.0
@export var fast_multiplier := 3.0
@export var look_sensitivity := 0.0022

const HOME_POSITION := Vector3(0.0, 2.0, 15.0)
const HOME_YAW := 0.0
const HOME_PITCH := -0.15

var _yaw := HOME_YAW
var _pitch := HOME_PITCH


func _ready() -> void:
	# Node3D's default euler order is already YXZ, which is what we want.
	position = HOME_POSITION
	_apply_rotation()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# Only capture the mouse when clicking the 3D view, not the UI.
			if get_viewport().gui_get_hovered_control() == null:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.keycode == KEY_R:
			position = HOME_POSITION
			_yaw = HOME_YAW
			_pitch = HOME_PITCH
			_apply_rotation()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * look_sensitivity
		_pitch = clampf(_pitch - event.relative.y * look_sensitivity, -1.45, 1.45)
		_apply_rotation()


func _process(delta: float) -> void:
	var dir := Vector3.ZERO
	var b := global_transform.basis
	if Input.is_physical_key_pressed(KEY_W):
		dir -= b.z
	if Input.is_physical_key_pressed(KEY_S):
		dir += b.z
	if Input.is_physical_key_pressed(KEY_A):
		dir -= b.x
	if Input.is_physical_key_pressed(KEY_D):
		dir += b.x
	if Input.is_physical_key_pressed(KEY_E):
		dir += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q):
		dir -= Vector3.UP
	if dir != Vector3.ZERO:
		var speed := move_speed
		if Input.is_key_pressed(KEY_SHIFT):
			speed *= fast_multiplier
		global_position += dir.normalized() * speed * delta


func _apply_rotation() -> void:
	rotation = Vector3(_pitch, _yaw, 0.0)
