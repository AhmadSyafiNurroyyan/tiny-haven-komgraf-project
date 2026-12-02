class_name GameHud
extends CanvasLayer
## HUD di dalam dunia permainan Tiny Haven.
##
## Isi layar:
##   kiri atas    - judul kecil, jam, cuaca, dan jumlah objek
##   kiri tengah  - daftar tantangan santai (tombol J)
##   kanan atas   - daftar kontrol (tombol H untuk sembunyikan)
##   bawah tengah - toolbar alat, tombol angka 1-9 juga bisa dipakai
##   tengah atas  - pesan singkat (toast), misalnya "Dunia tersimpan"
##   Esc          - menu jeda: lanjut, simpan, pengaturan, ke menu utama
##
## Gaya visual diambil dari UiTheme supaya sama dengan menu utama.
## Iterasi 9: tombol V (pilih/pindah objek) di daftar kontrol dan bantuan
## singkat yang muncul sebentar saat permainan dimulai.

signal tool_selected(index: int)
signal save_requested
signal menu_requested
signal restart_requested
signal next_level_requested

## Iterasi 9: tombol lebih tinggi supaya muat ikon di atas nama alat.
const TOOLBAR_BUTTON_SIZE := Vector2(108.0, 72.0)
const TOOLBAR_MARGIN := 6.0

const INTRO_TEXT := "Tekan H untuk bantuan, V untuk memindah objek"
const INTRO_SECONDS := 7.0

const CONTROLS_TEXT := """Klik kiri   taruh / titik tembok
Klik kanan  selesai tembok / putar
Klik awal   tutup tembok = rumah
V           pilih / pindah objek
R           putar objek
Z           undo
Shift       kunci ke grid
Q / E       putar kamera
PgUp/PgDn   kamera naik / turun
Shift+Scroll  kamera naik / turun
Tengah+geser  putar kamera
Scroll      zoom
WASD/Panah  geser kamera
T           kecepatan waktu
C           ganti cuaca
J           daftar tujuan
F5          simpan
H           sembunyikan bantuan
Esc         jeda

-- Mode foto & debug --
P           mode foto (tanpa HUD)
Enter/F12   ambil foto (di mode foto)
F3          panel debug grafis"""


var _tool_buttons: Array[Button] = []
var _stats_label: Label
var _world_label: Label
var _challenge_panel: PanelContainer
var _challenge_list: VBoxContainer
var _challenge_title: Label
var _tool_label: Label
var _controls_panel: PanelContainer
var _toast: Label
var _toast_tween: Tween
var _pause_root: Control
var _pause_column: Control

func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS

## Dibangun oleh main.gd setelah daftar alat diketahui.
func build(tool_names: Array[String]) -> void:
	_build_top_left()
	_build_controls()
	_build_toolbar(tool_names)
	_build_challenges()
	_build_toast()
	show_toast(INTRO_TEXT, INTRO_SECONDS)  # Iterasi 9: bantuan singkat di awal

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_paused():
			_resume()
		else:
			_pause()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H and not is_paused():
		_controls_panel.visible = not _controls_panel.visible
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_J and not is_paused():
		_challenge_panel.visible = not _challenge_panel.visible

# --- Bagian HUD -------------------------------------------------------------

func _build_top_left() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(20.0, 16.0)
	box.add_theme_constant_override("separation", 2)
	add_child(box)

	var title := Label.new()
	title.text = "Tiny Haven"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := UiTheme.title_font()
	if font != null:
		title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", UiTheme.CREAM)
	title.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
	title.add_theme_constant_override("outline_size", 8)
	box.add_child(title)

	_tool_label = UiTheme.label("", 16, UiTheme.TEAL)
	_tool_label.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
	_tool_label.add_theme_constant_override("outline_size", 4)
	box.add_child(_tool_label)

	_world_label = UiTheme.label("", 16, UiTheme.CREAM)
	_world_label.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
	_world_label.add_theme_constant_override("outline_size", 4)
	box.add_child(_world_label)

	_stats_label = UiTheme.label("", 16, UiTheme.LAVENDER)
	_stats_label.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
	_stats_label.add_theme_constant_override("outline_size", 4)
	box.add_child(_stats_label)

func _build_controls() -> void:
	_controls_panel = PanelContainer.new()
	_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiTheme.plate_style(UiTheme.PLATE, UiTheme.PINK, 2, 0.78, 14.0)
	_controls_panel.add_theme_stylebox_override("panel", style)
	_controls_panel.anchor_left = 1.0
	_controls_panel.anchor_right = 1.0
	_controls_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_controls_panel.offset_right = -16.0
	_controls_panel.offset_top = 16.0
	add_child(_controls_panel)

	var text := UiTheme.label(CONTROLS_TEXT, 16, UiTheme.CREAM)
	_controls_panel.add_child(text)

func _build_toolbar(tool_names: Array[String]) -> void:
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 6)
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -14.0
	add_child(bar)

	for i in tool_names.size():
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_constant_override("separation", 2)
		var key := UiTheme.label(str(i + 1), 16, UiTheme.LAVENDER)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
		key.add_theme_constant_override("outline_size", 4)
		slot.add_child(key)

		var button := UiTheme.plate_button(tool_names[i], TOOLBAR_BUTTON_SIZE, 16, TOOLBAR_MARGIN)
		button.pressed.connect(func() -> void: tool_selected.emit(i))
		ToolbarIcons.apply(button, tool_names[i].to_lower())
		slot.add_child(button)
		bar.add_child(slot)
		_tool_buttons.append(button)

## Panel tantangan di kiri, di bawah judul. Tombol J untuk sembunyikan.
func _build_challenges() -> void:
	_challenge_panel = PanelContainer.new()
	_challenge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_challenge_panel.add_theme_stylebox_override("panel", UiTheme.plate_style(UiTheme.PLATE, UiTheme.TEAL, 2, 0.78, 14.0))
	_challenge_panel.position = Vector2(16.0, 150.0)
	add_child(_challenge_panel)

	_challenge_list = VBoxContainer.new()
	_challenge_list.add_theme_constant_override("separation", 4)
	_challenge_panel.add_child(_challenge_list)
	_challenge_title = UiTheme.label("Tantangan santai", 16, UiTheme.TEAL)
	_challenge_list.add_child(_challenge_title)

func _build_toast() -> void:
	_toast = UiTheme.label("", 24, UiTheme.CREAM)
	_toast.add_theme_color_override("font_outline_color", UiTheme.OUTLINE)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.offset_top = 22.0
	_toast.modulate.a = 0.0
	add_child(_toast)

# --- Dipanggil dari main.gd -------------------------------------------------

func set_selected_tool(index: int, description: String) -> void:
	for i in _tool_buttons.size():
		UiTheme.set_button_selected(_tool_buttons[i], i == index, TOOLBAR_MARGIN)
	_tool_label.text = description

func set_world_info(text: String) -> void:
	_world_label.text = text

## Iterasi 6: alat yang belum terbuka di level ini tampil redup dan tidak bisa diklik.
func set_tool_locked(index: int, locked: bool) -> void:
	var button := _tool_buttons[index]
	button.disabled = locked
	button.tooltip_text = "Terbuka di level berikutnya" if locked else ""

## items: daftar [judul, selesai]. heading: judul panel, misalnya
## "Tantangan santai" (Mode Bebas) atau "Level 1: Padang Awal".
func set_challenges(items: Array, heading: String = "Tantangan santai") -> void:
	for child in _challenge_list.get_children():
		if child != _challenge_title:
			child.queue_free()
	var done := 0
	for item in items:
		var finished: bool = item[1]
		if finished:
			done += 1
		var line := UiTheme.label(("[x] " if finished else "[ ] ") + str(item[0]), 16,
			UiTheme.TEAL if finished else UiTheme.CREAM)
		_challenge_list.add_child(line)
	_challenge_title.text = "%s  %d/%d" % [heading, done, items.size()]

func set_stats(prop_count: int, wall_count: int) -> void:
	_stats_label.text = "Objek: %d   Tembok: %d" % [prop_count, wall_count]

## hold = berapa detik pesan tampil penuh sebelum memudar (Iterasi 9: bisa diatur).
func show_toast(text: String, hold: float = 1.4) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)

func is_paused() -> bool:
	return _pause_root != null

# --- Menu jeda --------------------------------------------------------------

func _pause() -> void:
	get_tree().paused = true
	_pause_root = Control.new()
	_pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_root.add_child(UiTheme.dim_overlay())
	add_child(_pause_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_root.add_child(center)
	_pause_column = center

	var panel := UiTheme.dialog_panel("Jeda", 480.0)
	center.add_child(panel)
	var body := UiTheme.panel_body(panel)
	body.add_child(_pause_button("Lanjut", _resume))
	body.add_child(_pause_button("Simpan", func() -> void: save_requested.emit()))
	body.add_child(_pause_button("Pengaturan", _open_settings))
	body.add_child(_pause_button("Ulangi dari awal", func() -> void: restart_requested.emit()))
	body.add_child(_pause_button("Ke Menu Utama", func() -> void: menu_requested.emit()))

	var note := UiTheme.label("Dunia otomatis disimpan\nsaat kembali ke menu.", 16, UiTheme.LAVENDER)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(note)

## Jendela "Level selesai" (iterasi 6). Game dijeda sampai pemain memilih.
func show_level_complete(level_title: String, unlock_text: String, has_next: bool) -> void:
	if is_paused():
		_resume()
	get_tree().paused = true
	_pause_root = Control.new()
	_pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_root.add_child(UiTheme.dim_overlay())
	add_child(_pause_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_root.add_child(center)
	_pause_column = center

	var panel := UiTheme.dialog_panel("Level Selesai!", 560.0)
	center.add_child(panel)
	var body := UiTheme.panel_body(panel)
	var name_label := UiTheme.label(level_title, 24, UiTheme.TEAL)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(name_label)
	if unlock_text != "":
		var unlock := UiTheme.label("Terbuka: " + unlock_text, 16, UiTheme.CREAM)
		unlock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(unlock)
	if has_next:
		body.add_child(_pause_button("Level berikutnya", func() -> void: next_level_requested.emit()))
	body.add_child(_pause_button("Lanjut membangun", _resume))
	body.add_child(_pause_button("Ke Menu Utama", func() -> void: menu_requested.emit()))

func _resume() -> void:
	if _pause_root:
		_pause_root.queue_free()
		_pause_root = null
	get_tree().paused = false

func _pause_button(text: String, action: Callable) -> Control:
	var wrap := CenterContainer.new()
	var button := UiTheme.plate_button(text, Vector2(340.0, 52.0))
	button.pressed.connect(action)
	wrap.add_child(button)
	return wrap

func _open_settings() -> void:
	_pause_column.visible = false
	var panel := SettingsPanel.new()
	panel.closed.connect(func() -> void:
		if _pause_column:
			_pause_column.visible = true)
	_pause_root.add_child(panel)
