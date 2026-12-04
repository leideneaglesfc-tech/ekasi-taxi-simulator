extends Node3D

# --- VEHICLE & WORLD CONSTANTS ---
const MAX_FORWARD_SPEED: float = 26.0
const MAX_REVERSE_SPEED: float = 10.0
const ACCELERATION: float = 14.0
const BRAKE_FORCE: float = 24.0
const FRICTION: float = 7.0
const TURN_SPEED: float = 2.1
const ROAD_LIMIT_X: float = 16.0
const WORLD_HALF_LEN: float = 220.0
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

# --- NODE REFERENCES ---
var taxi_root: Node3D
var taxi_body: Node3D
var wheels: Array[MeshInstance3D] = []
var camera: Camera3D
var pickup_zones: Array[Node3D] = []
var rank_zone: Node3D

# --- HUD REFERENCES ---
var speed_label: Label
var pass_label: Label
var cash_label: Label
var gear_label: Label
var status_label: Label
var hoot_player: AudioStreamPlayer


func _ready() -> void:
	randomize()
	_setup_sky_and_lighting()
	_setup_camera()
	_setup_hoot_audio()
	_build_delft_world()
	_build_quantum_taxi()
	_spawn_pickup_stops()
	_build_hud()


func _setup_sky_and_lighting() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()

	sky_mat.sky_top_color = Color(0.16, 0.45, 0.85)
	sky_mat.sky_horizon_color = Color(0.95, 0.76, 0.54)
	sky_mat.ground_bottom_color = Color(0.62, 0.50, 0.35)
	sky_mat.ground_horizon_color = Color(0.86, 0.70, 0.50)

	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.90, 0.76, 0.60)
	env.fog_density = 0.0028
	env.glow_enabled = true

	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-40.0, 32.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 62.0
	add_child(camera)


func _setup_hoot_audio() -> void:
	hoot_player = AudioStreamPlayer.new()
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.35
	hoot_player.stream = gen
	add_child(hoot_player)


func _build_delft_world() -> void:
	# Crisp Gritty Asphalt Texture
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.25
	var road_tex: NoiseTexture2D = NoiseTexture2D.new()
	road_tex.width = 256
	road_tex.height = 256
	road_tex.seamless = true
	road_tex.noise = noise

	var mat_road: StandardMaterial3D = StandardMaterial3D.new()
	mat_road.albedo_color = Color(0.15, 0.16, 0.18)
	mat_road.albedo_texture = road_tex
	mat_road.roughness = 0.9
	mat_road.uv1_scale = Vector3(8.0, 140.0, 1.0)

	var mat_sand: StandardMaterial3D = StandardMaterial3D.new()
	mat_sand.albedo_color = Color(0.76, 0.64, 0.45)
	mat_sand.roughness = 0.96

	var mat_kerb: StandardMaterial3D = StandardMaterial3D.new()
	mat_kerb.albedo_color = Color(0.62, 0.61, 0.58)
	mat_kerb.roughness = 0.85

	var mat_yellow: StandardMaterial3D = StandardMaterial3D.new()
	mat_yellow.albedo_color = Color(0.96, 0.78, 0.12)

	var mat_white: StandardMaterial3D = StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.95, 0.95, 0.95)

	var total_len: float = WORLD_HALF_LEN * 2.0

	# Main Symphony Way / Delft Avenue Asphalt
	add_child(_make_box(Vector3(16.0, 0.2, total_len), Vector3(0.0, -0.1, 0.0), mat_road))
	# Cape Flats Sandy Ground
	add_child(_make_box(Vector3(260.0, 0.18, total_len + 80.0), Vector3(0.0, -0.12, 0.0), mat_sand))

	# Raised Sidewalks
	for side: int in [-1, 1]:
		var sx: float = float(side) * 9.5
		add_child(_make_box(Vector3(3.0, 0.28, total_len), Vector3(sx, 0.04, 0.0), mat_kerb))

	# Road Markings (Center Dashed Yellow + Edge Solid White)
	add_child(_make_box(Vector3(0.18, 0.02, total_len), Vector3(-7.4, 0.01, 0.0), mat_white))
	add_child(_make_box(Vector3(0.18, 0.02, total_len), Vector3(7.4, 0.01, 0.0), mat_white))

	var z_cursor: float = -WORLD_HALF_LEN + 6.0
	while z_cursor < WORLD_HALF_LEN - 6.0:
		add_child(_make_box(Vector3(0.22, 0.02, 4.2), Vector3(0.0, 0.01, z_cursor), mat_yellow))
		z_cursor += 10.0

	# Table Mountain Silhouette on Horizon
	var mat_mtn: StandardMaterial3D = StandardMaterial3D.new()
	mat_mtn.albedo_color = Color(0.32, 0.38, 0.52)
	mat_mtn.roughness = 0.95
	add_child(_make_box(Vector3(190.0, 48.0, 26.0), Vector3(-15.0, 22.0, -WORLD_HALF_LEN - 55.0), mat_mtn))
	var lions_head: MeshInstance3D = _make_box(Vector3(42.0, 34.0, 24.0), Vector3(-125.0, 15.0, -WORLD_HALF_LEN - 50.0), mat_mtn)
	lions_head.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	add_child(lions_head)

	# Clean Painted Township Houses, Shacks & Spaza Shops
	var wall_colors: Array[Color] = [
		Color(0.92, 0.86, 0.74),
		Color(0.22, 0.52, 0.78),
		Color(0.88, 0.68, 0.22),
		Color(0.24, 0.60, 0.40),
		Color(0.84, 0.44, 0.32)
	]
	var mat_roof: StandardMaterial3D = StandardMaterial3D.new()
	mat_roof.albedo_color = Color(0.58, 0.62, 0.66)
	mat_roof.metallic = 0.55
	mat_roof.roughness = 0.45

	var mat_spaza_sign: StandardMaterial3D = StandardMaterial3D.new()
	mat_spaza_sign.albedo_color = Color(0.08, 0.45, 0.20)

	var mat_win: StandardMaterial3D = StandardMaterial3D.new()
	mat_win.albedo_color = Color(0.14, 0.20, 0.28)

	var mat_pole: StandardMaterial3D = StandardMaterial3D.new()
	mat_pole.albedo_color = Color(0.45, 0.48, 0.52)
	mat_pole.metallic = 0.6

	var bz: float = -WORLD_HALF_LEN + 18.0
	var idx: int = 0
	while bz < WORLD_HALF_LEN - 18.0:
		for side: int in [-1, 1]:
			var s: float = float(side)
			var w: float = randf_range(6.0, 8.5)
			var h: float = randf_range(3.2, 4.8)
			var d: float = randf_range(7.0, 10.0)
			var bx: float = s * (12.0 + w * 0.5 + randf_range(0.0, 2.0))

			var w_mat: StandardMaterial3D = StandardMaterial3D.new()
			w_mat.albedo_color = wall_colors[(idx + (1 if side > 0 else 0)) % wall_colors.size()]
			w_mat.roughness = 0.82

			add_child(_make_box(Vector3(w, h, d), Vector3(bx, h * 0.5, bz), w_mat))
			var roof: MeshInstance3D = _make_box(Vector3(w + 0.7, 0.18, d + 0.7), Vector3(bx, h + 0.09, bz), mat_roof)
			roof.rotation_degrees = Vector3(0.0, 0.0, s * -4.0)
			add_child(roof)

			# Windows & Spaza Shop Fronts
			var face_x: float = bx - s * (w * 0.5 + 0.03)
			add_child(_make_box(Vector3(0.08, 0.95, 1.2), Vector3(face_x, 1.8, bz - 1.8), mat_win))
			add_child(_make_box(Vector3(0.08, 0.95, 1.2), Vector3(face_x, 1.8, bz + 1.8), mat_win))

			if idx % 2 == 0:
				add_child(_make_box(Vector3(0.14, 0.65, 3.6), Vector3(face_x, 2.65, bz), mat_spaza_sign))

			# Streetlamp
			add_child(_make_box(Vector3(0.18, 6.2, 0.18), Vector3(s * 8.4, 3.1, bz + 6.0), mat_pole))
		bz += 22.0
		idx += 1

	# Delft Taxi Rank Terminal at North End
	rank_zone = Node3D.new()
	rank_zone.position = Vector3(0.0, 0.0, -WORLD_HALF_LEN + 18.0)
	var rank_pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	rank_pad_mat.albedo_color = Color(0.18, 0.78, 0.35)
	rank_pad_mat.emission_enabled = true
	rank_pad_mat.emission = Color(0.10, 0.55, 0.22)
	rank_zone.add_child(_make_box(Vector3(13.0, 0.06, 12.0), Vector3(0.0, 0.03, 0.0), rank_pad_mat))
	rank_zone.add_child(_make_box(Vector3(14.0, 0.25, 10.0), Vector3(0.0, 4.5, 0.0), mat_roof))
	add_child(rank_zone)

