extends Node3D

signal impact

const WARNING_SHADER := preload("res://shaders/ground_attack_windup.gdshader")

var _radius: float


func start(center: Vector3, radius: float, duration: float, color: Color, surface_bias: float = 0.05) -> void:
	top_level = true
	global_position = center
	_radius = radius

	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	var material := ShaderMaterial.new()
	material.shader = WARNING_SHADER
	material.set_shader_parameter("warning_color", color)
	material.set_shader_parameter("surface_bias", surface_bias)

	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.rotation_degrees.x = -90.0
	add_child(marker)

	var windup := create_tween()
	windup.tween_method(func(progress: float): material.set_shader_parameter("progress", progress), 0.0, 1.0, duration)
	windup.tween_callback(_finish)


func contains(world_position: Vector3) -> bool:
	var offset := world_position - global_position
	return Vector2(offset.x, offset.z).length_squared() <= _radius * _radius


func _finish() -> void:
	if not is_queued_for_deletion() and not get_parent().is_queued_for_deletion():
		impact.emit()
	queue_free()
