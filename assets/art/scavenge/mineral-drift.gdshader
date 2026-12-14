shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color;
uniform float speed;
uniform float rise;
uniform bool luminous;
varying float opacity;
varying vec3 hue;

void vertex() {
	// Recycle in world space, with a soft edge before each grain wraps.
	vec3 span = vec3(24.0, 8.0, 24.0);
	vec3 wind = vec3(speed, rise, -0.24) * TIME;
	vec3 delta = mod(INSTANCE_CUSTOM.xyz * span + wind - CAMERA_POSITION_WORLD, span) - span * 0.5;
	float phase = INSTANCE_CUSTOM.w * 6.283 + TIME * 1.12;
	delta.y += 0.35 * sin(phase + delta.z * 0.12);
	vec3 center = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + delta, 1.0)).xyz;
	float d = length(center);
	float feather = smoothstep(1.7, 4.0, d) * (1.0 - smoothstep(8.4, 11.8, d));
	feather *= 1.0 - smoothstep(2.1, 3.55, abs(delta.y));
	opacity = feather * ((luminous ? 0.64 : 0.39) + 0.24 * sin(phase * 1.68));
	hue = mix(tint.rgb, vec3(1.0, 0.94, 0.84), INSTANCE_CUSTOM.w * 0.41) * (luminous ? 1.8 : 1.0);
	vec2 extent = vec2(0.045 + 0.042 * INSTANCE_CUSTOM.w, 0.037);
	if (luminous) { extent = vec2(0.081, 0.075 + rise * 0.054); }
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * extent, 0.0), 1.0);
}

void fragment() {
	float rim = length(UV - vec2(0.5));
	ALBEDO = hue;
	ALPHA = opacity * (1.0 - smoothstep(0.10, 0.49, rim));
}
