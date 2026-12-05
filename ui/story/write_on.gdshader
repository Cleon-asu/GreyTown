shader_type canvas_item;
// Shows a label only left of `reveal` (local x, in pixels), with a soft edge:
// the text appears as if written from left to right.
// With a `pattern` texture, the light letters are filled with that tiled
// pattern (the azulejo tiles in the Greytown name); a dark outline stays dark.

uniform float reveal = 0.0;
uniform float soft = 40.0;
uniform sampler2D pattern : filter_linear_mipmap, repeat_enable;
uniform bool use_pattern = false;
// Size of one pattern image on screen, in pixels.
uniform vec2 pattern_size = vec2(300.0, 64.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	if (use_pattern) {
		float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		float fill = smoothstep(0.55, 0.85, lum);
		// The pattern has a see-through background: lay it on the paper color.
		vec4 t = texture(pattern, local_pos / pattern_size);
		vec3 tile = mix(vec3(0.96, 0.945, 0.91), t.rgb, t.a);
		COLOR.rgb = mix(COLOR.rgb, tile, fill);
	}
	COLOR.a *= 1.0 - smoothstep(reveal - soft, reveal, local_pos.x);
}
