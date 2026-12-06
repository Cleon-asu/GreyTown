shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

// White foam on the sea round the island, drawn on the strip WindingStairs lays
// along the shore (UV.y = metres out from the shore). Only there while blue is
// back (or where the blue wave has reached), like the toon water under it.

#include "res://art/shaders/greyable.gdshaderinc"

group_uniforms foam;
uniform vec3 foam_color : source_color = vec3(1.0);
// How far out the solid band reaches (m); its edge is ragged.
uniform float foam_width : hint_range(0.0, 3.0) = 0.7;
// The thin ring beyond it that moves in and out (0 = none).
uniform float foam_ring : hint_range(0.0, 1.0) = 0.8;
group_uniforms;

varying vec3 gw_world;

void vertex() {
	gw_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = greyable_restore_at(gw_world);
	float d = UV.y;
	float rag = wc_noise(vec3(gw_world.xz * 1.6, TIME * 0.4));
	float band = foam_width * (0.65 + 0.35 * rag);
	float ring_at = foam_width * (1.6 + 0.35 * sin(TIME * 1.3));
	float ring = step(ring_at, d) * (1.0 - step(ring_at + foam_width * 0.25, d));
	float foam = max(1.0 - step(band, d), ring * foam_ring * step(0.35, rag));
	ALBEDO = apply_paper_grain(foam_color, FRAGCOORD.xy, grain, paper);
	ALPHA = foam * t;
}
