shader_type spatial;
uniform vec4 hide : source_color;
uniform vec4 belly : source_color;
uniform vec4 crest : source_color;
uniform sampler2D coat : filter_linear_mipmap, repeat_enable;
uniform bool companion;
uniform bool equipped_partner;
uniform bool shoulder_view;
uniform bool fur;
uniform bool abyssal;
uniform int marking;
uniform float phase;
varying vec3 local;
varying vec3 surface;

void vertex() {
	local = VERTEX;
	surface = NORMAL;
}

void fragment() {
	// A bonded animal crossing the view dissolves before it clips the lens.
	if (companion && !shoulder_view) {
		float coverage = smoothstep(equipped_partner ? 1.12 : 1.65, equipped_partner ? 1.75 : 2.8, length(VERTEX));
		if (equipped_partner) {
			vec2 center = (SCREEN_UV - vec2(0.5)) * VIEWPORT_SIZE / VIEWPORT_SIZE.y;
			coverage *= smoothstep(0.095, 0.235, length(center));
		}
		float threshold = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (coverage <= threshold) { discard; }
	}
	int pigment = int(floor(UV.x * 16.0));
	vec3 color = hide.rgb;
	vec3 ink = mix(hide.rgb*0.39,vec3(0.045,0.065,0.09),0.18);
	// Keep markings broad enough to read across the room. Fade their contrast
	// once a pixel spans much of a marking to avoid shimmer in motion.
	vec2 flank = vec2(local.z, local.y + 0.45 * abs(local.x));
	float wave = flank.x * 24.0 + 1.4 * sin(flank.y * 11.0 + phase);
	float mask = 0.0;
	if (marking == 0) {
		mask = smoothstep(0.25, 0.85, cos(wave));
	} else if (marking == 1 || marking == 2) {
		vec2 grid = flank * vec2(6.0, 7.5);
		grid.x += 0.32 * sin(grid.y * 3.14 + phase);
		float radius = length(fract(grid + vec2(phase, 0.0)) - 0.5);
		mask = 1.0 - smoothstep(0.22, 0.33, radius);
		if (marking == 2) {
			mask *= smoothstep(0.09, 0.19, radius);
		}
	}
	mask *= 1.0 - smoothstep(0.45, 2.8, fwidth(wave));
	if (pigment == 0) {
		float mantle = smoothstep(-0.7, 0.45, surface.y);
		color = mix(belly.rgb, hide.rgb, 0.45 + 0.55 * mantle);
		color = mix(color, ink, mask * mantle * 0.66);
	}
	if (pigment == 1) { color = belly.rgb; }
	if (pigment == 2 || pigment == 6) { color = crest.rgb; }
	if (pigment == 3) { color = mix(hide.rgb * 0.31, vec3(0.055,0.072,0.085),0.55); }
	if (pigment == 4) { color = vec3(0.062,0.066,0.078); }
	if (pigment == 7) { color = mix(crest.rgb,vec3(0.14,0.28,0.29),0.63); }
	if (pigment == 5) { color = vec3(0.98,0.91,0.79); }
	vec2 uv = vec2(local.z + abs(local.x)*0.63,local.y - abs(local.x)*0.35);
	if (fur && pigment < 4) {
		float guard = texture(coat,uv*4.8+vec2(phase*0.11,0.17)).r;
		color *= 0.87 + guard * 0.27;
	}
	// Thin mantle tissue picks up cool light at glancing angles. Radial canals continue
	// across the separately modeled lips, keeping the stacked bells visibly connected.
	float scatter = 0.0;
	if (abyssal && pigment != 4 && pigment != 5) {
		float azimuth = atan(local.x,local.z);
		float ribs = cos(azimuth*18.0 + sin(local.y*12.0+azimuth*4.0)*0.84);
		float canal = smoothstep(0.74,0.985,ribs);
		float fringe = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),2.5);
		float marble = 0.5+0.5*sin(local.y*43.0+sin(azimuth*5.0)*1.6);
		vec3 violet = mix(hide.rgb,crest.rgb,0.33+0.15*marble);
		color = mix(color,violet,pigment == 3 ? 0.87 : 0.53);
		color = mix(color,mix(belly.rgb,vec3(0.41,0.77,0.85),0.55),canal*0.27+fringe*0.32);
		scatter = canal*0.09 + fringe*0.19;
	}
	// Paint a soft underside on the coat so the jaw, belly and limbs keep
	// their volume under the canyon's broad ambient fill.
	float sky = smoothstep(-0.9, 0.8, surface.y);
	ALBEDO = color * mix(vec3(0.57, 0.59, 0.64), vec3(0.90), sky);
	float grain = texture(coat,uv*7.0).g;
	ROUGHNESS = pigment == 4 ? 0.14 : (abyssal ? 0.37 : (fur ? 0.91 : 0.59+grain*0.13));
	RIM = fur ? 0.10 : 0.06;
	RIM_TINT = 0.72;
	SPECULAR = pigment == 4 ? 0.66 : 0.31;
	EMISSION = color * ((pigment == 6 ? 0.32 : 0.0) + scatter);
	if (equipped_partner) {
		float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
		EMISSION += ALBEDO * 0.12 + vec3(0.10, 0.82, 0.69) * edge * 0.60;
	}
}
