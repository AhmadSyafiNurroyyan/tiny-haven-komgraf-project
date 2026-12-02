shader_type spatial;
// Iterasi 10: air kolam dengan efek Fresnel.
// Fresnel = pantulan makin kuat saat dilihat dari sudut landai.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.30, 0.70, 0.80, 0.55);
uniform vec4 deep_color : source_color = vec4(0.03, 0.12, 0.28, 0.85);
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.0;
uniform float wave_strength : hint_range(0.0, 0.3) = 0.06;
uniform float wave_speed = 0.8;
uniform float wave_scale = 3.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// normal bergelombang dari beberapa gelombang sinus
	vec2 p = world_pos.xz * wave_scale;
	float t = TIME * wave_speed;
	float nx = sin(p.x + t) * 0.5 + sin(p.y * 1.7 - t * 1.3) * 0.5;
	float nz = cos(p.y + t * 0.9) * 0.5 + cos(p.x * 1.3 + t) * 0.5;
	vec3 n_world = normalize(vec3(nx * wave_strength, 1.0, nz * wave_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
	vec4 col = mix(deep_color, shallow_color, fresnel);

	ALBEDO = col.rgb;
	ALPHA = clamp(mix(deep_color.a, 1.0, fresnel), 0.0, 1.0);
	ROUGHNESS = mix(0.15, 0.02, fresnel);
	SPECULAR = 0.8;
	METALLIC = 0.0;
	EMISSION = col.rgb * 0.05 + vec3(fresnel * 0.05);
}
