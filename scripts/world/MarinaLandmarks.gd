extends RefCounted


static func facade() -> StandardMaterial3D:
	const WIDTH := 256
	const HEIGHT := 384
	var albedo := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var emission := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var column := x >> 4
			@warning_ignore("integer_division")
			var floor_index := y / 12
			var frame := x % 16 < 2 or y % 12 < 2
			var lit := (73 * column + 37 * floor_index + column * floor_index) % 23 < 4
			var blue := Color("#376a82").lerp(Color("#719aab"), float((column * 3 + floor_index * 7) % 13) / 16.0)
			if frame:
				albedo.set_pixel(x, y, Color("#a0acb0") if x % 16 == 1 else Color("#273940"))
			elif lit:
				albedo.set_pixel(x, y, Color("#c09b70"))
				emission.set_pixel(x, y, Color("#ffbb79") * (0.65 if x % 16 > 6 else 0.3))
			else:
				albedo.set_pixel(x, y, blue.lightened(float(y % 12) * 0.012))
	albedo.generate_mipmaps()
	emission.generate_mipmaps()
	var glass := _material(Color.WHITE, 0.31, 0.38)
	glass.albedo_texture = ImageTexture.create_from_image(albedo)
	glass.emission_enabled = true
	glass.emission = Color.WHITE
	glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	glass.emission_texture = ImageTexture.create_from_image(emission)
	glass.emission_energy_multiplier = 0.45
	return glass


static func tower(root: Node3D, origin: Vector3, height: float, glass: Material, steel: Material) -> void:
	var curtain := _surface()
	var bands := _surface()
	var section := PackedVector2Array([Vector2(-1, 0.65), Vector2(-0.78, 1), Vector2(0.78, 1), Vector2(1, 0.65),
		Vector2(1, -0.65), Vector2(0.78, -1), Vector2(-0.78, -1), Vector2(-1, -0.65)])
	for floor_index in range(32):
		var low := floor_index / 32.0
		var high := (floor_index + 1) / 32.0
		for i in range(section.size()):
			var j := (i + 1) % section.size()
			var a := _tower_point(section[i], low, height)
			var b := _tower_point(section[j], low, height)
			var c := _tower_point(section[j], high, height)
			var d := _tower_point(section[i], high, height)
			var width := 1.0 if i == 1 or i == 5 else 0.375
			_quad(curtain, a, b, c, d, Vector2(0, 1.0 - low), Vector2(width, 1.0 - high))
			if floor_index % 4 == 0:
				var outward := Vector3(a.x + b.x, 0, a.z + b.z).normalized() * 0.045
				_quad(bands, a + outward, b + outward, b + outward + Vector3.UP * 0.048, a + outward + Vector3.UP * 0.048)
	_finish(root, curtain, glass, origin)
	_finish(root, bands, steel, origin)


static func _tower_point(p: Vector2, t: float, height: float) -> Vector3:
	return Vector3(p.x * (1.15 + t * 0.41) - 0.30 * t, t * height,
		p.y * (0.96 + 0.14 * sin(PI * t)) - 0.48 * pow(1.0 - t, 2.3))


static func wheel(root: Node3D, origin: Vector3) -> void:
	var frame := _surface()
	var cables := _surface()
	var cabins := _surface()
	var glazing := _surface()
	const SEGMENTS := 48
	for i in range(SEGMENTS):
		var a := TAU * i / SEGMENTS
		var b := TAU * (i + 1) / SEGMENTS
		var front := _wheel_point(a, 5.72, 0.23)
		var back := _wheel_point(a, 5.53, -0.25)
		_beam(frame, front, _wheel_point(b, 5.72, 0.23), 0.055)
		_beam(frame, back, _wheel_point(b, 5.53, -0.25), 0.047)
		_beam(frame, front, _wheel_point(b, 5.53, -0.25), 0.028)
		if i % 2 == 0:
			_beam(cables, front, Vector3(0, 0, -0.56), 0.018)
			_beam(cables, back, Vector3(0, 0, 0.55), 0.018)
			var cabin := _wheel_point(a, 5.99, 0.05)
			_beam(frame, front, cabin + Vector3.UP * 0.21, 0.037)
			_beam(cabins, cabin + Vector3.DOWN * 0.18, cabin + Vector3.UP * 0.18, 0.25, 8)
			_beam(glazing, cabin + Vector3.DOWN * 0.105, cabin + Vector3.UP * 0.10, 0.258, 8)
	_beam(frame, Vector3(0, 0, -0.82), Vector3(0, 0, 0.82), 0.42, 12)
	for side in [-1.0, 1.0]:
		_beam(frame, Vector3(side * 2.8, -8.56, 0.88), Vector3(0, 0, 0.66), 0.23, 8)
		_beam(frame, Vector3(side * 2.8, -8.56, -1.32), Vector3(0, 0, -0.71), 0.20, 8)
	_finish(root, frame, _material(Color("#9aadb5"), 0.38, 0.44), origin)
	_finish(root, cables, _material(Color("#536b79"), 0.45, 0.5), origin)
	_finish(root, cabins, _material(Color("#e0b981"), 0.27, 0.42), origin)
	_finish(root, glazing, _material(Color("#30697d"), 0.4, 0.24), origin)


static func _wheel_point(angle: float, radius: float, depth: float) -> Vector3:
	return Vector3(cos(angle) * radius, sin(angle) * radius, depth)


static func gardens(root: Node3D) -> void:
	var frame := _surface()
	var vines := _surface()
	var petals := _surface()
	var glass := _surface()
	for origin in [Vector3(19.5, -0.4, -33), Vector3(24, -0.4, -36.5), Vector3(22, -0.4, -28.5), Vector3(27, -0.4, -31)]:
		_supertree(frame, vines, petals, origin)
	_dome(frame, glass, Vector3(3.8, -0.30, -24.5), Vector3(2.1, 1.85, 1.65))
	_dome(frame, glass, Vector3(16.3, -0.35, -27.0), Vector3(3.5, 2.75, 2.0))
	_dome(frame, glass, Vector3(21.7, -0.35, -25.6), Vector3(2.25, 2.93, 1.85))
	_finish(root, frame, _material(Color("#9aa8a4"), 0.39, 0.43))
	_finish(root, vines, _material(Color("#345544"), 0.04, 0.65))
	_finish(root, petals, _material(Color("#935368"), 0.30, 0.48))
	var pane := _material(Color(0.24, 0.55, 0.66, 0.60), 0.33, 0.23)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_finish(root, glass, pane)


static func _dome(frame: SurfaceTool, glass: SurfaceTool, origin: Vector3, size: Vector3) -> void:
	const RIBS := 24
	const ROWS := 12
	for row in range(ROWS):
		var v := row / float(ROWS)
		var next := (row + 1) / float(ROWS)
		for i in range(RIBS):
			var u := TAU * i / RIBS
			var end := TAU * (i + 1) / RIBS
			var a := origin + _shell(u, v, size)
			var b := origin + _shell(end, v, size)
			var c := origin + _shell(end, next, size)
			var d := origin + _shell(u, next, size)
			_quad(glass, b, a, d, c, Vector2(i / float(RIBS), v), Vector2((i + 1.0) / RIBS, next))
			_beam(frame, a, d, 0.032 if i % 3 == 0 else 0.017)
			if row % 2 == 0:
				_beam(frame, a, b, 0.023 if row > 0 else 0.07)


static func _shell(angle: float, elevation: float, size: Vector3) -> Vector3:
	var t := elevation * (PI * 0.5 - 0.004)
	return Vector3(cos(angle) * cos(t), sin(t), sin(angle) * cos(t)) * size


static func _supertree(frame: SurfaceTool, vines: SurfaceTool, petals: SurfaceTool, origin: Vector3) -> void:
	const SIDES := 16
	var heights := [0.0, 1.05, 4.6, 6.9, 7.55, 8.3, 8.9, 9.18]
	var widths := [0.88, 0.71, 0.45, 0.44, 0.72, 1.47, 2.30, 2.78]
	for row in range(heights.size() - 1):
		for i in range(SIDES):
			var angle := TAU * i / SIDES
			var step := TAU / SIDES
			var a := origin + _pole(angle, heights[row], widths[row])
			var b := origin + _pole(angle + step, heights[row], widths[row])
			var c := origin + _pole(angle + step * 1.28, heights[row + 1], widths[row + 1])
			var d := origin + _pole(angle + step * 0.28, heights[row + 1], widths[row + 1])
			_beam(frame, a, d, 0.038 if row < 4 else 0.052)
			_beam(petals if row >= 4 else vines, a, c, 0.046 if row < 4 else 0.032)
			_beam(petals if row >= 4 else frame, a, b, 0.052)
			if row == heights.size() - 2:
				_beam(petals, d, c, 0.082)


static func _pole(angle: float, height: float, radius: float) -> Vector3:
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, sides: int = 4) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis)
	for i in range(sides):
		var t := TAU * i / sides
		var next := TAU * (i + 1) / sides
		var p := radius * (cos(t) * side + sin(t) * up)
		var q := radius * (cos(next) * side + sin(next) * up)
		_quad(st, a + q, a + p, b + p, b + q)
		if sides >= 8:
			_triangle(st, a, a + p, a + q)
			_triangle(st, b, b + q, b + p)


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_smooth_group(-1)
	st.set_uv(Vector2(0.5, 0.5))
	st.add_vertex(a)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(b)
	st.set_uv(Vector2.RIGHT)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		uv0 := Vector2.ZERO, uv1 := Vector2.ONE) -> void:
	st.set_smooth_group(-1)
	var uv := [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]
	var points := [a, b, c, d]
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uv[i])
		st.add_vertex(points[i])


static func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(root: Node3D, st: SurfaceTool, material: Material, origin := Vector3.ZERO) -> void:
	st.generate_normals()
	st.generate_tangents()
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	instance.position = origin
	root.add_child(instance)


static func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	SurfaceDetail.apply_finish(material, metallic > 0.25)
	return material
