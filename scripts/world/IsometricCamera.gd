class_name IsometricCamera
extends Node3D

const CameraClarity = preload("res://scripts/world/CameraClarity.gd")

var target: Node3D
var camera: Camera3D
var yaw_deg: float = 0.0
var pitch_deg: float = -19.0
var distance: float = 11.2
var min_dist: float = 6.0
var max_dist: float = 24.0
var dragging: bool = false
var shake_amount: float = 0.0
var _cam_attrs: CameraAttributesPractical
var _clarity := CameraClarity.new()


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 46.0
	camera.near = 0.2
	camera.far = 260.0
	_cam_attrs = CameraAttributesPractical.new()
	_cam_attrs.dof_blur_far_enabled = true
	_cam_attrs.dof_blur_far_distance = distance + 55.0
	_cam_attrs.dof_blur_far_transition = 36.0
	_cam_attrs.dof_blur_near_enabled = false
	_cam_attrs.dof_blur_amount = 0.025
	camera.attributes = _cam_attrs
	add_child(camera)
	camera.current = true


func add_shake(amount: float) -> void:
	if GameState.camera_shake_enabled:
		shake_amount = minf(1.2, shake_amount + amount)


func set_occlusion_world(world: Node3D) -> void:
	_clarity.set_world(world)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			distance = clampf(distance - 1.2, min_dist, max_dist)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			distance = clampf(distance + 1.2, min_dist, max_dist)
	elif event is InputEventMouseMotion and dragging:
		yaw_deg -= event.relative.x * 0.35
		pitch_deg = clampf(pitch_deg - event.relative.y * 0.18, -50.0, -5.0)


func _process(delta: float) -> void:
	if not (get_viewport().gui_get_focus_owner() is LineEdit):
		if Input.is_key_pressed(KEY_Q):
			yaw_deg += 85.0 * delta
		if Input.is_key_pressed(KEY_E):
			yaw_deg -= 85.0 * delta

	if target != null:
		global_position = global_position.lerp(target.global_position + Vector3(0, 1.95, 0), minf(1.0, delta * 10.0))

	var rad_yaw := deg_to_rad(yaw_deg)
	var rad_pitch := deg_to_rad(pitch_deg)
	var offset := Vector3(
		sin(rad_yaw) * cos(rad_pitch) * distance,
		-sin(rad_pitch) * distance,
		cos(rad_yaw) * cos(rad_pitch) * distance
	)
	var shake_vec := Vector3.ZERO
	if not GameState.camera_shake_enabled:
		shake_amount = 0.0
	elif shake_amount > 0.0:
		shake_vec = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amount * 0.25
		shake_amount = maxf(0.0, shake_amount - delta * 3.8)

	camera.position = offset + shake_vec
	camera.look_at(global_position, Vector3.UP)
	if _cam_attrs != null:
		_cam_attrs.dof_blur_far_distance = distance + 18.0
	if is_instance_valid(target):
		_clarity.update(camera, target, delta)
