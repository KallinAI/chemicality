shader_type spatial;

varying vec3 local_metric;
varying vec3 pigment;

void vertex() {
	pigment = INSTANCE_CUSTOM.rgb;
	local_metric = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

float grain(vec3 cell) {
	return fract(sin(dot(cell, vec3(81.4, 127.1, 213.7))) * 43758.5453);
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
	vec3 paint = pigment * (0.91 + 0.20 * wear - 0.20 * pits);
	vec3 bare = mix(pigment, vec3(0.60, 0.64, 0.66), 0.47);
	paint = mix(paint, bare, scuff * 0.21);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	ALBEDO = paint * COLOR.rgb;
	EMISSION = paint * 0.095 + mix(paint, vec3(0.61, 0.72, 0.82), 0.55) * rim * 0.08;
	ROUGHNESS = 1.0;
	SPECULAR = 0.19;
}
