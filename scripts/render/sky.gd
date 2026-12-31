extends Node3D
## Céu, sol, períodos do dia e chuva.

const Fire := preload("res://scripts/vfx/fire.gd")
const TIMES := ["Ciclo", "Dia", "Pôr do sol", "Noite"]
const DAY_LENGTH := 420.0

var sun := DirectionalLight3D.new()
var env := Environment.new()
var material := ProceduralSkyMaterial.new()
var clock := 0.2
var choice := 0
var raining := false
var night := 0.0
var _rain: CPUParticles3D
var _flash := 0.0

func _ready() -> void:
	var sky := Sky.new()
	sky.sky_material = material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_opacity = 0.75
	add_child(sun)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.025, 0.9, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.82, 0.95, 0.45)
	drop.material = mat
	_rain = CPUParticles3D.new()
	_rain.mesh = drop
	_rain.amount = 700
	_rain.lifetime = 0.8
	_rain.local_coords = false
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(22, 1, 22)
	_rain.direction = Vector3.DOWN
	_rain.spread = 2.0
	_rain.initial_velocity_min = 24.0
	_rain.initial_velocity_max = 30.0
	_rain.emitting = false
	add_child(_rain)

func update(delta: float, around: Vector3) -> void:
	if choice == 0:
		clock = fmod(clock + delta / DAY_LENGTH, 1.0)
	else:
		clock = [0.0, 0.25, 0.492, 0.75][choice]
	var height := sin(clock * TAU)
	var day := clampf(height * 2.5 + 0.5, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(height) * 3.0, 0.0, 1.0)
	night = 1.0 - day
	var cloud := 0.55 if raining else 0.0
	sun.rotation = Vector3(-maxf(0.25, absf(height)) * 1.2, clock * TAU * 0.5, 0)
	sun.light_energy = lerpf(0.25, 0.85, day) * (1.0 - cloud * 0.6)
	sun.light_color = Color(0.55, 0.65, 1.0).lerp(Color(1.0, 0.9, 0.76), day).lerp(Color(1.0, 0.6, 0.35), dusk * 0.6)
	var grey := Color(0.36, 0.39, 0.45) * (0.25 + day * 0.75)
	var top := Color(0.03, 0.05, 0.12).lerp(Color(0.25, 0.48, 0.85), day).lerp(grey, cloud)
	var horizon := Color(0.1, 0.13, 0.24).lerp(Color(0.66, 0.79, 0.93), day).lerp(Color(0.95, 0.55, 0.35), dusk * 0.7).lerp(grey, cloud)
	material.sky_top_color = top
	material.sky_horizon_color = horizon
	material.ground_horizon_color = horizon
	material.ground_bottom_color = top
	env.ambient_light_color = Color(0.48, 0.54, 0.8).lerp(Color(0.66, 0.68, 0.76), day)
	env.ambient_light_energy = 0.6
	# Gradação de cor: quente no entardecer, fria à noite, lavada na chuva.
	env.adjustment_saturation = 0.82 if raining else lerpf(0.95, 1.12, day) + dusk * 0.1
	env.adjustment_contrast = 1.04 + dusk * 0.05 + night * 0.04
	_flash = maxf(0.0, _flash - delta * 6.0)
	if raining and randf() < delta / 14.0:
		_flash = 1.0
	env.ambient_light_energy += _flash * 2.0
	env.fog_light_color = horizon
	env.fog_depth_begin = 45.0 if raining else 120.0
	env.fog_depth_end = 260.0 if raining else 450.0
	_rain.emitting = raining
	_rain.global_position = around + Vector3(0, 16, 0)
