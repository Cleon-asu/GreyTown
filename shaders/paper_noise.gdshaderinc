// Screen-space paper grain based on the Blender MW_Toon material.
// It stays fixed to the frame, like Blender's Window texture coordinates.

float paper_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float paper_value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(paper_hash(i), paper_hash(i + vec2(1.0, 0.0)), f.x),
		mix(paper_hash(i + vec2(0.0, 1.0)), paper_hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec3 apply_paper_grain(vec3 color, vec2 screen_pixel, float grain, float paper) {
	float fine = paper_hash(floor(screen_pixel * 0.5)) - 0.5;
	float broad = paper_value_noise(screen_pixel / 220.0) - 0.5;
	float fibres = paper_value_noise(vec2(screen_pixel.x / 24.0, screen_pixel.y / 4.0)) - 0.5;
	float variation = fine * grain * 0.12 + (broad * 0.10 + fibres * 0.06) * paper;
	return max(color * (1.0 + variation), vec3(0.0));
}
