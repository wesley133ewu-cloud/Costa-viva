shader_type spatial;

uniform vec3 wall_color : source_color = vec3(0.7);
uniform vec3 glass_color : source_color = vec3(0.10, 0.19, 0.25);
uniform vec2 cell = vec2(2.4, 3.2);
uniform vec2 window_ratio = vec2(0.6, 0.55);
uniform float detail_scale = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float side = 1.0 - step(0.5, abs(world_normal.y));
	float across = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	vec2 uv = vec2(across / cell.x, (world_pos.y - 0.12) / cell.y);
	vec2 local = fract(uv);
	vec2 d = abs(local - 0.5);
	float ground_floor = 1.0 - step(1.0, uv.y);
	vec2 ratio = mix(window_ratio, vec2(0.88, 0.7), ground_floor);
	float window = step(d.x, ratio.x * 0.5) * step(d.y, ratio.y * 0.5) * side;
	float outer_frame = step(d.x, ratio.x * 0.5 + 0.045) * step(d.y, ratio.y * 0.5 + 0.045) * side;
	float frame = outer_frame * (1.0 - window);
	float grain = noise(vec2(across, world_pos.y) * 3.8 * detail_scale) * 0.10;
	float mottling = noise(world_pos.xz * 0.7) * 0.13;
	float variation = 0.72 + 0.48 * hash(floor(uv));
	vec3 wall = wall_color * (0.82 + grain + mottling);
	wall *= mix(0.58, 1.0, side);
	wall *= mix(0.62, 1.0, smoothstep(0.0, 2.8, world_pos.y));
	float floor_band = 1.0 - smoothstep(0.0, 0.015, abs(local.y - 0.03));
	wall = mix(wall, wall * 0.72, floor_band * side * (1.0 - window));
	vec3 glass = glass_color * variation;
	glass += vec3(0.08, 0.12, 0.14) * pow(1.0 - abs(dot(normalize(world_normal), normalize(vec3(0.3, 0.7, 0.5)))), 3.0);
	ALBEDO = mix(wall, glass, window);
	ALBEDO = mix(ALBEDO, vec3(0.035, 0.055, 0.065), frame);
	ROUGHNESS = mix(0.9, 0.12, window);
	METALLIC = mix(0.0, 0.42, window);
}
