class_name NPCEntity
extends Node3D

var npc_id: String = "kafra"
var npc_name: String = "Kafra Staff"
var role: String = "kafra"
var sprite: HD2DSprite


func setup(data: Dictionary) -> void:
	npc_id = str(data["id"])
	npc_name = str(data["name"])
	role = str(data["role"])
	position = data["pos"]

	sprite = HD2DSprite.new()
	var base := "res://assets/sprites/npcs/%s" % npc_id
	sprite.setup(base + ".png", base + "_normal.png", 4, 8, 2.2)
	sprite.facing_vec = Vector3(0, 0, 1)
	add_child(sprite)

	var lbl := Label3D.new()
	lbl.text = npc_name
	lbl.position = Vector3(0, 2.65, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.pixel_size = 0.0085
	lbl.outline_size = 10
	lbl.modulate = Color(0.58, 0.92, 1.0)
	add_child(lbl)

	var badge := Label3D.new()
	badge.text = "[Click to Talk]"
	badge.position = Vector3(0, 2.26, 0)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.font_size = 24
	badge.pixel_size = 0.008
	badge.outline_size = 8
	badge.modulate = Color(1.0, 0.92, 0.55)
	add_child(badge)
