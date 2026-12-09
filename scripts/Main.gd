extends Node3D

var world_root: Node3D
var entities_root: Node3D
var player: PlayerController
var camera_rig: IsometricCamera
var hud: MainHUD

var _screenshot_path: String = ""
var _screenshot_frames: int = 0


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

	player.npc_interacted.connect(hud.open_npc_dialog)
	GameState.zone_change_requested.connect(_load_zone)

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
		elif arg.begins_with("--screenshot="):
			_screenshot_path = arg.trim_prefix("--screenshot=")
			_screenshot_frames = 18

	_load_zone(start_zone, start_spawn)


func _load_zone(zone_id: String, spawn_pos: Vector3) -> void:
	GameState.current_zone = zone_id

	# Clear old dynamic entities (keep player)
	for c in entities_root.get_children():
		if c != player:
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
	AudioManager.play_bgm(str(zinfo.get("bgm", "bgm_town")))
	GameState.emit_signal("stats_changed")
	GameState.emit_signal("log_message", "Entered %s — %s" % [str(zinfo.get("name", zone_id)), str(zinfo.get("subtitle", ""))], Color(0.65, 0.92, 1.0))


func _process(_delta: float) -> void:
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
