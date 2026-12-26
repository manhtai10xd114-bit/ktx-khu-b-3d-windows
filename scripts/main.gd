extends Node3D

## Main Scene Controller for KTX Khu B DHQG-HCM 3D (Windows Native Forward+ PBR & Bloom)
## Balanced Archviz Lighting (Night LED / Blue-Hour Cloudy Dusk / Balanced Daylight) — Zero Glare Blowout!

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var cam: CameraController = $Camera3D
@onready var campus: CampusBuilder = $Campus
@onready var crowd: CrowdAnimator = $Crowd
@onready var hint_bar: Label = $Overlay/HintBar

var sky_mat: ShaderMaterial
var light_mode: int = 0 # 0 = Đêm LED, 1 = Chạng vạng Blue-Hour (Xcons), 2 = Ban ngày dịu
var is_flood: bool = false
var user_exp_offset: float = 0.0

func _ready() -> void:
	_setup_environment()
	campus.build_all()
	crowd.spawn_crowd()
	_apply_lighting_mode()
	_update_hint()

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/night_sky.gdshader") as Shader
	sky_mat.set_shader_parameter("sky_mode", 0.0)
	sky.sky_material = sky_mat
	env.sky = sky

	# Balanced Photographic ACES Filmic Tonemap (prevents whiteout highlights!)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = 0.42

	# Surgical HDR Glow/Bloom (SCREEN mode + threshold 1.40 -> ONLY true LEDs bloom, zero road/wall glare!)
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.40
	env.glow_hdr_scale = 1.8
	env.glow_bloom = 0.03
	env.glow_intensity = 0.46
	env.glow_strength = 0.90
	env.set_glow_level(1, 0.24)
	env.set_glow_level(2, 0.62)
	env.set_glow_level(3, 0.82)
	env.set_glow_level(4, 0.42)
	env.set_glow_level(5, 0.16)

	# Screen-Space Reflections (SSR) + Soft SSAO for sleek tile & puddle reflections!
	env.ssr_enabled = true
	env.ssr_max_steps = 56
	env.ssr_fade_in = 0.18
	env.ssr_fade_out = 2.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.15

	# Subtle atmospheric twilight depth fog
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.13, 0.21)
	env.fog_density = 0.0010
	env.fog_sky_affect = 0.18

	world_env.environment = env

	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.6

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
				light_mode = (light_mode + 1) % 3
				_apply_lighting_mode()
				_update_hint()
			KEY_BRACKETLEFT:
				user_exp_offset = clampf(user_exp_offset - 0.08, -0.40, 0.40)
				_apply_lighting_mode()
				_update_hint()
			KEY_BRACKETRIGHT:
				user_exp_offset = clampf(user_exp_offset + 0.08, -0.40, 0.40)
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
	campus.set_lighting_mode(light_mode)

	if light_mode == 0:
		# Mode 0: ĐÊM ĐÈN LED (even moonlight fill + surgical neon bloom on bridge & lotus!)
		sky_mat.set_shader_parameter("sky_mode", 0.0)
		sun_light.light_color = Color(0.68, 0.76, 0.94)
		sun_light.light_energy = 0.24
		sun_light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
		env.ambient_light_energy = 0.44
		env.tonemap_exposure = clampf(0.96 + user_exp_offset, 0.45, 1.50)
		env.glow_hdr_threshold = 1.40
		env.glow_bloom = 0.03
		env.glow_intensity = 0.46
		env.fog_light_color = Color(0.11, 0.13, 0.21)
		env.fog_density = 0.0010
	elif light_mode == 1:
		# Mode 1: CHẠNG VẠNG BLUE-HOUR (exact Xcons archviz balanced cool overcast twilight + warm architectural lights!)
		sky_mat.set_shader_parameter("sky_mode", 0.5)
		sun_light.light_color = Color(0.84, 0.89, 0.98)
		sun_light.light_energy = 0.42
		sun_light.rotation_degrees = Vector3(-30.0, 142.0, 0.0)
		env.ambient_light_energy = 0.62
		env.tonemap_exposure = clampf(0.92 + user_exp_offset, 0.45, 1.50)
		env.glow_hdr_threshold = 1.55
		env.glow_bloom = 0.02
		env.glow_intensity = 0.30
		env.fog_light_color = Color(0.42, 0.48, 0.58)
		env.fog_density = 0.0007
	else:
		# Mode 2: BAN NGÀY DỊU (crisp natural daylight, all night lights OFF -> zero whiteout!)
		sky_mat.set_shader_parameter("sky_mode", 1.0)
		sun_light.light_color = Color(1.0, 0.96, 0.90)
		sun_light.light_energy = 0.95
		sun_light.rotation_degrees = Vector3(-50.0, 128.0, 0.0)
		env.ambient_light_energy = 0.48
		env.tonemap_exposure = clampf(0.86 + user_exp_offset, 0.45, 1.50)
		env.glow_hdr_threshold = 2.00
		env.glow_bloom = 0.00
		env.glow_intensity = 0.12
		env.fog_light_color = Color(0.66, 0.74, 0.82)
		env.fog_density = 0.0005

func _update_hint() -> void:
	var mode_names := ["ĐÊM ĐÈN LED", "CHẠNG VẠNG BLUE-HOUR", "BAN NGÀY DỊU"]
	var t_mode: String = mode_names[light_mode]
	var f_mode := " · NGẬP 1.0m" if is_flood else ""
	hint_bar.text = "  KTX KHU B ĐHQG-HCM [%s%s]   |   1: Cầu Hoa Sen  ·  2: Cổng Chính  ·  3: Hồ Bán Nguyệt  ·  4: Flycam   |   N: Đổi ánh sáng   ·   [ / ]: Độ sáng   ·   F: Ngập 1m   ·   H: Ẩn  " % [t_mode, f_mode]
