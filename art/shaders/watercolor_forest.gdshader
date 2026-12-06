shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// The painted forest behind the island: big cloud-like clumps (ForestClump) painted flat,
// like a cel-shaded cloud: one colour, split by the toon light into a lit and a shadow tone
// (see light() in the greyable include). Wobbly edges and paper grain like the buildings.
// It takes part in the grey / colour story and the colour waves (it is in the green
// group); while it is grey it also gets brush strokes and mottling.
//
// Built on the greyable include. It has no instance uniforms on purpose: instance uniforms
// cost slots per mesh (see Building._tag_meshes).
#include "res://art/shaders/greyable.gdshaderinc"

// Hand-drawn wobble of the silhouette (metres). The lumps are big, so it is bigger than
// on the buildings.
uniform float wobble_amount : hint_range(0.0, 1.0) = 0.35;
uniform float wobble_scale : hint_range(0.01, 1.0) = 0.12;
uniform vec3 noise_offset = vec3(0.0);

group_uniforms canopy;
// The flat colour is the material's albedo times this. The toon light makes the
// sides facing the sun lighter; the rest stays in the (ambient) shadow tone.
uniform float flat_gain : hint_range(0.5, 3.0) = 1.6;
// Brush strokes and mottling over the canopy (grey town only, see restored_noise).
uniform float stroke_scale : hint_range(0.02, 1.0) = 0.22;
uniform float stroke_strength : hint_range(0.0, 1.0) = 0.55;
uniform float mottle_scale : hint_range(0.02, 1.0) = 0.07;
uniform float mottle_strength : hint_range(0.0, 1.0) = 0.35;
// Brush strokes and mottling kept once the green comes back (1 = all of it). 0: the
// colourful forest is clean, and they fade out as the green (or its wave) arrives.
uniform float restored_noise : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

varying vec3 fw_world;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 off = wc_wobble(world, wobble_amount, wobble_scale, 0.0, TIME, noise_offset);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	fw_world = world + off;
}

void fragment() {
	toon_jitter = greyable_toon_jitter(INV_VIEW_MATRIX, VERTEX);
	vec3 world = fw_world;
	// How much colour is back here (ColorFX groups and waves).
	float restore = greyable_restore_at(world);
	float keep = mix(1.0, restored_noise, restore);

	// Brush strokes: noise stretched along a slanted direction, like dabs of paint.
	vec3 sp = vec3(world.x + world.z, world.y * 2.4, world.x - world.z) * stroke_scale + noise_offset;
	float strokes = (wc_fbm(sp) - 0.5) * keep;
	// Large soft mottling, so the mass is not one even colour.
	float mottle = (wc_fbm(world * mottle_scale + noise_offset + 31.0) - 0.5) * keep;

	vec3 base = albedo.rgb * texture(albedo_texture, UV * uv_scale).rgb;
	vec3 painted = base * flat_gain * (1.0 + strokes * stroke_strength);
	// Some patches lean bluer, some yellower.
	painted *= vec3(1.0 + mottle * mottle_strength * 0.5, 1.0 + mottle * mottle_strength * 0.2,
			1.0 - mottle * mottle_strength * 0.6);

	float luma = dot(painted, vec3(0.299, 0.587, 0.114));
	vec3 shown = mix(vec3(luma) * grey_tint, painted, restore);
	shown = apply_paper_grain(shown, FRAGCOORD.xy, grain, paper);

	ALBEDO = shown;
	ROUGHNESS = roughness;
	EMISSION = shown * emission_strength + greyable_wave_rim(world);
}
