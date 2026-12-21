shader_type spatial;

// The painted islands share a palette with the field view's two-dimensional art.
// Keep a broad sky reflection even in the deep shadow of the pilot's mantle.
uniform sampler2D painting : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform vec3 aim_ray = vec3(0.0);
uniform bool luminous = false;
uniform float energy = 0.85;
uniform float heat = 0.0;
varying vec3 local;
varying vec3 side;

void vertex() {
	local = VERTEX;
	side = abs(NORMAL);
}

void fragment() {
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
	vec3 art = texture(painting, UV).rgb;
	float mapped = step(0.001, UV.x);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 reflection = reflect(-VIEW, NORMAL);
	float sky = smoothstep(-0.55, 0.75, reflection.y);
	float glint = pow(max(0.0, dot(reflection, normalize(vec3(-0.53, 0.74, 0.45)))), 10.0);
	float rim = pow(1.0 - face, 3.0);
	vec3 light;
	if (luminous) {
		float wave = 0.5 + 0.5 * sin(TIME * 5.4 + local.z * 48.0 - local.x * 21.0);
		vec3 crystal = mix(dye * (0.36 + 0.65 * face), art * 1.04 + dye * 0.06, mapped);
		crystal = mix(crystal, vec3(1.0, 0.31, 0.08), smoothstep(0.60, 1.0, heat) * 0.54);
		light = crystal * (0.18 + energy * (0.86 + 0.20 * wave)) + glint * 0.32 + rim * dye * 0.33;
		ALBEDO = vec3(0.0);
		ROUGHNESS = 0.27;
	} else {
		vec2 plane = side.y > max(side.x, side.z) ? local.xz : (side.x > side.z ? local.zy : local.xy);
		float scuff = texture(wear, plane * 2.4 + 0.25).r;
		vec3 enamel = mix(dye, art, mapped * 0.86);
		vec3 patina = mix(enamel, vec3(0.96, 0.69, 0.42), smoothstep(0.435, 0.56, scuff) * 0.48);
		vec3 metal = patina * (0.62 + 0.72 * scuff);
		float polish = 1.0 - smoothstep(0.15, 0.67, scuff) * 0.65;
		vec3 key = mix(vec3(1.0, 0.61, 0.33), vec3(0.79, 0.93, 1.0), sky);
		float strip = 1.0 - smoothstep(0.0, 0.19, abs(reflection.y - 0.43));
		light = metal * (0.38 + 0.34 * sky + 0.12 * mapped) + key * polish * (0.42 * glint + 0.24 * strip + 0.29 * rim);
		ALBEDO = metal * 0.53;
		ROUGHNESS = 0.48;
	}
	EMISSION = light;
	SPECULAR = 0.28;
}
