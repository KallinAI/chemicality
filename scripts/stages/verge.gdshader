shader_type spatial;
render_mode cull_disabled;
// Batched leaves use their own local height as a bend weight. Roots are
// anchored to the sloped ground even in the strongest gust.
uniform vec4 root_tint : source_color;
uniform vec4 leaf_tint : source_color;
uniform vec4 bud_tint : source_color;
uniform float lumens;
varying vec3 pigment;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	float gust = sin(dot(p.xz, vec2(0.91, 0.48)) - TIME * 1.7);
	float flutter = sin(p.z * 2.8 + TIME * 3.4 + VERTEX.x * 9.0);
	vec3 distance_fade = CAMERA_POSITION_WORLD - p;
	float growth = 1.0 - smoothstep(24.0, 42.0, length(distance_fade));
	VERTEX *= growth;
	VERTEX.xz += vec2(0.18 * gust, 0.09 * flutter) * VERTEX.y * VERTEX.y;
	pigment = COLOR.rgb;
}

void fragment() {
	vec3 blade = mix(root_tint.rgb, leaf_tint.rgb, pigment.r);
	vec3 tint = mix(blade, bud_tint.rgb, pigment.g) * (0.62 + 0.42 * pigment.b);
	ALBEDO = tint;
	ROUGHNESS = 0.86;
	SPECULAR = 0.13;
	BACKLIGHT = tint * 0.27;
	EMISSION = tint * (0.08 + 0.14 * pigment.r + lumens * pigment.g);
}
