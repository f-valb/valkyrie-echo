class_name ZoneBuilder
extends Node

const GRID_HALF := 28  # 56x56 cell grid (-28..+28)
const CELL_SIZE := 1.0
const CLIMATE_SURFACES := ["sand_ripples", "snowpack", "basalt"]


static func make_pbr_mat(tex_name: String, uv_scale: float = 12.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s_albedo.png" % tex_name)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_normal.png" % tex_name)
	m.normal_scale = 1.25
	m.roughness_texture = load("res://assets/textures/%s_roughness.png" % tex_name)
	m.albedo_color = tint
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func build_zone(zone_id: String, root: Node3D) -> Dictionary:
	# Clear previous zone children
	for c in root.get_children():
		c.queue_free()

	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-GRID_HALF, -GRID_HALF, GRID_HALF * 2, GRID_HALF * 2)
	grid.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

	var portals: Array = []
	var npcs: Array = []
	var spawns: Array = []

	# Environment + Lighting (Vulkan Forward+ HD-2D Pipeline)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.tonemap_white = 6.0

	# Screen-Space Ambient Occlusion (grounds buildings, fountain, trees & props)
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.42
	env.ssao_power = 1.5
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.08

	# Screen-Space Indirect Lighting (soft colored light bounce from lamps & spells)
	env.ssil_enabled = true
	env.ssil_radius = 4.5
	env.ssil_intensity = 0.65

	# Overhauled Screen-Space Reflections (Godot 4.7 Forward+ — water & wet stone)
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2

	# Real-time Signed Distance Field Global Illumination (SDFGI)
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_bounce_feedback = 0.55
	env.sdfgi_energy = 0.80

	# HDR Filmic Bloom
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.34
	env.glow_strength = 0.88
	env.glow_bloom = 0.02
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.34

	# Subtle painterly color grading
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.06

	# Atmospheric depth + Volumetric Fog
	env.fog_enabled = true
	env.fog_density = 0.004
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_detail_spread = 1.8
	env.volumetric_fog_temporal_reprojection_enabled = true

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.15
	sun.light_angular_distance = 0.9
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 75.0
	root.add_child(sun)

	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://shaders/layered_sky.gdshader")
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	match zone_id:
		"town":
			_set_sky_palette(sky_material, Color("#dbb39b"), Color("#477aa1"), Color("#ffe4cc"))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.55
			env.ambient_light_color = Color(0.56, 0.66, 0.88)
			env.ambient_light_energy = 0.52
			env.fog_light_color = Color(0.92, 0.78, 0.68)
			env.fog_density = 0.0014
			env.volumetric_fog_density = 0.0050
			env.volumetric_fog_albedo = Color(1.0, 0.88, 0.74)
			env.volumetric_fog_anisotropy = 0.68
			sun.light_color = Color(1.0, 0.82, 0.58)
			sun.light_energy = 1.15
			sun.rotation_degrees = Vector3(-18, 42, 0)
			_build_town(root, grid, portals, npcs)
		"manila":
			_set_sky_palette(sky_material, Color("#e6c39e"), Color("#5b91b4"), Color("#fff0d7"))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.74
			env.ambient_light_color = Color(0.76, 0.78, 0.86)
			env.ambient_light_energy = 0.54
			env.fog_light_color = Color(0.95, 0.88, 0.76)
			env.fog_density = 0.0026
			env.volumetric_fog_density = 0.0055
			env.volumetric_fog_albedo = Color(1.0, 0.94, 0.84)
			env.volumetric_fog_anisotropy = 0.64
			sun.light_color = Color(1.0, 0.92, 0.74)
			sun.light_energy = 1.15
			sun.rotation_degrees = Vector3(-38, 32, 0)
			_build_manila(root, grid, portals, npcs, spawns)
		"meadow":
			_set_sky_palette(sky_material, Color("#c2cbb1"), Color("#3f87ac"), Color("#edf8e8"))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.74
			env.ambient_light_color = Color(0.52, 0.66, 0.70)
			env.ambient_light_energy = 0.48
			env.fog_light_color = Color(0.78, 0.90, 0.86)
			env.fog_density = 0.0030
			env.volumetric_fog_density = 0.0105
			env.volumetric_fog_albedo = Color(0.95, 0.99, 0.94)
			env.volumetric_fog_anisotropy = 0.62
			sun.light_color = Color(1.0, 0.95, 0.82)
			sun.light_energy = 0.98
			sun.rotation_degrees = Vector3(-42, 42, 0)
			_build_meadow(root, grid, portals, spawns)
		"woods":
			_set_sky_palette(sky_material, Color("#7eaa90"), Color("#203b52"), Color("#acc7a9"))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.62
			env.ambient_light_color = Color(0.36, 0.52, 0.44)
			env.ambient_light_energy = 0.52
			env.fog_light_color = Color(0.34, 0.50, 0.42)
			env.fog_density = 0.0095
			env.volumetric_fog_density = 0.018
			env.volumetric_fog_albedo = Color(0.56, 0.82, 0.68)
			env.volumetric_fog_anisotropy = 0.65
			sun.light_color = Color(0.92, 0.97, 0.78)
			sun.light_energy = 0.96
			sun.rotation_degrees = Vector3(-50, -30, 0)
			_build_woods(root, grid, portals, spawns)
		"crypt":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.03, 0.025, 0.07)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.30, 0.24, 0.50)
			env.ambient_light_energy = 0.78
			env.fog_light_color = Color(0.14, 0.10, 0.26)
			env.fog_density = 0.014
			env.volumetric_fog_density = 0.026
			env.volumetric_fog_albedo = Color(0.34, 0.22, 0.54)
			env.volumetric_fog_emission = Color(0.05, 0.025, 0.11)
			env.volumetric_fog_emission_energy = 0.35
			env.volumetric_fog_anisotropy = 0.50
			sun.light_color = Color(0.68, 0.62, 0.96)
			sun.light_energy = 0.72
			sun.rotation_degrees = Vector3(-62, 20, 0)
			_build_crypt(root, grid, portals, spawns)
		"desert":
			_set_sky_palette(sky_material, Color("#edba88"), Color("#6087ac"), Color("#f9e1bd"))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.72
			env.ambient_light_color = Color(0.88, 0.72, 0.48)
			env.ambient_light_energy = 0.56
			env.fog_light_color = Color(0.95, 0.80, 0.56)
			env.fog_density = 0.0042
			env.volumetric_fog_density = 0.0085
			env.volumetric_fog_albedo = Color(1.0, 0.86, 0.62)
			env.volumetric_fog_anisotropy = 0.68
			sun.light_color = Color(1.0, 0.86, 0.62)
			sun.light_energy = 1.25
			sun.rotation_degrees = Vector3(-38, 52, 0)
			_build_desert(root, grid, portals, spawns)
		"glacier":
			_set_sky_palette(sky_material, Color("#b1c8e1"), Color("#3a608e"), Color("#f2faff"))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.55
			env.ambient_light_color = Color(0.66, 0.77, 0.90)
			env.ambient_light_energy = 0.48
			env.fog_light_color = Color(0.53, 0.67, 0.82)
			env.fog_density = 0.0038
			env.volumetric_fog_density = 0.006
			env.volumetric_fog_albedo = Color(0.68, 0.79, 0.92)
			env.volumetric_fog_anisotropy = 0.60
			env.glow_intensity = 0.42
			env.tonemap_exposure = 0.86
			sun.light_color = Color(0.94, 0.96, 1.0)
			sun.light_energy = 0.90
			sun.rotation_degrees = Vector3(-36, -42, 0)
			_build_glacier(root, grid, portals, spawns)
		"volcano":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.11, 0.03, 0.02)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.58, 0.43, 0.34)
			env.ambient_light_energy = 0.64
			env.fog_light_color = Color(0.35, 0.17, 0.11)
			env.fog_density = 0.008
			env.volumetric_fog_density = 0.014
			env.volumetric_fog_albedo = Color(0.65, 0.38, 0.24)
			env.volumetric_fog_emission = Color(0.14, 0.035, 0.01)
			env.volumetric_fog_emission_energy = 0.30
			env.volumetric_fog_anisotropy = 0.55
			env.glow_intensity = 0.46
			sun.light_color = Color(1.0, 0.83, 0.68)
			sun.light_energy = 1.05
			sun.rotation_degrees = Vector3(-48, 28, 0)
			_build_volcano(root, grid, portals, spawns)

	env_node.environment = env
	root.add_child(env_node)

	var atmo := AtmosphereController.new()
	root.add_child(atmo)
	atmo.setup(zone_id, sun, env)

	# Block outer border cells
	for i in range(-GRID_HALF, GRID_HALF):
		grid.set_point_solid(Vector2i(i, -GRID_HALF), true)
		grid.set_point_solid(Vector2i(i, GRID_HALF - 1), true)
		grid.set_point_solid(Vector2i(-GRID_HALF, i), true)
		grid.set_point_solid(Vector2i(GRID_HALF - 1, i), true)

	return {"grid": grid, "portals": portals, "npcs": npcs, "spawns": spawns}


static func _set_sky_palette(material: ShaderMaterial, horizon: Color, zenith: Color, cloud: Color) -> void:
	material.set_shader_parameter("horizon", horizon)
	material.set_shader_parameter("zenith", zenith)
	material.set_shader_parameter("cloud_color", cloud)


static func _terrain_texture(surface: String, map_name: String, channel: int) -> Texture2D:
	if surface in CLIMATE_SURFACES:
		return SurfaceDetail.terrain_map(surface, channel)
	return load("res://assets/textures/%s_%s.png" % [surface, map_name])


static func _add_ground(
	root: Node3D,
	tex_a: String,
	size: float = 76.0,
	uv: float = 18.0,
	tint_a: Color = Color.WHITE,
	tex_b: String = "dirt",
	tint_b: Color = Color(0.78, 0.78, 0.74),
	blend_str: float = 0.35,
	puddle_str: float = 0.12,
	hill_h: float = 6.0
) -> void:
	var g := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 96
	plane.subdivide_depth = 96
	g.mesh = plane
	g.gi_mode = GeometryInstance3D.GI_MODE_STATIC

	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/terrain_blend.gdshader")
	var channels := ["albedo", "normal", "roughness"]
	for channel in range(channels.size()):
		var map_name: String = channels[channel]
		smat.set_shader_parameter(map_name + "_a", _terrain_texture(tex_a, map_name, channel))
		smat.set_shader_parameter(map_name + "_b", _terrain_texture(tex_b, map_name, channel))
	smat.set_shader_parameter("tint_a", tint_a)
	smat.set_shader_parameter("tint_b", tint_b)
	smat.set_shader_parameter("uv_scale_a", uv)
	smat.set_shader_parameter("uv_scale_b", uv * 0.75)
	smat.set_shader_parameter("blend_strength", blend_str)
	smat.set_shader_parameter("puddle_strength", puddle_str)
	smat.set_shader_parameter("hill_height", hill_h)
	g.material_override = smat

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 0.2, size)
	col.shape = shape
	col.position.y = -0.1
	body.add_child(col)
	g.add_child(body)
	root.add_child(g)


static func _enable_static_shadows(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	for child in node.get_children():
		_enable_static_shadows(child)


static func _add_prop_3d(
	root: Node3D,
	grid: AStarGrid2D,
	rel_path: String,
	pos: Vector3,
	scale_f: float = 1.0,
	rot_y_deg: float = 0.0,
	block_half: Vector2 = Vector2.ZERO
) -> Node3D:
	var full_path := "res://assets/models3d/%s" % rel_path
	if not (full_path.ends_with(".glb") or full_path.ends_with(".gltf")):
		full_path += ".glb"
	var scene: PackedScene = load(full_path)
	if scene == null:
		push_warning("ZoneBuilder: missing model3d " + rel_path)
		return null
	var inst := scene.instantiate()
	inst.position = pos
	inst.scale = Vector3(scale_f, scale_f, scale_f)
	inst.rotation_degrees.y = rot_y_deg
	_enable_static_shadows(inst)
	root.add_child(inst)
	if block_half != Vector2.ZERO:
		_block_rect(grid, pos, block_half)
	return inst


static func _make_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a_deg in [0.0, 60.0, 120.0]:
		var a := deg_to_rad(a_deg)
		var dx := cos(a) * 0.085
		var dz := sin(a) * 0.085
		var tip_x := cos(a + 0.35) * 0.045
		var tip_z := sin(a + 0.35) * 0.045
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.add_vertex(Vector3(dx, 0.0, dz))
		st.add_vertex(Vector3(tip_x, 0.44, tip_z))
	st.generate_normals()
	return st.commit()


static func _add_grass_field(
	root: Node3D,
	count: int,
	half_extent: float,
	avoid_rects: Array,
	color_root: Color,
	color_tip: Color,
	seed_val: int = 123
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _make_grass_tuft_mesh()

	var transforms: Array[Transform3D] = []
	var customs: Array[Color] = []
	var attempts := 0
	while transforms.size() < count and attempts < count * 4:
		attempts += 1
		var x := rng.randf_range(-half_extent, half_extent)
		var z := rng.randf_range(-half_extent, half_extent)
		var blocked := false
		for r in avoid_rects:
			if absf(x - r.x) < r.z and absf(z - r.y) < r.w:
				blocked = true
				break
		if blocked:
			continue
		var s := rng.randf_range(0.55, 1.25)
		var rot := rng.randf_range(0.0, TAU)
		var b := Basis(Vector3.UP, rot).scaled(Vector3(s, s * rng.randf_range(0.8, 1.35), s))
		transforms.append(Transform3D(b, Vector3(x, 0.0, z)))
		customs.append(Color(rng.randf(), rng.randf(), 0.0, 1.0))

	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_custom_data(i, customs[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://shaders/grass_blade.gdshader")
	gmat.set_shader_parameter("color_root", color_root)
	gmat.set_shader_parameter("color_tip", color_tip)
	mmi.material_override = gmat
	root.add_child(mmi)


static func _block_rect(grid: AStarGrid2D, center: Vector3, half_ext: Vector2) -> void:
	var x0 := int(floor(center.x - half_ext.x))
	var x1 := int(ceil(center.x + half_ext.x))
	var z0 := int(floor(center.z - half_ext.y))
	var z1 := int(ceil(center.z + half_ext.y))
	for x in range(maxi(-GRID_HALF, x0), mini(GRID_HALF, x1 + 1)):
		for z in range(maxi(-GRID_HALF, z0), mini(GRID_HALF, z1 + 1)):
			grid.set_point_solid(Vector2i(x, z), true)


static func _add_hd2d_prop(root: Node3D, grid: AStarGrid2D, prop_name: String, pos: Vector3, prop_scale: float, block_half: Vector2) -> void:
	var holder := Node3D.new()
	holder.position = pos
	var mesh_inst := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(prop_scale, prop_scale)
	mesh_inst.mesh = quad
	mesh_inst.position = Vector3(0, prop_scale * 0.48, 0)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hd2d_sprite.gdshader")
	mat.set_shader_parameter("albedo_tex", load("res://assets/props/%s.png" % prop_name))
	mat.set_shader_parameter("normal_tex", load("res://assets/props/%s_normal.png" % prop_name))
	mat.set_shader_parameter("grid_size", Vector2(1.0, 1.0))
	mat.set_shader_parameter("frame_coord", Vector2(0.0, 0.0))
	mat.set_shader_parameter("rim_strength", 0.22)
	mesh_inst.material_override = mat
	holder.add_child(mesh_inst)
	root.add_child(holder)
	_block_rect(grid, pos, block_half)


static func _add_tree(root: Node3D, grid: AStarGrid2D, pos: Vector3, scale_f: float = 1.0, dark_leaf: bool = false) -> void:
	var idx := int(absf(pos.x * 7.0 + pos.z * 13.0)) % 4
	var mpath := ""
	if dark_leaf:
		var woods_trees := ["nature/PineTree_1", "nature/PineTree_2", "nature/PineTree_3", "nature/CommonTree_Autumn_1"]
		mpath = woods_trees[idx]
	else:
		var meadow_trees := ["nature/CommonTree_1", "nature/CommonTree_2", "nature/CommonTree_3", "nature/BirchTree_1"]
		mpath = meadow_trees[idx]
	var rot_deg := fmod(absf(pos.x * 37.0 + pos.z * 53.0), 360.0)
	_add_prop_3d(root, grid, mpath, pos, scale_f * 1.45, rot_deg, Vector2(1.0, 1.0))


static func _add_lantern(root: Node3D, pos: Vector3, color: Color = Color(1.0, 0.78, 0.42), energy: float = 1.6) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.17, 0.21)
	iron.metallic = 0.75
	iron.roughness = 0.38

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.14
	bm.bottom_radius = 0.24
	bm.height = 0.55
	base.mesh = bm
	base.position = pos + Vector3(0, 0.275, 0)
	base.material_override = iron
	root.add_child(base)

	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.065
	cyl.bottom_radius = 0.10
	cyl.height = 3.2
	post.mesh = cyl
	post.position = pos + Vector3(0, 1.85, 0)
	post.material_override = iron
	root.add_child(post)

	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.36
	cm.height = 0.28
	cap.mesh = cm
	cap.position = pos + Vector3(0, 3.72, 0)
	cap.material_override = iron
	root.add_child(cap)

	var orb := MeshInstance3D.new()
	var sp := BoxMesh.new()
	sp.size = Vector3(0.32, 0.42, 0.32)
	orb.mesh = sp
	orb.position = pos + Vector3(0, 3.38, 0)
	var em := StandardMaterial3D.new()
	em.albedo_color = color
	em.emission_enabled = true
	em.emission = color
	em.emission_energy_multiplier = 2.6
	orb.material_override = em
	root.add_child(orb)

	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 3.4, 0)
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 11.5
	root.add_child(light)


static func _add_house(root: Node3D, grid: AStarGrid2D, pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation_degrees.y = rot_y

	var stone_mat := make_pbr_mat("cobble", 2.5, Color(0.84, 0.82, 0.80))
	var wall_mat := make_pbr_mat("stucco_wall", 2.0)
	var roof_mat := make_pbr_mat("roof_tile", 3.5)
	var wood_mat := make_pbr_mat("wood_planks", 2.0, Color(0.68, 0.56, 0.46))

	# 1. Carved stone foundation plinth
	var plinth := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(size.x + 0.5, 0.85, size.z + 0.5)
	plinth.mesh = pb
	plinth.position.y = 0.425
	plinth.material_override = stone_mat
	h.add_child(plinth)

	# 2. Main half-timbered stucco body
	var wall := MeshInstance3D.new()
	var wb := BoxMesh.new()
	wb.size = size
	wall.mesh = wb
	wall.position.y = 0.65 + size.y * 0.5
	wall.material_override = wall_mat
	h.add_child(wall)

	# 3. Timber eaves trim collar
	var trim := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(size.x + 0.35, 0.28, size.z + 0.35)
	trim.mesh = tb
	trim.position.y = 0.65 + size.y
	trim.material_override = wood_mat
	h.add_child(trim)

	# 4. Steep pitched Prontera cobalt-blue shingled roof
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(size.x + 1.5, 3.4, size.z + 1.5)
	roof.mesh = prism
	roof.position.y = 0.65 + size.y + 1.7
	roof.material_override = roof_mat
	h.add_child(roof)

	# 5. Stone chimney
	var chim := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.95, 2.5, 0.95)
	chim.mesh = cb
	chim.position = Vector3(size.x * 0.28, 0.65 + size.y + 2.1, -size.z * 0.18)
	chim.material_override = stone_mat
	h.add_child(chim)

	# 6. Wooden front door + porch awning
	var door := MeshInstance3D.new()
	var db := BoxMesh.new()
	db.size = Vector3(1.5, 2.35, 0.22)
	door.mesh = db
	door.position = Vector3(0, 1.55, size.z * 0.5 + 0.06)
	door.material_override = wood_mat
	h.add_child(door)

	var awning := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(2.3, 0.18, 1.15)
	awning.mesh = ab
	awning.position = Vector3(0, 2.85, size.z * 0.5 + 0.52)
	awning.rotation_degrees.x = 18.0
	awning.material_override = roof_mat
	h.add_child(awning)

	# 7. Warm glowing paned windows with dark timber frames
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.88, 0.54)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.78, 0.36)
	win_mat.emission_energy_multiplier = 1.6
	for wx in [-size.x * 0.30, size.x * 0.30]:
		var frame := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(1.38, 1.56, 0.16)
		frame.mesh = fb
		frame.position = Vector3(wx, 0.65 + size.y * 0.52, size.z * 0.5 + 0.04)
		frame.material_override = wood_mat
		h.add_child(frame)

		var win := MeshInstance3D.new()
		var qb := BoxMesh.new()
		qb.size = Vector3(1.08, 1.24, 0.20)
		win.mesh = qb
		win.position = Vector3(wx, 0.65 + size.y * 0.52, size.z * 0.5 + 0.06)
		win.material_override = win_mat
		h.add_child(win)

	root.add_child(h)
	var bh := Vector2(size.x * 0.54, size.z * 0.54)
	if absf(rot_y) > 45.0:
		bh = Vector2(size.z * 0.54, size.x * 0.54)
	_block_rect(grid, pos, bh)


static func _add_market_stall(root: Node3D, grid: AStarGrid2D, pos: Vector3, awning_color: Color, rot_y: float = 0.0) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation_degrees.y = rot_y
	var wood_mat := make_pbr_mat("wood_planks", 2.0, Color(0.82, 0.72, 0.60))
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = awning_color
	cloth.roughness = 0.85

	var counter := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(3.4, 1.05, 1.5)
	counter.mesh = cb
	counter.position.y = 0.525
	counter.material_override = wood_mat
	s.add_child(counter)

	for px in [-1.55, 1.55]:
		for pz in [-0.65, 0.65]:
			var p := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.08
			pm.bottom_radius = 0.09
			pm.height = 2.75
			p.mesh = pm
			p.position = Vector3(px, 1.375, pz)
			p.material_override = wood_mat
			s.add_child(p)

	var roof := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(3.9, 0.16, 2.2)
	roof.mesh = rb
	roof.position = Vector3(0, 2.78, 0.1)
	roof.rotation_degrees.x = 14.0
	roof.material_override = cloth
	s.add_child(roof)

	root.add_child(s)
	_block_rect(grid, pos, Vector2(1.9, 1.1))


static func _add_horizon_hills(root: Node3D, tex_name: String, tint: Color, radius: float = 42.0) -> void:
	var mat := make_pbr_mat(tex_name, 6.0, tint)
	for i in range(12):
		var ang := TAU * float(i) / 12.0
		var hill := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 14.0 + float(i % 3) * 4.5
		sp.height = 10.0 + float((i + 1) % 3) * 3.8
		hill.mesh = sp
		hill.position = Vector3(cos(ang) * radius, -1.8, sin(ang) * radius)
		hill.material_override = mat
		root.add_child(hill)


static func _build_town(root: Node3D, grid: AStarGrid2D, portals: Array, npcs: Array) -> void:
	# SINGAPORE LANDING HUB: Marina Bay waterfront promenade (Merlion Park side) facing the bay skyline.
	var granite_mat := StandardMaterial3D.new()
	granite_mat.albedo_color = Color(0.74, 0.75, 0.77)
	granite_mat.roughness = 0.42
	granite_mat.metallic = 0.08
	var teak_mat := make_pbr_mat("wood_planks", 3.0, Color(0.80, 0.68, 0.56))
	teak_mat.uv1_scale = Vector3(8.0, 2.0, 1.0)
	teak_mat.roughness = 0.58
	var concrete_mat := StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.86, 0.87, 0.88)
	concrete_mat.roughness = 0.48
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.82, 0.88)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.22
	var glass_rail_mat := StandardMaterial3D.new()
	glass_rail_mat.albedo_color = Color(0.72, 0.88, 0.98, 0.34)
	glass_rail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_rail_mat.roughness = 0.08
	var white_marble := StandardMaterial3D.new()
	white_marble.albedo_color = Color(0.96, 0.95, 0.92)
	white_marble.roughness = 0.28
	var dark_steel := StandardMaterial3D.new()
	dark_steel.albedo_color = Color(0.18, 0.22, 0.28)
	dark_steel.metallic = 0.65
	dark_steel.roughness = 0.35
	var cyan_glow := _glow_mat(Color(0.24, 0.88, 1.0), 2.6)
	var warm_glow := _glow_mat(Color(1.0, 0.82, 0.42), 2.4)
	var magenta_glow := _glow_mat(Color(0.86, 0.22, 0.95), 2.6)
	var mbs_glass := StandardMaterial3D.new()
	mbs_glass.albedo_color = Color(0.52, 0.66, 0.80)
	mbs_glass.metallic = 0.72
	mbs_glass.roughness = 0.16
	mbs_glass.emission_enabled = true
	mbs_glass.emission = Color(0.30, 0.46, 0.68)
	mbs_glass.emission_energy_multiplier = 0.55

	# Granite promenade + teak boardwalk along the bay edge
	var paver_mat := make_pbr_mat("cobble", 24.0, Color(0.82, 0.85, 0.88))
	paver_mat.roughness = 0.48
	_box(root, Vector3(96.0, 0.1, 34.0), Vector3(0, -0.05, 11.0), paver_mat)
	_box(root, Vector3(72.0, 0.14, 5.8), Vector3(0, 0.02, -3.2), teak_mat)

	# Seawall + stainless/glass balustrade
	_box(root, Vector3(96.0, 1.4, 0.9), Vector3(0, -0.55, -6.2), concrete_mat)
	_block_rect(grid, Vector3(0, 0, -7.2), Vector2(36.0, 1.8))
	_box(root, Vector3(68.0, 0.07, 0.08), Vector3(0, 1.02, -6.0), steel_mat)
	_box(root, Vector3(68.0, 0.78, 0.03), Vector3(0, 0.56, -6.0), glass_rail_mat)
	for rx in range(-32, 34, 4):
		_cyl(root, 0.04, 0.045, 1.02, Vector3(float(rx), 0.51, -6.0), steel_mat)

	# Marina Bay basin
	var bay_water := MeshInstance3D.new()
	var bwm := PlaneMesh.new()
	bwm.size = Vector2(180.0, 70.0)
	bay_water.mesh = bwm
	bay_water.position = Vector3(0, -0.45, -41.0)
	var bwmat := ShaderMaterial.new()
	bwmat.shader = load("res://shaders/stylized_water.gdshader")
	bay_water.material_override = bwmat
	root.add_child(bay_water)

	# === 1. MERLION PARK PIER + MERLION STATUE (left foreground, spouting into the bay) ===
	_box(root, Vector3(5.6, 0.9, 6.2), Vector3(-7.4, -0.35, -9.2), concrete_mat)
	var mer_pos := Vector3(-7.4, 0.1, -9.6)
	_cyl(root, 1.36, 1.55, 0.45, mer_pos + Vector3(0, 0.22, 0), concrete_mat)
	_cyl(root, 1.0, 1.15, 0.35, mer_pos + Vector3(0, 0.60, 0), concrete_mat)
	var tail := _cyl(root, 0.52, 0.86, 2.4, mer_pos + Vector3(0, 1.9, 0.12), white_marble)
	tail.rotation_degrees = Vector3(-12, 0, 0)
	_sphere(root, 0.68, 1.45, mer_pos + Vector3(0, 3.05, -0.05), white_marble)
	_sphere(root, 0.62, 1.24, mer_pos + Vector3(0, 3.85, -0.15), white_marble)
	for mi in range(10):
		var mang := float(mi) * TAU / 10.0
		_sphere(root, 0.24, 0.48, mer_pos + Vector3(cos(mang) * 0.52, 3.85 + sin(mang) * 0.48, 0.12), white_marble)
	var snout := _box(root, Vector3(0.42, 0.34, 0.48), mer_pos + Vector3(0.14, 3.72, -0.68), white_marble)
	snout.rotation_degrees.y = -20.0
	var jet := CPUParticles3D.new()
	jet.position = mer_pos + Vector3(0.24, 3.68, -0.92)
	jet.amount = 96
	jet.lifetime = 1.45
	jet.direction = Vector3(0.32, 0.22, -1.0).normalized()
	jet.spread = 4.5
	jet.initial_velocity_min = 5.4
	jet.initial_velocity_max = 6.2
	jet.gravity = Vector3(0, -6.4, 0)
	var jsp := SphereMesh.new()
	jsp.radius = 0.085
	jsp.height = 0.17
	jsp.material = cyan_glow
	jet.mesh = jsp
	root.add_child(jet)
	var mer_light := OmniLight3D.new()
	mer_light.position = mer_pos + Vector3(0.6, 2.2, 1.4)
	mer_light.light_color = Color(0.85, 0.94, 1.0)
	mer_light.light_energy = 2.6
	mer_light.omni_range = 8.0
	root.add_child(mer_light)

	# === 2. MARINA BAY SANDS (Photo-matched 3 flared glass towers + surfboard/aerofoil Sands SkyPark) ===
	var mbs := Vector3(7.6, -0.45, -36.5)

	# Procedural high-rise glass curtain-wall facade texture (teal-grey glass grid + subtle lit hotel rooms)
	var fw := 64
	var fh := 128
	var fimg := Image.create(fw, fh, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202605
	for fy in range(fh):
		var is_slab := (fy % 4 == 0)
		var is_mech := (fy >= 88 and fy <= 92)
		for fx in range(fw):
			var is_mullion := (fx % 4 == 0)
			if is_mech:
				fimg.set_pixel(fx, fy, Color(0.18, 0.22, 0.26))
			elif is_slab or is_mullion:
				fimg.set_pixel(fx, fy, Color(0.30, 0.37, 0.42))
			else:
				var cell_hash := ((fx / 4) * 31 + (fy / 4) * 17) % 19
				var lit := (cell_hash == 0 or cell_hash == 7)
				if lit:
					fimg.set_pixel(fx, fy, Color(0.76, 0.72, 0.56))
				else:
					var grad := float(fy) / float(fh)
					fimg.set_pixel(fx, fy, Color(0.42 + grad * 0.08, 0.52 + grad * 0.06, 0.56 + grad * 0.04))
	var ftex := ImageTexture.create_from_image(fimg)
	var mbs_facade := StandardMaterial3D.new()
	mbs_facade.albedo_texture = ftex
	mbs_facade.metallic = 0.58
	mbs_facade.roughness = 0.22
	mbs_facade.uv1_scale = Vector3(1.0, 1.0, 1.0)
	mbs_facade.cull_mode = BaseMaterial3D.CULL_DISABLED

	# The Shoppes waterfront podium with scalloped wave canopies & white cable-stay masts
	_box(root, Vector3(19.5, 1.45, 3.8), Vector3(mbs.x - 0.5, 0.35, mbs.z + 4.4), mbs_glass)
	for wi in range(7):
		var wx: float = mbs.x - 8.2 + float(wi) * 2.6
		var wave := _box(root, Vector3(2.35, 0.16, 2.8), Vector3(wx, 1.45, mbs.z + 4.6), white_marble)
		wave.rotation_degrees = Vector3(12.0, 0.0, -8.0)
		var mast := _cyl(root, 0.05, 0.07, 1.75, Vector3(wx - 0.8, 1.95, mbs.z + 5.8), white_marble)
		mast.rotation_degrees.z = 14.0

	# 3 Iconic Flared Monolith Towers (wider at top, left edge leaning outward-left, rear leg peeking out)
	var tower_h := 9.35
	for ti in [-1, 0, 1]:
		var tx: float = mbs.x + float(ti) * 4.65
		var tst := SurfaceTool.new()
		tst.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Bottom rect vs top rect: left edge flares outward (-0.52), right edge nearly vertical (+0.08)
		var b_l := -1.28; var b_r := 1.28
		var t_l := -1.80; var t_r := 1.36
		var b_z := 1.05;  var t_z := 0.82
		var vb := [
			Vector3(b_l, 0.0, b_z), Vector3(b_r, 0.0, b_z),
			Vector3(b_r, 0.0, -b_z), Vector3(b_l, 0.0, -b_z),
		]
		var vt := [
			Vector3(t_l, tower_h, t_z), Vector3(t_r, tower_h, t_z),
			Vector3(t_r, tower_h, -t_z), Vector3(t_l, tower_h, -t_z),
		]
		for k in range(4):
			var kn := (k + 1) % 4
			tst.set_uv(Vector2(0, 1)); tst.add_vertex(vb[k])
			tst.set_uv(Vector2(1, 1)); tst.add_vertex(vb[kn])
			tst.set_uv(Vector2(1, 0)); tst.add_vertex(vt[kn])
			tst.set_uv(Vector2(0, 1)); tst.add_vertex(vb[k])
			tst.set_uv(Vector2(1, 0)); tst.add_vertex(vt[kn])
			tst.set_uv(Vector2(0, 0)); tst.add_vertex(vt[k])
		tst.generate_normals()
		var tmi := MeshInstance3D.new()
		tmi.mesh = tst.commit()
		tmi.position = Vector3(tx, 0.0, mbs.z)
		tmi.material_override = mbs_facade
		root.add_child(tmi)
		# Signature sloping rear leg peeking out on the lower-left side of each tower
		var rear_leg := _box(root, Vector3(0.55, 5.4, 0.72), Vector3(tx - 1.52, 2.5, mbs.z - 0.55), dark_steel)
		rear_leg.rotation_degrees.z = -12.0
		# Dark recessed shadow collar where the SkyPark rests on the tower crown
		_box(root, Vector3(3.15, 0.28, 1.72), Vector3(tx - 0.22, tower_h + 0.10, mbs.z), dark_steel)

	# Photo-Matched Sands SkyPark ("Surfboard / Aerofoil Ship" — flat sleek deck + curved metallic underside)
	var skypark_under := StandardMaterial3D.new()
	skypark_under.albedo_color = Color(0.58, 0.62, 0.68)
	skypark_under.metallic = 0.62
	skypark_under.roughness = 0.28
	skypark_under.cull_mode = BaseMaterial3D.CULL_DISABLED

	var hull_st := SurfaceTool.new()
	hull_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 36
	var x_bow := -10.85    # Sleek rounded cantilevered north overhang past Tower 1
	var x_stern := 7.15    # Rounded thicker south stern just past Tower 3
	var deck_y := tower_h + 1.18
	var rings: Array = []
	for i in range(segs + 1):
		var u := float(i) / float(segs)  # 0 = rounded cantilevered bow tip, 1 = rounded stern
		var x := lerpf(x_bow, x_stern, u)
		# Planform half-width: sleek elliptical surfboard bow & rounded stern
		var half_w := 1.65
		if u < 0.22:
			half_w = 0.12 + 1.53 * sqrt(u / 0.22)
		elif u > 0.88:
			half_w = 0.28 + 1.37 * sqrt((1.0 - u) / 0.12)
		# Real Sands SkyPark deck profile: sleek, nearly flat, very gentle 0.28 upward swell toward ends (NOT a banana!)
		var top_y := deck_y + pow(absf(u - 0.48) * 2.0, 2.2) * 0.28 + (0.14 if u > 0.65 else 0.0) * ((u - 0.65) / 0.35)
		# Smooth aerofoil/surfboard hull underside: thin 0.14 at cantilevered tip, deep 1.02 over the 3 towers, rounded tail
		var depth := 1.02
		if u < 0.26:
			depth = 0.14 + 0.88 * pow(u / 0.26, 0.62)
		elif u > 0.90:
			depth = 0.42 + 0.60 * pow((1.0 - u) / 0.10, 0.65)
		var bot_y := top_y - depth
		# 8-point smooth rounded aerofoil cross-section (flat top deck + gracefully curved underside belly)
		rings.append([
			Vector3(x, top_y, half_w),
			Vector3(x, top_y, -half_w),
			Vector3(x, top_y - depth * 0.38, -half_w * 0.96),
			Vector3(x, top_y - depth * 0.78, -half_w * 0.72),
			Vector3(x, bot_y, -half_w * 0.32),
			Vector3(x, bot_y, half_w * 0.32),
			Vector3(x, top_y - depth * 0.78, half_w * 0.72),
			Vector3(x, top_y - depth * 0.38, half_w * 0.96),
		])
	for i in range(segs):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in range(8):
			var kn := (k + 1) % 8
			hull_st.add_vertex(r0[k]); hull_st.add_vertex(r1[k]); hull_st.add_vertex(r1[kn])
			hull_st.add_vertex(r0[k]); hull_st.add_vertex(r1[kn]); hull_st.add_vertex(r0[kn])
	hull_st.generate_normals()
	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = hull_st.commit()
	hull_mi.position = Vector3(mbs.x, 0.0, mbs.z)
	hull_mi.material_override = skypark_under
	root.add_child(hull_mi)

	# Crisp white upper rim band + subtle glass balustrade along the SkyPark deck edge
	_box(root, Vector3(17.2, 0.16, 0.14), Vector3(mbs.x - 1.85, deck_y + 0.08, mbs.z + 1.66), white_marble)
	_box(root, Vector3(9.4, 0.12, 0.35), Vector3(mbs.x - 0.4, deck_y + 0.12, mbs.z + 1.38), cyan_glow)

	# Signature rooftop details from real MBS photos:
	# 1. Two iconic white rectangular penthouse / elevator-core boxes above Tower 1 (left) & Tower 3 (right)
	_box(root, Vector3(1.55, 0.78, 1.35), Vector3(mbs.x - 4.85, deck_y + 0.56, mbs.z - 0.15), white_marble)
	_box(root, Vector3(1.55, 0.88, 1.35), Vector3(mbs.x + 4.45, deck_y + 0.68, mbs.z - 0.15), white_marble)
	# 2. Sleek dark rooftop restaurant canopy near the left bow (Cé La Vi) & right sky-garden canopy
	_box(root, Vector3(3.4, 0.32, 1.25), Vector3(mbs.x - 6.8, deck_y + 0.32, mbs.z + 0.05), dark_steel)
	_box(root, Vector3(2.8, 0.34, 1.25), Vector3(mbs.x + 5.7, deck_y + 0.46, mbs.z + 0.05), dark_steel)
	# 3. Lush tropical rooftop palm clusters lining the SkyPark between towers
	var roof_frond := StandardMaterial3D.new()
	roof_frond.albedo_color = Color(0.14, 0.38, 0.18)
	for rpx in [-3.4, -2.7, -2.0, -1.3, 1.5, 2.2, 2.9, 3.5]:
		var ph := 0.55 + absf(sin(rpx * 2.3)) * 0.25
		_cyl(root, 0.05, 0.07, ph, Vector3(mbs.x + rpx, deck_y + ph * 0.5 + 0.1, mbs.z), dark_steel)
		_sphere(root, 0.36, 0.44, Vector3(mbs.x + rpx, deck_y + ph + 0.22, mbs.z), roof_frond)

	# === 3. FLOATING GLASS DOME PAVILION on the water in front of MBS ===
	var dome_pos := Vector3(3.8, -0.35, -24.5)
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.92, 0.96, 1.0)
	dome_mat.metallic = 0.35
	dome_mat.roughness = 0.12
	dome_mat.emission_enabled = true
	dome_mat.emission = Color(0.95, 0.92, 0.84)
	dome_mat.emission_energy_multiplier = 1.15
	_sphere(root, 1.95, 3.2, dome_pos + Vector3(0, 0.85, 0), dome_mat)
	var ring := MeshInstance3D.new()
	var rgm := TorusMesh.new()
	rgm.inner_radius = 1.95
	rgm.outer_radius = 2.15
	ring.mesh = rgm
	ring.position = dome_pos + Vector3(0, 0.05, 0)
	ring.material_override = warm_glow
	root.add_child(ring)

	# === 4. ARTSCIENCE MUSEUM: 10-petal white lotus ===
	var lotus := Vector3(-2.8, -0.35, -28.0)
	_cyl(root, 2.6, 3.1, 0.55, lotus + Vector3(0, 0.25, 0), dark_steel)
	for pi in range(10):
		var pang := float(pi) * TAU / 10.0
		var tall := 4.4 if (pi % 2 == 0) else 3.3
		var rad := 1.85 if (pi % 2 == 0) else 1.45
		var petal := _box(root, Vector3(1.15, tall, 0.42), lotus + Vector3(cos(pang) * rad, tall * 0.48 + 0.35, sin(pang) * rad), white_marble)
		petal.rotation_degrees = Vector3(0, -rad_to_deg(pang) + 90.0, 0)
		petal.rotate_object_local(Vector3.RIGHT, deg_to_rad(32.0))

	# === 5. HELIX BRIDGE: double-helix magenta/cyan spiral across the water ===
	var hx_deck := _box(root, Vector3(10.0, 0.22, 1.35), Vector3(-10.5, 0.45, -24.5), steel_mat)
	hx_deck.rotation_degrees.y = 12.0
	for hi in range(18):
		var t := float(hi) / 17.0
		var hx := lerpf(-15.3, -5.7, t)
		var hz := lerpf(-23.5, -25.5, t)
		var hring := MeshInstance3D.new()
		var hrm := TorusMesh.new()
		hrm.inner_radius = 0.72
		hrm.outer_radius = 0.82
		hring.mesh = hrm
		hring.position = Vector3(hx, 1.2, hz)
		hring.rotation_degrees = Vector3(0, 12.0, 90.0)
		hring.material_override = magenta_glow if (hi % 2 == 0) else cyan_glow
		root.add_child(hring)
		var ang := t * TAU * 2.5
		_sphere(root, 0.13, 0.26, Vector3(hx, 1.2 + sin(ang) * 0.77, hz + cos(ang) * 0.77), cyan_glow)
		_sphere(root, 0.13, 0.26, Vector3(hx, 1.2 - sin(ang) * 0.77, hz - cos(ang) * 0.77), magenta_glow)

	# === 6. ESPLANADE: twin spiky "durian" domes ===
	var durian_mat := StandardMaterial3D.new()
	durian_mat.albedo_color = Color(0.84, 0.80, 0.70)
	durian_mat.metallic = 0.72
	durian_mat.roughness = 0.26
	for dc in [Vector3(-21.5, 0.2, -22.0), Vector3(-17.0, 0.2, -20.5)]:
		_sphere(root, 2.45, 3.4, dc, durian_mat)
		for sk in range(28):
			var a1 := float(sk) * 2.39996
			var yy := 0.15 + 0.8 * fmod(float(sk) * 0.618, 1.0)
			var rr := sqrt(1.0 - yy * yy)
			var spike_dir := Vector3(cos(a1) * rr, yy, sin(a1) * rr)
			var spike := MeshInstance3D.new()
			var spm := CylinderMesh.new()
			spm.top_radius = 0.0
			spm.bottom_radius = 0.22
			spm.height = 0.55
			spike.mesh = spm
			spike.material_override = durian_mat
			root.add_child(spike)
			var spos: Vector3 = dc + Vector3(spike_dir.x * 2.45, spike_dir.y * 1.7, spike_dir.z * 2.45)
			spike.position = spos
			spike.look_at_from_position(spos, spos + spike_dir, Vector3.UP if absf(spike_dir.y) < 0.95 else Vector3.FORWARD)
			spike.rotate_object_local(Vector3.RIGHT, -PI / 2.0)

	# === 7. SINGAPORE FLYER: giant observation wheel ===
	var fl := Vector3(-14.0, 8.2, -44.0)
	var rim := MeshInstance3D.new()
	var rim_m := TorusMesh.new()
	rim_m.inner_radius = 5.5
	rim_m.outer_radius = 5.8
	rim.mesh = rim_m
	rim.position = fl
	rim.rotation_degrees = Vector3(90, 0, 0)
	rim.material_override = cyan_glow
	root.add_child(rim)
	for si in range(12):
		var spoke := _cyl(root, 0.05, 0.05, 11.2, fl, steel_mat)
		spoke.rotation_degrees = Vector3(0, 0, float(si) * 15.0)
	for ci in range(24):
		var ca := float(ci) * TAU / 24.0
		_sphere(root, 0.28, 0.5, fl + Vector3(cos(ca) * 5.95, sin(ca) * 5.95, 0), warm_glow)
	for aleg in [-1.0, 1.0]:
		var lg := _cyl(root, 0.16, 0.26, 9.2, fl + Vector3(aleg * 1.7, -4.3, 0), dark_steel)
		lg.rotation_degrees = Vector3(0, 0, aleg * 22.0)

	# === 8. GARDENS BY THE BAY SUPERTREES + OCBC skyway (east, behind MBS) ===
	for st in [Vector3(19.5, -0.4, -33.0), Vector3(24.0, -0.4, -36.5), Vector3(22.0, -0.4, -28.5), Vector3(27.0, -0.4, -31.0)]:
		_cyl(root, 0.42, 0.85, 8.2, st + Vector3(0, 4.1, 0), dark_steel)
		_cyl(root, 2.85, 0.45, 1.65, st + Vector3(0, 8.35, 0), magenta_glow)
	var skyway := _box(root, Vector3(5.6, 0.2, 0.45), Vector3(21.8, 5.2, -34.7), warm_glow)
	skyway.rotation_degrees.y = -38.0

	# === 9. CBD / MARINA BAY FINANCIAL CENTRE towers (far left skyline) ===
	for cbd in [
		[Vector3(-30.0, -0.4, -40.0), Vector3(4.0, 24.0, 4.0)],
		[Vector3(-25.0, -0.4, -46.0), Vector3(3.6, 20.0, 3.6)],
		[Vector3(-34.0, -0.4, -34.0), Vector3(4.4, 17.0, 4.4)],
		[Vector3(-28.0, -0.4, -52.0), Vector3(3.2, 27.0, 3.2)],
	]:
		var cpos: Vector3 = cbd[0]
		var csz: Vector3 = cbd[1]
		_box(root, csz, cpos + Vector3(0, csz.y * 0.5, 0), mbs_glass)
		_box(root, Vector3(csz.x + 0.1, 0.25, csz.z + 0.1), cpos + Vector3(0, csz.y, 0), warm_glow)

	# Fullerton-style heritage colonnade closing the promenade's south edge
	_box(root, Vector3(36.0, 6.2, 4.5), Vector3(0, 3.1, 25.5), white_marble)
	for cx in range(-14, 16, 4):
		_cyl(root, 0.36, 0.42, 5.6, Vector3(float(cx), 2.8, 23.0), white_marble)
	_block_rect(grid, Vector3(0, 0, 24.5), Vector2(36.0, 4.0))

	# Planters with palms, architectural lamps, teak benches facing the bay
	for pp in [Vector3(-14.5, 0, -2.5), Vector3(14.5, 0, -2.5), Vector3(-15.5, 0, 9.5), Vector3(15.5, 0, 9.5), Vector3(-11.5, 0, 17.0), Vector3(11.5, 0, 17.0)]:
		_cyl(root, 1.15, 1.25, 0.45, pp + Vector3(0, 0.22, 0), concrete_mat)
		_add_palm_tree(root, grid, pp, 1.12)
	for lp in [Vector3(-6.8, 0, -4.5), Vector3(6.8, 0, -4.5), Vector3(-10.5, 0, 6.5), Vector3(10.5, 0, 6.5), Vector3(-6.0, 0, 16.5), Vector3(6.0, 0, 16.5)]:
		_add_lantern(root, lp, Color(1.0, 0.84, 0.56), 1.05)
	for bx in [-3.5, 3.5]:
		_box(root, Vector3(2.4, 0.45, 0.65), Vector3(bx, 0.24, -4.4), teak_mat)
		_block_rect(grid, Vector3(bx, 0, -4.4), Vector2(1.2, 0.4))

	# NPCs kept to the sides so the bay view stays open
	npcs.append({"id": "job_master", "name": "Valkyrie Class Mentor", "role": "job", "pos": Vector3(-5.8, 0, 2.5)})
	npcs.append({"id": "kafra", "name": "Bayfront Steward", "role": "kafra", "pos": Vector3(-9.2, 0, 6.2)})
	npcs.append({"id": "blacksmith", "name": "Master Borin (Forge)", "role": "refine", "pos": Vector3(6.2, 0, 2.5)})
	npcs.append({"id": "merchant", "name": "Marina Bay Quartermaster", "role": "shop", "pos": Vector3(9.4, 0, 6.2)})

	var p_meadow := WarpPortal.new()
	p_meadow.position = Vector3(-16.0, 0, 15.5)
	p_meadow.setup("meadow", Vector3(0, 0, -18), "Aurelia Plains (Lv 1-12)")
	root.add_child(p_meadow)
	portals.append(p_meadow)

	var p_manila := WarpPortal.new()
	p_manila.position = Vector3(17.5, 0, 1.5)
	p_manila.setup("manila", Vector3(0, 0, 14), "Intramuros — Manila Plaza (Philippines)", Color(1.0, 0.82, 0.22))
	root.add_child(p_manila)
	portals.append(p_manila)


static func _glow_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	root.add_child(mi)
	return mi


static func _cyl(root: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	root.add_child(mi)
	return mi


static func _sphere(root: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	root.add_child(mi)
	return mi


static func _add_palm_tree(root: Node3D, grid: AStarGrid2D, pos: Vector3, sc: float = 1.0) -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.46, 0.34, 0.22)
	trunk_mat.roughness = 0.85
	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.20, 0.56, 0.22)
	frond_mat.roughness = 0.65
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.16 * sc
	tm.bottom_radius = 0.30 * sc
	tm.height = 5.4 * sc
	trunk.mesh = tm
	trunk.position = pos + Vector3(0, 2.7 * sc, 0)
	trunk.rotation_degrees = Vector3(4.0, pos.x * 13.0, 3.0)
	trunk.material_override = trunk_mat
	root.add_child(trunk)
	for fi in range(7):
		var ang := float(fi) * TAU / 7.0
		var frond := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.55 * sc, 0.08 * sc, 2.8 * sc)
		frond.mesh = fm
		frond.position = pos + Vector3(cos(ang) * 1.1 * sc, 5.2 * sc, sin(ang) * 1.1 * sc)
		frond.rotation_degrees = Vector3(-24.0, -rad_to_deg(ang) + 90.0, 0.0)
		frond.material_override = frond_mat
		root.add_child(frond)
	_block_rect(grid, pos, Vector2(0.7, 0.7))


static func _add_jeepney(
	root: Node3D,
	grid: AStarGrid2D,
	pos: Vector3,
	rot_y_deg: float,
	body_col: Color,
	stripe_col: Color,
	route_text: String
) -> void:
	var jroot := Node3D.new()
	jroot.position = pos
	jroot.rotation_degrees.y = rot_y_deg
	root.add_child(jroot)

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.92, 0.94, 0.98)
	chrome_mat.metallic = 0.92
	chrome_mat.roughness = 0.14
	var dark_chrome := StandardMaterial3D.new()
	dark_chrome.albedo_color = Color(0.22, 0.24, 0.28)
	dark_chrome.metallic = 0.80
	dark_chrome.roughness = 0.28
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_col
	body_mat.metallic = 0.35
	body_mat.roughness = 0.26
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = stripe_col
	stripe_mat.metallic = 0.25
	stripe_mat.roughness = 0.28
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.09, 0.09, 0.11)
	tire_mat.roughness = 0.85
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.32, 0.50, 0.68, 0.72)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	var light_mat := _glow_mat(Color(1.0, 0.94, 0.62), 3.0)
	var amber_mat := _glow_mat(Color(1.0, 0.58, 0.12), 2.4)
	var seat_mat := StandardMaterial3D.new()
	seat_mat.albedo_color = Color(0.34, 0.16, 0.12)
	seat_mat.roughness = 0.75

	# Elongated painted Jeepney cabin + bold fiesta stripes + chrome lower rub rail
	_box(jroot, Vector3(2.15, 0.92, 5.2), Vector3(0, 0.96, 0.45), body_mat)
	_box(jroot, Vector3(2.22, 0.24, 5.26), Vector3(0, 1.02, 0.45), stripe_mat)
	_box(jroot, Vector3(2.24, 0.08, 5.28), Vector3(0, 0.62, 0.45), chrome_mat)
	# Rear open-air passenger bench seats inside cabin
	for sx in [-0.74, 0.74]:
		_box(jroot, Vector3(0.42, 0.32, 3.6), Vector3(sx, 1.15, 0.95), seat_mat)

	# Iconic stainless-steel Jeepney hood + flared front fenders + vertical chrome radiator grille
	_box(jroot, Vector3(1.58, 0.82, 1.95), Vector3(0, 1.10, -2.55), chrome_mat)
	for fx in [-0.96, 0.96]:
		_box(jroot, Vector3(0.40, 0.22, 1.85), Vector3(fx, 1.12, -2.52), chrome_mat)
	# Vertical Willys-style chrome radiator grille bars
	_box(jroot, Vector3(1.42, 0.66, 0.10), Vector3(0, 1.05, -3.52), dark_chrome)
	for gx in range(-5, 6, 2):
		_box(jroot, Vector3(0.07, 0.60, 0.14), Vector3(float(gx) * 0.11, 1.05, -3.56), chrome_mat)
	# Heavy curved chrome front bumper + side steps
	_box(jroot, Vector3(2.38, 0.26, 0.30), Vector3(0, 0.56, -3.65), chrome_mat)
	for ax in [-0.88, 0.88]:
		_cyl(jroot, 0.04, 0.04, 0.95, Vector3(ax, 1.25, -3.58), chrome_mat)
		_sphere(jroot, 0.08, 0.16, Vector3(ax, 1.74, -3.58), amber_mat)

	# Iconic Silver Horse ("Kabayo") Hood Ornaments + twin round headlights + amber turn signals
	for ox in [-0.36, 0.0, 0.36]:
		var h_sc := 1.0 if ox == 0.0 else 0.72
		_box(jroot, Vector3(0.10 * h_sc, 0.34 * h_sc, 0.38 * h_sc), Vector3(ox, 1.64, -3.15), chrome_mat)
	for hx in [-0.66, 0.66]:
		var hl := _cyl(jroot, 0.17, 0.17, 0.14, Vector3(hx, 1.14, -3.55), light_mat)
		hl.rotation_degrees.x = 90.0
		var turn := _cyl(jroot, 0.08, 0.08, 0.12, Vector3(hx * 1.42, 0.96, -3.52), amber_mat)
		turn.rotation_degrees.x = 90.0

	# Split windshield + colorful sun visor + curved canopy roof + chrome roof luggage rails
	var wind := _box(jroot, Vector3(2.02, 0.88, 0.10), Vector3(0, 1.84, -1.58), glass_mat)
	wind.rotation_degrees.x = -12.0
	_box(jroot, Vector3(0.08, 0.90, 0.14), Vector3(0, 1.84, -1.58), chrome_mat)
	var visor := _box(jroot, Vector3(2.26, 0.10, 0.55), Vector3(0, 2.24, -1.85), body_mat)
	visor.rotation_degrees.x = 18.0
	_box(jroot, Vector3(2.28, 0.18, 4.95), Vector3(0, 2.38, 0.78), stripe_mat)
	for rx in [-0.98, 0.98]:
		_box(jroot, Vector3(0.06, 0.06, 4.65), Vector3(rx, 2.58, 0.78), chrome_mat)
		for pz in [-1.45, -0.05, 1.35, 2.85]:
			_box(jroot, Vector3(0.10, 0.96, 0.10), Vector3(rx * 1.04, 1.88, pz), chrome_mat)

	# 4 Tires with Chrome Hubcaps
	for wx in [-1.14, 1.14]:
		for wz in [-2.25, 1.95]:
			var wh := _cyl(jroot, 0.50, 0.50, 0.34, Vector3(wx, 0.50, wz), tire_mat)
			wh.rotation_degrees.z = 90.0
			var hub := _cyl(jroot, 0.24, 0.24, 0.38, Vector3(wx, 0.50, wz), chrome_mat)
			hub.rotation_degrees.z = 90.0

	# Illuminated Route Signboard above Windshield (facing forward toward -Z!)
	var sign_lbl := Label3D.new()
	sign_lbl.text = route_text
	sign_lbl.position = Vector3(0, 2.74, -1.78)
	sign_lbl.rotation_degrees.y = 180.0
	sign_lbl.font_size = 28
	sign_lbl.outline_size = 8
	sign_lbl.modulate = Color(1.0, 0.94, 0.42)
	jroot.add_child(sign_lbl)

	_block_rect(grid, pos, Vector2(2.6, 3.6))


static func _add_bahay_na_bato(root: Node3D, grid: AStarGrid2D, pos: Vector3, rot_y_deg: float, wall_col: Color) -> void:
	# Authentic Spanish-Filipino colonial Bahay na Bato: adobe stone lower floor + dark wood upper volada + glowing capiz windows + clay tile roof
	var hroot := Node3D.new()
	hroot.position = pos
	hroot.rotation_degrees.y = rot_y_deg
	root.add_child(hroot)

	var stone_mat := make_pbr_mat("cobble", 3.0, Color(0.56, 0.54, 0.50))
	var upper_mat := make_pbr_mat("stucco_wall", 1.5, wall_col)
	var wood_mat := make_pbr_mat("wood_planks", 1.3, Color("#846b54"))
	var tile_mat := make_pbr_mat("roof_tile", 3.7, Color("#f5b78a"))
	var capiz_mat := _glow_mat(Color("#ffdead"), 0.36)

	# Ground floor thick adobe stone base + arched wooden carriage doorway
	_box(hroot, Vector3(5.6, 3.0, 4.6), Vector3(0, 1.5, 0), stone_mat)
	_box(hroot, Vector3(1.5, 2.2, 0.25), Vector3(0, 1.1, 2.28), wood_mat)
	# Overhanging second-floor volada gallery
	_box(hroot, Vector3(6.2, 2.9, 5.2), Vector3(0, 4.45, 0.15), upper_mat)
	_box(hroot, Vector3(6.55, 0.18, 5.6), Vector3(0, 5.92, 0.15), wood_mat)
	_box(hroot, Vector3(6.5, 0.16, 0.28), Vector3(0, 3.86, 2.82), wood_mat)
	for x in [-2.8, -1.0, 1.0, 2.8]:
		var bracket := _box(hroot, Vector3(0.22, 0.83, 0.24), Vector3(x, 2.89, 2.55), wood_mat)
		bracket.rotation_degrees.x = 35.0
	# Horizontal dark hardwood molding + ventanillas + glowing capiz-shell sliding windows
	_box(hroot, Vector3(6.3, 0.18, 5.3), Vector3(0, 3.02, 0.15), wood_mat)
	for wx in [-1.85, 0.0, 1.85]:
		_box(hroot, Vector3(1.15, 1.45, 0.14), Vector3(wx, 4.65, 2.75), capiz_mat)
		for row in range(5):
			_box(hroot, Vector3(1.24, 0.038, 0.14), Vector3(wx, 3.93 + row * 0.36, 2.84), wood_mat)
		for col in range(5):
			_box(hroot, Vector3(0.035, 1.48, 0.14), Vector3(wx - 0.58 + col * 0.29, 4.65, 2.84), wood_mat)
		for slat in range(6):
			_box(hroot, Vector3(0.055, 0.48, 0.15), Vector3(wx - 0.51 + slat * 0.204, 3.55, 2.79), wood_mat)
	# Pitched Spanish terracotta clay-tile roof
	var roof := MeshInstance3D.new()
	var rfm := CylinderMesh.new()
	rfm.radial_segments = 4
	rfm.top_radius = 0.8
	rfm.bottom_radius = 4.9
	rfm.height = 2.1
	roof.mesh = rfm
	roof.position = Vector3(0, 6.95, 0.15)
	roof.rotation_degrees.y = 45.0
	roof.material_override = tile_mat
	hroot.add_child(roof)

	_block_rect(grid, pos, Vector2(3.4, 3.2))


static func _add_masonry_arch(root: Node3D, spring: Vector3, radius: float, width: float, depth: float, stone: Material, trim: Material) -> void:
	const SEGMENTS := 13
	for i in range(SEGMENTS):
		var angle := (float(i) + 0.5) * PI / SEGMENTS
		var key := i * 2 == SEGMENTS - 1
		var radial := Vector3(cos(angle), sin(angle), 0.0)
		var block := _box(root, Vector3(width * (1.34 if key else 1.0), radius * PI / SEGMENTS * 0.96, depth),
			spring + radial * radius, trim if key else stone)
		block.rotation.z = angle
	for side in [-1.0, 1.0]:
		var foot := Vector3(side * radius, 0.0, 0.0)
		_box(root, Vector3(width, spring.y, depth), spring * Vector3(1, 0.5, 1) + foot, stone)
		_box(root, Vector3(width * 1.35, 0.19, depth + 0.12), spring + foot, trim)
		_box(root, Vector3(width * 1.45, 0.35, depth + 0.15), Vector3(spring.x, 0.19, spring.z) + foot, trim)


static func _build_manila(root: Node3D, grid: AStarGrid2D, portals: Array, npcs: Array, spawns: Array) -> void:
	# PHILIPPINES MAP: PHOTO-MATCHED INTRAMUROS — PLAZA ROMA, MANILA CATHEDRAL, FORT SANTIAGO & 3D JEEPNEYS!
	# Warm Spanish-era terracotta brick & adobe cobblestone plaza (like Fort Santiago / Plaza Roma)
	_add_ground(root, "cobble", 88.0, 24.0, Color(0.84, 0.72, 0.62), "dirt", Color(0.68, 0.58, 0.48), 0.22, 0.10, 6.0)

	# Central Intramuros Granite-Cobble Boulevard leading straight to Manila Cathedral
	var road := MeshInstance3D.new()
	var rdm := PlaneMesh.new()
	rdm.size = Vector2(9.2, 42.0)
	road.mesh = rdm
	road.position = Vector3(0, 0.03, 2.0)
	road.material_override = make_pbr_mat("cobble", 12.0, Color(0.56, 0.52, 0.48))
	root.add_child(road)

	var adobe_mat := make_pbr_mat("cobble", 4.0, Color(0.58, 0.56, 0.52))
	var adobe_dark := make_pbr_mat("cobble", 3.0, Color(0.42, 0.40, 0.37))
	var brick_mat := StandardMaterial3D.new()
	brick_mat.albedo_color = Color(0.66, 0.34, 0.24)
	brick_mat.roughness = 0.78
	var statue_white := StandardMaterial3D.new()
	statue_white.albedo_color = Color(0.95, 0.94, 0.90)
	statue_white.roughness = 0.35
	var dark_door := StandardMaterial3D.new()
	dark_door.albedo_color = Color(0.22, 0.14, 0.10)
	dark_door.roughness = 0.72
	var warm_glow := _glow_mat(Color(1.0, 0.88, 0.56), 2.0)
	var rose_glow := _glow_mat(Color(1.0, 0.76, 0.38), 1.8)

	# === 1. PHOTO-MATCHED MANILA CATHEDRAL (North Centerpiece facing Plaza Roma at Z = -27.5) ===
	var mc := Vector3(0.0, 0.0, -27.5)
	# Wide weathered adobe-stone lower facade
	_box(root, Vector3(17.6, 6.4, 5.2), mc + Vector3(0, 3.2, 0), adobe_mat)
	# Ornate horizontal stone cornice & carved parapet
	_box(root, Vector3(18.2, 0.48, 5.6), mc + Vector3(0, 6.55, 0.15), adobe_dark)
	for ci in range(-8, 9):
		_box(root, Vector3(0.32, 0.55, 0.42), mc + Vector3(float(ci) * 1.0, 6.1, 2.75), adobe_dark)
	for arch in [[0.0, 2.1, 2.8], [-5.4, 1.45, 2.15], [5.4, 1.45, 2.15]]:
		var ax: float = arch[0]
		var ar: float = arch[1]
		var ah: float = arch[2]
		_box(root, Vector3(ar * 1.86, ah, 0.08), mc + Vector3(ax, ah * 0.5, 2.65), dark_door)
		var tympanum := _cyl(root, ar * 0.93, ar * 0.93, 0.07, mc + Vector3(ax, ah, 2.65), dark_door)
		tympanum.rotation_degrees.x = 90.0
		_add_masonry_arch(root, mc + Vector3(ax, ah, 2.78), ar, 0.32, 0.28, adobe_mat, adobe_dark)
		_add_masonry_arch(root, mc + Vector3(ax, ah, 2.71), ar + 0.35, 0.31, 0.21, adobe_dark, adobe_mat)
	# 4 Tall White Marble Saint Statues standing on stone piers across the lower facade!
	for sx in [-7.8, -3.1, 3.1, 7.8]:
		_box(root, Vector3(0.75, 2.5, 0.55), mc + Vector3(sx, 1.25, 2.75), adobe_dark)
		_cyl(root, 0.24, 0.32, 1.55, mc + Vector3(sx, 3.3, 2.78), statue_white)
		_sphere(root, 0.24, 0.48, mc + Vector3(sx, 4.25, 2.78), statue_white)
	# Central Upper Tier with Iconic Circular Rose Window, 2 Upper White Statues & Crown Cross!
	_box(root, Vector3(8.6, 3.6, 4.4), mc + Vector3(0, 8.5, -0.1), adobe_mat)
	_box(root, Vector3(9.0, 0.38, 4.7), mc + Vector3(0, 10.35, 0.0), adobe_dark)
	var pediment := MeshInstance3D.new()
	var gable := PrismMesh.new()
	gable.size = Vector3(8.4, 1.5, 3.8)
	pediment.mesh = gable
	pediment.position = mc + Vector3(0, 11.18, -0.12)
	pediment.material_override = adobe_mat
	root.add_child(pediment)
	for side in [-1.0, 1.0]:
		var coping := _box(root, Vector3(4.55, 0.22, 4.14), mc + Vector3(side * 2.1, 11.25, -0.12), adobe_dark)
		coping.rotation_degrees.z = side * -19.5
	# Glowing circular Rose Window + stone frame
	var rose_frame := MeshInstance3D.new()
	var rfm := TorusMesh.new()
	rfm.inner_radius = 0.95
	rfm.outer_radius = 1.18
	rose_frame.mesh = rfm
	rose_frame.position = mc + Vector3(0, 8.2, 2.22)
	rose_frame.rotation_degrees.x = 90.0
	rose_frame.material_override = adobe_dark
	root.add_child(rose_frame)
	var rose_glass := _cyl(root, 0.95, 0.95, 0.14, mc + Vector3(0, 8.2, 2.18), rose_glow)
	rose_glass.rotation_degrees.x = 90.0
	for spoke in range(8):
		var angle := float(spoke) * TAU / 8.0
		var radial := Vector3(cos(angle), sin(angle), 0.0)
		var tracery := _box(root, Vector3(0.87, 0.055, 0.07), mc + Vector3(0, 8.2, 2.29) + radial * 0.48, adobe_dark)
		tracery.rotation.z = angle
	_sphere(root, 0.16, 0.32, mc + Vector3(0, 8.2, 2.26), adobe_dark)
	# 2 Upper White Marble Statues flanking the Rose Window
	for usx in [-3.4, 3.4]:
		_cyl(root, 0.22, 0.28, 1.45, mc + Vector3(usx, 7.55, 2.25), statue_white)
		_sphere(root, 0.22, 0.44, mc + Vector3(usx, 8.42, 2.25), statue_white)
	# Grand Cross atop Manila Cathedral
	_box(root, Vector3(0.22, 1.55, 0.22), mc + Vector3(0, 12.1, 0.4), statue_white)
	_box(root, Vector3(0.95, 0.22, 0.22), mc + Vector3(0, 12.35, 0.4), statue_white)

	# Iconic Left Bell Tower (Clock Face + Octagonal Domed Cupola & Spire!)
	var bt := mc + Vector3(-7.4, 0.0, -1.6)
	_box(root, Vector3(3.4, 10.4, 3.4), bt + Vector3(0, 5.2, 0), adobe_mat)
	_box(root, Vector3(3.8, 0.42, 3.8), bt + Vector3(0, 10.5, 0), adobe_dark)
	# White round tower clock face
	var bclk := _cyl(root, 0.58, 0.58, 0.12, bt + Vector3(0, 10.9, 1.75), warm_glow)
	bclk.rotation_degrees.x = 90.0
	# Octagonal domed cupola & cross spire
	_cyl(root, 1.35, 1.55, 2.2, bt + Vector3(0, 11.75, 0), adobe_mat)
	_sphere(root, 1.45, 2.2, bt + Vector3(0, 13.1, 0), adobe_dark)
	_cyl(root, 0.04, 0.10, 1.5, bt + Vector3(0, 14.5, 0), statue_white)
	_block_rect(grid, mc, Vector2(10.0, 3.6))

	# === 2. FORT SANTIAGO STONE BASTION WALLS (Sloped Dark Adobe + Terracotta Brick Parapets) ===
	for side_x in [-18.5, 18.5]:
		# Sloped battered stone bastion wall + warm terracotta brick parapet cap (just like real Intramuros walls!)
		_box(root, Vector3(2.8, 3.4, 38.0), Vector3(side_x, 1.7, -2.0), adobe_dark)
		_box(root, Vector3(2.2, 0.95, 38.0), Vector3(side_x, 3.85, -2.0), brick_mat)
		_block_rect(grid, Vector3(side_x, 0, -2.0), Vector2(2.0, 19.0))
	# Fort Santiago Carved Stone Gate Relief on West Bastion
	var fsg := Vector3(-16.8, 0.0, -8.5)
	_box(root, Vector3(1.2, 5.8, 5.2), fsg + Vector3(0, 2.9, 0), adobe_mat)
	_box(root, Vector3(1.4, 2.8, 2.2), fsg + Vector3(0.15, 1.4, 0), dark_door)
	_box(root, Vector3(1.5, 0.42, 5.6), fsg + Vector3(0, 5.9, 0), adobe_dark)
	for fz in [-2.2, 0.0, 2.2]:
		_cyl(root, 0.05, 0.24, 1.1, fsg + Vector3(0.2, 6.6, fz), adobe_mat)

	# === 3. BAHAY NA BATO SPANISH-FILIPINO COLONIAL HOUSES (Capiz Windows & Terracotta Roofs) ===
	_add_bahay_na_bato(root, grid, Vector3(-14.2, 0, 10.5), 90.0, Color(0.86, 0.78, 0.62))
	_add_bahay_na_bato(root, grid, Vector3(14.2, 0, 10.5), -90.0, Color(0.88, 0.74, 0.56))
	_add_bahay_na_bato(root, grid, Vector3(14.2, 0, -6.5), -90.0, Color(0.82, 0.76, 0.64))

	# === 4. 4 COLORFUL DETAILED 3D PHILIPPINE JEEPNEYS (Chrome Grilles, Horse Ornaments & Route Signs!) ===
	_add_jeepney(root, grid, Vector3(-6.2, 0, 5.0), 158.0, Color(0.86, 0.14, 0.18), Color(1.0, 0.84, 0.14), "QUIAPO — INTRAMUROS")
	_add_jeepney(root, grid, Vector3(6.4, 0, 3.8), -155.0, Color(0.12, 0.34, 0.86), Color(1.0, 0.92, 0.22), "LUNETA — TAFT AVE")
	_add_jeepney(root, grid, Vector3(-7.0, 0, -6.2), 148.0, Color(0.12, 0.68, 0.36), Color(1.0, 0.52, 0.14), "DIVISORIA — MANILA")
	_add_jeepney(root, grid, Vector3(7.2, 0, -6.8), -150.0, Color(0.95, 0.76, 0.12), Color(0.88, 0.16, 0.24), "CUBAO — ESPAÑA")

	# === 5. OVERHEAD FIESTA BANDERITAS (Festive Pennants Draped High Across Intramuros!) ===
	var band_cols := [Color(0.95, 0.16, 0.22), Color(1.0, 0.86, 0.14), Color(0.14, 0.42, 0.95), Color(0.20, 0.82, 0.36)]
	for bz in [-1.5, 7.5]:
		for bi in range(-9, 10, 2):
			var flag := MeshInstance3D.new()
			var fm := PrismMesh.new()
			fm.size = Vector3(0.68, 0.64, 0.06)
			flag.mesh = fm
			var sag := -0.7 * (1.0 - pow(float(bi) / 9.0, 2.0))
			flag.position = Vector3(float(bi) * 1.25, 6.4 + sag, bz)
			flag.rotation_degrees.z = 180.0
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = band_cols[absi(bi + int(bz)) % band_cols.size()]
			fmat.emission_enabled = true
			fmat.emission = fmat.albedo_color
			fmat.emission_energy_multiplier = 0.42
			flag.material_override = fmat
			root.add_child(flag)

	# Tropical Palms & Spanish Wrought-Iron Street Lamps
	for pp in [Vector3(-11.8, 0, -14.5), Vector3(11.8, 0, -14.5), Vector3(-11.5, 0, 2.5), Vector3(11.5, 0, 2.5), Vector3(-10.5, 0, 17.5), Vector3(10.5, 0, 17.5)]:
		_add_palm_tree(root, grid, pp, 1.15)
	for lp in [Vector3(-4.8, 0, -12.5), Vector3(4.8, 0, -12.5), Vector3(-4.8, 0, 11.5), Vector3(4.8, 0, 11.5)]:
		_add_lantern(root, lp, Color(1.0, 0.80, 0.44), 1.1)

	# Friendly Manila NPCs
	npcs.append({"id": "kafra", "name": "Intramuros Guide", "role": "kafra", "pos": Vector3(-3.8, 0, 14.2)})
	npcs.append({
		"id": "plaza_lamplighter", "name": "Plaza Lamplighter", "role": "story", "pos": Vector3(3.2, 0, 7.8),
		"dialogue": "An Ember Slime came in with the shipment. It's still by the east side of the plaza. Drive it off before it burns the last tin of oil, then tell the Guide we have one tin left.",
	})

	# Portal back to Singapore (Marina Bay)
	var p_sg := WarpPortal.new()
	p_sg.position = Vector3(0, 0, 21.5)
	p_sg.setup("town", Vector3(14.0, 0, 1.5), "Marina Bay — Singapore", Color(0.35, 0.88, 1.0))
	root.add_child(p_sg)
	portals.append(p_sg)

	spawns.append({"id": "drops", "pos": Vector3(6.0, 0, 11.0)})
	# Outer Plaza Patrol Monsters (Lv 15-32)
	for pos in [Vector3(-9.5, 0, -13.5), Vector3(9.5, 0, -13.5)]:
		spawns.append({"id": "wolf", "pos": pos})
	for pos in [Vector3(0, 0, -14.5), Vector3(-3.8, 0, -15.5), Vector3(3.8, 0, -15.5)]:
		spawns.append({"id": "pharaoh_guard", "pos": pos})


static func _build_meadow(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	_add_ground(root, "grass", 80.0, 20.0, Color(0.84, 0.90, 0.78), "dirt", Color(0.76, 0.72, 0.56), 0.32, 0.14, 7.5)
	_add_grass_field(
		root, 2600, 24.5,
		[Vector4(0, 0, 3.0, 24.0), Vector4(11.0, 2.0, 12.5, 2.9), Vector4(-11.5, 0, 3.6, 26.0)],
		Color(0.18, 0.42, 0.14), Color(0.56, 0.84, 0.28), 42
	)

	# Winding golden dirt footpath
	var path := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.6, 42.0)
	path.mesh = pm
	path.position = Vector3(0, 0.03, 0)
	path.material_override = make_pbr_mat("dirt", 8.0)
	root.add_child(path)

	var path_e := MeshInstance3D.new()
	var pme := PlaneMesh.new()
	pme.size = Vector2(24.0, 4.4)
	path_e.mesh = pme
	path_e.position = Vector3(11, 0.035, 2)
	path_e.material_override = make_pbr_mat("dirt", 6.0)
	root.add_child(path_e)

	# Sparkling stream with wooden bridge
	var river := MeshInstance3D.new()
	var rm := PlaneMesh.new()
	rm.size = Vector2(5.5, 58.0)
	river.mesh = rm
	river.position = Vector3(-11.5, 0.05, 0)
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/stylized_water.gdshader")
	river.material_override = wmat
	root.add_child(river)

	var bridge_wood := make_pbr_mat("wood_planks", 2.5)
	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6.8, 0.30, 3.8)
	bridge.mesh = bm
	bridge.position = Vector3(-11.5, 0.22, 4.0)
	bridge.material_override = bridge_wood
	root.add_child(bridge)
	# 3D Bridge corner posts and side handrails
	for bz in [2.25, 5.75]:
		var rail := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(6.8, 0.14, 0.14)
		rail.mesh = rbm
		rail.position = Vector3(-11.5, 1.15, bz)
		rail.material_override = bridge_wood
		root.add_child(rail)
		for bx in [-14.7, -11.5, -8.3]:
			var bp := MeshInstance3D.new()
			var bpm := BoxMesh.new()
			bpm.size = Vector3(0.22, 1.15, 0.22)
			bp.mesh = bpm
			bp.position = Vector3(bx, 0.72, bz)
			bp.material_override = bridge_wood
			root.add_child(bp)

	# Scenic Windmill, Bushes & Boulders in Sunlit Meadow
	_add_prop_3d(root, grid, "town/Mill", Vector3(-18.5, 0, -16.5), 2.1, 35.0, Vector2(3.8, 3.8))
	for bp in [Vector3(-4.5, 0, -11), Vector3(6.5, 0, -10), Vector3(12, 0, -13), Vector3(-6.5, 0, 12), Vector3(10.5, 0, 12)]:
		_add_prop_3d(root, grid, "nature/BushBerries_1", bp, 1.35, bp.x * 23.0)
	for rp in [Vector3(-15, 0, -8), Vector3(14, 0, 5), Vector3(-7, 0, 15)]:
		_add_prop_3d(root, grid, "polyhaven/boulder_01/boulder_01.gltf", rp, 1.35, rp.z * 19.0, Vector2(1.2, 1.2))
	_add_prop_3d(root, grid, "polyhaven/rock_moss_set_01/rock_moss_set_01.gltf", Vector3(7.5, 0, -12.5), 1.4, 25.0, Vector2(1.2, 1.2))

	# Trees around the sunlit field
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for tp in [
		Vector3(-6, 0, -14), Vector3(8, 0, -15), Vector3(16, 0, -9), Vector3(-18, 0, -12),
		Vector3(-19, 0, 12), Vector3(14, 0, 13), Vector3(7, 0, 18), Vector3(-5, 0, 16),
		Vector3(19, 0, -16), Vector3(-17, 0, 2)
	]:
		_add_tree(root, grid, tp, rng.randf_range(0.95, 1.35))

	_add_lantern(root, Vector3(3.2, 0, -17.5))
	_add_lantern(root, Vector3(18.5, 0, 4.5))

	# Portals
	var p_town := WarpPortal.new()
	p_town.position = Vector3(0, 0, -22)
	p_town.setup("town", Vector3(-13.0, 0, 14.0), "Marina Bay — Singapore")
	root.add_child(p_town)
	portals.append(p_town)

	var p_woods := WarpPortal.new()
	p_woods.position = Vector3(22, 0, 2)
	p_woods.setup("woods", Vector3(-18, 0, 0), "Elderglen Forest (Lv 12-28)", Color(0.42, 0.95, 0.56))
	root.add_child(p_woods)
	portals.append(p_woods)

	var p_desert := WarpPortal.new()
	p_desert.position = Vector3(-22, 0, 4)
	p_desert.setup("desert", Vector3(18, 0, 0), "Sunscorch Wastes (Lv 20-36)", Color(1.0, 0.76, 0.30))
	root.add_child(p_desert)
	portals.append(p_desert)

	# Monster Spawns
	for pos in [Vector3(-4, 0, -5), Vector3(5, 0, -6), Vector3(-3, 0, 6), Vector3(8, 0, 8)]:
		spawns.append({"id": "poring", "pos": pos})
	for pos in [Vector3(11, 0, -3), Vector3(-16, 0, -4), Vector3(6, 0, 13)]:
		spawns.append({"id": "drops", "pos": pos})
	for pos in [Vector3(-16, 0, 8), Vector3(13, 0, 7)]:
		spawns.append({"id": "lunatic", "pos": pos})
	for pos in [Vector3(16, 0, -4), Vector3(15, 0, 10)]:
		spawns.append({"id": "hornet", "pos": pos})


static func _build_woods(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	_add_ground(root, "forest_floor", 80.0, 20.0, Color(0.92, 0.96, 0.90), "grass", Color(0.42, 0.62, 0.44), 0.40, 0.36, 8.5)
	_add_grass_field(
		root, 2200, 24.0,
		[Vector4(-22.0, 0, 3.5, 3.5), Vector4(0, -22.0, 3.5, 3.5)],
		Color(0.09, 0.28, 0.18), Color(0.32, 0.66, 0.44), 99
	)

	# Dense ancient trees + mystical spirit lanterns
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for tp in [
		Vector3(-14, 0, -14), Vector3(-6, 0, -16), Vector3(8, 0, -14), Vector3(16, 0, -12),
		Vector3(-16, 0, 11), Vector3(-11, 0, 16), Vector3(9, 0, 16), Vector3(16, 0, 12),
		Vector3(-7, 0, -7), Vector3(11, 0, 4), Vector3(-13, 0, -5), Vector3(18, 0, -2)
	]:
		_add_tree(root, grid, tp, rng.randf_range(0.92, 1.18), true)

	for lp in [Vector3(-12, 0, 2), Vector3(0, 0, 2), Vector3(0, 0, -14), Vector3(10, 0, -6)]:
		_add_lantern(root, lp, Color(0.45, 0.95, 0.82), 2.8)
	for rp in [Vector3(-8, 0, -3), Vector3(9, 0, -10), Vector3(-12, 0, 9)]:
		_add_prop_3d(root, grid, "polyhaven/rock_moss_set_01/rock_moss_set_01.gltf", rp, 1.55, rp.x * 29.0, Vector2(1.2, 1.2))

	# Portals
	var p_meadow := WarpPortal.new()
	p_meadow.position = Vector3(-22, 0, 0)
	p_meadow.setup("meadow", Vector3(18, 0, 2), "Aurelia Plains")
	root.add_child(p_meadow)
	portals.append(p_meadow)

	var p_crypt := WarpPortal.new()
	p_crypt.position = Vector3(0, 0, -22)
	p_crypt.setup("crypt", Vector3(0, 0, 18), "Ashen Catacombs [Boss Sanctum]", Color(0.85, 0.35, 1.0))
	root.add_child(p_crypt)
	portals.append(p_crypt)

	var p_glacier := WarpPortal.new()
	p_glacier.position = Vector3(22, 0, 0)
	p_glacier.setup("glacier", Vector3(-18, 0, 0), "Frostpeak Glaciers (Lv 32-55)", Color(0.48, 0.88, 1.0))
	root.add_child(p_glacier)
	portals.append(p_glacier)

	# Monster Spawns
	for pos in [Vector3(-9, 0, 5), Vector3(-3, 0, 9), Vector3(6, 0, 8)]:
		spawns.append({"id": "spore", "pos": pos})
	for pos in [Vector3(5, 0, -2), Vector3(12, 0, -4), Vector3(-7, 0, -9)]:
		spawns.append({"id": "wolf", "pos": pos})
	for pos in [Vector3(2, 0, -11), Vector3(11, 0, 8), Vector3(-10, 0, -12)]:
		spawns.append({"id": "willow", "pos": pos})


static func _build_crypt(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	_add_ground(root, "crypt_stone", 68.0, 18.0, Color(0.92, 0.90, 1.0), "forest_floor", Color(0.18, 0.14, 0.26), 0.28, 0.68, 0.0)

	# Hand-modeled Gothic Dungeon Columns, Entrance Arch, Candelabras & Treasure
	var pmat := make_pbr_mat("crypt_stone", 2.0, Color(0.75, 0.72, 0.85))
	_add_prop_3d(root, grid, "dungeon/Entrance", Vector3(0, 0, -21.5), 2.6, 0.0, Vector2(4.0, 1.5))
	_add_prop_3d(root, grid, "dungeon/Chest_gold", Vector3(-5.5, 0, -18.5), 1.8, 25.0)
	_add_prop_3d(root, grid, "dungeon/Chest_gold", Vector3(5.5, 0, -18.5), 1.8, -25.0)
	for cz in [12, 6, 0, -6]:
		var rug := _add_prop_3d(root, grid, "dungeon/Carpet", Vector3(0, 0.02, cz), 1.0, 0.0)
		if rug != null:
			rug.scale = Vector3(1.8, 0.08, 2.2)
	for z in [-14, -4, 6, 14]:
		for x in [-9, 9]:
			_add_prop_3d(root, grid, "dungeon/Column", Vector3(x, 0, z), 2.1, 0.0, Vector2(1.4, 1.4))
			_add_prop_3d(root, grid, "dungeon/Candelabrum_tall", Vector3(x * 0.72, 0, z + 1.4), 1.6, 0.0)
			_add_lantern(root, Vector3(x * 0.78, 0, z), Color(1.0, 0.42, 0.18), 3.4)

		# Overhead 3D gothic stone cross-beam spanning the nave
		var beam := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(19.6, 1.0, 1.35)
		beam.mesh = bb
		beam.position = Vector3(0, 8.2, z)
		beam.material_override = pmat
		root.add_child(beam)

	# Stepped 3D stone MVP Boss Dais beneath the glowing ritual circle
	var dais := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 6.2
	dm.bottom_radius = 6.8
	dm.height = 0.28
	dais.mesh = dm
	dais.position = Vector3(0, 0.14, -13.0)
	dais.material_override = pmat
	root.add_child(dais)

	# Glowing purple MVP ritual circle at the north altar
	var altar := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(10.5, 10.5)
	altar.mesh = q
	altar.rotation_degrees.x = -90.0
	altar.position = Vector3(0, 0.30, -13.0)
	var amat := ShaderMaterial.new()
	amat.shader = load("res://shaders/magic_circle.gdshader")
	amat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	amat.set_shader_parameter("rune_color", Color(0.88, 0.24, 1.0, 0.9))
	amat.set_shader_parameter("spin_speed", 0.55)
	altar.material_override = amat
	root.add_child(altar)

	var boss_light := OmniLight3D.new()
	boss_light.position = Vector3(0, 4.0, -13.0)
	boss_light.light_color = Color(0.92, 0.32, 1.0)
	boss_light.light_energy = 4.2
	boss_light.omni_range = 16.0
	root.add_child(boss_light)

	# Return Portal
	var p_woods := WarpPortal.new()
	p_woods.position = Vector3(0, 0, 22)
	p_woods.setup("woods", Vector3(0, 0, -18), "Elderglen Forest")
	root.add_child(p_woods)
	portals.append(p_woods)

	# Dungeon Mobs + Dread Archlich [BOSS]!
	for pos in [Vector3(-5, 0, 8), Vector3(5, 0, 8), Vector3(-6, 0, -2), Vector3(6, 0, -2)]:
		spawns.append({"id": "skeleton", "pos": pos})
	for pos in [Vector3(-12, 0, -8), Vector3(12, 0, -8)]:
		spawns.append({"id": "gargoyle", "pos": pos})
	spawns.append({"id": "dark_lord_mvp", "pos": Vector3(0, 0, -13)})


static func _build_desert(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	# Golden Sunscorch Dunes & Sandstone
	_add_ground(root, "sand_ripples", 84.0, 16.0, Color.WHITE, "dirt", Color(0.89, 0.72, 0.50), 0.53, 0.0, 8.0)

	# Sparkling Desert Oasis Pool
	var oasis := MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = 5.4
	om.bottom_radius = 5.6
	om.height = 0.14
	oasis.mesh = om
	oasis.position = Vector3(-7.5, 0.04, 4.5)
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/stylized_water.gdshader")
	oasis.material_override = wmat
	root.add_child(oasis)
	for ob in [Vector3(-12.5, 0, 2.0), Vector3(-4.0, 0, 8.8), Vector3(-9.5, 0, 9.2)]:
		_add_prop_3d(root, grid, "nature/Bush_1", ob, 1.25, ob.x * 17.0)

	# Ancient Sun-bleached Ruins, Broken Columns, Bonfires & Dead Trees
	_add_prop_3d(root, grid, "dungeon/Entrance", Vector3(0, 0, -19.5), 2.5, 0.0, Vector2(3.8, 1.5))
	for cp in [Vector3(-9, 0, -10), Vector3(9, 0, -10), Vector3(-13, 0, -2), Vector3(13, 0, -2), Vector3(8, 0, 10)]:
		_add_prop_3d(root, grid, "dungeon/Column_Broken", cp, 2.1, cp.x * 13.0, Vector2(1.2, 1.2))
	for bp in [Vector3(-16, 0, -12), Vector3(16, 0, -14), Vector3(14, 0, 12), Vector3(-15, 0, 14)]:
		_add_prop_3d(root, grid, "polyhaven/boulder_01/boulder_01.gltf", bp, 1.55, bp.z * 21.0, Vector2(1.4, 1.4))
	for dt in [Vector3(-18, 0, 6), Vector3(17, 0, 4), Vector3(-12, 0, -17), Vector3(12, 0, -17)]:
		_add_prop_3d(root, grid, "nature/BirchTree_Dead_1", dt, 1.75, dt.x * 29.0, Vector2(0.8, 0.8))
	_add_prop_3d(root, grid, "town/Bonfire_Lit", Vector3(3.5, 0, 5.5), 1.6, 0.0)
	_add_prop_3d(root, grid, "dungeon/Bones", Vector3(-3.5, 0, -5.0), 1.6, 40.0)
	_add_lantern(root, Vector3(3.5, 0, 5.5), Color(1.0, 0.62, 0.22), 3.6)

	# Portals
	var p_meadow := WarpPortal.new()
	p_meadow.position = Vector3(22, 0, 0)
	p_meadow.setup("meadow", Vector3(-18, 0, 4), "Aurelia Plains", Color(0.55, 0.95, 0.48))
	root.add_child(p_meadow)
	portals.append(p_meadow)

	var p_volcano := WarpPortal.new()
	p_volcano.position = Vector3(0, 0, -22)
	p_volcano.setup("volcano", Vector3(0, 0, 18), "Obsidian Caldera [Boss] (Lv 45-65)", Color(1.0, 0.34, 0.14))
	root.add_child(p_volcano)
	portals.append(p_volcano)

	# Sunscorch Wastes Spawns
	for pos in [Vector3(-4, 0, 10), Vector3(6, 0, 11), Vector3(-12, 0, -5)]:
		spawns.append({"id": "dune_viper", "pos": pos})
	for pos in [Vector3(9, 0, 3), Vector3(12, 0, -7)]:
		spawns.append({"id": "sun_wasp", "pos": pos})
	for pos in [Vector3(-6, 0, -12), Vector3(5, 0, -9)]:
		spawns.append({"id": "sand_stalker", "pos": pos})
	for pos in [Vector3(-2, 0, -15), Vector3(3, 0, -15)]:
		spawns.append({"id": "pharaoh_guard", "pos": pos})


static func _build_glacier(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	# Snow & Glacial Ice Terrain
	_add_ground(root, "snowpack", 84.0, 17.0, Color.WHITE, "crypt_stone", Color(0.66, 0.82, 0.96), 0.45, 0.44, 8.5)

	# Sculpted Translucent Ice Crystal Spires
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.58, 0.88, 1.0, 0.85)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.08
	ice_mat.metallic = 0.15
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.32, 0.72, 1.0)
	ice_mat.emission_energy_multiplier = 1.35
	for sp_pos in [
		Vector3(-12, 0, -10), Vector3(12, 0, -10), Vector3(-15, 0, 4),
		Vector3(15, 0, 4), Vector3(-8, 0, -17), Vector3(8, 0, -17), Vector3(0, 0, -21)
	]:
		var spire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 1.45
		cm.height = 6.5 + absf(sp_pos.x) * 0.18
		cm.radial_segments = 6
		spire.mesh = cm
		spire.position = Vector3(sp_pos.x, cm.height * 0.5 - 0.2, sp_pos.z)
		spire.rotation_degrees = Vector3(sp_pos.z * 0.4, sp_pos.x * 11.0, sp_pos.x * 0.3)
		spire.material_override = ice_mat
		root.add_child(spire)
		_block_rect(grid, sp_pos, Vector2(1.4, 1.4))

	# Alpine Pines & Glacial Boulders
	for tp in [
		Vector3(-18, 0, -12), Vector3(-19, 0, 10), Vector3(18, 0, -12), Vector3(19, 0, 10),
		Vector3(-11, 0, 14), Vector3(11, 0, 14), Vector3(-16, 0, -4), Vector3(16, 0, -4)
	]:
		_add_tree(root, grid, tp, 1.35, true)
	for rp in [Vector3(-9, 0, 6), Vector3(9, 0, 6), Vector3(-14, 0, -16), Vector3(14, 0, -16)]:
		_add_prop_3d(root, grid, "polyhaven/boulder_01/boulder_01.gltf", rp, 1.45, rp.x * 23.0, Vector2(1.3, 1.3))

	# Frozen Sovereign Boss Altar
	var altar := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(11.0, 11.0)
	altar.mesh = q
	altar.rotation_degrees.x = -90.0
	altar.position = Vector3(0, 0.08, -13.0)
	var amat := ShaderMaterial.new()
	amat.shader = load("res://shaders/magic_circle.gdshader")
	amat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	amat.set_shader_parameter("rune_color", Color(0.35, 0.85, 1.0, 0.92))
	amat.set_shader_parameter("spin_speed", 0.48)
	altar.material_override = amat
	root.add_child(altar)

	var boss_light := OmniLight3D.new()
	boss_light.position = Vector3(0, 4.2, -13.0)
	boss_light.light_color = Color(0.60, 0.77, 1.0)
	boss_light.light_energy = 2.7
	boss_light.omni_range = 18.0
	root.add_child(boss_light)

	# Portal back to Elderglen Forest
	var p_woods := WarpPortal.new()
	p_woods.position = Vector3(-22, 0, 0)
	p_woods.setup("woods", Vector3(18, 0, 0), "Elderglen Forest", Color(0.42, 0.95, 0.56))
	root.add_child(p_woods)
	portals.append(p_woods)

	# Glacier Spawns + Glacier Sovereign [BOSS]
	for pos in [Vector3(-7, 0, 10), Vector3(6, 0, 10), Vector3(-4, 0, 2)]:
		spawns.append({"id": "glacier_slime", "pos": pos})
	for pos in [Vector3(9, 0, 1), Vector3(-10, 0, -4), Vector3(10, 0, -6)]:
		spawns.append({"id": "direwolf", "pos": pos})
	for pos in [Vector3(-6, 0, -9), Vector3(6, 0, -9)]:
		spawns.append({"id": "frost_stalker", "pos": pos})
	spawns.append({"id": "glacier_boss", "pos": Vector3(0, 0, -13)})


static func _build_volcano(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	# Charred Volcanic Basalt & Ember Cracks
	_add_ground(root, "basalt", 80.0, 14.0, Color.WHITE, "dirt", Color(0.40, 0.23, 0.17), 0.39, 0.08, 7.5)

	# Glowing Molten Lava Channels flanking the Caldera
	var lava_mat := StandardMaterial3D.new()
	lava_mat.albedo_color = Color(1.0, 0.34, 0.06)
	lava_mat.emission_enabled = true
	lava_mat.emission = Color(1.0, 0.36, 0.05)
	lava_mat.emission_energy_multiplier = 3.2
	lava_mat.roughness = 0.25
	for lx in [-16.5, 16.5]:
		var lava := MeshInstance3D.new()
		var lm := PlaneMesh.new()
		lm.size = Vector2(7.5, 62.0)
		lava.mesh = lm
		lava.position = Vector3(lx, 0.06, 0)
		lava.material_override = lava_mat
		root.add_child(lava)
		var lglow := OmniLight3D.new()
		lglow.position = Vector3(lx * 0.72, 2.5, 0)
		lglow.light_color = Color(1.0, 0.49, 0.20)
		lglow.light_energy = 3.0
		lglow.omni_range = 18.0
		root.add_child(lglow)

	# Obsidian Pillars, Volcanic Boulders & Flaming Braziers
	_add_prop_3d(root, grid, "dungeon/Entrance", Vector3(0, 0, -21.5), 2.7, 0.0, Vector2(4.0, 1.5))
	for z in [-14, -4, 6]:
		for x in [-9.5, 9.5]:
			_add_prop_3d(root, grid, "dungeon/Column", Vector3(x, 0, z), 2.1, 0.0, Vector2(1.4, 1.4))
			_add_prop_3d(root, grid, "town/Bonfire_Lit", Vector3(x * 0.78, 0, z + 1.5), 1.5, 0.0)
			_add_lantern(root, Vector3(x * 0.78, 0, z + 1.5), Color(1.0, 0.36, 0.08), 3.8)
	for bp in [Vector3(-11, 0, 14), Vector3(11, 0, 14), Vector3(-11, 0, -18), Vector3(11, 0, -18)]:
		_add_prop_3d(root, grid, "polyhaven/boulder_01/boulder_01.gltf", bp, 1.5, bp.x * 19.0, Vector2(1.4, 1.4))

	# Blazing Boss Ritual Altar
	var altar := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(11.5, 11.5)
	altar.mesh = q
	altar.rotation_degrees.x = -90.0
	altar.position = Vector3(0, 0.12, -13.0)
	var amat := ShaderMaterial.new()
	amat.shader = load("res://shaders/magic_circle.gdshader")
	amat.set_shader_parameter("circle_tex", load("res://assets/textures/magic_circle.png"))
	amat.set_shader_parameter("rune_color", Color(1.0, 0.32, 0.08, 0.95))
	amat.set_shader_parameter("spin_speed", 0.65)
	altar.material_override = amat
	root.add_child(altar)

	var boss_light := OmniLight3D.new()
	boss_light.position = Vector3(0, 4.4, -13.0)
	boss_light.light_color = Color(1.0, 0.65, 0.42)
	boss_light.light_energy = 3.8
	boss_light.omni_range = 19.0
	root.add_child(boss_light)

	# Portal back to Sunscorch Wastes
	var p_desert := WarpPortal.new()
	p_desert.position = Vector3(0, 0, 22)
	p_desert.setup("desert", Vector3(0, 0, -18), "Sunscorch Wastes", Color(1.0, 0.76, 0.30))
	root.add_child(p_desert)
	portals.append(p_desert)

	# Volcanic Spawns + Inferno Overlord [BOSS]
	for pos in [Vector3(-5, 0, 10), Vector3(5, 0, 10)]:
		spawns.append({"id": "magma_slime", "pos": pos})
	for pos in [Vector3(-6, 0, 2), Vector3(6, 0, 2)]:
		spawns.append({"id": "cinder_fang", "pos": pos})
	for pos in [Vector3(-6, 0, -6), Vector3(6, 0, -6)]:
		spawns.append({"id": "ashen_reaver", "pos": pos})
	spawns.append({"id": "inferno_boss", "pos": Vector3(0, 0, -13)})
