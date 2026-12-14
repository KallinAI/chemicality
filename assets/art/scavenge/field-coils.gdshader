shader_type canvas_item;
render_mode unshaded;

uniform sampler2D painting : source_color, filter_linear;
uniform vec4 cell_a;
uniform vec4 tint : source_color;
uniform float aspect;
uniform float radius;
uniform bool orbital;
uniform bool pack;
uniform bool twin;
uniform bool free_hand;
uniform float light_angle;
uniform float opening;
uniform float heat;
uniform float flash;
uniform float spin;
uniform vec2 tip;

float capsule(vec2 p, float span, float r) {
	return length(vec2(max(abs(p.x) - span, 0.0), p.y)) - r;
}

// Work in height units so the glass and end contacts keep their shape on each painting.
vec3 chamber(vec3 base, vec2 uv, vec4 ends, float row) {
	vec2 metric = vec2(aspect, 1.0);
	vec2 axis = (ends.zw - ends.xy) * metric;
	float span = length(axis) * 0.5;
	vec2 along = normalize(axis);
	vec2 normal = vec2(-along.y, along.x);
	vec2 mid = (ends.xy + ends.zw) * 0.5;
	vec2 delta = (uv - mid) * metric;
	vec2 p = vec2(dot(delta, along), dot(delta, normal));
	float lift = opening * radius * (orbital ? 0.30 : 1.18) * row;
	vec2 q = p + vec2(0.0, lift);
	float slot = 1.0 - smoothstep(-0.004, 0.004, capsule(p, span, radius));
	float cell = 1.0 - smoothstep(-0.003, 0.003, capsule(q, span, radius * 0.96));
	if (slot + cell < 0.001) {
		return base;
	}
	float ribs = smoothstep(0.68, 0.79, fract(p.x * 48.0));
	if (orbital) {
		ribs = smoothstep(0.66, 0.84, fract(length(p) * 44.0 - heat * 2.0));
	}
	vec3 recess = vec3(0.052, 0.069, 0.090) + ribs * vec3(0.12, 0.078, 0.046);
	float edge = 1.0 - smoothstep(0.0, 0.009, abs(capsule(p, span, radius * 1.02)));
	recess += tint.rgb * 0.38 * edge;
	base = mix(base, recess, slot * opening);
	vec2 source = uv + normal * lift / metric;
	float charge = 1.0 - heat;
	float wave;
	if (orbital) {
		float angle = spin + opening * charge * 12.56;
		vec2 turn = vec2(cos(angle), sin(angle));
		source = mid + mat2(turn, vec2(-turn.y, turn.x)) * q / metric;
		wave = length(q) / radius;
	} else {
		wave = q.x / (2.0 * (span + radius)) + 0.5;
	}
	vec3 glass = texture(painting, source).rgb;
	float lit = smoothstep(wave - 0.07, wave + 0.07, charge);
	float band = 1.0 - smoothstep(0.0, 0.145, abs(wave - charge));
	vec3 plasma = mix(tint.rgb, vec3(1.0, 0.29, 0.08), smoothstep(0.55, 1.0, heat));
	glass *= mix(1.0, 0.24 + 0.86 * lit, opening);
	glass += plasma * (0.10 + 0.25 * heat + band * 0.55 + 0.62 * flash);
	float glint = 1.0 - smoothstep(0.0, 0.18, abs(q.y / radius + 0.42 + light_angle * 0.16));
	glass += vec3(0.64, 0.85, 1.0) * glint * 0.46;
	if (!orbital) {
		float end = abs(q.x) - span;
		float collar = smoothstep(-0.005, 0.0, end) * opening;
		vec3 alloy = mix(vec3(0.18, 0.079, 0.047), vec3(1.0, 0.78, 0.49), 0.18 + glint * 0.78);
		glass = mix(glass, alloy, collar);
	}
	return mix(base, glass, cell);
}

void fragment() {
	vec3 metal = COLOR.rgb;
	float light = UV.x + UV.y * 0.24 + light_angle * 0.22;
	float gleam = 1.0 - smoothstep(0.0, 0.125, abs(light - 0.61));
	float facing = smoothstep(0.12, 0.79, dot(metal, vec3(0.32, 0.54, 0.14)));
	float frame = 1.0 - smoothstep(0.52, 0.79, UV.y);
	metal *= 0.94 + 0.10 * facing;
	metal += vec3(0.61, 0.80, 1.0) * gleam * facing * frame * 0.28;
	metal += tint.rgb * flash * 0.68 * (1.0 - smoothstep(0.0, 0.54, distance(UV, tip)));
	if (!pack) {
		metal = chamber(metal, UV, cell_a, 1.0);
	} else if (free_hand) {
		// Match the support glove seam in the individual paintings.
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float seam = twin ? (0.49 * p.x + 253.0) : (0.95 * p.x + 36.0);
		if (p.x < (twin ? 285.0 : 268.0) && p.y > seam) {
			COLOR.a = 0.0;
		}
		float thumb = twin ? abs(p.x - 139.0) : abs(p.x - 163.0);
		if (thumb < (twin ? 47.0 : 29.0) && p.y > seam - (twin ? 61.0 : 58.0)) {
			metal = texture(painting, UV + (twin ? vec2(0.10, 0.046) : vec2(0.14, 0.081))).rgb * 0.80;
		}
	}
	COLOR.rgb = metal;
}
