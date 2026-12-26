class_name CrowdAnimator
extends Node3D

## Spawns and smoothly animates 38 sculpted articulated 3D Lumion-style pedestrians
## strolling along the illuminated LED bridge, admiring the glowing Lotus Pavilion,
## and walking around Ho Ban Nguyet & Cong Chinh!

class Walker:
	var root: Node3D
	var left_leg: Node3D
	var right_leg: Node3D
	var left_arm: Node3D
	var right_arm: Node3D
	var upper_body: Node3D
	var lane_x: float
	var z_min: float
	var z_max: float
	var z_pos: float
	var dir: float
	var speed: float
	var phase: float
	var is_bridge: bool
	var static_pose: bool

var walkers: Array[Walker] = []

func spawn_crowd() -> void:
	var models: Array[PackedScene] = []
	for i in range(6):
		var p := "res://assets/models/human_%d.glb" % i
		if ResourceLoader.exists(p):
			models.append(load(p) as PackedScene)
	if models.is_empty():
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 4042

	# 1. Foreground & Midground Iconic Bridge Strollers (matching exact composition of reference photo!)
	var hero_specs: Array = [
		# [model_idx, x, z, dir (+1 south toward camera, -1 north toward lotus), speed, static]
		[0, -2.55, -288.5,  1.0, 0.78, false], # Man in striped polo strolling toward viewer (left foreground)
		[1, -1.35, -289.8,  1.0, 0.78, false], # Woman in white graphic tee & jeans beside him
		[2, -0.35, -288.2, -1.0, 0.72, false], # Student with brown backpack walking toward Lotus Pavilion
		[3,  0.30, -286.2, -1.0, 0.65, false], # Woman in bright pink zip jacket + ponytail foreground
		[4,  1.85, -286.4, -1.0, 0.55, false], # Man in dark shirt foreground right
		[5,  3.25, -291.0, -1.0, 0.00, true],  # Woman admiring water along right neon rail
		[4,  3.35, -292.2, -1.0, 0.00, true],  # Companion leaning near right neon rail
	]
	for hs in hero_specs:
		_add_walker(models[hs[0] % models.size()], hs[1], hs[2], -356.0, -276.0, hs[3], hs[4], true, hs[5], rng.randf_range(0.0, TAU))

	# 2. Additional lively walkers & couples along the glowing LED Bridge & Lotus Plaza
	for i in range(22):
		var m_idx: int = i % models.size()
		var z0: float = rng.randf_range(-350.0, -293.0)
		var hw: float = CampusBuilder.get_bridge_half_width(z0) - 0.85
		var x0: float = rng.randf_range(-hw, hw)
		var st_pose: bool = (absf(z0 + 318.0) < 9.5 and i % 3 == 0)
		var spd: float = 0.0 if st_pose else rng.randf_range(0.68, 1.15)
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		_add_walker(models[m_idx], x0, z0, -356.0, -276.0, dir, spd, true, st_pose, rng.randf_range(0.0, TAU))

	# 3. Students walking in front of Cong Chinh KTX Khu B (Z = +120..+125)
	for i in range(9):
		var m_idx: int = (i + 2) % models.size()
		var w := _add_walker(models[m_idx], rng.randf_range(-24.0, 24.0), 120.5 + (i % 2) * 2.2, 118.0, 126.0, 1.0, rng.randf_range(0.75, 1.05), false, false, rng.randf_range(0.0, TAU))
		w.root.rotation.y = PI * 0.5 if (i % 2 == 0) else -PI * 0.5

func _add_walker(scn: PackedScene, x: float, z: float, zmin: float, zmax: float, dir: float, spd: float, on_bridge: bool, is_static: bool, ph: float) -> Walker:
	var inst: Node3D = scn.instantiate()
	var y: float = CampusBuilder.get_bridge_y(z) if on_bridge else 0.16
	inst.position = Vector3(x, y, z)
	inst.rotation.y = 0.0 if dir > 0.0 else PI
	add_child(inst)

	var w := Walker.new()
	w.root = inst
	w.left_leg = inst.find_child("LeftLeg", true, false) as Node3D
	w.right_leg = inst.find_child("RightLeg", true, false) as Node3D
	w.left_arm = inst.find_child("LeftArm", true, false) as Node3D
	w.right_arm = inst.find_child("RightArm", true, false) as Node3D
	w.upper_body = inst.find_child("UpperBody", true, false) as Node3D
	w.lane_x = x
	w.z_min = zmin
	w.z_max = zmax
	w.z_pos = z
	w.dir = dir
	w.speed = spd
	w.phase = ph
	w.is_bridge = on_bridge
	w.static_pose = is_static
	walkers.append(w)
	return w

func _process(delta: float) -> void:
	for w in walkers:
		if w.static_pose:
			# Subtle natural breathing / head-turn idle motion
			w.phase += delta * 1.4
			if w.upper_body:
				w.upper_body.position.y = sin(w.phase) * 0.008
			continue

		if w.is_bridge:
			w.z_pos += w.dir * w.speed * delta
			if w.z_pos > w.z_max:
				w.z_pos = w.z_max
				w.dir = -1.0
				w.root.rotation.y = PI
			elif w.z_pos < w.z_min:
				w.z_pos = w.z_min
				w.dir = 1.0
				w.root.rotation.y = 0.0
			var hw: float = CampusBuilder.get_bridge_half_width(w.z_pos) - 0.75
			var x_clamped: float = clampf(w.lane_x, -hw, hw)
			var y: float = CampusBuilder.get_bridge_y(w.z_pos)
			w.root.position = Vector3(x_clamped, y, w.z_pos)
		else:
			var move_dir: float = 1.0 if w.root.rotation.y > 0.0 else -1.0
			w.root.position.x += move_dir * w.speed * delta
			if w.root.position.x > 30.0:
				w.root.rotation.y = -PI * 0.5
			elif w.root.position.x < -30.0:
				w.root.rotation.y = PI * 0.5

		# Smooth natural articulated leg & arm walking swing!
		w.phase += delta * w.speed * 5.8
		var swing: float = sin(w.phase) * 0.42
		if w.left_leg:
			w.left_leg.rotation.x = swing
		if w.right_leg:
			w.right_leg.rotation.x = -swing
		if w.left_arm:
			w.left_arm.rotation.x = -swing * 0.65
		if w.right_arm:
			w.right_arm.rotation.x = swing * 0.65
		if w.upper_body:
			w.upper_body.position.y = absf(sin(w.phase)) * 0.028
