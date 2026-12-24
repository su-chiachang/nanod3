uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
float vn(vec2 p){return texture(noise_t,p/16.).g;}
float fbm(vec2 p){return texture(noise_t,p/16.).r;}
vec3 to_lin(vec3 c){return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(.04045,c));}
// 由高度的螢幕空間導數推出凹凸法線
vec3 bump(vec3 n,vec3 vp,float h,float k){vec3 dx=dFdx(vp),dy=dFdy(vp);vec3 r1=cross(dy,n),r2=cross(n,dx);float d=dot(dx,r1);vec3 g=sign(d)*(dFdx(h)*r1+dFdy(h)*r2);return normalize(abs(d)*n-k*g);}
