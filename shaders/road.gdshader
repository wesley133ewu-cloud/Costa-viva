shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 asphalt_color : source_color = vec3(0.105, 0.115, 0.125);
uniform float texture_scale = 1.0;
varying vec3 world_pos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
 vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0,1.0)),f.x),f.y);
}
void vertex(){ world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
 vec2 p=world_pos.xz*texture_scale;
 float broad=noise(p*0.22); float grain=noise(p*17.0); float aggregate=noise(p*43.0);
 float wear=noise(p*1.7+vec2(12.4,8.1));
 float crack_field=noise(p*2.1+noise(p*0.7)*3.0);
 float cracks=smoothstep(0.955,0.985,crack_field)*smoothstep(0.25,0.8,wear);
 vec3 color=asphalt_color*(0.76+broad*0.18+grain*0.09+aggregate*0.045);
 color*=mix(0.72,1.0,smoothstep(0.25,0.78,broad));
 color=mix(color,color*0.42,cracks*0.55);
 ALBEDO=color; ROUGHNESS=0.94; METALLIC=0.0;
}
