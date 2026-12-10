extends Node

signal stats_changed
signal inventory_changed
signal log_message(text: String, color: Color)
signal zone_change_requested(zone_id: String, spawn_pos: Vector3)
signal level_up_occurred(is_job: bool, new_lv: int)
signal job_changed(new_job: String)
signal mvp_defeated(boss_name: String)
signal pets_changed
signal outfit_changed
signal quests_changed
signal landmark_discovered(landmark_id: String)

enum QuestStatus { AVAILABLE, ACTIVE, READY, COMPLETE }

var player_name: String = "Valkyrie"
var job_id: String = "novice"
var base_lv: int = 1
var job_lv: int = 1
var base_exp: int = 0
var job_exp: int = 0
var stat_points: int = 12
var skill_points: int = 2
var zeny: int = 650

var stats := {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5}
var learned_skills := {"first_aid": 1}

var hp: int = 120
var sp: int = 50

# Temporary buffs
var buff_endure: float = 0.0
var buff_conc: float = 0.0
var _job_buffs: Dictionary = {}

# Equipment slots: { "id": String, "refine": int, "cards": Array[String] } or null
var equipment := {
	"weapon": {"id": "main_gauche", "refine": 0, "cards": []},
	"armor": {"id": "cotton_shirt", "refine": 0, "cards": []},
	"shield": null,
	"headgear": {"id": "winged_circlet", "refine": 0, "cards": []},
}

# Inventory: Array of { "id": String, "qty": int, "refine": int, "cards": Array }
var inventory: Array = []
var kafra_storage: Array = []
var hotbar: Array[String] = ["first_aid", "red_potion", "blue_potion", "", "", ""]

const START_SPAWN := Vector3(0, 0, 7.5)
var current_zone: String = "town"
var zone_spawn: Vector3 = START_SPAWN
var save_zone: String = "town"
var quest_progress: Dictionary = {}
var visited_zones: Dictionary = {}
var discovered_landmarks: Dictionary = {}

# Monster Taming & Companion Pets
# Each pet: { "uid": int, "monster_id": String, "nickname": String, "lv": int, "bond": int }
var tamed_pets: Array = []
var active_pet_uid: int = -1
var _next_pet_uid: int = 1

# Player Clothes Color customization
var outfit_color: Color = Color.WHITE
var outfit_color_name: String = "Default"
const OUTFIT_COLORS := [
	{"name": "Default", "color": Color(1.0, 1.0, 1.0)},
	{"name": "Royal Crimson", "color": Color(1.0, 0.42, 0.44)},
	{"name": "Sapphire Blue", "color": Color(0.45, 0.72, 1.0)},
	{"name": "Emerald Forest", "color": Color(0.46, 0.96, 0.62)},
	{"name": "Imperial Gold", "color": Color(1.0, 0.88, 0.42)},
	{"name": "Amethyst Violet", "color": Color(0.84, 0.56, 1.0)},
	{"name": "Sakura Rose", "color": Color(1.0, 0.70, 0.88)},
	{"name": "Obsidian Shadow", "color": Color(0.42, 0.44, 0.52)},
	{"name": "Pure Ivory", "color": Color(1.0, 0.98, 0.92)},
	{"name": "Sunset Amber", "color": Color(1.0, 0.68, 0.36)},
]


func set_outfit_color(col: Color, label: String = "Custom") -> void:
	outfit_color = col
	outfit_color_name = label
	emit_signal("outfit_changed")
	emit_signal("log_message", "Clothes color changed to %s!" % label, Color(0.95, 0.90, 1.0))

# Cheat / GM system
var god_mode: bool = false
var custom_cheats: Dictionary = {}
const CUSTOM_CHEATS_PATH := "user://custom_cheats.json"


func _ready() -> void:
	_load_custom_cheats()
	reset_new_game()


func reset_new_game() -> void:
	player_name = "Valkyrie"
	job_id = "novice"
	base_lv = 1
	job_lv = 1
	base_exp = 0
	job_exp = 0
	stat_points = 12
	skill_points = 3
	zeny = 750
	quest_progress.clear()
	visited_zones = {"town": true}
	discovered_landmarks.clear()
	stats = {"str": 6, "agi": 6, "vit": 5, "int": 5, "dex": 6, "luk": 4}
	learned_skills = {"first_aid": 1}
	equipment = {
		"weapon": {"id": "main_gauche", "refine": 0, "cards": []},
		"armor": {"id": "cotton_shirt", "refine": 0, "cards": []},
		"shield": null,
		"headgear": {"id": "winged_circlet", "refine": 0, "cards": []},
	}
	inventory = [
		{"id": "red_potion", "qty": 10, "refine": 0, "cards": []},
		{"id": "blue_potion", "qty": 6, "refine": 0, "cards": []},
		{"id": "taming_collar", "qty": 5, "refine": 0, "cards": []},
		{"id": "golden_taming_orb", "qty": 2, "refine": 0, "cards": []},
		{"id": "pet_treat", "qty": 6, "refine": 0, "cards": []},
		{"id": "oridecon", "qty": 2, "refine": 0, "cards": []},
		{"id": "card_poring", "qty": 1, "refine": 0, "cards": []},
	]
	tamed_pets = []
	active_pet_uid = -1
	_next_pet_uid = 1
	kafra_storage = []
	hotbar = ["first_aid", "red_potion", "blue_potion", "", "", ""]
	current_zone = "town"
	zone_spawn = START_SPAWN
	save_zone = "town"
	outfit_color = Color.WHITE
	outfit_color_name = "Default"
	buff_endure = 0.0
	buff_conc = 0.0
	_job_buffs.clear()
	god_mode = false
	hp = get_max_hp()
	sp = get_max_sp()
	emit_signal("stats_changed")
	emit_signal("inventory_changed")
	emit_signal("quests_changed")


func request_atlas_travel(zone_id: String) -> bool:
	if zone_id == current_zone or not visited_zones.has(zone_id) or not GameData.ZONES.has(zone_id):
		return false
	zone_change_requested.emit(zone_id, GameData.ZONES[zone_id]["atlas_spawn"])
	return true


func discover_landmark(landmark_id: String) -> bool:
	var landmark: Dictionary = GameData.LANDMARKS.get(landmark_id, {})
	if landmark.get("zone") != current_zone or discovered_landmarks.has(landmark_id):
		return false
	discovered_landmarks[landmark_id] = true
	landmark_discovered.emit(landmark_id)
	return true


func quest_status(quest_id: String) -> QuestStatus:
	if not quest_progress.has(quest_id):
		return QuestStatus.AVAILABLE
	var progress: Dictionary = quest_progress[quest_id]
	if progress["claimed"]:
		return QuestStatus.COMPLETE
	if int(progress["step"]) >= GameData.QUESTS[quest_id]["objectives"].size():
		return QuestStatus.READY
	return QuestStatus.ACTIVE


func quest_for_npc(npc_id: String, zone_id: String) -> String:
	for quest_id in GameData.QUESTS:
		var quest: Dictionary = GameData.QUESTS[quest_id]
		if quest["giver"] == npc_id and quest["giver_zone"] == zone_id:
			var required_quest: String = quest.get("requires", "")
			if required_quest.is_empty() or quest_status(required_quest) == QuestStatus.COMPLETE:
				return quest_id
	return ""


func accept_quest(quest_id: String, npc_id: String, zone_id: String) -> bool:
	if quest_id.is_empty() or quest_for_npc(npc_id, zone_id) != quest_id or quest_status(quest_id) != QuestStatus.AVAILABLE:
		return false
	quest_progress[quest_id] = {"step": 0, "count": 0, "claimed": false}
	emit_signal("quests_changed")
	emit_signal("log_message", "Quest accepted: %s" % GameData.QUESTS[quest_id]["title"], Color(1.0, 0.88, 0.48))
	return true


func record_npc_talk(npc_id: String, zone_id: String) -> void:
	_record_quest_event("talk", npc_id, zone_id)


func record_monster_death(monster_id: String, zone_id: String) -> void:
	_record_quest_event("kill", monster_id, zone_id)


func _record_quest_event(event: String, target: String, zone_id: String) -> void:
	var changed := false
	for quest_id in quest_progress:
		if quest_status(quest_id) != QuestStatus.ACTIVE:
			continue
		var progress: Dictionary = quest_progress[quest_id]
		var objective: Dictionary = GameData.QUESTS[quest_id]["objectives"][int(progress["step"])]
		if objective["event"] != event or objective["target"] != target or objective["zone"] != zone_id:
			continue
		progress["count"] = int(progress["count"]) + 1
		if int(progress["count"]) >= int(objective["count"]):
			progress["step"] = int(progress["step"]) + 1
			progress["count"] = 0
		changed = true
	if changed:
		emit_signal("quests_changed")


func turn_in_quest(quest_id: String, npc_id: String, zone_id: String, choice_id: String = "") -> bool:
	if quest_id.is_empty() or quest_for_npc(npc_id, zone_id) != quest_id or quest_status(quest_id) != QuestStatus.READY:
		return false
	var quest: Dictionary = GameData.QUESTS[quest_id]
	var choices: Dictionary = quest.get("choices", {})
	if (choices.is_empty() and not choice_id.is_empty()) or (not choices.is_empty() and not choices.has(choice_id)):
		return false
	var progress: Dictionary = quest_progress[quest_id]
	if not choice_id.is_empty():
		progress["choice"] = choice_id
	progress["claimed"] = true
	var reward := _quest_reward(quest_id, choice_id)
	zeny += int(reward.get("crowns", 0))
	add_exp(int(reward["base_exp"]), int(reward["job_exp"]))
	var items: Dictionary = reward.get("items", {})
	for item_id in items:
		add_item(item_id, int(items[item_id]))
	emit_signal("quests_changed")
	emit_signal("log_message", "Quest complete: %s" % quest["title"], Color(1.0, 0.88, 0.48))
	emit_signal("log_message", "Quest reward: %s" % quest_reward_text(quest_id, choice_id), Color(0.75, 0.96, 0.72))
	return true


func quest_outcome(quest_id: String) -> Dictionary:
	var progress: Dictionary = quest_progress.get(quest_id, {})
	var choices: Dictionary = GameData.QUESTS[quest_id].get("choices", {})
	return choices.get(progress.get("choice", ""), {})


func _quest_reward(quest_id: String, choice_id: String) -> Dictionary:
	var quest: Dictionary = GameData.QUESTS[quest_id]
	if choice_id.is_empty():
		return quest["reward"]
	return quest["choices"][choice_id]["reward"]


func quest_reward_text(quest_id: String, choice_id: String = "") -> String:
	var reward := _quest_reward(quest_id, choice_id)
	var parts := PackedStringArray()
	if reward.has("crowns"):
		parts.append("%d Crowns" % reward["crowns"])
	var items: Dictionary = reward.get("items", {})
	for item_id in items:
		parts.append("%d × %s" % [items[item_id], GameData.ITEMS[item_id]["name"]])
	parts.append("%d Base EXP" % reward["base_exp"])
	parts.append("%d Job EXP" % reward["job_exp"])
	return "  •  ".join(parts)


const SAVED_FIELDS := [
	"player_name", "job_id", "base_lv", "job_lv", "base_exp", "job_exp", "stat_points",
	"skill_points", "zeny", "hp", "sp", "stats", "learned_skills", "equipment", "inventory",
	"kafra_storage", "hotbar", "current_zone", "save_zone", "tamed_pets", "active_pet_uid",
	"_next_pet_uid", "outfit_color_name", "quest_progress",
	"visited_zones", "discovered_landmarks",
]


func make_save_data() -> Dictionary:
	var data := {}
	for field in SAVED_FIELDS:
		data[field] = get(field)
	data["outfit_color"] = [outfit_color.r, outfit_color.g, outfit_color.b, outfit_color.a]
	data["zone_spawn"] = [zone_spawn.x, zone_spawn.y, zone_spawn.z]
	return data.duplicate(true)


func restore_save_data(data: Dictionary) -> void:
	_job_buffs.clear()
	for field in SAVED_FIELDS:
		if field == "hotbar":
			hotbar.assign(data[field])
		else:
			set(field, data[field])
	var channels: Array = data["outfit_color"]
	outfit_color = Color(channels[0], channels[1], channels[2], channels[3])
	var spawn: Array = data["zone_spawn"]
	zone_spawn = Vector3(spawn[0], spawn[1], spawn[2])
	hp = clampi(hp, 1, get_max_hp())
	sp = clampi(sp, 0, get_max_sp())


func _process(delta: float) -> void:
	if buff_endure > 0.0:
		buff_endure = maxf(0.0, buff_endure - delta)
	if buff_conc > 0.0:
		buff_conc = maxf(0.0, buff_conc - delta)
	var expired := false
	for skill_id in _job_buffs.keys():
		var buff: Dictionary = _job_buffs[skill_id]
		buff["remaining"] -= delta
		if buff["remaining"] <= 0.0:
			_job_buffs.erase(skill_id)
			expired = true
	if expired:
		emit_signal("stats_changed")


func apply_job_buff(skill_id: String, skill_level: int) -> void:
	var skill: Dictionary = GameData.SKILLS[skill_id]
	var levels := clampi(skill_level, 1, int(skill["max_lv"])) - 1
	_job_buffs[skill_id] = {
		"remaining": float(skill["duration"]),
		"stat_bonus": float(skill.get("stat_bonus", 0.0)) + levels * float(skill.get("stat_per_lv", 0.0)),
		"def_bonus": int(skill.get("def_bonus", 0)) + levels * int(skill.get("def_per_lv", 0)),
		"atk_bonus": float(skill.get("atk_bonus", 0.0)) + levels * float(skill.get("atk_per_lv", 0.0)),
		"poise": bool(skill.get("poise", false)),
	}


func has_job_buff_poise() -> bool:
	for buff in _job_buffs.values():
		if buff["poise"]:
			return true
	return false


func get_total_stat(stat_name: String) -> int:
	var val: int = int(stats.get(stat_name, 1))
	var cls: Dictionary = GameData.CLASSES[job_id]
	var jbonus: Dictionary = cls.get("job_bonus", {})
	val += int(float(jbonus.get(stat_name, 0)) * minf(1.0, float(job_lv) / 15.0))
	for slot_name in equipment.keys():
		var eq = equipment[slot_name]
		if eq == null:
			continue
		var item: Dictionary = GameData.ITEMS.get(eq["id"], {})
		val += int(item.get(stat_name, 0)) + int(item.get("all_stats", 0))
		for cid in eq.get("cards", []):
			var citem: Dictionary = GameData.ITEMS.get(cid, {})
			val += int(citem.get(stat_name, 0)) + int(citem.get("all_stats", 0))
	if stat_name == "agi" or stat_name == "dex":
		var bonus := 0.0
		for buff in _job_buffs.values():
			bonus += float(buff["stat_bonus"])
		if buff_conc > 0.0:
			val = int(float(val) * 1.18)
		if bonus > 0.0:
			val += maxi(1, roundi(float(val) * bonus))
	return val


func get_max_hp() -> int:
	var cls: Dictionary = GameData.CLASSES[job_id]
	var vit := get_total_stat("vit")
	var base := (70.0 + float(base_lv) * 28.0 + float(base_lv * base_lv) * 0.45) * float(cls["hp_mult"])
	return int(base * (1.0 + float(vit) * 0.015))


func get_max_sp() -> int:
	var cls: Dictionary = GameData.CLASSES[job_id]
	var intel := get_total_stat("int")
	var bonus_sp := 0
	for eq in equipment.values():
		if eq == null:
			continue
		for cid in eq.get("cards", []):
			bonus_sp += int(GameData.ITEMS.get(cid, {}).get("max_sp", 0))
	var base := (30.0 + float(base_lv) * 7.5) * float(cls["sp_mult"])
	return int(base * (1.0 + float(intel) * 0.015)) + bonus_sp


func get_weapon_type() -> String:
	var w = equipment.get("weapon")
	if w == null:
		return "dagger"
	return str(GameData.ITEMS.get(w["id"], {}).get("wtype", "dagger"))


func get_atk() -> int:
	var wtype := get_weapon_type()
	var s := get_total_stat("str")
	var d := get_total_stat("dex")
	var l := get_total_stat("luk")
	var status_atk: int
	if wtype == "bow":
		status_atk = d + int(floor(pow(float(d) / 10.0, 2.0))) + int(s / 5) + int(l / 5)
	else:
		status_atk = s + int(floor(pow(float(s) / 10.0, 2.0))) + int(d / 5) + int(l / 5)

	var weapon_atk := 12
	var refine_atk := 0
	var card_atk := 0
	var w = equipment.get("weapon")
	if w != null:
		var item: Dictionary = GameData.ITEMS.get(w["id"], {})
		weapon_atk = int(item.get("atk", 15))
		var wlv := int(item.get("wlv", 1))
		refine_atk = int(w.get("refine", 0)) * (2 + wlv * 2)
		for cid in w.get("cards", []):
			card_atk += int(GameData.ITEMS.get(cid, {}).get("atk", 0))
	var atk := status_atk + weapon_atk + refine_atk + card_atk + get_pet_atk_bonus()
	var bonus := 0.0
	for buff in _job_buffs.values():
		bonus += float(buff["atk_bonus"])
	return atk + roundi(float(atk) * bonus)


func get_matk() -> int:
	var intel := get_total_stat("int")
	var matk := intel + int(floor(pow(float(intel) / 5.0, 2.0))) * 2
	var w = equipment.get("weapon")
	if w != null:
		var item: Dictionary = GameData.ITEMS.get(w["id"], {})
		matk += int(item.get("matk", 0)) + int(w.get("refine", 0)) * 5
	return matk


func get_hard_def() -> int:
	var total := 0
	for slot_name in ["armor", "shield", "headgear"]:
		var eq = equipment.get(slot_name)
		if eq != null:
			var item: Dictionary = GameData.ITEMS.get(eq["id"], {})
			total += int(item.get("def", 0)) + int(eq.get("refine", 0)) * 2
	if buff_endure > 0.0:
		total += 12
	for buff in _job_buffs.values():
		total += int(buff["def_bonus"])
	return mini(total, 85)


func get_soft_def() -> int:
	return int(float(get_total_stat("vit")) * 0.85)


func get_hit() -> int:
	var hit := base_lv + get_total_stat("dex") + 25
	for eq in equipment.values():
		if eq == null:
			continue
		for cid in eq.get("cards", []):
			hit += int(GameData.ITEMS.get(cid, {}).get("hit", 0))
	return hit


func get_flee() -> int:
	var flee := base_lv + get_total_stat("agi") + 10
	for eq in equipment.values():
		if eq == null:
			continue
		for cid in eq.get("cards", []):
			flee += int(GameData.ITEMS.get(cid, {}).get("flee", 0))
	return flee


func get_crit() -> float:
	var c := 4.0 + float(get_total_stat("luk")) * 0.5
	for eq in equipment.values():
		if eq == null:
			continue
		for cid in eq.get("cards", []):
			c += float(GameData.ITEMS.get(cid, {}).get("crit", 0))
	return clampf(c, 1.0, 80.0)


func get_aspd() -> float:
	var cls: Dictionary = GameData.CLASSES[job_id]
	var base: float = float(cls["base_aspd"])
	var agi := float(get_total_stat("agi"))
	var dex := float(get_total_stat("dex"))
	return clampf(base + (200.0 - base) * (agi * 0.0082 + dex * 0.0022), 140.0, 190.0)


func get_attack_interval() -> float:
	# RO Pre-Renewal: (200 - ASPD) / 50 seconds between hits
	return maxf(0.22, (200.0 - get_aspd()) / 42.0)


func get_card_multiplier_for(monster_data: Dictionary) -> float:
	# Pre-Renewal multiplicative stacking across Race x Element x Size categories
	var race_sum := 0.0
	var elem_sum := 0.0
	var size_sum := 0.0
	var m_race := str(monster_data.get("race", "Formless"))
	var m_elem := str(monster_data.get("element", "Neutral"))
	var m_size := str(monster_data.get("size", "Medium"))
	for eq in equipment.values():
		if eq == null:
			continue
		for cid in eq.get("cards", []):
			var citem: Dictionary = GameData.ITEMS.get(cid, {})
			if citem.has("race_bonus") and citem["race_bonus"].has(m_race):
				race_sum += float(citem["race_bonus"][m_race])
			if citem.has("elem_bonus") and citem["elem_bonus"].has(m_elem):
				elem_sum += float(citem["elem_bonus"][m_elem])
			if citem.has("size_bonus") and citem["size_bonus"].has(m_size):
				size_sum += float(citem["size_bonus"][m_size])
	return (1.0 + race_sum) * (1.0 + elem_sum) * (1.0 + size_sum)


func stat_cost(cur_val: int) -> int:
	return 2 + int(floor(float(cur_val - 1) / 10.0))


func allocate_stat(stat_name: String) -> bool:
	var cur := int(stats.get(stat_name, 1))
	var cost := stat_cost(cur)
	if cur >= 99 or stat_points < cost:
		return false
	stat_points -= cost
	stats[stat_name] = cur + 1
	hp = mini(hp, get_max_hp())
	sp = mini(sp, get_max_sp())
	emit_signal("stats_changed")
	return true


func learn_skill(skill_id: String) -> bool:
	if skill_points <= 0 or not GameData.SKILLS.has(skill_id):
		return false
	var cur := int(learned_skills.get(skill_id, 0))
	var max_lv := int(GameData.SKILLS[skill_id]["max_lv"])
	if cur >= max_lv:
		return false
	skill_points -= 1
	learned_skills[skill_id] = cur + 1
	# Auto-place into first empty hotbar slot
	if not hotbar.has(skill_id):
		for i in range(hotbar.size()):
			if hotbar[i] == "":
				hotbar[i] = skill_id
				break
	emit_signal("stats_changed")
	return true


func change_job(new_job: String) -> bool:
	if not GameData.CLASSES.has(new_job) or new_job == job_id:
		return false
	job_id = new_job
	job_lv = 1
	job_exp = 0
	skill_points += 4
	# Grant starter job weapon & skill
	match new_job:
		"swordsman":
			add_item("bastard_sword", 1)
			use_or_equip_item(inventory.size() - 1)
			learned_skills["bash"] = 1
			learned_skills["magnum_break"] = 1
			hotbar[0] = "bash"
			hotbar[1] = "magnum_break"
		"mage":
			add_item("arc_wand", 1)
			use_or_equip_item(inventory.size() - 1)
			learned_skills["fire_bolt"] = 1
			learned_skills["cold_bolt"] = 1
			learned_skills["storm_gust"] = 1
			hotbar[0] = "fire_bolt"
			hotbar[1] = "cold_bolt"
			hotbar[2] = "storm_gust"
		"archer":
			add_item("hunter_bow", 1)
			use_or_equip_item(inventory.size() - 1)
			learned_skills["double_strafe"] = 1
			learned_skills["arrow_shower"] = 1
			hotbar[0] = "double_strafe"
			hotbar[1] = "arrow_shower"
		"assassin":
			add_item("shadow_katar", 1)
			use_or_equip_item(inventory.size() - 1)
			learned_skills["venom_fang"] = 1
			learned_skills["shadow_flurry"] = 1
			learned_skills["crimson_tempest"] = 1
			hotbar[0] = "venom_fang"
			hotbar[1] = "shadow_flurry"
			hotbar[2] = "crimson_tempest"
		"paladin":
			add_item("sunblade", 1)
			use_or_equip_item(inventory.size() - 1)
			learned_skills["holy_smite"] = 1
			learned_skills["sanctuary_light"] = 1
			learned_skills["grand_judgement"] = 1
			hotbar[0] = "holy_smite"
			hotbar[1] = "sanctuary_light"
			hotbar[2] = "grand_judgement"
		"berserker":
			add_item("iron_battleaxe", 1)
			use_or_equip_item(inventory.size() - 1)
			learned_skills["skull_cleave"] = 1
			learned_skills["whirlwind_cleave"] = 1
			learned_skills["earthshaker"] = 1
			hotbar[0] = "skull_cleave"
			hotbar[1] = "whirlwind_cleave"
			hotbar[2] = "earthshaker"
	hp = get_max_hp()
	sp = get_max_sp()
	emit_signal("job_changed", new_job)
	emit_signal("stats_changed")
	emit_signal("log_message", "Job Changed to %s! Starter weapon & skills equipped." % GameData.CLASSES[new_job]["name"], Color(1.0, 0.88, 0.35))
	return true


func add_exp(b_exp: int, j_exp: int) -> void:
	base_exp += b_exp
	job_exp += j_exp
	while base_lv < 99 and base_exp >= GameData.base_exp_for_level(base_lv):
		base_exp -= GameData.base_exp_for_level(base_lv)
		base_lv += 1
		stat_points += 5 + int(base_lv / 5)
		hp = get_max_hp()
		sp = get_max_sp()
		AudioManager.play_sfx("sfx_levelup")
		emit_signal("level_up_occurred", false, base_lv)
		emit_signal("log_message", "BASE LEVEL UP! Reached Base Lv.%d!" % base_lv, Color(1.0, 0.92, 0.35))
	while job_lv < 50 and job_exp >= GameData.job_exp_for_level(job_lv):
		job_exp -= GameData.job_exp_for_level(job_lv)
		job_lv += 1
		skill_points += 1
		AudioManager.play_sfx("sfx_levelup")
		emit_signal("level_up_occurred", true, job_lv)
		emit_signal("log_message", "JOB LEVEL UP! Reached Job Lv.%d (+1 Skill Pt)!" % job_lv, Color(0.55, 0.88, 1.0))
	emit_signal("stats_changed")


func add_item(item_id: String, qty: int = 1, refine: int = 0, cards: Array = []) -> void:
	var item_def: Dictionary = GameData.ITEMS.get(item_id, {})
	if item_def.is_empty():
		return
	var stackable := str(item_def["type"]) != "equip"
	if stackable:
		for entry in inventory:
			if entry["id"] == item_id:
				entry["qty"] += qty
				emit_signal("inventory_changed")
				return
	inventory.append({"id": item_id, "qty": qty, "refine": refine, "cards": cards.duplicate()})
	emit_signal("inventory_changed")


func count_item(item_id: String) -> int:
	var total := 0
	for e in inventory:
		if e["id"] == item_id:
			total += int(e["qty"])
	return total


func consume_item_by_id(item_id: String, qty: int = 1) -> bool:
	for i in range(inventory.size()):
		if inventory[i]["id"] == item_id and int(inventory[i]["qty"]) >= qty:
			inventory[i]["qty"] -= qty
			if inventory[i]["qty"] <= 0:
				inventory.remove_at(i)
			emit_signal("inventory_changed")
			return true
	return false


func use_item_by_id(item_id: String) -> bool:
	for i in range(inventory.size()):
		if inventory[i]["id"] == item_id:
			return use_or_equip_item(i)
	return false


func use_or_equip_item(inv_idx: int) -> bool:
	if inv_idx < 0 or inv_idx >= inventory.size():
		return false
	var entry: Dictionary = inventory[inv_idx]
	var item_def: Dictionary = GameData.ITEMS.get(entry["id"], {})
	var itype := str(item_def.get("type", ""))
	if itype == "consumable":
		if item_def.has("heal_hp"):
			hp = mini(get_max_hp(), hp + int(item_def["heal_hp"]))
		if item_def.has("heal_sp"):
			sp = mini(get_max_sp(), sp + int(item_def["heal_sp"]))
		entry["qty"] -= 1
		if entry["qty"] <= 0:
			inventory.remove_at(inv_idx)
		AudioManager.play_sfx("sfx_click")
		emit_signal("stats_changed")
		emit_signal("inventory_changed")
		return true
	elif itype == "equip":
		var slot_name := str(item_def["slot"])
		var prev = equipment.get(slot_name)
		equipment[slot_name] = {"id": entry["id"], "refine": entry.get("refine", 0), "cards": entry.get("cards", []).duplicate()}
		inventory.remove_at(inv_idx)
		if prev != null:
			inventory.append({"id": prev["id"], "qty": 1, "refine": prev.get("refine", 0), "cards": prev.get("cards", []).duplicate()})
		AudioManager.play_sfx("sfx_click")
		emit_signal("stats_changed")
		emit_signal("inventory_changed")
		return true
	elif itype == "card":
		return slot_card(inv_idx)
	return false


func slot_card(inv_idx: int) -> bool:
	var entry: Dictionary = inventory[inv_idx]
	var card_def: Dictionary = GameData.ITEMS.get(entry["id"], {})
	var target_slot := str(card_def.get("target_slot", ""))
	var eq = equipment.get(target_slot)
	if eq == null:
		emit_signal("log_message", "Equip a %s first to slot %s." % [target_slot, card_def["name"]], Color(1.0, 0.55, 0.45))
		return false
	var eq_def: Dictionary = GameData.ITEMS.get(eq["id"], {})
	var max_slots := int(eq_def.get("slots", 0))
	if eq["cards"].size() >= max_slots:
		emit_signal("log_message", "%s has no empty card slots left!" % eq_def["name"], Color(1.0, 0.55, 0.45))
		return false
	eq["cards"].append(entry["id"])
	entry["qty"] -= 1
	if entry["qty"] <= 0:
		inventory.remove_at(inv_idx)
	AudioManager.play_sfx("sfx_card_drop")
	emit_signal("log_message", "Compounded %s into %s!" % [card_def["name"], eq_def["name"]], Color(1.0, 0.88, 0.35))
	emit_signal("stats_changed")
	emit_signal("inventory_changed")
	return true


func refine_equipment(slot_name: String) -> String:
	var eq = equipment.get(slot_name)
	if eq == null:
		return "Nothing equipped in %s." % slot_name
	var cur_ref := int(eq.get("refine", 0))
	if cur_ref >= 10:
		return "Already at maximum +10 refinement!"
	var ore_id := "oridecon" if slot_name == "weapon" else "elunium"
	var cost := 200 + cur_ref * 150
	if zeny < cost:
		return "Need %d Crowns to refine." % cost
	if not consume_item_by_id(ore_id, 1):
		return "Need 1x %s to refine." % GameData.ITEMS[ore_id]["name"]
	zeny -= cost
	var safe_limit := 4
	if cur_ref < safe_limit or randf() < maxf(0.35, 0.92 - float(cur_ref - safe_limit) * 0.14):
		eq["refine"] = cur_ref + 1
		AudioManager.play_sfx("sfx_levelup")
		emit_signal("stats_changed")
		return "SUCCESS! Upgraded to +%d!" % eq["refine"]
	else:
		# Classic RO risk: drops 1 refine level (offline-friendly instead of permanent deletion)
		eq["refine"] = maxi(0, cur_ref - 1)
		AudioManager.play_sfx("sfx_hit")
		emit_signal("stats_changed")
		return "CLANG! Refinement failed (slipped to +%d)." % eq["refine"]


func buy_item(item_id: String) -> bool:
	var item_def: Dictionary = GameData.ITEMS.get(item_id, {})
	if item_def.is_empty():
		return false
	var price := int(item_def["price"])
	if zeny < price:
		emit_signal("log_message", "Not enough Crowns (%d needed)." % price, Color(1.0, 0.5, 0.5))
		return false
	zeny -= price
	add_item(item_id, 1)
	AudioManager.play_sfx("sfx_click")
	emit_signal("stats_changed")
	return true


# ==============================================================================
# CHEAT / GM COMMAND SYSTEM & CUSTOM CHEAT CODE REGISTRY
# ==============================================================================
func _load_custom_cheats() -> void:
	custom_cheats = {
		"valkyrie": "@maxlevel; @allskills; @maxstats; @gold 999999",
		"rosebud": "@gold 50000",
	}
	if not FileAccess.file_exists(CUSTOM_CHEATS_PATH):
		return
	var f := FileAccess.open(CUSTOM_CHEATS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed.keys():
			custom_cheats[str(k).to_lower()] = str(parsed[k])


func _save_custom_cheats() -> void:
	var f := FileAccess.open(CUSTOM_CHEATS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(custom_cheats, "\t"))


func register_custom_cheat(code: String, action_cmd: String) -> bool:
	var clean_code := code.strip_edges().to_lower().trim_prefix("@").trim_prefix("/")
	var clean_cmd := action_cmd.strip_edges()
	if clean_code == "" or clean_cmd == "":
		return false
	custom_cheats[clean_code] = clean_cmd
	_save_custom_cheats()
	emit_signal("log_message", "[CHEAT] Added custom code '%s' -> %s" % [clean_code, clean_cmd], Color(0.55, 1.0, 0.72))
	return true


func remove_custom_cheat(code: String) -> bool:
	var clean_code := code.strip_edges().to_lower().trim_prefix("@").trim_prefix("/")
	if not custom_cheats.has(clean_code):
		return false
	custom_cheats.erase(clean_code)
	_save_custom_cheats()
	emit_signal("log_message", "[CHEAT] Removed custom code '%s'." % clean_code, Color(1.0, 0.78, 0.45))
	return true


func cheat_max_level(target_base: int = 99, target_job: int = 50) -> void:
	base_lv = clampi(target_base, 1, 99)
	job_lv = clampi(target_job, 1, 50)
	base_exp = 0
	job_exp = 0
	stat_points = maxi(stat_points, 999)
	skill_points = maxi(skill_points, 99)
	hp = get_max_hp()
	sp = get_max_sp()
	AudioManager.play_sfx("sfx_levelup")
	emit_signal("level_up_occurred", false, base_lv)
	emit_signal("stats_changed")
	emit_signal("log_message", "[CHEAT] Set to Base Lv %d / Job Lv %d (HP/SP maxed)!" % [base_lv, job_lv], Color(1.0, 0.90, 0.35))


func cheat_all_skills() -> void:
	for sk_id in GameData.SKILLS.keys():
		var max_lv := int(GameData.SKILLS[sk_id].get("max_lv", 10))
		learned_skills[sk_id] = max_lv
	# Populate hotbar with top active skills if slots are empty
	var priority := ["bash", "magnum_break", "fire_bolt", "cold_bolt", "storm_gust", "double_strafe", "arrow_shower", "first_aid"]
	for sk_id in priority:
		if not hotbar.has(sk_id):
			for i in range(hotbar.size()):
				if hotbar[i] == "":
					hotbar[i] = sk_id
					break
	AudioManager.play_sfx("sfx_levelup")
	emit_signal("stats_changed")
	emit_signal("inventory_changed")
	emit_signal("log_message", "[CHEAT] Unlocked ALL %d skills at max level!" % GameData.SKILLS.size(), Color(0.55, 0.95, 1.0))


func cheat_max_stats(val: int = 99) -> void:
	var v := clampi(val, 1, 99)
	for k in ["str", "agi", "vit", "int", "dex", "luk"]:
		stats[k] = v
	hp = get_max_hp()
	sp = get_max_sp()
	AudioManager.play_sfx("sfx_levelup")
	emit_signal("stats_changed")
	emit_signal("log_message", "[CHEAT] All primary stats set to %d!" % v, Color(1.0, 0.85, 0.35))


func cheat_all_items() -> void:
	for iid in GameData.ITEMS.keys():
		var itype := str(GameData.ITEMS[iid].get("type", ""))
		var qty := 20 if (itype == "consumable" or itype == "material" or itype == "taming" or itype == "pet_food") else 1
		add_item(iid, qty)
	AudioManager.play_sfx("sfx_card_drop")
	emit_signal("log_message", "[CHEAT] Added all items, ores, cards, and gear to inventory!", Color(1.0, 0.88, 0.35))


func execute_cheat(raw_input: String, _depth: int = 0) -> bool:
	var trimmed := raw_input.strip_edges()
	if trimmed == "":
		return false
	if _depth > 4:
		emit_signal("log_message", "[CHEAT] Recursion limit reached.", Color(1.0, 0.45, 0.45))
		return false

	# Support semicolon-chained commands (e.g. "@maxlevel; @allskills")
	if ";" in trimmed:
		var any_ok := false
		for part in trimmed.split(";", false):
			if execute_cheat(part, _depth + 1):
				any_ok = true
		return any_ok

	var parts := trimmed.split(" ", false)
	if parts.is_empty():
		return false
	var cmd := parts[0].to_lower().trim_prefix("@").trim_prefix("/")
	var args := parts.slice(1)

	# Check user's custom cheat registry first
	if custom_cheats.has(cmd):
		return execute_cheat(str(custom_cheats[cmd]), _depth + 1)

	match cmd:
		"maxlevel", "maxlv", "lv99", "levelmax":
			cheat_max_level(99, 50)
			return true
		"blvl", "baselevel":
			var lv := int(args[0]) if args.size() >= 1 else 99
			cheat_max_level(lv, job_lv)
			return true
		"jlvl", "joblevel":
			var jv := int(args[0]) if args.size() >= 1 else 50
			cheat_max_level(base_lv, jv)
			return true
		"allskills", "allskill", "maxskills":
			cheat_all_skills()
			return true
		"maxstats", "allstats":
			var sv := int(args[0]) if args.size() >= 1 else 99
			cheat_max_stats(sv)
			return true
		"zeny", "gold", "money", "crowns":
			var amt := int(args[0]) if args.size() >= 1 else 100000
			zeny += amt
			AudioManager.play_sfx("sfx_click")
			emit_signal("stats_changed")
			emit_signal("log_message", "[CHEAT] Added +%d Crowns (Total: %d cr)." % [amt, zeny], Color(1.0, 0.90, 0.35))
			return true
		"god", "godmode":
			god_mode = not god_mode
			if god_mode:
				hp = get_max_hp()
				sp = get_max_sp()
			emit_signal("stats_changed")
			emit_signal("log_message", "[CHEAT] God Mode: %s" % ("ON (Invincible + Infinite SP)" if god_mode else "OFF"), Color(1.0, 0.55, 0.95))
			return true
		"heal":
			hp = get_max_hp()
			sp = get_max_sp()
			emit_signal("stats_changed")
			emit_signal("log_message", "[CHEAT] Fully restored HP & SP.", Color(0.45, 1.0, 0.55))
			return true
		"job":
			if args.size() >= 1 and GameData.CLASSES.has(args[0].to_lower()):
				change_job(args[0].to_lower())
				return true
			emit_signal("log_message", "Usage: @job <novice|swordsman|mage|archer|assassin|paladin|berserker>", Color(1.0, 0.65, 0.45))
			return false
		"warp":
			if args.size() >= 1 and GameData.ZONES.has(args[0].to_lower()):
				var zid := args[0].to_lower()
				var sp_pos := Vector3(0, 0, 7.5)
				match zid:
					"town": sp_pos = Vector3(0, 0, 7.5)
					"manila": sp_pos = Vector3(0, 0, 12)
					"meadow": sp_pos = Vector3(0, 0, 0)
					"woods": sp_pos = Vector3(-4, 0, 2)
					"desert": sp_pos = Vector3(0, 0, 12)
					"crypt": sp_pos = Vector3(0, 0, 12)
					"glacier": sp_pos = Vector3(0, 0, 14)
					"volcano": sp_pos = Vector3(0, 0, 15)
				emit_signal("zone_change_requested", zid, sp_pos)
				return true
			emit_signal("log_message", "Usage: @warp <town|manila|meadow|woods|desert|crypt|glacier|volcano>", Color(1.0, 0.65, 0.45))
			return false
		"item":
			if args.size() >= 1 and GameData.ITEMS.has(args[0].to_lower()):
				var iid := args[0].to_lower()
				var qty := int(args[1]) if args.size() >= 2 else 1
				add_item(iid, maxi(1, qty))
				emit_signal("log_message", "[CHEAT] Added %dx %s." % [maxi(1, qty), GameData.ITEMS[iid]["name"]], Color(0.55, 1.0, 0.72))
				return true
			emit_signal("log_message", "Usage: @item <item_id> [qty]  (or @allitems)", Color(1.0, 0.65, 0.45))
			return false
		"allitems":
			cheat_all_items()
			return true
		"tame":
			var mid := args[0].to_lower() if args.size() >= 1 else "lunatic"
			if GameData.MONSTERS.has(mid):
				var p := add_tamed_pet(mid)
				summon_pet(int(p["uid"]))
				emit_signal("log_message", "[CHEAT] Tamed & summoned %s!" % str(p["nickname"]), Color(1.0, 0.78, 0.92))
				return true
			emit_signal("log_message", "Usage: @tame <poring|lunatic|wolf|direwolf|dune_viper|glacier_slime|magma_slime|...>", Color(1.0, 0.65, 0.45))
			return false
		"addcheat":
			if args.size() >= 2:
				return register_custom_cheat(args[0], " ".join(args.slice(1)))
			emit_signal("log_message", "Usage: @addcheat <code> <commands...>  (e.g. @addcheat op @maxlevel; @allskills)", Color(1.0, 0.65, 0.45))
			return false
		"delcheat":
			if args.size() >= 1:
				return remove_custom_cheat(args[0])
			return false
		"help", "cheats":
			emit_signal("log_message", "GM Commands: @maxlevel, @allskills, @maxstats, @gold [amt], @god, @heal, @job <class>, @warp <zone>, @allitems, @addcheat <code> <cmds>", Color(0.65, 0.92, 1.0))
			if not custom_cheats.is_empty():
				emit_signal("log_message", "Custom codes: " + ", ".join(custom_cheats.keys()), Color(0.65, 1.0, 0.75))
			return true

	emit_signal("log_message", "Unknown cheat '%s'. Type @help or press F12 for Cheats panel." % cmd, Color(1.0, 0.55, 0.45))
	return false


# === MONSTER TAMING & PET MANAGEMENT ===
func has_item(item_id: String) -> bool:
	return count_item(item_id) > 0


func consume_item(item_id: String, qty: int = 1) -> bool:
	return consume_item_by_id(item_id, qty)


func get_best_taming_item() -> String:
	if has_item("taming_collar"):
		return "taming_collar"
	if has_item("golden_taming_orb"):
		return "golden_taming_orb"
	return ""


func add_tamed_pet(monster_id: String) -> Dictionary:
	var mdata: Dictionary = GameData.MONSTERS.get(monster_id, {})
	var pet := {
		"uid": _next_pet_uid,
		"monster_id": monster_id,
		"nickname": str(mdata.get("name", monster_id)),
		"lv": maxi(1, int(mdata.get("lv", 1))),
		"bond": 35,
	}
	_next_pet_uid += 1
	tamed_pets.append(pet)
	emit_signal("pets_changed")
	return pet


func get_active_pet() -> Dictionary:
	for p in tamed_pets:
		if int(p["uid"]) == active_pet_uid:
			return p
	return {}


func get_pet_bond_label(bond: int) -> String:
	if bond >= 85:
		return "Devoted"
	if bond >= 55:
		return "Loyal"
	return "Cordial"


func get_pet_atk_bonus() -> int:
	var p := get_active_pet()
	if p.is_empty():
		return 0
	return 8 + int(p["lv"]) / 2 + int(p["bond"]) / 5


func summon_pet(uid: int) -> void:
	for p in tamed_pets:
		if int(p["uid"]) == uid:
			active_pet_uid = uid
			AudioManager.play_sfx("sfx_cast")
			emit_signal("log_message", "Summoned companion pet: %s (Lv %d — %s)!" % [str(p["nickname"]), int(p["lv"]), get_pet_bond_label(int(p["bond"]))], Color(1.0, 0.80, 0.94))
			emit_signal("pets_changed")
			emit_signal("stats_changed")
			return


func dismiss_pet() -> void:
	if active_pet_uid != -1:
		active_pet_uid = -1
		emit_signal("log_message", "Dismissed companion pet to rest.", Color(0.75, 0.85, 0.95))
		emit_signal("pets_changed")
		emit_signal("stats_changed")


func feed_pet(uid: int) -> bool:
	if not consume_item("pet_treat", 1):
		emit_signal("log_message", "You need a Savory Pet Treat! Buy one at the Marina Bay Quartermaster.", Color(1.0, 0.65, 0.45))
		return false
	for p in tamed_pets:
		if int(p["uid"]) == uid:
			p["bond"] = mini(100, int(p["bond"]) + 25)
			p["lv"] = mini(99, int(p["lv"]) + 1)
			AudioManager.play_sfx("sfx_levelup")
			emit_signal("log_message", "Fed %s! Bond is now %d/100 (%s, Lv %d)!" % [str(p["nickname"]), int(p["bond"]), get_pet_bond_label(int(p["bond"])), int(p["lv"])], Color(1.0, 0.86, 0.48))
			emit_signal("pets_changed")
			emit_signal("stats_changed")
			return true
	return false


func release_pet(uid: int) -> void:
	for i in range(tamed_pets.size()):
		if int(tamed_pets[i]["uid"]) == uid:
			var pname := str(tamed_pets[i]["nickname"])
			tamed_pets.remove_at(i)
			if active_pet_uid == uid:
				active_pet_uid = -1
			emit_signal("log_message", "Released %s back into the wild." % pname, Color(0.80, 0.78, 0.88))
			emit_signal("pets_changed")
			emit_signal("stats_changed")
			return
