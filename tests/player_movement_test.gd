extends Node3D

var _failures := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if FileAccess.file_exists(GameState.SETTINGS_PATH):
		push_error("Run this test with an isolated user-data directory.")
		get_tree().quit(1)
		return

	var player := PlayerController.new()
	add_child(player)
	player.set_process(false)

	var camera := IsometricCamera.new()
	add_child(camera)
	camera.set_process(false)
	camera.camera.position = Vector3(0, 8, 10)
	camera.camera.look_at(Vector3.ZERO)
	player.camera_rig = camera

	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-6, -6, 13, 13)
	grid.update()
	player.set_grid(grid)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.camera.unproject_position(Vector3(0, 0, -3))
	player._unhandled_input(click)
	_check(player.path.size() > 1 and player.click_marker.visible, "mapped left click sets a destination")
	player._process(0.1)
	player._process(0.1)
	_check(player.position.z < 0.0, "click-to-move follows the path")

	camera.camera.rotation_degrees = Vector3(0, 90, 0)
	var forward := InputEventKey.new()
	forward.physical_keycode = KEY_W
	forward.pressed = true
	_check(forward.is_action_pressed("move_forward"), "physical W maps to forward movement")
	Input.action_press("move_forward")
	var before := player.position
	player._process(0.1)
	_check(player.path.is_empty() and not player.click_marker.visible, "direct movement cancels the click path and marker")
	_check(player.position.x < before.x and is_equal_approx(player.position.z, before.z), "forward follows camera yaw")

	var input_field := LineEdit.new()
	add_child(input_field)
	input_field.grab_focus()
	before = player.position
	player._process(0.1)
	var roll := InputEventKey.new()
	roll.physical_keycode = KEY_SPACE
	roll.pressed = true
	player._unhandled_input(roll)
	_check(player.position == before and player._evade_remaining == 0.0, "typing blocks walking and rolls")
	input_field.release_focus()

	player.position = Vector3.ZERO
	grid.set_point_solid(Vector2i(-1, 0))
	player._unhandled_input(roll)
	Input.action_release("move_forward")
	_check(camera.shake_amount > 0.0, "rolling requests camera shake")
	_check(player.sprite.anim_player.current_animation == "Dodge_Forward", "rolling plays the loaded character's dodge clip")
	var hp_before := GameState.hp
	player.receive_damage(8, self)
	_check(GameState.hp == hp_before, "damage during i-frames leaves HP unchanged")
	_check(Engine.time_scale < 1.0, "evading incoming damage triggers hit-stop")
	await get_tree().create_timer(0.07, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "hit-stop restores normal time")
	player._process(0.28)
	_check(player.position.x < 0 and player.position.x > -0.5, "large roll steps stop at solid cells")
	_check(player._evade_remaining > 0.0, "roll outlasts its invulnerability window")
	seed(1)
	for i in range(12):
		player.receive_damage(1, self)
	_check(GameState.hp < hp_before, "damage applies after the i-frames end")

	player._process(0.1)
	player._unhandled_input(roll)
	_check(player._evade_remaining == 0.0, "the roll cannot restart during its cooldown")
	player._process(0.6)
	GameState.set_camera_shake_enabled(false)
	camera._process(0.016)
	player._unhandled_input(roll)
	_check(player._evade_remaining > 0.0 and camera.shake_amount == 0.0, "rolling works with camera shake disabled")
	var settings := ConfigFile.new()
	_check(settings.load(GameState.SETTINGS_PATH) == OK and settings.get_value("accessibility", "camera_shake", true) == false, "camera shake preference is saved")
	DirAccess.remove_absolute(GameState.SETTINGS_PATH)

	player.position = Vector3(-1, 0, 0)
	player._move_direct(Vector3(1, 0, 0))
	_check(player.position.is_zero_approx(), "direct movement can escape a solid cell after combat pursuit")

	if _failures == 0:
		print("Player movement and evade regression checks passed")
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)
