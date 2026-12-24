shader_type spatial;
#include "res://shaders/lib.gdshaderinc"
uniform sampler2D floor_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_o : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp; varying float dz;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;dz=COLOR.r*2.-1.;NORMAL=vec3(0,1,0);TANGENT=vec3(1,0,0);BINORMAL=vec3(0,0,1);}
void fragment(){
	vec2 u=wp.xz/5.2,q=wp.xz/3.4;vec4 o=texture(floor_o,u);vec4 k=texture(rock_a,wp.xz*.11);
	float n=fbm(wp.xz*.22),m=fbm(wp.xz*1.4+5.);
	float dirt=smoothstep(.0,.22,n*.75+m*.25+dz-.62-(o.b-.5)*.35);
	float pud=smoothstep(.6,.68,fbm(wp.xz*.3+11.))*(1.-smoothstep(.55,.95,o.b)*.8)*(1.-dirt*.55);
	vec3 a=texture(floor_a,u).rgb*mix(.6,1.35,k.r)*mix(.7,1.2,m),b=texture(dirt_a,q).rgb*mix(.6,1.3,m);
	float grass=smoothstep(.56,.75,fbm(wp.xz*.6+20.))*dirt;b=mix(b,vec3(.028,.036,.013)*(.4+1.5*m),grass*.8);
	vec3 c=mix(a,b,dirt);c*=1.-pud*.55;
	ALBEDO=c;ROUGHNESS=mix(mix(o.g,.97,dirt),.07,pud);SPECULAR=.5;AO=mix(o.r,1.,.3);AO_LIGHT_AFFECT=.6;
	NORMAL_MAP=mix(mix(texture(floor_n,u).xyz,texture(dirt_n,q).xyz,dirt),vec3(.5,.5,1.),pud*.92);NORMAL_MAP_DEPTH=1.1;
}
