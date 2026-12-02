extends PanelContainer
## Iterasi 9: bantuan singkat di awal permainan (menggantikan daftar kontrol 14 baris).
## Hanya muncul pada beberapa kali main pertama, hilang sendiri atau saat tombol ditekan.
## Daftar kontrol lengkap tetap bisa dibuka dengan H.

const CONFIG_PATH := "user://intro_hint.cfg"
const MAX_SHOWS := 3

@export var show_seconds := 10.0
## (opsional) panel bantuan lama; disembunyikan di awal, tetap bisa dibuka dengan H
@export var old_help_panel: Control

var _dismissed := false


func _ready() -> void:
	add_to_group("hud")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if old_help_panel:
		old_help_panel.visible = false

	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	var shown := int(cfg.get_value("hint", "shown", 0))
	if shown >= MAX_SHOWS:
		queue_free()
		return
	cfg.set_value("hint", "shown", shown + 1)
	cfg.save(CONFIG_PATH)

	var label := Label.new()
	label.text = "Klik kiri: taruh objek     1-9: pilih alat     V: pindahkan objek\nQ / E: putar kamera     H: semua kontrol     P: mode foto"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_top = -150.0
	offset_left = -380.0
	offset_right = 380.0

	await get_tree().create_timer(show_seconds).timeout
	_fade_out()


func _input(event: InputEvent) -> void:
	if _dismissed:
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode != KEY_H:
		_fade_out()
	elif event is InputEventMouseButton and event.pressed:
		_fade_out()


func _fade_out() -> void:
	if _dismissed:
		return
	_dismissed = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)
