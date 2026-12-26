class_name CampusBuilder
extends Node3D

## Builds the 1:1 CAD-calibrated KTX Khu B DHQG-HCM architectural campus in Godot 4 Forward+:
## - Illuminated Arched LED Pedestrian Bridge & Glowing Pink Lotus Pavilion over Ho Ban Nguyet
## - Ho Ban Nguyet (3 concentric CAD arcs R=29.6/41.4/53.2m) with reflective water & LED fountains
## - Cong Chinh KTX Khu B (35.6x7.4m) with V-wing cobalt fins & backlit gold monument wall
## - All 22 illuminated BA-BE, E1, G1, F1-F2 dormitory towers + Cong Vien Cot Co + trees/palms
## - Toggleable 1.0m reflective night flood plane

var flood_plane: MeshInstance3D
var fountain_plumes: Array[Node3D] = []
var night_lights: Array[Dictionary] = [] # [{light: OmniLight3D, night_energy: float}]

var mat_bridge_tile: StandardMaterial3D
var mat_neon_cyan: StandardMaterial3D
var mat_neon_pink: StandardMaterial3D
var mat_neon_lime: StandardMaterial3D
var mat_neon_gold: StandardMaterial3D
var mat_dark_steel: StandardMaterial3D
var mat_granite: StandardMaterial3D
var mat_asphalt: StandardMaterial3D
var mat_grass: StandardMaterial3D
var mat_dorm_night: StandardMaterial3D
var mat_podium_night: StandardMaterial3D
var mat_gate_sign: StandardMaterial3D
var mat_cobalt: StandardMaterial3D

static func get_bridge_y(z: float) -> float:
	# Smooth parabolic arch crossing Ho Ban Nguyet from Z=-274 to Z=-362, peaking at Z=-318 (Y=2.55m)
	var u: float = clampf((z + 318.0) / 44.0, -1.0, 1.0)
	return 0.78 + 1.82 * (1.0 - u * u)

static func get_bridge_half_width(z: float) -> float:
	# Graceful 4.6m pedestrian deck widening smoothly to a 10.5m circular lotus plaza around Z=-318!
	var d: float = absf(z + 318.0)
	var bulge: float = exp(-(d * d) / (15.5 * 15.5))
	return 4.5 + 6.2 * bulge

func build_all() -> void:
	_init_materials()
	_build_ground_and_roads()
	_build_ho_ban_nguyet_and_bridge()
	_build_cong_chinh()
	_build_dormitories_22_towers()
	_build_park_and_landscape()
	_build_flood_plane()

func set_lighting_mode(mode_idx: int) -> void:
	# mode_idx: 0 = Night LED, 1 = Blue-Hour Dusk (Xcons Archviz), 2 = Balanced Daylight
	var light_mul: float = 1.0 if mode_idx == 0 else (0.72 if mode_idx == 1 else 0.0)
	for entry in night_lights:
		var lt: OmniLight3D = entry["light"]
		var ne: float = entry["night_energy"]
		lt.light_energy = ne * light_mul
	if mat_dorm_night:
		mat_dorm_night.emission_energy_multiplier = 1.15 if mode_idx == 0 else (0.85 if mode_idx == 1 else 0.0)
		mat_dorm_night.albedo_color = Color(0.58, 0.62, 0.70) if mode_idx == 0 else (Color(0.76, 0.79, 0.86) if mode_idx == 1 else Color(0.92, 0.93, 0.95))
	if mat_podium_night:
		mat_podium_night.emission_energy_multiplier = 0.32 if mode_idx == 0 else (0.28 if mode_idx == 1 else 0.0)
		mat_podium_night.albedo_color = Color(0.20, 0.22, 0.28) if mode_idx == 0 else (Color(0.45, 0.43, 0.44) if mode_idx == 1 else Color(0.72, 0.68, 0.64))
	if mat_gate_sign:
		mat_gate_sign.emission_energy_multiplier = 1.65 if mode_idx == 0 else (1.20 if mode_idx == 1 else 0.15)
	if mat_neon_cyan:
		mat_neon_cyan.emission_energy_multiplier = 2.85 if mode_idx == 0 else (1.95 if mode_idx == 1 else 0.35)
	if mat_neon_pink:
		mat_neon_pink.emission_energy_multiplier = 2.65 if mode_idx == 0 else (1.85 if mode_idx == 1 else 0.35)
	if mat_neon_lime:
		mat_neon_lime.emission_energy_multiplier = 2.45 if mode_idx == 0 else (1.70 if mode_idx == 1 else 0.30)
	if mat_neon_gold:
		mat_neon_gold.emission_energy_multiplier = 2.20 if mode_idx == 0 else (1.60 if mode_idx == 1 else 0.20)

func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _init_materials() -> void:
	mat_bridge_tile = StandardMaterial3D.new()
	mat_bridge_tile.albedo_texture = _load_tex("res://assets/textures/bridge_tile_albedo.png")
	mat_bridge_tile.roughness_texture = _load_tex("res://assets/textures/bridge_tile_rough.png")
	mat_bridge_tile.normal_enabled = true
	mat_bridge_tile.normal_texture = _load_tex("res://assets/textures/bridge_tile_normal.png")
	mat_bridge_tile.normal_scale = 0.42
	mat_bridge_tile.metallic = 0.10
	mat_bridge_tile.roughness = 0.30
	mat_bridge_tile.uv1_scale = Vector3(1.0, 1.0, 1.0)
	mat_bridge_tile.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_neon_cyan = StandardMaterial3D.new()
	mat_neon_cyan.albedo_color = Color(0.42, 0.96, 0.86)
	mat_neon_cyan.emission_enabled = true
	mat_neon_cyan.emission = Color(0.18, 0.96, 0.82)
	mat_neon_cyan.emission_energy_multiplier = 2.85
	mat_neon_cyan.roughness = 0.20

	mat_neon_pink = StandardMaterial3D.new()
	mat_neon_pink.albedo_color = Color(0.98, 0.48, 0.82)
	mat_neon_pink.emission_enabled = true
	mat_neon_pink.emission = Color(0.98, 0.24, 0.70)
	mat_neon_pink.emission_energy_multiplier = 2.65
	mat_neon_pink.roughness = 0.20

	mat_neon_lime = StandardMaterial3D.new()
	mat_neon_lime.albedo_color = Color(0.84, 0.96, 0.32)
	mat_neon_lime.emission_enabled = true
	mat_neon_lime.emission = Color(0.78, 0.96, 0.18)
	mat_neon_lime.emission_energy_multiplier = 2.45
	mat_neon_lime.roughness = 0.20

	mat_neon_gold = StandardMaterial3D.new()
	mat_neon_gold.albedo_color = Color(0.96, 0.84, 0.42)
	mat_neon_gold.emission_enabled = true
	mat_neon_gold.emission = Color(0.98, 0.76, 0.28)
	mat_neon_gold.emission_energy_multiplier = 2.20
	mat_neon_gold.roughness = 0.25

	mat_dark_steel = StandardMaterial3D.new()
	mat_dark_steel.albedo_color = Color(0.13, 0.16, 0.21)
	mat_dark_steel.metallic = 0.62
	mat_dark_steel.roughness = 0.40

	mat_granite = StandardMaterial3D.new()
	mat_granite.albedo_color = Color(0.28, 0.30, 0.34)
	mat_granite.metallic = 0.04
	mat_granite.roughness = 0.56

	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.58, 0.60, 0.64)
	mat_asphalt.albedo_texture = _load_tex("res://assets/textures/asphalt_albedo.png")
	mat_asphalt.roughness_texture = _load_tex("res://assets/textures/asphalt_rough.png")
	mat_asphalt.normal_enabled = true
	mat_asphalt.normal_texture = _load_tex("res://assets/textures/asphalt_normal.png")
	mat_asphalt.normal_scale = 0.14
	mat_asphalt.roughness = 0.92
	mat_asphalt.metallic = 0.04
	mat_asphalt.uv1_triplanar = true
	mat_asphalt.uv1_scale = Vector3(0.055, 0.055, 0.055)
	mat_asphalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_grass = StandardMaterial3D.new()
	mat_grass.albedo_color = Color(0.14, 0.26, 0.14)
	mat_grass.roughness = 0.90

	mat_dorm_night = StandardMaterial3D.new()
	mat_dorm_night.albedo_color = Color(0.58, 0.62, 0.70)
	mat_dorm_night.albedo_texture = _load_tex("res://assets/textures/dorm_night_albedo.png")
	mat_dorm_night.emission_enabled = true
	mat_dorm_night.emission_texture = _load_tex("res://assets/textures/dorm_night_emission.png")
	mat_dorm_night.emission_energy_multiplier = 1.15
	mat_dorm_night.roughness = 0.68
	mat_dorm_night.uv1_triplanar = true
	mat_dorm_night.uv1_scale = Vector3(0.038, 0.032, 0.038)

	mat_podium_night = StandardMaterial3D.new()
	mat_podium_night.albedo_color = Color(0.20, 0.22, 0.28)
	mat_podium_night.emission_enabled = true
	mat_podium_night.emission = Color(0.32, 0.24, 0.14)
	mat_podium_night.emission_energy_multiplier = 0.32
	mat_podium_night.roughness = 0.58

	mat_gate_sign = StandardMaterial3D.new()
	mat_gate_sign.albedo_texture = _load_tex("res://assets/textures/gate_sign_albedo.png")
	mat_gate_sign.emission_enabled = true
	mat_gate_sign.emission_texture = _load_tex("res://assets/textures/gate_sign_emission.png")
	mat_gate_sign.emission_energy_multiplier = 1.65
	mat_gate_sign.roughness = 0.38

	mat_cobalt = StandardMaterial3D.new()
	mat_cobalt.albedo_color = Color(0.09, 0.30, 0.72)
	mat_cobalt.metallic = 0.32
	mat_cobalt.roughness = 0.42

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

func _add_omni(pos: Vector3, col: Color, energy: float, rng_dist: float, shadows: bool = false) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = rng_dist
	lt.omni_attenuation = 1.15
	lt.shadow_enabled = shadows
	add_child(lt)
	night_lights.append({"light": lt, "night_energy": energy})
	return lt

# ============================================================
# 1. GROUND, AVENUES, BOULEVARD & PARK BASE (1:1 CAD)
# ============================================================
func _build_ground_and_roads() -> void:
	# Vast dark night ground plane
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400.0, 1400.0)
	gm.mesh = pm
	gm.material_override = mat_asphalt
	gm.position = Vector3(0.0, 0.0, -140.0)
	add_child(gm)

	# Central 130x76m field (Z = -65..+65) + Cong Vien Cot Co (183x97m, Z = -142..-239)
	_add_box(Vector3(0.0, 0.12, 0.0), Vector3(76.0, 0.24, 130.0), mat_grass)
	_add_box(Vector3(0.0, 0.14, -190.4), Vector3(110.0, 0.28, 97.4), mat_grass)
	# Flagpole circular granite plaza at Z = -190.4
	_add_cyl(Vector3(0.0, 0.22, -190.4), 13.5, 14.0, 0.44, mat_granite, 32)
	_add_cyl(Vector3(0.0, 10.2, -190.4), 0.08, 0.18, 20.0, mat_dark_steel, 12)
	_add_omni(Vector3(0.0, 3.8, -190.4), Color(1.0, 0.86, 0.62), 1.4, 28.0)

	# Glowing avenue streetlamp poles + soft evenly-spaced warm lights along Left/Right Avenues & Boulevard
	for z_i in range(-280, 110, 36):
		for sx in [-48.0, 48.0]:
			_add_cyl(Vector3(sx, 4.2, float(z_i)), 0.09, 0.14, 8.4, mat_dark_steel, 8)
			_add_box(Vector3(sx * 0.96, 8.35, float(z_i)), Vector3(1.1, 0.16, 0.35), mat_neon_gold)
		if ((z_i + 280) / 36) % 2 == 0:
			_add_omni(Vector3(-44.0, 7.6, float(z_i)), Color(1.0, 0.86, 0.64), 1.15, 32.0)
			_add_omni(Vector3( 44.0, 7.6, float(z_i)), Color(1.0, 0.86, 0.64), 1.15, 32.0)
	for x_i in range(-180, 181, 40):
		_add_cyl(Vector3(float(x_i), 4.5, 130.0), 0.10, 0.15, 9.0, mat_dark_steel, 8)
		_add_box(Vector3(float(x_i), 8.95, 130.0), Vector3(0.4, 0.18, 1.1), mat_neon_gold)
		if ((x_i + 180) / 40) % 2 == 0:
			_add_omni(Vector3(float(x_i), 8.2, 130.0), Color(1.0, 0.88, 0.66), 1.1, 34.0)

	# Crisp matte-white architectural road lane markings & zebra crosswalks (Xcons boulevard aesthetic)
	var mat_road_paint := StandardMaterial3D.new()
	mat_road_paint.albedo_color = Color(0.84, 0.86, 0.88)
	mat_road_paint.roughness = 0.72
	for x_d in range(-180, 181, 14):
		_add_box(Vector3(float(x_d), 0.015, 138.0), Vector3(6.5, 0.02, 0.22), mat_road_paint)
	for cw in range(-5, 6):
		_add_box(Vector3(float(cw) * 1.4, 0.018, 126.5), Vector3(0.65, 0.02, 4.2), mat_road_paint)
	for z_d in range(-260, 100, 16):
		_add_box(Vector3(-56.0, 0.015, float(z_d)), Vector3(0.20, 0.02, 6.2), mat_road_paint)
		_add_box(Vector3( 56.0, 0.015, float(z_d)), Vector3(0.20, 0.02, 6.2), mat_road_paint)

# ============================================================
# 2. HO BAN NGUYET + GLOWING LED PEDESTRIAN BRIDGE + LOTUS PAVILION
#    (Matches the exact Lumion reference image aesthetic!)
# ============================================================
func _build_ho_ban_nguyet_and_bridge() -> void:
	var lake_z: float = -302.9
	# Dark reflective crescent water surface (R = 54m semicircle North of Z = -302.9, plus gentle pond rim)
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water_night.gdshader") as Shader
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 64
	var r_lake: float = 53.6
	for i in range(segs):
		var a0: float = PI * float(i) / float(segs)
		var a1: float = PI * float(i + 1) / float(segs)
		var p0 := Vector3(0.0, 0.38, lake_z)
		var p1 := Vector3(cos(a0) * r_lake, 0.38, lake_z - sin(a0) * r_lake)
		var p2 := Vector3(cos(a1) * r_lake, 0.38, lake_z - sin(a1) * r_lake)
		wst.set_normal(Vector3.UP)
		wst.add_vertex(p0)
		wst.add_vertex(p2)
		wst.add_vertex(p1)
	var lake_mi := MeshInstance3D.new()
	lake_mi.mesh = wst.commit()
	lake_mi.material_override = water_mat
	add_child(lake_mi)

	# 5 Concentric Granite Amphitheater Tiers around outer crescent (R = 45..54m)
	for tier in range(5):
		var r_in: float = 46.2 + float(tier) * 1.65
		var r_out: float = r_in + 1.65
		var y_top: float = 0.72 + float(tier) * 0.24
		_add_arc_ring(Vector3(0.0, 0.0, lake_z), r_in, r_out, y_top, 48, mat_granite)

	# South waterfront granite embankment & glowing cyan waterline strip
	_add_box(Vector3(0.0, 0.42, lake_z + 2.2), Vector3(114.0, 0.84, 5.2), mat_granite)
	_add_box(Vector3(0.0, 0.86, lake_z - 0.35), Vector3(106.0, 0.09, 0.14), mat_neon_cyan)

	# --- ILLUMINATED ARCHED PEDESTRIAN BRIDGE (Z = -274 -> -362) ---
	# Glossy dark slate-teal tiled deck with real curved elevation profile & glowing side rails!
	var n_steps: int = 56
	var z_start: float = -274.0
	var z_end: float = -362.0
	var deck_st := SurfaceTool.new()
	deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt_st := SurfaceTool.new()
	skirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_pts_l: Array[Vector3] = []
	var rail_pts_r: Array[Vector3] = []

	for i in range(n_steps + 1):
		var f: float = float(i) / float(n_steps)
		var z: float = lerpf(z_start, z_end, f)
		var y: float = get_bridge_y(z)
		var hw: float = get_bridge_half_width(z)
		rail_pts_l.append(Vector3(-hw, y, z))
		rail_pts_r.append(Vector3( hw, y, z))

		if i < n_steps:
			var f2: float = float(i + 1) / float(n_steps)
			var z2: float = lerpf(z_start, z_end, f2)
			var y2: float = get_bridge_y(z2)
			var hw2: float = get_bridge_half_width(z2)
			var v0: float = f * 26.0
			var v1: float = f2 * 26.0
			var u0: float = hw * 0.45
			var u1: float = hw2 * 0.45
			# Top glossy tiled deck
			var p0 := Vector3(-hw,  y,  z)
			var p1 := Vector3( hw,  y,  z)
			var p2 := Vector3( hw2, y2, z2)
			var p3 := Vector3(-hw2, y2, z2)
			deck_st.set_normal(Vector3.UP)
			deck_st.set_uv(Vector2(-u0, v0)); deck_st.add_vertex(p0)
			deck_st.set_uv(Vector2( u0, v0)); deck_st.add_vertex(p1)
			deck_st.set_uv(Vector2( u1, v1)); deck_st.add_vertex(p2)
			deck_st.set_uv(Vector2(-u0, v0)); deck_st.add_vertex(p0)
			deck_st.set_uv(Vector2( u1, v1)); deck_st.add_vertex(p2)
			deck_st.set_uv(Vector2(-u1, v1)); deck_st.add_vertex(p3)

			# Dark structural fascia skirts along left & right deck edges
			var th: float = 0.48
			skirt_st.set_normal(Vector3.LEFT)
			skirt_st.add_vertex(p0); skirt_st.add_vertex(p3); skirt_st.add_vertex(p3 - Vector3(0, th, 0))
			skirt_st.add_vertex(p0); skirt_st.add_vertex(p3 - Vector3(0, th, 0)); skirt_st.add_vertex(p0 - Vector3(0, th, 0))
			skirt_st.set_normal(Vector3.RIGHT)
			skirt_st.add_vertex(p1); skirt_st.add_vertex(p2 - Vector3(0, th, 0)); skirt_st.add_vertex(p2)
			skirt_st.add_vertex(p1); skirt_st.add_vertex(p1 - Vector3(0, th, 0)); skirt_st.add_vertex(p2 - Vector3(0, th, 0))

	deck_st.generate_normals()
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = deck_st.commit()
	deck_mi.material_override = mat_bridge_tile
	add_child(deck_mi)

	skirt_st.generate_normals()
	var skirt_mi := MeshInstance3D.new()
	skirt_mi.mesh = skirt_st.commit()
	skirt_mi.material_override = mat_dark_steel
	add_child(skirt_mi)

	# Multi-Bar Curved Neon Cyan-Mint Illuminated Guardrails (top glowing handrail + 4 slender glowing rails + vertical posts!)
	var rail_heights: Array[float] = [0.22, 0.44, 0.66, 0.88, 1.12]
	var rail_radii: Array[float]   = [0.032, 0.026, 0.026, 0.026, 0.068]
	for side_pts in [rail_pts_l, rail_pts_r]:
		for rh_i in range(rail_heights.size()):
			var h_off: float = rail_heights[rh_i]
			var r_rad: float = rail_radii[rh_i]
			var mat_r: Material = mat_neon_cyan
			_build_polyline_tube(side_pts, h_off, r_rad, mat_r)
		# Vertical railing stanchions every ~2.4m + glowing purple/cyan base accent lights
		for i in range(0, side_pts.size(), 2):
			var bp: Vector3 = side_pts[i]
			_add_cyl(bp + Vector3(0.0, 0.56, 0.0), 0.038, 0.044, 1.12, mat_neon_cyan, 6)
			# Small purple/cyan LED uplight pod along curb edge (matches reference image!)
			var curb_mat: Material = mat_neon_pink if (absf(bp.z + 318.0) < 16.0) else mat_neon_cyan
			_add_box(bp + Vector3(0.0, 0.05, 0.0), Vector3(0.18, 0.09, 0.95), curb_mat)

	# Smooth, evenly balanced cyan OmniLight pools along the bridge (soft glow on tiles & walkers, zero clipping!)
	for z_l in [-278.0, -287.0, -296.0, -305.0, -331.0, -342.0, -352.0]:
		var y_l: float = get_bridge_y(z_l) + 1.25
		var hw_l: float = get_bridge_half_width(z_l) - 0.35
		_add_omni(Vector3(-hw_l, y_l, z_l), Color(0.18, 0.98, 0.84), 1.25, 14.5)
		_add_omni(Vector3( hw_l, y_l, z_l), Color(0.18, 0.98, 0.84), 1.25, 14.5)

	# --- ICONIC GLOWING PINK-MAGENTA LOTUS PAVILION AT BRIDGE CROWN (Z = -318.0) ---
	var lotus_y: float = get_bridge_y(-318.0)
	var lotus_res: PackedScene = load("res://assets/models/lotus_pavilion.glb") as PackedScene
	if lotus_res:
		var lotus_inst: Node3D = lotus_res.instantiate()
		lotus_inst.position = Vector3(0.0, lotus_y, -318.0)
		lotus_inst.scale = Vector3(1.12, 1.12, 1.12)
		_boost_lotus_emission(lotus_inst)
		add_child(lotus_inst)
	# Balanced Magenta-Pink & Soft Cyan Hero Lights inside the Lotus Pavilion (no nuclear blowout!)
	_add_omni(Vector3(0.0, lotus_y + 4.8, -318.0), Color(1.0, 0.36, 0.78), 2.65, 34.0, true)
	_add_omni(Vector3(0.0, lotus_y + 1.8, -313.0), Color(1.0, 0.44, 0.82), 1.35, 18.0)
	_add_omni(Vector3(0.0, lotus_y + 8.4, -318.0), Color(0.55, 0.98, 0.94), 1.55, 28.0)

	# Glowing Lime-Yellow Arched Light Tunnel right behind the Lotus Pavilion (Z = -332..-346, just like reference!)
	for t_i in range(6):
		var tz: float = -331.0 - float(t_i) * 2.8
		var ty: float = get_bridge_y(tz)
		var arch_pts: Array[Vector3] = []
		for s in range(17):
			var a: float = PI * float(s) / 16.0
			arch_pts.append(Vector3(cos(a) * 4.4, ty + sin(a) * 4.2, tz))
		_build_polyline_tube(arch_pts, 0.0, 0.075, mat_neon_lime)
	_add_omni(Vector3(0.0, get_bridge_y(-338.0) + 3.2, -338.0), Color(0.84, 0.98, 0.30), 1.25, 18.0)

	# Animated Illuminated Water Fountain Jets on Left & Right of the Lotus Bridge!
	var jet_mat := StandardMaterial3D.new()
	jet_mat.albedo_color = Color(0.72, 0.94, 0.98, 0.70)
	jet_mat.emission_enabled = true
	jet_mat.emission = Color(0.24, 0.82, 0.96)
	jet_mat.emission_energy_multiplier = 1.65
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for fx in [-20.0, -14.0, 14.0, 20.0]:
		var jet := _add_cyl(Vector3(fx, 3.6, -318.0), 0.14, 0.65, 6.4, jet_mat, 10)
		fountain_plumes.append(jet)

func _boost_lotus_emission(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D:
					var dup := sm.duplicate() as StandardMaterial3D
					if dup.resource_name.contains("Petal"):
						dup.emission_enabled = true
						dup.emission_energy_multiplier = 1.95
						dup.roughness = 0.28
					elif dup.resource_name.contains("Cyan"):
						dup.emission_enabled = true
						dup.emission = Color(0.62, 0.98, 0.96)
						dup.emission_energy_multiplier = 2.55
					elif dup.resource_name.contains("Orb"):
						dup.emission_enabled = true
						dup.emission = Color(1.0, 0.45, 0.85)
						dup.emission_energy_multiplier = 3.0
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_boost_lotus_emission(ch)

func _build_polyline_tube(pts: Array[Vector3], y_off: float, rad: float, mat: Material) -> void:
	if pts.size() < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 8
	var prev_ring: Array[Vector3] = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i] + Vector3(0.0, y_off, 0.0)
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tang = (pts[i] - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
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
				var a0: Vector3 = prev_ring[j]
				var a1: Vector3 = prev_ring[jn]
				var b1: Vector3 = ring[jn]
				var b0: Vector3 = ring[j]
				st.add_vertex(a0); st.add_vertex(b1); st.add_vertex(a1)
				st.add_vertex(a0); st.add_vertex(b0); st.add_vertex(b1)
		prev_ring = ring
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

func _add_arc_ring(center: Vector3, r_in: float, r_out: float, h: float, segs: int, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0: float = PI * float(i) / float(segs)
		var a1: float = PI * float(i + 1) / float(segs)
		var c0 := cos(a0); var s0 := sin(a0)
		var c1 := cos(a1); var s1 := sin(a1)
		var p0 := center + Vector3(c0 * r_in,  h, -s0 * r_in)
		var p1 := center + Vector3(c0 * r_out, h, -s0 * r_out)
		var p2 := center + Vector3(c1 * r_out, h, -s1 * r_out)
		var p3 := center + Vector3(c1 * r_in,  h, -s1 * r_in)
		# Top face
		st.set_normal(Vector3.UP)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)
		st.add_vertex(p0); st.add_vertex(p3); st.add_vertex(p2)
		# Inner riser face
		var b0 := Vector3(p0.x, 0.0, p0.z)
		var b3 := Vector3(p3.x, 0.0, p3.z)
		st.add_vertex(b0); st.add_vertex(p3); st.add_vertex(p0)
		st.add_vertex(b0); st.add_vertex(b3); st.add_vertex(p3)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

# ============================================================
# 3. CONG CHINH KTX KHU B (Z = +112m, 1:1 CAD, NIGHT LED!)
# ============================================================
func _build_cong_chinh() -> void:
	var gz: float = 112.0
	# Main Granite Monument Wall with Backlit Gold "KY TUC XA KHU B" Signboard!
	_add_box(Vector3(0.0, 1.85, gz), Vector3(17.8, 3.4, 1.1), mat_granite)
	var sign_f := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(16.8, 3.0)
	sign_f.mesh = qm
	sign_f.material_override = mat_gate_sign
	sign_f.position = Vector3(0.0, 1.95, gz + 0.58)
	add_child(sign_f)

	# Iconic Cobalt V-Wing Gate Canopy (5 stacked sweeping architectural fins + cyan/gold LED edges!)
	for k in range(5):
		var fy: float = 4.5 + float(k) * 0.52
		var fw: float = 35.6 - float(k) * 0.7
		_add_box(Vector3(0.0, fy, gz), Vector3(fw, 0.24, 5.2 - float(k) * 0.3), mat_cobalt)
		if k == 0 or k == 4:
			_add_box(Vector3(0.0, fy, gz + 2.65 - float(k) * 0.15), Vector3(fw, 0.08, 0.08), mat_neon_cyan)
	# Twin inclined steel portal piers
	for sx in [-12.2, 12.2]:
		_add_box(Vector3(sx, 3.4, gz), Vector3(1.1, 6.8, 2.2), mat_dark_steel)
		_add_box(Vector3(sx, 3.4, gz + 1.15), Vector3(0.14, 6.2, 0.08), mat_neon_gold)
	# Twin Guardhouses at X = +-29.5m
	for sx in [-29.5, 29.5]:
		_add_box(Vector3(sx, 1.6, gz - 1.5), Vector3(4.6, 3.2, 4.2), mat_podium_night)
		_add_box(Vector3(sx, 3.45, gz - 1.5), Vector3(6.2, 0.45, 5.8), mat_cobalt)
	# 5-Flag Monument Plinth right behind the gate (Z = +97m)
	_add_box(Vector3(0.0, 0.64, 97.0), Vector3(16.0, 1.28, 3.6), mat_granite)
	for f_i in range(-2, 3):
		_add_cyl(Vector3(float(f_i) * 3.1, 5.8, 97.0), 0.05, 0.08, 10.4, mat_dark_steel, 8)
	# Balanced warm & soft cyan fill lights on Cong Chinh (even illumination, zero overexposure!)
	_add_omni(Vector3(0.0, 5.6, gz + 6.5), Color(1.0, 0.88, 0.66), 1.85, 30.0)
	_add_omni(Vector3(-12.5, 4.4, gz + 4.5), Color(0.28, 0.86, 0.98), 1.10, 22.0)
	_add_omni(Vector3( 12.5, 4.4, gz + 4.5), Color(0.28, 0.86, 0.98), 1.10, 22.0)
	_add_omni(Vector3(0.0, 5.0, gz - 10.0), Color(1.0, 0.88, 0.68), 1.30, 26.0)

# ============================================================
# 4. ALL 22 ILLUMINATED KTX DORMITORY TOWERS (BA-BE, E1, G1, F1-F2)
#    Exact 1:1 CAD positions creating an authentic illuminated night skyline!
# ============================================================
func _build_dormitories_22_towers() -> void:
	# [x, cad_y (-> -z), w, d, floors]
	var towers: Array = [
		# BA Cluster (West Front)
		[-96.0,  -48.0, 29.7, 73.2, 12],
		[-148.0, -54.0, 27.3, 63.8, 12],
		[-198.0, -54.0, 28.5, 62.7, 12],
		[-148.0,  28.0, 27.4, 63.8, 12],
		# BB Cluster (East Front)
		[ 94.0,  -72.0, 32.0, 31.3, 12],
		[ 94.0,  -22.0, 32.0, 38.3, 10],
		[ 148.0, -52.0, 30.8, 68.5, 12],
		[ 162.0,  18.0, 68.9, 29.0, 12],
		[ 148.0,  78.0, 30.9, 68.5, 12],
		# BC Cluster (West Rear)
		[-98.0,  125.0, 34.5, 74.3, 12],
		[-98.0,  218.0, 34.5, 75.5, 12],
		[-164.0, 178.0, 46.3, 117.3, 14],
		# BD Cluster (East Rear)
		[ 94.0,  112.0, 33.3, 38.3, 12],
		[ 98.0,  204.0, 34.4, 75.5, 12],
		[ 166.0, 178.0, 51.0, 117.3, 14],
		# BE Twin 16-Story Towers right behind Ho Ban Nguyet (cad_y = +386 -> z = -386!)
		[-22.0,  386.0, 32.0, 24.5, 16],
		[ 22.0,  386.0, 32.0, 24.5, 16],
		# E1, G1, F1, F2 North Axis Towers framing Ho Ban Nguyet skyline!
		[-92.0,  340.0, 38.0, 28.0, 14],
		[ 92.0,  340.0, 38.0, 28.0, 14],
		[-64.0,  438.0, 42.0, 26.0, 16],
		[ 64.0,  438.0, 42.0, 26.0, 16],
	]
	for t in towers:
		var tx: float = t[0]
		var tz: float = -float(t[1])
		var tw: float = t[2]
		var td: float = t[3]
		var h_total: float = float(t[4]) * 3.15
		var pod_h: float = 6.4
		# 2-story illuminated podium
		_add_box(Vector3(tx, pod_h * 0.5, tz), Vector3(tw + 1.4, pod_h, td + 1.4), mat_podium_night)
		# Main illuminated residential tower with warm & cool window grid
		var body_h: float = h_total - pod_h
		_add_box(Vector3(tx, pod_h + body_h * 0.5, tz), Vector3(tw, body_h, td), mat_dorm_night)
		# Subtle rooftop crown parapet + glowing architectural roof beacon line
		_add_box(Vector3(tx, h_total + 0.55, tz), Vector3(tw + 0.6, 1.1, td + 0.6), mat_dark_steel)
		_add_box(Vector3(tx, h_total + 1.15, tz + td * 0.5), Vector3(tw * 0.85, 0.14, 0.14), mat_neon_gold)

# ============================================================
# 5. SCULPTED ORGANIC 3D TREES & ROYAL PALMS (ZERO PRIMITIVE BALLS!)
# ============================================================
func _build_park_and_landscape() -> void:
	var tree_scn: PackedScene = load("res://assets/models/tropical_tree.glb") as PackedScene
	var palm_scn: PackedScene = load("res://assets/models/palm_tree.glb") as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	# Frame Ho Ban Nguyet banks, park avenues & Cong Chinh islands with realistic organic trees!
	var tree_pts: Array[Vector3] = []
	for a_i in range(14):
		var a: float = 0.12 + PI * 0.92 * float(a_i) / 13.0
		if absf(cos(a)) < 0.18:
			continue
		tree_pts.append(Vector3(cos(a) * 58.0, 0.2, -302.9 - sin(a) * 58.0))
	for z_p in [-282.0, -264.0, -245.0, -215.0, -165.0, -110.0, -45.0, 20.0, 82.0]:
		tree_pts.append(Vector3(-42.0, 0.15, z_p))
		tree_pts.append(Vector3( 42.0, 0.15, z_p))
	for gx in [-26.0, -16.0, 16.0, 26.0]:
		tree_pts.append(Vector3(gx, 0.18, 92.0))
		tree_pts.append(Vector3(gx, 0.18, 124.0))

	for i in range(tree_pts.size()):
		var use_palm: bool = (i % 3 == 0)
		var scn: PackedScene = palm_scn if use_palm else tree_scn
		if scn:
			var inst: Node3D = scn.instantiate()
			inst.position = tree_pts[i]
			inst.rotation.y = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(0.95, 1.32)
			inst.scale = Vector3(sc, sc, sc)
			add_child(inst)

# ============================================================
# 6. OPTIONAL 1.0m REFLECTIVE NIGHT FLOODWATER (TOGGLE WITH 'F')
# ============================================================
func _build_flood_plane() -> void:
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://shaders/water_night.gdshader") as Shader
	fmat.set_shader_parameter("deep_color", Vector3(0.07, 0.06, 0.04))
	fmat.set_shader_parameter("shallow_color", Vector3(0.14, 0.11, 0.07))
	fmat.set_shader_parameter("water_roughness", 0.06)
	fmat.set_shader_parameter("wave_strength", 0.11)
	fmat.set_shader_parameter("flow_speed", 0.85)
	fmat.set_shader_parameter("neon_shimmer", 0.85)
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
	for i in range(fountain_plumes.size()):
		var j := fountain_plumes[i]
		var pulse: float = 0.84 + 0.24 * sin(t * 3.4 + float(i) * 1.4)
		j.scale.y = pulse
		j.position.y = 0.4 + 3.2 * pulse
