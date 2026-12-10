extends CanvasLayer

const GOLD := Color("#f1ce8e")
const PAPER := Color("#f2ece0")
const MUTED := Color("#a0b3c1")
const TEAL := Color("#96e0ce")

var _overlay: ColorRect
var _counter: Label
var _toast: PanelContainer
var _toast_text: Label
var _toast_timer: Timer
var _cards: Dictionary = {}
var _landmark_labels: Dictionary = {}


func _ready() -> void:
	layer = 5
	var shortcut := Button.new()
	shortcut.text = "◇   World Atlas   [M]"
	shortcut.add_theme_color_override("font_color", GOLD)
	shortcut.position.y = 14
	shortcut.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	shortcut.grow_horizontal = Control.GROW_DIRECTION_BOTH
	shortcut.position.y = 14
	shortcut.pressed.connect(_toggle)
	add_child(shortcut)

	_overlay = ColorRect.new()
	_overlay.color = Color(0.021, 0.039, 0.061, 0.72)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.hide()
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 904
	panel.add_theme_stylebox_override("panel", _frame(Color("#101e2a"), Color("#847052"), 22))
	center.add_child(panel)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 12)
	panel.add_child(contents)

	var header := HBoxContainer.new()
	contents.add_child(header)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	heading.add_child(_label("W A Y F A R E R   G U I L D   /   F I E L D   C H A R T", 12, GOLD))
	heading.add_child(_label("World Atlas", 35, PAPER))
	var close := Button.new()
	close.text = "Close  [M]"
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(_toggle)
	header.add_child(close)

	contents.add_child(_label("Visit a zone once to unlock atlas travel. Approach uncharted sites to record landmarks.", 15, MUTED))
	contents.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	contents.add_child(grid)
	for zone_id in GameData.ZONES:
		_build_card(grid, zone_id)

	var footer := HBoxContainer.new()
	contents.add_child(footer)
	_counter = _label("", 14, GOLD)
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_counter)
	footer.add_child(_label("◇  Uncharted     ◆  Discovered", 14, MUTED))
	_build_toast()
	GameState.landmark_discovered.connect(_on_landmark_discovered)


func _build_card(grid: GridContainer, zone_id: String) -> void:
	var zone: Dictionary = GameData.ZONES[zone_id]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	card.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	var title := _label(zone["name"], 18, PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var travel := Button.new()
	travel.custom_minimum_size.x = 92
	travel.pressed.connect(_travel.bind(zone_id))
	top.add_child(travel)
	rows.add_child(_label(zone["subtitle"], 13, MUTED))
	for landmark_id in GameData.LANDMARKS:
		if GameData.LANDMARKS[landmark_id]["zone"] == zone_id:
			var landmark := _label("", 14, MUTED)
			rows.add_child(landmark)
			_landmark_labels[landmark_id] = landmark
	_cards[zone_id] = {"panel": card, "travel": travel}


func _build_toast() -> void:
	var toast_anchor := CenterContainer.new()
	toast_anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast_anchor.position.y = 49
	toast_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_anchor)
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_stylebox_override("panel", _frame(Color("#142c33"), GOLD, 10))
	toast_anchor.add_child(_toast)
	_toast_text = _label("", 16, GOLD)
	_toast.add_child(_toast_text)
	_toast.hide()
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(_toast.hide)
	add_child(_toast_timer)


func _unhandled_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_M and not event.alt_pressed and not event.ctrl_pressed and not event.meta_pressed:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		_toggle()
	elif event.keycode == KEY_ESCAPE and _overlay.visible:
		_toggle()
	else:
		return
	get_viewport().set_input_as_handled()


func _toggle() -> void:
	_overlay.visible = not _overlay.visible
	if _overlay.visible:
		_refresh()


func _refresh() -> void:
	_counter.text = "%d / %d landmarks charted" % [GameState.discovered_landmarks.size(), GameData.LANDMARKS.size()]
	for zone_id in _cards:
		var current: bool = zone_id == GameState.current_zone
		var unlocked := GameState.visited_zones.has(zone_id)
		var card: PanelContainer = _cards[zone_id]["panel"]
		var travel: Button = _cards[zone_id]["travel"]
		card.add_theme_stylebox_override("panel", _frame(
			Color("#1a3440") if current else Color("#172734"),
			TEAL if current else Color("#3a4b55"), 10))
		travel.disabled = current or not unlocked
		travel.text = "Here" if current else ("Travel" if unlocked else "Locked")
		travel.tooltip_text = "Visit this zone first to unlock travel." if not unlocked else ""
	for landmark_id in _landmark_labels:
		var label: Label = _landmark_labels[landmark_id]
		var discovered := GameState.discovered_landmarks.has(landmark_id)
		label.text = "◆  " + GameData.LANDMARKS[landmark_id]["name"] if discovered else "◇  ???"
		label.add_theme_color_override("font_color", GOLD if discovered else MUTED)


func _travel(zone_id: String) -> void:
	if GameState.request_atlas_travel(zone_id):
		_overlay.hide()
		AudioManager.play_sfx("sfx_warp")


func _on_landmark_discovered(landmark_id: String) -> void:
	_toast_text.text = "◆  Landmark discovered · " + GameData.LANDMARKS[landmark_id]["name"]
	_toast.show()
	_toast_timer.start(4.0)
	if _overlay.visible:
		_refresh()


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _frame(fill: Color, border: Color, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = padding
	style.content_margin_top = padding
	style.content_margin_right = padding
	style.content_margin_bottom = padding
	return style
