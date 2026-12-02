class_name TiltShiftLayer
extends CanvasLayer
## Iterasi 10: efek tilt-shift miniatur. Tekan M untuk menyalakan/mematikan.
## Layer -1 dipilih supaya hanya dunia 3D yang diburamkan, HUD tetap tajam.

@export var enabled := true : set = set_enabled
@export_range(0.0, 1.0) var focus_center := 0.55
@export_range(0.0, 0.5) var focus_width := 0.14
@export var blur_strength := 3.0
@export var saturation := 1.2
@export var contrast := 1.06

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = -1
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/tilt_shift.gdshader")
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = enabled
	add_child(_rect)


func _process(_delta: float) -> void:
	_mat.set_shader_parameter("focus_center", focus_center)
	_mat.set_shader_parameter("focus_width", focus_width)
	_mat.set_shader_parameter("blur_strength", blur_strength)
	_mat.set_shader_parameter("saturation", saturation)
	_mat.set_shader_parameter("contrast", contrast)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_M:
			set_enabled(not enabled)


func set_enabled(value: bool) -> void:
	enabled = value
	if _rect:
		_rect.visible = value
