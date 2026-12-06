shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// The sea. While blue is grey it is the plain greyable sea (the albedo and its
// streak texture, lit like everything else). As blue comes back (and where the
// blue wave has reached) it turns into flat toon water: unlit bands of blue and
// light ripple lines drifting along. The white foam round the island is a strip
// of its own (WindingStairs builds it; see sea_foam.gdshader).
// Idea from "Toon Water" by dairycultist on godotshaders.com (CC0).

#include "res://art/shaders/greyable.gdshaderinc"

group_uniforms toon_water;
uniform vec3 water_deep : source_color = vec3(0.13, 0.26, 0.47);
uniform vec3 water_light : source_color = vec3(0.247, 0.435, 0.651);
uniform vec3 ripple_color : source_color = vec3(0.58, 0.73, 0.90);
// Size of the ripple pattern (features per metre); it is stretched along x.
uniform float ripple_scale : hint_range(0.02, 2.0) = 0.8;
// How many ripple lines per noise step, and how thick they are (0..0.5).
uniform float ripple_bands : hint_range(1.0, 8.0) = 3.0;
uniform float ripple_width : hint_range(0.0, 0.5) = 0.04;
// Overall pace of the water: 1 = the original speed, lower is calmer.
uniform float flow_speed : hint_range(0.0, 2.0) = 0.33;
uniform float slide_speed : hint_range(0.0, 3.0) = 0.3;
uniform float wobble_speed : hint_range(0.0, 4.0) = 1.0;
uniform float wobble_intensity : hint_range(0.0, 3.0) = 0.4;
group_uniforms;

varying vec3 gw_world;

void vertex() {
	gw_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 toon_water(vec3 world) {
	vec2 p = world.xz;
	float time = TIME * flow_speed;
	vec2 wob = vec2(sin(time * wobble_speed), cos(time * wobble_speed * 0.5)) * wobble_intensity;
	vec2 q = (p + wob + vec2(time * slide_speed, 0.0)) * ripple_scale;
	// Broad bands of deeper and lighter water.
	float broad = wc_noise(vec3(q.x * 0.25, time * 0.03, q.y * 0.5));
	vec3 col = mix(water_deep, water_light, step(0.55, broad));
	// Ripple lines: contour lines of a slowly changing noise, stretched along x.
	float n = wc_noise(vec3(q.x * 0.5, time * 0.12, q.y * 1.2));
	float r = abs(fract(n * ripple_bands) - 0.5);
	col = mix(col, ripple_color, step(0.5 - ripple_width, r));
	return col;
}

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	float t = greyable_restore_at(gw_world);
	// The grey sea, as greyable.gdshader paints it with no colour back.
	vec3 color = albedo.rgb * texture(albedo_texture, UV * uv_scale).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	vec3 grey = apply_paper_grain(vec3(luma) * grey_tint, FRAGCOORD.xy, grain, paper);
	vec3 toon = vec3(0.0);
	if (t > 0.0) {
		toon = apply_paper_grain(toon_water(gw_world), FRAGCOORD.xy, grain, paper);
	}
	// The toon water is unlit: it goes out as emission while the lit albedo fades.
	ALBEDO = grey * (1.0 - t);
	ROUGHNESS = roughness;
	EMISSION = grey * emission_strength * (1.0 - t) + toon * t + greyable_wave_rim(gw_world);
}
