extends Node3D

# First prototype: a simple Quantum-inspired minibus, a test road,
# a follow camera, and touch-friendly driving controls.
# Licensed Toyota vehicle models and detailed Cape Town assets can be
# added later when suitable assets are available.

var taxi: CharacterBody3D
var camera: Camera3D
var speed := 0.0
var steering := 0.0
var throttle := 0.0
var brake := 0.0
var steering_input := 0.0
var touch_throttle := 0.0
var touch_brake := 0.0
var touch_steering := 0.0
var speed_label: Label
var gear_label: Label
var selected_gear := "D"
var camera_mode := 0
var taxi_stop_nearby := false
var passengers_onboard := 0
var passenger_label: Label
var boarding_in_progress := false
var passenger_door: MeshInstance3D
var passenger_door_glass: MeshInstance3D
var waiting_passengers: Array[Node3D] = []

const MAX_SPEED := 32.0
const ACCELERATION := 13.0
const BRAKING := 24.0
const FRICTION := 5.0
const TURN_RATE := 1.25

func _ready() -> void:
    _build_world()
    _build_taxi_stop()
    _build_taxi()
    _build_camera()
    _build_hud()

func _physics_process(delta: float) -> void:
    if taxi == null:
        return

    var forward_input := Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
    var steer_input := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
    throttle = maxf(touch_throttle, forward_input if forward_input > 0.0 else 0.0)
    brake = maxf(touch_brake, -forward_input if forward_input < 0.0 else 0.0)
    steering_input = touch_steering if touch_steering != 0.0 else steer_input

    if throttle > 0.0:
        speed = move_toward(speed, MAX_SPEED, ACCELERATION * throttle * delta)
    elif brake > 0.0:
        speed = move_toward(speed, 0.0, BRAKING * brake * delta)
    else:
        speed = move_toward(speed, 0.0, FRICTION * delta)

    if absf(speed) > 0.15:
        taxi.rotate_y(-steering_input * TURN_RATE * delta * clampf(absf(speed) / 8.0, 0.25, 1.0))

    var direction := -taxi.global_transform.basis.z
    var gear_direction := -1.0 if selected_gear == "R" else 1.0
    taxi.velocity = direction * speed * gear_direction
    taxi.move_and_slide()

    if speed_label:
        speed_label.text = "SPEED  %03d km/h" % int(absf(speed) * 3.6)
    if gear_label:
        gear_label.text = "GEAR  " + selected_gear

    _update_camera(delta)
    if passenger_label:
        passenger_label.text = "PASSENGERS  %02d / 12" % passengers_onboard
    if taxi_stop_nearby and absf(speed) < 0.15 and throttle < 0.05 and passengers_onboard == 0 and not boarding_in_progress and not waiting_passengers.is_empty():
        _start_passenger_boarding()

func _build_world() -> void:
    var environment := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = ProceduralSkyMaterial.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.72, 0.78, 0.86)
    env.ambient_light_energy = 0.7
    environment.environment = env
    add_child(environment)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -30.0, 0.0)
    sun.light_energy = 1.2
    add_child(sun)

    _add_box("Ground", Vector3(0, -0.3, 0), Vector3(100, 0.5, 180), Color(0.28, 0.38, 0.25), true)
    _add_box("Road", Vector3(0, 0.0, 0), Vector3(12, 0.12, 180), Color(0.12, 0.13, 0.14), true)
    # Raised pavements and kerbs on both sides of the road.
    for side in [-1, 1]:
        _add_box("Pavement", Vector3(float(side) * 7.25, 0.12, 0), Vector3(2.2, 0.24, 180), Color(0.48, 0.47, 0.43), true)
        _add_box("Kerb", Vector3(float(side) * 6.12, 0.13, 0), Vector3(0.22, 0.28, 180), Color(0.72, 0.70, 0.64), true)

    for z in range(-80, 90, 12):
        _add_box("Road marking", Vector3(0, 0.08, z), Vector3(0.18, 0.03, 5.0), Color(0.92, 0.88, 0.68), false)

    for side in [-1, 1]:
        for i in range(7):
            var z_pos := -65.0 + float(i) * 21.0
            var width := 7.0 + float((i * 3) % 4)
            var height := 5.0 + float((i * 7) % 8)
            var colour := Color(0.62, 0.48, 0.35) if i % 2 == 0 else Color(0.48, 0.55, 0.61)
            _add_box("Street building", Vector3(float(side) * 15.0, height * 0.5, z_pos), Vector3(width, height, 10.0), colour, true)
            _add_building_front(side, z_pos, width, height, i)

    _build_street_scenery()

func _build_street_scenery() -> void:
    # Streetlights, utility poles, overhead cables, trees and small shop signs.
    for side in [-1, 1]:
        for i in range(6):
            var z_pos := -55.0 + float(i) * 22.0
            var x_pos := float(side) * 9.1
            var pole := _make_mesh_cylinder(0.10, 6.2, Color(0.22, 0.23, 0.23))
            pole.position = Vector3(x_pos, 3.1, z_pos)
            add_child(pole)
            var arm := _make_mesh_box(Vector3(1.35, 0.10, 0.10), Color(0.22, 0.23, 0.23))
            arm.position = Vector3(x_pos - float(side) * 0.55, 6.0, z_pos)
            add_child(arm)
            var lamp := _make_mesh_box(Vector3(0.35, 0.12, 0.55), Color(0.88, 0.82, 0.58))
            lamp.position = Vector3(x_pos - float(side) * 1.12, 5.92, z_pos)
            add_child(lamp)

        for i in range(5):
            var tree_z := -46.0 + float(i) * 25.0
            var tree_x := float(side) * 11.0
            var trunk := _make_mesh_cylinder(0.18, 2.2, Color(0.30, 0.19, 0.11))
            trunk.position = Vector3(tree_x, 1.1, tree_z)
            add_child(trunk)
            var crown := MeshInstance3D.new()
            var crown_mesh := SphereMesh.new()
            crown_mesh.radius = 1.35
            crown_mesh.height = 2.5
            crown.mesh = crown_mesh
            crown.position = Vector3(tree_x, 2.65, tree_z)
            var leaf_material := StandardMaterial3D.new()
            leaf_material.albedo_color = Color(0.16, 0.34, 0.16)
            leaf_material.roughness = 1.0
            crown.material_override = leaf_material
            add_child(crown)

        # Low boundary walls and fence posts along selected residential plots.
        for i in range(4):
            var fence_z := -35.0 + float(i) * 38.0
            _add_box("Boundary wall", Vector3(float(side) * 10.0, 0.62, fence_z), Vector3(0.22, 1.24, 7.0), Color(0.55, 0.52, 0.45), false)
            for post_offset in [-3.2, 0.0, 3.2]:
                var fence_post := _make_mesh_box(Vector3(0.16, 1.7, 0.16), Color(0.27, 0.29, 0.28))
                fence_post.position = Vector3(float(side) * 9.82, 1.05, fence_z + post_offset)
                add_child(fence_post)

    # A few clearly marked corner shops facing the road.
    for side in [-1, 1]:
        for shop_index in [1, 4]:
            var shop_z := -65.0 + float(shop_index) * 21.0
            var shop_x := float(side) * 10.2
            var sign_board := _make_mesh_box(Vector3(0.16, 0.72, 3.8), Color(0.08, 0.28, 0.20))
            sign_board.position = Vector3(shop_x, 3.25, shop_z)
            add_child(sign_board)
            var sign_text := Label3D.new()
            sign_text.text = "SPAZA SHOP"
            sign_text.font_size = 48
            sign_text.pixel_size = 0.012
            sign_text.modulate = Color(1.0, 0.91, 0.62)
            sign_text.position = Vector3(shop_x - float(side) * 0.11, 3.25, shop_z)
            sign_text.rotation.y = deg_to_rad(-90.0 if side > 0 else 90.0)
            add_child(sign_text)

func _add_building_front(side: int, z_pos: float, width: float, height: float, building_index: int) -> void:
    # Windows and a doorway face the street so the buildings read as homes and shops.
    var front_x := float(side) * (15.0 - width * 0.5) - float(side) * 0.09
    var window_colour := Color(0.055, 0.095, 0.12)
    var frame_colour := Color(0.82, 0.78, 0.66)
    var window_y := minf(2.35, height - 1.25)
    for window_z in [-2.7, 2.7]:
        _add_box("Window frame", Vector3(front_x, window_y, z_pos + window_z), Vector3(0.12, 1.25, 1.35), frame_colour, false)
        _add_box("Window glass", Vector3(front_x - float(side) * 0.075, window_y, z_pos + window_z), Vector3(0.035, 1.02, 1.08), window_colour, false)
        _add_box("Window divider", Vector3(front_x - float(side) * 0.10, window_y, z_pos + window_z), Vector3(0.045, 1.02, 0.07), frame_colour, false)
    var door_colour := Color(0.28, 0.17, 0.11) if building_index % 2 == 0 else Color(0.12, 0.25, 0.34)
    _add_box("House entrance", Vector3(front_x, 1.0, z_pos), Vector3(0.14, 2.0, 1.0), door_colour, false)
    _add_box("Door handle", Vector3(front_x - float(side) * 0.09, 1.0, z_pos + 0.32), Vector3(0.04, 0.12, 0.06), Color(0.82, 0.68, 0.30), false)
    _add_box("Roof edge", Vector3(float(side) * 15.0, height + 0.12, z_pos), Vector3(width + 0.35, 0.24, 10.3), Color(0.24, 0.23, 0.22), false)

func _make_surface_material(base_colour: Color, surface_type: String) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = base_colour
    material.roughness = 0.92
    var noise := FastNoiseLite.new()
    var texture := NoiseTexture2D.new()
    texture.width = 256
    texture.height = 256
    texture.seamless = true
    if surface_type == "Road":
        noise.frequency = 0.045
        texture.noise = noise
        material.albedo_texture = texture
        material.uv1_scale = Vector3(3.0, 3.0, 3.0)
    elif surface_type == "Ground":
        noise.frequency = 0.025
        texture.noise = noise
        material.albedo_texture = texture
        material.uv1_scale = Vector3(5.0, 5.0, 5.0)
    elif surface_type == "Street building":
        noise.frequency = 0.018
        texture.noise = noise
        material.albedo_texture = texture
        material.uv1_scale = Vector3(2.0, 2.0, 2.0)
    elif surface_type == "Pavement":
        noise.frequency = 0.035
        texture.noise = noise
        material.albedo_texture = texture
        material.uv1_scale = Vector3(2.0, 2.0, 2.0)
    return material

func _build_taxi_stop() -> void:
    # A simple roadside pickup point with a visible taxi-rank sign.
    _add_box("Taxi stop post", Vector3(7.0, 1.35, 0.0), Vector3(0.16, 2.7, 0.16), Color(0.22, 0.23, 0.24), false)
    _add_box("Taxi stop sign", Vector3(7.0, 2.55, 0.0), Vector3(0.18, 0.85, 1.65), Color(0.95, 0.72, 0.08), false)

    var stop_area := Area3D.new()
    stop_area.name = "TaxiPickupArea"
    stop_area.position = Vector3(0.0, 1.0, 0.0)
    var stop_shape := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 6.0
    stop_shape.shape = sphere
    stop_area.add_child(stop_shape)
    add_child(stop_area)
    stop_area.body_entered.connect(_on_taxi_stop_entered)
    stop_area.body_exited.connect(_on_taxi_stop_exited)

    # Passengers are visible at the rank from the beginning, waiting before the taxi arrives.
    for i in range(4):
        var waiting_person := _make_passenger(i)
        waiting_person.name = "WaitingPassenger_%02d" % (i + 1)
        waiting_person.position = Vector3(8.15, 0.24, -2.1 + float(i) * 1.25)
        add_child(waiting_person)
        waiting_passengers.append(waiting_person)

func _on_taxi_stop_entered(body: Node3D) -> void:
    if body == taxi:
        taxi_stop_nearby = true

func _on_taxi_stop_exited(body: Node3D) -> void:
    if body == taxi:
        taxi_stop_nearby = false

func _start_passenger_boarding() -> void:
    boarding_in_progress = true
    await _board_passengers()
    passengers_onboard = 4
    boarding_in_progress = false

func _board_passengers() -> void:
    if passenger_door:
        var open_tween := create_tween()
        open_tween.tween_property(passenger_door, "position:z", 1.55, 0.65)
        if passenger_door_glass:
            open_tween.parallel().tween_property(passenger_door_glass, "position:z", 1.55, 0.65)
        await open_tween.finished

    # Move the actual people who have been waiting at the stop into the taxi.
    for i in range(waiting_passengers.size()):
        var passenger: Node3D = waiting_passengers[i]
        var seat_position := Vector3(-0.48 + float(i) * 0.32, 0.12, 1.02)
        var doorway_position := taxi.to_global(Vector3(1.48, 0.12, 0.45))
        var boarding_tween := create_tween()
        boarding_tween.tween_property(passenger, "global_position", doorway_position, 1.15)
        boarding_tween.tween_property(passenger, "global_position", taxi.to_global(seat_position), 0.85)
        await boarding_tween.finished
        passenger.reparent(taxi, true)
        passenger.position = seat_position
    waiting_passengers.clear()

    if passenger_door:
        var close_tween := create_tween()
        close_tween.tween_property(passenger_door, "position:z", 0.45, 0.65)
        if passenger_door_glass:
            close_tween.parallel().tween_property(passenger_door_glass, "position:z", 0.45, 0.65)
        await close_tween.finished

func _make_passenger(index: int) -> Node3D:
    var person := Node3D.new()
    person.name = "Passenger_%02d" % (index + 1)
    var clothes := [Color(0.12, 0.28, 0.68), Color(0.62, 0.16, 0.12), Color(0.12, 0.42, 0.25), Color(0.42, 0.24, 0.58)]
    var body_material := StandardMaterial3D.new()
    body_material.albedo_color = clothes[index % clothes.size()]
    var skin_material := StandardMaterial3D.new()
    skin_material.albedo_color = Color(0.48, 0.30, 0.20)

    var torso := MeshInstance3D.new()
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.19
    torso_mesh.height = 0.72
    torso.mesh = torso_mesh
    torso.position.y = 0.98
    torso.material_override = body_material
    person.add_child(torso)

    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.16
    head_mesh.height = 0.32
    head.mesh = head_mesh
    head.position.y = 1.45
    head.material_override = skin_material
    person.add_child(head)

    for leg_x in [-0.10, 0.10]:
        var leg := MeshInstance3D.new()
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.075
        leg_mesh.height = 0.48
        leg.mesh = leg_mesh
        leg.position = Vector3(float(leg_x), 0.40, 0.0)
        var leg_material := StandardMaterial3D.new()
        leg_material.albedo_color = Color(0.10, 0.11, 0.14)
        leg.material_override = leg_material
        person.add_child(leg)

    for arm_x in [-0.25, 0.25]:
        var arm := MeshInstance3D.new()
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.065
        arm_mesh.height = 0.48
        arm.mesh = arm_mesh
        arm.position = Vector3(float(arm_x), 0.96, 0.0)
        arm.rotation.z = deg_to_rad(-18.0 if arm_x < 0.0 else 18.0)
        arm.material_override = skin_material
        person.add_child(arm)
    return person

func _build_taxi() -> void:
    taxi = CharacterBody3D.new()
    taxi.name = "QuantumInspiredTaxi"
    add_child(taxi)

    var taxi_collision := CollisionShape3D.new()
    var taxi_shape := BoxShape3D.new()
    taxi_shape.size = Vector3(2.2, 2.8, 4.6)
    taxi_collision.shape = taxi_shape
    taxi_collision.position.y = 1.35
    taxi.add_child(taxi_collision)

    # Main body shell: floor and lower panels leave the cabin visible.
    var floor_panel := _make_mesh_box(Vector3(2.12, 0.18, 4.48), Color(0.91, 0.91, 0.86))
    floor_panel.position.y = 0.78
    taxi.add_child(floor_panel)

    var lower_left := _make_mesh_box(Vector3(0.16, 0.78, 4.45), Color(0.91, 0.91, 0.86))
    lower_left.position = Vector3(-1.02, 1.12, 0.0)
    taxi.add_child(lower_left)
    var lower_right_front := _make_mesh_box(Vector3(0.16, 0.78, 2.45), Color(0.91, 0.91, 0.86))
    lower_right_front.position = Vector3(1.02, 1.12, -1.0)
    taxi.add_child(lower_right_front)
    var lower_right_rear := _make_mesh_box(Vector3(0.16, 0.78, 1.35), Color(0.91, 0.91, 0.86))
    lower_right_rear.position = Vector3(1.02, 1.12, 1.55)
    taxi.add_child(lower_right_rear)

    var bonnet := _make_mesh_box(Vector3(1.98, 0.42, 0.82), Color(0.91, 0.91, 0.86))
    bonnet.position = Vector3(0, 1.28, -1.82)
    taxi.add_child(bonnet)
    var rear_panel := _make_mesh_box(Vector3(1.98, 0.42, 0.55), Color(0.91, 0.91, 0.86))
    rear_panel.position = Vector3(0, 1.28, 1.94)
    taxi.add_child(rear_panel)

    # Roof and slim pillars frame open window areas so seats can be seen.
    var roof := _make_mesh_box(Vector3(2.02, 0.16, 3.22), Color(0.94, 0.94, 0.90))
    roof.position = Vector3(0, 3.02, 0.12)
    taxi.add_child(roof)

    for side in [-1, 1]:
        for z_pos in [-1.40, -0.48, 0.48, 1.48]:
            var pillar := _make_mesh_box(Vector3(0.10, 1.18, 0.12), Color(0.91, 0.91, 0.86))
            pillar.position = Vector3(float(side) * 0.98, 2.34, z_pos)
            taxi.add_child(pillar)

    var front_pillar_left := _make_mesh_box(Vector3(0.12, 1.12, 0.12), Color(0.91, 0.91, 0.86))
    front_pillar_left.position = Vector3(-0.92, 2.34, -1.48)
    taxi.add_child(front_pillar_left)
    var front_pillar_right := _make_mesh_box(Vector3(0.12, 1.12, 0.12), Color(0.91, 0.91, 0.86))
    front_pillar_right.position = Vector3(0.92, 2.34, -1.48)
    taxi.add_child(front_pillar_right)

    # Dark front and rear windscreens.
    var glass_colour := Color(0.075, 0.16, 0.21)
    var front_glass := _make_mesh_box(Vector3(1.72, 0.78, 0.07), glass_colour)
    front_glass.position = Vector3(0, 2.02, -1.48)
    front_glass.rotation.x = deg_to_rad(-8.0)
    taxi.add_child(front_glass)

    var rear_glass := _make_mesh_box(Vector3(1.72, 0.72, 0.07), glass_colour)
    rear_glass.position = Vector3(0, 2.02, 1.72)
    taxi.add_child(rear_glass)

    # Three passenger windows on each side, with visible door pillars.
    for side in [-1, 1]:
        for z_pos in [-0.92, 0.0, 0.92]:
            var side_window := _make_mesh_box(Vector3(0.055, 0.68, 0.78), glass_colour)
            side_window.position = Vector3(float(side) * 1.015, 2.36, z_pos)
            taxi.add_child(side_window)

        # Door handles and lower side trim.
        for z_pos in [-0.45, 0.72]:
            var handle := _make_mesh_box(Vector3(0.045, 0.07, 0.24), Color(0.16, 0.17, 0.18))
            handle.position = Vector3(float(side) * 1.12, 1.48, z_pos)
            taxi.add_child(handle)

        var side_trim := _make_mesh_box(Vector3(0.045, 0.10, 3.75), Color(0.72, 0.73, 0.70))
        side_trim.position = Vector3(float(side) * 1.115, 0.78, 0.0)
        taxi.add_child(side_trim)

        # Long yellow reflective taxi stripe along each side.
        var reflective_strip := _make_mesh_box(Vector3(0.055, 0.075, 3.72), Color(1.0, 0.78, 0.02))
        reflective_strip.position = Vector3(float(side) * 1.13, 1.02, 0.0)
        taxi.add_child(reflective_strip)

        # South African flag graphic displayed lengthwise on both sides.
        var flag_mesh := QuadMesh.new()
        flag_mesh.size = Vector2(1.52, 0.48)
        var flag_panel := MeshInstance3D.new()
        flag_panel.mesh = flag_mesh
        var flag_material := StandardMaterial3D.new()
        flag_material.albedo_texture = _make_sa_flag_texture()
        flag_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        flag_material.cull_mode = BaseMaterial3D.CULL_DISABLED
        flag_panel.material_override = flag_material
        flag_panel.position = Vector3(float(side) * 1.145, 1.88, 0.0)
        flag_panel.rotation.y = deg_to_rad(90.0 if side > 0 else -90.0)
        taxi.add_child(flag_panel)

        # Four rubber tyres with simple metallic hubs.
        for z_pos in [-1.48, 1.48]:
            var wheel := _make_mesh_cylinder(0.43, 0.30, Color(0.035, 0.035, 0.04))
            wheel.position = Vector3(float(side) * 1.12, 0.52, z_pos)
            wheel.rotation.z = deg_to_rad(90.0)
            taxi.add_child(wheel)

            var hub := _make_mesh_cylinder(0.20, 0.315, Color(0.58, 0.60, 0.62))
            hub.position = Vector3(float(side) * 1.13, 0.52, z_pos)
            hub.rotation.z = deg_to_rad(90.0)
            taxi.add_child(hub)

    # Front grille, bumper, headlights and rear lights.
    var grille := _make_mesh_box(Vector3(0.82, 0.28, 0.06), Color(0.12, 0.13, 0.14))
    grille.position = Vector3(0, 0.98, -2.33)
    taxi.add_child(grille)

    var front_bumper := _make_mesh_box(Vector3(2.18, 0.20, 0.16), Color(0.20, 0.21, 0.22))
    front_bumper.position = Vector3(0, 0.48, -2.34)
    taxi.add_child(front_bumper)

    for side in [-1, 1]:
        var headlight := _make_mesh_box(Vector3(0.38, 0.28, 0.08), Color(1.0, 0.91, 0.66))
        headlight.position = Vector3(float(side) * 0.78, 1.12, -2.34)
        taxi.add_child(headlight)

        var tail_light := _make_mesh_box(Vector3(0.30, 0.42, 0.08), Color(0.75, 0.035, 0.025))
        tail_light.position = Vector3(float(side) * 0.82, 1.12, 2.34)
        taxi.add_child(tail_light)

    var rear_bumper := _make_mesh_box(Vector3(2.18, 0.18, 0.16), Color(0.20, 0.21, 0.22))
    rear_bumper.position = Vector3(0, 0.48, 2.34)
    taxi.add_child(rear_bumper)

    # Basic visible cabin interior: dashboard, seats and steering wheel.
    var dashboard := _make_mesh_box(Vector3(1.72, 0.22, 0.48), Color(0.12, 0.14, 0.15))
    dashboard.position = Vector3(0, 1.55, -1.42)
    taxi.add_child(dashboard)

    var instrument_panel := _make_mesh_box(Vector3(0.62, 0.12, 0.08), Color(0.035, 0.045, 0.05))
    instrument_panel.position = Vector3(0, 1.70, -1.55)
    taxi.add_child(instrument_panel)

    var steering_column := _make_mesh_box(Vector3(0.10, 0.10, 0.42), Color(0.10, 0.10, 0.10))
    steering_column.position = Vector3(-0.48, 1.78, -1.05)
    steering_column.rotation.x = deg_to_rad(-18.0)
    taxi.add_child(steering_column)

    var steering_wheel := _make_mesh_cylinder(0.25, 0.055, Color(0.055, 0.06, 0.065))
    steering_wheel.position = Vector3(-0.48, 1.88, -0.88)
    steering_wheel.rotation.x = deg_to_rad(90.0)
    taxi.add_child(steering_wheel)

    # Two front seats and a simple rear passenger bench.
    for seat_x in [-0.48, 0.48]:
        var seat_base := _make_mesh_box(Vector3(0.62, 0.18, 0.62), Color(0.12, 0.13, 0.14))
        seat_base.position = Vector3(float(seat_x), 1.48, -0.55)
        taxi.add_child(seat_base)
        var seat_back := _make_mesh_box(Vector3(0.62, 0.78, 0.18), Color(0.10, 0.11, 0.12))
        seat_back.position = Vector3(float(seat_x), 1.88, -0.28)
        taxi.add_child(seat_back)

    var rear_bench := _make_mesh_box(Vector3(1.55, 0.30, 0.62), Color(0.13, 0.14, 0.15))
    rear_bench.position = Vector3(0, 1.50, 0.95)
    taxi.add_child(rear_bench)

    var rear_backrest := _make_mesh_box(Vector3(1.55, 0.72, 0.18), Color(0.11, 0.12, 0.13))
    rear_backrest.position = Vector3(0, 1.90, 1.18)
    taxi.add_child(rear_backrest)

    passenger_door = _make_mesh_box(Vector3(0.10, 0.88, 1.05), Color(0.88, 0.89, 0.86))
    passenger_door.position = Vector3(1.08, 1.25, 0.45)
    taxi.add_child(passenger_door)
    passenger_door_glass = _make_mesh_box(Vector3(0.035, 0.42, 0.82), Color(0.075, 0.16, 0.21))
    passenger_door_glass.position = Vector3(1.14, 2.15, 0.45)
    taxi.add_child(passenger_door_glass)

    # Side mirrors and a visible sliding-door seam/step.
    for side in [-1, 1]:
        var mirror_arm := _make_mesh_box(Vector3(0.30, 0.055, 0.07), Color(0.12, 0.13, 0.14))
        mirror_arm.position = Vector3(float(side) * 1.23, 2.02, -1.45)
        taxi.add_child(mirror_arm)

        var mirror := _make_mesh_box(Vector3(0.12, 0.25, 0.32), Color(0.07, 0.09, 0.10))
        mirror.position = Vector3(float(side) * 1.38, 2.08, -1.48)
        taxi.add_child(mirror)

        var door_seam := _make_mesh_box(Vector3(0.035, 0.92, 0.035), Color(0.38, 0.39, 0.38))
        door_seam.position = Vector3(float(side) * 1.13, 1.42, 0.35)
        taxi.add_child(door_seam)

        var entry_step := _make_mesh_box(Vector3(0.28, 0.10, 1.05), Color(0.20, 0.21, 0.22))
        entry_step.position = Vector3(float(side) * 1.18, 0.48, 0.52)
        taxi.add_child(entry_step)

    # Front grille slats and number plate.
    for bar_y in [0.90, 1.00, 1.10]:
        var grille_bar := _make_mesh_box(Vector3(0.72, 0.035, 0.035), Color(0.48, 0.50, 0.51))
        grille_bar.position = Vector3(0, bar_y, -2.375)
        taxi.add_child(grille_bar)

    var number_plate := _make_mesh_box(Vector3(0.52, 0.13, 0.035), Color(0.92, 0.92, 0.82))
    number_plate.position = Vector3(0, 0.66, -2.43)
    taxi.add_child(number_plate)

    # Two windscreen wipers.
    for wiper_x in [-0.42, 0.42]:
        var wiper := _make_mesh_box(Vector3(0.66, 0.035, 0.045), Color(0.035, 0.04, 0.045))
        wiper.position = Vector3(float(wiper_x), 1.68, -1.57)
        wiper.rotation.z = deg_to_rad(-8.0 if wiper_x < 0 else 8.0)
        taxi.add_child(wiper)

    # Sliding-door upper and lower guide rails on both sides.
    for side in [-1, 1]:
        var upper_rail := _make_mesh_box(Vector3(0.055, 0.055, 1.28), Color(0.42, 0.43, 0.44))
        upper_rail.position = Vector3(float(side) * 1.12, 1.92, 0.52)
        taxi.add_child(upper_rail)

        var lower_rail := _make_mesh_box(Vector3(0.055, 0.045, 1.18), Color(0.42, 0.43, 0.44))
        lower_rail.position = Vector3(float(side) * 1.12, 1.02, 0.52)
        taxi.add_child(lower_rail)

    # Small wheel centre caps and visible lug nuts.
    for side in [-1, 1]:
        for wheel_z in [-1.48, 1.48]:
            var cap := _make_mesh_cylinder(0.105, 0.33, Color(0.72, 0.74, 0.76))
            cap.position = Vector3(float(side) * 1.145, 0.52, wheel_z)
            cap.rotation.z = deg_to_rad(90.0)
            taxi.add_child(cap)
            for bolt_index in range(5):
                var angle := TAU * float(bolt_index) / 5.0
                var bolt := _make_mesh_cylinder(0.025, 0.34, Color(0.18, 0.19, 0.20))
                bolt.position = Vector3(float(side) * 1.155, 0.52 + cos(angle) * 0.145, wheel_z + sin(angle) * 0.145)
                bolt.rotation.z = deg_to_rad(90.0)
                taxi.add_child(bolt)

    taxi.position = Vector3(0, 0.15, 25)

func _make_sa_flag_texture() -> ImageTexture:
    # Draw a compact South African flag texture in memory, avoiding external image files.
    var image := Image.create(320, 120, false, Image.FORMAT_RGBA8)
    for y in range(120):
        for x in range(320):
            var p := Vector2(float(x) / 319.0, float(y) / 119.0)
            var colour := Color(0.86, 0.10, 0.12) if p.y < 0.5 else Color(0.04, 0.16, 0.48)

            # Gold outer triangle and black inner triangle at the hoist.
            if _flag_point_in_triangle(p, Vector2(0.0, 0.13), Vector2(0.0, 0.87), Vector2(0.34, 0.5)):
                colour = Color(1.0, 0.76, 0.05)
            if _flag_point_in_triangle(p, Vector2(0.0, 0.22), Vector2(0.0, 0.78), Vector2(0.27, 0.5)):
                colour = Color(0.025, 0.025, 0.025)

            # White borders and the green Y-shaped band.
            var d1 := _flag_segment_distance(p, Vector2(0.0, 0.5), Vector2(1.0, 0.12))
            var d2 := _flag_segment_distance(p, Vector2(0.0, 0.5), Vector2(1.0, 0.88))
            var d3 := _flag_segment_distance(p, Vector2(0.0, 0.5), Vector2(1.0, 0.5))
            var distance_to_y := minf(d3, minf(d1, d2))
            if distance_to_y < 0.105:
                colour = Color(1.0, 1.0, 1.0)
            if distance_to_y < 0.065:
                colour = Color(0.0, 0.48, 0.27)
            image.set_pixel(x, y, colour)
    return ImageTexture.create_from_image(image)

func _flag_segment_distance(point: Vector2, start: Vector2, finish: Vector2) -> float:
    var segment := finish - start
    var length_squared := segment.length_squared()
    var t := clampf((point - start).dot(segment) / length_squared, 0.0, 1.0)
    return point.distance_to(start + segment * t)

func _flag_point_in_triangle(point: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
    var d1 := (point.x - b.x) * (a.y - b.y) - (a.x - b.x) * (point.y - b.y)
    var d2 := (point.x - c.x) * (b.y - c.y) - (b.x - c.x) * (point.y - c.y)
    var d3 := (point.x - a.x) * (c.y - a.y) - (c.x - a.x) * (point.y - a.y)
    var has_negative := d1 < 0.0 or d2 < 0.0 or d3 < 0.0
    var has_positive := d1 > 0.0 or d2 > 0.0 or d3 > 0.0
    return not (has_negative and has_positive)

func _build_camera() -> void:
    camera = Camera3D.new()
    camera.current = true
    camera.position = Vector3(0, 5, 34)
    add_child(camera)
    camera.look_at(taxi.global_position, Vector3.UP)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var panel := PanelContainer.new()
    panel.position = Vector2(16, 16)
    panel.custom_minimum_size = Vector2(190, 48)
    layer.add_child(panel)

    speed_label = Label.new()
    speed_label.text = "SPEED  000 km/h"
    speed_label.add_theme_font_size_override("font_size", 20)
    panel.add_child(speed_label)

    _add_control_button(layer, "LEFT", Vector2(20, -105), "steer_left")
    _add_control_button(layer, "RIGHT", Vector2(125, -105), "steer_right")
    _add_control_button(layer, "BRAKE", Vector2(-245, -105), "brake")
    _add_control_button(layer, "ACCELERATE", Vector2(-125, -105), "accelerate")

    gear_label = Label.new()
    gear_label.text = "GEAR  D"
    gear_label.position = Vector2(-150, 70)
    gear_label.anchor_left = 1.0
    gear_label.anchor_right = 1.0
    gear_label.add_theme_font_size_override("font_size", 22)
    layer.add_child(gear_label)

    _add_gear_button(layer, "DRIVE (D)", Vector2(-230, 110), "D")
    _add_gear_button(layer, "REVERSE (R)", Vector2(-115, 110), "R")
    _add_camera_button(layer)

    passenger_label = Label.new()
    passenger_label.text = "PASSENGERS  00 / 12"
    passenger_label.position = Vector2(16, 76)
    passenger_label.add_theme_font_size_override("font_size", 18)
    layer.add_child(passenger_label)



func _add_camera_button(layer: CanvasLayer) -> void:
    var button := Button.new()
    button.text = "CAMERA"
    button.custom_minimum_size = Vector2(112, 54)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 0.0
    button.anchor_bottom = 0.0
    button.position = Vector2(-128, 18)
    button.pressed.connect(_cycle_camera)
    layer.add_child(button)

func _cycle_camera() -> void:
    camera_mode = (camera_mode + 1) % 3

func _update_camera(delta: float) -> void:
    if camera == null or taxi == null:
        return

    var offset := Vector3(0.0, 4.0, 9.0)
    if camera_mode == 1:
        offset = Vector3(0.0, 4.0, -9.0)
    elif camera_mode == 2:
        offset = Vector3(9.0, 3.2, 0.0)

    var target_position := taxi.global_position + offset.rotated(Vector3.UP, taxi.rotation.y)
    camera.global_position = camera.global_position.lerp(target_position, 5.0 * delta)
    camera.look_at(taxi.global_position + Vector3(0.0, 1.35, 0.0), Vector3.UP)

func _add_gear_button(layer: CanvasLayer, caption: String, offset: Vector2, gear: String) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(105, 58)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 0.0
    button.anchor_bottom = 0.0
    button.position = offset
    button.pressed.connect(func(): _select_gear(gear))
    layer.add_child(button)

func _select_gear(gear: String) -> void:
    # Change between Drive and Reverse only after slowing almost to a stop.
    if absf(speed) < 1.0:
        selected_gear = gear

func _add_control_button(layer: CanvasLayer, caption: String, offset: Vector2, action: String) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(100, 68)
    button.anchor_left = 0.0 if offset.x >= 0.0 else 1.0
    button.anchor_right = button.anchor_left
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.position = offset
    button.button_down.connect(func(): _set_control(action, true))
    button.button_up.connect(func(): _set_control(action, false))
    layer.add_child(button)

func _set_control(action: String, pressed: bool) -> void:
    match action:
        "accelerate":
            touch_throttle = 1.0 if pressed else 0.0
        "brake":
            touch_brake = 1.0 if pressed else 0.0
        "steer_left":
            touch_steering = -1.0 if pressed else 0.0
        "steer_right":
            touch_steering = 1.0 if pressed else 0.0

func _make_mesh_cylinder(radius: float, height: float, colour: Color) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    instance.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = colour
    material.roughness = 0.9
    instance.material_override = material
    return instance

func _add_box(label: String, position: Vector3, size: Vector3, colour: Color, collision: bool) -> void:
    var body := StaticBody3D.new() if collision else Node3D.new()
    body.name = label
    body.position = position
    add_child(body)
    var mesh := _make_mesh_box(size, colour)
    if label == "Ground" or label == "Road" or label == "Street building" or label == "Pavement":
        mesh.material_override = _make_surface_material(colour, label)
    body.add_child(mesh)
    if collision:
        var shape := CollisionShape3D.new()
        var box := BoxShape3D.new()
        box.size = size
        shape.shape = box
        body.add_child(shape)

func _make_mesh_box(size: Vector3, colour: Color) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = colour
    material.roughness = 0.82
    instance.material_override = material
    return instance
