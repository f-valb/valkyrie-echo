class_name IsometricCamera
extends Node3D

var target: Node3D
var camera: Camera3D
var yaw_deg: float = 0.0
var pitch_deg: float = -38.0
var distance: float = 17.5
var min_dist: float = 10.0
var max_dist: float = 28.0
var dragging: bool = false
var shake_amount: float = 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.near = 0.2
	camera.far = 220.0
	add_child(camera)
	camera.current = true


func add_shake(amount: float) -> void:
	shake_amount = minf(1.2, shake_amount + amount)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			distance = clampf(distance - 1.4, min_dist, max_dist)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			distance = clampf(distance + 1.4, min_dist, max_dist)
	elif event is InputEventMouseMotion and dragging:
		yaw_deg -= event.relative.x * 0.35
		pitch_deg = clampf(pitch_deg - event.relative.y * 0.16, -54.0, -24.0)


func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		yaw_deg += 85.0 * delta
	if Input.is_key_pressed(KEY_E):
		yaw_deg -= 85.0 * delta

	if target != null:
		global_position = global_position.lerp(target.global_position + Vector3(0, 1.1, 0), minf(1.0, delta * 9.0))

	var rad_yaw := deg_to_rad(yaw_deg)
	var rad_pitch := deg_to_rad(pitch_deg)
	var offset := Vector3(
		sin(rad_yaw) * cos(rad_pitch) * distance,
		-sin(rad_pitch) * distance,
		cos(rad_yaw) * cos(rad_pitch) * distance
	)
	var shake_vec := Vector3.ZERO
	if shake_amount > 0.0:
		shake_vec = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amount * 0.28
		shake_amount = maxf(0.0, shake_amount - delta * 3.8)

	camera.position = offset + shake_vec
	camera.look_at(global_position, Vector3.UP)
