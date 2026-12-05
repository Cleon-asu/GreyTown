shader_type canvas_item;
// Shows a label only left of `reveal` (local x, in pixels), with a soft edge:
// the text appears as if written from left to right.

uniform float reveal = 0.0;
uniform float soft = 40.0;

varying float local_x;

void vertex() {
	local_x = VERTEX.x;
}

void fragment() {
	COLOR.a *= 1.0 - smoothstep(reveal - soft, reveal, local_x);
}
