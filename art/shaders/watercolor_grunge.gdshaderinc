// Watercolor + grunge for buildings and props, on top of the greyable look
// (ColorFX grey/colour, toon light, paper grain). Used by watercolor_building
// (opaque) and watercolor_building_fade (cutaway). No mesh changes needed:
//   Step 1  floor dirt: a stain line near the ground, wandering with world noise
//   Step 2  edge grime: pigment pooling near the mesh's box edges, plus rain
//           runoff streaks under top edges
//   Step 3  watercolor: sepia / blue-grey pigment, dark drying rim, granulation
//   Step 4  wobble: vertices drift a few cm with world noise (hand-drawn lines)
//   Step 5  brush grime: dry-brush strokes over the whole surface (down the
//           walls, down the roof slopes) that dirty it and rough up every stain
//           edge. Procedural, or from a painted stroke texture (brush_texture).
// Each step has its own group in the Inspector; set a step's strength to 0 to
// switch it off, and use `debug_view` to see the masks on their own.

// A softer, slightly bled light/shadow edge than the rest of the town.
#define TOON_SOFTNESS_DEFAULT 0.05
#define TOON_EDGE_NOISE_DEFAULT 0.12
#include "res://art/shaders/greyable.gdshaderinc"
#include "res://art/shaders/watercolor_noise.gdshaderinc"

// --- Per-instance data, set by building.gd (Building._tag_meshes) -----------
// The mesh's local bounding box. half = 0 (not set) turns the edge mask off.
instance uniform vec3 edge_box_center : instance_index(0);
instance uniform vec3 edge_box_half : instance_index(1);
// World height of the ground this mesh stands on (the building's base).
instance uniform float ground_y : instance_index(2);

group_uniforms debug;
uniform int debug_view : hint_enum("Final", "Floor mask", "Edge mask", "Stain field", "Pigment density", "World variation", "Brush strokes") = 0;

group_uniforms step1_floor_dirt;
// Overall amount of ground dirt.
uniform float floor_strength : hint_range(0.0, 1.5) = 0.9;
// Height of the stain line above the ground, in metres.
uniform float floor_height : hint_range(0.0, 4.0) = 0.8;
// How gradually the dirt thins out around the line, in metres.
uniform float floor_softness : hint_range(0.02, 2.0) = 0.5;
// How far the line wanders up and down, in metres.
uniform float floor_line_noise : hint_range(0.0, 2.0) = 0.45;
// Size of the line's wander (higher = more, smaller bumps per metre).
uniform float floor_noise_scale : hint_range(0.05, 4.0) = 0.8;
// Mud flecks just above the line.
uniform float splatter_amount : hint_range(0.0, 1.0) = 0.35;
uniform float splatter_scale : hint_range(2.0, 60.0) = 18.0;
// How far above the line the flecks reach, in metres.
uniform float splatter_reach : hint_range(0.0, 2.0) = 0.6;

group_uniforms step2_edge_grime;
uniform float edge_strength : hint_range(0.0, 1.5) = 0.75;
// Distance from an edge that gets grime, in metres.
uniform float edge_width : hint_range(0.01, 1.5) = 0.35;
// Breaks the even band into ragged patches (0 = even band).
uniform float edge_noise : hint_range(0.0, 1.0) = 0.7;
// Grime running down from the top of walls (under the eaves), in drips of
// different lengths.
uniform float streak_strength : hint_range(0.0, 1.5) = 0.85;
// Longest drips, in metres.
uniform float streak_length : hint_range(0.05, 4.0) = 1.8;
// Drips per metre along the wall.
uniform float streak_scale : hint_range(0.5, 20.0) = 2.5;

group_uniforms world_variation;
// How much big patches change the stain amount from place to place.
uniform float variation : hint_range(0.0, 1.0) = 0.6;
// Patches per metre (low = big patches).
uniform float variation_scale : hint_range(0.01, 1.0) = 0.15;
// Ragged, splotchy breakup of every stain outline.
uniform float breakup : hint_range(0.0, 1.0) = 0.45;
uniform float breakup_scale : hint_range(0.2, 10.0) = 2.2;
// Change to reroll every pattern (stains, wobble).
uniform vec3 noise_offset = vec3(0.0);

group_uniforms step3_watercolor;
// The surface is multiplied towards these colours where pigment lies.
uniform vec4 floor_pigment : source_color = vec4(0.60, 0.48, 0.36, 1.0);
uniform vec4 edge_pigment : source_color = vec4(0.53, 0.57, 0.65, 1.0);
// How much paint a full wash leaves.
uniform float wash_opacity : hint_range(0.0, 1.0) = 0.55;
// Where the stain field turns into paint (higher = smaller stains).
uniform float wash_threshold : hint_range(0.0, 1.0) = 0.38;
// Width of the soft edge of a wash (low = crisp, dried-paint edges).
uniform float wash_softness : hint_range(0.001, 0.4) = 0.1;
// The darker line where the pigment dried at the wash edge (high = clean,
// "watercolor" outlines; low = rough grime).
uniform float rim_strength : hint_range(0.0, 1.0) = 0.12;
uniform float rim_width : hint_range(0.005, 0.3) = 0.05;
// Lighter middle: paint pushed out to the rim.
uniform float bloom : hint_range(0.0, 1.0) = 0.35;
// Pigment settling into the paper: grainy, uneven paint.
uniform float granulation : hint_range(0.0, 1.0) = 0.4;
uniform float granule_scale : hint_range(5.0, 200.0) = 55.0;
// Dirt kept once the town's colour comes back (1 = all of it). 0: the colourful
// town is clean, and the dirt fades out as its colour (or colour wave) arrives.
uniform float restored_dirt : hint_range(0.0, 1.0) = 0.0;

group_uniforms step4_wobble;
// How far vertices drift, in metres (keep it small: 0.02 - 0.06).
uniform float wobble_amount : hint_range(0.0, 0.2) = 0.035;
// Wobble features per metre (low = long, gentle bends).
uniform float wobble_scale : hint_range(0.05, 3.0) = 0.6;
// > 0: the wobble is re-drawn this many times a second ("boiling" line art).
uniform float wobble_boil_fps : hint_range(0.0, 12.0) = 0.0;

group_uniforms step5_brush_grime;
// How dark the grime strokes get (0 = off).
uniform float brush_amount : hint_range(0.0, 1.0) = 0.5;
// How much of the surface the strokes cover.
uniform float brush_coverage : hint_range(0.0, 1.0) = 0.35;
// Soft (high) or dry, broken (low) stroke edges.
uniform float brush_softness : hint_range(0.01, 0.5) = 0.06;
// Light and dark value shifts across every stroke, even the clean ones.
uniform float brush_tone : hint_range(0.0, 1.0) = 0.12;
// Strokes per metre, across the stroke.
uniform float brush_scale : hint_range(0.1, 10.0) = 1.4;
// How much longer a stroke is than it is wide.
uniform float brush_stretch : hint_range(1.0, 20.0) = 5.0;
// Fine bristle lines inside each stroke.
uniform float brush_bristle : hint_range(0.0, 1.0) = 0.45;
// How much the floor / edge stains follow the strokes (ragged, streaky edges).
uniform float brush_breakup : hint_range(0.0, 1.0) = 0.6;
// The colour the grime darkens towards.
uniform vec4 grime_pigment : source_color = vec4(0.30, 0.32, 0.38, 1.0);
// Optional painted strokes: a grey, tileable image of brush strokes running
// top to bottom (dark = paint). Replaces the procedural strokes when set.
uniform bool use_brush_texture = false;
uniform sampler2D brush_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
// Metres one copy of the texture covers.
uniform float brush_texture_size : hint_range(0.25, 20.0) = 3.0;
group_uniforms;

varying vec3 wc_world;
varying vec3 wc_local;

void vertex() {
	wc_local = VERTEX;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 off = wc_wobble(world, wobble_amount, wobble_scale, wobble_boil_fps, TIME, noise_offset);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	wc_world = world + off;
}

// Step 1. 1 at the ground, 0.5 on the (wandering) stain line, 0 above it.
float wc_floor_field(vec3 world) {
	float h = world.y - ground_y;
	float wander = wc_fbm(vec3(world.x, 0.0, world.z) * floor_noise_scale + noise_offset) - 0.5;
	float line = floor_height + wander * 2.0 * floor_line_noise;
	float f = clamp((line - h) / floor_softness * 0.5 + 0.5, 0.0, 1.0);
	// Mud flecks: sparse dots just above the line.
	float above = h - line;
	float band = 1.0 - smoothstep(0.0, max(splatter_reach, 0.001), above);
	float dots = wc_noise(world * splatter_scale + noise_offset + 5.0);
	float fleck = smoothstep(1.0 - splatter_amount * 0.3, 1.0 - splatter_amount * 0.3 + 0.04, dots);
	return max(f, fleck * band * step(0.0, above));
}

// Step 2. 1 on an edge of the mesh's bounding box, fading over edge_width.
float wc_edge_field(vec3 local, vec3 world) {
	if (edge_box_half.x <= 0.0) {
		return 0.0;
	}
	// Distance to each pair of box faces. On a face one of these is ~0; the next
	// smallest is the distance to that face's nearest edge.
	vec3 d = max(edge_box_half - abs(local - edge_box_center), vec3(0.0));
	float lo = min(d.x, min(d.y, d.z));
	float hi = max(d.x, max(d.y, d.z));
	float to_edge = d.x + d.y + d.z - lo - hi;
	float n = wc_fbm(world * 3.0 + noise_offset + 3.3);
	float width = edge_width * mix(1.0, 0.2 + 1.6 * n, edge_noise);
	return 1.0 - smoothstep(0.0, max(width, 0.001), to_edge);
}

// Step 5 helper. Coordinates on the surface: x runs across it, y down the
// slope (straight down on walls, downhill on roofs), both in metres.
vec2 wc_surface_uv(vec3 world, vec3 n) {
	vec3 down = vec3(0.0, -1.0, 0.0);
	vec3 along = down - n * dot(down, n);
	if (dot(along, along) < 0.0004) {
		along = vec3(0.0, 0.0, 1.0);   // flat: any fixed direction
	}
	along = normalize(along);
	vec3 across = normalize(cross(n, along));
	return vec2(dot(world, across), dot(world, along));
}

// Step 5. Brush strokes: 0 = bare paper, 1 = a full, dark stroke.
float wc_brush(vec2 suv) {
	if (use_brush_texture) {
		float t = texture(brush_texture, suv / brush_texture_size + noise_offset.xz).r;
		return 1.0 - t;
	}
	vec3 o = noise_offset + 20.0;
	// A slight lean so strokes aren't ruled lines.
	float x = suv.x + (wc_noise(vec3(suv.y * 0.15, 0.0, 3.0) + o) - 0.5) * 0.25;
	vec2 p = vec2(x * brush_scale, suv.y * brush_scale / brush_stretch);
	// Strokes: bands across the surface whose paint changes down their length.
	float strokes = wc_fbm(vec3(p, 0.0) + o);
	// Only some areas get worked over, so the grime comes in patches.
	float worked = wc_noise(vec3(suv * brush_scale * 0.22, 9.0) + o);
	// Dry brush: bristle gaps where the paper shows through.
	float bristle = wc_noise(vec3(p.x * 9.0, p.y * 2.5, 5.0) + o);
	return clamp(strokes * mix(0.55, 1.35, worked) + (bristle - 0.5) * brush_bristle, 0.0, 1.0);
}

// Step 2b. Grime running down from the top of walls (under the eaves).
float wc_streaks(vec3 local, vec2 suv, float brush, vec3 n_world) {
	if (edge_box_half.x <= 0.0 || streak_strength <= 0.0) {
		return 0.0;
	}
	float vertical = 1.0 - smoothstep(0.35, 0.6, abs(n_world.y));
	float below_top = edge_box_center.y + edge_box_half.y - local.y;
	// Each drip has its own length; a few run long.
	float drip = wc_noise(vec3(suv.x * streak_scale, 0.0, 11.0) + noise_offset);
	float len = streak_length * (0.15 + 1.1 * drip * drip);
	float hang = 1.0 - smoothstep(0.0, max(len, 0.01), below_top + (brush - 0.5) * 0.4);
	return vertical * hang * mix(0.55, 1.0, brush);
}

// The full look. `debug` is set to 1 when a debug view replaces the result.
vec3 watercolor_color(vec2 uv, vec2 screen_pixel, vec3 world, vec3 local, vec3 n_world, out float debug) {
	debug = 0.0;
	// How much colour is back here (ColorFX groups and waves).
	float restore = greyable_restore_at(world);
	vec3 base = albedo.rgb * texture(albedo_texture, uv).rgb;

	float var_n = wc_noise(world * variation_scale + noise_offset + 50.0);
	float vary = mix(1.0, var_n * 1.7, variation);
	vec2 suv = wc_surface_uv(world, n_world);
	float brush = wc_brush(suv);
	float brk = (wc_fbm(world * breakup_scale + noise_offset + 70.0) - 0.5) * breakup
			+ (brush - 0.5) * brush_breakup;

	float floor_f = wc_floor_field(world) * floor_strength * vary + brk;
	float edge_f = (wc_edge_field(local, world) * edge_strength
			+ wc_streaks(local, suv, brush, n_world) * streak_strength) * vary + brk;
	float field = max(floor_f, edge_f);

	// Step 3: the field becomes a watercolor wash with a dried rim.
	float wash = smoothstep(wash_threshold - wash_softness, wash_threshold + wash_softness, field);
	float rim_x = (field - (wash_threshold + rim_width * 0.6)) / rim_width;
	float rim = exp(-rim_x * rim_x) * wash;
	float inner = smoothstep(wash_threshold + rim_width, wash_threshold + rim_width * 4.0, field);
	float density = wash * wash_opacity * (1.0 - bloom * 0.5 * inner) + rim * rim_strength;
	float granule = wc_noise(world * granule_scale + noise_offset + 90.0);
	density *= mix(1.0, 0.45 + 1.1 * granule, granulation);
	density *= mix(1.0, restored_dirt, restore);
	density = clamp(density, 0.0, 1.0);

	if (debug_view != 0) {
		debug = 1.0;
		if (debug_view == 1) return vec3(clamp(wc_floor_field(world), 0.0, 1.0));
		if (debug_view == 2) return vec3(clamp(max(wc_edge_field(local, world), wc_streaks(local, suv, brush, n_world)), 0.0, 1.0));
		if (debug_view == 3) return vec3(clamp(field, 0.0, 1.0));
		if (debug_view == 4) return vec3(density);
		if (debug_view == 6) return vec3(1.0 - brush);
		return vec3(clamp(vary * 0.6, 0.0, 1.0));
	}

	float floor_share = clamp(max(floor_f, 0.0) / max(max(floor_f, 0.0) + max(edge_f, 0.0), 0.0001), 0.0, 1.0);
	vec3 pigment = mix(edge_pigment.rgb, floor_pigment.rgb, floor_share);
	vec3 painted = base * mix(vec3(1.0), pigment, density);

	// Step 5: dry-brush grime over everything, and a light/dark shift per stroke.
	float grime = smoothstep(1.0 - brush_coverage - brush_softness, 1.0 - brush_coverage + brush_softness, brush);
	grime *= brush_amount * clamp(vary, 0.3, 1.5) * mix(1.0, restored_dirt, restore);
	painted *= 1.0 + (0.5 - brush) * brush_tone * mix(1.0, restored_dirt, restore);
	painted = mix(painted, painted * grime_pigment.rgb, clamp(grime, 0.0, 1.0));

	// The town's grey / colour state, then the paper grain (as greyable does).
	float luma = dot(painted, vec3(0.299, 0.587, 0.114));
	vec3 shown = mix(vec3(luma) * grey_tint, painted, restore);
	return apply_paper_grain(shown, screen_pixel, grain, paper);
}
