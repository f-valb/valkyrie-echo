class_name NPCEntity
extends Node3D

var npc_id: String = "kafra"
var npc_name: String = "Guild Steward"
var role: String = "kafra"
var dialogue: String = ""
var sprite: RiggedCharacter3D


func setup(data: Dictionary) -> void:
	npc_id = str(data["id"])
	npc_name = str(data["name"])
	role = str(data["role"])
	dialogue = str(data.get("dialogue", ""))
	position = data["pos"]

	sprite = RiggedCharacter3D.new()
	match role:
		"kafra":
			sprite.setup_glb("res://assets/models3d/characters/Mage.glb", 0.92, "mage", Color(0.86, 0.94, 1.0))
		"refine", "blacksmith":
			sprite.setup_glb("res://assets/models3d/characters/Barbarian.glb", 1.02, "melee", Color(1.0, 0.92, 0.86))
		"shop", "merchant":
			sprite.setup_glb("res://assets/models3d/characters/Rogue.glb", 0.92, "melee", Color(1.0, 0.96, 0.88))
		_:
			sprite.setup_glb("res://assets/models3d/characters/Knight.glb", 1.02, "melee", Color(1.0, 0.95, 0.85))
	sprite.facing_vec = Vector3(0, 0, 1)
	add_child(sprite)

	var lbl := Label3D.new()
	lbl.text = npc_name
	lbl.position = Vector3(0, 2.75, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.pixel_size = 0.0085
	lbl.outline_size = 10
	lbl.modulate = Color(0.58, 0.92, 1.0)
	add_child(lbl)

	var badge := Label3D.new()
	badge.text = "[Click to Talk]"
	badge.position = Vector3(0, 2.38, 0)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.font_size = 24
	badge.pixel_size = 0.008
	badge.outline_size = 8
	badge.modulate = Color(1.0, 0.92, 0.55)
	add_child(badge)
