extends Node3D

var player: CharacterBody3D
var camera: Camera3D
var ray: RayCast3D

var move_input := Vector2.ZERO
var move_id := -1
var look_id := -1

var joy_center := Vector2.ZERO
var joy_base: Panel
var joy_knob: Panel

var wood := 0
var hud: Label
var jump_requested := false
var attack_time := 0.0

var rng := RandomNumberGenerator.new()

func _ready():
    rng.seed = 7034
    Engine.max_fps = 60
    create_environment()
    create_ground()
    create_forest()
    create_player()
    create_ui()

func material(color: Color):
    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.95
    return mat

func create_environment():
    var world = WorldEnvironment.new()
    var env = Environment.new()

    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("#82969b")

    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#b6c7d2")
    env.ambient_light_energy = 0.55

    env.fog_enabled = true
    env.fog_density = 0.012
    env.fog_light_color = Color("#82969b")

    world.environment = env
    add_child(world)

    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.3
    sun.light_color = Color("#fff1d4")
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 45.0
    add_child(sun)

func create_ground():
    var ground = StaticBody3D.new()
    add_child(ground)

    var mesh = MeshInstance3D.new()
    var box = BoxMesh.new()

    box.size = Vector3(200, 1, 200)
    mesh.mesh = box
    mesh.material_override = material(Color("#344a29"))
    mesh.position.y = -0.5
    ground.add_child(mesh)

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()

    shape.size = Vector3(200, 1, 200)
    collision.shape = shape
    collision.position.y = -0.5
    ground.add_child(collision)

func create_forest():
    var bark = material(Color("#503527"))
    var leaves = material(Color("#193d26"))
    var stone = material(Color("#626863"))

    for i in range(350):
        var x = rng.randf_range(-95, 95)
        var z = rng.randf_range(-95, 95)

        if Vector2(x,z).length() < 5:
            continue

        create_tree(Vector3(x,0,z), bark, leaves)

    create_tree(Vector3(0,0,-4), bark, leaves)

    for i in range(100):
        var rock = MeshInstance3D.new()
        var sphere = SphereMesh.new()

        sphere.radial_segments = 8
        sphere.rings = 4

        rock.mesh = sphere
        rock.material_override = stone
        rock.position = Vector3(
            rng.randf_range(-95,95),
            0.1,
            rng.randf_range(-95,95)
        )

        rock.scale = Vector3(
            rng.randf_range(0.5,1.8),
            rng.randf_range(0.3,0.8),
            rng.randf_range(0.5,1.8)
        )

        add_child(rock)

func create_tree(pos: Vector3, bark, leaves):
    var tree = StaticBody3D.new()
    tree.position = pos
    tree.add_to_group("trees")
    tree.set_meta("hp", 3)
    add_child(tree)

    var height = rng.randf_range(5.0,9.0)

    var trunk = MeshInstance3D.new()
    var cylinder = CylinderMesh.new()

    cylinder.top_radius = 0.17
    cylinder.bottom_radius = 0.36
    cylinder.height = height
    cylinder.radial_segments = 8

    trunk.mesh = cylinder
    trunk.material_override = bark
    trunk.position.y = height / 2.0
    tree.add_child(trunk)

    for j in range(3):
        var crown = MeshInstance3D.new()
        var cone = CylinderMesh.new()

        cone.top_radius = 0.0
        cone.bottom_radius = 2.1 - j * 0.35
        cone.height = 3.8
        cone.radial_segments = 9

        crown.mesh = cone
        crown.material_override = leaves
        crown.position.y = height * 0.58 + j * 1.4
        tree.add_child(crown)

    var collision = CollisionShape3D.new()
    var shape = CylinderShape3D.new()

    shape.radius = 0.34
    shape.height = height

    collision.shape = shape
    collision.position.y = height / 2.0
    tree.add_child(collision)

func create_player():
    player = CharacterBody3D.new()
    player.position = Vector3(0,0.1,0)
    add_child(player)

    var collision = CollisionShape3D.new()
    var capsule = CapsuleShape3D.new()

    capsule.radius = 0.35
    capsule.height = 1.8

    collision.shape = capsule
    collision.position.y = 0.9
    player.add_child(collision)

    camera = Camera3D.new()
    camera.position.y = 1.65
    camera.fov = 75
    camera.current = true
    camera.far = 160
    player.add_child(camera)

    ray = RayCast3D.new()
    ray.target_position = Vector3(0,0,-3)
    ray.enabled = true
    ray.add_exception(player)
    camera.add_child(ray)

func circle(size: float, color: Color):
    var panel = Panel.new()
    var style = StyleBoxFlat.new()

    style.bg_color = color
    style.set_corner_radius_all(int(size / 2.0))

    panel.size = Vector2(size,size)
    panel.add_theme_stylebox_override("panel",style)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

    return panel

func create_ui():
    var layer = CanvasLayer.new()
    add_child(layer)

    var screen = get_viewport().get_visible_rect().size

    joy_center = Vector2(155, screen.y - 155)

    joy_base = circle(210,Color(1,1,1,0.18))
    joy_base.position = joy_center - Vector2(105,105)
    layer.add_child(joy_base)

    joy_knob = circle(82,Color(1,1,1,0.55))
    joy_knob.position = joy_center - Vector2(41,41)
    layer.add_child(joy_knob)

    hud = Label.new()
    hud.position = Vector2(25,20)
    hud.add_theme_font_size_override("font_size",25)
    hud.add_theme_color_override("font_color",Color.WHITE)
    layer.add_child(hud)

    var crosshair = Label.new()
    crosshair.text = "+"
    crosshair.add_theme_font_size_override("font_size",32)
    crosshair.size = Vector2(50,50)
    crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    crosshair.position = screen / 2.0 - Vector2(25,25)
    layer.add_child(crosshair)

    var attack = Button.new()
    attack.text = "РУБИТЬ"
    attack.size = Vector2(170,95)
    attack.position = Vector2(screen.x-205,screen.y-145)
    attack.add_theme_font_size_override("font_size",25)
    attack.button_down.connect(chop_tree)
    layer.add_child(attack)

    var jump = Button.new()
    jump.text = "ПРЫЖОК"
    jump.size = Vector2(170,85)
    jump.position = Vector2(screen.x-205,screen.y-250)
    jump.add_theme_font_size_override("font_size",23)
    jump.button_down.connect(request_jump)
    layer.add_child(jump)

func request_jump():
    jump_requested = true

func chop_tree():
    if attack_time > 0.0:
        return

    attack_time = 0.35
    ray.force_raycast_update()

    if ray.is_colliding():
        var target = ray.get_collider()

        if target and target.is_in_group("trees"):
            var hp = int(target.get_meta("hp")) - 1
            target.set_meta("hp",hp)

            if hp <= 0:
                wood += 4
                target.queue_free()

func _input(event):
    if not is_instance_valid(camera):
        return

    var screen = get_viewport().get_visible_rect().size

    if event is InputEventScreenTouch:
        if event.pressed:
            var p = event.position

            if p.x > screen.x-225 and p.y > screen.y-270:
                return

            if p.x < screen.x * 0.45 and move_id == -1:
                move_id = event.index
                update_joystick(p)

            elif p.x >= screen.x * 0.45 and look_id == -1:
                look_id = event.index

        else:
            if event.index == move_id:
                move_id = -1
                move_input = Vector2.ZERO
                joy_knob.position = joy_center - Vector2(41,41)

            if event.index == look_id:
                look_id = -1

    if event is InputEventScreenDrag:
        if event.index == move_id:
            update_joystick(event.position)

        if event.index == look_id:
            player.rotate_y(-event.relative.x * 0.004)

            camera.rotation.x = clampf(
                camera.rotation.x - event.relative.y * 0.004,
                -1.45,
                1.45
            )

func update_joystick(pos: Vector2):
    var offset = (pos - joy_center).limit_length(80.0)

    move_input = offset / 80.0
    joy_knob.position = joy_center + offset - Vector2(41,41)

func _physics_process(delta):
    attack_time = maxf(0.0, attack_time - delta)

    var direction = player.global_transform.basis * Vector3(
        move_input.x,
        0,
        move_input.y
    )

    player.velocity.x = direction.x * 5.0
    player.velocity.z = direction.z * 5.0

    if not player.is_on_floor():
        player.velocity.y -= 15.0 * delta

    if jump_requested and player.is_on_floor():
        player.velocity.y = 6.0

    jump_requested = false

    player.move_and_slide()

    player.position.x = clampf(player.position.x,-98,98)
    player.position.z = clampf(player.position.z,-98,98)

    if player.position.y < -5:
        player.position = Vector3(0,2,0)
        player.velocity = Vector3.ZERO

    hud.text = "DARK FOREST  |  ALPHA 0.1\n"
    hud.text += "Древесина: " + str(wood) + "\n"
    hud.text += "FPS: " + str(Engine.get_frames_per_second())
