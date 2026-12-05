shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// Same look as greyable.gdshader but see-through, for the building cutaway.
// Only used briefly as a surface override while a building opens or closes.
#include "res://art/shaders/greyable.gdshaderinc"

uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec3 gw_world;

void vertex() {
	gw_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	vec3 shown = greyable_color(UV, FRAGCOORD.xy, gw_world);
	ALBEDO = shown;
	ROUGHNESS = roughness;
	EMISSION = shown * emission_strength + greyable_wave_rim(gw_world);
	ALPHA = fade;
}
