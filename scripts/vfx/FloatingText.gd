class_name FloatingText
extends Label3D

var vel: Vector3 = Vector3(0, 2.4, 0)
var life: float = 0.95
var max_life: float = 0.95


static func spawn(parent: Node3D, world_pos: Vector3, msg: String, color: Color = Color.WHITE, font_sz: int = 38, is_crit: bool = false) -> void:
	var ft := FloatingText.new()
	ft.text = ("★ " + msg + "!") if is_crit else msg
	ft.modulate = color
	ft.font_size = font_sz + (14 if is_crit else 0)
	ft.outline_size = 10
	ft.outline_modulate = Color(0.08, 0.05, 0.12, 0.95)
	ft.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ft.no_depth_test = true
	ft.position = world_pos + Vector3(randf_range(-0.45, 0.45), 1.85, randf_range(-0.3, 0.3))
	ft.vel = Vector3(randf_range(-0.6, 0.6), 3.1 if is_crit else 2.2, randf_range(-0.4, 0.4))
	parent.add_child(ft)


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	position += vel * delta
	vel.y -= 3.2 * delta
	var ratio := clampf(life / max_life, 0.0, 1.0)
	modulate.a = ratio
	outline_modulate.a = ratio * 0.95
