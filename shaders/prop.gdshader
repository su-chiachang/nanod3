shader_type spatial;
render_mode cull_back;
#include "res://shaders/lib.gdshaderinc"
global uniform vec3 hero_pos;
varying vec3 wp; varying vec3 wn; varying vec4 vc;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);vc=vec4(to_lin(COLOR.rgb),COLOR.a);}
void fragment(){
	// 鏡頭與主角之間的物件以抖動鏤空
	vec3 cp=hero_pos+vec3(0,1,0)-CAMERA_POSITION_WORLD;float t=dot(wp-CAMERA_POSITION_WORLD,cp)/dot(cp,cp);float dl=length(wp-CAMERA_POSITION_WORLD-cp*t);
	if(t<.965&&wp.y>.7&&h2(floor(FRAGCOORD.xy))>smoothstep(1.3,3.,dl)+.12)discard;
	vec3 an=pow(abs(wn),vec3(4.));an/=an.x+an.y+an.z;vec2 ux=wp.zy*.42,uy=wp.xz*.42,uz=wp.xy*.42;
	float d=texture(rock_a,ux).r*an.x+texture(rock_a,uy).r*an.y+texture(rock_a,uz).r*an.z;
	float n=fbm(wp.xz*.8+wp.y*.6);
	float stone=1.-UV.x;
	vec3 c=vc.rgb*mix(.5,1.4,d)*mix(.75,1.2,n);
	float streak=vn(vec2((wp.x+wp.z)*3.,wp.y*.35));c*=mix(1.,.6,stone*smoothstep(.5,.85,streak)*(1.-an.y));
	c*=mix(.38,1.,smoothstep(0.,1.5,wp.y+n*.5));
	float moss=stone*smoothstep(.55,.8,fbm(wp.xz*.55+wp.y*.3+4.)+an.y*.12-wp.y*.03)*step(vc.a,.001);
	c=mix(c,vec3(.022,.03,.011)*(.5+d),moss*.75);
	ALBEDO=c;METALLIC=UV.x;ROUGHNESS=clamp(UV.y+(d-.72)*.6-stone*.25*smoothstep(.5,.8,streak),.15,1.);SPECULAR=.45;
	NORMAL=bump(NORMAL,VERTEX,d,.03*stone+.008);
	EMISSION=vc.rgb*vc.a*8.;
}
