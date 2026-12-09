class_name MainHUD
extends CanvasLayer

var player: PlayerController

# HUD elements
var lbl_char: Label
var bar_hp: ProgressBar
var bar_sp: ProgressBar
var bar_bexp: ProgressBar
var bar_jexp: ProgressBar
var lbl_zeny: Label
var lbl_zone: Label
var log_box: RichTextLabel
var hotbar_btns: Array[Button] = []
var minimap_ctrl: Control

# Toggleable RO-style windows
var win_stats: PanelContainer
var win_inv: PanelContainer
var win_equip: PanelContainer
var win_skills: PanelContainer
var win_npc: PanelContainer

var stats_vbox: VBoxContainer
var inv_vbox: VBoxContainer
var equip_vbox: VBoxContainer
var skills_vbox: VBoxContainer
var npc_title: Label
var npc_vbox: VBoxContainer


func _make_panel_style(bg: Color = Color(0.08, 0.10, 0.16, 0.90), border: Color = Color(0.78, 0.66, 0.40, 0.95)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	return sb


func _make_bar_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	return sb


func _ready() -> void:
	_build_status_panel()
	_build_minimap_panel()
	_build_hotbar()
	_build_chat_log()
	_build_windows()

	GameState.stats_changed.connect(_refresh_all)
	GameState.inventory_changed.connect(_refresh_all)
	GameState.log_message.connect(_append_log)
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.alt_pressed:
			match event.keycode:
				KEY_A: _toggle_win(win_stats)
				KEY_E: _toggle_win(win_inv)
				KEY_Q: _toggle_win(win_equip)
				KEY_S: _toggle_win(win_skills)
		elif event.keycode == KEY_ESCAPE:
			for w in [win_stats, win_inv, win_equip, win_skills, win_npc]:
				w.visible = false


func _toggle_win(w: PanelContainer) -> void:
	w.visible = not w.visible
	if w.visible:
		_refresh_all()


func _build_status_panel() -> void:
	var p := PanelContainer.new()
	p.position = Vector2(14, 14)
	p.custom_minimum_size = Vector2(288, 152)
	p.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	p.add_child(vb)

	lbl_char = Label.new()
	lbl_char.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	lbl_char.add_theme_font_size_override("font_size", 15)
	vb.add_child(lbl_char)

	bar_hp = ProgressBar.new()
	bar_hp.custom_minimum_size = Vector2(260, 18)
	bar_hp.add_theme_stylebox_override("fill", _make_bar_style(Color(0.22, 0.78, 0.36)))
	vb.add_child(bar_hp)

	bar_sp = ProgressBar.new()
	bar_sp.custom_minimum_size = Vector2(260, 16)
	bar_sp.add_theme_stylebox_override("fill", _make_bar_style(Color(0.24, 0.56, 0.96)))
	vb.add_child(bar_sp)

	var exp_row := HBoxContainer.new()
	bar_bexp = ProgressBar.new()
	bar_bexp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bexp.custom_minimum_size = Vector2(0, 12)
	bar_bexp.show_percentage = false
	bar_bexp.add_theme_stylebox_override("fill", _make_bar_style(Color(0.95, 0.78, 0.24)))
	bar_jexp = ProgressBar.new()
	bar_jexp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_jexp.custom_minimum_size = Vector2(0, 12)
	bar_jexp.show_percentage = false
	bar_jexp.add_theme_stylebox_override("fill", _make_bar_style(Color(0.42, 0.85, 1.0)))
	exp_row.add_child(bar_bexp)
	exp_row.add_child(bar_jexp)
	vb.add_child(exp_row)

	lbl_zeny = Label.new()
	lbl_zeny.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	lbl_zeny.add_theme_font_size_override("font_size", 13)
	vb.add_child(lbl_zeny)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	for pair in [["Stats", "stats"], ["Equip", "equip"], ["Items", "inv"], ["Skills", "skills"]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			match pair[1]:
				"stats": _toggle_win(win_stats)
				"equip": _toggle_win(win_equip)
				"inv": _toggle_win(win_inv)
				"skills": _toggle_win(win_skills)
		)
		btn_row.add_child(b)
	vb.add_child(btn_row)


func _build_minimap_panel() -> void:
	var p := PanelContainer.new()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -196
	p.offset_right = -14
	p.offset_top = 14
	p.offset_bottom = 224
	p.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(p)

	var vb := VBoxContainer.new()
	p.add_child(vb)

	lbl_zone = Label.new()
	lbl_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_zone.add_theme_color_override("font_color", Color(0.95, 0.92, 0.72))
	lbl_zone.add_theme_font_size_override("font_size", 13)
	vb.add_child(lbl_zone)

	minimap_ctrl = Control.new()
	minimap_ctrl.custom_minimum_size = Vector2(156, 156)
	minimap_ctrl.draw.connect(_draw_minimap)
	vb.add_child(minimap_ctrl)


func _draw_minimap() -> void:
	var sz := minimap_ctrl.size
	minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.08, 0.12, 0.9))
	minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.6, 0.52, 0.34, 0.7), false, 1.5)

	var to_map := func(pos: Vector3) -> Vector2:
		var u := (pos.x + 28.0) / 56.0
		var v := (pos.z + 28.0) / 56.0
		return Vector2(clampf(u, 0.03, 0.97) * sz.x, clampf(v, 0.03, 0.97) * sz.y)

	for p in get_tree().get_nodes_in_group("portals"):
		minimap_ctrl.draw_circle(to_map.call(p.global_position), 4.5, Color(0.32, 0.86, 1.0))
	for n in get_tree().get_nodes_in_group("npcs"):
		minimap_ctrl.draw_circle(to_map.call(n.global_position), 3.8, Color(0.45, 1.0, 0.58))
	for m in get_tree().get_nodes_in_group("monsters"):
		if m is MonsterEntity and m.is_alive():
			var is_mvp: bool = m.data.get("is_mvp", false)
			minimap_ctrl.draw_circle(to_map.call(m.global_position), 5.0 if is_mvp else 2.8, Color(1.0, 0.32, 0.92) if is_mvp else Color(1.0, 0.36, 0.32))
	if player != null:
		minimap_ctrl.draw_circle(to_map.call(player.global_position), 4.2, Color(1.0, 0.96, 0.42))


func _process(_delta: float) -> void:
	if minimap_ctrl != null:
		minimap_ctrl.queue_redraw()


func _build_hotbar() -> void:
	var p := PanelContainer.new()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -224
	p.offset_right = 224
	p.offset_top = -94
	p.offset_bottom = -10
	p.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(p)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	p.add_child(hb)

	for i in range(6):
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 66)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 11)
		var idx := i
		b.pressed.connect(func():
			if player != null:
				player.trigger_hotbar(idx)
		)
		hb.add_child(b)
		hotbar_btns.append(b)


func _build_chat_log() -> void:
	var p := PanelContainer.new()
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = 14
	p.offset_right = 376
	p.offset_top = -152
	p.offset_bottom = -14
	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.78), Color(0.45, 0.42, 0.34, 0.7)))
	add_child(p)

	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.add_theme_font_size_override("normal_font_size", 12)
	p.add_child(log_box)
	_append_log("Welcome to Valkyrie Echo! Left-click to move/attack, Right-drag to rotate camera, 1-6 for skills.", Color(0.92, 0.94, 0.72))


func _append_log(msg: String, col: Color) -> void:
	if log_box == null:
		return
	log_box.append_text("[color=#%s]%s[/color]\n" % [col.to_html(false), msg])


func _make_window(title: String, pos: Vector2, min_sz: Vector2) -> Dictionary:
	var w := PanelContainer.new()
	w.position = pos
	w.custom_minimum_size = min_sz
	w.visible = false
	w.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(w)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 6)
	w.add_child(root_vb)

	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = title
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	t.add_theme_font_size_override("font_size", 15)
	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.pressed.connect(func(): w.visible = false)
	hdr.add_child(t)
	hdr.add_child(xbtn)
	root_vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(min_sz.x - 20, min_sz.y - 54)
	root_vb.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 5)
	scroll.add_child(content)

	return {"panel": w, "title": t, "content": content}


func _build_windows() -> void:
	var s := _make_window("Character Status (Alt+A)", Vector2(24, 180), Vector2(310, 340))
	win_stats = s["panel"]
	stats_vbox = s["content"]

	var e := _make_window("Equipment & Cards (Alt+Q)", Vector2(348, 180), Vector2(310, 300))
	win_equip = e["panel"]
	equip_vbox = e["content"]

	var inv := _make_window("Inventory (Alt+E)", Vector2(672, 180), Vector2(320, 340))
	win_inv = inv["panel"]
	inv_vbox = inv["content"]

	var sk := _make_window("Skill Tree (Alt+S)", Vector2(348, 80), Vector2(330, 340))
	win_skills = sk["panel"]
	skills_vbox = sk["content"]

	var npc := _make_window("NPC", Vector2(430, 120), Vector2(400, 380))
	win_npc = npc["panel"]
	npc_title = npc["title"]
	npc_vbox = npc["content"]


func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _refresh_all() -> void:
	var cls_name := str(GameData.CLASSES[GameState.job_id]["name"])
	lbl_char.text = "%s — %s  Base %d / Job %d" % [GameState.player_name, cls_name, GameState.base_lv, GameState.job_lv]
	bar_hp.max_value = GameState.get_max_hp()
	bar_hp.value = GameState.hp
	bar_sp.max_value = GameState.get_max_sp()
	bar_sp.value = GameState.sp
	bar_bexp.max_value = GameData.base_exp_for_level(GameState.base_lv)
	bar_bexp.value = GameState.base_exp
	bar_jexp.max_value = GameData.job_exp_for_level(GameState.job_lv)
	bar_jexp.value = GameState.job_exp
	lbl_zeny.text = "Zeny: %d z   |   Stat Pts: %d   Skill Pts: %d" % [GameState.zeny, GameState.stat_points, GameState.skill_points]

	var zinfo: Dictionary = GameData.ZONES.get(GameState.current_zone, {})
	lbl_zone.text = str(zinfo.get("name", GameState.current_zone))

	# Hotbar
	for i in range(6):
		var id := GameState.hotbar[i]
		var b := hotbar_btns[i]
		if id == "":
			b.text = "[%d]" % (i + 1)
			b.icon = null
		elif GameData.SKILLS.has(id):
			var sk: Dictionary = GameData.SKILLS[id]
			b.text = "%d: %s" % [i + 1, str(sk["name"]).left(6)]
			b.icon = load(str(sk["icon"]))
		elif GameData.ITEMS.has(id):
			var it: Dictionary = GameData.ITEMS[id]
			b.text = "%d: x%d" % [i + 1, GameState.count_item(id)]
			b.icon = load(str(it["icon"]))

	if win_stats.visible:
		_refresh_stats()
	if win_equip.visible:
		_refresh_equip()
	if win_inv.visible:
		_refresh_inv()
	if win_skills.visible:
		_refresh_skills()


func _refresh_stats() -> void:
	_clear(stats_vbox)
	for st in ["str", "agi", "vit", "int", "dex", "luk"]:
		var row := HBoxContainer.new()
		var base_v := int(GameState.stats[st])
		var tot_v := GameState.get_total_stat(st)
		var bonus := tot_v - base_v
		var lbl := Label.new()
		lbl.text = "%s:  %d (+%d)" % [st.to_upper(), base_v, bonus]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn := Button.new()
		btn.text = "+ (%d pt)" % GameState.stat_cost(base_v)
		btn.disabled = GameState.stat_points < GameState.stat_cost(base_v)
		var st_key: String = str(st)
		btn.pressed.connect(func(): GameState.allocate_stat(st_key))
		row.add_child(lbl)
		row.add_child(btn)
		stats_vbox.add_child(row)

	var summary := Label.new()
	summary.text = "\nATK: %d   MATK: %d\nDEF: %d + %d   CRIT: %.1f%%\nHIT: %d   FLEE: %d   ASPD: %.0f" % [
		GameState.get_atk(), GameState.get_matk(),
		GameState.get_hard_def(), GameState.get_soft_def(),
		GameState.get_crit(), GameState.get_hit(), GameState.get_flee(), GameState.get_aspd()
	]
	summary.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	stats_vbox.add_child(summary)


func _refresh_equip() -> void:
	_clear(equip_vbox)
	for slot in ["weapon", "armor", "shield", "headgear"]:
		var eq = GameState.equipment.get(slot)
		var lbl := Label.new()
		if eq == null:
			lbl.text = "%s: (Empty)" % slot.capitalize()
		else:
			var it: Dictionary = GameData.ITEMS[eq["id"]]
			var ref_str := ("+%d " % int(eq["refine"])) if int(eq["refine"]) > 0 else ""
			var card_names := PackedStringArray()
			for c in eq.get("cards", []):
				card_names.append(str(GameData.ITEMS[c]["name"]))
			var c_str := ("\n   Cards: " + ", ".join(card_names)) if card_names.size() > 0 else ""
			lbl.text = "%s: %s%s%s" % [slot.capitalize(), ref_str, str(it["name"]), c_str]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		equip_vbox.add_child(lbl)


func _refresh_inv() -> void:
	_clear(inv_vbox)
	if GameState.inventory.is_empty():
		var l := Label.new()
		l.text = "Inventory is empty."
		inv_vbox.add_child(l)
		return
	for i in range(GameState.inventory.size()):
		var entry: Dictionary = GameState.inventory[i]
		var it: Dictionary = GameData.ITEMS.get(entry["id"], {})
		var row := HBoxContainer.new()
		var lbl := Label.new()
		var ref_s := ("+%d " % int(entry.get("refine", 0))) if int(entry.get("refine", 0)) > 0 else ""
		lbl.text = "%s%s x%d" % [ref_s, str(it.get("name", entry["id"])), int(entry["qty"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn := Button.new()
		var itype := str(it.get("type", ""))
		btn.text = "Use" if itype == "consumable" else ("Equip" if itype == "equip" else ("Slot" if itype == "card" else "Ore"))
		btn.disabled = (itype == "ore")
		var idx := i
		btn.pressed.connect(func(): GameState.use_or_equip_item(idx))
		row.add_child(lbl)
		row.add_child(btn)
		inv_vbox.add_child(row)


func _refresh_skills() -> void:
	_clear(skills_vbox)
	var cls_skills: Array = GameData.CLASSES[GameState.job_id]["skills"]
	for sid in cls_skills:
		var sk: Dictionary = GameData.SKILLS[sid]
		var lv := int(GameState.learned_skills.get(sid, 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s (Lv.%d/%d) — %d SP" % [str(sk["name"]), lv, int(sk["max_lv"]), int(sk["sp"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var up := Button.new()
		up.text = "+Lv"
		up.disabled = GameState.skill_points <= 0 or lv >= int(sk["max_lv"])
		var s_key := str(sid)
		up.pressed.connect(func(): GameState.learn_skill(s_key))
		row.add_child(lbl)
		row.add_child(up)
		skills_vbox.add_child(row)


func open_npc_dialog(npc: NPCEntity) -> void:
	win_npc.visible = true
	npc_title.text = npc.npc_name
	_clear(npc_vbox)

	match npc.role:
		"job":
			var intro := Label.new()
			intro.text = "Choose your First Class path in Midgard!\nYou will receive a starter class weapon and core skills."
			intro.autowrap_mode = TextServer.AUTOWRAP_WORD
			npc_vbox.add_child(intro)
			for pair in [
				["Become Swordsman (Melee Tank/DPS — Bash, Magnum Break)", "swordsman"],
				["Become Mage (Elemental Caster — Fire/Cold Bolt, Storm Gust)", "mage"],
				["Become Archer (Ranged High-ASPD — Double Strafe, Arrow Shower)", "archer"],
			]:
				var b := Button.new()
				b.text = pair[0]
				var jid := str(pair[1])
				b.pressed.connect(func():
					GameState.change_job(jid)
					win_npc.visible = false
				)
				npc_vbox.add_child(b)
		"kafra":
			var intro := Label.new()
			intro.text = "Welcome to Kafra Corporation! How may I assist you?"
			npc_vbox.add_child(intro)
			var b_heal := Button.new()
			b_heal.text = "Full HP / SP Recovery (Free)"
			b_heal.pressed.connect(func():
				GameState.hp = GameState.get_max_hp()
				GameState.sp = GameState.get_max_sp()
				GameState.emit_signal("stats_changed")
				AudioManager.play_sfx("sfx_cast")
				_append_log("Kafra restored your HP & SP to full!", Color(0.5, 1.0, 0.7))
			)
			npc_vbox.add_child(b_heal)
			for wpair in [
				["Warp -> Sunlit Meadow (Lv 1-12)", "meadow", Vector3(0, 0, -18)],
				["Warp -> Whispering Woods (Lv 12-28)", "woods", Vector3(-18, 0, 0)],
				["Warp -> Sunken Crypt [MVP Boss] (Lv 26-50)", "crypt", Vector3(0, 0, 18)],
			]:
				var wb := Button.new()
				wb.text = wpair[0]
				var zid := str(wpair[1])
				var sp: Vector3 = wpair[2]
				wb.pressed.connect(func():
					win_npc.visible = false
					AudioManager.play_sfx("sfx_warp")
					GameState.emit_signal("zone_change_requested", zid, sp)
				)
				npc_vbox.add_child(wb)
		"refine":
			var intro := Label.new()
			intro.text = "Hollgrehenn's Forge — Refine equipped gear (+1 to +10).\nSafe limit: +4. Uses Oridecon (Weapon) or Elunium (Armor)."
			intro.autowrap_mode = TextServer.AUTOWRAP_WORD
			npc_vbox.add_child(intro)
			var res_lbl := Label.new()
			res_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
			for slot in ["weapon", "armor", "shield", "headgear"]:
				var eq = GameState.equipment.get(slot)
				if eq == null:
					continue
				var b := Button.new()
				b.text = "Refine %s: +%d %s" % [slot.capitalize(), int(eq["refine"]), GameData.ITEMS[eq["id"]]["name"]]
				var s_name := str(slot)
				b.pressed.connect(func():
					var msg := GameState.refine_equipment(s_name)
					res_lbl.text = msg
					_append_log(msg, Color(1.0, 0.85, 0.42))
					open_npc_dialog(npc)
				)
				npc_vbox.add_child(b)
			npc_vbox.add_child(res_lbl)
		"shop":
			var intro := Label.new()
			intro.text = "Prontera General & Armory Shop (Your Zeny: %d z)" % GameState.zeny
			npc_vbox.add_child(intro)
			for iid in ["red_potion", "blue_potion", "oridecon", "elunium", "bastard_sword", "claymore", "arc_wand", "hunter_bow", "chain_mail", "buckler", "winged_circlet"]:
				var it: Dictionary = GameData.ITEMS[iid]
				var b := Button.new()
				b.text = "Buy %s — %d z" % [str(it["name"]), int(it["price"])]
				var item_key := str(iid)
				b.pressed.connect(func():
					if GameState.buy_item(item_key):
						_append_log("Purchased %s!" % str(it["name"]), Color(0.75, 1.0, 0.72))
						open_npc_dialog(npc)
				)
				npc_vbox.add_child(b)
