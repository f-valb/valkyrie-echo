class_name CombatVFX
extends Node


static func spawn_burst(parent: Node3D, pos: Vector3, color: Color, radius: float = 1.6, amount: int = 26, height: float = 1.0) -> void:
	var holder := Node3D.new()
	holder.position = pos + Vector3(0, height, 0)
	parent.add_child(holder)

	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = 0.65
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = radius * 1.4
	p.initial_velocity_max = radius * 3.0
	p.gravity = Vector3(0, -4.5, 0)
	var sp := SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.2
	sp.material = mat
	p.mesh = sp
	holder.add_child(p)
	p.emitting = true

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 4.0
	light.omni_range = radius * 5.0
	holder.add_child(light)

	var tw := holder.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.45)
	tw.tween_interval(0.35)
	tw.tween_callback(holder.queue_free)


static func spawn_bolt_rain(parent: Node3D, target_pos: Vector3, color: Color, bolts: int = 4) -> void:
	for i in range(bolts):
		var holder := Node3D.new()
		var off := Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))
		holder.position = target_pos + off + Vector3(0, 7.5 + float(i) * 1.2, 0)
		parent.add_child(holder)

		var spear := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.24
		cyl.height = 2.0
		spear.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 4.0
		spear.material_override = mat
		holder.add_child(spear)

		var tw := holder.create_tween()
		tw.tween_interval(float(i) * 0.08)
		tw.tween_property(holder, "position", target_pos + off + Vector3(0, 0.5, 0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			spawn_burst(parent, target_pos + off, color, 1.3, 14, 0.6)
			holder.queue_free()
		)


static func spawn_shockwave(parent: Node3D, center: Vector3, color: Color, max_radius: float = 4.2) -> void:
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	ring.mesh = q
	ring.rotation_degrees.x = -90.0
	ring.position = center + Vector3(0, 0.12, 0)
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/magic_circle.gdshader")
	rmat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	rmat.set_shader_parameter("rune_color", color)
	rmat.set_shader_parameter("spin_speed", 3.5)
	ring.material_override = rmat
	parent.add_child(ring)

	spawn_burst(parent, center, color, max_radius * 0.7, 36, 0.8)

	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(max_radius * 2.2, max_radius * 2.2, 1.0), 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ring.queue_free)


static func spawn_level_up(parent: Node3D, pos: Vector3, is_job: bool) -> void:
	var col := Color(0.45, 0.88, 1.0) if is_job else Color(1.0, 0.88, 0.32)
	spawn_shockwave(parent, pos, col, 3.6)
	FloatingText.spawn(parent, pos + Vector3(0, 0.8, 0), "JOB LEVEL UP!" if is_job else "BASE LEVEL UP!", col, 52, true)


static func spawn_mvp_banner(parent: Node3D, pos: Vector3) -> void:
	spawn_shockwave(parent, pos, Color(1.0, 0.84, 0.22), 6.0)
	FloatingText.spawn(parent, pos + Vector3(0, 1.4, 0), "M V P !!", Color(1.0, 0.88, 0.24), 72, true)
