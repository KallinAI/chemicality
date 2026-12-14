shader_type spatial;
render_mode cull_disabled;

uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool portable = false;
varying vec3 world;
varying vec3 surface;

void vertex() {
	// Moving instruments carry their own scratches as they rotate in the cradle.
	world = portable ? VERTEX * 1.6 : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface = portable ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = abs(surface);
	vec2 uv = n.y > max(n.x,n.z) ? world.xz : (n.x > n.z ? world.zy : world.xy);
	vec3 grain = texture(wear,uv*1.6).rgb;
	float runoff = texture(wear,uv*vec2(2.3,0.11)).r;
	float finish = texture(plates,uv*0.81+vec2(0.19,0.51)).r;
	float abrasion = smoothstep(0.58,0.79,grain.r);
	vec3 color = COLOR.rgb;
	float dust = smoothstep(0.25,0.9,surface.y) * (portable ? 0.13 : 0.30);
	color = mix(color,vec3(0.21,0.23,0.24),dust);
	color *= (0.79+grain.g*0.23)*(0.60+finish*0.62);
	color = mix(color,vec3(0.20,0.22,0.23),runoff*0.16);
	ALBEDO = mix(color,vec3(0.36,0.37,0.35),abrasion*0.28);
	ROUGHNESS = 0.84-abrasion*0.23;
	METALLIC = 0.12+abrasion*0.24;
	SPECULAR = 0.30;
	EMISSION = COLOR.rgb * (1.0-COLOR.a) * 0.65;
}
