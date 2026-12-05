shader_type canvas_item;
render_mode unshaded;

// Whole-frame paper texture. This runs after the 3D world and before the UI,
// so the grain also reaches the sky and materials that do not use greyable.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float grain_amount : hint_range(0.0, 0.15) = 0.04;
uniform float paper_amount : hint_range(0.0, 0.1) = 0.022;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec4 source = texture(screen_texture, SCREEN_UV);
	vec2 pixel = SCREEN_UV / SCREEN_PIXEL_SIZE;

	// Fine two-pixel grain plus a large paper cloud and short horizontal fibres.
	float fine = hash21(floor(pixel * 0.5)) - 0.5;
	float cloud = value_noise(pixel / 150.0) - 0.5;
	float fibres = value_noise(vec2(pixel.x / 30.0, pixel.y / 5.0)) - 0.5;
	float texture_value = fine * grain_amount + (cloud * 0.7 + fibres * 0.3) * paper_amount;

	// Multiplication keeps black ink black while remaining visible on flat light areas.
	vec3 color = source.rgb * (1.0 + texture_value);
	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), source.a);
}
