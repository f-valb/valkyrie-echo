class_name WarpPortal
extends Node3D

var dest_zone: String = "meadow"
var dest_spawn: Vector3 = Vector3.ZERO
var label_text: String = "Warp Portal"
var cooldown: float = 1.0


func setup(p_dest_zone: String, p_dest_spawn: Vector3, p_label: String, p_color: Color = Color(0.28, 0.78, 1.0),
		soft_column: bool = false) -> void:
	dest_zone = p_dest_zone
	dest_spawn = p_dest_spawn
	label_text = p_label

	# Spinning ground rune circle
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.6, 3.6)
	ring.mesh = q
	ring.rotation_degrees.x = -90.0
	ring.position.y = 0.06
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/magic_circle.gdshader")
	rmat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	rmat.set_shader_parameter("rune_color", p_color)
	rmat.set_shader_parameter("spin_speed", 1.1)
	ring.material_override = rmat
	add_child(ring)

	# Iconic RO vertical swirling light pillar
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.25
	cyl.height = 4.2
	cyl.cap_top = false
	cyl.cap_bottom = false
	pillar.mesh = cyl
	pillar.position.y = 2.1
	var pmat := ShaderMaterial.new()
	pmat.shader = load("res://shaders/warp_portal.gdshader")
	pmat.set_shader_parameter("portal_color", p_color)
	pmat.set_shader_parameter("soft_column", soft_column)
	pillar.material_override = pmat
	add_child(pillar)

	# Dynamic glow light
	var light := OmniLight3D.new()
	light.light_color = p_color
	light.light_energy = 0.65 if soft_column else 2.2
	light.omni_range = 4.8 if soft_column else 8.0
	light.position.y = 1.6
	add_child(light)

	# Floating destination sign
	var lbl := Label3D.new()
	lbl.text = "❖ " + label_text
	lbl.position = Vector3(0, 3.4, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.outline_size = 8
	lbl.modulate = Color(0.85, 0.96, 1.0)
	add_child(lbl)


func _process(delta: float) -> void:
	if cooldown > 0.0:
		cooldown -= delta
