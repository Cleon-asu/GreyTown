// Pebble ground: real displacement from a height map + toon lighting.
// Use on a PlaneMesh with high subdivision (e.g. Subdivide Width/Depth = 200).
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D height_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 tiling = vec2(6.0, 6.0);       // how many times the texture repeats over the plane
uniform float height = 0.025;               // pebble height in metres
uniform float normal_strength = 2.0;        // how strongly the bumps catch the light
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.52, 0.82, 1.0); // match the character toon shadow
uniform float toon_threshold = 0.12;        // light/shadow cut-off, same idea as the characters' "Threshold"
uniform float toon_softness = 0.04;

varying vec2 tex_uv;

float h_at(vec2 uv) { return texture(height_tex, uv).r; }

void vertex() {
	tex_uv = UV * tiling;
	VERTEX.y += h_at(tex_uv) * height;
}

void fragment() {
	ALBEDO = texture(albedo_tex, tex_uv).rgb;
	// rebuild a normal from the height map so the pebble edges shade correctly
	vec2 px = 1.0 / vec2(textureSize(height_tex, 0));
	float hl = h_at(tex_uv - vec2(px.x, 0.0));
	float hr = h_at(tex_uv + vec2(px.x, 0.0));
	float hd = h_at(tex_uv - vec2(0.0, px.y));
	float hu = h_at(tex_uv + vec2(0.0, px.y));
	vec3 n_ts = normalize(vec3((hl - hr) * normal_strength, (hd - hu) * normal_strength, 1.0));
	NORMAL_MAP = n_ts * 0.5 + 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(toon_threshold - toon_softness, toon_threshold + toon_softness, ndl) * ATTENUATION;
	vec3 shade = mix(ALBEDO * shadow_tint.rgb, ALBEDO, lit);
	DIFFUSE_LIGHT += shade * LIGHT_COLOR / PI;
}
