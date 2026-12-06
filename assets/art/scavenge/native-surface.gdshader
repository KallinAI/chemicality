shader_type spatial;

uniform sampler2D strata : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int habitat;
varying vec3 local;
varying vec3 direction;

void vertex() {
	local = VERTEX;
	direction = NORMAL;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { paint = 1.055*pow(max(paint,vec3(0.0005)),vec3(1.0/2.4))-0.055; }
	vec2 wall = vec2(local.x*0.77+local.z*0.59,local.y);
	vec2 uv = mix(wall,local.xz,smoothstep(0.52,0.88,abs(direction.y)));
	vec3 rock = texture(strata,uv*1.16).rgb;
	float grit = dot(rock,vec3(.32,.53,.15));
	float hairline = smoothstep(.53,.79,grit);
	float rim = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),2.6);
	vec3 tone = paint*(0.62+grit*0.85);
	float polish = 0.16;
	if (habitat == 3) {
		// Subsurface fractures run diagonally through each opaque crystal face.
		float veil = sin(18.0*local.y + local.x*7.0 + local.z*5.0 + 2.7*grit);
		tone = mix(tone,mix(paint,vec3(.58,.74,.79),.58),hairline*.42 + rim*.29);
		tone *= .90+.10*smoothstep(-.5,.5,veil);
		polish = .83;
	} else if (habitat == 4) {
		tone = mix(tone,vec3(.51,.56,.59),hairline*.32+rim*.12);
		polish = .65;
	} else if (habitat == 5) {
		// Bark furrows on buttress roots and softer mottling in the canopy.
		float bark = cos(wall.x*32.0+3.8*grit+wall.y*.83);
		tone *= .86 + .14*smoothstep(-.62,.39,bark+smoothstep(1.7,2.45,local.y));
	} else if (habitat == 6) {
		float radial = cos(atan(local.x,local.z)*27.0+3.7*grit);
		tone = mix(tone,vec3(.48,.72,.70),rim*.26+smoothstep(.89,1.0,radial)*.08);
		EMISSION = paint*(.075+.12*rim);
	} else if (habitat == 7) {
		float sulfur = smoothstep(.49,.72,grit+.09*sin(local.y*10.0));
		tone = mix(tone,vec3(.64,.52,.25),sulfur*.30);
	} else {
		tone = mix(tone,vec3(.85,.84,.72),hairline*.31+rim*.19);
		polish = .50;
	}
	ALBEDO = tone;
	ROUGHNESS = .88-polish*.61;
	SPECULAR = .23+polish*.38;
}
