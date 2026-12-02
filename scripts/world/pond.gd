class_name Pond
extends MeshInstance3D
## Iterasi 10: kolam kecil berair. Tambahkan node MeshInstance3D di main.tscn,
## pasang script ini, lalu atur posisi (y sekitar 0.03 supaya di atas tanah).

@export var radius := 2.2


func _ready() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 1
	mesh = disc

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("radius", radius) # supaya PlacementCheck menganggap kolam sebagai penghalang
