shader_type spatial;
render_mode cull_disabled, unshaded;

void vertex() {
	VERTEX.y += sin(TIME * 9.0 + float(INSTANCE_ID) * 1.7) * abs(VERTEX.x) * 0.7;
}

void fragment() {
	ALBEDO = vec3(0.08, 0.09, 0.12);
}
