extends CanvasLayer
## Iterasi 10: panel debug grafis untuk demo. F3 = tampil/sembunyi.
## Isi: mode render (wireframe, normal, unshaded, overdraw), bayangan on/off,
## gizmo cahaya, dan statistik render (FPS, draw call, jumlah segitiga).
##
## Catatan wireframe: Godot hanya membuat data wireframe untuk mesh yang dibuat
## SETELAH RenderingServer.set_debug_generate_wireframes(true) dipanggil.
## Panggil juga di _init() autoload GameState supaya model yang dimuat lebih awal ikut.

const MODES := [
	["Render normal", Viewport.DEBUG_DRAW_DISABLED],
	["Wireframe", Viewport.DEBUG_DRAW_WIREFRAME],
	["Normal buffer", Viewport.DEBUG_DRAW_NORMAL_BUFFER],
	["Tanpa pencahayaan (unshaded)", Viewport.DEBUG_DRAW_UNSHADED],
	["Overdraw", Viewport.DEBUG_DRAW_OVERDRAW],
]

var _stats: Label
var _mode_option: OptionButton
var _shadow_check: CheckBox
var _gizmo_check: CheckBox
var _shadow_original := {}
var _gizmos_on := false
var _refresh_timer := 0.0


func _ready() -> void:
	layer = 100
	add_to_group("hud")
	RenderingServer.set_debug_generate_wireframes(true)
	_build_ui()
	visible = false


func _exit_tree() -> void:
	get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_F3:
			visible = not visible
			if not visible:
				_reset_effects()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_stats.text = "FPS: %d\nDraw call: %d\nSegitiga: %d\nNode: %d" % [
		int(Performance.get_monitor(Performance.TIME_FPS)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
	]
	if _gizmos_on:
		_refresh_timer += delta
		if _refresh_timer > 1.0: # lentera baru ikut mendapat gizmo
			_refresh_timer = 0.0
			_refresh_gizmos()


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 140)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)

	var title := Label.new()
	title.text = "Panel Debug Grafis (F3)"
	box.add_child(title)

	_mode_option = OptionButton.new()
	for i in MODES.size():
		_mode_option.add_item(MODES[i][0], i)
	_mode_option.item_selected.connect(_on_mode_selected)
	box.add_child(_mode_option)

	_shadow_check = CheckBox.new()
	_shadow_check.text = "Bayangan aktif"
	_shadow_check.button_pressed = true
	_shadow_check.toggled.connect(_on_shadows_toggled)
	box.add_child(_shadow_check)

	_gizmo_check = CheckBox.new()
	_gizmo_check.text = "Gizmo cahaya"
	_gizmo_check.toggled.connect(_on_gizmos_toggled)
	box.add_child(_gizmo_check)

	_stats = Label.new()
	box.add_child(_stats)


func _on_mode_selected(index: int) -> void:
	get_viewport().debug_draw = MODES[index][1]


func _lights() -> Array:
	return get_tree().root.find_children("*", "Light3D", true, false)


func _on_shadows_toggled(on: bool) -> void:
	for l in _lights():
		var light := l as Light3D
		if on:
			if _shadow_original.has(light):
				light.shadow_enabled = _shadow_original[light]
		else:
			if not _shadow_original.has(light):
				_shadow_original[light] = light.shadow_enabled
			light.shadow_enabled = false
	if on:
		_shadow_original.clear()


func _on_gizmos_toggled(on: bool) -> void:
	_gizmos_on = on
	_refresh_gizmos()


func _refresh_gizmos() -> void:
	for g in get_tree().get_nodes_in_group("debug_gizmo"):
		g.queue_free()
	if not _gizmos_on:
		return
	for l in _lights():
		var light := l as Light3D
		var gizmo := MeshInstance3D.new()
		gizmo.name = "DebugGizmo"
		gizmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(light.light_color, 0.14)
		if light is OmniLight3D:
			# bola = jangkauan cahaya
			var range_m := (light as OmniLight3D).omni_range
			var sphere := SphereMesh.new()
			sphere.radius = range_m
			sphere.height = range_m * 2.0
			sphere.radial_segments = 24
			sphere.rings = 12
			gizmo.mesh = sphere
		elif light is DirectionalLight3D:
			# panah tipis = arah cahaya (sumbu -Z lampu)
			var arrow := CylinderMesh.new()
			arrow.top_radius = 0.03
			arrow.bottom_radius = 0.03
			arrow.height = 4.0
			gizmo.mesh = arrow
			gizmo.rotation_degrees.x = 90.0
			gizmo.position.z = -2.0
			mat.albedo_color = Color(light.light_color, 0.9)
		else:
			gizmo.free()
			continue
		gizmo.material_override = mat
		gizmo.add_to_group("debug_gizmo")
		light.add_child(gizmo)


func _reset_effects() -> void:
	get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
	_mode_option.select(0)
	_shadow_check.button_pressed = true # memicu pemulihan bayangan
	_gizmo_check.button_pressed = false # memicu penghapusan gizmo
