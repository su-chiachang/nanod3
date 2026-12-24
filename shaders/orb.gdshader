shader_type canvas_item;
uniform float v=1.; uniform vec4 a : source_color; uniform vec4 b : source_color; uniform sampler2D noise_t : repeat_enable;
void fragment(){vec2 q=(UV-.5)*2.;float d=length(q);float n=texture(noise_t,UV*.7+vec2(TIME*.03,TIME*.05)).r*texture(noise_t,UV*1.1-vec2(TIME*.04,0)).r;
	float lv=1.-2.*v+.025*sin(q.x*7.+TIME*2.2);float f=smoothstep(lv-.01,lv+.02,q.y);vec3 c=mix(vec3(.012,.008,.008),mix(b.rgb,a.rgb,n*2.1+.1-q.y*.2),f);
	c+=a.rgb*.9*smoothstep(.05,0.,abs(q.y-lv))*step(d,.86);float z=sqrt(max(0.,1.-d*d/.77));c*=.35+.85*z;
	c+=vec3(.55)*smoothstep(.42,0.,length((q-vec2(-.28,-.42))*vec2(1.,1.7)));
	float r=smoothstep(.855,.875,d);float an=atan(q.y,q.x);vec3 g=mix(vec3(.09,.06,.035),vec3(.62,.46,.25),smoothstep(-.9,.9,-q.y*.8+.35*sin(an*24.)*smoothstep(.9,.94,d)*smoothstep(.985,.95,d)));g*=1.-.7*smoothstep(.03,.0,abs(d-.89));
	COLOR=vec4(mix(c,g,r),smoothstep(1.,.98,d));}
