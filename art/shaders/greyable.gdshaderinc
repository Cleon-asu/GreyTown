// Shared by greyable.gdshader (opaque) and greyable_fade.gdshader (cutaway fade).
// color_group: 0 neutral, 1 blue, 2 yellow, 3 green, 4 red, 5 always in color.
// The ColorFX autoload drives `group_restore` and the colour waves below:
// 0 = grey, 1 = full color. The defaults show full color in the editor.

#include "res://art/shaders/paper_noise.gdshaderinc"
#include "res://art/shaders/watercolor_noise.gdshaderinc"

// Defaults for the toon light below. A shader may #define these before including
// this file to start from a different look (watercolor_grunge does).
#ifndef TOON_THRESHOLD_DEFAULT
#define TOON_THRESHOLD_DEFAULT 0.12
#endif
#ifndef TOON_SOFTNESS_DEFAULT
#define TOON_SOFTNESS_DEFAULT 0.0
#endif
#ifndef TOON_EDGE_NOISE_DEFAULT
#define TOON_EDGE_NOISE_DEFAULT 0.0
#endif
#ifndef TOON_SHADOW_SOFTNESS_DEFAULT
#define TOON_SHADOW_SOFTNESS_DEFAULT 0.0
#endif

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform int color_group = 0;
uniform float roughness : hint_range(0.0, 1.0) = 0.4;
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;
// Matches the Blender MW_Toon group defaults.
uniform float grain : hint_range(0.0, 1.0) = 0.2;
uniform float paper : hint_range(0.0, 1.0) = 0.09;
// The grey state is cool blue-grey: the night look of the town (the 25_adrian diorama).
uniform vec3 grey_tint : source_color = vec3(0.70, 0.77, 0.87);
// Tiles the albedo texture (the sea uses it for stretched streaks).
uniform vec2 uv_scale = vec2(1.0);

// --- Grey to colour, with waves ---------------------------------------------
// ColorFX sets these on every material.
// group_restore: how much of each colour group is back (blue, yellow, green, red).
uniform vec4 group_restore = vec4(1.0);
// Neutral materials can stay greyer until most groups are back. 1 = average.
uniform float neutral_curve : hint_range(1.0, 4.0) = 1.0;
// Used by the in-place interior view to keep the surrounding town grey.
uniform float force_grey : hint_range(0.0, 1.0) = 0.0;
// One wave per colour group: xyz = where it starts, w = its radius. Colour is
// inside the radius: a growing radius spreads a colour out, a shrinking one
// closes the colour in on the origin. w below -500 = no wave.
uniform vec4 wave_blue = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_yellow = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_green = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_red = vec4(0.0, 0.0, 0.0, -1000.0);
// x: width of the wave's soft edge (m). y: glow of its leading rim (0 = none).
// z: how uneven the edge is, like paint (0 = a clean circle).
uniform vec4 wave_params = vec4(3.0, 0.3, 0.6, 0.0);

bool greyable_wave_on(vec4 wave) {
	return wave.w > -500.0;
}

// Distance from the wave's origin, made uneven so the front looks painted.
float greyable_wave_distance(vec4 wave, vec3 world) {
	float d = distance(world, wave.xyz);
	return d + (wc_noise(world * 0.5 + vec3(7.0)) - 0.5) * 2.0 * wave_params.x * wave_params.z;
}

// 1 inside the wave (colour), 0 outside, with a soft edge.
float greyable_wave_inside(vec4 wave, vec3 world) {
	if (!greyable_wave_on(wave)) {
		return 0.0;
	}
	float edge = max(wave_params.x, 0.01);
	return 1.0 - smoothstep(wave.w - edge, wave.w, greyable_wave_distance(wave, world));
}

// How much of colour group g (1 blue, 2 yellow, 3 green, 4 red) is back here.
float greyable_group_at(int g, vec3 world) {
	if (g == 1) {
		return max(group_restore.x, greyable_wave_inside(wave_blue, world));
	}
	if (g == 2) {
		return max(group_restore.y, greyable_wave_inside(wave_yellow, world));
	}
	if (g == 3) {
		return max(group_restore.z, greyable_wave_inside(wave_green, world));
	}
	return max(group_restore.w, greyable_wave_inside(wave_red, world));
}

// 0 grey .. 1 colour for this material's colour group at a world position.
// Neutral surfaces follow the average of the four groups right there.
float greyable_restore_at(vec3 world) {
	if (force_grey > 0.5) {
		return 0.0;
	}
	if (color_group == 5) {
		return 1.0;
	}
	if (color_group >= 1 && color_group <= 4) {
		return greyable_group_at(color_group, world);
	}
	float average = 0.25 * (greyable_group_at(1, world) + greyable_group_at(2, world)
			+ greyable_group_at(3, world) + greyable_group_at(4, world));
	return pow(average, neutral_curve);
}

// A thin glowing band at the leading edge of each wave (add it to EMISSION).
vec3 greyable_wave_rim(vec3 world) {
	if (wave_params.y <= 0.0 || color_group == 5) {
		return vec3(0.0);
	}
	float edge = max(wave_params.x, 0.01);
	vec3 glow = vec3(0.0);
	if (greyable_wave_on(wave_blue)) {
		float x = (greyable_wave_distance(wave_blue, world) - (wave_blue.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(0.45, 0.75, 1.0);
	}
	if (greyable_wave_on(wave_yellow)) {
		float x = (greyable_wave_distance(wave_yellow, world) - (wave_yellow.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(1.0, 0.85, 0.45);
	}
	if (greyable_wave_on(wave_green)) {
		float x = (greyable_wave_distance(wave_green, world) - (wave_green.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(0.55, 1.0, 0.65);
	}
	if (greyable_wave_on(wave_red)) {
		float x = (greyable_wave_distance(wave_red, world) - (wave_red.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(1.0, 0.5, 0.45);
	}
	return glow * wave_params.y;
}

vec3 greyable_color(vec2 uv, vec2 screen_pixel, vec3 world) {
	vec3 color = albedo.rgb * texture(albedo_texture, uv * uv_scale).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	vec3 shown = mix(vec3(luma) * grey_tint, color, greyable_restore_at(world));
	return apply_paper_grain(shown, screen_pixel, grain, paper);
}

group_uniforms toon_light;
// Where light turns to shadow, as N·L (Blender MW_Toon uses 0.12). Higher = more shadow.
uniform float toon_threshold : hint_range(-0.5, 1.0) = TOON_THRESHOLD_DEFAULT;
// Width of the light/shadow edge (0 = hard cut).
uniform float toon_softness : hint_range(0.0, 0.5) = TOON_SOFTNESS_DEFAULT;
// Makes the light/shadow edge wander, like paint that bled (0 = clean edge).
uniform float toon_edge_noise : hint_range(0.0, 0.5) = TOON_EDGE_NOISE_DEFAULT;
// Size of that wander (features per metre).
uniform float toon_edge_noise_scale : hint_range(0.1, 10.0) = 1.5;
// Softens cast shadows from the sun (0 = hard). Only shows if the shadow map
// itself is filtered (Project Settings > Rendering > Lights and Shadows >
// Directional Shadow > Soft Shadow Filter Quality above 0).
uniform float toon_shadow_softness : hint_range(0.0, 0.5) = TOON_SHADOW_SOFTNESS_DEFAULT;
group_uniforms;

// Shifts the light/shadow threshold per pixel. Written in fragment(), read in light().
varying float toon_jitter;

// Call from fragment() as: toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
// The wander reads as dirt on grazing roofs, so it fades out as the colour comes back:
// the colourful town has clean light/shadow edges.
float greyable_toon_jitter(mat4 inv_view, vec3 view_vertex) {
	if (toon_edge_noise <= 0.0) {
		return 0.0;
	}
	vec3 world = (inv_view * vec4(view_vertex, 1.0)).xyz;
	float keep = 1.0 - greyable_restore_at(world);
	return (wc_fbm(world * toon_edge_noise_scale + vec3(19.0)) - 0.5) * 2.0 * toon_edge_noise * keep;
}

// Blender MW_Toon: diffuse light becomes one flat band past a threshold.
// Environment light supplies the cool shadow tint; direct lights add the band.
void light() {
	float t = toon_threshold + toon_jitter;
	float ndl = dot(NORMAL, LIGHT);
	float band = toon_softness > 0.0
			? smoothstep(t - toon_softness, t + toon_softness, ndl)
			: step(t, ndl);
	float att = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		att = toon_shadow_softness > 0.0
				? smoothstep(0.5 - toon_shadow_softness, 0.5 + toon_shadow_softness, ATTENUATION)
				: step(0.5, ATTENUATION);
	}
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band * att;
}
