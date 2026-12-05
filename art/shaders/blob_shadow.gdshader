shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled, fog_disabled;

// A soft round shadow drawn on the ground under a character (instead of a real
// cast shadow). Used by CharacterModel on a flat quad at the feet.
// It multiplies the ground by (1 - opacity), so it only ever darkens: inside a
// building's shadow it gets darker still instead of showing up as a lighter
// patch. This is done as black blended over the ground, not blend_mul: in the
// Compatibility renderer the material's colour goes through the tonemap before
// blending, so with blend_mul even white darkens the whole quad. Black stays
// black through the tonemap, which makes the blend an exact multiply.

uniform float opacity : hint_range(0.0, 1.0) = 0.2;
// Width of the soft rim, as a fraction of the radius (0 = hard edge).
uniform float softness : hint_range(0.0, 1.0) = 0.12;
// How far (metres, along the view) the quad is drawn toward the camera for the
// depth test only. The ground is not perfectly flat: the hex paving tiles stand
// 1 cm above the quad, and without this they cut holes in the shadow. With the
// camera at 27.8 degrees, 0.06 clears bumps up to about 2.8 cm. Too much and the
// shadow starts to draw over the soles of the shoes.
uniform float depth_lift : hint_range(0.0, 0.3) = 0.06;

void vertex() {
	// The camera looks down -Z in view space, so +Z moves toward it. With the
	// orthographic camera the shadow stays in the same place on screen.
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.z += depth_lift;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float aa = fwidth(r);
	float a = 1.0 - smoothstep(1.0 - softness - aa, 1.0, r);
	ALBEDO = vec3(0.0);
	ALPHA = a * opacity;
}
