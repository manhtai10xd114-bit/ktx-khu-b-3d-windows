class_name CameraController
extends Camera3D

## Clean Lumion / Drone Architectural Camera with 6 Real-World KTX Khu B Presets:
## 1: Sân Khấu Đa Năng ĐHQG-HCM (Hero Concert Front View!)
## 2: Toàn Cảnh Khu Thể Thao & Sân Khấu 130x76m (3/4 Flycam)
## 3: Flycam Công Viên Cột Cờ (#flycam-khub-cotco)
## 4: Đi bộ Quảng trường Cột Cờ
## 5: Quảng trường Ngôi Sao, Hồ Bán Nguyệt & Cụm BE (L: Cầu Hoa Sen LED)
## 6: Cổng Chính KTX Khu B & Toàn Khu 22 Tòa BA-BE

var yaw: float = 0.0
var pitch: float = 0.0
var target_pos: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var target_pitch: float = 0.0
var lerping_preset: bool = false
var move_speed: float = 14.0
var dragging: bool = false
var mouse_captured: bool = false

func _ready() -> void:
	fov = 56.0
	far = 1800.0
	near = 0.15
	apply_preset(1, true)

func apply_preset(idx: int, instant: bool = false) -> void:
	var p := Vector3(0.0, 5.2, -44.0)
	var look := Vector3(0.0, 4.6, -86.0)
	match idx:
		1:
			# Hero Front View of Sân Khấu Đa Năng ĐHQG-HCM (matches san_khau_quang_truong_dem!)
			p = Vector3(0.0, 5.2, -44.5)
			look = Vector3(0.0, 4.8, -86.0)
			move_speed = 12.0
		2:
			# 3/4 Flycam over the entire 130x76m Multi-purpose Stage & Sports Complex
			p = Vector3(56.0, 46.0, 26.0)
			look = Vector3(0.0, 2.0, -34.0)
			move_speed = 24.0
		3:
			# Hero #flycam-khub-cotco Drone Angle overlooking Cong Vien Cot Co!
			p = Vector3(54.0, 56.0, -118.0)
			look = Vector3(-4.0, 1.0, -200.0)
			move_speed = 26.0
		4:
			# Eye-level walkthrough inside Cong Vien Cot Co Circular Plaza
			p = Vector3(0.0, 2.2, -162.0)
			look = Vector3(0.0, 5.5, -210.0)
			move_speed = 8.0
		5:
			# Star Forecourt, Crescent Basin / Ho Ban Nguyet & Polychrome BE_E02/E03
			p = Vector3(36.0, 22.0, -252.0)
			look = Vector3(0.0, 8.0, -326.0)
			move_speed = 18.0
		6:
			# Exact #flycam-khub-congchinh Drone Angle overlooking Cổng Chính & all BA-BE towers!
			p = Vector3(0.0, 56.0, 178.0)
			look = Vector3(0.0, 10.0, -140.0)
			move_speed = 36.0

	var dir: Vector3 = (look - p).normalized()
	target_pos = p
	target_yaw = atan2(-dir.x, -dir.z)
	target_pitch = clampf(asin(dir.y), -1.42, 1.42)

	if instant:
		position = target_pos
		yaw = target_yaw
		pitch = target_pitch
		rotation = Vector3(pitch, yaw, 0.0)
		lerping_preset = false
	else:
		lerping_preset = true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mouse_captured:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			mouse_captured = true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			move_speed = clampf(move_speed * 1.18, 2.5, 110.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			move_speed = clampf(move_speed / 1.18, 2.5, 110.0)
	elif event is InputEventMouseMotion and (dragging or mouse_captured):
		var mm := event as InputEventMouseMotion
		lerping_preset = false
		yaw -= mm.relative.x * 0.0028
		pitch = clampf(pitch - mm.relative.y * 0.0028, -1.45, 1.45)
		rotation = Vector3(pitch, yaw, 0.0)
	elif event is InputEventKey and event.pressed:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE and mouse_captured:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			mouse_captured = false

func _process(delta: float) -> void:
	var inp := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):    inp.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):  inp.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):  inp.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): inp.x += 1.0
	if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE): inp.y += 1.0
	if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_CTRL):  inp.y -= 1.0

	if inp.length_squared() > 0.001:
		lerping_preset = false
		var spd: float = move_speed * (2.4 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		var move_vec: Vector3 = (global_basis * Vector3(inp.x, 0.0, inp.z)).normalized() * spd * delta
		move_vec.y += inp.y * spd * 0.75 * delta
		position += move_vec
		position.y = maxf(position.y, 1.4)
	elif lerping_preset:
		var k: float = 1.0 - exp(-4.8 * delta)
		position = position.lerp(target_pos, k)
		yaw = lerp_angle(yaw, target_yaw, k)
		pitch = lerpf(pitch, target_pitch, k)
		rotation = Vector3(pitch, yaw, 0.0)
		if position.distance_to(target_pos) < 0.08:
			lerping_preset = false
