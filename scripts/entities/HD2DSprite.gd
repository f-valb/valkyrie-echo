class_name HD2DSprite
extends Node3D

var mesh_inst: MeshInstance3D
var mat: ShaderMaterial
var cols: int = 4
var rows: int = 8
var sprite_scale: float = 2.0
var facing_vec: Vector3 = Vector3(0, 0, 1)

var anim_timer: float = 0.0
var is_moving: bool = false
var attack_timer: float = 0.0
var hit_flash: float = 0.0
var base_tint: Color = Color.WHITE


func setup(albedo_path: String, normal_path: String, p_cols: int, p_rows: int, p_scale: float = 2.0) -> void:
	cols = p_cols
	rows = p_rows
	sprite_scale = p_scale

	if mesh_inst == null:
		mesh_inst = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(p_scale, p_scale)
		mesh_inst.mesh = quad
		mesh_inst.position = Vector3(0, p_scale * 0.48, 0)
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mesh_inst)

		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/hd2d_sprite.gdshader")
		mesh_inst.material_override = mat
	else:
		(mesh_inst.mesh as QuadMesh).size = Vector2(p_scale, p_scale)
		mesh_inst.position = Vector3(0, p_scale * 0.48, 0)

	mat.set_shader_parameter("albedo_tex", load(albedo_path))
	mat.set_shader_parameter("normal_tex", load(normal_path))
	mat.set_shader_parameter("grid_size", Vector2(cols, rows))
	mat.set_shader_parameter("tint_color", base_tint)


func trigger_attack(duration: float = 0.28) -> void:
	attack_timer = duration


func trigger_hit_flash() -> void:
	hit_flash = 1.0


func set_tint(c: Color) -> void:
	base_tint = c
	if mat != null:
		mat.set_shader_parameter("tint_color", c)


func _process(delta: float) -> void:
	if mat == null:
		return

	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 5.5)
		mat.set_shader_parameter("hit_flash", hit_flash)

	var frame_x := 0
	var frame_y := 0

	if rows == 8:
		# 8-direction camera-relative facing (classic RO 2.5D)
		var cam := get_viewport().get_camera_3d()
		var dir_idx := 0
		if cam != null:
			var cam_fwd := -cam.global_transform.basis.z
			cam_fwd.y = 0
			cam_fwd = cam_fwd.normalized()
			var cam_right := cam.global_transform.basis.x
			cam_right.y = 0
			cam_right = cam_right.normalized()
			var f := Vector3(facing_vec.x, 0, facing_vec.z).normalized()
			if f.length_squared() < 0.01:
				f = Vector3(0, 0, 1)
			# Project facing onto camera-relative axes: +y = toward camera (South), +x = right (East)
			var rel_s := -f.dot(cam_fwd)
			var rel_e := f.dot(cam_right)
			var ang := atan2(rel_e, rel_s)  # 0 = South, -PI/2 = West, PI/2 = East, PI = North
			# Map to [0..7] = [S, SW, W, NW, N, NE, E, SE]
			var oct := int(round(-ang / (PI * 0.25))) % 8
			if oct < 0:
				oct += 8
			dir_idx = oct
		frame_y = dir_idx

		if attack_timer > 0.0:
			attack_timer -= delta
			frame_x = 3
		elif is_moving:
			anim_timer += delta * 7.5
			frame_x = 1 if int(anim_timer) % 2 == 0 else 2
		else:
			anim_timer += delta * 2.0
			frame_x = 0
	else:
		# Monster 4x2 sheet: row 0 = idle/move, row 1 = attack
		if attack_timer > 0.0:
			attack_timer -= delta
			frame_y = 1
			anim_timer += delta * 10.0
		else:
			frame_y = 0
			anim_timer += delta * (6.5 if is_moving else 3.2)
		frame_x = int(anim_timer) % cols

	mat.set_shader_parameter("frame_coord", Vector2(frame_x, frame_y))
