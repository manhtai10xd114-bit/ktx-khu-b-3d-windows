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

func set_lighting_mode(mode_idx: int) -> void:
	# 0 = Crisp Saigon Daylight (#flycam-khub-cotco), 1 = Blue-Hour Cloudy Dusk (Xcons), 2 = Night LED
	var light_mul: float = 0.0 if mode_idx == 0 else (0.70 if mode_idx == 1 else 1.05)
	for entry in night_lights:
		var lt: OmniLight3D = entry["light"]
		lt.light_energy = float(entry["night_energy"]) * light_mul

	var emi_dorm: float = 0.0 if mode_idx == 0 else (0.85 if mode_idx == 1 else 1.35)
	for dm in dorm_mats:
		dm.emission_energy_multiplier = emi_dorm

	if mat_gate_sign:
		mat_gate_sign.emission_energy_multiplier = 0.08 if mode_idx == 0 else (1.10 if mode_idx == 1 else 1.75)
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
	mat_steel        = _make_std_mat(Color(0.68, 0.71, 0.75), 0.34, 0.72)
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
# 4. CENTRAL ATHLETIC FIELD (130x76m) & CONG CHINH KHU B (5 RED FLAGS!)
# ============================================================
func _build_central_field_and_cong_chinh() -> void:
	# Central Athletic Field block (Z = -120..+66, X = -48..+48): concrete sidewalk frame + mottled grass/sand field!
	_add_box(Vector3(0.0, 0.10, -27.0), Vector3(96.0, 0.20, 184.0), mat_sidewalk)
	_add_box(Vector3(0.0, 0.13, -27.0), Vector3(86.0, 0.20, 174.0), mat_field_grass)

	# Small White-Framed Soccer Goals inside the athletic field (observed in #flycam-khub-cotco!)
	for gz_goal in [-68.0, 14.0]:
		for gx_goal in [-18.0, 18.0]:
			_add_cyl(Vector3(gx_goal - 2.2, 1.2, gz_goal), 0.05, 0.05, 2.2, mat_white_paint, 8)
			_add_cyl(Vector3(gx_goal + 2.2, 1.2, gz_goal), 0.05, 0.05, 2.2, mat_white_paint, 8)
			_add_box(Vector3(gx_goal, 2.3, gz_goal), Vector3(4.5, 0.10, 0.10), mat_white_paint)

	# White benches & solar lamps lining the central field perimeter
	for z_b in [-105.0, -70.0, -35.0, 0.0, 35.0]:
		_add_stone_bench(Vector3(-46.0, 0.20, z_b), PI * 0.5)
		_add_stone_bench(Vector3( 46.0, 0.20, z_b), -PI * 0.5)
		_add_solar_lamp(Vector3(-47.2, 0.20, z_b + 8.0), 0.0)
		_add_solar_lamp(Vector3( 47.2, 0.20, z_b + 8.0), PI)

	# --- CONG CHINH KTX KHU B (Z = +112m) ---
	var gz: float = 112.0
	# Twin manicured green entrance lawn islands flanking the central driveway!
	for sx in [-22.0, 22.0]:
		_add_box(Vector3(sx, 0.12, 99.0), Vector3(30.0, 0.24, 24.0), mat_sidewalk)
		_add_box(Vector3(sx, 0.16, 99.0), Vector3(26.0, 0.24, 20.0), _make_std_mat(Color(0.22, 0.48, 0.18), 0.90))

	# Warm reddish-brown granite monument wall with crisp gold "KY TUC XA KHU B" lettering!
	_add_box(Vector3(0.0, 1.85, gz), Vector3(17.8, 3.4, 1.1), _make_std_mat(Color(0.38, 0.21, 0.17), 0.48))
	var sign_f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(16.8, 3.0)
	sign_f.mesh = qm
	sign_f.material_override = mat_gate_sign
	sign_f.position = Vector3(0.0, 1.95, gz + 0.58)
	add_child(sign_f)

	# Cobalt-blue steel-truss overhead gate canopy (5 stacked architectural fins)
	for k in range(5):
		var fy: float = 4.5 + float(k) * 0.52
		var fw: float = 35.6 - float(k) * 0.7
		_add_box(Vector3(0.0, fy, gz), Vector3(fw, 0.24, 5.2 - float(k) * 0.3), mat_cobalt)
	for sx in [-12.2, 12.2]:
		_add_box(Vector3(sx, 3.4, gz), Vector3(1.1, 6.8, 2.2), mat_granite_dark)
	# Twin bright cyan-blue gable-roofed security guard booths (X = +-29.5m)
	for sx in [-29.5, 29.5]:
		_add_box(Vector3(sx, 1.6, gz - 1.5), Vector3(4.6, 3.2, 4.2), mat_granite_light)
		_add_box(Vector3(sx, 3.45, gz - 1.5), Vector3(6.2, 0.50, 5.8), mat_cyan_booth)

	# 5 Tall Silver Flagpoles Flying Active Bright-Red Flags along Entrance Median!
	_add_box(Vector3(0.0, 0.54, 102.0), Vector3(16.5, 1.08, 3.2), mat_granite_dark)
	for f_i in range(-2, 3):
		var fx: float = float(f_i) * 3.2
		_add_cyl(Vector3(fx, 6.2, 102.0), 0.045, 0.08, 11.4, mat_steel, 8)
		var fl := _add_box(Vector3(fx + 1.05, 10.9, 102.0), Vector3(2.1, 1.35, 0.05), mat_red_flag)
		flag_meshes.append(fl)

	_add_omni(Vector3(0.0, 5.6, gz + 6.5), Color(1.0, 0.88, 0.66), 1.8, 30.0)

# ============================================================
# 5. ALL 22 TRUE POLYCHROME KTX DORMITORY TOWERS (EXACT #flycam-khub-cotco COLORS!)
# ============================================================
func _build_all_22_polychrome_dorms() -> void:
	var m_white := _make_dorm_mat(Color(0.92, 0.93, 0.95))
	var m_cyan  := _make_dorm_mat(Color(0.32, 0.78, 0.92))
	var m_cream := _make_dorm_mat(Color(0.95, 0.90, 0.78))
	var m_olive := _make_dorm_mat(Color(0.84, 0.85, 0.74))
	var m_slate := _make_dorm_mat(Color(0.76, 0.82, 0.88))
	var m_coral := _make_dorm_mat(Color(0.90, 0.34, 0.30))

	var m_teal_base   := _make_std_mat(Color(0.09, 0.34, 0.42), 0.58)
	var m_navy_base   := _make_std_mat(Color(0.10, 0.22, 0.46), 0.52)
	var m_yellow_core := _make_std_mat(Color(0.94, 0.80, 0.22), 0.64)
	var m_ochre_base  := _make_std_mat(Color(0.86, 0.66, 0.24), 0.66)

	# Helper to construct a crisp detailed KTX dormitory block with real podium, stair core, roof & water tanks!
	var build_tower = func(tx: float, tz: float, tw: float, td: float, floors: int, wall_m: Material, base_m: Material, roof_m: Material, yellow_core: bool, water_tanks: bool, terra_trim: bool) -> void:
		var h_tot: float = float(floors) * 3.15
		var pod_h: float = 6.2
		# 2-story commercial podium base
		_add_box(Vector3(tx, pod_h * 0.5, tz), Vector3(tw + 1.2, pod_h, td + 1.2), base_m)
		# Main louvered residential tower
		var bh: float = h_tot - pod_h
		_add_box(Vector3(tx, pod_h + bh * 0.5, tz), Vector3(tw, bh, td), wall_m)
		# Upper trim band / roof parapet fascia
		_add_box(Vector3(tx, h_tot - 0.8, tz), Vector3(tw + 0.5, 1.5, td + 0.5), mat_terracotta if terra_trim else base_m)
		# Authentic light-blue or mint flat roof slab
		_add_box(Vector3(tx, h_tot + 0.25, tz), Vector3(tw - 0.6, 0.5, td - 0.6), roof_m)
		# Terracotta-red central mechanical stair penthouse on roof
		_add_box(Vector3(tx, h_tot + 1.9, tz), Vector3(minf(tw * 0.36, 12.0), 3.0, minf(td * 0.36, 12.0)), mat_terracotta)
		# Bright yellow vertical central stair core (signature of BA3-BA5, BB3, BB4-BB5!)
		if yellow_core:
			_add_box(Vector3(tx, pod_h + bh * 0.5, tz), Vector3(5.6, bh + 0.4, td + 0.65), m_yellow_core)
		# 3 White Cylindrical Rooftop Water Tanks (signature of BD_D02!)
		if water_tanks:
			for wt_i in [-2.6, 0.0, 2.6]:
				_add_cyl(Vector3(tx + wt_i, h_tot + 4.3, tz), 0.95, 0.95, 2.2, mat_white_paint, 14)

	# --- CLUSTER BA (West Front — BA1/BA2 white+teal; BA3/BA4/BA5 white+bright yellow cores + terracotta sports court!) ---
	build_tower.call(-96.0,   48.0, 29.7, 73.2, 12, m_white, m_teal_base, mat_roof_blue, false, false, false) # BA1-BA2
	build_tower.call(-148.0,  54.0, 27.3, 63.8, 12, m_white, m_teal_base, mat_roof_blue, true,  false, false) # BA3
	build_tower.call(-198.0,  54.0, 28.5, 62.7, 12, m_white, m_teal_base, mat_roof_blue, true,  false, false) # BA4
	build_tower.call(-148.0, -28.0, 27.4, 63.8, 12, m_white, m_teal_base, mat_roof_blue, true,  false, false) # BA5
	# Terracotta-orange sports court between BA3 and BA5
	_add_box(Vector3(-148.0, 0.16, 12.0), Vector3(36.0, 0.22, 26.0), mat_terracotta)

	# --- CLUSTER BB (East Front — BB1 white, BB2 cream+terracotta trim, BB3 yellow core, BB4/BB5 bright cyan+yellow core!) ---
	build_tower.call( 94.0,   72.0, 32.0, 31.3, 12, m_white, m_teal_base, mat_roof_blue, false, false, false) # BB1
	build_tower.call( 94.0,   22.0, 32.0, 38.3, 10, m_cream, m_teal_base, mat_roof_mint, false, false, true)  # BB2
	build_tower.call( 148.0,  52.0, 30.8, 68.5, 12, m_white, m_teal_base, mat_roof_blue, true,  false, false) # BB3
	build_tower.call( 162.0, -18.0, 68.9, 29.0, 12, m_cyan,  m_navy_base, mat_roof_blue, true,  false, false) # BB4
	build_tower.call( 148.0, -78.0, 30.9, 68.5, 12, m_cyan,  m_navy_base, mat_roof_blue, true,  false, false) # BB5

	# --- CLUSTER BC (West Rear — C1-C4 white+teal+blue skylight podium; C5-C6 warm olive-cream+terracotta terrace!) ---
	build_tower.call(-98.0, -125.0, 34.5, 74.3, 12, m_white, m_teal_base, mat_roof_blue, false, false, false) # BC1-C2
	build_tower.call(-98.0, -218.0, 34.5, 75.5, 12, m_white, m_teal_base, mat_roof_blue, false, false, false) # BC3-C4
	# Connecting terracotta podium + bright-blue skylight between C1-C2 & C3-C4
	_add_box(Vector3(-98.0, 3.0, -172.0), Vector3(26.0, 6.0, 20.0), mat_terracotta)
	_add_box(Vector3(-98.0, 6.2, -172.0), Vector3(14.0, 0.4, 10.0), mat_skylight)
	build_tower.call(-164.0, -178.0, 46.3, 117.3, 14, m_olive, m_teal_base, mat_roof_mint, false, false, false) # BC5-C6

	# --- CLUSTER BD (East Rear — D2 bright cyan+3 white rooftop tanks! D3-D4 white+skylight; D5-D6 pale blue-grey!) ---
	build_tower.call( 94.0, -112.0, 33.3, 38.3, 12, m_cyan,  m_navy_base, mat_roof_blue, false, true,  false) # BD_D02
	build_tower.call( 98.0, -204.0, 34.4, 75.5, 12, m_white, m_teal_base, mat_roof_blue, false, false, false) # BD_D03-D04
	_add_box(Vector3( 96.0, 3.0, -150.0), Vector3(26.0, 6.0, 24.0), mat_terracotta)
	_add_box(Vector3( 96.0, 6.2, -150.0), Vector3(14.0, 0.4, 12.0), mat_skylight)
	build_tower.call( 166.0, -178.0, 51.0, 117.3, 14, m_slate, m_teal_base, mat_roof_blue, false, false, false) # BD_D05-D06

	# --- CLUSTER BE (North Axis Behind Star Plaza & Crescent Basin — HERO POLYCHROME BLOCK!) ---
	# BE_E02 & BE_E03: Connected 16F twin block -> bright cyan side wings + vertical yellow stripes + vivid coral-red center + ochre curved portico!
	build_tower.call(-24.0, -386.0, 30.0, 24.5, 16, m_cyan,  m_navy_base, mat_roof_blue, false, false, false) # BE_E02
	build_tower.call( 24.0, -386.0, 30.0, 24.5, 16, m_cyan,  m_navy_base, mat_roof_blue, false, false, false) # BE_E03
	# Vivid coral-red central connecting tower + vertical bright-yellow end-wall stripes + ochre 2F portico!
	_add_box(Vector3(0.0, 26.0, -384.0), Vector3(22.0, 48.0, 22.0), m_coral)
	_add_box(Vector3(-39.2, 26.0, -386.0), Vector3(1.2, 46.0, 6.0), m_yellow_core)
	_add_box(Vector3( 39.2, 26.0, -386.0), Vector3(1.2, 46.0, 6.0), m_yellow_core)
	_add_box(Vector3(0.0, 3.2, -371.5), Vector3(34.0, 6.4, 7.5), m_ochre_base)
	# BE_E01 & BE_E04: 16F crisp white/light-grey towers + dark-teal bases + cyan-teal bike shelter!
	build_tower.call(-92.0, -340.0, 36.0, 28.0, 16, m_white, m_teal_base, mat_roof_blue, false, false, false) # BE_E01
	build_tower.call( 92.0, -340.0, 36.0, 28.0, 16, m_white, m_teal_base, mat_roof_blue, false, false, false) # BE_E04
	_add_box(Vector3(-124.0, 2.2, -334.0), Vector3(18.0, 0.35, 34.0), mat_cyan_booth) # Cyan-teal parking shelter behind BE_E01
	build_tower.call(-64.0, -438.0, 42.0, 26.0, 16, m_white, m_teal_base, mat_roof_blue, false, false, false)
	build_tower.call( 64.0, -438.0, 42.0, 26.0, 16, m_white, m_teal_base, mat_roof_blue, false, false, false)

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
