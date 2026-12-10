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
	_expect(GameState.get_hard_def() == defense and not GameState.has_job_buff_poise(), "Aegis expires")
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
	_expect(GameState.get_atk() == attack and not GameState.has_job_buff_poise(), "War Cry expires")
	print("War Cry: tested ATK, poise and expiry")


func _hit(player: PlayerController) -> int:
	player.sprite._one_shot_timer = 0.0
	player.sprite._hit_flash_timer = 0.0
	var before := GameState.get_max_hp()
	GameState.hp = before
	for attempt in range(10):
		seed(attempt)
		player.receive_damage(55, null)
		if GameState.hp < before:
			return before - GameState.hp
	_expect(false, "test attack should land")
	return 0


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		push_error(label)
