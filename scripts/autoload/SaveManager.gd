extends Node

const SAVE_PATH := "user://character.json"
const TEMP_PATH := SAVE_PATH + ".tmp"
const SAVE_VERSION := 1
const AUTOSAVE_INTERVAL := 30.0

var _autosave: Timer


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_autosave = Timer.new()
	add_child(_autosave)
	_autosave.timeout.connect(save_game)


func start_autosave() -> void:
	_autosave.start(AUTOSAVE_INTERVAL)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()


func save_game() -> bool:
	if _autosave.is_stopped():
		return false
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return _save_failed(FileAccess.get_open_error())
	var written := file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"character": GameState.make_save_data(),
	}, "\t", true, true))
	file.flush()
	var result := file.get_error()
	file.close()
	if not written or result != OK:
		return _save_failed(result if result != OK else ERR_FILE_CANT_WRITE)
	if _read_save_file(TEMP_PATH).is_empty():
		DirAccess.remove_absolute(TEMP_PATH)
		return _save_failed(ERR_FILE_CORRUPT)
	result = DirAccess.rename_absolute(TEMP_PATH, SAVE_PATH)
	if result != OK:
		return _save_failed(result)
	return true


func _save_failed(error: Error) -> bool:
	push_warning("Could not save character: " + error_string(error))
	GameState.log_message.emit("Could not autosave your character.", Color(1.0, 0.55, 0.45))
	return false


func read_save() -> Dictionary:
	return _read_save_file(SAVE_PATH)


func _read_save_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data := _migrate(json.data)
	return data if _validate_character(data) else {}


func _migrate(envelope: Dictionary) -> Dictionary:
	var data: Variant = envelope.get("character")
	if not data is Dictionary:
		return {}
	var version: Variant = envelope.get("version")
	if _number(version) and version == SAVE_VERSION:
		return data
	return {}


func _known_id(value: Variant, catalog: Dictionary) -> bool:
	return value is String and catalog.has(value)


func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)


func _normalize_int(data: Dictionary, key: String, minimum: int = 0) -> bool:
	var value: Variant = data.get(key)
	if not _number(value) or value < minimum or absf(value) > 9007199254740991.0 or floor(value) != value:
		return false
	data[key] = int(value)
	return true


func _validate_character(data: Dictionary) -> bool:
	if not data.get("player_name") is String or not data.get("outfit_color_name") is String:
		return false
	if not _known_id(data.get("job_id"), GameData.CLASSES):
		return false
	if not _known_id(data.get("current_zone"), GameData.ZONES) or not _known_id(data.get("save_zone"), GameData.ZONES):
		return false
	for field in ["base_lv", "job_lv", "_next_pet_uid"]:
		if not _normalize_int(data, field, 1):
			return false
	if data["base_lv"] > 99 or data["job_lv"] > 50:
		return false
	for field in ["base_exp", "job_exp", "stat_points", "skill_points", "hp", "sp"]:
		if not _normalize_int(data, field):
			return false
	if not _normalize_int(data, "zeny", -9007199254740991) or not _normalize_int(data, "active_pet_uid", -1):
		return false
	var stats: Variant = data.get("stats")
	var skills: Variant = data.get("learned_skills")
	if not stats is Dictionary or not skills is Dictionary:
		return false
	for stat in ["str", "agi", "vit", "int", "dex", "luk"]:
		if not _normalize_int(stats, stat, 1):
			return false
	for skill in skills:
		if not _known_id(skill, GameData.SKILLS) or not _normalize_int(skills, skill, 1):
			return false
	var hotbar: Variant = data.get("hotbar")
	if not hotbar is Array or hotbar.size() != 6:
		return false
	for id in hotbar:
		if id != "" and not _known_id(id, GameData.SKILLS) and not _known_id(id, GameData.ITEMS):
			return false
	if not _validate_items(data) or not _validate_pets(data) or not _validate_quests(data) or not _validate_atlas(data):
		return false
	for field in ["outfit_color", "zone_spawn"]:
		var values: Variant = data.get(field)
		if not values is Array or values.size() != (4 if field == "outfit_color" else 3):
			return false
		for value in values:
			if not _number(value) or absf(value) > 10000.0:
				return false
	return true


func _validate_atlas(data: Dictionary) -> bool:
	var visited: Variant = data.get("visited_zones", {"town": true, data["current_zone"]: true})
	var discovered: Variant = data.get("discovered_landmarks", {})
	if not visited is Dictionary or not discovered is Dictionary:
		return false
	if not visited.has("town") or not visited.has(data["current_zone"]):
		return false
	for zone_id in visited:
		if not _known_id(zone_id, GameData.ZONES) or not visited[zone_id] is bool or not visited[zone_id]:
			return false
	for landmark_id in discovered:
		if not _known_id(landmark_id, GameData.LANDMARKS) or not discovered[landmark_id] is bool or not discovered[landmark_id]:
			return false
		if not visited.has(GameData.LANDMARKS[landmark_id]["zone"]):
			return false
	data["visited_zones"] = visited
	data["discovered_landmarks"] = discovered
	return true


func _validate_quests(data: Dictionary) -> bool:
	var quests: Variant = data.get("quest_progress", {})
	if not quests is Dictionary:
		return false
	for quest_id in quests:
		if not _known_id(quest_id, GameData.QUESTS):
			return false
		var progress: Variant = quests[quest_id]
		if not progress is Dictionary or not progress.get("claimed") is bool:
			return false
		if not _normalize_int(progress, "step") or not _normalize_int(progress, "count"):
			return false
		var objectives: Array = GameData.QUESTS[quest_id]["objectives"]
		var step: int = progress["step"]
		if step > objectives.size() or (progress["claimed"] and step < objectives.size()):
			return false
		var count_limit: int = objectives[step]["count"] if step < objectives.size() else 1
		if progress["count"] >= count_limit:
			return false
		var choices: Dictionary = GameData.QUESTS[quest_id].get("choices", {})
		if progress["claimed"] and not choices.is_empty():
			if not _known_id(progress.get("choice"), choices):
				return false
		elif progress.has("choice"):
			return false
	data["quest_progress"] = quests
	return true


func _validate_items(data: Dictionary) -> bool:
	var equipment: Variant = data.get("equipment")
	if not equipment is Dictionary or equipment.size() != 4:
		return false
	for slot in ["weapon", "armor", "shield", "headgear"]:
		if not equipment.has(slot):
			return false
		var item: Variant = equipment[slot]
		if item != null and (not _validate_item(item) or GameData.ITEMS[item["id"]].get("slot") != slot):
			return false
	for field in ["inventory", "kafra_storage"]:
		var items: Variant = data.get(field)
		if not items is Array:
			return false
		for item in items:
			if not _validate_item(item) or not _normalize_int(item, "qty", 1):
				return false
	return true


func _validate_item(item: Variant) -> bool:
	if not item is Dictionary or not _known_id(item.get("id"), GameData.ITEMS):
		return false
	if not _normalize_int(item, "refine") or not item.get("cards") is Array:
		return false
	for card in item["cards"]:
		if not _known_id(card, GameData.ITEMS):
			return false
	return true


func _validate_pets(data: Dictionary) -> bool:
	var pets: Variant = data.get("tamed_pets")
	if not pets is Array:
		return false
	var seen := {}
	for pet in pets:
		if not pet is Dictionary or not _known_id(pet.get("monster_id"), GameData.MONSTERS):
			return false
		if not pet.get("nickname") is String or not _normalize_int(pet, "uid", 1):
			return false
		if not _normalize_int(pet, "lv", 1) or not _normalize_int(pet, "bond"):
			return false
		var uid: int = pet["uid"]
		if seen.has(uid) or uid >= data["_next_pet_uid"]:
			return false
		seen[uid] = true
	return data["active_pet_uid"] == -1 or seen.has(data["active_pet_uid"])
