class_name PlayerController
extends Node3D

signal npc_interacted(npc: NPCEntity)

const EVADE_DURATION := 0.38
const EVADE_INVULNERABILITY := 0.26
const EVADE_COOLDOWN := 0.95
const EVADE_SPEED := 11.5

var sprite: RiggedCharacter3D
var grid: AStarGrid2D
var path: PackedVector2Array = []
var path_idx: int = 0
var move_speed: float = 6.8

var target_monster: MonsterEntity = null
var attack_cd: float = 0.0
var acd_timer: float = 0.0
var regen_timer: float = 0.0
var is_sitting: bool = false

# Spell Casting state (RO ground magic circle + cast bar!)
var casting_skill: String = ""
var cast_elapsed: float = 0.0
var cast_total: float = 0.0
var cast_target_pos: Vector3 = Vector3.ZERO
var cast_target_mob: MonsterEntity = null
var cast_circle: MeshInstance3D
var cast_bar_lbl: Label3D
var click_marker: MeshInstance3D

var camera_rig: IsometricCamera
var _evade_remaining := 0.0
var _evade_cooldown := 0.0
var _evade_direction := Vector3.ZERO


func _ready() -> void:
	add_to_group("player")
	sprite = RiggedCharacter3D.new()
	add_child(sprite)
	_refresh_job_sprite()

	# Cast-time rotating arcane circle under player
	cast_circle = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.4, 3.4)
	cast_circle.mesh = q
	cast_circle.rotation_degrees.x = -90.0
	cast_circle.position.y = 0.07
	var cmat := ShaderMaterial.new()
	cmat.shader = load("res://shaders/magic_circle.gdshader")
	cmat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	cmat.set_shader_parameter("rune_color", Color(0.42, 0.86, 1.0, 0.95))
	cast_circle.material_override = cmat
	cast_circle.visible = false
	add_child(cast_circle)

	# Overhead cast bar label
	cast_bar_lbl = Label3D.new()
	cast_bar_lbl.position = Vector3(0, 2.75, 0)
	cast_bar_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cast_bar_lbl.font_size = 24
	cast_bar_lbl.outline_size = 7
	cast_bar_lbl.modulate = Color(0.55, 0.92, 1.0)
	cast_bar_lbl.visible = false
	add_child(cast_bar_lbl)

	# Click-to-move destination ring
	click_marker = MeshInstance3D.new()
	var cm := QuadMesh.new()
	cm.size = Vector2(1.0, 1.0)
	click_marker.mesh = cm
	click_marker.rotation_degrees.x = -90.0
	click_marker.position.y = 0.05
	var mmat := ShaderMaterial.new()
	mmat.shader = load("res://shaders/magic_circle.gdshader")
	mmat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	mmat.set_shader_parameter("rune_color", Color(0.55, 1.0, 0.65, 0.85))
	click_marker.material_override = mmat
	click_marker.visible = false
	get_parent().call_deferred("add_child", click_marker)

	GameState.job_changed.connect(func(_j): _refresh_job_sprite())
	GameState.outfit_changed.connect(func(): _refresh_job_sprite())
	GameState.level_up_occurred.connect(func(is_j, _lv):
		CombatVFX.spawn_level_up(get_parent(), global_position, is_j)
		if sprite != null:
			sprite.trigger_cheer()
	)


func _refresh_job_sprite() -> void:
	var c := GameState.outfit_color
	match GameState.job_id:
		"swordsman":
			sprite.setup_glb("res://assets/models3d/characters/Knight.glb", 0.94, "melee", Color(0.86, 0.90, 0.96))
		"paladin":
			sprite.setup_glb("res://assets/models3d/characters/Knight.glb", 1.18, "melee", Color(1.0, 0.96, 0.78))
		"mage":
			sprite.setup_glb("res://assets/models3d/characters/Mage.glb", 0.98, "mage", Color(0.82, 0.90, 1.0))
		"archer":
			sprite.setup_glb("res://assets/models3d/characters/Rogue_Hooded.glb", 0.95, "ranged", Color(0.84, 1.0, 0.84))
		"assassin":
			sprite.setup_glb("res://assets/models3d/characters/Rogue.glb", 0.96, "melee", Color(0.76, 0.62, 0.98))
		"berserker":
			sprite.setup_glb("res://assets/models3d/characters/Barbarian.glb", 1.12, "melee", Color(1.0, 0.66, 0.56))
		_:
			sprite.setup_glb("res://assets/models3d/characters/Barbarian.glb", 0.88, "melee", Color(0.95, 0.92, 0.86))
	sprite.apply_outfit_dye(c)
	sprite.set_job_accessories(GameState.job_id, c)


func set_grid(p_grid: AStarGrid2D) -> void:
	grid = p_grid
	_clear_movement_target()
	_evade_remaining = 0.0
	casting_skill = ""
	cast_circle.visible = false
	cast_bar_lbl.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.is_action_pressed("evade"):
		_try_evade()
		get_viewport().set_input_as_handled()
		return
	if _evade_remaining > 0.0:
		return
	if event is InputEventMouse and event.is_action_pressed("interact_or_move"):
		_handle_left_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: trigger_hotbar(0)
			KEY_2: trigger_hotbar(1)
			KEY_3: trigger_hotbar(2)
			KEY_4: trigger_hotbar(3)
			KEY_5: trigger_hotbar(4)
			KEY_6: trigger_hotbar(5)
			KEY_C, KEY_INSERT:
				is_sitting = not is_sitting
				FloatingText.spawn(get_parent(), global_position, "Sitting (2x Regen)" if is_sitting else "Standing", Color(0.75, 0.95, 1.0), 26)
			KEY_T:
				try_tame_monster()


func trigger_hotbar(idx: int) -> void:
	if idx < 0 or idx >= GameState.hotbar.size():
		return
	var id := GameState.hotbar[idx]
	if id == "":
		return
	if GameData.ITEMS.has(id):
		var itype := str(GameData.ITEMS[id].get("type", ""))
		if itype == "taming":
			try_tame_monster(id)
			return
		if GameState.use_item_by_id(id):
			FloatingText.spawn(get_parent(), global_position, "+HP/SP", Color(0.45, 1.0, 0.62), 30)
	elif GameData.SKILLS.has(id):
		try_cast_skill(id)


func try_tame_monster(preferred_item: String = "") -> void:
	var item_id := preferred_item if (preferred_item != "" and GameState.has_item(preferred_item)) else GameState.get_best_taming_item()
	if item_id == "":
		GameState.emit_signal("log_message", "No Taming Collar or Golden Taming Orb! Buy one at the Marina Bay Quartermaster.", Color(1.0, 0.62, 0.45))
		return

	# Use current target or nearest living monster within 9.5 units
	var mob: MonsterEntity = null
	if target_monster != null and is_instance_valid(target_monster) and target_monster.state != MonsterEntity.AIState.DEAD:
		mob = target_monster
	else:
		var best_d := 9.5
		for m in get_tree().get_nodes_in_group("monsters"):
			if m is MonsterEntity and m.state != MonsterEntity.AIState.DEAD:
				var d := global_position.distance_to(m.global_position)
				if d < best_d:
					best_d = d
					mob = m
	if mob == null:
		GameState.emit_signal("log_message", "Move closer to a wild monster (within 9m) and press T to tame it!", Color(1.0, 0.80, 0.48))
		return
	if mob.data.get("is_mvp", false):
		GameState.emit_signal("log_message", "%s is a World Boss and cannot be tamed!" % str(mob.data.get("name", "Boss")), Color(1.0, 0.45, 0.45))
		FloatingText.spawn(get_parent(), mob.global_position, "BOSS IMMUNE", Color(1.0, 0.42, 0.42), 30)
		return
	if global_position.distance_to(mob.global_position) > 9.5:
		GameState.emit_signal("log_message", "Move closer to %s to throw your %s!" % [str(mob.data.get("name", "monster")), GameData.ITEMS[item_id]["name"]], Color(1.0, 0.80, 0.48))
		return

	GameState.consume_item(item_id, 1)
	var direction := mob.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		sprite.facing_vec = direction.normalized()
	sprite.trigger_attack(0.36, "cast")
	AudioManager.play_sfx("sfx_cast")
	CombatVFX.spawn_shockwave(get_parent(), mob.global_position, Color(1.0, 0.65, 0.92), 2.8)

	var base_bonus := float(GameData.ITEMS[item_id].get("capture_bonus", 0.45))
	var hp_ratio := clampf(float(mob.hp) / maxf(1.0, float(mob.max_hp)), 0.0, 1.0)
	var chance := clampf(base_bonus + (1.0 - hp_ratio) * 0.55, 0.25, 0.99)
	if randf() <= chance:
		var m_id := mob.monster_id
		var m_name := str(mob.data.get("name", m_id))
		mob.state = MonsterEntity.AIState.DEAD
		mob.respawn_timer = 14.0
		mob.visible = false
		if target_monster == mob:
			target_monster = null
		var pet := GameState.add_tamed_pet(m_id)
		GameState.summon_pet(int(pet["uid"]))
		AudioManager.play_sfx("sfx_levelup")
		CombatVFX.spawn_level_up(get_parent(), mob.global_position, false)
		FloatingText.spawn(get_parent(), mob.global_position + Vector3(0, 0.6, 0), "TAMED %s!" % m_name.to_upper(), Color(1.0, 0.82, 0.96), 38)
		GameState.emit_signal("log_message", "Success! You tamed %s (chance %d%%)! Open Pets (Alt+P) to feed or swap pets." % [m_name, int(chance * 100)], Color(1.0, 0.78, 0.95))
	else:
		FloatingText.spawn(get_parent(), mob.global_position + Vector3(0, 0.5, 0), "ESCAPED! (Weaken HP)", Color(1.0, 0.65, 0.35), 30)
		GameState.emit_signal("log_message", "%s broke free (%d%% chance)! Weaken its HP or use a Golden Taming Orb." % [str(mob.data.get("name", "Monster")), int(chance * 100)], Color(1.0, 0.68, 0.45))


func try_cast_skill(skill_id: String) -> void:
	if casting_skill != "" or acd_timer > 0.0 or _evade_remaining > 0.0:
		return
	var sk_lv := int(GameState.learned_skills.get(skill_id, 0))
	if sk_lv <= 0:
		GameState.emit_signal("log_message", "Learn %s in Skills (Alt+S) first." % GameData.SKILLS[skill_id]["name"], Color(1.0, 0.65, 0.45))
		return
	var sk: Dictionary = GameData.SKILLS[skill_id]
	var sp_cost := int(sk["sp"])
	if not GameState.god_mode and GameState.sp < sp_cost:
		FloatingText.spawn(get_parent(), global_position, "Low SP!", Color(0.45, 0.72, 1.0), 28)
		return

	var stype := str(sk["type"])
	var mob: MonsterEntity = target_monster
	if (stype == "physical" or stype == "magic" or stype == "debuff") and (mob == null or not mob.is_alive()):
		mob = _find_nearest_monster(float(sk["range"]) + 4.0)
		if mob == null:
			FloatingText.spawn(get_parent(), global_position, "No Target!", Color(1.0, 0.6, 0.5), 28)
			return
		target_monster = mob

	var t_pos := mob.global_position if mob != null else global_position
	var ctime := GameData.calc_cast_time(float(sk["cast"]), GameState.get_total_stat("dex"))
	is_sitting = false
	path.clear()

	if ctime <= 0.06:
		_execute_skill(skill_id, mob, t_pos)
	else:
		casting_skill = skill_id
		cast_elapsed = 0.0
		cast_total = ctime
		cast_target_mob = mob
		cast_target_pos = t_pos
		cast_circle.visible = true
		cast_bar_lbl.visible = true
		AudioManager.play_sfx("sfx_cast")


func _execute_skill(skill_id: String, mob: MonsterEntity, t_pos: Vector3) -> void:
	var sk: Dictionary = GameData.SKILLS[skill_id]
	var sk_lv := maxi(1, int(GameState.learned_skills.get(skill_id, 1)))
	if not GameState.god_mode:
		GameState.sp = maxi(0, GameState.sp - int(sk["sp"]))
	acd_timer = float(sk["acd"])
	var stype := str(sk["type"])
	var atk_style := ""
	if skill_id == "magnum_break" or skill_id == "crimson_tempest" or skill_id == "whirlwind_cleave":
		atk_style = "spin"
	elif stype == "magic" or stype == "magic_aoe" or stype == "heal" or stype == "buff":
		atk_style = "cast"
	elif GameState.job_id == "archer" and (stype == "physical" or stype == "physical_aoe"):
		atk_style = "ranged"
	if mob != null and mob.is_alive():
		var fdir := mob.global_position - global_position
		fdir.y = 0
		if fdir.length_squared() > 0.01:
			sprite.facing_vec = fdir.normalized()
	sprite.trigger_attack(0.42, atk_style)
	var elem := str(sk["element"])
	var elem_col := _element_color(elem)

	if stype == "heal":
		var heal := int(float(sk["power"]) * float(sk_lv) + float(GameState.get_total_stat("int")) * 2.5)
		GameState.hp = mini(GameState.get_max_hp(), GameState.hp + heal)
		CombatVFX.spawn_burst(get_parent(), global_position, Color(0.45, 1.0, 0.65), 1.4, 22, 0.8)
		FloatingText.spawn(get_parent(), global_position, "+%d HP" % heal, Color(0.42, 1.0, 0.58), 38)
		AudioManager.play_sfx("sfx_cast")
	elif stype == "buff":
		if skill_id == "endure":
			GameState.buff_endure = float(sk["duration"])
			FloatingText.spawn(get_parent(), global_position, "ENDURE!", Color(0.95, 0.85, 0.45), 34)
			CombatVFX.spawn_shockwave(get_parent(), global_position, Color(0.95, 0.9, 0.45), 2.5)
		elif skill_id == "improve_conc":
			GameState.buff_conc = 25.0
			FloatingText.spawn(get_parent(), global_position, "CONCENTRATION!", Color(0.55, 1.0, 0.62), 34)
			CombatVFX.spawn_shockwave(get_parent(), global_position, Color(0.95, 0.9, 0.45), 2.5)
		elif sk.has("duration"):
			GameState.apply_job_buff(skill_id, sk_lv)
			JobBuffVFX.spawn(self, skill_id, elem_col)
			var label_height := 1.05 if skill_id == "divine_aegis" else 0.5
			FloatingText.spawn(get_parent(), global_position + Vector3.UP * label_height, str(sk["name"]).to_upper(), elem_col, 38)
		AudioManager.play_sfx("sfx_cast")
	elif stype == "debuff" and mob != null and mob.is_alive():
		mob.take_damage(1, false, self, "provoke")
		CombatVFX.spawn_burst(get_parent(), mob.global_position, Color(1.0, 0.35, 0.35), 1.5, 16)
	elif stype == "physical" and mob != null and mob.is_alive():
		var mult := float(sk["mult"]) + float(sk_lv - 1) * float(sk.get("mult_per_lv", 0.2))
		var hits := int(sk.get("hits", 1))
		for _h in range(hits):
			var dmg := _calc_phys_damage(mob, mult, elem)
			mob.take_damage(dmg["dmg"], dmg["crit"], self, _roll_stun(sk))
		CombatVFX.spawn_burst(get_parent(), mob.global_position, Color(1.0, 0.72, 0.35), 1.6, 20)
		if GameState.job_id != "archer":
			CombatVFX.spawn_slash_ribbon(get_parent(), global_position, sprite.facing_vec, Color(1.0, 0.78, 0.36), false)
		CombatVFX.trigger_hit_stop(get_tree(), 0.038)
		if camera_rig != null:
			camera_rig.add_shake(0.28)
	elif stype == "physical_aoe":
		var center := global_position if skill_id == "magnum_break" else t_pos
		var aoe := float(sk.get("aoe", 4.0))
		var mult := float(sk["mult"]) + float(sk_lv - 1) * float(sk.get("mult_per_lv", 0.2))
		CombatVFX.spawn_shockwave(get_parent(), center, elem_col, aoe)
		if skill_id == "magnum_break":
			CombatVFX.spawn_slash_ribbon(get_parent(), global_position, sprite.facing_vec, Color(1.0, 0.45, 0.18), true)
			CombatVFX.spawn_ground_decal(get_parent(), center, Color(1.0, 0.38, 0.14), aoe * 0.85)
		CombatVFX.trigger_hit_stop(get_tree(), 0.048)
		AudioManager.play_sfx("sfx_spell")
		if camera_rig != null:
			camera_rig.add_shake(0.55)
		for m in get_tree().get_nodes_in_group("monsters"):
			if m is MonsterEntity and m.is_alive() and m.global_position.distance_to(center) <= aoe:
				var dmg := _calc_phys_damage(m, mult, elem)
				m.take_damage(dmg["dmg"], dmg["crit"], self, _roll_stun(sk))
	elif stype == "magic" and mob != null and mob.is_alive():
		var mult := float(sk["mult"]) + float(sk_lv - 1) * float(sk.get("mult_per_lv", 0.25))
		var hits := int(sk.get("hits", 1))
		CombatVFX.spawn_bolt_rain(get_parent(), mob.global_position, elem_col, mini(hits, 5))
		CombatVFX.spawn_ground_decal(get_parent(), mob.global_position, elem_col, 2.2)
		AudioManager.play_sfx("sfx_spell")
		var total_dmg := _calc_magic_damage(mob, mult * (1.0 + 0.22 * float(hits - 1)), elem)
		var status := "freeze" if (sk.has("freeze_chance") and randf() < float(sk["freeze_chance"])) else ""
		mob.take_damage(total_dmg, false, self, status)
		if camera_rig != null:
			camera_rig.add_shake(0.32)
	elif stype == "magic_aoe":
		var center := mob.global_position if (mob != null and mob.is_alive()) else t_pos
		var aoe := float(sk.get("aoe", 4.8))
		var mult := float(sk["mult"]) + float(sk_lv - 1) * float(sk.get("mult_per_lv", 0.3))
		CombatVFX.spawn_shockwave(get_parent(), center, elem_col, aoe)
		CombatVFX.spawn_bolt_rain(get_parent(), center, elem_col, 6)
		CombatVFX.spawn_ground_decal(get_parent(), center, elem_col, aoe * 0.9)
		CombatVFX.trigger_hit_stop(get_tree(), 0.045)
		AudioManager.play_sfx("sfx_spell")
		if camera_rig != null:
			camera_rig.add_shake(0.75)
		for m in get_tree().get_nodes_in_group("monsters"):
			if m is MonsterEntity and m.is_alive() and m.global_position.distance_to(center) <= aoe:
				var dmg := _calc_magic_damage(m, mult, elem)
				var status := "freeze" if (sk.has("freeze_chance") and randf() < float(sk["freeze_chance"])) else ""
				m.take_damage(dmg, false, self, status)

	GameState.emit_signal("stats_changed")


func _roll_stun(skill: Dictionary) -> String:
	return "stun" if skill.has("stun_chance") and randf() < float(skill["stun_chance"]) else ""


func _calc_phys_damage(mob: MonsterEntity, skill_mult: float, atk_elem: String) -> Dictionary:
	var is_crit := randf() * 100.0 < GameState.get_crit()
	var atk := float(GameState.get_atk()) * randf_range(0.92, 1.08)
	if is_crit:
		atk = float(GameState.get_atk()) * 1.45
	var size_m := GameData.get_size_multiplier(GameState.get_weapon_type(), str(mob.data["size"]))
	var elem_m := GameData.get_element_multiplier(atk_elem, str(mob.data["element"]))
	var card_m := GameState.get_card_multiplier_for(mob.data)
	var def_val := float(mob.data["def"]) * (0.7 if mob.provoke_timer > 0.0 else 1.0)
	var def_red := 1.0 if is_crit else maxf(0.15, 1.0 - def_val / 100.0)
	var final_dmg := maxi(1, int(atk * skill_mult * size_m * elem_m * card_m * def_red))
	return {"dmg": final_dmg, "crit": is_crit}


func _calc_magic_damage(mob: MonsterEntity, skill_mult: float, atk_elem: String) -> int:
	var matk := float(GameState.get_matk()) * randf_range(0.94, 1.08)
	var elem_m := GameData.get_element_multiplier(atk_elem, str(mob.data["element"]))
	var card_m := GameState.get_card_multiplier_for(mob.data)
	var mdef_red := maxf(0.2, 1.0 - float(mob.data["mdef"]) / 110.0)
	return maxi(1, int(matk * skill_mult * elem_m * card_m * mdef_red))


func _element_color(elem: String) -> Color:
	match elem:
		"Fire": return Color(1.0, 0.42, 0.16)
		"Water": return Color(0.35, 0.82, 1.0)
		"Wind": return Color(0.55, 1.0, 0.65)
		"Earth": return Color(0.88, 0.68, 0.34)
		"Poison": return Color(0.56, 1.0, 0.28)
		"Shadow": return Color(0.78, 0.32, 1.0)
		"Holy": return Color(1.0, 0.96, 0.62)
		_: return Color(1.0, 0.84, 0.45)


func _find_nearest_monster(max_dist: float) -> MonsterEntity:
	var best: MonsterEntity = null
	var best_d := max_dist
	for m in get_tree().get_nodes_in_group("monsters"):
		if m is MonsterEntity and m.is_alive():
			var d := global_position.distance_to(m.global_position)
			if d < best_d:
				best_d = d
				best = m
	return best


func _handle_left_click(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var ray_orig := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)

	# 1. Check NPC click
	for n in get_tree().get_nodes_in_group("npcs"):
		if n is NPCEntity and _ray_near_point(ray_orig, ray_dir, n.global_position + Vector3(0, 1.0, 0), 1.35):
			emit_signal("npc_interacted", n)
			return

	# 2. Check Monster click
	for m in get_tree().get_nodes_in_group("monsters"):
		if m is MonsterEntity and m.is_alive():
			var hit_r := 2.4 if m.data.get("is_mvp", false) else 1.35
			if _ray_near_point(ray_orig, ray_dir, m.global_position + Vector3(0, 1.0, 0), hit_r):
				target_monster = m
				is_sitting = false
				return

	# 3. Ground Plane Click-to-Move (y = 0)
	if absf(ray_dir.y) > 0.001:
		var t := -ray_orig.y / ray_dir.y
		if t > 0.0:
			var hit_pt := ray_orig + ray_dir * t
			target_monster = null
			is_sitting = false
			_move_to(hit_pt)


func _ray_near_point(orig: Vector3, dir: Vector3, pt: Vector3, radius: float) -> bool:
	var v := pt - orig
	var proj := v.dot(dir)
	if proj < 0.0:
		return false
	var closest := orig + dir * proj
	return closest.distance_to(pt) <= radius


func _move_to(world_pt: Vector3) -> void:
	if grid == null:
		return
	var s := Vector2i(clampi(int(round(global_position.x)), -27, 26), clampi(int(round(global_position.z)), -27, 26))
	var e := Vector2i(clampi(int(round(world_pt.x)), -27, 26), clampi(int(round(world_pt.z)), -27, 26))
	if grid.is_point_solid(e):
		return
	path = grid.get_point_path(s, e)
	path_idx = 0
	if click_marker != null:
		click_marker.position = Vector3(e.x, 0.05, e.y)
		click_marker.visible = true


func _clear_movement_target() -> void:
	path.clear()
	path_idx = 0
	target_monster = null
	if click_marker != null:
		click_marker.hide()


func _direct_move_direction() -> Vector3:
	if get_viewport().gui_get_focus_owner() is LineEdit or Input.is_key_pressed(KEY_ALT):
		return Vector3.ZERO
	var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(axes.x, 0, axes.y)
	var right := cam.global_transform.basis.x
	right.y = 0.0
	var back := cam.global_transform.basis.z
	back.y = 0.0
	return (right.normalized() * axes.x + back.normalized() * axes.y).normalized() * axes.length()


func _walkable(cell: Vector2i) -> bool:
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


func _move_direct(displacement: Vector3) -> void:
	if grid == null:
		global_position += displacement
		return
	var steps := maxi(1, ceili(displacement.length() / 0.25))
	var step := displacement / steps
	for i in range(steps):
		var next := global_position + step
		var from_cell := Vector2i(roundi(global_position.x), roundi(global_position.z))
		var next_cell := Vector2i(roundi(next.x), roundi(next.z))
		if next_cell != from_cell:
			if not _walkable(next_cell):
				return
			if next_cell.x != from_cell.x and next_cell.y != from_cell.y:
				if not _walkable(Vector2i(next_cell.x, from_cell.y)) or not _walkable(Vector2i(from_cell.x, next_cell.y)):
					return
		global_position = next


func _try_evade() -> void:
	if _evade_cooldown > 0.0:
		return
	var direction := _direct_move_direction()
	if direction.is_zero_approx():
		direction = sprite.facing_vec
	if direction.is_zero_approx():
		direction = Vector3.BACK
	_evade_direction = direction.normalized()
	_evade_remaining = EVADE_DURATION
	_evade_cooldown = EVADE_COOLDOWN
	_clear_movement_target()
	is_sitting = false
	casting_skill = ""
	cast_circle.hide()
	cast_bar_lbl.hide()
	sprite.facing_vec = _evade_direction
	sprite.trigger_evade(EVADE_DURATION)
	if camera_rig != null:
		camera_rig.add_shake(0.22)


func receive_damage(raw_atk: int, _attacker: Node3D, is_magic: bool = false) -> void:
	if _evade_remaining > EVADE_DURATION - EVADE_INVULNERABILITY:
		FloatingText.spawn(get_parent(), global_position + Vector3(0, 2.3, 0), "EVADE", Color(0.55, 0.92, 1.0))
		CombatVFX.trigger_hit_stop(get_tree(), 0.045)
		return
	if GameState.god_mode:
		FloatingText.spawn(get_parent(), global_position + Vector3(0, 2.3, 0), "GOD", Color(1.0, 0.72, 1.0))
		return
	# FLEE check
	if randf() < clampf(float(GameState.get_flee()) * 0.004, 0.05, 0.45):
		FloatingText.spawn(get_parent(), global_position, "MISS", Color(0.55, 0.82, 1.0), 30)
		return
	var hard_red := 1.0 - float(GameState.get_hard_def()) / 100.0
	var damage := int(float(raw_atk) * hard_red) - GameState.get_soft_def()
	if is_magic:
		damage = int(float(damage) * (1.0 - float(GameState.get_mdef()) / 100.0))
	var dmg := maxi(1, damage)
	GameState.hp = maxi(0, GameState.hp - dmg)
	sprite.trigger_hit_flash(not GameState.has_poise())
	FloatingText.spawn(get_parent(), global_position, "-%d" % dmg, Color(1.0, 0.32, 0.32), 36)
	GameState.emit_signal("stats_changed")

	if GameState.hp <= 0:
		GameState.hp = GameState.get_max_hp()
		GameState.sp = GameState.get_max_sp()
		GameState.emit_signal("log_message", "You fainted! Returned safely to Marina Bay — Singapore.", Color(1.0, 0.48, 0.48))
		GameState.emit_signal("zone_change_requested", GameState.save_zone, Vector3(0, 0, 7.5))


func _process(delta: float) -> void:
	_evade_cooldown = maxf(0.0, _evade_cooldown - delta)
	if attack_cd > 0.0:
		attack_cd -= delta
	if acd_timer > 0.0:
		acd_timer -= delta

	# Natural HP/SP Regeneration (doubled when sitting, classic RO!)
	regen_timer += delta * (2.4 if is_sitting else 1.0)
	if regen_timer >= 2.2:
		regen_timer = 0.0
		if GameState.hp < GameState.get_max_hp() or GameState.sp < GameState.get_max_sp():
			GameState.hp = mini(GameState.get_max_hp(), GameState.hp + maxi(3, int(GameState.get_max_hp() * 0.03)))
			GameState.sp = mini(GameState.get_max_sp(), GameState.sp + maxi(2, int(GameState.get_max_sp() * 0.04)))
			GameState.emit_signal("stats_changed")

	# Active Spell Cast progression
	sprite.is_sitting = is_sitting
	sprite.is_casting = (casting_skill != "")
	if casting_skill != "":
		cast_elapsed += delta
		var pct := clampf(cast_elapsed / maxf(0.01, cast_total), 0.0, 1.0)
		var bars := int(pct * 10)
		cast_bar_lbl.text = "%s [%s%s]" % [GameData.SKILLS[casting_skill]["name"], "█".repeat(bars), "░".repeat(10 - bars)]
		sprite.is_moving = false
		if cast_elapsed >= cast_total:
			var sk := casting_skill
			casting_skill = ""
			cast_circle.visible = false
			cast_bar_lbl.visible = false
			_execute_skill(sk, cast_target_mob, cast_target_pos)
		return

	var move_dir := _direct_move_direction()
	if _evade_remaining > 0.0:
		_move_direct(_evade_direction * EVADE_SPEED * minf(delta, _evade_remaining))
		_evade_remaining = maxf(0.0, _evade_remaining - delta)
		sprite.is_moving = false
	elif not move_dir.is_zero_approx():
		_clear_movement_target()
		is_sitting = false
		_move_direct(move_dir * move_speed * delta)
		sprite.facing_vec = move_dir
		sprite.is_moving = true
	elif target_monster != null:
		if not target_monster.is_alive():
			target_monster = null
			sprite.is_moving = false
		else:
			var diff := target_monster.global_position - global_position
			diff.y = 0
			var dist := diff.length()
			var atk_range := float(GameData.CLASSES[GameState.job_id]["range"])
			sprite.facing_vec = diff.normalized()
			if dist > atk_range:
				sprite.is_moving = true
				global_position += diff.normalized() * move_speed * delta
			else:
				sprite.is_moving = false
				if attack_cd <= 0.0:
					attack_cd = GameState.get_attack_interval()
					sprite.trigger_attack(0.32)
					if GameState.job_id == "swordsman" or GameState.job_id == "novice":
						CombatVFX.spawn_slash_ribbon(get_parent(), global_position, sprite.facing_vec, Color(0.95, 0.90, 0.62), false)
					var res := _calc_phys_damage(target_monster, 1.0, "Neutral")
					target_monster.take_damage(res["dmg"], res["crit"], self)
					if res["crit"]:
						CombatVFX.trigger_hit_stop(get_tree(), 0.036)
						if camera_rig != null:
							camera_rig.add_shake(0.22)
	elif path.size() > 0 and path_idx < path.size():
		var wp := Vector3(path[path_idx].x, 0.0, path[path_idx].y)
		var diff := wp - global_position
		diff.y = 0
		if diff.length() < 0.25:
			path_idx += 1
			if path_idx >= path.size() and click_marker != null:
				click_marker.visible = false
		else:
			sprite.facing_vec = diff.normalized()
			sprite.is_moving = true
			global_position += diff.normalized() * move_speed * delta
	else:
		sprite.is_moving = false

	# Auto-pickup loot drops on walk-over
	for l in get_tree().get_nodes_in_group("loot"):
		if l is LootDrop and not l.picked_up and global_position.distance_to(l.global_position) < 1.85:
			l.picked_up = true
			GameState.add_item(l.item_id, 1)
			var nm := str(GameData.ITEMS.get(l.item_id, {}).get("name", l.item_id))
			FloatingText.spawn(get_parent(), global_position + Vector3(0, 0.5, 0), "+ " + nm, Color(1.0, 0.92, 0.42), 28)
			AudioManager.play_sfx("sfx_click")
			l.queue_free()

	# Warp Portal proximity trigger
	for p in get_tree().get_nodes_in_group("portals"):
		if p is WarpPortal and p.cooldown <= 0.0 and global_position.distance_to(p.global_position) < 2.1:
			p.cooldown = 2.0
			AudioManager.play_sfx("sfx_warp")
			GameState.emit_signal("zone_change_requested", p.dest_zone, p.dest_spawn)
			break
