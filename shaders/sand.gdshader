shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 sand_color : source_color = vec3(0.72,0.57,0.37);
varying vec3 world_pos;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0,1.0)),f.x),f.y);
}
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_pos.xz;float broad=noise(p*0.16);float fine=noise(p*28.0);
 float ripples=sin(p.x*2.7+noise(p*0.24)*4.0+p.y*0.55);
 float ripple_mask=smoothstep(0.82,0.98,ripples)*0.12;
 float grains=noise(p*76.0)*0.07;
 ALBEDO=sand_color*(0.84+broad*0.16+fine*0.08+grains+ripple_mask);
 ROUGHNESS=0.98;METALLIC=0.0;
}
