class_name CrowdAnimator
extends Node3D

## Spawns and smoothly animates sculpted articulated 3D students strolling through
## Cong Vien Cot Co circular plaza, axial walkways, Star Forecourt, and Cong Chinh!

class Walker:
	var root: Node3D
	var left_leg: Node3D
	var right_leg: Node3D
	var left_arm: Node3D
	var right_arm: Node3D
	var upper_body: Node3D
	var mode: String # "ring", "axial_z", "axial_x"
	var center_z: float
	var radius: float
	var angle: float
	var pos_val: float
	var lo_val: float
	var hi_val: float
	var fixed_coord: float
	var dir: float
	var speed: float
	var phase: float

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
	rng.seed = 2026

	# 1. 14 Students strolling around the Outer Circular Ring Walkway of Cong Vien Cot Co (R = 20.8m, Z = -190)!
	for i in range(14):
		var a0: float = TAU * float(i) / 14.0
		var r0: float = 20.6 + (i % 2) * 0.9
		var d: float = 1.0 if (i % 2 == 0) else -1.0
		_add_ring_walker(models[i % models.size()], -190.0, r0, a0, d, rng.randf_range(0.032, 0.052), rng.randf_range(0.0, TAU))

	# 2. 10 Students walking along the 4 axial walkways of Cong Vien Cot Co & toward Star Forecourt
	for i in range(10):
		var m := models[(i + 1) % models.size()]
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		if i < 6:
			_add_line_walker(m, "axial_z", rng.randf_range(-1.3, 1.3), rng.randf_range(-270.0, -144.0), -276.0, -142.0, dir, rng.randf_range(0.85, 1.25), rng.randf_range(0.0, TAU))
		else:
			_add_line_walker(m, "axial_x", -190.0 + rng.randf_range(-1.2, 1.2), rng.randf_range(-42.0, 42.0), -44.0, 44.0, dir, rng.randf_range(0.85, 1.25), rng.randf_range(0.0, TAU))

	# 3. 8 Students walking in front of Cong Chinh KTX Khu B (Z = +121)
	for i in range(8):
		_add_line_walker(models[(i + 3) % models.size()], "axial_x", 120.5 + (i % 2) * 1.8, rng.randf_range(-24.0, 24.0), -28.0, 28.0, 1.0 if i % 2 == 0 else -1.0, rng.randf_range(0.80, 1.15), rng.randf_range(0.0, TAU))

func _bind_parts(inst: Node3D) -> Walker:
	var w := Walker.new()
	w.root = inst
	w.left_leg = inst.find_child("LeftLeg", true, false) as Node3D
	w.right_leg = inst.find_child("RightLeg", true, false) as Node3D
	w.left_arm = inst.find_child("LeftArm", true, false) as Node3D
	w.right_arm = inst.find_child("RightArm", true, false) as Node3D
	w.upper_body = inst.find_child("UpperBody", true, false) as Node3D
	walkers.append(w)
	return w

func _add_ring_walker(scn: PackedScene, cz: float, rad: float, a0: float, dir: float, ang_spd: float, ph: float) -> void:
	var inst: Node3D = scn.instantiate()
	inst.position = Vector3(cos(a0) * rad, 0.25, cz + sin(a0) * rad)
	add_child(inst)
	var w := _bind_parts(inst)
	w.mode = "ring"; w.center_z = cz; w.radius = rad; w.angle = a0; w.dir = dir; w.speed = ang_spd; w.phase = ph

func _add_line_walker(scn: PackedScene, mode_s: String, fixed_c: float, start_v: float, lo_v: float, hi_v: float, dir: float, spd: float, ph: float) -> void:
	var inst: Node3D = scn.instantiate()
	inst.position = Vector3(fixed_c, 0.25, start_v) if mode_s == "axial_z" else Vector3(start_v, 0.25, fixed_c)
	add_child(inst)
	var w := _bind_parts(inst)
	w.mode = mode_s; w.fixed_coord = fixed_c; w.pos_val = start_v; w.lo_val = lo_v; w.hi_val = hi_v; w.dir = dir; w.speed = spd; w.phase = ph

func _process(delta: float) -> void:
	for w in walkers:
		var lin_spd: float = w.speed
		if w.mode == "ring":
			w.angle += w.dir * w.speed * delta
			var x: float = cos(w.angle) * w.radius
			var z: float = w.center_z + sin(w.angle) * w.radius
			w.root.position = Vector3(x, 0.255, z)
			# Tangent direction for smooth heading
			var tx: float = -sin(w.angle) * w.dir
			var tz: float =  cos(w.angle) * w.dir
			w.root.rotation.y = atan2(tx, tz)
			lin_spd = w.speed * w.radius
		elif w.mode == "axial_z":
			w.pos_val += w.dir * w.speed * delta
			if w.pos_val > w.hi_val:
				w.pos_val = w.hi_val; w.dir = -1.0
			elif w.pos_val < w.lo_val:
				w.pos_val = w.lo_val; w.dir = 1.0
			w.root.position = Vector3(w.fixed_coord, 0.255, w.pos_val)
			w.root.rotation.y = 0.0 if w.dir > 0.0 else PI
		else:
			w.pos_val += w.dir * w.speed * delta
			if w.pos_val > w.hi_val:
				w.pos_val = w.hi_val; w.dir = -1.0
			elif w.pos_val < w.lo_val:
				w.pos_val = w.lo_val; w.dir = 1.0
			w.root.position = Vector3(w.pos_val, 0.255, w.fixed_coord)
			w.root.rotation.y = PI * 0.5 if w.dir > 0.0 else -PI * 0.5

		w.phase += delta * clampf(lin_spd, 0.7, 1.4) * 5.6
		var swing: float = sin(w.phase) * 0.40
		if w.left_leg:   w.left_leg.rotation.x = swing
		if w.right_leg:  w.right_leg.rotation.x = -swing
		if w.left_arm:   w.left_arm.rotation.x = -swing * 0.62
		if w.right_arm:  w.right_arm.rotation.x = swing * 0.62
		if w.upper_body: w.upper_body.position.y = absf(sin(w.phase)) * 0.025
