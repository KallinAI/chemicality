shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
// The exit field is transparent in the middle, so an approaching player
// still sees the terrain and any enemies on the other side.
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float d = length(p);
	float t = TIME * 0.15;
	vec2 projected = p * 0.46 + vec2(t * 0.19, t);
	float base = texture(cloud, projected).g;
	float veil = texture(cloud, p * vec2(0.73, 0.37) + vec2(-t * 0.25, t * 0.35) + base * 0.16).r;
	float edge = smoothstep(0.68, 1.0, d);
	float inward = fract(d * 2.38 - 0.24 * veil + t * 1.24);
	float front = exp(-abs(inward - 0.45) * 42.0);
	float light = pow(clamp(d, 0.0, 1.0), 5.0);
	float filaments = smoothstep(0.36, 0.84, base * 0.42 + veil * 0.69);
	float rays = pow(0.5 + 0.5 * sin(132.0*p.x + 6.0 * base + 2.0*veil), 5.0);
	float glow = 0.1 + light * 0.6 + filaments * 0.29 + front * 0.12 + rays * filaments * 0.36;
	ALBEDO = mix(vec3(0.016,0.28,0.36), vec3(0.06,1.0,0.75), clamp(glow * 1.32, 0.0, 1.0));
	ALBEDO += vec3(0.57,0.84,0.72) * pow(edge, 4.0);
	ALPHA = clamp(0.19 + glow * 0.87, 0.0, 0.94) * (1.0 - smoothstep(0.99,1.0,d));
}
