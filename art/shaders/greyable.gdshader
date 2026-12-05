shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Grey Town: every surface is painted in full color and this shader greys it.
// color_group: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color.
// The ColorFX autoload drives `restore` at runtime: 0 = grey, 1 = full color.
// The default is 1 so the editor shows the real colors.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform int color_group = 0;
uniform float restore : hint_range(0.0, 1.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;
// The grey state is cool blue-grey: the night look of the town (the 25_adrian diorama).
uniform vec3 grey_tint : source_color = vec3(0.70, 0.77, 0.87);
// Tiles the albedo texture (the sea uses it for stretched streaks).
uniform vec2 uv_scale = vec2(1.0);

void fragment() {
	vec3 color = albedo.rgb * texture(albedo_texture, UV * uv_scale).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	vec3 shown = mix(vec3(luma) * grey_tint, color, restore);
	ALBEDO = shown;
	ROUGHNESS = roughness;
	EMISSION = shown * emission_strength;
}
