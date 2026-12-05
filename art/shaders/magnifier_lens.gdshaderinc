// The magnifying glass: a ring and a handle. Shared by magnifier_lens.gdshader (the
// in-game lens) and title_lens.gdshader (the lens on the title screen), so the two
// always look alike.
//
// `p` is the position from the lens centre in screen heights (x already scaled by the
// aspect ratio), `d` is its length. Widths are in screen heights too.

// 1 on the ring (soft edge between ring_inner and ring_outer away from the radius).
float lens_ring(float d, float radius, float ring_inner, float ring_outer) {
	return 1.0 - smoothstep(ring_inner, ring_outer, abs(d - radius));
}

// 1 on the handle: a bar leaving the ring along `dir`, from the radius out to
// radius * length_factor.
float lens_handle(vec2 p, float radius, vec2 dir, float length_factor, float width_inner, float width_outer) {
	vec2 n = normalize(dir);
	float along = dot(p, n);
	float across = abs(p.x * n.y - p.y * n.x);
	return step(radius, along) * step(along, radius * length_factor)
			* (1.0 - smoothstep(width_inner, width_outer, across));
}
