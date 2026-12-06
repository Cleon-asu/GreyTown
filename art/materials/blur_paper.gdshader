shader_type spatial;
render_mode cull_disabled;
// The front page on the Town Hall wall: the page texture with a box blur. blur is the radius as a
// fraction of the page width; 0 draws it sharp.

uniform sampler2D page : source_color, filter_linear;
uniform float blur = 0.0;

void fragment() {
	vec4 sum = vec4(0.0);
	float n = 0.0;
	if (blur <= 0.0001) {
		sum = texture(page, UV);
		n = 1.0;
	} else {
		// 5 x 5 taps over a square of side 2 * blur; the page is wider than it is tall.
		vec2 r = vec2(blur, blur * 1.36);
		for (int x = -2; x <= 2; x++) {
			for (int y = -2; y <= 2; y++) {
				sum += texture(page, UV + vec2(float(x), float(y)) * 0.5 * r);
				n += 1.0;
			}
		}
	}
	vec4 c = sum / n;
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
