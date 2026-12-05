shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// watercolor_building, see-through, for the building cutaway (like greyable_fade).
#include "res://art/shaders/watercolor_grunge.gdshaderinc"

uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float debug;
	vec3 shown = watercolor_color(UV, FRAGCOORD.xy, wc_world, wc_local, n_world, debug);
	ALBEDO = shown * (1.0 - debug);
	EMISSION = mix(shown * emission_strength, shown, debug) + greyable_wave_rim(wc_world);
	ROUGHNESS = roughness;
	ALPHA = fade;
}
