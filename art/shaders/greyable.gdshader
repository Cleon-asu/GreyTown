shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// Grey Town: every surface is painted in full color and this shader greys it.
// color_group: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color.
// The ColorFX autoload drives `restore` at runtime: 0 = grey, 1 = full color.
// The default is 1 so the editor shows the real colors.

#include "res://art/shaders/greyable.gdshaderinc"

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
}
