extends RefCounted

const PROTECTED_MONSTERS := 8
const PROTECTION_RANGE_SQ := 100.0
const LABEL_LIMIT := 6
const PROP_FADE := 0.98

class ForegroundProp:
	var bounds: AABB
	var meshes: Array[MeshInstance3D] = []
	var mesh_bounds: Array[AABB] = []
	var mesh_inverse_transforms: Array[Transform3D] = []
	var geometry: Array[GeometryInstance3D] = []
	var base_transparency: PackedFloat32Array
	var fade: float

var _props: Array[ForegroundProp] = []


func set_world(world: Node3D) -> void:
	_props.clear()
	for node in world.get_children():
		if node.is_queued_for_deletion() or node is AtmosphereController or node is WarpPortal:
			continue
		var prop := ForegroundProp.new()
		_collect_geometry(node, prop)
		if not prop.meshes.is_empty():
			_props.append(prop)


func _collect_geometry(node: Node, prop: ForegroundProp) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var local_bounds: AABB = node.get_aabb()
		var world_bounds: AABB = node.global_transform * local_bounds
		# Walkable surfaces should never disappear under the player.
		if world_bounds.end.y > 0.55 and world_bounds.size.y > 0.15:
			prop.bounds = world_bounds if prop.meshes.is_empty() else prop.bounds.merge(world_bounds)
			prop.meshes.append(node)
			prop.mesh_bounds.append(local_bounds)
			prop.mesh_inverse_transforms.append(node.global_transform.affine_inverse())
	if node is GeometryInstance3D:
		prop.geometry.append(node)
		prop.base_transparency.append(node.transparency)
	for child in node.get_children():
		_collect_geometry(child, prop)


func update(camera: Camera3D, player: Node3D, delta: float) -> void:
	var viewport_rect := camera.get_viewport().get_visible_rect()
	var player_body := _body_rect(camera, player.global_position, 2.0, 0.65)
	var bodies: Array[Rect2] = [player_body]
	var candidates: Array[Dictionary] = []
	var selected = player.get("target_monster")
	for node in player.get_tree().get_nodes_in_group("monsters"):
		var mob := node as MonsterEntity
		if mob == null or mob.is_queued_for_deletion() or not mob.is_alive():
			continue
		var boss: bool = mob.data.get("is_mvp", false)
		var height := 4.1 if boss else 1.9
		var width := 1.15 if boss else 0.65
		var body := _body_rect(camera, mob.global_position, height, width)
		if viewport_rect.intersects(body):
			bodies.append(body)
		candidates.append({
			"mob": mob, "body": body, "height": height, "width": width,
			"distance": player.global_position.distance_squared_to(mob.global_position),
			"priority": 0 if mob == selected else (1 if boss else 2),
		})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.distance != b.distance:
			return a.distance < b.distance
		return a.mob.get_instance_id() < b.mob.get_instance_id())

	var endpoints := PackedVector3Array()
	_append_sightlines(endpoints, camera, player.global_position, 2.0, 0.65)
	var masks := PackedVector4Array()
	masks.resize(PROTECTED_MONSTERS + 1)
	masks[0] = _effect_mask(player_body, viewport_rect)
	var mask_index := 1
	for candidate in candidates:
		if candidate.distance > PROTECTION_RANGE_SQ or mask_index == masks.size():
			break
		if not viewport_rect.intersects(candidate.body):
			continue
		_append_sightlines(endpoints, camera, candidate.mob.global_position, candidate.height, candidate.width)
		masks[mask_index] = _effect_mask(candidate.body, viewport_rect)
		mask_index += 1
	_update_foreground(camera.global_position, endpoints, delta)
	for effect in player.get_tree().get_nodes_in_group("combat_clarity_vfx"):
		var material: ShaderMaterial = effect.material_override
		material.set_shader_parameter("actor_masks", masks)
	_layout_labels(camera, candidates, bodies, viewport_rect, player.get("cast_bar_lbl"))


func _append_sightlines(points: PackedVector3Array, camera: Camera3D, feet: Vector3, height: float, width: float) -> void:
	var torso := feet + Vector3.UP * height * 0.56
	var side := camera.global_basis.x * width * 0.65
	points.append(torso)
	points.append(torso - side)
	points.append(torso + side)
	points.append(feet + Vector3.UP * height * 0.9)
	points.append(feet + Vector3.UP * height * 0.2)


func _update_foreground(origin: Vector3, endpoints: PackedVector3Array, delta: float) -> void:
	for prop in _props:
		var blocked := false
		for endpoint in endpoints:
			if prop.bounds.intersects_segment(origin, endpoint) == null:
				continue
			for i in range(prop.meshes.size()):
				var inverse := prop.mesh_inverse_transforms[i]
				if prop.mesh_bounds[i].intersects_segment(inverse * origin, inverse * endpoint) != null:
					blocked = true
					break
			if blocked:
				break
		var next := move_toward(prop.fade, PROP_FADE if blocked else 0.0, delta * (9.0 if blocked else 3.5))
		if next == prop.fade:
			continue
		prop.fade = next
		for i in range(prop.geometry.size()):
			prop.geometry[i].transparency = lerpf(prop.base_transparency[i], 1.0, next)


func _body_rect(camera: Camera3D, feet: Vector3, height: float, width: float) -> Rect2:
	var center := feet + Vector3.UP * height * 0.5
	if camera.is_position_behind(center):
		return Rect2()
	var side := camera.global_basis.x * width
	var crown := feet + Vector3.UP * height
	var start := camera.unproject_position(feet - side)
	return Rect2(start, Vector2.ZERO).expand(camera.unproject_position(feet + side)) \
		.expand(camera.unproject_position(crown - side)).expand(camera.unproject_position(crown + side))


func _effect_mask(body: Rect2, viewport_rect: Rect2) -> Vector4:
	var center := (body.get_center() - viewport_rect.position) / viewport_rect.size
	var radius := body.size * 0.62 / viewport_rect.size
	return Vector4(center.x, center.y, radius.x, radius.y)


func _layout_labels(camera: Camera3D, candidates: Array[Dictionary], occupied: Array[Rect2], viewport_rect: Rect2, cast_label: Label3D) -> void:
	if is_instance_valid(cast_label) and cast_label.visible and not camera.is_position_behind(cast_label.global_position):
		occupied.append(_label_rect(camera, cast_label, cast_label.global_position))
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority != b.priority:
			return a.priority < b.priority
		if a.distance != b.distance:
			return a.distance < b.distance
		return a.mob.get_instance_id() < b.mob.get_instance_id())
	var shown: Array[Label3D] = []
	var priority_rects: Array[Rect2] = []
	var shown_on_screen := 0
	for candidate in candidates:
		var priority: bool = candidate.priority < 2
		if not priority and shown_on_screen >= LABEL_LIMIT:
			break
		var label: Label3D = candidate.mob.hp_label
		var anchor: Vector3 = candidate.mob.to_global(Vector3.UP * candidate.mob.hp_label_height)
		for center in _label_centers(camera, label, anchor, priority):
			var rect := _label_rect(camera, label, center)
			if not viewport_rect.encloses(rect):
				continue
			if occupied.any(func(obstacle: Rect2) -> bool: return rect.intersects(obstacle)):
				continue
			label.global_position = center
			occupied.append(rect)
			if priority:
				priority_rects.append(rect)
			shown.append(label)
			shown_on_screen += 1
			break
		if priority and label not in shown:
			label.global_position = anchor
			if not camera.is_position_behind(anchor):
				var rect := _label_rect(camera, label, anchor)
				if viewport_rect.intersects(candidate.body) or viewport_rect.intersects(rect):
					var margin := (rect.size * 0.5).min(viewport_rect.size * 0.5)
					var center := rect.get_center().clamp(viewport_rect.position + margin, viewport_rect.end - margin)
					center.y = _stack_priority_label(rect, center, viewport_rect, priority_rects)
					label.global_position = camera.project_position(center, -camera.to_local(anchor).z)
					rect = _label_rect(camera, label, label.global_position)
					occupied.append(rect)
					priority_rects.append(rect)
					shown_on_screen += 1
			shown.append(label)
	for candidate in candidates:
		candidate.mob.hp_label.visible = candidate.mob.hp_label in shown


func _label_centers(camera: Camera3D, label: Label3D, anchor: Vector3, priority: bool) -> PackedVector3Array:
	var centers := PackedVector3Array()
	if priority:
		for step in range(4):
			var center := anchor + Vector3.UP * (float(step) * 0.45)
			if not camera.is_position_behind(center):
				centers.append(center)
	elif not camera.is_position_behind(anchor):
		var rect := _label_rect(camera, label, anchor)
		var depth := -camera.to_local(anchor).z
		centers.append(anchor)
		for row in range(3):
			for column in [0.0, -0.33, 0.33]:
				if row == 0 and column == 0.0:
					continue
				var offset := rect.size * Vector2(column, -row)
				centers.append(camera.project_position(rect.get_center() + offset, depth))
	return centers


func _stack_priority_label(rect: Rect2, center: Vector2, viewport_rect: Rect2, priority_rects: Array[Rect2]) -> float:
	var half := rect.size * 0.5
	var slots: Array[float] = [center.y]
	for placed in priority_rects:
		slots.append(placed.position.y - half.y - 1.0)
		slots.append(placed.end.y + half.y + 1.0)
	slots.sort_custom(func(a: float, b: float) -> bool: return absf(a - center.y) < absf(b - center.y))
	for y in slots:
		var slot := Rect2(Vector2(center.x, y) - half, rect.size)
		if slot.position.y < viewport_rect.position.y or slot.end.y > viewport_rect.end.y:
			continue
		if not priority_rects.any(func(placed: Rect2) -> bool: return slot.intersects(placed)):
			return y
	return center.y


func _label_rect(camera: Camera3D, label: Label3D, world_center: Vector3) -> Rect2:
	var font := label.font if label.font != null else ThemeDB.fallback_font
	var text_size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
	text_size += Vector2.ONE * float(label.outline_size * 2)
	var center := camera.unproject_position(world_center)
	var side := camera.global_basis.x * label.pixel_size
	if label.fixed_size:
		side *= absf(camera.to_local(world_center).z)
	var pixel_scale := center.distance_to(camera.unproject_position(world_center + side))
	var size := text_size * pixel_scale
	return Rect2(center - size * 0.5, size).grow(3.0)
