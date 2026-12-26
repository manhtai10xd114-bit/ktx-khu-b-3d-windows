extends Node3D

## Main Scene Controller for KTX Khu B DHQG-HCM 3D (Windows Native Forward+ PBR & Bloom)
## Zero web-game clutter — clean full-screen architectural visualization!

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var cam: CameraController = $Camera3D
@onready var campus: CampusBuilder = $Campus
@onready var crowd: CrowdAnimator = $Crowd
@onready var hint_bar: Label = $Overlay/HintBar

var sky_mat: ShaderMaterial
var is_day: bool = false
var is_flood: bool = false

func _ready() -> void:
	_setup_environment()
	campus.build_all()
	crowd.spawn_crowd()
	_update_hint()

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/night_sky.gdshader") as Shader
	sky_mat.set_shader_parameter("day_mix", 0.0)
	sky.sky_material = sky_mat
	env.sky = sky

	# Real Architectural Lighting: ACES Filmic Tonemap + Multi-Level HDR Bloom + SSR + SSAO!
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55

	# Multi-pass HDR Glow/Bloom for glowing cyan LED bridge & pink Lotus Pavilion!
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.85
	env.glow_strength = 1.08
	env.glow_bloom = 0.34
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.92
	env.glow_hdr_scale = 2.0
	env.set_glow_level(1, 0.28)
	env.set_glow_level(2, 0.68)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.82)
	env.set_glow_level(5, 0.45)

	# Screen-Space Reflections (SSR) + SSAO for glossy tile & water reflections!
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.35

	# Subtle atmospheric twilight depth fog
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.12, 0.20)
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.25

	world_env.environment = env

	# Soft moonlight directional key
	sun_light.light_color = Color(0.62, 0.72, 0.96)
	sun_light.light_energy = 0.38
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		match kc:
			KEY_1:
				cam.apply_preset(1)
			KEY_2:
				cam.apply_preset(2)
			KEY_3:
				cam.apply_preset(3)
			KEY_4:
				cam.apply_preset(4)
			KEY_F:
				is_flood = not is_flood
				if campus.flood_plane:
					campus.flood_plane.visible = is_flood
				_update_hint()
			KEY_N:
				is_day = not is_day
				_apply_lighting_mode()
				_update_hint()
			KEY_H:
				hint_bar.visible = not hint_bar.visible
			KEY_F11:
				var m := DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _apply_lighting_mode() -> void:
	if not world_env.environment:
		return
	var env := world_env.environment
	if is_day:
		sky_mat.set_shader_parameter("day_mix", 1.0)
		sun_light.light_color = Color(1.0, 0.96, 0.88)
		sun_light.light_energy = 1.65
		sun_light.rotation_degrees = Vector3(-52.0, 128.0, 0.0)
		env.ambient_light_energy = 0.85
		env.fog_light_color = Color(0.72, 0.82, 0.92)
		env.fog_density = 0.0007
		env.glow_intensity = 0.38
	else:
		sky_mat.set_shader_parameter("day_mix", 0.0)
		sun_light.light_color = Color(0.62, 0.72, 0.96)
		sun_light.light_energy = 0.38
		sun_light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
		env.ambient_light_energy = 0.55
		env.fog_light_color = Color(0.11, 0.12, 0.20)
		env.fog_density = 0.0014
		env.glow_intensity = 0.85

func _update_hint() -> void:
	var t_mode := "BAN NGÀY" if is_day else "BAN ĐÊM LED"
	var f_mode := " · NGẬP LỤT 1.0m" if is_flood else ""
	hint_bar.text = "  KTX KHU B ĐHQG-HCM [%s%s]   |   1: Cầu Hoa Sen LED  ·  2: Cổng Chính  ·  3: Hồ Bán Nguyệt  ·  4: Flycam   |   WASD + Chuột: Đi bộ   |   F: Ngập 1m   ·   N: Đêm/Ngày   ·   F11: Toàn màn hình   ·   H: Ẩn  " % [t_mode, f_mode]
