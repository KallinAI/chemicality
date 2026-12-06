shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

uniform vec3 impact;
uniform float phase;
varying vec3 surface_point;

void vertex() {
	VERTEX += NORMAL * 0.008;
	surface_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = smoothstep(0.31, 0.91, 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))));
	float distance_to_hit = length(surface_point - impact);
	float front = 1.0 - smoothstep(0.018, 0.085, abs(distance_to_hit - phase * 1.7));
	float contact = (1.0 - smoothstep(0.02, 0.25, distance_to_hit)) * (1.0 - phase);
	ALBEDO = mix(vec3(0.16, 0.56, 0.96), vec3(0.76, 0.97, 1.0), max(front, contact));
	ALPHA = (1.0 - phase) * clamp(rim * 0.89 + front * 0.86 + contact, 0.0, 1.0);
}
