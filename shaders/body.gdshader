shader_type spatial;
render_mode cull_back;
#include "res://shaders/lib.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(0.);
instance uniform float flash = 0.;
instance uniform float frost = 0.;
instance uniform float dissolve = 0.;
varying vec3 rest; varying vec4 vc;
void vertex(){rest=CUSTOM0.xyz;vc=vec4(to_lin(COLOR.rgb),COLOR.a);}
void fragment(){
	float d=texture(rock_a,rest.xy*1.9+rest.zy*.7).r*.6+texture(rock_a,rest.zy*3.7+.3).r*.4;
	float metal=UV.x,rough=UV.y;
	if(dissolve>0.){float n=fbm(rest.xy*7.+rest.z*5.);if(n<dissolve*.95)discard;float e=1.-smoothstep(0.,.09,n-dissolve*.95);EMISSION+=vec3(5.,1.3,.2)*e;}
	float grime=smoothstep(.35,.75,fbm(rest.xy*5.+rest.z*4.));
	vec3 c=vc.rgb*1.7*mix(.55,1.3,d)*mix(1.,.55,grime*.8)*mix(.55,1.,smoothstep(0.,1.1,rest.y));
	c=mix(c,vec3(.32,.55,.8),frost*.75);
	ALBEDO=c;METALLIC=metal*(1.-grime*.35)*(1.-frost);ROUGHNESS=clamp(rough+(d-.72)*.7+grime*.15-frost*.3,.12,1.);SPECULAR=.5;
	NORMAL=bump(NORMAL,VERTEX,d,.012);
	float f=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	EMISSION+=vc.rgb*vc.a*8.*(1.-frost*.7)+f*(vec3(.085,.105,.15)+tint.rgb*tint.a*1.3)+flash*vec3(1.,.8,.62)*.55+frost*vec3(.02,.07,.14);
}
