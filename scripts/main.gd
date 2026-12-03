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

const MAX_SPEED := 32.0
const ACCELERATION := 13.0
const BRAKING := 24.0
const FRICTION := 5.0
const TURN_RATE := 1.25

func _ready() -> void:
    _build_world()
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

    if camera:
        var target := taxi.global_position + Vector3(0.0, 4.0, 9.0).rotated(Vector3.UP, taxi.rotation.y)
        camera.global_position = camera.global_position.lerp(target, 5.0 * delta)
        camera.look_at(taxi.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP)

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

    for z in range(-80, 90, 12):
        _add_box("Road marking", Vector3(0, 0.08, z), Vector3(0.18, 0.03, 5.0), Color(0.92, 0.88, 0.68), false)

    for side in [-1, 1]:
        for i in range(7):
            var z_pos := -65.0 + float(i) * 21.0
            var width := 7.0 + float((i * 3) % 4)
            var height := 5.0 + float((i * 7) % 8)
            var colour := Color(0.62, 0.48, 0.35) if i % 2 == 0 else Color(0.48, 0.55, 0.61)
            _add_box("Street building", Vector3(float(side) * 15.0, height * 0.5, z_pos), Vector3(width, height, 10.0), colour, true)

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

    var body := _make_mesh_box(Vector3(2.2, 1.7, 4.6), Color(0.88, 0.88, 0.82))
    body.position.y = 1.25
    taxi.add_child(body)

    var roof := _make_mesh_box(Vector3(1.95, 0.85, 2.7), Color(0.92, 0.92, 0.88))
    roof.position = Vector3(0, 2.45, 0.15)
    taxi.add_child(roof)

    var windscreen := _make_mesh_box(Vector3(1.75, 0.62, 0.08), Color(0.12, 0.2, 0.25))
    windscreen.position = Vector3(0, 1.95, -2.27)
    taxi.add_child(windscreen)

    # White side flags are a recognisable part of the requested local taxi style.
    for side in [-1, 1]:
        var flag := _make_mesh_box(Vector3(0.06, 0.48, 0.85), Color(1, 1, 1))
        flag.position = Vector3(float(side) * 1.15, 2.0, 0.0)
        taxi.add_child(flag)

        for z in [-1.45, 1.45]:
            var wheel := _make_mesh_box(Vector3(0.28, 0.78, 0.78), Color(0.045, 0.045, 0.05))
            wheel.position = Vector3(float(side) * 1.12, 0.55, z)
            taxi.add_child(wheel)

    taxi.position = Vector3(0, 0.15, 25)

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

func _add_box(label: String, position: Vector3, size: Vector3, colour: Color, collision: bool) -> void:
    var body := StaticBody3D.new() if collision else Node3D.new()
    body.name = label
    body.position = position
    add_child(body)
    var mesh := _make_mesh_box(size, colour)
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
