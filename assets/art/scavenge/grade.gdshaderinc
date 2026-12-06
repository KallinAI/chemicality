// The same metre-scale terraces as ScavengeLevel.floor_height. Plane vertices follow the
// floor on either side of a grade change, including long charge previews.
uniform vec4 grade = vec4(0.0, 0.0, 0.0, 2.0);
float ground_y(vec2 at) {
	float u = mod(dot(at,grade.xy) / grade.w + grade.z,24.0);
	return 1.9 * clamp(min((u-4.0)/6.0,(20.0-u)/5.0),0.0,1.0);
}
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	VERTEX.y += ground_y(world.xz) - ground_y(MODEL_MATRIX[3].xz);
}
