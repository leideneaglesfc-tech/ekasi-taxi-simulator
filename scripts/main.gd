extends Node3D

# --- VEHICLE & WORLD CONSTANTS ---
var max_forward_speed: float = 30.0
const MAX_REVERSE_SPEED: float = 11.0
var acceleration_power: float = 16.5
const BRAKE_FORCE: float = 28.0
const FRICTION: float = 7.5
const TURN_SPEED: float = 2.15
const WORLD_HALF_LEN: float = 480.0
const MAX_PASSENGERS: int = 15

# --- CAPE TOWN DISTRICTS ---
const DISTRICTS: Array[Dictionary] = [
	{"name": "CAPE TOWN CBD", "z": 420.0},
	{"name": "MITCHELLS PLAIN", "z": 260.0},
	{"name": "NYANGA JUNCTION", "z": 100.0},
	{"name": "GUGULETHU NY1", "z": -60.0},
	{"name": "DELFT MAIN ROAD", "z": -220.0},
	{"name": "BELLVILLE RANK", "z": -420.0}
]

# --- GAME STATE ---
var current_speed: float = 0.0
var gear_reverse: bool = false
var steer_input: float = 0.0
var accel_pressed: bool = false
var brake_pressed: bool = false
var camera_mode: int = 0

var cash: int = 120
var passengers: int = 0
var hoot_cooldown: float = 0.0
var status_timer: float = 0.0
var engine_phase: float = 0.0
var walk_phase: float = 0.0
var engine_stage: int = 1
var horn_upgraded: bool = false
var livery_index: int = 0
var taxi_damage: int = 0

# --- NODE REFERENCES ---
var taxi_root: Node3D
var taxi_body: Node3D
var cockpit_rig: Node3D
var steering_wheel: Node3D
var speedo_needle: MeshInstance3D
var front_wheel_pivots: Array[Node3D] = []
var spin_wheels: Array[MeshInstance3D] = []
var camera: Camera3D

var pickup_zones: Array[Node3D] = []
var traffic_cars: Array[Node3D] = []
var pedestrians: Array[Node3D] = []
var speed_traps: Array[Node3D] = []
var rank_zones: Array[Node3D] = []

# --- PROCEDURAL HIGH-RES MATERIALS ---
var mat_asphalt: StandardMaterial3D
var mat_sand: StandardMaterial3D
var mat_concrete: StandardMaterial3D
var mat_zinc: StandardMaterial3D
var mat_rust_zinc: StandardMaterial3D
var mat_brick: StandardMaterial3D
var mat_vibacrete: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_foliage: StandardMaterial3D

# --- HUD & AUDIO REFERENCES ---
var speed_label: Label
var pass_label: Label
var cash_label: Label
var district_label: Label
var gear_label: Label
var status_label: Label
var garage_panel: PanelContainer
var hoot_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer

func _ready() -> void:
	randomize()
	_create_realistic_materials()
	_setup_sky_and_lighting()
	_setup_camera()
	_setup_audio()
	_build_cape_town_world()
	_build_hiace_taxi()
	_spawn_pickup_stops()
	_spawn_peak_hour_traffic()
	_spawn_sidewalk_pedestrians()
	_spawn_speed_traps()
	_build_hud()

func _create_realistic_materials() -> void:
	var road_noise: FastNoiseLite = FastNoiseLite.new()
	road_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	road_noise.frequency = 0.45

	var road_albedo: NoiseTexture2D = NoiseTexture2D.new()
	road_albedo.width = 512
	road_albedo.height = 512
	road_albedo.seamless = true
	road_albedo.noise = road_noise

	var road_normal: NoiseTexture2D = NoiseTexture2D.new()
	road_normal.width = 512
	road_normal.height = 512
	road_normal.seamless = true
	road_normal.as_normal_map = true
	road_normal.bump_strength = 5.0
	road_normal.noise = road_noise

	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.11, 0.12, 0.14)
	mat_asphalt.albedo_texture = road_albedo
	mat_asphalt.normal_enabled = true
	mat_asphalt.normal_texture = road_normal
	mat_asphalt.roughness = 0.78
	mat_asphalt.metallic = 0.08
	mat_asphalt.uv1_scale = Vector3(12.0, 400.0, 1.0)

	var sand_noise: FastNoiseLite = FastNoiseLite.new()
	sand_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	sand_noise.frequency = 0.12

	var sand_tex: NoiseTexture2D = NoiseTexture2D.new()
	sand_tex.width = 256
	sand_tex.height = 256
	sand_tex.seamless = true
	sand_tex.noise = sand_noise

	var sand_norm: NoiseTexture2D = NoiseTexture2D.new()
	sand_norm.width = 256
	sand_norm.height = 256
	sand_norm.seamless = true
	sand_norm.as_normal_map = true
	sand_norm.bump_strength = 3.0
	sand_norm.noise = sand_noise

	mat_sand = StandardMaterial3D.new()
	mat_sand.albedo_color = Color(0.75, 0.62, 0.44)
	mat_sand.albedo_texture = sand_tex
	mat_sand.normal_enabled = true
	mat_sand.normal_texture = sand_norm
	mat_sand.roughness = 0.96
	mat_sand.uv1_scale = Vector3(60.0, 180.0, 1.0)

	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.58, 0.57, 0.54)
	mat_concrete.albedo_texture = road_albedo
	mat_concrete.normal_enabled = true
	mat_concrete.normal_texture = road_normal
	mat_concrete.roughness = 0.85
	mat_concrete.uv1_scale = Vector3(3.0, 320.0, 1.0)

	var zinc_noise: FastNoiseLite = FastNoiseLite.new()
	zinc_noise.noise_type = FastNoiseLite.TYPE_VALUE
	zinc_noise.frequency = 0.58

	var zinc_norm: NoiseTexture2D = NoiseTexture2D.new()
	zinc_norm.width = 128
	zinc_norm.height = 128
	zinc_norm.seamless = true
	zinc_norm.as_normal_map = true
	zinc_norm.bump_strength = 6.5
	zinc_norm.noise = zinc_noise

	mat_zinc = StandardMaterial3D.new()
	mat_zinc.albedo_color = Color(0.64, 0.68, 0.72)
	mat_zinc.metallic = 0.68
	mat_zinc.roughness = 0.36
	mat_zinc.normal_enabled = true
	mat_zinc.normal_texture = zinc_norm

	mat_rust_zinc = StandardMaterial3D.new()
	mat_rust_zinc.albedo_color = Color(0.50, 0.30, 0.20)
	mat_rust_zinc.metallic = 0.35
	mat_rust_zinc.roughness = 0.78
	mat_rust_zinc.normal_enabled = true
	mat_rust_zinc.normal_texture = zinc_norm

	var brick_noise: FastNoiseLite = FastNoiseLite.new()
	brick_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	brick_noise.cellular_distance_function = FastNoiseLite.DISTANCE_MANHATTAN
	brick_noise.frequency = 0.45

	var brick_tex: NoiseTexture2D = NoiseTexture2D.new()
	brick_tex.width = 128
	brick_tex.height = 128
	brick_tex.seamless = true
	brick_tex.noise = brick_noise

	var brick_norm: NoiseTexture2D = NoiseTexture2D.new()
	brick_norm.width = 128
	brick_norm.height = 128
	brick_norm.seamless = true
	brick_norm.as_normal_map = true
	brick_norm.bump_strength = 5.5
	brick_norm.noise = brick_noise

	mat_brick = StandardMaterial3D.new()
	mat_brick.albedo_color = Color(0.62, 0.31, 0.21)
	mat_brick.albedo_texture = brick_tex
	mat_brick.normal_enabled = true
	mat_brick.normal_texture = brick_norm
	mat_brick.roughness = 0.88
	mat_brick.uv1_scale = Vector3(3.0, 2.0, 1.0)

	mat_vibacrete = StandardMaterial3D.new()
	mat_vibacrete.albedo_color = Color(0.66, 0.65, 0.62)
	mat_vibacrete.normal_enabled = true
	mat_vibacrete.normal_texture = brick_norm
	mat_vibacrete.roughness = 0.90

	mat_wood = StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.35, 0.22, 0.12)
	mat_wood.roughness = 0.85

	mat_foliage = StandardMaterial3D.new()
	mat_foliage.albedo_color = Color(0.16, 0.36, 0.15)
	mat_foliage.roughness = 0.88

func _setup_sky_and_lighting() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()

	sky_mat.sky_top_color = Color(0.14, 0.44, 0.86)
	sky_mat.sky_horizon_color = Color(0.95, 0.77, 0.56)
	sky_mat.ground_bottom_color = Color(0.60, 0.48, 0.34)
	sky_mat.ground_horizon_color = Color(0.86, 0.70, 0.50)

	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.88, 0.78, 0.64)
	env.fog_density = 0.0005
	env.glow_enabled = true
	env.glow_intensity = 0.40

	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.85
	sun.rotation_degrees = Vector3(-42.0, 34.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 64.0
	add_child(camera)

func _setup_audio() -> void:
	hoot_player = AudioStreamPlayer.new()
	var hoot_gen: AudioStreamGenerator = AudioStreamGenerator.new()
	hoot_gen.mix_rate = 22050.0
	hoot_gen.buffer_length = 0.35
	hoot_player.stream = hoot_gen
	add_child(hoot_player)

	engine_player = AudioStreamPlayer.new()
	var eng_gen: AudioStreamGenerator = AudioStreamGenerator.new()
	eng_gen.mix_rate = 22050.0
	eng_gen.buffer_length = 0.12
	engine_player.stream = eng_gen
	engine_player.volume_db = -8.0
	add_child(engine_player)
	engine_player.play()

func _get_combined_aabb(node: Node, xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var cur_xform: Transform3D = xform
	if node is Node3D:
		cur_xform = xform * (node as Node3D).transform
	var result: AABB = AABB()
	var has_box: bool = false
	if node is VisualInstance3D:
		var local_box: AABB = (node as VisualInstance3D).get_aabb()
		if local_box.size != Vector3.ZERO and local_box.size.length() < 500.0:
			result = cur_xform * local_box
			has_box = true
	for child: Node in node.get_children():
		var child_box: AABB = _get_combined_aabb(child, cur_xform)
		if child_box.size != Vector3.ZERO:
			if not has_box:
				result = child_box
				has_box = true
			else:
				result = result.merge(child_box)
	return result


func _build_cape_town_world() -> void:
	var mat_yellow: StandardMaterial3D = StandardMaterial3D.new()
	mat_yellow.albedo_color = Color(0.96, 0.78, 0.12)

	var mat_white: StandardMaterial3D = StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.95, 0.95, 0.95)

	var total_len: float = WORLD_HALF_LEN * 2.0

	# High-Resolution Cape Town Highway & Cape Flats Terrain
	add_child(_make_box(Vector3(16.0, 0.2, total_len), Vector3(0.0, -0.1, 0.0), mat_asphalt))
	add_child(_make_box(Vector3(420.0, 0.18, total_len + 240.0), Vector3(0.0, -0.12, 0.0), mat_sand))

	# Raised Sidewalks & Yellow Kerbs
	for side: int in [-1, 1]:
		var s: float = float(side)
		add_child(_make_box(Vector3(0.32, 0.30, total_len), Vector3(s * 8.15, 0.05, 0.0), mat_yellow))
		add_child(_make_box(Vector3(3.2, 0.26, total_len), Vector3(s * 9.8, 0.03, 0.0), mat_concrete))

	add_child(_make_box(Vector3(0.18, 0.02, total_len), Vector3(-7.4, 0.01, 0.0), mat_white))
	add_child(_make_box(Vector3(0.18, 0.02, total_len), Vector3(7.4, 0.01, 0.0), mat_white))

	var z_cursor: float = -WORLD_HALF_LEN + 6.0
	while z_cursor < WORLD_HALF_LEN - 6.0:
		add_child(_make_box(Vector3(0.22, 0.02, 4.2), Vector3(0.0, 0.01, z_cursor), mat_yellow))
		z_cursor += 10.0

	# Real 3D Table Mountain & Cape Town Harbour Backdrop!
	var mtn_loaded: bool = false
	if ResourceLoader.exists("res://cape_town_-_table_mountain_south_africa.glb"):
		var mtn_scene: PackedScene = load("res://cape_town_-_table_mountain_south_africa.glb") as PackedScene
		if mtn_scene != null:
			var mtn_inst: Node3D = mtn_scene.instantiate() as Node3D
			var m_box: AABB = _get_combined_aabb(mtn_inst)
			var m_max: float = maxf(m_box.size.x, maxf(m_box.size.y, m_box.size.z))
			var m_scale: float = 680.0 / maxf(m_max, 0.001)
			mtn_inst.scale = Vector3(m_scale, m_scale, m_scale)
			var m_center: Vector3 = m_box.get_center() * m_scale
			var m_bottom: float = m_box.position.y * m_scale
			mtn_inst.position = Vector3(-m_center.x, -m_bottom - 22.0, -WORLD_HALF_LEN - 210.0 - m_center.z)
			add_child(mtn_inst)


	if not mtn_loaded:
		var mat_mtn_rock: StandardMaterial3D = StandardMaterial3D.new()
		mat_mtn_rock.albedo_color = Color(0.24, 0.26, 0.30)
		add_child(_make_box(Vector3(240.0, 72.0, 38.0), Vector3(-8.0, 34.0, -WORLD_HALF_LEN - 85.0), mat_mtn_rock))

	# District Overhead Gantries + Real 3D Drive-In Taxi Rank Terminals!
	var mat_gantry: StandardMaterial3D = StandardMaterial3D.new()
	mat_gantry.albedo_color = Color(0.04, 0.36, 0.18)

	var rank_pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	rank_pad_mat.albedo_color = Color(0.16, 0.80, 0.34)
	rank_pad_mat.emission_enabled = true
	rank_pad_mat.emission = Color(0.06, 0.45, 0.16)

	var lot_scene: PackedScene = null
	if ResourceLoader.exists("res://modern_corporate_parking_lot_-_3d_scene.glb"):
		lot_scene = load("res://modern_corporate_parking_lot_-_3d_scene.glb") as PackedScene

	for i: int in range(DISTRICTS.size()):
		var dist: Dictionary = DISTRICTS[i]
		var dz: float = dist["z"]
		var dname: String = dist["name"]

		add_child(_make_box(Vector3(0.32, 6.2, 0.32), Vector3(-8.6, 3.1, dz), mat_zinc))
		add_child(_make_box(Vector3(0.32, 6.2, 0.32), Vector3(8.6, 3.1, dz), mat_zinc))
		add_child(_make_box(Vector3(17.6, 1.45, 0.25), Vector3(0.0, 5.6, dz), mat_gantry))

		var sign_3d: Label3D = Label3D.new()
		sign_3d.text = dname + " • TAXI RANK"
		sign_3d.font_size = 64
		sign_3d.position = Vector3(0.0, 5.6, dz + 0.16)
		add_child(sign_3d)

		var sign_3d_back: Label3D = Label3D.new()
		sign_3d_back.text = dname + " • TAXI RANK"
		sign_3d_back.font_size = 64
		sign_3d_back.position = Vector3(0.0, 5.6, dz - 0.16)
		sign_3d_back.rotation_degrees.y = 180.0
		add_child(sign_3d_back)

		var side_sign: float = 1.0 if i % 2 == 0 else -1.0
		var rank_x: float = side_sign * 20.5
		var rank_z: float = dz - 16.0

		add_child(_make_box(Vector3(26.0, 0.22, 28.0), Vector3(side_sign * 19.0, -0.09, rank_z), mat_asphalt))

		var r_zone: Node3D = Node3D.new()
		r_zone.position = Vector3(rank_x, 0.0, rank_z)
		r_zone.set_meta("rank_name", dname)
		r_zone.add_child(_make_box(Vector3(12.0, 0.06, 18.0), Vector3(0.0, 0.03, 0.0), rank_pad_mat))

		if lot_scene != null:
			var lot_inst: Node3D = lot_scene.instantiate() as Node3D
			var l_box: AABB = _get_combined_aabb(lot_inst)
			var l_max: float = maxf(l_box.size.x, maxf(l_box.size.y, l_box.size.z))
			var l_scale: float = 24.0 / maxf(l_max, 0.001)
			lot_inst.scale = Vector3(l_scale, l_scale, l_scale)
			var l_center: Vector3 = l_box.get_center() * l_scale
			var l_bottom: float = l_box.position.y * l_scale
			lot_inst.position = Vector3(-l_center.x + side_sign * 4.0, -l_bottom + 0.02, -l_center.z)
			if side_sign < 0.0:
				lot_inst.rotation_degrees.y = 180.0
			r_zone.add_child(lot_inst)
			for child: Node in lot_inst.find_children("*", "MeshInstance3D", true, false):
					var mi: MeshInstance3D = child as MeshInstance3D
					var wb: AABB = _get_combined_aabb(mi)
					if mi.mesh is SphereMesh or wb.size.x > 16.0 or wb.get_center().y > 4.2:
							mi.visible = false




		var rank_board: Label3D = Label3D.new()
		rank_board.text = dname + "\nTAXI RANK"
		rank_board.font_size = 56
		rank_board.position = Vector3(-side_sign * 7.2, 4.2, 0.0)
		rank_board.rotation_degrees.y = side_sign * 90.0
		r_zone.add_child(rank_board)

		add_child(r_zone)
		rank_zones.append(r_zone)

	# Houses, Spaza Shops, Vibacrete Walls & Trees
	var plaster_colors: Array[Color] = [
		Color(0.92, 0.86, 0.74),
		Color(0.24, 0.50, 0.74),
		Color(0.86, 0.68, 0.24),
		Color(0.24, 0.56, 0.38)
	]

	var mat_win: StandardMaterial3D = StandardMaterial3D.new()
	mat_win.albedo_color = Color(0.10, 0.16, 0.24)
	mat_win.metallic = 0.7
	mat_win.roughness = 0.15

	var mat_spaza_green: StandardMaterial3D = StandardMaterial3D.new()
	mat_spaza_green.albedo_color = Color(0.06, 0.46, 0.20)

	var mat_spaza_red: StandardMaterial3D = StandardMaterial3D.new()
	mat_spaza_red.albedo_color = Color(0.78, 0.14, 0.14)

	var mat_lamp_glow: StandardMaterial3D = StandardMaterial3D.new()
	mat_lamp_glow.albedo_color = Color(1.0, 0.92, 0.70)
	mat_lamp_glow.emission_enabled = true
	mat_lamp_glow.emission = Color(1.0, 0.85, 0.55)
	mat_lamp_glow.emission_energy_multiplier = 2.6

	var bz: float = -WORLD_HALF_LEN + 24.0
	var idx: int = 0
	while bz < WORLD_HALF_LEN - 24.0:
		for side: int in [-1, 1]:
			var s: float = float(side)
			var near_rank: bool = false
			for i: int in range(DISTRICTS.size()):
				var side_sign: float = 1.0 if i % 2 == 0 else -1.0
				var r_z: float = float(DISTRICTS[i]["z"]) - 16.0
				if s == side_sign and absf(bz - r_z) < 26.0:
					near_rank = true
					break
			if near_rank:
				continue

			var w: float = randf_range(6.2, 8.8)
			var h: float = randf_range(3.4, 5.2) if bz > 320.0 else randf_range(3.2, 4.5)
			var d: float = randf_range(7.2, 10.4)
			var bx: float = s * (13.2 + w * 0.5 + randf_range(0.0, 1.8))

			var wall_mat: Material
			if (idx + side) % 3 == 0:
				wall_mat = mat_brick
			else:
				var pm: StandardMaterial3D = StandardMaterial3D.new()
				pm.albedo_color = plaster_colors[(idx + (1 if side > 0 else 0)) % plaster_colors.size()]
				pm.roughness = 0.84
				wall_mat = pm

			add_child(_make_box(Vector3(w, h, d), Vector3(bx, h * 0.5, bz), wall_mat))

			var roof_mat: Material = mat_rust_zinc if (idx + side) % 2 == 0 else mat_zinc
			var roof: MeshInstance3D = _make_box(Vector3(w + 0.8, 0.18, d + 0.8), Vector3(bx, h + 0.09, bz), roof_mat)
			roof.rotation_degrees = Vector3(0.0, 0.0, s * -4.0)
			add_child(roof)

			var face_x: float = bx - s * (w * 0.5 + 0.04)
			add_child(_make_box(Vector3(0.10, 2.05, 0.95), Vector3(face_x, 1.02, bz), mat_wood))
			add_child(_make_box(Vector3(0.08, 0.95, 1.25), Vector3(face_x, 1.85, bz - 2.2), mat_win))
			add_child(_make_box(Vector3(0.08, 0.95, 1.25), Vector3(face_x, 1.85, bz + 2.2), mat_win))

			if idx % 2 == 0:
				var sign_mat: Material = mat_spaza_green if side < 0 else mat_spaza_red
				add_child(_make_box(Vector3(0.16, 0.72, 4.2), Vector3(face_x, 2.85, bz), sign_mat))

			add_child(_make_box(Vector3(0.22, 1.65, 9.5), Vector3(s * 11.8, 0.82, bz + 10.5), mat_vibacrete))
			add_child(_make_box(Vector3(0.35, 2.4, 0.35), Vector3(s * 11.6, 1.2, bz - 6.8), mat_wood))
			var canopy: MeshInstance3D = MeshInstance3D.new()
			var sph: SphereMesh = SphereMesh.new()
			sph.radius = randf_range(1.3, 1.85)
			sph.height = sph.radius * 1.4
			canopy.mesh = sph
			canopy.material_override = mat_foliage
			canopy.position = Vector3(s * 11.6, 2.7, bz - 6.8)
			add_child(canopy)

			add_child(_make_box(Vector3(0.18, 6.4, 0.18), Vector3(s * 8.5, 3.2, bz + 6.0), mat_zinc))
			add_child(_make_box(Vector3(1.5, 0.14, 0.14), Vector3(s * 7.8, 6.35, bz + 6.0), mat_zinc))
			add_child(_make_box(Vector3(0.45, 0.12, 0.25), Vector3(s * 7.2, 6.26, bz + 6.0), mat_lamp_glow))

		bz += 24.0
		idx += 1

func _build_hiace_taxi() -> void:
	taxi_root = Node3D.new()
	taxi_root.position = Vector3(3.2, 0.0, 405.0)
	add_child(taxi_root)

	taxi_body = Node3D.new()
	taxi_root.add_child(taxi_body)

	var taxi_loaded: bool = false
	if ResourceLoader.exists("res://toyota_hiace_passenger_van_l2h3_glx_2020.glb"):
		var van_scene: PackedScene = load("res://toyota_hiace_passenger_van_l2h3_glx_2020.glb") as PackedScene
		if van_scene != null:
			var van_inst: Node3D = van_scene.instantiate() as Node3D
			var v_box: AABB = _get_combined_aabb(van_inst)
			var v_max: float = maxf(v_box.size.x, maxf(v_box.size.y, v_box.size.z))
			var v_scale: float = 5.15 / maxf(v_max, 0.001)
			van_inst.scale = Vector3(v_scale, v_scale, v_scale)
			if v_box.size.x > v_box.size.z:
				van_inst.rotation_degrees.y = 90.0
			var v_center: Vector3 = v_box.get_center() * v_scale
			var v_bottom: float = v_box.position.y * v_scale
			van_inst.position = Vector3(-v_center.x, -v_bottom, -v_center.z)
			taxi_body.add_child(van_inst)
			taxi_loaded = true

	if not taxi_loaded and ResourceLoader.exists("res://Hiace.obj"):
		var hiace_mesh: Mesh = load("res://Hiace.obj") as Mesh
		if hiace_mesh != null:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = hiace_mesh
			var aabb: AABB = hiace_mesh.get_aabb()
			var sf: float = 5.05 / maxf(maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)), 0.001)
			mi.scale = Vector3(sf, sf, sf)
			var c_off: Vector3 = aabb.get_center() * sf
			mi.position = Vector3(-c_off.x, -(aabb.position.y * sf), -c_off.z)
			taxi_body.add_child(mi)

	# Turning & Spinning 3D Wheels
	front_wheel_pivots.clear()
	spin_wheels.clear()
	for w_node: Node in taxi_body.find_children("*", "MeshInstance3D", true, false):
				var wm: MeshInstance3D = w_node as MeshInstance3D
				var wn: String = wm.name.to_lower()
				if "wheel" in wn or "tire" in wn or "tyre" in wn or "rim" in wn:
						spin_wheels.append(wm)
						var w_local_pos: Vector3 = taxi_root.to_local(wm.global_position)
						if w_local_pos.z > 0.6 and wm.get_parent() != null:
								var steer_wrap: Node3D = Node3D.new()
								steer_wrap.position = wm.position
								wm.get_parent().add_child(steer_wrap)
								wm.reparent(steer_wrap)
								wm.position = Vector3.ZERO
								front_wheel_pivots.append(steer_wrap)



	

	var tire_mat: StandardMaterial3D = StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.10)
	tire_mat.roughness = 0.78

	var rim_mat: StandardMaterial3D = StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.84, 0.86, 0.90)
	rim_mat.metallic = 0.90
	rim_mat.roughness = 0.18

	if not taxi_loaded:
			var w_positions: Array[Vector3] = [
				Vector3(-0.82, 0.38, 1.58),
				Vector3(0.82, 0.38, 1.58),
				Vector3(-0.82, 0.38, -1.52),
				Vector3(0.82, 0.38, -1.52)
			]
			for idx: int in range(w_positions.size()):
				var pivot: Node3D = Node3D.new()
				pivot.position = w_positions[idx]
				taxi_root.add_child(pivot)
				if idx < 2:
					front_wheel_pivots.append(pivot)
	
				var w_mesh: MeshInstance3D = MeshInstance3D.new()
				var cyl: CylinderMesh = CylinderMesh.new()
				cyl.top_radius = 0.38
				cyl.bottom_radius = 0.38
				cyl.height = 0.24
				w_mesh.mesh = cyl
				w_mesh.material_override = tire_mat
				w_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	
				var hub: MeshInstance3D = MeshInstance3D.new()
				var hub_cyl: CylinderMesh = CylinderMesh.new()
				hub_cyl.top_radius = 0.22
				hub_cyl.bottom_radius = 0.22
				hub_cyl.height = 0.26
				hub.mesh = hub_cyl
				hub.material_override = rim_mat
				w_mesh.add_child(hub)
	
				pivot.add_child(w_mesh)
				spin_wheels.append(w_mesh)


	# Realistic 3D Driver Cockpit, Instrument Cluster, A-Pillars & Rotating Steering Wheel
	cockpit_rig = Node3D.new()
	cockpit_rig.visible = false
	taxi_body.add_child(cockpit_rig)

	var dash_mat: StandardMaterial3D = StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.11, 0.12, 0.14)
	dash_mat.roughness = 0.65

	var gauge_face_mat: StandardMaterial3D = StandardMaterial3D.new()
	gauge_face_mat.albedo_color = Color(0.04, 0.14, 0.20)
	gauge_face_mat.emission_enabled = true
	gauge_face_mat.emission = Color(0.10, 0.55, 0.85)
	gauge_face_mat.emission_energy_multiplier = 1.4

	var needle_mat: StandardMaterial3D = StandardMaterial3D.new()
	needle_mat.albedo_color = Color(1.0, 0.20, 0.15)
	needle_mat.emission_enabled = true
	needle_mat.emission = Color(1.0, 0.20, 0.15)
	needle_mat.emission_energy_multiplier = 2.2

	# Dashboard, Windshield A-Pillars & Rear-View Mirror
	cockpit_rig.add_child(_make_box(Vector3(1.92, 0.34, 0.55), Vector3(0.0, 1.32, 2.02), dash_mat))
	cockpit_rig.add_child(_make_box(Vector3(0.08, 0.78, 0.08), Vector3(-0.92, 1.72, 1.88), dash_mat))
	cockpit_rig.add_child(_make_box(Vector3(0.08, 0.78, 0.08), Vector3(0.92, 1.72, 1.88), dash_mat))
	cockpit_rig.add_child(_make_box(Vector3(0.28, 0.08, 0.04), Vector3(0.0, 2.02, 1.76), dash_mat))

	# Glowing Speedometer Cluster & Moving Needle
	cockpit_rig.add_child(_make_box(Vector3(0.36, 0.16, 0.04), Vector3(0.46, 1.52, 1.86), gauge_face_mat))
	speedo_needle = _make_box(Vector3(0.02, 0.11, 0.02), Vector3(0.46, 1.52, 1.83), needle_mat)
	cockpit_rig.add_child(speedo_needle)

	# Multi-Spoke Rotating Steering Wheel
	steering_wheel = Node3D.new()
	steering_wheel.position = Vector3(0.46, 1.48, 1.72)
	steering_wheel.rotation_degrees = Vector3(56.0, 0.0, 0.0)
	cockpit_rig.add_child(steering_wheel)

	var sw_rim: MeshInstance3D = MeshInstance3D.new()
	var sw_torus: TorusMesh = TorusMesh.new()
	sw_torus.inner_radius = 0.18
	sw_torus.outer_radius = 0.22
	sw_rim.mesh = sw_torus
	sw_rim.material_override = dash_mat
	steering_wheel.add_child(sw_rim)
	steering_wheel.add_child(_make_box(Vector3(0.36, 0.03, 0.04), Vector3(0.0, 0.0, 0.0), dash_mat))
	steering_wheel.add_child(_make_box(Vector3(0.04, 0.03, 0.18), Vector3(0.0, 0.0, 0.08), dash_mat))

func _create_articulated_human(seed_idx: int, is_waving: bool = false) -> Node3D:
	var person: Node3D = Node3D.new()

	var skin_tones: Array[Color] = [
		Color(0.24, 0.14, 0.09),
		Color(0.36, 0.22, 0.14),
		Color(0.52, 0.34, 0.22),
		Color(0.76, 0.56, 0.42)
	]
	var shirt_colors: Array[Color] = [
		Color(0.85, 0.18, 0.18),
		Color(0.14, 0.44, 0.82),
		Color(0.95, 0.76, 0.14),
		Color(0.14, 0.62, 0.34),
		Color(0.94, 0.94, 0.96),
		Color(0.16, 0.16, 0.20)
	]
	var pants_colors: Array[Color] = [
		Color(0.12, 0.16, 0.28),
		Color(0.14, 0.14, 0.16),
		Color(0.38, 0.32, 0.24),
		Color(0.22, 0.28, 0.36)
	]

	var skin_mat: StandardMaterial3D = StandardMaterial3D.new()
	skin_mat.albedo_color = skin_tones[seed_idx % skin_tones.size()]
	skin_mat.roughness = 0.65

	var hair_mat: StandardMaterial3D = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.07, 0.06, 0.06)
	hair_mat.roughness = 0.85

	var shirt_mat: StandardMaterial3D = StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_colors[(seed_idx * 3) % shirt_colors.size()]
	shirt_mat.roughness = 0.75

	var pants_mat: StandardMaterial3D = StandardMaterial3D.new()
	pants_mat.albedo_color = pants_colors[(seed_idx * 2) % pants_colors.size()]
	pants_mat.roughness = 0.82

	var shoe_mat: StandardMaterial3D = StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.92, 0.92, 0.94) if seed_idx % 2 == 0 else Color(0.10, 0.10, 0.12)

	person.add_child(_make_capsule(0.17, 0.56, Vector3(0.0, 1.14, 0.0), shirt_mat))
	person.add_child(_make_capsule(0.15, 0.26, Vector3(0.0, 0.86, 0.0), pants_mat))

	person.add_child(_make_capsule(0.055, 0.14, Vector3(0.0, 1.46, 0.0), skin_mat))
	var head: MeshInstance3D = MeshInstance3D.new()
	var head_sph: SphereMesh = SphereMesh.new()
	head_sph.radius = 0.115
	head_sph.height = 0.25
	head.mesh = head_sph
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.61, 0.0)
	person.add_child(head)

	var hair: MeshInstance3D = MeshInstance3D.new()
	var hair_sph: SphereMesh = SphereMesh.new()
	hair_sph.radius = 0.118
	hair_sph.height = 0.22
	hair.mesh = hair_sph
	hair.material_override = hair_mat
	hair.position = Vector3(0.0, 1.64, -0.015)
	person.add_child(hair)

	var leg_l: Node3D = Node3D.new()
	leg_l.name = "LegL"
	leg_l.position = Vector3(-0.09, 0.82, 0.0)
	leg_l.add_child(_make_capsule(0.072, 0.76, Vector3(0.0, -0.38, 0.0), pants_mat))
	leg_l.add_child(_make_box(Vector3(0.11, 0.08, 0.22), Vector3(0.0, -0.78, 0.04), shoe_mat))
	person.add_child(leg_l)

	var leg_r: Node3D = Node3D.new()
	leg_r.name = "LegR"
	leg_r.position = Vector3(0.09, 0.82, 0.0)
	leg_r.add_child(_make_capsule(0.072, 0.76, Vector3(0.0, -0.38, 0.0), pants_mat))
	leg_r.add_child(_make_box(Vector3(0.11, 0.08, 0.22), Vector3(0.0, -0.78, 0.04), shoe_mat))
	person.add_child(leg_r)

	var arm_l: Node3D = Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(-0.22, 1.34, 0.0)
	arm_l.add_child(_make_capsule(0.052, 0.28, Vector3(0.0, -0.14, 0.0), shirt_mat))
	arm_l.add_child(_make_capsule(0.044, 0.30, Vector3(0.0, -0.38, 0.0), skin_mat))
	person.add_child(arm_l)

	var arm_r: Node3D = Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(0.22, 1.34, 0.0)
	arm_r.add_child(_make_capsule(0.052, 0.28, Vector3(0.0, -0.14, 0.0), shirt_mat))
	arm_r.add_child(_make_capsule(0.044, 0.30, Vector3(0.0, -0.38, 0.0), skin_mat))
	if is_waving:
		arm_r.rotation_degrees = Vector3(0.0, 0.0, -145.0)
	person.add_child(arm_r)

	return person

func _make_capsule(rad: float, hgt: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = rad
	cm.height = hgt
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	return mi

func _spawn_pickup_stops() -> void:
	var pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.98, 0.80, 0.12)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.75, 0.55, 0.05)

	var stop_z: float = 380.0
	var idx: int = 0
	while stop_z > -410.0:
		var side_x: float = 6.2 if int(absf(stop_z)) % 2 == 0 else -6.2
		var zone: Node3D = Node3D.new()
		zone.position = Vector3(side_x, 0.0, stop_z)
		zone.set_meta("active", true)
		zone.set_meta("respawn", 0.0)

		zone.add_child(_make_box(Vector3(3.2, 0.06, 5.5), Vector3(0.0, 0.03, 0.0), pad_mat))

		var person: Node3D = _create_articulated_human(idx, true)
		person.position = Vector3(1.2 if side_x > 0.0 else -1.2, 0.0, 0.0)
		person.rotation_degrees.y = -90.0 if side_x > 0.0 else 90.0
		zone.add_child(person)

		add_child(zone)
		pickup_zones.append(zone)
		stop_z -= 52.0
		idx += 1





func _spawn_peak_hour_traffic() -> void:
	var vehicle_paths: Array[String] = [
		"res://SRG_security_Everest_2023.glb",
		"res://2014_toyota_corolla_e180_eu_with_interior.glb",
		"res://2018_ford_everestendeavour.glb",
		"res://2018_ford_focus_rs.glb",
		"res://ambulance_with_interior.glb",
		"res://ford_everest_sport_2023.glb",
		"res://suzuki_s-presso.glb",
		"res://toyota_hilux__algerian_police.glb",
		"res://FINAL_MODEL.fbx",
		"res://FINAL_MODEL_11.fbx"
	]

	var loaded_scenes: Array[PackedScene] = []
	for path: String in vehicle_paths:
		if ResourceLoader.exists(path):
			var sc: PackedScene = load(path) as PackedScene
			if sc != null:
				loaded_scenes.append(sc)

	var car_colors: Array[Color] = [
		Color(0.82, 0.16, 0.16),
		Color(0.16, 0.38, 0.76),
		Color(0.76, 0.79, 0.83),
		Color(0.16, 0.16, 0.18),
		Color(0.95, 0.95, 0.97)
	]

	for i: int in range(24):
		var car: Node3D = Node3D.new()
		var lane_x: float = -3.8 if i % 2 == 0 else 3.8
		var dir: float = 1.0 if lane_x < 0.0 else -1.0
		car.position = Vector3(lane_x, 0.0, -450.0 + float(i) * 38.0)
		car.rotation_degrees.y = 0.0 if dir > 0.0 else 180.0
		car.set_meta("dir", dir)
		car.set_meta("speed", randf_range(10.0, 15.5))

		if loaded_scenes.size() > 0:
			var inst: Node3D = loaded_scenes[i % loaded_scenes.size()].instantiate() as Node3D
			var box: AABB = _get_combined_aabb(inst)
			var max_d: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
			var sf: float = 4.4 / maxf(max_d, 0.001)
			inst.scale = Vector3(sf, sf, sf)
			var v_path: String = inst.scene_file_path.to_lower()
			var y_offset: float = 0.0
			if "suzuki" in v_path or "spresso" in v_path or "s-presso" in v_path:
					inst.rotation_degrees.y = 90.0
			elif box.size.x > box.size.z:
					inst.rotation_degrees.y = 90.0
			if "2018_ford_everest" in v_path or "everestendeavour" in v_path:
					inst.rotation_degrees.y += 180.0
			if "hilux" in v_path:
					y_offset = 0.78
			elif "corolla" in v_path:
					y_offset = -0.45
			var c_off: Vector3 = box.get_center() * sf
			var b_y: float = box.position.y * sf
			inst.position = Vector3(-c_off.x, -b_y + y_offset, -c_off.z)
			car.add_child(inst)

		else:
			var cm: StandardMaterial3D = StandardMaterial3D.new()
			cm.albedo_color = car_colors[i % car_colors.size()]
			cm.metallic = 0.52
			cm.roughness = 0.24
			car.add_child(_make_box(Vector3(2.05, 0.90, 4.7), Vector3(0.0, 0.78, 0.0), cm))
			car.add_child(_make_box(Vector3(1.94, 0.76, 3.8), Vector3(0.0, 1.58, -0.2), cm))

		add_child(car)
		traffic_cars.append(car)
func _spawn_sidewalk_pedestrians() -> void:
	for i: int in range(36):
		var ped: Node3D = Node3D.new()
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var walk_dir: float = 1.0 if i % 3 == 0 else -1.0
		ped.position = Vector3(side * 9.8, 0.16, -440.0 + float(i) * 24.5)
		ped.rotation_degrees.y = 0.0 if walk_dir > 0.0 else 180.0
		ped.set_meta("dir", walk_dir)
		ped.set_meta("speed", randf_range(1.2, 2.1))
		ped.set_meta("knocked", 0.0)

		var char_mesh: Node3D = _create_articulated_human(i + 1, false)
		ped.add_child(char_mesh)

		add_child(ped)
		pedestrians.append(ped)




func _spawn_speed_traps() -> void:
	var cop_blue: StandardMaterial3D = StandardMaterial3D.new()
	cop_blue.albedo_color = Color(0.10, 0.35, 1.0)
	cop_blue.emission_enabled = true
	cop_blue.emission = Color(0.10, 0.35, 1.0)
	cop_blue.emission_energy_multiplier = 3.5

	for tz: float in [-310.0, -130.0, 40.0, 310.0]:
		var trap: Node3D = Node3D.new()
		trap.position = Vector3(8.6, 0.0, tz)
		trap.set_meta("cooldown", 0.0)
		trap.add_child(_make_box(Vector3(0.45, 2.6, 0.45), Vector3(0.0, 1.3, 0.0), mat_zinc))
		trap.add_child(_make_box(Vector3(0.65, 0.35, 0.65), Vector3(0.0, 2.75, 0.0), cop_blue))
		add_child(trap)
		speed_traps.append(trap)

func _build_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	add_child(hud)

	var tl_box: VBoxContainer = VBoxContainer.new()
	tl_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_box.position = Vector2(24.0, 16.0)
	hud.add_child(tl_box)

	speed_label = _make_label("SPEED: 000 KM/H", 22, Color(1.0, 1.0, 1.0))
	pass_label = _make_label("PASSENGERS: 00 / 15", 22, Color(1.0, 0.85, 0.25))
	cash_label = _make_label("RANDS: R120", 22, Color(0.25, 0.95, 0.45))
	district_label = _make_label("AREA: CAPE TOWN CBD", 20, Color(0.55, 0.90, 1.0))
	tl_box.add_child(speed_label)
	tl_box.add_child(pass_label)
	tl_box.add_child(cash_label)
	tl_box.add_child(district_label)

	status_label = _make_label("DRIVE INTO SIDE TAXI RANKS TO DROP OFF • 4 CAMERA VIEWS", 19, Color(1.0, 0.96, 0.80))
	status_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	status_label.position = Vector2(310.0, 18.0)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(status_label)

	var tr_box: VBoxContainer = VBoxContainer.new()
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -220.0
	tr_box.offset_right = -20.0
	tr_box.offset_top = 16.0
	tr_box.add_theme_constant_override("separation", 6)
	hud.add_child(tr_box)

	var cam_btn: Button = _make_btn("CAMERA (1-4)", Vector2(200.0, 44.0))
	cam_btn.pressed.connect(func() -> void: camera_mode = (camera_mode + 1) % 4)
	tr_box.add_child(cam_btn)

	var garage_btn: Button = _make_btn("GARAGE / REPAIR", Vector2(200.0, 44.0))
	garage_btn.pressed.connect(func() -> void: garage_panel.visible = not garage_panel.visible)
	tr_box.add_child(garage_btn)

	gear_label = _make_label("GEAR: D", 20, Color(0.45, 0.90, 1.0))
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tr_box.add_child(gear_label)

	var gear_console: Button = Button.new()
	gear_console.custom_minimum_size = Vector2(198.0, 74.0)
	gear_console.flat = true
	gear_console.focus_mode = Control.FOCUS_NONE
	gear_console.draw.connect(func() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, gear_console.size)
		gear_console.draw_rect(r, Color(0.08, 0.09, 0.11, 0.92), true)
		gear_console.draw_rect(r, Color(0.55, 0.58, 0.64, 0.9), false, 2.0)
		var track_x: float = 48.0
		gear_console.draw_rect(Rect2(track_x - 6.0, 12.0, 12.0, 50.0), Color(0.02, 0.02, 0.03), true)
		var fnt: Font = ThemeDB.fallback_font
		var r_col: Color = Color(1.0, 0.28, 0.25) if gear_reverse else Color(0.55, 0.58, 0.62)
		var d_col: Color = Color(0.22, 0.95, 0.45) if not gear_reverse else Color(0.55, 0.58, 0.62)
		gear_console.draw_string(fnt, Vector2(74.0, 28.0), "R  REVERSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, r_col)
		gear_console.draw_string(fnt, Vector2(74.0, 58.0), "D  DRIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, d_col)
		var knob_y: float = 20.0 if gear_reverse else 52.0
		gear_console.draw_circle(Vector2(track_x, knob_y), 13.0, Color(0.18, 0.19, 0.22))
		gear_console.draw_arc(Vector2(track_x, knob_y), 13.0, 0.0, TAU, 24, Color(0.88, 0.90, 0.94), 2.5)
		gear_console.draw_circle(Vector2(track_x, knob_y), 5.0, r_col if gear_reverse else d_col)
	)
	gear_console.pressed.connect(func() -> void:
		gear_reverse = not gear_reverse
		gear_console.queue_redraw()
	)
	tr_box.add_child(gear_console)


	# Garage & Accident Repair Panel
	garage_panel = PanelContainer.new()
	garage_panel.set_anchors_preset(Control.PRESET_CENTER)
	garage_panel.custom_minimum_size = Vector2(450.0, 330.0)
	garage_panel.visible = false
	hud.add_child(garage_panel)

	var g_box: VBoxContainer = VBoxContainer.new()
	g_box.alignment = BoxContainer.ALIGNMENT_CENTER
	g_box.add_theme_constant_override("separation", 10)
	garage_panel.add_child(g_box)

	g_box.add_child(_make_label("EKASI QUANTUM GARAGE & PANELBEATER", 21, Color(1.0, 0.85, 0.25)))

	var repair_btn: Button = _make_btn("REPAIR ACCIDENT DAMAGE - R60", Vector2(390.0, 44.0))
	repair_btn.pressed.connect(_buy_repair)
	g_box.add_child(repair_btn)

	var eng_btn: Button = _make_btn("TURBO DIESEL ENGINE (+SPEED) - R150", Vector2(390.0, 44.0))
	eng_btn.pressed.connect(_buy_engine_upgrade)
	g_box.add_child(eng_btn)

	var horn_btn: Button = _make_btn("AIR-HORN TRAFFIC CLEARING - R120", Vector2(390.0, 44.0))
	horn_btn.pressed.connect(_buy_horn_upgrade)
	g_box.add_child(horn_btn)

	var close_btn: Button = _make_btn("CLOSE GARAGE", Vector2(220.0, 42.0))
	close_btn.pressed.connect(func() -> void: garage_panel.visible = false)
	g_box.add_child(close_btn)

	# Bottom Controls
	# Interactive 3-Spoke Steering Wheel + Hoot Button (Bottom-Left)
	var wheel_ctrl: Control = Control.new()
	wheel_ctrl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	wheel_ctrl.offset_left = 22.0
	wheel_ctrl.offset_top = -178.0
	wheel_ctrl.offset_right = 178.0
	wheel_ctrl.offset_bottom = -22.0
	wheel_ctrl.set_meta("visual_angle", 0.0)
	wheel_ctrl.draw.connect(func() -> void:
			var c: Vector2 = wheel_ctrl.size * 0.5
			var rad: float = 66.0
			var ang: float = float(wheel_ctrl.get_meta("visual_angle"))
			wheel_ctrl.draw_circle(c, rad + 6.0, Color(0.05, 0.06, 0.08, 0.55))
			wheel_ctrl.draw_arc(c, rad, 0.0, TAU, 40, Color(0.12, 0.13, 0.15, 0.96), 14.0)
			wheel_ctrl.draw_arc(c, rad, 0.0, TAU, 40, Color(0.36, 0.38, 0.42, 0.7), 2.0)
			wheel_ctrl.draw_arc(c, rad, ang - PI * 0.5 - 0.14, ang - PI * 0.5 + 0.14, 10, Color(0.98, 0.80, 0.12), 14.0)
			for sp_a: float in [ang, ang + PI, ang + PI * 0.5]:
					var p2: Vector2 = c + Vector2(cos(sp_a), sin(sp_a)) * (rad - 6.0)
					wheel_ctrl.draw_line(c, p2, Color(0.22, 0.24, 0.28), 11.0)
			wheel_ctrl.draw_circle(c, 22.0, Color(0.14, 0.15, 0.18))
			wheel_ctrl.draw_arc(c, 22.0, 0.0, TAU, 24, Color(0.75, 0.78, 0.84), 2.0)
			wheel_ctrl.draw_arc(c, 9.0, 0.0, TAU, 18, Color(0.88, 0.90, 0.95), 2.0)
	)
	wheel_ctrl.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
					var mb: InputEventMouseButton = ev as InputEventMouseButton
					if mb.pressed:
							var dx: float = clampf((mb.position.x - wheel_ctrl.size.x * 0.5) / 55.0, -1.0, 1.0)
							steer_input = -dx
							wheel_ctrl.set_meta("visual_angle", dx * 1.35)
							wheel_ctrl.queue_redraw()
					else:
							steer_input = 0.0
							wheel_ctrl.set_meta("visual_angle", 0.0)
							wheel_ctrl.queue_redraw()
			if ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
					var mm: InputEventMouseMotion = ev as InputEventMouseMotion
					var dx2: float = clampf((mm.position.x - wheel_ctrl.size.x * 0.5) / 55.0, -1.0, 1.0)
					steer_input = -dx2
					wheel_ctrl.set_meta("visual_angle", dx2 * 1.35)
					wheel_ctrl.queue_redraw()
					if ev is InputEventScreenTouch:
							var st: InputEventScreenTouch = ev as InputEventScreenTouch
							if st.pressed:
									var dx3: float = clampf((st.position.x - wheel_ctrl.size.x * 0.5) / 55.0, -1.0, 1.0)
									steer_input = -dx3
									wheel_ctrl.set_meta("visual_angle", dx3 * 1.35)
									wheel_ctrl.queue_redraw()
						else:
									steer_input = 0.0
									wheel_ctrl.set_meta("visual_angle", 0.0)
									wheel_ctrl.queue_redraw()
					if ev is InputEventScreenDrag:
							var sd: InputEventScreenDrag = ev as InputEventScreenDrag
							var dx4: float = clampf((sd.position.x - wheel_ctrl.size.x * 0.5) / 55.0, -1.0, 1.0)
							steer_input = -dx4
							wheel_ctrl.set_meta("visual_angle", dx4 * 1.35)
							wheel_ctrl.queue_redraw()
	)
	hud.add_child(wheel_ctrl)
	
	var hoot_btn: Button = _make_btn("HOOT", Vector2(78.0, 58.0))
	hoot_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hoot_btn.offset_left = 192.0
	hoot_btn.offset_top = -84.0
	hoot_btn.offset_right = 270.0
	hoot_btn.offset_bottom = -26.0
	hoot_btn.pressed.connect(_play_gwaar_hoot)
	hud.add_child(hoot_btn)

	# Realistic Brake Pedal & Accelerator Gas Pedal Icons (Bottom-Right)
	var br_row: HBoxContainer = HBoxContainer.new()
	br_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_row.offset_right = -24.0
	br_row.offset_left = -224.0
	br_row.offset_bottom = -22.0
	br_row.offset_top = -156.0
	br_row.add_theme_constant_override("separation", 18)
	hud.add_child(br_row)

	var brake_btn: Button = Button.new()
	brake_btn.custom_minimum_size = Vector2(96.0, 130.0)
	brake_btn.flat = true
	brake_btn.focus_mode = Control.FOCUS_NONE
	brake_btn.draw.connect(func() -> void:
			var press_y: float = 8.0 if brake_pressed else 0.0
			brake_btn.draw_rect(Rect2(40.0, 6.0 + press_y, 16.0, 46.0), Color(0.45, 0.48, 0.52), true)
			var pad: Rect2 = Rect2(10.0, 46.0 + press_y, 76.0, 68.0)
			brake_btn.draw_rect(pad, Color(0.14, 0.15, 0.18, 0.95), true)
			var rim_c: Color = Color(1.0, 0.22, 0.20) if brake_pressed else Color(0.75, 0.78, 0.82)
			brake_btn.draw_rect(pad, rim_c, false, 3.0)
			for gy: float in [58.0, 72.0, 86.0, 100.0]:
					brake_btn.draw_line(Vector2(20.0, gy + press_y), Vector2(76.0, gy + press_y), Color(0.32, 0.34, 0.38), 3.0)
			brake_btn.draw_string(ThemeDB.fallback_font, Vector2(22.0, 127.0), "BRAKE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, rim_c)
	)
	brake_btn.button_down.connect(func() -> void:
		brake_pressed = true
		brake_btn.queue_redraw()
	)
	brake_btn.button_up.connect(func() -> void:
		brake_pressed = false
		brake_btn.queue_redraw()
	)

	var gas_btn: Button = Button.new()
	gas_btn.custom_minimum_size = Vector2(82.0, 130.0)
	gas_btn.flat = true
	gas_btn.focus_mode = Control.FOCUS_NONE
	gas_btn.draw.connect(func() -> void:
			var press_y: float = 10.0 if accel_pressed else 0.0
			gas_btn.draw_rect(Rect2(34.0, 4.0 + press_y, 14.0, 32.0), Color(0.45, 0.48, 0.52), true)
			var pad: Rect2 = Rect2(16.0, 24.0 + press_y, 50.0, 92.0)
			gas_btn.draw_rect(pad, Color(0.14, 0.15, 0.18, 0.95), true)
			var rim_c: Color = Color(0.22, 0.96, 0.45) if accel_pressed else Color(0.75, 0.78, 0.82)
			gas_btn.draw_rect(pad, rim_c, false, 3.0)
			for gy: float in [38.0, 54.0, 70.0, 86.0, 102.0]:
					gas_btn.draw_line(Vector2(24.0, gy + press_y), Vector2(58.0, gy + press_y), Color(0.32, 0.34, 0.38), 3.0)
			gas_btn.draw_string(ThemeDB.fallback_font, Vector2(26.0, 127.0), "GAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, rim_c)
	)
	gas_btn.button_down.connect(func() -> void:
			accel_pressed = true
			gas_btn.queue_redraw()
	)
	gas_btn.button_up.connect(func() -> void:
			accel_pressed = false
			gas_btn.queue_redraw()
	)

	br_row.add_child(brake_btn)
	br_row.add_child(gas_btn)



	br_row.add_child(brake_btn)
	br_row.add_child(gas_btn)
func _buy_repair() -> void:
	if cash >= 60 and taxi_damage > 0:
		cash -= 60
		taxi_damage = 0
		taxi_body.rotation_degrees.x = 0.0
		status_label.text = "QUANTUM REPAIRED & POLISHED!"
		status_timer = 3.0

func _buy_engine_upgrade() -> void:
	if cash >= 150 and engine_stage < 4:
		cash -= 150
		engine_stage += 1
		max_forward_speed += 5.5
		acceleration_power += 3.5
		status_label.text = "STAGE %d TURBO INSTALLED!" % engine_stage
		status_timer = 3.0

func _buy_horn_upgrade() -> void:
	if cash >= 120 and not horn_upgraded:
		cash -= 120
		horn_upgraded = true
		status_label.text = "GWAAR AIR-HORN INSTALLED! TRAFFIC WILL MOVE!"
		status_timer = 3.0

func _make_label(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _make_btn(txt: String, min_sz: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	return b

func _make_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi

func _play_gwaar_hoot() -> void:
	if hoot_cooldown > 0.0:
		return
	hoot_cooldown = 0.4
	status_label.text = "PEEP-PEEP! GWAAR HORN!"
	status_timer = 2.0
	hoot_player.play()
	var pb: AudioStreamGeneratorPlayback = hoot_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb != null:
		var frames: int = pb.get_frames_available()
		for i: int in range(frames):
			var t: float = float(i) / 22050.0
			var wave: float = sin(TAU * 340.0 * t) * 0.35 + sin(TAU * 425.0 * t) * 0.35
			pb.push_frame(Vector2(wave, wave))

	if horn_upgraded:
		for car: Node3D in traffic_cars:
			if car.global_position.distance_to(taxi_root.global_position) < 28.0:
				car.position.x = lerpf(car.position.x, signf(car.position.x) * 6.5, 0.6)

func _update_diesel_engine_audio() -> void:
	var pb: AudioStreamGeneratorPlayback = engine_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var frames: int = pb.get_frames_available()
	var speed_ratio: float = clampf(absf(current_speed) / max_forward_speed, 0.0, 1.0)
	var base_freq: float = lerpf(42.0, 122.0, speed_ratio)
	for i: int in range(frames):
		engine_phase += base_freq / 22050.0
		if engine_phase > 1.0:
			engine_phase -= 1.0
		var rumble: float = sin(TAU * engine_phase) * 0.25 + sin(TAU * engine_phase * 2.0) * 0.14 + sin(TAU * engine_phase * 0.5) * 0.18
		pb.push_frame(Vector2(rumble, rumble))

func _process(delta: float) -> void:
	_update_diesel_engine_audio()

	if hoot_cooldown > 0.0:
		hoot_cooldown -= delta
	if status_timer > 0.0:
		status_timer -= delta
		if status_timer <= 0.0:
			status_label.text = "PULL INTO GREEN SIDE TAXI RANKS IN ANY AREA TO DROP OFF!"

	var key_accel: bool = accel_pressed or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var key_brake: bool = brake_pressed or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var steer: float = steer_input
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer = 1.0
	elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer = -1.0

	var effective_max: float = max_forward_speed * (0.72 if taxi_damage >= 3 else 1.0)
	if key_accel:
		if not gear_reverse:
			current_speed = minf(effective_max, current_speed + acceleration_power * delta)
		else:
			current_speed = maxf(-MAX_REVERSE_SPEED, current_speed - acceleration_power * 0.8 * delta)
	elif key_brake:
		current_speed = move_toward(current_speed, 0.0, BRAKE_FORCE * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, FRICTION * delta)

	if absf(current_speed) > 0.4:
		var dir_sign: float = 1.0 if current_speed >= 0.0 else -1.0
		taxi_root.rotate_y(steer * TURN_SPEED * delta * dir_sign)

	var forward_dir: Vector3 = taxi_root.global_transform.basis.z
	taxi_root.position += forward_dir * current_speed * delta
	taxi_root.position.x = clampf(taxi_root.position.x, -26.0, 26.0)
	taxi_root.position.z = clampf(taxi_root.position.z, -WORLD_HALF_LEN + 8.0, WORLD_HALF_LEN - 8.0)

	# Turning & Spinning Wheels + Steering Wheel & Speedometer Needle Rotation
	for p: Node3D in front_wheel_pivots:
		p.rotation_degrees.y = lerpf(p.rotation_degrees.y, steer * 28.0, delta * 12.0)
	for w: MeshInstance3D in spin_wheels:
		w.rotate_x(current_speed * delta * 2.4)
	steering_wheel.rotation_degrees.y = lerpf(steering_wheel.rotation_degrees.y, steer * 85.0, delta * 10.0)
	var spd_ratio: float = clampf(absf(current_speed) / max_forward_speed, 0.0, 1.0)
	speedo_needle.rotation_degrees.z = lerpf(70.0, -70.0, spd_ratio)

	taxi_body.position.y = sin(engine_phase * TAU) * 0.015
	taxi_body.rotation_degrees.z = lerpf(taxi_body.rotation_degrees.z, -steer * 4.5, delta * 8.0)

	# Update AI Traffic & Realistic Accident Impacts
	for car: Node3D in traffic_cars:
		var c_dir: float = car.get_meta("dir", 1.0)
		var c_spd: float = car.get_meta("speed", 11.0)
		car.position.z += c_dir * c_spd * delta
		if car.position.z > WORLD_HALF_LEN:
			car.position.z = -WORLD_HALF_LEN
		elif car.position.z < -WORLD_HALF_LEN:
			car.position.z = WORLD_HALF_LEN

		if taxi_root.global_position.distance_to(car.global_position) < 3.6:
			var impact_speed: float = absf(current_speed)
			var push_dir: Vector3 = (taxi_root.global_position - car.global_position).normalized()
			taxi_root.position += push_dir * 1.4
			current_speed = -current_speed * 0.5
			if impact_speed > 9.0:
				taxi_damage += 1
				cash = maxi(0, cash - 40)
				taxi_root.rotate_y(randf_range(-0.35, 0.35))
				taxi_body.rotation_degrees.x = clampf(float(taxi_damage) * 1.4, 0.0, 5.0)
				status_label.text = "ACCIDENT! -R40 REPAIR FEE (DAMAGE %d/3)" % taxi_damage
				status_timer = 3.5

	# Update Sidewalk Pedestrians + Pedestrian Accident Check
	walk_phase += delta * 6.0
	for ped: Node3D in pedestrians:
		var knocked: float = ped.get_meta("knocked", 0.0)
		if knocked > 0.0:
			ped.set_meta("knocked", knocked - delta)
			if knocked - delta <= 0.0:
				ped.rotation_degrees.x = 0.0
				ped.position.y = 0.16
			continue

		var p_dir: float = ped.get_meta("dir", 1.0)
		var p_spd: float = ped.get_meta("speed", 1.5)
		ped.position.z += p_dir * p_spd * delta
		var stride: float = sin(walk_phase + float(ped.get_index()) * 0.9) * 32.0
		ped.position.y = 0.16 + absf(sin(walk_phase + float(ped.get_index()) * 0.9)) * 0.04
		var leg_l: Node3D = ped.find_child("LegL", true, false) as Node3D
		var leg_r: Node3D = ped.find_child("LegR", true, false) as Node3D
		var arm_l: Node3D = ped.find_child("ArmL", true, false) as Node3D
		var arm_r: Node3D = ped.find_child("ArmR", true, false) as Node3D
		if leg_l != null:
			leg_l.rotation_degrees.x = stride
		if leg_r != null:
			leg_r.rotation_degrees.x = -stride
		if arm_l != null:
			arm_l.rotation_degrees.x = -stride * 0.75
		if arm_r != null:
			arm_r.rotation_degrees.x = stride * 0.75

		if ped.position.z > WORLD_HALF_LEN:
			ped.position.z = -WORLD_HALF_LEN
		elif ped.position.z < -WORLD_HALF_LEN:
			ped.position.z = WORLD_HALF_LEN

		if taxi_root.global_position.distance_to(ped.global_position) < 2.6 and absf(current_speed) > 4.0:
			ped.set_meta("knocked", 6.0)
			ped.rotation_degrees.x = 90.0
			cash = maxi(0, cash - 80)
			current_speed *= 0.4
			status_label.text = "PEDESTRIAN HIT! -R80 HOSPITAL & METRO FINE!"
			status_timer = 4.0

	# Metro Police Speed Traps (> 80 km/h)
	var kmh: int = int(absf(current_speed) * 3.6)
	for trap: Node3D in speed_traps:
		var cd: float = trap.get_meta("cooldown", 0.0)
		if cd > 0.0:
			trap.set_meta("cooldown", cd - delta)
		elif absf(taxi_root.position.z - trap.position.z) < 4.5 and kmh > 80:
			trap.set_meta("cooldown", 8.0)
			cash = maxi(0, cash - 50)
			status_label.text = "METRO CAMERA FLASH! %d KM/H — R50 FINE!" % kmh
			status_timer = 3.5

	# 4 Camera Modes: 0=Chase, 1=Side Profile, 2=Front-of-Taxi Hero View, 3=Steering Cockpit
	cockpit_rig.visible = (camera_mode == 3)
	if camera_mode == 0:
		var target_cam: Vector3 = taxi_root.global_position - forward_dir * 8.8 + Vector3(0.0, 4.4, 0.0)
		camera.global_position = camera.global_position.lerp(target_cam, delta * 9.0)
		camera.look_at(taxi_root.global_position + forward_dir * 6.0 + Vector3(0.0, 1.4, 0.0))
	elif camera_mode == 1:
		var side_vec: Vector3 = taxi_root.global_transform.basis.x * 9.5 + Vector3(0.0, 3.0, 0.0)
		camera.global_position = camera.global_position.lerp(taxi_root.global_position + side_vec, delta * 9.0)
		camera.look_at(taxi_root.global_position + Vector3(0.0, 1.3, 0.0))
	elif camera_mode == 2:
		var front_cam: Vector3 = taxi_root.global_position + forward_dir * 7.8 + taxi_root.global_transform.basis.x * 2.6 + Vector3(0.0, 2.2, 0.0)
		camera.global_position = camera.global_position.lerp(front_cam, delta * 9.0)
		camera.look_at(taxi_root.global_position + Vector3(0.0, 1.2, 0.0))
	else:
		var right_offset: Vector3 = taxi_root.global_transform.basis.x * 0.46
		camera.global_position = taxi_root.global_position + forward_dir * 1.48 + right_offset + Vector3(0.0, 1.84, 0.0)
		camera.look_at(taxi_root.global_position + forward_dir * 22.0 + right_offset + Vector3(0.0, 1.42, 0.0))

	# Passenger Pickups
	for zone: Node3D in pickup_zones:
		var active: bool = zone.get_meta("active", true)
		if not active:
			var t_left: float = zone.get_meta("respawn", 0.0) - delta
			zone.set_meta("respawn", t_left)
			if t_left <= 0.0:
				zone.set_meta("active", true)
				zone.visible = true
		else:
			if taxi_root.global_position.distance_to(zone.global_position) < 4.5 and absf(current_speed) < 6.0:
				if passengers < MAX_PASSENGERS:
					passengers += 1
					cash += 15
					zone.set_meta("active", false)
					zone.set_meta("respawn", 12.0)
					zone.visible = false
					status_label.text = "COMMUTER BOARDED! +R15 FARE (%d/%d)" % [passengers, MAX_PASSENGERS]
					status_timer = 3.0

	# Drive-In Side Taxi Ranks in Every District!
	for r_zone: Node3D in rank_zones:
		if taxi_root.global_position.distance_to(r_zone.global_position) < 7.5 and absf(current_speed) < 4.5 and passengers > 0:
			var bonus: int = passengers * 25
			var r_name: String = r_zone.get_meta("rank_name", "TAXI RANK")
			cash += bonus
			status_label.text = "%s DROP-OFF! +R%d BONUS!" % [r_name, bonus]
			status_timer = 4.0
			passengers = 0

	var closest_dist: String = "CAPE TOWN"
	var best_d: float = 99999.0
	for dist: Dictionary in DISTRICTS:
		var d_diff: float = absf(taxi_root.position.z - float(dist["z"]))
		if d_diff < best_d:
			best_d = d_diff
			closest_dist = dist["name"]

	speed_label.text = "SPEED: %03d KM/H" % kmh
	pass_label.text = "PASSENGERS: %02d / %d" % [passengers, MAX_PASSENGERS]
	cash_label.text = "RANDS: R%d" % cash
	district_label.text = "AREA: %s" % closest_dist
	gear_label.text = "GEAR: %s" % ("R" if gear_reverse else "D")
