shader_type canvas_item;
// Iterasi 10: post-processing tilt-shift (efek miniatur).
// Pita tajam di tengah layar, blur makin kuat ke atas dan bawah.
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float focus_center = 0.55;
uniform float focus_width = 0.14;
uniform float blur_strength = 3.0;
uniform float saturation = 1.2;
uniform float contrast = 1.06;

void fragment() {
	float dist = max(abs(SCREEN_UV.y - focus_center) - focus_width, 0.0);
	float amount = smoothstep(0.0, 0.35, dist);
	float lod = amount * blur_strength;
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + lod * 1.5);

	vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb * 0.4;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, 0.0), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV - vec2(px.x, 0.0), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.0, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV - vec2(0.0, px.y), lod).rgb * 0.15;

	// warna dibuat lebih jenuh dan kontras supaya terlihat seperti mainan
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
