class_name SurfaceDetail
extends RefCounted

static var _finish_maps: Dictionary = {}
static var _terrain_maps: Dictionary = {}


static func terrain_map(surface: String, channel: int) -> Texture2D:
	if not _terrain_maps.has(surface):
		_terrain_maps[surface] = _build_terrain(surface)
	return _terrain_maps[surface][channel]


static func _build_terrain(surface: String) -> Array[Texture2D]:
	const SIDE := 256
	var noise := FastNoiseLite.new()
	noise.seed = 60322
	noise.frequency = 0.055
	var broad := noise.get_seamless_image(SIDE, SIDE)
	noise.frequency = 0.26
	var grit := noise.get_seamless_image(SIDE, SIDE)
	var albedo := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var normal := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var rough := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_L8)
	var height := PackedFloat32Array()
	height.resize(SIDE * SIDE)
	for y in range(SIDE):
		for x in range(SIDE):
			var shape := broad.get_pixel(x, y).r
			var grain := grit.get_pixel(x, y).r
			var u := TAU * x / SIDE
			var v := TAU * y / SIDE
			var depth: float
			var color: Color
			var r: float
			match surface:
				"snowpack":
					var crust := smoothstep(0.36, 0.66, shape)
					depth = crust * 0.60 + grain * 0.14
					color = Color("#a2bcce").lerp(Color("#eff5fa"), crust * 0.85 + grain * 0.15)
					r = lerpf(0.86, 0.58, crust * grain)
				"basalt":
					var fractures := absf(sin(u * 5.0 + v * 3.0 + shape * 4.0))
					var crust := smoothstep(0.07, 0.38, fractures)
					depth = crust * 0.48 + shape * 0.55 + grain * 0.18
					color = Color("#201820").lerp(Color("#695458"), crust * 0.38 + shape * 0.53)
					r = lerpf(0.93, 0.57, crust * shape)
				_:
					var ripple := sin(v * 13.0 + u * 3.0 + sin(u * 4.0) * 0.65 + shape * 1.6)
					depth = ripple * 0.19 + grain * 0.21 + shape * 0.34
					color = Color("#95613b").lerp(Color("#e3b878"), depth * 0.82 + 0.36)
					r = 0.82 + grain * 0.14
			height[y * SIDE + x] = depth
			albedo.set_pixel(x, y, color)
			rough.set_pixel(x, y, Color(r, r, r))
	for y in range(SIDE):
		for x in range(SIDE):
			var dx := height[y * SIDE + (x + 1) % SIDE] - height[y * SIDE + posmod(x - 1, SIDE)]
			var dy := height[((y + 1) % SIDE) * SIDE + x] - height[posmod(y - 1, SIDE) * SIDE + x]
			var n := Vector3(-dx * 2.0, dy * 2.0, 1.0).normalized() * 0.5 + Vector3.ONE * 0.5
			normal.set_pixel(x, y, Color(n.x, n.y, n.z))
	albedo.generate_mipmaps()
	normal.generate_mipmaps(true)
	rough.generate_mipmaps()
	return [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(normal),
		ImageTexture.create_from_image(rough)]


static func apply_finish(material: StandardMaterial3D, forged: bool) -> void:
	if not _finish_maps.has(forged):
		_finish_maps[forged] = _build_finish(forged)
	var maps: Array = _finish_maps[forged]
	if material.normal_texture == null:
		material.normal_enabled = true
		material.normal_texture = maps[0]
		material.normal_scale = 0.42 if forged else 0.28
	if material.roughness_texture == null:
		material.roughness_texture = maps[1]


static func _build_finish(forged: bool) -> Array:
	const SIDE := 128
	var normal := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var rough := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_L8)
	var height := PackedFloat32Array()
	height.resize(SIDE * SIDE)
	for y in range(SIDE):
		for x in range(SIDE):
			var u := TAU * x / SIDE
			var v := TAU * y / SIDE
			var grain := sin(u * 27.0 + sin(v * 3.0 + u * 2.0)) * sin(v * 29.0 - sin(u * 3.0))
			var broad := cos(u * 7.0 + v * 4.0) * sin(v * 9.0 - u * 3.0)
			var finish := grain * 0.15 + broad * 0.4 if forged else grain * 0.65 + broad * 0.1
			height[y * SIDE + x] = finish
			var r := (0.78 if forged else 0.91) + broad * 0.11 + grain * 0.04
			rough.set_pixel(x, y, Color(r, r, r))
	for y in range(SIDE):
		for x in range(SIDE):
			var dx := height[y * SIDE + (x + 1) % SIDE] - height[y * SIDE + posmod(x - 1, SIDE)]
			var dy := height[((y + 1) % SIDE) * SIDE + x] - height[posmod(y - 1, SIDE) * SIDE + x]
			var n := Vector3(-dx, dy, 1.0).normalized() * 0.5 + Vector3.ONE * 0.5
			normal.set_pixel(x, y, Color(n.x, n.y, n.z))
	normal.generate_mipmaps(true)
	rough.generate_mipmaps()
	return [ImageTexture.create_from_image(normal), ImageTexture.create_from_image(rough)]
