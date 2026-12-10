class_name AtmosphereController
extends Node3D

var sun: DirectionalLight3D
var env: Environment
var zone_id: String = "town"
var time_of_day: float = 0.36 # 0..1 (0.36 = bright golden morning/midday)
var weather_mode: int = 0 # 0=Clear/Pollen, 1=Rainstorm
var _motes: CPUParticles3D
var _rain: CPUParticles3D
var _base_sun_energy: float = 0.95
var _base_fog_density: float = 0.008


func setup(p_zone: String, p_sun: DirectionalLight3D, p_env: Environment) -> void:
	zone_id = p_zone
	sun = p_sun
	env = p_env
	if sun != null:
		_base_sun_energy = sun.light_energy
	if env != null:
		_base_fog_density = env.volumetric_fog_density

	# Ambient 3D floating motes / fireflies / arcane embers
	_motes = CPUParticles3D.new()
	_motes.position = Vector3(0, 3.2, 0)
	_motes.amount = 95
	_motes.lifetime = 5.5
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(24, 4.0, 24)
	_motes.direction = Vector3(0.25, 0.35, 0.15)
	_motes.spread = 45.0
	_motes.initial_velocity_min = 0.35
	_motes.initial_velocity_max = 0.95
	_motes.gravity = Vector3(0, 0.05, 0)
	_motes.scale_amount_min = 0.38
	_motes.scale_amount_max = 1.25
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.73, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	_motes.color_ramp = fade
	var sp := SphereMesh.new()
	sp.radius = 0.043
	sp.height = 0.086
	sp.radial_segments = 6
	sp.rings = 3
	var mmat := StandardMaterial3D.new()
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.vertex_color_use_as_albedo = true
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mcol := Color(1.0, 0.94, 0.65)
	if zone_id == "woods":
		mcol = Color(0.45, 1.0, 0.72)
	elif zone_id == "crypt":
		mcol = Color(0.85, 0.35, 1.0)
	elif zone_id == "desert":
		mcol = Color(1.0, 0.82, 0.45)
	elif zone_id == "glacier":
		mcol = Color(0.76, 0.94, 1.0)
		_motes.amount = 220
		_motes.direction = Vector3(-0.2, -1.0, 0.1)
		_motes.initial_velocity_min = 1.4
		_motes.initial_velocity_max = 2.6
		_motes.position = Vector3(0, 12.0, 0)
	elif zone_id == "volcano":
		mcol = Color(1.0, 0.38, 0.12)
		_motes.amount = 180
		_motes.direction = Vector3(0.1, 1.0, 0.05)
		_motes.initial_velocity_min = 1.2
		_motes.initial_velocity_max = 2.5
	mmat.albedo_color = mcol
	mmat.emission_enabled = true
	mmat.emission = mcol
	mmat.emission_energy_multiplier = 1.55
	sp.material = mmat
	_motes.mesh = sp
	add_child(_motes)

	# 3D Rainstorm streaks (toggleable with F8 on outdoor zones)
	_rain = CPUParticles3D.new()
	_rain.position = Vector3(0, 18.0, 0)
	_rain.amount = 360
	_rain.lifetime = 1.05
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(26, 2.0, 26)
	_rain.direction = Vector3(-0.12, -1.0, -0.08)
	_rain.spread = 4.0
	_rain.initial_velocity_min = 18.0
	_rain.initial_velocity_max = 24.0
	_rain.gravity = Vector3(0, -12.0, 0)
	var rm := BoxMesh.new()
	rm.size = Vector3(0.028, 0.75, 0.028)
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.74, 0.86, 1.0, 0.55)
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.material = rmat
	_rain.mesh = rm
	_rain.emitting = false
	add_child(_rain)


func _unhandled_input(event: InputEvent) -> void:
	if zone_id == "crypt" or zone_id == "volcano":
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		weather_mode = (weather_mode + 1) % 2
		_rain.emitting = (weather_mode == 1)
		if env != null:
			env.volumetric_fog_density = _base_fog_density * (2.2 if weather_mode == 1 else 1.0)
		GameState.emit_signal("log_message", "Weather: %s (F8 to toggle)" % ("Rainstorm" if weather_mode == 1 else "Clear Sky"), Color(0.65, 0.88, 1.0))


func _process(delta: float) -> void:
	if zone_id == "crypt" or zone_id == "volcano" or sun == null:
		return
	# Subtle living sun drift (full day cycle ~8 minutes)
	time_of_day = fmod(time_of_day + delta * 0.0021, 1.0)
	var elev := -22.0 - 34.0 * sin(time_of_day * PI)
	var azim := 20.0 + time_of_day * 140.0
	sun.rotation_degrees = Vector3(elev, azim, 0.0)
	var rain_dim := 0.62 if weather_mode == 1 else 1.0
	sun.light_energy = _base_sun_energy * (0.78 + 0.28 * sin(time_of_day * PI)) * rain_dim
