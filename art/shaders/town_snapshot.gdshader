shader_type canvas_item;

// The still town round a room (TownSnapshot): the picture with the buildings
// mixed over the one without, so the buildings look see-through.

uniform sampler2D with_buildings : filter_linear;
uniform sampler2D without_buildings : filter_linear;
uniform float building_alpha : hint_range(0.0, 1.0) = 0.35;
// The whole town is grey in the picture (its ground included), which reads
// lighter than the street did; this keeps it as dark, so the room stands out.
uniform float town_dim : hint_range(0.0, 1.0) = 0.68;

void fragment() {
	vec3 a = texture(with_buildings, UV).rgb;
	vec3 b = texture(without_buildings, UV).rgb;
	COLOR = vec4(mix(b, a, building_alpha) * town_dim, 1.0);
}
