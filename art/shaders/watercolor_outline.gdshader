shader_type spatial;
render_mode unshaded, cull_front, specular_disabled;

// Step 4b. Hand-drawn ink outline, used as the `next_pass` of a watercolor
// material. An "inverted hull": the mesh is drawn again, a little bigger and
// inside-out, so only a rim shows around it. Boxes are grown about their own
// centre (edge_box_*, set by building.gd), which keeps corners closed on
// low-poly flat-shaded boxes where pushing along normals would split them.
// Keep the wobble settings equal to the main material's so the line follows it.

#include "res://art/shaders/watercolor_noise.gdshaderinc"

instance uniform vec3 edge_box_center : instance_index(0);
instance uniform vec3 edge_box_half : instance_index(1);

uniform vec4 ink : source_color = vec4(0.22, 0.19, 0.17, 1.0);
// Line thickness in metres.
uniform float outline_width : hint_range(0.0, 0.15) = 0.03;
// Brush pressure: how much the thickness changes along the line.
uniform float width_variation : hint_range(0.0, 1.0) = 0.7;
uniform float width_scale : hint_range(0.1, 5.0) = 1.1;

group_uniforms wobble_match_main_material;
uniform float wobble_amount : hint_range(0.0, 0.2) = 0.035;
uniform float wobble_scale : hint_range(0.05, 3.0) = 0.6;
uniform float wobble_boil_fps : hint_range(0.0, 12.0) = 0.0;
uniform vec3 noise_offset = vec3(0.0);
group_uniforms;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = outline_width * mix(1.0, 0.3 + 1.4 * wc_noise(world * width_scale + noise_offset + 130.0), width_variation);
	if (edge_box_half.x > 0.0) {
		vec3 half_size = max(edge_box_half, vec3(0.0001));
		VERTEX = edge_box_center + (VERTEX - edge_box_center) * (half_size + w) / half_size;
	} else {
		VERTEX += NORMAL * w;
	}
	vec3 off = wc_wobble(world, wobble_amount, wobble_scale, wobble_boil_fps, TIME, noise_offset);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
}

void fragment() {
	ALBEDO = ink.rgb;
}
