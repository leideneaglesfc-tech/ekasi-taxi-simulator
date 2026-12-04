extends Node3D

# --- VEHICLE & WORLD CONSTANTS ---
const MAX_FORWARD_SPEED: float = 29.0
const MAX_REVERSE_SPEED: float = 10.5
const ACCELERATION: float = 15.5
const BRAKE_FORCE: float = 28.0
const FRICTION: float = 7.5
const TURN_SPEED: float = 2.15
const ROAD_LIMIT_X: float = 15.5
const WORLD_HALF_LEN: float = 260.0
const MAX_PASSENGERS: int = 15

# --- GAME STATE ---
var current_speed: float = 0.0
var gear_reverse: bool = false
var steer_input: float = 0.0
var accel_pressed: bool = false
var brake_pressed: bool = false
var camera_mode: int = 0

var cash: int = 0
var passengers: int = 0
var hoot_cooldown: float = 0.0
var status_timer: float = 0.0
var engine_phase: float = 0.0

# --- NODE REFERENCES ---
var taxi_root: Node3D
var taxi_body: Node3D
var steering_wheel: MeshInstance3D
var front_wheel_pivots: Array[Node3D] = []
var spin_wheels: Array[MeshInstance3D] = []
var brake_light_mat: StandardMaterial3D
var camera: Camera3D

var pickup_zones: Array[Node3D] = []
var traffic_cars: Array[Node3D] = []
var rank_zone: Node3D

# --- PROCEDURAL REALISTIC MATERIALS ---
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
var gear_label: Label
var status_label: Label
var hoot_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer


func _ready() -> void:
	randomize()
	_create_realistic_materials()
	_setup_sky_and_lighting()
	_setup_camera()
	_setup_audio()
	_build_delft_world()
	_build_quantum_sesfikile()
	_spawn_pickup_stops()
	_spawn_peak_hour_traffic()
	_build_hud()


func _create_realistic_materials() -> void:
	# 1. Asphalt with Bump Grain
	var road_noise: FastNoiseLite = FastNoiseLite.new()
	road_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	road_noise.frequency = 0.38

	var road_albedo: NoiseTexture2D = NoiseTexture2D.new()
	road_albedo.width = 256
	road_albedo.height = 256
	road_albedo.seamless = true
	road_albedo.noise = road_noise

	var road_normal: NoiseTexture2D = NoiseTexture2D.new()
	road_normal.width = 256
	road_normal.height = 256
	road_normal.seamless = true
	road_normal.as_normal_map = true
	road_normal.bump_strength = 4.5
	road_normal.noise = road_noise

	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.13, 0.14, 0.16)
	mat_asphalt.albedo_texture = road_albedo
	mat_asphalt.normal_enabled = true
	mat_asphalt.normal_texture = road_normal
	mat_asphalt.roughness = 0.88
	mat_asphalt.uv1_scale = Vector3(10.0, 200.0, 1.0)

	# 2. Cape Flats Sand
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
	mat_sand.uv1_scale = Vector3(50.0, 90.0, 1.0)

	# 3. Sidewalk Concrete
	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.58, 0.57, 0.54)
	mat_concrete.albedo_texture = road_albedo
	mat_concrete.normal_enabled = true
	mat_concrete.normal_texture = road_normal
	mat_concrete.roughness = 0.85
	mat_concrete.uv1_scale = Vector3(3.0, 180.0, 1.0)

	# 4. Corrugated Zinc Roofs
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

	# 5. Facebrick & Vibacrete Wall Textures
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
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.88, 0.78, 0.64)
	env.fog_density = 0.0020
	env.glow_enabled = true
	env.glow_intensity = 0.42

	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.80
	sun.rotation_degrees = Vector3(-42.0, 34.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 64.0
	add_child(camera)


func _setup_audio() -> void:
	# Gwaar Dual-Tone Horn
	hoot_player = AudioStreamPlayer.new()
	var hoot_gen: AudioStreamGenerator = AudioStreamGenerator.new()
	hoot_gen.mix_rate = 22050.0
	hoot_gen.buffer_length = 0.35
	hoot_player.stream = hoot_gen
	add_child(hoot_player)

	# Continuous Diesel Quantum Engine Rumble
	engine_player = AudioStreamPlayer.new()
	var eng_gen: AudioStreamGenerator = AudioStreamGenerator.new()
	eng_gen.mix_rate = 22050.0
	eng_gen.buffer_length = 0.12
	engine_player.stream = eng_gen
	engine_player.volume_db = -8.0
	add_child(engine_player)
	engine_player.play()


func _build_delft_world() -> void:
	var mat_yellow: StandardMaterial3D = StandardMaterial3D.new()
	mat_yellow.albedo_color = Color(0.96, 0.78, 0.12)

	var mat_white: StandardMaterial3D = StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.95, 0.95, 0.95)

	var total_len: float = WORLD_HALF_LEN * 2.0

	# Main Road & Cape Flats Sand
	add_child(_make_box(Vector3(16.0, 0.2, total_len), Vector3(0.0, -0.1, 0.0), mat_asphalt))
	add_child(_make_box(Vector3(300.0, 0.18, total_len + 120.0), Vector3(0.0, -0.12, 0.0), mat_sand))

	# Raised Sidewalks & Yellow Kerbs
	for side: int in [-1, 1]:
		var s: float = float(side)
		add_child(_make_box(Vector3(0.32, 0.30, total_len), Vector3(s * 8.15, 0.05, 0.0), mat_yellow))
		add_child(_make_box(Vector3(3.2, 0.26, total_len), Vector3(s * 9.8, 0.03, 0.0), mat_concrete))

	# Road Markings
	add_child(_make_box(Vector3(0.18, 0.02, total_len), Vector3(-7.4, 0.01, 0.0), mat_white))
	add_child(_make_box(Vector3(0.18, 0.02, total_len), Vector3(7.4, 0.01, 0.0), mat_white))

	var z_cursor: float = -WORLD_HALF_LEN + 6.0
	while z_cursor < WORLD_HALF_LEN - 6.0:
		add_child(_make_box(Vector3(0.22, 0.02, 4.2), Vector3(0.0, 0.01, z_cursor), mat_yellow))
		z_cursor += 10.0

	# Sculpted Table Mountain, Devil's Peak & Lion's Head Backdrop
	var mat_mtn: StandardMaterial3D = StandardMaterial3D.new()
	mat_mtn.albedo_color = Color(0.25, 0.33, 0.46)
	mat_mtn.roughness = 0.95

	var mat_mtn_ridge: StandardMaterial3D = StandardMaterial3D.new()
	mat_mtn_ridge.albedo_color = Color(0.32, 0.40, 0.52)
	mat_mtn_ridge.roughness = 0.92

	# Flat Table Top
	add_child(_make_box(Vector3(195.0, 58.0, 32.0), Vector3(-8.0, 27.0, -WORLD_HALF_LEN - 65.0), mat_mtn))
	add_child(_make_box(Vector3(165.0, 46.0, 36.0), Vector3(-5.0, 21.0, -WORLD_HALF_LEN - 54.0), mat_mtn_ridge))
	# Devil's Peak (Left)
	var devils_peak: MeshInstance3D = _make_box(Vector3(56.0, 48.0, 30.0), Vector3(-128.0, 20.0, -WORLD_HALF_LEN - 60.0), mat_mtn)
	devils_peak.rotation_degrees = Vector3(0.0, 0.0, -24.0)
	add_child(devils_peak)
	# Lion's Head (Right)
	var lions_head: MeshInstance3D = _make_box(Vector3(44.0, 36.0, 28.0), Vector3(118.0, 15.0, -WORLD_HALF_LEN - 58.0), mat_mtn)
	lions_head.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	add_child(lions_head)

	# Houses, Spaza Shops, Vibacrete Fences & Trees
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

	var bz: float = -WORLD_HALF_LEN + 20.0
	var idx: int = 0
	while bz < WORLD_HALF_LEN - 20.0:
		for side: int in [-1, 1]:
			var s: float = float(side)
			var w: float = randf_range(6.2, 8.6)
			var h: float = randf_range(3.3, 4.6)
			var d: float = randf_range(7.2, 10.2)
			var bx: float = s * (12.8 + w * 0.5 + randf_range(0.0, 1.8))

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

			# Vibacrete Fence & Port Jackson Tree
			add_child(_make_box(Vector3(0.22, 1.65, 9.5), Vector3(s * 11.6, 0.82, bz + 10.5), mat_vibacrete))
			add_child(_make_box(Vector3(0.35, 2.4, 0.35), Vector3(s * 11.4, 1.2, bz - 6.8), mat_wood))
			var canopy: MeshInstance3D = MeshInstance3D.new()
			var sph: SphereMesh = SphereMesh.new()
			sph.radius = randf_range(1.3, 1.85)
			sph.height = sph.radius * 1.4
			canopy.mesh = sph
			canopy.material_override = mat_foliage
			canopy.position = Vector3(s * 11.4, 2.7, bz - 6.8)
			add_child(canopy)

			# Streetlamp
			add_child(_make_box(Vector3(0.18, 6.4, 0.18), Vector3(s * 8.5, 3.2, bz + 6.0), mat_zinc))
			add_child(_make_box(Vector3(1.5, 0.14, 0.14), Vector3(s * 7.8, 6.35, bz + 6.0), mat_zinc))
			add_child(_make_box(Vector3(0.45, 0.12, 0.25), Vector3(s * 7.2, 6.26, bz + 6.0), mat_lamp_glow))

		bz += 22.0
		idx += 1

	# Delft Taxi Rank Terminal
	rank_zone = Node3D.new()
	rank_zone.position = Vector3(0.0, 0.0, -WORLD_HALF_LEN + 20.0)
	var rank_pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	rank_pad_mat.albedo_color = Color(0.16, 0.80, 0.34)
	rank_pad_mat.emission_enabled = true
	rank_pad_mat.emission = Color(0.08, 0.55, 0.20)
	rank_zone.add_child(_make_box(Vector3(13.5, 0.06, 13.0), Vector3(0.0, 0.03, 0.0), rank_pad_mat))
	rank_zone.add_child(_make_box(Vector3(14.5, 0.28, 11.0), Vector3(0.0, 4.6, 0.0), mat_zinc))
	for px: float in [-6.5, 6.5]:
		for pz: float in [-4.5, 4.5]:
			rank_zone.add_child(_make_box(Vector3(0.28, 4.6, 0.28), Vector3(px, 2.3, pz), mat_zinc))
	add_child(rank_zone)


func _build_quantum_sesfikile() -> void:
	taxi_root = Node3D.new()
	taxi_root.position = Vector3(3.2, 0.0, 195.0)
	add_child(taxi_root)

	taxi_body = Node3D.new()
	taxi_root.add_child(taxi_body)

	var white_paint: StandardMaterial3D = StandardMaterial3D.new()
	white_paint.albedo_color = Color(0.97, 0.97, 0.99)
	white_paint.metallic = 0.25
	white_paint.roughness = 0.16

	var gold_stripe: StandardMaterial3D = StandardMaterial3D.new()
	gold_stripe.albedo_color = Color(0.98, 0.78, 0.12)

	var sa_green: StandardMaterial3D = StandardMaterial3D.new()
	sa_green.albedo_color = Color(0.0, 0.48, 0.24)

	var sa_red: StandardMaterial3D = StandardMaterial3D.new()
	sa_red.albedo_color = Color(0.86, 0.14, 0.14)

	var sa_blue: StandardMaterial3D = StandardMaterial3D.new()
	sa_blue.albedo_color = Color(0.08, 0.22, 0.65)

	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.07, 0.11, 0.16)
	glass_mat.metallic = 0.88
	glass_mat.roughness = 0.08

	var chrome_mat: StandardMaterial3D = StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.86, 0.88, 0.92)
	chrome_mat.metallic = 0.94
	chrome_mat.roughness = 0.14

	var black_trim: StandardMaterial3D = StandardMaterial3D.new()
	black_trim.albedo_color = Color(0.09, 0.09, 0.11)
	black_trim.roughness = 0.72

	var amber_mat: StandardMaterial3D = StandardMaterial3D.new()
	amber_mat.albedo_color = Color(0.98, 0.56, 0.05)
	amber_mat.emission_enabled = true
	amber_mat.emission = Color(0.95, 0.48, 0.0)
	amber_mat.emission_energy_multiplier = 1.6

	# 1. Sculpted Toyota Quantum Sesfikile High-Roof Body
	taxi_body.add_child(_make_box(Vector3(2.14, 0.92, 5.05), Vector3(0.0, 0.80, 0.0), white_paint))
	taxi_body.add_child(_make_box(Vector3(2.04, 0.76, 4.10), Vector3(0.0, 1.62, -0.32), white_paint))
	taxi_body.add_child(_make_box(Vector3(1.92, 0.24, 3.85), Vector3(0.0, 2.08, -0.36), white_paint))
	var roof_front: MeshInstance3D = _make_box(Vector3(1.90, 0.20, 0.65), Vector3(0.0, 2.00, 1.68), white_paint)
	roof_front.rotation_degrees = Vector3(22.0, 0.0, 0.0)
	taxi_body.add_child(roof_front)

	# Sloped HiAce Nose & Sculpted Front Bumper
	var nose: MeshInstance3D = _make_box(Vector3(2.04, 0.74, 0.96), Vector3(0.0, 1.44, 1.98), white_paint)
	nose.rotation_degrees = Vector3(28.0, 0.0, 0.0)
	taxi_body.add_child(nose)
	taxi_body.add_child(_make_box(Vector3(2.16, 0.36, 0.34), Vector3(0.0, 0.48, 2.48), white_paint))
	taxi_body.add_child(_make_box(Vector3(1.30, 0.16, 0.10), Vector3(0.0, 0.44, 2.62), black_trim))

	# 2. Signature Dual-Bar Chrome Front Grille & Black QUANTUM Plate
	taxi_body.add_child(_make_box(Vector3(1.16, 0.34, 0.08), Vector3(0.0, 0.96, 2.52), black_trim))
	taxi_body.add_child(_make_box(Vector3(1.18, 0.07, 0.10), Vector3(0.0, 1.06, 2.54), chrome_mat))
	taxi_body.add_child(_make_box(Vector3(1.18, 0.07, 0.10), Vector3(0.0, 0.90, 2.54), chrome_mat))
	taxi_body.add_child(_make_box(Vector3(0.62, 0.15, 0.06), Vector3(0.0, 0.56, 2.64), black_trim))

	# 3. Swooping South African Flag Side Ribbon Decal
	taxi_body.add_child(_make_box(Vector3(2.16, 0.06, 5.06), Vector3(0.0, 0.68, 0.0), gold_stripe))
	var wave_red: MeshInstance3D = _make_box(Vector3(2.17, 0.08, 2.80), Vector3(0.0, 1.04, -0.25), sa_red)
	wave_red.rotation_degrees = Vector3(2.5, 0.0, 0.0)
	taxi_body.add_child(wave_red)
	var wave_green: MeshInstance3D = _make_box(Vector3(2.18, 0.07, 2.85), Vector3(0.0, 0.95, -0.25), sa_green)
	wave_green.rotation_degrees = Vector3(-1.5, 0.0, 0.0)
	taxi_body.add_child(wave_green)
	var wave_blue: MeshInstance3D = _make_box(Vector3(2.17, 0.08, 2.80), Vector3(0.0, 0.86, -0.25), sa_blue)
	wave_blue.rotation_degrees = Vector3(2.0, 0.0, 0.0)
	taxi_body.add_child(wave_blue)

	# 4. Segmented Side Windows with B, C, D Window Pillars & Door Handles
	taxi_body.add_child(_make_box(Vector3(1.88, 0.62, 0.10), Vector3(0.0, 1.56, 2.18), glass_mat))
	taxi_body.add_child(_make_box(Vector3(2.07, 0.54, 3.65), Vector3(0.0, 1.62, -0.35), glass_mat))
	for pillar_z: float in [0.65, -0.45, -1.55]:
		taxi_body.add_child(_make_box(Vector3(2.09, 0.56, 0.14), Vector3(0.0, 1.62, pillar_z), black_trim))
	taxi_body.add_child(_make_box(Vector3(1.84, 0.54, 0.10), Vector3(0.0, 1.64, -2.36), glass_mat))

	# Door Handles & HiAce Side Mirrors
	taxi_body.add_child(_make_box(Vector3(2.18, 0.14, 0.08), Vector3(0.0, 1.08, 0.82), black_trim))
	taxi_body.add_child(_make_box(Vector3(2.18, 0.14, 0.08), Vector3(0.0, 1.08, -0.35), black_trim))
	taxi_body.add_child(_make_box(Vector3(0.24, 0.32, 0.15), Vector3(-1.18, 1.42, 1.65), black_trim))
	taxi_body.add_child(_make_box(Vector3(0.24, 0.32, 0.15), Vector3(1.18, 1.42, 1.65), black_trim))

	# 5. Cockpit Dashboard & Steering Wheel (Camera Mode 2)
	taxi_body.add_child(_make_box(Vector3(1.75, 0.22, 0.45), Vector3(0.0, 1.26, 2.05), black_trim))
	steering_wheel = MeshInstance3D.new()
	var sw_cyl: CylinderMesh = CylinderMesh.new()
	sw_cyl.top_radius = 0.22
	sw_cyl.bottom_radius = 0.22
	sw_cyl.height = 0.05
	steering_wheel.mesh = sw_cyl
	steering_wheel.material_override = black_trim
	steering_wheel.position = Vector3(0.48, 1.44, 1.82)
	steering_wheel.rotation_degrees = Vector3(58.0, 0.0, 0.0)
	taxi_body.add_child(steering_wheel)

	# 6. Crystal Headlights, Amber Indicators & Dynamic Brake Lights
	var head_mat: StandardMaterial3D = StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.98, 0.88)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.78)
	head_mat.emission_energy_multiplier = 2.8

	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(1.0, 0.12, 0.10)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.08, 0.06)
	brake_light_mat.emission_energy_multiplier = 1.6

	taxi_body.add_child(_make_box(Vector3(0.38, 0.24, 0.10), Vector3(-0.74, 0.94, 2.52), head_mat))
	taxi_body.add_child(_make_box(Vector3(0.38, 0.24, 0.10), Vector3(0.74, 0.94, 2.52), head_mat))
	taxi_body.add_child(_make_box(Vector3(0.14, 0.24, 0.10), Vector3(-0.98, 0.94, 2.50), amber_mat))
	taxi_body.add_child(_make_box(Vector3(0.14, 0.24, 0.10), Vector3(0.98, 0.94, 2.50), amber_mat))

	taxi_body.add_child(_make_box(Vector3(0.34, 0.36, 0.10), Vector3(-0.84, 0.92, -2.52), brake_light_mat))
	taxi_body.add_child(_make_box(Vector3(0.34, 0.36, 0.10), Vector3(0.84, 0.92, -2.52), brake_light_mat))

	# 7. 4 Alloy Wheels (Front Steer + All Spin)
	front_wheel_pivots.clear()
	spin_wheels.clear()
	var w_positions: Array[Vector3] = [
		Vector3(-1.04, 0.42, 1.62),
		Vector3(1.04, 0.42, 1.62),
		Vector3(-1.04, 0.42, -1.55),
		Vector3(1.04, 0.42, -1.55)
	]
	for idx: int in range(w_positions.size()):
		var pivot: Node3D = Node3D.new()
		pivot.position = w_positions[idx]
		taxi_root.add_child(pivot)
		if idx < 2:
			front_wheel_pivots.append(pivot)

		var w_mesh: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 0.28
		w_mesh.mesh = cyl
		w_mesh.material_override = black_trim
		w_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)

		var hub: MeshInstance3D = MeshInstance3D.new()
		var hub_cyl: CylinderMesh = CylinderMesh.new()
		hub_cyl.top_radius = 0.25
		hub_cyl.bottom_radius = 0.25
		hub_cyl.height = 0.30
		hub.mesh = hub_cyl
		hub.material_override = chrome_mat
		w_mesh.add_child(hub)

		pivot.add_child(w_mesh)
		spin_wheels.append(w_mesh)


func _spawn_pickup_stops() -> void:
	var pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.98, 0.80, 0.12)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.75, 0.55, 0.05)

	var skin_mat: StandardMaterial3D = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.32, 0.20, 0.14)

	var stop_z: float = 155.0
	while stop_z > -205.0:
		var side_x: float = 6.2 if int(absf(stop_z)) % 2 == 0 else -6.2
		var zone: Node3D = Node3D.new()
		zone.position = Vector3(side_x, 0.0, stop_z)
		zone.set_meta("active", true)
		zone.set_meta("respawn", 0.0)

		zone.add_child(_make_box(Vector3(3.2, 0.06, 5.5), Vector3(0.0, 0.03, 0.0), pad_mat))

		var shirt: StandardMaterial3D = StandardMaterial3D.new()
		shirt.albedo_color = Color(randf_range(0.2, 0.95), randf_range(0.2, 0.95), randf_range(0.2, 0.95))
		var person: Node3D = Node3D.new()
		person.position = Vector3(1.2 if side_x > 0.0 else -1.2, 0.0, 0.0)
		person.add_child(_make_box(Vector3(0.55, 1.05, 0.35), Vector3(0.0, 0.85, 0.0), shirt))
		person.add_child(_make_box(Vector3(0.36, 0.36, 0.36), Vector3(0.0, 1.62, 0.0), skin_mat))
		zone.add_child(person)

		add_child(zone)
		pickup_zones.append(zone)
		stop_z -= 45.0


func _spawn_peak_hour_traffic() -> void:
	var car_colors: Array[Color] = [
		Color(0.82, 0.16, 0.16),
		Color(0.16, 0.38, 0.76),
		Color(0.76, 0.79, 0.83),
		Color(0.16, 0.16, 0.18),
		Color(0.95, 0.95, 0.97),
		Color(0.88, 0.66, 0.14)
	]

	var head_glow: StandardMaterial3D = StandardMaterial3D.new()
	head_glow.albedo_color = Color(1.0, 0.96, 0.84)
	head_glow.emission_enabled = true
	head_glow.emission = Color(1.0, 0.92, 0.72)
	head_glow.emission_energy_multiplier = 2.0

	var tail_glow: StandardMaterial3D = StandardMaterial3D.new()
	tail_glow.albedo_color = Color(1.0, 0.12, 0.10)
	tail_glow.emission_enabled = true
	tail_glow.emission = Color(1.0, 0.10, 0.08)
	tail_glow.emission_energy_multiplier = 1.8

	for i: int in range(14):
		var car: Node3D = Node3D.new()
		var lane_x: float = -3.8 if i % 2 == 0 else 3.8
		var dir: float = 1.0 if lane_x < 0.0 else -1.0
		car.position = Vector3(lane_x, 0.0, -230.0 + float(i) * 34.0)
		car.rotation_degrees.y = 0.0 if dir > 0.0 else 180.0
		car.set_meta("dir", dir)
		car.set_meta("speed", randf_range(9.5, 15.0))

		var cm: StandardMaterial3D = StandardMaterial3D.new()
		cm.albedo_color = car_colors[i % car_colors.size()]
		cm.metallic = 0.52
		cm.roughness = 0.24

		if i % 4 == 0:
			car.add_child(_make_box(Vector3(2.05, 0.90, 4.7), Vector3(0.0, 0.78, 0.0), cm))
			car.add_child(_make_box(Vector3(1.94, 0.76, 3.8), Vector3(0.0, 1.58, -0.2), cm))
		else:
			car.add_child(_make_box(Vector3(1.92, 0.72, 4.15), Vector3(0.0, 0.62, 0.0), cm))
			car.add_child(_make_box(Vector3(1.72, 0.60, 2.20), Vector3(0.0, 1.25, -0.15), cm))

		car.add_child(_make_box(Vector3(0.32, 0.18, 0.08), Vector3(-0.68, 0.75, 2.10), head_glow))
		car.add_child(_make_box(Vector3(0.32, 0.18, 0.08), Vector3(0.68, 0.75, 2.10), head_glow))
		car.add_child(_make_box(Vector3(0.32, 0.20, 0.08), Vector3(-0.72, 0.78, -2.10), tail_glow))
		car.add_child(_make_box(Vector3(0.32, 0.20, 0.08), Vector3(0.72, 0.78, -2.10), tail_glow))

		add_child(car)
		traffic_cars.append(car)
func _build_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	add_child(hud)

	var tl_box: VBoxContainer = VBoxContainer.new()
	tl_box.position = Vector2(20.0, 18.0)
	hud.add_child(tl_box)

	speed_label = _make_label("SPEED: 000 KM/H", 22, Color(1.0, 1.0, 1.0))
	pass_label = _make_label("PASSENGERS: 00 / 15", 22, Color(1.0, 0.85, 0.25))
	cash_label = _make_label("RANDS: R0", 22, Color(0.25, 0.95, 0.45))
	tl_box.add_child(speed_label)
	tl_box.add_child(pass_label)
	tl_box.add_child(cash_label)

	status_label = _make_label("DELFT MAIN ROAD • PICK UP AT YELLOW ZONES • DROP AT GREEN RANK", 20, Color(1.0, 0.96, 0.80))
	status_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status_label.offset_top = 18.0
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(status_label)

	var tr_box: VBoxContainer = VBoxContainer.new()
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -220.0
	tr_box.offset_right = -20.0
	tr_box.offset_top = 18.0
	tr_box.add_theme_constant_override("separation", 8)
	hud.add_child(tr_box)

	var cam_btn: Button = _make_btn("CAMERA", Vector2(200.0, 48.0))
	cam_btn.pressed.connect(func() -> void: camera_mode = (camera_mode + 1) % 3)
	tr_box.add_child(cam_btn)

	gear_label = _make_label("GEAR: D", 22, Color(0.45, 0.90, 1.0))
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tr_box.add_child(gear_label)

	var gear_row: HBoxContainer = HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 8)
	var d_btn: Button = _make_btn("DRIVE (D)", Vector2(96.0, 46.0))
	d_btn.pressed.connect(func() -> void: gear_reverse = false)
	var r_btn: Button = _make_btn("REV (R)", Vector2(96.0, 46.0))
	r_btn.pressed.connect(func() -> void: gear_reverse = true)
	gear_row.add_child(d_btn)
	gear_row.add_child(r_btn)
	tr_box.add_child(gear_row)

	var bl_row: HBoxContainer = HBoxContainer.new()
	bl_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_row.offset_left = 22.0
	bl_row.offset_bottom = -22.0
	bl_row.offset_top = -105.0
	bl_row.add_theme_constant_override("separation", 12)
	hud.add_child(bl_row)

	var left_btn: Button = _make_btn("LEFT", Vector2(105.0, 82.0))
	left_btn.button_down.connect(func() -> void: steer_input = 1.0)
	left_btn.button_up.connect(func() -> void: if steer_input > 0.0: steer_input = 0.0)

	var right_btn: Button = _make_btn("RIGHT", Vector2(105.0, 82.0))
	right_btn.button_down.connect(func() -> void: steer_input = -1.0)
	right_btn.button_up.connect(func() -> void: if steer_input < 0.0: steer_input = 0.0)

	var hoot_btn: Button = _make_btn("HOOT!", Vector2(105.0, 82.0))
	hoot_btn.pressed.connect(_play_gwaar_hoot)

	bl_row.add_child(left_btn)
	bl_row.add_child(right_btn)
	bl_row.add_child(hoot_btn)

	var br_row: HBoxContainer = HBoxContainer.new()
	br_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_row.offset_right = -22.0
	br_row.offset_left = -255.0
	br_row.offset_bottom = -22.0
	br_row.offset_top = -105.0
	br_row.add_theme_constant_override("separation", 12)
	hud.add_child(br_row)

	var brake_btn: Button = _make_btn("BRAKE", Vector2(110.0, 82.0))
	brake_btn.button_down.connect(func() -> void: brake_pressed = true)
	brake_btn.button_up.connect(func() -> void: brake_pressed = false)

	var gas_btn: Button = _make_btn("ACCEL", Vector2(110.0, 82.0))
	gas_btn.button_down.connect(func() -> void: accel_pressed = true)
	gas_btn.button_up.connect(func() -> void: accel_pressed = false)

	br_row.add_child(brake_btn)
	br_row.add_child(gas_btn)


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
	b.add_theme_font_size_override("font_size", 18)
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


func _update_diesel_engine_audio() -> void:
	var pb: AudioStreamGeneratorPlayback = engine_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var frames: int = pb.get_frames_available()
	var speed_ratio: float = clampf(absf(current_speed) / MAX_FORWARD_SPEED, 0.0, 1.0)
	var base_freq: float = lerpf(42.0, 118.0, speed_ratio)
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
			status_label.text = "DELFT MAIN ROAD • PICK UP AT YELLOW ZONES • DROP AT GREEN RANK"

	var key_accel: bool = accel_pressed or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var key_brake: bool = brake_pressed or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var steer: float = steer_input
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer = 1.0
	elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer = -1.0

	brake_light_mat.emission_energy_multiplier = 4.5 if key_brake else 1.5

	if key_accel:
		if not gear_reverse:
			current_speed = minf(MAX_FORWARD_SPEED, current_speed + ACCELERATION * delta)
		else:
			current_speed = maxf(-MAX_REVERSE_SPEED, current_speed - ACCELERATION * 0.8 * delta)
	elif key_brake:
		current_speed = move_toward(current_speed, 0.0, BRAKE_FORCE * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, FRICTION * delta)

	if absf(current_speed) > 0.4:
		var dir_sign: float = 1.0 if current_speed >= 0.0 else -1.0
		taxi_root.rotate_y(steer * TURN_SPEED * delta * dir_sign)

	var forward_dir: Vector3 = taxi_root.global_transform.basis.z
	taxi_root.position += forward_dir * current_speed * delta
	taxi_root.position.x = clampf(taxi_root.position.x, -ROAD_LIMIT_X, ROAD_LIMIT_X)
	taxi_root.position.z = clampf(taxi_root.position.z, -WORLD_HALF_LEN + 8.0, WORLD_HALF_LEN - 8.0)

	# Engine Idle Vibration, Wheel Spin & Steering
	taxi_body.position.y = sin(engine_phase * TAU) * 0.015
	for p: Node3D in front_wheel_pivots:
		p.rotation_degrees.y = lerpf(p.rotation_degrees.y, steer * 26.0, delta * 12.0)
	for w: MeshInstance3D in spin_wheels:
		w.rotate_x(current_speed * delta * 2.2)
	steering_wheel.rotation_degrees.y = lerpf(steering_wheel.rotation_degrees.y, steer * 75.0, delta * 10.0)
	taxi_body.rotation_degrees.z = lerpf(taxi_body.rotation_degrees.z, -steer * 4.5, delta * 8.0)

	# Update Peak-Hour AI Traffic
	for car: Node3D in traffic_cars:
		var c_dir: float = car.get_meta("dir", 1.0)
		var c_spd: float = car.get_meta("speed", 11.0)
		car.position.z += c_dir * c_spd * delta
		if car.position.z > WORLD_HALF_LEN:
			car.position.z = -WORLD_HALF_LEN
		elif car.position.z < -WORLD_HALF_LEN:
			car.position.z = WORLD_HALF_LEN

		if taxi_root.global_position.distance_to(car.global_position) < 3.5:
			current_speed = -current_speed * 0.45
			status_label.text = "EISH! WATCH THE TRAFFIC!"
			status_timer = 2.0

	# Update Camera Modes (0 = Chase, 1 = Side Profile, 2 = First-Person Cockpit)
	if camera_mode == 0:
		var target_cam: Vector3 = taxi_root.global_position - forward_dir * 8.8 + Vector3(0.0, 4.4, 0.0)
		camera.global_position = camera.global_position.lerp(target_cam, delta * 9.0)
		camera.look_at(taxi_root.global_position + forward_dir * 6.0 + Vector3(0.0, 1.4, 0.0))
	elif camera_mode == 1:
		var side_vec: Vector3 = taxi_root.global_transform.basis.x * 9.5 + Vector3(0.0, 3.0, 0.0)
		camera.global_position = camera.global_position.lerp(taxi_root.global_position + side_vec, delta * 9.0)
		camera.look_at(taxi_root.global_position + Vector3(0.0, 1.3, 0.0))
	else:
		var right_offset: Vector3 = taxi_root.global_transform.basis.x * 0.48
		camera.global_position = taxi_root.global_position + forward_dir * 1.45 + right_offset + Vector3(0.0, 1.82, 0.0)
		camera.look_at(taxi_root.global_position + forward_dir * 22.0 + right_offset + Vector3(0.0, 1.45, 0.0))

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

	# Delft Taxi Rank Drop-Off
