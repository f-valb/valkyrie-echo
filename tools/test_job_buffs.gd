extends Node3D

var _failures := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var player := PlayerController.new()
	add_child(player)
	player.set_process(false)
	GameState.set_process(false)
	_test_aegis(player)
	_test_smoke(player)
	_test_war_cry(player)
	_test_endure(player)
	_test_earthshaker(player)
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(1 if _failures > 0 else 0)


func _cast(player: PlayerController, skill_id: String, level: int) -> void:
	GameState.learned_skills[skill_id] = level
	GameState.sp = GameState.get_max_sp()
	GameState.hotbar[3] = skill_id
	var before := GameState.sp
	player.acd_timer = 0.0
	player.trigger_hotbar(3)
	_expect(GameState.sp == before - int(GameData.SKILLS[skill_id]["sp"]), skill_id + " spends SP")
	if skill_id != "endure":
		_expect(player.get_node_or_null(NodePath(skill_id)) is JobBuffVFX, skill_id + " displays its cast effect")


func _test_aegis(player: PlayerController) -> void:
	GameState.change_job("paladin")
	var defense := GameState.get_hard_def()
	var baseline := _hit(player)
	_expect(player.sprite._one_shot_timer > 0.0, "normal hits cause flinch")
	_cast(player, "divine_aegis", 1)
	_expect(GameState.get_hard_def() == defense + 16, "Aegis raises DEF")
	_expect(_hit(player) < baseline, "Aegis reduces incoming damage")
	_expect(player.sprite._one_shot_timer == 0.0 and player.sprite._hit_flash_timer > 0.0, "Aegis prevents flinch, not the hit flash")
	GameState._process(20.0)
	_expect(GameState.get_hard_def() == defense and not GameState.has_poise(), "Aegis expires")
	print("Divine Aegis: tested damage reduction, poise and expiry")


func _test_smoke(player: PlayerController) -> void:
	GameState.change_job("assassin")
	var agi := GameState.get_total_stat("agi")
	var dex := GameState.get_total_stat("dex")
	var defense := GameState.get_hard_def()
	var flee := GameState.get_flee()
	_cast(player, "smoke_veil", 1)
	_expect(GameState.get_total_stat("agi") > agi and GameState.get_total_stat("dex") > dex, "Smoke Veil raises AGI and DEX at starter stats")
	_expect(GameState.get_flee() > flee, "Smoke Veil raises FLEE")
	_expect(GameState.get_hard_def() == defense + 5, "Smoke Veil raises DEF")
	GameState._process(21.0)
	_cast(player, "smoke_veil", 5)
	_expect(GameState.get_hard_def() == defense + 9, "Smoke Veil refreshes with the new rank rather than stacking")
	GameState._process(2.0)
	_expect(GameState.get_hard_def() == defense + 9, "Smoke Veil recast refreshes duration")
	GameState._process(20.0)
	_expect(GameState.get_hard_def() == defense and GameState.get_flee() == flee, "Smoke Veil expires")
	print("Smoke Veil: tested stats, rank scaling, refresh and expiry")


func _test_war_cry(player: PlayerController) -> void:
	GameState.change_job("berserker")
	var attack := GameState.get_atk()
	var defense := GameState.get_hard_def()
	var baseline := _hit(player)
	_cast(player, "war_cry", 5)
	_expect(GameState.get_atk() == attack + roundi(float(attack) * 0.20), "War Cry raises physical ATK")
	_expect(GameState.get_hard_def() == defense and _hit(player) == baseline, "War Cry does not reduce incoming damage")
	_expect(player.sprite._one_shot_timer == 0.0 and player.sprite._hit_flash_timer > 0.0, "War Cry prevents flinch, not the hit flash")
	GameState._process(20.0)
	_expect(GameState.get_atk() == attack and not GameState.has_poise(), "War Cry expires")
	print("War Cry: tested ATK, poise and expiry")


func _test_endure(player: PlayerController) -> void:
	GameState.change_job("swordsman")
	var defense := GameState.get_hard_def()
	_expect(_hit(player, true) == _hit(player), "without MDEF, spells use the same mitigation as physical hits")
	_cast(player, "endure", 1)
	_expect(GameState.get_hard_def() == defense + 12 and GameState.get_mdef() == 12, "Endure raises DEF and MDEF")
	var physical := _hit(player)
	_expect(_hit(player, true) == int(float(physical) * 0.88), "Endure's MDEF further reduces spell damage")
	_expect(player.sprite._one_shot_timer == 0.0 and player.sprite._hit_flash_timer > 0.0, "Endure prevents flinch, not the hit flash")
	GameState._process(15.0)
	_expect(GameState.get_mdef() == 0 and GameState.get_hard_def() == defense and not GameState.has_poise(), "Endure expires")
	print("Endure: tested DEF, spell mitigation, poise and expiry")


func _test_earthshaker(player: PlayerController) -> void:
	GameState.change_job("berserker")
	var victim := _spawn_monster("sand_stalker", Vector3(1.6, 0, 0))
	var outside := _spawn_monster("sand_stalker", Vector3(7.0, 0, 0))
	for attempt in range(16):
		victim.hp = victim.max_hp
		player.acd_timer = 0.0
		GameState.sp = GameState.get_max_sp()
		player.trigger_hotbar(2)
		_expect(player.casting_skill == "earthshaker", "Earthshaker begins casting through hotbar slot 3")
		seed(attempt)
		player._process(player.cast_total)
		if victim.stun_timer > 0.0:
			break
	_expect(victim.hp < victim.max_hp and victim.stun_timer > 0.0, "Earthshaker damages and can stun an in-range target")
	_expect(outside.hp == outside.max_hp and outside.stun_timer == 0.0, "Earthshaker leaves out-of-range targets alone")
	victim._process(1.0)
	_expect(victim.stun_timer > 0.0 and not victim.sprite.is_moving, "a stunned enemy cannot move")
	victim._process(1.3)
	_expect(victim.stun_timer <= 0.0, "Earthshaker stun expires")
	print("Earthshaker: tested AoE damage, stun, range and expiry")


func _spawn_monster(monster_id: String, at: Vector3) -> MonsterEntity:
	var mob := MonsterEntity.new()
	mob.setup(monster_id, at)
	add_child(mob)
	mob.add_to_group("monsters")
	mob.set_process(false)
	return mob


func _hit(player: PlayerController, is_magic: bool = false) -> int:
	player.sprite._one_shot_timer = 0.0
	player.sprite._hit_flash_timer = 0.0
	var before := GameState.get_max_hp()
	GameState.hp = before
	for attempt in range(10):
		seed(attempt)
		player.receive_damage(55, null, is_magic)
		if GameState.hp < before:
			return before - GameState.hp
	_expect(false, "test attack should land")
	return 0


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		push_error(label)
