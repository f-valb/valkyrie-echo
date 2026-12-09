class_name MonsterEntity
extends Node3D

signal died(monster: MonsterEntity)

enum AIState { IDLE, WANDER, CHASE, ATTACK, DEAD }

var monster_id: String = "poring"
var data: Dictionary = {}
var home_pos: Vector3 = Vector3.ZERO
var hp: int = 65
var max_hp: int = 65
var state: AIState = AIState.IDLE
var target_player: Node3D = null

var sprite: HD2DSprite
var hp_label: Label3D
var wander_target: Vector3 = Vector3.ZERO
var state_timer: float = 1.5
var attack_cd: float = 0.0
var boss_skill_cd: float = 5.0
var summoned_slaves: bool = false

# Status effects
var freeze_timer: float = 0.0
var stun_timer: float = 0.0
var provoke_timer: float = 0.0
var respawn_timer: float = 0.0


func setup(p_id: String, spawn_pos: Vector3) -> void:
	monster_id = p_id
	data = GameData.MONSTERS[p_id]
	home_pos = spawn_pos
	position = spawn_pos
	max_hp = int(data["hp"])
	hp = max_hp

	sprite = HD2DSprite.new()
	sprite.setup(str(data["sprite"]), str(data["normal"]), 4, 2, float(data.get("scale", 1.3)) * 1.45)
	add_child(sprite)

	hp_label = Label3D.new()
	hp_label.position = Vector3(0, float(data.get("scale", 1.3)) * 1.55 + 0.35, 0)
	hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_label.font_size = 36 if data.get("is_mvp", false) else 30
	hp_label.pixel_size = 0.0085
	hp_label.outline_size = 10
	add_child(hp_label)
	_update_label()


func _update_label() -> void:
	var tag := "[%s] " % str(data["element"])
	var pct := int(round(100.0 * float(hp) / float(maxi(1, max_hp))))
	hp_label.text = "%sLv.%d %s (%d%%)" % [tag, int(data["lv"]), str(data["name"]), pct]
	if data.get("is_mvp", false):
		hp_label.modulate = Color(1.0, 0.38, 0.85)
	elif str(data["ai"]) == "aggressive":
		hp_label.modulate = Color(1.0, 0.52, 0.45)
	else:
		hp_label.modulate = Color(0.98, 0.96, 0.88)


func is_alive() -> bool:
	return state != AIState.DEAD and hp > 0


func take_damage(amount: int, is_crit: bool, attacker: Node3D, status: String = "") -> void:
	if not is_alive():
		return
	hp = maxi(0, hp - amount)
	sprite.trigger_hit_flash()
	FloatingText.spawn(get_parent(), global_position, str(amount), Color(1.0, 0.86, 0.22) if is_crit else Color.WHITE, 40, is_crit)
	AudioManager.play_sfx("sfx_crit" if is_crit else "sfx_hit")

	if status == "freeze" and not data.get("is_mvp", false):
		freeze_timer = 3.5
		sprite.set_tint(Color(0.55, 0.85, 1.0))
		FloatingText.spawn(get_parent(), global_position + Vector3(0, 0.4, 0), "FROZEN!", Color(0.55, 0.92, 1.0), 32)
	elif status == "stun" and not data.get("is_mvp", false):
		stun_timer = 2.2
		FloatingText.spawn(get_parent(), global_position + Vector3(0, 0.4, 0), "STUNNED!", Color(1.0, 0.92, 0.4), 32)
	elif status == "provoke":
		provoke_timer = 12.0
		FloatingText.spawn(get_parent(), global_position + Vector3(0, 0.4, 0), "DEF DOWN!", Color(1.0, 0.45, 0.45), 32)

	if target_player == null:
		target_player = attacker
		state = AIState.CHASE
		# Assist AI: nearby same-type monsters join the fight
		if str(data["ai"]) == "assist":
			for sib in get_tree().get_nodes_in_group("monsters"):
				if sib != self and sib is MonsterEntity and sib.is_alive() and sib.monster_id == monster_id:
					if sib.global_position.distance_to(global_position) < 9.0:
						sib.target_player = attacker
						sib.state = AIState.CHASE

	_update_label()
	if hp <= 0:
		_die()


func _die() -> void:
	state = AIState.DEAD
	visible = false
	respawn_timer = 45.0 if data.get("is_mvp", false) else 10.0

	var b_exp := int(data["base_exp"])
	var j_exp := int(data["job_exp"])
	var z_range: Array = data["zeny"]
	var z_gain := randi_range(int(z_range[0]), int(z_range[1]))
	GameState.zeny += z_gain
	GameState.add_exp(b_exp, j_exp)
	GameState.emit_signal("log_message", "Defeated %s! +%d Base / +%d Job EXP, +%d Zeny" % [str(data["name"]), b_exp, j_exp, z_gain], Color(0.75, 0.96, 0.72))

	if data.get("is_mvp", false):
		CombatVFX.spawn_mvp_banner(get_parent(), global_position)
		AudioManager.play_sfx("sfx_levelup")
		GameState.emit_signal("mvp_defeated", str(data["name"]))
		GameState.emit_signal("log_message", "MVP VICTORY! You defeated %s!" % str(data["name"]), Color(1.0, 0.88, 0.25))

	# Roll Loot & Rare Monster Cards!
	for d_entry in data.get("drops", []):
		var iid := str(d_entry[0])
		var chance := float(d_entry[1])
		if randf() <= chance:
			var drop := LootDrop.new()
			drop.setup(iid, global_position)
			drop.add_to_group("loot")
			get_parent().add_child(drop)
			if str(GameData.ITEMS.get(iid, {}).get("type", "")) == "card":
				AudioManager.play_sfx("sfx_card_drop")
				GameState.emit_signal("log_message", "RARE CARD DROP! %s appeared!" % GameData.ITEMS[iid]["name"], Color(1.0, 0.84, 0.22))

	emit_signal("died", self)


func _respawn() -> void:
	hp = max_hp
	position = home_pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	target_player = null
	state = AIState.IDLE
	freeze_timer = 0.0
	stun_timer = 0.0
	provoke_timer = 0.0
	summoned_slaves = false
	sprite.set_tint(Color.WHITE)
	visible = true
	_update_label()


func _process(delta: float) -> void:
	if state == AIState.DEAD:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			_respawn()
		return

	if provoke_timer > 0.0:
		provoke_timer -= delta
	if freeze_timer > 0.0:
		freeze_timer -= delta
		sprite.is_moving = false
		if freeze_timer <= 0.0:
			sprite.set_tint(Color.WHITE)
		return
	if stun_timer > 0.0:
		stun_timer -= delta
		sprite.is_moving = false
		return

	if attack_cd > 0.0:
		attack_cd -= delta

	var players := get_tree().get_nodes_in_group("player")
	var player: Node3D = players[0] if players.size() > 0 else null
	var ai_mode := str(data["ai"])
	var spd := float(data["speed"])

	# Aggressive / MVP sight check
	if target_player == null and player != null and (ai_mode == "aggressive" or ai_mode == "mvp"):
		var sight := 12.5 if ai_mode == "mvp" else 7.8
		if global_position.distance_to(player.global_position) < sight:
			target_player = player
			state = AIState.CHASE

	match state:
		AIState.IDLE:
			sprite.is_moving = false
			state_timer -= delta
			if state_timer <= 0.0:
				wander_target = home_pos + Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.5, 4.5))
				state = AIState.WANDER
				state_timer = randf_range(2.0, 4.0)
		AIState.WANDER:
			var diff := wander_target - global_position
			diff.y = 0
			if diff.length() < 0.4 or state_timer <= 0.0:
				state = AIState.IDLE
				state_timer = randf_range(1.5, 3.5)
			else:
				sprite.is_moving = true
				global_position += diff.normalized() * spd * 0.55 * delta
				state_timer -= delta
		AIState.CHASE, AIState.ATTACK:
			if target_player == null or global_position.distance_to(home_pos) > 22.0:
				target_player = null
				state = AIState.IDLE
				return
			var diff := target_player.global_position - global_position
			diff.y = 0
			var dist := diff.length()
			var reach := 2.9 if data.get("is_mvp", false) else 2.0

			# MVP Boss special behaviors: Summon Slaves at 60% HP + Periodic Dark Meteor AoE!
			if data.get("is_mvp", false):
				if not summoned_slaves and hp < int(float(max_hp) * 0.65):
					summoned_slaves = true
					GameState.emit_signal("log_message", "Dark Lord [MVP] summons Crypt Skeleton slaves!", Color(1.0, 0.35, 0.78))
					CombatVFX.spawn_shockwave(get_parent(), global_position, Color(0.85, 0.22, 1.0), 5.5)
					for off in [Vector3(-3.0, 0, 2.0), Vector3(3.0, 0, 2.0)]:
						var slave := MonsterEntity.new()
						slave.setup("skeleton", global_position + off)
						slave.add_to_group("monsters")
						slave.target_player = target_player
						slave.state = AIState.CHASE
						get_parent().add_child(slave)
				boss_skill_cd -= delta
				if boss_skill_cd <= 0.0 and dist < 11.0:
					boss_skill_cd = 6.5
					sprite.trigger_attack(0.4)
					CombatVFX.spawn_shockwave(get_parent(), target_player.global_position, Color(1.0, 0.25, 0.45), 4.5)
					AudioManager.play_sfx("sfx_spell")
					if target_player.has_method("receive_damage"):
						target_player.receive_damage(int(float(data["atk"]) * 1.45), self)

			if dist > reach:
				sprite.is_moving = true
				global_position += diff.normalized() * spd * delta
			else:
				sprite.is_moving = false
				if attack_cd <= 0.0:
					attack_cd = 1.25
					sprite.trigger_attack(0.32)
					if target_player.has_method("receive_damage"):
						target_player.receive_damage(int(data["atk"]), self)
