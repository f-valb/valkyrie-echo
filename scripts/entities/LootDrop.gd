class_name LootDrop
extends Node3D

var item_id: String = "red_potion"
var is_card: bool = false
var bob_t: float = 0.0
var picked_up: bool = false


func setup(p_item_id: String, pos: Vector3) -> void:
	item_id = p_item_id
	var item_def: Dictionary = GameData.ITEMS.get(item_id, {})
	is_card = str(item_def.get("type", "")) == "card"
	position = pos + Vector3(randf_range(-1.1, 1.1), 0.0, randf_range(-1.1, 1.1))

	# Floating icon quad
	var quad_node := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.85, 0.85) if not is_card else Vector2(1.1, 1.1)
	quad_node.mesh = q
	quad_node.position.y = 0.55
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(str(item_def.get("icon", "res://assets/icons/red_potion.png")))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_node.material_override = mat
	add_child(quad_node)

	# Nameplate
	var lbl := Label3D.new()
	lbl.text = str(item_def.get("name", item_id))
	lbl.position.y = 1.25
	lbl.font_size = 22 if not is_card else 28
	lbl.outline_size = 6
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.86, 0.25) if is_card else Color(0.95, 0.96, 1.0)
	add_child(lbl)

	# Iconic RO rare Card drop beam!
	if is_card:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.32
		cyl.bottom_radius = 0.45
		cyl.height = 5.5
		cyl.cap_top = false
		cyl.cap_bottom = false
		beam.mesh = cyl
		beam.position.y = 2.75
		var bmat := ShaderMaterial.new()
		bmat.shader = load("res://shaders/warp_portal.gdshader")
		bmat.set_shader_parameter("portal_color", Color(1.0, 0.78, 0.22, 0.95))
		beam.material_override = bmat
		add_child(beam)

		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.28)
		l.light_energy = 3.0
		l.omni_range = 7.0
		l.position.y = 1.2
		add_child(l)


func _process(delta: float) -> void:
	bob_t += delta * 3.2
	position.y = absf(sin(bob_t)) * 0.16
