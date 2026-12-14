shader_type spatial;
render_mode cull_disabled;

// Each pennon is articulated at the same two fulcrums as its supporting spar.
// UV.x carries the moving segment, UV.y the mineral's light output.
uniform float barrier = 0.0;
uniform vec4 stroke; // shoulder, elbow, twist, tail
uniform vec4 response; // dive, flare, flash, collapse

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

varying vec3 rest;

void vertex() {
	rest = VERTEX;
	float joint = UV.x;
	float side = sign(VERTEX.x);
	float dive = response.x, warn = response.y, fall = response.w;
	if (joint > 0.5 && joint < 3.5) {
		vec3 pivot = vec3(side * 0.215, 0.05, -0.06);
		if (joint > 1.5 && joint < 2.5) {
			vec3 wrist = vec3(side * 0.534, 0.145, -0.165);
			mat2 bend = turn(side * stroke.y);
			VERTEX.xy = wrist.xy + bend * (VERTEX.xy - wrist.xy);
			NORMAL.xy = bend * NORMAL.xy;
		}
		mat2 flap = turn(side * (stroke.x + (joint > 2.5 ? -0.29 - 0.36 * stroke.y : 0.0)));
		mat2 sweep = turn(side * (dive * 0.95 + fall * 0.9 - warn * 0.11));
		mat2 twist = turn(stroke.z);
		VERTEX -= pivot;
		VERTEX.yz = twist * VERTEX.yz;
		NORMAL.yz = twist * NORMAL.yz;
		VERTEX.xy = flap * VERTEX.xy;
		NORMAL.xy = flap * NORMAL.xy;
		VERTEX.xz = sweep * VERTEX.xz;
		NORMAL.xz = sweep * NORMAL.xz;
		VERTEX += pivot;
	} else if (joint > 3.5 && joint < 4.5) {
		mat2 wave = turn(stroke.w + 0.13 * side - dive * 0.25 - fall * 0.28);
		VERTEX.yz = vec2(-0.015, 0.22) + wave * (VERTEX.yz - vec2(-0.015, 0.22));
		NORMAL.yz = wave * NORMAL.yz;
	} else if (joint > 4.5) {
		mat2 grip = turn(0.72 * dive + 0.44 * warn - 0.89 * fall - stroke.w * 0.6);
		VERTEX.yz = vec2(-0.09, -0.08) + grip * (VERTEX.yz - vec2(-0.09, -0.08));
		NORMAL.yz = grip * NORMAL.yz;
	}
}

void fragment() {
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float glow = UV.y;
	float alert = response.y * smoothstep(0.47, 0.65, glow);
	pigment = mix(pigment, vec3(1.0, 0.082, 0.014), alert);
	float edge = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.6);
	float facet = smoothstep(0.88, 1.0, sin(dot(abs(rest), vec3(53.0, 128.0, 41.0)) + sin(rest.z * 35.0) * 0.65));
	ALBEDO = pigment * (0.92 + 0.105 * facet);
	ROUGHNESS = 0.39 + 0.19 * facet;
	SPECULAR = 0.36;
	EMISSION = pigment * ((glow * (1.0 + alert * 0.58) + 0.14 * edge) * (1.0 - response.w));
	EMISSION += response.z * vec3(0.83, 0.46, 0.28);
	EMISSION += barrier * (0.28 + edge * 1.4) * vec3(0.17, 0.65, 1.0);
}
