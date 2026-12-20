extends "res://Graphics.gd"

const SAVE_PATH := "user://dark_forest_save.json"

var health := 100.0
var hunger := 100.0
var thirst := 100.0
var stamina := 100.0
var berries := 2

var day_time := 10.0
var day_count := 1

var sprint_on := false
var backpack_open := false
var bob_time := 0.0
var save_timer := 0.0

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var campfires: Array = []

var ui_buttons: Array[Button] = []
var sprint_btn: Button
var backpack_panel: Panel
var inv_label: Label

var hp_bar: ProgressBar
var hunger_bar: ProgressBar
var thirst_bar: ProgressBar
var stamina_bar: ProgressBar

func _ready():
    super._ready()

    for child in get_children():
        if child is WorldEnvironment:
            world_env = child
        elif child is DirectionalLight3D:
            sun_light = child

    create_berry_bushes()
    load_game()
    update_backpack_text()

func create_ui():
    super.create_ui()

    var layer = hud.get_parent()
    var screen = get_viewport().get_visible_rect().size

    for child in layer.get_children():
        if child is Button:
            style_button(child, Color(0.12, 0.14, 0.12, 0.72))
            ui_buttons.append(child)

    sprint_btn = make_button(
        layer, "БЕГ",
        Vector2(screen.x - 365, screen.y - 145),
        Vector2(145, 95), 22, toggle_sprint, true
    )

    make_button(
        layer, "ВЗЯТЬ",
        Vector2(screen.x - 365, screen.y - 250),
        Vector2(145, 85), 22, do_interact, true
    )

    make_button(
        layer, "РЮКЗАК",
        Vector2(screen.x - 195, 20),
        Vector2(165, 62), 21, toggle_backpack, true
    )

    hp_bar = make_bar(layer, Vector2(25, 138), Color("#d63b3b"), "ЗДОРОВЬЕ")
    hunger_bar = make_bar(layer, Vector2(25, 166), Color("#d98b2b"), "ГОЛОД")
    thirst_bar = make_bar(layer, Vector2(25, 194), Color("#2e95d6"), "ЖАЖДА")
    stamina_bar = make_bar(layer, Vector2(25, 222), Color("#4eb857"), "СИЛЫ")

    create_backpack_ui(layer, screen)

func style_button(btn: Button, color: Color):
    var normal = StyleBoxFlat.new()
    normal.bg_color = color
    normal.set_corner_radius_all(18)
    normal.border_color = Color(1, 1, 1, 0.35)
    normal.set_border_width_all(2)
    btn.add_theme_stylebox_override("normal", normal)

    var active = normal.duplicate()
    active.bg_color = color.lightened(0.18)
    btn.add_theme_stylebox_override("pressed", active)
    btn.add_theme_stylebox_override("hover", normal)
    btn.focus_mode = Control.FOCUS_NONE

func make_button(
    parent: Node, title: String, pos: Vector2,
    sz: Vector2, fsize: int, cb: Callable, track: bool
) -> Button:
    var btn = Button.new()
    btn.text = title
    btn.position = pos
    btn.size = sz
    btn.add_theme_font_size_override("font_size", fsize)
    btn.button_down.connect(cb)
    style_button(btn, Color(0.12, 0.14, 0.12, 0.72))
    parent.add_child(btn)
    if track:
        ui_buttons.append(btn)
    return btn

func make_bar(layer: CanvasLayer, pos: Vector2, color: Color, title: String) -> ProgressBar:
    var bar = ProgressBar.new()
    bar.position = pos
    bar.size = Vector2(215, 22)
    bar.min_value = 0.0
    bar.max_value = 100.0
    bar.value = 100.0
    bar.show_percentage = false
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var bg = StyleBoxFlat.new()
    bg.bg_color = Color(0.08, 0.09, 0.08, 0.72)
    bg.set_corner_radius_all(6)
    bar.add_theme_stylebox_override("background", bg)

    var fill = StyleBoxFlat.new()
    fill.bg_color = color
    fill.set_corner_radius_all(6)
    bar.add_theme_stylebox_override("fill", fill)

    var lbl = Label.new()
    lbl.text = title
    lbl.position = Vector2(8, -1)
    lbl.add_theme_font_size_override("font_size", 15)
    lbl.add_theme_color_override("font_color", Color.WHITE)
    lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.add_child(lbl)

    layer.add_child(bar)
    return bar

func create_backpack_ui(layer: CanvasLayer, screen: Vector2):
    backpack_panel = Panel.new()
    backpack_panel.size = Vector2(540, 450)
    backpack_panel.position = screen / 2.0 - Vector2(270, 225)
    backpack_panel.visible = false
    backpack_panel.mouse_filter = Control.MOUSE_FILTER_STOP

    var st = StyleBoxFlat.new()
    st.bg_color = Color(0.07, 0.09, 0.08, 0.92)
    st.set_corner_radius_all(20)
    st.border_color = Color("#8fb08e")
    st.set_border_width_all(2)
    backpack_panel.add_theme_stylebox_override("panel", st)
    layer.add_child(backpack_panel)

    var title = Label.new()
    title.text = "РЮКЗАК И КРАФТ"
    title.position = Vector2(25, 18)
    title.add_theme_font_size_override("font_size", 28)
    title.add_theme_color_override("font_color", Color("#ffe5ad"))
    backpack_panel.add_child(title)

    inv_label = Label.new()
    inv_label.position = Vector2(25, 65)
    inv_label.add_theme_font_size_override("font_size", 21)
    inv_label.add_theme_color_override("font_color", Color.WHITE)
    backpack_panel.add_child(inv_label)

    make_button(
        backpack_panel, "СЪЕСТЬ ЯГОДУ (+25 еда, +5 вода)",
        Vector2(25, 165), Vector2(490, 56), 20, eat_berry, false
    )
    make_button(
        backpack_panel, "ПОСТРОИТЬ КОСТЁР (8 древесины)",
        Vector2(25, 232), Vector2(490, 56), 20, build_campfire, false
    )
    make_button(
        backpack_panel, "СОХРАНИТЬ ИГРУ",
        Vector2(25, 299), Vector2(490, 56), 20, save_button_pressed, false
    )
    make_button(
        backpack_panel, "ЗАКРЫТЬ",
        Vector2(25, 366), Vector2(490, 56), 21, toggle_backpack, false
    )

func show_hint(msg: String):
    if is_instance_valid(axe_hint):
        axe_hint.text = msg
        hint_timer = 2.0

func update_backpack_text():
    if not is_instance_valid(inv_label):
        return
    inv_label.text = "Древесина: " + str(wood)
    inv_label.text += "   |   Ягоды: " + str(berries)
    inv_label.text += "\nКостров на острове: " + str(campfires.size())

func toggle_backpack():
    backpack_open = not backpack_open
    backpack_panel.visible = backpack_open
    if backpack_open:
        move_id = -1
        look_id = -1
        move_input = Vector2.ZERO
        if is_instance_valid(joy_knob):
            joy_knob.position = joy_center - Vector2(41, 41)
        update_backpack_text()

func toggle_sprint():
    sprint_on = not sprint_on
    update_sprint_style()

func update_sprint_style():
    if not is_instance_valid(sprint_btn):
        return
    if sprint_on:
        sprint_btn.text = "БЕГ: ВКЛ"
        style_button(sprint_btn, Color(0.18, 0.55, 0.24, 0.85))
    else:
        sprint_btn.text = "БЕГ"
        style_button(sprint_btn, Color(0.12, 0.14, 0.12, 0.72))

func eat_berry():
    if berries <= 0:
        show_hint("Нет ягод! Ищи кусты в лесу")
        return
    berries -= 1
    hunger = minf(100.0, hunger + 25.0)
    thirst = minf(100.0, thirst + 5.0)
    health = minf(100.0, health + 5.0)
    update_backpack_text()
    show_hint("Съедена ягода (+25 еда)")

func save_button_pressed():
    save_game(true)

func is_near_water() -> bool:
    if not is_instance_valid(player):
        return false
    var p = player.global_position
    return p.x > 24.0 and terrain_height(p.x, p.z) < water_level + 0.9

func is_near_campfire() -> bool:
    if not is_instance_valid(player):
        return false
    var p = player.global_position
    for cf in campfires:
        if p.distance_to(cf["pos"]) < 5.5:
            return true
    return false

func do_interact():
    if is_instance_valid(ray):
        ray.force_raycast_update()
        if ray.is_colliding():
            var target = ray.get_collider()
            if target and target.is_in_group("berries"):
                berries += 2
                target.queue_free()
                update_backpack_text()
                show_hint("+2 ЯГОДЫ (Всего: " + str(berries) + ")")
                return

    if is_near_water():
        thirst = minf(100.0, thirst + 35.0)
        show_hint("Вы попили воды (+35 жажда)")
        return

    show_hint("Подойди к ягодному кусту или воде")

func update_axe_hint():
    if hint_timer > 0.0:
        hint_timer -= 0.1
        return
    if not is_instance_valid(ray) or not is_instance_valid(axe_hint):
        return

    if ray.is_colliding():
        var target = ray.get_collider()
        if target and target.is_in_group("trees"):
            var hp = int(target.get_meta("hp"))
            axe_hint.text = "ДЕРЕВО | Осталось ударов: " + str(hp)
            return
        if target and target.is_in_group("berries"):
            axe_hint.text = "ЯГОДНЫЙ КУСТ | Нажми ВЗЯТЬ"
            return

    if is_near_water():
        axe_hint.text = "ВОДА | Нажми ВЗЯТЬ чтобы попить"
        return

    if is_near_campfire():
        axe_hint.text = "У КОСТРА | Тепло (+Здоровье)"
        return

    axe_hint.text = ""

func create_berry_bushes():
    var bush_rng = RandomNumberGenerator.new()
    bush_rng.seed = 44219

    var leaf_mat = material(Color("#1f5728"))
    var berry_mat = material(Color("#d92638"))

    var leaf_mesh = SphereMesh.new()
    leaf_mesh.radius = 0.55
    leaf_mesh.height = 0.9
    leaf_mesh.radial_segments = 7
    leaf_mesh.rings = 4

    var berry_mesh = SphereMesh.new()
    berry_mesh.radius = 0.08
    berry_mesh.height = 0.16
    berry_mesh.radial_segments = 5
    berry_mesh.rings = 3

    var col_shape = SphereShape3D.new()
    col_shape.radius = 0.75

    spawn_bush(Vector3(3.5, terrain_height(3.5, -3.5), -3.5), leaf_mesh, berry_mesh, leaf_mat, berry_mat, col_shape)

    for i in range(55):
        var x = bush_rng.randf_range(-75.0, 75.0)
        var z = bush_rng.randf_range(-75.0, 75.0)
        if Vector2(x, z).length() < 4.5:
            continue
        var h = terrain_height(x, z)
        if x > 20.0 and h < water_level + 0.6:
            continue
        spawn_bush(Vector3(x, h, z), leaf_mesh, berry_mesh, leaf_mat, berry_mat, col_shape)

func spawn_bush(pos: Vector3, leaf_mesh, berry_mesh, leaf_mat, berry_mat, col_shape):
    var bush = StaticBody3D.new()
    bush.position = pos
    bush.add_to_group("berries")
    add_child(bush)

    var body = MeshInstance3D.new()
    body.mesh = leaf_mesh
    body.material_override = leaf_mat
    body.position.y = 0.4
    body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    bush.add_child(body)

    for j in range(5):
        var a = TAU * float(j) / 5.0
        var berry = MeshInstance3D.new()
        berry.mesh = berry_mesh
        berry.material_override = berry_mat
        berry.position = Vector3(cos(a) * 0.45, 0.48 + float(j % 2) * 0.14, sin(a) * 0.45)
        berry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        bush.add_child(berry)

    var col = CollisionShape3D.new()
    col.shape = col_shape
    col.position.y = 0.45
    bush.add_child(col)

func build_campfire():
    if wood < 8:
        show_hint("Нужно 8 древесины! Сейчас: " + str(wood))
        return

    wood -= 8
    var forward = -player.global_transform.basis.z
    forward.y = 0.0
    if forward.length() < 0.01:
        forward = Vector3.FORWARD
    forward = forward.normalized()

    var pos = player.global_position + forward * 2.8
    pos.x = clampf(pos.x, -95.0, 95.0)
    pos.z = clampf(pos.z, -95.0, 95.0)
    pos.y = terrain_height(pos.x, pos.z)

    spawn_campfire(pos)
    update_backpack_text()
    if backpack_open:
        toggle_backpack()
    save_game(false)
    show_hint("КОСТЁР ПОСТРОЕН!")

func spawn_campfire(pos: Vector3):
    var root = Node3D.new()
    root.position = pos
    add_child(root)

    var stone_mat = material(Color("#5a5d5e"))
    var log_mat = material(Color("#4f2f1c"))

    var stone_mesh = SphereMesh.new()
    stone_mesh.radius = 0.16
    stone_mesh.height = 0.24
    stone_mesh.radial_segments = 6
    stone_mesh.rings = 3

    for i in range(8):
        var a = TAU * float(i) / 8.0
        var s = MeshInstance3D.new()
        s.mesh = stone_mesh
        s.material_override = stone_mat
        s.position = Vector3(cos(a) * 0.62, 0.08, sin(a) * 0.62)
        s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(s)

    var log_mesh = CylinderMesh.new()
    log_mesh.top_radius = 0.08
    log_mesh.bottom_radius = 0.09
    log_mesh.height = 0.95
    log_mesh.radial_segments = 6

    for i in range(4):
        var lg = MeshInstance3D.new()
        lg.mesh = log_mesh
        lg.material_override = log_mat
        lg.position.y = 0.18
        lg.rotation_degrees = Vector3(58.0, float(i) * 90.0, 0.0)
        lg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(lg)

    var flame_mat = StandardMaterial3D.new()
    flame_mat.albedo_color = Color("#ff8c1a")
    flame_mat.emission_enabled = true
    flame_mat.emission = Color("#ff6a00")
    flame_mat.emission_energy_multiplier = 2.5
    flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var flame_mesh = CylinderMesh.new()
    flame_mesh.top_radius = 0.0
    flame_mesh.bottom_radius = 0.26
    flame_mesh.height = 0.75
    flame_mesh.radial_segments = 6

    var flame = MeshInstance3D.new()
    flame.mesh = flame_mesh
    flame.material_override = flame_mat
    flame.position.y = 0.45
    flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(flame)

    var fire_light = OmniLight3D.new()
    fire_light.position.y = 0.85
    fire_light.light_color = Color("#ff9438")
    fire_light.light_energy = 2.8
    fire_light.omni_range = 18.0
    fire_light.shadow_enabled = false
    root.add_child(fire_light)

    campfires.append({
        "pos": pos,
        "light": fire_light,
        "flame": flame
    })

func _input(event):
    if backpack_open:
        if event is InputEventScreenTouch and not event.pressed:
            super._input(event)
        return

    if event is InputEventScreenTouch and event.pressed:
        var p = event.position
        for btn in ui_buttons:
            if is_instance_valid(btn) and btn.visible:
                if btn.get_global_rect().grow(12.0).has_point(p):
                    return

    super._input(event)

func _physics_process(delta):
    var saved_input = move_input
    var moving = saved_input.length() > 0.15

    if sprint_on and moving and stamina > 1.0:
        move_input = saved_input * 1.65
        stamina = maxf(0.0, stamina - 18.0 * delta)
        if stamina <= 1.0:
            sprint_on = false
            update_sprint_style()
    else:
        stamina = minf(100.0, stamina + 12.0 * delta)

    super._physics_process(delta)
    move_input = saved_input

func _process(delta):
    super._process(delta)

    update_day_night(delta)
    update_survival(delta)
    update_campfires()
    update_axe_bob(delta)

    save_timer += delta
    if save_timer >= 30.0:
        save_timer = 0.0
        save_game(false)

    var hh = int(day_time)
    var mm = int((day_time - float(hh)) * 60.0)
    var time_str = "%02d:%02d" % [hh, mm]

    hud.text = "DARK FOREST  |  ALPHA 0.4\n"
    hud.text += "День " + str(day_count) + " | " + time_str + " | FPS: " + str(Engine.get_frames_per_second()) + "\n"
    hud.text += "Дерево: " + str(wood) + "  Ягоды: " + str(berries)

func update_survival(delta: float):
    hunger = maxf(0.0, hunger - 0.28 * delta)
    thirst = maxf(0.0, thirst - 0.40 * delta)

    if hunger <= 0.0 or thirst <= 0.0:
        health = maxf(0.0, health - 2.5 * delta)
    elif is_near_campfire() and hunger > 15.0 and thirst > 15.0:
        health = minf(100.0, health + 3.0 * delta)

    if health <= 0.0:
        health = 100.0
        hunger = 100.0
        thirst = 100.0
        stamina = 100.0
        player.position = Vector3(0.0, terrain_height(0.0, 0.0) + 0.3, 0.0)
        player.velocity = Vector3.ZERO
        show_hint("ВЫ ПОГИБЛИ — ВОЗРОЖДЕНИЕ")
        save_game(false)

    if is_instance_valid(hp_bar):
        hp_bar.value = health
        hunger_bar.value = hunger
        thirst_bar.value = thirst
        stamina_bar.value = stamina

func update_day_night(delta: float):
    day_time += delta * (24.0 / 360.0)
    if day_time >= 24.0:
        day_time -= 24.0
        day_count += 1

    var sun_height = sin((day_time - 6.0) / 24.0 * TAU)
    var day_factor = clampf((sun_height + 0.15) / 0.65, 0.0, 1.0)
    var sunset_factor = clampf(1.0 - absf(sun_height) * 3.2, 0.0, 1.0)

    if is_instance_valid(sun_light):
        if sun_height >= 0.0:
            var pitch = -lerpf(6.0, 65.0, sun_height)
            var yaw = lerpf(-75.0, 75.0, clampf((day_time - 6.0) / 12.0, 0.0, 1.0))
            sun_light.rotation_degrees = Vector3(pitch, yaw, 0.0)
            sun_light.light_color = Color("#ff8f40").lerp(Color("#ffe4b8"), clampf(sun_height * 2.2, 0.0, 1.0))
            sun_light.light_energy = lerpf(0.45, 1.25, clampf(sun_height * 1.8, 0.0, 1.0))
            sun_light.shadow_enabled = sun_height > 0.08
        else:
            sun_light.rotation_degrees = Vector3(-40.0, 25.0, 0.0)
            sun_light.light_color = Color("#5d7cb0")
            sun_light.light_energy = 0.18
            sun_light.shadow_enabled = false

    if is_instance_valid(world_env) and world_env.environment:
        var env = world_env.environment
        env.ambient_light_energy = lerpf(0.18, 0.65, day_factor)

        var fog_col = Color("#0b1324").lerp(Color("#c5d5dc"), day_factor)
        fog_col = fog_col.lerp(Color("#d4865b"), sunset_factor * 0.65)
        env.fog_light_color = fog_col

        if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
            var sky_mat: ProceduralSkyMaterial = env.sky.sky_material
            var top_col = Color("#050a18").lerp(Color("#396caa"), day_factor)
            top_col = top_col.lerp(Color("#334470"), sunset_factor * 0.45)

            var hor_col = Color("#0f1c33").lerp(Color("#d5e2ed"), day_factor)
            hor_col = hor_col.lerp(Color("#eb8548"), sunset_factor * 0.8)

            sky_mat.sky_top_color = top_col
            sky_mat.sky_horizon_color = hor_col
            sky_mat.ground_horizon_color = hor_col.darkened(0.25)

func update_campfires():
    var t = float(Time.get_ticks_msec()) * 0.008
    for i in range(campfires.size()):
        var cf = campfires[i]
        var flicker = sin(t + float(i) * 2.1) * 0.2 + cos(t * 1.7 + float(i)) * 0.15
        if is_instance_valid(cf["light"]):
            cf["light"].light_energy = 2.6 + flicker * 0.8
        if is_instance_valid(cf["flame"]):
            cf["flame"].scale = Vector3(1.0 + flicker * 0.12, 1.0 + flicker * 0.22, 1.0 + flicker * 0.12)

func update_axe_bob(delta: float):
    if not is_instance_valid(axe_root) or axe_busy:
        return
    if move_input.length() > 0.15 and player.is_on_floor():
        var speed = 11.0 if (sprint_on and stamina > 1.0) else 7.0
        bob_time += delta * speed
        var offset = Vector3(cos(bob_time * 0.5) * 0.015, sin(bob_time) * 0.018, 0.0)
        axe_root.position = axe_root.position.lerp(axe_rest + offset, delta * 10.0)
    else:
        axe_root.position = axe_root.position.lerp(axe_rest, delta * 8.0)

func save_game(notify: bool):
    var cf_list = []
    for cf in campfires:
        var p: Vector3 = cf["pos"]
        cf_list.append({"x": p.x, "y": p.y, "z": p.z})

    var data = {
        "wood": wood,
        "berries": berries,
        "health": health,
        "hunger": hunger,
        "thirst": thirst,
        "day_time": day_time,
        "day_count": day_count,
        "px": player.position.x,
        "py": player.position.y,
        "pz": player.position.z,
        "campfires": cf_list
    }

    var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(data))
        f.close()
        if notify:
            show_hint("ИГРА СОХРАНЕНА")

func load_game():
    if not FileAccess.file_exists(SAVE_PATH):
        return
    var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
    if not f:
        return
    var parsed = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        return

    wood = int(parsed.get("wood", 0))
    berries = int(parsed.get("berries", 2))
    health = clampf(float(parsed.get("health", 100.0)), 10.0, 100.0)
    hunger = clampf(float(parsed.get("hunger", 100.0)), 0.0, 100.0)
    thirst = clampf(float(parsed.get("thirst", 100.0)), 0.0, 100.0)
    day_time = clampf(float(parsed.get("day_time", 10.0)), 0.0, 23.99)
    day_count = maxi(1, int(parsed.get("day_count", 1)))

    var px = clampf(float(parsed.get("px", 0.0)), -95.0, 95.0)
    var pz = clampf(float(parsed.get("pz", 0.0)), -95.0, 95.0)
    var ground_y = terrain_height(px, pz)
    var py = maxf(float(parsed.get("py", ground_y + 0.2)), ground_y + 0.2)
    player.position = Vector3(px, py, pz)

    var cf_list = parsed.get("campfires", [])
    if typeof(cf_list) == TYPE_ARRAY:
        for item in cf_list:
            if typeof(item) == TYPE_DICTIONARY:
                var cx = float(item.get("x", 0.0))
                var cz = float(item.get("z", 0.0))
                var cy = terrain_height(cx, cz)
                spawn_campfire(Vector3(cx, cy, cz))

# END OF ALPHA 0.4
