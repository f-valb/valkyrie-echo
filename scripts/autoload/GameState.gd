extends Node

signal stats_changed
signal inventory_changed
signal log_message(text: String, color: Color)
signal zone_change_requested(zone_id: String, spawn_pos: Vector3)
signal level_up_occurred(is_job: bool, new_lv: int)
signal job_changed(new_job: String)
signal mvp_defeated(boss_name: String)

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

var current_zone: String = "town"
var save_zone: String = "town"


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	job_id = "novice"
	base_lv = 1
	job_lv = 1
	base_exp = 0
	job_exp = 0
	stat_points = 12
	skill_points = 3
	zeny = 750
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
		{"id": "oridecon", "qty": 2, "refine": 0, "cards": []},
		{"id": "card_poring", "qty": 1, "refine": 0, "cards": []},
	]
	kafra_storage = []
	hotbar = ["first_aid", "red_potion", "blue_potion", "", "", ""]
	hp = get_max_hp()
	sp = get_max_sp()
	emit_signal("stats_changed")
	emit_signal("inventory_changed")


func _process(delta: float) -> void:
	if buff_endure > 0.0:
		buff_endure = maxf(0.0, buff_endure - delta)
	if buff_conc > 0.0:
		buff_conc = maxf(0.0, buff_conc - delta)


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
	if buff_conc > 0.0 and (stat_name == "agi" or stat_name == "dex"):
		val = int(float(val) * 1.18)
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
	return status_atk + weapon_atk + refine_atk + card_atk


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
		return "Need %d Zeny to refine." % cost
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
		emit_signal("log_message", "Not enough Zeny (%d needed)." % price, Color(1.0, 0.5, 0.5))
		return false
	zeny -= price
	add_item(item_id, 1)
	AudioManager.play_sfx("sfx_click")
	emit_signal("stats_changed")
	return true
