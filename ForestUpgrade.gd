extends "res://Survival.gd"

# DARK FOREST SURVIVAL
# ALPHA 0.5.1
# Mobile graphics upgrade

var forest_fixed := false
var grass_fixed := false
var optimization_timer := 0.0

func _ready():
    super._ready()

    Engine.max_fps = 60

    camera.far = 120.0

    if sun_light != null:
        sun_light.directional_shadow_max_distance = 22.0
        sun_light.directional_shadow_mode = \
            DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

    if world_env != null:
        var env = world_env.environment

        if env != null:
            env.fog_enabled = true
            env.fog_density = 0.008

func _process(delta: float):
    super._process(delta)

    hud.text = hud.text.replace(
        "ALPHA 0.4",
        "ALPHA 0.5.1"
    )

    if not lod_trees.is_empty():
        if not forest_fixed:
            repair_tree_trunks()
            forest_fixed = true

        if not grass_fixed:
            improve_mobile_grass()
            grass_fixed = true

    optimization_timer += delta

    if optimization_timer >= 0.4:
        optimization_timer = 0.0
        optimize_forest_mobile()

func repair_tree_trunks():

    for entry in lod_trees:

        var tree = entry["tree"]

        if not is_instance_valid(tree):
            continue

        for part in tree.get_children():

            if not part is MeshInstance3D:
                continue

            if not part.mesh is CylinderMesh:
                continue

            var old_height: float = \
                part.mesh.height * part.scale.y

            part.scale.y *= 0.82
            part.position.y -= old_height * 0.09

            part.cast_shadow = \
                GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func optimize_forest_mobile():

    if not is_instance_valid(player):
        return

    for entry in lod_trees:

        var tree = entry["tree"]
        var crown = entry["crown"]

        if not is_instance_valid(tree):
            continue

        if not is_instance_valid(crown):
            continue

        var distance_sq: float = \
            player.global_position.distance_squared_to(
                tree.global_position
            )

        if distance_sq > 8100.0:

            for part in tree.get_children():

                if part is MeshInstance3D:
                    part.visible = false

            continue

        for part in tree.get_children():

            if not part is MeshInstance3D:
                continue

            part.visible = true

            if distance_sq > 400.0:

                part.cast_shadow = \
                    GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

            else:

                part.cast_shadow = \
                    GeometryInstance3D.SHADOW_CASTING_SETTING_ON

        if distance_sq > 625.0:

            if distant_pine != null:
                crown.mesh = distant_pine

        else:

            crown.mesh = entry["model"]

func improve_mobile_grass():

    var shader = Shader.new()

    shader.code = """
shader_type spatial;

render_mode cull_disabled, unshaded;

varying float blade_height;
varying float variation;

void vertex() {

    float h = clamp(VERTEX.y * 2.5, 0.0, 1.0);

    blade_height = h;

    vec3 world = MODEL_MATRIX[3].xyz;

    variation = fract(
        sin(
            dot(world.xz, vec2(12.9898,78.233))
        ) * 43758.5453
    );

    float wind = sin(
        TIME * 1.8 +
        world.x * 0.55 +
        world.z * 0.38
    );

    VERTEX.x *= 0.85;
    VERTEX.z *= 0.85;

    VERTEX.y *= 0.65;

    VERTEX.x += wind * 0.035 * h;
    VERTEX.z += wind * 0.018 * h;
}

void fragment() {

    vec3 bottom = vec3(
        0.065,
        0.135,
        0.035
    );

    vec3 top = vec3(
        0.255,
        0.410,
        0.110
    );

    vec3 color = mix(
        bottom,
        top,
        blade_height
    );

    color *= mix(
        0.80,
        1.15,
        variation
    );

    ALBEDO = color;
}
"""

    var grass_material = ShaderMaterial.new()

    grass_material.shader = shader

    for child in get_children():

        if child is MultiMeshInstance3D:

            child.material_override = grass_material

            child.cast_shadow = \
                GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func update_campfires():

    var t: float = Time.get_ticks_msec() * 0.001

    var daylight: float = clampf(
        sin((day_time - 6.0) / 24.0 * TAU),
        0.0,
        1.0
    )

    for cf in campfires:

        var light = cf["light"]
        var flame = cf["flame"]

        if not is_instance_valid(light):
            continue

        if not is_instance_valid(flame):
            continue

        var flicker: float = \
            sin(t * 8.0) * 0.08 + \
            sin(t * 13.0) * 0.04

        var energy: float = lerpf(
            1.65,
            0.20,
            daylight
        )

        light.light_energy = energy + flicker

        light.omni_range = lerpf(
            7.5,
            3.0,
            daylight
        )

        light.light_color = Color("#ff8938")

        light.shadow_enabled = false

        if is_instance_valid(player):

            var distance: float = \
                player.global_position.distance_to(
                    light.global_position
                )

            light.visible = distance < 20.0

        flame.scale = Vector3(
            0.90 + sin(t * 5.0) * 0.08,
            0.90 + sin(t * 9.0) * 0.16,
            0.90 + sin(t * 6.0) * 0.08
        )

        flame.rotation.y = t * 0.65

# END OF ALPHA 0.5.1
