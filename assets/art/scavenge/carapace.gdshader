shader_type spatial;

uniform vec4 pigment : source_color = vec4(0.4, 0.35, 0.45, 1.0);
uniform bool metal_surface = true;
uniform sampler2D armor_wear : filter_linear_mipmap, repeat_enable;

varying vec3 local_metric;
varying vec3 object_normal;

void vertex() {
	object_normal = NORMAL;
	local_metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

float grain(vec3 cell) {
	return fract(sin(dot(cell, vec3(81.4, 127.1, 213.7))) * 43758.5453);
}

float armor_value(vec3 p, vec3 n) {
	vec3 weights = pow(abs(normalize(n)), vec3(5.0));
	weights /= max(0.0001, weights.x + weights.y + weights.z);
	vec3 q = p * 1.32 + vec3(0.47, 0.91, 0.38);
	vec3 mirrored = 1.0 - abs(fract(q * 0.5) * 2.0 - 1.0);
	return texture(armor_wear, mirrored.yz).r * weights.x
		+ texture(armor_wear, mirrored.xz).r * weights.y
		+ texture(armor_wear, mirrored.xy).r * weights.z;
}

void fragment() {
	vec3 p = local_metric * 16.0;
	p.x += p.y * 0.48 + p.z * 0.14;
	p.z += p.y * 0.23;
	float wear = grain(floor(p));
	float fine = grain(floor(local_metric * 86.0));
	float visible_detail = 1.0 - smoothstep(0.014, 0.039, length(fwidth(local_metric)));
	float scuff = smoothstep(0.74, 0.94, wear) * (0.4 + 0.6 * fine) * visible_detail;
	float pits = step(fine, 0.18) * visible_detail;
	vec3 paint = pigment.rgb * (0.91 + 0.20 * wear - 0.20 * pits);
	vec3 bare = mix(pigment.rgb, vec3(0.60, 0.64, 0.66), 0.47);
	if (metal_surface) {
		float scuffed = armor_value(local_metric, object_normal);
		paint *= clamp(0.97 + (scuffed - 0.46) * 1.44, 0.56, 1.48);
		scuff = max(scuff, smoothstep(0.53, 0.71, scuffed) * 0.82);
	}
	paint = mix(paint, bare, scuff * (metal_surface ? 0.65 : 0.21));
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	ALBEDO = paint * COLOR.rgb;
	EMISSION = paint * 0.095 + mix(paint, vec3(0.61, 0.72, 0.82), 0.55) * rim * (metal_surface ? 0.20 : 0.08);
	ROUGHNESS = metal_surface ? 0.78 - 0.24 * scuff : 1.0;
	SPECULAR = metal_surface ? 0.47 : 0.19;
}
