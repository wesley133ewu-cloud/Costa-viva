shader_type spatial;

uniform float night = 0.0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float x = cos(p.x * 0.7 + TIME * 1.3) * 0.08 + cos((p.x + p.y) * 1.9 + TIME * 2.1) * 0.05;
	float z = cos(p.y * 0.9 - TIME * 1.1) * 0.08 + cos((p.y - p.x) * 2.3 + TIME * 1.7) * 0.05;
	NORMAL = normalize((VIEW_MATRIX * vec4(-x, 1.0, -z, 0.0)).xyz);
	float foam = smoothstep(2.0, 0.0, world_pos.z - 162.0 - sin(p.x * 0.3 + TIME) * 0.8);
	ALBEDO = mix(vec3(0.02, 0.19, 0.25), vec3(0.85, 0.92, 0.9), foam) * (1.0 - night * 0.7);
	ROUGHNESS = mix(0.08, 0.8, foam);
	METALLIC = 0.3;
}
