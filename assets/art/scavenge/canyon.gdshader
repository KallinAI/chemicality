shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D surface_art : source_color, filter_nearest, repeat_disable;
uniform vec4 tile;
uniform vec3 wreck_at;
uniform vec3 beacon_at;
uniform vec4 ambient : source_color = vec4(0.84, 0.86, 0.92, 1.0);
uniform vec4 mineral_light : source_color = vec4(0.4, 0.67, 0.8, 1.0);

varying vec3 field_position;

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
	float value = dot(rock, vec3(0.2126, 0.7152, 0.0722));
	rock = mix(vec3(value), rock, 0.90);
	float depth = smoothstep(3.0, 27.0, distance(CAMERA_POSITION_WORLD, field_position));
	float survey_light = 1.0 - smoothstep(0.3, 8.0, distance(field_position, wreck_at));
	float beacon_light = 1.0 - smoothstep(0.3, 8.0, distance(field_position, beacon_at));
	float stratum = 0.91 + 0.09 * sin(field_position.x * 0.84 + field_position.z * 0.37);
	vec3 light = mix(vec3(1.08, 1.07, 1.06), ambient.rgb * 0.84, depth);
	ALBEDO = rock * COLOR.rgb * light * stratum;
	ALBEDO += rock * vec3(1.0, 0.45, 0.15) * survey_light * 0.40;
	ALBEDO += rock * vec3(0.20, 0.90, 1.0) * beacon_light * 0.34;
	ALBEDO += mineral_light.rgb * 0.038 * COLOR.r;
}
