class_name CrowdAnimator
extends Node3D

## Spawns and animates sculpted articulated 3D students across:
## - Live performers on San Khau Da Nang deck + cheering audience on 7-tier amphitheater
## - Joggers running along the 4-lane red Tartan track
## - Students strolling Cong Vien Cot Co circular walkway, axial paths & Cong Chinh

class Walker:
	var root: Node3D
	var left_leg: Node3D
	var right_leg: Node3D
	var left_arm: Node3D
	var right_arm: Node3D
	var upper_body: Node3D
	var mode: String # "ring", "axial_z", "axial_x", "idle_stage", "jog_track"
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
	var base_y: float

var walkers: Array[Walker] = []
var stage_crowd_group: Node3D

func set_stage_crowd_visible(vis: bool) -> void:
	if stage_crowd_group:
		stage_crowd_group.visible = vis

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

	stage_crowd_group = Node3D.new()
	add_child(stage_crowd_group)

	# 1. 6 Live Student Band / Performers on the Sân Khấu Đa Năng Deck (Y = 1.66m, Z = -84.5m, facing South +Z!)
	var perf_x: Array[float] = [-6.4, -3.8, -1.4, 0.2, 2.8, 5.8]
	for i in range(perf_x.size()):
		_add_idle_person(models[i % models.size()], Vector3(perf_x[i], 1.66, -84.2 + (i % 2) * 1.1), 0.0, rng.randf_range(0.0, TAU), stage_crowd_group)

	# 2. 22 Spectators on the 7-Tier Amphitheater & Event Plaza watching the Stage (facing North PI!)
	for step_i in range(6):
		var z_t: float = (-86.0 + 7.2) + float(step_i) * 1.85
		var y_t: float = 1.48 - float(step_i) * 0.18 + 0.05
		for side_x in [-9.2, -5.0, 5.2, 9.4]:
			if (step_i + int(absf(side_x))) % 2 == 0:
				var jx: float = side_x + rng.randf_range(-1.4, 1.4)
				_add_idle_person(models[rng.randi() % models.size()], Vector3(jx, y_t, z_t), PI, rng.randf_range(0.0, TAU), stage_crowd_group)
	# Foreground plaza spectators facing stage
	for px in [-9.5, -6.2, -3.2, 3.2, 6.4, 9.8]:
		_add_idle_person(models[rng.randi() % models.size()], Vector3(px, 0.25, -55.0 + rng.randf_range(-2.2, 2.2)), PI, rng.randf_range(0.0, TAU), stage_crowd_group)

	# 3. 6 Joggers running along the 4-lane Red Tartan Track (X = +-31.2m, Z = -44..+28m!)
	for i in range(6):
		var tx: float = (-32.0 + (i % 3) * 0.9) if (i < 3) else (30.4 + (i % 3) * 0.9)
		_add_line_walker(models[i % models.size()], "axial_z", tx, rng.randf_range(-40.0, 24.0), -44.0, 28.0, 1.0 if i % 2 == 0 else -1.0, rng.randf_range(2.2, 2.9), rng.randf_range(0.0, TAU), stage_crowd_group)

	# 4. 14 Students strolling around Cong Vien Cot Co Outer Circular Ring Walkway (R = 20.8m, Z = -190)!
	for i in range(14):
		var a0: float = TAU * float(i) / 14.0
		var r0: float = 20.6 + (i % 2) * 0.9
		var d: float = 1.0 if (i % 2 == 0) else -1.0
		_add_ring_walker(models[i % models.size()], -190.0, r0, a0, d, rng.randf_range(0.032, 0.052), rng.randf_range(0.0, TAU))

	# 5. 10 Students walking along the 4 axial walkways of Cong Vien Cot Co & toward Star Forecourt
	for i in range(10):
		var m := models[(i + 1) % models.size()]
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		if i < 6:
			_add_line_walker(m, "axial_z", rng.randf_range(-1.3, 1.3), rng.randf_range(-270.0, -144.0), -276.0, -142.0, dir, rng.randf_range(0.85, 1.25), rng.randf_range(0.0, TAU), self)
		else:
			_add_line_walker(m, "axial_x", -190.0 + rng.randf_range(-1.2, 1.2), rng.randf_range(-42.0, 42.0), -44.0, 44.0, dir, rng.randf_range(0.85, 1.25), rng.randf_range(0.0, TAU), self)

	# 6. 8 Students walking in front of Cong Chinh KTX Khu B (Z = +121)
	for i in range(8):
		_add_line_walker(models[(i + 3) % models.size()], "axial_x", 120.5 + (i % 2) * 1.8, rng.randf_range(-24.0, 24.0), -28.0, 28.0, 1.0 if i % 2 == 0 else -1.0, rng.randf_range(0.80, 1.15), rng.randf_range(0.0, TAU), self)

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

func _add_idle_person(scn: PackedScene, pos: Vector3, rot_y: float, ph: float, parent: Node3D) -> void:
	var inst: Node3D = scn.instantiate()
	inst.position = pos
	inst.rotation.y = rot_y
	parent.add_child(inst)
	var w := _bind_parts(inst)
	w.mode = "idle_stage"; w.phase = ph; w.base_y = pos.y

func _add_ring_walker(scn: PackedScene, cz: float, rad: float, a0: float, dir: float, ang_spd: float, ph: float) -> void:
	var inst: Node3D = scn.instantiate()
	inst.position = Vector3(cos(a0) * rad, 0.25, cz + sin(a0) * rad)
	add_child(inst)
	var w := _bind_parts(inst)
	w.mode = "ring"; w.center_z = cz; w.radius = rad; w.angle = a0; w.dir = dir; w.speed = ang_spd; w.phase = ph

func _add_line_walker(scn: PackedScene, mode_s: String, fixed_c: float, start_v: float, lo_v: float, hi_v: float, dir: float, spd: float, ph: float, parent: Node3D) -> void:
	var inst: Node3D = scn.instantiate()
	inst.position = Vector3(fixed_c, 0.25, start_v) if mode_s == "axial_z" else Vector3(start_v, 0.25, fixed_c)
	parent.add_child(inst)
	var w := _bind_parts(inst)
	w.mode = mode_s; w.fixed_coord = fixed_c; w.pos_val = start_v; w.lo_val = lo_v; w.hi_val = hi_v; w.dir = dir; w.speed = spd; w.phase = ph

func _process(delta: float) -> void:
	for w in walkers:
		if not w.root.is_visible_in_tree():
			continue
		if w.mode == "idle_stage":
			w.phase += delta * 2.6
			if w.upper_body:
				w.upper_body.position.y = sin(w.phase) * 0.015
			if w.left_arm:
				w.left_arm.rotation.x = -0.18 + sin(w.phase * 1.1) * 0.14
			if w.right_arm:
				w.right_arm.rotation.x = -0.18 - sin(w.phase * 1.1) * 0.14
			continue

		var lin_spd: float = w.speed
		if w.mode == "ring":
			w.angle += w.dir * w.speed * delta
			var x: float = cos(w.angle) * w.radius
			var z: float = w.center_z + sin(w.angle) * w.radius
			w.root.position = Vector3(x, 0.255, z)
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

		w.phase += delta * clampf(lin_spd, 0.7, 2.6) * 5.2
		var swing: float = sin(w.phase) * (0.55 if lin_spd > 1.8 else 0.40)
		if w.left_leg:   w.left_leg.rotation.x = swing
		if w.right_leg:  w.right_leg.rotation.x = -swing
		if w.left_arm:   w.left_arm.rotation.x = -swing * 0.65
		if w.right_arm:  w.right_arm.rotation.x = swing * 0.65
		if w.upper_body: w.upper_body.position.y = absf(sin(w.phase)) * 0.028
