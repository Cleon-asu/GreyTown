shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// Same look as greyable.gdshader but see-through, for the building cutaway.
// Only used briefly as a surface override while a building opens or closes.
#include "res://art/shaders/greyable.gdshaderinc"

uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	vec3 shown = greyable_color(UV, FRAGCOORD.xy);
	ALBEDO = shown;
	ROUGHNESS = roughness;
	EMISSION = shown * emission_strength;
	ALPHA = fade;
}
