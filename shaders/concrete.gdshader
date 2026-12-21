shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 concrete_color : source_color = vec3(0.53, 0.52, 0.49);
uniform float tile_size=3.0;
uniform float joint_width=0.012;
varying vec3 world_pos;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0,1.0)),f.x),f.y);
}
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_pos.xz;vec2 cell=fract(p/tile_size);
 float seam=step(min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y)),joint_width);
 float mottling=noise(p*0.8)*0.17+noise(p*13.0)*0.08;
 float pores=noise(p*45.0)*0.05;
 float stains=smoothstep(0.62,0.9,noise(p*0.19+vec2(4.0,7.0)));
 vec3 color=concrete_color*(0.82+mottling+pores);
 color*=1.0-stains*0.13;color=mix(color,color*0.48,seam*0.8);
 ALBEDO=color;ROUGHNESS=0.9;METALLIC=0.0;
}
