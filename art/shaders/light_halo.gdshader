shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, specular_disabled;

// A glow round a lit window or a street lamp, like a 2D light, added over the
// picture and always facing the camera (see LightHalo). In the grey town it is a
// faint, flat, crisp-edged disc; as the colour comes back it turns into a soft
// round gradient. It is pulled toward the camera so the wall behind does not cut it.

#include "res://art/shaders/greyable.gdshaderinc"

group_uniforms halo;
uniform vec4 halo_color : source_color = vec4(0.886, 0.663, 0.231, 1.0);
// Grey town: how bright the disc is, and the width of its edge as a share of its
// radius (0 is a crisp edge, just anti-aliased; higher blurs it).
uniform float night_strength : hint_range(0.0, 1.0) = 0.12;
uniform float edge_softness : hint_range(0.0, 1.0) = 0.0;
// Colourful town: how bright the middle of the soft glow is, and how fast it
// falls off from the middle (higher is tighter).
uniform float day_strength : hint_range(0.0, 2.0) = 0.35;
uniform float day_falloff : hint_range(0.5, 6.0) = 1.6;
// How much bigger the soft glow is than the grey town's disc.
uniform float day_scale : hint_range(1.0, 3.0) = 1.5;
// Metres the quad is pulled toward the camera.
uniform float pull = 2.5;
group_uniforms;

varying vec3 gw_world;
varying float facing;
varying float restore;

void vertex() {
	gw_world = MODEL_MATRIX[3].xyz;
	restore = greyable_restore_at(gw_world);
	VERTEX *= mix(1.0, day_scale, restore);
	// The light's facing is the node's Z axis (LightHalo.make): fade it out as
	// that side turns away from the camera.
	facing = smoothstep(-0.05, 0.25, dot(normalize(MODEL_MATRIX[2].xyz), INV_VIEW_MATRIX[2].xyz));
	// Face the camera, keeping the quad's size (set by its mesh).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].z += pull;
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float edge = max(edge_softness, fwidth(d));
	float disc = (1.0 - smoothstep(1.0 - edge, 1.0, d)) * night_strength;
	float soft = pow(clamp(1.0 - d, 0.0, 1.0), day_falloff) * day_strength;
	ALBEDO = halo_color.rgb;
	ALPHA = mix(disc, soft, restore) * facing;
}
