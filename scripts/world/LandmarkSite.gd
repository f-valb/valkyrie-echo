extends Node3D

const DISCOVERY_RADIUS := 2.5

var _landmark_id: String
var _player: Node3D


func _init(landmark_id: String, site_position: Vector3, player: Node3D) -> void:
	_landmark_id = landmark_id
	position = site_position
	_player = player


func _ready() -> void:
	var marker := Label3D.new()
	marker.text = "◇\nUncharted landmark"
	marker.position.y = 1.5
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate = Color("#ffdda1")
	marker.font_size = 24
	marker.outline_size = 8
	add_child(marker)


func _physics_process(_delta: float) -> void:
	if is_queued_for_deletion() or not is_instance_valid(_player):
		return
	if global_position.distance_squared_to(_player.global_position) <= DISCOVERY_RADIUS * DISCOVERY_RADIUS:
		if GameState.discover_landmark(_landmark_id):
			queue_free()
