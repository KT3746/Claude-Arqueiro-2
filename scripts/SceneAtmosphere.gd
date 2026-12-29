extends WorldEnvironment
## Monta o céu, a névoa e a luz dourada de entardecer via código — evita
## depender de um recurso Environment gigante escrito à mão no .tscn.

@export var sun: DirectionalLight3D

## Cores de cada cenário, na ordem de GameState.SCENARIO_NAMES.
const LOOKS := [
	{"top": Color(0.29, 0.42, 0.62), "horizon": Color(0.92, 0.72, 0.48), "low": Color(0.35, 0.28, 0.2),
		"fog": Color(0.85, 0.72, 0.58), "fog_density": 0.0022, "ambient": 0.55,
		"sun": Color(1.0, 0.86, 0.68), "sun_energy": 1.3, "ground": Color(0.3, 0.4, 0.24)},
	{"top": Color(0.03, 0.05, 0.13), "horizon": Color(0.16, 0.22, 0.38), "low": Color(0.05, 0.06, 0.1),
		"fog": Color(0.16, 0.21, 0.34), "fog_density": 0.006, "ambient": 1.0, "ambient_color": Color(0.42, 0.5, 0.72),
		"sun": Color(0.62, 0.74, 1.0), "sun_energy": 1.1, "ground": Color(0.3, 0.4, 0.33)},
	{"top": Color(0.45, 0.6, 0.78), "horizon": Color(0.86, 0.89, 0.93), "low": Color(0.6, 0.64, 0.7),
		"fog": Color(0.84, 0.88, 0.93), "fog_density": 0.009, "ambient": 0.75, "ambient_color": Color(0.8, 0.84, 0.92),
		"sun": Color(1.0, 0.95, 0.88), "sun_energy": 0.85, "ground": Color(0.86, 0.87, 0.9)},
]

func _ready() -> void:
	var look: Dictionary = LOOKS[GameState.scenario]
	var env := Environment.new()

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = look.top
	sky_material.sky_horizon_color = look.horizon
	sky_material.sky_curve = 0.15
	sky_material.ground_bottom_color = look.low
	sky_material.ground_horizon_color = look.horizon
	sky_material.sun_angle_max = 12.0
	sky_material.sun_curve = 0.15

	var sky := Sky.new()
	sky.sky_material = sky_material

	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.fog_enabled = true
	env.fog_light_color = look.fog
	env.fog_light_energy = 1.0
	env.fog_density = look.fog_density
	env.fog_sky_affect = 0.12
	env.fog_aerial_perspective = 0.35

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95

	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.2

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = look.ambient
	if look.has("ambient_color"): # a luz tirada do céu escuro/azulado apagava ou tingia tudo
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = look.ambient_color
	env.ssao_enabled = true

	environment = env

	if sun:
		sun.light_color = look.sun
		sun.light_energy = look.sun_energy
		sun.shadow_enabled = true

	# O chão é irmão deste nó nas duas cenas; cópia do material para não mudar o original.
	var ground: MeshInstance3D = get_node_or_null("../Ground/GroundMesh")
	if ground:
		var mat: StandardMaterial3D = ground.get_surface_override_material(0).duplicate()
		mat.albedo_color = look.ground
		mat.albedo_texture = _ground_texture()
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * 0.09
		ground.set_surface_override_material(0, mat)

## Manchas de grama/neve: sem textura o chão era uma cor só e não dava para
## sentir distância nem movimento.
func _ground_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var gray: Image = noise.get_seamless_image(128, 128)
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var v: float = lerpf(0.68, 1.0, gray.get_pixel(x, y).r)
			img.set_pixel(x, y, Color(v, v, v * 0.97))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
