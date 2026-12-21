extends "res://ForestUpgrade.gd"

# DARK FOREST SURVIVAL
# ALPHA 0.5.2
# Real texture system

var real_materials_ready := false

var real_bark: StandardMaterial3D
var real_rock: StandardMaterial3D

func _ready():
    super._ready()

    real_bark = make_real_material(
        "bark",
        1.5,
        3.0
    )

    real_rock = make_real_material(
        "rock",
        2.0,
        1.5
    )

    apply_real_ground()
    apply_real_rocks()

    if world_env != null:

        var env = world_env.environment

        if env != null:
            env.tonemap_exposure = 0.85
            env.fog_density = 0.006

func _process(delta: float):
    super._process(delta)

    hud.text = hud.text.replace(
        "ALPHA 0.5.1",
        "ALPHA 0.5.2"
    )

    if not real_materials_ready:

        if not lod_trees.is_empty():

            apply_real_trees()
            hide_old_grass()

            real_materials_ready = true

func get_real_texture(
    filename: String
) -> Texture2D:

    var path = "res://textures/" + filename + ".jpg"

    if ResourceLoader.exists(path):
        return load(path) as Texture2D

    return null

func make_real_material(
    filename: String,
    repeat_x: float,
    repeat_y: float
) -> StandardMaterial3D:

    var mat = StandardMaterial3D.new()

    var color_texture = get_real_texture(
        filename
    )

    var normal_texture = get_real_texture(
        filename + "_normal"
    )

    if color_texture != null:

        mat.albedo_texture = color_texture

    else:

        mat.albedo_color = Color(
            0.35,
            0.30,
            0.23
        )

    mat.uv1_scale = Vector3(
        repeat_x,
        repeat_y,
        1.0
    )

    mat.texture_filter = \
        BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

    mat.texture_repeat = true

    mat.roughness = 0.95
    mat.metallic = 0.0

    if normal_texture != null:

        mat.normal_enabled = true
        mat.normal_texture = normal_texture
        mat.normal_scale = 0.65

    return mat

func apply_real_trees():

    for entry in lod_trees:

        var tree = entry["tree"]

        if not is_instance_valid(tree):
            continue

        for part in tree.get_children():

            if not part is MeshInstance3D:
                continue

            if part.mesh is CylinderMesh:

                part.material_override = real_bark

func apply_real_rocks():

    for child in get_children():

        if not child is MeshInstance3D:
            continue

        if child.mesh is SphereMesh:

            child.material_override = real_rock

func hide_old_grass():

    for child in get_children():

        if child is MultiMeshInstance3D:

            child.visible = false

func apply_real_ground():

    var earth = get_real_texture("ground")
    var green = get_real_texture("grass")

    if earth == null:
        push_warning("Ground texture missing")
        return

    if green == null:
        green = earth

    var shader = Shader.new()

    shader.code = """
shader_type spatial;

render_mode diffuse_burley;

uniform sampler2D earth_tex :
    source_color, repeat_enable, filter_linear_mipmap;

uniform sampler2D grass_tex :
    source_color, repeat_enable, filter_linear_mipmap;

varying vec3 world_position;

void vertex() {

    world_position = (
        MODEL_MATRIX * vec4(VERTEX, 1.0)
    ).xyz;
}

void fragment() {

    vec2 uv = world_position.xz;

    vec3 earth = texture(
        earth_tex,
        uv * 0.38
    ).rgb;

    vec3 grass = texture(
        grass_tex,
        uv * 0.32
    ).rgb;

    float blend = 0.53;

    blend += sin(
        uv.x * 0.27 +
        uv.y * 0.13
    ) * 0.20;

    blend += sin(
        uv.y * 0.43 -
        uv.x * 0.14
    ) * 0.16;

    blend += sin(
        uv.x * 0.78
    ) * 0.07;

    blend = clamp(
        blend,
        0.05,
        0.95
    );

    vec3 ground = mix(
        earth,
        grass,
        blend
    );

    float shore = 1.0 - smoothstep(
        -0.55,
        0.65,
        world_position.y
    );

    shore *= smoothstep(
        20.0,
        35.0,
        world_position.x
    );

    vec3 sand = mix(
        earth,
        vec3(0.48, 0.38, 0.23),
        0.65
    );

    ground = mix(
        ground,
        sand,
        shore
    );

    ALBEDO = ground * 0.88;

    ROUGHNESS = 0.96;

    METALLIC = 0.0;
}
"""

    var mat = ShaderMaterial.new()

    mat.shader = shader

    mat.set_shader_parameter(
        "earth_tex",
        earth
    )

    mat.set_shader_parameter(
        "grass_tex",
        green
    )

    var meshes = find_children(
        "*",
        "MeshInstance3D",
        true,
        false
    )

    for obj in meshes:

        if not obj is MeshInstance3D:
            continue

        if not obj.mesh is ArrayMesh:
            continue

        var bounds = obj.mesh.get_aabb()

        if bounds.size.x >= 150.0 \
        and bounds.size.z >= 150.0:

            obj.material_override = mat

# END OF ALPHA 0.5.2
