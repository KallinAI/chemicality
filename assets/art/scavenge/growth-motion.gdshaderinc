// A stem and its translucent web must use exactly the same displacement.
// Visitors are the pilot and partner's ground coordinates in metres.
uniform vec4 visitors = vec4(0.0);
uniform bool reef;
uniform bool pliable;
uniform bool glass;
uniform vec4 light_color : source_color;
varying vec3 world;
varying float variation;
varying float response;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	variation = fract(sin(dot(root.xz, vec2(0.11, 0.37))) * 217.9);
	float crown = smoothstep(0.23, 0.97, VERTEX.y);
	vec2 gust = vec2(sin(variation * 19.0), cos(variation * 19.0));
	VERTEX.y += (reef ? 0.096 : (glass ? 0.11 : 0.28)) * dot(VERTEX.xz, gust) * crown;
	VERTEX.xz += gust * (variation - 0.5) * crown * 0.31;
	if (reef && VERTEX.y < 0.0 && (COLOR.a < 0.5 || COLOR.a > 0.85)) {
		VERTEX.x += VERTEX.y * (variation - 0.5) * 0.38;
	}
	// Some crowns stay furled. Vary the silhouette without expanding the
	// reach reserved for the adult by the bank placement code.
	float curl = (1.0 - variation) * crown;
	VERTEX.xz *= 1.0 - curl * (reef ? 0.17 : (glass ? 0.26 : 0.41));
	float reach = reef ? abs(VERTEX.y) : max(VERTEX.y, 0.0);
	if (pliable) {
		float wind = sin(TIME * 0.78 + root.x * 0.47 + root.z * 0.51);
		VERTEX.x += wind * reach * reach * 0.017;
	}
	response = 0.0;
	// Even the smallest adult is over three metres. Only low growth can
	// brush an actor, leaving the skyline and the plant's roots stationary.
	if (MODEL_MATRIX[1].y < 1.5 && !(reef && COLOR.a > 0.55 && COLOR.a < 0.85)) {
		vec2 a = root.xz - visitors.xy;
		vec2 b = root.xz - visitors.zw;
		vec2 dist_sq = vec2(dot(a, a), dot(b, b));
		vec2 weight = 1.0 - smoothstep(vec2(0.0), vec2(2.56), dist_sq);
		response = max(weight.x, weight.y);
		vec2 away = a * weight.x + b * weight.y;
		vec2 bend = vec2(dot(away, MODEL_MATRIX[0].xz), dot(away, MODEL_MATRIX[2].xz));
		// Keep the seed capsule rigid above the flexible stem.
		float flex = smoothstep(0.05, 0.66, VERTEX.y);
		VERTEX.xz += bend * (0.46 * flex);
		VERTEX.y -= 0.11 * response * flex;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
