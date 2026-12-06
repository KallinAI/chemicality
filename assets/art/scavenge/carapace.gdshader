shader_type spatial;

varying vec3 local;
void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 mineral = COLOR.rgb;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float lamina = smoothstep(0.70,0.98,cos(local.y*37.0+local.x*5.0));
	float tip = smoothstep(0.12,0.50,local.y);
	ALBEDO = mineral*(0.72+tip*0.17+lamina*0.13);
	EMISSION = mineral * (0.11 + rim * 0.20);
	ROUGHNESS = 0.53;
	SPECULAR = 0.44;
}
