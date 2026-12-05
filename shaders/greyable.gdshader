shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Grey Town: every surface is painted in full color and this shader greys it.
#include "res://shaders/greyable.gdshaderinc"

void fragment() {
	vec3 shown = greyable_color(UV);
	ALBEDO = shown;
	ROUGHNESS = roughness;
	EMISSION = shown * emission_strength;
}
