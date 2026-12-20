extends "res://Main.gd"

var terrain_noise := FastNoiseLite.new()
var detail_noise := FastNoiseLite.new()
var water_level := -0.55

func _ready():
    terrain_noise.seed = 1842
    terrain_noise.frequency = 0.028
    terrain_noise.fractal_octaves = 4

    detail_noise.seed = 7391
    detail_noise.frequency = 0.15
    detail_noise.fractal_octaves = 3

    super._ready()

    create_water()
    create_grass()

func create_environment():
    var world = WorldEnvironment.new()
    var env = Environment.new()

    var sky = Sky.new()
    var sky_material = ProceduralSkyMaterial.new()

    sky_material.sky_top_color = Color("#396caa")
    sky_material.sky_horizon_color = Color("#d5e2ed")
    sky_material.ground_horizon_color = Color("#acbdc0")
    sky_material.ground_bottom_color = Color("#526444")
    sky_material.sky_curve = 0.22
    sky_material.sun_angle_max = 12.0
    sky_material.sun_curve = 0.08

    sky.sky_material = sky_material

    env.background_mode = Environment.BG_SKY
    env.sky = sky

    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.65

    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.0
    env.tonemap_white = 5.0

    env.fog_enabled = true
    env.fog_density = 0.006
    env.fog_light_color = Color("#c5d5dc")
    env.fog_sun_scatter = 0.25

    world.environment = env
    add_child(world)

    var sun = DirectionalLight3D.new()

    sun.rotation_degrees = Vector3(-32, -38, 0)
    sun.light_energy = 1.55
    sun.light_color = Color("#ffe2b4")

    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 45.0

    add_child(sun)

func terrain_height(x: float, z: float) -> float:
    var n = terrain_noise.get_noise_2d(x,z)
    var d = detail_noise.get_noise_2d(x,z)

    var distance = Vector2(x,z).length()

    var hills = smoothstep(5.0,35.0,distance)

    var height = (n * 7.0 + d * 0.35) * hills

    var coastline = 42.0 + sin(z * 0.065) * 6.0
    var shore = smoothstep(
        coastline - 12.0,
        coastline + 10.0,
        x
    )

    height = lerpf(height,-1.8,shore)

    return height

func ground_color(x: float,z: float,h: float) -> Color:
    var n = detail_noise.get_noise_2d(x,z)
    var broad = terrain_noise.get_noise_2d(
        x + 120.0,
        z + 250.0
    )

    var grass_dark = Color("#354927")
    var grass_light = Color("#788648")
    var earth = Color("#72583b")
    var sand = Color("#c6b489")

    var c = grass_dark.lerp(
        grass_light,
        clampf(0.5 + n,0.0,1.0)
    )

    var dirt = smoothstep(0.12,0.5,broad)
    c = c.lerp(earth,dirt)

    if x > 20.0:
        var beach = 1.0 - smoothstep(
            water_level,
            water_level + 1.15,
            h
        )
        c = c.lerp(sand,beach)

    return c

func create_ground():
    var size := 201
    var half_size := 100

    var vertices = PackedVector3Array()
    var normals = PackedVector3Array()
    var colors = PackedColorArray()
    var indices = PackedInt32Array()
    var heights = PackedFloat32Array()

    for z in range(size):
        for x in range(size):
            var wx = float(x - half_size)
            var wz = float(z - half_size)
            var h = terrain_height(wx,wz)

            vertices.append(Vector3(wx,h,wz))
            heights.append(h)

            var left = terrain_height(wx - 0.5,wz)
            var right = terrain_height(wx + 0.5,wz)
            var back = terrain_height(wx,wz - 0.5)
            var front = terrain_height(wx,wz + 0.5)

            var normal = Vector3(
                left - right,
                1.0,
                back - front
            ).normalized()

            normals.append(normal)
            colors.append(ground_color(wx,wz,h))

    for z in range(size - 1):
        for x in range(size - 1):
            var a = z * size + x
            var b = a + 1
            var c = a + size
            var d = c + 1

            indices.append_array(
                PackedInt32Array([
                    a,b,c,
                    b,d,c
                ])
            )

    var arrays = []
    arrays.resize(Mesh.ARRAY_MAX)

    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_INDEX] = indices

    var terrain_mesh = ArrayMesh.new()

    terrain_mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    var ground = StaticBody3D.new()
    add_child(ground)

    var visual = MeshInstance3D.new()
    visual.mesh = terrain_mesh

    var mat = StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = 1.0
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED

    visual.material_override = mat
    ground.add_child(visual)

    var collision = CollisionShape3D.new()
    var shape = HeightMapShape3D.new()

    shape.map_width = size
    shape.map_depth = size
    shape.map_data = heights

    collision.shape = shape
    ground.add_child(collision)

func create_tree(pos: Vector3,bark,leaves):
    pos.y = terrain_height(pos.x,pos.z)

    if pos.x > 20.0 and pos.y < water_level + 0.5:
        return

    super.create_tree(pos,bark,leaves)

func create_forest():
    super.create_forest()

    for child in get_children():
        if child is MeshInstance3D:
            if child.mesh is SphereMesh:
                var p = child.position
                p.y = terrain_height(p.x,p.z) + 0.1
                child.position = p

func create_water():
    var lake = MeshInstance3D.new()
    var plane = PlaneMesh.new()

    plane.size = Vector2(100,200)
    plane.subdivide_width = 64
    plane.subdivide_depth = 96

    lake.mesh = plane
    lake.position = Vector3(70,water_level,0)

    var shader = Shader.new()

    shader.code = """
shader_type spatial;
render_mode cull_disabled;

varying vec3 world_pos;

void vertex() {
    float a = sin(VERTEX.x * 0.7 + TIME * 1.4);
    float b = cos(VERTEX.z * 0.5 + TIME * 0.9);

    VERTEX.y += a * 0.045 + b * 0.035;

    world_pos = (
        MODEL_MATRIX * vec4(VERTEX,1.0)
    ).xyz;
}

void fragment() {
    float w1 = sin(world_pos.x * 1.8 + TIME);
    float w2 = cos(world_pos.z * 1.3 + TIME * 1.2);

    float wave = (w1 + w2) * 0.025;

    vec3 deep = vec3(0.025,0.19,0.24);
    vec3 light_water = vec3(0.08,0.36,0.40);

    float fresnel = pow(
        1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),
        3.0
    );

    ALBEDO = mix(
        deep,
        light_water,
        0.45 + wave
    );

    ALBEDO += vec3(0.18,0.24,0.28) * fresnel;

    ROUGHNESS = 0.2;
    METALLIC = 0.05;
    SPECULAR = 0.65;
    ALPHA = 0.86;
}
"""

    var mat = ShaderMaterial.new()
    mat.shader = shader

    lake.material_override = mat
    lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(lake)

func create_grass():
    var grass_mesh = ArrayMesh.new()

    var vertices = PackedVector3Array([
        Vector3(-0.075,0,0),
        Vector3(0.075,0,0),
        Vector3(0.045,0.42,0),

        Vector3(0,0,-0.075),
        Vector3(0,0,0.075),
        Vector3(0.03,0.38,0.025),

        Vector3(-0.06,0,-0.06),
        Vector3(0.06,0,0.06),
        Vector3(-0.04,0.32,0.04)
    ])

    var normals = PackedVector3Array()

    for i in range(vertices.size()):
        normals.append(Vector3.UP)

    var arrays = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals

    grass_mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    var grass_material = StandardMaterial3D.new()

    grass_material.albedo_color = Color("#526c30")
    grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    grass_material.roughness = 1.0
    grass_material.vertex_color_use_as_albedo = true

    grass_mesh.surface_set_material(0,grass_material)

    var grass_rng = RandomNumberGenerator.new()
    grass_rng.seed = 9417

    var transforms: Array[Transform3D] = []

    for i in range(24000):
        var x = grass_rng.randf_range(-65,65)
        var z = grass_rng.randf_range(-65,65)

        var h = terrain_height(x,z)

        if x > 20.0 and h < water_level + 0.6:
            continue

        var patch = detail_noise.get_noise_2d(
            x * 0.55,
            z * 0.55
        )

        if patch < -0.15:
            continue

        var angle = grass_rng.randf_range(0,TAU)
        var scale_value = grass_rng.randf_range(0.55,1.4)

        var basis = Basis(Vector3.UP,angle)
        basis = basis.scaled(Vector3.ONE * scale_value)

        var transform = Transform3D(
            basis,
            Vector3(x,h - 0.025,z)
        )

        transforms.append(transform)

    var multi = MultiMesh.new()

    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = grass_mesh
    multi.instance_count = transforms.size()

    for i in range(transforms.size()):
        multi.set_instance_transform(
            i,
            transforms[i]
        )

    var grass = MultiMeshInstance3D.new()
    grass.multimesh = multi
    grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    add_child(grass)

# DARK FOREST ALPHA 0.2.2

var pine_models: Array[ArrayMesh] = []
var forest_rng := RandomNumberGenerator.new()
var forest_updated := false

func _physics_process(delta):
    super._physics_process(delta)

    if not forest_updated:
        forest_updated = true
        upgrade_forest()

    hud.text = "DARK FOREST  |  ALPHA 0.2.2\n"
    hud.text += "Древесина: " + str(wood) + "\n"
    hud.text += "FPS: " + str(
        Engine.get_frames_per_second()
    )

func upgrade_forest():
    forest_rng.seed = 98241

    for i in range(5):
        pine_models.append(build_pine(i))

    var bark_mat = create_bark_material()

    for tree in get_tree().get_nodes_in_group("trees"):
        var trunk_height := 7.0

        for part in tree.get_children():
            if part is MeshInstance3D:
                if part.mesh is CylinderMesh:
                    if part.mesh.top_radius > 0.0:
                        trunk_height = part.mesh.height
                        part.material_override = bark_mat
                    else:
                        part.queue_free()

        var crown = MeshInstance3D.new()

        var model_id = forest_rng.randi_range(
            0,
            pine_models.size() - 1
        )

        crown.mesh = pine_models[model_id]

        var width = forest_rng.randf_range(0.78,1.22)

        crown.scale = Vector3(
            width,
            trunk_height / 7.0,
            width
        )

        crown.rotation.y = forest_rng.randf_range(
            0.0,
            TAU
        )

        crown.position.y = 0.0
        tree.add_child(crown)

    upgrade_grass()

func build_pine(model_id: int) -> ArrayMesh:
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var random = RandomNumberGenerator.new()
    random.seed = 7621 + model_id * 189

    var dark = Color("#143525")
    var middle = Color("#215238")
    var bright = Color("#47734a")

    var levels = random.randi_range(9,12)

    for level in range(levels):
        var t = float(level) / float(levels - 1)

        var y = 2.15 + t * 5.75

        var length_base = lerpf(
            2.15,
            0.28,
            t
        )

        var branches = random.randi_range(6,9)

        var offset = random.randf_range(0.0,TAU)

        for j in range(branches):
            var angle = TAU * float(j) / float(branches)
            angle += offset
            angle += random.randf_range(-0.16,0.16)

            var forward = Vector3(
                cos(angle),
                0,
                sin(angle)
            )

            var sideways = Vector3(
                -sin(angle),
                0,
                cos(angle)
            )

            var length_branch = length_base * random.randf_range(
                0.75,
                1.15
            )

            var origin = Vector3(
                0,
                y + random.randf_range(-0.14,0.14),
                0
            )

            var tip = origin + forward * length_branch

            tip.y -= length_branch * random.randf_range(
                0.18,
                0.42
            )

            var color = dark.lerp(
                middle,
                random.randf_range(0.2,1.0)
            )

            color = color.lerp(
                bright,
                t * 0.45
            )

            var width = length_branch * 0.25

            pine_branch(
                st,
                origin,
                tip,
                sideways,
                width,
                color
            )

            for side_sign in [-1.0,1.0]:
                var start = origin.lerp(tip,0.32)

                var end = origin.lerp(tip,0.78)

                end += sideways * side_sign * length_branch * random.randf_range(
                    0.28,
                    0.46
                )

                end.y -= length_branch * 0.12

                var side_color = color.lightened(
                    random.randf_range(0.0,0.08)
                )

                pine_branch(
                    st,
                    start,
                    end,
                    sideways,
                    width * 0.58,
                    side_color
                )

    # Верхушка дерева

    for i in range(7):
        var angle = TAU * float(i) / 7.0

        var direction = Vector3(
            cos(angle),
            0,
            sin(angle)
        )

        var sideways = Vector3(
            -sin(angle),
            0,
            cos(angle)
        )

        var base = Vector3(0,7.65,0)

        var tip = Vector3(0,8.65,0)
        tip += direction * 0.12

        pine_branch(
            st,
            base + direction * 0.32,
            tip,
            sideways,
            0.18,
            middle
        )

    var result = st.commit()

    var mat = StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.roughness = 0.95

    result.surface_set_material(0,mat)

    return result

func pine_branch(
    st: SurfaceTool,
    start: Vector3,
    tip: Vector3,
    side: Vector3,
    width: float,
    color: Color
):
    var center = start.lerp(tip,0.5)

    var left = center - side * width
    var right = center + side * width

    var top = center + Vector3.UP * width * 0.65
    var bottom = center - Vector3.UP * width * 0.42

    var upper_color = color.lightened(0.06)
    var lower_color = color.darkened(0.16)

    pine_triangle(st,start,left,top,upper_color,center)
    pine_triangle(st,left,tip,top,color,center)
    pine_triangle(st,tip,right,top,upper_color,center)
    pine_triangle(st,right,start,top,color,center)

    pine_triangle(st,start,bottom,left,lower_color,center)
    pine_triangle(st,left,bottom,tip,lower_color,center)
    pine_triangle(st,tip,bottom,right,lower_color,center)
    pine_triangle(st,right,bottom,start,lower_color,center)

func pine_triangle(
    st: SurfaceTool,
    a: Vector3,
    b: Vector3,
    c: Vector3,
    color: Color,
    center: Vector3
):
    var normal = (c - a).cross(b - a).normalized()

    var middle = (a + b + c) / 3.0

    if normal.dot(middle - center) < 0.0:
        var temp = b
        b = c
        c = temp
        normal = -normal

    st.set_color(color)
    st.set_normal(normal)
    st.add_vertex(a)

    st.set_color(color)
    st.set_normal(normal)
    st.add_vertex(b)

    st.set_color(color)
    st.set_normal(normal)
    st.add_vertex(c)

func create_bark_material():
    var shader = Shader.new()

    shader.code = """
shader_type spatial;

varying vec3 local_pos;

void vertex() {
    local_pos = VERTEX;
}

void fragment() {
    float angle = atan(
        local_pos.z,
        local_pos.x
    );

    float lines = sin(
        angle * 37.0 +
        sin(local_pos.y * 3.0) * 0.6
    );

    float detail = sin(
        angle * 83.0 +
        local_pos.y * 1.6
    );

    float variation =
        lines * 0.18 +
        detail * 0.09;

    vec3 dark_bark = vec3(
        0.075,
        0.035,
        0.018
    );

    vec3 light_bark = vec3(
        0.24,
        0.125,
        0.065
    );

    ALBEDO = mix(
        dark_bark,
        light_bark,
        clamp(0.48 + variation,0.0,1.0)
    );

    ROUGHNESS = 0.98;
}
"""

    var mat = ShaderMaterial.new()
    mat.shader = shader

    return mat

func upgrade_grass():
    var shader = Shader.new()

    shader.code = """
shader_type spatial;
render_mode cull_disabled;

varying float blade_height;
varying float shade;

void vertex() {
    vec3 world = (
        MODEL_MATRIX * vec4(VERTEX,1.0)
    ).xyz;

    blade_height = clamp(
        VERTEX.y / 0.42,
        0.0,
        1.0
    );

    VERTEX.x *= 0.46;
    VERTEX.z *= 0.46;

    float wind = sin(
        world.x * 0.55 +
        world.z * 0.35 +
        TIME * 1.7
    );

    float breeze = cos(
        world.z * 0.8 +
        TIME * 1.1
    );

    VERTEX.x += (
        wind * 0.07 +
        breeze * 0.025
    ) * blade_height;

    VERTEX.z += wind * 0.035 * blade_height;

    shade = 0.5 + 0.5 * sin(
        world.x * 2.3 +
        world.z * 1.8
    );
}

void fragment() {
    vec3 root_color = vec3(
        0.035,
        0.085,
        0.018
    );

    vec3 tip_color = vec3(
        0.20,
        0.32,
        0.065
    );

    vec3 grass_color = mix(
        root_color,
        tip_color,
        blade_height
    );

    ALBEDO = grass_color * (
        0.8 + shade * 0.3
    );

    NORMAL = normalize(
        (VIEW_MATRIX * vec4(
            0.0,1.0,0.0,0.0
        )).xyz
    );

    ROUGHNESS = 1.0;
    SPECULAR = 0.1;
}
"""

    var mat = ShaderMaterial.new()
    mat.shader = shader

    for child in get_children():
        if child is MultiMeshInstance3D:
            child.material_override = mat
# DARK FOREST - OPTIMIZATION 0.2.3

var lod_initialized := false
var lod_timer := 0.0
var lod_trees: Array = []
var distant_pine: ArrayMesh

func _process(delta):
    if not forest_updated:
        return

    if not lod_initialized:
        lod_initialized = true
        initialize_lod()

    lod_timer -= delta

    if lod_timer <= 0.0:
        lod_timer = 0.35
        update_tree_lod()

    hud.text = "DARK FOREST  |  ALPHA 0.2.3\n"
    hud.text += "Древесина: " + str(wood) + "\n"
    hud.text += "FPS: " + str(
        Engine.get_frames_per_second()
    )

func initialize_lod():
    distant_pine = build_distant_pine()

    for tree in get_tree().get_nodes_in_group("trees"):
        for part in tree.get_children():
            if part is MeshInstance3D:
                if part.mesh is ArrayMesh:
                    if pine_models.has(part.mesh):
                        var original_mesh = part.mesh

                        # Крона располагается ниже
                        part.scale.y *= 0.80

                        lod_trees.append({
                            "tree": tree,
                            "crown": part,
                            "model": original_mesh
                        })

    for child in get_children():
        if child is DirectionalLight3D:
            child.directional_shadow_max_distance = 28.0
            child.light_energy = 1.15

    improve_grass_lighting()

func update_tree_lod():
    if not is_instance_valid(player):
        return

    var player_pos = player.global_position

    for i in range(lod_trees.size() - 1,-1,-1):
        var data = lod_trees[i]

        if not is_instance_valid(data["tree"]):
            lod_trees.remove_at(i)
            continue

        if not is_instance_valid(data["crown"]):
            lod_trees.remove_at(i)
            continue

        var tree = data["tree"]
        var crown = data["crown"]

        var distance_sq = player_pos.distance_squared_to(
            tree.global_position
        )

        if distance_sq > 95.0 * 95.0:
            for part in tree.get_children():
                if part is MeshInstance3D:
                    part.visible = false

        elif distance_sq > 30.0 * 30.0:
            for part in tree.get_children():
                if part is MeshInstance3D:
                    part.visible = true

            if crown.mesh != distant_pine:
                crown.mesh = distant_pine

            crown.cast_shadow = (
                GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            )

        else:
            for part in tree.get_children():
                if part is MeshInstance3D:
                    part.visible = true

            if crown.mesh != data["model"]:
                crown.mesh = data["model"]

            crown.cast_shadow = (
                GeometryInstance3D.SHADOW_CASTING_SETTING_ON
            )

func build_distant_pine() -> ArrayMesh:
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var random = RandomNumberGenerator.new()
    random.seed = 7124

    for level in range(8):
        var t = float(level) / 7.0
        var y = 2.0 + t * 5.8
        var radius = lerpf(2.05,0.35,t)

        for j in range(7):
            var angle = TAU * float(j) / 7.0
            angle += level * 0.73

            var forward = Vector3(
                cos(angle),
                0,
                sin(angle)
            )

            var side = Vector3(
                -sin(angle),
                0,
                cos(angle)
            )

            var origin = Vector3(0,y,0)

            var tip = origin + forward * radius
            tip.y -= radius * 0.32

            var center = origin.lerp(tip,0.52)

            var left = center - side * radius * 0.44
            var right = center + side * radius * 0.44

            var top = center + Vector3.UP * 0.42

            var color = Color("#193e28").lerp(
                Color("#3d6841"),
                random.randf_range(0.1,0.9)
            )

            pine_triangle(
                st,origin,left,top,color,center
            )

            pine_triangle(
                st,left,tip,top,color,center
            )

            pine_triangle(
                st,tip,right,top,color,center
            )

            pine_triangle(
                st,right,origin,top,color,center
            )

    var result = st.commit()

    var mat = StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.roughness = 1.0

    result.surface_set_material(0,mat)

    return result

func improve_grass_lighting():
    var shader = Shader.new()

    shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

varying float height_factor;
varying float variation;

void vertex() {
    vec3 world = (
        MODEL_MATRIX * vec4(VERTEX,1.0)
    ).xyz;

    height_factor = clamp(
        VERTEX.y / 0.42,
        0.0,
        1.0
    );

    VERTEX.x *= 0.52;
    VERTEX.z *= 0.52;
    VERTEX.y *= 0.78;

    float wind = sin(
        world.x * 0.6 +
        world.z * 0.4 +
        TIME * 1.5
    );

    VERTEX.x += wind * 0.055 * height_factor;
    VERTEX.z += wind * 0.025 * height_factor;

    variation = 0.5 + 0.5 * sin(
        world.x * 2.1 +
        world.z * 1.4
    );
}

void fragment() {
    vec3 bottom = vec3(
        0.055,
        0.105,
        0.025
    );

    vec3 top = vec3(
        0.26,
        0.38,
        0.085
    );

    vec3 grass = mix(
        bottom,
        top,
        height_factor
    );

    ALBEDO = grass * (
        0.75 + variation * 0.35
    );
}
"""

    var grass_mat = ShaderMaterial.new()
    grass_mat.shader = shader

    for child in get_children():
        if child is MultiMeshInstance3D:
            child.material_override = grass_mat
# DARK FOREST ALPHA 0.3
# AXE AND TREE FALLING

var axe_root: Node3D
var axe_busy := false
var axe_hint: Label
var axe_rest := Vector3(0.33,-0.29,-0.58)
var axe_rotation := Vector3(-12,0,-14)
var hint_timer := 0.0

func create_ui():
    super.create_ui()

    create_axe()

    axe_hint = Label.new()
    axe_hint.text = ""
    axe_hint.add_theme_font_size_override(
        "font_size",23
    )

    axe_hint.add_theme_color_override(
        "font_color",
        Color("#ffe5ad")
    )

    axe_hint.add_theme_constant_override(
        "outline_size",5
    )

    axe_hint.add_theme_color_override(
        "font_outline_color",
        Color.BLACK
    )

    var screen = get_viewport().get_visible_rect().size

    axe_hint.size = Vector2(500,50)

    axe_hint.position = Vector2(
        screen.x / 2.0 - 250,
        screen.y / 2.0 + 45
    )

    axe_hint.horizontal_alignment = (
        HORIZONTAL_ALIGNMENT_CENTER
    )

    axe_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

    hud.get_parent().add_child(axe_hint)

    var timer = Timer.new()
    timer.wait_time = 0.1
    timer.timeout.connect(update_axe_hint)
    add_child(timer)
    timer.start()

func axe_material(
    color: Color,
    metal: float = 0.0,
    rough: float = 0.8
):
    var mat = StandardMaterial3D.new()

    mat.albedo_color = color
    mat.metallic = metal
    mat.roughness = rough

    return mat

func axe_box(
    parent: Node3D,
    dimensions: Vector3,
    pos: Vector3,
    mat: Material
):
    var visual = MeshInstance3D.new()
    var box = BoxMesh.new()

    box.size = dimensions

    visual.mesh = box
    visual.position = pos
    visual.material_override = mat

    visual.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    parent.add_child(visual)

    return visual

func create_axe():
    axe_root = Node3D.new()
    axe_root.name = "SurvivalAxe"

    camera.add_child(axe_root)

    axe_root.position = axe_rest
    axe_root.rotation_degrees = axe_rotation

    var handle_mat = axe_material(
        Color("#90562e")
    )

    var metal_mat = axe_material(
        Color("#697681"),
        0.68,
        0.38
    )

    var edge_mat = axe_material(
        Color("#c4d0d8"),
        0.76,
        0.25
    )

    var grip_mat = axe_material(
        Color("#30241e")
    )

    var sleeve_mat = axe_material(
        Color("#354437")
    )

    var glove_mat = axe_material(
        Color("#49382c")
    )

    # Wooden handle

    var handle = MeshInstance3D.new()
    var cylinder = CylinderMesh.new()

    cylinder.top_radius = 0.019
    cylinder.bottom_radius = 0.025
    cylinder.height = 0.65
    cylinder.radial_segments = 12

    handle.mesh = cylinder
    handle.position = Vector3(0,0.14,0)
    handle.material_override = handle_mat

    handle.cast_shadow = (
        GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    )

    axe_root.add_child(handle)

    # Handle grip

    axe_box(
        axe_root,
        Vector3(0.052,0.19,0.052),
        Vector3(0,-0.045,0),
        grip_mat
    )

    # Steel axe head

    axe_box(
        axe_root,
        Vector3(0.085,0.105,0.09),
        Vector3(0,0.39,0),
        metal_mat
    )

    var blade = axe_box(
        axe_root,
        Vector3(0.16,0.12,0.052),
        Vector3(-0.105,0.385,0),
        metal_mat
    )

    blade.rotation_degrees.z = 5.0

    # Cutting edge

    var edge = axe_box(
        axe_root,
        Vector3(0.03,0.155,0.018),
        Vector3(-0.19,0.392,0),
        edge_mat
    )

    edge.rotation_degrees.z = 5.0

    # Metal rear

    axe_box(
        axe_root,
        Vector3(0.075,0.085,0.075),
        Vector3(0.063,0.39,0),
        metal_mat
    )

    # Glove

    axe_box(
        axe_root,
        Vector3(0.095,0.105,0.105),
        Vector3(0.015,-0.015,0.015),
        glove_mat
    )

    # Fingers

    for i in range(4):
        axe_box(
            axe_root,
            Vector3(0.065,0.018,0.038),
            Vector3(
                -0.018,
                0.022 - i * 0.023,
                -0.027
            ),
            glove_mat
        )

    # Thumb

    var thumb = axe_box(
        axe_root,
        Vector3(0.035,0.065,0.045),
        Vector3(-0.034,0.015,0.025),
        glove_mat
    )

    thumb.rotation_degrees.z = -24.0

    # Sleeve

    var sleeve = axe_box(
        axe_root,
        Vector3(0.13,0.145,0.4),
        Vector3(0.075,-0.105,0.215),
        sleeve_mat
    )

    sleeve.rotation_degrees.x = 22.0
    sleeve.rotation_degrees.y = 12.0

func update_axe_hint():
    if hint_timer > 0.0:
        hint_timer -= 0.1
        return

    if not is_instance_valid(ray):
        return

    if ray.is_colliding():
        var target = ray.get_collider()

        if target and target.is_in_group("trees"):
            var hp = int(target.get_meta("hp"))

            axe_hint.text = (
                "ДЕРЕВО | Осталось ударов: "
                + str(hp)
            )

            return

    axe_hint.text = ""

func chop_tree():
    if axe_busy:
        return

    if not is_instance_valid(axe_root):
        return

    axe_busy = true

    var swing = create_tween()

    swing.set_trans(Tween.TRANS_QUAD)
    swing.set_ease(Tween.EASE_OUT)

    # Raise axe

    swing.tween_property(
        axe_root,
        "rotation_degrees",
        Vector3(24,12,-32),
        0.16
    )

    swing.parallel().tween_property(
        axe_root,
        "position",
        Vector3(0.39,-0.19,-0.48),        0.16
    )

    # Strike

    swing.tween_property(
        axe_root,
        "rotation_degrees",
        Vector3(-64,-12,16),
        0.13
    )

    swing.parallel().tween_property(
        axe_root,
        "position",
        Vector3(0.17,-0.21,-0.72),
        0.13
    )

    swing.tween_callback(apply_axe_hit)

    # Return axe

    swing.tween_property(
        axe_root,
        "rotation_degrees",
        axe_rotation,
        0.23
    )

    swing.parallel().tween_property(
        axe_root,
        "position",
        axe_rest,
        0.23
    )

    swing.tween_callback(finish_axe_swing)

func finish_axe_swing():
    axe_busy = false

func apply_axe_hit():
    ray.force_raycast_update()

    if not ray.is_colliding():
        return

    var target = ray.get_collider()

    if not target:
        return

    if not target.is_in_group("trees"):
        return

    var hit_point = ray.get_collision_point()

    create_wood_chips(hit_point)

    var hp = int(target.get_meta("hp"))
    hp -= 1

    target.set_meta("hp",hp)

    if hp <= 0:
        wood += 4

        axe_hint.text = "+4 ДРЕВЕСИНЫ"
        hint_timer = 1.5

        fall_tree(target)

    else:
        axe_hint.text = (
            "ДЕРЕВО | Осталось ударов: "
            + str(hp)
        )

func create_wood_chips(point: Vector3):
    var chip_mat = axe_material(
        Color("#c49155")
    )

    var chip_mesh = BoxMesh.new()

    chip_mesh.size = Vector3(
        0.023,
        0.055,
        0.014
    )

    for i in range(10):
        var chip = MeshInstance3D.new()

        chip.mesh = chip_mesh
        chip.material_override = chip_mat

        chip.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        add_child(chip)

        chip.global_position = point

        chip.rotation = Vector3(
            randf() * TAU,
            randf() * TAU,
            randf() * TAU
        )

        var offset = Vector3(
            randf_range(-0.48,0.48),
            randf_range(0.12,0.45),
            randf_range(-0.48,0.48)
        )

        var animation = create_tween()

        animation.tween_property(
            chip,
            "global_position",
            point + offset,
            0.18
        )

        animation.parallel().tween_property(
            chip,
            "rotation",
            chip.rotation + Vector3(3,4,2),
            0.18
        )

        var end_point = point + offset * 1.5
        end_point.y -= 0.85

        animation.tween_property(
            chip,
            "global_position",
            end_point,
            0.32
        )

        animation.parallel().tween_property(
            chip,
            "scale",
            Vector3.ZERO,
            0.32
        )

        animation.tween_callback(chip.queue_free)

func fall_tree(tree: StaticBody3D):
    tree.remove_from_group("trees")

    for part in tree.get_children():
        if part is CollisionShape3D:
            part.set_deferred("disabled",true)

    var direction = (
        tree.global_position -
        player.global_position
    )

    direction.y = 0.0

    if direction.length() < 0.01:
        direction = Vector3.FORWARD

    direction = direction.normalized()

    var axis = Vector3.UP.cross(
        direction
    ).normalized()

    var fall_rotation = Quaternion(
        axis,
        deg_to_rad(88.0)
    )

    var tree_pos = tree.position

    var animation = create_tween()

    animation.set_trans(Tween.TRANS_QUAD)
    animation.set_ease(Tween.EASE_IN)

    animation.tween_property(
        tree,
        "quaternion",
        fall_rotation,
        1.65
    )

    animation.tween_interval(0.65)

    animation.tween_property(
        tree,
        "position",
        tree_pos + Vector3(0,-4,0),
        1.4
    )

    animation.tween_callback(tree.queue_free)

# END OF ALPHA 0.3
