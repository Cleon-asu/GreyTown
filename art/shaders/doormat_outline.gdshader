shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, specular_disabled;

// The glowing edge of a room's doormat (the way out, see Room): a bright line
// round the mat and a soft glow just outside it, on a flat plane laid over the
// mat. The plane is bigger than the mat by `glow_width` on every side.

uniform vec4 line_color : source_color = vec4(1.0, 0.84, 0.28, 1.0);
// The mat's size on the floor (m); Room sets it.
uniform vec2 mat_size = vec2(1.6, 0.9);
// Width of the line (m), inside the mat's edge.
uniform float line_width : hint_range(0.0, 0.3) = 0.06;
// How far the glow reaches outside the mat (m), and how strong it is.
uniform float glow_width : hint_range(0.0, 0.5) = 0.18;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.45;
// A slow breathing of the glow (0 = steady).
uniform float pulse : hint_range(0.0, 1.0) = 0.25;
uniform float pulse_speed = 2.5;

void fragment() {
	vec2 plane_size = mat_size + vec2(glow_width * 2.0);
	vec2 p = (UV - 0.5) * plane_size;
	vec2 q = abs(p) - mat_size * 0.5;
	// Signed distance to the mat's edge: negative inside, positive outside.
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float aa = fwidth(d);
	float line = smoothstep(-line_width - aa, -line_width, d) * (1.0 - smoothstep(0.0, aa, d));
	float glow = d > 0.0 ? pow(1.0 - clamp(d / max(glow_width, 0.001), 0.0, 1.0), 2.0) : 0.0;
	float breathe = 1.0 - pulse * (0.5 + 0.5 * sin(TIME * pulse_speed));
	ALBEDO = line_color.rgb;
	ALPHA = clamp(line + glow * glow_strength * breathe, 0.0, 1.0);
}
