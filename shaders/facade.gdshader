shader_type spatial;
// Textured wall with a window grid and fake rooms behind the glass (interior mapping).
// UV = meters on the wall, UV2 = window cell (zero means blind wall), COLOR = tint + window width.

uniform sampler2D wall_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile = 0.4;
uniform float window_height = 0.55;
uniform float night = 0.0;
uniform float lit_ratio = 0.45;
uniform bool interiors = true;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec2 cell;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	cell = UV2;
}

void fragment() {
	vec3 wall = texture(wall_texture, UV * tile).rgb * COLOR.rgb;
	wall *= mix(0.6, 1.0, smoothstep(0.1, 2.2, world_pos.y));
	ALBEDO = wall;
	ROUGHNESS = 0.88;
	if (cell.x > 0.1) {
		vec2 g = UV / cell;
		vec2 id = floor(g) + floor(world_pos.xz * 0.07);
		vec2 f = fract(g);
		vec2 half_size = vec2(COLOR.a, window_height) * 0.5;
		vec2 d = abs(f - 0.5) - half_size;
		float frame = 0.07 / cell.x;
		if (d.x < frame && d.y < frame) {
			ALBEDO = vec3(0.12, 0.13, 0.14);
			ROUGHNESS = 0.5;
		}
		if (d.x < 0.0 && d.y < 0.0 && abs(f.x - 0.5) > 0.008) {
			float seed = hash(id);
			vec3 room = vec3(0.16, 0.19, 0.22);
			if (interiors) {
				vec3 n = normalize(world_normal);
				vec3 view = normalize(world_pos - CAMERA_POSITION_WORLD);
				vec3 ray = vec3(dot(view, vec3(n.z, 0.0, -n.x)) / cell.x, view.y / cell.y, -dot(view, n) / 3.0) * 2.0;
				vec3 origin = vec3(f * 2.0 - 1.0, -1.0);
				vec3 t = (sign(ray) - origin) / ray;
				float hit_t = min(min(t.x, t.y), t.z);
				vec3 hit = origin + ray * hit_t;
				vec3 paint = 0.3 + 0.5 * vec3(hash(id + 1.3), hash(id + 2.1), hash(id + 3.7));
				if (hit_t == t.y) {
					room = ray.y > 0.0 ? vec3(0.75) : vec3(0.22, 0.15, 0.1);
				} else if (hit_t == t.x) {
					room = paint * 0.55;
				} else {
					room = paint;
					if (hit.y < -0.25 && abs(hit.x - seed + 0.5) < 0.45) {
						room = paint.brg * 0.35;
					}
				}
				room *= 1.0 - 0.3 * (hit.z * 0.5 + 0.5);
			}
			if (seed > 0.8) {
				room = mix(room, vec3(0.8, 0.76, 0.68), step(0.5 - half_size.y * 0.4, f.y));
			}
			float lit = step(hash(id + 9.0), lit_ratio) * night;
			ALBEDO = room * 0.22 * (1.0 - night * 0.8);
			METALLIC = 0.35;
			ROUGHNESS = 0.06;
			EMISSION = room * ((1.0 - night) * 0.16 + lit * vec3(1.5, 1.15, 0.7));
		}
	}
}
