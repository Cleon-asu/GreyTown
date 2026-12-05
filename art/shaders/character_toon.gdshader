shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Low-poly character paint. ColorFX drives the same group/wave uniforms used by
// the town, while this shader keeps the Blender MW_Toon blue shadow and hard bands.

#include "res://art/shaders/paper_noise.gdshaderinc"
#include "res://art/shaders/watercolor_noise.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform int color_group = 0;
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.52, 0.82, 1.0);
uniform float toon_threshold : hint_range(-0.5, 1.0) = 0.12;
uniform float toon_softness : hint_range(0.0, 0.2) = 0.025;
uniform float grain : hint_range(0.0, 1.0) = 0.16;
uniform float paper : hint_range(0.0, 1.0) = 0.07;

// Set by ColorFX. xyz is the wave origin and w its radius; a very negative w
// disables that group wave.
uniform vec4 group_restore = vec4(1.0);
uniform float neutral_curve : hint_range(1.0, 4.0) = 1.0;
uniform vec4 wave_blue = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_yellow = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_green = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_red = vec4(0.0, 0.0, 0.0, -1000.0);
uniform vec4 wave_params = vec4(3.0, 0.3, 0.6, 0.0);

varying vec3 toon_world;

bool wave_on(vec4 wave) {
	return wave.w > -500.0;
}

float wave_distance(vec4 wave, vec3 world) {
	float d = distance(world, wave.xyz);
	return d + (wc_noise(world * 0.5 + vec3(7.0)) - 0.5) * 2.0 * wave_params.x * wave_params.z;
}

float wave_inside(vec4 wave, vec3 world) {
	if (!wave_on(wave)) {
		return 0.0;
	}
	float edge = max(wave_params.x, 0.01);
	return 1.0 - smoothstep(wave.w - edge, wave.w, wave_distance(wave, world));
}

float group_at(int group, vec3 world) {
	if (group == 1) return max(group_restore.x, wave_inside(wave_blue, world));
	if (group == 2) return max(group_restore.y, wave_inside(wave_yellow, world));
	if (group == 3) return max(group_restore.z, wave_inside(wave_green, world));
	return max(group_restore.w, wave_inside(wave_red, world));
}

float restore_at(vec3 world) {
	if (color_group == 5) return 1.0;
	if (color_group >= 1 && color_group <= 4) return group_at(color_group, world);
	float average = 0.25 * (group_at(1, world) + group_at(2, world)
			+ group_at(3, world) + group_at(4, world));
	return pow(average, neutral_curve);
}

vec3 wave_rim(vec3 world) {
	if (wave_params.y <= 0.0 || color_group == 5) return vec3(0.0);
	float edge = max(wave_params.x, 0.01);
	vec3 glow = vec3(0.0);
	if (wave_on(wave_blue)) {
		float x = (wave_distance(wave_blue, world) - (wave_blue.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(0.45, 0.75, 1.0);
	}
	if (wave_on(wave_yellow)) {
		float x = (wave_distance(wave_yellow, world) - (wave_yellow.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(1.0, 0.85, 0.45);
	}
	if (wave_on(wave_green)) {
		float x = (wave_distance(wave_green, world) - (wave_green.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(0.55, 1.0, 0.65);
	}
	if (wave_on(wave_red)) {
		float x = (wave_distance(wave_red, world) - (wave_red.w - edge * 0.5)) / (edge * 0.3);
		glow += exp(-x * x) * vec3(1.0, 0.5, 0.45);
	}
	return glow * wave_params.y;
}

void vertex() {
	toon_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = albedo.rgb * texture(albedo_texture, UV).rgb;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 grey = vec3(luma) * vec3(0.70, 0.77, 0.87);
	vec3 shown = mix(grey, base, restore_at(toon_world));
	ALBEDO = apply_paper_grain(shown, FRAGCOORD.xy, grain, paper);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// The Blender MW_Toon material ends in an emission output. Keeping the
	// blue-tinted shadow as an emissive floor makes the paint readable even on
	// back-facing surfaces and inside a cast shadow.
	EMISSION = ALBEDO * shadow_tint.rgb + wave_rim(toon_world);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float first = smoothstep(toon_threshold - toon_softness, toon_threshold + toon_softness, ndl);
	float second_cut = toon_threshold + 0.38;
	float second = smoothstep(second_cut - toon_softness, second_cut + toon_softness, ndl);
	vec3 shadow = ALBEDO * shadow_tint.rgb;
	vec3 middle = mix(shadow, ALBEDO, 0.64);
	vec3 banded = mix(shadow, middle, first);
	banded = mix(banded, ALBEDO, second);
	// Emission already supplies the shadow band. Lights add only the difference
	// up to the middle/full bands, so the result does not double in brightness.
	DIFFUSE_LIGHT += max(banded - shadow, vec3(0.0)) * LIGHT_COLOR * ATTENUATION;
}
