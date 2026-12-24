shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// mode: 0 斬擊弧 1 衝擊環 2 焦痕 3 攻擊預警 4 光柱 5 劍波 6 傳送門 7 選取圈
uniform int mode=0;
instance uniform vec4 col : source_color = vec4(1.);
instance uniform float p = 0.;
void fragment(){
	vec2 q=(UV-.5)*2.;float d=length(q),a=0.;vec3 c=col.rgb*2.;float an=atan(q.y,q.x);
	if(mode==0){float h=p*1.7,k=(h-UV.x)/.75;if(k<0.||k>1.)discard;a=(1.-k)*(1.-k)*smoothstep(0.,.6,UV.y)*smoothstep(1.,.93,UV.y)*(1.-p*.4);a*=.6;c=mix(c,vec3(2.2),pow(UV.y,9.)*.5);}
	else if(mode==1){float e=sqrt(p);a=smoothstep(e-.2,e,d)*smoothstep(e+.02,e,d)*smoothstep(0.,.08,p)*(1.-p)*.5;}
	else if(mode==2){a=smoothstep(.95+.08*sin(an*9.),.1,d)*(1.-p)*.55;}
	else if(mode==3){if(d>1.)discard;a=max(smoothstep(.93,.98,d),step(d,p)*.28+.07+.12*step(.5,fract(an*3.8197))*step(.86,d));}
	else if(mode==4){a=(1.-UV.y)*0.;a=pow(UV.y,1.6)*.7*(1.-abs(q.x));}
	else if(mode==5){a=smoothstep(0.,.8,UV.y)*smoothstep(0.,.3,UV.x)*smoothstep(1.,.7,UV.x);c*=1.3;}
	else if(mode==6){float s=.5+.5*sin(an*5.+d*13.-TIME*3.5);a=smoothstep(1.,.7,d)*(.3+.6*s);c*=.6+s;}
	else {a=smoothstep(.8,.88,d)*smoothstep(1.,.93,d)*.8;}
	ALBEDO=c;ALPHA=a*col.a;
}
