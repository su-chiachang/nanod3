uniform sampler2D noise_t : repeat_enable;
uniform float energy=1.; uniform float erode=1.;
varying float sd;
void vertex(){mat4 w=mat4(normalize(INV_VIEW_MATRIX[0]),normalize(INV_VIEW_MATRIX[1]),normalize(INV_VIEW_MATRIX[2]),MODEL_MATRIX[3]);float a=INSTANCE_CUSTOM.x,s=length(MODEL_MATRIX[0].xyz);w=w*mat4(vec4(cos(a)*s,-sin(a)*s,0,0),vec4(sin(a)*s,cos(a)*s,0,0),vec4(0,0,s,0),vec4(0,0,0,1));MODELVIEW_MATRIX=VIEW_MATRIX*w;sd=float(INSTANCE_ID%97)*.137;}
void fragment(){float r=1.-smoothstep(0.,1.,length(UV-.5)*2.);float n=texture(noise_t,UV*.35+vec2(sd,sd*1.7-TIME*.12)).r;float a=mix(r*r,smoothstep(1.-COLOR.a,1.35-COLOR.a,r*.75+n*.6)*r,erode);ALBEDO=COLOR.rgb*energy;ALPHA=clamp(a*COLOR.a,0.,1.);}
