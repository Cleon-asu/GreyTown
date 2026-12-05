#ifndef WATERCOLOR_NOISE_INCLUDED
#define WATERCOLOR_NOISE_INCLUDED
// Procedural noise shared by the watercolor building shaders (no textures needed).
// Everything is sampled in WORLD space, so two copies of the same building placed
// in different spots get different stains, wobble and outline thickness.

float wc_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Smooth value noise, 0..1.
float wc_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(wc_hash(i), wc_hash(i + vec3(1, 0, 0)), f.x),
			mix(wc_hash(i + vec3(0, 1, 0)), wc_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(wc_hash(i + vec3(0, 0, 1)), wc_hash(i + vec3(1, 0, 1)), f.x),
			mix(wc_hash(i + vec3(0, 1, 1)), wc_hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

// Three octaves: ragged, organic shapes. 0..1 (mostly 0.25..0.75).
float wc_fbm(vec3 p) {
	return wc_noise(p) * 0.55 + wc_noise(p * 2.03 + 11.7) * 0.3 + wc_noise(p * 4.11 + 27.1) * 0.15;
}

// Hand-drawn wobble: a smooth world-space offset for a vertex. Pieces that touch
// share nearby world positions, so they move together and no cracks open.
// `fps` > 0 re-draws the wobble that many times a second ("boiling" lines).
vec3 wc_wobble(vec3 world, float amount, float scale, float fps, float time, vec3 seed) {
	if (amount <= 0.0) {
		return vec3(0.0);
	}
	float frame = fps > 0.0 ? floor(time * fps) : 0.0;
	vec3 q = world * scale + seed + vec3(frame * 7.13);
	vec3 off = vec3(wc_noise(q), wc_noise(q + 17.3), wc_noise(q + 41.7)) - 0.5;
	// Mostly sideways: keeps floors flat and buildings standing on the ground.
	return off * 2.0 * amount * vec3(1.0, 0.3, 1.0);
}
#endif
