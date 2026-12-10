extends Node

var _failures := 0


func _ready() -> void:
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		push_error("Run this test with an isolated user-data directory.")
		get_tree().quit(1)
		return

	_check(SaveManager.read_save().is_empty(), "no Continue without a save")
	_check(not SaveManager.save_game(), "no autosave before starting a character")

	GameState.player_name = "Save Test"
	GameState.job_id = "paladin"
	GameState.base_lv = 8
	GameState.job_lv = 4
	GameState.base_exp = 320
	GameState.job_exp = 100
	GameState.learned_skills["holy_smite"] = 2
	GameState.hotbar[0] = "holy_smite"
	GameState.zeny = 4217
	GameState.hp -= 15
	GameState.add_item("red_potion", 7)
	GameState.kafra_storage.append({"id": "oridecon", "qty": 2, "refine": 0, "cards": []})
	GameState.equipment["weapon"] = {"id": "sunblade", "refine": 3, "cards": ["card_poring"]}
	var pet := GameState.add_tamed_pet("lunatic")
	GameState.active_pet_uid = pet["uid"]
	pet["bond"] = 60
	GameState.set_outfit_color(Color(0.2, 0.7, 0.3), "Test Dye")
	_check(GameState.accept_quest("aurelia_road", "kafra", "town"), "can start the starter quest")
	GameState.record_monster_death("poring", "meadow")
	GameState.current_zone = "manila"
	GameState.zone_spawn = Vector3(0, 0, 12)

	var expected := GameState.make_save_data()
	SaveManager.start_autosave()
	Engine.time_scale = 100.0
	await get_tree().create_timer(SaveManager.AUTOSAVE_INTERVAL + 1.0).timeout
	Engine.time_scale = 1.0

	var saved := SaveManager.read_save()
	_check(saved == expected, "periodic autosave round-trips the entire character")
	if not saved.is_empty():
		GameState.reset_new_game()
		_check(GameState.current_zone == "town" and GameState.tamed_pets.is_empty(), "New Game resets zone and pets")
		_check(GameState.outfit_color == Color.WHITE, "New Game resets outfit")
		_check(GameState.quest_progress.is_empty(), "New Game resets quest progress")
		GameState.restore_save_data(saved)
		_check(GameState.make_save_data() == expected, "loading restores GameState without starter rewards")
		_check(GameState.add_tamed_pet("poring")["uid"] == int(pet["uid"]) + 1, "pet UIDs survive loading")

	GameState.job_id = "invalid_job"
	_check(not SaveManager.save_game(), "invalid snapshots are rejected before replacing the save")
	_check(SaveManager.read_save() == expected, "the previous save survives a rejected write")
	_check(not FileAccess.file_exists(SaveManager.TEMP_PATH), "rejected temporary saves are deleted")

	var pre_quest_save := expected.duplicate(true)
	pre_quest_save.erase("quest_progress")
	_write_fixture(JSON.stringify({"version": SaveManager.SAVE_VERSION, "character": pre_quest_save}))
	_check(SaveManager.read_save().get("quest_progress") == {}, "pre-quest saves start without quest progress")

	_check_quest_outcomes(expected)

	_write_fixture("{ not JSON")
	_check(SaveManager.read_save().is_empty(), "malformed JSON is unavailable")
	_write_fixture(JSON.stringify({"version": SaveManager.SAVE_VERSION + 1, "character": expected}))
	_check(SaveManager.read_save().is_empty(), "unknown save versions are unavailable")
	expected["inventory"] = [{"id": "red_potion", "qty": null}]
	_write_fixture(JSON.stringify({"version": SaveManager.SAVE_VERSION, "character": expected}))
	_check(SaveManager.read_save().is_empty(), "malformed nested records are unavailable")
	DirAccess.remove_absolute(SaveManager.SAVE_PATH)

	if _failures == 0:
		print("Save manager regression checks passed")
	get_tree().quit(0 if _failures == 0 else 1)


func _check_quest_outcomes(snapshot: Dictionary) -> void:
	var data := snapshot.duplicate(true)
	data["quest_progress"]["aurelia_road"] = {"step": 2, "count": 0, "claimed": true}
	var chapter := {"step": 3, "count": 0, "claimed": true}
	data["quest_progress"]["intramuros_lanterns"] = chapter
	for choice_id in ["watch", "clinic"]:
		chapter["choice"] = choice_id
		_write_fixture(JSON.stringify({"version": SaveManager.SAVE_VERSION, "character": data}))
		var loaded := SaveManager.read_save()
		_check(loaded.get("quest_progress") == data["quest_progress"], "%s outcome survives save validation" % choice_id)
		if not loaded.is_empty():
			GameState.restore_save_data(loaded)
			_check(not GameState.quest_outcome("intramuros_lanterns").is_empty(), "loaded chapter outcome is available")
			_check(not GameState.turn_in_quest("intramuros_lanterns", "kafra", "manila", choice_id), "loaded chapter cannot pay out again")
	chapter["choice"] = "unknown"
	_write_fixture(JSON.stringify({"version": SaveManager.SAVE_VERSION, "character": data}))
	_check(SaveManager.read_save().is_empty(), "unknown quest outcome is unavailable")
	chapter.erase("choice")
	_write_fixture(JSON.stringify({"version": SaveManager.SAVE_VERSION, "character": data}))
	_check(SaveManager.read_save().is_empty(), "completed branching quest needs an outcome")


func _write_fixture(contents: String) -> void:
	var file := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	_check(file != null, "can write test fixture")
	if file != null:
		file.store_string(contents)
		file.close()


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)
