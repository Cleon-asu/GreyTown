shader_type canvas_item;

// The magnifying glass on the title screen: inside the lens the town is seen in its
// grey tone, outside nothing changes.
// The grey town under the lens is a picture taken beforehand (`town`, made by
// ui/tools/capture_title_lens.gd), so it has the grey town's dirt and noise, which
// the colourful town on screen no longer has. It was taken without the townsfolk:
// where `crowd_mask` (CrowdMask) is solid the live screen shows instead, so they walk
// on under the lens. Without the picture the lens greys the screen itself. The ring and handle are the in-game lens
// (magnifier_lens.gdshaderinc), a bit thicker because the lens is big. The handle
// points toward the bottom-right corner. `blur` and `zoom` let the title intro put the
// image out of focus and bring it into focus (see Story).

#include "res://art/shaders/magnifier_lens.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 lens_uv = vec2(0.5, 0.48);
uniform float aspect = 1.7778;
// In screen heights.
uniform float radius = 0.47;
// The grey under the lens: a little bluer than the town's grey (the greyable
// shader's grey_tint, 0.70, 0.77, 0.87), so the title reads as a cool blue-grey.
uniform vec3 grey_tint : source_color = vec3(0.60, 0.71, 0.90);
// Contrast of the grey under the lens, around mid grey (1 = as the screen shows it).
uniform float contrast : hint_range(0.5, 2.0) = 1.4;
// Brightness of the grey under the lens, after the contrast (1 = as the screen shows it).
uniform float brightness : hint_range(0.3, 1.5) = 0.85;
uniform vec4 ring_color : source_color = vec4(0.96, 0.95, 0.91, 1.0);
uniform vec2 handle_dir = vec2(1.0, 1.0);
// How far the handle reaches, as a multiple of the radius.
uniform float handle_length = 1.75;
// 0 = sharp, 1 = out of focus: the scene under the lens is read from a smaller mip.
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform float max_lod = 4.0;
// Focus breathing: the image is a little bigger (> 1) when out of focus.
uniform float zoom = 1.0;
// The picture of the grey town: a square centred on the lens, `town_extent` screen
// heights across. Not set: the screen is greyed instead.
uniform sampler2D town : filter_linear_mipmap;
uniform bool has_town = false;
uniform float town_extent = 0.96;
// The title's dim layer, which the screen under the lens has but the picture lacks.
uniform vec4 town_dim = vec4(0.0, 0.0, 0.0, 0.0);
uniform sampler2D crowd_mask : filter_linear;
uniform bool has_crowd_mask = false;

void fragment() {
	vec2 p = (UV - lens_uv) * vec2(aspect, 1.0);
	float d = length(p);
	float inside = 1.0 - smoothstep(radius - 0.004, radius + 0.004, d);

	// The scene under the lens, greyed with the town's own tint. The screen already
	// shows lit colours, so the tint is rescaled to keep the same brightness.
	vec2 scene_uv = lens_uv + (SCREEN_UV - lens_uv) / zoom;
	vec3 scene = textureLod(screen_tex, scene_uv, blur * max_lod).rgb;
	if (has_town) {
		vec2 q = (scene_uv - lens_uv) * vec2(aspect, 1.0) / town_extent + 0.5;
		vec3 pic = textureLod(town, q, blur * max_lod).rgb;
		pic = mix(pic, town_dim.rgb, town_dim.a);
		float live = has_crowd_mask ? smoothstep(0.3, 0.7, texture(crowd_mask, scene_uv).a) : 0.0;
		scene = mix(pic, scene, live);
	}
	float luma = dot(scene, vec3(0.299, 0.587, 0.114));
	luma = clamp((luma - 0.5) * contrast + 0.5, 0.0, 1.0) * brightness;
	vec3 tint = grey_tint / dot(grey_tint, vec3(0.299, 0.587, 0.114));
	vec3 grey = vec3(luma) * tint;

	float ring = lens_ring(d, radius, 0.007, 0.012);
	float handle = lens_handle(p, radius, handle_dir, handle_length, 0.02, 0.026);
	float shape = max(ring, handle);
	COLOR = vec4(mix(grey, ring_color.rgb, shape), max(inside, shape));
}
