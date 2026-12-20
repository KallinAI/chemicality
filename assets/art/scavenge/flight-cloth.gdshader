shader_type spatial;

uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform int layer = 0;
uniform float pulse = 0.0;
uniform vec3 aim_ray = vec3(0.0);
varying vec3 panel;

void vertex() {
	panel = VERTEX;
}

void fragment() {
	// At arm's length the camera can be pinned against cover. Keep a small
	// opening around the command reticle without hiding the whole pilot.
	if (aim_ray.z < 0.0) {
		float gap = distance(normalize(VERTEX), aim_ray);
		float coverage = smoothstep(0.035, 0.13, gap);
		float threshold = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (coverage <= threshold) { discard; }
	}
	vec3 dye = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		dye = 1.055 * pow(max(dye, vec3(0.0005)), vec3(1.0 / 2.4)) - 0.055;
	}
	vec2 uv = panel.xy + panel.z * vec2(0.57, -0.82);
	float grit = texture(wear, uv * 1.85).r;
	float stains = texture(wear, uv * 0.76 + vec2(0.61, 0.24)).r;
	float fades = smoothstep(0.29, 0.50, stains);
	float scuff = smoothstep(0.425, 0.56, grit + 0.21 * (stains - 0.40));
	vec3 cloth = dye * (0.60 + 0.55 * fades + 0.14 * smoothstep(0.36, 0.46, grit));
	cloth = mix(cloth, vec3(0.95, 0.71, 0.46), scuff * 0.52);
	// Catch light on frayed edges even when the sun is beyond the pilot.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float sky = smoothstep(-0.65, 0.8, NORMAL.y);
	vec3 reflected = reflect(-VIEW, NORMAL);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float sheen = pow(max(0.0, dot(reflected, normalize(vec3(-0.55, 0.7, 0.45)))), 8.0);
	float line = 1.0 - smoothstep(0.0, 0.18, abs(reflected.y - 0.42));
	ALBEDO = cloth * 0.91;
	EMISSION = cloth * (0.18 + 0.18 * sky + 0.13 * rim) + vec3(0.17, 0.16, 0.135) * rim;
	ROUGHNESS = 0.88;
	SPECULAR = 0.16;
	if (layer == 1) {
		// The nacre shifts from indigo in the shade to sea glass at grazing angles.
		float shift = 0.5 + 0.5 * sin(8.0 * face + 9.0 * panel.y + 2.0 * stains);
		vec3 pearl = mix(vec3(0.24, 0.13, 0.53), vec3(0.02, 0.76, 0.73), shift);
		vec3 enamel = mix(pearl, dye, 0.35) * (0.47 + sky * 0.48 + grit * 0.25);
		EMISSION = enamel * 0.67 + vec3(0.64,0.94,0.91) * (0.35 * line + 0.4 * sheen + rim * 0.58);
		ALBEDO = enamel * 0.48;
		ROUGHNESS = 0.34;
	} else if (layer == 2) {
		float gleam = 0.5 + 0.5 * sin(2.8 * TIME + panel.y * 34.0);
		vec3 gem = dye * (0.38 + face * 0.42 + 0.15 * gleam);
		EMISSION = mix(gem, vec3(0.36, 1.0, 0.81), pulse * 0.48) + rim * 0.22 + sheen * 0.4;
		ALBEDO = 0.14 * dye;
		ROUGHNESS = 0.22;
	} else if (layer == 3) {
		EMISSION = mix(vec3(0.23,0.055,0.025), vec3(1.0,0.54,0.09), sky) * (1.0 - 0.75 * rim);
		EMISSION += vec3(1.0, 0.82, 0.42) * (0.62 * line + 0.76 * sheen);
		ALBEDO = 0.12 * dye;
		ROUGHNESS = 0.19;
	} else if (layer == 4) {
		ALBEDO = mix(dye * (0.78 + grit * 0.28), vec3(0.39, 0.38, 0.34), scuff * 0.3);
		EMISSION = vec3(0.0);
		ROUGHNESS = 0.68 - scuff * 0.31;
		METALLIC = 0.12 + scuff * 0.60;
		SPECULAR = 0.4;
	}
}
