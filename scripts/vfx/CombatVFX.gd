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
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.15
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(0.4, 0.62))
	taper.add_point(Vector2(1.0, 0.05))
	p.scale_amount_curve = taper
	var sp := PrismMesh.new()
	sp.size = Vector3(0.085, 0.31, 0.085)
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
	light.light_energy = 3.2
	light.omni_range = radius * 3.8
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
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)

	spawn_burst(parent, center, color, max_radius * 0.7, 36, 0.8)

	var front := MeshInstance3D.new()
	front.mesh = q
	front.position = ring.position + Vector3(0, 0.015, 0)
	front.rotation = ring.rotation
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var front_mat := ShaderMaterial.new()
	front_mat.shader = preload("res://shaders/spell_front.gdshader")
	front_mat.set_shader_parameter("effect_color", color)
	front.material_override = front_mat
	parent.add_child(front)

	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(max_radius * 2.2, max_radius * 2.2, 1.0), 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ring.queue_free)
	var wave := front.create_tween().set_parallel()
	wave.tween_property(front, "scale", Vector3(max_radius * 2.6, max_radius * 2.6, 1.0), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	wave.tween_method(func(progress: float) -> void:
		front_mat.set_shader_parameter("progress", progress)
	, 0.0, 1.0, 0.55)
	wave.chain().tween_callback(front.queue_free)


static func spawn_level_up(parent: Node3D, pos: Vector3, is_job: bool) -> void:
	var col := Color(0.45, 0.88, 1.0) if is_job else Color(1.0, 0.88, 0.32)
	spawn_shockwave(parent, pos, col, 3.6)
	FloatingText.spawn(parent, pos + Vector3(0, 0.8, 0), "JOB LEVEL UP!" if is_job else "BASE LEVEL UP!", col, 52, true)


static func spawn_mvp_banner(parent: Node3D, pos: Vector3) -> void:
	spawn_shockwave(parent, pos, Color(1.0, 0.84, 0.22), 6.0)
	FloatingText.spawn(parent, pos + Vector3(0, 1.4, 0), "M V P !!", Color(1.0, 0.88, 0.24), 72, true)


static func spawn_slash_ribbon(parent: Node3D, origin: Vector3, forward_dir: Vector3, color: Color = Color(1.0, 0.82, 0.42), is_spin: bool = false) -> void:
	var holder := Node3D.new()
	holder.position = origin + Vector3(0, 1.15, 0)
	var yaw := atan2(forward_dir.x, forward_dir.z) if forward_dir.length_squared() > 0.001 else 0.0
	holder.rotation.y = yaw
	if not is_spin:
		holder.rotation.z = randf_range(-0.42, 0.42)
	parent.add_child(holder)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	st.set_normal(Vector3.UP)
	var segs := 28 if is_spin else 16
	var arc := TAU if is_spin else PI * 0.88
	var start_a := -arc * 0.5
	var r_inner := 1.05 if is_spin else 0.72
	var r_outer := 2.85 if is_spin else 1.85
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var a := start_a + t * arc
		var taper := sin(t * PI)
		var r1 := lerpf(r_outer, r_inner, 0.35 + 0.65 * taper)
		st.set_uv(Vector2(t, 0.0))
		st.add_vertex(Vector3(sin(a) * r1, 0.0, cos(a) * r1))
		st.set_uv(Vector2(t, 1.0))
		st.add_vertex(Vector3(sin(a) * r_outer, 0.08 * taper, cos(a) * r_outer))

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.6
	mi.material_override = mat
	holder.add_child(mi)

	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "rotation:y", yaw + (TAU * 0.9 if is_spin else 1.1), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "scale", Vector3(1.28, 1.0, 1.28), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.chain().tween_callback(holder.queue_free)


static func spawn_ground_decal(parent: Node3D, pos: Vector3, color: Color, radius: float = 2.6) -> void:
	var decal := Decal.new()
	decal.position = Vector3(pos.x, 0.2, pos.z)
	decal.size = Vector3(radius * 2.0, 1.6, radius * 2.0)
	decal.texture_albedo = load("res://assets/textures/magic_circle.png")
	decal.texture_emission = load("res://assets/textures/magic_circle.png")
	decal.modulate = Color(color.r, color.g, color.b, 0.78)
	decal.emission_energy = 1.4
	decal.albedo_mix = 0.85
	parent.add_child(decal)

	var tw := decal.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(decal, "modulate:a", 0.0, 2.5)
	tw.tween_property(decal, "emission_energy", 0.0, 2.5)
	tw.tween_callback(decal.queue_free)


static func trigger_hit_stop(tree: SceneTree, duration: float = 0.042) -> void:
	if tree == null or Engine.time_scale < 0.5:
		return
	Engine.time_scale = 0.14
	var timer := tree.create_timer(duration, true, false, true)
	timer.timeout.connect(func(): Engine.time_scale = 1.0)
