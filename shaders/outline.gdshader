shader_type spatial;
// Iterasi 9: outline "inverted hull". Dipasang lewat material_overlay.
// Mesh digambar lagi sedikit lebih besar dengan sisi depan dibuang,
// sehingga yang terlihat hanya tepi berwarna di sekeliling objek.
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float outline_width : hint_range(0.0, 0.2) = 0.03;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
