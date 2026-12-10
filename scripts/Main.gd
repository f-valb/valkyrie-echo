extends Node3D

const PetEntityScript = preload("res://scripts/entities/PetEntity.gd")

var world_root: Node3D
var entities_root: Node3D
var player: PlayerController
var active_pet: Node3D = null
var camera_rig: IsometricCamera
var hud: MainHUD

var _screenshot_path: String = ""
var _screenshot_frames: int = 0
var _demo_mode: bool = false
var _demo_time: float = 0.0
var _demo_stage: int = 0


func _ready() -> void:
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	entities_root = Node3D.new()
	entities_root.name = "EntitiesRoot"
	add_child(entities_root)

	camera_rig = IsometricCamera.new()
	add_child(camera_rig)

	player = PlayerController.new()
	player.camera_rig = camera_rig
	entities_root.add_child(player)
	camera_rig.target = player

	hud = MainHUD.new()
	hud.player = player
	add_child(hud)

	player.npc_interacted.connect(_on_npc_interacted)
	GameState.zone_change_requested.connect(_load_zone)
	GameState.pets_changed.connect(_sync_active_pet)

	# Parse optional CLI flags for automated visual verification
	var start_zone := "town"
	var start_spawn := Vector3(0, 0, 7.5)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--zone="):
			start_zone = arg.trim_prefix("--zone=")
			if start_zone == "meadow": start_spawn = Vector3(0, 0, 0)
			elif start_zone == "woods": start_spawn = Vector3(-4, 0, 2)
			elif start_zone == "crypt": start_spawn = Vector3(0, 0, -2)
		elif arg.begins_with("--job="):
			GameState.change_job(arg.trim_prefix("--job="))
		elif arg.begins_with("--cheat="):
			GameState.execute_cheat(arg.trim_prefix("--cheat="))
			hud._toggle_win(hud.win_cheats)
		elif arg.begins_with("--tame="):
			var mid := arg.trim_prefix("--tame=")
			if GameData.MONSTERS.has(mid):
				var p := GameState.add_tamed_pet(mid)
				GameState.summon_pet(int(p["uid"]))
		elif arg == "--demo":
			_demo_mode = true
		elif arg.begins_with("--screenshot="):
			_screenshot_path = arg.trim_prefix("--screenshot=")
			_screenshot_frames = 18

	_load_zone(start_zone, start_spawn)


func _on_npc_interacted(npc: NPCEntity) -> void:
	GameState.record_npc_talk(npc.npc_id, GameState.current_zone)
	hud.open_npc_dialog(npc)


func _load_zone(zone_id: String, spawn_pos: Vector3) -> void:
	hud.close_npc_dialog()
	GameState.current_zone = zone_id

	# Clear old dynamic entities, keeping the player and their companion.
	for c in entities_root.get_children():
		if c != player and c != active_pet:
			c.queue_free()

	var built := ZoneBuilder.build_zone(zone_id, world_root)
	player.set_grid(built["grid"])
	player.global_position = spawn_pos
	camera_rig.global_position = spawn_pos + Vector3(0, 1.1, 0)

	for p in built["portals"]:
		p.add_to_group("portals")

	for nd in built["npcs"]:
		var npc := NPCEntity.new()
		npc.setup(nd)
		npc.add_to_group("npcs")
		entities_root.add_child(npc)

	for sd in built["spawns"]:
		var mob := MonsterEntity.new()
		mob.setup(str(sd["id"]), sd["pos"])
		mob.add_to_group("monsters")
		entities_root.add_child(mob)

	var zinfo: Dictionary = GameData.ZONES.get(zone_id, {})
	if camera_rig != null:
		camera_rig.pitch_deg = -11.0 if (zone_id == "town" or zone_id == "manila") else -19.0
	AudioManager.play_bgm(str(zinfo.get("bgm", "bgm_town")))
	_sync_active_pet()
	GameState.emit_signal("stats_changed")
	GameState.emit_signal("log_message", "Entered %s — %s" % [str(zinfo.get("name", zone_id)), str(zinfo.get("subtitle", ""))], Color(0.65, 0.92, 1.0))


func _sync_active_pet() -> void:
	if entities_root == null or player == null:
		return
	var pdata := GameState.get_active_pet()
	if pdata.is_empty():
		if active_pet != null and is_instance_valid(active_pet):
			active_pet.queue_free()
		active_pet = null
		return
	if active_pet != null and is_instance_valid(active_pet) and active_pet.pet_uid == int(pdata["uid"]):
		active_pet.refresh_label(pdata)
		if active_pet.position.distance_to(player.position) > 10.0:
			active_pet.position = player.position + Vector3(-1.7, 0.0, 1.1)
		return
	if active_pet != null and is_instance_valid(active_pet):
		active_pet.queue_free()
	active_pet = PetEntityScript.new()
	active_pet.setup(pdata, player)
	entities_root.add_child(active_pet)


func _process(delta: float) -> void:
	if _demo_mode:
		_tick_demo(delta)
	if _screenshot_path != "":
		_screenshot_frames -= 1
		if _screenshot_frames == 8 and GameState.current_zone == "meadow":
			# Trigger a live spell VFX in screenshot mode so we verify combat + lighting too!
			CombatVFX.spawn_shockwave(entities_root, Vector3(3.5, 0, -2.5), Color(1.0, 0.45, 0.18), 4.0)
			CombatVFX.spawn_bolt_rain(entities_root, Vector3(-3.5, 0, -4.0), Color(0.35, 0.85, 1.0), 4)
		if _screenshot_frames <= 0:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_screenshot_path)
			print("Saved screenshot: " + _screenshot_path)
			get_tree().quit()


func _tick_demo(delta: float) -> void:
	_demo_time += delta
	# Smooth cinematic 3D camera orbit (slight upward tilt in Singapore to frame Marina Bay Sands SkyPark!)
	camera_rig.yaw_deg = sin(_demo_time * 0.44) * 28.0
	camera_rig.pitch_deg = -13.5 if _demo_time < 6.2 else -19.0

	if _demo_stage == 0 and _demo_time >= 0.3:
		_demo_stage = 1
		GameState.execute_cheat("valkyrie; @god")
		GameState.change_job("paladin")
		player._move_to(Vector3(3.2, 0, 5.2))
	elif _demo_stage == 1 and _demo_time >= 3.2:
		_demo_stage = 2
		player._move_to(Vector3(1.0, 0, -6.5))
	elif _demo_stage == 2 and _demo_time >= 6.2:
		# Philippines: Intramuros — Manila Plaza with 3D Jeepneys!
		_demo_stage = 3
		GameState.change_job("assassin")
		_load_zone("manila", Vector3(0, 0, 7.5))
		player._move_to(Vector3(0, 0, -3.5))
	elif _demo_stage == 3 and _demo_time >= 8.6:
		_demo_stage = 4
		player.try_cast_skill("crimson_tempest")
	elif _demo_stage == 4 and _demo_time >= 10.4:
		_demo_stage = 5
		player.try_cast_skill("shadow_flurry")
	elif _demo_stage == 5 and _demo_time >= 12.4:
		# Frostpeak Glaciers vs Glacier Sovereign [BOSS]
		_demo_stage = 6
		GameState.change_job("paladin")
		_load_zone("glacier", Vector3(0, 0, -4.5))
	elif _demo_stage == 6 and _demo_time >= 13.8:
		_demo_stage = 7
		player.try_cast_skill("grand_judgement")
	elif _demo_stage == 7 and _demo_time >= 16.0:
		_demo_stage = 8
		player.try_cast_skill("holy_smite")
	elif _demo_stage == 8 and _demo_time >= 18.2:
		# Obsidian Caldera vs Inferno Overlord [BOSS]
		_demo_stage = 9
		GameState.change_job("berserker")
		_load_zone("volcano", Vector3(0, 0, -5.0))
	elif _demo_stage == 9 and _demo_time >= 19.6:
		_demo_stage = 10
		player.try_cast_skill("whirlwind_cleave")
	elif _demo_stage == 10 and _demo_time >= 21.4:
		_demo_stage = 11
		player.try_cast_skill("earthshaker")
	elif _demo_stage == 11 and _demo_time >= 23.2:
		_demo_stage = 12
		player.try_cast_skill("skull_cleave")
	elif _demo_time >= 25.2:
		get_tree().quit()
