class_name PetEntity
extends Node3D

var pet_uid: int = -1
var monster_id: String = "poring"
var owner_player: Node3D = null
var sprite: RiggedCharacter3D
var name_label: Label3D
var attack_cd: float = 0.0
var move_speed: float = 7.4


func setup(pet_data: Dictionary, player_node: Node3D) -> void:
	pet_uid = int(pet_data.get("uid", -1))
	monster_id = str(pet_data.get("monster_id", "poring"))
	owner_player = player_node
	position = player_node.position + Vector3(-1.7, 0.0, 1.1)

	sprite = RiggedCharacter3D.new()
	_setup_pet_model(monster_id)
	add_child(sprite)

	# Subtle warm companion halo light
	var halo := OmniLight3D.new()
	halo.light_color = Color(1.0, 0.78, 0.92)
	halo.light_energy = 1.2
	halo.omni_range = 3.2
	halo.position = Vector3(0, 1.1, 0)
	add_child(halo)

	name_label = Label3D.new()
	name_label.position = Vector3(0, 1.95, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.fixed_size = true
	name_label.font_size = 24
	name_label.pixel_size = 0.00085
	name_label.outline_size = 6
	name_label.modulate = Color(1.0, 0.84, 0.96)
	add_child(name_label)
	refresh_label(pet_data)


func refresh_label(pet_data: Dictionary) -> void:
	if name_label == null:
		return
	var nick := str(pet_data.get("nickname", monster_id))
	var lv := int(pet_data.get("lv", 1))
	var bond := int(pet_data.get("bond", 35))
	name_label.text = "[Pet] %s Lv.%d (%s)" % [nick, lv, GameState.get_pet_bond_label(bond)]


func _setup_pet_model(p_id: String) -> void:
	match p_id:
		"poring":
			sprite.setup_slime(Color(1.0, 0.56, 0.72), 0.82)
		"drops":
			sprite.setup_slime(Color(1.0, 0.72, 0.30), 0.80)
		"lunatic":
			sprite.setup_glb("res://assets/models3d/monsters/Fox.glb", 0.48, "melee", Color(0.95, 0.96, 1.0))
		"hornet":
			sprite.setup_glb("res://assets/models3d/monsters/Wasp.glb", 0.62, "melee")
		"wolf":
			sprite.setup_glb("res://assets/models3d/monsters/Wolf.glb", 0.64, "melee")
		"spore":
			sprite.setup_glb("res://assets/models3d/monsters/Frog.glb", 0.68, "melee", Color(0.95, 0.48, 0.45))
		"willow":
			sprite.setup_glb("res://assets/models3d/monsters/Spider.glb", 0.36, "melee", Color(0.65, 0.88, 0.58))
		"skeleton":
			sprite.setup_glb("res://assets/models3d/monsters/Skeleton_Warrior.glb", 0.76, "melee")
		"gargoyle":
			sprite.setup_glb("res://assets/models3d/monsters/Skeleton_Rogue.glb", 0.82, "melee", Color(0.72, 0.65, 0.92))
		"dune_viper":
			sprite.setup_glb("res://assets/models3d/monsters/Snake_angry.glb", 0.66, "melee", Color(1.0, 0.82, 0.45))
		"sun_wasp":
			sprite.setup_glb("res://assets/models3d/monsters/Wasp.glb", 0.70, "melee", Color(1.0, 0.56, 0.26))
		"sand_stalker":
			sprite.setup_glb("res://assets/models3d/monsters/Spider.glb", 0.40, "melee", Color(0.95, 0.76, 0.48))
		"pharaoh_guard":
			sprite.setup_glb("res://assets/models3d/monsters/Skeleton_Warrior.glb", 0.80, "melee", Color(1.0, 0.85, 0.42))
		"glacier_slime":
			sprite.setup_slime(Color(0.45, 0.86, 1.0), 0.92)
		"direwolf":
			sprite.setup_glb("res://assets/models3d/monsters/Wolf.glb", 0.78, "melee", Color(0.76, 0.92, 1.0))
		"frost_stalker":
			sprite.setup_glb("res://assets/models3d/monsters/Skeleton_Rogue.glb", 0.82, "melee", Color(0.62, 0.88, 1.0))
		"magma_slime":
			sprite.setup_slime(Color(1.0, 0.36, 0.10), 0.94)
		"cinder_fang":
			sprite.setup_glb("res://assets/models3d/monsters/Snake_angry.glb", 0.76, "melee", Color(1.0, 0.48, 0.24))
		"ashen_reaver":
			sprite.setup_glb("res://assets/models3d/monsters/Skeleton_Warrior.glb", 0.84, "melee", Color(1.0, 0.45, 0.28))
		_:
			sprite.setup_slime(Color(1.0, 0.65, 0.85), 0.82)


func _process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		return
	attack_cd = maxf(0.0, attack_cd - delta)

	# Pick player's current monster target if alive & nearby, else follow player smoothly
	var tgt := owner_player.get("target_monster") as MonsterEntity
	if is_instance_valid(tgt) and (not tgt.is_alive() or tgt.position.distance_to(owner_player.position) > 10.0):
		tgt = null

	sprite.is_moving = false
	if is_instance_valid(tgt):
		var to_m := tgt.position - position
		to_m.y = 0.0
		var dist := to_m.length()
		if dist > 0.03:
			sprite.facing_vec = to_m / dist
		if dist > 1.75:
			position += sprite.facing_vec * minf(dist - 1.65, move_speed * delta)
			sprite.is_moving = true
		elif attack_cd <= 0.0:
			attack_cd = 1.35
			sprite.trigger_attack()
			var pet_data := GameState.get_active_pet()
			var plv := int(pet_data.get("lv", 1))
			var bond := int(pet_data.get("bond", 35))
			var dmg := 14 + plv * 2 + bond / 2 + randi_range(0, 8)
			tgt.take_damage(dmg, false, owner_player)
			CombatVFX.spawn_shockwave(get_parent(), tgt.position + Vector3(0, 0.2, 0), Color(1.0, 0.72, 0.95), 1.4)
	else:
		var follow_pos := owner_player.position + Vector3(-1.65, 0.0, 1.05)
		var to_p := follow_pos - position
		to_p.y = 0.0
		var dist := to_p.length()
		if dist > 14.0:
			position = follow_pos
		elif dist > 0.45:
			var spd := move_speed * (1.25 if dist > 4.0 else 0.92)
			sprite.facing_vec = to_p / dist
			position += sprite.facing_vec * minf(dist, spd * delta)
			sprite.is_moving = true
