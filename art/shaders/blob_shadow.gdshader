shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;

// A soft round shadow drawn on the ground under a character (instead of a real
// cast shadow). Used by CharacterModel on a flat quad at the feet.

uniform vec4 shadow_color : source_color = vec4(0.30, 0.35, 0.50, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.6;
// Width of the soft rim, as a fraction of the radius (0 = hard edge).
uniform float softness : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float aa = fwidth(r);
	float a = 1.0 - smoothstep(1.0 - softness - aa, 1.0, r);
	ALBEDO = shadow_color.rgb;
	ALPHA = a * opacity;
}
