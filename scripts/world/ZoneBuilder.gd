class_name ZoneBuilder
extends Node

const GRID_HALF := 28  # 56x56 cell grid (-28..+28)
const CELL_SIZE := 1.0


static func make_pbr_mat(tex_name: String, uv_scale: float = 12.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s_albedo.png" % tex_name)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_normal.png" % tex_name)
	m.normal_scale = 1.25
	m.roughness_texture = load("res://assets/textures/%s_roughness.png" % tex_name)
	m.albedo_color = tint
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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

	# Environment + Lighting
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.35
	env.fog_enabled = true
	env.fog_density = 0.006

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	root.add_child(sun)

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	match zone_id:
		"town":
			sky_mat.sky_top_color = Color(0.22, 0.48, 0.82)
			sky_mat.sky_horizon_color = Color(0.68, 0.80, 0.94)
			sky_mat.ground_bottom_color = Color(0.22, 0.28, 0.20)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.46, 0.54, 0.72)
			env.ambient_light_energy = 0.42
			env.fog_light_color = Color(0.70, 0.80, 0.92)
			env.fog_density = 0.0035
			sun.light_color = Color(1.0, 0.92, 0.78)
			sun.light_energy = 0.82
			sun.rotation_degrees = Vector3(-48, 35, 0)
			_build_town(root, grid, portals, npcs)
		"meadow":
			sky_mat.sky_top_color = Color(0.20, 0.54, 0.88)
			sky_mat.sky_horizon_color = Color(0.72, 0.86, 0.82)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.44, 0.56, 0.62)
			env.ambient_light_energy = 0.42
			env.fog_light_color = Color(0.72, 0.86, 0.82)
			env.fog_density = 0.0045
			sun.light_color = Color(1.0, 0.94, 0.80)
			sun.light_energy = 0.85
			sun.rotation_degrees = Vector3(-44, 42, 0)
			_build_meadow(root, grid, portals, spawns)
		"woods":
			sky_mat.sky_top_color = Color(0.14, 0.28, 0.36)
			sky_mat.sky_horizon_color = Color(0.42, 0.56, 0.48)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.32, 0.46, 0.40)
			env.ambient_light_energy = 0.65
			env.fog_light_color = Color(0.30, 0.44, 0.38)
			env.fog_density = 0.015
			sun.light_color = Color(0.92, 0.96, 0.76)
			sun.light_energy = 1.05
			sun.rotation_degrees = Vector3(-52, -30, 0)
			_build_woods(root, grid, portals, spawns)
		"crypt":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.04, 0.04, 0.08)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.18, 0.16, 0.28)
			env.ambient_light_energy = 0.55
			env.fog_light_color = Color(0.10, 0.08, 0.18)
			env.fog_density = 0.022
			sun.light_color = Color(0.55, 0.52, 0.82)
			sun.light_energy = 0.42
			sun.rotation_degrees = Vector3(-62, 20, 0)
			_build_crypt(root, grid, portals, spawns)

	env_node.environment = env
	root.add_child(env_node)

	# Block outer border cells
	for i in range(-GRID_HALF, GRID_HALF):
		grid.set_point_solid(Vector2i(i, -GRID_HALF), true)
		grid.set_point_solid(Vector2i(i, GRID_HALF - 1), true)
		grid.set_point_solid(Vector2i(-GRID_HALF, i), true)
		grid.set_point_solid(Vector2i(GRID_HALF - 1, i), true)

	return {"grid": grid, "portals": portals, "npcs": npcs, "spawns": spawns}


static func _add_ground(root: Node3D, tex_name: String, size: float = 64.0, uv: float = 16.0, tint: Color = Color.WHITE) -> void:
	var g := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	g.mesh = plane
	g.material_override = make_pbr_mat(tex_name, uv, tint)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, 0.2, size)
	col.shape = shape
	col.position.y = -0.1
	body.add_child(col)
	g.add_child(body)
	root.add_child(g)


static func _block_rect(grid: AStarGrid2D, center: Vector3, half_ext: Vector2) -> void:
	var x0 := int(floor(center.x - half_ext.x))
	var x1 := int(ceil(center.x + half_ext.x))
	var z0 := int(floor(center.z - half_ext.y))
	var z1 := int(ceil(center.z + half_ext.y))
	for x in range(maxi(-GRID_HALF, x0), mini(GRID_HALF, x1 + 1)):
		for z in range(maxi(-GRID_HALF, z0), mini(GRID_HALF, z1 + 1)):
			grid.set_point_solid(Vector2i(x, z), true)


static func _add_tree(root: Node3D, grid: AStarGrid2D, pos: Vector3, scale_f: float = 1.0, dark_leaf: bool = false) -> void:
	var t := Node3D.new()
	t.position = pos
	# Trunk
	var trunk := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.22 * scale_f
	tc.bottom_radius = 0.36 * scale_f
	tc.height = 2.8 * scale_f
	trunk.mesh = tc
	trunk.position.y = 1.4 * scale_f
	trunk.material_override = make_pbr_mat("wood_planks", 2.0, Color(0.75, 0.65, 0.55))
	t.add_child(trunk)

	# Layered wind-swaying foliage crown
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://shaders/wind_foliage.gdshader")
	if dark_leaf:
		fmat.set_shader_parameter("base_color", Color(0.12, 0.34, 0.20))
		fmat.set_shader_parameter("tip_color", Color(0.24, 0.56, 0.32))
	else:
		fmat.set_shader_parameter("base_color", Color(0.18, 0.48, 0.18))
		fmat.set_shader_parameter("tip_color", Color(0.44, 0.78, 0.28))

	for layer in [[2.9, 1.85, 1.5], [4.0, 1.4, 1.3], [4.9, 0.9, 1.0]]:
		var crown := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = layer[1] * scale_f
		sp.height = layer[2] * scale_f
		crown.mesh = sp
		crown.position.y = layer[0] * scale_f
		crown.material_override = fmat
		t.add_child(crown)

	root.add_child(t)
	_block_rect(grid, pos, Vector2(0.7, 0.7))


static func _add_lantern(root: Node3D, pos: Vector3, color: Color = Color(1.0, 0.76, 0.38), energy: float = 2.4) -> void:
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 3.2
	post.mesh = cyl
	post.position = pos + Vector3(0, 1.6, 0)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.18, 0.20, 0.24)
	iron.metallic = 0.7
	iron.roughness = 0.4
	post.material_override = iron
	root.add_child(post)

	var orb := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.26
	sp.height = 0.52
	orb.mesh = sp
	orb.position = pos + Vector3(0, 3.3, 0)
	var em := StandardMaterial3D.new()
	em.albedo_color = color
	em.emission_enabled = true
	em.emission = color
	em.emission_energy_multiplier = 3.2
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

	var wall := MeshInstance3D.new()
	var wb := BoxMesh.new()
	wb.size = size
	wall.mesh = wb
	wall.position.y = size.y * 0.5
	wall.material_override = make_pbr_mat("stucco_wall", 3.0)
	h.add_child(wall)

	# Pitched Prontera cobalt roof
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(size.x + 1.1, 2.8, size.z + 1.1)
	roof.mesh = prism
	roof.position.y = size.y + 1.35
	roof.material_override = make_pbr_mat("roof_tile", 4.0)
	h.add_child(roof)

	# Warm glowing medieval windows
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.85, 0.48)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.78, 0.36)
	win_mat.emission_energy_multiplier = 1.8
	for wx in [-size.x * 0.26, size.x * 0.26]:
		var win := MeshInstance3D.new()
		var qb := BoxMesh.new()
		qb.size = Vector3(1.1, 1.3, 0.12)
		win.mesh = qb
		win.position = Vector3(wx, size.y * 0.55, size.z * 0.5 + 0.05)
		win.material_override = win_mat
		h.add_child(win)

	root.add_child(h)
	_block_rect(grid, pos, Vector2(size.x * 0.55, size.z * 0.55))


static func _build_town(root: Node3D, grid: AStarGrid2D, portals: Array, npcs: Array) -> void:
	_add_ground(root, "cobble", 64.0, 18.0, Color(0.82, 0.79, 0.74))

	# Iconic Prontera Central Fountain with animated water shader
	var basin := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 4.2
	bc.bottom_radius = 4.5
	bc.height = 0.85
	basin.mesh = bc
	basin.position = Vector3(0, 0.42, 0)
	basin.material_override = make_pbr_mat("cobble", 3.0, Color(0.95, 0.95, 1.0))
	root.add_child(basin)

	var water := MeshInstance3D.new()
	var wc := CylinderMesh.new()
	wc.top_radius = 3.7
	wc.bottom_radius = 3.7
	wc.height = 0.1
	water.mesh = wc
	water.position = Vector3(0, 0.90, 0)
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/stylized_water.gdshader")
	water.material_override = wmat
	root.add_child(water)

	var spire := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.45
	sc.bottom_radius = 0.95
	sc.height = 3.4
	spire.mesh = sc
	spire.position = Vector3(0, 1.7, 0)
	spire.material_override = make_pbr_mat("stucco_wall", 2.0, Color(0.92, 0.94, 0.98))
	root.add_child(spire)
	_block_rect(grid, Vector3.ZERO, Vector2(4.4, 4.4))

	# Fountain sparkle water particles
	var fp := CPUParticles3D.new()
	fp.position = Vector3(0, 3.4, 0)
	fp.amount = 36
	fp.lifetime = 1.2
	fp.direction = Vector3(0, 1, 0)
	fp.spread = 48.0
	fp.initial_velocity_min = 2.6
	fp.initial_velocity_max = 4.2
	fp.gravity = Vector3(0, -9.0, 0)
	var pm := SphereMesh.new()
	pm.radius = 0.08
	pm.height = 0.16
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.75, 0.95, 1.0)
	pmat.emission_enabled = true
	pmat.emission = Color(0.55, 0.88, 1.0)
	pmat.emission_energy_multiplier = 1.4
	pm.material = pmat
	fp.mesh = pm
	root.add_child(fp)

	# Medieval Prontera Houses framing the plaza
	_add_house(root, grid, Vector3(-13, 0, -12), Vector3(8, 4.8, 6.5))
	_add_house(root, grid, Vector3(13, 0, -12), Vector3(8, 4.8, 6.5))
	_add_house(root, grid, Vector3(-16, 0, 5), Vector3(7, 4.4, 8), 90)
	_add_house(root, grid, Vector3(16, 0, 5), Vector3(7, 4.4, 8), -90)

	# Warm Street Lanterns
	for lp in [Vector3(-6.5, 0, -6.5), Vector3(6.5, 0, -6.5), Vector3(-6.5, 0, 6.5), Vector3(6.5, 0, 6.5), Vector3(-4, 0, 17), Vector3(4, 0, 17)]:
		_add_lantern(root, lp, Color(1.0, 0.78, 0.42), 0.9)

	# Decorative Plaza Trees
	for tp in [Vector3(-12, 0, 14), Vector3(12, 0, 14), Vector3(-20, 0, -4), Vector3(20, 0, -4), Vector3(0, 0, -18)]:
		_add_tree(root, grid, tp, 1.15)

	# Town NPCs
	npcs.append({"id": "job_master", "name": "Valkyrie Job Master", "role": "job", "pos": Vector3(0, 0, -7.8)})
	npcs.append({"id": "kafra", "name": "Kafra Staff", "role": "kafra", "pos": Vector3(-7.6, 0, -1.5)})
	npcs.append({"id": "blacksmith", "name": "Hollgrehenn (Refine)", "role": "refine", "pos": Vector3(7.6, 0, -1.5)})
	npcs.append({"id": "merchant", "name": "Prontera Merchant", "role": "shop", "pos": Vector3(6.8, 0, 5.2)})

	# South Gate Warp Portal -> Sunlit Meadow
	var p_meadow := WarpPortal.new()
	p_meadow.position = Vector3(0, 0, 21.5)
	p_meadow.setup("meadow", Vector3(0, 0, -18), "Sunlit Meadow (Lv 1-12)")
	root.add_child(p_meadow)
	portals.append(p_meadow)


static func _build_meadow(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	_add_ground(root, "grass", 64.0, 18.0, Color(0.80, 0.88, 0.74))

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

	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6.6, 0.25, 3.8)
	bridge.mesh = bm
	bridge.position = Vector3(-11.5, 0.16, 4.0)
	bridge.material_override = make_pbr_mat("wood_planks", 2.5)
	root.add_child(bridge)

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
	p_town.setup("town", Vector3(0, 0, 17.5), "Prontera Plaza")
	root.add_child(p_town)
	portals.append(p_town)

	var p_woods := WarpPortal.new()
	p_woods.position = Vector3(22, 0, 2)
	p_woods.setup("woods", Vector3(-18, 0, 0), "Whispering Woods (Lv 12-28)", Color(0.42, 0.95, 0.56))
	root.add_child(p_woods)
	portals.append(p_woods)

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
	_add_ground(root, "forest_floor", 64.0, 18.0)

	# Dense ancient trees + mystical spirit lanterns
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for tp in [
		Vector3(-14, 0, -14), Vector3(-6, 0, -16), Vector3(8, 0, -14), Vector3(16, 0, -12),
		Vector3(-16, 0, 10), Vector3(-8, 0, 14), Vector3(6, 0, 15), Vector3(15, 0, 12),
		Vector3(-2, 0, -4), Vector3(10, 0, 4), Vector3(-11, 0, -6), Vector3(18, 0, 0)
	]:
		_add_tree(root, grid, tp, rng.randf_range(1.25, 1.65), true)

	for lp in [Vector3(-12, 0, 2), Vector3(0, 0, 2), Vector3(0, 0, -14), Vector3(10, 0, -6)]:
		_add_lantern(root, lp, Color(0.45, 0.95, 0.82), 2.8)

	# Portals
	var p_meadow := WarpPortal.new()
	p_meadow.position = Vector3(-22, 0, 0)
	p_meadow.setup("meadow", Vector3(18, 0, 2), "Sunlit Meadow")
	root.add_child(p_meadow)
	portals.append(p_meadow)

	var p_crypt := WarpPortal.new()
	p_crypt.position = Vector3(0, 0, -22)
	p_crypt.setup("crypt", Vector3(0, 0, 18), "Sunken Crypt [MVP Dungeon]", Color(0.85, 0.35, 1.0))
	root.add_child(p_crypt)
	portals.append(p_crypt)

	# Monster Spawns
	for pos in [Vector3(-9, 0, 5), Vector3(-3, 0, 9), Vector3(6, 0, 8)]:
		spawns.append({"id": "spore", "pos": pos})
	for pos in [Vector3(5, 0, -2), Vector3(12, 0, -4), Vector3(-7, 0, -9)]:
		spawns.append({"id": "wolf", "pos": pos})
	for pos in [Vector3(2, 0, -11), Vector3(11, 0, 8), Vector3(-10, 0, -12)]:
		spawns.append({"id": "willow", "pos": pos})


static func _build_crypt(root: Node3D, grid: AStarGrid2D, portals: Array, spawns: Array) -> void:
	_add_ground(root, "crypt_stone", 64.0, 16.0)

	# Gothic stone pillars lining the grand nave to the MVP Boss Altar
	var pmat := make_pbr_mat("crypt_stone", 2.0, Color(0.75, 0.72, 0.85))
	for z in [-14, -4, 6, 14]:
		for x in [-9, 9]:
			var pil := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.85
			cm.bottom_radius = 1.0
			cm.height = 7.5
			pil.mesh = cm
			pil.position = Vector3(x, 3.75, z)
			pil.material_override = pmat
			root.add_child(pil)
			_block_rect(grid, Vector3(x, 0, z), Vector2(1.1, 1.1))
			# Flickering dungeon braziers on inner side of pillars
			_add_lantern(root, Vector3(x * 0.78, 0, z), Color(1.0, 0.42, 0.18), 3.4)

	# Glowing purple MVP ritual circle at the north altar
	var altar := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(10.5, 10.5)
	altar.mesh = q
	altar.rotation_degrees.x = -90.0
	altar.position = Vector3(0, 0.06, -13.0)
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
	p_woods.setup("woods", Vector3(0, 0, -18), "Whispering Woods")
	root.add_child(p_woods)
	portals.append(p_woods)

	# Dungeon Mobs + Dark Lord [MVP]!
	for pos in [Vector3(-5, 0, 8), Vector3(5, 0, 8), Vector3(-6, 0, -2), Vector3(6, 0, -2)]:
		spawns.append({"id": "skeleton", "pos": pos})
	for pos in [Vector3(-12, 0, -8), Vector3(12, 0, -8)]:
		spawns.append({"id": "gargoyle", "pos": pos})
	spawns.append({"id": "dark_lord_mvp", "pos": Vector3(0, 0, -13)})
