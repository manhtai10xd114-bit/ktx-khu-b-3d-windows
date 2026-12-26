class_name CameraController
extends Camera3D

## Clean Lumion / Enscape Architectural Walkthrough Camera:
## - 1..4: Smooth cinematic camera presets (Bridge Lotus View, Cong Chinh, Ho Ban Nguyet, Aerial Flycam)
## - WASD + Q/E + Shift: Smooth free walkthrough & flight
## - Right-Mouse Drag (or Left-Click toggle mouse look): Smooth freelook
## - Scroll Wheel: Adjust walk/fly speed

var yaw: float = 0.0
var pitch: float = 0.0
var target_pos: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var target_pitch: float = 0.0
var lerping_preset: bool = false
var move_speed: float = 9.0
var dragging: bool = false
var mouse_captured: bool = false

func _ready() -> void:
	fov = 56.0
	far = 1600.0
	near = 0.15
	apply_preset(1, true)

func apply_preset(idx: int, instant: bool = false) -> void:
	var p := Vector3(0.0, 2.38, -282.8)
	var look := Vector3(0.0, 4.9, -318.0)
	match idx:
		1:
			# Hero Reference View: Eye-level on illuminated LED Bridge looking directly at Glowing Lotus Pavilion!
			p = Vector3(0.0, 2.42, -283.2)
			look = Vector3(0.0, 4.85, -318.0)
			move_speed = 6.5
		2:
			# Cong Chinh KTX Khu B Night Approach
			p = Vector3(0.0, 2.6, 138.0)
			look = Vector3(0.0, 4.2, 112.0)
			move_speed = 10.0
		3:
			# Ho Ban Nguyet & Cum BE Panoramic Night View
			p = Vector3(-42.0, 18.5, -252.0)
			look = Vector3(0.0, 6.0, -326.0)
			move_speed = 18.0
		4:
			# Full Campus Illuminated Night Flycam
			p = Vector3(0.0, 92.0, 178.0)
			look = Vector3(0.0, 10.0, -140.0)
			move_speed = 38.0

	var dir: Vector3 = (look - p).normalized()
	target_pos = p
	target_yaw = atan2(-dir.x, -dir.z)
	target_pitch = clampf(asin(dir.y), -1.35, 1.35)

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
			move_speed = clampf(move_speed * 1.18, 2.5, 95.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			move_speed = clampf(move_speed / 1.18, 2.5, 95.0)
	elif event is InputEventMouseMotion and (dragging or mouse_captured):
		var mm := event as InputEventMouseMotion
		lerping_preset = false
		yaw -= mm.relative.x * 0.0028
		pitch = clampf(pitch - mm.relative.y * 0.0028, -1.42, 1.42)
		rotation = Vector3(pitch, yaw, 0.0)
	elif event is InputEventKey and event.pressed:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE and mouse_captured:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			mouse_captured = false

func _process(delta: float) -> void:
	var inp := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		inp.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		inp.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		inp.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		inp.x += 1.0
	if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE):
		inp.y += 1.0
	if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_CTRL):
		inp.y -= 1.0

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
