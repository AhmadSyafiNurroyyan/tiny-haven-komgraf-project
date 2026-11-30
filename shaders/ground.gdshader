shader_type spatial;
// Tanah Tiny Haven (iterasi 7): rumput yang warnanya tidak rata.
//
// Warna dasar (base_color) datang dari tema lewat DayNightCycle, sama
// seperti dulu albedo_color. Di atasnya ditumpuk tiga lapis noise yang
// dihitung dari posisi dunia (bukan UV), jadi semua mesh yang memakai
// shader ini menyambung mulus, termasuk sisi rumput pada tile jalan.
//   1. fbm besar     -> petak rumput gelap dan terang
//   2. noise kedua   -> petak rumput kering yang lebih kekuningan
//   3. noise halus   -> bintik kecil supaya tidak terlihat seperti plastik
// Ditambah petak tanah terbuka yang jarang (dirt_color).

render_mode diffuse_lambert;

uniform vec3 base_color : source_color = vec3(0.12, 0.72, 0.6);
uniform vec3 dirt_color : source_color = vec3(0.45, 0.31, 0.2);
// Skala noise: makin kecil, makin besar petaknya.
uniform float patch_scale = 0.16;
// Seberapa kuat perbedaan terang-gelap antarpetak (0 = rata).
uniform float patch_strength = 0.22;
uniform float dry_amount = 0.35;
uniform float dirt_amount = 0.6;

varying vec3 world_pos;

// Hash dan value noise 2D: nilai acak di setiap titik grid, lalu
// diinterpolasi halus (smoothstep) di antara keempat sudutnya.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Fractal Brownian motion: beberapa oktaf noise, tiap oktaf frekuensinya
// dua kali lipat dan pengaruhnya setengahnya.
float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amplitude * value_noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;

	float patches = fbm(p * patch_scale);
	vec3 color = base_color * mix(1.0 - patch_strength, 1.0 + patch_strength, patches);

	float dry = smoothstep(0.45, 0.75, fbm(p * patch_scale * 0.7 + vec2(40.0, -13.0)));
	color = mix(color, color * vec3(1.25, 1.1, 0.7), dry * dry_amount);

	float speckle = value_noise(p * 3.1);
	color *= 0.93 + 0.14 * speckle;

	float dirt = smoothstep(0.68, 0.74, fbm(p * 0.09 + vec2(-7.0, 21.0)));
	color = mix(color, dirt_color * (0.85 + 0.3 * speckle), dirt * dirt_amount);

	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
