shader_type spatial;
// Windows and shopfronts computed from world position: no textures, same scale on any building.

uniform vec3 wall_color : source_color = vec3(0.7);
uniform vec3 glass_color : source_color = vec3(0.12, 0.2, 0.28);
uniform vec2 cell = vec2(2.4, 3.2);
uniform vec2 window_ratio = vec2(0.6, 0.55);

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float side = 1.0 - step(0.5, abs(world_normal.y));
	float across = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	vec2 uv = vec2(across / cell.x, (world_pos.y - 0.12) / cell.y);
	vec2 d = abs(fract(uv) - 0.5);
	float ground_floor = 1.0 - step(1.0, uv.y);
	vec2 ratio = mix(window_ratio, vec2(0.88, 0.7), ground_floor);
	float window = step(d.x, ratio.x * 0.5) * step(d.y, ratio.y * 0.5) * side;
	float frame = step(d.x, ratio.x * 0.5 + 0.04) * step(d.y, ratio.y * 0.5 + 0.04) * side;
	float variation = 0.7 + 0.6 * hash(floor(uv));
	vec3 wall = wall_color * mix(0.55, 1.0, side);
	wall = mix(wall, wall * 0.55, frame);
	// Darkening near the ground fakes ambient occlusion.
	wall *= mix(0.65, 1.0, smoothstep(0.0, 2.5, world_pos.y));
	ALBEDO = mix(wall, glass_color * variation, window);
	ROUGHNESS = mix(0.85, 0.08, window);
	METALLIC = mix(0.0, 0.7, window);
}
