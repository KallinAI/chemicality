shader_type spatial;

uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 dye = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		dye = 1.055 * pow(max(dye, vec3(0.0005)), vec3(1.0 / 2.4)) - 0.055;
	}
	vec2 uv = vec2(local.x + local.z * 0.19, local.z - local.y * 0.72);
	float dust = texture(wear, uv * 1.35).r;
	// Ripstop squares recede into the dye as their spacing falls below a pixel.
	vec2 threads = uv * 49.0;
	vec2 line = abs(fract(threads + 0.5) - 0.5);
	float grid = 1.0 - smoothstep(0.015, 0.16, min(line.x, line.y));
	float resolved = 1.0 - smoothstep(0.10, 0.50, max(fwidth(threads.x), fwidth(threads.y)));
	ALBEDO = mix(dye * (0.82 + 0.26 * dust), vec3(0.83, 0.70, 0.48), smoothstep(0.48, 0.77, dust) * 0.16);
	ALBEDO *= 1.0 - grid * resolved * 0.12;
	ROUGHNESS = 0.89;
	SPECULAR = 0.18;
}
