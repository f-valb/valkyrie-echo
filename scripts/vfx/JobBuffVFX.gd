class_name JobBuffVFX
extends Node3D


static func spawn(player: Node3D, skill_id: String, color: Color) -> void:
	var previous := player.get_node_or_null(NodePath(skill_id))
	if previous != null:
		player.remove_child(previous)
		previous.queue_free()
	var fx := JobBuffVFX.new()
	fx.name = skill_id
	player.add_child(fx)
	match skill_id:
		"divine_aegis":
			fx._ring(color, 0.15, 0.92, 0.92, 0.0, 1.9)
			fx._ring(color, 0.42, 0.78, 0.78, 0.08, 1.9)
			fx._ring(color, 2.1, 0.85, 0.85, 0.16, 1.9)
			fx._ring(color, 1.13, 0.92, 0.92, 0.0, 1.9, 58.0)
			fx._ring(color, 1.13, 0.92, 0.92, 0.0, 1.9, -58.0)
		"smoke_veil":
			fx._ring(color, 0.13, 0.65, 1.55, 0.0, 1.05)
			fx._smoke()
		"war_cry":
			fx._ring(color, 0.16, 0.55, 3.2, 0.0, 0.95)
			fx._ring(color, 0.52, 0.55, 2.7, 0.14, 0.95)
			fx._ring(color, 0.95, 0.55, 2.2, 0.28, 0.95)
			CombatVFX.spawn_burst(fx, Vector3.ZERO, color, 0.85, 18, 1.25)
	fx.create_tween().tween_interval(2.25).finished.connect(fx.queue_free)


func _ring(color: Color, height: float, start_radius: float, end_radius: float, delay: float, duration: float, tilt: float = 0.0) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.94
	mesh.outer_radius = 1.0
	mesh.rings = 48
	mesh.ring_segments = 8
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = height
	ring.rotation_degrees.z = tilt
	ring.scale = Vector3.ONE * start_radius
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.25
	ring.material_override = material
	ring.visible = delay <= 0.0
	add_child(ring)

	var tween := ring.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(ring.show)
	tween.tween_property(ring, "scale", Vector3.ONE * end_radius, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, duration * 0.55).set_delay(duration * 0.45)


func _smoke() -> void:
	var smoke := CPUParticles3D.new()
	smoke.position.y = 0.35
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.amount = 26
	smoke.lifetime = 1.5
	smoke.direction = Vector3.UP
	smoke.spread = 80.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.6
	smoke.gravity = Vector3.ZERO
	smoke.scale_amount_min = 0.62
	smoke.scale_amount_max = 1.28
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.23, 0.62, 1.0])
	ramp.colors = PackedColorArray([Color(0.45, 0.25, 0.60, 0.18), Color(0.37, 0.21, 0.49, 0.8), Color(0.26, 0.14, 0.37, 0.55), Color(0.17, 0.09, 0.25, 0.0)])
	smoke.color_ramp = ramp

	var falloff := Gradient.new()
	falloff.set_color(0, Color.WHITE)
	falloff.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var cloud := QuadMesh.new()
	cloud.size = Vector2(1.6, 1.25)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = texture
	material.vertex_color_use_as_albedo = true
	cloud.material = material
	smoke.mesh = cloud
	add_child(smoke)
	smoke.emitting = true
