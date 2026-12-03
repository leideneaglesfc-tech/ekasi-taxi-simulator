extends Node3D

# --- GAME CONSTANTS ---
const ROAD_HALF_WIDTH: float = 9.0
const PLAYER_LANES: Array[float] = [-5.5, -2.0, 2.0, 5.5]
const CHUNK_LENGTH: float = 60.0
const NUM_CHUNKS: int = 6

# --- GAME STATE ---
var score: int = 0
var cash: int = 0
var passengers: int = 0
var max_passengers: int = 15
var speed: float = 18.0
var base_speed: float = 18.0
var max_speed: float = 34.0
var current_lane_index: int = 2
var target_x: float = 2.0
var game_over: bool = false
var boost_timer: float = 0.0
var shake_intensity: float = 0.0
var distance_traveled: float = 0.0

# --- NODE REFERENCES ---
var taxi_root: Node3D
var taxi_body: Node3D
var wheels: Array[MeshInstance3D] = []
var camera: Camera3D
var sun_light: DirectionalLight3D

var chunks: Array[Node3D] = []
var obstacles: Array[Node3D] = []
var pickups: Array[Node3D] = []

# --- SHARED PROCEDURAL MATERIALS ---
var mat_asphalt: StandardMaterial3D
var mat_sand: StandardMaterial3D
var mat_concrete: StandardMaterial3D
var mat_corrugated_silver: StandardMaterial3D
var mat_corrugated_rust: StandardMaterial3D
var mat_shack_blue: StandardMaterial3D
var mat_shack_yellow: StandardMaterial3D
var mat_shack_green: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_foliage: StandardMaterial3D

# --- UI REFERENCES ---
var hud_layer: CanvasLayer
var cash_label: Label
var pass_label: Label
var speed_label: Label
var status_label: Label
var game_over_panel: PanelContainer
var final_score_label: Label
var touch_start_pos: Vector2 = Vector2.ZERO
var is_swiping: bool = false


func _ready() -> void:
	randomize()
	_create_procedural_materials()
	_setup_environment()
	_setup_camera()
	_build_ekasi_taxi()
	_init_world_chunks()
	_build_hud()
	_reset_game()


func _create_procedural_materials() -> void:
	# 1. Gritty Asphalt Texture
	var asphalt_noise: FastNoiseLite = FastNoiseLite.new()
	asphalt_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	asphalt_noise.frequency = 0.18
	var asphalt_tex: NoiseTexture2D = NoiseTexture2D.new()
	asphalt_tex.width = 256
	asphalt_tex.height = 256
	asphalt_tex.seamless = true
	asphalt_tex.noise = asphalt_noise

	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.16, 0.17, 0.19)
	mat_asphalt.albedo_texture = asphalt_tex
	mat_asphalt.roughness = 0.92
	mat_asphalt.uv1_scale = Vector3(6.0, 18.0, 1.0)

	# 2. Cape Flats Sandy Shoulder Texture
	var sand_noise: FastNoiseLite = FastNoiseLite.new()
	sand_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	sand_noise.frequency = 0.08
	var sand_tex: NoiseTexture2D = NoiseTexture2D.new()
	sand_tex.width = 256
	sand_tex.height = 256
	sand_tex.seamless = true
	sand_tex.noise = sand_noise

	mat_sand = StandardMaterial3D.new()
	mat_sand.albedo_color = Color(0.76, 0.64, 0.46)
	mat_sand.albedo_texture = sand_tex
	mat_sand.roughness = 0.96
	mat_sand.uv1_scale = Vector3(12.0, 12.0, 1.0)

	# 3. Weathered Sidewalk Concrete
	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.55, 0.54, 0.50)
	mat_concrete.albedo_texture = asphalt_tex
	mat_concrete.roughness = 0.88
	mat_concrete.uv1_scale = Vector3(2.0, 16.0, 1.0)

	# 4. Corrugated Iron Roofs (Silver & Rusted)
	var zinc_noise: FastNoiseLite = FastNoiseLite.new()
	zinc_noise.noise_type = FastNoiseLite.TYPE_VALUE
	zinc_noise.frequency = 0.35
	var zinc_tex: NoiseTexture2D = NoiseTexture2D.new()
	zinc_tex.width = 128
	zinc_tex.height = 128
	zinc_tex.seamless = true
	zinc_tex.noise = zinc_noise

	mat_corrugated_silver = StandardMaterial3D.new()
	mat_corrugated_silver.albedo_color = Color(0.68, 0.72, 0.76)
	mat_corrugated_silver.albedo_texture = zinc_tex
	mat_corrugated_silver.metallic = 0.65
	mat_corrugated_silver.roughness = 0.42

	mat_corrugated_rust = StandardMaterial3D.new()
	mat_corrugated_rust.albedo_color = Color(0.52, 0.31, 0.20)
	mat_corrugated_rust.albedo_texture = zinc_tex
	mat_corrugated_rust.metallic = 0.35
	mat_corrugated_rust.roughness = 0.78

	# 5. Vibrant Township Wall Finishes
	mat_shack_blue = StandardMaterial3D.new()
	mat_shack_blue.albedo_color = Color(0.16, 0.48, 0.76)
	mat_shack_blue.roughness = 0.8

	mat_shack_yellow = StandardMaterial3D.new()
	mat_shack_yellow.albedo_color = Color(0.88, 0.68, 0.16)
	mat_shack_yellow.roughness = 0.8

	mat_shack_green = StandardMaterial3D.new()
	mat_shack_green.albedo_color = Color(0.20, 0.58, 0.36)
	mat_shack_green.roughness = 0.8

	# 6. Timber & Cape Flats Shrubs
	mat_wood = StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.36, 0.24, 0.14)
	mat_wood.roughness = 0.9

	mat_foliage = StandardMaterial3D.new()
	mat_foliage.albedo_color = Color(0.22, 0.42, 0.18)
	mat_foliage.roughness = 0.85


func _setup_environment() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()

	# Warm late-afternoon Cape Town golden-hour sky
	sky_mat.sky_top_color = Color(0.18, 0.46, 0.82)
	sky_mat.sky_horizon_color = Color(0.95, 0.74, 0.52)
	sky_mat.ground_bottom_color = Color(0.55, 0.45, 0.32)
	sky_mat.ground_horizon_color = Color(0.85, 0.68, 0.48)
	sky_mat.sun_angle_max = 32.0

	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.90, 0.75, 0.58)
	env.fog_density = 0.0045
	env.glow_enabled = true
	env.glow_intensity = 0.45

	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.90, 0.75)
	sun_light.light_energy = 1.65
	sun_light.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	sun_light.shadow_enabled = true
	add_child(sun_light)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0.0, 5.2, 8.8)
	camera.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	camera.fov = 62.0
	add_child(camera)


func _build_ekasi_taxi() -> void:
	taxi_root = Node3D.new()
	taxi_root.position = Vector3(PLAYER_LANES[current_lane_index], 0.0, 0.0)
	add_child(taxi_root)

	taxi_body = Node3D.new()
	taxi_root.add_child(taxi_body)

	# Paint Materials
	var white_paint: StandardMaterial3D = StandardMaterial3D.new()
	white_paint.albedo_color = Color(0.96, 0.96, 0.98)
	white_paint.metallic = 0.25
	white_paint.roughness = 0.22

	var stripe_paint: StandardMaterial3D = StandardMaterial3D.new()
	stripe_paint.albedo_color = Color(0.92, 0.16, 0.14)
	stripe_paint.roughness = 0.3

	var yellow_stripe: StandardMaterial3D = StandardMaterial3D.new()
	yellow_stripe.albedo_color = Color(0.98, 0.78, 0.10)
	yellow_stripe.roughness = 0.3

	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.12, 0.18)
	glass_mat.metallic = 0.85
	glass_mat.roughness = 0.12

	var chrome_mat: StandardMaterial3D = StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.82, 0.84, 0.88)
	chrome_mat.metallic = 0.9
	chrome_mat.roughness = 0.18

	var black_trim: StandardMaterial3D = StandardMaterial3D.new()
	black_trim.albedo_color = Color(0.10, 0.10, 0.12)
	black_trim.roughness = 0.75

	# Lower Chassis
	var lower_body: MeshInstance3D = _make_box(Vector3(2.15, 0.95, 4.7), Vector3(0.0, 0.82, 0.0), white_paint)
	taxi_body.add_child(lower_body)

	# Upper Cabin
	var upper_cabin: MeshInstance3D = _make_box(Vector3(2.02, 0.82, 3.85), Vector3(0.0, 1.68, -0.25), white_paint)
	taxi_body.add_child(upper_cabin)

	# Sloped Front Nose
	var nose_mesh: MeshInstance3D = _make_box(Vector3(2.05, 0.75, 0.95), Vector3(0.0, 1.45, 1.85), white_paint)
	nose_mesh.rotation_degrees = Vector3(24.0, 0.0, 0.0)
	taxi_body.add_child(nose_mesh)

	# Racing Stripes (Red & Gold eKasi Decals)
	taxi_body.add_child(_make_box(Vector3(2.19, 0.16, 4.72), Vector3(0.0, 0.88, 0.0), stripe_paint))
	taxi_body.add_child(_make_box(Vector3(2.20, 0.07, 4.73), Vector3(0.0, 0.77, 0.0), yellow_stripe))

	# Tinted Windows
	taxi_body.add_child(_make_box(Vector3(1.88, 0.62, 0.12), Vector3(0.0, 1.56, 2.02), glass_mat))
	taxi_body.add_child(_make_box(Vector3(2.06, 0.56, 3.35), Vector3(0.0, 1.66, -0.25), glass_mat))
	taxi_body.add_child(_make_box(Vector3(1.82, 0.56, 0.10), Vector3(0.0, 1.66, -2.18), glass_mat))

	# Heavy Chrome Bullbar & Front Bumper
	taxi_body.add_child(_make_box(Vector3(2.22, 0.30, 0.32), Vector3(0.0, 0.50, 2.38), black_trim))
	taxi_body.add_child(_make_box(Vector3(1.45, 0.45, 0.16), Vector3(0.0, 0.82, 2.48), chrome_mat))

	# Glowing Headlights & Taillights
	var headlight_mat: StandardMaterial3D = StandardMaterial3D.new()
	headlight_mat.albedo_color = Color(1.0, 0.98, 0.85)
	headlight_mat.emission_enabled = true
	headlight_mat.emission = Color(1.0, 0.95, 0.75)
	headlight_mat.emission_energy_multiplier = 2.8

	var taillight_mat: StandardMaterial3D = StandardMaterial3D.new()
	taillight_mat.albedo_color = Color(1.0, 0.12, 0.10)
	taillight_mat.emission_enabled = true
	taillight_mat.emission = Color(1.0, 0.10, 0.08)
	taillight_mat.emission_energy_multiplier = 2.2

	taxi_body.add_child(_make_box(Vector3(0.42, 0.22, 0.10), Vector3(-0.75, 0.88, 2.36), headlight_mat))
	taxi_body.add_child(_make_box(Vector3(0.42, 0.22, 0.10), Vector3(0.75, 0.88, 2.36), headlight_mat))
	taxi_body.add_child(_make_box(Vector3(0.38, 0.24, 0.10), Vector3(-0.82, 0.88, -2.36), taillight_mat))
	taxi_body.add_child(_make_box(Vector3(0.38, 0.24, 0.10), Vector3(0.82, 0.88, -2.36), taillight_mat))

	# Roof Rack & Route Signboard
	taxi_body.add_child(_make_box(Vector3(1.75, 0.10, 2.60), Vector3(0.0, 2.14, -0.35), chrome_mat))
	var sign_mat: StandardMaterial3D = StandardMaterial3D.new()
	sign_mat.albedo_color = Color(1.0, 0.85, 0.15)
	sign_mat.emission_enabled = true
	sign_mat.emission = Color(1.0, 0.80, 0.10)
	sign_mat.emission_energy_multiplier = 1.4
	taxi_body.add_child(_make_box(Vector3(1.10, 0.24, 0.22), Vector3(0.0, 2.22, 1.15), sign_mat))

	# 4 Wheels with Chrome Hubcaps
	wheels.clear()
