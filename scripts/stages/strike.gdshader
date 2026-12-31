shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
#include "res://assets/art/scavenge/grade.gdshaderinc"

// The script advances both clocks. Opening the map freezes the material.
uniform bool wave = false;
uniform float progress = 0.0;
uniform float radius = 0.0;
uniform float repeats = 6.0;
const vec3 HOT = vec3(1.0, 0.055, 0.024);
const vec3 FLARE_COLOR = vec3(1.0, 0.82, 0.55);
const vec3 DARK_COLOR = vec3(0.22, 0.018, 0.042);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (wave) {
		// Only the moving front hurts. Keep the centre and the ground
		// ahead of it clear, with a dark border for snow and sand.
		float d = length(p);
		float gap = d - max(radius, 0.042);
		float crest = 1.0 - smoothstep(0.003, 0.009, abs(gap));
		float fire = 1.0 - smoothstep(0.012, 0.018, abs(gap));
		float outline = 1.0 - smoothstep(0.022, 0.026, abs(gap));
		float trail = (1.0 - smoothstep(0.016, 0.098, abs(gap))) * step(gap, 0.0);
		ALBEDO = mix(mix(DARK_COLOR, HOT, max(fire, trail * 0.24)), FLARE_COLOR, crest);
		ALPHA = max(0.96 * outline, trail * 0.37);
	} else {
		// Outward chevrons indicate the way off. The two pale lines
		// meet at the centre at the instant the whole strip erupts.
		float edge = abs(p.y);
		float rim = smoothstep(0.84, 0.90, edge);
		float border = smoothstep(0.95, 0.99, edge);
		float fuse = 1.0 - smoothstep(0.013, 0.036, abs(edge - (1.0-progress) * 0.91));
		float tip = abs(fract(UV.x * repeats) - 0.5);
		float arrows = (1.0 - smoothstep(0.048, 0.078, abs(edge - 0.73 + tip * 1.05))) * (1.0 - smoothstep(0.24, 0.3, tip));
		ALBEDO = mix(mix(HOT, DARK_COLOR, border), FLARE_COLOR, max(fuse, arrows * 0.85));
		ALPHA = max(0.22 + 0.2 * progress, max(rim * 0.92, max(fuse * 0.88, arrows * 0.78)));
	}
}
