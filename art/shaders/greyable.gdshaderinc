// Shared by greyable.gdshader (opaque) and greyable_fade.gdshader (cutaway fade).
// color_group: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color.
// The ColorFX autoload drives `restore`: 0 = grey, 1 = full color.
// The default is 1 so the editor shows the real colors.

#include "res://art/shaders/paper_noise.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform int color_group = 0;
uniform float restore : hint_range(0.0, 1.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.4;
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;
// Matches the Blender MW_Toon group defaults.
uniform float grain : hint_range(0.0, 1.0) = 0.2;
uniform float paper : hint_range(0.0, 1.0) = 0.09;
// The grey state is cool blue-grey: the night look of the town (the 25_adrian diorama).
uniform vec3 grey_tint : source_color = vec3(0.70, 0.77, 0.87);
// Tiles the albedo texture (the sea uses it for stretched streaks).
uniform vec2 uv_scale = vec2(1.0);

vec3 greyable_color(vec2 uv, vec2 screen_pixel) {
	vec3 color = albedo.rgb * texture(albedo_texture, uv * uv_scale).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	vec3 shown = mix(vec3(luma) * grey_tint, color, restore);
	return apply_paper_grain(shown, screen_pixel, grain, paper);
}

// Blender MW_Toon converts diffuse lighting to black/white at Threshold 0.12.
// Environment light supplies the cool shadow tint; direct lights add one flat band.
void light() {
	float band = step(0.12, max(dot(NORMAL, LIGHT), 0.0));
	float flat_attenuation = LIGHT_IS_DIRECTIONAL ? step(0.5, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band * flat_attenuation;
}
