shader_type canvas_item;

// Soft dark-blue vignette over the whole screen (the 25_adrian night look).
uniform vec4 tint : source_color = vec4(0.015, 0.03, 0.055, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.3, 0.85, length(uv * vec2(1.0, 0.8)));
	COLOR = vec4(tint.rgb, v * strength);
}
