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
func _build_quantum_taxi() -> void:
	taxi_root = Node3D.new()
	taxi_root.position = Vector3(2.8, 0.0, 160.0)
	add_child(taxi_root)

	taxi_body = Node3D.new()
	taxi_root.add_child(taxi_body)

	var white_paint: StandardMaterial3D = StandardMaterial3D.new()
	white_paint.albedo_color = Color(0.96, 0.96, 0.98)
	white_paint.metallic = 0.25
	white_paint.roughness = 0.2

	var gold_stripe: StandardMaterial3D = StandardMaterial3D.new()
	gold_stripe.albedo_color = Color(0.98, 0.78, 0.12)

	var sa_green: StandardMaterial3D = StandardMaterial3D.new()
	sa_green.albedo_color = Color(0.0, 0.48, 0.24)

	var sa_red: StandardMaterial3D = StandardMaterial3D.new()
	sa_red.albedo_color = Color(0.86, 0.14, 0.14)

	var sa_blue: StandardMaterial3D = StandardMaterial3D.new()
	sa_blue.albedo_color = Color(0.08, 0.22, 0.65)

	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.12, 0.18)
	glass_mat.metallic = 0.85
	glass_mat.roughness = 0.1

	var chrome_mat: StandardMaterial3D = StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.82, 0.85, 0.88)
	chrome_mat.metallic = 0.9
	chrome_mat.roughness = 0.18

	var black_trim: StandardMaterial3D = StandardMaterial3D.new()
	black_trim.albedo_color = Color(0.10, 0.10, 0.12)
	black_trim.roughness = 0.75

	# Toyota Quantum Lower & Upper Cabin
	taxi_body.add_child(_make_box(Vector3(2.15, 0.95, 4.8), Vector3(0.0, 0.82, 0.0), white_paint))
	taxi_body.add_child(_make_box(Vector3(2.04, 0.84, 3.9), Vector3(0.0, 1.70, -0.25), white_paint))
	var nose: MeshInstance3D = _make_box(Vector3(2.05, 0.76, 0.95), Vector3(0.0, 1.46, 1.90), white_paint)
	nose.rotation_degrees = Vector3(24.0, 0.0, 0.0)
	taxi_body.add_child(nose)

	# Gold Trim & South African Flag Side Stripes
	taxi_body.add_child(_make_box(Vector3(2.18, 0.10, 4.82), Vector3(0.0, 0.68, 0.0), gold_stripe))
	taxi_body.add_child(_make_box(Vector3(2.19, 0.10, 2.60), Vector3(0.0, 1.05, -0.20), sa_red))
	taxi_body.add_child(_make_box(Vector3(2.20, 0.08, 2.60), Vector3(0.0, 0.95, -0.20), sa_green))
	taxi_body.add_child(_make_box(Vector3(2.19, 0.10, 2.60), Vector3(0.0, 0.85, -0.20), sa_blue))

	# Tinted Windows
	taxi_body.add_child(_make_box(Vector3(1.88, 0.62, 0.12), Vector3(0.0, 1.58, 2.06), glass_mat))
	taxi_body.add_child(_make_box(Vector3(2.08, 0.56, 3.40), Vector3(0.0, 1.68, -0.25), glass_mat))
	taxi_body.add_child(_make_box(Vector3(1.84, 0.56, 0.10), Vector3(0.0, 1.68, -2.22), glass_mat))

	# Chrome Bullbar & Roof Rack
	taxi_body.add_child(_make_box(Vector3(2.22, 0.30, 0.30), Vector3(0.0, 0.50, 2.44), black_trim))
	taxi_body.add_child(_make_box(Vector3(1.45, 0.45, 0.16), Vector3(0.0, 0.82, 2.54), chrome_mat))
	taxi_body.add_child(_make_box(Vector3(1.75, 0.10, 2.60), Vector3(0.0, 2.16, -0.35), chrome_mat))

	# Glowing Headlights & Taillights
	var head_mat: StandardMaterial3D = StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.98, 0.85)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.75)
	head_mat.emission_energy_multiplier = 2.6

	var tail_mat: StandardMaterial3D = StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.12, 0.10)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.10, 0.08)
	tail_mat.emission_energy_multiplier = 2.2

	taxi_body.add_child(_make_box(Vector3(0.42, 0.22, 0.10), Vector3(-0.75, 0.88, 2.42), head_mat))
	taxi_body.add_child(_make_box(Vector3(0.42, 0.22, 0.10), Vector3(0.75, 0.88, 2.42), head_mat))
	taxi_body.add_child(_make_box(Vector3(0.38, 0.24, 0.10), Vector3(-0.82, 0.88, -2.42), tail_mat))
	taxi_body.add_child(_make_box(Vector3(0.38, 0.24, 0.10), Vector3(0.82, 0.88, -2.42), tail_mat))

	# 4 Spinning Wheels
	wheels.clear()
	var w_positions: Array[Vector3] = [
		Vector3(-1.05, 0.42, 1.50),
		Vector3(1.05, 0.42, 1.50),
		Vector3(-1.05, 0.42, -1.50),
		Vector3(1.05, 0.42, -1.50)
	]
	for pos: Vector3 in w_positions:
		var w_mesh: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 0.28
		w_mesh.mesh = cyl
		w_mesh.material_override = black_trim
		w_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		w_mesh.position = pos

		var hub: MeshInstance3D = MeshInstance3D.new()
		var hub_cyl: CylinderMesh = CylinderMesh.new()
		hub_cyl.top_radius = 0.24
		hub_cyl.bottom_radius = 0.24
		hub_cyl.height = 0.30
		hub.mesh = hub_cyl
		hub.material_override = chrome_mat
		w_mesh.add_child(hub)

		taxi_root.add_child(w_mesh)
		wheels.append(w_mesh)


func _spawn_pickup_stops() -> void:
	var pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.98, 0.80, 0.12)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.75, 0.55, 0.05)

	var skin_mat: StandardMaterial3D = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.32, 0.20, 0.14)

	var stop_z: float = 125.0
	while stop_z > -165.0:
		var side_x: float = 6.2 if int(absf(stop_z)) % 2 == 0 else -6.2
		var zone: Node3D = Node3D.new()
		zone.position = Vector3(side_x, 0.0, stop_z)
		zone.set_meta("active", true)
		zone.set_meta("respawn", 0.0)

		zone.add_child(_make_box(Vector3(3.2, 0.06, 5.5), Vector3(0.0, 0.03, 0.0), pad_mat))

		# Commuter Figure
		var shirt: StandardMaterial3D = StandardMaterial3D.new()
		shirt.albedo_color = Color(randf_range(0.2, 0.95), randf_range(0.2, 0.95), randf_range(0.2, 0.95))
		var person: Node3D = Node3D.new()
		person.name = "Commuter"
		person.position = Vector3(1.2 if side_x > 0.0 else -1.2, 0.0, 0.0)
		person.add_child(_make_box(Vector3(0.55, 1.05, 0.35), Vector3(0.0, 0.85, 0.0), shirt))
		person.add_child(_make_box(Vector3(0.36, 0.36, 0.36), Vector3(0.0, 1.62, 0.0), skin_mat))
		zone.add_child(person)

		add_child(zone)
		pickup_zones.append(zone)
		stop_z -= 48.0


func _build_hud() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	add_child(hud)

	# Top-Left Stats
	var tl_box: VBoxContainer = VBoxContainer.new()
	tl_box.position = Vector2(20.0, 18.0)
	hud.add_child(tl_box)

	speed_label = _make_label("SPEED: 000 KM/H", 22, Color(1.0, 1.0, 1.0))
	pass_label = _make_label("PASSENGERS: 00 / 15", 22, Color(1.0, 0.85, 0.25))
	cash_label = _make_label("RANDS: R0", 22, Color(0.25, 0.95, 0.45))
	tl_box.add_child(speed_label)
	tl_box.add_child(pass_label)
	tl_box.add_child(cash_label)

	# Center Status Banner
	status_label = _make_label("DRIVE TO YELLOW STOPS FOR PASSENGERS • GREEN RANK TO DROP OFF!", 20, Color(1.0, 0.96, 0.80))
	status_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status_label.offset_top = 18.0
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(status_label)

	# Top-Right Camera & Gear Buttons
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

	# Bottom-Left Steering + Hoot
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

	# Bottom-Right Pedals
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


func _process(delta: float) -> void:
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

	for w: MeshInstance3D in wheels:
		w.rotate_x(current_speed * delta * 2.2)
	taxi_body.rotation_degrees.z = lerpf(taxi_body.rotation_degrees.z, -steer * 4.5, delta * 8.0)

	if camera_mode == 0:
		var target_cam: Vector3 = taxi_root.global_position - forward_dir * 8.5 + Vector3(0.0, 4.4, 0.0)
		camera.global_position = camera.global_position.lerp(target_cam, delta * 8.0)
		camera.look_at(taxi_root.global_position + forward_dir * 6.0 + Vector3(0.0, 1.4, 0.0))
	elif camera_mode == 1:
		var side_vec: Vector3 = taxi_root.global_transform.basis.x * 9.5 + Vector3(0.0, 3.0, 0.0)
		camera.global_position = camera.global_position.lerp(taxi_root.global_position + side_vec, delta * 8.0)
		camera.look_at(taxi_root.global_position + Vector3(0.0, 1.3, 0.0))
	else:
		camera.global_position = taxi_root.global_position + forward_dir * 1.3 + Vector3(0.0, 1.95, 0.0)
		camera.look_at(taxi_root.global_position + forward_dir * 18.0 + Vector3(0.0, 1.5, 0.0))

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

	if taxi_root.global_position.distance_to(rank_zone.global_position) < 8.5 and absf(current_speed) < 5.0 and passengers > 0:
		var bonus: int = passengers * 20
		cash += bonus
		status_label.text = "RANK DROP-OFF COMPLETE! +R%d BONUS!" % bonus
		status_timer = 4.0
		passengers = 0

	speed_label.text = "SPEED: %03d KM/H" % int(absf(current_speed) * 3.6)
	pass_label.text = "PASSENGERS: %02d / %d" % [passengers, MAX_PASSENGERS]
	cash_label.text = "RANDS: R%d" % cash
	gear_label.text = "GEAR: %s" % ("R" if gear_reverse else "D")

