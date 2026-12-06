shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// Grey Town: every surface is painted in full color and this shader greys it.
// color_group: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color.
// The ColorFX autoload drives `restore` at runtime: 0 = grey, 1 = full color.
// The default is 1 so the editor shows the real colors.

#include "res://art/shaders/greyable.gdshaderinc"

// The glow once this material's colour is back (below 0: same as
// emission_strength). The street lamps' glass lights up brighter when the
// yellow returns, so the glow blooms round them.
uniform float emission_restored : hint_range(-1.0, 8.0) = -1.0;

varying vec3 gw_world;

void vertex() {
	gw_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	vec3 shown = greyable_color(UV, FRAGCOORD.xy, gw_world);
	ALBEDO = shown;
	ROUGHNESS = roughness;
	float glow = emission_strength;
	if (emission_restored >= 0.0) {
		glow = mix(emission_strength, emission_restored, greyable_restore_at(gw_world));
	}
	EMISSION = shown * glow + greyable_wave_rim(gw_world);
}
