class_name MainHUD
extends CanvasLayer

const INK := Color("#101926")
const PAPER := Color("#e6e6e4")
const GOLD := Color("#d7ba81")
const CHARACTER_PANEL_GAP := 16.0

var player: PlayerController
var _hud_theme: Theme

# HUD elements
var lbl_char: Label
var bar_hp: ProgressBar
var bar_sp: ProgressBar
var bar_bexp: ProgressBar
var bar_jexp: ProgressBar
var lbl_zeny: Label
var lbl_zone: Label
var log_box: RichTextLabel
var cheat_input: LineEdit
var hotbar_btns: Array[Button] = []
var minimap_ctrl: Control
var quest_tracker: PanelContainer
var quest_tracker_content: VBoxContainer

# Toggleable RO-style windows
var win_stats: PanelContainer
var win_inv: PanelContainer
var win_equip: PanelContainer
var win_skills: PanelContainer
var win_npc: PanelContainer
var win_story: PanelContainer
var win_journal: PanelContainer
var win_cheats: PanelContainer
var win_pets: PanelContainer

var stats_vbox: VBoxContainer
var inv_vbox: VBoxContainer
var equip_vbox: VBoxContainer
var skills_vbox: VBoxContainer
var npc_title: Label
var npc_vbox: VBoxContainer
var story_title: Label
var story_vbox: VBoxContainer
var story_npc: NPCEntity
var journal_vbox: VBoxContainer
var cheats_vbox: VBoxContainer
var pets_vbox: VBoxContainer


func _make_panel_style(bg: Color = Color("#101926f2"), border: Color = Color("#536274")) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	return sb


func _make_bar_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(3)
	return sb


func _ready() -> void:
	_hud_theme = _make_hud_theme()
	_build_status_panel()
	_build_minimap_panel()
	_build_quest_tracker()
	_build_hotbar()
	_build_movement_controls()
	_build_chat_log()
	_build_windows()

	GameState.stats_changed.connect(_refresh_all)
	GameState.inventory_changed.connect(_refresh_all)
	GameState.pets_changed.connect(_refresh_all)
	GameState.outfit_changed.connect(_refresh_all)
	GameState.log_message.connect(_append_log)
	GameState.quests_changed.connect(_refresh_quests)
	_refresh_all()
	_refresh_quests()


func _make_hud_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 13
	result.set_color("font_color", "Label", PAPER)
	var states := {
		"normal": [Color("#1c2938"), Color("#37465a")],
		"hover": [Color("#293a4b"), GOLD],
		"pressed": [Color("#30394a"), GOLD],
		"disabled": [INK, Color("#263141")],
	}
	for state in states:
		var style := _make_panel_style(states[state][0], states[state][1])
		style.set_corner_radius_all(4)
		style.shadow_size = 0
		style.content_margin_left = 7
		style.content_margin_right = 7
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		result.set_stylebox(state, "Button", style)
	var focus := _make_panel_style(Color.TRANSPARENT, GOLD)
	focus.shadow_size = 0
	focus.set_corner_radius_all(4)
	result.set_stylebox("focus", "Button", focus)
	result.set_stylebox("focus", "LineEdit", focus)
	var field := _make_panel_style(Color("#0b1420"), Color("#37465a"))
	field.shadow_size = 0
	result.set_stylebox("normal", "LineEdit", field)
	result.set_color("font_color", "Button", PAPER)
	result.set_color("font_hover_color", "Button", Color.WHITE)
	result.set_color("font_pressed_color", "Button", GOLD)
	result.set_color("font_color", "LineEdit", PAPER)
	result.set_color("font_placeholder_color", "LineEdit", Color("#a3afbf"))
	result.set_stylebox("background", "ProgressBar", _make_bar_style(Color("#263344")))
	result.set_color("font_color", "ProgressBar", Color.WHITE)
	return result


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F12:
			_toggle_win(win_cheats)
			get_viewport().set_input_as_handled()
			return
		if cheat_input != null and cheat_input.has_focus():
			if event.keycode == KEY_ESCAPE:
				cheat_input.release_focus()
			return
		if event.alt_pressed:
			match event.keycode:
				KEY_A: _toggle_win(win_stats)
				KEY_E: _toggle_win(win_inv)
				KEY_Q: _toggle_win(win_equip)
				KEY_S: _toggle_win(win_skills)
				KEY_P: _toggle_win(win_pets)
				KEY_J: _toggle_win(win_journal)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SLASH or event.keycode == KEY_QUOTELEFT:
			if cheat_input != null:
				cheat_input.grab_focus()
				if event.keycode == KEY_SLASH:
					cheat_input.text = "@"
					cheat_input.caret_column = 1
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			for w in [win_stats, win_inv, win_equip, win_skills, win_npc, win_story, win_journal, win_cheats, win_pets]:
				w.visible = false


func _toggle_win(w: PanelContainer) -> void:
	w.visible = not w.visible
	if w.visible:
		_refresh_all()


func _release_focus_after_click(button: BaseButton) -> void:
	button.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			button.release_focus.call_deferred()
	)


func _build_status_panel() -> void:
	var p := PanelContainer.new()
	p.position = Vector2(14, 14)
	p.custom_minimum_size = Vector2(288, 152)
	p.theme = _hud_theme
	p.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	p.add_child(vb)

	lbl_char = Label.new()
	lbl_char.add_theme_color_override("font_color", GOLD)
	lbl_char.add_theme_font_size_override("font_size", 15)
	vb.add_child(lbl_char)

	bar_hp = ProgressBar.new()
	bar_hp.custom_minimum_size = Vector2(260, 18)
	bar_hp.add_theme_stylebox_override("fill", _make_bar_style(Color("#34765f")))
	vb.add_child(bar_hp)

	bar_sp = ProgressBar.new()
	bar_sp.custom_minimum_size = Vector2(260, 16)
	bar_sp.add_theme_stylebox_override("fill", _make_bar_style(Color("#386b9e")))
	vb.add_child(bar_sp)

	var exp_row := HBoxContainer.new()
	bar_bexp = ProgressBar.new()
	bar_bexp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bexp.custom_minimum_size = Vector2(0, 5)
	bar_bexp.show_percentage = false
	bar_bexp.add_theme_stylebox_override("fill", _make_bar_style(Color(0.95, 0.78, 0.24)))
	bar_jexp = ProgressBar.new()
	bar_jexp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_jexp.custom_minimum_size = Vector2(0, 5)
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
	for pair in [["Stats", "stats"], ["Equip", "equip"], ["Items", "inv"], ["Skills", "skills"], ["Pets", "pets"], ["Journal", "journal"], ["Cheats", "cheats"]]:
		var b := Button.new()
		_release_focus_after_click(b)
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			match pair[1]:
				"stats": _toggle_win(win_stats)
				"equip": _toggle_win(win_equip)
				"inv": _toggle_win(win_inv)
				"skills": _toggle_win(win_skills)
				"pets": _toggle_win(win_pets)
				"journal": _toggle_win(win_journal)
				"cheats": _toggle_win(win_cheats)
		)
		btn_row.add_child(b)
	vb.add_child(btn_row)

	var tame_btn := Button.new()
	_release_focus_after_click(tame_btn)
	tame_btn.text = "Tame Nearby Monster (Press T)"
	tame_btn.add_theme_color_override("font_color", Color(1.0, 0.82, 0.96))
	tame_btn.pressed.connect(func():
		if player != null:
			player.try_tame_monster()
	)
	vb.add_child(tame_btn)


func _build_minimap_panel() -> void:
	var p := PanelContainer.new()
	p.theme = _hud_theme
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
	lbl_zone.add_theme_color_override("font_color", GOLD)
	lbl_zone.add_theme_font_size_override("font_size", 13)
	vb.add_child(lbl_zone)

	minimap_ctrl = Control.new()
	minimap_ctrl.custom_minimum_size = Vector2(156, 156)
	minimap_ctrl.draw.connect(_draw_minimap)
	vb.add_child(minimap_ctrl)


func _draw_minimap() -> void:
	var sz := minimap_ctrl.size
	minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0d1825"))
	for i in range(1, 6):
		var t := float(i) / 6.0
		var grid_color := Color("#283848")
		minimap_ctrl.draw_line(Vector2(sz.x * t, 0), Vector2(sz.x * t, sz.y), grid_color)
		minimap_ctrl.draw_line(Vector2(0, sz.y * t), Vector2(sz.x, sz.y * t), grid_color)
	minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color("#4b5d70"), false, 1.0)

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
		var center: Vector2 = to_map.call(player.global_position)
		minimap_ctrl.draw_circle(center, 7.0, GOLD, false, 1.0, true)
		minimap_ctrl.draw_circle(center, 3.5, Color("#fff0bb"), true, -1.0, true)


func _build_quest_tracker() -> void:
	quest_tracker = PanelContainer.new()
	quest_tracker.anchor_left = 1.0
	quest_tracker.anchor_right = 1.0
	quest_tracker.offset_left = -236
	quest_tracker.offset_right = -14
	quest_tracker.offset_top = 228
	quest_tracker.add_theme_stylebox_override("panel", _make_panel_style())
	quest_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(quest_tracker)
	quest_tracker_content = VBoxContainer.new()
	quest_tracker_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_tracker.add_child(quest_tracker_content)


func _quest_label(parent: Control, message: String, color: Color) -> void:
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _quest_objective_text(quest_id: String) -> String:
	var quest: Dictionary = GameData.QUESTS[quest_id]
	if GameState.quest_status(quest_id) == GameState.QuestStatus.READY:
		return "Ready to turn in"
	var progress: Dictionary = GameState.quest_progress[quest_id]
	var objective: Dictionary = quest["objectives"][int(progress["step"])]
	if int(objective["count"]) == 1:
		return objective["text"]
	return "%s  (%d/%d)" % [objective["text"], progress["count"], objective["count"]]


func _refresh_quests() -> void:
	_clear(quest_tracker_content)
	quest_tracker.visible = false
	for quest_id in GameState.quest_progress:
		if GameState.quest_status(quest_id) == GameState.QuestStatus.COMPLETE:
			continue
		if not quest_tracker.visible:
			_quest_label(quest_tracker_content, "QUEST OBJECTIVES", Color(0.95, 0.78, 0.42))
			quest_tracker.visible = true
		_quest_label(quest_tracker_content, GameData.QUESTS[quest_id]["title"], Color(1.0, 0.93, 0.72))
		_quest_label(quest_tracker_content, _quest_objective_text(quest_id), Color(0.84, 0.92, 1.0))
	if win_story.visible and is_instance_valid(story_npc):
		_refresh_story()
	_refresh_journal()


func _refresh_journal() -> void:
	_clear(journal_vbox)
	var gold := Color(1.0, 0.89, 0.54)
	var blue := Color(0.84, 0.92, 1.0)
	var green := Color(0.68, 0.92, 0.74)
	var muted := Color(0.65, 0.70, 0.80)
	_quest_label(journal_vbox, "ACTIVE QUESTS", gold)
	var has_active := false
	for quest_id in GameData.QUESTS:
		var status := GameState.quest_status(quest_id)
		if status != GameState.QuestStatus.ACTIVE and status != GameState.QuestStatus.READY:
			continue
		has_active = true
		var quest: Dictionary = GameData.QUESTS[quest_id]
		var progress: Dictionary = GameState.quest_progress[quest_id]
		var step := int(progress["step"])
		_quest_label(journal_vbox, quest["title"], Color.WHITE)
		for i in range(quest["objectives"].size()):
			var objective: Dictionary = quest["objectives"][i]
			var count := int(objective["count"])
			var prefix := "✓" if i < step else ("▸" if i == step else "·")
			var current := count if i < step else (int(progress["count"]) if i == step else 0)
			var text := "%s  %s" % [prefix, objective["text"]]
			if count > 1:
				text += "  (%d/%d)" % [current, count]
			_quest_label(journal_vbox, text, blue if i == step else muted)
		if status == GameState.QuestStatus.READY:
			_quest_label(journal_vbox, "Ready to turn in", green)
	if not has_active:
		_quest_label(journal_vbox, "No active quests.", muted)
	journal_vbox.add_child(HSeparator.new())
	_quest_label(journal_vbox, "COMPLETED QUESTS", gold)
	var has_completed := false
	for quest_id in GameData.QUESTS:
		if GameState.quest_status(quest_id) != GameState.QuestStatus.COMPLETE:
			continue
		has_completed = true
		_quest_label(journal_vbox, "✓  %s" % GameData.QUESTS[quest_id]["title"], Color.WHITE)
		var outcome := GameState.quest_outcome(quest_id)
		if not outcome.is_empty():
			_quest_label(journal_vbox, outcome["outcome"], green)
	if not has_completed:
		_quest_label(journal_vbox, "No completed quests yet.", muted)


func _process(_delta: float) -> void:
	if minimap_ctrl != null:
		minimap_ctrl.queue_redraw()


func _build_hotbar() -> void:
	var p := PanelContainer.new()
	p.theme = _hud_theme
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -224
	p.offset_right = 224
	p.offset_top = -98
	p.offset_bottom = -10
	p.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(p)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	p.add_child(hb)

	for i in range(6):
		var b := Button.new()
		_release_focus_after_click(b)
		b.custom_minimum_size = Vector2(64, 64)
		b.add_theme_constant_override("icon_max_width", 32)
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


func _build_movement_controls() -> void:
	var panel := PanelContainer.new()
	panel.theme = _hud_theme
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -224
	panel.offset_right = 224
	panel.offset_top = -145
	panel.offset_bottom = -100
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(panel)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	var hint := Label.new()
	hint.text = "WASD / Click: Move    Space / Shift: Roll"
	hint.add_theme_font_size_override("font_size", 13)
	row.add_child(hint)

	var shake := CheckButton.new()
	_release_focus_after_click(shake)
	shake.text = "Camera shake"
	shake.add_theme_font_size_override("font_size", 13)
	shake.set_pressed_no_signal(GameState.camera_shake_enabled)
	shake.toggled.connect(GameState.set_camera_shake_enabled)
	row.add_child(shake)


func _build_chat_log() -> void:
	var p := PanelContainer.new()
	p.theme = _hud_theme
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = 14
	p.offset_right = 392
	p.offset_top = -158
	p.offset_bottom = -14
	p.add_theme_stylebox_override("panel", _make_panel_style(Color("#101926e8")))
	add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)

	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.add_theme_font_size_override("normal_font_size", 12)
	vb.add_child(log_box)

	var cmd_row := HBoxContainer.new()
	cmd_row.add_theme_constant_override("separation", 4)
	cheat_input = LineEdit.new()
	cheat_input.placeholder_text = "Command  ·  @help"
	cheat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cheat_input.add_theme_font_size_override("font_size", 12)
	cheat_input.text_submitted.connect(_on_cheat_submitted)
	var run_btn := Button.new()
	_release_focus_after_click(run_btn)
	run_btn.text = "Run"
	run_btn.add_theme_font_size_override("font_size", 12)
	run_btn.pressed.connect(func(): _on_cheat_submitted(cheat_input.text))
	cmd_row.add_child(cheat_input)
	cmd_row.add_child(run_btn)
	vb.add_child(cmd_row)

	_append_log("Welcome to Valkyrie Echo! Press F12 or click Cheats for GM commands, or type @help below.", Color(0.92, 0.94, 0.72))


func _on_cheat_submitted(txt: String) -> void:
	var cleaned := txt.strip_edges()
	if cleaned != "":
		GameState.execute_cheat(cleaned)
	cheat_input.text = ""
	cheat_input.release_focus()
	if win_cheats != null and win_cheats.visible:
		_refresh_cheats()


func _append_log(msg: String, col: Color) -> void:
	if log_box == null:
		return
	log_box.append_text("[color=#%s]%s[/color]\n" % [col.to_html(false), msg])


func _make_window(title: String, pos: Vector2, min_sz: Vector2, fit_content: bool = false) -> Dictionary:
	var w := PanelContainer.new()
	w.theme = _hud_theme
	w.position = pos
	w.custom_minimum_size = Vector2(min_sz.x, 0) if fit_content else min_sz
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
	t.add_theme_color_override("font_color", GOLD)
	t.add_theme_font_size_override("font_size", 15)
	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.pressed.connect(func(): w.visible = false)
	hdr.add_child(t)
	hdr.add_child(xbtn)
	root_vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(min_sz.x - 20, 0 if fit_content else min_sz.y - 54)
	root_vb.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 5)
	scroll.add_child(content)
	if fit_content:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		content.minimum_size_changed.connect(func():
			scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, min_sz.y - 54)
			w.reset_size.call_deferred()
		)

	return {"panel": w, "title": t, "content": content}


func _build_windows() -> void:
	var s := _make_window("Character Status (Alt+A)", Vector2(24, 208), Vector2(310, 340))
	win_stats = s["panel"]
	stats_vbox = s["content"]

	var e := _make_window("Equipment & Clothes Color (Alt+Q)", Vector2(348, 140), Vector2(360, 420))
	win_equip = e["panel"]
	equip_vbox = e["content"]

	var inv := _make_window("Inventory (Alt+E)", Vector2(0, 180), Vector2(320, 340))
	win_inv = inv["panel"]
	inv_vbox = inv["content"]

	var sk := _make_window("Skill Tree (Alt+S)", Vector2(0, 80), Vector2(330, 340))
	win_skills = sk["panel"]
	skills_vbox = sk["content"]
	win_stats.resized.connect(_layout_character_panels)
	win_skills.resized.connect(_layout_character_panels)
	_layout_character_panels()

	var npc := _make_window("NPC", Vector2(430, 120), Vector2(400, 380))
	win_npc = npc["panel"]
	npc_title = npc["title"]
	npc_vbox = npc["content"]

	var story := _make_window("Story", Vector2(382, 178), Vector2(454, 366), true)
	win_story = story["panel"]
	story_title = story["title"]
	story_vbox = story["content"]

	var journal := _make_window("Quest Journal (Alt+J)", Vector2(24, 238), Vector2(353, 290), true)
	win_journal = journal["panel"]
	journal_vbox = journal["content"]

	var ch := _make_window("GM Cheat Console (F12)", Vector2(400, 90), Vector2(470, 460))
	win_cheats = ch["panel"]
	cheats_vbox = ch["content"]

	var pt := _make_window("Tamed Companion Pets (Alt+P)", Vector2(360, 120), Vector2(410, 360))
	win_pets = pt["panel"]
	pets_vbox = pt["content"]


func _layout_character_panels() -> void:
	win_skills.position.x = win_stats.position.x + win_stats.size.x + CHARACTER_PANEL_GAP
	win_inv.position.x = win_skills.position.x + win_skills.size.x + CHARACTER_PANEL_GAP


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
	lbl_zeny.text = "Crowns: %d cr   |   Stat Pts: %d   Skill Pts: %d" % [GameState.zeny, GameState.stat_points, GameState.skill_points]

	var zinfo: Dictionary = GameData.ZONES.get(GameState.current_zone, {})
	lbl_zone.text = str(zinfo.get("name", GameState.current_zone))

	# Hotbar
	for i in range(6):
		var id := GameState.hotbar[i]
		var b := hotbar_btns[i]
		if id == "":
			b.text = "[%d]" % (i + 1)
			b.icon = null
			b.tooltip_text = ""
		elif GameData.SKILLS.has(id):
			var sk: Dictionary = GameData.SKILLS[id]
			b.text = "%d: %s" % [i + 1, str(sk["name"]).left(6)]
			b.icon = load(str(sk["icon"]))
			b.tooltip_text = str(sk["name"])
		elif GameData.ITEMS.has(id):
			var it: Dictionary = GameData.ITEMS[id]
			b.text = "%d: x%d" % [i + 1, GameState.count_item(id)]
			b.icon = load(str(it["icon"]))
			b.tooltip_text = str(it["name"])

	if win_stats.visible:
		_refresh_stats()
	if win_equip.visible:
		_refresh_equip()
	if win_inv.visible:
		_refresh_inv()
	if win_skills.visible:
		_refresh_skills()
	if win_cheats != null and win_cheats.visible:
		_refresh_cheats()
	if win_pets != null and win_pets.visible:
		_refresh_pets()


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
	summary.text = "\nATK: %d   MATK: %d\nDEF: %d + %d   MDEF: %d\nHIT: %d   FLEE: %d   ASPD: %.0f\nCRIT: %.1f%%" % [
		GameState.get_atk(), GameState.get_matk(),
		GameState.get_hard_def(), GameState.get_soft_def(), GameState.get_mdef(),
		GameState.get_hit(), GameState.get_flee(), GameState.get_aspd(), GameState.get_crit()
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

	# === CLOTHES COLOR SELECTOR ===
	var sep := HSeparator.new()
	equip_vbox.add_child(sep)

	var c_hdr := Label.new()
	c_hdr.text = "Clothes Color (%s):" % GameState.outfit_color_name
	c_hdr.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
	equip_vbox.add_child(c_hdr)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	for preset in GameState.OUTFIT_COLORS:
		var pname := str(preset["name"])
		var pcol: Color = preset["color"]
		var btn := Button.new()
		btn.text = ("★ " if GameState.outfit_color_name == pname else "") + pname
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_color_override("font_color", pcol.lerp(Color.WHITE, 0.35))
		btn.pressed.connect(func(): GameState.set_outfit_color(pcol, pname))
		grid.add_child(btn)
	equip_vbox.add_child(grid)

	var custom_row := HBoxContainer.new()
	custom_row.add_theme_constant_override("separation", 6)
	var clbl := Label.new()
	clbl.text = "Custom Dye:"
	clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var picker := ColorPickerButton.new()
	picker.color = GameState.outfit_color
	picker.custom_minimum_size = Vector2(96, 28)
	picker.color_changed.connect(func(nc: Color): GameState.set_outfit_color(nc, "Custom"))
	custom_row.add_child(clbl)
	custom_row.add_child(picker)
	equip_vbox.add_child(custom_row)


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
		btn.text = "Use" if itype == "consumable" else ("Equip" if itype == "equip" else ("Slot" if itype == "card" else ("Tame" if itype == "taming" else ("Feed" if itype == "pet_food" else "Ore"))))
		btn.disabled = (itype == "ore")
		var idx := i
		var iid := str(entry["id"])
		btn.pressed.connect(func():
			if itype == "taming" and player != null:
				player.try_tame_monster(iid)
			elif itype == "pet_food":
				if GameState.active_pet_uid != -1:
					GameState.feed_pet(GameState.active_pet_uid)
				else:
					_append_log("Summon a tamed pet first (Alt+P) before feeding it!", Color(1.0, 0.72, 0.45))
			else:
				GameState.use_or_equip_item(idx)
		)
		row.add_child(lbl)
		row.add_child(btn)
		inv_vbox.add_child(row)


func _refresh_skills() -> void:
	_clear(skills_vbox)
	var shown: Array[String] = []
	for sid in GameData.CLASSES[GameState.job_id]["skills"]:
		shown.append(str(sid))
	for sid in GameState.learned_skills.keys():
		if not shown.has(str(sid)):
			shown.append(str(sid))
	for sid in shown:
		var sk: Dictionary = GameData.SKILLS[sid]
		var lv := int(GameState.learned_skills.get(sid, 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s (Lv.%d/%d) — %d SP" % [str(sk["name"]), lv, int(sk["max_lv"]), int(sk["sp"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s_key := str(sid)
		var use_btn := Button.new()
		use_btn.text = "Use"
		use_btn.disabled = lv <= 0
		use_btn.pressed.connect(func():
			if player != null:
				player.try_cast_skill(s_key)
		)
		var up := Button.new()
		up.text = "+Lv"
		up.disabled = GameState.skill_points <= 0 or lv >= int(sk["max_lv"])
		up.pressed.connect(func(): GameState.learn_skill(s_key))
		row.add_child(lbl)
		row.add_child(use_btn)
		row.add_child(up)
		skills_vbox.add_child(row)


func _refresh_cheats() -> void:
	_clear(cheats_vbox)

	var q_hdr := Label.new()
	q_hdr.text = "Quick GM Actions"
	q_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	cheats_vbox.add_child(q_hdr)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var actions := [
		["Max Level (99 / 50)", "@maxlevel"],
		["Unlock All Skills (Max)", "@allskills"],
		["Max All Stats (99)", "@maxstats"],
		["+100,000 Crowns", "@gold 100000"],
		["God Mode: %s" % ("ON" if GameState.god_mode else "OFF"), "@god"],
		["All Items, Ores & Cards", "@allitems"],
		["Tame Frost Fox Pet", "@tame lunatic"],
		["Tame Winter Direwolf Pet", "@tame direwolf"],
		["Tame Rosy Slime Pet", "@tame poring"],
		["Warp: Marina Bay (Singapore)", "@warp town"],
		["Warp: Intramuros (Philippines)", "@warp manila"],
		["Warp: Sunscorch Wastes", "@warp desert"],
		["Warp: Ashen Catacombs [Boss]", "@warp crypt"],
		["Warp: Frostpeak Glaciers [Boss]", "@warp glacier"],
		["Warp: Obsidian Caldera [Boss]", "@warp volcano"],
	]
	for pair in actions:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cmd_str := str(pair[1])
		b.pressed.connect(func():
			GameState.execute_cheat(cmd_str)
			_refresh_cheats()
		)
		grid.add_child(b)
	cheats_vbox.add_child(grid)

	var sep1 := HSeparator.new()
	cheats_vbox.add_child(sep1)

	var add_hdr := Label.new()
	add_hdr.text = "Add Custom Cheat Code (saved automatically)"
	add_hdr.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	cheats_vbox.add_child(add_hdr)

	var code_in := LineEdit.new()
	code_in.placeholder_text = "Code name (e.g. beastmode)"
	cheats_vbox.add_child(code_in)

	var cmd_in := LineEdit.new()
	cmd_in.placeholder_text = "Commands (e.g. @maxlevel; @allskills; @god; @gold 500000)"
	cheats_vbox.add_child(cmd_in)

	var add_btn := Button.new()
	add_btn.text = "Save Custom Cheat Code"
	add_btn.pressed.connect(func():
		if GameState.register_custom_cheat(code_in.text, cmd_in.text):
			code_in.text = ""
			cmd_in.text = ""
			_refresh_cheats()
	)
	cheats_vbox.add_child(add_btn)

	var sep2 := HSeparator.new()
	cheats_vbox.add_child(sep2)

	var list_hdr := Label.new()
	list_hdr.text = "Saved Custom Cheat Codes (click Run or type in chat)"
	list_hdr.add_theme_color_override("font_color", Color(0.65, 1.0, 0.72))
	cheats_vbox.add_child(list_hdr)

	for cname in GameState.custom_cheats.keys():
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s -> %s" % [str(cname), str(GameState.custom_cheats[cname])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		var run_b := Button.new()
		run_b.text = "Run"
		var c_key := str(cname)
		run_b.pressed.connect(func():
			GameState.execute_cheat(c_key)
			_refresh_cheats()
		)
		var del_b := Button.new()
		del_b.text = "✕"
		del_b.pressed.connect(func():
			GameState.remove_custom_cheat(c_key)
			_refresh_cheats()
		)
		row.add_child(lbl)
		row.add_child(run_b)
		row.add_child(del_b)
		cheats_vbox.add_child(row)


func open_npc_dialog(npc: NPCEntity) -> void:
	if GameState.quest_for_npc(npc.npc_id, GameState.current_zone).is_empty():
		_open_npc_services(npc)
	else:
		win_npc.hide()
		story_npc = npc
		win_story.show()
		_refresh_story()


func close_npc_dialog() -> void:
	win_npc.hide()
	win_story.hide()
	story_npc = null


func _refresh_story() -> void:
	var npc := story_npc
	var zone_id := GameState.current_zone
	var quest_id := GameState.quest_for_npc(npc.npc_id, zone_id)
	if quest_id.is_empty():
		close_npc_dialog()
		return
	var quest: Dictionary = GameData.QUESTS[quest_id]
	var status := GameState.quest_status(quest_id)
	var choices: Dictionary = quest.get("choices", {})
	story_title.text = npc.npc_name
	_clear(story_vbox)
	var gold := Color(1.0, 0.89, 0.54)
	var white := Color(0.94, 0.94, 0.98)
	_quest_label(story_vbox, quest["title"], gold)
	match status:
		GameState.QuestStatus.AVAILABLE:
			_quest_label(story_vbox, quest["offer"], white)
			if choices.is_empty():
				_quest_label(story_vbox, "Reward: " + GameState.quest_reward_text(quest_id), gold)
			_add_story_button("Accept quest", func(): GameState.accept_quest(quest_id, npc.npc_id, zone_id))
		GameState.QuestStatus.ACTIVE:
			_quest_label(story_vbox, quest["ongoing"], white)
			_quest_label(story_vbox, _quest_objective_text(quest_id), Color(0.84, 0.92, 1.0))
		GameState.QuestStatus.READY:
			_quest_label(story_vbox, quest["turn_in"], white)
			if choices.is_empty():
				_quest_label(story_vbox, "Reward: " + GameState.quest_reward_text(quest_id), gold)
				_add_story_button("Turn in quest", func(): GameState.turn_in_quest(quest_id, npc.npc_id, zone_id))
			else:
				for id in choices:
					var choice_id: String = id
					_add_story_button(choices[id]["label"], func(): GameState.turn_in_quest(quest_id, npc.npc_id, zone_id, choice_id))
					_quest_label(story_vbox, GameState.quest_reward_text(quest_id, choice_id), gold)
		GameState.QuestStatus.COMPLETE:
			var choice_id: String = GameState.quest_progress[quest_id].get("choice", "")
			var outcome := GameState.quest_outcome(quest_id)
			_quest_label(story_vbox, quest["completed"] if outcome.is_empty() else outcome["dialogue"], white)
			_quest_label(story_vbox, "Reward received:\n" + GameState.quest_reward_text(quest_id, choice_id), gold)

	_add_story_button("Guild services", func(): _open_npc_services(npc))


func _add_story_button(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	story_vbox.add_child(button)


func _open_npc_services(npc: NPCEntity) -> void:
	win_story.hide()
	win_npc.visible = true
	npc_title.text = npc.npc_name
	_clear(npc_vbox)

	match npc.role:
		"story":
			var dialogue := npc.dialogue
			if npc.npc_id == "plaza_lamplighter":
				match GameState.quest_status("intramuros_lanterns"):
					GameState.QuestStatus.AVAILABLE:
						if GameState.quest_for_npc("kafra", "manila") == "intramuros_lanterns":
							dialogue = "Speak with the Intramuros Guide if you're looking to help in the plaza."
						else:
							dialogue = "I light these lanterns every evening so travelers can find their way through the plaza."
					GameState.QuestStatus.READY, GameState.QuestStatus.COMPLETE:
						dialogue = "Thanks for looking after the plaza, Wayfarer."
			_quest_label(npc_vbox, dialogue, Color(0.94, 0.94, 0.98))
		"job":
			var intro := Label.new()
			intro.text = "Choose your First Class path in Aethelgard!\nYou will receive a starter class weapon and core skills."
			intro.autowrap_mode = TextServer.AUTOWRAP_WORD
			npc_vbox.add_child(intro)
			for pair in [
				["Become Swordsman (Melee Tank/DPS — Bash, Magnum Break)", "swordsman"],
				["Become Mage (Elemental Caster — Fire/Cold Bolt, Storm Gust)", "mage"],
				["Become Archer (Ranged High-ASPD — Double Strafe, Arrow Shower)", "archer"],
				["Become Assassin (Crit/Shadow — Venom Fang, Shadow Flurry, Crimson Tempest)", "assassin"],
				["Become Paladin (Holy Vanguard — Holy Smite, Sanctuary Light, Grand Judgement)", "paladin"],
				["Become Berserker (Heavy Greataxe — Skull Cleave, Whirlwind, Earthshaker)", "berserker"],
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
			if not GameState.quest_for_npc(npc.npc_id, GameState.current_zone).is_empty():
				var story_button := Button.new()
				story_button.text = "Story dialogue"
				story_button.pressed.connect(func(): open_npc_dialog(npc))
				npc_vbox.add_child(story_button)
			var intro := Label.new()
			intro.text = "Welcome to the Wayfarer Guild! How may I assist you?"
			npc_vbox.add_child(intro)
			var b_heal := Button.new()
			b_heal.text = "Full HP / SP Recovery (Free)"
			b_heal.pressed.connect(func():
				GameState.hp = GameState.get_max_hp()
				GameState.sp = GameState.get_max_sp()
				GameState.emit_signal("stats_changed")
				AudioManager.play_sfx("sfx_cast")
				_append_log("Guild Steward restored your HP & SP to full!", Color(0.5, 1.0, 0.7))
			)
			npc_vbox.add_child(b_heal)
			for wpair in [
				["Warp -> Intramuros — Manila Plaza (Philippines)", "manila", Vector3(0, 0, 12)],
				["Warp -> Aurelia Plains (Lv 1-12)", "meadow", Vector3(0, 0, -18)],
				["Warp -> Elderglen Forest (Lv 12-28)", "woods", Vector3(-18, 0, 0)],
				["Warp -> Sunscorch Wastes (Lv 20-36)", "desert", Vector3(18, 0, 0)],
				["Warp -> Ashen Catacombs [Boss] (Lv 26-50)", "crypt", Vector3(0, 0, 18)],
				["Warp -> Frostpeak Glaciers [Boss] (Lv 32-55)", "glacier", Vector3(-18, 0, 0)],
				["Warp -> Obsidian Caldera [Boss] (Lv 45-65)", "volcano", Vector3(0, 0, 18)],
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
			intro.text = "Master Borin's Forge — Refine equipped gear (+1 to +10).\nSafe limit: +4. Uses Sunsteel Ore (Weapon) or Moonstone Ore (Armor)."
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
			intro.text = "Marina Bay Shoppes & Armory (Your Crowns: %d cr)" % GameState.zeny
			npc_vbox.add_child(intro)
			for iid in [
				"red_potion", "blue_potion", "taming_collar", "golden_taming_orb", "pet_treat", "oridecon", "elunium",
				"bastard_sword", "claymore", "sunblade", "paladin_mace", "seraph_greatsword",
				"shadow_katar", "eclipse_blades",
				"iron_battleaxe", "bloodreaver_axe", "titan_cleaver",
				"arc_wand", "frostfire_staff", "astral_scepter",
				"hunter_bow", "windrunner_bow", "phoenix_longbow",
				"chain_mail", "aegis_plate", "shadow_cloak",
				"buckler", "dragon_buckler", "winged_circlet", "frost_crown"
			]:
				var it: Dictionary = GameData.ITEMS[iid]
				var b := Button.new()
				b.text = "Buy %s — %d cr" % [str(it["name"]), int(it["price"])]
				var item_key := str(iid)
				b.pressed.connect(func():
					if GameState.buy_item(item_key):
						_append_log("Purchased %s!" % str(it["name"]), Color(0.75, 1.0, 0.72))
						open_npc_dialog(npc)
				)
				npc_vbox.add_child(b)


func _refresh_pets() -> void:
	_clear(pets_vbox)
	var collars := GameState.count_item("taming_collar")
	var orbs := GameState.count_item("golden_taming_orb")
	var treats := GameState.count_item("pet_treat")
	var hdr := Label.new()
	hdr.text = "Collars: %d  |  Golden Orbs: %d  |  Treats: %d\nWalk near any non-boss monster and press T (or click Tame)!" % [collars, orbs, treats]
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD
	hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.96))
	pets_vbox.add_child(hdr)

	var active := GameState.get_active_pet()
	if not active.is_empty():
		var ab := Label.new()
		ab.text = "Active Companion: %s (Lv %d, Bond %d/100 — %s, +%d ATK)" % [
			str(active["nickname"]), int(active["lv"]), int(active["bond"]),
			GameState.get_pet_bond_label(int(active["bond"])), GameState.get_pet_atk_bonus()
		]
		ab.autowrap_mode = TextServer.AUTOWRAP_WORD
		ab.add_theme_color_override("font_color", Color(0.55, 1.0, 0.78))
		pets_vbox.add_child(ab)

	if GameState.tamed_pets.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "\nNo tamed pets yet! Head to Aurelia Plains, Intramuros, or any wild zone, weaken a monster, and press T to tame it."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		pets_vbox.add_child(empty_lbl)
		return

	for p in GameState.tamed_pets:
		var uid := int(p["uid"])
		var is_active := (uid == GameState.active_pet_uid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.text = "%s%s Lv.%d (%s %d)" % [
			("★ " if is_active else ""), str(p["nickname"]), int(p["lv"]),
			GameState.get_pet_bond_label(int(p["bond"])), int(p["bond"])
		]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var btn_s := Button.new()
		btn_s.text = "Dismiss" if is_active else "Summon"
		btn_s.pressed.connect(func():
			if is_active:
				GameState.dismiss_pet()
			else:
				GameState.summon_pet(uid)
		)
		row.add_child(btn_s)

		var btn_f := Button.new()
		btn_f.text = "Feed"
		btn_f.pressed.connect(func(): GameState.feed_pet(uid))
		row.add_child(btn_f)

		var btn_r := Button.new()
		btn_r.text = "Release"
		btn_r.pressed.connect(func(): GameState.release_pet(uid))
		row.add_child(btn_r)
		pets_vbox.add_child(row)
