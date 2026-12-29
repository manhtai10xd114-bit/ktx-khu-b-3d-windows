class_name CampusBuilder
extends Node3D

## High-Definition 1:1 Architectural Recreation of KTX Khu B DHQG-HCM
## Faithfully calibrated from 360° real-world drone tour:
## https://thamquan.ktxhcm.edu.vn/thamquan#flycam-khub-cotco
##
## Features:
## - Exact Cong Vien Cot Co: pinkish-beige circular disc, charcoal flagpole pedestal,
##   4 bright-green shrub quadrants (quincunx 5 shrubs each), outer paver ring, axial & cross paths,
##   white stone benches, solar streetlamps, broad-canopy shade trees & red-orange flame trees
## - Exact Road Network: double yellow centerlines, white lane dashes, zebra crosswalks,
##   double-yellow painted mini-roundabout circles at intersections
## - Exact BE Ceremonial Star Forecourt (coral-pink plaza + white circle + 5-pointed white star + granite stele)
##   & D-shaped Crescent Basin (press L to toggle Illuminated Water & Glowing Lotus LED Bridge!)
## - All 22 True Polychrome KTX Dormitory Towers (BA, BB, BC, BD, BE) with real roof colors,
##   yellow stair cores, rooftop water tanks, terracotta commercial podiums & blue skylights
## - Central Athletic Field with white soccer goals + Cong Chinh with 5 flying red flags
## - Optional 1.0m flood simulation (press F)

var flood_plane: MeshInstance3D
var lotus_bridge_group: Node3D
var crescent_grass_basin: MeshInstance3D
var stage_complex_group: Node3D
var raw_field_group: Node3D
var fountain_plumes: Array[Node3D] = []
var night_lights: Array[Dictionary] = []
var dorm_mats: Array[StandardMaterial3D] = []
var flag_meshes: Array[MeshInstance3D] = []

var mat_asphalt: StandardMaterial3D
var mat_sidewalk: StandardMaterial3D
var mat_park_grass: StandardMaterial3D
var mat_field_grass: StandardMaterial3D
var mat_cotco_plaza: StandardMaterial3D
var mat_star_plaza: StandardMaterial3D
var mat_yellow_paint: StandardMaterial3D
var mat_white_paint: StandardMaterial3D
var mat_granite_dark: StandardMaterial3D
var mat_granite_light: StandardMaterial3D
var mat_terracotta: StandardMaterial3D
var mat_roof_blue: StandardMaterial3D
var mat_roof_mint: StandardMaterial3D
var mat_skylight: StandardMaterial3D
var mat_solar_panel: StandardMaterial3D
var mat_steel: StandardMaterial3D
var mat_cobalt: StandardMaterial3D
var mat_cyan_booth: StandardMaterial3D
var mat_gate_sign: StandardMaterial3D
var mat_red_flag: StandardMaterial3D
var mat_bridge_tile: StandardMaterial3D
var mat_neon_cyan: StandardMaterial3D
var mat_neon_pink: StandardMaterial3D
var mat_neon_lime: StandardMaterial3D
var mat_neon_gold: StandardMaterial3D
var mat_stage_led: StandardMaterial3D
var mat_ktx_monument: StandardMaterial3D
var mat_wc_wood: StandardMaterial3D
var mat_multicourt: StandardMaterial3D
var mat_football_turf: StandardMaterial3D
var mat_tartan_track: StandardMaterial3D
var mat_ptfe_canopy: StandardMaterial3D
var mat_warm_wood: StandardMaterial3D

static func get_bridge_y(z: float) -> float:
	var u: float = clampf((z + 318.0) / 44.0, -1.0, 1.0)
	return 0.78 + 1.82 * (1.0 - u * u)

static func get_bridge_half_width(z: float) -> float:
	var d: float = absf(z + 318.0)
	var bulge: float = exp(-(d * d) / (15.5 * 15.5))
	return 4.5 + 6.2 * bulge

func build_all() -> void:
	_init_materials()
	_build_roads_and_intersections()
	_build_cong_vien_cot_co()
	_build_star_forecourt_and_crescent()
	_build_central_field_and_cong_chinh()
	_build_all_22_polychrome_dorms()
	_build_trees_and_landscape()
	_build_flood_plane()

func set_lotus_mode(enabled: bool) -> void:
	if lotus_bridge_group:
		lotus_bridge_group.visible = enabled
	if crescent_grass_basin:
		crescent_grass_basin.visible = not enabled

func set_stage_mode(enabled: bool) -> void:
	if stage_complex_group:
		stage_complex_group.visible = enabled
	if raw_field_group:
		raw_field_group.visible = not enabled

func set_lighting_mode(mode_idx: int) -> void:
	# 0 = Crisp Saigon Daylight (#flycam-khub-cotco), 1 = Blue-Hour Cloudy Dusk (Xcons), 2 = Night LED
	var light_mul: float = 0.0 if mode_idx == 0 else (0.72 if mode_idx == 1 else 1.05)
	for entry in night_lights:
		var lt: OmniLight3D = entry["light"]
		lt.light_energy = float(entry["night_energy"]) * light_mul

	var emi_dorm: float = 0.0 if mode_idx == 0 else (0.85 if mode_idx == 1 else 1.35)
	for dm in dorm_mats:
		dm.emission_energy_multiplier = emi_dorm

	if mat_gate_sign:
		mat_gate_sign.emission_energy_multiplier = 0.08 if mode_idx == 0 else (1.10 if mode_idx == 1 else 1.75)
	if mat_stage_led:
		mat_stage_led.emission_energy_multiplier = 0.55 if mode_idx == 0 else (1.35 if mode_idx == 1 else 1.85)
	if mat_wc_wood:
		mat_wc_wood.emission_energy_multiplier = 0.05 if mode_idx == 0 else (1.05 if mode_idx == 1 else 1.65)
	if mat_neon_cyan:
		mat_neon_cyan.emission_energy_multiplier = 0.25 if mode_idx == 0 else (1.90 if mode_idx == 1 else 2.85)
	if mat_neon_pink:
		mat_neon_pink.emission_energy_multiplier = 0.25 if mode_idx == 0 else (1.80 if mode_idx == 1 else 2.65)
	if mat_neon_lime:
		mat_neon_lime.emission_energy_multiplier = 0.20 if mode_idx == 0 else (1.65 if mode_idx == 1 else 2.45)
	if mat_neon_gold:
		mat_neon_gold.emission_energy_multiplier = 0.10 if mode_idx == 0 else (1.50 if mode_idx == 1 else 2.25)

func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _make_std_mat(col: Color, rough: float = 0.72, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _make_dorm_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _load_tex("res://assets/textures/dorm_day_albedo.png")
	m.emission_enabled = true
	m.emission_texture = _load_tex("res://assets/textures/dorm_night_emission.png")
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.74
	m.metallic = 0.04
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.036, 0.031, 0.036)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	dorm_mats.append(m)
	return m

func _init_materials() -> void:
	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_texture = _load_tex("res://assets/textures/asphalt_albedo.png")
	mat_asphalt.roughness_texture = _load_tex("res://assets/textures/asphalt_rough.png")
	mat_asphalt.normal_enabled = true
	mat_asphalt.normal_texture = _load_tex("res://assets/textures/asphalt_normal.png")
	mat_asphalt.normal_scale = 0.14
	mat_asphalt.roughness = 0.92
	mat_asphalt.metallic = 0.02
	mat_asphalt.uv1_triplanar = true
	mat_asphalt.uv1_scale = Vector3(0.055, 0.055, 0.055)
	mat_asphalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_sidewalk = StandardMaterial3D.new()
	mat_sidewalk.albedo_texture = _load_tex("res://assets/textures/sidewalk_paver_albedo.png")
	mat_sidewalk.roughness = 0.84
	mat_sidewalk.uv1_triplanar = true
	mat_sidewalk.uv1_scale = Vector3(0.22, 0.22, 0.22)
	mat_sidewalk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_park_grass = StandardMaterial3D.new()
	mat_park_grass.albedo_texture = _load_tex("res://assets/textures/grass_park_albedo.png")
	mat_park_grass.roughness = 0.92
	mat_park_grass.uv1_triplanar = true
	mat_park_grass.uv1_scale = Vector3(0.028, 0.028, 0.028)
	mat_park_grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_field_grass = StandardMaterial3D.new()
	mat_field_grass.albedo_texture = _load_tex("res://assets/textures/grass_field_albedo.png")
	mat_field_grass.roughness = 0.94
	mat_field_grass.uv1_triplanar = true
	mat_field_grass.uv1_scale = Vector3(0.022, 0.022, 0.022)
	mat_field_grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_cotco_plaza = StandardMaterial3D.new()
	mat_cotco_plaza.albedo_texture = _load_tex("res://assets/textures/cotco_plaza_albedo.png")
	mat_cotco_plaza.roughness = 0.78
	mat_cotco_plaza.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_star_plaza = StandardMaterial3D.new()
	mat_star_plaza.albedo_texture = _load_tex("res://assets/textures/star_plaza_albedo.png")
	mat_star_plaza.roughness = 0.76
	mat_star_plaza.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_yellow_paint = _make_std_mat(Color(0.86, 0.70, 0.26), 0.76)
	mat_white_paint  = _make_std_mat(Color(0.88, 0.89, 0.90), 0.74)
	mat_granite_dark = _make_std_mat(Color(0.24, 0.27, 0.32), 0.50, 0.08)
	mat_granite_light = _make_std_mat(Color(0.82, 0.81, 0.79), 0.72)
	mat_terracotta   = _make_std_mat(Color(0.76, 0.36, 0.24), 0.78)
	mat_roof_blue    = _make_std_mat(Color(0.50, 0.74, 0.90), 0.65)
	mat_roof_mint    = _make_std_mat(Color(0.82, 0.90, 0.88), 0.68)
	mat_skylight     = _make_std_mat(Color(0.14, 0.56, 0.86), 0.18, 0.25)
	mat_solar_panel  = _make_std_mat(Color(0.10, 0.16, 0.30), 0.22, 0.55)
	mat_steel        = _make_std_mat(Color(0.74, 0.77, 0.80), 0.32, 0.74)
	mat_cobalt       = _make_std_mat(Color(0.08, 0.32, 0.74), 0.38, 0.30)
	mat_cyan_booth   = _make_std_mat(Color(0.08, 0.62, 0.84), 0.36, 0.20)
	mat_red_flag     = _make_std_mat(Color(0.86, 0.10, 0.12), 0.65)
	mat_red_flag.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat_gate_sign = StandardMaterial3D.new()
	mat_gate_sign.albedo_texture = _load_tex("res://assets/textures/gate_sign_albedo.png")
	mat_gate_sign.emission_enabled = true
	mat_gate_sign.emission_texture = _load_tex("res://assets/textures/gate_sign_emission.png")
	mat_gate_sign.emission_energy_multiplier = 0.08
	mat_gate_sign.roughness = 0.42

	mat_bridge_tile = StandardMaterial3D.new()
	mat_bridge_tile.albedo_texture = _load_tex("res://assets/textures/bridge_tile_albedo.png")
	mat_bridge_tile.roughness_texture = _load_tex("res://assets/textures/bridge_tile_rough.png")
	mat_bridge_tile.normal_enabled = true
	mat_bridge_tile.normal_texture = _load_tex("res://assets/textures/bridge_tile_normal.png")
	mat_bridge_tile.normal_scale = 0.42
	mat_bridge_tile.metallic = 0.10
	mat_bridge_tile.roughness = 0.30
	mat_bridge_tile.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_neon_cyan = _make_std_mat(Color(0.42, 0.96, 0.86), 0.20)
	mat_neon_cyan.emission_enabled = true; mat_neon_cyan.emission = Color(0.18, 0.96, 0.82); mat_neon_cyan.emission_energy_multiplier = 0.25
	mat_neon_pink = _make_std_mat(Color(0.98, 0.48, 0.82), 0.20)
	mat_neon_pink.emission_enabled = true; mat_neon_pink.emission = Color(0.98, 0.24, 0.70); mat_neon_pink.emission_energy_multiplier = 0.25
	mat_neon_lime = _make_std_mat(Color(0.84, 0.96, 0.32), 0.20)
	mat_neon_lime.emission_enabled = true; mat_neon_lime.emission = Color(0.78, 0.96, 0.18); mat_neon_lime.emission_energy_multiplier = 0.20
	mat_neon_gold = _make_std_mat(Color(0.96, 0.84, 0.42), 0.25)
	mat_neon_gold.emission_enabled = true; mat_neon_gold.emission = Color(0.98, 0.76, 0.28); mat_neon_gold.emission_energy_multiplier = 0.10

	# --- SÂN KHẤU ĐA NĂNG & KHU THỂ THAO 130x76m PBR MATERIALS ---
	mat_stage_led = StandardMaterial3D.new()
	mat_stage_led.albedo_texture = _load_tex("res://assets/textures/stage_led_albedo.png")
	mat_stage_led.emission_enabled = true
	mat_stage_led.emission_texture = _load_tex("res://assets/textures/stage_led_emission.png")
	mat_stage_led.emission_energy_multiplier = 0.55
	mat_stage_led.roughness = 0.24
	mat_stage_led.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_ktx_monument = StandardMaterial3D.new()
	mat_ktx_monument.albedo_texture = _load_tex("res://assets/textures/ktx_monument_albedo.png")
	mat_ktx_monument.roughness = 0.36
	mat_ktx_monument.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_wc_wood = StandardMaterial3D.new()
	mat_wc_wood.albedo_texture = _load_tex("res://assets/textures/wc_wood_albedo.png")
	mat_wc_wood.emission_enabled = true
	mat_wc_wood.emission_texture = _load_tex("res://assets/textures/wc_wood_emission.png")
	mat_wc_wood.emission_energy_multiplier = 0.05
	mat_wc_wood.roughness = 0.62
	mat_wc_wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_multicourt = StandardMaterial3D.new()
	mat_multicourt.albedo_texture = _load_tex("res://assets/textures/multicourt_albedo.png")
	mat_multicourt.roughness = 0.68
	mat_multicourt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_football_turf = StandardMaterial3D.new()
	mat_football_turf.albedo_texture = _load_tex("res://assets/textures/football_turf_albedo.png")
	mat_football_turf.roughness = 0.88
	mat_football_turf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_tartan_track = StandardMaterial3D.new()
	mat_tartan_track.albedo_texture = _load_tex("res://assets/textures/tartan_track_albedo.png")
	mat_tartan_track.roughness = 0.80
	mat_tartan_track.uv1_scale = Vector3(1.0, 14.0, 1.0)
	mat_tartan_track.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_ptfe_canopy = StandardMaterial3D.new()
	mat_ptfe_canopy.albedo_color = Color(0.95, 0.96, 0.99, 0.92)
	mat_ptfe_canopy.roughness = 0.42
	mat_ptfe_canopy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ptfe_canopy.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat_warm_wood = _make_std_mat(Color(0.68, 0.46, 0.28), 0.72)

func _add_box(pos: Vector3, sz: Vector3, mat: Material, rot_y: float = 0.0, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi

func _add_cyl(pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, seg: int = 16, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _add_omni(pos: Vector3, col: Color, energy: float, rng_dist: float, shadows: bool = false, parent: Node3D = self) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = col
	lt.light_energy = 0.0
	lt.omni_range = rng_dist
	lt.omni_attenuation = 1.15
	lt.shadow_enabled = shadows
	parent.add_child(lt)
	night_lights.append({"light": lt, "night_energy": energy})
	return lt

func _add_solar_lamp(pos: Vector3, rot_y: float = 0.0) -> void:
	# Authentic KTX Khu B solar streetlamp seen in #flycam-khub-cotco (silver mast + tilted blue PV panel + LED head!)
	_add_cyl(pos + Vector3(0.0, 3.6, 0.0), 0.075, 0.11, 7.2, mat_steel, 8)
	var arm_dir := Vector3(cos(rot_y), 0.0, -sin(rot_y))
	_add_box(pos + Vector3(0.0, 7.15, 0.0) + arm_dir * 0.55, Vector3(1.15, 0.10, 0.28), mat_neon_gold, rot_y)
	var pv := _add_box(pos + Vector3(0.0, 7.45, 0.0), Vector3(0.95, 0.06, 0.62), mat_solar_panel, rot_y)
	pv.rotation.z = 0.28

func _add_stone_bench(pos: Vector3, rot_y: float = 0.0) -> void:
	_add_box(pos + Vector3(0.0, 0.44, 0.0), Vector3(1.85, 0.10, 0.52), mat_granite_light, rot_y)
	var dir := Vector3(cos(rot_y), 0.0, -sin(rot_y))
	_add_box(pos + dir * 0.65 + Vector3(0.0, 0.22, 0.0), Vector3(0.16, 0.44, 0.46), mat_granite_light, rot_y)
	_add_box(pos - dir * 0.65 + Vector3(0.0, 0.22, 0.0), Vector3(0.16, 0.44, 0.46), mat_granite_light, rot_y)

# ============================================================
# 1. EXACT REAL-WORLD ROAD NETWORK & INTERSECTIONS (final_step_70.png!)
# ============================================================
func _build_roads_and_intersections() -> void:
	# Ground asphalt plane
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400.0, 1400.0)
	gm.mesh = pm
	gm.material_override = mat_asphalt
	gm.position = Vector3(0.0, 0.0, -140.0)
	add_child(gm)

	# 1a. Double solid yellow centerlines + white dashed lanes along Left (X=-58) & Right (X=+58) Avenues
	for ax in [-58.0, 58.0]:
		# Double yellow lines (0.28m spacing)
		_add_box(Vector3(ax - 0.16, 0.012, -90.0), Vector3(0.14, 0.018, 430.0), mat_yellow_paint)
		_add_box(Vector3(ax + 0.16, 0.012, -90.0), Vector3(0.14, 0.018, 430.0), mat_yellow_paint)
		# White dashed lane dividers
		for z_d in range(-290, 115, 11):
			_add_box(Vector3(ax - 3.6, 0.012, float(z_d)), Vector3(0.12, 0.016, 4.4), mat_white_paint)
			_add_box(Vector3(ax + 3.6, 0.012, float(z_d)), Vector3(0.12, 0.016, 4.4), mat_white_paint)

	# 1b. Cross E-W Avenues (North of Cot Co Z=-250, South of Cot Co Z=-130, South of Field Z=+76, Exterior Blvd Z=+136)
	for az in [-250.0, -130.0, 76.0, 136.0]:
		var span: float = 360.0 if az == 136.0 else 280.0
		_add_box(Vector3(0.0, 0.012, az - 0.16), Vector3(span, 0.018, 0.14), mat_yellow_paint)
		_add_box(Vector3(0.0, 0.012, az + 0.16), Vector3(span, 0.018, 0.14), mat_yellow_paint)
		for x_d in range(-int(span * 0.45), int(span * 0.45), 11):
			_add_box(Vector3(float(x_d), 0.012, az - 3.5), Vector3(4.4, 0.016, 0.12), mat_white_paint)
			_add_box(Vector3(float(x_d), 0.012, az + 3.5), Vector3(4.4, 0.016, 0.12), mat_white_paint)

	# 1c. Exact Double-Yellow Painted Mini-Roundabouts & Crisp Zebra Crosswalks at Every 4-Way Intersection!
	for ix in [-58.0, 58.0]:
		for iz in [-250.0, -130.0, 76.0]:
			_add_yellow_roundabout(Vector3(ix, 0.016, iz), 3.1)
			# 4 zebra crosswalks framing the intersection
			for s in range(-4, 5):
				_add_box(Vector3(ix + float(s) * 1.15, 0.015, iz - 9.8), Vector3(0.55, 0.018, 3.6), mat_white_paint)
				_add_box(Vector3(ix + float(s) * 1.15, 0.015, iz + 9.8), Vector3(0.55, 0.018, 3.6), mat_white_paint)
				_add_box(Vector3(ix - 9.8, 0.015, iz + float(s) * 1.15), Vector3(3.6, 0.018, 0.55), mat_white_paint)
				_add_box(Vector3(ix + 9.8, 0.015, iz + float(s) * 1.15), Vector3(3.6, 0.018, 0.55), mat_white_paint)

func _add_yellow_roundabout(center: Vector3, rad: float) -> void:
	for r_off in [-0.14, 0.14]:
		var pts: Array[Vector3] = []
		for i in range(33):
			var a: float = TAU * float(i) / 32.0
			pts.append(center + Vector3(cos(a) * (rad + r_off), 0.0, sin(a) * (rad + r_off)))
		_build_polyline_tube(pts, 0.0, 0.06, mat_yellow_paint)

# ============================================================
# 2. CONG VIEN COT CO — 1:1 FAITHFUL RECREATION OF #flycam-khub-cotco!
#    Located between Z = -242 (North) and Z = -138 (South), X = -50..+50
# ============================================================
func _build_cong_vien_cot_co() -> void:
	var cz: float = -190.0
	# Pale beige-grey interlocking paver perimeter sidewalk platform (100m x 104m)
	_add_box(Vector3(0.0, 0.10, cz), Vector3(98.0, 0.20, 102.0), mat_sidewalk)
	# Outer grass park lawn bed (90m x 94m, mottled lush green + sandy patches!)
	_add_box(Vector3(0.0, 0.13, cz), Vector3(90.0, 0.20, 94.0), mat_park_grass)

	# 4 Primary Axial Paver Walkways (N, S, E, W) + 2 Secondary Cross-Walkways subdividing the park!
	_add_box(Vector3(0.0, 0.145, cz), Vector3(4.6, 0.20, 100.0), mat_sidewalk)
	_add_box(Vector3(0.0, 0.145, cz), Vector3(96.0, 0.20, 4.6), mat_sidewalk)
	# 2 Secondary Cross-Walkways on East & West halves (matches #flycam-khub-cotco layout!)
	_add_box(Vector3(-31.0, 0.145, cz), Vector3(3.2, 0.20, 94.0), mat_sidewalk)
	_add_box(Vector3( 31.0, 0.145, cz), Vector3(3.2, 0.20, 94.0), mat_sidewalk)

	# CENTRAL CIRCULAR PLAZA (50m x 50m ultra-sharp 2048x2048 UV textured disc!)
	var plaza_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(50.0, 50.0)
	plaza_mi.mesh = pm
	plaza_mi.material_override = mat_cotco_plaza
	plaza_mi.position = Vector3(0.0, 0.255, cz)
	add_child(plaza_mi)

	# Raised Dark Charcoal-Grey / Slate-Blue Circular Flagpole Pedestal at exact center + metallic socket cap!
	_add_cyl(Vector3(0.0, 0.44, cz), 2.55, 2.75, 0.40, mat_granite_dark, 32)
	_add_cyl(Vector3(0.0, 0.72, cz), 1.65, 1.85, 0.22, mat_granite_dark, 32)
	_add_cyl(Vector3(0.0, 0.88, cz), 0.36, 0.44, 0.14, mat_steel, 16)
	_add_omni(Vector3(0.0, 4.2, cz), Color(1.0, 0.88, 0.66), 1.5, 28.0)

	# 4 Symmetrical Quarter-Circle Lawn Quadrants -> Quincunx Cluster of 5 Trimmed Shrubs in EACH quadrant (20 total!)
	var shrub_scn: PackedScene = load("res://assets/models/ornamental_shrub.glb") as PackedScene
	if shrub_scn:
		for q in range(4):
			var base_a: float = float(q) * PI * 0.5 + PI * 0.25
			var offsets: Array = [
				[15.2, 0.0],
				[13.4, -0.22], [13.4, 0.22],
				[17.1, -0.20], [17.1, 0.20]
			]
			for of in offsets:
				var r: float = of[0]
				var da: float = of[1]
				var inst: Node3D = shrub_scn.instantiate()
				inst.position = Vector3(cos(base_a + da) * r, 0.24, cz + sin(base_a + da) * r)
				inst.scale = Vector3(1.15, 0.95, 1.15)
				add_child(inst)

	# White Stone Benches & Solar Streetlamps lining all 4 perimeter sidewalks of Cong Vien Cot Co!
	for sx in [-34.0, -14.0, 14.0, 34.0]:
		_add_stone_bench(Vector3(sx, 0.20, cz - 49.0), 0.0)
		_add_stone_bench(Vector3(sx, 0.20, cz + 49.0), PI)
		_add_solar_lamp(Vector3(sx + 6.0, 0.20, cz - 50.0), PI * 0.5)
		_add_solar_lamp(Vector3(sx + 6.0, 0.20, cz + 50.0), -PI * 0.5)
	for sz in [-32.0, -12.0, 12.0, 32.0]:
		_add_stone_bench(Vector3(-47.2, 0.20, cz + sz), PI * 0.5)
		_add_stone_bench(Vector3( 47.2, 0.20, cz + sz), -PI * 0.5)
		_add_solar_lamp(Vector3(-48.2, 0.20, cz + sz + 5.0), 0.0)
		_add_solar_lamp(Vector3( 48.2, 0.20, cz + sz + 5.0), PI)
		# Even soft warm night pools along the avenues
		if absf(sz) > 20.0:
			_add_omni(Vector3(-52.0, 7.2, cz + sz), Color(1.0, 0.86, 0.64), 1.15, 32.0)
			_add_omni(Vector3( 52.0, 7.2, cz + sz), Color(1.0, 0.86, 0.64), 1.15, 32.0)

# ============================================================
# 3. CEREMONIAL 5-POINTED STAR FORECOURT & CRESCENT BASIN / HO BAN NGUYET
#    (North of Cong Vien Cot Co, Z = -260..-358, right in front of BE_E02/E03!)
# ============================================================
func _build_star_forecourt_and_crescent() -> void:
	# 3a. Coral-Pink Terracotta Ceremonial Star Forecourt (Z = -282)
	_add_box(Vector3(0.0, 0.14, -282.0), Vector3(38.0, 0.28, 28.0), mat_sidewalk)
	var star_mi := MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(26.0, 26.0)
	star_mi.mesh = spm
	star_mi.material_override = mat_star_plaza
	star_mi.position = Vector3(0.0, 0.295, -282.0)
	add_child(star_mi)
	# Dark-granite central monumental stele & 2 symmetrical square raised shrub planters!
	_add_box(Vector3(0.0, 1.45, -282.0), Vector3(1.1, 2.3, 1.1), mat_granite_dark)
	_add_box(Vector3(0.0, 2.72, -282.0), Vector3(0.85, 0.35, 0.85), mat_granite_dark)
	for sx in [-15.5, 15.5]:
		_add_box(Vector3(sx, 0.42, -282.0), Vector3(4.2, 0.56, 4.2), mat_granite_dark)
		_add_box(Vector3(sx, 0.72, -282.0), Vector3(3.5, 0.22, 3.5), _make_std_mat(Color(0.18, 0.42, 0.16), 0.90))

	# 3b. D-Shaped Crescent Basin (exact CAD R = 29.6 / 41.4 / 53.2m centered at Z = -302.9)
	var lake_z: float = -302.9
	# Concrete coping rim & beige semicircular outer promenade with 4 radial spurs!
	_add_arc_ring(Vector3(0.0, 0.0, lake_z), 43.0, 48.2, 0.36, 48, mat_sidewalk)
	_add_arc_ring(Vector3(0.0, 0.0, lake_z), 41.4, 43.0, 0.52, 48, mat_granite_dark)
	_add_box(Vector3(0.0, 0.26, lake_z + 1.2), Vector3(92.0, 0.52, 3.2), mat_granite_dark)
	for sp_a in [0.42, 1.15, 1.99, 2.72]:
		var px: float = cos(sp_a) * 52.0
		var pz: float = lake_z - sin(sp_a) * 52.0
		_add_box(Vector3(px, 0.16, pz), Vector3(3.2, 0.30, 12.0), mat_sidewalk, sp_a - PI * 0.5)

	# Default Real-World #flycam-khub-cotco Grassed Crescent Basin (visible when lotus_mode = false!)
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(48):
		var a0: float = PI * float(i) / 48.0
		var a1: float = PI * float(i + 1) / 48.0
		gst.set_normal(Vector3.UP)
		gst.add_vertex(Vector3(0.0, 0.32, lake_z))
		gst.add_vertex(Vector3(cos(a1) * 41.5, 0.32, lake_z - sin(a1) * 41.5))
		gst.add_vertex(Vector3(cos(a0) * 41.5, 0.32, lake_z - sin(a0) * 41.5))
	crescent_grass_basin = MeshInstance3D.new()
	crescent_grass_basin.mesh = gst.commit()
	crescent_grass_basin.material_override = _make_std_mat(Color(0.24, 0.50, 0.18), 0.90)
	add_child(crescent_grass_basin)

	# 3c. Toggleable Illuminated Water & Glowing Lotus LED Bridge (Press 'L' to activate!)
	lotus_bridge_group = Node3D.new()
	lotus_bridge_group.visible = false
	add_child(lotus_bridge_group)

	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water_night.gdshader") as Shader
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(48):
		var a0: float = PI * float(i) / 48.0
		var a1: float = PI * float(i + 1) / 48.0
		wst.set_normal(Vector3.UP)
		wst.add_vertex(Vector3(0.0, 0.38, lake_z))
		wst.add_vertex(Vector3(cos(a1) * 41.5, 0.38, lake_z - sin(a1) * 41.5))
		wst.add_vertex(Vector3(cos(a0) * 41.5, 0.38, lake_z - sin(a0) * 41.5))
	var lake_mi := MeshInstance3D.new()
	lake_mi.mesh = wst.commit()
	lake_mi.material_override = water_mat
	lotus_bridge_group.add_child(lake_mi)

	# Arched LED Bridge + Glowing Lotus Pavilion inside lotus_bridge_group
	var n_steps: int = 48
	var deck_st := SurfaceTool.new()
	deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_l: Array[Vector3] = []
	var rail_r: Array[Vector3] = []
	for i in range(n_steps + 1):
		var f: float = float(i) / float(n_steps)
		var z: float = lerpf(-274.0, -362.0, f)
		var y: float = get_bridge_y(z)
		var hw: float = get_bridge_half_width(z)
		rail_l.append(Vector3(-hw, y, z))
		rail_r.append(Vector3( hw, y, z))
		if i < n_steps:
			var f2: float = float(i + 1) / float(n_steps)
			var z2: float = lerpf(-274.0, -362.0, f2)
			var y2: float = get_bridge_y(z2)
			var hw2: float = get_bridge_half_width(z2)
			deck_st.set_normal(Vector3.UP)
			deck_st.set_uv(Vector2(-hw * 0.45, f * 26.0));  deck_st.add_vertex(Vector3(-hw, y, z))
			deck_st.set_uv(Vector2( hw * 0.45, f * 26.0));  deck_st.add_vertex(Vector3( hw, y, z))
			deck_st.set_uv(Vector2( hw2 * 0.45, f2 * 26.0)); deck_st.add_vertex(Vector3( hw2, y2, z2))
			deck_st.set_uv(Vector2(-hw * 0.45, f * 26.0));  deck_st.add_vertex(Vector3(-hw, y, z))
			deck_st.set_uv(Vector2( hw2 * 0.45, f2 * 26.0)); deck_st.add_vertex(Vector3( hw2, y2, z2))
			deck_st.set_uv(Vector2(-hw2 * 0.45, f2 * 26.0)); deck_st.add_vertex(Vector3(-hw2, y2, z2))
	deck_st.generate_normals()
	var dmi := MeshInstance3D.new()
	dmi.mesh = deck_st.commit()
	dmi.material_override = mat_bridge_tile
	lotus_bridge_group.add_child(dmi)
	for spts in [rail_l, rail_r]:
		for rh in [0.25, 0.55, 0.85, 1.12]:
			_build_polyline_tube(spts, rh, 0.055 if rh > 1.0 else 0.025, mat_neon_cyan, lotus_bridge_group)
	var lotus_res: PackedScene = load("res://assets/models/lotus_pavilion.glb") as PackedScene
	if lotus_res:
		var li: Node3D = lotus_res.instantiate()
		li.position = Vector3(0.0, get_bridge_y(-318.0), -318.0)
		li.scale = Vector3(1.12, 1.12, 1.12)
		lotus_bridge_group.add_child(li)
	_add_omni(Vector3(0.0, get_bridge_y(-318.0) + 4.8, -318.0), Color(1.0, 0.36, 0.78), 2.5, 34.0, false, lotus_bridge_group)

# ============================================================
# 4. SÂN KHẤU ĐA NĂNG ĐHQG-HCM, KHU THỂ THAO 130x76m, SÂN B5 & CỔNG CHÍNH
#    (Active by default; press 'S' to toggle raw grass field vs Sân Khấu Đa Năng!)
# ============================================================
func _build_central_field_and_cong_chinh() -> void:
	# Outer concrete sidewalk frame around the 130x76m central lot (Z = -120..+66, X = -48..+48)
	_add_box(Vector3(0.0, 0.10, -27.0), Vector3(96.0, 0.20, 184.0), mat_sidewalk)

	# --- 4A. RAW GRASS FIELD (Toggleable with 'S' key for before/after comparison) ---
	raw_field_group = Node3D.new()
	raw_field_group.visible = false
	add_child(raw_field_group)
	_add_box(Vector3(0.0, 0.13, -27.0), Vector3(86.0, 0.20, 174.0), mat_field_grass, 0.0, raw_field_group)
	for gz_goal in [-68.0, 14.0]:
		for gx_goal in [-18.0, 18.0]:
			_add_cyl(Vector3(gx_goal - 2.2, 1.2, gz_goal), 0.05, 0.05, 2.2, mat_white_paint, 8, raw_field_group)
			_add_cyl(Vector3(gx_goal + 2.2, 1.2, gz_goal), 0.05, 0.05, 2.2, mat_white_paint, 8, raw_field_group)
			_add_box(Vector3(gx_goal, 2.3, gz_goal), Vector3(4.5, 0.10, 0.10), mat_white_paint, 0.0, raw_field_group)

	# --- 4B. SÂN KHẤU ĐA NĂNG MÁI VÒM ĐHQG-HCM & KHU THỂ THAO 130x76m (ACTIVE BY DEFAULT!) ---
	stage_complex_group = Node3D.new()
	stage_complex_group.visible = true
	add_child(stage_complex_group)
	var scg := stage_complex_group

	# Clean light-granite event plaza paving covering the entire 130x76m complex
	_add_box(Vector3(0.0, 0.13, -27.0), Vector3(86.0, 0.20, 174.0), mat_sidewalk, 0.0, scg)

	# 1. ELEVATED GRANITE STAGE DECK (24.0m x 12.2m at Z = -86.0, facing South +Z!)
	var sz_stage: float = -86.0
	_add_box(Vector3(0.0, 0.90, sz_stage), Vector3(24.4, 1.40, 12.4), mat_granite_light, 0.0, scg)
	_add_box(Vector3(0.0, 1.62, sz_stage), Vector3(24.0, 0.08, 12.0), mat_granite_dark, 0.0, scg)
	# Side & rear acoustic speaker stacks + stage monitor wedges
	for sx in [-10.4, 10.4]:
		_add_box(Vector3(sx, 2.85, sz_stage + 4.4), Vector3(1.4, 2.4, 1.1), mat_granite_dark, 0.0, scg)
	for mx in [-5.0, -1.8, 1.8, 5.0]:
		_add_box(Vector3(mx, 1.82, sz_stage + 5.2), Vector3(0.85, 0.36, 0.52), mat_granite_dark, 0.0, scg)

	# 2. 4 ALUMINUM SPACE-FRAME LIGHTING TRUSS TOWERS (1.2x1.2m x 9.6m at stage corners!)
	var build_truss_tower = func(tx: float, tz: float, h: float) -> void:
		var hw: float = 0.56
		for cx_s in [-hw, hw]:
			for cz_s in [-hw, hw]:
				_add_cyl(Vector3(tx + cx_s, 1.6 + h * 0.5, tz + cz_s), 0.055, 0.055, h, mat_steel, 8, scg)
		var n_bays: int = 7
		for b in range(n_bays + 1):
			var by: float = 1.6 + h * float(b) / float(n_bays)
			_add_box(Vector3(tx, by, tz - hw), Vector3(hw * 2.0, 0.07, 0.07), mat_steel, 0.0, scg)
			_add_box(Vector3(tx, by, tz + hw), Vector3(hw * 2.0, 0.07, 0.07), mat_steel, 0.0, scg)
			_add_box(Vector3(tx - hw, by, tz), Vector3(0.07, 0.07, hw * 2.0), mat_steel, 0.0, scg)
			_add_box(Vector3(tx + hw, by, tz), Vector3(0.07, 0.07, hw * 2.0), mat_steel, 0.0, scg)
	for sx in [-12.4, 12.4]:
		for dz in [-5.2, 5.2]:
			build_truss_tower.call(sx, sz_stage + dz, 8.6)

	# 3. CURVED BARREL-VAULT STEEL SPACE-FRAME ARCHES + TRANSLUCENT PTFE CANOPY (H = 8.4m -> 12.85m!)
	var arch_z_list: Array[float] = [sz_stage - 5.2, sz_stage - 2.6, sz_stage, sz_stage + 2.6, sz_stage + 5.2]
	var n_aseg: int = 24
	for az in arch_z_list:
		var outer_pts: Array[Vector3] = []
		var inner_pts: Array[Vector3] = []
		for i in range(n_aseg + 1):
			var u: float = (float(i) / float(n_aseg)) * 2.0 - 1.0 # -1..+1
			var ax: float = u * 12.8
			var ay: float = 8.5 + 4.35 * (1.0 - u * u)
			outer_pts.append(Vector3(ax, ay, az))
			inner_pts.append(Vector3(ax * 0.96, ay - 0.85, az))
		_build_polyline_tube(outer_pts, 0.0, 0.11, mat_steel, scg)
		_build_polyline_tube(inner_pts, 0.0, 0.075, mat_steel, scg)
		# Vertical truss struts connecting outer & inner chords
		for i in range(2, n_aseg, 3):
			var mid_p: Vector3 = (outer_pts[i] + inner_pts[i]) * 0.5
			_add_cyl(mid_p, 0.038, 0.038, 0.88, mat_steel, 6, scg)

	# Smooth curved white PTFE tensile roof membrane spanning the 5 parabolic arches!
	var roof_st := SurfaceTool.new()
	roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n_aseg):
		var u0: float = (float(i) / float(n_aseg)) * 2.0 - 1.0
		var u1: float = (float(i + 1) / float(n_aseg)) * 2.0 - 1.0
		var x0: float = u0 * 12.9; var y0: float = 8.62 + 4.35 * (1.0 - u0 * u0)
		var x1: float = u1 * 12.9; var y1: float = 8.62 + 4.35 * (1.0 - u1 * u1)
		var z0: float = sz_stage - 5.4; var z1: float = sz_stage + 5.4
		roof_st.add_vertex(Vector3(x0, y0, z0)); roof_st.add_vertex(Vector3(x1, y1, z0)); roof_st.add_vertex(Vector3(x1, y1, z1))
		roof_st.add_vertex(Vector3(x0, y0, z0)); roof_st.add_vertex(Vector3(x1, y1, z1)); roof_st.add_vertex(Vector3(x0, y0, z1))
	roof_st.generate_normals()
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = roof_st.commit()
	roof_mi.material_override = mat_ptfe_canopy
	scg.add_child(roof_mi)

	# ESE Lightning Rod (+15.85m crown) & Front Concert Lighting Rig with glowing stage lamps!
	_add_cyl(Vector3(0.0, 14.35, sz_stage), 0.02, 0.05, 3.0, mat_steel, 8, scg)
	_add_box(Vector3(0.0, 8.65, sz_stage + 5.0), Vector3(23.2, 0.24, 0.24), mat_steel, 0.0, scg)
	for lx_i in range(-5, 6):
		var lx: float = float(lx_i) * 2.0
		var lmat: Material = mat_neon_gold if (abs(lx_i) % 3 == 0) else (mat_neon_cyan if (abs(lx_i) % 3 == 1) else mat_neon_pink)
		_add_box(Vector3(lx, 8.42, sz_stage + 5.0), Vector3(0.45, 0.28, 0.35), lmat, 0.0, scg)

	# 4. GIANT 2K GLOWING ĐHQG-HCM STAGE LED SCREEN (17.2m x 6.4m at rear of stage!)
	_add_box(Vector3(0.0, 5.0, sz_stage - 4.4), Vector3(17.8, 6.8, 0.65), mat_granite_dark, 0.0, scg)
	var led_mi := MeshInstance3D.new()
	var led_q := QuadMesh.new()
	led_q.size = Vector2(17.2, 6.4)
	led_mi.mesh = led_q
	led_mi.material_override = mat_stage_led
	led_mi.position = Vector3(0.0, 5.0, sz_stage - 4.02)
	scg.add_child(led_mi)

	# Balanced Concert Stage Lights (purple/magenta canopy wash + warm/cyan stage floor fill at dusk & night!)
	_add_omni(Vector3(0.0, 10.6, sz_stage + 0.5), Color(0.76, 0.42, 1.0), 2.1, 24.0, false, scg)
	_add_omni(Vector3(-6.0, 7.4, sz_stage + 4.0), Color(0.28, 0.84, 1.0), 1.6, 22.0, false, scg)
	_add_omni(Vector3( 6.0, 7.4, sz_stage + 4.0), Color(1.0, 0.78, 0.44), 1.6, 22.0, false, scg)
	_add_omni(Vector3(0.0, 5.2, sz_stage + 14.0), Color(1.0, 0.88, 0.70), 1.5, 28.0, false, scg)

	# 5. KHÁN ĐÀI 7 CẤP (7-Tier Amphitheater Seating & Central Grand Staircase, Z = -79..-66m!)
	for step_i in range(7):
		var z_tier: float = (sz_stage + 7.2) + float(step_i) * 1.85
		var y_tier: float = 1.48 - float(step_i) * 0.18
		var w_tier: float = 24.8 + float(step_i) * 1.1
		# Granite seating riser & warm teak-wood bench slats on Left & Right wings (leaving 4.6m central stairs!)
		_add_box(Vector3(0.0, y_tier * 0.5, z_tier), Vector3(w_tier, y_tier, 1.85), mat_granite_light, 0.0, scg)
		var wing_w: float = (w_tier - 5.2) * 0.5
		_add_box(Vector3(-(2.6 + wing_w * 0.5), y_tier + 0.06, z_tier), Vector3(wing_w - 0.5, 0.10, 0.65), mat_warm_wood, 0.0, scg)
		_add_box(Vector3( (2.6 + wing_w * 0.5), y_tier + 0.06, z_tier), Vector3(wing_w - 0.5, 0.10, 0.65), mat_warm_wood, 0.0, scg)

	# 6. TWIN MONUMENTAL "KTX & ĐTĐH" LOGOS IN ILLUMINATED FLOWERBEDS + WHITE RIBBON ARCHES (X = +-19.5m!)
	var m_flower := _make_std_mat(Color(0.74, 0.24, 0.28), 0.88)
	var m_hedge  := _make_std_mat(Color(0.18, 0.44, 0.16), 0.90)
	for sx in [-19.5, 19.5]:
		var mz: float = -67.5
		# Elliptical manicured flowerbed & green border
		_add_cyl(Vector3(sx, 0.28, mz), 5.6, 5.9, 0.26, mat_granite_light, 24, scg)
		_add_cyl(Vector3(sx, 0.44, mz), 5.2, 5.4, 0.14, m_hedge, 24, scg)
		_add_cyl(Vector3(sx, 0.56, mz), 4.0, 4.3, 0.14, m_flower, 20, scg)
		# White monumental pedestal & 2K "KTX & ĐTĐH" V-wing graphic panel facing South (+Z)!
		_add_box(Vector3(sx, 2.35, mz), Vector3(5.8, 3.8, 0.65), mat_white_paint, 0.0, scg)
		var mon_f := MeshInstance3D.new()
		var mq := QuadMesh.new()
		mq.size = Vector2(5.5, 3.6)
		mon_f.mesh = mq
		mon_f.material_override = mat_ktx_monument
		mon_f.position = Vector3(sx, 2.35, mz + 0.35)
		scg.add_child(mon_f)
		# Graceful curved white architectural ribbon arch framing behind each monument
		var r_pts: Array[Vector3] = []
		for i in range(15):
			var a: float = PI * float(i) / 14.0
			r_pts.append(Vector3(sx + cos(a) * 4.4, 0.35 + sin(a) * 4.6, mz - 2.6))
		_build_polyline_tube(r_pts, 0.0, 0.16, mat_white_paint, scg)
		_add_omni(Vector3(sx, 2.8, mz + 3.2), Color(1.0, 0.88, 0.64), 1.2, 16.0, false, scg)

	# 7. 02 MODERN WOOD-SLAT PUBLIC WC PAVILIONS (WC-01 & WC-02 at X = +-26.0m, Z = -83.5m)
	for sx in [-26.2, 26.2]:
		var wz: float = -83.5
		_add_box(Vector3(sx, 1.95, wz), Vector3(10.8, 3.6, 6.8), mat_granite_dark, 0.0, scg)
		_add_box(Vector3(sx, 3.92, wz + 0.4), Vector3(11.8, 0.36, 7.8), mat_granite_dark, 0.0, scg)
		var wc_f := MeshInstance3D.new()
		var wq := QuadMesh.new()
		wq.size = Vector2(10.6, 3.5)
		wc_f.mesh = wq
		wc_f.material_override = mat_wc_wood
		wc_f.position = Vector3(sx, 1.95, wz + 3.43)
		scg.add_child(wc_f)
		_add_omni(Vector3(sx, 3.2, wz + 4.8), Color(1.0, 0.80, 0.46), 1.1, 15.0, false, scg)

	# 8. 02 CANTILEVERED EV CHARGING STATIONS (EV-01 & EV-02 at X = +-32.5m, Z = -73.0m)
	var m_ev_green := _make_std_mat(Color(0.14, 0.82, 0.48), 0.30)
	m_ev_green.emission_enabled = true; m_ev_green.emission = Color(0.14, 0.90, 0.50); m_ev_green.emission_energy_multiplier = 1.4
	for sx in [-32.5, 32.5]:
		var ez: float = -73.0
		var sgn: float = signf(sx)
		# Rear cantilevered steel columns (outside parking bays — per KS4 Rev 02!)
		for dz in [-4.5, 0.0, 4.5]:
			_add_cyl(Vector3(sx + sgn * 2.2, 1.7, ez + dz), 0.11, 0.13, 3.2, mat_granite_dark, 8, scg)
		# Sleek white cantilevered Rockwool roof canopy
		_add_box(Vector3(sx, 3.35, ez), Vector3(5.2, 0.22, 12.2), mat_white_paint, 0.0, scg)
		# 3 EV charging pedestals with green indicator strips
		for dz in [-3.2, 0.0, 3.2]:
			_add_box(Vector3(sx + sgn * 1.8, 0.95, ez + dz), Vector3(0.45, 1.5, 0.45), mat_white_paint, 0.0, scg)
			_add_box(Vector3(sx + sgn * 1.55, 1.25, ez + dz), Vector3(0.06, 0.45, 0.25), m_ev_green, 0.0, scg)

	# 9. EVENT PLAZA SPECTATOR STONE BENCHES (foreground of stage plaza, Z = -58..-52m!)
	for bx in [-11.0, -6.5, 6.5, 11.0]:
		_add_box(Vector3(bx, 0.46, -56.5), Vector3(3.6, 0.48, 0.72), mat_granite_light, 0.0, scg)
		_add_box(Vector3(bx, 0.46, -52.5), Vector3(3.6, 0.48, 0.72), mat_granite_light, 0.0, scg)

	# 10. U-SHAPED 4-LANE RED TARTAN RUNNING TRACK (B = 4.8m, 1,194 m2 wrapping both courts!)
	var add_track_strip = func(pos: Vector3, sz_x: float, sz_z: float, rot_y: float = 0.0) -> void:
		var tmi := MeshInstance3D.new()
		var tpm := PlaneMesh.new()
		tpm.size = Vector2(sz_x, sz_z)
		tmi.mesh = tpm
		tmi.material_override = mat_tartan_track
		tmi.position = pos
		tmi.rotation.y = rot_y
		scg.add_child(tmi)
	add_track_strip.call(Vector3(-31.2, 0.255, -8.0), 4.8, 78.0, 0.0)          # West straight
	add_track_strip.call(Vector3( 31.2, 0.255, -8.0), 4.8, 78.0, 0.0)          # East straight
	add_track_strip.call(Vector3(  0.0, 0.258, 33.4), 4.8, 67.2, PI * 0.5)     # South curve straight

	# 11. SÂN ĐA NĂNG ACRYLIC 50x30m (Z = -29.0m, Basketball + Volleyball + Badminton!)
	var mc_mi := MeshInstance3D.new()
	var mc_pm := PlaneMesh.new()
	mc_pm.size = Vector2(50.0, 29.0)
	mc_mi.mesh = mc_pm
	mc_mi.material_override = mat_multicourt
	mc_mi.position = Vector3(0.0, 0.265, -29.0)
	scg.add_child(mc_mi)
	# 2 Realistic 3D Basketball Hoop Stanchions at X = +-22.5m, Z = -29.0m!
	var m_rim := _make_std_mat(Color(0.95, 0.34, 0.08), 0.35, 0.5)
	var m_bglass := _make_std_mat(Color(0.85, 0.94, 0.98, 0.55), 0.12)
	m_bglass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var add_hoop = func(hx: float, hz: float, face_sign: float, par: Node3D) -> void:
		_add_cyl(Vector3(hx, 1.85, hz), 0.08, 0.10, 3.5, mat_granite_dark, 8, par)
		_add_box(Vector3(hx + face_sign * 0.85, 3.45, hz), Vector3(1.7, 0.12, 0.12), mat_granite_dark, 0.0, par)
		_add_box(Vector3(hx + face_sign * 1.65, 3.35, hz), Vector3(0.08, 1.15, 1.85), m_bglass, 0.0, par)
		_add_cyl(Vector3(hx + face_sign * 1.98, 3.05, hz), 0.25, 0.25, 0.05, m_rim, 12, par)
	add_hoop.call(-22.8, -29.0,  1.0, scg)
	add_hoop.call( 22.8, -29.0, -1.0, scg)

	# 12. SÂN BÓNG ĐÁ CỎ NHÂN TẠO FIFA 50x29m (Z = +8.5m!)
	var fb_mi := MeshInstance3D.new()
	var fb_pm := PlaneMesh.new()
	fb_pm.size = Vector2(50.0, 29.0)
	fb_mi.mesh = fb_pm
	fb_mi.material_override = mat_football_turf
	fb_mi.position = Vector3(0.0, 0.265, 8.5)
	scg.add_child(fb_mi)
	# 2 White FIFA Soccer Goals at X = +-22.8m, Z = +8.5m!
	for gx_s in [-22.8, 22.8]:
		_add_cyl(Vector3(gx_s, 1.3, 8.5 - 2.6), 0.06, 0.06, 2.4, mat_white_paint, 8, scg)
		_add_cyl(Vector3(gx_s, 1.3, 8.5 + 2.6), 0.06, 0.06, 2.4, mat_white_paint, 8, scg)
		_add_box(Vector3(gx_s, 2.5, 8.5), Vector3(0.12, 0.12, 5.3), mat_white_paint, 0.0, scg)

	# 13. 8 TALL STADIUM FLOODLIGHT MASTS (H = 14m) framing the sports courts!
	for fz in [-42.0, -14.0, 8.5, 28.0]:
		for fx in [-36.5, 36.5]:
			_add_cyl(Vector3(fx, 7.2, fz), 0.11, 0.22, 14.0, mat_steel, 8, scg)
			_add_box(Vector3(fx * 0.96, 14.2, fz), Vector3(0.45, 0.75, 2.2), mat_neon_gold, 0.0, scg)
		_add_omni(Vector3(0.0, 12.0, fz), Color(0.96, 0.96, 1.0), 1.45, 42.0, false, scg)

	# --- 4C. SÂN ĐA NĂNG KHU B5 (46.3m x 40.6m next to BB5 at X = +102m, Z = -76m!) ---
	_add_box(Vector3(102.0, 0.12, -76.0), Vector3(46.3, 0.24, 40.6), mat_sidewalk)
	var b5_mi := MeshInstance3D.new()
	var b5_pm := PlaneMesh.new()
	b5_pm.size = Vector2(40.0, 26.0)
	b5_mi.mesh = b5_pm
	b5_mi.material_override = mat_multicourt
	b5_mi.position = Vector3(102.0, 0.26, -76.0)
	add_child(b5_mi)
	add_hoop.call( 84.0, -76.0,  1.0, self)
	add_hoop.call(120.0, -76.0, -1.0, self)

	# White benches & solar lamps lining the central lot perimeter sidewalks
	for z_b in [-105.0, -70.0, -35.0, 0.0, 35.0]:
		_add_stone_bench(Vector3(-46.0, 0.20, z_b), PI * 0.5)
		_add_stone_bench(Vector3( 46.0, 0.20, z_b), -PI * 0.5)
		_add_solar_lamp(Vector3(-47.2, 0.20, z_b + 8.0), 0.0)
		_add_solar_lamp(Vector3( 47.2, 0.20, z_b + 8.0), PI)

	# --- CONG CHINH KTX KHU B (Z = +112m) ---
	var gz: float = 112.0
	for sx in [-22.0, 22.0]:
		_add_box(Vector3(sx, 0.12, 99.0), Vector3(30.0, 0.24, 24.0), mat_sidewalk)
		_add_box(Vector3(sx, 0.16, 99.0), Vector3(26.0, 0.24, 20.0), _make_std_mat(Color(0.22, 0.48, 0.18), 0.90))

	_add_box(Vector3(0.0, 1.85, gz), Vector3(17.8, 3.4, 1.1), _make_std_mat(Color(0.38, 0.21, 0.17), 0.48))
	var sign_f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(16.8, 3.0)
	sign_f.mesh = qm
	sign_f.material_override = mat_gate_sign
	sign_f.position = Vector3(0.0, 1.95, gz + 0.58)
	add_child(sign_f)

	for k in range(5):
		var fy: float = 4.5 + float(k) * 0.52
		var fw: float = 35.6 - float(k) * 0.7
		_add_box(Vector3(0.0, fy, gz), Vector3(fw, 0.24, 5.2 - float(k) * 0.3), mat_cobalt)
	for sx in [-12.2, 12.2]:
		_add_box(Vector3(sx, 3.4, gz), Vector3(1.1, 6.8, 2.2), mat_granite_dark)
	for sx in [-29.5, 29.5]:
		_add_box(Vector3(sx, 1.6, gz - 1.5), Vector3(4.6, 3.2, 4.2), mat_granite_light)
		_add_box(Vector3(sx, 3.45, gz - 1.5), Vector3(6.2, 0.50, 5.8), mat_cyan_booth)

	_add_box(Vector3(0.0, 0.54, 102.0), Vector3(16.5, 1.08, 3.2), mat_granite_dark)
	for f_i in range(-2, 3):
		var fx: float = float(f_i) * 3.2
		_add_cyl(Vector3(fx, 6.2, 102.0), 0.045, 0.08, 11.4, mat_steel, 8)
		var fl := _add_box(Vector3(fx + 1.05, 10.9, 102.0), Vector3(2.1, 1.35, 0.05), mat_red_flag)
		flag_meshes.append(fl)

	_add_omni(Vector3(0.0, 5.6, gz + 6.5), Color(1.0, 0.88, 0.66), 1.8, 30.0)

# ============================================================
# 5. ALL KTX KHU B DORMITORY TOWERS — 1:1 PHOTO-MATCH TO #flycam-khub-congchinh!
#    - Separate louvered balcony long-faces vs plain stucco end-walls with center stair slit
#    - BA: 2 paired E-W white slabs w/ 2F mint podium + 3 yellow-core twin-slabs (12F)
#    - BB: BB1 white corner + BB2 cream (3 horizontal silver Inox tanks each!) + 2 yellow-core twins + 10F cyan+yellow SE twin
#    - BC: 3 parallel E-W white boulevard slabs (12F) + 2 sage-green H-shaped twin-slab towers (14F)
#    - BD: Exact BD_D02 cyan+yellow tower w/ cobalt roof & 3 Inox tanks + 2 E-W white slabs + 2 pale blue-grey H-towers (12F)
#    - BE: 16F Symmetrical Open-V Gull-Wing Polychrome Hero + 2 flanking 16F White Open-V Boomerang Towers!
# ============================================================
func _make_custom_dorm_mat(tex_path: String, tint: Color, tri_scale: Vector3 = Vector3(0.036, 0.031, 0.036)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _load_tex(tex_path)
	m.emission_enabled = true
	m.emission_texture = _load_tex("res://assets/textures/dorm_night_emission.png")
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.74
	m.metallic = 0.04
	m.uv1_triplanar = true
	m.uv1_scale = tri_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	dorm_mats.append(m)
	return m

func _add_slab_oriented(pos: Vector3, len_x: float, dep_z: float, h: float, rot_y: float, m_long: Material, m_end: Material, parent: Node3D = self) -> void:
	# Core structural body with louvered balcony long faces (North/South in local space, width=len_x)
	# and crisp plain stucco end-walls with narrow vertical stair slit on East/West ends!
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)
	_add_box(Vector3.ZERO, Vector3(len_x, h, dep_z), m_long, 0.0, holder)
	# Thin clean stucco end-wall claddings on local -X and +X ends (prevents fake balconies on gable ends!)
	_add_box(Vector3(-len_x * 0.5 - 0.04, 0.0, 0.0), Vector3(0.08, h, dep_z + 0.04), m_end, 0.0, holder)
	_add_box(Vector3( len_x * 0.5 + 0.04, 0.0, 0.0), Vector3(0.08, h, dep_z + 0.04), m_end, 0.0, holder)

func _add_inox_tanks(pos: Vector3, rot_y: float = 0.0, parent: Node3D = self) -> void:
	# 3 Horizontal Cylindrical Metallic Silver Inox Water Tanks on rooftop cradles (signature of BB1, BB2, BD_D02!)
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)
	var m_inox := _make_std_mat(Color(0.84, 0.87, 0.90), 0.22, 0.86)
	for i in [-2.6, 0.0, 2.6]:
		var tank := _add_cyl(Vector3(i, 1.05, 0.0), 0.78, 0.78, 2.8, m_inox, 14, holder)
		tank.rotation.x = PI * 0.5
		_add_box(Vector3(i, 0.32, -0.8), Vector3(1.1, 0.64, 0.16), mat_granite_dark, 0.0, holder)
		_add_box(Vector3(i, 0.32,  0.8), Vector3(1.1, 0.64, 0.16), mat_granite_dark, 0.0, holder)

func _build_all_22_polychrome_dorms() -> void:
	var m_louver_w := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.94, 0.95, 0.97), Vector3(0.036, 0.032, 0.036))
	var m_louver_g := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.80, 0.85, 0.88), Vector3(0.036, 0.032, 0.036))
	var m_louver_s := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.76, 0.82, 0.72), Vector3(0.036, 0.032, 0.036))
	var m_louver_c := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.24, 0.78, 0.92), Vector3(0.036, 0.032, 0.036))
	var m_louver_r := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.88, 0.24, 0.30), Vector3(0.036, 0.032, 0.036))
	var m_louver_y := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.96, 0.90, 0.24), Vector3(0.036, 0.032, 0.036))
	var m_louver_t := _make_custom_dorm_mat("res://assets/textures/dorm_louver_albedo.png", Color(0.22, 0.58, 0.72), Vector3(0.036, 0.032, 0.036))

	var m_end_w := _make_custom_dorm_mat("res://assets/textures/dorm_endwall_albedo.png", Color(0.94, 0.95, 0.97), Vector3(0.038, 0.028, 0.038))
	var m_end_g := _make_custom_dorm_mat("res://assets/textures/dorm_endwall_albedo.png", Color(0.78, 0.83, 0.87), Vector3(0.038, 0.028, 0.038))
	var m_end_s := _make_custom_dorm_mat("res://assets/textures/dorm_endwall_albedo.png", Color(0.75, 0.81, 0.71), Vector3(0.038, 0.028, 0.038))
	var m_end_c := _make_custom_dorm_mat("res://assets/textures/dorm_endwall_albedo.png", Color(0.24, 0.78, 0.92), Vector3(0.038, 0.028, 0.038))
	var m_cream := _make_custom_dorm_mat("res://assets/textures/dorm_day_albedo.png", Color(0.94, 0.90, 0.80), Vector3(0.038, 0.032, 0.038))

	# Exact BD_D02 cyan+yellow texture mapped cleanly onto every face of BD_D02
	var m_bd2 := StandardMaterial3D.new()
	m_bd2.albedo_texture = _load_tex("res://assets/textures/dorm_bd2_cyan_albedo.png")
	m_bd2.emission_enabled = true
	m_bd2.emission_texture = _load_tex("res://assets/textures/dorm_night_emission.png")
	m_bd2.emission_energy_multiplier = 0.0
	m_bd2.roughness = 0.70
	m_bd2.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	dorm_mats.append(m_bd2)

	var m_teal_base   := _make_std_mat(Color(0.09, 0.30, 0.40), 0.56)
	var m_navy_base   := _make_std_mat(Color(0.09, 0.22, 0.48), 0.52)
	var m_brown_base  := _make_std_mat(Color(0.24, 0.22, 0.20), 0.62)
	var m_mint_podium := _make_std_mat(Color(0.62, 0.86, 0.84), 0.55)
	var m_cream_base  := _make_std_mat(Color(0.84, 0.74, 0.62), 0.64)
	var m_yellow_core := _make_std_mat(Color(0.92, 0.88, 0.20), 0.62)
	var m_peach_roof  := _make_std_mat(Color(0.88, 0.62, 0.44), 0.74)
	var m_cobalt_roof := _make_std_mat(Color(0.05, 0.42, 0.84), 0.52)
	var m_white_roof  := _make_std_mat(Color(0.92, 0.94, 0.96), 0.68)
	var m_ochre_base  := _make_std_mat(Color(0.86, 0.76, 0.58), 0.66)

	# --- ARCHETYPE 1: SLENDER E-W BOULEVARD WHITE SLAB (BA1/BA2, BC1-3, BD3-4) ---
	var build_ew_slab = func(tx: float, tz: float, len_x: float, dep_z: float, floors: int, has_teal_base: bool) -> void:
		var h_tot: float = float(floors) * 3.10
		var pod_h: float = 6.0
		if has_teal_base:
			_add_box(Vector3(tx, pod_h * 0.5, tz), Vector3(len_x + 0.6, pod_h, dep_z + 0.6), m_teal_base)
		else:
			_add_box(Vector3(tx, pod_h * 0.5, tz), Vector3(len_x, pod_h, dep_z), m_end_w)
		var bh: float = h_tot - pod_h
		_add_slab_oriented(Vector3(tx, pod_h + bh * 0.5, tz), len_x, dep_z, bh, 0.0, m_louver_w, m_end_w)
		# Crisp 12F dark-teal/navy top cornice band + sloped light-blue roof + terracotta central penthouse!
		_add_box(Vector3(tx, h_tot - 0.9, tz), Vector3(len_x + 0.45, 1.8, dep_z + 0.45), m_teal_base)
		_add_box(Vector3(tx, h_tot + 0.35, tz), Vector3(len_x + 0.8, 0.65, dep_z + 0.8), mat_roof_blue)
		_add_box(Vector3(tx, h_tot + 2.0, tz), Vector3(9.0, 2.8, 7.2), mat_terracotta)

	# --- ARCHETYPE 2: YELLOW-CORE TWIN-SLAB (BA3/BA4/BA5, BB3/BB5, and 10F cyan BB4!) ---
	# Exact photo-match of BB3 in final_step_95.png: 2 wings + projecting bright-yellow central core rising 1F taller w/ peach roof!
	var build_yellow_twin = func(tx: float, tz: float, rot_y: float, floors: int, is_cyan: bool) -> void:
		var holder := Node3D.new()
		holder.position = Vector3(tx, 0.0, tz)
		holder.rotation.y = rot_y
		add_child(holder)
		var h_tot: float = float(floors) * 3.10
		var pod_h: float = 6.0
		var bh: float = h_tot - pod_h
		var w_mat: Material = m_louver_c if is_cyan else m_louver_w
		var e_mat: Material = m_end_c if is_cyan else m_end_w
		var b_mat: Material = m_navy_base if is_cyan else m_teal_base
		# 2F continuous dark-teal/navy podium (local X = length 62m, Z = depth 15.5m)
		_add_box(Vector3(0.0, pod_h * 0.5, 0.0), Vector3(62.4, pod_h, 16.0), b_mat, 0.0, holder)
		# Left & Right louvered residential wings (each 25.5m long x 15.2m deep)
		for wx in [-18.2, 18.2]:
			_add_slab_oriented(Vector3(wx, pod_h + bh * 0.5, 0.0), 25.5, 15.2, bh, 0.0, w_mat, e_mat, holder)
			# Dark-teal / cobalt top cornice band & crisp flat white wing roof!
			_add_box(Vector3(wx, h_tot - 0.85, 0.0), Vector3(25.9, 1.7, 15.7), m_cobalt_roof if is_cyan else b_mat, 0.0, holder)
			_add_box(Vector3(wx, h_tot + 0.25, 0.0), Vector3(25.0, 0.45, 14.6), m_white_roof, 0.0, holder)
		# Projecting Bright-Yellow Central Core (11.6m wide x 18.2m deep, +2.3m taller than wings, flat peach-terracotta roof!)
		var core_h: float = bh + 2.3
		_add_box(Vector3(0.0, pod_h + core_h * 0.5, 0.8), Vector3(11.6, core_h, 18.0), m_yellow_core, 0.0, holder)
		# Dark recessed stair windows along the projecting yellow front face!
		for fl in range(floors - 2):
			var fy: float = pod_h + 1.6 + float(fl) * 3.10
			_add_box(Vector3(0.0, fy, 9.88), Vector3(4.8, 1.35, 0.14), mat_granite_dark, 0.0, holder)
		_add_box(Vector3(0.0, h_tot + 2.55, 0.8), Vector3(10.8, 0.45, 17.2), m_peach_roof, 0.0, holder)

	# --- ARCHETYPE 3: H-SHAPED TWIN-SLAB TOWER (BC 14F Sage-Green & BD 12F Light Blue-Grey!) ---
	# Exact photo-match of upper-left & upper-right towers in final_step_50.png & final_step_95.png!
	var build_h_tower = func(tx: float, tz: float, floors: int, is_sage: bool) -> void:
		var h_tot: float = float(floors) * 3.10
		var pod_h: float = 6.0
		var bh: float = h_tot - pod_h
		var l_mat: Material = m_louver_s if is_sage else m_louver_g
		var e_mat: Material = m_end_s if is_sage else m_end_g
		var b_mat: Material = m_brown_base if is_sage else m_teal_base
		var r_mat: Material = m_white_roof if is_sage else mat_roof_blue
		# 2 parallel N-S slabs (each 13.5m wide x 52m long, spaced 24m apart along X -> rotated 90 deg so end-walls face N/S!)
		for sx in [-12.2, 12.2]:
			_add_box(Vector3(tx + sx, pod_h * 0.5, tz), Vector3(14.0, pod_h, 52.4), b_mat)
			_add_slab_oriented(Vector3(tx + sx, pod_h + bh * 0.5, tz), 52.0, 13.4, bh, PI * 0.5, l_mat, e_mat)
			_add_box(Vector3(tx + sx, h_tot + 0.25, tz), Vector3(13.8, 0.50, 52.4), r_mat)
		# Recessed central linking core + terracotta rooftop penthouse!
		_add_box(Vector3(tx, h_tot * 0.5, tz), Vector3(13.0, h_tot - 0.6, 16.0), l_mat)
		_add_box(Vector3(tx, h_tot + 1.6, tz), Vector3(14.5, 2.8, 13.5), m_peach_roof)

	# --- ARCHETYPE 4: 16F SYMMETRICAL OPEN-V GULL-WING POLYCHROME BE HERO (top-center of final_step_50.png!) ---
	var build_be_gullwing = func(tx: float, tz: float) -> void:
		var floors: int = 16
		var h_tot: float = float(floors) * 3.10
		var pod_h: float = 6.4
		var bh: float = h_tot - pod_h
		# Central 2-bay Teal-Blue Spine + 2F Warm Beige Colonnade Podium facing South (+Z)
		_add_box(Vector3(tx, pod_h * 0.5, tz + 2.0), Vector3(30.0, pod_h, 24.0), m_ochre_base)
		_add_box(Vector3(tx, pod_h + bh * 0.5, tz), Vector3(11.0, bh, 21.0), m_louver_t)
		_add_box(Vector3(tx, h_tot - 1.0, tz), Vector3(11.6, 2.0, 21.6), m_cobalt_roof)
		_add_box(Vector3(tx, h_tot + 0.3, tz), Vector3(11.2, 0.55, 21.2), mat_roof_blue)
		# Left & Right Angled Open-V Swept Gull-Wings (+-11 deg facing South!) with EXACT vertical color stripes!
		for sgn in [-1.0, 1.0]:
			var wing := Node3D.new()
			wing.position = Vector3(tx + sgn * 5.2, 0.0, tz)
			wing.rotation.y = -sgn * 0.19 # sweeps forward toward South (+Z) like a wide boomerang!
			add_child(wing)
			# Segment 1 (Inner 3 bays): Vivid Coral-Red / Crimson (width 16.5m)
			_add_box(Vector3(sgn * 8.2, pod_h * 0.5, 0.0), Vector3(17.0, pod_h, 20.4), m_navy_base, 0.0, wing)
			_add_box(Vector3(sgn * 8.2, pod_h + bh * 0.5, 0.0), Vector3(16.6, bh, 19.6), m_louver_r, 0.0, wing)
			# Segment 2 (Mid 3 bays): Bright Sky-Blue / Cyan (width 15.0m)
			_add_box(Vector3(sgn * 23.8, pod_h * 0.5, 0.0), Vector3(15.6, pod_h, 20.4), m_navy_base, 0.0, wing)
			_add_box(Vector3(sgn * 23.8, pod_h + bh * 0.5, 0.0), Vector3(15.2, bh, 19.6), m_louver_c, 0.0, wing)
			# Segment 3 (1-bay Vertical Bright Yellow Stripe!)
			_add_box(Vector3(sgn * 33.4, pod_h + bh * 0.5, 0.0), Vector3(4.2, bh, 20.0), m_louver_y, 0.0, wing)
			# Segment 4 (Outer Cyan End-Cap!)
			_add_box(Vector3(sgn * 37.8, pod_h * 0.5, 0.0), Vector3(5.2, pod_h, 20.4), m_navy_base, 0.0, wing)
			_add_box(Vector3(sgn * 37.8, pod_h + bh * 0.5, 0.0), Vector3(4.8, bh, 19.8), m_louver_c, 0.0, wing)
			# Continuous 16F Cobalt-Blue Top Cornice & Cyan/Sky-Blue Flat Roof
			_add_box(Vector3(sgn * 20.4, h_tot - 1.0, 0.0), Vector3(41.2, 2.0, 20.6), m_cobalt_roof, 0.0, wing)
			_add_box(Vector3(sgn * 20.4, h_tot + 0.3, 0.0), Vector3(40.6, 0.55, 20.0), mat_roof_blue, 0.0, wing)

	# --- ARCHETYPE 5: 16F WHITE/LIGHT-GREY OPEN-V BOOMERANG TOWER (NW & NE flanking BE!) ---
	var build_white_v = func(tx: float, tz: float, yaw_face: float) -> void:
		var holder := Node3D.new()
		holder.position = Vector3(tx, 0.0, tz)
		holder.rotation.y = yaw_face
		add_child(holder)
		var h_tot: float = 16.0 * 3.10
		var pod_h: float = 6.2
		var bh: float = h_tot - pod_h
		for sgn in [-1.0, 1.0]:
			var w := Node3D.new()
			w.rotation.y = -sgn * 0.28
			holder.add_child(w)
			_add_box(Vector3(sgn * 14.5, pod_h * 0.5, 0.0), Vector3(29.5, pod_h, 17.5), mat_granite_dark, 0.0, w)
			_add_slab_oriented(Vector3(sgn * 14.5, pod_h + bh * 0.5, 0.0), 29.0, 16.8, bh, 0.0, m_louver_w, m_end_w, w)
			_add_box(Vector3(sgn * 14.5, h_tot - 0.65, 0.0), Vector3(29.4, 1.3, 17.2), mat_granite_dark, 0.0, w)
			_add_box(Vector3(sgn * 14.5, h_tot + 0.25, 0.0), Vector3(28.6, 0.45, 16.4), m_white_roof, 0.0, w)
		_add_box(Vector3(0.0, h_tot + 1.5, 0.0), Vector3(11.0, 2.6, 11.0), m_end_w, 0.0, holder)

	# =========================================================================
	# PLACE ALL VERIFIED CLUSTERS EXACTLY AS SEEN IN #flycam-khub-congchinh!
	# =========================================================================

	# 1. WEST FRONT — CLUSTER BA (5 Buildings, all 12F!)
	# BA1 & BA2: Twin E-W slender white slabs paired N-S along West Blvd, linked by 2F mint-green commercial podium!
	build_ew_slab.call(-92.0,  78.0, 32.0, 14.5, 12, false) # BA1 Front-South
	build_ew_slab.call(-92.0,  46.0, 32.0, 14.5, 12, false) # BA2 Front-North (BQL_BA)
	_add_box(Vector3(-79.0, 3.1, 62.0), Vector3(11.5, 6.2, 49.0), m_mint_podium) # Iconic 2F mint-green commercial connector!
	# BA Inner-East Yellow-Core Twin-Slab (just north of BA1/BA2, rotated N-S w/ yellow core facing EAST toward boulevard!)
	build_yellow_twin.call(-92.0, -14.0, PI * 0.5, 12, false)
	# BA SW & NW Outer Yellow-Core Twin-Slabs (west of front pair, oriented E-W!)
	build_yellow_twin.call(-162.0, 62.0, 0.0, 12, false)
	build_yellow_twin.call(-162.0, -8.0, 0.0, 12, false)
	# Terracotta sports court between BA outer blocks
	_add_box(Vector3(-162.0, 0.16, 28.0), Vector3(36.0, 0.22, 24.0), mat_terracotta)

	# 2. EAST FRONT — CLUSTER BB (5 Buildings!)
	# BB1 (Front-West Boulevard Corner Tower, bottom-right of final_step_50.png): 12F white + 2F teal + blue roof rim + terracotta deck + 3 Inox tanks!
	_add_box(Vector3(92.0, 3.1, 74.0), Vector3(27.2, 6.2, 27.2), m_teal_base)
	_add_slab_oriented(Vector3(92.0, 6.2 + 15.5, 74.0), 26.4, 26.0, 31.0, 0.0, m_louver_w, m_end_w)
	_add_box(Vector3(92.0, 36.4, 74.0), Vector3(27.0, 1.8, 26.6), m_teal_base)
	_add_box(Vector3(92.0, 37.6, 74.0), Vector3(28.0, 0.7, 27.6), mat_roof_blue) # Sloped light-blue metal roof rim
	_add_box(Vector3(92.0, 38.05, 74.0), Vector3(19.5, 0.4, 19.0), m_peach_roof) # Terracotta flat inner deck
	_add_inox_tanks(Vector3(92.0, 38.25, 74.0), 0.0)

	# BB2 (Second Boulevard Tower — BQL_BB pin, warm cream/ivory 12F, NO dark teal, flat terracotta deck + 3 Inox tanks!)
	_add_box(Vector3(92.0, 3.0, 36.0), Vector3(26.6, 6.0, 26.6), m_cream_base)
	_add_box(Vector3(92.0, 6.0 + 15.5, 36.0), Vector3(26.0, 31.0, 26.0), m_cream)
	_add_box(Vector3(92.0, 37.4, 36.0), Vector3(26.4, 0.8, 26.4), m_peach_roof)
	_add_box(Vector3(96.0, 39.0, 34.0), Vector3(8.0, 2.8, 7.0), m_cream_base) # Cream stair penthouse
	_add_inox_tanks(Vector3(88.0, 37.8, 37.0), 0.0)

	# BB3 (Inner-West Yellow-Core Twin-Slab, north of BB2, N-S w/ yellow core facing WEST toward boulevard! Exact match of final_step_95.png!)
	build_yellow_twin.call(94.0, -18.0, -PI * 0.5, 12, false)
	# BB5 (East Outer Yellow-Core Twin-Slab, east of BB2/BB3, N-S w/ yellow core facing WEST!)
	build_yellow_twin.call(162.0, 14.0, -PI * 0.5, 12, false)
	# BB4 (SE Perimeter 10F Bright Cyan+Yellow Twin-Slab — visibly 2 floors shorter, oriented E-W!)
	build_yellow_twin.call(160.0, 82.0, 0.0, 10, true)

	# 3. WEST-NORTH — CLUSTER BC (North of Cross-Street Z=-130)
	# 3 Parallel E-W White Boulevard Slabs (12F each, rear pair linked by 2F white podium!)
	build_ew_slab.call(-94.0, -148.0, 32.0, 14.5, 12, true)
	build_ew_slab.call(-94.0, -198.0, 32.0, 14.5, 12, true)
	build_ew_slab.call(-94.0, -238.0, 32.0, 14.5, 12, true)
	_add_box(Vector3(-94.0, 3.0, -218.0), Vector3(22.0, 6.0, 26.0), m_end_w)
	# 2 Sage-Green 14F H-Shaped Twin-Slab Towers (BQL_BC — visibly taller by 2 floors!)
	build_h_tower.call(-166.0, -154.0, 14, true)
	build_h_tower.call(-166.0, -224.0, 14, true)

	# 4. EAST-NORTH — CLUSTER BD (North of Cross-Street Z=-130)
	# BD_D02 (Exact SW Cyan+Yellow Boulevard Tower from final_step_95.png: 12F, 2F navy base, cobalt roof + 3 silver Inox tanks!)
	_add_box(Vector3(92.0, 3.2, -148.0), Vector3(27.0, 6.4, 27.0), m_navy_base)
	_add_box(Vector3(92.0, 6.4 + 14.4, -148.0), Vector3(26.4, 28.8, 26.4), m_bd2)
	_add_box(Vector3(92.0, 36.2, -148.0), Vector3(27.0, 2.0, 27.0), m_cobalt_roof)
	_add_box(Vector3(92.0, 37.5, -148.0), Vector3(27.2, 0.6, 27.2), m_cobalt_roof)
	_add_box(Vector3(92.0, 38.0, -148.0), Vector3(13.0, 0.4, 10.0), m_peach_roof)
	_add_inox_tanks(Vector3(92.0, 38.2, -148.0), 0.0)
	# 2 Parallel E-W White Boulevard Slabs immediately north of BD_D02 (BQL_BD, 12F each)
	build_ew_slab.call(94.0, -198.0, 32.0, 14.5, 12, true)
	build_ew_slab.call(94.0, -238.0, 32.0, 14.5, 12, true)
	# 2 Light Blue-Grey 12F H-Shaped Twin-Slab Towers east of BD_D02 (exact match of upper-right final_step_95.png!)
	build_h_tower.call(166.0, -154.0, 12, false)
	build_h_tower.call(166.0, -224.0, 12, false)

	# 5. CENTER-NORTH — CLUSTER BE (16F Colorful Gull-Wing Hero + 2 Flanking 16F White Open-V Towers!)
	build_be_gullwing.call(0.0, -386.0)
	build_white_v.call(-96.0, -338.0,  0.38) # NW 16F White V-Building facing SE
	build_white_v.call( 96.0, -338.0, -0.38) # NE 16F White V-Building facing SW (BQL_BE)
	# Cyan-blue corrugated parking shelter near western perimeter behind BE_NW
	_add_box(Vector3(-128.0, 2.2, -332.0), Vector3(18.0, 0.35, 34.0), mat_cyan_booth)

# ============================================================
# 6. BROAD-CANOPY TROPICAL SHADE TREES & PHUONG VI FLAME TREES (final_step_70.png!)
# ============================================================
func _build_trees_and_landscape() -> void:
	var shade_scn: PackedScene = load("res://assets/models/tropical_tree.glb") as PackedScene
	var flame_scn: PackedScene = load("res://assets/models/flame_tree.glb") as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var pts: Array = [] # [Vector3, is_flame]
	# Dense L-shaped lush green shade tree groves inside outer lawn bays of Cong Vien Cot Co (exact match to final_step_70.png!)
	for tx in [-39.0, -24.0, -10.0, 10.0, 24.0, 39.0]:
		pts.append([Vector3(tx, 0.16, -148.0), false])
		pts.append([Vector3(tx, 0.16, -232.0), false])
	for tz in [-220.0, -206.0, -174.0, -160.0]:
		pts.append([Vector3(-39.0, 0.16, tz), false])
		pts.append([Vector3( 39.0, 0.16, tz), false])
	# Avenue shade trees & occasional red-orange Phuong Vi flame trees along avenues & field edge
	for z_a in [-285.0, -264.0, -236.0, -190.0, -144.0, -112.0, -75.0, -35.0, 5.0, 45.0, 88.0]:
		pts.append([Vector3(-68.0, 0.12, z_a), int(absf(z_a)) % 7 == 0])
		pts.append([Vector3( 68.0, 0.12, z_a), int(absf(z_a)) % 5 == 0])
	for gx in [-34.0, -20.0, -8.0, 8.0, 20.0, 34.0]:
		pts.append([Vector3(gx, 0.15, -116.0), false])
		pts.append([Vector3(gx, 0.15,   60.0), false])
	# Crescent promenade outer trees
	for i in range(12):
		var a: float = 0.16 + PI * 0.88 * float(i) / 11.0
		if absf(cos(a)) < 0.16:
			continue
		pts.append([Vector3(cos(a) * 53.5, 0.16, -302.9 - sin(a) * 53.5), i % 5 == 0])

	for item in pts:
		var p: Vector3 = item[0]
		var fl: bool = item[1]
		var scn: PackedScene = flame_scn if (fl and flame_scn) else shade_scn
		if scn:
			var inst: Node3D = scn.instantiate()
			inst.position = p
			inst.rotation.y = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(0.92, 1.32)
			inst.scale = Vector3(sc, sc, sc)
			add_child(inst)

func _build_polyline_tube(pts: Array[Vector3], y_off: float, rad: float, mat: Material, parent: Node3D = self) -> void:
	if pts.size() < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 8
	var prev_ring: Array[Vector3] = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i] + Vector3(0.0, y_off, 0.0)
		var tang: Vector3 = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[i] - pts[i - 1]).normalized() if i == pts.size() - 1 else (pts[i + 1] - pts[i - 1]).normalized())
		var up_r: Vector3 = Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var side: Vector3 = up_r.cross(tang).normalized()
		var bin: Vector3 = tang.cross(side).normalized()
		var ring: Array[Vector3] = []
		for j in range(segs):
			var a: float = TAU * float(j) / float(segs)
			ring.append(p + (side * cos(a) + bin * sin(a)) * rad)
		if i > 0:
			for j in range(segs):
				var jn: int = (j + 1) % segs
				st.add_vertex(prev_ring[j]); st.add_vertex(ring[jn]); st.add_vertex(prev_ring[jn])
				st.add_vertex(prev_ring[j]); st.add_vertex(ring[j]);  st.add_vertex(ring[jn])
		prev_ring = ring
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)

func _add_arc_ring(center: Vector3, r_in: float, r_out: float, h: float, segs: int, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0: float = PI * float(i) / float(segs)
		var a1: float = PI * float(i + 1) / float(segs)
		var p0 := center + Vector3(cos(a0) * r_in,  h, -sin(a0) * r_in)
		var p1 := center + Vector3(cos(a0) * r_out, h, -sin(a0) * r_out)
		var p2 := center + Vector3(cos(a1) * r_out, h, -sin(a1) * r_out)
		var p3 := center + Vector3(cos(a1) * r_in,  h, -sin(a1) * r_in)
		st.set_normal(Vector3.UP)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)
		st.add_vertex(p0); st.add_vertex(p3); st.add_vertex(p2)
		var b0 := Vector3(p0.x, 0.0, p0.z); var b3 := Vector3(p3.x, 0.0, p3.z)
		st.add_vertex(b0); st.add_vertex(p3); st.add_vertex(p0)
		st.add_vertex(b0); st.add_vertex(b3); st.add_vertex(p3)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

func _build_flood_plane() -> void:
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://shaders/water_night.gdshader") as Shader
	fmat.set_shader_parameter("deep_color", Vector3(0.16, 0.13, 0.09))
	fmat.set_shader_parameter("shallow_color", Vector3(0.28, 0.23, 0.15))
	fmat.set_shader_parameter("water_roughness", 0.07)
	fmat.set_shader_parameter("wave_strength", 0.10)
	fmat.set_shader_parameter("flow_speed", 0.85)
	fmat.set_shader_parameter("neon_shimmer", 0.35)
	flood_plane = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(960.0, 960.0)
	flood_plane.mesh = pm
	flood_plane.material_override = fmat
	flood_plane.position = Vector3(0.0, 1.02, -140.0)
	flood_plane.visible = false
	add_child(flood_plane)

func _process(_delta: float) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	for i in range(flag_meshes.size()):
		flag_meshes[i].rotation.y = sin(t * 3.2 + float(i) * 0.7) * 0.16
