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

func _physics_process(delta):
    super._physics_process(delta)

    hud.text = "DARK FOREST  |  ALPHA 0.2.1\n"
    hud.text += "Древесина: " + str(wood) + "\n"
    hud.text += "FPS: " + str(
        Engine.get_frames_per_second()
    )
