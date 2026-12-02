extends Node
## Iterasi 10: mode foto tanpa HUD.
## P = masuk/keluar, Enter / Space / F12 = ambil foto (disimpan ke user://photos/).
## Semua node HUD harus masuk grup "hud" (Node > Groups, atau add_to_group("hud") di _ready).

signal photo_mode_changed(active: bool)

var active := false

var _hidden: Array = []
var _toast: Label
var _flash: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120 # tidak masuk grup "hud", jadi tetap tampil di mode foto
	add_child(layer)

	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash)

	_toast = Label.new()
	_toast.modulate.a = 0.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_top = -80.0
	_toast.offset_left = -400.0
	_toast.offset_right = 400.0
	layer.add_child(_toast)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_P:
		_set_active(not active)
		get_viewport().set_input_as_handled()
	elif active and (key == KEY_F12 or key == KEY_ENTER or key == KEY_SPACE):
		_capture()
		get_viewport().set_input_as_handled()
	elif active and key == KEY_ESCAPE:
		_set_active(false)
		get_viewport().set_input_as_handled() # jangan sampai membuka menu jeda


func _set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if on:
		_hidden.clear()
		for n in get_tree().get_nodes_in_group("hud"):
			if n.get("visible"):
				n.set("visible", false)
				_hidden.append(n)
		_show_toast("Mode foto: Enter / F12 ambil foto, P atau Esc keluar", 4.0)
	else:
		for n in _hidden:
			if is_instance_valid(n):
				n.set("visible", true)
		_hidden.clear()
	photo_mode_changed.emit(active)


func _capture() -> void:
	_toast.modulate.a = 0.0
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://photos")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://photos/tiny-haven_%s.png" % stamp
	var err := image.save_png(path)

	var tween := create_tween()
	_flash.modulate.a = 0.7
	tween.tween_property(_flash, "modulate:a", 0.0, 0.25)
	if err == OK:
		_show_toast("Foto tersimpan: " + ProjectSettings.globalize_path(path), 3.5)
	else:
		_show_toast("Gagal menyimpan foto (kode %d)" % err, 3.0)


func _show_toast(text: String, seconds: float) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.6)
