shader_type canvas_item;

// The magnifier: dims the screen except a lens that follows the mouse,
// with a light ring and a short handle. Multiplayer: jam > 0 fills the lens
// with static (Minister Vex's Signal Jam); 0 changes nothing.

uniform vec2 lens_uv = vec2(0.5);
uniform float aspect = 1.7778;
uniform float radius = 0.15;
uniform vec4 dim_color : source_color = vec4(0.04, 0.1, 0.11, 0.6);
uniform vec4 ring_color : source_color = vec4(0.96, 0.95, 0.91, 1.0);
uniform float jam = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - lens_uv) * vec2(aspect, 1.0);
	float d = length(p);
	float outside = smoothstep(radius - 0.004, radius + 0.004, d);
	vec4 c = vec4(dim_color.rgb, dim_color.a * outside);
	if (jam > 0.0) {
		float n = hash(floor(UV * vec2(320.0, 180.0)) + floor(TIME * 24.0));
		float band = step(0.9, fract(UV.y * 5.0 + TIME * 1.3));
		vec4 snow = vec4(vec3(n), (0.32 + 0.3 * band) * jam);
		c = mix(snow, c, outside);
	}
	float ring = 1.0 - smoothstep(0.005, 0.009, abs(d - radius));
	vec2 dir = normalize(vec2(1.0, 1.0));
	float along = dot(p, dir);
	float across = abs(p.x * dir.y - p.y * dir.x);
	float handle = step(radius, along) * step(along, radius * 1.75)
		* (1.0 - smoothstep(0.012, 0.016, across));
	COLOR = mix(c, ring_color, max(ring, handle));
}
