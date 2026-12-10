extends SceneTree


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	var verify := args.size() == 3 and args[2] == "--verify"
	if (args.size() != 2 and not verify) or args[0] not in ["column", "jeepney", "boss"]:
		printerr("Usage: --script tools/camera_clarity_capture.gd -- <column|jeepney|boss> <output.png> [--verify]")
		quit(1)
		return

	seed(18)
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	if main.world_root == null:
		main._startup_menu.queue_free()
		main._start_game()
	var zone := "manila" if args[0] == "jeepney" else "crypt"
	var spawn: Vector3
	var pitch: float
	match args[0]:
		"column":
			spawn = Vector3(-9, 0, 1.0)
			pitch = -11.0
		"jeepney":
			spawn = Vector3(-6.2, 0, 0.0)
			pitch = -5.0
		"boss":
			spawn = Vector3(0, 0, -9.7)
			pitch = -24.0
	main._load_zone(zone, spawn)
	await process_frame
	main.hud.hide()
	main.player.set_physics_process(false)
	main.player.set_process(false)
	main.camera_rig.pitch_deg = pitch
	main.camera_rig.global_position = spawn + Vector3(0, 1.95, 0)

	for mob in get_nodes_in_group("monsters"):
		mob.set_process(false)

	var boss: Node3D
	if args[0] == "boss":
		var positions := [
			Vector3(-1.55, 0, -9.9), Vector3(1.4, 0, -10.2),
			Vector3(-1.25, 0, -11.5), Vector3(0.9, 0, -12.0),
			Vector3(-2.2, 0, -11.8), Vector3(2.15, 0, -12.2),
		]
		for mob in get_nodes_in_group("monsters"):
			if mob.monster_id == "dark_lord_mvp":
				boss = mob
			else:
				mob.position = positions.pop_front()
		boss.target_player = main.player
		boss.state = 2
		boss.boss_skill_cd = 0.0
		boss.hp = int(boss.max_hp * 0.6)
		boss._update_label()
		root.get_node("GameState").hp = 9999
		main.player.target_monster = boss
		boss._process(0.0)
		for mob in get_nodes_in_group("monsters"):
			mob.set_process(false)
		var vfx = load("res://scripts/vfx/CombatVFX.gd")
		vfx.spawn_bolt_rain(main.entities_root, spawn + Vector3(0.25, 0, 0.7), Color(0.45, 0.8, 1.0), 5)

	for i in range(15 if args[0] == "boss" else 30):
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(args[1])
	if result != OK:
		printerr("Could not save screenshot: ", error_string(result))
		quit(1)
		return
	if verify and not await _verify_clarity(main, args[0], boss):
		quit(1)
		return
	quit()


func _verify_clarity(main: Node, view: String, boss: Node3D) -> bool:
	if view == "boss":
		var labels := 0
		var monsters := get_nodes_in_group("monsters")
		for mob in monsters:
			if mob.hp_label.visible:
				labels += 1
		var effects := get_nodes_in_group("combat_clarity_vfx")
		if labels < 1 or labels > 6 or labels >= monsters.size() or not boss.hp_label.visible or effects.is_empty():
			printerr("Expected fewer labels with the focused boss retained, and live clarity VFX.")
			return false
		var masks: PackedVector4Array = effects[0].material_override.get_shader_parameter("actor_masks")
		if masks[0].z <= 0.0 or masks[1].z <= 0.0:
			printerr("Expected VFX masks for the player and nearby monsters.")
			return false
		var masked_prism := false
		for effect in effects:
			if effect is CPUParticles3D and effect.mesh is PrismMesh:
				masked_prism = true
		var unmasked_front := false
		for effect in main.entities_root.get_children():
			if effect is MeshInstance3D and effect.material_override is ShaderMaterial:
				if effect.material_override.shader.resource_path == "res://shaders/spell_front.gdshader":
					unmasked_front = not effect.is_in_group("combat_clarity_vfx")
					break
		if not masked_prism or not unmasked_front:
			printerr("Expected masked prism bursts and an unmasked ground spell front.")
			return false
		print("PASS merged VFX: prism bursts are masked and the ground spell front is unmasked.")
		print("PASS boss: focused label retained, clustered labels suppressed, combat masks active.")
		return _verify_priority_fallback(main, monsters, boss)

	var prop_position := Vector3(-9, 0, 6) if view == "column" else Vector3(-6.2, 0, 5.0)
	var faded: Array[MeshInstance3D] = []
	for prop in main.world_root.get_children():
		if prop is Node3D and prop.position.is_equal_approx(prop_position):
			for mesh in prop.find_children("*", "MeshInstance3D", true, false):
				if mesh.transparency > 0.9:
					faded.append(mesh)
	if faded.is_empty():
		printerr("Expected the foreground ", view, " to be faded.")
		return false
	main.camera_rig.yaw_deg += 180.0
	for i in range(30):
		await process_frame
	for mesh in faded:
		if mesh.transparency > 0.0:
			printerr("Expected ", view, " opacity to restore after orbiting away.")
			return false
	print("PASS ", view, ": fades when blocking the view and restores after orbiting away.")
	return true


func _verify_priority_fallback(main: Node, monsters: Array[Node], boss: Node3D) -> bool:
	var selected: Node3D = monsters[0] if monsters[0] != boss else monsters[1]
	var camera: Camera3D = main.camera_rig.camera
	var clarity = main.camera_rig._clarity
	var viewport_rect := root.get_visible_rect()
	var anchor_height: float = boss.hp_label_height
	var depth := -camera.to_local(boss.global_position + Vector3.UP * anchor_height).z
	var edge_world := camera.project_position(Vector2(8.0, 100.0), depth)
	boss.global_position = edge_world - Vector3.UP * anchor_height
	selected.global_position = edge_world - Vector3.UP * selected.hp_label_height
	var candidates: Array[Dictionary] = [
		{"mob": selected, "priority": 0, "body": clarity._body_rect(camera, selected.global_position, 1.9, 0.65)},
		{"mob": boss, "priority": 1, "body": clarity._body_rect(camera, boss.global_position, 4.1, 1.15)},
	]
	var occupied: Array[Rect2] = [viewport_rect]
	clarity._layout_labels(camera, candidates, occupied, viewport_rect, null)
	var boss_rect: Rect2 = clarity._label_rect(camera, boss.hp_label, boss.hp_label.global_position)
	var target_rect: Rect2 = clarity._label_rect(camera, selected.hp_label, selected.hp_label.global_position)
	if not selected.hp_label.visible or not boss.hp_label.visible or not viewport_rect.grow(0.1).encloses(boss_rect) or boss_rect.intersects(target_rect):
		printerr("Expected both crowded priority labels to remain visible and stack at the viewport edge.")
		return false
	print("PASS priority labels: selected target and boss stay visible and stack at the viewport edge.")
	boss.global_position = camera.project_position(Vector2(-640.0, 100.0), depth) - Vector3.UP * anchor_height
	candidates = [{"mob": boss, "priority": 1, "body": Rect2()}]
	for mob in monsters:
		if mob == boss:
			continue
		var slot := Vector2(640.0, 65.0 + 95.0 * candidates.size())
		mob.global_position = camera.project_position(slot, depth) - Vector3.UP * mob.hp_label_height
		candidates.append({"mob": mob, "priority": 2, "distance": candidates.size()})
		if candidates.size() == 7:
			break
	occupied.clear()
	clarity._layout_labels(camera, candidates, occupied, viewport_rect, null)
	if occupied.size() != 6:
		printerr("Expected an offscreen boss not to consume any of the six visible label slots.")
		return false
	print("PASS label cap: offscreen boss does not displace any on-screen labels.")
	var anchor := camera.project_position(Vector2(640.0, 310.0), depth + 9.0)
	selected.global_position = anchor - Vector3.UP * selected.hp_label_height
	var default_rect: Rect2 = clarity._label_rect(camera, selected.hp_label, anchor)
	var obstacle := Rect2(default_rect.end - Vector2(36.0, 18.0), Vector2(36.0, 100.0))
	occupied.assign([obstacle])
	candidates = [{"mob": selected, "priority": 2}]
	clarity._layout_labels(camera, candidates, occupied, viewport_rect, null)
	var placed_rect: Rect2 = clarity._label_rect(camera, selected.hp_label, selected.hp_label.global_position)
	if not selected.hp_label.visible or placed_rect.intersects(obstacle):
		printerr("Expected a separated monster's label to move past a partial screen-space overlap.")
		return false
	if not selected.hp_label.no_depth_test or not boss.hp_label.no_depth_test:
		printerr("Expected world geometry not to depth-clip either monster HP label.")
		return false
	print("PASS separated HP labels: clear a partial overlap and render without depth clipping.")
	return true
