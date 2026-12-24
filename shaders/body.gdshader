shader_type spatial;
render_mode cull_back;
#include "res://shaders/lib.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(0.);
instance uniform float flash = 0.;
instance uniform float frost = 0.;
instance uniform float dissolve = 0.;
varying vec4 rest; varying vec4 vc;
void vertex(){rest=CUSTOM0;vc=vec4(to_lin(COLOR.rgb),COLOR.a);}
void fragment(){
	vec3 r=rest.xyz;float ao=rest.w;
	if(dissolve>0.){float n=fbm(r.xy*7.+r.z*5.);if(n<dissolve*.95)discard;EMISSION+=vec3(5.,1.3,.2)*(1.-smoothstep(0.,.09,n-dissolve*.95));}
	// 材質類別見 MeshLib.KIND：1 金屬 2 鎖子甲 3 布 4 皮革 5 皮膚 6 骨木
	int kind=int(UV.x*.5+.001);float metal=UV.x-float(kind)*2.,rough=UV.y;
	vec3 rn=abs(cross(dFdx(r),dFdy(r)));vec2 q=rn.z>rn.x&&rn.z>rn.y?r.xy:(rn.x>rn.y?r.zy:r.xz);
	float big=fbm(q*6.+3.),mid=fbm(q*22.),h=0.,k=0.;
	float cav=smoothstep(.15,.85,ao);
	vec3 c=vc.rgb*1.55*mix(.8,1.2,big);
	if(kind==1){float s=vn(vec2(q.x*120.,q.y*9.))*.6+vn(vec2(q.x*14.,q.y*170.))*.4;float wear=smoothstep(.62,.95,ao)*smoothstep(.35,.7,mid);
		c*=mix(.75,1.15,s);c=mix(c,vc.rgb*2.3+.03,wear*.45);float grime=smoothstep(.45,.75,big)*(1.-cav*.6);c=mix(c,vec3(.05,.035,.025),grime*.6);metal*=1.-grime*.5;rough+=(.5-s)*.22+grime*.35-wear*.12;h=mid*.5+s*.15;k=.004;}
	else if(kind==2){vec2 g=q*vec2(74.,92.);g.x+=.5*mod(floor(g.y),2.);float d=length(fract(g)-.5);float a=1.-smoothstep(.25,.9,fwidth(g.y));h=smoothstep(.16,.0,abs(d-.33))*a;c*=mix(.85,mix(.35,1.7,h),a);k=.004;}
	else if(kind==3){vec2 g=q*230.;float a=1.-smoothstep(.4,1.3,fwidth(g.y));h=(sin(g.x)*sin(g.y))*.25*a+mid*.6;c*=mix(.72,1.18,mid)*mix(1.,.9+.2*sin(g.y+g.x),a);c=mix(c,vec3(.045,.035,.028),smoothstep(.5,.0,r.y)*smoothstep(.3,.65,big)*.7);k=.006;}
	else if(kind==4){h=mid*.7+fbm(q*60.)*.3;c*=mix(.65,1.3,h);rough+=.2-h*.35;k=.006;}
	else if(kind==5){float v=1.-smoothstep(.0,.07,abs(fbm(q*9.+7.)-.5));c*=mix(vec3(.72,.62,.62),vec3(1.12),mid*.5+cav*.5);c=mix(c,c*vec3(.7,.62,.85),v*.45);h=mid*.6+fbm(q*70.)*.25+v*.3;rough+=(.5-mid)*.25;k=.006;}
	else if(kind==6){float s=vn(vec2(q.x*70.,q.y*11.));c*=mix(vec3(.62,.52,.42),vec3(1.12,1.1,1.06),s*.45+cav*.55);h=s*.5+mid*.4;k=.004;}
	c*=mix(.22,1.12,cav)*mix(.7,1.,smoothstep(0.,.9,r.y));
	c=mix(c,vec3(.32,.55,.8),frost*.75);
	ALBEDO=c;METALLIC=metal*(1.-frost);ROUGHNESS=clamp(rough-frost*.3,.14,1.);SPECULAR=.5;AO=mix(.35,1.,cav);AO_LIGHT_AFFECT=.35;
	NORMAL=bump(NORMAL,VERTEX,h,k*(1.-smoothstep(.004,.012,length(fwidth(r)))));  // 遠看時凹凸小於一個像素，只會變成雜點
	float f=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.)*cav;
	EMISSION+=vc.rgb*vc.a*8.*(1.-frost*.7)+f*(vec3(.085,.105,.15)+tint.rgb*tint.a*1.3)+flash*vec3(1.,.8,.62)*.55+frost*vec3(.02,.07,.14);
}
