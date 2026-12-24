shader_type spatial;
#include "res://shaders/lib.gdshaderinc"
uniform sampler2D floor_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D floor_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D floor_o : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_n : hint_normal, repeat_enable, filter_linear_mipmap;
#define LOD_F(uv) (.5*log2(max(dot(dFdx(uv),dFdx(uv)),dot(dFdy(uv),dFdy(uv)))*1048576.)-.5)
varying vec3 wp; varying float dz;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;dz=COLOR.r*2.-1.;NORMAL=vec3(0,1,0);TANGENT=vec3(1,0,0);BINORMAL=vec3(0,0,1);}
void fragment(){
	vec2 u=wp.xz/5.2;vec4 o=texture(floor_o,u);
	// 一次取樣拿兩種頻率的雜訊；石板與泥土只取樣實際看得到的那一種
	vec2 lo=texture(noise_t,wp.xz*.0145).rg,hi=texture(noise_t,wp.xz*.085+.3).rg;float n=lo.r,m=hi.r;
	float dirt=smoothstep(.0,.22,n*.75+m*.25+dz-.62-(o.b-.5)*.35);
	float pud=smoothstep(.6,.72,lo.g)*(1.-smoothstep(.55,.95,o.b)*.8)*(1.-dirt*.55);
	vec3 c=vec3(0.),nm=vec3(0.);
	if(dirt<.99){c+=textureLod(floor_a,u,LOD_F(u)+.4).rgb*mix(.7,1.25,hi.g)*mix(.7,1.2,m)*(1.-dirt);nm+=textureLod(floor_n,u,LOD_F(u)+.4).xyz*(1.-dirt);}
	if(dirt>.01){vec2 q=wp.xz/3.4;vec3 b=textureLod(dirt_a,q,LOD_F(q)+1.5).rgb*mix(.6,1.3,m);b=mix(b,vec3(.028,.036,.013)*(.4+1.5*m),smoothstep(.5,.72,hi.g)*.6);c+=b*dirt;nm+=textureLod(dirt_n,q,LOD_F(q)+1.5).xyz*dirt;}
	c*=1.-pud*.55;
	ALBEDO=c*mix(.55,1.,o.r);ROUGHNESS=mix(mix(o.g,.97,dirt),.07,pud);SPECULAR=.5;
	NORMAL_MAP=mix(nm,vec3(.5,.5,1.),pud*.92);NORMAL_MAP_DEPTH=1.1;
}
