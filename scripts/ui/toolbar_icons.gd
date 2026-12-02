class_name ToolbarIcons
extends RefCounted
## Iterasi 9: ikon di toolbar. Ikon dibuat oleh tools/generate_icons.py
## (assets/icons/toolbar/<nama>.png). Panggil setelah tombol toolbar dibuat:
##   ToolbarIcons.apply(button, "pohon")

const ICON_DIR := "res://assets/icons/toolbar/"
const NAMES := ["tembok", "pohon", "batu", "tanaman", "pagar", "tenda", "api", "lentera", "hapus"]


static func apply(button: Button, tool_name: String) -> void:
	var path := ICON_DIR + tool_name + ".png"
	if not ResourceLoader.exists(path):
		return
	button.icon = load(path)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.tooltip_text = tool_name.capitalize()
