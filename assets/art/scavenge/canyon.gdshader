shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D surface_art : source_color, filter_nearest, repeat_disable;
uniform vec4 tile;
uniform bool floor_surface = false;
uniform vec3 wreck_at;
uniform vec3 beacon_at;
uniform vec4 ambient : source_color = vec4(0.84, 0.86, 0.92, 1.0);
uniform vec4 mineral_light : source_color = vec4(0.4, 0.67, 0.8, 1.0);

varying vec3 field_position;


float stone_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	field_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Mirrored repeats keep the seams continuous inside the selected atlas tile.
	vec2 repeat_uv = 1.0 - abs(fract(UV * 0.5) * 2.0 - 1.0);
	vec3 rock = texture(surface_art, tile.xy + repeat_uv * tile.zw).rgb;
	vec2 worn_uv = 1.0 - abs(fract(UV * 0.36 + vec2(0.47, 0.21)) * 2.0 - 1.0);
	float weathering = 0.24 * smoothstep(-0.6, 0.8, sin(field_position.x * 0.53 - field_position.z * 0.73));
	rock = mix(rock, texture(surface_art, tile.xy + worn_uv * tile.zw).rgb, weathering);
	// Fixed world-space flecks and irregular plate boundaries. The distant
	// fade avoids crawling pixels in motion.
	vec2 plane = floor_surface ? field_position.xz : vec2(field_position.x + field_position.z, field_position.y);
	float chip_distance = distance(CAMERA_POSITION_WORLD, field_position);
	vec2 plate = vec2(plane.x + plane.y * 0.38, plane.y - plane.x * 0.22) * (floor_surface ? 2.7 : 3.7);
	plate.x += (stone_hash(vec2(0.0, floor(plate.y))) - 0.5) * 0.82;
	vec2 f = fract(plate);
	float shape = stone_hash(floor(plate));
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float cleft = (1.0 - smoothstep(0.0, 0.055, edge)) * step(0.58, shape);
	float grains = stone_hash(floor(plane * 32.0));
	float grit = (grains > 0.86 ? 0.19 : (grains < 0.20 ? -0.21 : 0.0));
	rock *= 0.87 + shape * 0.21 - cleft * 0.28 + grit * (1.0 - smoothstep(2.0, 10.0, chip_distance));
	float value = dot(rock, vec3(0.2126, 0.7152, 0.0722));
	rock = mix(vec3(value), rock, floor_surface ? 0.72 : 0.61);
	rock = mix(rock, floor(rock * 25.0 + 0.5) / 25.0, 0.45);
	float depth = smoothstep(3.0, 27.0, distance(CAMERA_POSITION_WORLD, field_position));
	float survey_light = 1.0 - smoothstep(0.3, 8.0, distance(field_position, wreck_at));
	float beacon_light = 1.0 - smoothstep(0.3, 8.0, distance(field_position, beacon_at));
	float stratum = 0.91 + 0.09 * sin(field_position.x * 0.84 + field_position.z * 0.37);
	vec3 light = mix(vec3(1.08, 1.07, 1.06), ambient.rgb * 0.84, depth);
	ALBEDO = rock * COLOR.rgb * light * stratum * (floor_surface ? 0.94 : 0.88);
	ALBEDO += rock * vec3(1.0, 0.45, 0.15) * survey_light * 0.40;
	ALBEDO += rock * vec3(0.20, 0.90, 1.0) * beacon_light * 0.34;
	ALBEDO += mineral_light.rgb * 0.038 * COLOR.r;
}
