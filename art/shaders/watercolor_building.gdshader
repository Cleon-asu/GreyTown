shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// Greyable + watercolor grime for buildings and props. See watercolor_grunge.gdshaderinc.
#include "res://art/shaders/watercolor_grunge.gdshaderinc"

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float debug;
	vec3 shown = watercolor_color(UV, FRAGCOORD.xy, wc_world, wc_local, n_world, debug);
	// Debug views glow flat so the mask reads without lighting.
	ALBEDO = shown * (1.0 - debug);
	EMISSION = mix(shown * emission_strength, shown, debug) + greyable_wave_rim(wc_world);
	ROUGHNESS = roughness;
}
