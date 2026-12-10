class_name RiggedCharacter3D
extends Node3D

var model_root: Node3D
var anim_player: AnimationPlayer
var is_moving: bool = false
var is_sitting: bool = false
var is_casting: bool = false
var is_dead: bool = false
var facing_vec: Vector3 = Vector3(0, 0, 1)

var _model_yaw_offset: float = 0.0
var _current_anim: String = ""
var _one_shot_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _combo_idx: int = 0
var _meshes: Array[MeshInstance3D] = []
var _base_tint: Color = Color.WHITE
var _anim_map: Dictionary = {}
var _is_slime: bool = false
var _slime_body: MeshInstance3D
var _slime_time: float = 0.0
var _slime_base_scale: Vector3 = Vector3.ONE
var _role_style: String = "melee" # melee | mage | ranged | monster
var _job_gear_root: Node3D = null
var _halo_node: Node3D = null
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _orb_node: Node3D = null
var _fx_time: float = 0.0
var _skeleton: Skeleton3D
var _job_binds: Array[BoneAttachment3D] = []


func setup_glb(glb_path: String, scale_f: float = 1.0, role_style: String = "melee", tint: Color = Color.WHITE, yaw_offset: float = 0.0) -> void:
	_clear_model()
	_is_slime = false
	_role_style = role_style
	_base_tint = tint
	_model_yaw_offset = yaw_offset
	_current_anim = ""
	_one_shot_timer = 0.0
	is_dead = false

	var scene: PackedScene = load(glb_path)
	if scene == null:
		push_warning("RiggedCharacter3D: missing " + glb_path)
		return
	model_root = scene.instantiate()
	model_root.scale = Vector3(scale_f, scale_f, scale_f)
	add_child(model_root)
	var skeletons := model_root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skeleton = skeletons[0] as Skeleton3D

	_meshes.clear()
	_collect_meshes(model_root)
	for m in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		for surface in range(m.get_surface_override_material_count()):
			var material := m.get_active_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var finish := material.duplicate() as StandardMaterial3D
			finish.albedo_color *= tint
			SurfaceDetail.apply_finish(finish, glb_path.ends_with("Knight.glb") or glb_path.contains("/Skeleton_"))
			m.set_surface_override_material(surface, finish)

	if glb_path.contains("/Skeleton_"):
		_add_skeleton_regalia(tint, role_style == "cast")
	if glb_path.contains("/monsters/"):
		_add_creature_detail(glb_path.get_file().get_basename(), tint)

	anim_player = _find_anim_player(model_root)
	_build_anim_map()
	_play_state("idle", true)


func setup_slime(color: Color, scale_f: float = 1.0) -> void:
	_clear_model()
	_is_slime = true
	_base_tint = color
	_slime_base_scale = Vector3(scale_f, scale_f, scale_f)
	is_dead = false

	model_root = Node3D.new()
	add_child(model_root)

	# Glossy translucent 3D Poring/Drops slime body
	_slime_body = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.62
	sm.height = 1.08
	sm.radial_segments = 28
	sm.rings = 16
	_slime_body.mesh = sm
	_slime_body.position = Vector3(0, 0.52 * scale_f, 0)
	_slime_body.scale = _slime_base_scale
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.14
	mat.metallic = 0.05
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.85
	mat.clearcoat_roughness = 0.12
	mat.emission_enabled = true
	mat.emission = color * 0.25
	mat.emission_energy_multiplier = 0.45
	SurfaceDetail.apply_finish(mat, false)
	mat.normal_scale = 0.16
	_slime_body.material_override = mat
	_slime_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	model_root.add_child(_slime_body)
	_meshes = [_slime_body]

	# Top droplet nub
	var nub := MeshInstance3D.new()
	var nm := SphereMesh.new()
	nm.radius = 0.22
	nm.height = 0.42
	nub.mesh = nm
	nub.position = Vector3(0, 0.52, 0)
	nub.material_override = mat
	_slime_body.add_child(nub)

	# Cute glossy 3D eyes
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.08, 0.06, 0.1)
	eye_mat.roughness = 0.1
	for sx in [-0.20, 0.20]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.085
		em.height = 0.19
		eye.mesh = em
		eye.position = Vector3(sx, 0.08, 0.54)
		eye.material_override = eye_mat
		_slime_body.add_child(eye)
		var glint := SphereMesh.new()
		glint.radius = 0.025
		glint.height = 0.05
		_rig_mesh(eye, glint, Vector3(-0.016, 0.032, 0.071), _acc_mat(Color("#fff2e0"), 0.0, 0.14, 0.42))
	var core := SphereMesh.new()
	core.radius = 0.10
	core.height = 0.19
	var jelly := _rig_mesh(_slime_body, core, Vector3(0.0, -0.18, 0.54), _acc_mat(color.darkened(0.28), 0.0, 0.24, 0.12))
	jelly.scale = Vector3(0.8, 0.44, 0.36)
	var bubble_mat := _acc_mat(color.lightened(0.32), 0.02, 0.17)
	var bubble := SphereMesh.new()
	bubble.radius = 0.07
	bubble.height = 0.14
	bubble.radial_segments = 12
	bubble.rings = 6
	for i in range(7):
		var angle := i * TAU / 7.0 + 0.22
		var rim := Vector3(cos(angle) * 0.51, -0.22 + 0.12 * sin(i * 2.0), sin(angle) * 0.48)
		var nodule := _rig_mesh(_slime_body, bubble, rim, bubble_mat)
		nodule.scale *= 0.60 + float(i % 3) * 0.23
		nodule.scale.y *= 0.72


func _clear_model() -> void:
	if model_root != null and is_instance_valid(model_root):
		model_root.queue_free()
	model_root = null
	_skeleton = null
	_job_binds.clear()
	anim_player = null
	_slime_body = null
	_job_gear_root = null
	_halo_node = null
	_wing_l = null
	_wing_r = null
	_orb_node = null
	_meshes.clear()


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node)
	for c in node.get_children():
		_collect_meshes(c)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null


func _pick_anim(names: PackedStringArray, candidates: Array[String]) -> String:
	for cand in candidates:
		for n in names:
			if n == cand:
				return n
	for cand in candidates:
		var cl := cand.to_lower()
		for n in names:
			if n.to_lower().ends_with(cl) or n.to_lower().contains(cl):
				return n
	return names[0] if names.size() > 0 else ""


func _build_anim_map() -> void:
	_anim_map.clear()
	if anim_player == null:
		return
	var names := anim_player.get_animation_list()
	if names.is_empty():
		return

	_anim_map["idle"] = _pick_anim(names, ["Idle", "2H_Melee_Idle", "Wasp_Flying", "Frog_Idle", "Spider_Idle", "AnimalArmature|Idle"])
	_anim_map["run"] = _pick_anim(names, ["Running_A", "Running_B", "Walking_A", "AnimalArmature|Gallop", "AnimalArmature|Walk", "Wasp_Flying", "Frog_Jump", "Spider_Walk", "Walk"])
	_anim_map["sit"] = _pick_anim(names, ["Sit_Floor_Idle", "Sit_Chair_Idle", "Idle"])
	_anim_map["cast_loop"] = _pick_anim(names, ["Spellcasting", "Spellcast_Raise", "Spellcast_Long", "Idle"])
	_anim_map["hit"] = _pick_anim(names, ["Hit_A", "Hit_B", "Idle_HitReact_Left", "Idle"])
	_anim_map["death"] = _pick_anim(names, ["Death_A", "Death_B", "Death", "Wasp_Death", "Frog_Death", "Spider_Death"])
	_anim_map["cheer"] = _pick_anim(names, ["Cheer", "Interact", "Idle"])

	# Role-specific attack animations
	_anim_map["atk_melee_0"] = _pick_anim(names, ["1H_Melee_Attack_Slice_Diagonal", "2H_Melee_Attack_Slice", "Attack", "Wasp_Attack", "Frog_Attack", "Spider_Attack"])
	_anim_map["atk_melee_1"] = _pick_anim(names, ["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop", "Attack"])
	_anim_map["atk_melee_2"] = _pick_anim(names, ["1H_Melee_Attack_Chop", "1H_Melee_Attack_Stab", "Attack"])
	_anim_map["atk_spin"] = _pick_anim(names, ["2H_Melee_Attack_Spin", "2H_Melee_Attack_Slice", "1H_Melee_Attack_Slice_Horizontal", "Attack"])
	_anim_map["atk_cast"] = _pick_anim(names, ["Spellcast_Shoot", "Spellcast_Long", "Spellcast_Raise", "Attack"])
	_anim_map["atk_ranged"] = _pick_anim(names, ["2H_Ranged_Shoot", "1H_Ranged_Shoot", "Throw", "Attack"])

	# Ensure locomotion & loop clips actually loop smoothly
	for key in ["idle", "run", "sit", "cast_loop"]:
		var aname := str(_anim_map.get(key, ""))
		if aname != "" and anim_player.has_animation(aname):
			var anim := anim_player.get_animation(aname)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR


func _play_state(key: String, force: bool = false, blend: float = 0.14) -> void:
	if anim_player == null:
		return
	var aname := str(_anim_map.get(key, ""))
	if aname == "" or not anim_player.has_animation(aname):
		return
	if not force and _current_anim == aname and anim_player.is_playing():
		return
	_current_anim = aname
	anim_player.play(aname, blend)


func trigger_attack(duration: float = 0.36, style_override: String = "") -> void:
	if is_dead:
		return
	_one_shot_timer = maxf(0.28, duration)
	if _is_slime:
		return
	var st := style_override if style_override != "" else _role_style
	match st:
		"spin":
			_play_state("atk_spin", true, 0.08)
		"mage", "cast":
			_play_state("atk_cast", true, 0.08)
		"ranged":
			_play_state("atk_ranged", true, 0.08)
		_:
			var k := "atk_melee_%d" % (_combo_idx % 3)
			_combo_idx += 1
			_play_state(k, true, 0.08)


func trigger_evade(duration: float) -> void:
	if is_dead or anim_player == null or not anim_player.has_animation("Dodge_Forward"):
		return
	rotation.y = atan2(facing_vec.x, facing_vec.z) + _model_yaw_offset
	_one_shot_timer = duration
	_current_anim = "Dodge_Forward"
	var clip := anim_player.get_animation(_current_anim)
	anim_player.stop(true)
	anim_player.play(_current_anim, 0.0, clip.length / duration)


func trigger_hit_flash(flinch: bool = true) -> void:
	_hit_flash_timer = 0.16
	_set_overlay_emission(Color(1.0, 0.72, 0.55), 0.24)
	if flinch and not is_dead and _one_shot_timer <= 0.0 and not _is_slime:
		_one_shot_timer = 0.24
		_play_state("hit", true, 0.06)


func trigger_death() -> void:
	is_dead = true
	_one_shot_timer = 1.5
	if not _is_slime:
		_play_state("death", true, 0.10)


func trigger_cheer() -> void:
	if not is_dead and not _is_slime:
		_one_shot_timer = 0.9
		_play_state("cheer", true, 0.12)


func set_tint(c: Color) -> void:
	var final_c := Color(c.r * _base_tint.r, c.g * _base_tint.g, c.b * _base_tint.b, 1.0)
	for m in _meshes:
		_apply_tint_to_mesh(m, final_c)


func apply_outfit_dye(color: Color) -> void:
	if color == Color.WHITE:
		return
	for m in _meshes:
		var part := String(m.name).get_slice("_", 1)
		if part not in ["Cape", "Hat", "Helmet"]:
			continue
		for i in range(m.get_surface_override_material_count()):
			var original := m.mesh.surface_get_material(i) as StandardMaterial3D
			var finish := m.get_active_material(i) as StandardMaterial3D
			if original == null or finish == null:
				continue
			var dyed := finish.duplicate() as StandardMaterial3D
			dyed.albedo_color = original.albedo_color * color
			m.set_surface_override_material(i, dyed)


func _apply_tint_to_mesh(m: MeshInstance3D, c: Color) -> void:
	if m.material_override is StandardMaterial3D:
		var sm: StandardMaterial3D = m.material_override
		sm.albedo_color = c
		return
	var sc := m.get_surface_override_material_count()
	for i in range(sc):
		var mat := m.get_active_material(i)
		if mat is StandardMaterial3D:
			var dup: StandardMaterial3D = mat.duplicate()
			dup.albedo_color = Color(dup.albedo_color.r * c.r, dup.albedo_color.g * c.g, dup.albedo_color.b * c.b, dup.albedo_color.a)
			m.set_surface_override_material(i, dup)


func _set_overlay_emission(col: Color, energy: float) -> void:
	for m in _meshes:
		if m.material_override is StandardMaterial3D:
			var sm: StandardMaterial3D = m.material_override
			sm.emission_enabled = energy > 0.01
			sm.emission = col
			sm.emission_energy_multiplier = energy
			continue
		for i in range(m.get_surface_override_material_count()):
			var mat := m.get_active_material(i)
			if mat is StandardMaterial3D:
				if m.get_surface_override_material(i) == null:
					mat = mat.duplicate()
					m.set_surface_override_material(i, mat)
				mat.emission_enabled = energy > 0.01
				mat.emission = col
				mat.emission_energy_multiplier = energy


func _process(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			_set_overlay_emission(Color.BLACK, 0.0)

	# Smooth 3D rotation to face movement / combat target
	if facing_vec.length_squared() > 0.001 and not is_dead:
		var target_yaw := atan2(facing_vec.x, facing_vec.z) + _model_yaw_offset
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 14.0))

	# Animate grand class accessories (Paladin halo/wings, Mage arcane orb)
	_fx_time += delta
	if _halo_node != null and is_instance_valid(_halo_node):
		_halo_node.rotation.y += delta * 1.4
		_halo_node.position.y = 2.48 + sin(_fx_time * 2.4) * 0.045
	if _wing_l != null and is_instance_valid(_wing_l) and _wing_r != null and is_instance_valid(_wing_r):
		var flap := sin(_fx_time * 2.2) * 5.5
		_wing_l.rotation_degrees.y = 26.0 + flap
		_wing_r.rotation_degrees.y = -26.0 - flap
	if _orb_node != null and is_instance_valid(_orb_node):
		_orb_node.position = Vector3(cos(_fx_time * 2.1) * 0.92, 1.55 + sin(_fx_time * 3.2) * 0.14, sin(_fx_time * 2.1) * 0.92)

	if _is_slime and _slime_body != null:
		_slime_time += delta * (7.5 if is_moving else 3.8)
		var hop := absf(sin(_slime_time))
		var squash := 1.0 - 0.16 * cos(_slime_time * 2.0)
		var stretch := 1.0 + 0.18 * cos(_slime_time * 2.0)
		var lunge := 1.25 if _one_shot_timer > 0.0 else 1.0
		_slime_body.scale = Vector3(_slime_base_scale.x * squash * lunge, _slime_base_scale.y * stretch, _slime_base_scale.z * squash * lunge)
		_slime_body.position.y = (0.52 + hop * (0.48 if is_moving else 0.14)) * _slime_base_scale.y
		if _one_shot_timer > 0.0:
			_one_shot_timer -= delta
		return

	if is_dead:
		return

	if _one_shot_timer > 0.0:
		_one_shot_timer -= delta
		return

	if is_casting:
		_play_state("cast_loop", false, 0.12)
	elif is_moving:
		_play_state("run", false, 0.14)
	elif is_sitting:
		_play_state("sit", false, 0.18)
	else:
		_play_state("idle", false, 0.18)


func _acc_mat(col: Color, metallic: float = 0.25, rough: float = 0.42, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	SurfaceDetail.apply_finish(m, metallic > 0.4)
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_e
	return m


func _rig_anchor(bone_name: String, fallback: Node3D, job_gear: bool = false) -> Node3D:
	if _skeleton == null:
		return fallback
	var bone := _skeleton.find_bone(bone_name)
	if bone < 0:
		return fallback
	var rest := _model_bone_rest(bone)
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone_name
	_skeleton.add_child(attachment)
	if job_gear:
		_job_binds.append(attachment)
	var anchor := Node3D.new()
	anchor.transform = rest.affine_inverse()
	attachment.add_child(anchor)
	return anchor


func _model_bone_rest(bone: int) -> Transform3D:
	var rest := _skeleton.get_bone_global_rest(bone)
	var part: Node3D = _skeleton
	while part != model_root:
		rest = part.transform * rest
		part = part.get_parent() as Node3D
	return rest


func _creature_crest(bone_name: String, offset: Vector3, size: Vector3, slope: Vector3,
		material: Material) -> void:
	var bone := _skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var anchor := _rig_anchor(bone_name, model_root)
	var center := _model_bone_rest(bone).origin + offset
	var crest := CylinderMesh.new()
	crest.bottom_radius = 1.0
	crest.top_radius = 0.08
	crest.height = 2.0
	crest.radial_segments = 5
	var part := _rig_mesh(anchor, crest, center, material)
	part.rotation_degrees = slope
	part.scale = size


func _add_creature_detail(family: String, tint: Color) -> void:
	if _skeleton == null:
		return
	match family:
		"Fox", "Wolf":
			var fur_color := Color("#e6e0cd") if family == "Fox" else Color("#697984")
			var mane := _acc_mat(fur_color.lerp(tint, 0.20), 0.0, 0.86)
			for side in [-1.0, 1.0]:
				_creature_crest("Neck2", Vector3(side * 0.23, -0.04, -0.09),
					Vector3(0.16, 0.33, 0.14), Vector3(-35, 0, side * 125.0), mane)
				_creature_crest("Neck1", Vector3(side * 0.22, -0.13, -0.16),
					Vector3(0.145, 0.29, 0.11), Vector3(-34, 0, side * 146.0), mane)
			_creature_crest("Tail4", Vector3(0, -0.03, -0.15),
				Vector3(0.15, 0.28, 0.13), Vector3(-115, 0, 0), mane)
		"Wasp":
			var shell := _acc_mat(Color("#cc8843").lerp(tint, 0.16), 0.36, 0.30)
			var sting := _acc_mat(Color("#302c39").lerp(tint, 0.10), 0.34, 0.28)
			for side in [-1.0, 1.0]:
				_creature_crest("Thorax", Vector3(side * 0.13, 0.11, -0.13),
					Vector3(0.13, 0.28, 0.11), Vector3(-55, 0, side * -18.0), shell)
				_creature_crest("Head", Vector3(side * 0.095, 0.13, 0.17),
					Vector3(0.034, 0.21, 0.035), Vector3(38, 0, side * -21.0), sting)
			_creature_crest("Sting", Vector3(0, -0.02, -0.12),
				Vector3(0.086, 0.26, 0.08), Vector3(-105, 0, 0), sting)
		"Spider":
			var chitin := _acc_mat(Color("#433c29").lerp(tint, 0.26), 0.27, 0.42)
			var jewel := _acc_mat(Color("#d6ad5f").lerp(tint, 0.22), 0.25, 0.34, 0.48)
			for side in [-1.0, 1.0]:
				_creature_crest("Abdomen", Vector3(side * 0.20, 0.28, -0.29),
					Vector3(0.21, 0.31, 0.15), Vector3(-42, 0, side * -35.0), chitin)
				_creature_crest("Head", Vector3(side * 0.14, 0.13, 0.24),
					Vector3(0.085, 0.13, 0.06), Vector3(54, 0, side * -20.0), jewel)
		"Frog":
			var cap := _acc_mat(Color("#a45148").lerp(tint, 0.26), 0.05, 0.50)
			var bloom := _acc_mat(Color("#ffd79a"), 0.08, 0.51, 0.22)
			for i in range(5):
				var side := float(i - 2)
				_creature_crest("Body", Vector3(side * 0.15, -0.33 - absf(side) * 0.06, -0.10),
					Vector3(0.12, 0.19 - absf(side) * 0.028, 0.105), Vector3(-36, 0, side * -16.0), cap if i % 2 == 0 else bloom)
		"Snake_angry":
			var scales := _acc_mat(Color("#4b3534").lerp(tint, 0.38), 0.32, 0.38)
			for side in [-1.0, 1.0]:
				_creature_crest("Neck", Vector3(side * 0.16, 0.026, -0.06),
					Vector3(0.20, 0.31, 0.088), Vector3(-22, 0, side * -61.0), scales)
				_creature_crest("Head", Vector3(side * 0.115, 0.12, -0.12),
					Vector3(0.062, 0.21, 0.062), Vector3(-50, 0, side * -25.0), scales)
		"Skeleton_Warrior", "Skeleton_Rogue", "Skeleton_Mage":
			var alloy := _acc_mat(Color("#a39278").lerp(tint, 0.28), 0.58, 0.39)
			var cowl := _acc_mat(Color("#343349").lerp(tint.darkened(0.55), 0.33), 0.14, 0.57)
			var boss := family == "Skeleton_Mage"
			for side in [-1.0, 1.0]:
				_creature_crest("head", Vector3(side * 0.19, 0.22, 0.01),
					Vector3(0.115, 0.27 if boss else 0.14, 0.09), Vector3(-15, 0, side * -28.0), alloy)
				_creature_crest("chest", Vector3(side * 0.31, 0.02, -0.17),
					Vector3(0.14, 0.34, 0.10), Vector3(-28, 0, side * 144.0), cowl)


func _rig_mesh(parent: Node3D, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.position = at
	piece.material_override = material
	parent.add_child(piece)
	return piece


func _add_skeleton_regalia(tint: Color, is_boss: bool) -> void:
	var head := _rig_anchor("head", model_root)
	var torso := _rig_anchor("chest", model_root)
	var forged := _acc_mat(Color("#92786c").lerp(tint.darkened(0.48), 0.23), 0.64, 0.46)
	var gem := _acc_mat(Color("#ff9a56").lerp(tint, 0.33), 0.22, 0.3, 0.70)
	var jewel := PrismMesh.new()
	jewel.size = Vector3(0.155, 0.20, 0.079) * (1.22 if is_boss else 1.0)
	_rig_mesh(head, jewel, Vector3(0.0, 1.49, 0.37), gem)
	var plate := SphereMesh.new()
	plate.radius = 0.20
	plate.height = 0.37
	plate.radial_segments = 8
	plate.rings = 4
	for side in [-1.0, 1.0]:
		for layer in range(2):
			var pad := _rig_mesh(torso, plate, Vector3(side * (0.36 + layer * 0.085), 0.90 - layer * 0.105, 0.01), forged)
			pad.scale = Vector3(1.0 - layer * 0.18, 0.65, 1.06)
			pad.rotation_degrees.z = side * -30.0
	var medallion := _rig_mesh(torso, jewel, Vector3(0.0, 0.83, 0.30), gem)
	medallion.scale *= 0.68


func set_job_accessories(job_id: String, cloth_col: Color = Color.WHITE) -> void:
	if model_root == null:
		return
	if _job_gear_root != null and is_instance_valid(_job_gear_root):
		_job_gear_root.queue_free()
	for attachment in _job_binds:
		attachment.queue_free()
	_job_binds.clear()
	_halo_node = null
	_wing_l = null
	_wing_r = null
	_orb_node = null

	_job_gear_root = Node3D.new()
	_job_gear_root.name = "JobGear"
	model_root.add_child(_job_gear_root)

	var accent := cloth_col if cloth_col != Color.WHITE else Color(0.82, 0.18, 0.22)
	var gold_mat := _acc_mat(Color(1.0, 0.84, 0.28), 0.88, 0.22, 0.45)
	var radiant_mat := _acc_mat(Color(1.0, 0.94, 0.62), 0.35, 0.18, 2.2)
	var ivory_mat := _acc_mat(Color(0.98, 0.96, 0.90), 0.12, 0.28, 0.55)
	var cape_mat := _acc_mat(accent, 0.08, 0.68, 0.0)
	var steel_mat := _acc_mat(Color(0.68, 0.72, 0.78), 0.85, 0.28, 0.0)

	match job_id:
		"paladin":
			# === GRAND ROYAL PALADIN: Sweeping Golden Angelic Wings, Floating Halo, Ornate Pauldrons, Royal Cape & Sacred Aura ===
			# 1. Floating Radiant Golden Halo Crown
			var halo := MeshInstance3D.new()
			var hm := TorusMesh.new()
			hm.inner_radius = 0.32
			hm.outer_radius = 0.40
			halo.mesh = hm
			halo.position = Vector3(0, 2.48, 0)
			halo.material_override = radiant_mat
			_job_gear_root.add_child(halo)
			_halo_node = halo

			# Golden winged crown crest on helm
			var helm_bind := _rig_anchor("head", _job_gear_root, true)
			for sx in [-1.0, 1.0]:
				var crest := MeshInstance3D.new()
				var cm := BoxMesh.new()
				cm.size = Vector3(0.06, 0.34, 0.16)
				crest.mesh = cm
				crest.position = Vector3(sx * 0.36, 2.02, 0.02)
				crest.rotation_degrees = Vector3(-16.0, 0.0, sx * -26.0)
				crest.material_override = gold_mat
				helm_bind.add_child(crest)
			var chest_bind := _rig_anchor("chest", _job_gear_root, true)

			# 2. Ornate Gilded Shoulder Pauldrons
			for sx in [-1.0, 1.0]:
				var pld := MeshInstance3D.new()
				var pm := SphereMesh.new()
				pm.radius = 0.26
				pm.height = 0.32
				pld.mesh = pm
				pld.position = Vector3(sx * 0.48, 1.38, 0.0)
				pld.scale = Vector3(1.15, 0.85, 1.05)
				pld.material_override = gold_mat
				chest_bind.add_child(pld)

			# 3. Royal Flowing Cape (tinted to player's chosen clothes color + gold trim!)
			var cape := MeshInstance3D.new()
			var cpm := BoxMesh.new()
			cpm.size = Vector3(0.84, 1.28, 0.06)
			cape.mesh = cpm
			cape.position = Vector3(0.0, 0.86, -0.34)
			cape.rotation_degrees.x = 12.0
			cape.material_override = cape_mat
			chest_bind.add_child(cape)

			var cape_trim := MeshInstance3D.new()
			var ctm := BoxMesh.new()
			ctm.size = Vector3(0.88, 0.10, 0.075)
			cape_trim.mesh = ctm
			cape_trim.position = Vector3(0.0, 0.25, -0.46)
			cape_trim.rotation_degrees.x = 12.0
			cape_trim.material_override = gold_mat
			chest_bind.add_child(cape_trim)

			# 4. Sweeping Layered Angelic Golden-Ivory Wings (Left & Right)
			for side in [-1.0, 1.0]:
				var wroot := Node3D.new()
				wroot.position = Vector3(side * 0.20, 1.36, -0.30)
				wroot.rotation_degrees.y = -side * 26.0
				chest_bind.add_child(wroot)
				if side < 0.0:
					_wing_l = wroot
				else:
					_wing_r = wroot
				# Golden wing arch spine
				var spine := MeshInstance3D.new()
				var spm := BoxMesh.new()
				spm.size = Vector3(0.95, 0.10, 0.08)
				spine.mesh = spm
				spine.position = Vector3(side * 0.46, 0.36, -0.05)
				spine.rotation_degrees.z = side * 24.0
				spine.material_override = gold_mat
				wroot.add_child(spine)
				# 5 tiered sweeping angelic feathers per wing
				var f_specs := [
					[0.32, 0.30, 0.22, 0.86, 16.0],
					[0.54, 0.24, 0.22, 1.05, 22.0],
					[0.76, 0.18, 0.20, 1.15, 28.0],
					[0.96, 0.10, 0.18, 1.00, 34.0],
					[1.12, 0.02, 0.16, 0.78, 40.0],
				]
				for fs in f_specs:
					var f := MeshInstance3D.new()
					var fm := SphereMesh.new()
					fm.radius = float(fs[2]) * 0.5
					fm.height = float(fs[3])
					fm.radial_segments = 10
					fm.rings = 5
					f.mesh = fm
					f.position = Vector3(side * float(fs[0]), float(fs[1]), -0.06)
					f.rotation_degrees.z = side * float(fs[4])
					f.scale.z = 0.29
					f.material_override = ivory_mat
					wroot.add_child(f)
					var quill := BoxMesh.new()
					quill.size = Vector3(0.021, float(fs[3]) * 0.77, 0.019)
					_rig_mesh(f, quill, Vector3(0.0, 0.025, 0.11), gold_mat)

			# 5. Sacred Golden Ground Sigil + Warm Holy Aura Light
			var sigil := MeshInstance3D.new()
			var sgm := TorusMesh.new()
			sgm.inner_radius = 0.74
			sgm.outer_radius = 0.82
			sigil.mesh = sgm
			sigil.position = Vector3(0, 0.06, 0)
			sigil.material_override = radiant_mat
			_job_gear_root.add_child(sigil)

			var aura := OmniLight3D.new()
			aura.light_color = Color(1.0, 0.88, 0.52)
			aura.light_energy = 2.2
			aura.omni_range = 5.0
			aura.position = Vector3(0, 1.6, 0)
			_job_gear_root.add_child(aura)

		"swordsman":
			# Humble Iron Vanguard: compact iron kite shield on back + simple cloth plume
			var sh := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(0.54, 0.70, 0.08)
			sh.mesh = shm
			sh.position = Vector3(0.0, 1.08, -0.34)
			sh.material_override = steel_mat
			_job_gear_root.add_child(sh)
			var plume := MeshInstance3D.new()
			var plm := BoxMesh.new()
			plm.size = Vector3(0.10, 0.24, 0.30)
			plume.mesh = plm
			plume.position = Vector3(0, 2.02, -0.08)
			plume.material_override = cape_mat
			_job_gear_root.add_child(plume)

		"berserker":
			# Fierce Volcanic Warlord: curved ivory war-horns + spiked pauldrons + molten rage aura
			for sx in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hnm := CylinderMesh.new()
				hnm.top_radius = 0.02
				hnm.bottom_radius = 0.09
				hnm.height = 0.52
				horn.mesh = hnm
				horn.position = Vector3(sx * 0.34, 1.98, 0.08)
				horn.rotation_degrees = Vector3(14.0, 0.0, sx * -42.0)
				horn.material_override = ivory_mat
				_job_gear_root.add_child(horn)
				var spk := MeshInstance3D.new()
				var spkm := CylinderMesh.new()
				spkm.top_radius = 0.01
				spkm.bottom_radius = 0.14
				spkm.height = 0.34
				spk.mesh = spkm
				spk.position = Vector3(sx * 0.50, 1.44, 0.0)
				spk.rotation_degrees.z = sx * -32.0
				spk.material_override = steel_mat
				_job_gear_root.add_child(spk)
			var rage := OmniLight3D.new()
			rage.light_color = Color(1.0, 0.38, 0.14)
			rage.light_energy = 1.8
			rage.omni_range = 4.2
			rage.position = Vector3(0, 1.2, 0)
			_job_gear_root.add_child(rage)

		"assassin":
			# Shadow Nightblade: twin crossed glowing violet katars on back + flowing shadow scarf
			var katar_mat := _acc_mat(Color(0.76, 0.35, 1.0), 0.78, 0.20, 1.35)
			for sx in [-1.0, 1.0]:
				var bld := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.08, 0.92, 0.04)
				bld.mesh = bm
				bld.position = Vector3(0.0, 1.18, -0.34)
				bld.rotation_degrees.z = sx * 36.0
				bld.material_override = katar_mat
				_job_gear_root.add_child(bld)
			var scarf := MeshInstance3D.new()
			var scm := BoxMesh.new()
			scm.size = Vector3(0.28, 0.88, 0.05)
			scarf.mesh = scm
			scarf.position = Vector3(0.18, 1.05, -0.38)
			scarf.rotation_degrees = Vector3(22.0, 0.0, -14.0)
			scarf.material_override = cape_mat
			_job_gear_root.add_child(scarf)

		"mage":
			# Arcane Archmage: orbiting glowing cyan crystal orb + arcane floor ring
			var orb_mat := _acc_mat(Color(0.32, 0.88, 1.0), 0.20, 0.12, 2.6)
			var orb := MeshInstance3D.new()
			var om := SphereMesh.new()
			om.radius = 0.16
			om.height = 0.32
			orb.mesh = om
			orb.position = Vector3(0.9, 1.55, 0.0)
			orb.material_override = orb_mat
			_job_gear_root.add_child(orb)
			_orb_node = orb
			var ml := OmniLight3D.new()
			ml.light_color = Color(0.35, 0.85, 1.0)
			ml.light_energy = 1.5
			ml.omni_range = 3.8
			orb.add_child(ml)

		"archer":
			# Sylvan Ranger: leather arrow quiver with fletched white-tipped arrows on back
			var q_mat := _acc_mat(Color(0.46, 0.28, 0.14), 0.05, 0.78, 0.0)
			var quiv := MeshInstance3D.new()
			var qm := CylinderMesh.new()
			qm.top_radius = 0.13
			qm.bottom_radius = 0.10
			qm.height = 0.78
			quiv.mesh = qm
			quiv.position = Vector3(-0.18, 1.16, -0.34)
			quiv.rotation_degrees.z = 22.0
			quiv.material_override = q_mat
			_job_gear_root.add_child(quiv)
			for ax in [-0.04, 0.0, 0.04]:
				var arr := MeshInstance3D.new()
				var am := CylinderMesh.new()
				am.top_radius = 0.025
				am.bottom_radius = 0.015
				am.height = 0.22
				arr.mesh = am
				arr.position = Vector3(-0.28 + ax, 1.60, -0.34)
				arr.rotation_degrees.z = 22.0
				arr.material_override = ivory_mat
				_job_gear_root.add_child(arr)

		_:
			# Novice Adventurer: humble leather travel backpack + rolled bedroll (distinct from Berserker!)
			var pack_mat := _acc_mat(Color(0.52, 0.34, 0.18), 0.04, 0.82, 0.0)
			var pack := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.48, 0.54, 0.24)
			pack.mesh = pm
			pack.position = Vector3(0.0, 1.02, -0.34)
			pack.material_override = pack_mat
			_job_gear_root.add_child(pack)
			var roll := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.10
			rm.bottom_radius = 0.10
			rm.height = 0.56
			roll.mesh = rm
			roll.position = Vector3(0.0, 1.34, -0.34)
			roll.rotation_degrees.z = 90.0
			roll.material_override = cape_mat
			_job_gear_root.add_child(roll)
