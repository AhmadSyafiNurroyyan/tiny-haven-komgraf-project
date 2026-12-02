class_name ObjectPicker
extends Node
## Iterasi 9: sorot objek di bawah kursor (outline shader), klik untuk memindahkan,
## R atau klik kanan untuk memutar. Tekan V untuk masuk/keluar mode Pilih.
##
## Cara kerja ray picking: kursor diproyeksikan menjadi sinar dari kamera,
## lalu dipotongkan dengan bidang tanah (Plane). Objek terdekat dari titik itu
## (dalam radiusnya) menjadi objek yang disorot.

signal mode_changed(active: bool)
signal object_moved(node: Node3D, from_position: Vector3, to_position: Vector3)

## Node induk tempat semua objek yang boleh dipindah (pohon, batu, tenda, dst.)
@export var objects_root: NodePath
## Node yang punya fungsi get_wall_segments() (misalnya WallBuilder). Boleh kosong.
@export var walls_provider: Node
@export var pick_slack := 0.35
@export var ground_height := 0.0
@export var rotate_step_degrees := 45.0

const COLOR_HOVER := Color(1.0, 0.85, 0.35)
const COLOR_OK := Color(0.45, 1.0, 0.55)
const COLOR_BAD := Color(1.0, 0.3, 0.3)

var active := false
var outline_material: ShaderMaterial

var _hover: Node3D
var _held: Node3D
var _held_pos := Vector3.ZERO
var _held_rot := 0.0
var _held_blocked := false


func _ready() -> void:
	outline_material = ShaderMaterial.new()
	outline_material.shader = load("res://shaders/outline.gdshader")
	outline_material.set_shader_parameter("outline_color", COLOR_HOVER)


func _process(_delta: float) -> void:
	if active and is_instance_valid(_held):
		_refresh() # supaya objek ikut kursor walau kamera sedang digeser


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_V:
			set_active(not active)
			get_viewport().set_input_as_handled()
			return
		if not active:
			return
		if key.keycode >= KEY_1 and key.keycode <= KEY_9:
			set_active(false) # pilih alat lain: biarkan main.gd memprosesnya
		elif key.keycode == KEY_R and is_instance_valid(_held):
			_rotate_held()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE and is_instance_valid(_held):
			_cancel_hold()
			get_viewport().set_input_as_handled()
		return

	if not active:
		return
	if event is InputEventMouseMotion:
		_refresh()
	elif event is InputEventMouseButton and event.pressed:
		if get_viewport().gui_get_hovered_control() is BaseButton:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if is_instance_valid(_held):
				_try_drop()
			elif is_instance_valid(_hover):
				_grab(_hover)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and is_instance_valid(_held):
			_rotate_held()
			get_viewport().set_input_as_handled()


func set_active(value: bool) -> void:
	if active == value:
		return
	if not value and is_instance_valid(_held):
		_cancel_hold()
	active = value
	_set_hover(null)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if active else Input.CURSOR_ARROW)
	mode_changed.emit(active)
	if active:
		_refresh()


# ---------- internal ----------

func _ground_point() -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mouse := get_viewport().get_mouse_position()
	var origin := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	return Plane(Vector3.UP, ground_height).intersects_ray(origin, dir)


func _refresh() -> void:
	var p: Variant = _ground_point()
	if p == null:
		return
	if is_instance_valid(_held):
		_drag_to(p as Vector3)
	else:
		_set_hover(_nearest(p as Vector3))


func _nearest(p: Vector3) -> Node3D:
	var root := get_node_or_null(objects_root)
	if root == null:
		return null
	var best: Node3D = null
	var best_d := INF
	for child in root.get_children():
		if not (child is Node3D):
			continue
		var n := child as Node3D
		if not n.visible:
			continue
		var d := Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length()
		if d < PlacementCheck.object_radius(n) + pick_slack and d < best_d:
			best = n
			best_d = d
	return best


func _set_hover(n: Node3D) -> void:
	if n == _hover:
		return
	if is_instance_valid(_hover):
		_apply_outline(_hover, false)
	_hover = n
	if is_instance_valid(_hover):
		_set_color(COLOR_HOVER)
		_apply_outline(_hover, true)


func _grab(n: Node3D) -> void:
	_held = n
	_held_pos = n.global_position
	_held_rot = n.rotation.y
	_hover = null # outline tetap menyala, warnanya diatur saat drag


func _drag_to(p: Vector3) -> void:
	if Input.is_key_pressed(KEY_SHIFT):
		p = Vector3(snappedf(p.x, 0.5), p.y, snappedf(p.z, 0.5))
	_held.global_position = Vector3(p.x, _held.global_position.y, p.z)
	_held_blocked = _is_blocked(_held)
	_set_color(COLOR_BAD if _held_blocked else COLOR_OK)


func _try_drop() -> void:
	if _held_blocked:
		return # masih menabrak, tidak boleh dilepas di sini
	var node := _held
	_apply_outline(node, false)
	_held = null
	object_moved.emit(node, _held_pos, node.global_position)
	_refresh()


func _cancel_hold() -> void:
	if is_instance_valid(_held):
		_held.global_position = _held_pos
		_held.rotation.y = _held_rot
		_apply_outline(_held, false)
	_held = null


func _rotate_held() -> void:
	_held.rotate_y(deg_to_rad(rotate_step_degrees))
	_held_blocked = _is_blocked(_held)
	_set_color(COLOR_BAD if _held_blocked else COLOR_OK)


func _is_blocked(node: Node3D) -> bool:
	var r := PlacementCheck.object_radius(node)
	var root := get_node_or_null(objects_root)
	if root and PlacementCheck.overlaps_objects(node.global_position, r, root, node):
		return true
	if walls_provider and walls_provider.has_method("get_wall_segments"):
		return PlacementCheck.overlaps_walls(node.global_position, r, walls_provider.get_wall_segments())
	return false


func _set_color(color: Color) -> void:
	outline_material.set_shader_parameter("outline_color", color)


func _apply_outline(n: Node3D, on: bool) -> void:
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for m in meshes:
		if (m as Node).is_in_group("debug_gizmo"):
			continue
		(m as MeshInstance3D).material_overlay = outline_material if on else null
