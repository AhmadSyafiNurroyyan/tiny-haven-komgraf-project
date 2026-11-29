extends Node3D
class_name CameraRig

## Batas sudut kamera (radian, negatif = melihat ke bawah).
## -1.5 hampir tegak lurus dari atas, -0.08 hampir sejajar tanah.
const PITCH_MIN := -1.5
const PITCH_MAX := -0.08
## Kecepatan miring kamera dengan Page Up / Page Down (radian per detik).
const KEY_TILT_SPEED := 1.0
## Besar miring per satu putaran scroll saat Shift ditahan.
const SCROLL_TILT_STEP := 0.06

var yaw := 0.6
var pitch := -0.9
var dist := 12.0
var cam: Camera3D

func _ready() -> void:
	cam = Camera3D.new()
	add_child(cam)
	_apply()

func _apply() -> void:
	rotation = Vector3(pitch, yaw, 0.0)
	cam.position = Vector3(0, 0, dist)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		yaw -= e.relative.x * 0.005
		pitch = clampf(pitch - e.relative.y * 0.005, PITCH_MIN, PITCH_MAX)
		_apply()
	elif e is InputEventMouseButton and e.pressed and e.shift_pressed:
		# Shift + scroll memiringkan kamera (naik = lebih dari atas).
		# Sebagian touchpad mengubah Shift + scroll menjadi scroll ke samping.
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			tilt(-SCROLL_TILT_STEP)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			tilt(SCROLL_TILT_STEP)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(3.0, dist - 1.0)
			_apply()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(40.0, dist + 1.0)
			_apply()

## Kecepatan putar kamera dengan tombol Q dan E (radian per detik).
const KEY_TURN_SPEED := 1.6

## Ubah sudut pandang: nilai negatif = kamera naik (lebih dari atas),
## positif = kamera turun (lebih datar ke arah cakrawala).
func tilt(amount: float) -> void:
	pitch = clampf(pitch + amount, PITCH_MIN, PITCH_MAX)
	_apply()

func _process(delta: float) -> void:
	var tilt_dir := float(Input.is_physical_key_pressed(KEY_PAGEDOWN)) - float(Input.is_physical_key_pressed(KEY_PAGEUP))
	if tilt_dir != 0.0:
		tilt(tilt_dir * KEY_TILT_SPEED * delta)
	# Q dan E memutar kamera, untuk laptop yang tidak punya klik tengah.
	var turn := float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))
	if turn != 0.0:
		yaw += turn * KEY_TURN_SPEED * delta
		_apply()
	var v := Vector3(Input.get_axis("ui_left", "ui_right"), 0, Input.get_axis("ui_up", "ui_down"))
	# Iterasi 4: WASD juga bisa dipakai selain tombol panah.
	v.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	v.z += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	if v != Vector3.ZERO:
		position += v.limit_length(1.0).rotated(Vector3.UP, yaw) * 8.0 * delta
		# Kamera tidak boleh keluar terlalu jauh dari area bangun.
		var flat := Vector2(position.x, position.z).limit_length(30.0)
		position = Vector3(flat.x, position.y, flat.y)
